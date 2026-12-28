extends SceneTree

## Generatore headless delle 6 risorse InputGlyphSet (.tres) in res://resources/input/.
## Esecuzione: ~/tools/godot/godot --headless --path . --script res://tools/generate_glyph_resources.gd

const OUT_DIR := "res://resources/input"


func _init() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(OUT_DIR))
	var input_mgr_script: GDScript = load("res://scripts/autoload/InputManager.gd")
	var kbm_primary: Dictionary = input_mgr_script.GLYPHS_KBM_PRIMARY
	var kbm_only: Dictionary = input_mgr_script.GLYPHS_KBM_KB_ONLY
	var pad_tables: Dictionary = input_mgr_script.GLYPHS

	var defs := [
		{
			"file": "glyphs_kbm.tres",
			"id": "kbm",
			"label": "INPUT_DEVICE_KBM",
			"color": Color("#34d97b"),
			"glyphs": kbm_primary
		},
		{
			"file": "glyphs_kbm_only.tres",
			"id": "kbm_only",
			"label": "INPUT_DEVICE_KBM_ONLY",
			"color": Color("#38b6ff"),
			"glyphs": kbm_only
		},
		{
			"file": "glyphs_ps.tres",
			"id": "ps",
			"label": "PLAYSTATION",
			"color": Color("#4da6ff"),
			"glyphs": pad_tables["ps"]
		},
		{
			"file": "glyphs_xbox.tres",
			"id": "xbox",
			"label": "XBOX",
			"color": Color("#34d97b"),
			"glyphs": pad_tables["xbox"]
		},
		{
			"file": "glyphs_switch.tres",
			"id": "switch",
			"label": "NINTENDO SWITCH",
			"color": Color("#ff3b5c"),
			"glyphs": pad_tables["switch"]
		},
		{
			"file": "glyphs_gamepad.tres",
			"id": "gamepad",
			"label": "GAMEPAD",
			"color": Color("#ffbe3b"),
			"glyphs": pad_tables["gamepad"]
		},
	]

	var ok := true
	for d in defs:
		var gs := InputGlyphSet.new()
		gs.device_id = str(d["id"])
		gs.device_label = str(d["label"])
		gs.accent_color = d["color"]
		gs.glyphs = (d["glyphs"] as Dictionary).duplicate(true)
		var out_path := OUT_DIR.path_join(str(d["file"]))
		var err := ResourceSaver.save(gs, out_path)
		if err != OK:
			printerr("[FAIL] Impossibile salvare %s (err=%d)" % [out_path, err])
			ok = false
		else:
			print("[OK] Salvato: %s (%d token)" % [out_path, gs.glyphs.size()])

	quit(0 if ok else 1)
