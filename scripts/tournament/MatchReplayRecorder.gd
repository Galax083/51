class_name MatchReplayRecorder
extends RefCounted

## Registratore e player frame-accurate a due fighter per i replay locali dei match.
## Modello zero-allocation basato su PackedFloat32Array e PackedInt32Array flat
## (ispirato a TrainingDummyRecorder) con serializzazione sidecar binaria atomica (.replay).

const MAGIC_HEADER := "SLR1"
const FORMAT_VERSION: int = 1
const INITIAL_CAPACITY_FRAMES: int = 10800  # 3 minuti a 60 FPS
const GROW_CHUNK_FRAMES: int = 7200  # +2 minuti per espansione rara
const MAX_REPLAY_FRAMES: int = 36000  # 10 minuti a 60 FPS

const STATE_IDLE: String = "idle"
const STATE_RECORDING: String = "recording"
const STATE_PLAYING: String = "playing"

const BTN_NONE: int = 0
const BTN_BLOCK: int = 1 << 0
const BTN_JUMP: int = 1 << 1
const BTN_DASH: int = 1 << 2
const BTN_LIGHT: int = 1 << 3
const BTN_HEAVY: int = 1 << 4
const BTN_HEAVY_CHARGED: int = 1 << 5
const BTN_SPECIAL: int = 1 << 6
const BTN_GRAB: int = 1 << 7
const BTN_SUB: int = 1 << 8
const BTN_TRANSFORM: int = 1 << 9
const BTN_JANKIE_LINK: int = 1 << 10
const BTN_PICKUP_WEAPON: int = 1 << 11

const REL_NEUTRAL: int = 0
const REL_UP: int = 1
const REL_DOWN: int = 2

var state: String = STATE_IDLE
var metadata: Dictionary = {}

# Campi scalari zero-allocation popolati da step_playback()
var cur_p1_move_x: float = 0.0
var cur_p1_move_z: float = 0.0
var cur_p1_rel_dir: int = REL_NEUTRAL
var cur_p1_buttons: int = BTN_NONE

var cur_p2_move_x: float = 0.0
var cur_p2_move_z: float = 0.0
var cur_p2_rel_dir: int = REL_NEUTRAL
var cur_p2_buttons: int = BTN_NONE

# Buffer flat pre-allocati per P1 e P2 (zero allocazioni per-frame durante il combat 60 FPS)
var _p1_move_x: PackedFloat32Array = PackedFloat32Array()
var _p1_move_z: PackedFloat32Array = PackedFloat32Array()
var _p1_rel_dir: PackedInt32Array = PackedInt32Array()
var _p1_buttons: PackedInt32Array = PackedInt32Array()

var _p2_move_x: PackedFloat32Array = PackedFloat32Array()
var _p2_move_z: PackedFloat32Array = PackedFloat32Array()
var _p2_rel_dir: PackedInt32Array = PackedInt32Array()
var _p2_buttons: PackedInt32Array = PackedInt32Array()

var _round_start_frames: PackedInt32Array = PackedInt32Array()
var _round_p1_scores: PackedInt32Array = PackedInt32Array()
var _round_p2_scores: PackedInt32Array = PackedInt32Array()

var _capacity: int = 0
var _frame_count: int = 0
var _playback_index: int = 0


func _init(initial_capacity: int = INITIAL_CAPACITY_FRAMES) -> void:
	_allocate_capacity(clampi(initial_capacity, 60, MAX_REPLAY_FRAMES))


func _allocate_capacity(new_cap: int) -> void:
	var target: int = clampi(new_cap, 60, MAX_REPLAY_FRAMES)
	if target <= _capacity:
		return
	_p1_move_x.resize(target)
	_p1_move_z.resize(target)
	_p1_rel_dir.resize(target)
	_p1_buttons.resize(target)
	_p2_move_x.resize(target)
	_p2_move_z.resize(target)
	_p2_rel_dir.resize(target)
	_p2_buttons.resize(target)
	_capacity = target


static func encode_rel_dir(rel_dir: String) -> int:
	if rel_dir == InputManager.DIR_UP:
		return REL_UP
	if rel_dir == InputManager.DIR_DOWN:
		return REL_DOWN
	return REL_NEUTRAL


static func decode_rel_dir(code: int) -> String:
	if code == REL_UP:
		return InputManager.DIR_UP
	if code == REL_DOWN:
		return InputManager.DIR_DOWN
	return InputManager.DIR_NEUTRAL


func start_recording(meta: Dictionary = {}) -> void:
	metadata = meta.duplicate(true)
	metadata["format_version"] = FORMAT_VERSION
	_frame_count = 0
	_playback_index = 0
	_round_start_frames.clear()
	_round_p1_scores.clear()
	_round_p2_scores.clear()
	_reset_current_frame()
	state = STATE_RECORDING


func mark_round_start(p1_rounds: int, p2_rounds: int) -> void:
	if state != STATE_RECORDING:
		return
	_round_start_frames.append(_frame_count)
	_round_p1_scores.append(maxi(0, p1_rounds))
	_round_p2_scores.append(maxi(0, p2_rounds))


func push_frame(
	p1_mx: float,
	p1_mz: float,
	p1_rd: int,
	p1_btn: int,
	p2_mx: float,
	p2_mz: float,
	p2_rd: int,
	p2_btn: int
) -> bool:
	if state != STATE_RECORDING:
		return false
	if _frame_count >= MAX_REPLAY_FRAMES:
		stop_recording()
		return false
	if _frame_count >= _capacity:
		_allocate_capacity(mini(MAX_REPLAY_FRAMES, _capacity + GROW_CHUNK_FRAMES))
	var idx: int = _frame_count
	_p1_move_x[idx] = p1_mx
	_p1_move_z[idx] = p1_mz
	_p1_rel_dir[idx] = p1_rd
	_p1_buttons[idx] = p1_btn
	_p2_move_x[idx] = p2_mx
	_p2_move_z[idx] = p2_mz
	_p2_rel_dir[idx] = p2_rd
	_p2_buttons[idx] = p2_btn
	_frame_count += 1
	return true


func stop_recording(final_meta: Dictionary = {}) -> int:
	if state == STATE_RECORDING:
		state = STATE_IDLE
	for k: Variant in final_meta.keys():
		metadata[k] = final_meta[k]
	metadata["frame_count"] = _frame_count
	metadata["round_start_frames"] = _packed_to_int_array(_round_start_frames)
	metadata["round_p1_scores"] = _packed_to_int_array(_round_p1_scores)
	metadata["round_p2_scores"] = _packed_to_int_array(_round_p2_scores)
	_playback_index = 0
	_reset_current_frame()
	return _frame_count


func start_playback() -> bool:
	if _frame_count <= 0:
		state = STATE_IDLE
		return false
	_playback_index = 0
	_reset_current_frame()
	state = STATE_PLAYING
	return true


func stop_playback() -> void:
	if state == STATE_PLAYING:
		state = STATE_IDLE
	_playback_index = 0
	_reset_current_frame()


func seek_to_frame(frame_idx: int) -> void:
	if _frame_count <= 0:
		_playback_index = 0
		_reset_current_frame()
		return
	_playback_index = clampi(frame_idx, 0, _frame_count)
	_reset_current_frame()
	if _playback_index < _frame_count:
		state = STATE_PLAYING


func step_playback() -> bool:
	if state != STATE_PLAYING or _frame_count <= 0:
		_reset_current_frame()
		return false
	if _playback_index >= _frame_count:
		state = STATE_IDLE
		_reset_current_frame()
		return false
	var idx: int = _playback_index
	cur_p1_move_x = _p1_move_x[idx]
	cur_p1_move_z = _p1_move_z[idx]
	cur_p1_rel_dir = _p1_rel_dir[idx]
	cur_p1_buttons = _p1_buttons[idx]
	cur_p2_move_x = _p2_move_x[idx]
	cur_p2_move_z = _p2_move_z[idx]
	cur_p2_rel_dir = _p2_rel_dir[idx]
	cur_p2_buttons = _p2_buttons[idx]
	_playback_index += 1
	return true


func is_recording() -> bool:
	return state == STATE_RECORDING


func is_playing() -> bool:
	return state == STATE_PLAYING


func is_playback_finished() -> bool:
	return _frame_count <= 0 or _playback_index >= _frame_count


func get_frame_count() -> int:
	return _frame_count


func get_playback_index() -> int:
	return _playback_index


func get_round_count() -> int:
	return maxi(1, _round_start_frames.size())


func get_round_start_frame(round_idx: int) -> int:
	if _round_start_frames.is_empty():
		return 0
	var clamped: int = clampi(round_idx, 0, _round_start_frames.size() - 1)
	return _round_start_frames[clamped]


func get_round_scores(round_idx: int) -> Vector2i:
	if round_idx < 0 or round_idx >= _round_p1_scores.size() or round_idx >= _round_p2_scores.size():
		return Vector2i.ZERO
	return Vector2i(_round_p1_scores[round_idx], _round_p2_scores[round_idx])


func _reset_current_frame() -> void:
	cur_p1_move_x = 0.0
	cur_p1_move_z = 0.0
	cur_p1_rel_dir = REL_NEUTRAL
	cur_p1_buttons = BTN_NONE
	cur_p2_move_x = 0.0
	cur_p2_move_z = 0.0
	cur_p2_rel_dir = REL_NEUTRAL
	cur_p2_buttons = BTN_NONE


static func _packed_to_int_array(src: PackedInt32Array) -> Array[int]:
	var out: Array[int] = []
	for i: int in range(src.size()):
		out.append(src[i])
	return out


func save_to_file_atomic(target_path: String) -> Error:
	if target_path.is_empty() or _frame_count <= 0:
		return ERR_INVALID_PARAMETER
	var abs_target: String = ProjectSettings.globalize_path(target_path)
	var parent_dir: String = abs_target.get_base_dir()
	if not parent_dir.is_empty():
		DirAccess.make_dir_recursive_absolute(parent_dir)

	var header: Dictionary = metadata.duplicate(true)
	header["format_version"] = FORMAT_VERSION
	header["frame_count"] = _frame_count
	header["round_start_frames"] = _packed_to_int_array(_round_start_frames)
	header["round_p1_scores"] = _packed_to_int_array(_round_p1_scores)
	header["round_p2_scores"] = _packed_to_int_array(_round_p2_scores)
	var header_bytes: PackedByteArray = JSON.stringify(header).to_utf8_buffer()

	var raw_payload := PackedByteArray()
	raw_payload.append_array(_p1_move_x.slice(0, _frame_count).to_byte_array())
	raw_payload.append_array(_p1_move_z.slice(0, _frame_count).to_byte_array())
	raw_payload.append_array(_p1_rel_dir.slice(0, _frame_count).to_byte_array())
	raw_payload.append_array(_p1_buttons.slice(0, _frame_count).to_byte_array())
	raw_payload.append_array(_p2_move_x.slice(0, _frame_count).to_byte_array())
	raw_payload.append_array(_p2_move_z.slice(0, _frame_count).to_byte_array())
	raw_payload.append_array(_p2_rel_dir.slice(0, _frame_count).to_byte_array())
	raw_payload.append_array(_p2_buttons.slice(0, _frame_count).to_byte_array())
	var compressed: PackedByteArray = raw_payload.compress(FileAccess.COMPRESSION_DEFLATE)

	var tmp_path: String = target_path + ".tmp"
	var f: FileAccess = FileAccess.open(tmp_path, FileAccess.WRITE)
	if f == null:
		var open_err: Error = FileAccess.get_open_error()
		return open_err if open_err != OK else ERR_FILE_CANT_WRITE
	f.store_buffer(MAGIC_HEADER.to_ascii_buffer())
	f.store_32(header_bytes.size())
	f.store_buffer(header_bytes)
	f.store_32(raw_payload.size())
	f.store_32(compressed.size())
	f.store_buffer(compressed)
	f.flush()
	f.close()

	var abs_tmp: String = ProjectSettings.globalize_path(tmp_path)
	var err: Error = DirAccess.rename_absolute(abs_tmp, abs_target)
	if err != OK:
		if FileAccess.file_exists(target_path):
			DirAccess.remove_absolute(abs_target)
		err = DirAccess.rename_absolute(abs_tmp, abs_target)
	if err != OK and FileAccess.file_exists(tmp_path):
		DirAccess.remove_absolute(abs_tmp)
	return err


static func peek_header(path: String) -> Dictionary:
	if path.is_empty() or not FileAccess.file_exists(path):
		return {}
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return {}
	if f.get_length() < 12:
		f.close()
		return {}
	var magic: String = f.get_buffer(4).get_string_from_ascii()
	if magic != MAGIC_HEADER:
		f.close()
		return {}
	var header_len: int = int(f.get_32())
	if header_len <= 0 or header_len > 1048576:
		f.close()
		return {}
	var header_json: String = f.get_buffer(header_len).get_string_from_utf8()
	f.close()
	var parsed: Variant = JSON.parse_string(header_json)
	if parsed is Dictionary:
		return (parsed as Dictionary).duplicate(true)
	return {}


static func load_from_file(path: String) -> MatchReplayRecorder:
	if path.is_empty() or not FileAccess.file_exists(path):
		return null
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return null
	if f.get_length() < 16:
		f.close()
		return null
	var magic: String = f.get_buffer(4).get_string_from_ascii()
	if magic != MAGIC_HEADER:
		f.close()
		return null
	var header_len: int = int(f.get_32())
	if header_len <= 0 or header_len > 1048576:
		f.close()
		return null
	var header_json: String = f.get_buffer(header_len).get_string_from_utf8()
	var parsed: Variant = JSON.parse_string(header_json)
	if not (parsed is Dictionary):
		f.close()
		return null
	var header: Dictionary = parsed as Dictionary
	var frame_count: int = int(header.get("frame_count", 0))
	if frame_count <= 0 or frame_count > MAX_REPLAY_FRAMES:
		f.close()
		return null
	var raw_size: int = int(f.get_32())
	var comp_size: int = int(f.get_32())
	var expected_raw_size: int = frame_count * 4 * 8
	if raw_size != expected_raw_size or comp_size <= 0 or comp_size > 16777216:
		f.close()
		return null
	var compressed: PackedByteArray = f.get_buffer(comp_size)
	f.close()
	if compressed.size() != comp_size:
		return null
	var raw_payload: PackedByteArray = compressed.decompress(raw_size, FileAccess.COMPRESSION_DEFLATE)
	if raw_payload.size() != expected_raw_size:
		return null

	var stride: int = frame_count * 4
	var rec := MatchReplayRecorder.new(frame_count)
	rec.metadata = header.duplicate(true)
	rec._frame_count = frame_count
	rec._p1_move_x = raw_payload.slice(0, stride).to_float32_array()
	rec._p1_move_z = raw_payload.slice(stride, stride * 2).to_float32_array()
	rec._p1_rel_dir = raw_payload.slice(stride * 2, stride * 3).to_int32_array()
	rec._p1_buttons = raw_payload.slice(stride * 3, stride * 4).to_int32_array()
	rec._p2_move_x = raw_payload.slice(stride * 4, stride * 5).to_float32_array()
	rec._p2_move_z = raw_payload.slice(stride * 5, stride * 6).to_float32_array()
	rec._p2_rel_dir = raw_payload.slice(stride * 6, stride * 7).to_int32_array()
	rec._p2_buttons = raw_payload.slice(stride * 7, stride * 8).to_int32_array()
	rec._capacity = frame_count

	rec._round_start_frames.clear()
	var rsf: Variant = header.get("round_start_frames", [])
	if rsf is Array:
		for item: Variant in rsf as Array:
			rec._round_start_frames.append(clampi(int(item), 0, frame_count))
	rec._round_p1_scores.clear()
	var rp1: Variant = header.get("round_p1_scores", [])
	if rp1 is Array:
		for item: Variant in rp1 as Array:
			rec._round_p1_scores.append(maxi(0, int(item)))
	rec._round_p2_scores.clear()
	var rp2: Variant = header.get("round_p2_scores", [])
	if rp2 is Array:
		for item: Variant in rp2 as Array:
			rec._round_p2_scores.append(maxi(0, int(item)))
	return rec
