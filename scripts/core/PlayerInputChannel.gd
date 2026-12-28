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
const _JOY_AXIS_SLOT_COUNT := 20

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

# Cache binding Joypad (InputEventJoypadButton / InputEventJoypadMotion) per joypad_slot senza allocazioni
var _joy_block_buttons: Array[JoyButton] = [JOY_BUTTON_LEFT_SHOULDER]
var _joy_block_axes: Array[JoyAxis] = []
var _joy_block_axis_signs: Array[float] = []
var _joy_jump_buttons: Array[JoyButton] = [JOY_BUTTON_A]
var _joy_jump_axes: Array[JoyAxis] = []
var _joy_jump_axis_signs: Array[float] = []
var _joy_dash_buttons: Array[JoyButton] = [JOY_BUTTON_LEFT_STICK]
var _joy_dash_axes: Array[JoyAxis] = []
var _joy_dash_axis_signs: Array[float] = []
var _joy_transform_buttons: Array[JoyButton] = []
var _joy_transform_axes: Array[JoyAxis] = [JOY_AXIS_TRIGGER_LEFT]
var _joy_transform_axis_signs: Array[float] = [1.0]
var _joy_grab_buttons: Array[JoyButton] = [JOY_BUTTON_RIGHT_STICK]
var _joy_grab_axes: Array[JoyAxis] = []
var _joy_grab_axis_signs: Array[float] = []
var _joy_sub_buttons: Array[JoyButton] = [JOY_BUTTON_B]
var _joy_sub_axes: Array[JoyAxis] = []
var _joy_sub_axis_signs: Array[float] = []
var _joy_light_buttons: Array[JoyButton] = [JOY_BUTTON_X]
var _joy_light_axes: Array[JoyAxis] = []
var _joy_light_axis_signs: Array[float] = []
var _joy_heavy_buttons: Array[JoyButton] = [JOY_BUTTON_Y]
var _joy_heavy_axes: Array[JoyAxis] = []
var _joy_heavy_axis_signs: Array[float] = []
var _joy_special_buttons: Array[JoyButton] = [JOY_BUTTON_RIGHT_SHOULDER]
var _joy_special_axes: Array[JoyAxis] = [JOY_AXIS_TRIGGER_RIGHT]
var _joy_special_axis_signs: Array[float] = [1.0]

# Stato edge-triggered per azioni pollate in _process_player_input e isteresi assi analogici
var _queued_jump: bool = false
var _queued_dash: bool = false
var _queued_transform: bool = false
var _queued_grab: bool = false
var _axis_down: Array[bool] = []
var _axis_just_pressed: Array[bool] = []
var _axis_just_released: Array[bool] = []


func _init() -> void:
	_axis_down.resize(_JOY_AXIS_SLOT_COUNT)
	_axis_just_pressed.resize(_JOY_AXIS_SLOT_COUNT)
	_axis_just_released.resize(_JOY_AXIS_SLOT_COUNT)
	_axis_down.fill(false)
	_axis_just_pressed.fill(false)
	_axis_just_released.fill(false)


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
	elif profile == PROFILE_JOYPAD_SLOT:
		refresh_joypad_cache()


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
	for i in range(_JOY_AXIS_SLOT_COUNT):
		_axis_down[i] = false
		_axis_just_pressed[i] = false
		_axis_just_released[i] = false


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


func refresh_joypad_cache() -> void:
	_extract_joy_action_bindings(
		["block"], [JOY_BUTTON_LEFT_SHOULDER], [], _joy_block_buttons, _joy_block_axes, _joy_block_axis_signs
	)
	_extract_joy_action_bindings(
		["jump"], [JOY_BUTTON_A], [], _joy_jump_buttons, _joy_jump_axes, _joy_jump_axis_signs
	)
	_extract_joy_action_bindings(
		["dash_step"], [JOY_BUTTON_LEFT_STICK], [], _joy_dash_buttons, _joy_dash_axes, _joy_dash_axis_signs
	)
	_extract_joy_action_bindings(
		["transform_form"],
		[],
		[JOY_AXIS_TRIGGER_LEFT],
		_joy_transform_buttons,
		_joy_transform_axes,
		_joy_transform_axis_signs
	)
	_extract_joy_action_bindings(
		["grab_move"], [JOY_BUTTON_RIGHT_STICK], [], _joy_grab_buttons, _joy_grab_axes, _joy_grab_axis_signs
	)
	_extract_joy_action_bindings(
		["substitution", "atk_3"], [JOY_BUTTON_B], [], _joy_sub_buttons, _joy_sub_axes, _joy_sub_axis_signs
	)
	_extract_joy_action_bindings(
		["attack_light", "atk_1", "ability"],
		[JOY_BUTTON_X],
		[],
		_joy_light_buttons,
		_joy_light_axes,
		_joy_light_axis_signs
	)
	_extract_joy_action_bindings(
		["attack_heavy", "atk_2"], [JOY_BUTTON_Y], [], _joy_heavy_buttons, _joy_heavy_axes, _joy_heavy_axis_signs
	)
	_extract_joy_action_bindings(
		["special_move", "atk_4", "jankie_link"],
		[JOY_BUTTON_RIGHT_SHOULDER],
		[JOY_AXIS_TRIGGER_RIGHT],
		_joy_special_buttons,
		_joy_special_axes,
		_joy_special_axis_signs
	)


func _extract_joy_action_bindings(
	action_names: Array[String],
	fallback_buttons: Array[JoyButton],
	fallback_axes: Array[JoyAxis],
	out_buttons: Array[JoyButton],
	out_axes: Array[JoyAxis],
	out_signs: Array[float]
) -> void:
	out_buttons.clear()
	out_axes.clear()
	out_signs.clear()
	var any_action_exists := false
	for act_name: String in action_names:
		if not InputMap.has_action(act_name):
			continue
		any_action_exists = true
		for ev: InputEvent in InputMap.action_get_events(act_name):
			if ev is InputEventJoypadButton:
				var jb := ev as InputEventJoypadButton
				if jb.button_index >= 0 and not out_buttons.has(jb.button_index):
					out_buttons.append(jb.button_index)
			elif ev is InputEventJoypadMotion:
				var jm := ev as InputEventJoypadMotion
				if jm.axis >= 0:
					var sign_val: float = -1.0 if jm.axis_value < 0.0 else 1.0
					if not _has_joy_axis_binding(out_axes, out_signs, jm.axis, sign_val):
						out_axes.append(jm.axis)
						out_signs.append(sign_val)
	if not any_action_exists:
		for btn: JoyButton in fallback_buttons:
			out_buttons.append(btn)
		for ax: JoyAxis in fallback_axes:
			out_axes.append(ax)
			out_signs.append(1.0)


func _has_joy_axis_binding(axes: Array[JoyAxis], signs: Array[float], axis: JoyAxis, sign_val: float) -> bool:
	for i in range(axes.size()):
		if axes[i] == axis and signs[i] == sign_val:
			return true
	return false


func _joy_axis_slot(axis: JoyAxis, sign_val: float) -> int:
	var idx: int = int(axis) * 2 + (1 if sign_val < 0.0 else 0)
	if idx < 0 or idx >= _JOY_AXIS_SLOT_COUNT:
		return -1
	return idx


func _has_joy_button(buttons: Array[JoyButton], btn: JoyButton) -> bool:
	for i in range(buttons.size()):
		if buttons[i] == btn:
			return true
	return false


func _is_any_joy_button_pressed(buttons: Array[JoyButton]) -> bool:
	for i in range(buttons.size()):
		if Input.is_joy_button_pressed(joy_device_id, buttons[i]):
			return true
	return false


func _is_any_joy_axis_held(axes: Array[JoyAxis], signs: Array[float]) -> bool:
	for i in range(axes.size()):
		var axis: JoyAxis = axes[i]
		var sign_val: float = signs[i]
		var slot: int = _joy_axis_slot(axis, sign_val)
		if slot >= 0 and _axis_down[slot]:
			return true
		var val: float = Input.get_joy_axis(joy_device_id, axis) * sign_val
		if val >= TRIGGER_PRESS_THRESHOLD:
			return true
	return false


func _matches_joy_event_pressed(
	event: InputEvent, buttons: Array[JoyButton], axes: Array[JoyAxis], signs: Array[float]
) -> bool:
	if joy_device_id < 0:
		return false
	if event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		return jb.device == joy_device_id and jb.pressed and _has_joy_button(buttons, jb.button_index)
	if event is InputEventJoypadMotion:
		var jm := event as InputEventJoypadMotion
		if jm.device != joy_device_id:
			return false
		for i in range(axes.size()):
			if axes[i] == jm.axis:
				var sign_val: float = signs[i]
				var slot: int = _joy_axis_slot(jm.axis, sign_val)
				var signed_val: float = jm.axis_value * sign_val
				if slot >= 0:
					if _axis_just_pressed[slot] or (not _axis_down[slot] and signed_val >= TRIGGER_PRESS_THRESHOLD):
						return true
				elif signed_val >= TRIGGER_PRESS_THRESHOLD:
					return true
	return false


func _matches_joy_event_released(
	event: InputEvent, buttons: Array[JoyButton], axes: Array[JoyAxis], signs: Array[float]
) -> bool:
	if joy_device_id < 0:
		return false
	if event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		return jb.device == joy_device_id and (not jb.pressed) and _has_joy_button(buttons, jb.button_index)
	if event is InputEventJoypadMotion:
		var jm := event as InputEventJoypadMotion
		if jm.device != joy_device_id:
			return false
		for i in range(axes.size()):
			if axes[i] == jm.axis:
				var sign_val: float = signs[i]
				var slot: int = _joy_axis_slot(jm.axis, sign_val)
				var signed_val: float = jm.axis_value * sign_val
				if slot >= 0:
					if _axis_just_released[slot] or (_axis_down[slot] and signed_val < TRIGGER_RELEASE_THRESHOLD):
						return true
				elif signed_val < TRIGGER_RELEASE_THRESHOLD:
					return true
	return false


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
			return (
				_is_any_joy_button_pressed(_joy_block_buttons)
				or _is_any_joy_axis_held(_joy_block_axes, _joy_block_axis_signs)
			)
		_:
			return Input.is_action_pressed("block")


func record_event(event: InputEvent) -> void:
	for i in range(_JOY_AXIS_SLOT_COUNT):
		_axis_just_pressed[i] = false
		_axis_just_released[i] = false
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
				if _has_joy_button(_joy_jump_buttons, jb.button_index):
					_queued_jump = true
				if _has_joy_button(_joy_dash_buttons, jb.button_index):
					_queued_dash = true
				if _has_joy_button(_joy_transform_buttons, jb.button_index):
					_queued_transform = true
				if _has_joy_button(_joy_grab_buttons, jb.button_index):
					_queued_grab = true
			elif event is InputEventJoypadMotion:
				var jm := event as InputEventJoypadMotion
				if jm.device != joy_device_id:
					return
				for dir_idx in range(2):
					var sign_val: float = 1.0 if dir_idx == 0 else -1.0
					var slot: int = _joy_axis_slot(jm.axis, sign_val)
					if slot < 0:
						continue
					var signed_val: float = jm.axis_value * sign_val
					if signed_val >= TRIGGER_PRESS_THRESHOLD and not _axis_down[slot]:
						_axis_down[slot] = true
						_axis_just_pressed[slot] = true
						if _has_joy_axis_binding(_joy_jump_axes, _joy_jump_axis_signs, jm.axis, sign_val):
							_queued_jump = true
						if _has_joy_axis_binding(_joy_dash_axes, _joy_dash_axis_signs, jm.axis, sign_val):
							_queued_dash = true
						if _has_joy_axis_binding(_joy_transform_axes, _joy_transform_axis_signs, jm.axis, sign_val):
							_queued_transform = true
						if _has_joy_axis_binding(_joy_grab_axes, _joy_grab_axis_signs, jm.axis, sign_val):
							_queued_grab = true
					elif signed_val < TRIGGER_RELEASE_THRESHOLD and _axis_down[slot]:
						_axis_down[slot] = false
						_axis_just_released[slot] = true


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
			return _matches_joy_event_pressed(event, _joy_sub_buttons, _joy_sub_axes, _joy_sub_axis_signs)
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
			return _matches_joy_event_pressed(event, _joy_light_buttons, _joy_light_axes, _joy_light_axis_signs)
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
			return _matches_joy_event_pressed(event, _joy_heavy_buttons, _joy_heavy_axes, _joy_heavy_axis_signs)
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
			return _matches_joy_event_released(event, _joy_heavy_buttons, _joy_heavy_axes, _joy_heavy_axis_signs)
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
			return _matches_joy_event_pressed(
				event, _joy_special_buttons, _joy_special_axes, _joy_special_axis_signs
			)
	return false
