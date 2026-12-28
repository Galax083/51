class_name TrainingDummyRecorder
extends RefCounted

## Buffer frame-accurate a singolo slot per Record / Playback del Dummy
## nella Stanza dell'Allenamento 04.
## Usa PackedFloat32Array e PackedInt32Array per garantire zero allocazioni
## per-frame durante la riproduzione a 60 FPS.

const STATE_IDLE: String = "idle"
const STATE_RECORDING: String = "recording"
const STATE_PLAYING: String = "playing"

const MAX_RECORD_FRAMES: int = 600  # 10 secondi a 60 FPS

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

# Campi scalari zero-allocation popolati da step_playback()
var cur_move_x: float = 0.0
var cur_move_z: float = 0.0
var cur_rel_dir: int = REL_NEUTRAL
var cur_buttons: int = BTN_NONE

var _move_x: PackedFloat32Array = PackedFloat32Array()
var _move_z: PackedFloat32Array = PackedFloat32Array()
var _rel_dir: PackedInt32Array = PackedInt32Array()
var _buttons: PackedInt32Array = PackedInt32Array()
var _playback_index: int = 0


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


func start_recording() -> void:
	_move_x.clear()
	_move_z.clear()
	_rel_dir.clear()
	_buttons.clear()
	_playback_index = 0
	_reset_current_frame()
	state = STATE_RECORDING


func stop_recording() -> int:
	if state == STATE_RECORDING:
		state = STATE_IDLE
	_playback_index = 0
	_reset_current_frame()
	return _buttons.size()


func push_frame(move_x: float, move_z: float, rel_dir_code: int, buttons_mask: int) -> bool:
	if state != STATE_RECORDING:
		return false
	if _buttons.size() >= MAX_RECORD_FRAMES:
		stop_recording()
		return false
	_move_x.append(move_x)
	_move_z.append(move_z)
	_rel_dir.append(rel_dir_code)
	_buttons.append(buttons_mask)
	return true


func start_playback(loop: bool = true) -> bool:
	if _buttons.is_empty():
		state = STATE_IDLE
		return false
	loop_enabled = loop
	_playback_index = 0
	_reset_current_frame()
	state = STATE_PLAYING
	return true


func stop_playback() -> void:
	if state == STATE_PLAYING:
		state = STATE_IDLE
	_playback_index = 0
	_reset_current_frame()


func reset_playback() -> void:
	_playback_index = 0
	_reset_current_frame()


func clear() -> void:
	state = STATE_IDLE
	_move_x.clear()
	_move_z.clear()
	_rel_dir.clear()
	_buttons.clear()
	_playback_index = 0
	_reset_current_frame()


func has_recording() -> bool:
	return not _buttons.is_empty()


func is_recording() -> bool:
	return state == STATE_RECORDING


func is_playing() -> bool:
	return state == STATE_PLAYING


func get_frame_count() -> int:
	return _buttons.size()


func get_playback_index() -> int:
	return _playback_index


func step_playback() -> bool:
	if state != STATE_PLAYING or _buttons.is_empty():
		_reset_current_frame()
		return false
	if _playback_index >= _buttons.size():
		if loop_enabled:
			_playback_index = 0
		else:
			stop_playback()
			return false
	cur_move_x = _move_x[_playback_index]
	cur_move_z = _move_z[_playback_index]
	cur_rel_dir = _rel_dir[_playback_index]
	cur_buttons = _buttons[_playback_index]
	_playback_index += 1
	if _playback_index >= _buttons.size() and not loop_enabled:
		state = STATE_IDLE
		_playback_index = 0
	return true


func _reset_current_frame() -> void:
	cur_move_x = 0.0
	cur_move_z = 0.0
	cur_rel_dir = REL_NEUTRAL
	cur_buttons = BTN_NONE
