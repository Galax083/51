extends Node

## Verifica headless completa con autoload reali attivi.
## Esegui con: godot --headless --path . res://scenes/tools/verify_project.tscn

var _failures: int = 0

func _check(cond: bool, msg: String) -> void:
	if cond:
		print("[PASS] ", msg)
	else:
		printerr("[FAIL] ", msg)
		_failures += 1

func _ready() -> void:
	print("=== VERIFICA PROGETTO: The Slaughter~out!? (Godot 4 Forward+) ===")

	# 1. Renderer moderno Forward+
	var renderer := str(ProjectSettings.get_setting("rendering/renderer/rendering_method", ""))
	_check(renderer == "forward_plus", "Renderer impostato su forward_plus (got: %s)" % renderer)

	# 2. Autoload reali
	var root := get_tree().root
	for al in ["GameDatabase", "GameState", "AudioManager", "SteamManager"]:
		var node := root.get_node_or_null(al)
		_check(node != null, "Autoload attivo: " + al)

	# 3. Shader moderni
	for sp in [
		"res://shaders/stylized_outline.gdshader",
		"res://shaders/blue_grid.gdshader",
		"res://shaders/vignette_grade.gdshader",
	]:
		var sh := load(sp)
		_check(sh != null and sh is Shader, "Shader caricato: " + sp)

	# 4. Tutti i 6 rig 3D stilizzati
	for cid in ["nastysean", "sansqlv", "aledez", "manuelito", "sonny_sawjer", "mokujin"]:
		var rig := CharacterModelBuilder.build_character(cid)
		_check(rig != null and rig.get_node_or_null("BodyPivot") != null, "Rig 3D costruito: " + cid)
		if rig:
			rig.free()

	# 5. Environment moderno ACES
	var env := CharacterModelBuilder.create_modern_environment(Color.BLACK, Color.GRAY, 0.5, Color.DARK_GREEN, 0.02)
	_check(env.tonemap_mode == Environment.TONE_MAPPER_ACES, "Environment ACES tonemapping attivo")

	# 6. Scene principali
	var title_ps: PackedScene = load("res://scenes/title/title_screen.tscn")
	_check(title_ps != null, "Scena caricata: title_screen.tscn")
	if title_ps:
		var t_inst := title_ps.instantiate()
		_check(t_inst != null, "Scena istanziata: TitleScreen")
		if t_inst:
			add_child(t_inst)
			_check(t_inst.find_child("WorldEnvironment", true, false) != null, "TitleScreen ha WorldEnvironment")
			_check(t_inst.find_child("MainMenuButtons", true, false) != null, "TitleScreen ha MainMenuButtons")
			t_inst.free()

	var prol_ps: PackedScene = load("res://scenes/story/bunker_prologue.tscn")
	_check(prol_ps != null, "Scena caricata: bunker_prologue.tscn")
	if prol_ps:
		var p_inst := prol_ps.instantiate()
		_check(p_inst != null, "Scena istanziata: BunkerPrologue")
		if p_inst:
			add_child(p_inst)
			for sec_name in ["Sector1_Studio", "Sector2_Generators", "Sector3_BlueGrid", "Sector4_Exterior", "Player", "GameHud"]:
				_check(p_inst.find_child(sec_name, true, false) != null, "BunkerPrologue contiene: " + sec_name)
			_check(p_inst.find_child("BlockedCrate", true, false) != null, "BunkerPrologue contiene BlockedCrate")
			_check(p_inst.find_child("AirlockDoor", true, false) != null, "BunkerPrologue contiene AirlockDoor")
			_check(p_inst.find_child("Rig_mokujin", true, false) != null, "BunkerPrologue contiene Rig_mokujin")
			p_inst.free()

	# 7. Database lore & Sonny Sawjer
	_check(GameDatabase.DOSSIERS.size() == 5, "GameDatabase contiene 5 Dossier FBI")
	_check(GameDatabase.ARENAS.size() == 5, "GameDatabase contiene 5 Arene ufficiali")
	_check(GameDatabase.TOURNAMENT_GUESTS.size() == 5, "GameDatabase contiene 5 Sfidanti ospiti")
	var sonny: Dictionary = GameDatabase.get_character("sonny_sawjer")
	_check(sonny.get("is_alternate_form_of", "") == "nastysean" and not sonny.get("selectable_in_prologue", true), "Sonny Sawjer è forma alternativa separata fuori dal Prologo")

	# 8. Hook risorsa disaccoppiato
	var hook := ResourceMeterHook.new()
	_check(not hook.is_enabled(), "ResourceMeterHook è disattivato/stub in attesa di redesign")

	# 9. Zero foto/video esterni nel progetto
	var forbidden_ext := ["jpg", "jpeg", "png", "mp4", "webm", "avi", "mov", "webp"]
	var found_media: Array[String] = []
	_scan_dir("res://", forbidden_ext, found_media)
	_check(found_media.is_empty(), "Zero foto/video esterni nel progetto (trovati: %s)" % str(found_media))

	print("=== RISULTATO: %d errori ===" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)

func _scan_dir(path: String, forbidden: Array, out_found: Array[String]) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	dir.list_dir_begin()
	var name := dir.get_next()
	while name != "":
		if not name.begins_with("."):
			var full := path.path_join(name)
			if dir.current_is_dir():
				_scan_dir(full, forbidden, out_found)
			else:
				var ext := name.get_extension().to_lower()
				if forbidden.has(ext):
					out_found.append(full)
		name = dir.get_next()
	dir.list_dir_end()
