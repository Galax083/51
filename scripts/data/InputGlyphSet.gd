class_name InputGlyphSet
extends Resource

## Resource data-driven per i glifi adattivi di input (KBM, KBM Only, PS, Xbox, Switch, Gamepad).

@export var device_id: String = "kbm"
@export var device_label: String = "TASTIERA / MOUSE"
@export var accent_color: Color = Color("#34d97b")
@export var glyphs: Dictionary = {}

func get_glyph(token: String) -> String:
	return TranslationServer.translate(str(glyphs.get(token, "[" + token + "]")))
