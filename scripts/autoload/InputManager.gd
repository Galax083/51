extends Node

## Autoload InputManager (v1.3) — Traduzione ergonomica Pad/PC, preset configurabili,
## direzioni relative al bersaglio su piano XZ, anti-flicker stick/mouse e glifi adattivi.

signal input_device_changed(device_type: String)
signal preset_changed(preset_id: String)

const DEVICE_KBM := "kbm"
const DEVICE_PS := "ps"
const DEVICE_XBOX := "xbox"
const DEVICE_SWITCH := "switch"
const DEVICE_GAMEPAD := "gamepad"

const PRESET_PC_PRIMARY := "pc_primary"
const PRESET_KEYBOARD_ONLY := "keyboard_only"

const DIR_UP := "up"
const DIR_DOWN := "down"
const DIR_NEUTRAL := "neutral"
const DIR_DOT_UP := 0.55
const DIR_DOT_DOWN := -0.55

const STICK_DEADZONE := 0.25
const MOUSE_FLICKER_PX := 4.0

var current_device: String = DEVICE_KBM
var current_preset: String = PRESET_PC_PRIMARY
var last_joy_id: int = -1

const GLYPHS_KBM_PRIMARY: Dictionary = {
	"LIGHT": "[LMB]",
	"HEAVY": "[RMB]",
	"ATK1": "[LMB]",
	"ATK2": "[RMB]",
	"ATK3": "[F / M4]",
	"ATK4": "[E / M5]",
	"SUBSTITUTION": "[F / M4]",
	"JANKIE_LINK": "[E / M5]",
	"JUMP": "[Spazio]",
	"INTERACT": "[E]",
	"GRAB": "[G / LMB+RMB]",
	"SPECIAL": "[E / M5]",
	"SUPER": "[E / M5 / RAGE 100%]",
	"BLOCK": "[Q]",
	"DASH": "[Shift SX]",
	"TRANSFORM": "[R]",
	"MOVELIST": "[Tab / V]",
	"HELP": "[H]",
	"PAUSE": "[Esc]",
	"SWITCH_NEXT": "[Q]",
	"AUTO_CAM": "[T]",
	"CAM_HOLD": "[Alt SX / MMB + Mouse]",
	"CAM_ROT": "[Alt SX / MMB + Mouse]",
	"MOVE": "[WASD]",
	"FWD": "[W / ↑]",
	"BACK": "[S / ↓]",
	"HOLD": "(Tieni)",
	"DEVICE_LABEL": "TASTIERA / MOUSE",
}

const GLYPHS_KBM_KB_ONLY: Dictionary = {
	"LIGHT": "[J]",
	"HEAVY": "[K]",
	"ATK1": "[J]",
	"ATK2": "[K]",
	"ATK3": "[L]",
	"ATK4": "[U]",
	"SUBSTITUTION": "[L]",
	"JANKIE_LINK": "[U]",
	"JUMP": "[Spazio]",
	"INTERACT": "[E]",
	"GRAB": "[G / J+K]",
	"SPECIAL": "[U]",
	"SUPER": "[U / L+U / RAGE 100%]",
	"BLOCK": "[I]",
	"DASH": "[Shift SX]",
	"TRANSFORM": "[R]",
	"MOVELIST": "[Tab / V]",
	"HELP": "[H]",
	"PAUSE": "[Esc]",
	"SWITCH_NEXT": "[Q]",
	"AUTO_CAM": "[T]",
	"CAM_HOLD": "[Alt SX / MMB + Mouse]",
	"CAM_ROT": "[Alt SX / MMB + Mouse]",
	"MOVE": "[WASD]",
	"FWD": "[W / ↑]",
	"BACK": "[S / ↓]",
	"HOLD": "(Tieni)",
	"DEVICE_LABEL": "SOLO TASTIERA",
}

const GLYPHS: Dictionary = {
	"ps": {
		"LIGHT": "[□]",
		"HEAVY": "[△]",
		"ATK1": "[□]",
		"ATK2": "[△]",
		"ATK3": "[○]",
		"ATK4": "[R1]",
		"SUBSTITUTION": "[○]",
		"JANKIE_LINK": "[R1 / R2]",
		"JUMP": "[×]",
		"INTERACT": "[○]",
		"GRAB": "[○ / □+△]",
		"SPECIAL": "[R2]",
		"SUPER": "[R2 / ○+R1]",
		"BLOCK": "[L1]",
		"DASH": "[L3]",
		"TRANSFORM": "[L2]",
		"MOVELIST": "[Share]",
		"HELP": "[Options]",
		"PAUSE": "[Options]",
		"SWITCH_NEXT": "[R1]",
		"AUTO_CAM": "[R3]",
		"CAM_HOLD": "[Stick Dx]",
		"CAM_ROT": "[Stick Dx]",
		"MOVE": "[Stick Sx]",
		"FWD": "[↑ / Stick]",
		"BACK": "[↓ / Stick]",
		"HOLD": "(Tieni)",
		"DEVICE_LABEL": "PLAYSTATION",
	},
	"xbox": {
		"LIGHT": "[X]",
		"HEAVY": "[Y]",
		"ATK1": "[X]",
		"ATK2": "[Y]",
		"ATK3": "[B]",
		"ATK4": "[RB]",
		"SUBSTITUTION": "[B]",
		"JANKIE_LINK": "[RB / RT]",
		"JUMP": "[A]",
		"INTERACT": "[B]",
		"GRAB": "[B / X+Y]",
		"SPECIAL": "[RT]",
		"SUPER": "[RT / B+RB]",
		"BLOCK": "[LB]",
		"DASH": "[LS]",
		"TRANSFORM": "[LT]",
		"MOVELIST": "[View]",
		"HELP": "[Menu]",
		"PAUSE": "[Menu]",
		"SWITCH_NEXT": "[RB]",
		"AUTO_CAM": "[RS]",
		"CAM_HOLD": "[Stick Dx]",
		"CAM_ROT": "[Stick Dx]",
		"MOVE": "[Stick Sx]",
		"FWD": "[↑ / Stick]",
		"BACK": "[↓ / Stick]",
		"HOLD": "(Tieni)",
		"DEVICE_LABEL": "XBOX",
	},
	"switch": {
		"LIGHT": "[Y]",
		"HEAVY": "[X]",
		"ATK1": "[Y]",
		"ATK2": "[X]",
		"ATK3": "[A]",
		"ATK4": "[R]",
		"SUBSTITUTION": "[A]",
		"JANKIE_LINK": "[R / ZR]",
		"JUMP": "[B]",
		"INTERACT": "[A]",
		"GRAB": "[A / Y+X]",
		"SPECIAL": "[ZR]",
		"SUPER": "[ZR / A+R]",
		"BLOCK": "[L]",
		"DASH": "[L-Stick]",
		"TRANSFORM": "[ZL]",
		"MOVELIST": "[-]",
		"HELP": "[+]",
		"PAUSE": "[+]",
		"SWITCH_NEXT": "[R]",
		"AUTO_CAM": "[R-Stick]",
		"CAM_HOLD": "[Stick Dx]",
		"CAM_ROT": "[Stick Dx]",
		"MOVE": "[Stick Sx]",
		"FWD": "[↑ / Stick]",
		"BACK": "[↓ / Stick]",
		"HOLD": "(Tieni)",
		"DEVICE_LABEL": "NINTENDO SWITCH",
	},
	"gamepad": {
		"LIGHT": "[Btn W]",
		"HEAVY": "[Btn N]",
		"ATK1": "[Btn W]",
		"ATK2": "[Btn N]",
		"ATK3": "[Btn E]",
		"ATK4": "[RB]",
		"SUBSTITUTION": "[Btn E]",
		"JANKIE_LINK": "[RB / RT]",
		"JUMP": "[Btn S]",
		"INTERACT": "[Btn E]",
		"GRAB": "[Btn E / W+N]",
		"SPECIAL": "[RT]",
		"SUPER": "[RT / E+RB]",
		"BLOCK": "[LB]",
		"DASH": "[LS]",
		"TRANSFORM": "[LT]",
		"MOVELIST": "[Select]",
		"HELP": "[Start]",
		"PAUSE": "[Start]",
		"SWITCH_NEXT": "[RB]",
		"AUTO_CAM": "[RS]",
		"CAM_HOLD": "[Stick Dx]",
		"CAM_ROT": "[Stick Dx]",
		"MOVE": "[Stick Sx]",
		"FWD": "[Avanti]",
		"BACK": "[Indietro]",
		"HOLD": "(Tieni)",
		"DEVICE_LABEL": "GAMEPAD",
	},
}

func _ready() -> void:
	var initial_preset := PRESET_PC_PRIMARY
	if has_node("/root/GameState"):
		var gs := get_node("/root/GameState")
		if "input_preset" in gs:
			initial_preset = str(gs.get("input_preset"))
	apply_pc_preset(initial_preset)
	var pads := Input.get_connected_joypads()
	if not pads.is_empty():
		last_joy_id = pads[0]

func _input(event: InputEvent) -> void:
	process_input_event(event)

func process_input_event(event: InputEvent) -> void:
	var detected := ""
	if event is InputEventKey:
		var ke := event as InputEventKey
		if ke.pressed and not ke.echo:
			detected = DEVICE_KBM
	elif event is InputEventMouseButton:
		if (event as InputEventMouseButton).pressed:
			detected = DEVICE_KBM
	elif event is InputEventMouseMotion:
		var mm := event as InputEventMouseMotion
		if mm.relative.length() >= MOUSE_FLICKER_PX:
			detected = DEVICE_KBM
	elif event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if jb.pressed:
			last_joy_id = jb.device
			detected = _classify_joypad(jb.device)
	elif event is InputEventJoypadMotion:
		var jm := event as InputEventJoypadMotion
		if absf(jm.axis_value) >= STICK_DEADZONE:
			last_joy_id = jm.device
			detected = _classify_joypad(jm.device)

	if not detected.is_empty() and detected != current_device:
		current_device = detected
		input_device_changed.emit(current_device)

func set_device(dev: String) -> void:
	if dev == current_device:
		return
	current_device = dev
	input_device_changed.emit(current_device)

func _classify_joypad(device_id: int) -> String:
	var jname := Input.get_joy_name(device_id).to_lower()
	if "ps4" in jname or "ps5" in jname or "dualsense" in jname or "dualshock" in jname or "sony" in jname or "playstation" in jname:
		return DEVICE_PS
	if "xbox" in jname or "xinput" in jname or "microsoft" in jname:
		return DEVICE_XBOX
	if "switch" in jname or "nintendo" in jname or "joy-con" in jname or "pro controller" in jname:
		return DEVICE_SWITCH
	return DEVICE_GAMEPAD

func _make_key_event(physical_keycode: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = physical_keycode
	return ev

func _make_mouse_event(button_index: MouseButton) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = button_index
	return ev

func _replace_pc_events(action_name: String, pc_events: Array[InputEvent], deadzone: float = 0.5) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name, deadzone)
	var existing := InputMap.action_get_events(action_name)
	for ev in existing:
		if ev is InputEventKey or ev is InputEventMouseButton:
			InputMap.action_erase_event(action_name, ev)
	for ev in pc_events:
		InputMap.action_add_event(action_name, ev)

func apply_pc_preset(preset_id: String) -> void:
	var normalized := PRESET_KEYBOARD_ONLY if preset_id == PRESET_KEYBOARD_ONLY else PRESET_PC_PRIMARY
	current_preset = normalized

	if normalized == PRESET_KEYBOARD_ONLY:
		var ev_j: Array[InputEvent] = [_make_key_event(KEY_J)]
		var ev_k: Array[InputEvent] = [_make_key_event(KEY_K)]
		var ev_l: Array[InputEvent] = [_make_key_event(KEY_L)]
		var ev_u: Array[InputEvent] = [_make_key_event(KEY_U)]
		var ev_i: Array[InputEvent] = [_make_key_event(KEY_I)]
		_replace_pc_events("attack_light", ev_j)
		_replace_pc_events("atk_1", ev_j)
		_replace_pc_events("ability", ev_j)
		_replace_pc_events("attack_heavy", ev_k)
		_replace_pc_events("atk_2", ev_k)
		_replace_pc_events("substitution", ev_l)
		_replace_pc_events("atk_3", ev_l)
		_replace_pc_events("special_move", ev_u)
		_replace_pc_events("atk_4", ev_u)
		_replace_pc_events("jankie_link", ev_u)
		_replace_pc_events("block", ev_i)
	else:
		var ev_lmb: Array[InputEvent] = [_make_mouse_event(MOUSE_BUTTON_LEFT)]
		var ev_rmb: Array[InputEvent] = [_make_mouse_event(MOUSE_BUTTON_RIGHT)]
		var ev_sub: Array[InputEvent] = [_make_key_event(KEY_F), _make_mouse_event(MOUSE_BUTTON_XBUTTON1)]
		var ev_spc: Array[InputEvent] = [_make_key_event(KEY_E), _make_mouse_event(MOUSE_BUTTON_XBUTTON2)]
		var ev_blk: Array[InputEvent] = [_make_key_event(KEY_Q)]
		_replace_pc_events("attack_light", ev_lmb)
		_replace_pc_events("atk_1", ev_lmb)
		_replace_pc_events("ability", ev_lmb)
		_replace_pc_events("attack_heavy", ev_rmb)
		_replace_pc_events("atk_2", ev_rmb)
		_replace_pc_events("substitution", ev_sub)
		_replace_pc_events("atk_3", ev_sub)
		_replace_pc_events("special_move", ev_spc)
		_replace_pc_events("atk_4", ev_spc)
		_replace_pc_events("jankie_link", ev_spc)
		_replace_pc_events("block", ev_blk)

	_replace_pc_events("jump", [_make_key_event(KEY_SPACE)])
	_replace_pc_events("dash_step", [_make_key_event(KEY_SHIFT)])
	_replace_pc_events("grab_move", [_make_key_event(KEY_G)])
	_replace_pc_events("movelist", [_make_key_event(KEY_TAB), _make_key_event(KEY_V)])
	_replace_pc_events("pause", [_make_key_event(KEY_ESCAPE)])
	_replace_pc_events("cam_orbit_hold", [_make_key_event(KEY_ALT), _make_mouse_event(MOUSE_BUTTON_MIDDLE)])

func set_pc_preset(preset_id: String) -> void:
	apply_pc_preset(preset_id)
	if has_node("/root/GameState"):
		var gs := get_node("/root/GameState")
		if "input_preset" in gs and str(gs.get("input_preset")) != current_preset:
			gs.set_setting("input_preset", current_preset)
	preset_changed.emit(current_preset)

func get_move_vector_2d() -> Vector2:
	return Input.get_vector("move_left", "move_right", "move_forward", "move_back", STICK_DEADZONE)

func get_camera_relative_move_xz(camera: Camera3D = null) -> Vector3:
	var move_vec := get_move_vector_2d()
	if move_vec.length_squared() < 0.0001:
		return Vector3.ZERO
	var mag := minf(1.0, move_vec.length())
	if camera != null and is_instance_valid(camera):
		var fwd := -camera.global_transform.basis.z
		fwd.y = 0.0
		fwd = fwd.normalized() if fwd.length_squared() > 0.001 else Vector3.FORWARD
		var right := camera.global_transform.basis.x
		right.y = 0.0
		right = right.normalized() if right.length_squared() > 0.001 else Vector3.RIGHT
		var wish := right * move_vec.x - fwd * move_vec.y
		if wish.length_squared() > 0.001:
			return wish.normalized() * mag
		return Vector3.ZERO
	return Vector3(move_vec.x, 0.0, move_vec.y).normalized() * mag

func get_relative_direction(move_world_xz: Vector3, actor_pos: Vector3, target_pos: Vector3) -> String:
	var flat_move := Vector2(move_world_xz.x, move_world_xz.z)
	if flat_move.length() < STICK_DEADZONE:
		return DIR_NEUTRAL
	var to_target := Vector2(target_pos.x - actor_pos.x, target_pos.z - actor_pos.z)
	if to_target.length() < 0.01:
		return DIR_NEUTRAL
	var dot := flat_move.normalized().dot(to_target.normalized())
	if dot >= DIR_DOT_UP:
		return DIR_UP
	if dot <= DIR_DOT_DOWN:
		return DIR_DOWN
	return DIR_NEUTRAL

func get_relative_direction_symbol(move_world_xz: Vector3, actor_pos: Vector3, target_pos: Vector3) -> String:
	match get_relative_direction(move_world_xz, actor_pos, target_pos):
		DIR_UP: return "↑"
		DIR_DOWN: return "↓"
		_: return "N"

func _get_glyph_table() -> Dictionary:
	if current_device == DEVICE_KBM:
		return GLYPHS_KBM_KB_ONLY if current_preset == PRESET_KEYBOARD_ONLY else GLYPHS_KBM_PRIMARY
	return GLYPHS.get(current_device, GLYPHS_KBM_PRIMARY)

func get_device_label() -> String:
	return str(_get_glyph_table().get("DEVICE_LABEL", "TASTIERA / MOUSE"))

func glyph(token: String) -> String:
	return str(_get_glyph_table().get(token, "[" + token + "]"))

func format_tokens(template: String) -> String:
	var out := template
	var tbl := _get_glyph_table()
	for k in tbl.keys():
		var placeholder := "{" + str(k) + "}"
		if placeholder in out:
			out = out.replace(placeholder, str(tbl[k]))
	return out

func format_steps(steps: Array) -> String:
	var parts: Array[String] = []
	for s in steps:
		parts.append(glyph(str(s)))
	return " → ".join(parts)

func get_hud_quick_bar() -> String:
	return format_tokens("{MOVELIST} Lista Mosse   {HELP} Comandi   {PAUSE} Pausa")

func get_compact_device_hint() -> String:
	return "INPUT: %s" % get_device_label()
