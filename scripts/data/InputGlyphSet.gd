class_name InputGlyphSet
extends Resource

## Resource data-driven per i glifi adattivi di input (KBM, KBM Only, PS, Xbox, Switch, Gamepad).

@export var device_id: String = "kbm"
@export var device_label: String = "INPUT_DEVICE_KBM"
@export var accent_color: Color = Color("#34d97b")
@export var glyphs: Dictionary = {}


func get_glyph(token: String) -> String:
	return TranslationServer.translate(str(glyphs.get(token, "[" + token + "]")))


func get_localized_device_label() -> String:
	return TranslationServer.translate(device_label)
