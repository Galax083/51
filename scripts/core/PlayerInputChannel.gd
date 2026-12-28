class_name PlayerInputChannel
extends RefCounted

## Canale di input isolato per singolo giocatore (1P / 2P locale).
## Supporta 5 profili: default_1p, kbm_only, shared_kb_p1, shared_kb_p2, joypad_slot.
## Zero allocazioni in loop critici (_process / _physics_process) e zero mutazioni a InputMap.

const PROFILE_DEFAULT_1P := "default_1p"
const PROFILE_KBM_ONLY := "kbm_only"
const PROFILE_SHARED_KB_P1 := "shared_kb_p1"
const PROFILE_SHARED_KB_P2 := "shared_kb_p2"
const PROFILE_JOYPAD_SLOT := "joypad_slot"

const TRIGGER_PRESS_THRESHOLD := 0.50
const TRIGGER_RELEASE_THRESHOLD := 0.35

# Layout fisico disgiunto Shared Keyboard — Giocatore 1 (lato sinistro tastiera)
const SHARED_P1_MOVE_LEFT: Key = KEY_A
const SHARED_P1_MOVE_RIGHT: Key = KEY_D
const SHARED_P1_MOVE_UP: Key = KEY_W
const SHARED_P1_MOVE_DOWN: Key = KEY_S
const SHARED_P1_LIGHT: Key = KEY_F
const SHARED_P1_HEAVY: Key = KEY_G
const SHARED_P1_SPECIAL: Key = KEY_E
const SHARED_P1_SUBSTITUTION: Key = KEY_R
const SHARED_P1_BLOCK: Key = KEY_Q
const SHARED_P1_JUMP: Key = KEY_SPACE
const SHARED_P1_DASH: Key = KEY_SHIFT
const SHARED_P1_GRAB: Key = KEY_C
const SHARED_P1_TRANSFORM: Key = KEY_X

# Layout fisico disgiunto Shared Keyboard — Giocatore 2 (frecce + lato destro / numpad)
# Zero sovrapposizioni con SHARED_P1_* e con KEY_SHIFT o preset keyboard_only di P1.
const SHARED_P2_MOVE_LEFT: Key = KEY_LEFT
const SHARED_P2_MOVE_RIGHT: Key = KEY_RIGHT
const SHARED_P2_MOVE_UP: Key = KEY_UP
const SHARED_P2_MOVE_DOWN: Key = KEY_DOWN
const SHARED_P2_LIGHT_PRIMARY: Key = KEY_J
const SHARED_P2_LIGHT_ALT: Key = KEY_KP_1
const SHARED_P2_HEAVY_PRIMARY: Key = KEY_K
const SHARED_P2_HEAVY_ALT: Key = KEY_KP_2
const SHARED_P2_SPECIAL_PRIMARY: Key = KEY_L
const SHARED_P2_SPECIAL_ALT: Key = KEY_KP_3
const SHARED_P2_SUB_PRIMARY: Key = KEY_O
const SHARED_P2_SUB_ALT: Key = KEY_KP_4
const SHARED_P2_BLOCK_PRIMARY: Key = KEY_U
const SHARED_P2_BLOCK_ALT: Key = KEY_KP_0
const SHARED_P2_JUMP_PRIMARY: Key = KEY_ENTER
const SHARED_P2_JUMP_ALT: Key = KEY_KP_ENTER
const SHARED_P2_DASH_PRIMARY: Key = KEY_P
const SHARED_P2_DASH_ALT: Key = KEY_KP_5
const SHARED_P2_GRAB_PRIMARY: Key = KEY_I
const SHARED_P2_GRAB_ALT: Key = KEY_KP_6
const SHARED_P2_TRANSFORM_PRIMARY: Key = KEY_M
const SHARED_P2_TRANSFORM_ALT: Key = KEY_KP_7

var player_slot: int = 1
var profile: String = PROFILE_DEFAULT_1P
var joypad_slot_index: int = -1
var joy_device_id: int = -1
var stick_deadzone: float = 0.25

# Cache binding KBM (solo InputEventKey / InputEventMouseButton) per kbm_only senza allocazioni in _physics_process
var _kbm_move_left_keys: Array[Key] = [KEY_A, KEY_LEFT]
var _kbm_move_right_keys: Array[Key] = [KEY_D, KEY_RIGHT]
var _kbm_move_up_keys: Array[Key] = [KEY_W, KEY_UP]
var _kbm_move_down_keys: Array[Key] = [KEY_S, KEY_DOWN]
var _kbm_block_keys: Array[Key] = [KEY_Q]
var _kbm_block_mouse: Array[MouseButton] = []

# Stato edge-triggered per azioni pollate in _process_player_input e trigger analogici
var _queued_jump: bool = false
var _queued_dash: bool = false
var _queued_transform: bool = false
var _queued_grab: bool = false
var _trigger_left_down: bool = false
var _trigger_right_down: bool = false
var _trigger_right_just_pressed: bool = false


func configure(
	slot: int, channel_profile: String, pad_slot_idx: int = -1, device_id: int = -1, deadzone: float = 0.25
) -> void:
	player_slot = clampi(slot, 1, 2)
	profile = channel_profile
	joypad_slot_index = pad_slot_idx
	joy_device_id = device_id
	stick_deadzone = clampf(deadzone, 0.10, 0.50)
	reset_latched_inputs()
	if profile == PROFILE_KBM_ONLY:
		refresh_kbm_cache()


func configure_from_scheme(slot: int, scheme: String, device_id: int = -1, deadzone: float = 0.25) -> void:
	match scheme:
		"kbm_only":
			configure(slot, PROFILE_KBM_ONLY, -1, -1, deadzone)
		"kb_shared_p1", "shared_kb_p1":
			configure(slot, PROFILE_SHARED_KB_P1, -1, -1, deadzone)
		"kb_shared_p2", "shared_kb_p2":
			configure(slot, PROFILE_SHARED_KB_P2, -1, -1, deadzone)
		"pad_0":
			configure(slot, PROFILE_JOYPAD_SLOT, 0, device_id, deadzone)
		"pad_1":
			configure(slot, PROFILE_JOYPAD_SLOT, 1, device_id, deadzone)
		"joypad_slot":
			configure(slot, PROFILE_JOYPAD_SLOT, maxi(0, slot - 1), device_id, deadzone)
		_:
			configure(slot, PROFILE_DEFAULT_1P, -1, -1, deadzone)


func reset_latched_inputs() -> void:
	_queued_jump = false
	_queued_dash = false
	_queued_transform = false
	_queued_grab = false
	_trigger_left_down = false
	_trigger_right_down = false
	_trigger_right_just_pressed = false


func refresh_kbm_cache() -> void:
	_kbm_move_left_keys = _extract_action_keys("move_left", [KEY_A, KEY_LEFT])
	_kbm_move_right_keys = _extract_action_keys("move_right", [KEY_D, KEY_RIGHT])
	_kbm_move_up_keys = _extract_action_keys("move_forward", [KEY_W, KEY_UP])
	_kbm_move_down_keys = _extract_action_keys("move_back", [KEY_S, KEY_DOWN])
	_kbm_block_keys.clear()
	_kbm_block_mouse.clear()
	if InputMap.has_action("block"):
		for ev: InputEvent in InputMap.action_get_events("block"):
			if ev is InputEventKey:
				var ke := ev as InputEventKey
				var code: Key = ke.physical_keycode if ke.physical_keycode != 0 else ke.keycode
				if code != 0 and not _kbm_block_keys.has(code):
					_kbm_block_keys.append(code)
			elif ev is InputEventMouseButton:
				var mb := ev as InputEventMouseButton
				if mb.button_index != 0 and not _kbm_block_mouse.has(mb.button_index):
					_kbm_block_mouse.append(mb.button_index)
	if _kbm_block_keys.is_empty() and _kbm_block_mouse.is_empty():
		_kbm_block_keys.append(KEY_Q)


func _extract_action_keys(action_name: String, fallback: Array[Key]) -> Array[Key]:
	var out: Array[Key] = []
	if InputMap.has_action(action_name):
		for ev: InputEvent in InputMap.action_get_events(action_name):
			if ev is InputEventKey:
				var ke := ev as InputEventKey
				var code: Key = ke.physical_keycode if ke.physical_keycode != 0 else ke.keycode
				if code != 0 and not out.has(code):
					out.append(code)
	if out.is_empty():
		for k: Key in fallback:
			out.append(k)
	return out


func _is_any_physical_key_pressed(keys: Array[Key]) -> bool:
	for i in range(keys.size()):
		if Input.is_physical_key_pressed(keys[i]):
			return true
	return false


func _is_any_mouse_button_pressed(buttons: Array[MouseButton]) -> bool:
	for i in range(buttons.size()):
		if Input.is_mouse_button_pressed(buttons[i]):
			return true
	return false


func _is_kbm_event(event: InputEvent) -> bool:
	return event is InputEventKey or event is InputEventMouseButton


func get_move_vector_2d() -> Vector2:
	match profile:
		PROFILE_KBM_ONLY:
			var mx: float = (
				(1.0 if _is_any_physical_key_pressed(_kbm_move_right_keys) else 0.0)
				- (1.0 if _is_any_physical_key_pressed(_kbm_move_left_keys) else 0.0)
			)
			var my: float = (
				(1.0 if _is_any_physical_key_pressed(_kbm_move_down_keys) else 0.0)
				- (1.0 if _is_any_physical_key_pressed(_kbm_move_up_keys) else 0.0)
			)
			return Vector2(mx, my).limit_length(1.0)
		PROFILE_SHARED_KB_P1:
			var mx: float = (
				(1.0 if Input.is_physical_key_pressed(SHARED_P1_MOVE_RIGHT) else 0.0)
				- (1.0 if Input.is_physical_key_pressed(SHARED_P1_MOVE_LEFT) else 0.0)
			)
			var my: float = (
				(1.0 if Input.is_physical_key_pressed(SHARED_P1_MOVE_DOWN) else 0.0)
				- (1.0 if Input.is_physical_key_pressed(SHARED_P1_MOVE_UP) else 0.0)
			)
			return Vector2(mx, my).limit_length(1.0)
		PROFILE_SHARED_KB_P2:
			var mx: float = (
				(1.0 if Input.is_physical_key_pressed(SHARED_P2_MOVE_RIGHT) else 0.0)
				- (1.0 if Input.is_physical_key_pressed(SHARED_P2_MOVE_LEFT) else 0.0)
			)
			var my: float = (
				(1.0 if Input.is_physical_key_pressed(SHARED_P2_MOVE_DOWN) else 0.0)
				- (1.0 if Input.is_physical_key_pressed(SHARED_P2_MOVE_UP) else 0.0)
			)
			return Vector2(mx, my).limit_length(1.0)
		PROFILE_JOYPAD_SLOT:
			if joy_device_id < 0:
				return Vector2.ZERO
			var v := Vector2(
				Input.get_joy_axis(joy_device_id, JOY_AXIS_LEFT_X), Input.get_joy_axis(joy_device_id, JOY_AXIS_LEFT_Y)
			)
			if v.length() < stick_deadzone:
				return Vector2.ZERO
			return v.limit_length(1.0)
		_:
			return Input.get_vector("move_left", "move_right", "move_forward", "move_back", stick_deadzone)


func is_block_pressed() -> bool:
	match profile:
		PROFILE_KBM_ONLY:
			return _is_any_physical_key_pressed(_kbm_block_keys) or _is_any_mouse_button_pressed(_kbm_block_mouse)
		PROFILE_SHARED_KB_P1:
			return Input.is_physical_key_pressed(SHARED_P1_BLOCK)
		PROFILE_SHARED_KB_P2:
			return (
				Input.is_physical_key_pressed(SHARED_P2_BLOCK_PRIMARY)
				or Input.is_physical_key_pressed(SHARED_P2_BLOCK_ALT)
			)
		PROFILE_JOYPAD_SLOT:
			if joy_device_id < 0:
				return false
			return Input.is_joy_button_pressed(joy_device_id, JOY_BUTTON_LEFT_SHOULDER)
		_:
			return Input.is_action_pressed("block")


func record_event(event: InputEvent) -> void:
	_trigger_right_just_pressed = false
	if event == null:
		return
	match profile:
		PROFILE_DEFAULT_1P:
			return
		PROFILE_KBM_ONLY:
			if not _is_kbm_event(event):
				return
			if event.is_action_pressed("jump"):
				_queued_jump = true
			if event.is_action_pressed("dash_step"):
				_queued_dash = true
			if event.is_action_pressed("transform_form"):
				_queued_transform = true
			if event.is_action_pressed("grab_move"):
				_queued_grab = true
		PROFILE_SHARED_KB_P1:
			if not (event is InputEventKey):
				return
			var ke := event as InputEventKey
			if not ke.pressed or ke.echo:
				return
			match ke.physical_keycode:
				SHARED_P1_JUMP:
					_queued_jump = true
				SHARED_P1_DASH:
					_queued_dash = true
				SHARED_P1_TRANSFORM:
					_queued_transform = true
				SHARED_P1_GRAB:
					_queued_grab = true
		PROFILE_SHARED_KB_P2:
			if not (event is InputEventKey):
				return
			var ke := event as InputEventKey
			if not ke.pressed or ke.echo:
				return
			match ke.physical_keycode:
				SHARED_P2_JUMP_PRIMARY, SHARED_P2_JUMP_ALT:
					_queued_jump = true
				SHARED_P2_DASH_PRIMARY, SHARED_P2_DASH_ALT:
					_queued_dash = true
				SHARED_P2_TRANSFORM_PRIMARY, SHARED_P2_TRANSFORM_ALT:
					_queued_transform = true
				SHARED_P2_GRAB_PRIMARY, SHARED_P2_GRAB_ALT:
					_queued_grab = true
		PROFILE_JOYPAD_SLOT:
			if joy_device_id < 0:
				return
			if event is InputEventJoypadButton:
				var jb := event as InputEventJoypadButton
				if jb.device != joy_device_id or not jb.pressed:
					return
				match jb.button_index:
					JOY_BUTTON_A:
						_queued_jump = true
					JOY_BUTTON_LEFT_STICK:
						_queued_dash = true
					JOY_BUTTON_RIGHT_STICK:
						_queued_grab = true
			elif event is InputEventJoypadMotion:
				var jm := event as InputEventJoypadMotion
				if jm.device != joy_device_id:
					return
				if jm.axis == JOY_AXIS_TRIGGER_LEFT:
					if jm.axis_value >= TRIGGER_PRESS_THRESHOLD and not _trigger_left_down:
						_trigger_left_down = true
						_queued_transform = true
					elif jm.axis_value < TRIGGER_RELEASE_THRESHOLD:
						_trigger_left_down = false
				elif jm.axis == JOY_AXIS_TRIGGER_RIGHT:
					if jm.axis_value >= TRIGGER_PRESS_THRESHOLD and not _trigger_right_down:
						_trigger_right_down = true
						_trigger_right_just_pressed = true
					elif jm.axis_value < TRIGGER_RELEASE_THRESHOLD:
						_trigger_right_down = false


func consume_jump_just_pressed() -> bool:
	if profile == PROFILE_DEFAULT_1P:
		return Input.is_action_just_pressed("jump")
	var v: bool = _queued_jump
	_queued_jump = false
	return v


func consume_dash_just_pressed() -> bool:
	if profile == PROFILE_DEFAULT_1P:
		return Input.is_action_just_pressed("dash_step")
	var v: bool = _queued_dash
	_queued_dash = false
	return v


func consume_transform_just_pressed() -> bool:
	if profile == PROFILE_DEFAULT_1P:
		return Input.is_action_just_pressed("transform_form")
	var v: bool = _queued_transform
	_queued_transform = false
	return v


func consume_grab_just_pressed() -> bool:
	if profile == PROFILE_DEFAULT_1P:
		return Input.is_action_just_pressed("grab_move")
	var v: bool = _queued_grab
	_queued_grab = false
	return v


func is_event_substitution_pressed(event: InputEvent) -> bool:
	if event == null:
		return false
	match profile:
		PROFILE_DEFAULT_1P:
			return event.is_action_pressed("substitution") or event.is_action_pressed("atk_3")
		PROFILE_KBM_ONLY:
			if not _is_kbm_event(event):
				return false
			return event.is_action_pressed("substitution") or event.is_action_pressed("atk_3")
		PROFILE_SHARED_KB_P1:
			if not (event is InputEventKey):
				return false
			var ke := event as InputEventKey
			return ke.pressed and not ke.echo and ke.physical_keycode == SHARED_P1_SUBSTITUTION
		PROFILE_SHARED_KB_P2:
			if not (event is InputEventKey):
				return false
			var ke := event as InputEventKey
			return (
				ke.pressed
				and not ke.echo
				and (ke.physical_keycode == SHARED_P2_SUB_PRIMARY or ke.physical_keycode == SHARED_P2_SUB_ALT)
			)
		PROFILE_JOYPAD_SLOT:
			if joy_device_id < 0 or not (event is InputEventJoypadButton):
				return false
			var jb := event as InputEventJoypadButton
			return jb.device == joy_device_id and jb.pressed and jb.button_index == JOY_BUTTON_B
	return false


func is_event_light_pressed(event: InputEvent) -> bool:
	if event == null:
		return false
	match profile:
		PROFILE_DEFAULT_1P:
			return event.is_action_pressed("attack_light") or event.is_action_pressed("atk_1")
		PROFILE_KBM_ONLY:
			if not _is_kbm_event(event):
				return false
			return event.is_action_pressed("attack_light") or event.is_action_pressed("atk_1")
		PROFILE_SHARED_KB_P1:
			if not (event is InputEventKey):
				return false
			var ke := event as InputEventKey
			return ke.pressed and not ke.echo and ke.physical_keycode == SHARED_P1_LIGHT
		PROFILE_SHARED_KB_P2:
			if not (event is InputEventKey):
				return false
			var ke := event as InputEventKey
			return (
				ke.pressed
				and not ke.echo
				and (ke.physical_keycode == SHARED_P2_LIGHT_PRIMARY or ke.physical_keycode == SHARED_P2_LIGHT_ALT)
			)
		PROFILE_JOYPAD_SLOT:
			if joy_device_id < 0 or not (event is InputEventJoypadButton):
				return false
			var jb := event as InputEventJoypadButton
			return jb.device == joy_device_id and jb.pressed and jb.button_index == JOY_BUTTON_X
	return false


func is_event_heavy_pressed(event: InputEvent) -> bool:
	if event == null:
		return false
	match profile:
		PROFILE_DEFAULT_1P:
			return event.is_action_pressed("attack_heavy") or event.is_action_pressed("atk_2")
		PROFILE_KBM_ONLY:
			if not _is_kbm_event(event):
				return false
			return event.is_action_pressed("attack_heavy") or event.is_action_pressed("atk_2")
		PROFILE_SHARED_KB_P1:
			if not (event is InputEventKey):
				return false
			var ke := event as InputEventKey
			return ke.pressed and not ke.echo and ke.physical_keycode == SHARED_P1_HEAVY
		PROFILE_SHARED_KB_P2:
			if not (event is InputEventKey):
				return false
			var ke := event as InputEventKey
			return (
				ke.pressed
				and not ke.echo
				and (ke.physical_keycode == SHARED_P2_HEAVY_PRIMARY or ke.physical_keycode == SHARED_P2_HEAVY_ALT)
			)
		PROFILE_JOYPAD_SLOT:
			if joy_device_id < 0 or not (event is InputEventJoypadButton):
				return false
			var jb := event as InputEventJoypadButton
			return jb.device == joy_device_id and jb.pressed and jb.button_index == JOY_BUTTON_Y
	return false


func is_event_heavy_released(event: InputEvent) -> bool:
	if event == null:
		return false
	match profile:
		PROFILE_DEFAULT_1P:
			return event.is_action_released("attack_heavy") or event.is_action_released("atk_2")
		PROFILE_KBM_ONLY:
			if not _is_kbm_event(event):
				return false
			return event.is_action_released("attack_heavy") or event.is_action_released("atk_2")
		PROFILE_SHARED_KB_P1:
			if not (event is InputEventKey):
				return false
			var ke := event as InputEventKey
			return (not ke.pressed) and ke.physical_keycode == SHARED_P1_HEAVY
		PROFILE_SHARED_KB_P2:
			if not (event is InputEventKey):
				return false
			var ke := event as InputEventKey
			return (
				(not ke.pressed)
				and (ke.physical_keycode == SHARED_P2_HEAVY_PRIMARY or ke.physical_keycode == SHARED_P2_HEAVY_ALT)
			)
		PROFILE_JOYPAD_SLOT:
			if joy_device_id < 0 or not (event is InputEventJoypadButton):
				return false
			var jb := event as InputEventJoypadButton
			return jb.device == joy_device_id and (not jb.pressed) and jb.button_index == JOY_BUTTON_Y
	return false


func is_event_special_pressed(event: InputEvent) -> bool:
	if event == null:
		return false
	match profile:
		PROFILE_DEFAULT_1P:
			return (
				event.is_action_pressed("special_move")
				or event.is_action_pressed("jankie_link")
				or event.is_action_pressed("atk_4")
			)
		PROFILE_KBM_ONLY:
			if not _is_kbm_event(event):
				return false
			return (
				event.is_action_pressed("special_move")
				or event.is_action_pressed("jankie_link")
				or event.is_action_pressed("atk_4")
			)
		PROFILE_SHARED_KB_P1:
			if not (event is InputEventKey):
				return false
			var ke := event as InputEventKey
			return ke.pressed and not ke.echo and ke.physical_keycode == SHARED_P1_SPECIAL
		PROFILE_SHARED_KB_P2:
			if not (event is InputEventKey):
				return false
			var ke := event as InputEventKey
			return (
				ke.pressed
				and not ke.echo
				and (ke.physical_keycode == SHARED_P2_SPECIAL_PRIMARY or ke.physical_keycode == SHARED_P2_SPECIAL_ALT)
			)
		PROFILE_JOYPAD_SLOT:
			if joy_device_id < 0:
				return false
			if event is InputEventJoypadButton:
				var jb := event as InputEventJoypadButton
				return jb.device == joy_device_id and jb.pressed and jb.button_index == JOY_BUTTON_RIGHT_SHOULDER
			if event is InputEventJoypadMotion:
				var jm := event as InputEventJoypadMotion
				if jm.device == joy_device_id and jm.axis == JOY_AXIS_TRIGGER_RIGHT:
					return (
						_trigger_right_just_pressed
						or (not _trigger_right_down and jm.axis_value >= TRIGGER_PRESS_THRESHOLD)
					)
	return false
