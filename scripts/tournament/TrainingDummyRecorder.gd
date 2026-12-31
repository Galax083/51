class_name TrainingDummyRecorder
extends RefCounted

## Buffer frame-accurate multi-slot (8 slot pre-allocati) per Record / Playback
## e Reversal Bank del Dummy nella Stanza dell'Allenamento 04.
## Usa PackedFloat32Array e PackedInt32Array flat pre-allocati per garantire
## zero allocazioni heap per-frame durante registrazione, playback e reversal a 60 FPS.

const STATE_IDLE: String = "idle"
const STATE_RECORDING: String = "recording"
const STATE_PLAYING: String = "playing"

const SLOT_COUNT: int = 8
const MAX_RECORD_FRAMES: int = 600  # 10 secondi a 60 FPS per slot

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

const REL_NEUTRAL: int = 0
const REL_UP: int = 1
const REL_DOWN: int = 2

var state: String = STATE_IDLE
var loop_enabled: bool = true
var active_slot: int = 0
var playing_slot: int = 0
var random_slot_enabled: bool = false

# Campi scalari zero-allocation popolati da step_playback()
var cur_move_x: float = 0.0
var cur_move_z: float = 0.0
var cur_rel_dir: int = REL_NEUTRAL
var cur_buttons: int = BTN_NONE

# Buffer flat pre-allocati: SLOT_COUNT * MAX_RECORD_FRAMES elementi
var _move_x: PackedFloat32Array = PackedFloat32Array()
var _move_z: PackedFloat32Array = PackedFloat32Array()
var _rel_dir: PackedInt32Array = PackedInt32Array()
var _buttons: PackedInt32Array = PackedInt32Array()
var _slot_lengths: PackedInt32Array = PackedInt32Array()
var _slot_enabled: PackedInt32Array = PackedInt32Array()
var _rng_candidates: PackedInt32Array = PackedInt32Array()

var _playback_index: int = 0
var _playback_base: int = 0
var _playback_length: int = 0
var _record_base: int = 0
var _record_length: int = 0


func _init() -> void:
	var total_frames: int = SLOT_COUNT * MAX_RECORD_FRAMES
	_move_x.resize(total_frames)
	_move_z.resize(total_frames)
	_rel_dir.resize(total_frames)
	_buttons.resize(total_frames)
	_slot_lengths.resize(SLOT_COUNT)
	_slot_enabled.resize(SLOT_COUNT)
	_rng_candidates.resize(SLOT_COUNT)
	for i: int in range(SLOT_COUNT):
		_slot_lengths[i] = 0
		_slot_enabled[i] = 1
		_rng_candidates[i] = 0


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


func set_active_slot(slot_idx: int) -> int:
	var clamped: int = clampi(slot_idx, 0, SLOT_COUNT - 1)
	if state == STATE_RECORDING:
		stop_recording()
	elif state == STATE_PLAYING:
		stop_playback()
	active_slot = clamped
	return active_slot


func get_active_slot() -> int:
	return active_slot


func get_playing_slot() -> int:
	return playing_slot


func set_slot_enabled(slot_idx: int, enabled: bool) -> void:
	var clamped: int = clampi(slot_idx, 0, SLOT_COUNT - 1)
	_slot_enabled[clamped] = 1 if enabled else 0


func is_slot_enabled(slot_idx: int) -> bool:
	var clamped: int = clampi(slot_idx, 0, SLOT_COUNT - 1)
	return _slot_enabled[clamped] != 0


func set_random_slot_enabled(enabled: bool) -> void:
	random_slot_enabled = enabled


func is_random_slot_enabled() -> bool:
	return random_slot_enabled


func start_recording() -> void:
	_record_base = active_slot * MAX_RECORD_FRAMES
	_record_length = 0
	_slot_lengths[active_slot] = 0
	_slot_enabled[active_slot] = 1
	_playback_index = 0
	_playback_base = _record_base
	_playback_length = 0
	_reset_current_frame()
	state = STATE_RECORDING


func stop_recording() -> int:
	if state == STATE_RECORDING:
		_slot_lengths[active_slot] = _record_length
		state = STATE_IDLE
	_playback_index = 0
	_reset_current_frame()
	return _slot_lengths[active_slot]


func push_frame(move_x: float, move_z: float, rel_dir_code: int, buttons_mask: int) -> bool:
	if state != STATE_RECORDING:
		return false
	if _record_length >= MAX_RECORD_FRAMES:
		stop_recording()
		return false
	var write_idx: int = _record_base + _record_length
	_move_x[write_idx] = move_x
	_move_z[write_idx] = move_z
	_rel_dir[write_idx] = rel_dir_code
	_buttons[write_idx] = buttons_mask
	_record_length += 1
	_slot_lengths[active_slot] = _record_length
	return true


func _pick_playback_slot() -> int:
	if random_slot_enabled:
		var cand_count: int = 0
		for i: int in range(SLOT_COUNT):
			if _slot_enabled[i] != 0 and _slot_lengths[i] > 0:
				_rng_candidates[cand_count] = i
				cand_count += 1
		if cand_count == 0:
			return -1
		return _rng_candidates[randi() % cand_count]
	if _slot_enabled[active_slot] != 0 and _slot_lengths[active_slot] > 0:
		return active_slot
	return -1


func start_playback(loop: bool = true) -> bool:
	var chosen: int = _pick_playback_slot()
	if chosen < 0:
		state = STATE_IDLE
		_playback_length = 0
		return false
	return start_playback_slot(chosen, loop)


func start_playback_slot(slot_idx: int, loop: bool = false) -> bool:
	var target: int = clampi(slot_idx, 0, SLOT_COUNT - 1)
	if _slot_enabled[target] == 0 or _slot_lengths[target] <= 0:
		state = STATE_IDLE
		_playback_length = 0
		return false
	playing_slot = target
	_playback_base = target * MAX_RECORD_FRAMES
	_playback_length = _slot_lengths[target]
	loop_enabled = loop
	_playback_index = 0
	_reset_current_frame()
	state = STATE_PLAYING
	return true


func export_slot_data(slot_idx: int) -> Dictionary:
	var target: int = clampi(slot_idx, 0, SLOT_COUNT - 1)
	var count: int = _slot_lengths[target]
	var base: int = target * MAX_RECORD_FRAMES
	var mx: Array[float] = []
	var mz: Array[float] = []
	var rd: Array[int] = []
	var bt: Array[int] = []
	for i: int in range(count):
		var idx: int = base + i
		mx.append(_move_x[idx])
		mz.append(_move_z[idx])
		rd.append(_rel_dir[idx])
		bt.append(_buttons[idx])
	return {
		"slot": target,
		"enabled": _slot_enabled[target] != 0,
		"move_x": mx,
		"move_z": mz,
		"rel_dir": rd,
		"buttons": bt,
	}


func import_slot_data(slot_idx: int, data: Dictionary) -> bool:
	var target: int = clampi(slot_idx, 0, SLOT_COUNT - 1)
	clear_slot(target)
	if data.is_empty():
		return false
	_slot_enabled[target] = 1 if bool(data.get("enabled", true)) else 0
	var raw_mx: Variant = data.get("move_x", [])
	var raw_mz: Variant = data.get("move_z", [])
	var raw_rd: Variant = data.get("rel_dir", [])
	var raw_bt: Variant = data.get("buttons", [])
	if not (raw_mx is Array) or not (raw_mz is Array) or not (raw_rd is Array) or not (raw_bt is Array):
		return false
	var mx_arr: Array = raw_mx as Array
	var mz_arr: Array = raw_mz as Array
	var rd_arr: Array = raw_rd as Array
	var bt_arr: Array = raw_bt as Array
	var count: int = mini(
		MAX_RECORD_FRAMES, mini(mini(mx_arr.size(), mz_arr.size()), mini(rd_arr.size(), bt_arr.size()))
	)
	var base: int = target * MAX_RECORD_FRAMES
	for i: int in range(count):
		var idx: int = base + i
		var fx: float = float(mx_arr[i])
		var fz: float = float(mz_arr[i])
		_move_x[idx] = clampf(0.0 if (is_nan(fx) or is_inf(fx)) else fx, -1.0, 1.0)
		_move_z[idx] = clampf(0.0 if (is_nan(fz) or is_inf(fz)) else fz, -1.0, 1.0)
		_rel_dir[idx] = clampi(int(rd_arr[i]), REL_NEUTRAL, REL_DOWN)
		_buttons[idx] = int(bt_arr[i])
	_slot_lengths[target] = count
	return true


func export_all_slots() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for i: int in range(SLOT_COUNT):
		if _slot_lengths[i] > 0 or _slot_enabled[i] == 0:
			out.append(export_slot_data(i))
	return out


func import_all_slots(slots_data: Array) -> void:
	clear()
	for entry: Variant in slots_data:
		if not (entry is Dictionary):
			continue
		var d: Dictionary = entry as Dictionary
		var s_idx: int = int(d.get("slot", -1))
		if s_idx >= 0 and s_idx < SLOT_COUNT:
			import_slot_data(s_idx, d)


func stop_playback() -> void:
	if state == STATE_PLAYING:
		state = STATE_IDLE
	_playback_index = 0
	_reset_current_frame()


func reset_playback() -> void:
	_playback_index = 0
	_reset_current_frame()


func clear_slot(slot_idx: int = -1) -> void:
	var target: int = active_slot if slot_idx < 0 else clampi(slot_idx, 0, SLOT_COUNT - 1)
	if state == STATE_RECORDING and target == active_slot:
		state = STATE_IDLE
		_record_length = 0
	if state == STATE_PLAYING and target == playing_slot:
		state = STATE_IDLE
		_playback_index = 0
		_playback_length = 0
	_slot_lengths[target] = 0
	_reset_current_frame()


func clear() -> void:
	state = STATE_IDLE
	for i: int in range(SLOT_COUNT):
		_slot_lengths[i] = 0
		_slot_enabled[i] = 1
	_record_length = 0
	_playback_index = 0
	_playback_length = 0
	_reset_current_frame()


func has_slot_recording(slot_idx: int = -1) -> bool:
	var target: int = active_slot if slot_idx < 0 else clampi(slot_idx, 0, SLOT_COUNT - 1)
	return _slot_lengths[target] > 0


func has_any_enabled_recording() -> bool:
	for i: int in range(SLOT_COUNT):
		if _slot_enabled[i] != 0 and _slot_lengths[i] > 0:
			return true
	return false


func has_recording() -> bool:
	if random_slot_enabled:
		return has_any_enabled_recording()
	return _slot_enabled[active_slot] != 0 and _slot_lengths[active_slot] > 0


func is_recording() -> bool:
	return state == STATE_RECORDING


func is_playing() -> bool:
	return state == STATE_PLAYING


func get_slot_frame_count(slot_idx: int = -1) -> int:
	var target: int = active_slot if slot_idx < 0 else clampi(slot_idx, 0, SLOT_COUNT - 1)
	return _slot_lengths[target]


func get_frame_count() -> int:
	if state == STATE_PLAYING:
		return _playback_length
	return _slot_lengths[active_slot]


func get_playback_index() -> int:
	return _playback_index


func step_playback() -> bool:
	if state != STATE_PLAYING or _playback_length <= 0:
		_reset_current_frame()
		return false
	if _playback_index >= _playback_length:
		if loop_enabled:
			_playback_index = 0
		else:
			stop_playback()
			return false
	var read_idx: int = _playback_base + _playback_index
	cur_move_x = _move_x[read_idx]
	cur_move_z = _move_z[read_idx]
	cur_rel_dir = _rel_dir[read_idx]
	cur_buttons = _buttons[read_idx]
	_playback_index += 1
	if _playback_index >= _playback_length and not loop_enabled:
		state = STATE_IDLE
		_playback_index = 0
	return true


func _reset_current_frame() -> void:
	cur_move_x = 0.0
	cur_move_z = 0.0
	cur_rel_dir = REL_NEUTRAL
	cur_buttons = BTN_NONE
