extends Node

## Facade di compatibilità verso l'autoload InputManager (v1.3).
## Mantiene invariata l'API storica per HUD, TitleScreen, Prologo e verifica headless.

signal input_device_changed(device_type: String)

const DEVICE_KBM := "kbm"
const DEVICE_PS := "ps"
const DEVICE_XBOX := "xbox"
const DEVICE_SWITCH := "switch"
const DEVICE_STEAM_DECK := "steam_deck"
const DEVICE_GAMEPAD := "gamepad"

var current_device: String:
	get:
		if has_node("/root/InputManager"):
			return str(get_node("/root/InputManager").get("current_device"))
		return _fallback_device
	set(value):
		if has_node("/root/InputManager"):
			get_node("/root/InputManager").call("set_device", value)
		else:
			if _fallback_device != value:
				_fallback_device = value
				input_device_changed.emit(_fallback_device)

var last_joy_id: int:
	get:
		if has_node("/root/InputManager"):
			return int(get_node("/root/InputManager").get("last_joy_id"))
		return -1

var _fallback_device: String = DEVICE_KBM


func _ready() -> void:
	if has_node("/root/InputManager"):
		var im := get_node("/root/InputManager")
		im.input_device_changed.connect(func(dev: String): input_device_changed.emit(dev))
		im.preset_changed.connect(func(_p: String): input_device_changed.emit(current_device))


func get_device_label() -> String:
	if has_node("/root/InputManager"):
		return str(get_node("/root/InputManager").call("get_device_label"))
	return tr("INPUT_DEVICE_KBM")


func glyph(token: String, compact: bool = false) -> String:
	if has_node("/root/InputManager"):
		return str(get_node("/root/InputManager").call("glyph", token, compact))
	return "[" + token + "]"


func format_tokens(template: String, compact: bool = false) -> String:
	if has_node("/root/InputManager"):
		return str(get_node("/root/InputManager").call("format_tokens", template, compact))
	return template


func format_tokens_compact(template: String) -> String:
	if has_node("/root/InputManager"):
		return str(get_node("/root/InputManager").call("format_tokens_compact", template))
	return template


func format_steps(steps: Array) -> String:
	if has_node("/root/InputManager"):
		return str(get_node("/root/InputManager").call("format_steps", steps))
	return " → ".join(steps)


func get_hud_quick_bar() -> String:
	if has_node("/root/InputManager"):
		return str(get_node("/root/InputManager").call("get_hud_quick_bar"))
	return tr("HUD_QUICK_BAR_FALLBACK")


func get_compact_device_hint() -> String:
	if has_node("/root/InputManager"):
		return str(get_node("/root/InputManager").call("get_compact_device_hint"))
	return tr("HUD_INPUT_HINT") % tr("INPUT_DEVICE_KBM")


func get_active_glyph_set() -> InputGlyphSet:
	if has_node("/root/InputManager"):
		var res: Variant = get_node("/root/InputManager").call("get_active_glyph_set")
		if res is InputGlyphSet:
			return res as InputGlyphSet
	return null
