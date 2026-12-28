extends Node

## Autoload InputManager (v1.4) — Traduzione ergonomica Pad/PC, preset configurabili,
## rimappatura tasti con reset, deadzone stick, vibrazione gamepad, direzioni XZ,
## anti-flicker stick/mouse e glifi adattivi.

signal input_device_changed(device_type: String)
signal preset_changed(preset_id: String)
signal joypad_slots_changed

const DEVICE_KBM := "kbm"
const DEVICE_PS := "ps"
const DEVICE_XBOX := "xbox"
const DEVICE_SWITCH := "switch"
const DEVICE_STEAM_DECK := "steam_deck"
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

const REMAPPABLE_ACTIONS: Array[Dictionary] = [
	{"action": "attack_light", "label": "Attacco Leggero", "aliases": ["atk_1", "ability"], "tokens": ["LIGHT", "ATK1"]},
	{"action": "attack_heavy", "label": "Attacco Pesante", "aliases": ["atk_2"], "tokens": ["HEAVY", "ATK2"]},
	{"action": "substitution", "label": "Sostituzione / A3", "aliases": ["atk_3"], "tokens": ["SUBSTITUTION", "ATK3"]},
	{"action": "special_move", "label": "Speciale / Jankie Link", "aliases": ["atk_4", "jankie_link"], "tokens": ["SPECIAL", "ATK4", "JANKIE_LINK"]},
	{"action": "jump", "label": "Salto", "aliases": [], "tokens": ["JUMP"]},
	{"action": "dash_step", "label": "Dash", "aliases": [], "tokens": ["DASH"]},
	{"action": "block", "label": "Parata", "aliases": [], "tokens": ["BLOCK"]},
	{"action": "grab_move", "label": "Presa", "aliases": [], "tokens": ["GRAB"]},
	{"action": "movelist", "label": "Lista Mosse", "aliases": [], "tokens": ["MOVELIST"]},
	{"action": "pause", "label": "Pausa / Indietro", "aliases": [], "tokens": ["PAUSE"]},
]

var current_device: String = DEVICE_KBM
var current_preset: String = PRESET_PC_PRIMARY
var last_joy_id: int = -1
var stick_deadzone: float = STICK_DEADZONE
var vibration_enabled: bool = true
var custom_bindings: Dictionary = {}
var _default_joypad_events: Dictionary = {}
var _connected_joypads: Dictionary = {}
var _slot_devices: Dictionary = {1: -1, 2: -1}
var _player_channels: Dictionary = {}
var _joypad_slot_devices: Dictionary = {}
var _connected_joypads_override: Array[int] = []
var _use_connected_joypads_override: bool = false

const GLYPH_SET_PATHS: Dictionary = {
	"kbm": "res://resources/input/glyphs_kbm.tres",
	"kbm_only": "res://resources/input/glyphs_kbm_only.tres",
	"ps": "res://resources/input/glyphs_ps.tres",
	"xbox": "res://resources/input/glyphs_xbox.tres",
	"switch": "res://resources/input/glyphs_switch.tres",
	"steam_deck": "res://resources/input/glyphs_steam_deck.tres",
	"gamepad": "res://resources/input/glyphs_gamepad.tres",
}
var _glyph_sets: Dictionary = {}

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
	"TRAINING_RESET": "[Bksp]",
	"TRAINING_PANEL": "[F1]",
	"TRAINING_REC": "[F2]",
	"TRAINING_PLAY": "[F3]",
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
	"TRAINING_RESET": "[Bksp]",
	"TRAINING_PANEL": "[F1]",
	"TRAINING_REC": "[F2]",
	"TRAINING_PLAY": "[F3]",
	"DEVICE_LABEL": "SOLO TASTIERA",
}

const GLYPHS_SHARED_KB_P1: Dictionary = {
	"LIGHT": "[F]",
	"HEAVY": "[G]",
	"ATK1": "[F]",
	"ATK2": "[G]",
	"ATK3": "[R]",
	"ATK4": "[E]",
	"SUBSTITUTION": "[R]",
	"JANKIE_LINK": "[E]",
	"JUMP": "[Spazio]",
	"INTERACT": "[E]",
	"GRAB": "[C]",
	"SPECIAL": "[E]",
	"SUPER": "[E / RAGE 100%]",
	"BLOCK": "[Q]",
	"DASH": "[Shift SX]",
	"TRANSFORM": "[X]",
	"MOVELIST": "[Tab / V]",
	"HELP": "[H]",
	"PAUSE": "[Esc]",
	"SWITCH_NEXT": "[Q]",
	"AUTO_CAM": "[T]",
	"CAM_HOLD": "[Alt SX]",
	"CAM_ROT": "[Alt SX]",
	"MOVE": "[WASD]",
	"FWD": "[W]",
	"BACK": "[S]",
	"HOLD": "(Tieni)",
	"DEVICE_LABEL": "TASTIERA P1 (WASD)",
}

const GLYPHS_SHARED_KB_P2: Dictionary = {
	"LIGHT": "[J / KP1]",
	"HEAVY": "[K / KP2]",
	"ATK1": "[J / KP1]",
	"ATK2": "[K / KP2]",
	"ATK3": "[O / KP4]",
	"ATK4": "[L / KP3]",
	"SUBSTITUTION": "[O / KP4]",
	"JANKIE_LINK": "[L / KP3]",
	"JUMP": "[Invio]",
	"INTERACT": "[I]",
	"GRAB": "[I / KP6]",
	"SPECIAL": "[L / KP3]",
	"SUPER": "[L / KP3 / RAGE 100%]",
	"BLOCK": "[U / KP0]",
	"DASH": "[P / KP5]",
	"TRANSFORM": "[M / KP7]",
	"MOVELIST": "[Tab / V]",
	"HELP": "[H]",
	"PAUSE": "[Esc]",
	"SWITCH_NEXT": "[U]",
	"AUTO_CAM": "[T]",
	"CAM_HOLD": "[Alt SX]",
	"CAM_ROT": "[Alt SX]",
	"MOVE": "[Frecce]",
	"FWD": "[↑]",
	"BACK": "[↓]",
	"HOLD": "(Tieni)",
	"DEVICE_LABEL": "TASTIERA P2 (FRECCE)",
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
		"TRAINING_RESET": "[L3]",
		"TRAINING_PANEL": "[Share]",
		"TRAINING_REC": "[R3]",
		"TRAINING_PLAY": "[L3+R3]",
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
		"TRAINING_RESET": "[LS]",
		"TRAINING_PANEL": "[View]",
		"TRAINING_REC": "[RS]",
		"TRAINING_PLAY": "[LS+RS]",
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
		"TRAINING_RESET": "[L-Stick]",
		"TRAINING_PANEL": "[-]",
		"TRAINING_REC": "[R-Stick]",
		"TRAINING_PLAY": "[L+R Stick]",
		"DEVICE_LABEL": "NINTENDO SWITCH",
	},
	"steam_deck": {
		"LIGHT": "[X]",
		"HEAVY": "[Y]",
		"ATK1": "[X]",
		"ATK2": "[Y]",
		"ATK3": "[B]",
		"ATK4": "[R1]",
		"SUBSTITUTION": "[B]",
		"JANKIE_LINK": "[R1 / R2]",
		"JUMP": "[A]",
		"INTERACT": "[B]",
		"GRAB": "[B / X+Y]",
		"SPECIAL": "[R2]",
		"SUPER": "[R2 / B+R1]",
		"BLOCK": "[L1]",
		"DASH": "[L3]",
		"TRANSFORM": "[L2]",
		"MOVELIST": "[View]",
		"HELP": "[Menu]",
		"PAUSE": "[Menu]",
		"SWITCH_NEXT": "[R1]",
		"AUTO_CAM": "[R3]",
		"CAM_HOLD": "[Stick Dx]",
		"CAM_ROT": "[Stick Dx]",
		"MOVE": "[Stick Sx]",
		"FWD": "[↑ / Stick]",
		"BACK": "[↓ / Stick]",
		"HOLD": "(Tieni)",
		"DEVICE_LABEL": "STEAM DECK",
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
		"TRAINING_RESET": "[L3]",
		"TRAINING_PANEL": "[Select]",
		"TRAINING_REC": "[R3]",
		"TRAINING_PLAY": "[L3+R3]",
		"DEVICE_LABEL": "GAMEPAD",
	},
}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	var initial_preset := PRESET_PC_PRIMARY
	if has_node("/root/GameState"):
		var gs := get_node("/root/GameState")
		if "input_preset" in gs:
			initial_preset = str(gs.get("input_preset"))
		if "stick_deadzone" in gs:
			stick_deadzone = clampf(float(gs.get("stick_deadzone")), 0.10, 0.50)
		if "vibration_enabled" in gs:
			vibration_enabled = bool(gs.get("vibration_enabled"))
		if "custom_bindings" in gs:
			var cb: Variant = gs.get("custom_bindings")
			if cb is Dictionary:
				custom_bindings = (cb as Dictionary).duplicate(true)
	apply_pc_preset(initial_preset)
	_ensure_training_actions()
	_snapshot_default_joypad_events()
	_apply_deadzone_to_input_map()
	if not custom_bindings.is_empty():
		apply_custom_bindings(custom_bindings)
	_connected_joypads.clear()
	var pads: Array[int] = Input.get_connected_joypads()
	for pad_id: int in pads:
		_connected_joypads[pad_id] = _resolve_joy_display_name(pad_id)
	if not pads.is_empty():
		last_joy_id = pads[0]
	if not Input.joy_connection_changed.is_connected(_on_joy_connection_changed):
		Input.joy_connection_changed.connect(_on_joy_connection_changed)
	refresh_joypad_slots()
	_load_glyph_sets()

func _exit_tree() -> void:
	if Input.joy_connection_changed.is_connected(_on_joy_connection_changed):
		Input.joy_connection_changed.disconnect(_on_joy_connection_changed)

func _on_joy_connection_changed(device_id: int, connected: bool) -> void:
	handle_joy_connection_changed(device_id, connected)

func handle_joy_connection_changed(device_id: int, connected: bool) -> void:
	if device_id < 0:
		return
	if connected:
		_connected_joypads[device_id] = _resolve_joy_display_name(device_id)
		if last_joy_id < 0:
			last_joy_id = device_id
		refresh_joypad_slots()
		var reconnected_slot: int = get_slot_for_device(device_id)
		if has_node("/root/EventBus"):
			get_node("/root/EventBus").call("emit_gamepad_reconnected", device_id, reconnected_slot)
	else:
		if DisplayServer.get_name() != "headless":
			Input.stop_joy_vibration(device_id)
		_connected_joypads.erase(device_id)
		var affected_slot: int = get_slot_for_device(device_id)
		if affected_slot == 0 and device_id == last_joy_id and current_device != DEVICE_KBM:
			affected_slot = 1
		if int(_slot_devices.get(1, -1)) == device_id:
			_slot_devices[1] = -1
		if int(_slot_devices.get(2, -1)) == device_id:
			_slot_devices[2] = -1
		refresh_joypad_slots()
		if last_joy_id == device_id:
			last_joy_id = -1
			if current_device != DEVICE_KBM:
				set_device(DEVICE_KBM)
		if has_node("/root/EventBus"):
			get_node("/root/EventBus").call("emit_gamepad_disconnected", device_id, affected_slot)

func register_connected_joypad(device_id: int, custom_name: String = "") -> void:
	if device_id < 0:
		return
	var label: String = custom_name.strip_edges()
	if label.is_empty():
		label = _resolve_joy_display_name(device_id)
	_connected_joypads[device_id] = label
	if last_joy_id < 0:
		last_joy_id = device_id

func assign_player_device(player_slot: int, device_id: int) -> void:
	var slot: int = clampi(player_slot, 1, 2)
	if device_id < 0:
		_slot_devices[slot] = -1
		return
	var other_slot: int = 2 if slot == 1 else 1
	if int(_slot_devices.get(other_slot, -1)) == device_id:
		_slot_devices[other_slot] = -1
	_slot_devices[slot] = device_id
	if not _connected_joypads.has(device_id):
		_connected_joypads[device_id] = _resolve_joy_display_name(device_id)
	var slot_idx: int = slot - 1
	var other_idx: int = 1 - slot_idx
	if int(_joypad_slot_devices.get(other_idx, -1)) == device_id:
		_joypad_slot_devices[other_idx] = -1
	_joypad_slot_devices[slot_idx] = device_id
	var ch: PlayerInputChannel = _player_channels.get(slot) as PlayerInputChannel
	if ch != null and ch.profile == PlayerInputChannel.PROFILE_JOYPAD_SLOT:
		ch.joypad_slot_index = slot_idx
		ch.joy_device_id = device_id
		ch.reset_latched_inputs()
	last_joy_id = device_id

func clear_player_device(player_slot: int) -> void:
	var slot: int = clampi(player_slot, 1, 2)
	_slot_devices[slot] = -1

func clear_all_player_devices() -> void:
	_slot_devices[1] = -1
	_slot_devices[2] = -1

func get_player_device(player_slot: int) -> int:
	var slot: int = clampi(player_slot, 1, 2)
	return int(_slot_devices.get(slot, -1))

func get_slot_for_device(device_id: int) -> int:
	if device_id < 0:
		return 0
	if int(_slot_devices.get(1, -1)) == device_id:
		return 1
	if int(_slot_devices.get(2, -1)) == device_id:
		return 2
	return 0

func is_joypad_connected(device_id: int) -> bool:
	if device_id < 0:
		return false
	if _use_connected_joypads_override:
		return _connected_joypads_override.has(device_id)
	return _connected_joypads.has(device_id)

func get_connected_joypad_ids() -> Array[int]:
	var out: Array[int] = []
	for key_var: Variant in _connected_joypads:
		out.append(int(key_var))
	out.sort()
	return out

func get_joypad_type(device_id: int) -> String:
	return _classify_joypad(device_id)

func get_joypad_display_name(device_id: int) -> String:
	if device_id < 0:
		return "DISCONNESSO"
	if _connected_joypads.has(device_id):
		return str(_connected_joypads[device_id])
	return _resolve_joy_display_name(device_id)

func _resolve_joy_display_name(device_id: int) -> String:
	var raw_name: String = Input.get_joy_name(device_id).strip_edges()
	var raw_lower: String = raw_name.to_lower()
	if "steam deck" in raw_lower or "steamdeck" in raw_lower or "valve" in raw_lower or "neptune" in raw_lower:
		return "STEAM DECK"
	var kind: String = _classify_joypad(device_id)
	match kind:
		DEVICE_XBOX:
			return "XBOX CONTROLLER"
		DEVICE_PS:
			return "PLAYSTATION CONTROLLER"
		DEVICE_SWITCH:
			return "NINTENDO SWITCH"
		_:
			if not raw_name.is_empty():
				return raw_name.to_upper()
			return "GAMEPAD #%d" % (device_id + 1)

func _load_glyph_sets() -> void:
	_glyph_sets.clear()
	for k in GLYPH_SET_PATHS.keys():
		var path := str(GLYPH_SET_PATHS[k])
		if ResourceLoader.exists(path):
			var res := load(path)
			if res is InputGlyphSet:
				_glyph_sets[str(k)] = res

func get_glyph_set(key: String) -> InputGlyphSet:
	var res: Variant = _glyph_sets.get(key)
	if res is InputGlyphSet:
		return res as InputGlyphSet
	return null

func get_active_glyph_set() -> InputGlyphSet:
	if current_device == DEVICE_KBM:
		var k := "kbm_only" if current_preset == PRESET_KEYBOARD_ONLY else "kbm"
		var gs := get_glyph_set(k)
		if gs != null:
			return gs
	else:
		var gs := get_glyph_set(current_device)
		if gs != null:
			return gs
	return get_glyph_set("kbm")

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
			if not _connected_joypads.has(jb.device):
				_connected_joypads[jb.device] = _resolve_joy_display_name(jb.device)
			last_joy_id = jb.device
			detected = _classify_joypad(jb.device)
	elif event is InputEventJoypadMotion:
		var jm := event as InputEventJoypadMotion
		if absf(jm.axis_value) >= stick_deadzone:
			if not _connected_joypads.has(jm.device):
				_connected_joypads[jm.device] = _resolve_joy_display_name(jm.device)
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

func _is_running_on_steam_deck() -> bool:
	if OS.get_environment("SteamDeck") == "1" or OS.get_environment("STEAM_DECK") == "1":
		return true
	var model_name: String = OS.get_model_name().to_lower()
	return "steam deck" in model_name or "steamdeck" in model_name or "jupiter" in model_name or "galileo" in model_name

func classify_joypad_name(joy_name: String, allow_os_fallback: bool = false) -> String:
	var jname := joy_name.to_lower()
	if "steam deck" in jname or "steamdeck" in jname or "valve" in jname or "neptune" in jname or "steam virtual gamepad" in jname:
		return DEVICE_STEAM_DECK
	if "ps4" in jname or "ps5" in jname or "dualsense" in jname or "dualshock" in jname or "sony" in jname or "playstation" in jname:
		return DEVICE_PS
	if "switch" in jname or "nintendo" in jname or "joy-con" in jname or "pro controller" in jname:
		return DEVICE_SWITCH
	if "xbox" in jname or "xinput" in jname or "microsoft" in jname:
		if allow_os_fallback and _is_running_on_steam_deck():
			return DEVICE_STEAM_DECK
		return DEVICE_XBOX
	if allow_os_fallback and _is_running_on_steam_deck():
		return DEVICE_STEAM_DECK
	return DEVICE_GAMEPAD

func _classify_joypad(device_id: int) -> String:
	return classify_joypad_name(Input.get_joy_name(device_id), true)

func _make_key_event(physical_keycode: Key) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = physical_keycode
	return ev

func _make_mouse_event(button_index: MouseButton) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = button_index
	return ev

func _make_joy_button_event(button_index: JoyButton) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.device = -1
	ev.button_index = button_index
	return ev

func _make_joy_axis_event(axis: JoyAxis, axis_value: float) -> InputEventJoypadMotion:
	var ev := InputEventJoypadMotion.new()
	ev.device = -1
	ev.axis = axis
	ev.axis_value = 1.0 if axis_value >= 0.0 else -1.0
	return ev

func _is_pc_event(event: InputEvent) -> bool:
	return event is InputEventKey or event is InputEventMouseButton

func _is_joypad_event(event: InputEvent) -> bool:
	return event is InputEventJoypadButton or event is InputEventJoypadMotion

func _ensure_training_actions() -> void:
	_ensure_action_bindings("training_quick_reset", [
		_make_key_event(KEY_BACKSPACE),
		_make_joy_button_event(JOY_BUTTON_LEFT_STICK),
	])
	_ensure_action_bindings("training_toggle_panel", [
		_make_key_event(KEY_F1),
		_make_joy_button_event(JOY_BUTTON_BACK),
		_make_joy_button_event(JOY_BUTTON_MISC1),
	])
	_ensure_action_bindings("training_dummy_record", [
		_make_key_event(KEY_F2),
		_make_joy_button_event(JOY_BUTTON_RIGHT_STICK),
	])
	_ensure_action_bindings("training_dummy_playback", [
		_make_key_event(KEY_F3),
		_make_joy_button_event(JOY_BUTTON_DPAD_UP),
	])

func _ensure_action_bindings(action_name: String, events: Array[InputEvent]) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name, 0.5)
	if InputMap.action_get_events(action_name).is_empty():
		for ev: InputEvent in events:
			InputMap.action_add_event(action_name, ev)

func _snapshot_default_joypad_events() -> void:
	_default_joypad_events.clear()
	for entry in REMAPPABLE_ACTIONS:
		var targets: Array[String] = [str(entry.get("action", ""))]
		for al in entry.get("aliases", []):
			targets.append(str(al))
		for tgt in targets:
			if tgt.is_empty() or _default_joypad_events.has(tgt) or not InputMap.has_action(tgt):
				continue
			var joy_evs: Array[InputEvent] = []
			for ev in InputMap.action_get_events(tgt):
				if _is_joypad_event(ev):
					joy_evs.append(ev.duplicate())
			_default_joypad_events[tgt] = joy_evs

func _replace_pc_events(action_name: String, pc_events: Array[InputEvent], deadzone: float = 0.5) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name, deadzone)
	var existing := InputMap.action_get_events(action_name)
	for ev in existing:
		if _is_pc_event(ev):
			InputMap.action_erase_event(action_name, ev)
	for ev in pc_events:
		InputMap.action_add_event(action_name, ev)

func _replace_joypad_events(action_name: String, joy_events: Array[InputEvent], deadzone: float = 0.5) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name, deadzone)
	var existing := InputMap.action_get_events(action_name)
	for ev in existing:
		if _is_joypad_event(ev):
			InputMap.action_erase_event(action_name, ev)
	for ev in joy_events:
		InputMap.action_add_event(action_name, ev)

func _apply_deadzone_to_input_map() -> void:
	for act in ["move_left", "move_right", "move_forward", "move_back", "cam_left", "cam_right"]:
		if InputMap.has_action(act):
			InputMap.action_set_deadzone(act, stick_deadzone)

func set_stick_deadzone(val: float) -> void:
	stick_deadzone = clampf(val, 0.10, 0.50)
	_apply_deadzone_to_input_map()
	for ch_var: Variant in _player_channels.values():
		if ch_var is PlayerInputChannel:
			(ch_var as PlayerInputChannel).stick_deadzone = stick_deadzone
	if has_node("/root/GameState"):
		var gs := get_node("/root/GameState")
		if "stick_deadzone" in gs and not is_equal_approx(float(gs.get("stick_deadzone")), stick_deadzone):
			gs.set_setting("stick_deadzone", stick_deadzone)

func set_vibration_enabled(enabled: bool) -> void:
	vibration_enabled = enabled
	if has_node("/root/GameState"):
		var gs := get_node("/root/GameState")
		if "vibration_enabled" in gs and bool(gs.get("vibration_enabled")) != vibration_enabled:
			gs.set_setting("vibration_enabled", vibration_enabled)

func can_rumble(device_id: int = -1) -> bool:
	if not vibration_enabled:
		return false
	var target_id: int = device_id if device_id >= 0 else last_joy_id
	return target_id >= 0 and is_joypad_connected(target_id)

func play_rumble(weak: float = 0.25, strong: float = 0.5, duration: float = 0.14) -> void:
	if not can_rumble(last_joy_id) or DisplayServer.get_name() == "headless":
		return
	Input.start_joy_vibration(last_joy_id, clampf(weak, 0.0, 1.0), clampf(strong, 0.0, 1.0), maxf(0.02, duration))


func get_rumble_device_for_slot(player_slot: int) -> int:
	var ch: PlayerInputChannel = get_player_channel(player_slot)
	if ch != null:
		match ch.profile:
			PlayerInputChannel.PROFILE_JOYPAD_SLOT:
				return ch.joy_device_id
			PlayerInputChannel.PROFILE_DEFAULT_1P:
				return last_joy_id
			_:
				return -1
	return last_joy_id if player_slot == 1 else -1


func play_rumble_for_slot(player_slot: int, weak: float = 0.25, strong: float = 0.5, duration: float = 0.14) -> void:
	if not vibration_enabled or DisplayServer.get_name() == "headless":
		return
	var dev_id: int = get_rumble_device_for_slot(player_slot)
	if not can_rumble(dev_id):
		return
	Input.start_joy_vibration(dev_id, clampf(weak, 0.0, 1.0), clampf(strong, 0.0, 1.0), maxf(0.02, duration))


func set_connected_joypads_override(device_ids: Array[int]) -> void:
	_connected_joypads_override = device_ids.duplicate()
	_use_connected_joypads_override = true
	refresh_joypad_slots()


func clear_connected_joypads_override() -> void:
	_connected_joypads_override.clear()
	_use_connected_joypads_override = false
	refresh_joypad_slots()


func _get_active_joypad_ids() -> Array[int]:
	var pads: Array[int] = []
	if _use_connected_joypads_override:
		for pid: int in _connected_joypads_override:
			if pid >= 0 and not pads.has(pid):
				pads.append(pid)
	else:
		for pid: int in Input.get_connected_joypads():
			if pid >= 0 and not pads.has(pid):
				pads.append(pid)
		for key_var: Variant in _connected_joypads:
			var pid: int = int(key_var)
			if pid >= 0 and not pads.has(pid):
				pads.append(pid)
	pads.sort()
	return pads


func refresh_joypad_slots() -> void:
	var pads: Array[int] = _get_active_joypad_ids()
	var next_slots: Dictionary = {}
	var used_ids: Dictionary = {}

	# Mantieni gli slot esistenti se il dispositivo è ancora connesso (evita scambi P1/P2 al reconnect)
	for slot_idx in range(2):
		var prev_id: int = int(_joypad_slot_devices.get(slot_idx, -1))
		if prev_id >= 0 and pads.has(prev_id) and not used_ids.has(prev_id):
			next_slots[slot_idx] = prev_id
			used_ids[prev_id] = true

	# Assegna i pad rimasti agli slot liberi
	for slot_idx in range(2):
		if next_slots.has(slot_idx):
			continue
		var assigned: int = -1
		for pid: int in pads:
			if not used_ids.has(pid):
				assigned = pid
				used_ids[pid] = true
				break
		next_slots[slot_idx] = assigned

	_joypad_slot_devices = next_slots
	for ch_var: Variant in _player_channels.values():
		if ch_var is PlayerInputChannel:
			var ch := ch_var as PlayerInputChannel
			if ch.profile == PlayerInputChannel.PROFILE_JOYPAD_SLOT:
				var new_dev: int = get_joypad_device_for_slot(ch.joypad_slot_index)
				if ch.joy_device_id != new_dev:
					ch.joy_device_id = new_dev
					ch.reset_latched_inputs()
	joypad_slots_changed.emit()


func get_joypad_device_for_slot(slot_index: int) -> int:
	if slot_index < 0:
		return -1
	if not _joypad_slot_devices.has(slot_index):
		refresh_joypad_slots()
	return int(_joypad_slot_devices.get(slot_index, -1))


func configure_player_channel(player_slot: int, profile: String, joypad_slot_index: int = -1) -> PlayerInputChannel:
	var clamped_slot: int = clampi(player_slot, 1, 2)
	var ch: PlayerInputChannel = _player_channels.get(clamped_slot) as PlayerInputChannel
	if ch == null:
		ch = PlayerInputChannel.new()
		_player_channels[clamped_slot] = ch
	var resolved_pad_idx: int = joypad_slot_index
	if profile == PlayerInputChannel.PROFILE_JOYPAD_SLOT and resolved_pad_idx < 0:
		resolved_pad_idx = clamped_slot - 1
	var dev_id: int = get_joypad_device_for_slot(resolved_pad_idx) if profile == PlayerInputChannel.PROFILE_JOYPAD_SLOT else -1
	ch.configure(clamped_slot, profile, resolved_pad_idx, dev_id, stick_deadzone)
	return ch


func configure_channel_for_scheme(player_slot: int, scheme: String) -> PlayerInputChannel:
	var clamped_slot: int = clampi(player_slot, 1, 2)
	match scheme:
		"cpu":
			_player_channels.erase(clamped_slot)
			return null
		"kbm_only":
			return configure_player_channel(clamped_slot, PlayerInputChannel.PROFILE_KBM_ONLY, -1)
		"kb_shared_p1", "shared_kb_p1":
			return configure_player_channel(clamped_slot, PlayerInputChannel.PROFILE_SHARED_KB_P1, -1)
		"kb_shared_p2", "shared_kb_p2":
			return configure_player_channel(clamped_slot, PlayerInputChannel.PROFILE_SHARED_KB_P2, -1)
		"pad_0":
			return configure_player_channel(clamped_slot, PlayerInputChannel.PROFILE_JOYPAD_SLOT, 0)
		"pad_1":
			return configure_player_channel(clamped_slot, PlayerInputChannel.PROFILE_JOYPAD_SLOT, 1)
		"joypad_slot":
			return configure_player_channel(clamped_slot, PlayerInputChannel.PROFILE_JOYPAD_SLOT, clamped_slot - 1)
		_:
			if scheme.begins_with("pad_"):
				var id_str: String = scheme.substr(4)
				if id_str.is_valid_int():
					var explicit_dev: int = int(id_str)
					var ch: PlayerInputChannel = configure_player_channel(clamped_slot, PlayerInputChannel.PROFILE_JOYPAD_SLOT, clamped_slot - 1)
					ch.joy_device_id = explicit_dev
					_joypad_slot_devices[clamped_slot - 1] = explicit_dev
					return ch
			return configure_player_channel(clamped_slot, PlayerInputChannel.PROFILE_DEFAULT_1P, -1)


func get_player_channel(player_slot: int) -> PlayerInputChannel:
	var clamped_slot: int = clampi(player_slot, 1, 2)
	return _player_channels.get(clamped_slot) as PlayerInputChannel


func _refresh_kbm_channels() -> void:
	for ch_var: Variant in _player_channels.values():
		if ch_var is PlayerInputChannel:
			var ch := ch_var as PlayerInputChannel
			if ch.profile == PlayerInputChannel.PROFILE_KBM_ONLY:
				ch.refresh_kbm_cache()

func _find_remap_entry(action_name: String) -> Dictionary:
	for entry in REMAPPABLE_ACTIONS:
		if str(entry.get("action", "")) == action_name:
			return entry
	return {}

func _serialize_event(event: InputEvent) -> Dictionary:
	if event is InputEventKey:
		var ke := event as InputEventKey
		var code: int = int(ke.physical_keycode if ke.physical_keycode != 0 else ke.keycode)
		if code == 0:
			return {}
		return {"type": "key", "code": code}
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == 0:
			return {}
		return {"type": "mouse", "button": int(mb.button_index)}
	if event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if jb.button_index < 0:
			return {}
		return {"type": "joy_button", "button": int(jb.button_index)}
	if event is InputEventJoypadMotion:
		var jm := event as InputEventJoypadMotion
		if jm.axis < 0 or absf(jm.axis_value) < 0.1:
			return {}
		var dir_val: float = 1.0 if jm.axis_value >= 0.0 else -1.0
		return {"type": "joy_axis", "axis": int(jm.axis), "axis_value": dir_val}
	return {}

func _deserialize_event(data: Variant) -> InputEvent:
	if not (data is Dictionary):
		return null
	var d: Dictionary = data
	var t := str(d.get("type", ""))
	if t == "key":
		var code: int = int(d.get("code", 0))
		return _make_key_event(code as Key) if code != 0 else null
	if t == "mouse":
		var btn: int = int(d.get("button", 0))
		return _make_mouse_event(btn as MouseButton) if btn != 0 else null
	if t == "joy_button":
		var jbtn: int = int(d.get("button", -1))
		return _make_joy_button_event(jbtn as JoyButton) if jbtn >= 0 else null
	if t == "joy_axis":
		var axis_idx: int = int(d.get("axis", -1))
		if axis_idx < 0:
			return null
		var axis_val: float = float(d.get("axis_value", 1.0))
		return _make_joy_axis_event(axis_idx as JoyAxis, axis_val)
	return null

func _serialize_pc_event(event: InputEvent) -> Dictionary:
	return _serialize_event(event)

func _deserialize_pc_event(data: Variant) -> InputEvent:
	return _deserialize_event(data)

func _store_custom_binding(action_name: String, serialized: Dictionary, is_joy: bool) -> void:
	var existing_var: Variant = custom_bindings.get(action_name)
	if existing_var is Dictionary:
		var existing: Dictionary = existing_var
		if existing.has("pc") or existing.has("joy"):
			var updated: Dictionary = existing.duplicate(true)
			updated["joy" if is_joy else "pc"] = serialized
			custom_bindings[action_name] = updated
			return
		var existing_type: String = str(existing.get("type", ""))
		var existing_is_joy: bool = existing_type == "joy_button" or existing_type == "joy_axis"
		if not existing_type.is_empty() and existing_is_joy != is_joy:
			var combined: Dictionary = {}
			combined["joy" if existing_is_joy else "pc"] = existing.duplicate(true)
			combined["joy" if is_joy else "pc"] = serialized
			custom_bindings[action_name] = combined
			return
	custom_bindings[action_name] = serialized

func _has_custom_binding_for_side(action_name: String, is_joy: bool) -> bool:
	var entry_var: Variant = custom_bindings.get(action_name)
	if not (entry_var is Dictionary):
		return false
	var d: Dictionary = entry_var
	if d.has("pc") or d.has("joy"):
		return d.has("joy" if is_joy else "pc")
	var t: String = str(d.get("type", ""))
	if is_joy:
		return t == "joy_button" or t == "joy_axis"
	return t == "key" or t == "mouse"

func _apply_single_custom_event(action_name: String, aliases: Array, ev: InputEvent) -> void:
	if ev == null:
		return
	var targets: Array[String] = [action_name]
	for al in aliases:
		targets.append(str(al))
	if _is_joypad_event(ev):
		for tgt in targets:
			_replace_joypad_events(tgt, [ev.duplicate()])
	elif _is_pc_event(ev):
		for tgt in targets:
			_replace_pc_events(tgt, [ev.duplicate()])

func remap_action(action_name: String, event: InputEvent) -> bool:
	var entry := _find_remap_entry(action_name)
	if entry.is_empty():
		return false
	var serialized := _serialize_event(event)
	if serialized.is_empty():
		return false
	var rebuilt := _deserialize_event(serialized)
	if rebuilt == null:
		return false
	var is_joy: bool = _is_joypad_event(rebuilt)
	_apply_single_custom_event(action_name, entry.get("aliases", []), rebuilt)
	_store_custom_binding(action_name, serialized, is_joy)
	_refresh_kbm_channels()
	if has_node("/root/GameState"):
		get_node("/root/GameState").set_setting("custom_bindings", custom_bindings)
	preset_changed.emit(current_preset)
	input_device_changed.emit(current_device)
	return true

func apply_custom_bindings(bindings: Dictionary) -> void:
	for k in bindings.keys():
		var action_name := str(k)
		var entry := _find_remap_entry(action_name)
		if entry.is_empty():
			continue
		var aliases: Array = entry.get("aliases", [])
		var raw_val: Variant = bindings[k]
		if raw_val is Dictionary:
			var d: Dictionary = raw_val
			if d.has("pc") or d.has("joy"):
				if d.has("pc"):
					_apply_single_custom_event(action_name, aliases, _deserialize_event(d["pc"]))
				if d.has("joy"):
					_apply_single_custom_event(action_name, aliases, _deserialize_event(d["joy"]))
				continue
		var ev := _deserialize_event(raw_val)
		if ev == null:
			continue
		_apply_single_custom_event(action_name, aliases, ev)
	_refresh_kbm_channels()

func reset_bindings_to_default() -> void:
	custom_bindings.clear()
	stick_deadzone = STICK_DEADZONE
	apply_pc_preset(current_preset)
	for tgt_v: Variant in _default_joypad_events.keys():
		var tgt: String = str(tgt_v)
		var stored_list: Variant = _default_joypad_events[tgt_v]
		var restored: Array[InputEvent] = []
		if stored_list is Array:
			for ev_v: Variant in (stored_list as Array):
				if ev_v is InputEvent:
					restored.append((ev_v as InputEvent).duplicate())
		_replace_joypad_events(tgt, restored)
	_apply_deadzone_to_input_map()
	if has_node("/root/GameState"):
		var gs := get_node("/root/GameState")
		gs.set_setting("custom_bindings", {})
		gs.set_setting("stick_deadzone", STICK_DEADZONE)
	preset_changed.emit(current_preset)
	input_device_changed.emit(current_device)

func _format_pc_event_label(event: InputEvent) -> String:
	if event is InputEventMouseButton:
		match (event as InputEventMouseButton).button_index:
			MOUSE_BUTTON_LEFT: return "[LMB]"
			MOUSE_BUTTON_RIGHT: return "[RMB]"
			MOUSE_BUTTON_MIDDLE: return "[MMB]"
			MOUSE_BUTTON_XBUTTON1: return "[M4]"
			MOUSE_BUTTON_XBUTTON2: return "[M5]"
			var bi: return "[M%d]" % int(bi)
	if event is InputEventKey:
		var ke := event as InputEventKey
		var code: Key = ke.physical_keycode if ke.physical_keycode != 0 else ke.keycode
		match code:
			KEY_SPACE: return "[Spazio]"
			KEY_SHIFT: return "[Shift SX]"
			KEY_TAB: return "[Tab]"
			KEY_ESCAPE: return "[Esc]"
			KEY_ALT: return "[Alt SX]"
			KEY_ENTER: return "[Invio]"
			_:
				var s := OS.get_keycode_string(code)
				return "[%s]" % (s if not s.is_empty() else str(int(code)))
	return "[?]"

func _resolve_joypad_device_family(device_type: String = "") -> String:
	if not device_type.is_empty() and device_type != DEVICE_KBM:
		return device_type
	if current_device != DEVICE_KBM:
		return current_device
	if last_joy_id >= 0:
		return _classify_joypad(last_joy_id)
	return DEVICE_GAMEPAD

func _format_joypad_event_label(event: InputEvent, device_type: String = "") -> String:
	var fam: String = _resolve_joypad_device_family(device_type)
	if event is InputEventJoypadButton:
		var btn: JoyButton = (event as InputEventJoypadButton).button_index
		match btn:
			JOY_BUTTON_A:
				match fam:
					DEVICE_PS: return "[×]"
					DEVICE_SWITCH: return "[B]"
					DEVICE_XBOX, DEVICE_STEAM_DECK: return "[A]"
					_: return "[Btn S]"
			JOY_BUTTON_B:
				match fam:
					DEVICE_PS: return "[○]"
					DEVICE_SWITCH: return "[A]"
					DEVICE_XBOX, DEVICE_STEAM_DECK: return "[B]"
					_: return "[Btn E]"
			JOY_BUTTON_X:
				match fam:
					DEVICE_PS: return "[□]"
					DEVICE_SWITCH: return "[Y]"
					DEVICE_XBOX, DEVICE_STEAM_DECK: return "[X]"
					_: return "[Btn W]"
			JOY_BUTTON_Y:
				match fam:
					DEVICE_PS: return "[△]"
					DEVICE_SWITCH: return "[X]"
					DEVICE_XBOX, DEVICE_STEAM_DECK: return "[Y]"
					_: return "[Btn N]"
			JOY_BUTTON_LEFT_SHOULDER:
				match fam:
					DEVICE_PS, DEVICE_STEAM_DECK: return "[L1]"
					DEVICE_SWITCH: return "[L]"
					_: return "[LB]"
			JOY_BUTTON_RIGHT_SHOULDER:
				match fam:
					DEVICE_PS, DEVICE_STEAM_DECK: return "[R1]"
					DEVICE_SWITCH: return "[R]"
					_: return "[RB]"
			JOY_BUTTON_LEFT_STICK:
				match fam:
					DEVICE_PS, DEVICE_STEAM_DECK: return "[L3]"
					DEVICE_SWITCH: return "[L-Stick]"
					_: return "[LS]"
			JOY_BUTTON_RIGHT_STICK:
				match fam:
					DEVICE_PS, DEVICE_STEAM_DECK: return "[R3]"
					DEVICE_SWITCH: return "[R-Stick]"
					_: return "[RS]"
			JOY_BUTTON_BACK:
				match fam:
					DEVICE_PS: return "[Share]"
					DEVICE_SWITCH: return "[-]"
					DEVICE_XBOX, DEVICE_STEAM_DECK: return "[View]"
					_: return "[Select]"
			JOY_BUTTON_START:
				match fam:
					DEVICE_PS: return "[Options]"
					DEVICE_SWITCH: return "[+]"
					DEVICE_XBOX, DEVICE_STEAM_DECK: return "[Menu]"
					_: return "[Start]"
			JOY_BUTTON_DPAD_UP: return "[D-Up]"
			JOY_BUTTON_DPAD_DOWN: return "[D-Down]"
			JOY_BUTTON_DPAD_LEFT: return "[D-Left]"
			JOY_BUTTON_DPAD_RIGHT: return "[D-Right]"
			_:
				return "[Joy %d]" % int(btn)
	if event is InputEventJoypadMotion:
		var jm := event as InputEventJoypadMotion
		match jm.axis:
			JOY_AXIS_TRIGGER_LEFT:
				match fam:
					DEVICE_PS, DEVICE_STEAM_DECK: return "[L2]"
					DEVICE_SWITCH: return "[ZL]"
					_: return "[LT]"
			JOY_AXIS_TRIGGER_RIGHT:
				match fam:
					DEVICE_PS, DEVICE_STEAM_DECK: return "[R2]"
					DEVICE_SWITCH: return "[ZR]"
					_: return "[RT]"
			JOY_AXIS_LEFT_X:
				return "[LS →]" if jm.axis_value >= 0.0 else "[LS ←]"
			JOY_AXIS_LEFT_Y:
				return "[LS ↓]" if jm.axis_value >= 0.0 else "[LS ↑]"
			JOY_AXIS_RIGHT_X:
				return "[RS →]" if jm.axis_value >= 0.0 else "[RS ←]"
			JOY_AXIS_RIGHT_Y:
				return "[RS ↓]" if jm.axis_value >= 0.0 else "[RS ↑]"
			_:
				return "[Axis %d%s]" % [int(jm.axis), "+" if jm.axis_value >= 0.0 else "-"]
	return "[?]"

func get_action_pc_binding_label(action_name: String) -> String:
	if not InputMap.has_action(action_name):
		return "[-]"
	var parts: Array[String] = []
	for ev in InputMap.action_get_events(action_name):
		if _is_pc_event(ev):
			parts.append(_format_pc_event_label(ev))
	if parts.is_empty():
		return "[-]"
	return " / ".join(parts)

func get_action_joypad_binding_label(action_name: String, device_type: String = "") -> String:
	if not InputMap.has_action(action_name):
		return "[-]"
	var parts: Array[String] = []
	for ev in InputMap.action_get_events(action_name):
		if _is_joypad_event(ev):
			parts.append(_format_joypad_event_label(ev, device_type))
	if parts.is_empty():
		return "[-]"
	return " / ".join(parts)

func get_action_binding_label(action_name: String, device_override: String = "") -> String:
	var dev: String = device_override if not device_override.is_empty() else current_device
	if dev != DEVICE_KBM:
		var joy_lbl: String = get_action_joypad_binding_label(action_name, dev)
		if joy_lbl != "[-]":
			return joy_lbl
	return get_action_pc_binding_label(action_name)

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
	_refresh_kbm_channels()

func set_pc_preset(preset_id: String) -> void:
	apply_pc_preset(preset_id)
	if not custom_bindings.is_empty():
		apply_custom_bindings(custom_bindings)
	if has_node("/root/GameState"):
		var gs := get_node("/root/GameState")
		if "input_preset" in gs and str(gs.get("input_preset")) != current_preset:
			gs.set_setting("input_preset", current_preset)
	preset_changed.emit(current_preset)

func get_move_vector_2d() -> Vector2:
	return Input.get_vector("move_left", "move_right", "move_forward", "move_back", stick_deadzone)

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
	if flat_move.length() < stick_deadzone:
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
	var active_set := get_active_glyph_set()
	var base_tbl: Dictionary = {}
	var fallback_tbl: Dictionary = GLYPHS_KBM_KB_ONLY if (current_device == DEVICE_KBM and current_preset == PRESET_KEYBOARD_ONLY) else (GLYPHS_KBM_PRIMARY if current_device == DEVICE_KBM else GLYPHS.get(current_device, GLYPHS_KBM_PRIMARY))
	if active_set != null and not active_set.glyphs.is_empty():
		base_tbl = fallback_tbl.merged(active_set.glyphs, true)
	else:
		base_tbl = fallback_tbl

	if not custom_bindings.is_empty():
		var is_joy_dev: bool = current_device != DEVICE_KBM
		var merged := base_tbl.duplicate()
		var any_override: bool = false
		for entry in REMAPPABLE_ACTIONS:
			var act := str(entry.get("action", ""))
			if _has_custom_binding_for_side(act, is_joy_dev):
				var lbl := get_action_joypad_binding_label(act, current_device) if is_joy_dev else get_action_pc_binding_label(act)
				if lbl != "[-]":
					any_override = true
					for tok in entry.get("tokens", []):
						merged[str(tok)] = lbl
		if any_override:
			return merged
	return base_tbl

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


func get_glyph_table_for_channel(ch: PlayerInputChannel) -> Dictionary:
	if ch == null or ch.profile == PlayerInputChannel.PROFILE_DEFAULT_1P:
		return _get_glyph_table()
	match ch.profile:
		PlayerInputChannel.PROFILE_KBM_ONLY:
			var base_tbl: Dictionary = GLYPHS_KBM_KB_ONLY if current_preset == PRESET_KEYBOARD_ONLY else GLYPHS_KBM_PRIMARY
			var kbm_set := get_glyph_set("kbm_only" if current_preset == PRESET_KEYBOARD_ONLY else "kbm")
			if kbm_set != null and not kbm_set.glyphs.is_empty():
				base_tbl = kbm_set.glyphs
			if not custom_bindings.is_empty():
				var merged := base_tbl.duplicate()
				for entry in REMAPPABLE_ACTIONS:
					var act := str(entry.get("action", ""))
					if _has_custom_binding_for_side(act, false):
						var lbl := get_action_pc_binding_label(act)
						for tok in entry.get("tokens", []):
							merged[str(tok)] = lbl
				return merged
			return base_tbl
		PlayerInputChannel.PROFILE_SHARED_KB_P1:
			return GLYPHS_SHARED_KB_P1
		PlayerInputChannel.PROFILE_SHARED_KB_P2:
			return GLYPHS_SHARED_KB_P2
		PlayerInputChannel.PROFILE_JOYPAD_SLOT:
			var dev_type: String = _classify_joypad(ch.joy_device_id) if ch.joy_device_id >= 0 else DEVICE_GAMEPAD
			var pad_set := get_glyph_set(dev_type)
			var pad_tbl: Dictionary = (pad_set.glyphs if (pad_set != null and not pad_set.glyphs.is_empty()) else GLYPHS.get(dev_type, GLYPHS["gamepad"])).duplicate()
			match dev_type:
				DEVICE_PS, DEVICE_STEAM_DECK:
					pad_tbl["GRAB"] = "[R3]"
				DEVICE_SWITCH:
					pad_tbl["GRAB"] = "[R-Stick]"
				_:
					pad_tbl["GRAB"] = "[RS]"
			var slot_num: int = maxi(1, ch.joypad_slot_index + 1)
			var base_lbl: String = str(pad_tbl.get("DEVICE_LABEL", "GAMEPAD"))
			pad_tbl["DEVICE_LABEL"] = "%s (PAD %d)" % [base_lbl, slot_num] if ch.joy_device_id >= 0 else "%s (PAD %d OFF)" % [base_lbl, slot_num]
			return pad_tbl
	return _get_glyph_table()


func get_device_label_for_channel(ch: PlayerInputChannel) -> String:
	return str(get_glyph_table_for_channel(ch).get("DEVICE_LABEL", "TASTIERA / MOUSE"))


func format_tokens_for_channel(template: String, ch: PlayerInputChannel) -> String:
	var out := template
	var tbl: Dictionary = get_glyph_table_for_channel(ch)
	for k in tbl.keys():
		var placeholder := "{" + str(k) + "}"
		if placeholder in out:
			out = out.replace(placeholder, str(tbl[k]))
	return out
