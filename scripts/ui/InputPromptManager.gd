extends Node

## Gestore dinamico dei prompt comandi adattativi (v0.6 + v5.1.4).
## Rileva automaticamente Tastiera/Mouse, PlayStation, Xbox, Switch o Gamepad generico
## e sostituisce i token {LIGHT}, {HEAVY}, {ATK1..4}, {GRAB}, {SUPER}, ecc.

signal input_device_changed(device_type: String)

const DEVICE_KBM := "kbm"
const DEVICE_PS := "ps"
const DEVICE_XBOX := "xbox"
const DEVICE_SWITCH := "switch"
const DEVICE_GAMEPAD := "gamepad"

var current_device: String = DEVICE_KBM
var last_joy_id: int = -1

const GLYPHS: Dictionary = {
	"kbm": {
		"LIGHT": "[Click Sx / F]",
		"HEAVY": "[Click Dx / K]",
		"ATK1": "[J / F / Click Sx]",
		"ATK2": "[K / Click Dx]",
		"ATK3": "[L]",
		"ATK4": "[U / I]",
		"JUMP": "[Spazio]",
		"INTERACT": "[E]",
		"GRAB": "[G / J+K]",
		"SPECIAL": "[U]",
		"SUPER": "[L+U / RAGE 100%]",
		"BLOCK": "[Shift]",
		"DASH": "[C]",
		"TRANSFORM": "[R]",
		"MOVELIST": "[V]",
		"HELP": "[H]",
		"PAUSE": "[Esc]",
		"SWITCH_NEXT": "[Q]",
		"AUTO_CAM": "[T]",
		"CAM_HOLD": "[Rotella / Alt + Mouse]",
		"CAM_ROT": "[J / L]",
		"MOVE": "[WASD]",
		"FWD": "[W / →]",
		"BACK": "[S / ←]",
		"HOLD": "(Tieni)",
		"DEVICE_LABEL": "TASTIERA / MOUSE",
	},
	"ps": {
		"LIGHT": "[□]",
		"HEAVY": "[△]",
		"ATK1": "[□]",
		"ATK2": "[△]",
		"ATK3": "[○]",
		"ATK4": "[R1]",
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
	var pads := Input.get_connected_joypads()
	if not pads.is_empty():
		last_joy_id = pads[0]

func _input(event: InputEvent) -> void:
	var detected := ""
	if event is InputEventKey:
		if (event as InputEventKey).pressed:
			detected = DEVICE_KBM
	elif event is InputEventMouseButton:
		if (event as InputEventMouseButton).pressed:
			detected = DEVICE_KBM
	elif event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if jb.pressed:
			last_joy_id = jb.device
			detected = _classify_joypad(jb.device)
	elif event is InputEventJoypadMotion:
		var jm := event as InputEventJoypadMotion
		if absf(jm.axis_value) > 0.35:
			last_joy_id = jm.device
			detected = _classify_joypad(jm.device)

	if not detected.is_empty() and detected != current_device:
		current_device = detected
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

func get_device_label() -> String:
	var tbl: Dictionary = GLYPHS.get(current_device, GLYPHS[DEVICE_KBM])
	return str(tbl.get("DEVICE_LABEL", "TASTIERA / MOUSE"))

func glyph(token: String) -> String:
	var tbl: Dictionary = GLYPHS.get(current_device, GLYPHS[DEVICE_KBM])
	return str(tbl.get(token, "[" + token + "]"))

func format_tokens(template: String) -> String:
	var out := template
	var tbl: Dictionary = GLYPHS.get(current_device, GLYPHS[DEVICE_KBM])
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
