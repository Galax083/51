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

const BINDING_SCOPE_PC := "pc"
const BINDING_SCOPE_GAMEPAD := "gamepad"

const DIR_UP := "up"
const DIR_DOWN := "down"
const DIR_NEUTRAL := "neutral"
const DIR_DOT_UP := 0.55
const DIR_DOT_DOWN := -0.55

const STICK_DEADZONE := 0.25
const MOUSE_FLICKER_PX := 4.0

const BINDING_SLOT_COUNT := 2

const REMAPPABLE_ACTIONS: Array[Dictionary] = [
	# Combat
	{"action": "attack_light", "category": "combat", "label": "INPUT_ACTION_ATTACK_LIGHT", "aliases": ["atk_1", "ability"], "tokens": ["LIGHT", "ATK1"]},
	{"action": "attack_heavy", "category": "combat", "label": "INPUT_ACTION_ATTACK_HEAVY", "aliases": ["atk_2"], "tokens": ["HEAVY", "ATK2"]},
	{"action": "substitution", "category": "combat", "label": "INPUT_ACTION_SUBSTITUTION", "aliases": ["atk_3"], "tokens": ["SUBSTITUTION", "ATK3"]},
	{"action": "special_move", "category": "combat", "label": "INPUT_ACTION_SPECIAL", "aliases": ["atk_4", "jankie_link"], "tokens": ["SPECIAL", "ATK4", "JANKIE_LINK"]},
	{"action": "transform_form", "category": "combat", "label": "INPUT_ACTION_TRANSFORM", "aliases": [], "tokens": ["TRANSFORM"]},
	{"action": "jump", "category": "combat", "label": "INPUT_ACTION_JUMP", "aliases": [], "tokens": ["JUMP"]},
	{"action": "dash_step", "category": "combat", "label": "INPUT_ACTION_DASH", "aliases": [], "tokens": ["DASH"]},
	{"action": "block", "category": "combat", "label": "INPUT_ACTION_BLOCK", "aliases": [], "tokens": ["BLOCK"]},
	{"action": "grab_move", "category": "combat", "label": "INPUT_ACTION_GRAB", "aliases": [], "tokens": ["GRAB"]},
	# Movement
	{"action": "move_forward", "category": "movement", "label": "INPUT_ACTION_MOVE_FORWARD", "aliases": [], "tokens": ["FWD"]},
	{"action": "move_back", "category": "movement", "label": "INPUT_ACTION_MOVE_BACK", "aliases": [], "tokens": ["BACK"]},
	{"action": "move_left", "category": "movement", "label": "INPUT_ACTION_MOVE_LEFT", "aliases": [], "tokens": []},
	{"action": "move_right", "category": "movement", "label": "INPUT_ACTION_MOVE_RIGHT", "aliases": [], "tokens": []},
	# Camera
	{"action": "cam_left", "category": "camera", "label": "INPUT_ACTION_CAM_LEFT", "aliases": [], "tokens": ["CAM_LEFT"]},
	{"action": "cam_right", "category": "camera", "label": "INPUT_ACTION_CAM_RIGHT", "aliases": [], "tokens": ["CAM_RIGHT"]},
	{"action": "cam_up", "category": "camera", "label": "INPUT_ACTION_CAM_UP", "aliases": [], "tokens": ["CAM_UP"]},
	{"action": "cam_down", "category": "camera", "label": "INPUT_ACTION_CAM_DOWN", "aliases": [], "tokens": ["CAM_DOWN"]},
	{"action": "toggle_auto_cam", "category": "camera", "label": "INPUT_ACTION_TOGGLE_AUTO_CAM", "aliases": [], "tokens": ["AUTO_CAM"]},
	{"action": "cam_orbit_hold", "category": "camera", "label": "INPUT_ACTION_CAM_ORBIT_HOLD", "aliases": [], "tokens": ["CAM_HOLD"]},
	# Hub & World
	{"action": "interact", "category": "hub_world", "label": "INPUT_ACTION_INTERACT", "aliases": [], "tokens": ["INTERACT"]},
	{"action": "hub_interact", "category": "hub_world", "label": "INPUT_ACTION_HUB_INTERACT", "aliases": [], "tokens": ["HUB_INTERACT"]},
	{"action": "hub_quick_menu", "category": "hub_world", "label": "INPUT_ACTION_HUB_QUICK_MENU", "aliases": [], "tokens": ["HUB_QUICK_MENU"]},
	{"action": "switch_next", "category": "hub_world", "label": "INPUT_ACTION_SWITCH_NEXT", "aliases": [], "tokens": ["SWITCH_NEXT"]},
	{"action": "switch_1", "category": "hub_world", "label": "INPUT_ACTION_SWITCH_1", "aliases": [], "tokens": []},
	{"action": "switch_2", "category": "hub_world", "label": "INPUT_ACTION_SWITCH_2", "aliases": [], "tokens": []},
	{"action": "switch_3", "category": "hub_world", "label": "INPUT_ACTION_SWITCH_3", "aliases": [], "tokens": []},
	{"action": "switch_4", "category": "hub_world", "label": "INPUT_ACTION_SWITCH_4", "aliases": [], "tokens": []},
	# Menus & Training
	{"action": "movelist", "category": "menus_training", "label": "INPUT_ACTION_MOVELIST", "aliases": [], "tokens": ["MOVELIST"]},
	{"action": "help", "category": "menus_training", "label": "INPUT_ACTION_HELP", "aliases": [], "tokens": ["HELP"]},
	{"action": "pause", "category": "menus_training", "label": "INPUT_ACTION_PAUSE", "aliases": [], "tokens": ["PAUSE"]},
	{"action": "training_reset", "category": "menus_training", "label": "INPUT_ACTION_TRAINING_RESET", "aliases": ["training_quick_reset"], "tokens": ["TRAINING_RESET"]},
	{"action": "training_panel", "category": "menus_training", "label": "INPUT_ACTION_TRAINING_PANEL", "aliases": ["training_panel_toggle", "training_toggle_panel"], "tokens": ["TRAINING_PANEL"]},
	{"action": "training_dummy_record", "category": "menus_training", "label": "INPUT_ACTION_TRAINING_DUMMY_RECORD", "aliases": [], "tokens": ["TRAINING_REC"]},
	{"action": "training_dummy_playback", "category": "menus_training", "label": "INPUT_ACTION_TRAINING_DUMMY_PLAYBACK", "aliases": [], "tokens": ["TRAINING_PLAY"]},
]

const GLYPH_SET_PATHS: Dictionary = {
	"kbm": "res://resources/input/glyphs_kbm.tres",
	"kbm_only": "res://resources/input/glyphs_kbm_only.tres",
	"ps": "res://resources/input/glyphs_ps.tres",
	"xbox": "res://resources/input/glyphs_xbox.tres",
	"switch": "res://resources/input/glyphs_switch.tres",
	"steam_deck": "res://resources/input/glyphs_steam_deck.tres",
	"gamepad": "res://resources/input/glyphs_gamepad.tres",
}

const TOKEN_ACTION_MAP: Dictionary = {
	"LIGHT": "attack_light",
	"ATK1": "attack_light",
	"HEAVY": "attack_heavy",
	"ATK2": "attack_heavy",
	"SUBSTITUTION": "substitution",
	"ATK3": "substitution",
	"SPECIAL": "special_move",
	"ATK4": "special_move",
	"JANKIE_LINK": "jankie_link",
	"JUMP": "jump",
	"INTERACT": "interact",
	"BLOCK": "block",
	"DASH": "dash_step",
	"TRANSFORM": "transform_form",
	"MOVELIST": "movelist",
	"HELP": "help",
	"PAUSE": "pause",
	"SWITCH_NEXT": "switch_next",
	"AUTO_CAM": "toggle_auto_cam",
	"HUB_INTERACT": "hub_interact",
	"HUB_QUICK_MENU": "hub_quick_menu",
	"TRAINING_RESET": "training_reset",
	"TRAINING_PANEL": "training_panel",
	"TRAINING_REC": "training_dummy_record",
	"TRAINING_PLAY": "training_dummy_playback",
	"CAM_HOLD": "cam_orbit_hold",
	"CAM_LEFT": "cam_left",
	"CAM_RIGHT": "cam_right",
	"CAM_UP": "cam_up",
	"CAM_DOWN": "cam_down",
}

const JOYPAD_BUTTON_GLYPHS: Dictionary = {
	"ps":
	{
		JOY_BUTTON_A: "×",
		JOY_BUTTON_B: "○",
		JOY_BUTTON_X: "□",
		JOY_BUTTON_Y: "△",
		JOY_BUTTON_BACK: "Share",
		JOY_BUTTON_START: "Options",
		JOY_BUTTON_LEFT_STICK: "L3",
		JOY_BUTTON_RIGHT_STICK: "R3",
		JOY_BUTTON_LEFT_SHOULDER: "L1",
		JOY_BUTTON_RIGHT_SHOULDER: "R1",
	},
	"xbox":
	{
		JOY_BUTTON_A: "A",
		JOY_BUTTON_B: "B",
		JOY_BUTTON_X: "X",
		JOY_BUTTON_Y: "Y",
		JOY_BUTTON_BACK: "View",
		JOY_BUTTON_START: "Menu",
		JOY_BUTTON_LEFT_STICK: "LS",
		JOY_BUTTON_RIGHT_STICK: "RS",
		JOY_BUTTON_LEFT_SHOULDER: "LB",
		JOY_BUTTON_RIGHT_SHOULDER: "RB",
	},
	"steam_deck":
	{
		JOY_BUTTON_A: "A",
		JOY_BUTTON_B: "B",
		JOY_BUTTON_X: "X",
		JOY_BUTTON_Y: "Y",
		JOY_BUTTON_BACK: "View",
		JOY_BUTTON_START: "Menu",
		JOY_BUTTON_LEFT_STICK: "L3",
		JOY_BUTTON_RIGHT_STICK: "R3",
		JOY_BUTTON_LEFT_SHOULDER: "L1",
		JOY_BUTTON_RIGHT_SHOULDER: "R1",
	},
	"switch":
	{
		JOY_BUTTON_A: "B",
		JOY_BUTTON_B: "A",
		JOY_BUTTON_X: "Y",
		JOY_BUTTON_Y: "X",
		JOY_BUTTON_BACK: "-",
		JOY_BUTTON_START: "+",
		JOY_BUTTON_LEFT_STICK: "L-Stick",
		JOY_BUTTON_RIGHT_STICK: "R-Stick",
		JOY_BUTTON_LEFT_SHOULDER: "L",
		JOY_BUTTON_RIGHT_SHOULDER: "R",
	},
	"gamepad":
	{
		JOY_BUTTON_A: "Btn S",
		JOY_BUTTON_B: "Btn E",
		JOY_BUTTON_X: "Btn W",
		JOY_BUTTON_Y: "Btn N",
		JOY_BUTTON_BACK: "Select",
		JOY_BUTTON_START: "Start",
		JOY_BUTTON_LEFT_STICK: "LS",
		JOY_BUTTON_RIGHT_STICK: "RS",
		JOY_BUTTON_LEFT_SHOULDER: "LB",
		JOY_BUTTON_RIGHT_SHOULDER: "RB",
	},
}

const JOYPAD_AXIS_GLYPHS: Dictionary = {
	"ps": {JOY_AXIS_TRIGGER_LEFT: "L2", JOY_AXIS_TRIGGER_RIGHT: "R2"},
	"xbox": {JOY_AXIS_TRIGGER_LEFT: "LT", JOY_AXIS_TRIGGER_RIGHT: "RT"},
	"steam_deck": {JOY_AXIS_TRIGGER_LEFT: "L2", JOY_AXIS_TRIGGER_RIGHT: "R2"},
	"switch": {JOY_AXIS_TRIGGER_LEFT: "ZL", JOY_AXIS_TRIGGER_RIGHT: "ZR"},
	"gamepad": {JOY_AXIS_TRIGGER_LEFT: "LT", JOY_AXIS_TRIGGER_RIGHT: "RT"},
}

const GLYPHS_KBM_PRIMARY: Dictionary = {
	"LIGHT": "[LMB]",
	"HEAVY": "[RMB]",
	"ATK1": "[LMB]",
	"ATK2": "[RMB]",
	"ATK3": "[F / M4]",
	"ATK4": "[E / M5]",
	"SUBSTITUTION": "[F / M4]",
	"JANKIE_LINK": "[E / M5]",
	"JUMP": "INPUT_KEY_SPACE",
	"INTERACT": "[E]",
	"HUB_INTERACT": "[E]",
	"HUB_QUICK_MENU": "[Tab / M]",
	"GRAB": "[G / LMB+RMB]",
	"SPECIAL": "[E / M5]",
	"SUPER": "[E / M5 / RAGE 100%]",
	"BLOCK": "[Q]",
	"DASH": "INPUT_KEY_SHIFT_L",
	"TRANSFORM": "[R]",
	"MOVELIST": "[Tab / V]",
	"HELP": "[H]",
	"PAUSE": "[Esc]",
	"TRAINING_RESET": "[Backspace]",
	"TRAINING_PANEL": "[F1]",
	"SWITCH_NEXT": "[Q]",
	"SWITCH_TAG": "[1-4] / [Q]",
	"AUTO_CAM": "[T]",
	"CAM_HOLD": "INPUT_KEY_CAM_HOLD_KBM",
	"CAM_ROT": "INPUT_KEY_CAM_HOLD_KBM",
	"CAM_LEFT": "[,]",
	"CAM_RIGHT": "[.]",
	"CAM_UP": "[PgUp]",
	"CAM_DOWN": "[PgDn]",
	"MOVE": "[WASD]",
	"FWD": "[W / ↑]",
	"BACK": "[S / ↓]",
	"HOLD": "INPUT_KEY_HOLD",
	"TRAINING_REC": "[F2]",
	"TRAINING_PLAY": "[F3]",
	"UI_CONFIRM": "INPUT_KEY_ENTER",
	"UI_CANCEL": "[Esc]",
	"UI_NAV": "INPUT_KEY_UI_NAV_KBM",
	"DEVICE_LABEL": "INPUT_DEVICE_KBM",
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
	"JUMP": "INPUT_KEY_SPACE",
	"INTERACT": "[E]",
	"HUB_INTERACT": "[E]",
	"HUB_QUICK_MENU": "[Tab / M]",
	"GRAB": "[G / J+K]",
	"SPECIAL": "[U]",
	"SUPER": "[U / L+U / RAGE 100%]",
	"BLOCK": "[I]",
	"DASH": "INPUT_KEY_SHIFT_L",
	"TRANSFORM": "[R]",
	"MOVELIST": "[Tab / V]",
	"HELP": "[H]",
	"PAUSE": "[Esc]",
	"TRAINING_RESET": "[Backspace]",
	"TRAINING_PANEL": "[F1]",
	"SWITCH_NEXT": "[Q]",
	"SWITCH_TAG": "[1-4] / [Q]",
	"AUTO_CAM": "[T]",
	"CAM_HOLD": "[,] / [.] / [PgUp] / [PgDn]",
	"CAM_ROT": "[,] / [.] / [PgUp] / [PgDn]",
	"CAM_LEFT": "[,]",
	"CAM_RIGHT": "[.]",
	"CAM_UP": "[PgUp]",
	"CAM_DOWN": "[PgDn]",
	"MOVE": "[WASD]",
	"FWD": "[W / ↑]",
	"BACK": "[S / ↓]",
	"HOLD": "INPUT_KEY_HOLD",
	"TRAINING_REC": "[F2]",
	"TRAINING_PLAY": "[F3]",
	"UI_CONFIRM": "INPUT_KEY_ENTER",
	"UI_CANCEL": "[Esc]",
	"UI_NAV": "INPUT_KEY_UI_NAV_KBM",
	"DEVICE_LABEL": "INPUT_DEVICE_KBM_ONLY",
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
	"JUMP": "INPUT_KEY_SPACE",
	"INTERACT": "[E]",
	"GRAB": "[C]",
	"SPECIAL": "[E]",
	"SUPER": "[E / RAGE 100%]",
	"BLOCK": "[Q]",
	"DASH": "INPUT_KEY_SHIFT_L",
	"TRANSFORM": "[X]",
	"MOVELIST": "[Tab / V]",
	"HELP": "[H]",
	"PAUSE": "[Esc]",
	"TRAINING_RESET": "[Backspace]",
	"TRAINING_PANEL": "[F1]",
	"SWITCH_NEXT": "[Q]",
	"AUTO_CAM": "[T]",
	"CAM_HOLD": "INPUT_KEY_ALT_L",
	"CAM_ROT": "INPUT_KEY_ALT_L",
	"MOVE": "[WASD]",
	"FWD": "[W]",
	"BACK": "[S]",
	"HOLD": "INPUT_KEY_HOLD",
	"UI_CONFIRM": "INPUT_KEY_ENTER",
	"UI_CANCEL": "[Esc]",
	"UI_NAV": "INPUT_KEY_UI_NAV_KBM",
	"DEVICE_LABEL": "INPUT_DEVICE_SHARED_KB_P1",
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
	"JUMP": "INPUT_KEY_ENTER",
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
	"TRAINING_RESET": "[Backspace]",
	"TRAINING_PANEL": "[F1]",
	"SWITCH_NEXT": "[U]",
	"AUTO_CAM": "[T]",
	"CAM_HOLD": "INPUT_KEY_ALT_L",
	"CAM_ROT": "INPUT_KEY_ALT_L",
	"MOVE": "INPUT_KEY_ARROWS",
	"FWD": "[↑]",
	"BACK": "[↓]",
	"HOLD": "INPUT_KEY_HOLD",
	"UI_CONFIRM": "INPUT_KEY_ENTER",
	"UI_CANCEL": "[Esc]",
	"UI_NAV": "INPUT_KEY_UI_NAV_KBM",
	"DEVICE_LABEL": "INPUT_DEVICE_SHARED_KB_P2",
}

const GLYPHS: Dictionary = {
	"ps":
	{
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
		"GRAB": "[□+△]",
		"SPECIAL": "[R1 / R2]",
		"SUPER": "[R2 / ○+R1]",
		"BLOCK": "[L1]",
		"DASH": "[L3]",
		"TRANSFORM": "[L2]",
		"MOVELIST": "[Share]",
		"HELP": "[Options]",
		"PAUSE": "[Options]",
		"TRAINING_RESET": "[D-Pad ←]",
		"TRAINING_PANEL": "[D-Pad →]",
		"SWITCH_NEXT": "[R1]",
		"SWITCH_TAG": "[R1]",
		"AUTO_CAM": "[R3]",
		"CAM_HOLD": "INPUT_KEY_STICK_R",
		"CAM_ROT": "INPUT_KEY_STICK_R",
		"MOVE": "INPUT_KEY_STICK_L",
		"FWD": "[↑ / Stick]",
		"BACK": "[↓ / Stick]",
		"HOLD": "INPUT_KEY_HOLD",
		"TRAINING_REC": "[R3]",
		"TRAINING_PLAY": "[L3+R3]",
		"UI_CONFIRM": "[×]",
		"UI_CANCEL": "[○]",
		"UI_NAV": "[D-Pad / Stick]",
		"DEVICE_LABEL": "PLAYSTATION",
	},
	"xbox":
	{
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
		"GRAB": "[X+Y]",
		"SPECIAL": "[RB / RT]",
		"SUPER": "[RT / B+RB]",
		"BLOCK": "[LB]",
		"DASH": "[LS]",
		"TRANSFORM": "[LT]",
		"MOVELIST": "[View]",
		"HELP": "[Menu]",
		"PAUSE": "[Menu]",
		"TRAINING_RESET": "[D-Pad ←]",
		"TRAINING_PANEL": "[D-Pad →]",
		"SWITCH_NEXT": "[RB]",
		"SWITCH_TAG": "[RB]",
		"AUTO_CAM": "[RS]",
		"CAM_HOLD": "INPUT_KEY_STICK_R",
		"CAM_ROT": "INPUT_KEY_STICK_R",
		"MOVE": "INPUT_KEY_STICK_L",
		"FWD": "[↑ / Stick]",
		"BACK": "[↓ / Stick]",
		"HOLD": "INPUT_KEY_HOLD",
		"TRAINING_REC": "[RS]",
		"TRAINING_PLAY": "[LS+RS]",
		"UI_CONFIRM": "[A]",
		"UI_CANCEL": "[B]",
		"UI_NAV": "[D-Pad / Stick]",
		"DEVICE_LABEL": "XBOX",
	},
	"switch":
	{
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
		"GRAB": "[Y+X]",
		"SPECIAL": "[R / ZR]",
		"SUPER": "[ZR / A+R]",
		"BLOCK": "[L]",
		"DASH": "[L-Stick]",
		"TRANSFORM": "[ZL]",
		"MOVELIST": "[-]",
		"HELP": "[+]",
		"PAUSE": "[+]",
		"TRAINING_RESET": "[D-Pad ←]",
		"TRAINING_PANEL": "[D-Pad →]",
		"SWITCH_NEXT": "[R]",
		"SWITCH_TAG": "[R]",
		"AUTO_CAM": "[R-Stick]",
		"CAM_HOLD": "INPUT_KEY_STICK_R",
		"CAM_ROT": "INPUT_KEY_STICK_R",
		"MOVE": "INPUT_KEY_STICK_L",
		"FWD": "[↑ / Stick]",
		"BACK": "[↓ / Stick]",
		"HOLD": "INPUT_KEY_HOLD",
		"TRAINING_REC": "[R-Stick]",
		"TRAINING_PLAY": "[L+R Stick]",
		"UI_CONFIRM": "[B]",
		"UI_CANCEL": "[A]",
		"UI_NAV": "[D-Pad / Stick]",
		"DEVICE_LABEL": "NINTENDO SWITCH",
	},
	"steam_deck":
	{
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
		"GRAB": "[X+Y]",
		"SPECIAL": "[R1 / R2]",
		"SUPER": "[R2 / B+R1]",
		"BLOCK": "[L1]",
		"DASH": "[L3]",
		"TRANSFORM": "[L2]",
		"MOVELIST": "[View]",
		"HELP": "[Menu]",
		"PAUSE": "[Menu]",
		"SWITCH_NEXT": "[R1]",
		"SWITCH_TAG": "[R1]",
		"AUTO_CAM": "[R3]",
		"CAM_HOLD": "INPUT_KEY_STICK_R",
		"CAM_ROT": "INPUT_KEY_STICK_R",
		"MOVE": "INPUT_KEY_STICK_L",
		"FWD": "[↑ / Stick]",
		"BACK": "[↓ / Stick]",
		"HOLD": "INPUT_KEY_HOLD",
		"TRAINING_RESET": "[D-Pad ←]",
		"TRAINING_PANEL": "[D-Pad →]",
		"TRAINING_REC": "[R3]",
		"TRAINING_PLAY": "[L3+R3]",
		"UI_CONFIRM": "[A]",
		"UI_CANCEL": "[B]",
		"UI_NAV": "[D-Pad / Stick]",
		"DEVICE_LABEL": "STEAM DECK",
	},
	"gamepad":
	{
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
		"GRAB": "[Btn W+Btn N]",
		"SPECIAL": "[RB / RT]",
		"SUPER": "[RT / E+RB]",
		"BLOCK": "[LB]",
		"DASH": "[LS]",
		"TRANSFORM": "[LT]",
		"MOVELIST": "[Select]",
		"HELP": "[Start]",
		"PAUSE": "[Start]",
		"TRAINING_RESET": "[D-Pad ←]",
		"TRAINING_PANEL": "[D-Pad →]",
		"SWITCH_NEXT": "[RB]",
		"SWITCH_TAG": "[RB]",
		"AUTO_CAM": "[RS]",
		"CAM_HOLD": "INPUT_KEY_STICK_R",
		"CAM_ROT": "INPUT_KEY_STICK_R",
		"MOVE": "INPUT_KEY_STICK_L",
		"FWD": "INPUT_KEY_FWD",
		"BACK": "INPUT_KEY_BACK",
		"HOLD": "INPUT_KEY_HOLD",
		"TRAINING_REC": "[R3]",
		"TRAINING_PLAY": "[L3+R3]",
		"UI_CONFIRM": "[Btn S]",
		"UI_CANCEL": "[Btn E]",
		"UI_NAV": "[D-Pad / Stick]",
		"DEVICE_LABEL": "GAMEPAD",
	},
}

var current_device: String = DEVICE_KBM
var current_preset: String = PRESET_PC_PRIMARY
var last_joy_id: int = -1
var stick_deadzone: float = STICK_DEADZONE
var vibration_enabled: bool = true
var custom_bindings: Dictionary = {}
var _default_pc_events: Dictionary = {}
var _default_gamepad_events: Dictionary = {}
var _last_remap_result: Dictionary = {}
var _connected_joypads: Dictionary = {}
var _slot_devices: Dictionary = {1: -1, 2: -1}
var _player_channels: Dictionary = {}
var _joypad_slot_devices: Dictionary = {}
var _connected_joypads_override: Array[int] = []
var _use_connected_joypads_override: bool = false
var _glyph_sets: Dictionary = {}


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_ensure_gamepad_ui_cancel()
	_ensure_grab_move_gamepad_default()
	_ensure_camera_actions()
	_ensure_training_actions()
	_snapshot_default_input_map_events()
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
			custom_bindings = normalize_custom_bindings(cb)
	apply_pc_preset(initial_preset)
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
	if has_node("/root/GameState"):
		var gs_node := get_node("/root/GameState")
		if gs_node.has_signal("locale_changed") and not gs_node.is_connected("locale_changed", _on_locale_changed):
			gs_node.connect("locale_changed", _on_locale_changed)


func _on_locale_changed(_new_locale: String) -> void:
	input_device_changed.emit(current_device)


func get_action_label(entry: Dictionary) -> String:
	return tr(str(entry.get("label", entry.get("action", ""))))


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
	if (
		"steam deck" in jname
		or "steamdeck" in jname
		or "steam virtual" in jname
		or "valve" in jname
		or "neptune" in jname
	):
		return DEVICE_STEAM_DECK
	if (
		"ps4" in jname
		or "ps5" in jname
		or "dualsense" in jname
		or "dualshock" in jname
		or "sony" in jname
		or "playstation" in jname
	):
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


func _make_key_event(
	physical_keycode: Key,
	ctrl_pressed: bool = false,
	alt_pressed: bool = false,
	shift_pressed: bool = false
) -> InputEventKey:
	var ev := InputEventKey.new()
	ev.physical_keycode = physical_keycode
	ev.ctrl_pressed = ctrl_pressed
	ev.alt_pressed = alt_pressed
	ev.shift_pressed = shift_pressed
	return ev


func _make_mouse_event(
	button_index: MouseButton,
	ctrl_pressed: bool = false,
	alt_pressed: bool = false,
	shift_pressed: bool = false
) -> InputEventMouseButton:
	var ev := InputEventMouseButton.new()
	ev.button_index = button_index
	ev.ctrl_pressed = ctrl_pressed
	ev.alt_pressed = alt_pressed
	ev.shift_pressed = shift_pressed
	return ev


func _make_joy_button_event(button_index: JoyButton) -> InputEventJoypadButton:
	var ev := InputEventJoypadButton.new()
	ev.device = -1
	ev.button_index = button_index
	return ev


func _ensure_joy_button_event(action_name: String, button_index: JoyButton, deadzone: float = 0.5) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name, deadzone)
	for ev in InputMap.action_get_events(action_name):
		if ev is InputEventJoypadButton and (ev as InputEventJoypadButton).button_index == button_index:
			return
	InputMap.action_add_event(action_name, _make_joy_button_event(button_index))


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


func _ensure_camera_actions() -> void:
	_ensure_action_bindings(
		"cam_left",
		[
			_make_key_event(KEY_COMMA),
			_make_joy_axis_event(JOY_AXIS_RIGHT_X, -1.0),
		]
	)
	_ensure_action_bindings(
		"cam_right",
		[
			_make_key_event(KEY_PERIOD),
			_make_joy_axis_event(JOY_AXIS_RIGHT_X, 1.0),
		]
	)
	_ensure_action_bindings(
		"cam_up",
		[
			_make_key_event(KEY_PAGEUP),
			_make_joy_axis_event(JOY_AXIS_RIGHT_Y, -1.0),
		]
	)
	_ensure_action_bindings(
		"cam_down",
		[
			_make_key_event(KEY_PAGEDOWN),
			_make_joy_axis_event(JOY_AXIS_RIGHT_Y, 1.0),
		]
	)


func _ensure_training_actions() -> void:
	var reset_events: Array[InputEvent] = [
		_make_key_event(KEY_BACKSPACE),
		_make_joy_button_event(JOY_BUTTON_DPAD_LEFT),
	]
	_ensure_action_bindings("training_quick_reset", reset_events)
	_ensure_action_bindings("training_reset", reset_events)
	var panel_events: Array[InputEvent] = [
		_make_key_event(KEY_F1),
		_make_joy_button_event(JOY_BUTTON_DPAD_RIGHT),
	]
	_ensure_action_bindings("training_toggle_panel", panel_events)
	_ensure_action_bindings("training_panel_toggle", panel_events)
	_ensure_action_bindings("training_panel", panel_events)
	_ensure_action_bindings(
		"training_dummy_record",
		[
			_make_key_event(KEY_F2),
			_make_joy_button_event(JOY_BUTTON_RIGHT_STICK),
		]
	)
	_ensure_action_bindings(
		"training_dummy_playback",
		[
			_make_key_event(KEY_F3),
			_make_joy_button_event(JOY_BUTTON_DPAD_UP),
		]
	)


func _ensure_action_bindings(action_name: String, events: Array[InputEvent]) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name, 0.5)
	if InputMap.action_get_events(action_name).is_empty():
		for ev: InputEvent in events:
			InputMap.action_add_event(action_name, ev)


func _replace_pc_events(action_name: String, pc_events: Array[InputEvent], deadzone: float = 0.5) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name, deadzone)
	var existing := InputMap.action_get_events(action_name)
	for ev in existing:
		if _is_pc_event(ev):
			InputMap.action_erase_event(action_name, ev)
	for ev in pc_events:
		if ev != null:
			InputMap.action_add_event(action_name, ev.duplicate())


func _replace_gamepad_events(action_name: String, gamepad_events: Array[InputEvent], deadzone: float = 0.5) -> void:
	if not InputMap.has_action(action_name):
		InputMap.add_action(action_name, deadzone)
	var existing := InputMap.action_get_events(action_name)
	for ev in existing:
		if ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
			InputMap.action_erase_event(action_name, ev)
	for ev in gamepad_events:
		if ev != null:
			InputMap.action_add_event(action_name, ev.duplicate())


func _ensure_gamepad_ui_cancel() -> void:
	if not InputMap.has_action("ui_cancel"):
		return
	for ev in InputMap.action_get_events("ui_cancel"):
		if ev is InputEventJoypadButton and (ev as InputEventJoypadButton).button_index == JOY_BUTTON_B:
			return
	InputMap.action_add_event("ui_cancel", _make_joy_button_event(JOY_BUTTON_B))


func _ensure_grab_move_gamepad_default() -> void:
	if not InputMap.has_action("grab_move"):
		return
	for ev in InputMap.action_get_events("grab_move"):
		if ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
			return
	InputMap.action_add_event("grab_move", _make_joy_button_event(JOY_BUTTON_RIGHT_STICK))


func _snapshot_default_input_map_events() -> void:
	_default_pc_events.clear()
	_default_gamepad_events.clear()
	for entry in REMAPPABLE_ACTIONS:
		var targets := _get_action_targets(entry)
		for act_name: String in targets:
			if not InputMap.has_action(act_name):
				continue
			var pc_list: Array[InputEvent] = []
			var gp_list: Array[InputEvent] = []
			for ev in InputMap.action_get_events(act_name):
				if ev is InputEventKey or ev is InputEventMouseButton:
					pc_list.append(ev.duplicate())
				elif ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
					gp_list.append(ev.duplicate())
			_default_pc_events[act_name] = pc_list
			_default_gamepad_events[act_name] = gp_list


func _restore_default_gamepad_events() -> void:
	for entry in REMAPPABLE_ACTIONS:
		var targets := _get_action_targets(entry)
		for act_name: String in targets:
			var defaults: Variant = _default_gamepad_events.get(act_name, null)
			var typed_events: Array[InputEvent] = []
			if defaults is Array:
				for ev_v: Variant in defaults as Array:
					if ev_v is InputEvent:
						typed_events.append(ev_v as InputEvent)
			if act_name == "grab_move" and typed_events.is_empty():
				typed_events.append(_make_joy_button_event(JOY_BUTTON_RIGHT_STICK))
			if defaults is Array or not typed_events.is_empty():
				_replace_gamepad_events(act_name, typed_events)


func _apply_deadzone_to_input_map() -> void:
	for act in ["move_left", "move_right", "move_forward", "move_back", "cam_left", "cam_right", "cam_up", "cam_down"]:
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
	var dev_id: int = (
		get_joypad_device_for_slot(resolved_pad_idx) if profile == PlayerInputChannel.PROFILE_JOYPAD_SLOT else -1
	)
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
					var ch: PlayerInputChannel = configure_player_channel(
						clamped_slot, PlayerInputChannel.PROFILE_JOYPAD_SLOT, clamped_slot - 1
					)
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


func _refresh_joypad_channels() -> void:
	for ch_var: Variant in _player_channels.values():
		if ch_var is PlayerInputChannel:
			var ch := ch_var as PlayerInputChannel
			if ch.profile == PlayerInputChannel.PROFILE_JOYPAD_SLOT:
				ch.refresh_joypad_cache()


func _find_remap_entry(action_name: String) -> Dictionary:
	for entry in REMAPPABLE_ACTIONS:
		if str(entry.get("action", "")) == action_name:
			return entry
	for entry in REMAPPABLE_ACTIONS:
		var aliases: Variant = entry.get("aliases", [])
		if aliases is Array and (aliases as Array).has(action_name):
			return entry
	return {}


func _get_action_targets(entry: Dictionary) -> Array[String]:
	var targets: Array[String] = []
	var primary := str(entry.get("action", ""))
	if not primary.is_empty():
		targets.append(primary)
	for al in entry.get("aliases", []):
		var alias_str := str(al)
		if not alias_str.is_empty() and not targets.has(alias_str):
			targets.append(alias_str)
	return targets


func _normalize_serialized_event(raw_ev: Variant) -> Dictionary:
	if not (raw_ev is Dictionary):
		return {}
	var d: Dictionary = raw_ev as Dictionary
	if d.is_empty():
		return {}
	var t := str(d.get("type", ""))
	match t:
		"key":
			var code := int(d.get("code", 0))
			if code == 0:
				return {}
			return {
				"type": "key",
				"code": code,
				"ctrl_pressed": bool(d.get("ctrl_pressed", false)),
				"alt_pressed": bool(d.get("alt_pressed", false)),
				"shift_pressed": bool(d.get("shift_pressed", false)),
			}
		"mouse":
			var btn := int(d.get("button", 0))
			if btn == 0:
				return {}
			return {
				"type": "mouse",
				"button": btn,
				"ctrl_pressed": bool(d.get("ctrl_pressed", false)),
				"alt_pressed": bool(d.get("alt_pressed", false)),
				"shift_pressed": bool(d.get("shift_pressed", false)),
			}
		"joy_button":
			var jbtn := int(d.get("button", -1))
			if jbtn < 0:
				return {}
			return {"type": "joy_button", "button": jbtn}
		"joy_axis":
			var axis := int(d.get("axis", -1))
			if axis < 0:
				return {}
			return {"type": "joy_axis", "axis": axis, "dir": 1 if int(d.get("dir", 1)) >= 0 else -1}
	return {}


func _normalize_binding_slots(raw_val: Variant, expected_scope: String) -> Array:
	var slots: Array = [{}, {}]
	if raw_val is Array:
		var arr: Array = raw_val as Array
		for i in range(mini(arr.size(), BINDING_SLOT_COUNT)):
			var norm_ev := _normalize_serialized_event(arr[i])
			if norm_ev.is_empty():
				continue
			if _serialized_scope(norm_ev) == expected_scope:
				slots[i] = norm_ev
		return slots
	if raw_val is Dictionary:
		var d: Dictionary = raw_val as Dictionary
		if bool(d.get("unbound", false)) or d.is_empty():
			return slots
		var norm_single := _normalize_serialized_event(d)
		if not norm_single.is_empty() and _serialized_scope(norm_single) == expected_scope:
			slots[0] = norm_single
	return slots


func normalize_custom_bindings(raw: Variant) -> Dictionary:
	if not (raw is Dictionary):
		return {}
	var src: Dictionary = raw as Dictionary
	if src.is_empty():
		return {}
	var pc_map: Dictionary = {}
	var gp_map: Dictionary = {}
	var is_scoped: bool = (
		(src.has(BINDING_SCOPE_PC) and src[BINDING_SCOPE_PC] is Dictionary)
		or (src.has(BINDING_SCOPE_GAMEPAD) and src[BINDING_SCOPE_GAMEPAD] is Dictionary)
	)
	if is_scoped:
		var raw_pc: Variant = src.get(BINDING_SCOPE_PC, {})
		if raw_pc is Dictionary:
			for k_v: Variant in (raw_pc as Dictionary).keys():
				var ev_v: Variant = (raw_pc as Dictionary)[k_v]
				if ev_v is Array or ev_v is Dictionary:
					pc_map[str(k_v)] = _normalize_binding_slots(ev_v, BINDING_SCOPE_PC)
		var raw_gp: Variant = src.get(BINDING_SCOPE_GAMEPAD, {})
		if raw_gp is Dictionary:
			for k_v: Variant in (raw_gp as Dictionary).keys():
				var ev_v: Variant = (raw_gp as Dictionary)[k_v]
				if ev_v is Array or ev_v is Dictionary:
					gp_map[str(k_v)] = _normalize_binding_slots(ev_v, BINDING_SCOPE_GAMEPAD)
	else:
		for k_v: Variant in src.keys():
			var act_key := str(k_v)
			if act_key == BINDING_SCOPE_PC or act_key == BINDING_SCOPE_GAMEPAD:
				continue
			var ev_v: Variant = src[k_v]
			if ev_v is Array:
				var pc_slots := _normalize_binding_slots(ev_v, BINDING_SCOPE_PC)
				var gp_slots := _normalize_binding_slots(ev_v, BINDING_SCOPE_GAMEPAD)
				if not (pc_slots[0] as Dictionary).is_empty() or not (pc_slots[1] as Dictionary).is_empty():
					pc_map[act_key] = pc_slots
				if not (gp_slots[0] as Dictionary).is_empty() or not (gp_slots[1] as Dictionary).is_empty():
					gp_map[act_key] = gp_slots
				continue
			if not (ev_v is Dictionary):
				continue
			var ev_dict: Dictionary = ev_v as Dictionary
			if bool(ev_dict.get("unbound", false)):
				pc_map[act_key] = [{}, {}]
				continue
			if ev_dict.has("pc") or ev_dict.has("joy"):
				if ev_dict.has("pc") and ev_dict["pc"] is Dictionary:
					var pc_norm := _normalize_serialized_event(ev_dict["pc"] as Dictionary)
					if not pc_norm.is_empty():
						pc_map[act_key] = [pc_norm, {}]
				if ev_dict.has("joy") and ev_dict["joy"] is Dictionary:
					var gp_norm := _normalize_serialized_event(ev_dict["joy"] as Dictionary)
					if not gp_norm.is_empty():
						gp_map[act_key] = [gp_norm, {}]
				continue
			var norm_ev := _normalize_serialized_event(ev_dict)
			if norm_ev.is_empty():
				continue
			var sc := _serialized_scope(norm_ev)
			if sc == BINDING_SCOPE_GAMEPAD:
				gp_map[act_key] = [norm_ev, {}]
			elif sc == BINDING_SCOPE_PC:
				pc_map[act_key] = [norm_ev, {}]
	var out: Dictionary = {}
	if not pc_map.is_empty():
		out[BINDING_SCOPE_PC] = pc_map
	if not gp_map.is_empty():
		out[BINDING_SCOPE_GAMEPAD] = gp_map
	return out


func _get_scope_bindings(scope: String) -> Dictionary:
	var scoped: Variant = custom_bindings.get(scope, null)
	if scoped is Dictionary:
		return scoped as Dictionary
	return {}


func _set_scope_binding_slots(scope: String, action_name: String, slots: Array) -> void:
	var map: Dictionary = {}
	var existing: Variant = custom_bindings.get(scope, null)
	if existing is Dictionary:
		map = (existing as Dictionary).duplicate(true)
	map[action_name] = _normalize_binding_slots(slots, scope)
	custom_bindings[scope] = map


func _clear_scope_bindings(scope: String) -> void:
	custom_bindings.erase(scope)


func _event_scope(event: InputEvent) -> String:
	if event is InputEventKey or event is InputEventMouseButton:
		return BINDING_SCOPE_PC
	if event is InputEventJoypadButton or event is InputEventJoypadMotion:
		return BINDING_SCOPE_GAMEPAD
	return ""


func _serialized_scope(data: Dictionary) -> String:
	var t := str(data.get("type", ""))
	if t == "key" or t == "mouse":
		return BINDING_SCOPE_PC
	if t == "joy_button" or t == "joy_axis":
		return BINDING_SCOPE_GAMEPAD
	return ""


func _serialized_events_equal(a: Dictionary, b: Dictionary) -> bool:
	if a.is_empty() or b.is_empty():
		return false
	var ta := str(a.get("type", ""))
	if ta != str(b.get("type", "")):
		return false
	match ta:
		"key":
			return (
				int(a.get("code", 0)) == int(b.get("code", 0))
				and bool(a.get("ctrl_pressed", false)) == bool(b.get("ctrl_pressed", false))
				and bool(a.get("alt_pressed", false)) == bool(b.get("alt_pressed", false))
				and bool(a.get("shift_pressed", false)) == bool(b.get("shift_pressed", false))
			)
		"mouse":
			return (
				int(a.get("button", 0)) == int(b.get("button", 0))
				and bool(a.get("ctrl_pressed", false)) == bool(b.get("ctrl_pressed", false))
				and bool(a.get("alt_pressed", false)) == bool(b.get("alt_pressed", false))
				and bool(a.get("shift_pressed", false)) == bool(b.get("shift_pressed", false))
			)
		"joy_button":
			return int(a.get("button", -1)) == int(b.get("button", -1))
		"joy_axis":
			return int(a.get("axis", -1)) == int(b.get("axis", -1)) and int(a.get("dir", 1)) == int(b.get("dir", 1))
	return false


func _serialize_event(event: InputEvent) -> Dictionary:
	if event is InputEventKey:
		var ke := event as InputEventKey
		var code: int = int(ke.physical_keycode if ke.physical_keycode != 0 else ke.keycode)
		if code == 0:
			return {}
		return {
			"type": "key",
			"code": code,
			"ctrl_pressed": ke.ctrl_pressed and code != KEY_CTRL,
			"alt_pressed": ke.alt_pressed and code != KEY_ALT,
			"shift_pressed": ke.shift_pressed and code != KEY_SHIFT,
		}
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == 0:
			return {}
		return {
			"type": "mouse",
			"button": int(mb.button_index),
			"ctrl_pressed": mb.ctrl_pressed,
			"alt_pressed": mb.alt_pressed,
			"shift_pressed": mb.shift_pressed,
		}
	if event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		if int(jb.button_index) < 0:
			return {}
		return {"type": "joy_button", "button": int(jb.button_index)}
	if event is InputEventJoypadMotion:
		var jm := event as InputEventJoypadMotion
		if int(jm.axis) < 0 or absf(jm.axis_value) < 0.001:
			return {}
		return {"type": "joy_axis", "axis": int(jm.axis), "dir": 1 if jm.axis_value >= 0.0 else -1}
	return {}


func _deserialize_event(data: Variant) -> InputEvent:
	if not (data is Dictionary):
		return null
	var d: Dictionary = data
	var t := str(d.get("type", ""))
	match t:
		"key":
			var code := int(d.get("code", 0))
			if code == 0:
				return null
			return _make_key_event(
				code as Key,
				bool(d.get("ctrl_pressed", false)),
				bool(d.get("alt_pressed", false)),
				bool(d.get("shift_pressed", false))
			)
		"mouse":
			var btn := int(d.get("button", 0))
			if btn == 0:
				return null
			return _make_mouse_event(
				btn as MouseButton,
				bool(d.get("ctrl_pressed", false)),
				bool(d.get("alt_pressed", false)),
				bool(d.get("shift_pressed", false))
			)
		"joy_button":
			var jbtn := int(d.get("button", -1))
			return _make_joy_button_event(jbtn as JoyButton) if jbtn >= 0 else null
		"joy_axis":
			var axis := int(d.get("axis", -1))
			if axis < 0:
				return null
			var raw_dir: Variant = d.get("dir", d.get("axis_value", 1))
			var dir_val := 1.0 if float(raw_dir) >= 0.0 else -1.0
			return _make_joy_axis_event(axis as JoyAxis, dir_val)
	return null


func _serialize_pc_event(event: InputEvent) -> Dictionary:
	if _event_scope(event) != BINDING_SCOPE_PC:
		return {}
	return _serialize_event(event)


func _deserialize_pc_event(data: Variant) -> InputEvent:
	if not (data is Dictionary) or _serialized_scope(data as Dictionary) != BINDING_SCOPE_PC:
		return null
	return _deserialize_event(data)


func _get_action_serialized_events_in_scope(action_name: String, scope: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	if not InputMap.has_action(action_name):
		return out
	for ev in InputMap.action_get_events(action_name):
		if _event_scope(ev) == scope:
			var ser := _serialize_event(ev)
			if not ser.is_empty():
				out.append(ser)
	return out


func _get_action_slots_in_scope(action_name: String, scope: String) -> Array:
	var entry := _find_remap_entry(action_name)
	var canonical := str(entry.get("action", action_name)) if not entry.is_empty() else action_name
	var scope_map := _get_scope_bindings(scope)
	if scope_map.has(canonical):
		return _normalize_binding_slots(scope_map[canonical], scope)
	var slots: Array = [{}, {}]
	var cur_events := _get_action_serialized_events_in_scope(canonical, scope)
	if cur_events.is_empty() and canonical != action_name:
		cur_events = _get_action_serialized_events_in_scope(action_name, scope)
	for i in range(mini(cur_events.size(), BINDING_SLOT_COUNT)):
		slots[i] = cur_events[i].duplicate(true)
	return slots


func _count_bound_slots(slots: Array) -> int:
	var cnt := 0
	for s_v: Variant in slots:
		if s_v is Dictionary and not (s_v as Dictionary).is_empty():
			cnt += 1
	return cnt


func _apply_slots_to_entry(entry: Dictionary, scope: String, slots: Array) -> void:
	var events: Array[InputEvent] = []
	for s_v: Variant in slots:
		if s_v is Dictionary and not (s_v as Dictionary).is_empty():
			var rebuilt := _deserialize_event(s_v)
			if rebuilt != null and _event_scope(rebuilt) == scope:
				events.append(rebuilt)
	var targets := _get_action_targets(entry)
	for tgt in targets:
		if scope == BINDING_SCOPE_GAMEPAD:
			_replace_gamepad_events(tgt, events)
		else:
			_replace_pc_events(tgt, events)


func _apply_event_to_entry(entry: Dictionary, scope: String, ev: InputEvent) -> void:
	var targets := _get_action_targets(entry)
	for tgt in targets:
		if scope == BINDING_SCOPE_GAMEPAD:
			_replace_gamepad_events(tgt, [ev])
		else:
			_replace_pc_events(tgt, [ev])


func get_last_remap_result() -> Dictionary:
	return _last_remap_result.duplicate(true)


func remap_action(action_name: String, event: InputEvent, scope: String = "", slot_index: int = -1) -> bool:
	_last_remap_result = {"ok": false}
	var entry := _find_remap_entry(action_name)
	if entry.is_empty():
		return false
	var canonical_action := str(entry.get("action", action_name))
	var replace_all_slots := slot_index < 0
	var clamped_slot := 0 if replace_all_slots else clampi(slot_index, 0, BINDING_SLOT_COUNT - 1)
	if event is InputEventJoypadMotion:
		var jm := event as InputEventJoypadMotion
		if absf(jm.axis_value) < stick_deadzone:
			return false
	var detected_scope := _event_scope(event)
	if detected_scope.is_empty():
		return false
	var target_scope := scope if not scope.is_empty() else detected_scope
	if target_scope != detected_scope:
		return false
	var serialized := _serialize_event(event)
	if serialized.is_empty():
		return false
	var rebuilt := _deserialize_event(serialized)
	if rebuilt == null:
		return false
	# Cattura gli slot attuali dell'azione target (preservando lo slot secondario/primario opposto se slot_index >= 0)
	var target_slots := _get_action_slots_in_scope(canonical_action, target_scope)
	var prev_serialized: Dictionary = (target_slots[clamped_slot] as Dictionary).duplicate(true) if target_slots[clamped_slot] is Dictionary else {}
	var other_slot_idx := 1 - clamped_slot
	if not replace_all_slots and target_slots[other_slot_idx] is Dictionary and _serialized_events_equal(target_slots[other_slot_idx] as Dictionary, serialized):
		target_slots[other_slot_idx] = {}

	# Rileva conflitto nello stesso device scope (a livello di singolo slot) e scambia automaticamente
	var conflict_entry: Dictionary = {}
	var conflict_slot_idx := -1
	for other_entry in REMAPPABLE_ACTIONS:
		var other_act := str(other_entry.get("action", ""))
		if other_act == canonical_action:
			continue
		var other_slots := _get_action_slots_in_scope(other_act, target_scope)
		for si in range(BINDING_SLOT_COUNT):
			if other_slots[si] is Dictionary and _serialized_events_equal(other_slots[si] as Dictionary, serialized):
				conflict_entry = other_entry
				conflict_slot_idx = si
				break
		if not conflict_entry.is_empty():
			break

	var swapped := false
	var swapped_action := ""
	var swapped_action_label := ""
	var swapped_to_label := ""
	var preferred_pad_dev := get_preferred_gamepad_device_type()

	if not conflict_entry.is_empty() and conflict_slot_idx >= 0:
		var conflict_act := str(conflict_entry.get("action", ""))
		var conflict_slots := _get_action_slots_in_scope(conflict_act, target_scope)
		if not prev_serialized.is_empty() and not _serialized_events_equal(prev_serialized, serialized):
			var prev_rebuilt := _deserialize_event(prev_serialized)
			if prev_rebuilt != null:
				conflict_slots[conflict_slot_idx] = prev_serialized
				swapped_action = conflict_act
				swapped_action_label = get_action_label(conflict_entry)
				_apply_slots_to_entry(conflict_entry, target_scope, conflict_slots)
				_set_scope_binding_slots(target_scope, swapped_action, conflict_slots)
				swapped = true
				swapped_to_label = (
					_format_gamepad_event_label(prev_rebuilt, preferred_pad_dev)
					if target_scope == BINDING_SCOPE_GAMEPAD
					else _format_pc_event_label(prev_rebuilt)
				)
		elif conflict_act != "pause" or _count_bound_slots(conflict_slots) > 1:
			conflict_slots[conflict_slot_idx] = {}
			_apply_slots_to_entry(conflict_entry, target_scope, conflict_slots)
			_set_scope_binding_slots(target_scope, conflict_act, conflict_slots)

	if replace_all_slots:
		target_slots = [serialized, {}]
	else:
		target_slots[clamped_slot] = serialized
	_apply_slots_to_entry(entry, target_scope, target_slots)
	_set_scope_binding_slots(target_scope, canonical_action, target_slots)

	if target_scope == BINDING_SCOPE_PC:
		_refresh_kbm_channels()
	else:
		_refresh_joypad_channels()
	if has_node("/root/GameState"):
		get_node("/root/GameState").set_setting("custom_bindings", custom_bindings)

	var new_label := (
		_format_gamepad_event_label(rebuilt, preferred_pad_dev)
		if target_scope == BINDING_SCOPE_GAMEPAD
		else _format_pc_event_label(rebuilt)
	)
	_last_remap_result = {
		"ok": true,
		"action": canonical_action,
		"action_label": get_action_label(entry),
		"scope": target_scope,
		"slot": clamped_slot,
		"new_label": new_label,
		"swapped": swapped,
		"swapped_action": swapped_action,
		"swapped_action_label": swapped_action_label,
		"swapped_to_label": swapped_to_label,
	}
	preset_changed.emit(current_preset)
	input_device_changed.emit(current_device)
	return true


func unbind_action(action_name: String, scope: String = BINDING_SCOPE_PC, slot_index: int = -1) -> bool:
	_last_remap_result = {"ok": false}
	var entry := _find_remap_entry(action_name)
	if entry.is_empty():
		return false
	var canonical_action := str(entry.get("action", action_name))
	var target_scope := BINDING_SCOPE_GAMEPAD if scope == BINDING_SCOPE_GAMEPAD else BINDING_SCOPE_PC
	var slots := _get_action_slots_in_scope(canonical_action, target_scope)

	var next_slots: Array = slots.duplicate(true)
	if slot_index >= 0 and slot_index < BINDING_SLOT_COUNT:
		next_slots[slot_index] = {}
	else:
		next_slots = [{}, {}]

	# Protezione pausa: impedisce di lasciare l'azione pause completamente priva di binding nello scope
	if canonical_action == "pause" and _count_bound_slots(next_slots) == 0:
		_last_remap_result = {
			"ok": false,
			"blocked": true,
			"reason": "pause_protected",
			"action": canonical_action,
			"action_label": get_action_label(entry),
			"scope": target_scope,
		}
		return false

	_apply_slots_to_entry(entry, target_scope, next_slots)
	_set_scope_binding_slots(target_scope, canonical_action, next_slots)

	if target_scope == BINDING_SCOPE_PC:
		_refresh_kbm_channels()
	else:
		_refresh_joypad_channels()
	if has_node("/root/GameState"):
		get_node("/root/GameState").set_setting("custom_bindings", custom_bindings)

	_last_remap_result = {
		"ok": true,
		"unbound": true,
		"action": canonical_action,
		"action_label": get_action_label(entry),
		"scope": target_scope,
		"slot": slot_index,
		"new_label": "[-]",
		"swapped": false,
	}
	preset_changed.emit(current_preset)
	input_device_changed.emit(current_device)
	return true


func apply_custom_bindings(bindings: Dictionary) -> void:
	var normalized := normalize_custom_bindings(bindings)
	custom_bindings = normalized.duplicate(true)
	var pc_map: Dictionary = _get_scope_bindings(BINDING_SCOPE_PC)
	for k in pc_map.keys():
		var action_name := str(k)
		var entry := _find_remap_entry(action_name)
		if entry.is_empty():
			continue
		var slots := _normalize_binding_slots(pc_map[k], BINDING_SCOPE_PC)
		if str(entry.get("action", "")) == "pause" and _count_bound_slots(slots) == 0:
			continue
		_apply_slots_to_entry(entry, BINDING_SCOPE_PC, slots)
	var gp_map: Dictionary = _get_scope_bindings(BINDING_SCOPE_GAMEPAD)
	for k in gp_map.keys():
		var action_name := str(k)
		var entry := _find_remap_entry(action_name)
		if entry.is_empty():
			continue
		var slots := _normalize_binding_slots(gp_map[k], BINDING_SCOPE_GAMEPAD)
		if str(entry.get("action", "")) == "pause" and _count_bound_slots(slots) == 0:
			continue
		_apply_slots_to_entry(entry, BINDING_SCOPE_GAMEPAD, slots)
	_refresh_kbm_channels()
	_refresh_joypad_channels()


func reset_pc_bindings_to_default() -> void:
	_clear_scope_bindings(BINDING_SCOPE_PC)
	apply_pc_preset(current_preset)
	if has_node("/root/GameState"):
		get_node("/root/GameState").set_setting("custom_bindings", custom_bindings)
	preset_changed.emit(current_preset)
	input_device_changed.emit(current_device)


func reset_gamepad_bindings_to_default() -> void:
	_clear_scope_bindings(BINDING_SCOPE_GAMEPAD)
	_restore_default_gamepad_events()
	_refresh_joypad_channels()
	if has_node("/root/GameState"):
		get_node("/root/GameState").set_setting("custom_bindings", custom_bindings)
	preset_changed.emit(current_preset)
	input_device_changed.emit(current_device)


func reset_bindings_to_default() -> void:
	custom_bindings.clear()
	stick_deadzone = STICK_DEADZONE
	apply_pc_preset(current_preset)
	_restore_default_gamepad_events()
	_refresh_joypad_channels()
	_apply_deadzone_to_input_map()
	if has_node("/root/GameState"):
		var gs := get_node("/root/GameState")
		gs.set_setting("custom_bindings", {})
		gs.set_setting("stick_deadzone", STICK_DEADZONE)
	preset_changed.emit(current_preset)
	input_device_changed.emit(current_device)


func get_preferred_gamepad_device_type() -> String:
	if current_device in [DEVICE_PS, DEVICE_XBOX, DEVICE_SWITCH, DEVICE_STEAM_DECK, DEVICE_GAMEPAD]:
		return current_device
	if last_joy_id >= 0:
		return _classify_joypad(last_joy_id)
	return DEVICE_PS


func _format_modifier_prefix(ctrl_pressed: bool, alt_pressed: bool, shift_pressed: bool) -> String:
	var mods: Array[String] = []
	if ctrl_pressed:
		mods.append("Ctrl")
	if alt_pressed:
		mods.append("Alt")
	if shift_pressed:
		mods.append("Shift")
	return ("%s+" % "+".join(mods)) if not mods.is_empty() else ""


func _format_pc_event_raw(event: InputEvent) -> String:
	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		var prefix := _format_modifier_prefix(mb.ctrl_pressed, mb.alt_pressed, mb.shift_pressed)
		var base := ""
		match mb.button_index:
			MOUSE_BUTTON_LEFT:
				base = "LMB"
			MOUSE_BUTTON_RIGHT:
				base = "RMB"
			MOUSE_BUTTON_MIDDLE:
				base = "MMB"
			MOUSE_BUTTON_XBUTTON1:
				base = "M4"
			MOUSE_BUTTON_XBUTTON2:
				base = "M5"
			var bi:
				base = "M%d" % int(bi)
		return prefix + base
	if event is InputEventKey:
		var ke := event as InputEventKey
		var code: Key = ke.physical_keycode if ke.physical_keycode != 0 else ke.keycode
		var prefix := _format_modifier_prefix(
			ke.ctrl_pressed and code != KEY_CTRL,
			ke.alt_pressed and code != KEY_ALT,
			ke.shift_pressed and code != KEY_SHIFT
		)
		var base := ""
		match code:
			KEY_SPACE:
				base = _strip_brackets(tr("INPUT_KEY_SPACE"))
			KEY_SHIFT:
				base = _strip_brackets(tr("INPUT_KEY_SHIFT_L"))
			KEY_CTRL:
				base = "Ctrl"
			KEY_TAB:
				base = "Tab"
			KEY_ESCAPE:
				base = "Esc"
			KEY_ALT:
				base = _strip_brackets(tr("INPUT_KEY_ALT_L"))
			KEY_ENTER, KEY_KP_ENTER:
				base = _strip_brackets(tr("INPUT_KEY_ENTER"))
			KEY_BACKSPACE:
				base = "Backspace"
			KEY_DELETE:
				base = "Del"
			KEY_F1:
				base = "F1"
			KEY_COMMA:
				base = ","
			KEY_PERIOD:
				base = "."
			KEY_PAGEUP:
				base = "PgUp"
			KEY_PAGEDOWN:
				base = "PgDn"
			KEY_UP:
				base = "↑"
			KEY_DOWN:
				base = "↓"
			KEY_LEFT:
				base = "←"
			KEY_RIGHT:
				base = "→"
			_:
				var s := OS.get_keycode_string(code)
				base = s if not s.is_empty() else str(int(code))
		return prefix + base
	return "?"


func _format_pc_event_label(event: InputEvent) -> String:
	return "[%s]" % _format_pc_event_raw(event)


func _format_joypad_event_raw(event: InputEvent, device_type: String) -> String:
	var dev := device_type if JOYPAD_BUTTON_GLYPHS.has(device_type) else DEVICE_GAMEPAD
	if event is InputEventJoypadButton:
		var jb := event as InputEventJoypadButton
		var bmap: Dictionary = JOYPAD_BUTTON_GLYPHS.get(dev, JOYPAD_BUTTON_GLYPHS[DEVICE_GAMEPAD])
		if bmap.has(jb.button_index):
			return str(bmap[jb.button_index])
		match jb.button_index:
			JOY_BUTTON_DPAD_UP: return "D-Pad ↑"
			JOY_BUTTON_DPAD_DOWN: return "D-Pad ↓"
			JOY_BUTTON_DPAD_LEFT: return "D-Pad ←"
			JOY_BUTTON_DPAD_RIGHT: return "D-Pad →"
		return "Btn %d" % int(jb.button_index)
	if event is InputEventJoypadMotion:
		var jm := event as InputEventJoypadMotion
		var amap: Dictionary = JOYPAD_AXIS_GLYPHS.get(dev, JOYPAD_AXIS_GLYPHS[DEVICE_GAMEPAD])
		if amap.has(jm.axis):
			return str(amap[jm.axis])
		return "Axis %d" % int(jm.axis)
	return ""


func _resolve_action_raw_parts(action_name: String, device_type: String) -> Array[String]:
	var parts: Array[String] = []
	if not InputMap.has_action(action_name):
		return parts
	for ev in InputMap.action_get_events(action_name):
		var raw := ""
		if device_type == DEVICE_KBM:
			if ev is InputEventKey or ev is InputEventMouseButton:
				raw = _format_pc_event_raw(ev)
		else:
			if ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
				raw = _format_joypad_event_raw(ev, device_type)
		if not raw.is_empty() and not parts.has(raw):
			parts.append(raw)
	return parts


func _resolve_action_glyph(action_name: String, device_type: String) -> String:
	var parts := _resolve_action_raw_parts(action_name, device_type)
	if parts.is_empty():
		return ""
	return "[%s]" % " / ".join(parts)


func _strip_brackets(label: String) -> String:
	var s := label.strip_edges()
	if s.begins_with("[") and s.ends_with("]") and s.length() >= 2:
		return s.substr(1, s.length() - 2)
	return s


func _compact_glyph(raw: String) -> String:
	var had_brackets := raw.begins_with("[") and raw.ends_with("]") and raw.length() >= 2
	var inner := _strip_brackets(raw) if had_brackets else raw
	if " / " in inner:
		inner = inner.split(" / ")[0]
	inner = inner.replace("Shift SX", "Shift").replace("Backspace", "Bksp").replace("Alt SX", "Alt")
	return ("[%s]" % inner) if had_brackets else inner


func _resolve_live_glyph_table(device_type: String, base_tbl: Dictionary) -> Dictionary:
	var merged := base_tbl.duplicate()
	for tok_v in TOKEN_ACTION_MAP.keys():
		var tok := str(tok_v)
		var act := str(TOKEN_ACTION_MAP[tok_v])
		if InputMap.has_action(act):
			var resolved := _resolve_action_glyph(act, device_type)
			if not resolved.is_empty():
				merged[tok] = resolved
			elif tok != "CAM_HOLD" or device_type == DEVICE_KBM:
				merged[tok] = "[-]"

	var light_parts := _resolve_action_raw_parts("attack_light", device_type)
	var heavy_parts := _resolve_action_raw_parts("attack_heavy", device_type)
	var light_primary := (
		light_parts[0] if not light_parts.is_empty() else _strip_brackets(str(merged.get("LIGHT", "L")))
	)
	var heavy_primary := (
		heavy_parts[0] if not heavy_parts.is_empty() else _strip_brackets(str(merged.get("HEAVY", "H")))
	)
	var chord := "%s+%s" % [light_primary, heavy_primary]
	var grab_parts := _resolve_action_raw_parts("grab_move", device_type)
	if not grab_parts.is_empty():
		merged["GRAB"] = "[%s / %s]" % [" / ".join(grab_parts), chord]
	else:
		merged["GRAB"] = "[%s]" % chord

	if device_type == DEVICE_KBM:
		var mf := _resolve_action_raw_parts("move_forward", DEVICE_KBM)
		var ml := _resolve_action_raw_parts("move_left", DEVICE_KBM)
		var mb := _resolve_action_raw_parts("move_back", DEVICE_KBM)
		var mr := _resolve_action_raw_parts("move_right", DEVICE_KBM)
		if not mf.is_empty() and not ml.is_empty() and not mb.is_empty() and not mr.is_empty():
			if mf[0] == "W" and ml[0] == "A" and mb[0] == "S" and mr[0] == "D":
				merged["MOVE"] = "[WASD]"
			else:
				merged["MOVE"] = "[%s/%s/%s/%s]" % [mf[0], ml[0], mb[0], mr[0]]
		else:
			merged["MOVE"] = "[-]"
		if current_preset == PRESET_KEYBOARD_ONLY:
			var cl := _resolve_action_raw_parts("cam_left", DEVICE_KBM)
			var cr := _resolve_action_raw_parts("cam_right", DEVICE_KBM)
			var cu := _resolve_action_raw_parts("cam_up", DEVICE_KBM)
			var cd := _resolve_action_raw_parts("cam_down", DEVICE_KBM)
			var cam_parts: Array[String] = []
			if not cl.is_empty():
				cam_parts.append(cl[0])
			if not cr.is_empty():
				cam_parts.append(cr[0])
			if not cu.is_empty():
				cam_parts.append(cu[0])
			if not cd.is_empty():
				cam_parts.append(cd[0])
			if not cam_parts.is_empty():
				merged["CAM_ROT"] = "[%s]" % "/".join(cam_parts)
		var sw1 := _resolve_action_raw_parts("switch_1", DEVICE_KBM)
		var sw4 := _resolve_action_raw_parts("switch_4", DEVICE_KBM)
		var sw_next := str(merged.get("SWITCH_NEXT", "[Q]"))
		if not sw1.is_empty() and not sw4.is_empty():
			merged["SWITCH_TAG"] = "[%s-%s] / %s" % [sw1[0], sw4[0], sw_next]
		else:
			merged["SWITCH_TAG"] = sw_next
	else:
		merged["SWITCH_TAG"] = str(merged.get("SWITCH_NEXT", "[RB]"))
	return merged


func _format_joypad_event_label(event: InputEvent, device_type: String = "") -> String:
	return _format_gamepad_event_label(event, device_type)


func _format_gamepad_event_label(event: InputEvent, device_type: String = "") -> String:
	var dev := device_type if not device_type.is_empty() else get_preferred_gamepad_device_type()
	var res: String = "[?]"
	if event is InputEventJoypadButton:
		var btn: JoyButton = (event as InputEventJoypadButton).button_index
		match btn:
			JOY_BUTTON_A:
				match dev:
					DEVICE_PS:
						res = "[×]"
					DEVICE_XBOX, DEVICE_STEAM_DECK:
						res = "[A]"
					DEVICE_SWITCH:
						res = "[B]"
					_:
						res = "[Btn S]"
			JOY_BUTTON_B:
				match dev:
					DEVICE_PS:
						res = "[○]"
					DEVICE_XBOX, DEVICE_STEAM_DECK:
						res = "[B]"
					DEVICE_SWITCH:
						res = "[A]"
					_:
						res = "[Btn E]"
			JOY_BUTTON_X:
				match dev:
					DEVICE_PS:
						res = "[□]"
					DEVICE_XBOX, DEVICE_STEAM_DECK:
						res = "[X]"
					DEVICE_SWITCH:
						res = "[Y]"
					_:
						res = "[Btn W]"
			JOY_BUTTON_Y:
				match dev:
					DEVICE_PS:
						res = "[△]"
					DEVICE_XBOX, DEVICE_STEAM_DECK:
						res = "[Y]"
					DEVICE_SWITCH:
						res = "[X]"
					_:
						res = "[Btn N]"
			JOY_BUTTON_BACK:
				match dev:
					DEVICE_PS:
						res = "[Share]"
					DEVICE_XBOX, DEVICE_STEAM_DECK:
						res = "[View]"
					DEVICE_SWITCH:
						res = "[-]"
					_:
						res = "[Select]"
			JOY_BUTTON_GUIDE:
				match dev:
					DEVICE_PS:
						res = "[PS]"
					DEVICE_XBOX:
						res = "[Xbox]"
					DEVICE_STEAM_DECK:
						res = "[Steam]"
					_:
						res = "[Home]"
			JOY_BUTTON_START:
				match dev:
					DEVICE_PS:
						res = "[Options]"
					DEVICE_XBOX, DEVICE_STEAM_DECK:
						res = "[Menu]"
					DEVICE_SWITCH:
						res = "[+]"
					_:
						res = "[Start]"
			JOY_BUTTON_LEFT_STICK:
				match dev:
					DEVICE_PS, DEVICE_STEAM_DECK:
						res = "[L3]"
					DEVICE_SWITCH:
						res = "[L-Stick]"
					_:
						res = "[LS]"
			JOY_BUTTON_RIGHT_STICK:
				match dev:
					DEVICE_PS, DEVICE_STEAM_DECK:
						res = "[R3]"
					DEVICE_SWITCH:
						res = "[R-Stick]"
					_:
						res = "[RS]"
			JOY_BUTTON_LEFT_SHOULDER:
				match dev:
					DEVICE_PS, DEVICE_STEAM_DECK:
						res = "[L1]"
					DEVICE_SWITCH:
						res = "[L]"
					_:
						res = "[LB]"
			JOY_BUTTON_RIGHT_SHOULDER:
				match dev:
					DEVICE_PS, DEVICE_STEAM_DECK:
						res = "[R1]"
					DEVICE_SWITCH:
						res = "[R]"
					_:
						res = "[RB]"
			JOY_BUTTON_DPAD_UP:
				res = "[D-Pad ↑]"
			JOY_BUTTON_DPAD_DOWN:
				res = "[D-Pad ↓]"
			JOY_BUTTON_DPAD_LEFT:
				res = "[D-Pad ←]"
			JOY_BUTTON_DPAD_RIGHT:
				res = "[D-Pad →]"
			JOY_BUTTON_MISC1:
				match dev:
					DEVICE_PS:
						res = "[Mic]"
					DEVICE_XBOX:
						res = "[Share]"
					DEVICE_SWITCH:
						res = "[Capture]"
					_:
						res = "[Misc]"
			_:
				res = "[Btn %d]" % int(btn)
		return res
	if event is InputEventJoypadMotion:
		var jm := event as InputEventJoypadMotion
		var pos := jm.axis_value >= 0.0
		match jm.axis:
			JOY_AXIS_TRIGGER_LEFT:
				match dev:
					DEVICE_PS, DEVICE_STEAM_DECK:
						res = "[L2]"
					DEVICE_SWITCH:
						res = "[ZL]"
					_:
						res = "[LT]"
			JOY_AXIS_TRIGGER_RIGHT:
				match dev:
					DEVICE_PS, DEVICE_STEAM_DECK:
						res = "[R2]"
					DEVICE_SWITCH:
						res = "[ZR]"
					_:
						res = "[RT]"
			JOY_AXIS_LEFT_X:
				res = "[Stick Sx →]" if pos else "[Stick Sx ←]"
			JOY_AXIS_LEFT_Y:
				res = "[Stick Sx ↓]" if pos else "[Stick Sx ↑]"
			JOY_AXIS_RIGHT_X:
				res = "[Stick Dx →]" if pos else "[Stick Dx ←]"
			JOY_AXIS_RIGHT_Y:
				res = "[Stick Dx ↓]" if pos else "[Stick Dx ↑]"
			_:
				res = "[Axis %d %s]" % [int(jm.axis), "+" if pos else "-"]
		return res
	return res


func get_action_slot_binding_label(
	action_name: String, scope: String = BINDING_SCOPE_PC, slot_index: int = 0, device_type: String = ""
) -> String:
	var clamped_slot := clampi(slot_index, 0, BINDING_SLOT_COUNT - 1)
	var slots := _get_action_slots_in_scope(action_name, scope)
	var slot_data: Variant = slots[clamped_slot]
	if not (slot_data is Dictionary) or (slot_data as Dictionary).is_empty():
		return "[-]"
	var ev := _deserialize_event(slot_data)
	if ev == null:
		return "[-]"
	if scope == BINDING_SCOPE_GAMEPAD:
		return _format_gamepad_event_label(ev, device_type)
	return _format_pc_event_label(ev)


func get_action_binding_label(
	action_name: String, scope: String = BINDING_SCOPE_PC, device_type: String = ""
) -> String:
	var entry := _find_remap_entry(action_name)
	var target_act := str(entry.get("action", action_name)) if not entry.is_empty() else action_name
	if not InputMap.has_action(target_act):
		target_act = action_name
	if not InputMap.has_action(target_act):
		return "[-]"
	var parts: Array[String] = []
	for ev in InputMap.action_get_events(target_act):
		if scope == BINDING_SCOPE_GAMEPAD:
			if ev is InputEventJoypadButton or ev is InputEventJoypadMotion:
				var lbl := _format_gamepad_event_label(ev, device_type)
				if not parts.has(lbl):
					parts.append(lbl)
		else:
			if ev is InputEventKey or ev is InputEventMouseButton:
				var lbl := _format_pc_event_label(ev)
				if not parts.has(lbl):
					parts.append(lbl)
	if parts.is_empty():
		return "[-]"
	return " / ".join(parts)


func get_action_pc_binding_label(action_name: String) -> String:
	return get_action_binding_label(action_name, BINDING_SCOPE_PC)


func get_action_joypad_binding_label(action_name: String, device_type: String = "") -> String:
	return get_action_binding_label(action_name, BINDING_SCOPE_GAMEPAD, device_type)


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
	_replace_pc_events("transform_form", [_make_key_event(KEY_R)])
	_replace_pc_events("move_forward", [_make_key_event(KEY_W), _make_key_event(KEY_UP)], stick_deadzone)
	_replace_pc_events("move_back", [_make_key_event(KEY_S), _make_key_event(KEY_DOWN)], stick_deadzone)
	_replace_pc_events("move_left", [_make_key_event(KEY_A), _make_key_event(KEY_LEFT)], stick_deadzone)
	_replace_pc_events("move_right", [_make_key_event(KEY_D), _make_key_event(KEY_RIGHT)], stick_deadzone)
	_replace_pc_events("cam_left", [_make_key_event(KEY_COMMA)], stick_deadzone)
	_replace_pc_events("cam_right", [_make_key_event(KEY_PERIOD)], stick_deadzone)
	_replace_pc_events("cam_up", [_make_key_event(KEY_PAGEUP)], stick_deadzone)
	_replace_pc_events("cam_down", [_make_key_event(KEY_PAGEDOWN)], stick_deadzone)
	_replace_pc_events("toggle_auto_cam", [_make_key_event(KEY_T)])
	_replace_pc_events("interact", [_make_key_event(KEY_E)])
	_replace_pc_events("hub_interact", [_make_key_event(KEY_E)])
	_replace_pc_events("hub_quick_menu", [_make_key_event(KEY_TAB), _make_key_event(KEY_M)])
	_replace_pc_events("switch_next", [_make_key_event(KEY_Q)])
	_replace_pc_events("switch_1", [_make_key_event(KEY_1)])
	_replace_pc_events("switch_2", [_make_key_event(KEY_2)])
	_replace_pc_events("switch_3", [_make_key_event(KEY_3)])
	_replace_pc_events("switch_4", [_make_key_event(KEY_4)])
	_replace_pc_events("movelist", [_make_key_event(KEY_TAB), _make_key_event(KEY_V)])
	_replace_pc_events("help", [_make_key_event(KEY_H)])
	_replace_pc_events("pause", [_make_key_event(KEY_ESCAPE)])
	_replace_pc_events("training_reset", [_make_key_event(KEY_BACKSPACE)])
	_ensure_joy_button_event("training_reset", JOY_BUTTON_DPAD_LEFT)
	_replace_pc_events("training_quick_reset", [_make_key_event(KEY_BACKSPACE)])
	_replace_pc_events("training_panel", [_make_key_event(KEY_F1)])
	_ensure_joy_button_event("training_panel", JOY_BUTTON_DPAD_RIGHT)
	_replace_pc_events("training_panel_toggle", [_make_key_event(KEY_F1)])
	_ensure_joy_button_event("training_panel_toggle", JOY_BUTTON_DPAD_RIGHT)
	_replace_pc_events("training_toggle_panel", [_make_key_event(KEY_F1)])
	_replace_pc_events("training_dummy_record", [_make_key_event(KEY_F2)])
	_replace_pc_events("training_dummy_playback", [_make_key_event(KEY_F3)])
	_replace_pc_events("cam_orbit_hold", [_make_key_event(KEY_ALT), _make_mouse_event(MOUSE_BUTTON_MIDDLE)])
	_refresh_kbm_channels()


func set_pc_preset(preset_id: String) -> void:
	apply_pc_preset(preset_id)
	_clear_scope_bindings(BINDING_SCOPE_PC)
	if has_node("/root/GameState"):
		var gs := get_node("/root/GameState")
		gs.set_setting("custom_bindings", custom_bindings)
		if "input_preset" in gs and str(gs.get("input_preset")) != current_preset:
			gs.set_setting("input_preset", current_preset)
	preset_changed.emit(current_preset)
	input_device_changed.emit(current_device)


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
		DIR_UP:
			return "↑"
		DIR_DOWN:
			return "↓"
		_:
			return "N"


func _get_glyph_table() -> Dictionary:
	var active_set := get_active_glyph_set()
	var base_tbl: Dictionary = {}
	var fallback_tbl: Dictionary = (
		GLYPHS_KBM_KB_ONLY
		if (current_device == DEVICE_KBM and current_preset == PRESET_KEYBOARD_ONLY)
		else (GLYPHS_KBM_PRIMARY if current_device == DEVICE_KBM else GLYPHS.get(current_device, GLYPHS_KBM_PRIMARY))
	)
	if active_set != null and not active_set.glyphs.is_empty():
		base_tbl = fallback_tbl.merged(active_set.glyphs, true)
	else:
		base_tbl = fallback_tbl
	return _resolve_live_glyph_table(current_device, base_tbl)


func _translate_glyph_value(raw_val: String) -> String:
	return tr(raw_val)


func get_device_label() -> String:
	return _translate_glyph_value(str(_get_glyph_table().get("DEVICE_LABEL", "INPUT_DEVICE_KBM")))


func glyph(token: String, compact: bool = false) -> String:
	var raw := _translate_glyph_value(str(_get_glyph_table().get(token, "[" + token + "]")))
	return _compact_glyph(raw) if compact else raw


func format_tokens(template: String, compact: bool = false) -> String:
	var out := template
	var tbl := _get_glyph_table()
	for k in tbl.keys():
		var placeholder := "{" + str(k) + "}"
		if placeholder in out:
			var val := _translate_glyph_value(str(tbl[k]))
			out = out.replace(placeholder, _compact_glyph(val) if compact else val)
	return out


func format_tokens_compact(template: String) -> String:
	return format_tokens(template, true)


func format_steps(steps: Array) -> String:
	var parts: Array[String] = []
	for s in steps:
		parts.append(glyph(str(s)))
	return " → ".join(parts)


func get_hud_quick_bar() -> String:
	return format_tokens(tr("HUD_QUICK_BAR"))


func get_compact_device_hint() -> String:
	return tr("HUD_INPUT_HINT") % get_device_label()


func get_glyph_table_for_channel(ch: PlayerInputChannel) -> Dictionary:
	if ch == null or ch.profile == PlayerInputChannel.PROFILE_DEFAULT_1P:
		return _get_glyph_table()
	match ch.profile:
		PlayerInputChannel.PROFILE_KBM_ONLY:
			var base_tbl: Dictionary = (
				GLYPHS_KBM_KB_ONLY if current_preset == PRESET_KEYBOARD_ONLY else GLYPHS_KBM_PRIMARY
			)
			var kbm_set := get_glyph_set("kbm_only" if current_preset == PRESET_KEYBOARD_ONLY else "kbm")
			if kbm_set != null and not kbm_set.glyphs.is_empty():
				base_tbl = kbm_set.glyphs
			return _resolve_live_glyph_table(DEVICE_KBM, base_tbl)
		PlayerInputChannel.PROFILE_SHARED_KB_P1:
			return GLYPHS_SHARED_KB_P1
		PlayerInputChannel.PROFILE_SHARED_KB_P2:
			return GLYPHS_SHARED_KB_P2
		PlayerInputChannel.PROFILE_JOYPAD_SLOT:
			var dev_type: String = _classify_joypad(ch.joy_device_id) if ch.joy_device_id >= 0 else DEVICE_GAMEPAD
			var pad_set := get_glyph_set(dev_type)
			var base_pad_tbl: Dictionary = (
				pad_set.glyphs
				if (pad_set != null and not pad_set.glyphs.is_empty())
				else GLYPHS.get(dev_type, GLYPHS["gamepad"])
			)
			var pad_tbl: Dictionary = _resolve_live_glyph_table(dev_type, base_pad_tbl)
			var slot_num: int = maxi(1, ch.joypad_slot_index + 1)
			var base_lbl: String = _translate_glyph_value(str(pad_tbl.get("DEVICE_LABEL", "GAMEPAD")))
			pad_tbl["DEVICE_LABEL"] = (
				"%s (PAD %d)" % [base_lbl, slot_num]
				if ch.joy_device_id >= 0
				else "%s (PAD %d OFF)" % [base_lbl, slot_num]
			)
			return pad_tbl
	return _get_glyph_table()


func get_device_label_for_channel(ch: PlayerInputChannel) -> String:
	return _translate_glyph_value(str(get_glyph_table_for_channel(ch).get("DEVICE_LABEL", "INPUT_DEVICE_KBM")))


func format_tokens_for_channel(template: String, ch: PlayerInputChannel, compact: bool = false) -> String:
	var out := template
	var tbl: Dictionary = get_glyph_table_for_channel(ch)
	for k in tbl.keys():
		var placeholder := "{" + str(k) + "}"
		if placeholder in out:
			var val := _translate_glyph_value(str(tbl[k]))
			out = out.replace(placeholder, _compact_glyph(val) if compact else val)
	return out
