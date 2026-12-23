extends Node

## Verifica headless completa v0.4 con autoload reali attivi.
## Esegui con: godot --headless --path . res://scenes/tools/verify_project.tscn

var _failures: int = 0

func _check(cond: bool, msg: String) -> void:
	if cond:
		print("[PASS] ", msg)
	else:
		printerr("[FAIL] ", msg)
		_failures += 1

func _ready() -> void:
	print("=== VERIFICA PROGETTO v0.5: The Slaughter~out!? (Blender GLB + PBR + Combat) ===")

	var renderer := str(ProjectSettings.get_setting("rendering/renderer/rendering_method", ""))
	_check(renderer == "forward_plus", "Renderer impostato su forward_plus (got: %s)" % renderer)

	var root := get_tree().root
	for al in ["GameDatabase", "GameState", "AudioManager", "SteamManager"]:
		_check(root.get_node_or_null(al) != null, "Autoload attivo: " + al)

	for sp in [
		"res://shaders/stylized_outline.gdshader",
		"res://shaders/stylized_pbr.gdshader",
		"res://shaders/night_sky.gdshader",
		"res://shaders/volumetric_cone.gdshader",
		"res://shaders/blue_grid.gdshader",
		"res://shaders/vignette_grade.gdshader",
	]:
		var sh := load(sp)
		_check(sh != null and sh is Shader, "Shader caricato: " + sp)

	# Prop 3D scolpiti da Blender
	for pn in ["owl_statue", "pine_tree", "street_lamp", "buggy"]:
		var pr := CharacterModelBuilder.instantiate_prop(pn)
		_check(pr != null and pr.get_child_count() > 0, "Prop GLB caricato: " + pn)
		if pr: pr.free()

	# Rig base + ospiti torneo (GLB scolpiti)
	for cid in ["nastysean", "sansqlv", "aledez", "manuelito", "sonny_sawjer", "mokujin", "vecchio_mihay", "scarecrow_fighter", "bat_samurai"]:
		var rig := CharacterModelBuilder.build_character(cid)
		_check(rig != null and rig.find_child("BodyPivot", true, false) != null, "Rig 3D GLB costruito: " + cid)
		if rig:
			rig.free()

	# Forme Grip / Risveglio
	for pair in [
		["nastysean", "nasty_katana_grip"],
		["sansqlv", "sansqlv_awakened"],
		["aledez", "aledez_demon"],
		["manuelito", "manuelito_demon"],
		["sonny_sawjer", "sonny_final"],
	]:
		var frig := CharacterModelBuilder.build_character(pair[0], pair[1])
		_check(frig != null, "Forma 3D costruita: %s/%s" % [pair[0], pair[1]])
		if frig:
			frig.free()

	# Verifica diversità moveset per personaggio
	var m_nasty := CombatDatabase.get_moveset("nastysean")
	var m_sans := CombatDatabase.get_moveset("sansqlv")
	var m_aledez := CombatDatabase.get_moveset("aledez")
	var m_manu := CombatDatabase.get_moveset("manuelito")
	var m_sonny := CombatDatabase.get_moveset("sonny_sawjer")
	_check(str(m_nasty["special"]["effect"]) == "SHOCK", "Nastysean infligge SHOCK")
	_check(str(m_sans["special"]["effect"]) == "ARMOR_BREAK", "SansQlv infligge ARMOR_BREAK")
	_check(str(m_aledez["special"]["effect"]) == "BURN", "Aledez infligge BURN")
	_check(str(m_manu["special"]["effect"]) == "CURSE", "Manuelito infligge CURSE")
	_check(str(m_sonny["special"]["effect"]) == "BLEED", "Sonny Sawjer infligge BLEED")

	# Tutte e 5 le arene 3D
	for aid in ["owl_cave_arena", "night_garden", "moonlit_clearing", "night_courtyard", "griglia_blu"]:
		var ad := ArenaBuilder.build_arena(aid)
		var ar: Node3D = ad.get("root")
		_check(ar != null and ad.get("env") is Environment, "Arena 3D costruita: " + aid)
		if ar:
			ar.free()

	# TitleScreen + modale Torneo
	var title_ps: PackedScene = load("res://scenes/title/title_screen.tscn")
	_check(title_ps != null, "Scena caricata: title_screen.tscn")
	if title_ps:
		var t_inst := title_ps.instantiate()
		add_child(t_inst)
		_check(t_inst.find_child("WorldEnvironment", true, false) != null, "TitleScreen ha WorldEnvironment")
		_check(t_inst.find_child("MainMenuButtons", true, false) != null, "TitleScreen ha MainMenuButtons")
		t_inst._open_tournament_modal("roster")
		_check(t_inst.find_child("StartTournamentButton", true, false) != null, "Modale Torneo ha StartTournamentButton")
		_check(t_inst.find_child("OpponentSelect", true, false) != null, "Modale Torneo ha OpponentSelect")
		_check(t_inst.find_child("ArenaSelect", true, false) != null, "Modale Torneo ha ArenaSelect")
		t_inst.free()

	# BunkerPrologue
	var prol_ps: PackedScene = load("res://scenes/story/bunker_prologue.tscn")
	_check(prol_ps != null, "Scena caricata: bunker_prologue.tscn")
	if prol_ps:
		var p_inst := prol_ps.instantiate()
		add_child(p_inst)
		for sec_name in ["Sector1_Studio", "Sector2_Generators", "Sector3_BlueGrid", "Sector4_Exterior", "Player", "GameHud", "BlockedCrate", "AirlockDoor", "Rig_mokujin"]:
			_check(p_inst.find_child(sec_name, true, false) != null, "BunkerPrologue contiene: " + sec_name)
		p_inst.free()

	# TournamentArena — test funzionale v0.5 (opponent, combo 1-2-3, special projectile, status effect, form switch)
	var tour_ps: PackedScene = load("res://scenes/tournament/tournament_arena.tscn")
	_check(tour_ps != null, "Scena caricata: tournament_arena.tscn")
	if tour_ps:
		GameState.pending_match = {"player_id": "sonny_sawjer", "form_id": "", "opponent_id": "scarecrow_fighter", "arena_id": "owl_cave_arena"}
		var m_inst := tour_ps.instantiate()
		add_child(m_inst)
		for node_name in ["PlayerFighter", "EnemyFighter", "TournamentHud", "MatchCamera"]:
			_check(m_inst.find_child(node_name, true, false) != null, "TournamentArena contiene: " + node_name)
		var pf: FighterActor = m_inst.find_child("PlayerFighter", true, false) as FighterActor
		var ef: FighterActor = m_inst.find_child("EnemyFighter", true, false) as FighterActor
		_check(pf != null and ef != null and pf.opponent == ef and ef.opponent == pf, "TournamentArena collega reciprocamente opponent P1 <-> CPU")
		m_inst._process(1.0)
		m_inst._process(0.8)
		_check(m_inst._phase == "fight" and pf.match_active and ef.match_active, "TournamentArena transiziona da intro a fight")
		pf.global_position = Vector3(0.0, 0.0, 0.0)
		ef.global_position = Vector3(1.5, 0.0, 0.0)
		var prev_hp := ef.hp
		pf._start_light_attack()
		pf._resolve_active_move()
		_check(ef.hp < prev_hp and pf._light_step == 1, "Combo leggera step 1 colpisce e avanza catena (HP %.1f -> %.1f)" % [prev_hp, ef.hp])
		ef.apply_status("BLEED")
		_check(ef.active_statuses.has("BLEED"), "Effetto stato BLEED applicato")
		var prev_form := pf.active_form_id
		pf.cycle_form()
		_check(pf.active_form_id != prev_form, "Cambio forma Grip/Risveglio funziona (%s -> %s)" % [prev_form, pf.active_form_id])
		m_inst.free()

	# NuovoMondoHub
	var hub_ps: PackedScene = load("res://scenes/open_world/nuovo_mondo.tscn")
	_check(hub_ps != null, "Scena caricata: nuovo_mondo.tscn")
	if hub_ps:
		var h_inst := hub_ps.instantiate()
		add_child(h_inst)
		for node_name in ["Player", "NuclearBuggy", "BunkerHatch", "TournamentObelisk", "SlaughterHouseCitadel", "HubHud"]:
			_check(h_inst.find_child(node_name, true, false) != null, "NuovoMondoHub contiene: " + node_name)
		h_inst.free()

	# Database & zero asset esterni
	_check(GameDatabase.DOSSIERS.size() == 5, "GameDatabase contiene 5 Dossier FBI")
	_check(GameDatabase.ARENAS.size() == 5, "GameDatabase contiene 5 Arene ufficiali")
	_check(GameDatabase.TROPHIES.size() >= 11, "GameDatabase contiene 11+ Trofei")
	var sonny: Dictionary = GameDatabase.get_character("sonny_sawjer")
	_check(sonny.get("is_alternate_form_of", "") == "nastysean" and not sonny.get("selectable_in_prologue", true), "Sonny Sawjer forma alternativa separata fuori dal Prologo")

	var hook := ResourceMeterHook.new()
	_check(not hook.is_enabled(), "ResourceMeterHook disattivato/stub")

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
				if forbidden.has(name.get_extension().to_lower()):
					out_found.append(full)
		name = dir.get_next()
	dir.list_dir_end()
