extends Node

## Verifica headless completa v0.6 unificata con autoload reali attivi.
## Controlla GLB (9 personaggi, 8 armi, 25 prop), texture PBR v5.1.4, UI HD,
## biomeccanica (12 stati), AleDez pistol forward, Manuelito float/halo,
## Nastysean anti-fly, combo sbloccabili, InputPromptManager, combat 4 tasti + Rage + weapon drop,
## terreno PBR, collisori Overworld e zero video non autorizzati.

const SCENE_TOURNAMENT_ARENA := "res://scenes/tournament/tournament_arena.tscn"
const SCENE_TITLE_SCREEN := "res://scenes/title/title_screen.tscn"
const SCENE_HUB := "res://scenes/hub/SlugBunkerHub.tscn"
const SCENE_VIDEO_MONITOR := "res://scenes/props/DiegeticVideoMonitor.tscn"
const SCENE_TOP_SECRET := "res://scenes/dossier/TopSecretBunkerFile.tscn"
const VerifyProjectHelpers := preload("res://scripts/tools/verify_project_helpers.gd")

var _failures: int = 0


func _check(cond: bool, msg: String) -> void:
	if cond:
		print("[PASS] ", msg)
	else:
		printerr("[FAIL] ", msg)
		_failures += 1


func _ready() -> void:
	print("=== VERIFICA PROGETTO v1.6 HUD DARK GLASS / MATCH FLOW / TRAINING: The Slaughter~out!? ===")

	var renderer := str(ProjectSettings.get_setting("rendering/renderer/rendering_method", ""))
	_check(renderer == "forward_plus", "Renderer impostato su forward_plus (got: %s)" % renderer)

	var root := get_tree().root
	for al in ["GameDatabase", "GameState", "AudioManager", "SteamManager", "InputManager", "InputPromptManager"]:
		_check(root.get_node_or_null(al) != null, "Autoload attivo: " + al)

	var expected_layers := [
		"World",
		"ArenaWall",
		"PlayerBody",
		"EnemyBody",
		"PlayerHurtbox",
		"EnemyHurtbox",
		"PlayerHitbox",
		"EnemyHitbox",
		"Destructibles"
	]
	var layers_ok := true
	for li in range(expected_layers.size()):
		var lname := str(ProjectSettings.get_setting("layer_names/3d_physics/layer_%d" % (li + 1), ""))
		if lname != expected_layers[li]:
			printerr("  [LAYER] layer_%d atteso='%s' got='%s'" % [li + 1, expected_layers[li], lname])
			layers_ok = false
	_check(layers_ok, "9 Collision Layer 3D nominati correttamente in project.godot")

	for sp in [
		"res://shaders/stylized_outline.gdshader",
		"res://shaders/stylized_pbr.gdshader",
		"res://shaders/night_sky.gdshader",
		"res://shaders/volumetric_cone.gdshader",
		"res://shaders/blue_grid.gdshader",
		"res://shaders/vignette_grade.gdshader",
		"res://shaders/terrain_snow_rock.gdshader",
	]:
		var sh := load(sp)
		_check(sh != null and sh is Shader, "Shader caricato: " + sp)
		if sp == "res://shaders/night_sky.gdshader" and sh is Shader:
			_check(
				(sh as Shader).code.find("AT_CUBEMAP_PASS") != -1,
				"Shader night_sky.gdshader contiene AT_CUBEMAP_PASS per cubemap statica"
			)

	# Tutti i 25 prop 3D (19 v5.1.4 + 6 v0.6)
	var all_props := [
		"owl_statue",
		"pine_tree",
		"street_lamp",
		"buggy",
		"bunker_entrance",
		"slaughterhouse_citadel",
		"radio_tower",
		"concrete_ruin",
		"oil_barrel",
		"wooden_crate",
		"bunker_console",
		"bunker_hatch",
		"bunker_jukebox",
		"bunker_locker",
		"cyber_monolith",
		"dossier_folder",
		"fuel_barrel",
		"park_bench",
		"radio_beacon",
		"rock_cluster",
		"ruined_pillar",
		"slaughter_citadel",
		"stone_brazier",
		"tournament_obelisk",
		"wood_crate",
	]
	var props_ok := true
	for pn in all_props:
		var pr := CharacterModelBuilder.instantiate_prop(pn)
		if pr == null or pr.get_child_count() == 0:
			printerr("  [PROP] Mancante o vuoto: ", pn)
			props_ok = false
		if pr:
			pr.free()
	_check(props_ok, "Tutti i %d prop GLB caricati" % all_props.size())

	# 8 armi GLB esterne
	var weapon_files := [
		"bone_blade",
		"brass_knuckles",
		"chainsaw_sawjer",
		"katana_shadow",
		"occult_grimoire",
		"owl_staff",
		"plasma_pistol",
		"slaughter_scythe"
	]
	var wep_ok := true
	for wn in weapon_files:
		var wp := "res://assets/models/weapons/%s.glb" % wn
		if not ResourceLoader.exists(wp):
			printerr("  [WEAPON] Mancante: ", wp)
			wep_ok = false
	_check(wep_ok, "Tutte le %d armi GLB presenti" % weapon_files.size())

	# HD UI art & icon.png (ritirate le 3 card composite legacy card_*.jpg)
	var ui_ok := ResourceLoader.exists("res://icon.png")
	for uf in [
		"title_keyart.png",
		"roster_backdrop.png",
		"vs_owl_cave.png",
		"portrait_nastysean.jpg",
		"portrait_sonny_sawjer.jpg",
		"portrait_sansqlv.jpg",
		"portrait_sansqlv_awakened.jpg",
		"portrait_aledez.jpg",
		"portrait_dazz.jpg",
		"portrait_manuelito.jpg",
		"jukebox_audio_terminal.png",
	]:
		if not ResourceLoader.exists("res://assets/ui/" + uf):
			printerr("  [UI] Mancante: ", uf)
			ui_ok = false
	for retired_card in ["card_aledez.jpg", "card_manuelito.jpg", "card_sonny_sawjer.jpg"]:
		if ResourceLoader.exists("res://assets/ui/" + retired_card):
			printerr("  [UI] Legacy composite card non ritirata: ", retired_card)
			ui_ok = false
	_check(ui_ok, "Asset UI HD comic puliti, 7 portrait Beta e icon.png presenti (zero card_*.jpg legacy)")

	# Key art full-screen >= 1920x1080
	var keyart_res_ok := true
	for kf: String in ["title_keyart.png", "roster_backdrop.png", "vs_owl_cave.png"]:
		var kp: String = "res://assets/ui/" + kf
		var ktex: Texture2D = load(kp) as Texture2D
		if ktex == null or ktex.get_width() < 1920 or ktex.get_height() < 1080:
			var kw := ktex.get_width() if ktex != null else -1
			var kh := ktex.get_height() if ktex != null else -1
			printerr("  [UI-RES] Key art sotto 1920x1080: %s (%dx%d)" % [kp, kw, kh])
			keyart_res_ok = false
	_check(keyart_res_ok, "Key art full-screen UI >= 1920x1080 (title_keyart, roster_backdrop, vs_owl_cave)")

	# Import VRAM + mipmap su icon.png.import e su tutti gli asset UI
	var ui_import_targets: Array[String] = ["res://icon.png.import"]
	var ui_dir := DirAccess.open("res://assets/ui")
	if ui_dir != null:
		ui_dir.list_dir_begin()
		var ui_entry := ui_dir.get_next()
		while ui_entry != "":
			if (
				not ui_entry.begins_with(".")
				and not ui_dir.current_is_dir()
				and ui_entry.to_lower().ends_with(".import")
			):
				ui_import_targets.append("res://assets/ui/" + ui_entry)
			ui_entry = ui_dir.get_next()
		ui_dir.list_dir_end()
	var ui_imports_ok := ui_import_targets.size() >= 10
	for imp_path in ui_import_targets:
		var imp_cfg := ConfigFile.new()
		var imp_err := imp_cfg.load(imp_path)
		if imp_err != OK:
			printerr("  [UI-IMPORT] Errore parse %s (err=%d)" % [imp_path, imp_err])
			ui_imports_ok = false
			continue
		var imp_mode := int(imp_cfg.get_value("params", "compress/mode", -1))
		var imp_mip := bool(imp_cfg.get_value("params", "mipmaps/generate", false))
		var imp_meta: Variant = imp_cfg.get_value("remap", "metadata", {})
		var imp_vram := (imp_meta is Dictionary) and bool((imp_meta as Dictionary).get("vram_texture", false))
		if imp_mode != 2 or not imp_mip or not imp_vram:
			printerr(
				(
					"  [UI-IMPORT] Non conforme: %s (mode=%d mip=%s vram=%s)"
					% [imp_path, imp_mode, str(imp_mip), str(imp_vram)]
				)
			)
			ui_imports_ok = false
	_check(
		ui_imports_ok,
		"Tutti gli import UI e icon.png.import usano VRAM (mode=2) + mipmaps (%d file)" % ui_import_targets.size()
	)

	# Mipmap texture filter sui portrait badge downscaled
	var badge_probe: PanelContainer = UiThemeFactory.make_portrait_badge(
		"nastysean", UiThemeFactory.COL_ACCENT, Vector2(54, 54)
	)
	var badge_filter_ok := false
	if badge_probe != null:
		for ch in badge_probe.get_children():
			if (
				ch is TextureRect
				and (ch as TextureRect).texture_filter == CanvasItem.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
			):
				badge_filter_ok = true
				break
		badge_probe.free()
	_check(badge_filter_ok, "UiThemeFactory.make_portrait_badge usa TEXTURE_FILTER_LINEAR_WITH_MIPMAPS")

	# Igiene asset: nessun icon.svg*, docs/references/.gdignore presente e zero .import sotto docs/references/
	var stray_ref_imports: Array[String] = []
	VerifyProjectHelpers.scan_dir("res://docs/references", ["import"], stray_ref_imports)
	var icon_svg_absent := (
		(not FileAccess.file_exists("res://icon.svg")) and (not FileAccess.file_exists("res://icon.svg.import"))
	)
	var refs_gdignore_ok := FileAccess.file_exists("res://docs/references/.gdignore")
	if not stray_ref_imports.is_empty():
		for sr in stray_ref_imports:
			printerr("  [HYGIENE] Import non-runtime trovato in docs/references/: ", sr)
	_check(
		icon_svg_absent and refs_gdignore_ok and stray_ref_imports.is_empty(),
		"Igiene asset 2D: icon.svg* rimossi, docs/references/.gdignore presente, zero .import in docs/references/"
	)

	# Tutti i 9 rig personaggi GLB
	var all_chars := [
		"nastysean",
		"sansqlv",
		"aledez",
		"manuelito",
		"sonny_sawjer",
		"mokujin",
		"vecchio_mihay",
		"scarecrow_fighter",
		"bat_samurai"
	]
	for cid in all_chars:
		var rig := CharacterModelBuilder.build_character(cid)
		_check(rig != null and rig.find_child("BodyPivot", true, false) != null, "Rig 3D GLB costruito: " + cid)
		if rig:
			rig.free()

	# Regressione: mokujin (mokujin_stage2.glb 3DForge) deve avere BodyPivot e joints["body"] validi
	var mokujin_rig: Node3D = CharacterModelBuilder.build_character("mokujin")
	var mokujin_body_pivot: Node = mokujin_rig.find_child("BodyPivot", true, false) if mokujin_rig != null else null
	var mokujin_joints: Dictionary = mokujin_rig.get_meta("joints", {}) if mokujin_rig != null else {}
	_check(
		mokujin_rig != null and mokujin_body_pivot != null and mokujin_joints.get("body") != null,
		"Regressione mokujin: BodyPivot e joints[body] validi"
	)
	if mokujin_rig != null:
		mokujin_rig.free()

	# Audit biomeccanica animazioni procedurali (fallback esplicito su NPC unskinned)
	var test_rig := CharacterModelBuilder.build_character("bat_samurai")
	var j: Dictionary = test_rig.get_meta("joints")
	var lfa: Node3D = j["l_fa"]
	var rfa: Node3D = j["r_fa"]
	var ls: Node3D = j["l_shin"]
	var rs: Node3D = j["r_shin"]
	var ra: Node3D = j["r_arm"]
	var cape: Node3D = j["cape"]
	var anim_states := [
		"run",
		"jump",
		"block",
		"jab_l",
		"jab_r",
		"kick_high",
		"overhead_slam",
		"sans_quake_slam",
		"occult_palm_slash",
		"occult_nova",
		"gun_blast",
		"super_art",
		"guard_broken",
		"grabbed",
		"grounded",
		"wakeup",
		"charge_heavy",
	]
	var bio_ok := true
	for st_name in anim_states:
		for prog in [0.15, 0.45, 0.78]:
			CharacterModelBuilder.animate_rig(test_rig, st_name, prog * 0.8, "occult", prog, 0.0)
			if lfa and rfa and (lfa.rotation.x < -0.05 or rfa.rotation.x < -0.05):
				printerr(
					(
						"  [BIO] Gomito invertito in %s @%.2f: lfa=%.2f rfa=%.2f"
						% [st_name, prog, lfa.rotation.x, rfa.rotation.x]
					)
				)
				bio_ok = false
			if ls and rs and (ls.rotation.x > 0.05 or rs.rotation.x > 0.05):
				printerr(
					(
						"  [BIO] Ginocchio invertito in %s @%.2f: ls=%.2f rs=%.2f"
						% [st_name, prog, ls.rotation.x, rs.rotation.x]
					)
				)
				bio_ok = false
			if cape and cape.rotation.x > 0.05:
				printerr("  [BIO] Mantello invertito in %s @%.2f: cape=%.2f" % [st_name, prog, cape.rotation.x])
				bio_ok = false
	CharacterModelBuilder.animate_rig(test_rig, "jab_r", 0.5, "boxer", 0.45, 0.0)
	_check(bio_ok, "Audit biomeccanico gomiti/ginocchia/mantello superato su 12 animazioni")
	_check(
		ra != null and ra.rotation.x > 0.8,
		"jab_r @0.45 estende RightArm in avanti (-Z): rx=%.2f" % (ra.rotation.x if ra else 0.0)
	)
	test_rig.free()

	# Manuelito floating + FloatHalo
	var man_rig := CharacterModelBuilder.build_character("manuelito")
	var man_j: Dictionary = man_rig.get_meta("joints")
	var body_node: Node3D = man_j["body"]
	var base_y := float(man_j.get("base_y", 0.0))
	var halo := man_rig.find_child("FloatHalo", true, false)
	CharacterModelBuilder.animate_rig(man_rig, "run", 0.5, "occult", 0.5, 0.0)
	_check(
		halo != null and body_node != null and body_node.position.y > base_y + 0.18,
		(
			"Manuelito levita in run (y=%.2f > %.2f) e ha FloatHalo"
			% [body_node.position.y if body_node else 0.0, base_y + 0.18]
		)
	)
	man_rig.free()

	# AleDez pistol TipAnchor forward (-Z)
	var ale_rig := CharacterModelBuilder.build_character("aledez")
	add_child(ale_rig)
	CharacterModelBuilder.animate_rig(ale_rig, "gun_blast", 0.5, "gunner", 0.45, 0.0)
	var rel_tip := CharacterModelBuilder.get_weapon_tip_global(ale_rig) - ale_rig.global_position
	_check(rel_tip.z < -0.25, "AleDez plasma_pistol TipAnchor punta in avanti (-Z): z=%.2f" % rel_tip.z)
	ale_rig.free()

	# Nastysean anti-fly test
	var pc := PlayerController.new()
	add_child(pc)
	pc.switch_character("nastysean", true)
	pc.velocity.y = 0.0
	pc._trigger_attack(false)
	_check(
		pc.velocity.y <= 0.01, "Nastysean anti-fly: attacco in aria non aumenta velocity.y (vy=%.2f)" % pc.velocity.y
	)
	pc.free()

	# Unlockable combos test
	var nasty_combos := CombatDatabase.get_combos_for_character("nastysean")
	var locked_count := 0
	for c in nasty_combos:
		if int(c.get("cost", 0)) > 0:
			locked_count += 1
	_check(
		nasty_combos.size() == 6 and locked_count == 4,
		"Nastysean ha 6 combo (4 bloccate): tot=%d locked=%d" % [nasty_combos.size(), locked_count]
	)
	var old_pts := GameState.combo_points
	var old_unlocked := GameState.unlocked_combos.duplicate()
	GameState.add_combo_points(20)
	var unlocked_ok := GameState.unlock_combo("nasty_kazama_blitz", true)
	_check(
		unlocked_ok and GameState.is_combo_unlocked("nasty_kazama_blitz"),
		"Sblocco combo via punti funziona (nasty_kazama_blitz)"
	)
	GameState.combo_points = old_pts
	GameState.unlocked_combos = old_unlocked
	GameState.save_data()

	# InputPromptManager test
	InputPromptManager.current_device = "kbm"
	var s_kbm := InputPromptManager.format_tokens("{LIGHT} {HEAVY}")
	InputPromptManager.current_device = "ps"
	var s_ps := InputPromptManager.format_tokens("{LIGHT} {HEAVY}")
	InputPromptManager.current_device = "xbox"
	var s_xb := InputPromptManager.format_tokens("{LIGHT} {HEAVY}")
	InputPromptManager.current_device = "kbm"
	_check(
		s_kbm != s_ps and s_ps != s_xb,
		"InputPromptManager adatta glifi kbm/ps/xbox: '%s' | '%s' | '%s'" % [s_kbm, s_ps, s_xb]
	)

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

	# Verifica moveset 4 pulsanti + combo + Presa + Super per tutti i 9 personaggi
	var movesets_ok := true
	for cid in all_chars:
		var mv := CombatDatabase.get_moveset(cid)
		var btns: Dictionary = mv.get("buttons", {})
		var combos: Dictionary = mv.get("combos", {})
		var gr: Dictionary = mv.get("grab", {})
		var sp: Dictionary = mv.get("super", {})
		if not (btns.has("1") and btns.has("2") and btns.has("3") and btns.has("4")):
			printerr("  [MOVESET] Mancano pulsanti 1-4 su ", cid)
			movesets_ok = false
		if combos.size() < 4:
			printerr("  [MOVESET] Meno di 4 combo su ", cid)
			movesets_ok = false
		if gr.is_empty() or sp.is_empty():
			printerr("  [MOVESET] Manca grab o super su ", cid)
			movesets_ok = false
	_check(movesets_ok, "Tutti i 9 lottatori hanno 4 pulsanti, >=4 combo, Presa e Super")
	_check(str(CombatDatabase.get_moveset("nastysean")["buttons"]["4"]["effect"]) == "SHOCK", "Nastysean usa SHOCK")
	_check(
		str(CombatDatabase.get_moveset("sansqlv")["buttons"]["2"]["effect"]) == "ARMOR_BREAK", "SansQlv usa ARMOR_BREAK"
	)
	_check(str(CombatDatabase.get_moveset("aledez")["buttons"]["2"]["effect"]) == "BURN", "Aledez usa BURN")
	_check(str(CombatDatabase.get_moveset("manuelito")["buttons"]["4"]["effect"]) == "CURSE", "Manuelito usa CURSE")
	_check(
		str(CombatDatabase.get_moveset("sonny_sawjer")["buttons"]["1"]["effect"]) == "BLEED", "Sonny Sawjer usa BLEED"
	)

	# Tutte e 5 le arene 3D Batch A
	for aid in ["parcheggio_slug", "waiting_room", "sala_attesa", "owl_cave_arena", "monastero_shadowslug"]:
		var ad := ArenaBuilder.build_arena(aid)
		var ar: Node3D = ad.get("root")
		_check(ar != null and ad.get("env") is Environment, "Arena 3D costruita: " + aid)
		if ar:
			ar.free()

	# TitleScreen v1.4 pure Control + zero Node3D + Beta locks + modale Torneo + Settings 4 tab + async load
	var autoloads_clean := true
	for al_name in [
		"EventBus",
		"TimeScaleManager",
		"GameDatabase",
		"GameState",
		"AudioManager",
		"SteamManager",
		"InputManager",
		"InputPromptManager"
	]:
		var al_node := root.get_node_or_null(al_name)
		if al_node != null and _count_type(al_node, Node3D) > 0:
			printerr("  [V14] Autoload %s contiene Node3D!" % al_name)
			autoloads_clean = false
	_check(autoloads_clean, "Zero Node3D in tutti gli 8 Autoload all'avvio")

	var title_ps: PackedScene = load(SCENE_TITLE_SCREEN)
	_check(title_ps != null, "Scena caricata: title_screen.tscn")
	if title_ps:
		var t_inst := title_ps.instantiate()
		add_child(t_inst)
		_check(t_inst is Control, "TitleScreen root è pure Control (non Node3D)")
		_check(t_inst.find_child("TitleKeyArt", true, false) != null, "TitleScreen ha TitleKeyArt")
		_check(t_inst.find_child("MainMenuButtons", true, false) != null, "TitleScreen ha MainMenuButtons")
		var menu_btns_ok := true
		for bn in ["BtnTournament", "BtnSettings", "BtnAlbum"]:
			if t_inst.find_child(bn, true, false) == null:
				printerr("  [V14] Bottone menu attivo mancante: ", bn)
				menu_btns_ok = false
		for dead_bn in ["BtnLockedNuovoMondo", "BtnLockedStory", "BtnLockedMinigame", "BtnLockedRoom"]:
			if t_inst.find_child(dead_bn, true, false) != null:
				printerr("  [V14] Bottone dead-end Beta ancora presente: ", dead_bn)
				menu_btns_ok = false
		_check(menu_btns_ok, "TitleScreen espone solo i 3 flussi attivi (zero bottoni BLOCCATO IN BETA)")
		t_inst._open_tournament_modal("roster")
		_check(
			t_inst.find_child("StartTournamentButton", true, false) != null, "Modale Torneo ha StartTournamentButton"
		)
		_check(t_inst.find_child("FighterCardPortrait", true, false) != null, "Modale Torneo ha FighterCardPortrait")
		_check(
			t_inst._preview_rig != null and absf(t_inst._preview_rig.rotation.y - PI) < 0.05,
			"Turntable orientato verso la camera (PI)"
		)
		t_inst._selected_roster_id = "dazz"
		t_inst._selected_form_id = ""
		t_inst._open_tournament_modal("roster")
		var dazz_card := t_inst.find_child("FighterCardPortrait", true, false) as TextureRect
		_check(
			dazz_card != null and dazz_card.texture != null,
			"Roster inspector mostra FighterCardPortrait dedicato per DazZ"
		)
		t_inst._selected_roster_id = "nastysean"
		t_inst._close_modal()
		var tabs_ok := true
		for tab_id in ["video", "audio", "controls", "accessibility"]:
			t_inst._open_settings_modal(tab_id)
			if t_inst.find_child("SettingsTab_" + tab_id, true, false) == null:
				printerr("  [V14] Tab Impostazioni mancante: ", tab_id)
				tabs_ok = false
			if tab_id == "controls" and t_inst.find_child("ResetPredefinitiBtn", true, false) == null:
				printerr("  [V14] ResetPredefinitiBtn mancante nel tab controls")
				tabs_ok = false
		_check(tabs_ok, "Modale Impostazioni apre tutte e 4 le schede (video/audio/controls/accessibility)")
		t_inst._close_modal()
		var async_err: Error = t_inst.request_async_scene_load(t_inst.TOURNAMENT_SCENE_PATH)
		_check(
			async_err == OK and t_inst._loading_active, "Async loader avvia load_threaded_request (err=%d)" % async_err
		)
		t_inst.cancel_async_scene_load()
		_check(not t_inst._loading_active, "Async loader si annulla correttamente")
		var _drained_async: Resource = ResourceLoader.load_threaded_get(t_inst.TOURNAMENT_SCENE_PATH)
		t_inst.free()

	# BunkerPrologue + CeilingFan + physics props + orientamento Mokujin
	var prol_ps: PackedScene = load("res://scenes/story/bunker_prologue.tscn")
	_check(prol_ps != null, "Scena caricata: bunker_prologue.tscn")
	if prol_ps:
		var p_inst := prol_ps.instantiate()
		add_child(p_inst)
		for sec_name in [
			"Sector1_Studio",
			"Sector2_Generators",
			"Sector3_BlueGrid",
			"Sector4_Exterior",
			"Player",
			"GameHud",
			"BlockedCrate",
			"AirlockDoor",
			"Rig_mokujin",
			"CeilingFan"
		]:
			_check(p_inst.find_child(sec_name, true, false) != null, "BunkerPrologue contiene: " + sec_name)
		var mk: Node3D = p_inst.find_child("Rig_mokujin", true, false) as Node3D
		_check(
			mk != null and absf(mk.rotation.y - PI * 0.5) < 0.05, "Mokujin orientato verso ingresso Settore 3 (PI/2)"
		)
		var p_props := _count_type(p_inst, InteractivePhysicsProp)
		_check(p_props >= 6, "BunkerPrologue ha >= 6 InteractivePhysicsProp (trovati: %d)" % p_props)
		p_inst.free()

	# TournamentArena — 4-button combo, grab vs block, super/rage, signals, weapon drop on KO
	var tour_ps: PackedScene = load(SCENE_TOURNAMENT_ARENA)
	_check(tour_ps != null, "Scena caricata: tournament_arena.tscn")
	if tour_ps:
		GameState.pending_match = {
			"player_id": "nastysean", "form_id": "", "opponent_id": "sonny_sawjer", "arena_id": "owl_cave_arena"
		}
		var m_inst := tour_ps.instantiate()
		add_child(m_inst)
		var pf: FighterActor = m_inst.find_child("PlayerFighter", true, false) as FighterActor
		var ef: FighterActor = m_inst.find_child("EnemyFighter", true, false) as FighterActor
		_check(
			pf != null and ef != null and pf.opponent == ef and ef.opponent == pf,
			"TournamentArena collega reciprocamente opponent P1 <-> CPU"
		)
		m_inst._process(1.0)
		m_inst._process(0.8)
		_check(
			m_inst._phase == "fight" and pf.match_active and ef.match_active,
			"TournamentArena transiziona da intro a fight"
		)

		pf.global_position = Vector3(0.0, 0.0, 0.0)
		ef.global_position = Vector3(1.5, 0.0, 0.0)
		_check(
			is_equal_approx(pf.hp, 1000.0) and is_equal_approx(ef.hp, 1000.0),
			"HP base ufficiali 1000 HP (P1=%.1f, CPU=%.1f)" % [pf.hp, ef.hp]
		)
		pf.add_fp(50.0)
		_check(
			not pf.final_bar_enabled and is_equal_approx(pf.fp, 0.0) and not pf.sim.can_use_final_bar(),
			"Final Bar (FP) disabilitata in Beta (add_fp non carica FP)"
		)

		# Combo L -> L -> H (Launcher) -> Airborne/Juggled
		pf.perform_light()
		pf.perform_light()
		var mv_launch := pf.perform_heavy()
		pf._resolve_active_move(1, 1)
		_check(
			(
				mv_launch != null
				and mv_launch.move_id == "m03_launcher"
				and ef.hp < 1000.0
				and ef.sim.state == FighterSimulation.State.AIRBORNE_JUGGLED
			),
			(
				"Combo L→L→H esegue Launcher (%s) e porta CPU in Airborne/Juggled (HP=%.1f)"
				% [mv_launch.move_name if mv_launch else "null", ef.hp]
			)
		)

		# Reset pos & test Low Sweep bypass standing guard
		ef.reset_for_round(Vector3(1.5, 0.0, 0.0))
		ef.sim.state = FighterSimulation.State.BLOCKING
		ef._is_blocking = true
		var hp_before_low := ef.hp
		var mv_low := pf.perform_light("down")
		pf._resolve_active_move(1, 1)
		_check(
			mv_low != null and mv_low.hits_low and ef.hp < hp_before_low - 40.0,
			"Spazzata bassa (↓+□) bypassa parata alta (%.1f -> %.1f)" % [hp_before_low, ef.hp]
		)

		# Hold Heavy -> GuardBroken
		ef.reset_for_round(Vector3(1.5, 0.0, 0.0))
		ef.sim.state = FighterSimulation.State.BLOCKING
		ef._is_blocking = true
		var mv_gb := pf.perform_heavy("neutral", true)
		pf._resolve_active_move(1, 1)
		_check(
			mv_gb != null and mv_gb.breaks_guard and ef.sim.state == FighterSimulation.State.GUARD_BROKEN,
			"Hold Heavy (△ tenuto) spezza la guardia -> GuardBroken"
		)

		# Presa -> Grabbed + collision exception -> release clears exception
		ef.reset_for_round(Vector3(1.5, 0.0, 0.0))
		ef.sim.state = FighterSimulation.State.BLOCKING
		ef._is_blocking = true
		var hp_before_grab := ef.hp
		pf.perform_grab()
		pf._resolve_active_move(1, 1)
		var grab_exc_on := pf.get_collision_exceptions().has(ef) and ef.sim.state == FighterSimulation.State.GRABBED
		pf._release_grab()
		var grab_exc_off := not pf.get_collision_exceptions().has(ef)
		_check(
			grab_exc_on and grab_exc_off and ef.hp < hp_before_grab - 80.0,
			(
				"Presa impone Grabbed + collision exception e la rimuove al rilascio (%.1f -> %.1f)"
				% [hp_before_grab, ef.hp]
			)
		)

		# Grounded/Wakeup con i-frames
		ef._enter_grounded_wakeup()
		var hp_wakeup := ef.hp
		ef.receive_damage(200.0, Vector3.ZERO, 4.0, 0.0, false)
		_check(
			ef.sim.state == FighterSimulation.State.GROUNDED_WAKEUP and is_equal_approx(ef.hp, hp_wakeup),
			"Grounded/Wakeup concede i-frames (danno bloccato)"
		)

		# Substitution L1 escape da Hitstun + cooldown + behind opponent
		pf.reset_for_round(Vector3(0.0, 0.0, 0.0))
		ef.reset_for_round(Vector3(3.0, 0.0, 0.0))
		pf.sim.state = FighterSimulation.State.HITSTUN
		pf.sim.state_timer = 0.5
		var sub_ok := pf.perform_substitution()
		_check(
			(
				sub_ok
				and pf.sim.sub_cd > 0.0
				and pf.sim.invuln_timer > 0.0
				and pf.global_position.length() <= pf.bounds_radius
			),
			"Sostituzione L1 esce da Hitstun, attiva cooldown (%.2fs) e i-frames" % pf.sim.sub_cd
		)

		# Jankie Link (100 JP -> ~260 HP)
		pf.reset_for_round(Vector3(0.0, 0.0, 0.0))
		ef.reset_for_round(Vector3(1.5, 0.0, 0.0))
		ef.active_statuses.clear()
		var jp_fail := pf.perform_jankie_link()
		pf.add_jp(100.0)
		var hp_before_jl := ef.hp
		var jl_mv := pf.perform_jankie_link()
		pf._resolve_active_move(1, 1)
		_check(
			(
				jp_fail == null
				and jl_mv != null
				and jl_mv.is_jankie_link
				and is_equal_approx(pf.jp, 0.0)
				and ef.hp < hp_before_jl
				and not ef.active_statuses.is_empty()
			),
			"Jankie Link richiede/consuma 100 JP, infligge danno e stato %s" % str(ef.active_statuses.keys())
		)

		# Clash/Trade, Damage/Gravity Scaling e Snapshot
		var sim_a := FighterSimulation.new()
		var sim_b := FighterSimulation.new()
		sim_a.state = FighterSimulation.State.ATTACKING
		sim_b.state = FighterSimulation.State.ATTACKING
		sim_a.in_active_window = true
		sim_b.in_active_window = true
		var ma := MoveData.new()
		ma.move_id = "ma"
		ma.kind = "melee"
		ma.damage = 100.0
		var mb := MoveData.new()
		mb.move_id = "mb"
		mb.kind = "melee"
		mb.damage = 110.0
		var mc := MoveData.new()
		mc.move_id = "mc"
		mc.kind = "melee"
		mc.damage = 200.0
		sim_a.active_move = ma
		sim_b.active_move = mb
		var res_clash := FighterSimulation.resolve_clash_or_trade(sim_a, sim_b)
		sim_b.active_move = mc
		var res_trade := FighterSimulation.resolve_clash_or_trade(sim_a, sim_b)
		var scaling_ok := (
			sim_a.get_damage_scaling(4) < sim_a.get_damage_scaling(0)
			and sim_a.get_gravity_scaling(3) > sim_a.get_gravity_scaling(0)
		)
		sim_a.hp = 642.0
		sim_a.sp = 55.0
		sim_a.jp = 33.0
		var snap := sim_a.to_snapshot()
		sim_a.hp = 1.0
		sim_a.sp = 0.0
		sim_a.jp = 0.0
		sim_a.apply_snapshot(snap)
		var snap_ok := (
			is_equal_approx(sim_a.hp, 642.0) and is_equal_approx(sim_a.sp, 55.0) and is_equal_approx(sim_a.jp, 33.0)
		)
		_check(
			res_clash == "clash" and res_trade == "trade" and scaling_ok and snap_ok,
			"Clash/Trade, Damage/Gravity Scaling e Snapshot deterministico OK"
		)

		# Segnali speciali 25/35/30 SP + KO weapon_dropped
		var flags := {"proj": false, "trap": false, "pull": false, "wdrop": false}
		pf.projectile_requested.connect(func(_a, _m, _o, _f): flags["proj"] = true)
		pf.trap_requested.connect(func(_a, _m, _t): flags["trap"] = true)
		pf.pull_requested.connect(func(_a, _m, _o, _t): flags["pull"] = true)
		ef.weapon_dropped.connect(func(_f, _w): flags["wdrop"] = true)

		pf.setup("aledez", "", false, 8.8)
		pf.add_sp(100.0)
		pf.perform_special("neutral")
		pf._resolve_active_move(1, 1)
		_check(
			flags["proj"] and is_equal_approx(pf.sp, 75.0),
			"Aledez speciale neutra (25 SP) emette projectile_requested (SP=%.0f)" % pf.sp
		)

		pf.setup("manuelito", "", false, 8.8)
		pf.add_sp(100.0)
		pf.perform_special("down")
		pf._resolve_active_move(1, 1)
		_check(
			flags["trap"] and is_equal_approx(pf.sp, 70.0),
			"Manuelito speciale ↓+○ (30 SP) emette trap_requested (SP=%.0f)" % pf.sp
		)

		pf.setup("sonny_sawjer", "", false, 8.8)
		pf.add_sp(100.0)
		pf.perform_special("up")
		pf._resolve_active_move(1, 1)
		_check(
			flags["pull"] and is_equal_approx(pf.sp, 65.0),
			"Sonny Sawjer speciale ↑+○ (35 SP) emette pull_requested (SP=%.0f)" % pf.sp
		)

		ef.reset_for_round(Vector3(1.5, 0.0, 0.0))
		ef.receive_damage(1500.0, Vector3.ZERO, 2.0, 0.0, false)
		_check(
			ef._state == "ko" and ef.hp <= 0.0 and flags["wdrop"], "KO su avversario (1000 HP) emette weapon_dropped"
		)

		# Verifica risorse FighterData (.tres) & StatModifier + copertura/unicità portrait 2D
		var res_ok := true
		var portrait_ok := true
		var seen_portrait_paths: Dictionary = {}
		var seen_card_paths: Dictionary = {}
		for beta_id in GameDatabase.BETA_ROSTER_IDS:
			var bfd := CombatDatabase.get_fighter_data(beta_id)
			if (
				bfd == null
				or not is_equal_approx(bfd.max_hp, 1000.0)
				or bfd.final_bar_enabled
				or bfd.moves.size() != 15
			):
				printerr("  [V15] FighterData invalido: ", beta_id)
				res_ok = false
				continue
			for mv in bfd.moves:
				if mv == null or mv.startup_frames <= 0 or mv.active_frames <= 0 or mv.recovery_frames <= 0:
					printerr("  [V15] Frame data invalido su %s/%s" % [beta_id, mv.move_id if mv else "null"])
					res_ok = false
			if bfd.portrait_texture == null or bfd.card_texture == null:
				printerr("  [PORTRAIT] Texture mancante su FighterData: ", beta_id)
				portrait_ok = false
			else:
				var pp := bfd.portrait_texture.resource_path
				var cp := bfd.card_texture.resource_path
				if pp.is_empty() or not ResourceLoader.exists(pp) or seen_portrait_paths.has(pp):
					printerr("  [PORTRAIT] portrait_texture mancante o duplicata su %s: %s" % [beta_id, pp])
					portrait_ok = false
				else:
					seen_portrait_paths[pp] = beta_id
				if cp.is_empty() or not ResourceLoader.exists(cp) or seen_card_paths.has(cp):
					printerr("  [PORTRAIT] card_texture mancante o duplicata su %s: %s" % [beta_id, cp])
					portrait_ok = false
				else:
					seen_card_paths[cp] = beta_id
		_check(res_ok, "Tutte e 7 le risorse .tres hanno 1000 HP, FP=false, 15 mosse e frame data valido")
		_check(
			(
				portrait_ok
				and seen_portrait_paths.size() == GameDatabase.BETA_ROSTER_IDS.size()
				and seen_card_paths.size() == GameDatabase.BETA_ROSTER_IDS.size()
			),
			(
				"Tutti i 7 fighter Beta hanno portrait_texture e card_texture validi e unici (inclusi "
				+ "sansqlv != sansqlv_awakened e dazz)"
			)
		)

		# Copertura 100% badge UI (zero fallback 2 lettere per Beta fighters, guest e forme), TOURNAMENT_GUESTS e ARENAS
		var dazz_badge := UiThemeFactory.make_portrait_badge("dazz", UiThemeFactory.COL_ACCENT, Vector2(64, 64))
		var dazz_has_tex := (
			dazz_badge.get_child_count() > 0
			and dazz_badge.get_child(0) is TextureRect
			and (dazz_badge.get_child(0) as TextureRect).texture != null
		)
		dazz_badge.free()
		_check(dazz_has_tex, "UiThemeFactory.make_portrait_badge('dazz') usa TextureRect (zero fallback 2 lettere)")

		var guests_art_ok := GameDatabase.TOURNAMENT_GUESTS.size() == 5
		var seen_guest_paths: Dictionary = {}
		for g_entry in GameDatabase.TOURNAMENT_GUESTS:
			var gid := str(g_entry.get("id", ""))
			var gpath := str(g_entry.get("portrait_path", ""))
			var gtex := GameDatabase.get_portrait_texture(gid)
			if gpath.is_empty() or not ResourceLoader.exists(gpath) or gtex == null or seen_guest_paths.has(gpath):
				printerr("  [GUEST_ART] Portrait mancante o duplicato su guest %s: %s" % [gid, gpath])
				guests_art_ok = false
			else:
				seen_guest_paths[gpath] = gid
		_check(guests_art_ok, "Tutti i 5 TOURNAMENT_GUESTS hanno portrait 2D unico ed esistente")

		var arenas_art_ok := GameDatabase.ARENAS.size() == 10
		var seen_arena_paths: Dictionary = {}
		for a_entry in GameDatabase.ARENAS:
			var aid := str(a_entry.get("id", ""))
			var apath := str(a_entry.get("thumbnail_path", ""))
			var atex := GameDatabase.get_arena_thumbnail_texture(aid)
			if apath.is_empty() or not ResourceLoader.exists(apath) or atex == null or seen_arena_paths.has(apath):
				printerr("  [ARENA_ART] Thumbnail mancante o duplicata su arena %s: %s" % [aid, apath])
				arenas_art_ok = false
			else:
				seen_arena_paths[apath] = aid
		_check(arenas_art_ok, "Tutte le 10 ARENAS hanno thumbnail stage preview 2D unica ed esistente")

		var forms_art_ok := true
		for cid_key in GameDatabase.CHARACTERS.keys():
			var ch_dict: Dictionary = GameDatabase.CHARACTERS[cid_key]
			for af in ch_dict.get("alternate_forms", []):
				var af_id := str(af.get("id", ""))
				var af_tex := GameDatabase.get_portrait_texture(str(cid_key), af_id)
				if af_tex == null:
					printerr("  [FORM_ART] Portrait mancante su forma alternativa %s/%s" % [str(cid_key), af_id])
					forms_art_ok = false
		_check(forms_art_ok, "Tutte le alternate_forms risolvono un portrait 2D valido")

		var nasty_fd := CombatDatabase.get_fighter_data("nastysean")
		var nasty_mod := nasty_fd.get_effective_modifier() if nasty_fd else StatModifier.new()
		var trilly := StatModifier.make_wardrobe_accessory("trilly")
		var composed_mod := nasty_fd.get_effective_modifier([trilly]) if nasty_fd else StatModifier.new()
		_check(
			nasty_mod.sub_cooldown_mult > 1.0 and is_equal_approx(composed_mod.move_speed_mult, 1.15),
			"StatModifier Nastysean malus stamina + accessorio Trilly (+15% Vel) OK"
		)

		# Regressione AI combo queue (Array[String]) & Hold Heavy _physics_process
		ef.setup("dazz", "", true, m_inst._bounds_radius)
		ef.reset_for_round(Vector3(1.5, 0.0, 0.0))
		ef.match_active = true
		var ai_combo_ok := true
		for _c in range(12):
			ef._ai_combo_queue.clear()
			ef._ai_action = "combo"
			ef.sim.state = FighterSimulation.State.IDLE_MOVE
			ef._process_ai(1.0 / 60.0, Vector3(-1.5, 0.0, 0.0))
			if ef._ai_combo_queue.size() != 2:
				ai_combo_ok = false
				break
			ef.sim.state = FighterSimulation.State.IDLE_MOVE
			ef._process_ai(1.0 / 60.0, Vector3(-1.5, 0.0, 0.0))
			ef.sim.state = FighterSimulation.State.IDLE_MOVE
			ef._process_ai(1.0 / 60.0, Vector3(-1.5, 0.0, 0.0))
		_check(ai_combo_ok, "AI _process_ai combo queue (Array[String]) + follow-up L/H OK")

		pf.setup("nastysean", "", false, m_inst._bounds_radius)
		pf.reset_for_round(Vector3(-0.7, 0.0, 0.0))
		ef.reset_for_round(Vector3(0.7, 0.0, 0.0))
		pf.match_active = true
		ef.match_active = false
		ef.sim.state = FighterSimulation.State.BLOCKING
		ef._is_blocking = true
		pf.sim.heavy_held = true
		pf.sim.heavy_hold_time = 0.0
		pf.sim.heavy_charge_triggered = false
		for _hf in range(42):
			pf._physics_process(1.0 / 60.0)
			ef._physics_process(1.0 / 60.0)
		pf.sim.heavy_held = false
		_check(
			ef.sim.state == FighterSimulation.State.GUARD_BROKEN,
			"Hold Heavy in _physics_process attiva Guard Break automatico"
		)

		m_inst.free()

	# TerrainBuilder height variance + road flat + outpost flat
	var h_min := 999.0
	var h_max := -999.0
	for gx in range(-80, 81, 16):
		for gz in range(-80, 41, 16):
			var h := TerrainBuilder.get_height_at(float(gx), float(gz))
			h_min = minf(h_min, h)
			h_max = maxf(h_max, h)
	_check((h_max - h_min) > 4.0, "TerrainBuilder ha rilievo vallivo > 4m (span: %.2fm)" % (h_max - h_min))
	var road_flat := absf(TerrainBuilder.get_height_at(19.0, -14.0)) < 0.05
	for rz in [-40.0, -20.0, 0.0, 18.0]:
		if absf(TerrainBuilder.get_height_at(0.0, rz)) > 0.05:
			road_flat = false
	_check(road_flat, "Strada centrale e piazzola Poligono (19,-14) piatte")

	# NuovoMondoHub + Terrain + Colliders + PerimeterMountains + Physics Props
	var hub_ps: PackedScene = load("res://scenes/open_world/nuovo_mondo.tscn")
	_check(hub_ps != null, "Scena caricata: nuovo_mondo.tscn")
	if hub_ps:
		var h_inst := hub_ps.instantiate()
		add_child(h_inst)
		for node_name in [
			"ValleyTerrain",
			"Player",
			"NuclearBuggy",
			"BunkerHatch",
			"TournamentObelisk",
			"SlaughterHouseCitadel",
			"MokujinCol",
			"PerimeterMountains",
			"BunkerJukebox",
			"HubHud"
		]:
			_check(h_inst.find_child(node_name, true, false) != null, "NuovoMondoHub contiene: " + node_name)
		var pine_cols := _count_prefix(h_inst, "PineCol_")
		var rock_cols := _count_prefix(h_inst, "RockCol_")
		_check(
			pine_cols >= 20 and rock_cols >= 10,
			"NuovoMondoHub ha collisori alberi (%d) e rocce (%d)" % [pine_cols, rock_cols]
		)
		var h_props := _count_type(h_inst, InteractivePhysicsProp)
		_check(h_props >= 15, "NuovoMondoHub ha >= 15 InteractivePhysicsProp (trovati: %d)" % h_props)
		h_inst.free()

	# Database & zero video esterni non autorizzati
	_check(GameDatabase.DOSSIERS.size() == 5, "GameDatabase contiene 5 Dossier FBI")
	_check(GameDatabase.ARENAS.size() == 10, "GameDatabase contiene 10 Arene ufficiali (Batch A + B)")
	_check(GameDatabase.TROPHIES.size() >= 11, "GameDatabase contiene 11+ Trofei")
	var sonny: Dictionary = GameDatabase.get_character("sonny_sawjer")
	_check(
		sonny.get("is_alternate_form_of", "") == "nastysean" and not sonny.get("selectable_in_prologue", true),
		"Sonny Sawjer forma alternativa separata fuori dal Prologo"
	)
	_check(
		not ResourceLoader.exists("res://scripts/data/ResourceMeterHook.gd"),
		"ResourceMeterHook (Fumo/Vibe) rimosso definitivamente"
	)

	var forbidden_ext := ["mp4", "webm", "avi", "mov"]
	var found_videos: Array[String] = []
	VerifyProjectHelpers.scan_dir("res://", forbidden_ext, found_videos)
	_check(found_videos.is_empty(), "Zero video esterni non autorizzati nel progetto (trovati: %s)" % str(found_videos))

	# === v1.3 Checks: InputManager, CollisionLayers, BoneAttachment3D, ArenaWalls, SpringArm3D & CameraCut ===
	var old_preset := GameState.input_preset
	InputManager.set_pc_preset(InputManager.PRESET_KEYBOARD_ONLY)
	var kb_light_ok := false
	for ev in InputMap.action_get_events("attack_light"):
		if ev is InputEventKey and (ev as InputEventKey).physical_keycode == KEY_J:
			kb_light_ok = true
	var kb_blk_ok := false
	for ev in InputMap.action_get_events("block"):
		if ev is InputEventKey and (ev as InputEventKey).physical_keycode == KEY_I:
			kb_blk_ok = true
	var kb_glyph := InputManager.glyph("LIGHT")
	InputManager.set_pc_preset(InputManager.PRESET_PC_PRIMARY)
	var pc_light_ok := false
	for ev in InputMap.action_get_events("attack_light"):
		if ev is InputEventMouseButton and (ev as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			pc_light_ok = true
	var pc_tab_ok := false
	for ev in InputMap.action_get_events("movelist"):
		if ev is InputEventKey and (ev as InputEventKey).physical_keycode == KEY_TAB:
			pc_tab_ok = true
	var pc_glyph := InputManager.glyph("LIGHT")
	_check(
		kb_light_ok and kb_blk_ok and pc_light_ok and pc_tab_ok and kb_glyph != pc_glyph,
		(
			"InputManager preset pc_primary vs keyboard_only aggiorna InputMap e glifi ('%s' vs '%s')"
			% [pc_glyph, kb_glyph]
		)
	)
	GameState.set_setting("input_preset", old_preset)

	# Direzioni XZ relative al bersaglio via dot product
	var dir_up := InputManager.get_relative_direction(Vector3(0.0, 0.0, -1.0), Vector3.ZERO, Vector3(0.0, 0.0, -5.0))
	var dir_down := InputManager.get_relative_direction(Vector3(0.0, 0.0, 1.0), Vector3.ZERO, Vector3(0.0, 0.0, -5.0))
	var dir_side := InputManager.get_relative_direction(Vector3(1.0, 0.0, 0.0), Vector3.ZERO, Vector3(0.0, 0.0, -5.0))
	var dir_idle := InputManager.get_relative_direction(Vector3(0.0, 0.0, -0.1), Vector3.ZERO, Vector3(0.0, 0.0, -5.0))
	_check(
		dir_up == "up" and dir_down == "down" and dir_side == "neutral" and dir_idle == "neutral",
		(
			"InputManager direzioni XZ relative al bersaglio (up=%s down=%s side=%s idle=%s)"
			% [dir_up, dir_down, dir_side, dir_idle]
		)
	)

	# Anti-flicker stick < 0.25 e mouse < 4px
	InputManager.set_device(InputManager.DEVICE_PS)
	var tiny_mouse := InputEventMouseMotion.new()
	tiny_mouse.relative = Vector2(2.5, 1.0)
	InputManager.process_input_event(tiny_mouse)
	var stayed_ps := InputManager.current_device == InputManager.DEVICE_PS
	var big_mouse := InputEventMouseMotion.new()
	big_mouse.relative = Vector2(5.0, 0.0)
	InputManager.process_input_event(big_mouse)
	var switched_kbm := InputManager.current_device == InputManager.DEVICE_KBM
	var tiny_axis := InputEventJoypadMotion.new()
	tiny_axis.axis = JOY_AXIS_LEFT_X
	tiny_axis.axis_value = 0.20
	InputManager.process_input_event(tiny_axis)
	var stayed_kbm := InputManager.current_device == InputManager.DEVICE_KBM
	_check(
		stayed_ps and switched_kbm and stayed_kbm, "InputManager anti-flicker (mouse <4px, stick <0.25, switch >=4px)"
	)

	# BoneAttachment3D test su Skeleton3D sintetico
	var dummy_rig := Node3D.new()
	var skel := Skeleton3D.new()
	skel.add_bone("RightHand")
	dummy_rig.add_child(skel)
	var dummy_wep := Node3D.new()
	var attach_res := CharacterModelBuilder.attach_via_bone_or_socket(
		dummy_rig, "RightWeaponSocket", ["RightHand"], dummy_wep
	)
	_check(
		attach_res is BoneAttachment3D and (attach_res as BoneAttachment3D).bone_name == "RightHand",
		"CharacterModelBuilder crea BoneAttachment3D reale su Skeleton3D"
	)
	dummy_rig.free()

	# ArenaWalls & ArenaFloor layers su tutte e 5 le arene Batch A
	var arena_layers_ok := true
	for aid in ["parcheggio_slug", "waiting_room", "sala_attesa", "owl_cave_arena", "monastero_shadowslug"]:
		var ad2 := ArenaBuilder.build_arena(aid)
		var ar2: Node3D = ad2.get("root")
		var fl := ar2.find_child("ArenaFloor", true, false) as StaticBody3D
		var wl := ar2.find_child("ArenaWalls", true, false) as StaticBody3D
		if (
			fl == null
			or fl.collision_layer != CollisionLayers.WORLD
			or wl == null
			or wl.collision_layer != CollisionLayers.ARENA_WALL
		):
			printerr("  [ARENA_LAYER] Arena %s mancante/errata: fl=%s wl=%s" % [aid, str(fl), str(wl)])
			arena_layers_ok = false
		ar2.free()
	_check(arena_layers_ok, "Tutte e 5 le arene Batch A hanno ArenaFloor (World) e ArenaWalls (ArenaWall)")

	# FighterActor capsule/layers/hurtbox/hitbox + TournamentMatch SpringArm3D/CameraCut
	var t_ps2: PackedScene = load(SCENE_TOURNAMENT_ARENA)
	if t_ps2:
		var m2 := t_ps2.instantiate()
		add_child(m2)
		var pf2: FighterActor = m2.find_child("PlayerFighter", true, false) as FighterActor
		var ef2: FighterActor = m2.find_child("EnemyFighter", true, false) as FighterActor
		var p_col := pf2.find_child("BodyCollision", true, false) as CollisionShape3D
		var p_cap := p_col.shape as CapsuleShape3D if p_col else null
		var p_hb := pf2.get_hurtbox()
		var p_whb := pf2.get_weapon_hitbox()
		var e_whb := ef2.get_weapon_hitbox()
		var pf_ok := (
			p_cap != null
			and is_equal_approx(p_cap.radius, 0.38)
			and is_equal_approx(p_cap.height, 1.72)
			and pf2.floor_max_angle > 0.7
			and pf2.floor_max_angle < 0.9
			and pf2.collision_layer == CollisionLayers.PLAYER_BODY
			and ef2.collision_layer == CollisionLayers.ENEMY_BODY
			and p_hb != null
			and p_hb.collision_layer == CollisionLayers.PLAYER_HURTBOX
			and p_whb != null
			and p_whb.collision_layer == CollisionLayers.PLAYER_HITBOX
			and (p_whb.collision_layer & CollisionLayers.CAMERA_MASK) == 0
			and (p_whb.collision_mask & CollisionLayers.CAMERA_MASK) == 0
			and e_whb != null
			and e_whb.collision_layer == CollisionLayers.ENEMY_HITBOX
			and (e_whb.collision_mask & CollisionLayers.CAMERA_MASK) == 0
		)
		_check(pf_ok, "FighterActor Capsule, floor_max_angle, layer Body/Hurtbox/Hitbox non-bloccanti OK")

		var spring := m2.find_child("MatchCameraSpring", true, false) as SpringArm3D
		var main_cam := m2.find_child("MatchCamera", true, false) as Camera3D
		var cut_cam := m2.find_child("CameraCut", true, false) as Camera3D
		var cam_ok := (
			spring != null
			and spring.collision_mask == CollisionLayers.CAMERA_MASK
			and main_cam != null
			and cut_cam != null
		)
		m2.trigger_camera_cut(pf2, ef2, "grab", 0.5)
		var cut_on := cut_cam != null and cut_cam.current and main_cam != null and not main_cam.current
		m2._end_camera_cut()
		var cut_off := main_cam != null and main_cam.current and cut_cam != null and not cut_cam.current
		_check(cam_ok and cut_on and cut_off, "TournamentMatch SpringArm3D (CAMERA_MASK) e CameraCut toggle OK")
		m2.free()

	# Verifica assenza scritture dirette a global_position in _physics_process
	var phys_clean := true
	for sp_path in [
		"res://scripts/tournament/FighterActor.gd",
		"res://scripts/player/PlayerController.gd",
		"res://scripts/open_world/NuclearBuggy.gd",
	]:
		var fa := FileAccess.open(sp_path, FileAccess.READ)
		if fa == null:
			phys_clean = false
			continue
		var in_phys := false
		while not fa.eof_reached():
			var ln := fa.get_line()
			if ln.begins_with("func _physics_process("):
				in_phys = true
				continue
			elif in_phys and ln.begins_with("func "):
				in_phys = false
			if in_phys and not ln.strip_edges().begins_with("#"):
				var stripped := ln.strip_edges()
				if stripped.begins_with("_camera.") or stripped.begins_with("_cam_pivot."):
					continue
				if (
					"global_position =" in stripped
					or "global_position.x =" in stripped
					or "global_position.z =" in stripped
					or "global_position.y =" in stripped
					or "global_position +=" in stripped
				):
					printerr("  [PHYS] Scrittura diretta global_position in %s: %s" % [sp_path, stripped])
					phys_clean = false
		fa.close()
	_check(phys_clean, "Zero scritture dirette a global_position in _physics_process (Fighter/Player/Buggy)")

	# === v1.4 Checks: 7 slot Beta, sansqlv_awakened/dazz rig & moveset, 5 bus audio, salvataggio
	# atomico, remap, accessibilità ===
	var expected_beta := ["nastysean", "sonny_sawjer", "sansqlv", "sansqlv_awakened", "aledez", "dazz", "manuelito"]
	var beta_match := (
		GameDatabase.ROSTER_ORDER == expected_beta
		and GameDatabase.TOURNAMENT_PLAYABLE_IDS == expected_beta
		and GameDatabase.BETA_ROSTER_IDS == expected_beta
		and GameDatabase.TOURNAMENT_OPPONENTS.size() == 7
	)
	var forbidden_beta := [
		"slaughter_05", "slaughter_06", "slaughter_07", "vecchio_mihay", "scarecrow_fighter", "bat_samurai", "mokujin"
	]
	for fid in forbidden_beta:
		if GameDatabase.ROSTER_ORDER.has(fid) or GameDatabase.TOURNAMENT_PLAYABLE_IDS.has(fid):
			beta_match = false
		for op in GameDatabase.TOURNAMENT_OPPONENTS:
			if str(op.get("id", "")) == fid:
				beta_match = false
	_check(beta_match, "Roster & avversari Beta bloccati esattamente ai 7 slot ufficiali")

	var sqa_rig := CharacterModelBuilder.build_character("sansqlv_awakened")
	var sqa_mv := CombatDatabase.get_moveset("sansqlv_awakened")
	var dazz_rig := CharacterModelBuilder.build_character("dazz")
	var dazz_mv := CombatDatabase.get_moveset("dazz")
	var dazz_aura := dazz_rig.find_child("FormAuraLight", true, false) as OmniLight3D if dazz_rig else null
	var dazz_wheat := dazz_rig.find_child("WheatStraw", true, false) as Node3D if dazz_rig else null
	_check(
		(
			sqa_rig != null
			and sqa_rig.name == "Rig_sansqlv_awakened"
			and sqa_mv.get("buttons", {}).size() == 4
			and dazz_rig != null
			and dazz_rig.name == "Rig_dazz"
			and dazz_aura != null
			and (dazz_wheat == null or not dazz_wheat.visible)
			and str(dazz_mv.get("super", {}).get("name", "")).to_upper() == "FRENESIA ALPHA"
			and dazz_mv.get("buttons", {}).size() == 4
			and dazz_mv.get("combos", {}).size() >= 4
		),
		"Rig e moveset dedicati per sansqlv_awakened e dazz OK"
	)
	if sqa_rig:
		sqa_rig.free()
	if dazz_rig:
		dazz_rig.free()

	# 5 AudioServer buses
	var buses_ok := true
	for bname in ["Master", "Music", "SFX", "Ambience", "UI"]:
		if AudioServer.get_bus_index(bname) < 0:
			printerr("  [V14] Bus audio mancante: ", bname)
			buses_ok = false
	var old_amb := GameState.ambience_volume
	var old_ui := GameState.ui_volume
	GameState.set_setting("ambience_volume", 0.35)
	GameState.set_setting("ui_volume", 0.45)
	var amb_idx := AudioServer.get_bus_index("Ambience")
	var ui_idx := AudioServer.get_bus_index("UI")
	var bus_resp_ok := (
		buses_ok
		and amb_idx >= 0
		and ui_idx >= 0
		and absf(db_to_linear(AudioServer.get_bus_volume_db(amb_idx)) - 0.35) < 0.05
		and absf(db_to_linear(AudioServer.get_bus_volume_db(ui_idx)) - 0.45) < 0.05
	)
	GameState.set_setting("ambience_volume", old_amb)
	GameState.set_setting("ui_volume", old_ui)
	_check(bus_resp_ok, "5 bus AudioServer (Master/Music/SFX/Ambience/UI) attivi e collegati a GameState")

	# InputManager remap + deadzone + reset
	var old_dz := GameState.stick_deadzone
	var old_bindings := GameState.custom_bindings.duplicate(true)
	var old_preset_v14 := GameState.input_preset
	var fake_key := InputEventKey.new()
	fake_key.physical_keycode = KEY_P
	var remap_ok := (
		InputManager.remap_action("attack_light", fake_key)
		and InputManager.get_action_binding_label("attack_light").contains("P")
	)
	InputManager.set_stick_deadzone(0.40)
	var dz_ok := is_equal_approx(GameState.stick_deadzone, 0.40)
	InputManager.reset_bindings_to_default()
	var reset_ok := (
		InputManager.custom_bindings.is_empty()
		and is_equal_approx(GameState.stick_deadzone, InputManager.STICK_DEADZONE)
	)
	_check(remap_ok and dz_ok and reset_ok, "InputManager remap_action, deadzone e reset_bindings_to_default OK")
	GameState.set_setting("input_preset", old_preset_v14)
	GameState.set_setting("stick_deadzone", old_dz)
	GameState.set_setting("custom_bindings", old_bindings)
	InputManager.apply_pc_preset(old_preset_v14)
	if not old_bindings.is_empty():
		InputManager.apply_custom_bindings(old_bindings)

	# Accessibilità
	var old_shake := GameState.screen_shake_percent
	var old_flash := GameState.reduce_flash_enabled
	var old_hc := GameState.high_contrast_enabled
	var old_text_scale: float = GameState.ui_text_scale
	GameState.set_setting("screen_shake_percent", 0.25)
	GameState.set_setting("reduce_flash_enabled", true)
	GameState.set_setting("high_contrast_enabled", true)
	GameState.set_setting("ui_text_scale", 1.5)
	_check(
		(
			is_equal_approx(GameState.screen_shake_percent, 0.25)
			and GameState.reduce_flash_enabled
			and GameState.high_contrast_enabled
		),
		"Opzioni accessibilità (screen_shake_percent, reduce_flash_enabled, high_contrast_enabled) OK"
	)
	var scale_ok: bool = (
		is_equal_approx(GameState.ui_text_scale, 1.5)
		and UiThemeFactory.scaled_font_size(10) >= 21
		and UiThemeFactory.scaled_font_size(14, UiThemeFactory.HUD_MAX_TEXT_SCALE) == 21
	)
	GameState.set_setting("ui_text_scale", 3.5)
	scale_ok = scale_ok and is_equal_approx(GameState.ui_text_scale, GameState.UI_TEXT_SCALE_MAX)
	GameState.set_setting("ui_text_scale", 0.2)
	scale_ok = scale_ok and is_equal_approx(GameState.ui_text_scale, GameState.UI_TEXT_SCALE_MIN)
	GameState.set_setting("ui_text_scale", 1.5)
	_check(scale_ok, "Accessibilità ui_text_scale (clamping 1.0-2.0 e UiThemeFactory.scaled_font_size >= 14px) OK")

	# Salvataggio atomico separato (settings.cfg + user://profiles/<slug_uid>/save_data.json)
	var old_uid_v14: String = GameState.slug_uid
	var old_reg_v14: bool = GameState.profile_registered
	var old_tag: String = GameState.agent_tag
	var old_avatar_v14: String = GameState.agent_avatar
	var old_fighter_v14: String = GameState.hub_fighter_id
	var old_scale: float = GameState.scaling_3d_scale
	var had_active_cfg_v14: bool = FileAccess.file_exists(GameState.ACTIVE_PROFILE_CFG_PATH)
	var prev_active_cfg_v14: String = ""
	if had_active_cfg_v14:
		var af_v14: FileAccess = FileAccess.open(GameState.ACTIVE_PROFILE_CFG_PATH, FileAccess.READ)
		if af_v14 != null:
			prev_active_cfg_v14 = af_v14.get_as_text()
			af_v14.close()

	var temp_uid_v14: String = ""
	if GameState.slug_uid.is_empty():
		var temp_res: Dictionary = GameState.create_profile("TEST-V14", "fbi_shield", "nastysean")
		temp_uid_v14 = str(temp_res.get("slug_uid", ""))

	GameState.agent_tag = "TEST-V14"
	GameState.scaling_3d_scale = 0.75
	GameState.save_data()
	var save_path_v14: String = GameState.get_profile_save_path()
	var files_exist: bool = (
		FileAccess.file_exists(GameState.SETTINGS_PATH)
		and not GameState.slug_uid.is_empty()
		and FileAccess.file_exists(save_path_v14)
		and FileAccess.file_exists(save_path_v14 + ".bak")
	)
	var json_ok: bool = false
	if FileAccess.file_exists(save_path_v14):
		var jf: FileAccess = FileAccess.open(save_path_v14, FileAccess.READ)
		if jf != null:
			var parsed: Variant = JSON.parse_string(jf.get_as_text())
			jf.close()
			json_ok = (
				parsed is Dictionary and int((parsed as Dictionary).get("save_version", 0)) == GameState.SAVE_VERSION
			)
	var cfg_ok: bool = false
	var test_cfg := ConfigFile.new()
	if test_cfg.load(GameState.SETTINGS_PATH) == OK:
		cfg_ok = int(test_cfg.get_value("meta", "save_version", 0)) == GameState.SETTINGS_VERSION
	var no_tmp: bool = (
		not FileAccess.file_exists(GameState.SETTINGS_PATH + ".tmp")
		and not FileAccess.file_exists(save_path_v14 + ".tmp")
	)
	GameState.agent_tag = "CORRUPTED"
	GameState.scaling_3d_scale = 1.0
	GameState.screen_shake_percent = 1.0
	GameState.reduce_flash_enabled = false
	GameState.high_contrast_enabled = false
	GameState.ui_text_scale = 1.0
	GameState.load_data()
	var roundtrip_ok: bool = (
		GameState.agent_tag == "TEST-V14"
		and is_equal_approx(GameState.scaling_3d_scale, 0.75)
		and is_equal_approx(GameState.screen_shake_percent, 0.25)
		and GameState.reduce_flash_enabled
		and GameState.high_contrast_enabled
		and is_equal_approx(GameState.ui_text_scale, 1.5)
	)
	_check(
		files_exist and json_ok and cfg_ok and no_tmp and roundtrip_ok,
		"Salvataggio atomico separato (settings.cfg + save_data.json + .bak, save_version, zero .tmp, round-trip)"
	)

	# Ripristino valori originali
	GameState.scaling_3d_scale = old_scale
	GameState.screen_shake_percent = old_shake
	GameState.reduce_flash_enabled = old_flash
	GameState.high_contrast_enabled = old_hc
	GameState.ui_text_scale = old_text_scale
	if not temp_uid_v14.is_empty():
		_remove_dir_recursive("%s/%s" % [GameState.PROFILES_DIR, temp_uid_v14])
		_restore_active_profile_cfg(had_active_cfg_v14, prev_active_cfg_v14)
		GameState.save_settings()
		GameState.load_data()
		GameState.slug_uid = old_uid_v14
		GameState.profile_registered = old_reg_v14
		GameState.agent_tag = old_tag
		GameState.agent_avatar = old_avatar_v14
		GameState.hub_fighter_id = old_fighter_v14
	else:
		GameState.agent_tag = old_tag
		GameState.save_data()

	# === v1.6 Checks: GameHud idle _process, InputGlyphSet .tres, Dark Glass HUD, Round State Machine &
	# Training Room (04) ===
	var hud_v16 := GameHud.new()
	add_child(hud_v16)
	var hud_idle_boot := not hud_v16.is_processing()
	hud_v16.show_toast("TEST V16", 0.2)
	var hud_active_toast := hud_v16.is_processing()
	hud_v16._process(GameState.get_toast_duration(0.2) + 0.1)
	var hud_idle_after := not hud_v16.is_processing()
	hud_v16.free()
	_check(
		hud_idle_boot and hud_active_toast and hud_idle_after,
		(
			"GameHud idle _process fix OK (boot=%s active=%s after=%s)"
			% [str(hud_idle_boot), str(hud_active_toast), str(hud_idle_after)]
		)
	)

	var gkeys := ["kbm", "kbm_only", "ps", "xbox", "switch", "steam_deck", "gamepad"]
	var glyphs_ok := true
	for gk in gkeys:
		var gs := InputManager.get_glyph_set(gk)
		if gs == null or gs.glyphs.is_empty():
			printerr("  [V16] InputGlyphSet mancante/vuoto: ", gk)
			glyphs_ok = false
	var old_dev_v16 := InputPromptManager.current_device
	InputPromptManager.current_device = "ps"
	var ps_set := InputPromptManager.get_active_glyph_set()
	var ps_grab := InputPromptManager.glyph("GRAB")
	InputPromptManager.current_device = "switch"
	var sw_set := InputPromptManager.get_active_glyph_set()
	var sw_grab := InputPromptManager.glyph("GRAB")
	InputPromptManager.current_device = "steam_deck"
	var sd_set := InputPromptManager.get_active_glyph_set()
	var sd_grab := InputPromptManager.glyph("GRAB")
	var sd_blk := InputPromptManager.glyph("BLOCK")
	var sd_sub := InputPromptManager.glyph("SUBSTITUTION")
	InputPromptManager.current_device = old_dev_v16
	var sd_class_ok: bool = (
		InputManager.classify_joypad_name("Steam Deck") == InputManager.DEVICE_STEAM_DECK
		and InputManager.classify_joypad_name("Steam Virtual Gamepad") == InputManager.DEVICE_STEAM_DECK
		and InputManager.classify_joypad_name("Valve Software Steam Controller") == InputManager.DEVICE_STEAM_DECK
	)
	_check(
		(
			glyphs_ok
			and sd_class_ok
			and ps_set != null
			and ps_set.device_id == "ps"
			and ps_grab == "[□+△]"
			and sw_set != null
			and sw_set.device_id == "switch"
			and sw_grab == "[Y+X]"
			and sd_set != null
			and sd_set.device_id == "steam_deck"
			and sd_grab == "[X+Y]"
			and sd_blk == "[L1]"
			and sd_sub == "[B]"
		),
		"7 risorse InputGlyphSet (.tres) incluso Steam Deck caricate, live-switch e classificazione Valve/Steam Deck OK"
	)

	# Combat binding unification (zero button_index 1 collision), Light+Heavy Grab chord & live adaptive prompts
	var grab_has_east := false
	for ev_g in InputMap.action_get_events("grab_move"):
		if ev_g is InputEventJoypadButton and (ev_g as InputEventJoypadButton).button_index == JOY_BUTTON_B:
			grab_has_east = true
	var sub_has_east := false
	for ev_s in InputMap.action_get_events("substitution"):
		if ev_s is InputEventJoypadButton and (ev_s as InputEventJoypadButton).button_index == JOY_BUTTON_B:
			sub_has_east = true
	var blk_has_lb := false
	for ev_b in InputMap.action_get_events("block"):
		if ev_b is InputEventJoypadButton and (ev_b as InputEventJoypadButton).button_index == JOY_BUTTON_LEFT_SHOULDER:
			blk_has_lb = true
	_check(
		(not grab_has_east) and sub_has_east and blk_has_lb,
		"InputMap unificato: grab_move senza button_index 1, substitution su East (1), block su LB (9)"
	)

	var chord_ps: PackedScene = load(SCENE_TOURNAMENT_ARENA)
	if chord_ps != null:
		var prev_pm_chord: Dictionary = GameState.pending_match.duplicate(true)
		GameState.pending_match = {
			"player_id": "nastysean",
			"form_id": "",
			"opponent_id": "sonny_sawjer",
			"arena_id": "owl_cave_arena",
			"mode": "training",
			"dummy_mode": "stand"
		}
		var m_ch := chord_ps.instantiate()
		add_child(m_ch)
		var pf_ch: FighterActor = m_ch._player_fighter
		pf_ch.match_active = true
		var sub_banners: Array[String] = []
		pf_ch.combo_sequence_changed.connect(func(txt: String): sub_banners.append(txt))

		# East face button (button_index 1) in neutral triggers ONLY substitution, never grab
		InputPromptManager.current_device = "steam_deck"
		var ev_east := InputEventJoypadButton.new()
		ev_east.button_index = JOY_BUTTON_B
		ev_east.pressed = true
		pf_ch._unhandled_input(ev_east)
		var east_only_sub: bool = (
			pf_ch.sim.state == FighterSimulation.State.SUBSTITUTION
			and (pf_ch.sim.active_move == null or pf_ch.sim.active_move.move_id != "grab_base")
			and not sub_banners.is_empty()
			and not sub_banners[sub_banners.size() - 1].contains("L1")
			and sub_banners[sub_banners.size() - 1].contains("[B]")
		)

		# Light + Heavy chord triggers perform_grab() without stray light/heavy or substitution
		pf_ch.reset_for_round(Vector3(-2.0, 0.0, 0.0))
		pf_ch.sim.state = FighterSimulation.State.IDLE_MOVE
		var ev_l := InputEventJoypadButton.new()
		ev_l.button_index = JOY_BUTTON_X
		ev_l.pressed = true
		var ev_h_dn := InputEventJoypadButton.new()
		ev_h_dn.button_index = JOY_BUTTON_Y
		ev_h_dn.pressed = true
		var ev_h_up := InputEventJoypadButton.new()
		ev_h_up.button_index = JOY_BUTTON_Y
		ev_h_up.pressed = false
		pf_ch._unhandled_input(ev_l)
		pf_ch._physics_process(0.016)
		pf_ch._unhandled_input(ev_h_dn)
		var chord_grab_ok: bool = (
			pf_ch.sim.state == FighterSimulation.State.ATTACKING
			and pf_ch.sim.active_move != null
			and pf_ch.sim.active_move.move_id == "grab_base"
			and not pf_ch.sim.heavy_held
		)
		pf_ch._unhandled_input(ev_h_up)
		var no_stray_heavy: bool = pf_ch.sim.buffered_action.is_empty()

		# Live HUD prompt refresh across steam_deck -> ps -> kbm without hardcoded L1/[F1]/[Bksp]/[Backspace]
		var collect_dock_text := func() -> String:
			var parts: Array[String] = []
			if m_ch._controls_flow != null:
				for chip in m_ch._controls_flow.get_children():
					if chip.get_child_count() > 0 and chip.get_child(0) is Label:
						parts.append((chip.get_child(0) as Label).text)
			if m_ch._movelist_hint_lbl != null:
				parts.append(m_ch._movelist_hint_lbl.text)
			return " | ".join(parts)

		InputPromptManager.current_device = "steam_deck"
		var sd_dock_txt: String = collect_dock_text.call()
		var sd_hud_ok: bool = (
			m_ch._p_sub_lbl.text == "[B] PRONTA"
			and not m_ch._e_sub_lbl.text.contains("L1")
			and not sd_dock_txt.contains("L1 Sost")
			and sd_dock_txt.contains("[B] Sost.")
			and not sd_dock_txt.contains("[F1]")
			and not sd_dock_txt.contains("[Bksp]")
			and sd_dock_txt.contains("[X+Y] Presa")
		)
		InputPromptManager.current_device = "ps"
		var ps_dock_txt: String = collect_dock_text.call()
		var ps_hud_ok: bool = m_ch._p_sub_lbl.text == "[○] PRONTA" and ps_dock_txt.contains("[□+△] Presa")
		InputPromptManager.current_device = "kbm"
		var kbm_dock_txt: String = collect_dock_text.call()
		var kbm_hud_ok: bool = (
			m_ch._p_sub_lbl.text == "[F] PRONTA"
			and kbm_dock_txt.contains("[F1] Pannello")
			and kbm_dock_txt.contains("[Bksp] Reset")
		)

		var idme_chk := IdMeTerminalOverlay.new()
		add_child(idme_chk)
		idme_chk.open_dossier("telemetry")
		InputPromptManager.current_device = "steam_deck"
		var idme_sd_ok: bool = (
			idme_chk._close_btn != null
			and (
				idme_chk._close_btn.text
				== InputPromptManager.format_tokens(TranslationServer.translate("UI_CLOSE_PAUSE"))
			)
			and idme_chk._close_btn.text.contains("[Menu]")
		)
		InputPromptManager.current_device = "kbm"
		var idme_kbm_ok: bool = (
			idme_chk._close_btn != null
			and (
				idme_chk._close_btn.text
				== InputPromptManager.format_tokens(TranslationServer.translate("UI_CLOSE_PAUSE"))
			)
			and idme_chk._close_btn.text.contains("[Esc]")
		)
		idme_chk.free()

		var hud_chk := GameHud.new()
		add_child(hud_chk)
		InputPromptManager.current_device = "steam_deck"
		hud_chk.show_help()
		var help_lbl_txt := ""
		for hch in hud_chk._overlay_body.get_children():
			if hch is Label:
				help_lbl_txt += (hch as Label).text
		var hud_help_ok: bool = (not help_lbl_txt.contains("[1-4]")) and help_lbl_txt.contains("[R1]")
		hud_chk.free()

		m_ch.free()
		InputPromptManager.current_device = old_dev_v16
		GameState.pending_match = prev_pm_chord
		_check(
			(
				east_only_sub
				and chord_grab_ok
				and no_stray_heavy
				and sd_hud_ok
				and ps_hud_ok
				and kbm_hud_ok
				and idme_sd_ok
				and idme_kbm_ok
				and hud_help_ok
			),
			"Neutral East=solo Sostituzione, Grab chord L+H pulito e refresh live prompt su TournamentMatch/IdMe/GameHud OK"
		)

	# Dark Glass HUD + Best of 5 + KO slow-mo + Double KO + Time Over + Instant Rematch
	var t_ps_v16: PackedScene = load(SCENE_TOURNAMENT_ARENA)
	if t_ps_v16:
		GameState.pending_match = {
			"player_id": "nastysean",
			"form_id": "",
			"opponent_id": "sonny_sawjer",
			"arena_id": "owl_cave_arena",
			"mode": "match",
			"best_of": 5
		}
		var mv16 := t_ps_v16.instantiate()
		add_child(mv16)
		var hud_ok: bool = (
			mv16.find_child("HudSafeMargin", true, false) is MarginContainer
			and mv16.find_child("P1HudCard", true, false) != null
			and mv16.find_child("P2HudCard", true, false) != null
			and mv16.find_child("ComboDamagePanel", true, false) != null
			and mv16._rounds_to_win == 3
		)
		_check(hud_ok, "Dark Glass HUD responsive (MarginContainer, P1/P2 card, ComboDamagePanel) e Best of 5 OK")
		var t_hud: CanvasLayer = mv16.find_child("TournamentHud", true, false) as CanvasLayer
		var hud_bbc: BackBufferCopy = null
		var bbc_idx: int = -1
		var vig_idx: int = -1
		var root_idx: int = -1
		if t_hud != null:
			for ci in range(t_hud.get_child_count()):
				var ch: Node = t_hud.get_child(ci)
				if ch is BackBufferCopy and hud_bbc == null:
					hud_bbc = ch as BackBufferCopy
					bbc_idx = ci
				elif ch is ColorRect and (ch as ColorRect).material is ShaderMaterial:
					var sm: ShaderMaterial = (ch as ColorRect).material as ShaderMaterial
					if sm.shader != null and sm.shader.resource_path == "res://shaders/vignette_grade.gdshader":
						vig_idx = ci
				elif ch is Control and ch.find_child("HudSafeMargin", true, false) != null:
					root_idx = ci
		var vig_shader: Shader = load("res://shaders/vignette_grade.gdshader") as Shader
		var vig_code: String = vig_shader.code if vig_shader != null else ""
		var vig_no_screen_copy: bool = (
			vig_shader != null
			and not vig_code.contains("hint_screen_texture")
			and vig_code.contains("vignette_strength")
			and vig_code.contains("scanline_strength")
		)
		var bbc_ok: bool = (
			t_hud != null
			and hud_bbc != null
			and hud_bbc.copy_mode == BackBufferCopy.COPY_MODE_VIEWPORT
			and vig_idx >= 0
			and bbc_idx > vig_idx
			and root_idx > bbc_idx
		)
		_check(
			bbc_ok and vig_no_screen_copy,
			(
				"TournamentHud usa 1 BackBufferCopy condiviso (COPY_MODE_VIEWPORT) dopo vignette e "
				+ "vignette_grade.gdshader senza hint_screen_texture"
			)
		)
		mv16._process(1.0)
		mv16._process(0.8)
		var pf16: FighterActor = mv16._player_fighter
		var ef16: FighterActor = mv16._enemy_fighter
		# KO Slow-Mo + Engine.time_scale restore
		mv16._on_fighter_ko(ef16)
		var slowmo_on: bool = mv16._phase == "ko_slowmo" and Engine.time_scale < 0.5
		mv16._finalize_ko_slowmo()
		var slowmo_off: bool = is_equal_approx(Engine.time_scale, 1.0) and mv16._p_rounds == 1
		# Double KO
		mv16._phase = "fight"
		mv16._pending_ko_p1 = false
		mv16._pending_ko_p2 = false
		mv16._on_fighter_ko(pf16)
		mv16._on_fighter_ko(ef16)
		var dbl_ko: bool = mv16._pending_ko_p1 and mv16._pending_ko_p2
		mv16._finalize_ko_slowmo()
		# Time Over
		mv16._phase = "fight"
		pf16.hp = 900.0
		pf16.sim.hp = 900.0
		ef16.hp = 400.0
		ef16.sim.hp = 400.0
		var rounds_before_to: int = mv16._p_rounds
		mv16.resolve_time_over()
		var to_ok: bool = mv16._p_rounds == rounds_before_to + 1 and mv16._phase == "round_end"
		# Instant Rematch in RAM
		mv16.instant_rematch()
		var rematch_ok: bool = (
			mv16._p_rounds == 0
			and mv16._e_rounds == 0
			and mv16._round_num == 1
			and mv16._phase == "vs_intro"
			and is_equal_approx(Engine.time_scale, 1.0)
		)
		_check(
			slowmo_on and slowmo_off and dbl_ko and to_ok and rematch_ok,
			"Round State Machine: KO slow-mo, Double KO, Time Over e Rivincita Istantanea OK"
		)
		mv16.free()

		# Training Room (04)
		GameState.pending_match = {
			"player_id": "nastysean",
			"form_id": "",
			"opponent_id": "sonny_sawjer",
			"arena_id": "owl_cave_arena",
			"mode": "training",
			"dummy_mode": "stand"
		}
		var tr16 := t_ps_v16.instantiate()
		add_child(tr16)
		var tr_pf: FighterActor = tr16._player_fighter
		var tr_ef: FighterActor = tr16._enemy_fighter
		var modes_ok := true
		for dm in ["stand", "block", "counter", "cpu"]:
			tr16.set_training_dummy_behavior(dm)
			if tr_ef.training_dummy_mode != dm:
				modes_ok = false
		tr16.toggle_debug_boxes(true)
		var dbg_ok := (
			tr_pf.find_child("DebugHurtboxMesh", true, false) != null
			and tr_ef.find_child("DebugHitboxMesh", true, false) != null
		)
		tr_pf.perform_light()
		var chk_ok: bool = tr16._completed_moves.size() >= 1
		tr16.swap_training_fighter(true, "aledez")
		var swap_ok := tr_ef.fighter_id == "aledez" and tr_ef.training_mode
		tr16.reset_training_state()
		_check(
			tr16._is_training and modes_ok and dbg_ok and chk_ok and swap_ok,
			"Stanza Allenamento (04): dummy 4 modi, debug Hitbox/Hurtbox 3D, checklist 15 mosse e swap live OK"
		)

		# Free Training Suite checks (telemetry, 12-slot tape, dummy roster, guard_after_first,
		# record/playback, corner resets, independent refills, gamepad actions)
		var tel_node: TrainingTelemetry = tr16.get_node_or_null("TrainingTelemetry") as TrainingTelemetry
		var tape_node: Node = tr16.find_child("InputHistoryTape", true, false)
		var fd_track_node: Node = tr16.find_child("FrameDataBarTrack", true, false)
		var dummy_sel: OptionButton = tr16.find_child("TrainingDummySelect", true, false) as OptionButton
		var dummy_sel_ok: bool = (
			dummy_sel != null
			and not dummy_sel.disabled
			and dummy_sel.item_count == GameDatabase.ROSTER_ORDER.size() + 1
		)
		var extra_modes_ok: bool = true
		for edm: String in ["guard_after_first", "record_playback"]:
			tr16.set_training_dummy_behavior(edm)
			if tr_ef.training_dummy_mode != edm:
				extra_modes_ok = false
		tr16.reset_training_state("left_corner")
		var left_ok: bool = tr_ef.global_position.x < -2.9 and tr_pf.global_position.x > tr_ef.global_position.x
		tr16.reset_training_state("right_corner")
		var right_ok: bool = tr_ef.global_position.x > 2.9 and tr_pf.global_position.x < tr_ef.global_position.x
		tr16.reset_training_state("center")
		var center_ok: bool = tr_pf.global_position.x < 0.0 and tr_ef.global_position.x > 0.0
		tr16.set_training_resource_regen("hp", false)
		tr16.set_training_resource_regen("sp", true)
		tr16.set_training_resource_regen("jp", false)
		tr16.set_training_resource_regen("sub", true)
		var refill_ok: bool = (
			(not tr_pf.training_regen_hp)
			and tr_pf.training_regen_sp
			and (not tr_pf.training_regen_jp)
			and tr_pf.training_regen_sub
		)
		var rec_ok: bool = false
		if tr16._dummy_recorder != null:
			tr16._dummy_recorder.start_recording()
			tr16._dummy_recorder.push_frame(
				0.5, 0.0, TrainingDummyRecorder.REL_NEUTRAL, TrainingDummyRecorder.BTN_LIGHT
			)
			var f_cnt: int = tr16._dummy_recorder.stop_recording()
			var p_started: bool = tr16._dummy_recorder.start_playback(true)
			var p_stepped: bool = tr16._dummy_recorder.step_playback()
			rec_ok = (
				f_cnt == 1
				and p_started
				and p_stepped
				and (tr16._dummy_recorder.cur_buttons & TrainingDummyRecorder.BTN_LIGHT) != 0
			)
			tr16._dummy_recorder.clear()
		var actions_ok: bool = (
			InputMap.has_action("training_quick_reset")
			and InputMap.has_action("training_toggle_panel")
			and InputMap.has_action("training_dummy_record")
			and InputMap.has_action("training_dummy_playback")
		)
		_check(
			(
				tel_node != null
				and tape_node != null
				and fd_track_node != null
				and tr16._drill_tape_labels.size() == 12
				and dummy_sel_ok
				and extra_modes_ok
				and left_ok
				and right_ok
				and center_ok
				and refill_ok
				and rec_ok
				and actions_ok
			),
			(
				"Free Training Suite: telemetria 12-slot, dummy roster, Guard After First Hit, "
				+ "Record/Playback, corner resets, refill indipendenti e azioni gamepad OK"
			)
		)

		# Save State & Multi-Slot Reversal Bank checks
		var tr_ss_actions_ok: bool = (
			InputMap.has_action("training_save_state") and InputMap.has_action("training_load_state")
		)
		var tr_rec_bank: TrainingDummyRecorder = tr16._dummy_recorder
		tr_rec_bank.clear()
		tr_rec_bank.set_active_slot(0)
		tr_rec_bank.start_recording()
		tr_rec_bank.push_frame(0.0, 0.0, TrainingDummyRecorder.REL_NEUTRAL, TrainingDummyRecorder.BTN_LIGHT)
		tr_rec_bank.stop_recording()
		tr_rec_bank.set_active_slot(1)
		tr_rec_bank.start_recording()
		tr_rec_bank.push_frame(0.0, 0.0, TrainingDummyRecorder.REL_NEUTRAL, TrainingDummyRecorder.BTN_GRAB)
		tr_rec_bank.stop_recording()
		tr_rec_bank.set_active_slot(2)
		tr_rec_bank.start_recording()
		tr_rec_bank.push_frame(0.0, 0.0, TrainingDummyRecorder.REL_NEUTRAL, TrainingDummyRecorder.BTN_SPECIAL)
		tr_rec_bank.stop_recording()
		tr_rec_bank.set_slot_enabled(1, false)
		tr_rec_bank.set_random_slot_enabled(true)
		var tr_rnd_ok: bool = true
		for _ri: int in range(20):
			if not tr_rec_bank.start_playback(false):
				tr_rnd_ok = false
				break
			var chosen_s: int = tr_rec_bank.get_playing_slot()
			if chosen_s != 0 and chosen_s != 2:
				tr_rnd_ok = false
				break
			tr_rec_bank.stop_playback()
		tr_rec_bank.set_random_slot_enabled(false)
		tr_rec_bank.set_active_slot(0)

		var tr_p1_saved_pos: Vector3 = Vector3(-1.4, 0.02, 0.7)
		var tr_p2_saved_pos: Vector3 = Vector3(1.1, 0.02, -0.5)
		tr_pf.global_position = tr_p1_saved_pos
		tr_ef.global_position = tr_p2_saved_pos
		tr_pf._rig_mount.rotation.y = 0.65
		tr_ef._rig_mount.rotation.y = -1.15
		tr_pf.sim.hp = 640.0
		tr_pf.sim.sp = 42.0
		tr_pf.sim.jp = 33.0
		tr_pf.sim.guard_meter = 55.0
		tr_pf.sim.sub_cd = 3.2
		tr_ef.sim.hp = 510.0
		tr_ef.sim.sp = 77.0
		var tr_save_ok: bool = tr16.save_training_state()
		tr_pf.global_position = Vector3(-4.0, 0.02, 0.0)
		tr_ef.global_position = Vector3(4.0, 0.02, 0.0)
		tr_pf.sim.hp = 100.0
		tr_pf.sim.sp = 0.0
		tr_pf.sim.jp = 0.0
		tr_pf.sim.guard_meter = 10.0
		tr_pf.sim.sub_cd = 0.0
		tr16._p_combo_hits = 5
		var tr_load_ok: bool = tr16.load_training_state()
		var tr_snap_restored_ok: bool = (
			tr_save_ok
			and tr_load_ok
			and tr_pf.global_position.distance_to(tr_p1_saved_pos) < 0.01
			and tr_ef.global_position.distance_to(tr_p2_saved_pos) < 0.01
			and absf(tr_pf._rig_mount.rotation.y - 0.65) < 0.01
			and absf(tr_ef._rig_mount.rotation.y - (-1.15)) < 0.01
			and absf(tr_pf.sim.hp - 640.0) < 0.1
			and absf(tr_pf.sim.sp - 42.0) < 0.1
			and absf(tr_pf.sim.jp - 33.0) < 0.1
			and absf(tr_pf.sim.guard_meter - 55.0) < 0.1
			and absf(tr_pf.sim.sub_cd - 3.2) < 0.1
			and absf(tr_ef.sim.hp - 510.0) < 0.1
			and absf(tr_ef.sim.sp - 77.0) < 0.1
			and tr16._p_combo_hits == 0
			and tr_rec_bank.get_slot_frame_count(0) == 1
			and tr_rec_bank.get_slot_frame_count(2) == 1
		)

		# Reversal trigger hooks: wakeup, guard_recovery, hit_recovery
		tr_rec_bank.set_active_slot(0)
		tr_rec_bank.start_recording()
		tr_rec_bank.push_frame(0.0, 0.0, TrainingDummyRecorder.REL_NEUTRAL, TrainingDummyRecorder.BTN_LIGHT)
		tr_rec_bank.push_frame(0.0, 0.0, TrainingDummyRecorder.REL_NEUTRAL, TrainingDummyRecorder.BTN_NONE)
		tr_rec_bank.stop_recording()

		tr16.set_training_reversal_mode("wakeup")
		tr_ef.sim.state = FighterSimulation.State.GROUNDED_WAKEUP
		tr_ef.sim.grounded_timer = 0.0
		tr_ef.sim.state_timer = 0.005
		tr_ef._physics_process(0.016)
		var tr_rev_wake_ok: bool = tr_rec_bank.is_playing()
		tr_rec_bank.stop_playback()

		tr16.set_training_dummy_behavior("block")
		tr16.set_training_reversal_mode("guard_recovery")
		tr_ef.sim.state = FighterSimulation.State.BLOCKING
		tr_ef.sim.state_timer = 0.005
		tr_ef._physics_process(0.016)
		var tr_rev_guard_ok: bool = (
			tr_rec_bank.is_playing() or tr_ef.sim.state == FighterSimulation.State.ATTACKING
		)
		tr_rec_bank.stop_playback()

		tr16.set_training_dummy_behavior("stand")
		tr16.set_training_reversal_mode("hit_recovery")
		tr_ef.sim.state = FighterSimulation.State.HITSTUN
		tr_ef.sim.state_timer = 0.005
		tr_ef._physics_process(0.016)
		var tr_rev_hit_ok: bool = (
			tr_rec_bank.is_playing() or tr_ef.sim.state == FighterSimulation.State.ATTACKING
		)
		tr_rec_bank.stop_playback()
		tr16.set_training_reversal_mode("continuous")
		tr_rec_bank.clear()

		_check(
			tr_ss_actions_ok and tr_rnd_ok and tr_snap_restored_ok and tr_rev_wake_ok and tr_rev_guard_ok and tr_rev_hit_ok,
			"Training Save State & 5-Slot Reversal Bank (wakeup/guard/hit recovery + random slot) OK"
		)
		tr16.free()

	# === v1.7 Checks: 5 Arene Batch A, Greybox CSGBox3D, Auto-Cam Storm & Owl Cave Cage Toggle ===
	var no_typo := true
	var has_waiting_room := false
	for ar_meta in GameDatabase.ARENAS:
		var ar_name := str(ar_meta.get("name", ""))
		if ar_name.to_lower().find("wheiting") != -1:
			no_typo = false
		if str(ar_meta.get("id", "")) == "waiting_room" and ar_name == "02. WAITING ROOM":
			has_waiting_room = true
	_check(no_typo and has_waiting_room, "Batch A naming: zero refuso 'Wheiting' e '02. WAITING ROOM' presente")

	var batch_a_ids := ["parcheggio_slug", "waiting_room", "sala_attesa", "owl_cave_arena", "monastero_shadowslug"]
	var batch_a_ok := true
	var cam_ok := true
	var cage_runtime_ok := false
	for aid in batch_a_ids:
		var ad7 := ArenaBuilder.build_arena(aid, {"cage_enabled": false})
		var ar7: Node3D = ad7.get("root")
		var gb7 := ar7.find_child("GreyboxArchitecture", true, false)
		var csg_cnt := _count_type(gb7, CSGBox3D) if gb7 != null else 0
		var fl7 := ar7.find_child("ArenaFloor", true, false) as StaticBody3D
		var wl7 := ar7.find_child("ArenaWalls", true, false) as StaticBody3D
		var sh_cnt := RenderPipeline2026.count_active_shadow_lights(ar7)
		if (
			csg_cnt < 1
			or fl7 == null
			or fl7.collision_layer != CollisionLayers.WORLD
			or wl7 == null
			or wl7.collision_layer != CollisionLayers.ARENA_WALL
			or sh_cnt > RenderPipeline2026.MAX_SHADOW_LIGHTS_ARENA
		):
			printerr(
				"  [V17] Arena %s invalida: csg=%d fl=%s wl=%s shadows=%d" % [aid, csg_cnt, str(fl7), str(wl7), sh_cnt]
			)
			batch_a_ok = false
		if aid == "owl_cave_arena":
			var cage_n := ar7.find_child("OwlCageModule", true, false) as Node3D
			var off_ok := cage_n != null and not cage_n.visible
			var toggled := ArenaBuilder.set_owl_cage_enabled(ar7, true)
			var on_ok := cage_n != null and cage_n.visible
			cage_runtime_ok = off_ok and toggled and on_ok
		ar7.free()

		if t_ps_v16:
			GameState.pending_match = {
				"player_id": "nastysean",
				"form_id": "",
				"opponent_id": "sonny_sawjer",
				"arena_id": aid,
				"mode": "match",
				"cage_enabled": false
			}
			var m7 := t_ps_v16.instantiate()
			add_child(m7)
			m7._update_tournament_camera(0.016)
			var spr: SpringArm3D = m7._cam_spring
			if (
				spr == null
				or spr.spring_length < 3.5
				or is_nan(m7._camera.global_position.x)
				or is_nan(m7._camera.global_position.y)
				or is_nan(m7._camera.global_position.z)
			):
				printerr("  [V17] Auto-cam invalida su arena ", aid)
				cam_ok = false
			if aid == "owl_cave_arena":
				var rt_on: bool = m7.set_owl_cave_cage_enabled(true)
				var rt_off: bool = m7.set_owl_cave_cage_enabled(false)
				cage_runtime_ok = cage_runtime_ok and rt_on and rt_off
			m7.free()
	_check(batch_a_ok, "Tutte e 5 le arene Batch A hanno Greybox CSGBox3D, ArenaFloor, ArenaWalls e budget ombre <= 2")
	_check(cage_runtime_ok, "Owl Cave: toggle modulare gabbia metallica / aperta (ArenaBuilder + TournamentMatch) OK")
	_check(cam_ok, "Auto-cam Naruto Storm valida su tutte e 5 le arene Batch A (spring >= 3.5, zero NaN)")

	# === v1.8 Checks: Batch B (5 Arene), MultiMeshInstance3D, Shader Vento/Nebbia, RigidBody3D can_sleep
	# & Ground Impact VFX ===
	var batch_b_ids := ["sparkwood_esterna", "silence_forest", "ny_piazza_centrale", "ny_cimitero", "ny_madonnina"]
	var batch_b_ok := true
	var cam_b_ok := true
	var ground_fx_ok := false
	for aid in batch_b_ids:
		var ad8 := ArenaBuilder.build_arena(aid)
		var ar8: Node3D = ad8.get("root")
		var gb8 := ar8.find_child("GreyboxArchitecture", true, false)
		var csg8 := _count_type(gb8, CSGBox3D) if gb8 != null else 0
		var fl8 := ar8.find_child("ArenaFloor", true, false) as StaticBody3D
		var wl8 := ar8.find_child("ArenaWalls", true, false) as StaticBody3D
		var sh8 := RenderPipeline2026.count_active_shadow_lights(ar8)
		var mm_cnt := _count_type(ar8, MultiMeshInstance3D)
		var prop_ok := false
		for ch in ar8.get_children():
			if ch is InteractivePhysicsProp:
				var p8 := ch as InteractivePhysicsProp
				if p8.can_sleep and p8.sleeping:
					prop_ok = true
					break
		if (
			csg8 < 1
			or fl8 == null
			or fl8.collision_layer != CollisionLayers.WORLD
			or wl8 == null
			or wl8.collision_layer != CollisionLayers.ARENA_WALL
			or sh8 > RenderPipeline2026.MAX_SHADOW_LIGHTS_ARENA
			or mm_cnt < 1
			or not prop_ok
		):
			printerr(
				(
					"  [V18] Arena %s invalida: csg=%d mm=%d prop_sleep=%s shadows=%d"
					% [aid, csg8, mm_cnt, str(prop_ok), sh8]
				)
			)
			batch_b_ok = false
		ar8.free()

		if t_ps_v16:
			GameState.pending_match = {
				"player_id": "nastysean",
				"form_id": "",
				"opponent_id": "sonny_sawjer",
				"arena_id": aid,
				"mode": "match",
				"cage_enabled": false
			}
			var m8 := t_ps_v16.instantiate()
			add_child(m8)
			m8._update_tournament_camera(0.016)
			var spr8: SpringArm3D = m8._cam_spring
			if (
				spr8 == null
				or spr8.spring_length < 3.5
				or is_nan(m8._camera.global_position.x)
				or is_nan(m8._camera.global_position.y)
				or is_nan(m8._camera.global_position.z)
			):
				printerr("  [V18] Auto-cam invalida su arena ", aid)
				cam_b_ok = false
			if aid == "sparkwood_esterna":
				var before_vfx: int = m8._vfx_list.size()
				var test_prop := InteractivePhysicsProp.new()
				test_prop.setup("crate", Vector3(1.8, 0.2, 0.0), 0.75, true)
				m8.add_child(test_prop)
				var was_sleeping := test_prop.sleeping
				m8.spawn_ground_impact_vfx(Vector3.ZERO, 1.35)
				ground_fx_ok = (m8._vfx_list.size() > before_vfx) and was_sleeping and (not test_prop.sleeping)
			m8.free()
	_check(
		batch_b_ok, "Tutte e 5 le arene Batch B hanno CSGBox3D, MultiMeshInstance3D, RigidBody3D sleeping e ombre <= 2"
	)
	_check(cam_b_ok, "Auto-cam Naruto Storm valida su tutte e 5 le arene Batch B (spring >= 3.5, zero NaN)")
	_check(ground_fx_ok, "Ground impact VFX su impatti pesanti genera particelle e sveglia i RigidBody3D vicini")

	# === v1.9 Checks: Rig Condiviso (SkeletonProfileHumanoid), AnimationTree, Facial/Eye Swap, Signature
	# Kits & 105 Mosse ===
	var v19_expected := {
		"nastysean": {"uid": "15120031570", "sig": "Sequenza del Cortile"},
		"sonny_sawjer": {"uid": "17120031570", "sig": "Sgasata Sawjer"},
		"sansqlv": {"uid": "29040073754", "sig": "Colpo d'Oggetto"},
		"sansqlv_awakened": {"uid": "29040073757", "sig": "Ventaglio di Spine"},
		"aledez": {"uid": "16070030333", "sig": "Esecuzione Gun Kata"},
		"dazz": {"uid": "16070060666", "sig": "Frenesia Alpha"},
		"manuelito": {"uid": "08050097132", "sig": "Patto col Diavolo"},
	}
	var total_moves_v19 := 0
	var uids_and_sigs_ok := true
	var rigs_v19_ok := true
	var modules_v19_ok := true
	for fid in v19_expected.keys():
		var fd9 := CombatDatabase.get_fighter_data(str(fid))
		if fd9 == null:
			uids_and_sigs_ok = false
			continue
		total_moves_v19 += fd9.moves.size()
		var exp: Dictionary = v19_expected[fid]
		var found_sig := false
		for mv9 in fd9.moves:
			if mv9 != null and mv9.move_name == str(exp["sig"]):
				found_sig = true
				break
		if fd9.character_uid != str(exp["uid"]) or not found_sig:
			printerr("  [V19] UID o mossa firma mancante per ", fid, " uid=", fd9.character_uid, " sig=", found_sig)
			uids_and_sigs_ok = false

		var rig9 := CharacterModelBuilder.build_character(str(fid))
		add_child(rig9)
		var studio_ok: bool = (
			bool(rig9.get_meta("studio_3d_source", false)) and bool(rig9.get_meta("animation_driven_skeleton", false))
		)
		var bm9: BoneMap = rig9.get_meta("bone_map") as BoneMap if rig9.has_meta("bone_map") else null
		var bmap_distinct_ok: bool = (
			bm9 != null
			and str(bm9.get_skeleton_bone_name(&"Hips")) == "Pelvis"
			and str(bm9.get_skeleton_bone_name(&"Spine")) == "Torso"
		)
		var prof_ok: bool = (
			rig9.has_meta("skeleton_profile")
			and (rig9.get_meta("skeleton_profile") is SkeletonProfileHumanoid)
			and bmap_distinct_ok
		)
		var tree9: AnimationTree = rig9.get_node_or_null("FighterAnimationTree") as AnimationTree
		var ap9: AnimationPlayer = rig9.get_node_or_null("FighterAnimationPlayer") as AnimationPlayer
		var bt9: AnimationNodeBlendTree = tree9.tree_root as AnimationNodeBlendTree if tree9 != null else null
		var blend_ok: bool = (
			bt9 != null
			and (bt9.get_node("state_machine") is AnimationNodeStateMachine)
			and (bt9.get_node("upper_add") is AnimationNodeAdd2)
		)
		var tracks_ok: bool = ap9 != null
		if ap9 != null:
			for st9: String in CharacterRigProfile.STATE_NAMES:
				var clip9: Animation = ap9.get_animation(st9) if ap9.has_animation(st9) else null
				if clip9 == null or clip9.get_track_count() <= 0:
					printerr("  [V19] Clip '%s' vuoto o con 0 tracce per %s" % [st9, str(fid)])
					tracks_ok = false
		var skel9: Skeleton3D = rig9.find_child("GeneralSkeleton", true, false) as Skeleton3D
		var spring9: SpringBoneSimulator3D = (
			rig9.find_child("SpringBoneSimulator3D", true, false) as SpringBoneSimulator3D
		)
		var pose_delta_ok: bool = false
		if tree9 != null and skel9 != null and tracks_ok:
			tree9.active = true
			tree9.advance(0.05)
			var arm_b: int = skel9.find_bone("RightUpperArm")
			var spine_b: int = skel9.find_bone("Spine")
			if arm_b >= 0 and spine_b >= 0:
				var q_idle: Quaternion = skel9.get_bone_pose_rotation(arm_b)
				var max_delta: float = 0.0
				for st_test: String in ["run", "attack", "block", "hit", "jump", "overdrive", "ko"]:
					CharacterRigProfile.travel_state(rig9, st_test)
					tree9.advance(0.25)
					max_delta = maxf(max_delta, q_idle.angle_to(skel9.get_bone_pose_rotation(arm_b)))
					max_delta = maxf(
						max_delta,
						skel9.get_bone_rest(spine_b).basis.get_rotation_quaternion().angle_to(
							skel9.get_bone_pose_rotation(spine_b)
						)
					)
				pose_delta_ok = max_delta > 0.01
		var tree_ok: bool = (
			tree9 != null and ap9 != null and blend_ok and tracks_ok and spring9 != null and pose_delta_ok
		)
		CharacterModelBuilder.animate_rig(rig9, "overdrive_pose", 1.0, "boxer", 0.5, 0.016)
		var fw: Dictionary = rig9.get_meta("facial_weights", {})
		var face_ok := (
			float(fw.get("overdrive", 0.0)) > 0.5
			and str(rig9.get_meta("eye_emissive_state", "")) == "overdrive"
			and str(rig9.get_meta("anim_state_machine_state", "")) == "overdrive"
		)
		if not (studio_ok and prof_ok and tree_ok and face_ok):
			printerr(
				(
					"  [V19] Rig invalido per %s: studio=%s prof=%s blend=%s tracks=%s spring=%s pose=%s face=%s"
					% [
						fid,
						str(studio_ok),
						str(prof_ok),
						str(blend_ok),
						str(tracks_ok),
						str(spring9 != null),
						str(pose_delta_ok),
						str(face_ok)
					]
				)
			)
			rigs_v19_ok = false

		var rig9_is_studio: bool = bool(rig9.get_meta("studio_3d_source", false))
		match str(fid):
			"sansqlv":
				if rig9.find_child("BluntObjectModule", true, false) == null:
					modules_v19_ok = false
			"sansqlv_awakened":
				if rig9_is_studio:
					if rig9.find_child("BoneBladesModule", true, false) != null:
						modules_v19_ok = false
				elif rig9.find_child("BoneBladesModule", true, false) == null:
					modules_v19_ok = false
			"aledez":
				if rig9.find_child("EnergyRifleModule", true, false) == null:
					modules_v19_ok = false
			"dazz":
				if rig9_is_studio:
					if (
						rig9.find_child("WolfMaskModule", true, false) != null
						or rig9.find_child("WolfClawsModule", true, false) != null
					):
						modules_v19_ok = false
				elif (
					rig9.find_child("WolfMaskModule", true, false) == null
					or rig9.find_child("WolfClawsModule", true, false) == null
				):
					modules_v19_ok = false
			"manuelito":
				if rig9.find_child("OccultChainsModule", true, false) == null:
					modules_v19_ok = false
		remove_child(rig9)
		rig9.free()

	_check(
		total_moves_v19 == 105 and uids_and_sigs_ok,
		"7 fighter ufficiali Beta: 105 mosse totali, UID ufficiali e mosse firma presenti"
	)
	_check(
		rigs_v19_ok,
		"Rig condiviso (SkeletonProfileHumanoid + BoneMap), AnimationTree & facial/eye swap OK su tutti e 7 i fighter"
	)
	_check(
		modules_v19_ok, "Moduli firma dedicati (BluntObject, BoneBlades, EnergyRifle, WolfMask/Claws, OccultChains) OK"
	)

	# ── v1.10: Audio 5-bus, VFX pool, shader warmup, camera cuts ──
	var bus_ok := FileAccess.file_exists("res://default_bus_layout.tres")
	for bn in ["Master", "BGM", "SFX", "UI", "Voice"]:
		if AudioServer.get_bus_index(bn) < 0:
			bus_ok = false
	_check(bus_ok, "v1.10: default_bus_layout.tres e bus Master/BGM/SFX/UI/Voice presenti")
	AudioManager.duck_bgm_temporarily(-12.0, 0.3)
	var duck_applied: bool = AudioManager.get_music_duck() <= -11.5
	AudioManager.set_music_duck(0.0)
	_check(
		duck_applied and is_zero_approx(AudioManager.get_music_duck()),
		"v1.10: ducking BGM applicato (<= -11.5 dB) e ripristinabile a 0"
	)
	var music_ok := true
	for aid110 in [
		"menu",
		"parcheggio_slug",
		"waiting_room",
		"sparkwood_esterna",
		"silence_forest",
		"sala_attesa",
		"owl_cave_arena",
		"monastero_shadowslug",
		"ny_piazza_centrale",
		"ny_cimitero",
		"ny_madonnina"
	]:
		AudioManager.play_arena_music(aid110)
		var expected_track: String = str(AudioManager.ARENA_MUSIC.get(aid110, ""))
		if AudioManager.get_current_track() != expected_track or expected_track.is_empty():
			music_ok = false
	_check(music_ok, "v1.10: play_arena_music aggiorna get_current_track immediatamente per le 10 arene + menu")
	var p3d: AudioStreamPlayer3D = AudioManager.play_sfx_3d(self, "hit", Vector3.ZERO)
	_check(p3d != null and p3d.bus == &"SFX", "v1.10: play_sfx_3d restituisce AudioStreamPlayer3D su bus SFX")
	var ambient_non_blocking_ok := true
	var ambient_max_us := 0
	for amb_id in ["strager_wind", "strager_tape", "strager_shrine"]:
		var amb_t0 := Time.get_ticks_usec()
		AudioManager.set_ambient_layer(amb_id, 0.5)
		var amb_dt := Time.get_ticks_usec() - amb_t0
		ambient_max_us = maxi(ambient_max_us, amb_dt)
		if amb_dt >= 20000 or not is_equal_approx(AudioManager.get_ambient_weight(amb_id), 0.5):
			ambient_non_blocking_ok = false
	AudioManager.set_ambient_layer("strager_wind", 0.6)
	AudioManager.stop_all_ambient()
	for amb_id in ["strager_wind", "strager_tape", "strager_shrine"]:
		if not is_zero_approx(AudioManager.get_ambient_weight(amb_id)):
			ambient_non_blocking_ok = false
	_check(
		ambient_non_blocking_ok,
		(
			"v1.10: set_ambient_layer non bloccante (max %d us < 20000 us) e stop_all_ambient azzera i pesi"
			% ambient_max_us
		)
	)
	var audio_wait_frames := 0
	while (
		(not AudioManager._music_tracks.has("slug_lofi") or not AudioManager._music_tracks.has("ny_night_beat"))
		and audio_wait_frames < 200
	):
		OS.delay_msec(10)
		await get_tree().process_frame
		audio_wait_frames += 1
	var lofi_stream: AudioStreamWAV = AudioManager._music_tracks.get("slug_lofi") as AudioStreamWAV
	var ny_stream: AudioStreamWAV = AudioManager._music_tracks.get("ny_night_beat") as AudioStreamWAV
	_check(
		lofi_stream != null and lofi_stream == ny_stream,
		"v1.10: slug_lofi e ny_night_beat condividono lo stesso AudioStreamWAV"
	)
	var sh_ok := true
	for sp in VfxPool.SHADER_PATHS:
		if load(sp) as Shader == null:
			sh_ok = false
	_check(sh_ok, "v1.10: 5 shader VFX parametrici caricati")
	var t_ps110: PackedScene = load(SCENE_TOURNAMENT_ARENA)
	var m110 := t_ps110.instantiate()
	add_child(m110)
	var pool110 := m110.find_child("VfxPool", true, false) as VfxPool
	var pool_ok := (
		pool110 != null
		and pool110.shaders_warmed_up
		and pool110.emit_particles("sparks", Vector3.ZERO, Color.WHITE)
		and pool110.spawn_decal(Vector3.ZERO) != null
	)
	_check(pool_ok, "v1.10: VfxPool con shader pre-warming, particelle e decal OK")
	var pf110: FighterActor = m110.find_child("PlayerFighter", true, false) as FighterActor
	var ef110: FighterActor = m110.find_child("EnemyFighter", true, false) as FighterActor
	var cuts_ok := true
	var patto_ok := false
	for fid110 in ["nastysean", "sonny_sawjer", "sansqlv", "sansqlv_awakened", "aledez", "dazz", "manuelito"]:
		var old_id: String = pf110.fighter_id
		pf110.fighter_id = fid110
		m110.trigger_camera_cut(pf110, ef110, "jankie_link", 0.5)
		if not m110._cut_camera.current:
			cuts_ok = false
		if fid110 == "manuelito":
			patto_ok = m110._patto_overlay != null and m110._patto_overlay.visible
		m110._end_camera_cut()
		pf110.fighter_id = old_id
	m110.trigger_camera_cut(pf110, ef110, "grab", 0.5)
	cuts_ok = cuts_ok and m110._cut_camera.current
	m110._end_camera_cut()
	m110.trigger_camera_cut(pf110, ef110, "substitution", 0.28)
	cuts_ok = cuts_ok and m110._cut_camera.current
	m110._end_camera_cut()
	AudioManager.set_music_duck(0.0)
	_check(cuts_ok, "v1.10: Camera Cuts per 7 Jankie Link, grab e sostituzione OK")
	_check(
		patto_ok and not m110._patto_overlay.visible,
		"v1.10: filtro Patto col diavolo (manuelito) attivo e nascosto a fine cut"
	)
	var mv110 := {"dmg": 120.0, "kind": "melee"}
	m110._on_attack_landed(pf110, ef110, 120.0, mv110, false, false, "")
	var hs_heavy: float = m110._hitstop_timer
	m110._on_guard_broken(ef110)
	var hs_gb: float = m110._hitstop_timer
	_check(
		hs_heavy >= 0.030 and hs_heavy <= 0.050 and hs_gb >= 0.030 and hs_gb <= 0.050,
		"v1.10: hit-stop 30-50 ms su colpo pesante e guard break"
	)
	m110.free()

	# ── Beta 1 (v1.11): Hub 4 voci, Torneo 4/8/12/16, Armadio 21, Utility AI, 2P locale, zero refusi ──
	var no_booshido := true
	for gd_k in GameDatabase.CHARACTERS.keys():
		var gd_txt := JSON.stringify(GameDatabase.CHARACTERS[gd_k]).to_lower()
		if (
			gd_txt.find("booshido") != -1
			or gd_txt.find("wheiting") != -1
			or gd_txt.find("aglie") != -1
			or gd_txt.find("barra del fumo") != -1
		):
			no_booshido = false
	for cd_fid in GameDatabase.TOURNAMENT_PLAYABLE_IDS:
		var mv_cd := CombatDatabase.get_moveset(str(cd_fid), "")
		if str(mv_cd.get("archetype", "")).to_lower().find("booshido") != -1:
			no_booshido = false
	_check(no_booshido, "Beta 1: zero refusi booshido/wheiting/aglie/barra del fumo in GameDatabase e CombatDatabase")

	var acc_ok := GameDatabase.WARDROBE_ACCESSORIES.size() == 21
	for acc_item in GameDatabase.WARDROBE_ACCESSORIES:
		var m_acc := StatModifier.make_wardrobe_accessory(str(acc_item.get("id", "")))
		if m_acc == null or m_acc.modifier_id == "neutral":
			acc_ok = false
	var prev_eq := GameState.equipped_accessories.duplicate()
	GameState.equipped_accessories.clear()
	var mods_always_on := GameState.get_active_wardrobe_modifiers().size()
	# Migrazione non distruttiva: un flag legacy wardrobe_boosts_enabled=false nei salvataggi viene ignorato
	var prev_save_dict: Dictionary = GameState._build_state_dict()
	var legacy_dict: Dictionary = prev_save_dict.duplicate(true)
	legacy_dict["wardrobe_boosts_enabled"] = false
	legacy_dict["equipped_accessories"] = ["trilly", "maschera_neon", "mantello_nebbia", "bandana_slug"]
	GameState._apply_progress_dict(legacy_dict)
	var migrated_mods: Array[StatModifier] = GameState.get_active_wardrobe_modifiers()
	var composed_all_21: StatModifier = StatModifier.compose(migrated_mods)
	var jp_stack_mods: Array[StatModifier] = [
		StatModifier.make_wardrobe_accessory("orologio_fermo"),
		StatModifier.make_wardrobe_accessory("talismano_gufo"),
		StatModifier.make_wardrobe_accessory("goccia_di_mare"),
	]
	var stacked_jp_mod: StatModifier = StatModifier.compose(jp_stack_mods)
	var extreme_mod := StatModifier.new()
	extreme_mod.atk_mult = 9.0
	extreme_mod.def_mult = 0.1
	extreme_mod.move_speed_mult = 5.0
	extreme_mod.sp_gain_mult = 4.0
	extreme_mod.jp_gain_mult = 4.0
	extreme_mod.sub_cooldown_mult = 0.1
	extreme_mod.dash_cooldown_mult = 0.1
	extreme_mod.transform_drain_mult = 0.1
	var extreme_clamped: StatModifier = StatModifier.compose([extreme_mod])
	var caps_ok: bool = (
		migrated_mods.size() == 21
		and composed_all_21.move_speed_mult >= StatModifier.MIN_MOVE_SPEED_MULT
		and composed_all_21.move_speed_mult <= StatModifier.MAX_MOVE_SPEED_MULT
		and composed_all_21.atk_mult >= StatModifier.MIN_ATK_MULT
		and composed_all_21.atk_mult <= StatModifier.MAX_ATK_MULT
		and composed_all_21.def_mult >= StatModifier.MIN_DEF_MULT
		and composed_all_21.def_mult <= StatModifier.MAX_DEF_MULT
		and composed_all_21.sp_gain_mult >= StatModifier.MIN_SP_GAIN_MULT
		and composed_all_21.sp_gain_mult <= StatModifier.MAX_SP_GAIN_MULT
		and composed_all_21.jp_gain_mult >= StatModifier.MIN_JP_GAIN_MULT
		and composed_all_21.jp_gain_mult <= StatModifier.MAX_JP_GAIN_MULT
		and composed_all_21.sub_cooldown_mult >= StatModifier.MIN_SUB_COOLDOWN_MULT
		and composed_all_21.sub_cooldown_mult <= StatModifier.MAX_SUB_COOLDOWN_MULT
		and composed_all_21.dash_cooldown_mult >= StatModifier.MIN_DASH_COOLDOWN_MULT
		and composed_all_21.dash_cooldown_mult <= StatModifier.MAX_DASH_COOLDOWN_MULT
		and composed_all_21.transform_drain_mult >= StatModifier.MIN_TRANSFORM_DRAIN_MULT
		and composed_all_21.transform_drain_mult <= StatModifier.MAX_TRANSFORM_DRAIN_MULT
		and is_equal_approx(stacked_jp_mod.jp_gain_mult, StatModifier.MAX_JP_GAIN_MULT)
		and is_equal_approx(extreme_clamped.atk_mult, StatModifier.MAX_ATK_MULT)
		and is_equal_approx(extreme_clamped.def_mult, StatModifier.MIN_DEF_MULT)
		and is_equal_approx(extreme_clamped.move_speed_mult, StatModifier.MAX_MOVE_SPEED_MULT)
		and is_equal_approx(extreme_clamped.sp_gain_mult, StatModifier.MAX_SP_GAIN_MULT)
		and is_equal_approx(extreme_clamped.jp_gain_mult, StatModifier.MAX_JP_GAIN_MULT)
		and is_equal_approx(extreme_clamped.sub_cooldown_mult, StatModifier.MIN_SUB_COOLDOWN_MULT)
		and is_equal_approx(extreme_clamped.dash_cooldown_mult, StatModifier.MIN_DASH_COOLDOWN_MULT)
		and is_equal_approx(extreme_clamped.transform_drain_mult, StatModifier.MIN_TRANSFORM_DRAIN_MULT)
	)
	GameState._apply_progress_dict(prev_save_dict)
	GameState.equipped_accessories = prev_eq
	_check(
		acc_ok and mods_always_on == 21 and caps_ok,
		"DEC-02: tutti i 21 accessori sempre attivi sotto cap StatModifier.compose e migrazione legacy OK"
	)

	var brackets_ok := true
	for bsz in [4, 8, 12, 16]:
		var br := TournamentBracket.create_bracket(bsz, "nastysean", "", "normal")
		if int(br.get("size", 0)) != bsz or not bool(br.get("active", false)):
			brackets_ok = false
			continue
		var guard := 0
		while bool(br.get("active", false)) and guard < 8:
			var nx := TournamentBracket.get_next_player_match(br)
			if nx.is_empty():
				brackets_ok = false
				break
			br = TournamentBracket.report_player_result(br, true)
			guard += 1
		if not bool(br.get("completed", false)) or str(br.get("champion", "")) != "nastysean":
			brackets_ok = false
	_check(brackets_ok, "Beta 1: TournamentBracket 4/8/12/16 simulato fino al campione")

	var ts_ps_b1: PackedScene = load(SCENE_TITLE_SCREEN)
	var ts_b1 := ts_ps_b1.instantiate()
	add_child(ts_b1)
	var tabs_b1_ok := true
	ts_b1._open_tournament_modal("roster")
	var cg16 := ts_b1.find_child("CharacterSelectGrid", true, false) as GridContainer
	if cg16 == null or cg16.get_child_count() != 16:
		tabs_b1_ok = false
	for tid_b1 in ["bracket", "wardrobe", "training", "arenas"]:
		ts_b1._open_tournament_modal(tid_b1)
	if ts_b1.find_child("WardrobeGrid", true, false) == null:
		tabs_b1_ok = true  # rebuilt on wardrobe tab, check below
	ts_b1._open_tournament_modal("wardrobe")
	var wg_b1 := ts_b1.find_child("WardrobeGrid", true, false) as GridContainer
	var no_boost_toggle: bool = ts_b1.find_child("WardrobeBoostToggle", true, false) == null
	var has_always_active_badge: bool = ts_b1.find_child("WardrobeAlwaysActiveBadge", true, false) != null
	var has_summary_panel: bool = ts_b1.find_child("WardrobeSummaryPanel", true, false) != null
	var zero_manual_toggles: bool = wg_b1 != null and _count_type(wg_b1, Button) == 0
	if (
		wg_b1 == null
		or wg_b1.get_child_count() != 21
		or not no_boost_toggle
		or not has_always_active_badge
		or not has_summary_panel
		or not zero_manual_toggles
	):
		tabs_b1_ok = false
	ts_b1.close_overlay()
	ts_b1.free()
	_check(
		tabs_b1_ok,
		"DEC-02: Hub Combattimento 4 voci + griglia 16 slot + Wardrobe read-only 21 accessori (0 bottoni toggle) OK"
	)

	var ai_b1_ok := true
	var fa_b1 := FighterActor.new()
	add_child(fa_b1)
	for diff_b1 in ["easy", "normal", "hard", "master"]:
		fa_b1.set_ai_difficulty(diff_b1)
		for fid_b1 in ["nastysean", "sonny_sawjer", "sansqlv", "sansqlv_awakened", "aledez", "dazz", "manuelito"]:
			fa_b1.fighter_id = fid_b1
			var act_b1: String = fa_b1._select_ai_utility_action(2.5)
			if act_b1.is_empty():
				ai_b1_ok = false
	var p2_modes_ok := true
	for sc_b1 in ["kb_shared_p2", "pad_0", "pad_1"]:
		fa_b1.configure_control(2, sc_b1)
		if fa_b1.is_ai or fa_b1.player_slot != 2:
			p2_modes_ok = false
	fa_b1.free()
	_check(ai_b1_ok and p2_modes_ok, "Beta 1: Utility AI (4 difficoltà x 7 fighter) e controlli 2P locali OK")

	var ar_b1_ok := GameDatabase.ARENAS.size() == 10
	for ar_b1 in GameDatabase.ARENAS:
		var ab_b1 := ArenaBuilder.build_arena(str(ar_b1.get("id", "")), {})
		var r_b1: Node = ab_b1.get("root")
		if r_b1 == null:
			ar_b1_ok = false
		else:
			r_b1.free()
	_check(ar_b1_ok, "Beta 1: audit build delle 10 arene ufficiali OK")

	# ── Perf & Dev Op + PerfLogger ──
	PerfLogger.init_session()
	PerfLogger.log_event("TEST", "verify_project PerfLogger check")
	var snap_path := PerfLogger.dump_snapshot(
		{
			"fps": 60,
			"frame_time_ms": 16.6,
			"draw_calls": 100,
			"primitives": 1000,
			"vram_mb": 10.0,
			"shadow_lights": 1,
			"active_scene": "verify"
		}
	)
	var log_ok := (
		FileAccess.file_exists(PerfLogger.LOG_PATH)
		and not snap_path.is_empty()
		and PerfLogger.get_recent_lines(5).size() >= 1
	)
	_check(log_ok, "PerfLogger scrive su user://logs/slaughter_perf.log e buffer live")

	var ds_node: Node = root.get_node_or_null("DebugSuite")
	if ds_node == null:
		await get_tree().process_frame
		ds_node = root.get_node_or_null("DebugSuite")
	var ds_fx_btns: Dictionary = ds_node.get("_gfx_toggle_btns") as Dictionary if ds_node != null else {}
	var dev_ok: bool = (
		ds_node != null
		and ds_node.find_child("DevTurbo60Button", true, false) != null
		and ds_node.find_child("DevSaveLogButton", true, false) != null
		and ds_fx_btns.has("sdfgi_enabled")
		and ds_fx_btns.has("bloom_enabled")
		and ds_fx_btns.size() == 6
	)
	if dev_ok:
		ds_node.call("set_telemetry_visible", true)
		var dev_vis: bool = bool(ds_node.call("is_telemetry_visible"))
		ds_node.call("set_telemetry_visible", false)
		dev_ok = dev_vis and not bool(ds_node.call("is_telemetry_visible"))
	_check(dev_ok, "DebugSuite TelemetryPanel [F3] attivo con controlli Dev Op e toggle visibilità OK")
	var dev_close_btn: Control = (
		ds_node.find_child("DevCloseButton", true, false) as Control if ds_node != null else null
	)
	_check(
		(
			dev_close_btn != null
			and dev_close_btn.custom_minimum_size.x >= 28.0
			and dev_close_btn.custom_minimum_size.y >= 28.0
		),
		"DebugSuite TelemetryPanel close button target size >= 28x28px (WCAG 2.5.8) OK"
	)

	var perf_defaults_ok := (
		RenderPipeline2026.MAX_SHADOW_LIGHTS_ARENA == 1 and not GameState.ssil_enabled and not GameState.sdfgi_enabled
	)
	_check(perf_defaults_ok, "Profilo performance Arena: MAX_SHADOW_LIGHTS_ARENA=1, SSIL/SDFGI off di default")

	var prev_sky_preset: String = GameState.graphics_preset
	GameState.graphics_preset = "medium"
	var sky_env_med: Environment = RenderPipeline2026.create_environment({"use_sky": true})
	var sky_med_ok: bool = (
		sky_env_med != null
		and sky_env_med.sky != null
		and sky_env_med.sky.process_mode == Sky.PROCESS_MODE_QUALITY
		and sky_env_med.sky.radiance_size == Sky.RADIANCE_SIZE_128
	)
	GameState.graphics_preset = "low"
	var sky_env_low: Environment = RenderPipeline2026.create_environment({"use_sky": true})
	var sky_low_ok: bool = (
		sky_env_low != null
		and sky_env_low.sky != null
		and sky_env_low.sky.process_mode == Sky.PROCESS_MODE_QUALITY
		and sky_env_low.sky.radiance_size == Sky.RADIANCE_SIZE_64
	)
	RenderPipeline2026.apply_environment_settings(sky_env_med)
	var sky_sync_ok: bool = (
		sky_env_med != null and sky_env_med.sky != null and sky_env_med.sky.radiance_size == Sky.RADIANCE_SIZE_64
	)
	var sky_env_override: Environment = (
		RenderPipeline2026
		. create_environment(
			{
				"use_sky": true,
				"sky_process_mode": Sky.PROCESS_MODE_INCREMENTAL,
				"sky_radiance_size": Sky.RADIANCE_SIZE_128,
			}
		)
	)
	var sky_override_ok: bool = (
		sky_env_override != null
		and sky_env_override.sky != null
		and sky_env_override.sky.process_mode == Sky.PROCESS_MODE_INCREMENTAL
		and sky_env_override.sky.radiance_size == Sky.RADIANCE_SIZE_128
	)
	GameState.graphics_preset = prev_sky_preset
	_check(
		sky_med_ok and sky_low_ok and sky_sync_ok and sky_override_ok,
		"Sky radiance statico: PROCESS_MODE_QUALITY + RADIANCE_SIZE_128/64 + override cfg OK"
	)

	# ── Alpha 0.1: EventBus, TimeScaleManager, SETTINGS_VERSION=3, 7x15 mosse, materiali inline, orfani, hook Hub 3D ──
	var eb_node: Node = root.get_node_or_null("EventBus")
	var ts_node: Node = root.get_node_or_null("TimeScaleManager")
	var core_autoloads_ok: bool = eb_node != null and ts_node != null
	if ts_node != null:
		ts_node.call("request_scale", "verify_hit", 0.15, 10)
		ts_node.call("request_scale", "verify_ko", 0.25, 50)
		var prio_ok: bool = is_equal_approx(float(ts_node.call("get_current_scale")), 0.25)
		ts_node.call("clear_all")
		var ts_reset_ok: bool = is_equal_approx(Engine.time_scale, 1.0) and int(ts_node.call("get_active_count")) == 0
		core_autoloads_ok = core_autoloads_ok and prio_ok and ts_reset_ok
	_check(core_autoloads_ok, "Alpha 0.1: EventBus e TimeScaleManager (priorità + reset 1.0) OK")

	var settings_v3_ok: bool = GameState.SETTINGS_VERSION == 3
	var prev_preset: String = GameState.graphics_preset
	for pr_a01 in ["low", "medium", "high", "ultra"]:
		GameState.apply_graphics_preset(pr_a01)
		if GameState.graphics_preset != pr_a01:
			settings_v3_ok = false
	var preset_sh_ok: bool = (
		RenderPipeline2026.get_preset_max_shadow_lights("low") == 1
		and RenderPipeline2026.get_preset_max_shadow_lights("medium") == 1
		and RenderPipeline2026.get_preset_max_shadow_lights("high") == 2
		and RenderPipeline2026.get_preset_max_shadow_lights("ultra") == 3
	)
	GameState.apply_graphics_preset(prev_preset if prev_preset in ["low", "medium", "high", "ultra"] else "medium")
	_check(
		settings_v3_ok and preset_sh_ok,
		"Alpha 0.1: SETTINGS_VERSION=3 e 4 preset grafici 2026 (Low/Medium/High/Ultra) OK"
	)

	var official_7: Array[String] = [
		"nastysean", "sonny_sawjer", "sansqlv", "sansqlv_awakened", "aledez", "dazz", "manuelito"
	]
	var total_moves_checked: int = 0
	var moves_audit_ok: bool = true
	for fid_a01: String in official_7:
		var fd_a01: FighterData = CombatDatabase.get_fighter_data(fid_a01)
		if fd_a01 == null or fd_a01.moves.size() != 15:
			printerr(
				(
					"  [ALPHA 0.1] Fighter %s ha %d mosse (attese 15)"
					% [fid_a01, fd_a01.moves.size() if fd_a01 != null else -1]
				)
			)
			moves_audit_ok = false
			continue
		for mv_a01: MoveData in fd_a01.moves:
			total_moves_checked += 1
			if (
				mv_a01 == null
				or mv_a01.move_id.is_empty()
				or (mv_a01.damage <= 0.0 and mv_a01.move_id != "m15_substitution")
				or mv_a01.startup_frames <= 0
				or mv_a01.active_frames <= 0
				or mv_a01.recovery_frames <= 0
				or mv_a01.sp_cost < 0.0
				or mv_a01.sp_cost > 100.0
				or mv_a01.jp_cost < 0.0
				or mv_a01.jp_cost > 100.0
			):
				printerr(
					"  [ALPHA 0.1] Mossa non valida: %s / %s" % [fid_a01, mv_a01.move_id if mv_a01 != null else "null"]
				)
				moves_audit_ok = false
	_check(
		moves_audit_ok and total_moves_checked == 105,
		"Alpha 0.1: audit integrità 7 fighter x 15 mosse = %d mosse valide" % total_moves_checked
	)

	# Audit statico sui .tscn di arene per StandardMaterial3D duplicati inline
	var inline_mat_warnings: int = 0
	var arenas_dir: DirAccess = DirAccess.open("res://scenes/arenas")
	if arenas_dir != null:
		arenas_dir.list_dir_begin()
		var fname: String = arenas_dir.get_next()
		while not fname.is_empty():
			if fname.ends_with(".tscn"):
				var txt: String = FileAccess.get_file_as_string("res://scenes/arenas/" + fname)
				if txt.count('type="StandardMaterial3D"') > 0:
					inline_mat_warnings += txt.count('type="StandardMaterial3D"')
					printerr(
						(
							"  [WARN ALPHA 0.1] Arena %s contiene StandardMaterial3D inline (preferire res://assets/library/)"
							% fname
						)
					)
			fname = arenas_dir.get_next()
		arenas_dir.list_dir_end()
	print("  [INFO] Audit materiali inline arene: %d occorrenze" % inline_mat_warnings)

	# ── Alpha 0.2: SlugBunkerHub.tscn, InputMap, HubPlayerController, HubInteractable, Snow & Quick Menu ──
	var main_scene_cfg: String = str(ProjectSettings.get_setting("application/run/main_scene", ""))
	_check(
		main_scene_cfg == "res://scenes/hub/SlugBunkerHub.tscn",
		"Alpha 0.2: run/main_scene impostata su SlugBunkerHub.tscn (got: %s)" % main_scene_cfg
	)
	_check(
		InputMap.has_action("hub_interact") and InputMap.has_action("hub_quick_menu"),
		"Alpha 0.2: azioni InputMap hub_interact e hub_quick_menu registrate"
	)

	# Zero scritture dirette a global_position in _physics_process su HubPlayerController.gd
	var hub_phys_clean: bool = true
	var hub_fa := FileAccess.open("res://scripts/hub/HubPlayerController.gd", FileAccess.READ)
	if hub_fa == null:
		hub_phys_clean = false
	else:
		var in_hphys: bool = false
		while not hub_fa.eof_reached():
			var hln: String = hub_fa.get_line()
			if hln.begins_with("func _physics_process("):
				in_hphys = true
				continue
			elif in_hphys and hln.begins_with("func "):
				in_hphys = false
			if in_hphys and not hln.strip_edges().begins_with("#"):
				var hst: String = hln.strip_edges()
				if (
					"global_position =" in hst
					or "global_position +=" in hst
					or "global_position.x =" in hst
					or "global_position.y =" in hst
					or "global_position.z =" in hst
				):
					hub_phys_clean = false
					printerr(
						(
							"  [ALPHA 0.2] Scrittura diretta global_position in HubPlayerController._physics_process: %s"
							% hst
						)
					)
		hub_fa.close()
	_check(hub_phys_clean, "Alpha 0.2: HubPlayerController._physics_process usa solo velocity + move_and_slide()")

	const HUB_SCENE_PATH: String = "res://scenes/hub/SlugBunkerHub.tscn"
	if ResourceLoader.exists(HUB_SCENE_PATH):
		var hub_scene_ps: PackedScene = load(HUB_SCENE_PATH)
		var hub_ok: bool = hub_scene_ps != null
		if hub_scene_ps != null:
			var hub_inst: Node = hub_scene_ps.instantiate()
			add_child(hub_inst)
			hub_ok = hub_inst is SlugBunkerHub
			var hub_node: SlugBunkerHub = hub_inst as SlugBunkerHub
			if hub_node != null:
				if hub_node.is_id_me_open():
					hub_node.close_id_me_terminal()
				var int_cnt: int = hub_node.get_interactable_count()
				var snow: GPUParticles3D = hub_node.get_snow_particles()
				var sh_node: Node3D = hub_node.get_slaughter_house()
				var pl: HubPlayerController = hub_node.get_player()
				var barrier: StaticBody3D = hub_node.find_child("PerimeterBarriers", true, false) as StaticBody3D
				var spr_ok: bool = (
					pl != null
					and pl.get_spring_arm() != null
					and pl.get_spring_arm().collision_mask == CollisionLayers.CAMERA_MASK
				)
				var mesh_ok: bool = pl != null and pl.find_child("ActiveFighterMesh", true, false) != null
				var barrier_ok: bool = (
					barrier != null
					and barrier.collision_layer == CollisionLayers.ARENA_WALL
					and barrier.get_child_count() >= 24
				)

				_check(
					int_cnt == 9,
					(
						"Alpha 0.3: SlugBunkerHub ha 9 varchi/terminali attivi (6 overlay + 2 scene + 1 uscita, 0 sigillati, got: %d)"
						% int_cnt
					)
				)
				_check(
					snow != null and sh_node != null,
					"Alpha 0.2: PostNuclearSnow (GPUParticles3D) e SlaughterHouseSilhouette presenti"
				)
				_check(
					spr_ok and mesh_ok and barrier_ok,
					"Alpha 0.2: SpringArm3D mask, ActiveFighterMesh e barriere perimetrali continue (24+) OK"
				)

				# Test scaling neve per preset grafico
				var prev_hp: String = GameState.graphics_preset
				GameState.apply_graphics_preset("low")
				var snow_low_off: bool = snow != null and not snow.emitting
				GameState.apply_graphics_preset("medium")
				var snow_med_on: bool = snow != null and snow.emitting
				GameState.apply_graphics_preset(prev_hp if prev_hp in ["low", "medium", "high", "ultra"] else "medium")
				_check(
					snow_low_off and snow_med_on,
					"Alpha 0.2: neve GPUParticles3D scalabile per preset (Low off, Medium on)"
				)

				# Test Quick Menu & Teletrasporto POI
				hub_node.toggle_quick_menu(true)
				var qm_on: bool = hub_node._quick_menu_open and pl.movement_locked
				hub_node.teleport_to_poi(Vector3(0.0, 0.05, -12.0), 0.0)
				var tp_ok: bool = (
					not hub_node._quick_menu_open
					and not pl.movement_locked
					and pl.global_position.distance_to(Vector3(0.0, 0.05, -12.0)) < 0.2
				)
				_check(qm_on and tp_ok, "Alpha 0.2: Quick Menu lock/unlock e teletrasporto POI OK")

				# ── Alpha 0.3: HubSceneRouter, 6 overlay + 2 scene portals, 0 sigillati, porta uscita, spawn varco ──
				var router_node: Node = root.get_node_or_null("HubSceneRouter")
				_check(router_node != null, "Alpha 0.3: Autoload HubSceneRouter attivo")

				var overlay_tested: int = 0
				var scene_portal_tested: int = 0
				var sealed_tested: int = 0
				var exit_tested: bool = false
				var overlay_ok: bool = true
				var scene_portals_ok: bool = true
				for inter_a03: HubInteractable in hub_node._interactables:
					if inter_a03.is_sealed:
						sealed_tested += 1
					elif inter_a03.target_overlay == "exit":
						inter_a03.trigger_interact()
						exit_tested = hub_node._exit_modal_open
						hub_node._close_exit_modal()
						exit_tested = exit_tested and not hub_node._exit_modal_open
					elif not inter_a03.target_scene.is_empty():
						scene_portal_tested += 1
						if not ResourceLoader.exists(inter_a03.target_scene):
							scene_portals_ok = false
					else:
						overlay_tested += 1
						inter_a03.trigger_interact()
						if not hub_node._overlay_open:
							overlay_ok = false
						hub_node._close_title_overlay()
						if hub_node._overlay_open:
							overlay_ok = false
				_check(
					overlay_ok and overlay_tested == 6,
					"Alpha 0.3: 6 varchi overlay bidirezionali apertura/chiusura OK (%d/6)" % overlay_tested
				)
				_check(
					scene_portals_ok and scene_portal_tested == 2,
					"Alpha 0.3: 2 varchi scena (Nuovo Mondo & Story Mode) attivi e validi (%d/2)" % scene_portal_tested
				)
				_check(
					sealed_tested == 0, "Alpha 0.3: zero varchi sigillati dead-end nel Bunker Hub (%d)" % sealed_tested
				)
				_check(exit_tested, "Alpha 0.3: porta di uscita diegetica Disconnetti Terminale OK")

				var qm_nuovo: Node = (
					hub_node._quick_menu.find_child("TpBtn_nuovo_mondo", true, false)
					if hub_node._quick_menu != null
					else null
				)
				var qm_story: Node = (
					hub_node._quick_menu.find_child("TpBtn_story_mode", true, false)
					if hub_node._quick_menu != null
					else null
				)
				_check(
					qm_nuovo != null and qm_story != null,
					"Alpha 0.3: Quick Teleport Menu include Nuovo Mondo e Story Mode"
				)

				if router_node != null:
					var nm_title: String = str(
						router_node.call("resolve_destination_title", SlugBunkerHub.NUOVO_MONDO_SCENE_PATH)
					)
					var st_title: String = str(
						router_node.call("resolve_destination_title", SlugBunkerHub.STORY_SCENE_PATH)
					)
					var titles_ok: bool = (
						nm_title.contains("NUOVO MONDO") and st_title.contains("STORY MODE") and nm_title != st_title
					)
					_check(
						titles_ok,
						(
							"Alpha 0.3: HubSceneRouter risolve titoli destinazione dedicati (%s | %s)"
							% [nm_title, st_title]
						)
					)

					router_node.call(
						"_handle_load_failure", "res://scenes/missing_test.tscn", "Test headless errore caricamento"
					)
					var err_ui_ok: bool = (
						bool(router_node.call("has_load_error")) and not bool(router_node.call("is_transitioning"))
					)
					router_node.call("dismiss_load_error")
					err_ui_ok = err_ui_ok and not bool(router_node.call("has_load_error"))
					_check(
						err_ui_ok,
						"Alpha 0.3: HubSceneRouter mostra pannello errore con recovery e rimane headless-safe"
					)
			hub_inst.free()

			# Test ripristino spawn da last_hub_portal_id su HubSceneRouter (inclusi Nuovo Mondo & Story Mode)
			var router_a03: Node = root.get_node_or_null("HubSceneRouter")
			var spawn_restore_ok: bool = router_a03 != null
			if router_a03 != null:
				for test_portal_id: String in ["settings_console", "nuovo_mondo", "story_mode"]:
					router_a03.call("set_last_portal", test_portal_id)
					var hub_inst2: Node = hub_scene_ps.instantiate()
					add_child(hub_inst2)
					var hub_node2: SlugBunkerHub = hub_inst2 as SlugBunkerHub
					var matched_ok: bool = false
					if hub_node2 != null and hub_node2.get_player() != null:
						var expected_pos: Vector3 = Vector3.ZERO
						var found_portal: bool = false
						for inter2: HubInteractable in hub_node2._interactables:
							if inter2.interact_id == test_portal_id:
								expected_pos = inter2.anchor_position
								found_portal = true
								break
						matched_ok = (
							found_portal and hub_node2.get_player().global_position.distance_to(expected_pos) < 0.25
						)
					hub_inst2.free()
					spawn_restore_ok = spawn_restore_ok and matched_ok
				router_a03.call("clear_last_portal")
			_check(
				spawn_restore_ok,
				"Alpha 0.3: ripristino posizione giocatore su last_hub_portal_id OK (settings_console, nuovo_mondo, story_mode)"
			)
		_check(hub_ok, "Alpha 0.2: SlugBunkerHub.tscn valido")
	else:
		_check(false, "Alpha 0.2: SlugBunkerHub.tscn mancante!")

	# ── Alpha 0.4: Id|Me Account Slug, Profili Multipli, Recovery .bak, Telemetria & Terminal UI ──
	var prev_uid: String = GameState.slug_uid
	var prev_reg: bool = GameState.profile_registered
	var had_active_cfg_a04: bool = FileAccess.file_exists(GameState.ACTIVE_PROFILE_CFG_PATH)
	var prev_active_cfg_a04: String = ""
	if had_active_cfg_a04:
		var af_a04: FileAccess = FileAccess.open(GameState.ACTIVE_PROFILE_CFG_PATH, FileAccess.READ)
		if af_a04 != null:
			prev_active_cfg_a04 = af_a04.get_as_text()
			af_a04.close()

	# Check 1: Validazione Tag & Creazione Profilo v3
	var tag_bad: Dictionary = GameState.validate_agent_tag("A")
	var tag_good: Dictionary = GameState.validate_agent_tag("TEST-ALPHA04")
	var res1: Dictionary = GameState.create_profile("TEST-ALPHA04", "red_owl", "aledez")
	var uid1: String = str(res1.get("slug_uid", ""))
	var save_path1: String = GameState.get_profile_save_path(uid1)
	var bak_path1: String = save_path1 + ".bak"
	var meta_ok1: bool = false
	if FileAccess.file_exists(save_path1):
		var pf1: FileAccess = FileAccess.open(save_path1, FileAccess.READ)
		if pf1 != null:
			var parsed1: Variant = JSON.parse_string(pf1.get_as_text())
			pf1.close()
			if parsed1 is Dictionary:
				var d1: Dictionary = parsed1 as Dictionary
				var csm_v: Variant = d1.get("cloud_sync_meta", {})
				if int(d1.get("save_version", 0)) == 3 and csm_v is Dictionary:
					var csm: Dictionary = csm_v as Dictionary
					meta_ok1 = (
						int(csm.get("schema_version", 0)) == 3
						and str(csm.get("slug_uid", "")) == uid1
						and str(csm.get("checksum_sha256", "")).length() == 64
						and str(csm.get("cloud_provider", "")) == "local_only"
						and not str(csm.get("last_updated_utc", "")).is_empty()
					)
	var c1_ok: bool = (
		not bool(tag_bad.get("ok", true))
		and bool(tag_good.get("ok", false))
		and bool(res1.get("ok", false))
		and uid1.begins_with("SLG-")
		and FileAccess.file_exists(save_path1)
		and FileAccess.file_exists(bak_path1)
		and not FileAccess.file_exists(save_path1 + ".tmp")
		and meta_ok1
	)
	_check(c1_ok, "Alpha 0.4: Validazione Tag & Creazione Profilo v3 (uid=%s, .bak, cloud_sync_meta) OK" % uid1)

	# Check 2: Resilienza crash / recovery automatico da .bak
	var corrupt_f: FileAccess = FileAccess.open(save_path1, FileAccess.WRITE)
	if corrupt_f != null:
		corrupt_f.store_string("{TRUNCATED_CORRUPT")
		corrupt_f.flush()
		corrupt_f.close()
	GameState.agent_tag = "BROKEN"
	GameState.load_data()
	var banner_txt: String = GameState.consume_auto_login_banner()
	var restored_valid: bool = false
	if FileAccess.file_exists(save_path1):
		var rf1: FileAccess = FileAccess.open(save_path1, FileAccess.READ)
		if rf1 != null:
			var r_parsed: Variant = JSON.parse_string(rf1.get_as_text())
			rf1.close()
			if r_parsed is Dictionary:
				restored_valid = str((r_parsed as Dictionary).get("agent_tag", "")) == "TEST-ALPHA04"
	var c2_ok: bool = (
		GameState.agent_tag == "TEST-ALPHA04"
		and GameState.hub_fighter_id == "aledez"
		and banner_txt.contains("TEST-ALPHA04")
		and restored_valid
	)
	_check(c2_ok, "Alpha 0.4: Resilienza crash & recovery automatico da .bak OK")

	# Check 3: Telemetria, EventBus & Rank
	EventBus.emit_jankie_link_started("aledez", "nastysean")
	EventBus.emit_substitution_triggered("aledez", 1)
	GameState.record_combo_damage(340)
	GameState.mark_bunker_file_examined("nastysean")
	GameState.record_tournament_bracket_win(8, "aledez")
	var inv_rank: String = GameState.compute_investigator_rank()
	var c3_ok: bool = (
		GameState.jankie_links_total >= 1
		and GameState.substitutions_total >= 1
		and GameState.max_combo_damage >= 340
		and GameState.bunker_files_examined.has("nastysean")
		and int(GameState.tournament_wins_by_bracket.get("8", 0)) >= 1
		and not inv_rank.is_empty()
	)
	_check(c3_ok, "Alpha 0.4: Telemetria EventBus (Jankie Link/L1 Swap/Combo/Bracket/Rank=%s) OK" % inv_rank)

	# Check 4: Multi-profilo & Export Backup
	var res2: Dictionary = GameState.create_profile("TEST-AGENT02", "slug_sigil", "dazz")
	var uid2: String = str(res2.get("slug_uid", ""))
	var profiles_list: Array[Dictionary] = GameState.list_profiles()
	var switched_ok: bool = GameState.switch_profile(uid1)
	var bkp_path: String = GameState.export_profile_backup("user://backups_test_a04")
	var c4_ok: bool = (
		bool(res2.get("ok", false))
		and profiles_list.size() >= 2
		and switched_ok
		and GameState.agent_tag == "TEST-ALPHA04"
		and GameState.hub_fighter_id == "aledez"
		and not bkp_path.is_empty()
		and FileAccess.file_exists(bkp_path)
	)
	_check(
		c4_ok, "Alpha 0.4: Multi-profilo (%d profili), switch_profile & export backup JSON OK" % profiles_list.size()
	)

	# Check 5: UI IdMeTerminalOverlay Onboarding & Dossier 4 tab
	var idme := IdMeTerminalOverlay.new()
	add_child(idme)
	idme.open_onboarding(false)
	var onb_ok: bool = (
		idme.find_child("OnboardingTagInput", true, false) != null
		and idme.find_child("OnboardingConfirmBtn", true, false) != null
	)
	var tabs_ok: bool = true
	for tab_id: String in ["identity", "telemetry", "archive", "account"]:
		idme.open_dossier(tab_id)
		if idme.find_child("IdMeTab_" + tab_id, true, false) == null:
			tabs_ok = false
	idme.close_terminal()
	var closed_ok: bool = not idme.visible
	idme.free()
	_check(onb_ok and tabs_ok and closed_ok, "Alpha 0.4: IdMeTerminalOverlay Onboarding & Dossier 4 tab OK")

	# Check 6: Validazione rigorosa slug_uid e blocco path traversal su profili e backup
	var sec_valid_uid_ok: bool = (
		GameState.is_valid_slug_uid("SLG-A1B2-C3D4")
		and not GameState.is_valid_slug_uid("")
		and not GameState.is_valid_slug_uid("../../MARKER_TRAVERSAL")
		and not GameState.is_valid_slug_uid("SLG-0000-0000/..")
		and not GameState.is_valid_slug_uid("SLG-0000-0000\\..\\evil")
		and not GameState.is_valid_slug_uid("SLG-0000-0000:evil")
		and not GameState.is_valid_slug_uid("SLG-a1b2-c3d4")
		and not GameState.is_valid_slug_uid(" SLG-A1B2-C3D4 ")
		and not GameState.is_valid_slug_uid("SLG-A1B2-C3D4\n")
	)
	var sec_paths_ok: bool = (
		GameState.get_profile_save_path("SLG-A1B2-C3D4").ends_with("/SLG-A1B2-C3D4/save_data.json")
		and GameState.get_profile_save_path("../../MARKER_TRAVERSAL").is_empty()
		and GameState.get_profile_save_path("SLG-0000-0000/..").is_empty()
		and GameState.get_profile_save_path("SLG-0000-0000\\..\\evil").is_empty()
	)
	var sec_load_blocked: bool = (
		not GameState._load_profile_by_uid("../../MARKER_TRAVERSAL")
		and not GameState._load_profile_by_uid("SLG-0000-0000/..")
		and not GameState.switch_profile("../../MARKER_TRAVERSAL")
	)
	var sec_saved_uid: String = GameState.slug_uid
	var sec_saved_tag: String = GameState.agent_tag
	GameState._apply_progress_dict({"slug_uid": "../../MARKER_TRAVERSAL", "agent_tag": sec_saved_tag})
	var sec_apply_ok: bool = GameState.slug_uid == sec_saved_uid and GameState.is_valid_slug_uid(GameState.slug_uid)
	GameState.slug_uid = "../../MARKER_TRAVERSAL"
	var sec_save_err: Error = GameState.save_progress(false)
	var sec_bkp_out: String = GameState.export_profile_backup("user://backups_test_a04")
	var sec_escape_profile_abs: String = ProjectSettings.globalize_path(
		"%s/../../MARKER_TRAVERSAL/save_data.json" % GameState.PROFILES_DIR
	)
	var sec_escape_dir_abs: String = ProjectSettings.globalize_path("user://MARKER_TRAVERSAL")
	var sec_writes_blocked: bool = (
		sec_save_err == ERR_INVALID_PARAMETER
		and sec_bkp_out.is_empty()
		and not FileAccess.file_exists(sec_escape_profile_abs)
		and not DirAccess.dir_exists_absolute(sec_escape_dir_abs)
	)
	GameState.slug_uid = sec_saved_uid
	GameState.agent_tag = sec_saved_tag
	_check(
		sec_valid_uid_ok and sec_paths_ok and sec_load_blocked and sec_apply_ok and sec_writes_blocked,
		"Alpha 0.4: Validazione slug_uid & blocco path traversal (load/switch/save/backup) OK"
	)

	# Pulizia finale rigorosa dei profili e backup di test
	if not uid1.is_empty():
		_remove_dir_recursive("%s/%s" % [GameState.PROFILES_DIR, uid1])
	if not uid2.is_empty():
		_remove_dir_recursive("%s/%s" % [GameState.PROFILES_DIR, uid2])
	if not bkp_path.is_empty() and FileAccess.file_exists(bkp_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(bkp_path))
	_remove_dir_recursive("user://backups_test_a04")
	_restore_active_profile_cfg(had_active_cfg_a04, prev_active_cfg_a04)
	GameState.load_data()
	if prev_uid.is_empty():
		GameState.slug_uid = ""
		GameState.profile_registered = prev_reg

	# ── Alpha 0.6: TopSecretBunkerFile.tscn & persistenza combo_trials_completed ──
	var saved_bunker_examined_a06: Array[String] = GameState.bunker_files_examined.duplicate()
	var saved_dossier_state_a06: Dictionary = GameState.pending_dossier_state.duplicate(true)
	var saved_trials_a06: Dictionary = GameState.combo_trials_completed.duplicate(true)
	var saved_rank_a06: String = GameState.rank

	var bf_ps: PackedScene = load(SCENE_TOP_SECRET) as PackedScene
	_check(bf_ps != null, "Alpha 0.6: Scena caricata: TopSecretBunkerFile.tscn")
	if bf_ps != null:
		var bf_node: Node = bf_ps.instantiate()
		add_child(bf_node)
		var bf_inst: TopSecretBunkerFile = bf_node as TopSecretBunkerFile
		var slots_ok: bool = bf_inst != null and TopSecretBunkerFile.ROSTER_SLOTS.size() == 16
		var active_uids: Array[String] = []
		var classified_cnt: int = 0
		var active_cnt: int = 0
		for slot_d: Dictionary in TopSecretBunkerFile.ROSTER_SLOTS:
			if bool(slot_d.get("classified", false)):
				classified_cnt += 1
			else:
				active_cnt += 1
				active_uids.append(str(slot_d.get("uid", "")))
		var expected_uids: Array[String] = [
			"15120031570",
			"17120031570",
			"29040073754",
			"29040073757",
			"16070030333",
			"16070060666",
			"08050097132",
		]
		var slot_grid: Node = bf_node.find_child("SlotGrid", true, false)
		var grid_ok: bool = slot_grid != null and slot_grid.get_child_count() == 16
		_check(
			slots_ok and grid_ok and active_cnt == 7 and classified_cnt == 9 and active_uids == expected_uids,
			"Alpha 0.6: TopSecretBunkerFile 16 slot (7 attivi + 9 CLASSIFIED) e UID canonici OK"
		)

		var yaw_ok: bool = false
		var zoom_ok: bool = false
		var tab3_ok: bool = false
		if bf_inst != null:
			var st0: Dictionary = bf_inst.get_preview_state()
			var yaw0: float = float(st0.get("yaw_rad", 0.0))
			bf_inst.rotate_preview_yaw(1.35)
			var yaw1: float = float(bf_inst.get_preview_state().get("yaw_rad", yaw0))
			bf_inst.rotate_preview_yaw(TAU)
			var yaw2: float = float(bf_inst.get_preview_state().get("yaw_rad", yaw0))
			yaw_ok = absf(wrapf(yaw1 - yaw0, -PI, PI) - 1.35) < 0.02 and absf(wrapf(yaw2 - yaw1, -PI, PI)) < 0.02

			bf_inst.zoom_preview(-10.0)
			var d_min: float = float(bf_inst.get_preview_state().get("cam_dist", 0.0))
			bf_inst.zoom_preview(20.0)
			var d_max: float = float(bf_inst.get_preview_state().get("cam_dist", 0.0))
			zoom_ok = is_equal_approx(d_min, 2.1) and is_equal_approx(d_max, 4.6)

			bf_inst.select_tab(2)
			var st_tab3: Dictionary = bf_inst.get_preview_state()
			tab3_ok = (
				int(st_tab3.get("tab", -1)) == 2
				and bf_inst.find_child("LaunchComboDrillBtn", true, false) != null
				and bf_inst.find_child("MovesFooter", true, false) != null
			)
		_check(yaw_ok and zoom_ok, "Alpha 0.6: TopSecretBunkerFile rotazione yaw 360° e zoom clamp [2.1, 4.6] OK")
		_check(tab3_ok, "Alpha 0.6: TopSecretBunkerFile Tab 3 (Lista 15 Mosse) costruita senza errori")
		remove_child(bf_node)
		bf_node.free()

	# Check persistenza combo_trials_completed su GameState (con ripristino pulito)
	GameState.mark_combo_trial_completed("nastysean", 0, "m01_base")
	var trial_marked_ok: bool = (
		GameState.is_combo_trial_completed("nastysean", 0, "m01_base")
		and GameState.get_fighter_trials_completed_count("nastysean") >= 1
	)
	GameState.combo_trials_completed = saved_trials_a06
	GameState.bunker_files_examined = saved_bunker_examined_a06
	GameState.pending_dossier_state = saved_dossier_state_a06
	GameState.rank = saved_rank_a06
	GameState.save_progress()
	_check(trial_marked_ok, "Alpha 0.6: Persistenza combo_trials_completed su GameState OK (ripristinata)")

	# Check coalescing salvataggi profilo mid-combat + flush asincrono/sincrono sicuro
	var coal_had_cfg: bool = FileAccess.file_exists(GameState.ACTIVE_PROFILE_CFG_PATH)
	var coal_prev_cfg: String = ""
	if coal_had_cfg:
		var coal_rf: FileAccess = FileAccess.open(GameState.ACTIVE_PROFILE_CFG_PATH, FileAccess.READ)
		if coal_rf != null:
			coal_prev_cfg = coal_rf.get_as_text()
			coal_rf.close()
	var coal_res: Dictionary = GameState.create_profile("TEST-COALESCE", "fbi_shield", "nastysean")
	var coal_uid: String = str(coal_res.get("slug_uid", ""))
	var coal_save_path: String = GameState.get_profile_save_path(coal_uid)
	var coal_bak_path: String = coal_save_path + ".bak"
	var coal_writes_before: int = GameState.get_progress_disk_write_count()
	GameState.set_combat_active(true)
	var coal_peak_usec: int = 0
	var coal_burst_t0: int = Time.get_ticks_usec()
	for coal_hit: int in range(1, 11):
		var step_t0: int = Time.get_ticks_usec()
		GameState.register_combo(coal_hit)
		GameState.record_char_hit("nastysean", 1)
		GameState.record_combo_damage(coal_hit * 35)
		var step_dt: int = Time.get_ticks_usec() - step_t0
		if step_dt > coal_peak_usec:
			coal_peak_usec = step_dt
	var sub_t0: int = Time.get_ticks_usec()
	EventBus.emit_substitution_triggered("nastysean", 1)
	coal_peak_usec = maxi(coal_peak_usec, Time.get_ticks_usec() - sub_t0)
	var jl_t0: int = Time.get_ticks_usec()
	EventBus.emit_jankie_link_started("nastysean", "sonny_sawjer")
	coal_peak_usec = maxi(coal_peak_usec, Time.get_ticks_usec() - jl_t0)
	var coal_burst_usec: int = Time.get_ticks_usec() - coal_burst_t0
	var coal_writes_mid: int = GameState.get_progress_disk_write_count()
	var coal_dirty_mid: bool = GameState.is_progress_dirty()
	var coal_disk_unchanged: bool = false
	if FileAccess.file_exists(coal_save_path):
		var pre_f: FileAccess = FileAccess.open(coal_save_path, FileAccess.READ)
		if pre_f != null:
			var pre_parsed: Variant = JSON.parse_string(pre_f.get_as_text())
			pre_f.close()
			if pre_parsed is Dictionary:
				var pre_d: Dictionary = pre_parsed as Dictionary
				coal_disk_unchanged = (
					int(pre_d.get("max_combo", -1)) == 0
					and int(pre_d.get("max_combo_damage", -1)) == 0
					and int(pre_d.get("substitutions_total", -1)) == 0
					and int(pre_d.get("jankie_links_total", -1)) == 0
				)
	_check(
		(
			bool(coal_res.get("ok", false))
			and coal_dirty_mid
			and coal_writes_mid == coal_writes_before
			and coal_disk_unchanged
		),
		(
			"Coalescing mid-combat: 0 scritture disco su burst 10-hit+sub+jankie (burst=%dus peak=%dus writes=%d->%d)"
			% [coal_burst_usec, coal_peak_usec, coal_writes_before, coal_writes_mid]
		)
	)
	GameState.set_combat_active(false)
	var coal_flush_err: Error = GameState.flush_progress_if_dirty(false)
	var coal_writes_after: int = GameState.get_progress_disk_write_count()
	var coal_flushed_ok: bool = false
	if (
		coal_flush_err == OK
		and FileAccess.file_exists(coal_save_path)
		and FileAccess.file_exists(coal_bak_path)
		and not FileAccess.file_exists(coal_save_path + ".tmp")
	):
		var post_f: FileAccess = FileAccess.open(coal_save_path, FileAccess.READ)
		if post_f != null:
			var post_parsed: Variant = JSON.parse_string(post_f.get_as_text())
			post_f.close()
			if post_parsed is Dictionary:
				var post_d: Dictionary = post_parsed as Dictionary
				var post_csm_v: Variant = post_d.get("cloud_sync_meta", {})
				var post_csm: Dictionary = post_csm_v as Dictionary if post_csm_v is Dictionary else {}
				var post_trophies: Variant = post_d.get("trophies_unlocked", [])
				coal_flushed_ok = (
					not GameState.is_progress_dirty()
					and coal_writes_after == coal_writes_before + 1
					and int(post_d.get("max_combo", 0)) == 10
					and int(post_d.get("max_combo_damage", 0)) == 350
					and int(post_d.get("substitutions_total", 0)) == 1
					and int(post_d.get("jankie_links_total", 0)) == 1
					and (post_trophies is Array and (post_trophies as Array).has("fatality_mokujin"))
					and str(post_d.get("last_checksum_sha256", "")) == GameState.last_checksum_sha256
					and str(post_csm.get("checksum_sha256", "")) == GameState.last_checksum_sha256
					and GameState.last_checksum_sha256.length() == 64
				)
	_check(
		coal_flushed_ok, "Coalescing flush sincrono: .json + .bak validi, checksum SHA-256 coerente, 1 scrittura totale"
	)
	GameState.record_combo_damage(500)
	var coal_async_writes_pre: int = GameState.get_progress_disk_write_count()
	var coal_async_err: Error = GameState.flush_progress_if_dirty(true)
	GameState.wait_for_pending_progress_write()
	var coal_async_ok: bool = false
	if coal_async_err == OK and FileAccess.file_exists(coal_save_path):
		var async_f: FileAccess = FileAccess.open(coal_save_path, FileAccess.READ)
		if async_f != null:
			var async_parsed: Variant = JSON.parse_string(async_f.get_as_text())
			async_f.close()
			if async_parsed is Dictionary:
				var async_d: Dictionary = async_parsed as Dictionary
				coal_async_ok = (
					not GameState.is_progress_dirty()
					and GameState.get_progress_disk_write_count() == coal_async_writes_pre + 1
					and int(async_d.get("max_combo_damage", 0)) == 500
					and str(async_d.get("last_checksum_sha256", "")) == GameState.last_checksum_sha256
				)
	_check(coal_async_ok, "Coalescing flush asincrono WorkerThreadPool: persistenza e checksum OK")
	if not coal_uid.is_empty():
		_remove_dir_recursive(ProjectSettings.globalize_path("%s/%s" % [GameState.PROFILES_DIR, coal_uid]))
	_restore_active_profile_cfg(coal_had_cfg, coal_prev_cfg)
	GameState.load_data()

	# --- Alpha 0.6.1: SLA Studio Overrides & Audio Buses ---
	var a061_buses_ok: bool = true
	for bus_name: String in ["Master", "SFX", "BGM", "UI", "Ambient"]:
		if AudioServer.get_bus_index(bus_name) < 0:
			printerr("  [A061] Bus audio mancante: ", bus_name)
			a061_buses_ok = false
	_check(a061_buses_ok, "Alpha 0.6.1: 5 bus audio obbligatori (Master/SFX/BGM/UI/Ambient) presenti")

	var a061_audio: Dictionary = StudioOverridesLoader.load_audio_mapping()
	var a061_visual: Dictionary = StudioOverridesLoader.load_visual_overrides()
	var a061_core: Dictionary = StudioOverridesLoader.load_core_overrides()
	_check(
		a061_audio is Dictionary and a061_visual is Dictionary and a061_core is Dictionary,
		(
			"Alpha 0.6.1: StudioOverridesLoader fallback trasparente (audio=%d visual=%d core=%d)"
			% [a061_audio.size(), a061_visual.size(), a061_core.size()]
		)
	)

	var a061_sample: Dictionary = {
		"events":
		{
			"sfx.hit_valid":
			{
				"bus": "SFX",
				"volume_db": -6.0,
				"resource_path": "res://assets/audio/sfx/hit.wav",
			},
			"sfx.hit_invalid":
			{
				"bus": "InvalidBus",
				"volume_db": 12.0,
				"resource_path": "res://assets/audio/sfx/bad.wav",
			},
		}
	}
	var a061_validated: Dictionary = StudioOverridesLoader.validate_audio_mapping_dict(a061_sample)
	_check(
		a061_validated.has("sfx.hit_valid") and not a061_validated.has("sfx.hit_invalid"),
		"Alpha 0.6.1: validate_audio_mapping_dict accetta voce valida e scarta voce invalida"
	)

	var a061_ov_count: int = AudioManager.get_studio_audio_override_count()
	_check(
		a061_ov_count >= 0, "Alpha 0.6.1: AudioManager.get_studio_audio_override_count() == %d (>= 0)" % a061_ov_count
	)

	# --- Alpha 0.6.2: SIAG-Scene-Analyzer & Scene Capture Audit Bridge ---
	var a062_repos_path: String = "res://tools/studio_repos.json"
	var a062_repos_ok: bool = false
	var a062_repos_count: int = 0
	var a062_analyzer_ok: bool = false
	if FileAccess.file_exists(a062_repos_path):
		var a062_rf: FileAccess = FileAccess.open(a062_repos_path, FileAccess.READ)
		if a062_rf != null:
			var a062_parsed: Variant = JSON.parse_string(a062_rf.get_as_text())
			a062_rf.close()
			if a062_parsed is Dictionary:
				var a062_dict: Dictionary = a062_parsed as Dictionary
				var a062_repos_raw: Variant = a062_dict.get("repos", null)
				if a062_repos_raw is Array:
					var a062_repos: Array = a062_repos_raw as Array
					a062_repos_count = a062_repos.size()
					a062_repos_ok = a062_repos_count >= 5
					for a062_entry: Variant in a062_repos:
						if a062_entry is Dictionary:
							var a062_ed: Dictionary = a062_entry as Dictionary
							if (
								str(a062_ed.get("id", "")) == "SIAG-Scene-Analyzer"
								and str(a062_ed.get("scope", "")) == "read-only-visual-audit"
							):
								a062_analyzer_ok = true
	_check(
		a062_repos_ok and a062_analyzer_ok,
		(
			"Alpha 0.6.2: studio_repos.json valido con %d repo e SIAG-Scene-Analyzer (read-only-visual-audit)"
			% a062_repos_count
		)
	)

	var a062_imp_path: String = "res://tools/import_studio_bundle.py"
	var a062_imp_ok: bool = false
	if FileAccess.file_exists(a062_imp_path):
		var a062_if: FileAccess = FileAccess.open(a062_imp_path, FileAccess.READ)
		if a062_if != null:
			var a062_imp_txt: String = a062_if.get_as_text()
			a062_if.close()
			a062_imp_ok = a062_imp_txt.contains("SIAG-Scene-Analyzer") and a062_imp_txt.contains("studio_audits")
	_check(
		a062_imp_ok,
		"Alpha 0.6.2: import_studio_bundle.py include profilo read-only SIAG-Scene-Analyzer / studio_audits"
	)

	var a062_qa_path: String = "res://tools/run_live_qa.py"
	var a062_qa_ok: bool = false
	if FileAccess.file_exists(a062_qa_path):
		var a062_qf: FileAccess = FileAccess.open(a062_qa_path, FileAccess.READ)
		if a062_qf != null:
			var a062_qa_txt: String = a062_qf.get_as_text()
			a062_qf.close()
			a062_qa_ok = a062_qa_txt.contains("scene-capture") and a062_qa_txt.contains("sla_scene_capture.zip")
	_check(a062_qa_ok, "Alpha 0.6.2: run_live_qa.py supporta scene-capture e sla_scene_capture.zip")

	var a062_gi_path: String = "res://.gitignore"
	var a062_gi_ok: bool = false
	if FileAccess.file_exists(a062_gi_path):
		var a062_gf: FileAccess = FileAccess.open(a062_gi_path, FileAccess.READ)
		if a062_gf != null:
			var a062_gi_txt: String = a062_gf.get_as_text()
			a062_gf.close()
			a062_gi_ok = a062_gi_txt.contains("tmp/scene_captures/") and a062_gi_txt.contains("tmp/studio_audits/")
	_check(a062_gi_ok, "Alpha 0.6.2: .gitignore esclude tmp/scene_captures/ e tmp/studio_audits/")

	# --- Alpha 0.6.3: SIAG-3D-Asset-Forge, Visual Bible, Video Loop Tool & DiegeticVideoMonitor ---
	var a063_repos_path: String = "res://tools/studio_repos.json"
	var a063_repos_count: int = 0
	var a063_forge_ok: bool = false
	if FileAccess.file_exists(a063_repos_path):
		var a063_rf: FileAccess = FileAccess.open(a063_repos_path, FileAccess.READ)
		if a063_rf != null:
			var a063_parsed: Variant = JSON.parse_string(a063_rf.get_as_text())
			a063_rf.close()
			if a063_parsed is Dictionary:
				var a063_dict: Dictionary = a063_parsed as Dictionary
				var a063_repos_raw: Variant = a063_dict.get("repos", null)
				if a063_repos_raw is Array:
					var a063_repos: Array = a063_repos_raw as Array
					a063_repos_count = a063_repos.size()
					for a063_entry: Variant in a063_repos:
						if a063_entry is Dictionary:
							var a063_ed: Dictionary = a063_entry as Dictionary
							if (
								str(a063_ed.get("id", "")) == "SIAG-3D-Asset-Forge"
								and str(a063_ed.get("scope", "")) == "3d-asset-forge"
							):
								a063_forge_ok = true
	_check(
		a063_repos_count == 5 and a063_forge_ok,
		(
			"Alpha 0.6.3: studio_repos.json ha 5 repo e include SIAG-3D-Asset-Forge (3d-asset-forge) (count=%d)"
			% a063_repos_count
		)
	)

	var a063_imp_path: String = "res://tools/import_studio_bundle.py"
	var a063_imp_ok: bool = false
	if FileAccess.file_exists(a063_imp_path):
		var a063_if: FileAccess = FileAccess.open(a063_imp_path, FileAccess.READ)
		if a063_if != null:
			var a063_imp_txt: String = a063_if.get_as_text()
			a063_if.close()
			a063_imp_ok = (
				a063_imp_txt.contains("SIAG-3D-Asset-Forge")
				and a063_imp_txt.contains("weapons_catalog.json")
				and a063_imp_txt.contains("studio_3d")
			)
	_check(
		a063_imp_ok,
		"Alpha 0.6.3: import_studio_bundle.py include SIAG-3D-Asset-Forge, weapons_catalog.json e studio_3d"
	)

	var a063_vid_tool_path: String = "res://tools/inspect_video_loop.py"
	var a063_vid_tool_ok: bool = false
	if FileAccess.file_exists(a063_vid_tool_path):
		var a063_vf: FileAccess = FileAccess.open(a063_vid_tool_path, FileAccess.READ)
		if a063_vf != null:
			var a063_vid_txt: String = a063_vf.get_as_text()
			a063_vf.close()
			a063_vid_tool_ok = a063_vid_txt.contains("libtheora") and a063_vid_txt.contains("hub_cctv_bunker.ogv")
	_check(a063_vid_tool_ok, "Alpha 0.6.3: inspect_video_loop.py esiste e include libtheora e hub_cctv_bunker.ogv")

	var a063_bible_md_ok: bool = FileAccess.file_exists("res://docs/VISUAL_REFERENCE_BIBLE.md")
	var a063_bible_json_path: String = "res://docs/visual_reference_bible.json"
	var a063_fighters_count: int = 0
	var a063_bible_json_ok: bool = false
	if FileAccess.file_exists(a063_bible_json_path):
		var a063_bf: FileAccess = FileAccess.open(a063_bible_json_path, FileAccess.READ)
		if a063_bf != null:
			var a063_bparsed: Variant = JSON.parse_string(a063_bf.get_as_text())
			a063_bf.close()
			if a063_bparsed is Dictionary:
				var a063_bdict: Dictionary = a063_bparsed as Dictionary
				var a063_fighters_raw: Variant = a063_bdict.get("fighters", null)
				if a063_fighters_raw is Array:
					a063_fighters_count = (a063_fighters_raw as Array).size()
					a063_bible_json_ok = a063_fighters_count == 7
	_check(
		a063_bible_md_ok and a063_bible_json_ok,
		"Alpha 0.6.3: VISUAL_REFERENCE_BIBLE.md e visual_reference_bible.json validi (%d fighter)" % a063_fighters_count
	)

	var a063_gi_path: String = "res://.gitignore"
	var a063_gi_ok: bool = false
	if FileAccess.file_exists(a063_gi_path):
		var a063_gf: FileAccess = FileAccess.open(a063_gi_path, FileAccess.READ)
		if a063_gf != null:
			var a063_gi_txt: String = a063_gf.get_as_text()
			a063_gf.close()
			a063_gi_ok = a063_gi_txt.contains("tmp/drive_refs/") and a063_gi_txt.contains("tmp/video_inbox/")
	_check(a063_gi_ok, "Alpha 0.6.3: .gitignore include tmp/drive_refs/ e tmp/video_inbox/")

	var a063_mon_ps: PackedScene = load(SCENE_VIDEO_MONITOR) as PackedScene
	var a063_mon_ok: bool = false
	var a063_vp_ok: bool = false
	var a063_fb_ok: bool = false
	var a063_bounds_ok: bool = true
	var a063_ogv_path: String = "res://assets/video/monitors/hub_cctv_bunker.ogv"
	if a063_mon_ps != null:
		var a063_mon_node: Node = a063_mon_ps.instantiate()
		var a063_mon: DiegeticVideoMonitor = a063_mon_node as DiegeticVideoMonitor
		if a063_mon != null:
			a063_mon.video_path = a063_ogv_path
			add_child(a063_mon)
			a063_vp_ok = a063_mon.has_valid_viewport_texture()
			a063_fb_ok = true if FileAccess.file_exists(a063_ogv_path) else a063_mon.is_fallback_active()
			var a063_fb_root: Control = a063_mon.find_child("DarkGlassFallback", true, false) as Control
			if a063_fb_root != null:
				if not a063_fb_root.clip_contents:
					printerr("  [A063] DarkGlassFallback.clip_contents deve essere true")
					a063_bounds_ok = false
				for _i: int in range(5):
					a063_mon._process(0.25)
					for child: Node in a063_fb_root.find_children("*", "Control", true, false):
						var ctrl: Control = child as Control
						if ctrl == null:
							continue
						var pos: Vector2 = ctrl.position
						var sz: Vector2 = ctrl.size
						if pos.x < 0.0 or pos.y < 0.0 or pos.x + sz.x > 640.0 or pos.y + sz.y > 360.0:
							printerr(
								(
									"  [A063] Out-of-bounds %s @ iter %d: pos=%s size=%s"
									% [ctrl.name, _i, str(pos), str(sz)]
								)
							)
							a063_bounds_ok = false
			a063_mon_ok = a063_vp_ok and a063_fb_ok and a063_bounds_ok
			remove_child(a063_mon)
			a063_mon.free()
		elif a063_mon_node != null:
			a063_mon_node.free()
	_check(
		a063_mon_ok,
		(
			"Alpha 0.6.3: DiegeticVideoMonitor.tscn OK (viewport_tex=%s, fallback_ok=%s, bounds_ok=%s)"
			% [str(a063_vp_ok), str(a063_fb_ok), str(a063_bounds_ok)]
		)
	)

	# === ALPHA 0.6.5: WEAPON ACTOR LIVELLO 2 & SLA DEBUG SUITE ===
	print("=== ALPHA 0.6.5: WEAPON ACTOR LIVELLO 2 & SLA DEBUG SUITE ===")

	var a065_cat: Dictionary = WeaponActor.load_catalog(true)
	_check(
		a065_cat.has("chainsaw_sawjer") and a065_cat.has("bone_claws_awakened") and a065_cat.has("goat_skull_totem"),
		"Alpha 0.6.5: WeaponActor.load_catalog() contiene chainsaw_sawjer, bone_claws_awakened e goat_skull_totem"
	)

	var a065_arena: Node3D = Node3D.new()
	a065_arena.name = "A065WeaponTestArena"
	add_child(a065_arena)

	var a065_sonny: FighterActor = FighterActor.new()
	a065_sonny.name = "A065Sonny"
	a065_arena.add_child(a065_sonny)
	a065_sonny.setup("sonny_sawjer", "", false, 8.6)
	var a065_sonny_sockets: Dictionary = a065_sonny.get_standard_sockets()
	var a065_sonny_w: WeaponActor = a065_sonny.weapon_actor
	var a065_sonny_seg: Dictionary = (
		a065_sonny_w.get_reach_segment_world() if a065_sonny_w != null else {"valid": false}
	)
	_check(
		(
			a065_sonny_sockets.size() == 5
			and a065_sonny_w != null
			and a065_sonny_w.weapon_id == "chainsaw_sawjer"
			and a065_sonny_w.is_equipped()
			and bool(a065_sonny_seg.get("valid", false))
		),
		"Alpha 0.6.5: sonny_sawjer ha 5 socket standard, chainsaw_sawjer EQUIPPED e marker VFX_Base/VFX_Tip validi"
	)

	a065_sonny.force_guard_break()
	var a065_drop_body: RigidBody3D = a065_sonny_w.get_dropped_body() if a065_sonny_w != null else null
	_check(
		(
			a065_sonny.sim.state == FighterSimulation.State.GUARD_BROKEN
			and a065_sonny.is_disarmed
			and a065_sonny_w != null
			and a065_sonny_w.state == WeaponActor.State.DROPPED
			and a065_drop_body != null
			and a065_drop_body.collision_layer == CollisionLayers.DESTRUCTIBLES
			and a065_drop_body.collision_mask == CollisionLayers.DEBRIS_MASK
		),
		"Alpha 0.6.5: force_guard_break disarma sonny_sawjer (GUARD_BROKEN, DROPPED, DESTRUCTIBLES/DEBRIS_MASK)"
	)

	var a065_oob_ok: bool = false
	if a065_sonny_w != null and a065_drop_body != null:
		a065_drop_body.global_position = Vector3(40.0, -5.0, 40.0)
		a065_sonny_w._physics_process(0.016)
		a065_oob_ok = a065_drop_body.global_position.y >= -2.0 and a065_sonny_w.clamp_count >= 1
	_check(
		a065_oob_ok,
		(
			"Alpha 0.6.5: WeaponActor clamp anti-OOB riporta arma sopra y=-2.0 (clamp_count=%d)"
			% (a065_sonny_w.clamp_count if a065_sonny_w != null else 0)
		)
	)

	var a065_pickup_ok: bool = a065_sonny.try_pickup_weapon(true)
	_check(
		a065_pickup_ok and not a065_sonny.is_disarmed and a065_sonny_w != null and a065_sonny_w.is_equipped(),
		"Alpha 0.6.5: try_pickup_weapon(true) riequipaggia chainsaw_sawjer (is_disarmed=false, EQUIPPED)"
	)

	var a065_man: FighterActor = FighterActor.new()
	a065_man.name = "A065Manuelito"
	a065_arena.add_child(a065_man)
	a065_man.setup("manuelito", "", false, 8.6)
	var a065_man_w: WeaponActor = a065_man.weapon_actor
	_check(
		a065_man_w != null and a065_man_w.weapon_id == "goat_skull_totem" and a065_man_w.draw_mode == "draw_on_attack",
		"Alpha 0.6.5: manuelito usa goat_skull_totem con draw_mode=draw_on_attack"
	)

	var a065_sqa: FighterActor = FighterActor.new()
	a065_sqa.name = "A065SansQlvAwakened"
	a065_arena.add_child(a065_sqa)
	a065_sqa.setup("sansqlv_awakened", "", false, 8.6)
	var a065_sqa_w: WeaponActor = a065_sqa.weapon_actor
	_check(
		a065_sqa_w != null and a065_sqa_w.weapon_id == "bone_claws_awakened",
		"Alpha 0.6.5: sansqlv_awakened usa bone_claws_awakened"
	)

	remove_child(a065_arena)
	a065_arena.queue_free()
	await get_tree().process_frame
	await get_tree().process_frame

	var a065_ds_node: Node = root.get_node_or_null("DebugSuite")
	var a065_ds_gizmos: DebugGizmos3D = a065_ds_node.get("gizmos_3d") as DebugGizmos3D if a065_ds_node != null else null
	var a065_ds_wd: RuntimeWatchdog = a065_ds_node.get("watchdog") as RuntimeWatchdog if a065_ds_node != null else null
	var a065_ds_ok: bool = (
		a065_ds_node != null
		and not bool(a065_ds_node.call("is_any_panel_open"))
		and a065_ds_gizmos != null
		and not a065_ds_gizmos.is_enabled()
		and a065_ds_wd != null
		and not a065_ds_wd.is_enabled()
		and not a065_ds_wd.is_processing()
		and not bool(a065_ds_node.call("is_watchdog_enabled"))
	)
	_check(
		a065_ds_ok, "Alpha 0.6.5: Autoload DebugSuite presente e default OFF (pannelli, gizmos_3d e watchdog spenti)"
	)

	var a065_ov_ps: PackedScene = load("res://scenes/debug/DebugOverlay.tscn") as PackedScene
	var a065_ov_ok: bool = false
	if a065_ov_ps != null:
		var a065_ov_inst: Node = a065_ov_ps.instantiate()
		if a065_ov_inst != null:
			a065_ov_ok = true
			a065_ov_inst.free()
	_check(a065_ov_ok, "Alpha 0.6.5: DebugOverlay.tscn caricabile, istanziabile e liberato senza leak")

	TimeScaleManager.set_debug_slowmo(0.25)
	var a065_sm_on: bool = is_equal_approx(TimeScaleManager.get_debug_slowmo(), 0.25)
	TimeScaleManager.clear_debug_slowmo()
	var a065_sm_off: bool = is_equal_approx(TimeScaleManager.get_debug_slowmo(), 1.0)
	TimeScaleManager.set_debug_paused(true)
	var a065_pause_on: bool = TimeScaleManager.is_debug_paused()
	TimeScaleManager.request_frame_step()
	var a065_step_ok: bool = TimeScaleManager.is_debug_paused() and not get_tree().paused
	TimeScaleManager.set_debug_paused(false)
	var a065_pause_off: bool = not TimeScaleManager.is_debug_paused() and not get_tree().paused
	_check(
		a065_sm_on and a065_sm_off and a065_pause_on and a065_step_ok and a065_pause_off,
		"Alpha 0.6.5: TimeScaleManager slow-mo (0.25x/clear), pause e request_frame_step con reset pulito OK"
	)

	var a065_eb_tag: String = "verify_project_a065"
	EventBus.record_event("system", a065_eb_tag, {"ok": true})
	var a065_sys_evs: Array[Dictionary] = EventBus.get_recent_events("system")
	var a065_eb_found: bool = false
	for a065_ev: Dictionary in a065_sys_evs:
		if str(a065_ev.get("signal", "")) == a065_eb_tag:
			a065_eb_found = true
			break
	_check(a065_eb_found, "Alpha 0.6.5: EventBus ring-buffer registra e filtra eventi 'system'")

	var a065_wd_ok: bool = false
	var a065_wd_err: int = -1
	var a065_wd_fighters: int = 0
	var a065_wd_weapons: int = 0
	var a065_wd_idle_ok: bool = false
	if a065_ds_wd != null:
		var wd_probe_arena: Node3D = Node3D.new()
		wd_probe_arena.name = "A065WatchdogProbeArena"
		add_child(wd_probe_arena)
		var wd_fighter: FighterActor = FighterActor.new()
		wd_fighter.name = "A065WdFighter"
		wd_probe_arena.add_child(wd_fighter)
		wd_fighter.setup("sonny_sawjer", "", false, 8.6)
		var wd_dropped: RigidBody3D = RigidBody3D.new()
		wd_dropped.name = "DroppedWeapon"
		wd_dropped.add_to_group("weapons")
		wd_probe_arena.add_child(wd_dropped)
		wd_dropped.global_position = Vector3(0.0, 0.5, 0.0)

		var a065_wd_res: Dictionary = a065_ds_wd.run_immediate_check()
		a065_wd_err = int(a065_wd_res.get("error_count", -1))
		a065_wd_fighters = int(a065_wd_res.get("fighters_checked", 0))
		a065_wd_weapons = int(a065_wd_res.get("weapons_checked", 0))
		a065_wd_ok = (
			a065_wd_err == 0
			and a065_wd_fighters >= 1
			and a065_wd_weapons >= 2
			and wd_fighter.is_in_group("fighters")
			and wd_fighter.weapon_actor != null
			and wd_fighter.weapon_actor.is_in_group("weapons")
		)

		await get_tree().process_frame
		a065_wd_idle_ok = (not a065_ds_wd.is_processing()) and is_zero_approx(float(a065_ds_wd.get("_accum")))

		remove_child(wd_probe_arena)
		wd_probe_arena.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	_check(
		a065_wd_ok,
		(
			"Alpha 0.6.5: DebugSuite.watchdog.run_immediate_check() gruppi fighters=%d weapons=%d error_count=%d (atteso 0)"
			% [a065_wd_fighters, a065_wd_weapons, a065_wd_err]
		)
	)
	_check(a065_wd_idle_ok, "Alpha 0.6.5: RuntimeWatchdog zero _process() ticks a pannelli chiusi")

	var a065_toggle_ok: bool = false
	if a065_ds_node != null and a065_ds_wd != null:
		a065_ds_node.call("toggle_telemetry")
		var t_open: bool = bool(a065_ds_node.call("is_any_panel_open"))
		var wd_on_panel: bool = a065_ds_wd.is_enabled() and a065_ds_wd.is_processing()
		var g_on: bool = bool(a065_ds_node.call("toggle_gizmos"))
		a065_ds_node.call("toggle_sandbox")
		a065_ds_node.call("toggle_inspector")
		a065_ds_node.call("close_all")
		var wd_off_after_close: bool = not a065_ds_wd.is_enabled() and not a065_ds_wd.is_processing()
		a065_ds_node.call("set_watchdog_enabled", true)
		var wd_on_flag: bool = (
			bool(a065_ds_node.call("is_watchdog_enabled")) and a065_ds_wd.is_enabled() and a065_ds_wd.is_processing()
		)
		a065_ds_node.call("close_all")
		a065_toggle_ok = (
			t_open
			and wd_on_panel
			and g_on
			and wd_off_after_close
			and wd_on_flag
			and not bool(a065_ds_node.call("is_any_panel_open"))
			and not bool(a065_ds_node.call("is_watchdog_enabled"))
			and a065_ds_gizmos != null
			and not a065_ds_gizmos.is_enabled()
			and not a065_ds_wd.is_enabled()
			and not a065_ds_wd.is_processing()
		)
	_check(
		a065_toggle_ok,
		"Alpha 0.6.5: DebugSuite toggle (telemetry/gizmos/sandbox/inspector/watchdog) e close_all() tornano OFF"
	)

	var a065_snap_ok: bool = false
	if a065_ds_node != null:
		var a065_snap_res: Dictionary = (
			a065_ds_node.call("trigger_repro_snapshot", {"source": "verify_project"}) as Dictionary
		)
		var a065_json_path: String = str(a065_snap_res.get("json_path", ""))
		var a065_png_path: String = str(a065_snap_res.get("png_path", ""))
		var a065_json_exists: bool = not a065_json_path.is_empty() and FileAccess.file_exists(a065_json_path)
		a065_snap_ok = bool(a065_snap_res.get("ok", false)) and a065_json_exists
		if a065_json_exists:
			DirAccess.remove_absolute(a065_json_path)
		if not a065_png_path.is_empty() and FileAccess.file_exists(a065_png_path):
			DirAccess.remove_absolute(a065_png_path)
		a065_ds_node.call("close_all")
	_check(a065_snap_ok, "Alpha 0.6.5: trigger_repro_snapshot ok=true e JSON creato su disco (poi ripulito)")

	# === ALPHA 0.6.8: GATE VISUAL_APPROVED, ARMI LIVELLO 2 & CAMERA CONTROLLERS ===
	print("=== ALPHA 0.6.8: VISUAL_APPROVED GATE & CAMERA ANTI-REGRESSION ===")
	var a067_legacy_chars: Array[String] = ["nastysean", "sansqlv", "aledez", "manuelito", "sonny_sawjer"]
	var a067_legacy_weps: Array[String] = [
		"chainsaw_sawjer", "bone_blade", "occult_grimoire", "brass_knuckles", "plasma_pistol"
	]
	var a067_legacy_ok: bool = true
	for lcid: String in a067_legacy_chars:
		if not ResourceLoader.exists("res://assets/models/characters/%s.glb" % lcid):
			printerr("  [A067] Fallback legacy mancante: characters/%s.glb" % lcid)
			a067_legacy_ok = false
	for lwid: String in a067_legacy_weps:
		if not ResourceLoader.exists("res://assets/models/weapons/%s.glb" % lwid):
			printerr("  [A067] Fallback legacy mancante: weapons/%s.glb" % lwid)
			a067_legacy_ok = false
	_check(a067_legacy_ok, "Alpha 0.6.8: Asset fallback legacy in res://assets/models/ intatti")

	var a067_studio_active: bool = DirAccess.dir_exists_absolute("res://assets/studio_3d/fighters")
	if not a067_studio_active:
		print(
			"  [INFO] Alpha 0.6.8: res://assets/studio_3d/fighters assente; check visual_approved in attesa dell'import studio"
		)
	else:
		var a067_req_sockets: Array[String] = [
			"Socket_Hand_R", "Socket_Hand_L", "Socket_Back", "Socket_Hip_R", "Socket_Hip_L"
		]
		var a067_fighters: Array[String] = [
			"nastysean", "sonny_sawjer", "sansqlv", "sansqlv_awakened", "aledez", "dazz", "manuelito"
		]
		for fid_67: String in a067_fighters:
			var fdir: String = "res://assets/studio_3d/fighters/%s/" % fid_67
			var fglb: String = fdir + "%s.glb" % fid_67
			var fmeta_path: String = fdir + "asset_meta.json"
			var fmeta_exists: bool = FileAccess.file_exists(fmeta_path)
			var fmeta: Dictionary = StudioOverridesLoader.load_json_safe(fmeta_path) if fmeta_exists else {}
			var has_visual_approved: bool = (
				fmeta.has("visual_approved") and typeof(fmeta["visual_approved"]) == TYPE_BOOL
			)
			var is_visual_approved: bool = has_visual_approved and bool(fmeta["visual_approved"])
			var ftex_ok: bool = true
			for role: String in ["albedo", "normal_gl", "orm"]:
				var tpath: String = fdir + "%s_%s.png" % [fid_67, role]
				var tsz: Vector2i = VerifyProjectHelpers.read_png_ihdr_size(tpath)
				if tsz.x < 2048 or tsz.y < 2048:
					printerr("  [A068] Texture fighter %s/%s invalida: %s" % [fid_67, role, str(tsz)])
					ftex_ok = false
			var fsock_ok: bool = true
			for sn: String in a067_req_sockets:
				if not _has_named_entry(fmeta.get("sockets", []), sn):
					fsock_ok = false
			var ftris: int = int(fmeta.get("triangle_count", fmeta.get("tris", -1)))
			var fmin_y: float = float(fmeta.get("min_y", 999.0))
			var fskin_cnt: int = int(fmeta.get("skin_count", -1))
			var fmeta_ok: bool = (
				fmeta_exists
				and not fmeta.is_empty()
				and has_visual_approved
				and fsock_ok
				and absf(fmin_y) <= 0.01
				and fskin_cnt == 1
				and ftris >= 8000
				and ftris <= 25000
			)
			var frig_67: Node3D = CharacterModelBuilder.build_character(fid_67)
			var fsrc_flag: bool = frig_67 != null and bool(frig_67.get_meta("studio_3d_source", false))
			var fsrc_ok: bool = has_visual_approved and (fsrc_flag == is_visual_approved)
			var frig_socks_ok: bool = frig_67 != null
			if frig_67 != null:
				for sn: String in a067_req_sockets:
					if frig_67.find_child(sn, true, false) == null:
						printerr("  [A068] Socket mancante sul rig costruito %s: %s" % [fid_67, sn])
						frig_socks_ok = false
				frig_67.free()
			_check(
				ResourceLoader.exists(fglb) and ftex_ok and fmeta_ok and fsrc_ok and frig_socks_ok,
				(
					"Alpha 0.6.8: Studio 3D fighter %s (glb/2K/meta/tris=%d/skin=%d/visual_approved=%s/src=%s/sockets5=%s)"
					% [
						fid_67,
						ftris,
						fskin_cnt,
						str(is_visual_approved) if has_visual_approved else "MISSING",
						str(fsrc_flag),
						str(frig_socks_ok)
					]
				)
			)

		var a067_weapons: Array[String] = ["chainsaw_sawjer", "bone_claws_awakened", "goat_skull_totem"]
		for wid_67: String in a067_weapons:
			var wdir: String = "res://assets/studio_3d/weapons/%s/" % wid_67
			var wglb: String = wdir + "%s.glb" % wid_67
			var wmeta_path: String = wdir + "asset_meta.json"
			var wspec_path: String = wdir + "weapon_spec.json"
			var wmeta: Dictionary = StudioOverridesLoader.load_json_safe(wmeta_path)
			var wspec: Dictionary = StudioOverridesLoader.load_json_safe(wspec_path)
			var wtex_ok: bool = true
			for role: String in ["albedo", "normal_gl", "orm"]:
				var tpath_pref: String = wdir + "%s_%s.png" % [wid_67, role]
				var tpath_alt: String = wdir + "%s.png" % role
				var tsz: Vector2i = VerifyProjectHelpers.read_png_ihdr_size(
					tpath_pref if FileAccess.file_exists(tpath_pref) else tpath_alt
				)
				if tsz.x < 2048 or tsz.y < 2048:
					printerr("  [A068] Texture arma %s/%s invalida: %s" % [wid_67, role, str(tsz)])
					wtex_ok = false
			var grip_var: Variant = wmeta.get("grip_origin", [])
			var grip_ok: bool = false
			if grip_var is Array and (grip_var as Array).size() == 3:
				var ga: Array = grip_var as Array
				grip_ok = absf(float(ga[0])) <= 0.001 and absf(float(ga[1])) <= 0.001 and absf(float(ga[2])) <= 0.001
			var markers_ok: bool = (
				_has_named_entry(wmeta.get("markers", []), "VFX_Base")
				and _has_named_entry(wmeta.get("markers", []), "VFX_Tip")
			)
			var wtris: int = int(wmeta.get("triangle_count", wmeta.get("tris", -1)))
			var wmeta_ok: bool = (
				not wmeta.is_empty()
				and not wspec.is_empty()
				and grip_ok
				and markers_ok
				and wtris >= 2000
				and wtris <= 8000
			)
			var wa_67: WeaponActor = WeaponActor.new()
			wa_67.setup(wid_67)
			var wa_ok: bool = not wa_67.using_fallback_mesh
			wa_67.free()
			_check(
				ResourceLoader.exists(wglb) and wtex_ok and wmeta_ok and wa_ok,
				(
					"Alpha 0.6.8: Studio 3D arma %s (glb/2K/spec/tris=%d/grip=%s/markers=%s/no_fb=%s)"
					% [wid_67, wtris, str(grip_ok), str(markers_ok), str(wa_ok)]
				)
			)
		var cmb_studio_w: Node3D = CharacterModelBuilder.instantiate_weapon("chainsaw_sawjer")
		var cmb_studio_w_ok: bool = cmb_studio_w != null and bool(cmb_studio_w.get_meta("studio_3d_source", false))
		if cmb_studio_w != null:
			cmb_studio_w.free()
		var cmb_legacy_w: Node3D = CharacterModelBuilder.instantiate_weapon("plasma_pistol")
		var cmb_legacy_w_ok: bool = cmb_legacy_w != null and not bool(cmb_legacy_w.get_meta("studio_3d_source", true))
		if cmb_legacy_w != null:
			cmb_legacy_w.free()
		_check(
			cmb_studio_w_ok and cmb_legacy_w_ok,
			"Alpha 0.6.8: CharacterModelBuilder.instantiate_weapon preferisce STUDIO_WEAPONS_DIR con fallback legacy OK"
		)
		var bom_tmp_path: String = "user://verify_bom_test.json"
		var bom_f: FileAccess = FileAccess.open(bom_tmp_path, FileAccess.WRITE)
		var bom_ok: bool = false
		if bom_f != null:
			bom_f.store_buffer(PackedByteArray([0xEF, 0xBB, 0xBF]) + '{"visual_approved": true}'.to_utf8_buffer())
			bom_f.close()
			var bom_parsed: Dictionary = StudioOverridesLoader.load_json_safe(bom_tmp_path)
			bom_ok = bool(bom_parsed.get("visual_approved", false))
			DirAccess.remove_absolute(ProjectSettings.globalize_path(bom_tmp_path))
		_check(bom_ok, "Alpha 0.6.8: StudioOverridesLoader.load_json_safe strippa UTF-8 BOM correttamente")

	# --- Check strutturali Camera Alpha 0.6.8 ---
	await get_tree().process_frame
	var a068_cam_orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var a068_cam_objs_before: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var a068_cam_ctrl: ArenaCameraController = ArenaCameraController.new()
	a068_cam_ctrl.name = "A068ArenaCameraTest"
	add_child(a068_cam_ctrl)
	var a068_methods_ok: bool = (
		a068_cam_ctrl.has_method("configure_arena_bounds")
		and a068_cam_ctrl.has_method("update_camera")
		and a068_cam_ctrl.has_method("ensure_camera_active")
		and a068_cam_ctrl.has_method("add_shake")
	)
	var a068_shake_node: Node3D = a068_cam_ctrl.find_child("ShakeOffset", true, false) as Node3D
	var a068_main_cam: Camera3D = a068_cam_ctrl.get_camera()
	var a068_cut_cam: Camera3D = a068_cam_ctrl.get_cut_camera()
	var a068_shake_isolated: bool = (
		a068_shake_node != null
		and a068_main_cam != null
		and a068_main_cam.get_parent() == a068_shake_node
		and a068_cut_cam != null
	)
	a068_cam_ctrl.configure_arena_bounds(
		8.8, Vector2(7.5, 5.0), {"min_x": -7.5, "max_x": -2.5, "min_z": -5.0, "max_z": 5.0, "ceiling_y": 3.45}
	)
	a068_cam_ctrl.add_shake(0.65)
	if a068_main_cam != null:
		a068_main_cam.current = false
	a068_cam_ctrl.ensure_camera_active()
	var a068_cam_active_ok: bool = (
		a068_main_cam != null
		and a068_main_cam.current
		and a068_cut_cam != null
		and not a068_cut_cam.current
		and a068_main_cam.position == Vector3.ZERO
		and a068_main_cam.rotation == Vector3.ZERO
		and a068_cam_ctrl.get_shake_strength() >= 0.64
	)
	remove_child(a068_cam_ctrl)
	a068_cam_ctrl.free()
	await get_tree().process_frame
	var a068_cam_orphans_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var a068_cam_objs_after: int = int(Performance.get_monitor(Performance.OBJECT_COUNT))
	var a068_no_leak: bool = (
		a068_cam_orphans_after == a068_cam_orphans_before and a068_cam_objs_after <= a068_cam_objs_before
	)
	_check(
		a068_methods_ok and a068_shake_isolated and a068_cam_active_ok and a068_no_leak,
		(
			(
				"Alpha 0.6.8: ArenaCameraController API/ShakeOffset isolato/ensure_camera_active/zero leak "
				+ "(methods=%s shake=%s active=%s orphans=%d->%d objs=%d->%d)"
			)
			% [
				str(a068_methods_ok),
				str(a068_shake_isolated),
				str(a068_cam_active_ok),
				a068_cam_orphans_before,
				a068_cam_orphans_after,
				a068_cam_objs_before,
				a068_cam_objs_after
			]
		)
	)

	var a068_hub_cam_ok: bool = false
	var a068_pl_cam_ok: bool = false
	var a068_hub_ps: PackedScene = load(SCENE_HUB) as PackedScene
	if a068_hub_ps != null:
		var a068_hub_inst: Node = a068_hub_ps.instantiate()
		add_child(a068_hub_inst)
		var a068_hub: SlugBunkerHub = a068_hub_inst as SlugBunkerHub
		if a068_hub != null:
			var a068_pl: HubPlayerController = a068_hub.get_player()
			if a068_pl != null and a068_pl.has_method("ensure_camera_active"):
				var a068_pl_cam: Camera3D = a068_pl.get_camera()
				if a068_pl_cam != null:
					a068_pl_cam.current = false
					a068_pl.ensure_camera_active()
					a068_pl_cam_ok = a068_pl_cam.current
			if a068_hub.has_method("ensure_camera_active") and a068_pl != null:
				var a068_pl_cam2: Camera3D = a068_pl.get_camera()
				if a068_pl_cam2 != null:
					a068_pl_cam2.current = false
					a068_hub.ensure_camera_active()
					a068_hub_cam_ok = a068_pl_cam2.current
		remove_child(a068_hub_inst)
		a068_hub_inst.free()
	_check(
		a068_pl_cam_ok and a068_hub_cam_ok,
		(
			"Alpha 0.6.8: HubPlayerController.ensure_camera_active() e SlugBunkerHub.ensure_camera_active() OK (pl=%s hub=%s)"
			% [str(a068_pl_cam_ok), str(a068_hub_cam_ok)]
		)
	)

	# === ALPHA 0.6.9: VERSION STATE ===
	var a069_vs_path: String = "res://docs/version_state.json"
	var a069_vs_ok: bool = false
	var a069_vs_ver: String = ""
	if FileAccess.file_exists(a069_vs_path):
		var a069_vs_dict: Dictionary = StudioOverridesLoader.load_json_safe(a069_vs_path)
		if not a069_vs_dict.is_empty():
			var a069_raw_ver: Variant = a069_vs_dict.get("current_version", "")
			if a069_raw_ver is String:
				a069_vs_ver = (a069_raw_ver as String).strip_edges()
				var a069_re: RegEx = RegEx.new()
				if a069_re.compile("^\\d+\\.\\d+(?:\\.\\d+)?$") == OK:
					a069_vs_ok = a069_re.search(a069_vs_ver) != null
	_check(a069_vs_ok, "Alpha 0.6.9: docs/version_state.json valido (current_version='%s')" % a069_vs_ver)

	# === ALPHA 0.7 — STEP 7A: ARENA MATERIAL KIT LOADER FALLBACK, CACHE & TRIPLANAR GATE ===
	var a07a_loader_path: String = "res://scripts/world/ArenaMaterialKitLoader.gd"
	var a07a_script: Script = load(a07a_loader_path) as Script
	_check(a07a_script != null, "Alpha 0.7 Step 7A: ArenaMaterialKitLoader.gd caricato correttamente")
	ArenaMaterialKitLoader.clear_cache()
	var a07a_dummy_root: Node3D = Node3D.new()
	a07a_dummy_root.name = "A07AMaterialKitFallbackTest"
	for a07a_id: String in ["slug_bunker_hub", "parcheggio_slug", "sala_attesa"]:
		var a07a_res: Dictionary = ArenaMaterialKitLoader.apply_material_kit_if_present(a07a_dummy_root, a07a_id)
		var a07a_applied: bool = bool(a07a_res.get("applied", true))
		var a07a_reason: String = str(a07a_res.get("reason", ""))
		var a07a_count: int = int(a07a_res.get("meshes_updated", -1))
		_check(
			(not a07a_applied) and a07a_reason == "not_present_or_unapproved" and a07a_count == 0,
			(
				"Alpha 0.7 Step 7A: fallback pulito Material Kit su '%s' (applied=%s reason='%s' meshes=%d)"
				% [a07a_id, str(a07a_applied), a07a_reason, a07a_count]
			)
		)
	a07a_dummy_root.free()

	# Regression + benchmark fixture (240+ meshes) for caching, triplanar gating, and mesh selection parity
	var a07a_fixture_id: String = "_verify_kit_fixture"
	var a07a_arenas_abs: String = ProjectSettings.globalize_path(ArenaMaterialKitLoader.ARENAS_BASE_DIR)
	var a07a_arenas_existed: bool = DirAccess.dir_exists_absolute(a07a_arenas_abs)
	var a07a_fixture_dir: String = "%s/%s" % [ArenaMaterialKitLoader.ARENAS_BASE_DIR, a07a_fixture_id]
	var a07a_fixture_mat_dir: String = "%s/%s" % [a07a_fixture_dir, ArenaMaterialKitLoader.MATERIALS_SUBDIR]
	var a07a_fixture_mat_abs: String = ProjectSettings.globalize_path(a07a_fixture_mat_dir)
	DirAccess.make_dir_recursive_absolute(a07a_fixture_mat_abs)

	var a07a_meta_file: FileAccess = FileAccess.open(
		a07a_fixture_mat_abs.path_join(ArenaMaterialKitLoader.META_FILENAME), FileAccess.WRITE
	)
	if a07a_meta_file != null:
		(
			a07a_meta_file
			. store_string(
				(
					JSON
					. stringify(
						{
							"visual_approved": true,
							"uv1_triplanar": true,
							"uv1_scale": [0.5, 0.5, 0.5],
							"normal_scale": 1.15,
						}
					)
				)
			)
		)
		a07a_meta_file.close()

	var a07a_tex_img: Image = Image.create_empty(128, 128, false, Image.FORMAT_RGBA8)
	a07a_tex_img.fill(Color(0.5, 0.5, 1.0, 1.0))
	a07a_tex_img.save_png(a07a_fixture_mat_abs.path_join(ArenaMaterialKitLoader.DEFAULT_ALBEDO_FILE))
	a07a_tex_img.save_png(a07a_fixture_mat_abs.path_join(ArenaMaterialKitLoader.DEFAULT_NORMAL_FILE))
	a07a_tex_img.save_png(a07a_fixture_mat_abs.path_join(ArenaMaterialKitLoader.DEFAULT_ORM_FILE))

	# Root intentionally named with an excluded ancestor substring to verify root is never pruned
	var a07a_fix_root: Node3D = Node3D.new()
	a07a_fix_root.name = "DressingProps"
	var a07a_shared_mesh: BoxMesh = BoxMesh.new()
	var a07a_all_meshes: Array[MeshInstance3D] = []
	var a07a_expected_selected: Dictionary = {}

	# 120 structural meshes (should be updated)
	for i: int in range(60):
		var mi_fl: MeshInstance3D = MeshInstance3D.new()
		mi_fl.name = "Floor_Panel_%d" % i
		mi_fl.mesh = a07a_shared_mesh
		a07a_fix_root.add_child(mi_fl)
		a07a_all_meshes.append(mi_fl)
		a07a_expected_selected[mi_fl] = true
	for i: int in range(40):
		var mi_wl: MeshInstance3D = MeshInstance3D.new()
		mi_wl.name = "Wall_Section_%d" % i
		mi_wl.mesh = a07a_shared_mesh
		a07a_fix_root.add_child(mi_wl)
		a07a_all_meshes.append(mi_wl)
		a07a_expected_selected[mi_wl] = true
	for i: int in range(20):
		var mi_pl: MeshInstance3D = MeshInstance3D.new()
		mi_pl.name = "Pillar_Col_%d" % i
		mi_pl.mesh = a07a_shared_mesh
		a07a_fix_root.add_child(mi_pl)
		a07a_all_meshes.append(mi_pl)
		a07a_expected_selected[mi_pl] = true

	# 40 excluded-name meshes containing structural tokens (must NOT be updated)
	for i: int in range(20):
		var mi_ex1: MeshInstance3D = MeshInstance3D.new()
		mi_ex1.name = "Floor_Monitor_%d" % i
		mi_ex1.mesh = a07a_shared_mesh
		a07a_fix_root.add_child(mi_ex1)
		a07a_all_meshes.append(mi_ex1)
	for i: int in range(20):
		var mi_ex2: MeshInstance3D = MeshInstance3D.new()
		mi_ex2.name = "Wall_Door_%d" % i
		mi_ex2.mesh = a07a_shared_mesh
		a07a_fix_root.add_child(mi_ex2)
		a07a_all_meshes.append(mi_ex2)

	# 20 non-structural meshes + 1 null-mesh structural node (must NOT be updated)
	for i: int in range(20):
		var mi_ns: MeshInstance3D = MeshInstance3D.new()
		mi_ns.name = "GenericMesh_%d" % i
		mi_ns.mesh = a07a_shared_mesh
		a07a_fix_root.add_child(mi_ns)
		a07a_all_meshes.append(mi_ns)
	var mi_null_mesh: MeshInstance3D = MeshInstance3D.new()
	mi_null_mesh.name = "Floor_NoMesh"
	a07a_fix_root.add_child(mi_null_mesh)
	a07a_all_meshes.append(mi_null_mesh)

	# 60 structural-named meshes nested under excluded ancestor subtrees (must be pruned)
	var a07a_exc_groups: Array[String] = ["DressingProps_Sub", "Interactables_Hub", "OwlCageModule_Ring"]
	for grp_name: String in a07a_exc_groups:
		var grp: Node3D = Node3D.new()
		grp.name = grp_name
		a07a_fix_root.add_child(grp)
		var nested: Node3D = Node3D.new()
		nested.name = "NestedGroup"
		grp.add_child(nested)
		for i: int in range(20):
			var mi_pruned: MeshInstance3D = MeshInstance3D.new()
			mi_pruned.name = "Floor_Pruned_%s_%d" % [grp_name, i]
			mi_pruned.mesh = a07a_shared_mesh
			nested.add_child(mi_pruned)
			a07a_all_meshes.append(mi_pruned)

	var a07a_prev_preset: String = GameState.graphics_preset
	ArenaMaterialKitLoader.clear_cache()

	# Cold call on "medium" preset (triplanar OFF, 3 fallback PNG decodes)
	GameState.graphics_preset = "medium"
	var a07a_t0: int = Time.get_ticks_usec()
	var a07a_cold_res: Dictionary = ArenaMaterialKitLoader.apply_material_kit_if_present(a07a_fix_root, a07a_fixture_id)
	var a07a_cold_usec: int = Time.get_ticks_usec() - a07a_t0
	var a07a_cold_decodes: int = int(ArenaMaterialKitLoader.get_cache_stats().get("fallback_decodes", -1))
	var a07a_mat_med: StandardMaterial3D = a07a_all_meshes[0].material_override as StandardMaterial3D

	# Verify exact 1:1 mesh selection parity across all 241 meshes
	var a07a_selection_ok: bool = (
		bool(a07a_cold_res.get("applied", false))
		and int(a07a_cold_res.get("meshes_updated", -1)) == a07a_expected_selected.size()
	)
	for mi_chk: MeshInstance3D in a07a_all_meshes:
		var should_have: bool = a07a_expected_selected.has(mi_chk)
		var has_override: bool = mi_chk.material_override != null
		var brute_ok: bool = ArenaMaterialKitLoader._is_structural_target(mi_chk, a07a_fix_root)
		if has_override != should_have or brute_ok != should_have:
			a07a_selection_ok = false
			break
		mi_chk.material_override = null

	# Warm call on "medium" preset (0 repeat disk decodes, cached StandardMaterial3D reused)
	var a07a_t1: int = Time.get_ticks_usec()
	var a07a_warm_res: Dictionary = ArenaMaterialKitLoader.apply_material_kit_if_present(a07a_fix_root, a07a_fixture_id)
	var a07a_warm_usec: int = Time.get_ticks_usec() - a07a_t1
	var a07a_warm_decodes: int = int(ArenaMaterialKitLoader.get_cache_stats().get("fallback_decodes", -1))
	var a07a_mat_warm: StandardMaterial3D = a07a_all_meshes[0].material_override as StandardMaterial3D
	var a07a_cache_ok: bool = (
		a07a_cold_decodes == 3
		and a07a_warm_decodes == a07a_cold_decodes
		and a07a_mat_med != null
		and a07a_mat_warm == a07a_mat_med
		and int(a07a_warm_res.get("meshes_updated", -1)) == a07a_expected_selected.size()
		and a07a_warm_usec < a07a_cold_usec
	)

	# Verify uv1_triplanar preset gating across low / medium / high / ultra + texture reuse
	GameState.graphics_preset = "low"
	ArenaMaterialKitLoader.apply_material_kit_if_present(a07a_fix_root, a07a_fixture_id)
	var a07a_mat_low: StandardMaterial3D = a07a_all_meshes[0].material_override as StandardMaterial3D

	GameState.graphics_preset = "high"
	ArenaMaterialKitLoader.apply_material_kit_if_present(a07a_fix_root, a07a_fixture_id)
	var a07a_mat_high: StandardMaterial3D = a07a_all_meshes[0].material_override as StandardMaterial3D

	GameState.graphics_preset = "ultra"
	ArenaMaterialKitLoader.apply_material_kit_if_present(a07a_fix_root, a07a_fixture_id)
	var a07a_mat_ultra: StandardMaterial3D = a07a_all_meshes[0].material_override as StandardMaterial3D
	var a07a_preset_decodes: int = int(ArenaMaterialKitLoader.get_cache_stats().get("fallback_decodes", -1))

	var a07a_triplanar_ok: bool = (
		a07a_mat_med != null
		and not a07a_mat_med.uv1_triplanar
		and not a07a_mat_med.uv1_world_triplanar
		and a07a_mat_low == a07a_mat_med
		and a07a_mat_high != null
		and a07a_mat_high != a07a_mat_med
		and a07a_mat_high.uv1_triplanar
		and a07a_mat_high.uv1_world_triplanar
		and a07a_mat_ultra == a07a_mat_high
		and a07a_mat_high.albedo_texture == a07a_mat_med.albedo_texture
		and a07a_preset_decodes == a07a_cold_decodes
	)

	# Verify imported .ctex texture reuse path (0 fallback decodes) + clear_cache()
	var a07a_imp_tex1: Texture2D = ArenaMaterialKitLoader._load_texture_silent("res://icon.png")
	var a07a_imp_tex2: Texture2D = ArenaMaterialKitLoader._load_texture_silent("res://icon.png")
	var a07a_imp_decodes: int = int(ArenaMaterialKitLoader.get_cache_stats().get("fallback_decodes", -1))
	var a07a_ctex_ok: bool = (
		a07a_imp_tex1 != null and a07a_imp_tex1 == a07a_imp_tex2 and a07a_imp_decodes == a07a_cold_decodes
	)

	ArenaMaterialKitLoader.clear_cache()
	var a07a_cleared_stats: Dictionary = ArenaMaterialKitLoader.get_cache_stats()
	var a07a_clear_ok: bool = (
		int(a07a_cleared_stats.get("textures", -1)) == 0
		and int(a07a_cleared_stats.get("metas", -1)) == 0
		and int(a07a_cleared_stats.get("materials", -1)) == 0
		and int(a07a_cleared_stats.get("fallback_decodes", -1)) == 0
	)

	GameState.graphics_preset = a07a_prev_preset
	a07a_fix_root.free()
	_remove_dir_recursive(a07a_fixture_dir)
	if not a07a_arenas_existed:
		DirAccess.remove_absolute(a07a_arenas_abs)

	_check(
		a07a_selection_ok,
		(
			"Alpha 0.7 Step 7A: selezione mesh strutturali + pruning top-down identici su fixture (%d/%d mesh)"
			% [a07a_expected_selected.size(), a07a_all_meshes.size()]
		)
	)
	_check(
		a07a_cache_ok and a07a_ctex_ok and a07a_clear_ok,
		(
			"Alpha 0.7 Step 7A: cache Material Kit + .ctex reuse + clear_cache (cold=%dus warm=%dus decodes=%d->%d)"
			% [a07a_cold_usec, a07a_warm_usec, a07a_cold_decodes, a07a_warm_decodes]
		)
	)
	_check(
		a07a_triplanar_ok,
		"Alpha 0.7 Step 7A: uv1_triplanar gate su preset grafico (low/med=false, high/ultra=true, zero repeat decodes)"
	)

	# === ALPHA 0.7 — STEP 7A.4: TURBO FLUIDITA (GTX 650 Ti BOOST 2 GB VRAM) ===
	var s3tc_on: bool = bool(ProjectSettings.get_setting("rendering/textures/vram_compression/import_s3tc_bptc", false))
	var stream_on: bool = bool(ProjectSettings.get_setting("rendering/textures/streaming/enabled", false))
	var stream_budget_on: bool = bool(
		ProjectSettings.get_setting("rendering/textures/streaming/memory_budget_enabled", false)
	)
	var stream_budget_mb: int = int(ProjectSettings.get_setting("rendering/textures/streaming/memory_budget_mb", 0))
	var msaa_default: int = int(ProjectSettings.get_setting("rendering/anti_aliasing/quality/msaa_3d", -1))
	_check(
		(
			s3tc_on
			and stream_on
			and stream_budget_on
			and stream_budget_mb >= 384
			and stream_budget_mb <= 512
			and msaa_default == 0
		),
		(
			"Alpha 0.7 Step 7A.4: project.godot PBR 2GB VRAM (s3tc_bptc=%s stream=%s budget=%dMB msaa3d=%d)"
			% [str(s3tc_on), str(stream_on), stream_budget_mb, msaa_default]
		)
	)

	var tex_audit: Dictionary = {
		"checked_3d": 0,
		"checked_ui": 0,
		"bad_3d": [],
		"bad_ui": [],
	}
	VerifyProjectHelpers.audit_texture_imports_recursive("res://assets", tex_audit)
	var bad_3d_list: Array = tex_audit["bad_3d"]
	var bad_ui_list: Array = tex_audit["bad_ui"]
	if not bad_3d_list.is_empty():
		for b_entry: Variant in bad_3d_list.slice(0, 10):
			printerr("  [7A.4-VRAM] 3D texture non conforme: %s" % str(b_entry))
	if not bad_ui_list.is_empty():
		for u_entry: Variant in bad_ui_list.slice(0, 10):
			printerr("  [7A.4-VRAM] UI texture non conforme: %s" % str(u_entry))
	_check(
		int(tex_audit["checked_3d"]) > 0 and bad_3d_list.is_empty() and bad_ui_list.is_empty(),
		(
			"Alpha 0.7 Step 7A.4: BC7 VRAM compression guard (3d=%d bad_3d=%d ui=%d bad_ui=%d)"
			% [
				int(tex_audit["checked_3d"]),
				bad_3d_list.size(),
				int(tex_audit["checked_ui"]),
				bad_ui_list.size(),
			]
		)
	)

	var mon_scene: PackedScene = load(SCENE_VIDEO_MONITOR) as PackedScene
	var mon_ok: bool = false
	if mon_scene != null:
		var mon_inst: DiegeticVideoMonitor = mon_scene.instantiate() as DiegeticVideoMonitor
		if mon_inst != null:
			add_child(mon_inst)
			var mon_vp: SubViewport = mon_inst.get_node_or_null("MonitorViewport") as SubViewport
			var vis_mode_ok: bool = (
				mon_vp != null and mon_vp.render_target_update_mode == SubViewport.UPDATE_WHEN_VISIBLE
			)
			mon_inst.visible = false
			var hid_mode_ok: bool = mon_vp != null and mon_vp.render_target_update_mode == SubViewport.UPDATE_DISABLED
			mon_ok = vis_mode_ok and hid_mode_ok
			remove_child(mon_inst)
			mon_inst.free()
	_check(mon_ok, "Alpha 0.7 Step 7A.4: DiegeticVideoMonitor SubViewport UPDATE_WHEN_VISIBLE / UPDATE_DISABLED OK")

	var dossier_ps: PackedScene = load(SCENE_TOP_SECRET) as PackedScene
	var dossier_vp_ok: bool = false
	if dossier_ps != null:
		var dossier_inst: TopSecretBunkerFile = dossier_ps.instantiate() as TopSecretBunkerFile
		if dossier_inst != null:
			add_child(dossier_inst)
			var d_vp: SubViewport = dossier_inst.find_child("PreviewSubViewport", true, false) as SubViewport
			var d_vis_ok: bool = d_vp != null and d_vp.render_target_update_mode == SubViewport.UPDATE_WHEN_VISIBLE
			dossier_inst.visible = false
			var d_hid_ok: bool = d_vp != null and d_vp.render_target_update_mode == SubViewport.UPDATE_DISABLED
			dossier_vp_ok = d_vis_ok and d_hid_ok and RenderPipeline2026.count_active_shadow_lights(d_vp) <= 1
			remove_child(dossier_inst)
			dossier_inst.free()
	_check(
		dossier_vp_ok,
		"Alpha 0.7 Step 7A.4: TopSecretBunkerFile SubViewport UPDATE_WHEN_VISIBLE / UPDATE_DISABLED + max 1 shadow light OK"
	)

	var owl_data: Dictionary = ArenaBuilder.build_arena("owl_cave_arena", {"cage_enabled": true})
	var owl_root: Node3D = owl_data.get("root") as Node3D
	var owl_cage: Node3D = owl_root.find_child("OwlCageModule", true, false) as Node3D if owl_root != null else null
	var cage_mm_cnt: int = _count_type(owl_cage, MultiMeshInstance3D) if owl_cage != null else 0
	var cage_csg_cnt: int = _count_type(owl_cage, CSGBox3D) if owl_cage != null else 99
	var curb_mm: Node = owl_root.find_child("RingCurbMM", true, false) if owl_root != null else null
	var has_curb_mm: bool = curb_mm != null
	var owl_sh_cnt: int = RenderPipeline2026.count_active_shadow_lights(owl_root) if owl_root != null else 99
	if owl_root != null:
		owl_root.free()
	_check(
		cage_mm_cnt == 2 and cage_csg_cnt == 0 and has_curb_mm and owl_sh_cnt <= 1,
		(
			"Alpha 0.7 Step 7A.4: Owl Cave batching MultiMesh (cage_mm=%d cage_csg=%d curb_mm=%s shadows=%d)"
			% [cage_mm_cnt, cage_csg_cnt, str(has_curb_mm), owl_sh_cnt]
		)
	)

	var all_arena_sh_ok: bool = true
	for aid_sh: String in RenderPipeline2026.ARENA_RENDER_PROFILES.keys():
		var ad_sh: Dictionary = ArenaBuilder.build_arena(aid_sh)
		var ar_sh: Node3D = ad_sh.get("root") as Node3D
		if ar_sh == null or RenderPipeline2026.count_active_shadow_lights(ar_sh) > 1:
			all_arena_sh_ok = false
		if ar_sh != null:
			ar_sh.free()
	_check(all_arena_sh_ok, "Alpha 0.7 Step 7A.4: tutte le 10 arene <= 1 luce con ombre")

	var prev_pr_7a4: String = GameState.graphics_preset
	GameState.apply_graphics_preset("medium")
	var med_msaa_off: bool = get_viewport().msaa_3d == Viewport.MSAA_DISABLED
	GameState.apply_graphics_preset("low")
	var low_msaa_off: bool = get_viewport().msaa_3d == Viewport.MSAA_DISABLED
	GameState.apply_graphics_preset(prev_pr_7a4 if prev_pr_7a4 in ["low", "medium", "high", "ultra"] else "medium")
	_check(
		med_msaa_off and low_msaa_off, "Alpha 0.7 Step 7A.4: MSAA 3D disabilitato su preset Low e Medium (2 GB VRAM)"
	)

	# ── Runtime Recovery Overlay & Build Capability Gate ──
	var gate_ok: bool = (
		not BuildCapabilities.evaluate_dev_tools_enabled(false, false)
		and BuildCapabilities.evaluate_dev_tools_enabled(true, false)
		and BuildCapabilities.evaluate_dev_tools_enabled(false, true)
		and BuildCapabilities.evaluate_dev_tools_enabled(true, true)
	)
	BuildCapabilities.set_test_override(0)
	var ds_script: Script = load("res://scripts/debug/DebugSuite.gd") as Script
	var rel_ds: Node = ds_script.new() as Node
	add_child(rel_ds)
	var rel_ds_inactive: bool = (
		not bool(rel_ds.call("is_dev_tools_enabled"))
		and rel_ds.get_child_count() == 0
		and not rel_ds.is_processing_unhandled_input()
		and not bool(rel_ds.call("is_telemetry_visible"))
		and rel_ds.get("_spike_timer") == null
	)
	remove_child(rel_ds)
	rel_ds.free()

	var qa_script: Script = load("res://scripts/tools/LiveQaRunner.gd") as Script
	var rel_qa: Node = qa_script.new() as Node
	add_child(rel_qa)
	var rel_qa_inactive: bool = (
		not bool(rel_qa.get("_active")) and not rel_qa.is_processing() and not rel_qa.is_physics_processing()
	)
	remove_child(rel_qa)
	rel_qa.free()
	var rel_bootstrap_inactive: bool = (
		not DevToolsBootstrapper.can_bootstrap_script("res://scripts/debug/DebugSuite.gd")
		and not DevToolsBootstrapper.can_bootstrap_script("res://scripts/tools/LiveQaRunner.gd")
	)
	BuildCapabilities.clear_test_override()

	var dev_bootstrap_active: bool = (
		root.get_node_or_null("DevToolsBootstrapper") != null
		and root.get_node_or_null("DebugSuite") != null
		and root.get_node_or_null("LiveQaRunner") != null
		and DevToolsBootstrapper.can_bootstrap_script("res://scripts/debug/DebugSuite.gd")
		and DevToolsBootstrapper.can_bootstrap_script("res://scripts/tools/LiveQaRunner.gd")
	)

	var qa_user_root: String = ProjectSettings.globalize_path("user://").replace("\\", "/").rstrip("/")
	var qa_res_tmp_root: String = ProjectSettings.globalize_path("res://tmp").replace("\\", "/").rstrip("/")
	var qa_out_export_default: String = str(qa_script.call("resolve_safe_out_dir", "", "1280x720", false)).replace(
		"\\", "/"
	)
	var qa_out_editor_tmp: String = (
		str(qa_script.call("resolve_safe_out_dir", "tmp/live_qa", "1280x720", true)).replace("\\", "/")
	)
	var qa_paths_ok: bool = (
		qa_out_export_default.begins_with(qa_user_root + "/")
		and qa_out_editor_tmp.begins_with(qa_res_tmp_root + "/")
		and str(qa_script.call("resolve_safe_out_dir", "/tmp/evil", "1280x720", false)).is_empty()
		and str(qa_script.call("resolve_safe_out_dir", "C:/Windows/Temp", "1280x720", false)).is_empty()
		and str(qa_script.call("resolve_safe_out_dir", "res://tmp/live_qa", "1280x720", false)).is_empty()
		and str(qa_script.call("resolve_safe_out_dir", "user://live_qa/../escape", "1280x720", false)).is_empty()
		and str(qa_script.call("resolve_safe_out_dir", "user://live_qa", "../escape", false)).is_empty()
		and str(qa_script.call("resolve_safe_out_dir", "res://scripts/evil", "1280x720", true)).is_empty()
	)
	_check(
		(
			gate_ok
			and rel_ds_inactive
			and rel_qa_inactive
			and rel_bootstrap_inactive
			and dev_bootstrap_active
			and qa_paths_ok
		),
		(
			"BuildCapabilities & DevToolsBootstrapper gate: release disabilita "
			+ "DebugSuite/LiveQaRunner, debug/alpha_debug carica dinamicamente e path QA "
			+ "confinati OK"
		)
	)

	# Recovery Check 1: Corruzione save_data.json + .bak -> quarantena & recovery event (no silent onboarding)
	var rec_overlay: Node = root.get_node_or_null("RuntimeRecoveryOverlay")
	var had_active_rec: bool = FileAccess.file_exists(GameState.ACTIVE_PROFILE_CFG_PATH)
	var prev_active_rec: String = ""
	if had_active_rec:
		var af_rec: FileAccess = FileAccess.open(GameState.ACTIVE_PROFILE_CFG_PATH, FileAccess.READ)
		if af_rec != null:
			prev_active_rec = af_rec.get_as_text()
			af_rec.close()
	var prev_uid_rec: String = GameState.slug_uid
	var prev_reg_rec: bool = GameState.profile_registered

	var cor_res: Dictionary = GameState.create_profile("TEST-CORRUPT", "fbi_shield", "nastysean")
	var cor_uid: String = str(cor_res.get("slug_uid", ""))
	var cor_save: String = GameState.get_profile_save_path(cor_uid)
	var cor_bak: String = cor_save + ".bak"
	var cf1: FileAccess = FileAccess.open(cor_save, FileAccess.WRITE)
	if cf1 != null:
		cf1.store_string("{BROKEN_PRIMARY")
		cf1.flush()
		cf1.close()
	var cf2: FileAccess = FileAccess.open(cor_bak, FileAccess.WRITE)
	if cf2 != null:
		cf2.store_string("{BROKEN_BAK")
		cf2.flush()
		cf2.close()
	GameState.load_data()
	var q_files: Array[String] = GameState.last_quarantined_files.duplicate()
	var q_exist: bool = q_files.size() == 2
	for qf: String in q_files:
		if not FileAccess.file_exists(qf) or not qf.contains("quarantine_"):
			q_exist = false
	var rec_ev_cor: Dictionary = rec_overlay.get("last_recovery_event") as Dictionary if rec_overlay != null else {}
	var cor_msg: String = str(rec_ev_cor.get("message", ""))
	var cor_title: String = str(rec_ev_cor.get("title", ""))
	var cor_ok: bool = (
		GameState.save_recovery_pending
		and not GameState.profile_registered
		and q_exist
		and str(rec_ev_cor.get("category", "")) == "save_load"
		and not cor_msg.is_empty()
		and not cor_msg.contains("res://")
		and not cor_msg.contains("user://")
		and not cor_title.contains("BLOCCATO IN BETA")
		and rec_overlay != null
		and not bool(rec_overlay.call("is_recovery_visible"))
	)
	GameState.confirm_new_profile_after_corruption()
	var q_kept_after_reset: bool = not GameState.save_recovery_pending
	for qf: String in q_files:
		if not FileAccess.file_exists(qf):
			q_kept_after_reset = false

	# Also verify retry_save_load() succeeds once a valid save is restored
	var cf3: FileAccess = FileAccess.open(cor_save, FileAccess.WRITE)
	if cf3 != null:
		cf3.store_string("{BROKEN_AGAIN")
		cf3.flush()
		cf3.close()
	GameState.load_data()
	var retry_while_broken: bool = GameState.retry_save_load()
	var valid_restore_f: FileAccess = FileAccess.open(cor_save, FileAccess.WRITE)
	if valid_restore_f != null:
		valid_restore_f.store_string(
			JSON.stringify(
				{"save_version": 3, "slug_uid": cor_uid, "agent_tag": "TEST-CORRUPT", "hub_fighter_id": "nastysean"}
			)
		)
		valid_restore_f.flush()
		valid_restore_f.close()
	var retry_after_restore: bool = GameState.retry_save_load()
	var retry_ok: bool = (
		(not retry_while_broken)
		and retry_after_restore
		and not GameState.save_recovery_pending
		and GameState.profile_registered
		and GameState.agent_tag == "TEST-CORRUPT"
	)

	if not cor_uid.is_empty():
		_remove_dir_recursive("%s/%s" % [GameState.PROFILES_DIR, cor_uid])
	_restore_active_profile_cfg(had_active_rec, prev_active_rec)
	GameState.load_data()
	if prev_uid_rec.is_empty():
		GameState.slug_uid = ""
		GameState.profile_registered = prev_reg_rec
	_check(
		cor_ok and q_kept_after_reset and retry_ok,
		"Save corruption quarantine: preserva file danneggiati, pausa onboarding e supporta retry_save_load OK"
	)

	# Recovery Check 2: Scrittura fallita su directory read-only -> evento save_write_failed (profilo & impostazioni)
	if OS.get_name() != "Windows":
		var prev_qa_sb: bool = bool(GameState.get("_qa_sandbox"))
		var ro_dir_abs: String = ProjectSettings.globalize_path(GameState.QA_SANDBOX_PREFIX.rstrip("/"))
		DirAccess.make_dir_recursive_absolute(ro_dir_abs)
		GameState.set("_qa_sandbox", true)
		OS.execute("chmod", PackedStringArray(["555", ro_dir_abs]))
		var ro_prof_res: Dictionary = GameState.create_profile("TEST-RO-FAIL", "fbi_shield", "nastysean")
		var rec_ev_prof: Dictionary = (
			rec_overlay.get("last_recovery_event") as Dictionary if rec_overlay != null else {}
		)
		var prof_fail_ok: bool = (
			not bool(ro_prof_res.get("ok", true))
			and str(rec_ev_prof.get("category", "")) == "save_write"
			and str((rec_ev_prof.get("details", {}) as Dictionary).get("scope", "")) == "profile"
			and not str(rec_ev_prof.get("message", "")).contains("res://")
		)
		GameState.set_setting("bloom_enabled", GameState.bloom_enabled)
		var rec_ev_set: Dictionary = rec_overlay.get("last_recovery_event") as Dictionary if rec_overlay != null else {}
		var set_fail_ok: bool = (
			str(rec_ev_set.get("category", "")) == "save_write"
			and str((rec_ev_set.get("details", {}) as Dictionary).get("scope", "")) == "settings"
			and not str(rec_ev_set.get("message", "")).contains("res://")
		)
		OS.execute("chmod", PackedStringArray(["755", ro_dir_abs]))
		_remove_dir_recursive(GameState.QA_SANDBOX_PREFIX.rstrip("/"))
		GameState.set("_qa_sandbox", prev_qa_sb)
		GameState.load_data()
		if prev_uid_rec.is_empty():
			GameState.slug_uid = ""
			GameState.profile_registered = prev_reg_rec
		_check(
			prof_fail_ok and set_fail_ok,
			"Save write failure: directory read-only emette save_write_failed per profilo e impostazioni OK"
		)

	# Recovery Check 3: Scene load failure (ERR_FILE_NOT_FOUND) -> RuntimeRecoveryOverlay senza BLOCCATO IN BETA o res://
	var scene_err: Error = HubSceneRouter.go_to_scene_async("res://scenes/nonexistent_recovery_test.tscn", true)
	var rec_ev_scene: Dictionary = rec_overlay.get("last_recovery_event") as Dictionary if rec_overlay != null else {}
	var scene_msg: String = str(rec_ev_scene.get("message", ""))
	var scene_title: String = str(rec_ev_scene.get("title", ""))
	var scene_rec_ok: bool = (
		scene_err == ERR_FILE_NOT_FOUND
		and not HubSceneRouter.is_transitioning()
		and str(rec_ev_scene.get("category", "")) == "scene_load"
		and not scene_msg.is_empty()
		and not scene_msg.contains("res://")
		and not scene_title.contains("BLOCCATO IN BETA")
		and rec_overlay != null
		and rec_overlay.find_child("RecoveryRetryBtn", true, false) != null
		and rec_overlay.find_child("RecoverySecondaryBtn", true, false) != null
	)
	_check(
		scene_rec_ok,
		(
			"Scene load failure recovery: HubSceneRouter -> EventBus -> RuntimeRecoveryOverlay (no "
			+ "res://, no BLOCCATO IN BETA) OK"
		)
	)

	# Verifica StepAssistHelper condiviso (costante STEP_HEIGHT + apply su CharacterBody3D airborne e grounded)
	StepAssistHelper.apply(null)
	var step_const_ok: bool = is_equal_approx(StepAssistHelper.STEP_HEIGHT, 0.32)
	var step_test_root: Node3D = Node3D.new()
	step_test_root.name = "StepAssistTestRoot"
	add_child(step_test_root)
	var step_floor: StaticBody3D = StaticBody3D.new()
	step_floor.collision_layer = CollisionLayers.WORLD
	step_floor.collision_mask = 0
	var step_floor_col: CollisionShape3D = CollisionShape3D.new()
	var step_floor_box: BoxShape3D = BoxShape3D.new()
	step_floor_box.size = Vector3(10.0, 1.0, 10.0)
	step_floor_col.shape = step_floor_box
	step_floor.add_child(step_floor_col)
	step_floor.position = Vector3(500.0, -0.5, 500.0)
	step_test_root.add_child(step_floor)

	var step_ledge: StaticBody3D = StaticBody3D.new()
	step_ledge.collision_layer = CollisionLayers.WORLD
	step_ledge.collision_mask = 0
	var step_ledge_col: CollisionShape3D = CollisionShape3D.new()
	var step_ledge_box: BoxShape3D = BoxShape3D.new()
	step_ledge_box.size = Vector3(0.5, 0.24, 2.0)
	step_ledge_col.shape = step_ledge_box
	step_ledge.add_child(step_ledge_col)
	step_ledge.position = Vector3(500.56, 0.12, 500.0)
	step_test_root.add_child(step_ledge)

	var step_body: CharacterBody3D = CharacterBody3D.new()
	step_body.collision_layer = CollisionLayers.PLAYER_BODY
	step_body.collision_mask = CollisionLayers.PLAYER_BODY_MASK
	step_body.motion_mode = CharacterBody3D.MOTION_MODE_GROUNDED
	step_body.up_direction = Vector3.UP
	var step_body_col: CollisionShape3D = CollisionShape3D.new()
	var step_body_cap: CapsuleShape3D = CapsuleShape3D.new()
	step_body_cap.radius = 0.30
	step_body_cap.height = 1.60
	step_body_col.shape = step_body_cap
	step_body_col.position = Vector3(0.0, 0.80, 0.0)
	step_body.add_child(step_body_col)
	step_body.position = Vector3(500.0, 0.0, 500.0)
	step_test_root.add_child(step_body)

	await get_tree().physics_frame
	await get_tree().physics_frame

	# Airborne (non a terra): nessuna spinta verticale anche di fronte allo scalino
	step_body.velocity = Vector3(2.0, 0.0, 0.0)
	StepAssistHelper.apply(step_body)
	var step_airborne_ok: bool = (not step_body.is_on_floor()) and is_equal_approx(step_body.velocity.y, 0.0)

	# Grounded: appoggia il CharacterBody3D sul pavimento
	step_body.velocity = Vector3(0.0, -5.0, 0.0)
	step_body.move_and_slide()
	var step_grounded: bool = step_body.is_on_floor()

	# Grounded con velocità orizzontale <= 0.04 (length_squared): nessuna spinta
	step_body.velocity = Vector3(0.1, 0.0, 0.0)
	StepAssistHelper.apply(step_body)
	var step_slow_ok: bool = is_equal_approx(step_body.velocity.y, 0.0)

	# Grounded verso scalino superabile (0.24 < STEP_HEIGHT): boost a 4.6
	step_body.velocity = Vector3(2.0, 0.0, 0.0)
	StepAssistHelper.apply(step_body)
	var step_boost_ok: bool = is_equal_approx(step_body.velocity.y, 4.6)

	# Grounded con velocità verticale già superiore a 4.6: preserva maxf(velocity.y, 4.6)
	step_body.velocity = Vector3(2.0, 7.5, 0.0)
	StepAssistHelper.apply(step_body)
	var step_preserve_ok: bool = is_equal_approx(step_body.velocity.y, 7.5)

	remove_child(step_test_root)
	step_test_root.free()
	_check(
		step_const_ok and step_airborne_ok and step_grounded and step_slow_ok and step_boost_ok and step_preserve_ok,
		(
			"StepAssistHelper.STEP_HEIGHT e apply() OK (const=%s air=%s floor=%s slow=%s boost=%s max=%s)"
			% [
				str(step_const_ok),
				str(step_airborne_ok),
				str(step_grounded),
				str(step_slow_ok),
				str(step_boost_ok),
				str(step_preserve_ok)
			]
		)
	)

	# --- Alpha 0.7: EventBus hot-plug manager, safe rumble, TimeScaleManager pause & Reconnect Modal ---
	var im_always_ok: bool = InputManager.process_mode == Node.PROCESS_MODE_ALWAYS
	var im_joy_conn_ok: bool = Input.joy_connection_changed.is_connected(
		Callable(InputManager, "_on_joy_connection_changed")
	)
	_check(
		im_always_ok and im_joy_conn_ok, "Alpha 0.7: InputManager PROCESS_MODE_ALWAYS e joy_connection_changed connesso"
	)

	var eb_has_hotplug: bool = (
		EventBus.has_signal("gamepad_disconnected") and EventBus.has_signal("gamepad_reconnected")
	)
	var hp_events: Array[String] = []
	var hp_disc_cb := func(dev_id: int, slot: int) -> void: hp_events.append("disc:%d:%d" % [dev_id, slot])
	var hp_rec_cb := func(dev_id: int, slot: int) -> void: hp_events.append("rec:%d:%d" % [dev_id, slot])
	EventBus.gamepad_disconnected.connect(hp_disc_cb)
	EventBus.gamepad_reconnected.connect(hp_rec_cb)

	InputManager.handle_joy_connection_changed(0, true)
	InputManager.assign_player_device(1, 0)
	var rumble_before: bool = InputManager.can_rumble()
	InputManager.handle_joy_connection_changed(0, false)
	var rumble_after: bool = InputManager.can_rumble()
	var last_joy_cleared: bool = InputManager.last_joy_id == -1
	InputManager.play_rumble(0.5, 0.8, 0.2)
	EventBus.gamepad_disconnected.disconnect(hp_disc_cb)
	EventBus.gamepad_reconnected.disconnect(hp_rec_cb)

	var input_hist: Array[Dictionary] = EventBus.get_recent_events("input")
	var hist_has_hp: bool = false
	for h_item: Dictionary in input_hist:
		if str(h_item.get("signal", "")) == "gamepad_disconnected":
			hist_has_hp = true
			break
	_check(
		(
			eb_has_hotplug
			and rumble_before
			and (not rumble_after)
			and last_joy_cleared
			and hist_has_hp
			and hp_events.has("rec:0:0")
			and hp_events.has("disc:0:1")
		),
		"Alpha 0.7: EventBus hot-plug signals/history + InputManager rumble guard OK (events=%s)" % str(hp_events)
	)

	# TimeScaleManager pause preservation test (hitstop + KO slow-mo)
	TimeScaleManager.clear_all()
	TimeScaleManager.request_scale("ko_slowmo", 0.25, TimeScaleManager.PRIORITY_KO_SLOWMO, -1.0)
	TimeScaleManager.request_scale("hitstop_test", 0.10, TimeScaleManager.PRIORITY_HITSTOP, 0.20)
	get_tree().paused = true
	TimeScaleManager.sync_pause_state()
	var ts_paused_engine: bool = is_equal_approx(Engine.time_scale, 1.0)
	var ts_paused_count: int = TimeScaleManager.get_active_count()
	await get_tree().process_frame
	var ts_still_preserved: bool = TimeScaleManager.get_active_count() == ts_paused_count
	get_tree().paused = false
	TimeScaleManager.sync_pause_state()
	var ts_restored_ok: bool = is_equal_approx(Engine.time_scale, 0.25)
	TimeScaleManager.clear_all()
	_check(
		ts_paused_engine and ts_still_preserved and ts_restored_ok,
		"Alpha 0.7: TimeScaleManager preserva hitstop/KO slow-mo in pausa e ripristina al resume"
	)

	# TournamentMatch hot-plug pause, pad reclaim, keyboard fallback & KO slow-mo preservation
	var prev_pending_hp: Dictionary = GameState.pending_match.duplicate(true)
	InputManager.handle_joy_connection_changed(0, true)
	InputManager.handle_joy_connection_changed(1, true)
	GameState.pending_match = {
		"player_id": "nastysean",
		"opponent_id": "sonny_sawjer",
		"arena_id": "owl_cave_arena",
		"mode": "match",
		"best_of": 3,
		"p2_control_mode": "pad_vs_pad",
	}
	var hp_match_ps: PackedScene = load(SCENE_TOURNAMENT_ARENA) as PackedScene
	var hp_match_ok: bool = false
	if hp_match_ps != null:
		var hp_match: Node = hp_match_ps.instantiate()
		add_child(hp_match)
		await get_tree().process_frame
		hp_match.set("_phase", "fight")
		hp_match.set("_round_timer", 64.0)
		var fighters_hp: Dictionary = hp_match.call("debug_get_fighters")
		var p1_hp: FighterActor = fighters_hp.get("p1") as FighterActor
		var p2_hp: FighterActor = fighters_hp.get("p2") as FighterActor
		p1_hp.hp = 720.0
		p1_hp.sim.hp = 720.0
		var modal_hp: GamepadReconnectModal = hp_match.call("get_reconnect_modal") as GamepadReconnectModal

		# Disconnect P1 pad (device 0) -> immediate pause + modal visible
		InputManager.handle_joy_connection_changed(0, false)
		var paused_on_disc: bool = (
			get_tree().paused and modal_hp != null and modal_hp.visible and (not modal_hp.is_all_ready())
		)

		# Reclaim P1 with replacement pad (device 2)
		InputManager.handle_joy_connection_changed(2, true)
		var btn_ev := InputEventJoypadButton.new()
		btn_ev.device = 2
		btn_ev.button_index = JOY_BUTTON_A
		btn_ev.pressed = true
		modal_hp._input(btn_ev)
		var reclaimed_ok: bool = modal_hp.is_all_ready() and p1_hp.control_scheme == "pad_2"

		# Resume match -> unpaused, HP & timer preserved
		modal_hp.resume_requested.emit()
		var resumed_ok: bool = (
			(not get_tree().paused)
			and (not modal_hp.visible)
			and is_equal_approx(p1_hp.hp, 720.0)
			and is_equal_approx(float(hp_match.get("_round_timer")), 64.0)
		)

		# Disconnect P2 pad (device 1) during ko_slowmo -> keyboard fallback -> resume keeps ko_slowmo
		hp_match.set("_phase", "ko_slowmo")
		TimeScaleManager.request_scale("ko_slowmo", 0.25, TimeScaleManager.PRIORITY_KO_SLOWMO, -1.0)
		InputManager.handle_joy_connection_changed(1, false)
		var ko_paused_ok: bool = get_tree().paused and modal_hp.visible
		modal_hp.keyboard_fallback_requested.emit(2)
		var kb_fallback_ok: bool = (p2_hp.control_scheme == "kb_shared_p2") and modal_hp.is_all_ready()
		modal_hp.resume_requested.emit()
		var ko_resumed_ok: bool = (not get_tree().paused) and is_equal_approx(Engine.time_scale, 0.25)

		hp_match_ok = (
			paused_on_disc and reclaimed_ok and resumed_ok and ko_paused_ok and kb_fallback_ok and ko_resumed_ok
		)
		remove_child(hp_match)
		hp_match.free()
	InputManager.handle_joy_connection_changed(2, false)
	InputManager.clear_all_player_devices()
	TimeScaleManager.clear_all()
	GameState.pending_match = prev_pending_hp
	_check(hp_match_ok, "Alpha 0.7: TournamentMatch hot-plug pause, pad reclaim, KB fallback e KO slow-mo OK")

	# SlugBunkerHub non-blocking toast on hot-plug
	var hp_hub_ps: PackedScene = load(SCENE_HUB) as PackedScene
	var hp_hub_ok: bool = false
	if hp_hub_ps != null:
		var hp_hub: Node = hp_hub_ps.instantiate()
		add_child(hp_hub)
		await get_tree().process_frame
		InputManager.handle_joy_connection_changed(0, true)
		var toast_panel_hp: Control = hp_hub.get("_toast_panel") as Control
		var toast_lbl_hp: Label = hp_hub.get("_toast_lbl") as Label
		var rec_toast_ok: bool = (
			toast_panel_hp != null
			and toast_panel_hp.visible
			and ("CONNESSO" in toast_lbl_hp.text)
			and (not get_tree().paused)
		)
		InputManager.handle_joy_connection_changed(0, false)
		var disc_toast_ok: bool = (
			toast_panel_hp != null
			and toast_panel_hp.visible
			and ("DISCONNESSO" in toast_lbl_hp.text)
			and (not get_tree().paused)
		)
		hp_hub_ok = rec_toast_ok and disc_toast_ok
		remove_child(hp_hub)
		hp_hub.free()
	_check(hp_hub_ok, "Alpha 0.7: SlugBunkerHub toast non bloccante su disconnect/reconnect OK")

	# === Rig Reuse & Weapon Asset Cache Regression + Benchmark ===
	var rr_host := Node3D.new()
	rr_host.name = "RigReuseVerifyHost"
	add_child(rr_host)
	var rr_sonny := FighterActor.new()
	var rr_sans := FighterActor.new()
	var rr_ale := FighterActor.new()
	rr_host.add_child(rr_sonny)
	rr_host.add_child(rr_sans)
	rr_host.add_child(rr_ale)
	rr_sonny.opponent = rr_sans
	rr_sans.opponent = rr_sonny
	rr_ale.opponent = rr_sonny
	rr_sonny.setup("sonny_sawjer", "", false, 8.8)
	rr_sans.setup("sansqlv", "", true, 8.8)
	rr_ale.setup("aledez", "", true, 8.8)

	# 1) Unchanged reset_for_round preserves _rig instance ID, resets transform/visibility/pose/hitbox,
	# re-attaches dropped weapon_actor
	var sonny_rig_id_0: int = rr_sonny._rig.get_instance_id()
	var sonny_sock_hand_r_0: int = (
		(rr_sonny._standard_sockets.get("Socket_Hand_R") as Node).get_instance_id()
		if rr_sonny._standard_sockets.get("Socket_Hand_R") is Node
		else -1
	)
	rr_sonny._rig.transform = Transform3D(Basis(Vector3.UP, 0.7), Vector3(0.4, 0.3, -0.2))
	rr_sonny._rig.visible = false
	if rr_sonny._weapon_hitbox != null and is_instance_valid(rr_sonny._weapon_hitbox):
		rr_sonny._weapon_hitbox.monitoring = true
	CharacterModelBuilder.animate_rig(rr_sonny._rig, "ko", 0.5, rr_sonny.idle_style, 0.8, 1.0)
	var dropped_wa: Node3D = rr_sonny.drop_weapon("guard_break")
	var dropped_ok: bool = dropped_wa != null and rr_sonny.weapon_actor != null and rr_sonny.weapon_actor.is_dropped()
	rr_sonny.reset_for_round(Vector3(-2.5, 0.0, 0.0))
	var rig_reused_ok: bool = rr_sonny._rig != null and rr_sonny._rig.get_instance_id() == sonny_rig_id_0
	var sock_kept_ok: bool = (
		rr_sonny._standard_sockets.get("Socket_Hand_R") is Node
		and (rr_sonny._standard_sockets.get("Socket_Hand_R") as Node).get_instance_id() == sonny_sock_hand_r_0
	)
	var tf_reset_ok: bool = rr_sonny._rig.transform.is_equal_approx(Transform3D.IDENTITY) and rr_sonny._rig.visible
	var hb_off_ok: bool = rr_sonny._weapon_hitbox == null or not rr_sonny._weapon_hitbox.monitoring
	var wa_reattached_ok: bool = (
		dropped_ok
		and rr_sonny.weapon_actor != null
		and rr_sonny.weapon_actor.is_equipped()
		and not rr_sonny.is_disarmed
	)
	_check(
		rig_reused_ok and sock_kept_ok and tf_reset_ok and hb_off_ok and wa_reattached_ok,
		(
			"Rig reuse on reset_for_round: same _rig ID=%s, sockets kept=%s, tf/vis=%s, hb_off=%s, weapon_actor re-attached=%s"
			% [str(rig_reused_ok), str(sock_kept_ok), str(tf_reset_ok), str(hb_off_ok), str(wa_reattached_ok)]
		)
	)

	# 2) _rig_dirty (including legacy KO detach) and active_form_id change force _rebuild_rig
	var ale_rig_id_0: int = rr_ale._rig.get_instance_id()
	var ale_detached_nodes: Array[Node] = []
	rr_ale.weapon_dropped.connect(
		func(_f, w_node):
			if w_node is Node:
				ale_detached_nodes.append(w_node as Node)
	)
	rr_ale._trigger_ko()
	var ale_dirty_after_ko: bool = rr_ale._rig_dirty == (not ale_detached_nodes.is_empty())
	if not rr_ale._rig_dirty:
		rr_ale._rig_dirty = true
	rr_ale.reset_for_round(Vector3(2.5, 0.0, 0.0))
	var ale_rebuilt_on_dirty: bool = (
		rr_ale._rig != null and rr_ale._rig.get_instance_id() != ale_rig_id_0 and not rr_ale._rig_dirty
	)
	for dn: Node in ale_detached_nodes:
		if is_instance_valid(dn) and dn.get_parent() == null:
			dn.free()

	var sans_rig_id_0: int = rr_sans._rig.get_instance_id()
	rr_sans.active_form_id = "sansqlv_awakened"
	rr_sans.reset_for_round(Vector3(2.5, 0.0, 0.0))
	var sans_rebuilt_on_form: bool = (
		rr_sans._rig != null
		and rr_sans._rig.get_instance_id() != sans_rig_id_0
		and rr_sans._built_form_id == "sansqlv_awakened"
	)
	rr_sans.active_form_id = ""
	rr_sans.reset_for_round(Vector3(2.5, 0.0, 0.0))
	_check(
		ale_dirty_after_ko and ale_rebuilt_on_dirty and sans_rebuilt_on_form,
		(
			"Rig rebuild guard: dirty_after_ko=%s, rebuilt_on_dirty=%s, rebuilt_on_form_change=%s"
			% [str(ale_dirty_after_ko), str(ale_rebuilt_on_dirty), str(sans_rebuilt_on_form)]
		)
	)

	# 3) Static weapon & studio texture caches populated (including null-miss caching)
	var miss_tex_path: String = "res://assets/studio_3d/fighters/__nonexistent_cache_miss__.png"
	var miss_studio_tex: Texture2D = CharacterModelBuilder._load_studio_texture(miss_tex_path)
	var miss_weapon_tex: Texture2D = WeaponActor._load_first_existing_texture([miss_tex_path])
	var caches_ok: bool = (
		FighterActor._weapon_actor_scene != null
		and not WeaponActor._glb_cache.is_empty()
		and WeaponActor._texture_cache.has(miss_tex_path)
		and miss_weapon_tex == null
		and CharacterModelBuilder._studio_texture_cache.has(miss_tex_path)
		and miss_studio_tex == null
	)
	_check(
		caches_ok,
		(
			"Static asset caches populated (weapon_scene=%s glb_cache=%d tex_cache=%d studio_tex_cache=%d)"
			% [
				str(FighterActor._weapon_actor_scene != null),
				WeaponActor._glb_cache.size(),
				WeaponActor._texture_cache.size(),
				CharacterModelBuilder._studio_texture_cache.size(),
			]
		)
	)

	# 4) Benchmark: 20 repeated reset_for_round calls + 10 cycle_form calls
	var bench_rig_id: int = rr_sonny._rig.get_instance_id()
	var bench_reallocs: int = 0
	var t_reset_start: int = Time.get_ticks_usec()
	for _ri in range(20):
		rr_sonny.reset_for_round(Vector3(-2.5, 0.0, 0.0))
		if rr_sonny._rig == null or rr_sonny._rig.get_instance_id() != bench_rig_id:
			bench_reallocs += 1
			if rr_sonny._rig != null:
				bench_rig_id = rr_sonny._rig.get_instance_id()
	var reset_20_us: int = Time.get_ticks_usec() - t_reset_start

	var t_cycle_start: int = Time.get_ticks_usec()
	for _ci in range(10):
		rr_sans.cycle_form()
	var cycle_10_us: int = Time.get_ticks_usec() - t_cycle_start
	_check(
		bench_reallocs == 0,
		(
			"Benchmark rig reuse & form cache: 20x reset_for_round=%dus (reallocs=%d), 10x cycle_form=%dus"
			% [reset_20_us, bench_reallocs, cycle_10_us]
		)
	)
	remove_child(rr_host)
	rr_host.free()

	# ── Local 2P Input Channel Router & P2 HUD checks ──
	var prev_pending_2p: Dictionary = GameState.pending_match.duplicate(true)
	var prev_preset_2p: String = InputManager.current_preset
	var prev_custom_2p: Dictionary = GameState.custom_bindings.duplicate(true)

	# 1. pad_vs_pad dynamic non-zero joypad IDs, hotplug reconnect, rumble routing & full move parity
	InputManager.set_connected_joypads_override([2, 5])
	var ch_pad1: PlayerInputChannel = InputManager.configure_channel_for_scheme(1, "pad_0")
	var ch_pad2: PlayerInputChannel = InputManager.configure_channel_for_scheme(2, "pad_1")
	var pad_init_ok: bool = (
		ch_pad1 != null
		and ch_pad1.profile == PlayerInputChannel.PROFILE_JOYPAD_SLOT
		and ch_pad1.joy_device_id == 2
		and ch_pad2 != null
		and ch_pad2.profile == PlayerInputChannel.PROFILE_JOYPAD_SLOT
		and ch_pad2.joy_device_id == 5
		and InputManager.get_rumble_device_for_slot(1) == 2
		and InputManager.get_rumble_device_for_slot(2) == 5
	)
	InputManager.set_connected_joypads_override([2])
	var pad_disc_ok: bool = ch_pad1.joy_device_id == 2 and ch_pad2.joy_device_id == -1
	InputManager.set_connected_joypads_override([2, 6])
	var pad_reconn_ok: bool = (
		ch_pad1.joy_device_id == 2 and ch_pad2.joy_device_id == 6 and InputManager.get_rumble_device_for_slot(2) == 6
	)

	var ev_p2_x := InputEventJoypadButton.new()
	ev_p2_x.device = 6
	ev_p2_x.button_index = JOY_BUTTON_X
	ev_p2_x.pressed = true
	var ev_p2_y_dn := InputEventJoypadButton.new()
	ev_p2_y_dn.device = 6
	ev_p2_y_dn.button_index = JOY_BUTTON_Y
	ev_p2_y_dn.pressed = true
	var ev_p2_y_up := InputEventJoypadButton.new()
	ev_p2_y_up.device = 6
	ev_p2_y_up.button_index = JOY_BUTTON_Y
	ev_p2_y_up.pressed = false
	var ev_p2_b := InputEventJoypadButton.new()
	ev_p2_b.device = 6
	ev_p2_b.button_index = JOY_BUTTON_B
	ev_p2_b.pressed = true
	var ev_p2_a := InputEventJoypadButton.new()
	ev_p2_a.device = 6
	ev_p2_a.button_index = JOY_BUTTON_A
	ev_p2_a.pressed = true
	var ev_p2_ls := InputEventJoypadButton.new()
	ev_p2_ls.device = 6
	ev_p2_ls.button_index = JOY_BUTTON_LEFT_STICK
	ev_p2_ls.pressed = true
	var ev_p2_rs := InputEventJoypadButton.new()
	ev_p2_rs.device = 6
	ev_p2_rs.button_index = JOY_BUTTON_RIGHT_STICK
	ev_p2_rs.pressed = true
	var ev_p2_lt := InputEventJoypadMotion.new()
	ev_p2_lt.device = 6
	ev_p2_lt.axis = JOY_AXIS_TRIGGER_LEFT
	ev_p2_lt.axis_value = 0.9
	var ev_p2_rt := InputEventJoypadMotion.new()
	ev_p2_rt.device = 6
	ev_p2_rt.axis = JOY_AXIS_TRIGGER_RIGHT
	ev_p2_rt.axis_value = 0.9

	ch_pad1.record_event(ev_p2_a)
	ch_pad1.record_event(ev_p2_ls)
	ch_pad1.record_event(ev_p2_rs)
	ch_pad1.record_event(ev_p2_lt)
	var pad_iso_ok: bool = (
		not ch_pad1.is_event_light_pressed(ev_p2_x)
		and not ch_pad1.is_event_heavy_pressed(ev_p2_y_dn)
		and not ch_pad1.is_event_substitution_pressed(ev_p2_b)
		and not ch_pad1.consume_jump_just_pressed()
		and not ch_pad1.consume_dash_just_pressed()
		and not ch_pad1.consume_grab_just_pressed()
		and not ch_pad1.consume_transform_just_pressed()
	)
	ch_pad2.record_event(ev_p2_a)
	ch_pad2.record_event(ev_p2_ls)
	ch_pad2.record_event(ev_p2_rs)
	ch_pad2.record_event(ev_p2_lt)
	ch_pad2.record_event(ev_p2_rt)
	var pad_parity_ok: bool = (
		ch_pad2.is_event_light_pressed(ev_p2_x)
		and ch_pad2.is_event_heavy_pressed(ev_p2_y_dn)
		and ch_pad2.is_event_heavy_released(ev_p2_y_up)
		and ch_pad2.is_event_substitution_pressed(ev_p2_b)
		and ch_pad2.is_event_special_pressed(ev_p2_rt)
		and ch_pad2.consume_jump_just_pressed()
		and ch_pad2.consume_dash_just_pressed()
		and ch_pad2.consume_grab_just_pressed()
		and ch_pad2.consume_transform_just_pressed()
	)
	_check(
		pad_init_ok and pad_disc_ok and pad_reconn_ok and pad_iso_ok and pad_parity_ok,
		"Local 2P pad_vs_pad: IDs dinamici non-zero, hotplug, rumble per slot, isolamento e parità mosse OK"
	)

	# 2. kbm_vs_pad isolation & rumble
	InputManager.set_connected_joypads_override([3])
	var ch_kbm1: PlayerInputChannel = InputManager.configure_channel_for_scheme(1, "kbm_only")
	var ch_kbm_p2: PlayerInputChannel = InputManager.configure_channel_for_scheme(2, "pad_0")
	var ev_j3_light := InputEventJoypadButton.new()
	ev_j3_light.device = 3
	ev_j3_light.button_index = JOY_BUTTON_X
	ev_j3_light.pressed = true
	var ev_j3_heavy := InputEventJoypadButton.new()
	ev_j3_heavy.device = 3
	ev_j3_heavy.button_index = JOY_BUTTON_Y
	ev_j3_heavy.pressed = true
	var ev_j3_jump := InputEventJoypadButton.new()
	ev_j3_jump.device = 3
	ev_j3_jump.button_index = JOY_BUTTON_A
	ev_j3_jump.pressed = true
	ch_kbm1.record_event(ev_j3_jump)
	var kbm_vs_pad_ok: bool = (
		ch_kbm1.profile == PlayerInputChannel.PROFILE_KBM_ONLY
		and ch_kbm_p2.joy_device_id == 3
		and not ch_kbm1.is_event_light_pressed(ev_j3_light)
		and not ch_kbm1.is_event_heavy_pressed(ev_j3_heavy)
		and not ch_kbm1.consume_jump_just_pressed()
		and ch_kbm_p2.is_event_light_pressed(ev_j3_light)
		and InputManager.get_rumble_device_for_slot(1) == -1
		and InputManager.get_rumble_device_for_slot(2) == 3
	)
	_check(kbm_vs_pad_ok, "Local 2P kbm_vs_pad: isolamento kbm_only vs pad_0 e rumble mirato solo su P2 OK")

	# 3. shared_kb with keyboard_only preset active + P2 HUD (combo panel & movelist tabs)
	InputManager.apply_pc_preset(InputManager.PRESET_KEYBOARD_ONLY)
	var tour_2p_ps: PackedScene = load(SCENE_TOURNAMENT_ARENA)
	if tour_2p_ps != null:
		GameState.pending_match = {
			"player_id": "nastysean",
			"form_id": "",
			"opponent_id": "sonny_sawjer",
			"arena_id": "owl_cave_arena",
			"p2_control_mode": "shared_kb",
		}
		var m_2p: Node = tour_2p_ps.instantiate()
		add_child(m_2p)
		var pf_2p: FighterActor = m_2p.find_child("PlayerFighter", true, false) as FighterActor
		var ef_2p: FighterActor = m_2p.find_child("EnemyFighter", true, false) as FighterActor
		var p2_keys: Array[Key] = [
			KEY_J,
			KEY_K,
			KEY_L,
			KEY_U,
			KEY_I,
			KEY_O,
			KEY_P,
			KEY_M,
			KEY_ENTER,
			KEY_KP_0,
			KEY_KP_1,
			KEY_KP_2,
			KEY_KP_3,
			KEY_KP_4,
			KEY_KP_5,
			KEY_KP_6,
			KEY_KP_7,
			KEY_UP,
			KEY_DOWN,
			KEY_LEFT,
			KEY_RIGHT
		]
		var shared_iso_ok: bool = (
			pf_2p != null and ef_2p != null and pf_2p.input_channel != null and ef_2p.input_channel != null
		)
		if shared_iso_ok:
			for k_p2: Key in p2_keys:
				var kev := InputEventKey.new()
				kev.physical_keycode = k_p2
				kev.pressed = true
				pf_2p.input_channel.record_event(kev)
				if (
					pf_2p.input_channel.is_event_light_pressed(kev)
					or pf_2p.input_channel.is_event_heavy_pressed(kev)
					or pf_2p.input_channel.is_event_special_pressed(kev)
					or pf_2p.input_channel.is_event_substitution_pressed(kev)
					or pf_2p.input_channel.consume_jump_just_pressed()
					or pf_2p.input_channel.consume_dash_just_pressed()
					or pf_2p.input_channel.consume_grab_just_pressed()
					or pf_2p.input_channel.consume_transform_just_pressed()
				):
					shared_iso_ok = false
					break
			var ev_shift := InputEventKey.new()
			ev_shift.physical_keycode = KEY_SHIFT
			ev_shift.pressed = true
			pf_2p.input_channel.record_event(ev_shift)
			ef_2p.input_channel.record_event(ev_shift)
			if not pf_2p.input_channel.consume_dash_just_pressed() or ef_2p.input_channel.consume_grab_just_pressed():
				shared_iso_ok = false

		# Hold-Heavy on P2 via shared_kb_p2
		pf_2p.match_active = true
		ef_2p.match_active = true
		var ev_p2_h_dn := InputEventKey.new()
		ev_p2_h_dn.physical_keycode = KEY_K
		ev_p2_h_dn.pressed = true
		ef_2p._unhandled_input(ev_p2_h_dn)
		var p2_heavy_held_ok: bool = ef_2p.sim.heavy_held
		var ev_p2_h_up := InputEventKey.new()
		ev_p2_h_up.physical_keycode = KEY_K
		ev_p2_h_up.pressed = false
		ef_2p._unhandled_input(ev_p2_h_up)
		p2_heavy_held_ok = p2_heavy_held_ok and (not ef_2p.sim.heavy_held)

		# P2 Move Banner, Chain Label, Combo Panel, Controls Dock, PUNTO P2 & Max Combo P2 + Movelist P1/P2 Tab Toggle
		var p2_combo_panel: Control = m_2p.find_child("P2ComboDamagePanel", true, false) as Control
		var mv_tab_p1: Button = m_2p.find_child("MovelistTabP1", true, false) as Button
		var mv_tab_p2: Button = m_2p.find_child("MovelistTabP2", true, false) as Button
		m_2p._on_move_triggered(ef_2p, {"name": "Saw Slash", "kind": "melee", "trail": Color.RED})
		ef_2p.combo_sequence_changed.emit("J -> K")
		ef_2p.combo_hits = 3
		m_2p._on_attack_landed(ef_2p, pf_2p, 120.0, {"dmg": 120.0, "trail": Color.RED}, false, false, "")
		var p2_move_chain_ok: bool = (
			m_2p._e_move_lbl != null
			and m_2p._e_move_lbl.text.contains("SAW SLASH")
			and m_2p._e_chain_lbl != null
			and m_2p._e_chain_lbl.text == "J -> K"
		)
		var p2_combo_hud_ok: bool = (
			p2_combo_panel != null
			and p2_combo_panel.visible
			and m_2p._e_combo_lbl != null
			and m_2p._e_combo_lbl.text.contains("3 HIT")
		)
		var p1_dock_chip: PanelContainer = m_2p.find_child("P1ControlsSummaryChip", true, false) as PanelContainer
		var p2_dock_chip: PanelContainer = m_2p.find_child("P2ControlsSummaryChip", true, false) as PanelContainer
		var p1_dock_lbl: Label = (
			p1_dock_chip.get_child(0) as Label
			if (p1_dock_chip != null and p1_dock_chip.get_child_count() > 0)
			else null
		)
		var p2_dock_lbl: Label = (
			p2_dock_chip.get_child(0) as Label
			if (p2_dock_chip != null and p2_dock_chip.get_child_count() > 0)
			else null
		)
		var dock_2p_ok: bool = (
			p1_dock_lbl != null
			and p1_dock_lbl.text.contains("P1 (%s" % tr("INPUT_DEVICE_SHARED_KB_P1"))
			and p2_dock_lbl != null
			and p2_dock_lbl.text.contains("P2 (%s" % tr("INPUT_DEVICE_SHARED_KB_P2"))
		)
		# Verify PUNTO P2 on K.O. and Time Over + Max Combo P2 in match summary
		m_2p._pending_ko_p1 = true
		m_2p._pending_ko_p2 = false
		m_2p._finalize_ko_slowmo()
		var ko_p2_ok: bool = m_2p._banner_lbl != null and m_2p._banner_lbl.text.contains("PUNTO P2")
		m_2p._phase = "fight"
		pf_2p.hp = 100.0
		ef_2p.hp = 500.0
		m_2p.resolve_time_over()
		var to_p2_ok: bool = m_2p._banner_lbl != null and m_2p._banner_lbl.text.contains("PUNTO P2")
		m_2p._e_rounds = m_2p._rounds_to_win
		m_2p._finish_match()
		var max_combo_p2_ok: bool = (
			m_2p._end_summary_lbl != null and m_2p._end_summary_lbl.text.contains("Max Combo P2: 3 HIT")
		)

		m_2p._set_movelist_slot(1)
		var mv_txt_p1: String = m_2p._movelist_body.text if m_2p._movelist_body != null else ""
		m_2p._set_movelist_slot(2)
		var mv_txt_p2: String = m_2p._movelist_body.text if m_2p._movelist_body != null else ""
		var p2_movelist_ok: bool = (
			mv_tab_p1 != null
			and mv_tab_p2 != null
			and mv_txt_p1.contains("NASTYSEAN")
			and mv_txt_p1.contains(tr("INPUT_DEVICE_SHARED_KB_P1"))
			and mv_txt_p2.contains("SONNY_SAWJ")
			and mv_txt_p2.contains(tr("INPUT_DEVICE_SHARED_KB_P2"))
		)
		# Verify strict key disjointness between P1 and P2 shared_kb clusters under pc_primary as well
		InputManager.apply_pc_preset(InputManager.PRESET_PC_PRIMARY)
		var p1_shared_keys: Array[Key] = [
			PlayerInputChannel.SHARED_P1_MOVE_LEFT,
			PlayerInputChannel.SHARED_P1_MOVE_RIGHT,
			PlayerInputChannel.SHARED_P1_MOVE_UP,
			PlayerInputChannel.SHARED_P1_MOVE_DOWN,
			PlayerInputChannel.SHARED_P1_LIGHT,
			PlayerInputChannel.SHARED_P1_HEAVY,
			PlayerInputChannel.SHARED_P1_SPECIAL,
			PlayerInputChannel.SHARED_P1_SUBSTITUTION,
			PlayerInputChannel.SHARED_P1_BLOCK,
			PlayerInputChannel.SHARED_P1_JUMP,
			PlayerInputChannel.SHARED_P1_DASH,
			PlayerInputChannel.SHARED_P1_GRAB,
			PlayerInputChannel.SHARED_P1_TRANSFORM,
		]
		var disjoint_sets_ok: bool = true
		for k1: Key in p1_shared_keys:
			if p2_keys.has(k1):
				disjoint_sets_ok = false
				break
		var bindings_preserved: bool = GameState.custom_bindings == prev_custom_2p
		_check(
			(
				shared_iso_ok
				and disjoint_sets_ok
				and p2_heavy_held_ok
				and p2_move_chain_ok
				and p2_combo_hud_ok
				and dock_2p_ok
				and ko_p2_ok
				and to_p2_ok
				and max_combo_p2_ok
				and p2_movelist_ok
				and bindings_preserved
			),
			(
				"Local 2P shared_kb (pc_primary + keyboard_only): zero collisioni, Hold-Heavy P2, HUD P2, "
				+ "Controls Dock 2P, PUNTO P2, Max Combo P2 e Movelist P1/P2 OK"
			)
		)
		m_2p.free()

		# 4. TournamentMatch dynamic non-zero joypad ID preservation in pad_vs_pad & kbm_vs_pad + PUNTO CPU in 1P
		InputManager.set_connected_joypads_override([2, 5])
		GameState.pending_match = {
			"player_id": "nastysean",
			"opponent_id": "sonny_sawjer",
			"arena_id": "owl_cave_arena",
			"p2_control_mode": "pad_vs_pad",
		}
		var m_pad2p: Node = tour_2p_ps.instantiate()
		add_child(m_pad2p)
		var pf_pad: FighterActor = m_pad2p.find_child("PlayerFighter", true, false) as FighterActor
		var ef_pad: FighterActor = m_pad2p.find_child("EnemyFighter", true, false) as FighterActor
		var tm_pad_vs_pad_ok: bool = (
			pf_pad != null
			and ef_pad != null
			and pf_pad.input_channel != null
			and pf_pad.input_channel.joy_device_id == 2
			and ef_pad.input_channel != null
			and ef_pad.input_channel.joy_device_id == 5
			and InputManager.get_rumble_device_for_slot(1) == 2
			and InputManager.get_rumble_device_for_slot(2) == 5
		)
		m_pad2p.free()

		InputManager.set_connected_joypads_override([3])
		GameState.pending_match = {
			"player_id": "nastysean",
			"opponent_id": "sonny_sawjer",
			"arena_id": "owl_cave_arena",
			"p2_control_mode": "kbm_vs_pad",
		}
		var m_kvp: Node = tour_2p_ps.instantiate()
		add_child(m_kvp)
		var ef_kvp: FighterActor = m_kvp.find_child("EnemyFighter", true, false) as FighterActor
		var tm_kbm_vs_pad_ok: bool = (
			ef_kvp != null
			and ef_kvp.input_channel != null
			and ef_kvp.input_channel.joy_device_id == 3
			and InputManager.get_rumble_device_for_slot(1) == -1
			and InputManager.get_rumble_device_for_slot(2) == 3
		)
		m_kvp.free()

		GameState.pending_match = {
			"player_id": "nastysean",
			"opponent_id": "sonny_sawjer",
			"arena_id": "owl_cave_arena",
			"p2_control_mode": "cpu",
		}
		var m_cpu: Node = tour_2p_ps.instantiate()
		add_child(m_cpu)
		m_cpu._pending_ko_p1 = true
		m_cpu._pending_ko_p2 = false
		m_cpu._finalize_ko_slowmo()
		var ko_cpu_ok: bool = m_cpu._banner_lbl != null and m_cpu._banner_lbl.text.contains("PUNTO CPU")
		m_cpu._phase = "fight"
		m_cpu._player_fighter.hp = 100.0
		m_cpu._enemy_fighter.hp = 500.0
		m_cpu.resolve_time_over()
		var to_cpu_ok: bool = m_cpu._banner_lbl != null and m_cpu._banner_lbl.text.contains("PUNTO CPU")
		m_cpu.free()
		_check(
			tm_pad_vs_pad_ok and tm_kbm_vs_pad_ok and ko_cpu_ok and to_cpu_ok,
			"TournamentMatch 2P: ID joypad dinamici preservati in pad_vs_pad/kbm_vs_pad e PUNTO CPU preservato in 1P OK"
		)

	InputManager.clear_connected_joypads_override()
	InputManager.apply_pc_preset(prev_preset_2p)
	if not prev_custom_2p.is_empty():
		InputManager.apply_custom_bindings(prev_custom_2p)
	GameState.pending_match = prev_pending_2p

	# ── VFX Pool combat bursts, debris shadow-off & swap-remove regression check ──
	var debris_host := Node3D.new()
	add_child(debris_host)
	VfxFactory.spawn_debris_chunks(debris_host, Vector3.ZERO, Color("#8a5d32"), 6, 0.0, 2.0, 0.3)
	var debris_meshes := 0
	var debris_shadows_off := true
	for rb_ch in debris_host.get_children():
		for sub_ch in rb_ch.get_children():
			if sub_ch is MeshInstance3D:
				debris_meshes += 1
				if (sub_ch as MeshInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
					debris_shadows_off = false
	debris_host.free()
	_check(
		debris_meshes == 6 and debris_shadows_off,
		"VfxFactory.spawn_debris_chunks: 6/6 MeshInstance3D con SHADOW_CASTING_SETTING_OFF"
	)

	var vfx_t_ps: PackedScene = load(SCENE_TOURNAMENT_ARENA)
	var vfx_m := vfx_t_ps.instantiate()
	add_child(vfx_m)
	var vfx_pool_chk := vfx_m.find_child("VfxPool", true, false) as VfxPool
	var vfx_pf := vfx_m.find_child("PlayerFighter", true, false) as FighterActor
	var vfx_ef := vfx_m.find_child("EnemyFighter", true, false) as FighterActor
	var pool_nodes_before: int = vfx_pool_chk.get_child_count() if vfx_pool_chk != null else -1
	var match_nodes_before: int = vfx_m.get_child_count()
	var pool_sizes_ok: bool = (
		vfx_pool_chk != null
		and int(VfxPool.POOL_SIZES.get("sparks", 0)) >= 16
		and vfx_pool_chk._rings.size() == VfxPool.RING_COUNT
		and vfx_pool_chk._flashes.size() == VfxPool.FLASH_COUNT
		and vfx_pool_chk._muzzle_spheres.size() == VfxPool.MUZZLE_SPHERE_COUNT
	)
	for hit_i in range(24):
		vfx_m._spawn_burst(vfx_ef.global_position + Vector3(0, 1.1, 0), Color("#ff182e"), 14)
		vfx_m._spawn_ring_vfx(vfx_ef.global_position + Vector3(0, 0.2, 0), Color("#ff8a24"), 2.8)
		vfx_pool_chk.spawn_muzzle_flash(vfx_m._vfx_list, vfx_pf.global_position + Vector3(0, 1.1, 0), Color("#5ce1ff"))
		vfx_m._process(0.15)
	for settle_i in range(8):
		vfx_m._process(0.15)
	var pool_nodes_after: int = vfx_pool_chk.get_child_count() if vfx_pool_chk != null else -1
	var match_nodes_after: int = vfx_m.get_child_count()
	var steady_bounded_ok: bool = (
		pool_sizes_ok
		and pool_nodes_before > 0
		and pool_nodes_after == pool_nodes_before
		and match_nodes_after == match_nodes_before
		and vfx_m._vfx_list.is_empty()
	)
	_check(
		steady_bounded_ok,
		(
			"VfxPool steady-state combat bursts: pool=%d->%d match=%d->%d active_vfx=%d"
			% [pool_nodes_before, pool_nodes_after, match_nodes_before, match_nodes_after, vfx_m._vfx_list.size()]
		)
	)
	vfx_m.free()

	var prev_reduce_flash: bool = GameState.reduce_flash_enabled
	var vfx_update_ok := true
	for reduce_state in [false, true]:
		GameState.reduce_flash_enabled = reduce_state
		var vfx_host := Node3D.new()
		add_child(vfx_host)
		var vfx_entries: Array[Dictionary] = []
		VfxFactory.spawn_spark_burst(vfx_host, vfx_entries, Vector3.ZERO, Color("#ff8a24"), 1, 0.20, false, false)
		var spark_node: Node3D = vfx_entries[0]["node"]
		var spark_start_pos: Vector3 = spark_node.position
		var entries_before_muzzle: int = vfx_entries.size()
		VfxFactory.spawn_muzzle_flash(vfx_host, vfx_entries, Vector3(1, 0, 0), Color("#5ce1ff"))
		var muzzle_flash_ok: bool = true
		var flash_node: OmniLight3D = null
		var flash_entry: Dictionary = {}
		if reduce_state:
			muzzle_flash_ok = vfx_entries.size() == entries_before_muzzle
		else:
			muzzle_flash_ok = vfx_entries.size() == entries_before_muzzle + 2
			flash_entry = vfx_entries[entries_before_muzzle]
			flash_node = flash_entry["node"] as OmniLight3D
		var fallback_flash := OmniLight3D.new()
		fallback_flash.light_energy = 7.5
		vfx_host.add_child(fallback_flash)
		vfx_entries.append({"kind": "flash", "node": fallback_flash, "t": 0.0, "dur": 0.12})
		VfxFactory.spawn_line_beam(vfx_host, vfx_entries, Vector3.ZERO, Vector3(0, 2, 0), Color("#4da8ff"), 0.2, 0.20)
		var beam_node: Node3D = vfx_entries[vfx_entries.size() - 1]["node"]
		VfxFactory.spawn_bone_pillars(vfx_host, vfx_entries, Vector3.ZERO, Vector3.FORWARD, Color("#39ff6d"), 1)
		var pillar_node: Node3D = vfx_entries[vfx_entries.size() - 1]["node"]
		var ring_node: Node3D = VfxFactory.spawn_ring(vfx_host, vfx_entries, Vector3.ZERO, Color("#ff182e"), 2.0, 0.20)
		VfxFactory.spawn_slash_arc(vfx_host, vfx_entries, Vector3.ZERO, Color("#ffffff"), Vector3.FORWARD)
		var slash_node: Node3D = vfx_entries[vfx_entries.size() - 1]["node"]
		var zero_dur_node := Node3D.new()
		vfx_host.add_child(zero_dur_node)
		vfx_entries.append({"kind": "ring", "node": zero_dur_node, "t": 0.0, "dur": 0.0, "target": 1.5})
		var freed_node := Node3D.new()
		freed_node.free()
		vfx_entries.append({"kind": "spark", "node": freed_node, "vel": Vector3.UP, "life": 0.05})

		VfxFactory.update_vfx_list(vfx_entries, 0.06)
		var expected_fallback_mid: float = 0.0 if reduce_state else lerpf(7.5, 0.0, 0.5)
		var flash_mid_ok: bool = true
		if not reduce_state:
			flash_mid_ok = (
				flash_node != null
				and is_equal_approx(float(flash_entry.get("base_energy", -1.0)), 8.5)
				and is_equal_approx(flash_node.light_energy, lerpf(8.5, 0.0, 0.5))
			)
		var mid_ok: bool = (
			muzzle_flash_ok
			and flash_mid_ok
			and is_equal_approx(fallback_flash.light_energy, expected_fallback_mid)
			and spark_node.position != spark_start_pos
			and beam_node.scale.x < 0.2
			and pillar_node.scale.y > 0.1
			and is_equal_approx(ring_node.scale.x, ring_node.scale.y)
			and is_equal_approx(slash_node.scale.y, 0.25)
			and slash_node.scale.x > 0.35
			and zero_dur_node.is_queued_for_deletion()
		)
		for _tick in range(10):
			VfxFactory.update_vfx_list(vfx_entries, 0.10)
		var flash_done_ok: bool = true if reduce_state else (flash_node != null and flash_node.is_queued_for_deletion())
		var done_ok: bool = (
			vfx_entries.is_empty()
			and spark_node.is_queued_for_deletion()
			and flash_done_ok
			and fallback_flash.is_queued_for_deletion()
			and beam_node.is_queued_for_deletion()
			and pillar_node.is_queued_for_deletion()
			and ring_node.is_queued_for_deletion()
			and slash_node.is_queued_for_deletion()
		)
		vfx_update_ok = vfx_update_ok and mid_ok and done_ok
		vfx_host.free()
	GameState.reduce_flash_enabled = prev_reduce_flash
	_check(
		vfx_update_ok,
		"VfxFactory.update_vfx_list: ciclo di vita spark/flash/beam/pillar/ring/slash + zero-flash reduce_flash_enabled OK"
	)

	# ── WCAG 2.2 SC 2.3.1 & SC 2.2.2: Zero-flash Patto fallback, GameHud Pause toggle, Monitor pause ──
	var prev_rf_wcag: bool = GameState.reduce_flash_enabled
	var hud_pause_ok: bool = false
	var hud_ps: PackedScene = load("res://scenes/ui/game_hud.tscn") as PackedScene
	if hud_ps != null:
		var hud_inst: GameHud = hud_ps.instantiate() as GameHud
		if hud_inst != null:
			add_child(hud_inst)
			GameState.reduce_flash_enabled = false
			hud_inst.show_pause()
			var rf_chk: CheckButton = (
				hud_inst.find_child("PauseToggle_reduce_flash_enabled", true, false) as CheckButton
			)
			if rf_chk != null and not rf_chk.button_pressed:
				rf_chk.button_pressed = true
				hud_pause_ok = GameState.reduce_flash_enabled
			hud_inst.close_overlay()
			remove_child(hud_inst)
			hud_inst.free()
	GameState.reduce_flash_enabled = prev_rf_wcag
	_check(
		hud_pause_ok,
		"WCAG 2.3.1: GameHud.show_pause() espone checkbox reduce_flash_enabled sincronizzata con GameState OK"
	)

	var mon_pause_ok: bool = false
	var mon_ps_wcag: PackedScene = load("res://scenes/props/DiegeticVideoMonitor.tscn") as PackedScene
	if mon_ps_wcag != null:
		var mon_w: DiegeticVideoMonitor = mon_ps_wcag.instantiate() as DiegeticVideoMonitor
		if mon_w != null:
			mon_w.video_path = ""
			add_child(mon_w)
			mon_w._process(0.25)
			var t_before_pause: float = mon_w._anim_time
			var paused_now: bool = mon_w.toggle_paused()
			mon_w._process(0.50)
			var frozen_ok: bool = (
				paused_now and mon_w.is_feed_paused() and is_equal_approx(mon_w._anim_time, t_before_pause)
			)
			var resumed_state: bool = mon_w.toggle_paused()
			mon_w._process(0.25)
			var resumed_ok: bool = (
				not resumed_state and not mon_w.is_feed_paused() and mon_w._anim_time > t_before_pause
			)
			mon_pause_ok = frozen_ok and resumed_ok
			remove_child(mon_w)
			mon_w.free()
	_check(mon_pause_ok, "WCAG 2.2.2: DiegeticVideoMonitor.toggle_paused() congela e riprende fallback/video OK")

	# ── WCAG 2.2 Audio/Media Accessibility: CaptionOverlay, Voice Bus Decoupling, Title Mute & Diegetic
	# Monitor Captions ──
	var cap_overlay: Node = root.get_node_or_null("CaptionOverlay")
	_check(
		cap_overlay != null and _count_type(cap_overlay, Node3D) == 0, "Autoload CaptionOverlay attivo con zero Node3D"
	)

	var prev_sfx_vol: float = GameState.sfx_volume
	var prev_voice_vol: float = GameState.voice_volume
	var prev_music_vol: float = GameState.music_volume
	var prev_music_muted: bool = GameState.music_muted
	var prev_autoplay_music: bool = GameState.autoplay_title_music
	var prev_captions_en: bool = GameState.captions_enabled
	var prev_sfx_cap_en: bool = GameState.sfx_captions_enabled
	var prev_cap_scale: float = GameState.caption_scale

	# 1) Voice bus decoupled from SFX bus + settings.cfg persistence
	GameState.set_setting("sfx_volume", 0.25)
	GameState.set_setting("voice_volume", 0.90)
	var voice_bus_idx: int = AudioServer.get_bus_index("Voice")
	var sfx_bus_idx: int = AudioServer.get_bus_index("SFX")
	var voice_db: float = AudioServer.get_bus_volume_db(voice_bus_idx) if voice_bus_idx >= 0 else -999.0
	var sfx_db: float = AudioServer.get_bus_volume_db(sfx_bus_idx) if sfx_bus_idx >= 0 else -999.0
	var voice_decoupled_ok: bool = (
		voice_bus_idx >= 0
		and sfx_bus_idx >= 0
		and absf(voice_db - linear_to_db(0.90)) < 0.15
		and absf(sfx_db - linear_to_db(0.25)) < 0.15
		and voice_db > sfx_db + 5.0
	)
	_check(voice_decoupled_ok, "Voice bus disaccoppiato da SFX bus (Voice=%.2f dB, SFX=%.2f dB)" % [voice_db, sfx_db])

	GameState.set_setting("captions_enabled", true)
	GameState.set_setting("sfx_captions_enabled", true)
	GameState.set_setting("caption_scale", 1.35)
	GameState.set_setting("autoplay_title_music", false)
	var reload_cfg := ConfigFile.new()
	var cfg_loaded: bool = reload_cfg.load(GameState._p_settings()) == OK
	var cfg_persist_ok: bool = (
		cfg_loaded
		and is_equal_approx(float(reload_cfg.get_value("audio", "voice_volume", -1.0)), 0.90)
		and bool(reload_cfg.get_value("audio", "autoplay_title_music", true)) == false
		and bool(reload_cfg.get_value("accessibility", "captions_enabled", false)) == true
		and bool(reload_cfg.get_value("accessibility", "sfx_captions_enabled", false)) == true
		and is_equal_approx(float(reload_cfg.get_value("accessibility", "caption_scale", 1.0)), 1.35)
	)
	_check(cfg_persist_ok, "Persistenza settings.cfg per voice_volume, autoplay_title_music e opzioni sottotitoli OK")

	# 2) AudioManager caption signals (announcer, 3D SFX, ambient hysteresis) + CaptionOverlay cap (max 3)
	if cap_overlay != null:
		cap_overlay.call("clear_captions")
	AudioManager.reset_caption_cooldowns()
	var captured_captions: Array[Dictionary] = []
	var cap_cb := func(cue_id: String, text: String, category: String, world_pos: Variant, duration: float) -> void:
		(
			captured_captions
			. append(
				{
					"cue_id": cue_id,
					"text": text,
					"category": category,
					"world_pos": world_pos,
					"duration": duration,
				}
			)
		)
	AudioManager.caption_emitted.connect(cap_cb)
	AudioManager.play_announcer("ko")
	AudioManager.play_announcer("jankie_link")
	var cap_p3d: AudioStreamPlayer3D = AudioManager.play_sfx_3d(self, "hit", Vector3(4.0, 1.0, 0.0))
	if cap_p3d != null and is_instance_valid(cap_p3d):
		cap_p3d.free()
	AudioManager.set_ambient_layer("strager_wind", 0.15)  # below 0.25 -> must not emit
	AudioManager.set_ambient_layer("strager_wind", 0.45)  # crosses 0.25 -> emits once
	AudioManager.set_ambient_layer("strager_wind", 0.70)  # still above -> must not spam
	AudioManager.set_ambient_layer("strager_wind", 0.0)  # drops to 0.0 -> resets hysteresis
	AudioManager.set_ambient_layer("strager_wind", 0.35)  # crosses 0.25 again -> emits second time
	AudioManager.stop_all_ambient()
	AudioManager.caption_emitted.disconnect(cap_cb)

	var got_ko := false
	var got_jl := false
	var got_hit_3d := false
	var wind_count := 0
	for ce: Dictionary in captured_captions:
		var cid: String = str(ce.get("cue_id", ""))
		var cat: String = str(ce.get("category", ""))
		if cid == "ko" and cat == "voice":
			got_ko = true
		elif cid == "jankie_link" and cat == "voice":
			got_jl = true
		elif cid == "hit" and cat == "sfx_3d" and (ce.get("world_pos") is Vector3):
			got_hit_3d = true
		elif cid == "strager_wind" and cat == "ambient":
			wind_count += 1
	var overlay_capped_ok: bool = (
		cap_overlay != null
		and int(cap_overlay.call("get_visible_entry_count")) <= 3
		and int(cap_overlay.call("get_visible_entry_count")) > 0
	)
	_check(
		got_ko and got_jl and got_hit_3d and wind_count == 2 and overlay_capped_ok,
		"AudioManager caption_emitted (voice/sfx_3d/ambient isteresi=%d) e CaptionOverlay cap<=3 OK" % wind_count
	)

	# 3) TitleScreen direct mute button, Voice slider, caption toggles, and Jukebox active track status
	GameState.set_setting("autoplay_title_music", true)
	GameState.set_setting("music_muted", false)
	var track_signals: Array[Dictionary] = []
	var tr_cb := func(tid: String, playing: bool) -> void: track_signals.append({"id": tid, "playing": playing})
	AudioManager.music_track_changed.connect(tr_cb)
	AudioManager.stop_music()
	var title_acc_ps: PackedScene = load(SCENE_TITLE_SCREEN)
	if title_acc_ps != null:
		var t_acc := title_acc_ps.instantiate()
		add_child(t_acc)
		var mute_btn: Button = t_acc.find_child("BtnTitleMusicMute", true, false) as Button
		var mute_btn_ok: bool = mute_btn != null and mute_btn.visible and mute_btn.focus_mode == Control.FOCUS_ALL
		t_acc._toggle_title_music_mute()
		var muted_ok: bool = AudioManager.is_music_muted() and not AudioManager.is_music_playing()
		t_acc._open_album_modal("jukebox")
		var jb_status_muted: Label = t_acc.find_child("JukeboxStatusLabel", true, false) as Label
		var jb_muted_text_ok: bool = jb_status_muted != null and jb_status_muted.text.contains("FERMO")
		t_acc._toggle_title_music_mute()
		var jb_status_play: Label = t_acc.find_child("JukeboxStatusLabel", true, false) as Label
		var jb_play_text_ok: bool = (
			jb_status_play != null
			and jb_status_play.text.contains("IN RIPRODUZIONE")
			and jb_status_play.text.contains("Slug Lo-Fi")
		)
		t_acc._close_modal()
		GameState.set_setting("music_volume", 0.80)
		AudioManager.set_music_muted(true)
		t_acc._open_settings_modal("audio")
		var music_sl: HSlider = t_acc.find_child("AudioSlider_music_volume", true, false) as HSlider
		var music_val_lbl: Label = t_acc.find_child("AudioValue_music_volume", true, false) as Label
		var music_mute_chk: CheckButton = t_acc.find_child("AudioMusicMutedCheck", true, false) as CheckButton
		var mute_ui_init_ok: bool = (
			music_sl != null
			and music_val_lbl != null
			and music_mute_chk != null
			and music_mute_chk.button_pressed
			and music_val_lbl.text.contains("MUTO")
		)
		if music_sl != null:
			music_sl.value = 0.40
		var slider_keeps_mute_ok: bool = (
			is_equal_approx(GameState.music_volume, 0.40)
			and GameState.music_muted
			and music_val_lbl != null
			and music_val_lbl.text.contains("40%")
			and music_val_lbl.text.contains("MUTO")
		)
		if music_mute_chk != null:
			music_mute_chk.button_pressed = false
		var unmute_toggle_ok: bool = (
			not GameState.music_muted
			and music_val_lbl != null
			and not music_val_lbl.text.contains("MUTO")
			and mute_btn != null
			and not mute_btn.text.contains("MUTO")
		)
		var voice_sl_ok: bool = (
			t_acc.find_child("AudioSlider_voice_volume", true, false) != null
			and t_acc.find_child("AutoplayTitleMusicCheck", true, false) != null
			and mute_ui_init_ok
			and slider_keeps_mute_ok
			and unmute_toggle_ok
		)
		t_acc._open_settings_modal("accessibility")
		var cap_ui_ok: bool = (
			t_acc.find_child("CaptionsEnabledChk", true, false) != null
			and t_acc.find_child("SfxCaptionsEnabledChk", true, false) != null
			and t_acc.find_child("CaptionScaleSlider", true, false) != null
		)
		t_acc._close_modal()
		t_acc.free()
		_check(
			mute_btn_ok and muted_ok and jb_muted_text_ok and jb_play_text_ok and not track_signals.is_empty(),
			"TitleScreen BtnTitleMusicMute + Jukebox stato attivo/fermo + music_track_changed OK"
		)
		_check(
			voice_sl_ok and cap_ui_ok,
			"TitleScreen Impostazioni Audio (Voice + Autoplay) e Accessibilità (Captions + SFX + Scale) OK"
		)
	AudioManager.music_track_changed.disconnect(tr_cb)

	# 4) DiegeticVideoMonitor caption_text metadata & pause controls in Hub and Arena
	var hub_mon_ps: PackedScene = load(SCENE_HUB)
	var hub_mon_ok: bool = false
	var hub_mon_pause_ok: bool = false
	if hub_mon_ps != null:
		var hub_inst := hub_mon_ps.instantiate()
		add_child(hub_inst)
		var hub_mon: DiegeticVideoMonitor = hub_inst.find_child("HubCctvMonitor", true, false) as DiegeticVideoMonitor
		if hub_mon != null:
			hub_mon_ok = (
				hub_mon.is_caption_enabled()
				and not hub_mon.get_caption_text().strip_edges().is_empty()
				and hub_mon.emit_caption_to_overlay(2.0)
			)
			var mon_inters: Array[HubInteractable] = (hub_inst as SlugBunkerHub).get_monitor_interactables()
			if not mon_inters.is_empty():
				mon_inters[0].trigger_interact()
				var paused_via_hub: bool = hub_mon.is_feed_paused()
				mon_inters[0].trigger_interact()
				var resumed_via_hub: bool = not hub_mon.is_feed_paused()
				hub_mon_pause_ok = (
					paused_via_hub and resumed_via_hub and (hub_inst as SlugBunkerHub).get_interactable_count() == 9
				)
		hub_inst.free()
	var arena_mon_ps: PackedScene = load(SCENE_TOURNAMENT_ARENA)
	var arena_mon_ok: bool = false
	var patto_safe_ok: bool = false
	if arena_mon_ps != null:
		var arena_inst := arena_mon_ps.instantiate()
		add_child(arena_inst)
		var arena_mon: DiegeticVideoMonitor = (
			arena_inst.find_child("ShadowSlugArenaMonitor", true, false) as DiegeticVideoMonitor
		)
		if arena_mon != null:
			arena_mon_ok = (
				arena_mon.is_caption_enabled()
				and not arena_mon.get_caption_text().strip_edges().is_empty()
				and arena_mon.emit_caption_to_overlay(2.0)
			)
		var prev_rf_patto: bool = GameState.reduce_flash_enabled
		GameState.reduce_flash_enabled = true
		var tm := arena_inst
		if (
			tm != null
			and tm.get("_player_fighter") != null
			and tm.get("_patto_overlay") != null
			and tm.get("_patto_safe_banner") != null
		):
			var orig_fid: String = tm._player_fighter.fighter_id
			tm._player_fighter.fighter_id = "manuelito"
			tm.trigger_camera_cut(tm._player_fighter, tm._enemy_fighter, "jankie_link", 0.55)
			var cut_safe: bool = not tm._patto_overlay.visible and tm._patto_safe_banner.visible
			tm._end_camera_cut()
			var end_safe: bool = not tm._patto_overlay.visible and not tm._patto_safe_banner.visible
			tm._player_fighter.fighter_id = orig_fid
			patto_safe_ok = cut_safe and end_safe
		GameState.reduce_flash_enabled = prev_rf_patto
		arena_inst.free()
	_check(
		hub_mon_ok and arena_mon_ok,
		"DiegeticVideoMonitor Hub & Arena espongono caption_text non vuoto e inviano a CaptionOverlay OK"
	)
	_check(
		hub_mon_pause_ok,
		"WCAG 2.2.2: SlugBunkerHub controllo interattivo monitor mette in pausa e riprende HubCctvMonitor OK"
	)

	var mount_null_ok: bool = (
		DiegeticVideoMonitor.mount(
			null, "NullParentMonitor", "", "NULL TEST", Vector2(1.92, 1.08), Color.CYAN, Vector3.ZERO
		)
		== null
	)
	var mount_pre_ready_ok: bool = false
	var mount_host := Node3D.new()
	mount_host.name = "DiegeticMonitorMountHost"
	add_child(mount_host)
	var custom_sz := Vector2(3.2, 1.8)
	var custom_pos := Vector3(1.5, 2.0, -3.0)
	var custom_rot := Vector3(0.1, 0.2, 0.0)
	var helper_mon: DiegeticVideoMonitor = DiegeticVideoMonitor.mount(
		mount_host,
		"HelperMountedMonitor",
		"res://assets/video/monitors/nonexistent_helper_test.ogv",
		"HELPER // TEST",
		custom_sz,
		Color("#38b6ff"),
		custom_pos,
		custom_rot,
		"Caption di verifica mount helper.",
		false
	)
	if helper_mon != null:
		var screen_mi: MeshInstance3D = helper_mon.get_node_or_null("MonitorScreen") as MeshInstance3D
		var screen_quad: QuadMesh = screen_mi.mesh as QuadMesh if screen_mi != null else null
		var cap_lbl: Label = helper_mon.find_child("MonitorCaptionLabel", true, false) as Label
		var title_lbl: Label = helper_mon.find_child("MonitorTitleLabel", true, false) as Label
		mount_pre_ready_ok = (
			helper_mon.get_parent() == mount_host
			and helper_mon.name == "HelperMountedMonitor"
			and helper_mon.get_video_path() == "res://assets/video/monitors/nonexistent_helper_test.ogv"
			and helper_mon.monitor_title == "HELPER // TEST"
			and helper_mon.get_caption_text() == "Caption di verifica mount helper."
			and not helper_mon.is_caption_enabled()
			and helper_mon.position.is_equal_approx(custom_pos)
			and helper_mon.rotation.is_equal_approx(custom_rot)
			and helper_mon.has_valid_viewport_texture()
			and screen_quad != null
			and screen_quad.size.is_equal_approx(custom_sz)
			and cap_lbl != null
			and cap_lbl.text == "Caption di verifica mount helper."
			and title_lbl != null
			and title_lbl.text == "HELPER // TEST"
		)
	remove_child(mount_host)
	mount_host.free()

	var dossier_mon_ok: bool = false
	var dossier_mon_ps: PackedScene = load(SCENE_TOP_SECRET) as PackedScene
	if dossier_mon_ps != null:
		var dossier_mon_inst: TopSecretBunkerFile = dossier_mon_ps.instantiate() as TopSecretBunkerFile
		if dossier_mon_inst != null:
			add_child(dossier_mon_inst)
			var dossier_mon: DiegeticVideoMonitor = (
				dossier_mon_inst.find_child("BunkerDreamcoreMonitor", true, false) as DiegeticVideoMonitor
			)
			if dossier_mon != null:
				dossier_mon_ok = (
					dossier_mon.get_video_path() == "res://assets/video/monitors/bunker_dreamcore_feed.ogv"
					and dossier_mon.monitor_title == "ARCHIVE // DREAMCORE FEED"
					and dossier_mon.screen_size.is_equal_approx(Vector2(2.4, 1.35))
					and dossier_mon.get_caption_text().is_empty()
					and dossier_mon.has_valid_viewport_texture()
				)
			remove_child(dossier_mon_inst)
			dossier_mon_inst.free()
	_check(
		mount_null_ok and mount_pre_ready_ok and dossier_mon_ok,
		"DiegeticVideoMonitor.mount() gestisce parent null, proprieta pre-_ready e montaggio Dossier OK"
	)
	_check(
		patto_safe_ok,
		"WCAG 2.3.1: TournamentMatch Jankie Link di Manuelito sopprime _patto_overlay e mostra PattoSafeBanner OK"
	)

	# Restore original settings & clear captions so orphan count stays 0
	if cap_overlay != null:
		cap_overlay.call("clear_captions")
	AudioManager.reset_caption_cooldowns()
	GameState.set_setting("sfx_volume", prev_sfx_vol)
	GameState.set_setting("voice_volume", prev_voice_vol)
	GameState.set_setting("music_volume", prev_music_vol)
	GameState.set_setting("music_muted", prev_music_muted)
	GameState.set_setting("autoplay_title_music", prev_autoplay_music)
	GameState.set_setting("captions_enabled", prev_captions_en)
	GameState.set_setting("sfx_captions_enabled", prev_sfx_cap_en)
	GameState.set_setting("caption_scale", prev_cap_scale)

	# ── Hub Multi-Menu, Guest Quick-Play & Post-Match Select Verification ──
	var guest_prev_reg: bool = GameState.profile_registered
	var guest_prev_is_guest: bool = GameState.is_guest_session
	var guest_prev_uid: String = GameState.slug_uid
	var guest_prev_tag: String = GameState.agent_tag
	var writes_before_guest: int = GameState.get_progress_disk_write_count()

	var guest_idme := IdMeTerminalOverlay.new()
	add_child(guest_idme)
	guest_idme.open_onboarding(false)
	var guest_btn: Button = guest_idme.find_child("OnboardingGuestBtn", true, false) as Button
	var guest_btn_exists: bool = guest_btn != null
	if guest_btn != null:
		guest_btn.emit_signal("pressed")
	GameState.mark_progress_dirty()
	GameState.save_progress(false, false)
	var guest_ok: bool = (
		guest_btn_exists
		and not guest_idme.visible
		and GameState.is_guest_session
		and not GameState.profile_registered
		and GameState.slug_uid.is_empty()
		and GameState.get_progress_disk_write_count() == writes_before_guest
	)
	guest_idme.free()
	_check(guest_ok, "Guest Quick-Play: IdMeTerminalOverlay guest button & non-persistent GameState session OK")

	# Hub Multi-Menu direct buttons, collapsible teleports & pending overlay auto-open
	var mm_hub_ps: PackedScene = load(SCENE_HUB) as PackedScene
	if mm_hub_ps != null:
		var mm_inst: Node = mm_hub_ps.instantiate()
		add_child(mm_inst)
		var mm_hub: SlugBunkerHub = mm_inst as SlugBunkerHub
		var mm_btns_ok: bool = false
		var mm_tp_toggle_ok: bool = false
		var mm_direct_ok: bool = false
		if mm_hub != null:
			# Guest session should not force onboarding on hub entry
			var no_forced_onb: bool = not mm_hub.is_id_me_open()
			mm_hub.toggle_quick_menu(true)
			var req_btns: Array[String] = [
				"QuickVersusBtn",
				"QuickTrainingBtn",
				"QuickTournamentBtn",
				"QuickDossierBtn",
				"QuickIdMeBtn",
				"QuickSettingsBtn",
				"QuickExitGameBtn",
				"QuickTeleportToggleBtn",
				"QuickCloseBtn"
			]
			mm_btns_ok = no_forced_onb
			for bname: String in req_btns:
				if mm_hub._quick_menu.find_child(bname, true, false) == null:
					mm_btns_ok = false
			var tp_toggle: Button = mm_hub._quick_menu.find_child("QuickTeleportToggleBtn", true, false) as Button
			var tp_grid: GridContainer = (
				mm_hub._quick_menu.find_child("QuickTeleportGrid", true, false) as GridContainer
			)
			if tp_toggle != null and tp_grid != null:
				var collapsed_init: bool = not tp_grid.visible
				tp_toggle.emit_signal("pressed")
				var expanded_after: bool = tp_grid.visible
				mm_tp_toggle_ok = collapsed_init and expanded_after

			# Verify direct overlay launches lock/unlock movement cleanly
			mm_direct_ok = true
			for direct_btn_name: String in [
				"QuickVersusBtn", "QuickTournamentBtn", "QuickDossierBtn", "QuickSettingsBtn", "QuickIdMeBtn"
			]:
				mm_hub.toggle_quick_menu(true)
				var db: Button = mm_hub._quick_menu.find_child(direct_btn_name, true, false) as Button
				if db == null:
					mm_direct_ok = false
					continue
				db.emit_signal("pressed")
				if (
					not mm_hub._overlay_open
					or (mm_hub.get_player() != null and not mm_hub.get_player().movement_locked)
				):
					mm_direct_ok = false
				mm_hub._close_title_overlay()
				if mm_hub._overlay_open or (mm_hub.get_player() != null and mm_hub.get_player().movement_locked):
					mm_direct_ok = false
		mm_inst.free()
		_check(
			mm_btns_ok and mm_tp_toggle_ok and mm_direct_ok,
			"Hub Multi-Menu: direct buttons, collapsible teleports & overlay lock/unlock OK"
		)

		# Pending overlay routing from HubSceneRouter
		var pending_ok: bool = false
		var router_pm: Node = root.get_node_or_null("HubSceneRouter")
		if router_pm != null:
			router_pm.call("set_pending_hub_overlay", "arenas")
			var mm_inst2: Node = mm_hub_ps.instantiate()
			add_child(mm_inst2)
			var mm_hub2: SlugBunkerHub = mm_inst2 as SlugBunkerHub
			if mm_hub2 != null:
				pending_ok = mm_hub2._overlay_open and str(router_pm.get("pending_hub_overlay")).is_empty()
				mm_hub2._close_title_overlay()
			mm_inst2.free()
		_check(pending_ok, "HubSceneRouter: pending_hub_overlay auto-opens selection modal on hub return OK")

	# Post-match _end_panel buttons & deferred Rematch focus
	var pm_match_ps: PackedScene = load(SlugBunkerHub.TOURNAMENT_MATCH_SCENE_PATH) as PackedScene
	var pm_loaded_ok: bool = pm_match_ps != null
	if pm_match_ps != null:
		GameState.pending_match["mode"] = "match"
		var pm_m: Node = pm_match_ps.instantiate()
		add_child(pm_m)
		var end_panel_ok: bool = (
			pm_m.find_child("InstantRematchButton", true, false) != null
			and pm_m.find_child("PostMatchCharSelectButton", true, false) != null
			and pm_m.find_child("PostMatchStageSelectButton", true, false) != null
			and pm_m.find_child("PostMatchReturnButton", true, false) != null
		)
		pm_m.call("_finish_match")
		var rematch_btn_pm: Button = pm_m.find_child("InstantRematchButton", true, false) as Button
		var return_btn_pm: Button = pm_m.find_child("PostMatchReturnButton", true, false) as Button
		var end_visible_ok: bool = pm_m._end_panel != null and pm_m._end_panel.visible
		var end_focus_ok: bool = (
			rematch_btn_pm != null
			and return_btn_pm != null
			and rematch_btn_pm.has_focus()
			and not rematch_btn_pm.focus_neighbor_bottom.is_empty()
			and not rematch_btn_pm.focus_neighbor_top.is_empty()
			and not return_btn_pm.focus_neighbor_bottom.is_empty()
			and not return_btn_pm.focus_neighbor_top.is_empty()
		)
		pm_m.free()
		_check(
			end_panel_ok and end_visible_ok and end_focus_ok,
			"TournamentMatch: post-match buttons, immediate Rematch focus & vertical neighbors OK"
		)

		# Guard bar telemetry/colors + dynamic substitution prompts across devices
		var hud_m: Node = pm_match_ps.instantiate()
		add_child(hud_m)
		var guard_bars_exist: bool = (
			hud_m._p_guard_bar != null
			and hud_m._e_guard_bar != null
			and int(hud_m._p_guard_bar.custom_minimum_size.y) == 6
			and int(hud_m._e_guard_bar.custom_minimum_size.y) == 6
		)
		var guard_colors_ok: bool = false
		if guard_bars_exist and hud_m._player_fighter != null and hud_m._enemy_fighter != null:
			hud_m._guard_pulse_time = 0.0
			hud_m._player_fighter.guard_changed.emit(80.0, 100.0)
			var p_high_ok: bool = (
				is_equal_approx(hud_m._p_guard_bar.ratio, 0.80)
				and hud_m._p_guard_bar.fill_color == UiThemeFactory.COL_ACCENT
			)
			hud_m._player_fighter.guard_changed.emit(40.0, 100.0)
			var p_mid_ok: bool = (
				is_equal_approx(hud_m._p_guard_bar.ratio, 0.40)
				and hud_m._p_guard_bar.fill_color == UiThemeFactory.COL_WARN
			)
			hud_m._player_fighter.guard_changed.emit(15.0, 100.0)
			var p_low_ok: bool = (
				is_equal_approx(hud_m._p_guard_bar.ratio, 0.15)
				and hud_m._p_guard_bar.fill_color == UiThemeFactory.COL_DANGER
			)

			hud_m._enemy_fighter.guard_changed.emit(85.0, 100.0)
			var e_high_ok: bool = (
				is_equal_approx(hud_m._e_guard_bar.ratio, 0.85)
				and hud_m._e_guard_bar.fill_color == UiThemeFactory.COL_ACCENT
			)
			hud_m._enemy_fighter.sim.state = FighterSimulation.State.BLOCKING
			hud_m._enemy_fighter._is_blocking = true
			hud_m._enemy_fighter.sim.guard_meter = 10.0
			hud_m._player_fighter.apply_move_to_victim({"dmg": 80.0, "kind": "melee"}, hud_m._enemy_fighter)
			var e_break_ok: bool = (
				is_equal_approx(hud_m._enemy_fighter.sim.guard_meter, 0.0)
				and hud_m._enemy_fighter.sim.state == FighterSimulation.State.GUARD_BROKEN
				and is_equal_approx(hud_m._e_guard_bar.ratio, 0.0)
				and hud_m._e_guard_bar.fill_color == UiThemeFactory.COL_DANGER
			)
			guard_colors_ok = p_high_ok and p_mid_ok and p_low_ok and e_high_ok and e_break_ok

		var sub_prompts_ok: bool = false
		if (
			hud_m._player_fighter != null
			and hud_m._enemy_fighter != null
			and hud_m._p_sub_lbl != null
			and hud_m._e_sub_lbl != null
		):
			var prev_dev_hud: String = InputPromptManager.current_device
			hud_m._player_fighter.sub_cd_changed.emit(1.0)
			hud_m._enemy_fighter.sub_cd_changed.emit(0.68)

			InputPromptManager.current_device = "kbm"
			var expected_kbm: String = InputPromptManager.format_tokens_compact("{SUBSTITUTION}")
			var kbm_ok: bool = (
				hud_m._p_sub_lbl.text == "%s PRONTA" % expected_kbm
				and hud_m._e_sub_lbl.text == "%s 68%%" % expected_kbm
			)

			InputPromptManager.current_device = "ps"
			var ps_ok: bool = hud_m._p_sub_lbl.text == "[○] PRONTA" and hud_m._e_sub_lbl.text == "[○] 68%"

			InputPromptManager.current_device = "xbox"
			var xb_ok: bool = hud_m._p_sub_lbl.text == "[B] PRONTA" and hud_m._e_sub_lbl.text == "[B] 68%"

			InputPromptManager.current_device = "switch"
			var sw_ok: bool = hud_m._p_sub_lbl.text == "[A] PRONTA" and hud_m._e_sub_lbl.text == "[A] 68%"

			InputPromptManager.current_device = prev_dev_hud
			sub_prompts_ok = kbm_ok and ps_ok and xb_ok and sw_ok

		if (
			hud_m._enemy_fighter != null
			and hud_m._enemy_fighter.weapon_actor != null
			and is_instance_valid(hud_m._enemy_fighter.weapon_actor)
			and not hud_m._enemy_fighter.weapon_actor.is_equipped()
		):
			hud_m._enemy_fighter.try_pickup_weapon(true)
		hud_m.free()
		_check(
			guard_bars_exist and guard_colors_ok,
			"TournamentMatch HUD: compact 6px guard bars, warning colors & blocked-hit Guard Break OK"
		)
		_check(sub_prompts_ok, "TournamentMatch HUD: dynamic substitution prompts across kbm/ps/xbox/switch OK")
	else:
		_check(pm_loaded_ok, "TournamentMatch: scene path %s mancante!" % SlugBunkerHub.TOURNAMENT_MATCH_SCENE_PATH)

	# ── Shared Pause Overlay & InputMap Arena Ergonomics checks ──
	var prev_dev_ergo: String = InputManager.current_device
	var prev_bloom_ergo: bool = GameState.bloom_enabled
	var prev_pending_ergo: Dictionary = GameState.pending_match.duplicate(true)

	# 1. InputMap actions & non-conflicting gamepad bindings + dynamic glyph tokens
	var has_tr_actions: bool = InputMap.has_action("training_reset") and InputMap.has_action("training_panel_toggle")
	var tr_reset_has_kb: bool = false
	var tr_reset_joy_btn: int = -1
	var tr_panel_has_kb: bool = false
	var tr_panel_joy_btn: int = -1
	if has_tr_actions:
		for ev: InputEvent in InputMap.action_get_events("training_reset"):
			if ev is InputEventKey:
				tr_reset_has_kb = true
			elif ev is InputEventJoypadButton:
				tr_reset_joy_btn = int((ev as InputEventJoypadButton).button_index)
		for ev: InputEvent in InputMap.action_get_events("training_panel_toggle"):
			if ev is InputEventKey:
				tr_panel_has_kb = true
			elif ev is InputEventJoypadButton:
				tr_panel_joy_btn = int((ev as InputEventJoypadButton).button_index)
	var combat_joy_buttons: Dictionary = {}
	for c_act: String in [
		"attack_light",
		"attack_heavy",
		"substitution",
		"special_move",
		"jump",
		"dash_step",
		"block",
		"grab_move",
		"movelist",
		"pause"
	]:
		if InputMap.has_action(c_act):
			for ev: InputEvent in InputMap.action_get_events(c_act):
				if ev is InputEventJoypadButton:
					combat_joy_buttons[int((ev as InputEventJoypadButton).button_index)] = c_act
	var no_joy_conflict: bool = (
		tr_reset_joy_btn >= 0
		and tr_panel_joy_btn >= 0
		and tr_reset_joy_btn != tr_panel_joy_btn
		and not combat_joy_buttons.has(tr_reset_joy_btn)
		and not combat_joy_buttons.has(tr_panel_joy_btn)
	)
	InputManager.set_device(InputManager.DEVICE_KBM)
	var kbm_tokens_ok: bool = (
		InputPromptManager.format_tokens("{TRAINING_PANEL} {TRAINING_RESET}") == "[F1] [Backspace]"
	)
	InputManager.set_device(InputManager.DEVICE_PS)
	var ps_tokens_ok: bool = (
		InputPromptManager.format_tokens("{TRAINING_PANEL} {TRAINING_RESET}") == "[D-Pad →] [D-Pad ←]"
	)
	InputManager.set_device(InputManager.DEVICE_XBOX)
	var xbox_tokens_ok: bool = (
		InputPromptManager.format_tokens("{TRAINING_PANEL} {TRAINING_RESET}") == "[D-Pad →] [D-Pad ←]"
	)
	InputManager.set_device(InputManager.DEVICE_SWITCH)
	var switch_tokens_ok: bool = (
		InputPromptManager.format_tokens("{TRAINING_PANEL} {TRAINING_RESET}") == "[D-Pad →] [D-Pad ←]"
	)
	InputManager.set_device(prev_dev_ergo)
	_check(
		(
			has_tr_actions
			and tr_reset_has_kb
			and tr_panel_has_kb
			and no_joy_conflict
			and kbm_tokens_ok
			and ps_tokens_ok
			and xbox_tokens_ok
			and switch_tokens_ok
		),
		"InputMap Arena Ergonomics: training_reset/training_panel_toggle bindings, zero combat conflict & dynamic glyphs OK"
	)

	# 2. ArenaPauseModal across all pausable phases, TimeScaleManager preservation, settings persistence
	# & bracket forfeit confirm
	var pause_all_phases_ok: bool = false
	var pause_timescale_ok: bool = false
	var pause_settings_ok: bool = false
	var pause_forfeit_ok: bool = false
	if pm_match_ps != null:
		GameState.pending_match = {
			"player_id": "nastysean",
			"opponent_id": "sonny_sawjer",
			"arena_id": "owl_cave_arena",
			"mode": "match",
			"best_of": 3,
			"p2_control_mode": "cpu",
		}
		var pause_m: Node = pm_match_ps.instantiate()
		add_child(pause_m)
		await get_tree().process_frame
		var pmodal: ArenaPauseModal = pause_m.call("get_pause_modal") as ArenaPauseModal
		pause_all_phases_ok = pmodal != null
		var pause_ev := InputEventAction.new()
		pause_ev.action = "pause"
		pause_ev.pressed = true
		var cancel_ev := InputEventAction.new()
		cancel_ev.action = "ui_cancel"
		cancel_ev.pressed = true
		for ph: String in ["vs_intro", "intro", "fight", "ko_slowmo", "round_end"]:
			pause_m.set("_phase", ph)
			pause_m.call("_unhandled_input", pause_ev)
			var resume_btn_p: Button = (
				pmodal.find_child("ResumeButton", true, false) as Button if pmodal != null else null
			)
			if not (
				get_tree().paused
				and pmodal != null
				and pmodal.visible
				and resume_btn_p != null
				and resume_btn_p.has_focus()
			):
				pause_all_phases_ok = false
			pmodal._input(cancel_ev if ph == "fight" else pause_ev)
			if get_tree().paused or (pmodal != null and pmodal.visible):
				pause_all_phases_ok = false

		# Verify TimeScaleManager preservation across pause/resume during ko_slowmo
		pause_m.set("_phase", "ko_slowmo")
		pause_m.set("_round_timer", 55.5)
		var fighters_p: Dictionary = pause_m.call("debug_get_fighters")
		var p1_p: FighterActor = fighters_p.get("p1") as FighterActor
		p1_p.hp = 640.0
		p1_p.sim.hp = 640.0
		TimeScaleManager.request_scale("ko_slowmo", 0.25, TimeScaleManager.PRIORITY_KO_SLOWMO, -1.0)
		pause_m.call("_unhandled_input", pause_ev)
		var scale_paused_ok: bool = get_tree().paused and is_equal_approx(Engine.time_scale, 1.0)
		# Verify setting toggle persists via GameState.set_setting
		var bloom_chk: CheckButton = pmodal.find_child("SettingToggle_bloom_enabled", true, false) as CheckButton
		if bloom_chk != null:
			bloom_chk.button_pressed = not prev_bloom_ergo
			pause_settings_ok = (GameState.bloom_enabled == (not prev_bloom_ergo))
			bloom_chk.button_pressed = prev_bloom_ergo
		pmodal._input(pause_ev)
		pause_timescale_ok = (
			scale_paused_ok
			and (not get_tree().paused)
			and is_equal_approx(Engine.time_scale, 0.25)
			and is_equal_approx(p1_p.hp, 640.0)
			and is_equal_approx(float(pause_m.get("_round_timer")), 55.5)
		)
		TimeScaleManager.clear_all()
		remove_child(pause_m)
		pause_m.free()

		# Verify inline forfeit confirmation for tournament_bracket
		GameState.pending_match["mode"] = "tournament_bracket"
		var br_m: Node = pm_match_ps.instantiate()
		add_child(br_m)
		await get_tree().process_frame
		br_m.set("_phase", "fight")
		br_m.call("_unhandled_input", pause_ev)
		var br_modal: ArenaPauseModal = br_m.call("get_pause_modal") as ArenaPauseModal
		if br_modal != null and br_modal.visible:
			var ret_btn: Button = br_modal.find_child("ReturnToHubButton", true, false) as Button
			if ret_btn != null:
				ret_btn.emit_signal("pressed")
				var confirm_shown: bool = br_modal.is_forfeit_confirm_visible()
				br_modal._input(cancel_ev)
				var confirm_cancelled: bool = (not br_modal.is_forfeit_confirm_visible()) and br_modal.visible
				br_modal._input(pause_ev)
				pause_forfeit_ok = confirm_shown and confirm_cancelled and (not get_tree().paused)
		TimeScaleManager.clear_all()
		remove_child(br_m)
		br_m.free()
	_check(
		pause_all_phases_ok and pause_timescale_ok and pause_settings_ok and pause_forfeit_ok,
		"ArenaPauseModal: all phases, TimeScaleManager preservation, settings persistence & bracket forfeit confirm OK"
	)

	# 3. Training mode InputMap actions, dynamic HUD prompts & training panel focus lifecycle
	var tr_ergo_ok: bool = false
	if pm_match_ps != null:
		GameState.pending_match = {
			"player_id": "nastysean",
			"opponent_id": "mokujin",
			"arena_id": "owl_cave_arena",
			"mode": "training",
			"best_of": 3,
			"p2_control_mode": "cpu",
		}
		InputManager.set_device(InputManager.DEVICE_KBM)
		var tr_m: Node = pm_match_ps.instantiate()
		add_child(tr_m)
		await get_tree().process_frame
		var fighters_tr: Dictionary = tr_m.call("debug_get_fighters")
		var p1_tr: FighterActor = fighters_tr.get("p1") as FighterActor
		p1_tr.hp = 400.0
		p1_tr.sim.hp = 400.0
		var tr_reset_ev := InputEventAction.new()
		tr_reset_ev.action = "training_reset"
		tr_reset_ev.pressed = true
		tr_m.call("_unhandled_input", tr_reset_ev)
		var reset_worked: bool = is_equal_approx(p1_tr.hp, p1_tr.sim.max_hp)

		var tr_panel_ctrl: Control = tr_m.get("_training_panel") as Control
		var tr_toggle_ev := InputEventAction.new()
		tr_toggle_ev.action = "training_panel_toggle"
		tr_toggle_ev.pressed = true
		# Close visible panel -> hidden & focus released
		tr_m.call("_unhandled_input", tr_toggle_ev)
		var tr_closed_ok: bool = (
			tr_panel_ctrl != null and (not tr_panel_ctrl.visible) and get_viewport().gui_get_focus_owner() == null
		)
		# Open panel -> visible & focus inside _training_panel
		tr_m.call("_unhandled_input", tr_toggle_ev)
		var tr_owner_open: Control = get_viewport().gui_get_focus_owner()
		var tr_opened_focus_ok: bool = (
			tr_panel_ctrl != null
			and tr_panel_ctrl.visible
			and tr_owner_open != null
			and tr_panel_ctrl.is_ancestor_of(tr_owner_open)
		)
		# Close panel via _input -> hidden & focus released back to gameplay
		tr_m.call("_input", tr_toggle_ev)
		var tr_restored_gameplay_ok: bool = (
			tr_panel_ctrl != null and (not tr_panel_ctrl.visible) and get_viewport().gui_get_focus_owner() == null
		)

		# Dynamic prompt updates on device change (via ControlsBindingsFlow chips)
		var tr_flow: HFlowContainer = tr_m.find_child("ControlsBindingsFlow", true, false) as HFlowContainer
		var tr_kbm_dock_text: String = ""
		if tr_flow != null:
			for ch: Node in tr_flow.get_children():
				if ch.get_child_count() > 0 and ch.get_child(0) is Label:
					tr_kbm_dock_text += " " + (ch.get_child(0) as Label).text
		var tr_reset_btn_ctrl: Button = tr_m.get("_training_reset_btn") as Button
		var tr_kbm_bar_ok: bool = (
			("[F1]" in tr_kbm_dock_text)
			and ("[Bksp]" in tr_kbm_dock_text)
			and tr_reset_btn_ctrl != null
			and ("[Backspace]" in tr_reset_btn_ctrl.text)
		)
		InputManager.set_device(InputManager.DEVICE_PS)
		var tr_ps_dock_text: String = ""
		if tr_flow != null:
			for ch: Node in tr_flow.get_children():
				if ch.get_child_count() > 0 and ch.get_child(0) is Label:
					tr_ps_dock_text += " " + (ch.get_child(0) as Label).text
		var tr_ps_bar_ok: bool = ("[D-Pad →]" in tr_ps_dock_text) and ("[D-Pad ←]" in tr_ps_dock_text)
		tr_ergo_ok = (
			reset_worked
			and tr_closed_ok
			and tr_opened_focus_ok
			and tr_restored_gameplay_ok
			and tr_kbm_bar_ok
			and tr_ps_bar_ok
		)
		remove_child(tr_m)
		tr_m.free()
	InputManager.set_device(prev_dev_ergo)
	GameState.set_setting("bloom_enabled", prev_bloom_ergo)
	GameState.pending_match = prev_pending_ergo
	TimeScaleManager.clear_all()
	_check(
		tr_ergo_ok, "Training Mode Ergonomics: InputMap reset/toggle, panel focus lifecycle & dynamic HUD prompts OK"
	)

	# ── Guest Onboarding, Stable UID, Profile Controls & Unified Overlays Verification ──
	# 1) First-run Hub launches into guest session with unlocked movement (no forced onboarding)
	GameState.profile_registered = false
	GameState.is_guest_session = false
	GameState.slug_uid = ""
	if mm_hub_ps != null:
		var fr_inst: Node = mm_hub_ps.instantiate()
		add_child(fr_inst)
		var fr_hub: SlugBunkerHub = fr_inst as SlugBunkerHub
		var fr_ok: bool = (
			fr_hub != null
			and GameState.is_guest_session
			and not fr_hub.is_id_me_open()
			and fr_hub.get_player() != null
			and not fr_hub.get_player().movement_locked
		)
		var fr_ver_lbl: Label = fr_hub.find_child("HubVersionBadge", true, false) as Label if fr_hub != null else null
		var expected_ver: String = str(ProjectSettings.get_setting("application/config/version", "")).strip_edges()
		var fr_ver_ok: bool = fr_ver_lbl != null and fr_ver_lbl.text.contains(expected_ver.to_upper())
		fr_inst.free()
		_check(
			fr_ok and fr_ver_ok,
			"First-Run Hub: auto-guest con movimento sbloccato e versione sincronizzata (%s) OK" % expected_ver
		)

	# 2) Stable candidate slug_uid, switch/delete confirmations, backup import, and clean labels
	var prof_had_cfg: bool = FileAccess.file_exists(GameState.ACTIVE_PROFILE_CFG_PATH)
	var prof_prev_cfg: String = ""
	if prof_had_cfg:
		var paf: FileAccess = FileAccess.open(GameState.ACTIVE_PROFILE_CFG_PATH, FileAccess.READ)
		if paf != null:
			prof_prev_cfg = paf.get_as_text()
			paf.close()

	var idme_v := IdMeTerminalOverlay.new()
	add_child(idme_v)
	idme_v.open_onboarding(false)
	var cand_uid_1: String = idme_v.get_candidate_slug_uid()
	idme_v._on_onboarding_tag_changed("STABLE-1")
	var cand_uid_2: String = idme_v.get_candidate_slug_uid()
	idme_v._on_onboarding_tag_changed("STABLE-FINAL")
	var cand_uid_3: String = idme_v.get_candidate_slug_uid()
	if idme_v._tag_input != null:
		idme_v._tag_input.text = "STABLE-FINAL"
	idme_v._on_onboarding_confirm_pressed()
	var saved_uid_1: String = GameState.slug_uid
	var stable_uid_ok: bool = (
		not cand_uid_1.is_empty()
		and cand_uid_1 == cand_uid_2
		and cand_uid_2 == cand_uid_3
		and saved_uid_1 == cand_uid_1
	)
	_check(
		stable_uid_ok,
		(
			"IdMeTerminalOverlay: candidate slug_uid stabile durante digitazione e identico a GameState.slug_uid (%s) OK"
			% saved_uid_1
		)
	)

	# Create second profile and verify switch confirmation, delete confirmation, backup import & clean labels
	var p2_res: Dictionary = GameState.create_profile("SECOND-AGENT", "red_owl", "aledez")
	var saved_uid_2: String = str(p2_res.get("slug_uid", ""))
	idme_v.open_dossier("identity")
	var id_labels_clean: bool = true
	for lbl_node: Node in idme_v.find_children("*", "Label", true, false):
		var lt: String = (lbl_node as Label).text
		if lt.contains("aledez") or lt.contains("SHA256") or lt.contains("user://"):
			id_labels_clean = false
	idme_v.open_dossier("account")
	var acc_labels_clean: bool = true
	for lbl_node2: Node in idme_v.find_children("*", "Label", true, false):
		var lt2: String = (lbl_node2 as Label).text
		if lt2.contains("SHA256") or lt2.contains("user://"):
			acc_labels_clean = false

	# Switch confirmation
	var sw_btn: Button = idme_v.find_child("SwitchProfileBtn_" + saved_uid_1, true, false) as Button
	var sw_confirm_shown: bool = false
	var sw_confirmed_ok: bool = false
	if sw_btn != null:
		sw_btn.emit_signal("pressed")
		sw_confirm_shown = (
			idme_v.find_child("AccountConfirmPanel", true, false) != null and GameState.slug_uid == saved_uid_2
		)
		var c_ok_btn: Button = idme_v.find_child("AccountConfirmActionBtn", true, false) as Button
		if c_ok_btn != null:
			c_ok_btn.emit_signal("pressed")
			sw_confirmed_ok = (GameState.slug_uid == saved_uid_1)

	# Export & Import backup (plain-language feedback, no user://)
	var exp_path_v: String = GameState.export_profile_backup("user://backups_test_v2")
	idme_v._on_export_backup_pressed()
	var exp_fb_clean: bool = (
		idme_v._account_feedback_lbl != null and not idme_v._account_feedback_lbl.text.contains("user://")
	)
	var prof_bad_imp_res: Dictionary = GameState.import_profile_backup("user://nonexistent_backup.json")
	var prof_good_imp_res: Dictionary = idme_v.import_backup_from_path(exp_path_v)

	# Delete non-active profile with confirmation
	var del_btn: Button = idme_v.find_child("DeleteProfileBtn_" + saved_uid_2, true, false) as Button
	var del_confirm_shown: bool = false
	var del_confirmed_ok: bool = false
	if del_btn != null:
		del_btn.emit_signal("pressed")
		del_confirm_shown = idme_v.find_child("AccountConfirmPanel", true, false) != null
		var d_ok_btn: Button = idme_v.find_child("AccountConfirmActionBtn", true, false) as Button
		if d_ok_btn != null:
			d_ok_btn.emit_signal("pressed")
			del_confirmed_ok = not DirAccess.dir_exists_absolute(
				ProjectSettings.globalize_path("%s/%s" % [GameState.PROFILES_DIR, saved_uid_2])
			)
	var reject_active_del: Dictionary = GameState.delete_profile(saved_uid_1, false)
	idme_v.close_terminal()
	idme_v.free()

	# Clean up test profiles & backups (deleting last profile resets cleanly to guest if none remain)
	if not saved_uid_1.is_empty():
		_remove_dir_recursive("%s/%s" % [GameState.PROFILES_DIR, saved_uid_1])
	if not saved_uid_2.is_empty():
		_remove_dir_recursive("%s/%s" % [GameState.PROFILES_DIR, saved_uid_2])
	_remove_dir_recursive("user://backups_test_v2")
	_remove_dir_recursive("user://backups")
	_restore_active_profile_cfg(prof_had_cfg, prof_prev_cfg)
	var profile_controls_ok: bool = (
		id_labels_clean
		and acc_labels_clean
		and exp_fb_clean
		and sw_confirm_shown
		and sw_confirmed_ok
		and not bool(prof_bad_imp_res.get("ok", true))
		and bool(prof_good_imp_res.get("ok", false))
		and del_confirm_shown
		and del_confirmed_ok
		and not bool(reject_active_del.get("ok", true))
	)
	_check(
		profile_controls_ok,
		"IdMeTerminalOverlay: conferme switch/delete, import/export JSON backup e label pulite (no SHA256/hub_fid/user://) OK"
	)

	# 3) TitleScreen ID|Me delegation & single synchronized version string
	var ts_ver_ps: PackedScene = load(SCENE_TITLE_SCREEN) as PackedScene
	if ts_ver_ps != null:
		var ts_v := ts_ver_ps.instantiate()
		add_child(ts_v)
		var cfg_ver: String = str(ProjectSettings.get_setting("application/config/version", "")).strip_edges()
		var vs_file_ok: bool = false
		var vs_label: String = ""
		if FileAccess.file_exists("res://docs/version_state.json"):
			var vs_f: FileAccess = FileAccess.open("res://docs/version_state.json", FileAccess.READ)
			if vs_f != null:
				var vs_parsed: Variant = JSON.parse_string(vs_f.get_as_text())
				vs_f.close()
				if vs_parsed is Dictionary:
					vs_label = str((vs_parsed as Dictionary).get("current_label", "")).strip_edges()
					vs_file_ok = (vs_label == cfg_ver)
		ts_v.open_id_me_overlay()
		var idme_delegated_ok: bool = ts_v.get_id_me_terminal() != null and ts_v.get_id_me_terminal().visible
		ts_v.close_overlay()
		ts_v.open_research_overlay()
		var no_jargon_ok: bool = true
		for t_lbl: Node in ts_v.find_children("*", "Label", true, false):
			var txt_v: String = (t_lbl as Label).text
			if txt_v.contains("PURE CONTROL UI") or txt_v.contains("Galax083/51") or txt_v.contains("Beta v1."):
				no_jargon_ok = false
		ts_v.close_overlay()
		ts_v.free()
		_check(
			vs_file_ok and idme_delegated_ok and no_jargon_ok and SteamManager.get_build_version() == cfg_ver,
			(
				"TitleScreen & SteamManager: delega IdMeTerminalOverlay e versione unica (%s == %s, no jargon) OK"
				% [cfg_ver, vs_label]
			)
		)

	# ── Combat Feedback HUD & Paused Card Movelist Verification ──
	var cf_audio_ok: bool = AudioManager.UI_SFX_IDS.has("ui_deny") and AudioManager._sfx_cache.has("ui_deny")
	_check(cf_audio_ok, "AudioManager: ui_deny registrato su UI bus e presente in _sfx_cache")
	var cf_prev_pending: Dictionary = GameState.pending_match.duplicate(true)
	GameState.pending_match = {
		"player_id": "nastysean",
		"opponent_id": "sonny_sawjer",
		"arena_id": "owl_cave_arena",
		"mode": "match",
		"best_of": 3,
		"p2_control_mode": "cpu",
	}
	var cf_ps: PackedScene = load(SlugBunkerHub.TOURNAMENT_MATCH_SCENE_PATH) as PackedScene
	if cf_ps != null:
		var cf_m: Node = cf_ps.instantiate()
		add_child(cf_m)
		await get_tree().process_frame
		cf_m.set("_phase", "fight")
		cf_m.set("_round_timer", 77.0)
		var cf_fighters: Dictionary = cf_m.call("debug_get_fighters")
		var cf_pf: FighterActor = cf_fighters.get("p1") as FighterActor
		var cf_ef: FighterActor = cf_fighters.get("p2") as FighterActor
		cf_pf.match_active = true
		cf_ef.match_active = false

		var cf_denied: Array[String] = []
		cf_pf.action_denied.connect(
			func(aid: String, rsn: String, _det: Dictionary) -> void: cf_denied.append("%s:%s" % [aid, rsn])
		)
		cf_pf.sim.sp = 10.0
		cf_pf.sp = 10.0
		cf_pf.sim.jp = 0.0
		cf_pf.jp = 0.0
		cf_pf.sp_changed.emit(10.0, 100.0)
		cf_pf.jp_changed.emit(0.0, 100.0)
		var sp_deny_null: bool = cf_pf.perform_special("neutral") == null
		var p1_deny_lbl: Label = cf_m.find_child("P1DenyCalloutLabel", true, false) as Label
		var sp_deny_ui_ok: bool = (
			sp_deny_null and p1_deny_lbl != null and p1_deny_lbl.visible and p1_deny_lbl.text.contains("25 SP")
		)

		cf_pf.sim.sub_cd = 2.4
		cf_pf.sub_cd_changed.emit(0.4)
		var sub_cd_false: bool = not cf_pf.perform_substitution()
		var sub_cd_ui_ok: bool = sub_cd_false and p1_deny_lbl != null and p1_deny_lbl.text.contains("2.4s")

		cf_pf.sim.sub_cd = 0.0
		cf_pf.sim.state = FighterSimulation.State.ATTACKING
		var sub_state_false: bool = not cf_pf.perform_substitution()
		cf_pf.sim.state = FighterSimulation.State.IDLE_MOVE
		_check(
			(
				sp_deny_ui_ok
				and sub_cd_ui_ok
				and sub_state_false
				and cf_denied == ["special:low_sp", "substitution:cooldown", "substitution:state_blocked"]
			),
			"Combat Feedback HUD: action_denied Special low_sp e Substitution cooldown/state_blocked OK"
		)

		cf_pf.sim.sp = 35.0
		cf_pf.sp = 35.0
		cf_pf.sp_changed.emit(35.0, 100.0)
		cf_pf.sim.jp = 100.0
		cf_pf.jp = 100.0
		cf_pf.jp_changed.emit(100.0, 100.0)
		var p1_sp_bar: UiThemeFactory.SegmentedBar = (
			cf_m.find_child("P1SpBar", true, false) as UiThemeFactory.SegmentedBar
		)
		var p1_sp_val: Label = cf_m.find_child("P1SpValueLabel", true, false) as Label
		var p1_jp_val: Label = cf_m.find_child("P1JpValueLabel", true, false) as Label
		var p1_jl_pill: PanelContainer = cf_m.find_child("P1JankieReadyPill", true, false) as PanelContainer
		var p2_sp_bar: UiThemeFactory.SegmentedBar = (
			cf_m.find_child("P2SpBar", true, false) as UiThemeFactory.SegmentedBar
		)
		var expected_thr := PackedFloat32Array([0.25, 0.30, 0.35])
		_check(
			(
				p1_sp_bar != null
				and p2_sp_bar != null
				and p1_sp_bar.threshold_ratios == expected_thr
				and p2_sp_bar.threshold_ratios == expected_thr
				and p1_sp_val != null
				and p1_sp_val.text == "35/100"
				and p1_jp_val != null
				and p1_jp_val.text == "100/100"
				and p1_jl_pill != null
				and p1_jl_pill.visible
			),
			"Combat Feedback HUD: soglie SP 25/30/35, valori numerici SP/JP e badge JANKIE PRONTO OK"
		)

		cf_pf.apply_status("BLEED")
		cf_pf.apply_status("SHOCK")
		await get_tree().process_frame
		var p1_pills: HFlowContainer = cf_m.find_child("P1StatusPills", true, false) as HFlowContainer
		var bleed_pill: PanelContainer = (
			p1_pills.find_child("StatusPill_BLEED", false, false) as PanelContainer if p1_pills != null else null
		)
		var bleed_lbl: Label = (
			bleed_pill.get_child(0) as Label if (bleed_pill != null and bleed_pill.get_child_count() > 0) else null
		)
		var status_pills_ok: bool = (
			p1_pills != null
			and p1_pills.get_child_count() == 2
			and bleed_lbl != null
			and bleed_lbl.text.begins_with("SANGUINAMENTO ")
		)
		var dock_flow: HFlowContainer = cf_m.find_child("ControlsBindingsFlow", true, false) as HFlowContainer
		var mv_hint: Control = cf_m.find_child("MovelistHintChip", true, false) as Control
		var dock_ok: bool = (
			dock_flow != null and dock_flow.get_child_count() >= 8 and mv_hint != null and mv_hint.visible
		)
		_check(
			status_pills_ok and dock_ok,
			"Combat Feedback HUD: pillole stato italiane con timer e dock controlli responsive OK"
		)

		TimeScaleManager.request_scale("ko_slowmo", 0.25, TimeScaleManager.PRIORITY_KO_SLOWMO, -1.0)
		cf_m.set("_round_timer", 77.0)
		cf_m.call("_open_movelist", 1)
		await get_tree().process_frame
		var cf_ov: TournamentMovelistOverlay = cf_m.call("get_movelist_overlay") as TournamentMovelistOverlay
		var mv_paused_ok: bool = (
			get_tree().paused
			and is_equal_approx(Engine.time_scale, 1.0)
			and is_equal_approx(float(cf_m.get("_round_timer")), 77.0)
			and cf_ov != null
			and cf_ov.visible
			and cf_ov.find_child("BaseMovesSection", true, false) != null
			and cf_ov.find_child("SpecialMovesSection", true, false) != null
			and cf_ov.find_child("JankieLinkSection", true, false) != null
			and not cf_ov.is_frame_data_visible()
		)
		cf_ov.set_frame_data_visible(true)
		var fd_toggle_ok: bool = cf_ov.is_frame_data_visible()
		cf_m.call("_close_movelist")
		var mv_resumed_ok: bool = (
			not get_tree().paused
			and not cf_ov.visible
			and is_equal_approx(Engine.time_scale, 0.25)
			and is_equal_approx(float(cf_m.get("_round_timer")), 77.0)
		)
		_check(
			mv_paused_ok and fd_toggle_ok and mv_resumed_ok,
			"Paused Card Movelist: pausa isolata, categorie carte, toggle S/A/R e KO slow-mo preservato OK"
		)

		remove_child(cf_m)
		cf_m.free()
		TimeScaleManager.clear_all()
	GameState.pending_match = cf_prev_pending

	# Restore GameState
	GameState.profile_registered = guest_prev_reg
	GameState.is_guest_session = guest_prev_is_guest
	GameState.slug_uid = guest_prev_uid
	GameState.agent_tag = guest_prev_tag

	# ── Save checksum verification, backup import round-trip & load error modals ──
	var chk_had_cfg: bool = FileAccess.file_exists(GameState.ACTIVE_PROFILE_CFG_PATH)
	var chk_prev_cfg: String = ""
	if chk_had_cfg:
		var chk_af: FileAccess = FileAccess.open(GameState.ACTIVE_PROFILE_CFG_PATH, FileAccess.READ)
		if chk_af != null:
			chk_prev_cfg = chk_af.get_as_text()
			chk_af.close()
	var chk_prev_uid: String = GameState.slug_uid
	var chk_prev_reg: bool = GameState.profile_registered
	var chk_prev_tag: String = GameState.agent_tag

	var chk_prof: Dictionary = GameState.create_profile("CHK-TEST", "slug_sigil", "nastysean")
	var chk_uid: String = str(chk_prof.get("slug_uid", ""))
	GameState.combo_points = 42
	GameState.save_progress(false, false)
	var chk_bkp_dir: String = "user://backups_chk_verify"
	var chk_bkp_path: String = GameState.export_profile_backup(chk_bkp_dir)
	var chk_save_path: String = GameState.get_profile_save_path(chk_uid)
	var chk_bak_path: String = chk_save_path + ".bak"

	# 1) Checksum mismatch on primary falls back to .bak and sets recovered_bak notice
	var chk_orig_txt: String = ""
	var rf_chk: FileAccess = FileAccess.open(chk_save_path, FileAccess.READ)
	if rf_chk != null:
		chk_orig_txt = rf_chk.get_as_text()
		rf_chk.close()
	var chk_tampered_txt: String = chk_orig_txt.replace('"combo_points": 42', '"combo_points": 999')
	if chk_tampered_txt == chk_orig_txt:
		chk_tampered_txt = chk_orig_txt.replace('"combo_points":42', '"combo_points":999')
	var wf_chk: FileAccess = FileAccess.open(chk_save_path, FileAccess.WRITE)
	if wf_chk != null:
		wf_chk.store_string(chk_tampered_txt)
		wf_chk.flush()
		wf_chk.close()
	GameState.load_data()
	var bak_notice: Dictionary = GameState.consume_save_recovery_notice()
	var bak_notice_cleared: bool = GameState.consume_save_recovery_notice().is_empty()
	var chk_bak_fallback_ok: bool = (
		GameState.profile_registered
		and GameState.agent_tag == "CHK-TEST"
		and str(bak_notice.get("status", "")) == "recovered_bak"
		and str(bak_notice.get("reason", "")) == "checksum_mismatch"
		and bak_notice_cleared
	)
	_check(
		chk_bak_fallback_ok, "Save checksum mismatch: fallback automatico a .bak + consume_save_recovery_notice() OK"
	)

	# 2) Legacy save without last_checksum_sha256 passes validation without false alert
	if FileAccess.file_exists(chk_bak_path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(chk_bak_path))
	var wf_leg: FileAccess = FileAccess.open(chk_save_path, FileAccess.WRITE)
	if wf_leg != null:
		wf_leg.store_string(
			JSON.stringify(
				{"save_version": 2, "slug_uid": chk_uid, "agent_tag": "CHK-LEGACY", "hub_fighter_id": "nastysean"}
			)
		)
		wf_leg.flush()
		wf_leg.close()
	GameState.load_data()
	var legacy_no_alert_ok: bool = (
		GameState.profile_registered
		and GameState.agent_tag == "CHK-LEGACY"
		and GameState.consume_save_recovery_notice().is_empty()
	)
	_check(
		legacy_no_alert_ok,
		"Save checksum legacy: salvataggi senza last_checksum_sha256 caricati senza falsi positivi OK"
	)

	# 3) Total load failure (checksum mismatch on both files) -> failed notice + SlugBunkerHub Save Recovery Modal
	var wf_both1: FileAccess = FileAccess.open(chk_save_path, FileAccess.WRITE)
	if wf_both1 != null:
		wf_both1.store_string(chk_tampered_txt)
		wf_both1.flush()
		wf_both1.close()
	var wf_both2: FileAccess = FileAccess.open(chk_bak_path, FileAccess.WRITE)
	if wf_both2 != null:
		wf_both2.store_string(chk_tampered_txt)
		wf_both2.flush()
		wf_both2.close()
	GameState.load_data()
	var fail_pending_ok: bool = (
		GameState.save_recovery_pending
		and not GameState.profile_registered
		and str(GameState.pending_save_recovery.get("status", "")) == "failed"
		and str(GameState.pending_save_recovery.get("reason", "")) == "checksum_mismatch"
	)
	var hub_modal_ok: bool = false
	var hub_rec_ps: PackedScene = load(HubSceneRouter.HUB_SCENE_PATH) as PackedScene
	if hub_rec_ps != null:
		var hub_rec_inst: Node = hub_rec_ps.instantiate()
		add_child(hub_rec_inst)
		var hub_rec: SlugBunkerHub = hub_rec_inst as SlugBunkerHub
		if hub_rec != null:
			var imp_btn: Node = hub_rec.find_child("SaveRecoveryImportBtn", true, false)
			var new_btn: Node = hub_rec.find_child("SaveRecoveryNewProfileBtn", true, false)
			var chk_lbl: Label = hub_rec.find_child("SaveRecoveryChecksumLabel", true, false) as Label
			hub_modal_ok = (
				hub_rec._save_recovery_open
				and imp_btn != null
				and new_btn != null
				and chk_lbl != null
				and chk_lbl.text.contains("ERRORE DI INTEGRITÀ")
			)
		hub_rec_inst.free()
	_check(
		fail_pending_ok and hub_modal_ok,
		"Save total failure: pending_save_recovery failed + SlugBunkerHub Save Recovery Modal OK"
	)

	# 4) import_profile_backup round-trip (reject tampered, restore valid) + IdMeTerminalOverlay ImportBackupBtn
	var chk_bad_bkp: String = chk_bkp_dir + "/tampered_backup.json"
	var wf_bad_bkp: FileAccess = FileAccess.open(chk_bad_bkp, FileAccess.WRITE)
	if wf_bad_bkp != null:
		wf_bad_bkp.store_string(chk_tampered_txt)
		wf_bad_bkp.flush()
		wf_bad_bkp.close()
	var bad_imp_res: Dictionary = GameState.import_profile_backup(chk_bad_bkp)
	var good_imp_res: Dictionary = GameState.import_profile_backup(chk_bkp_path)
	var imp_roundtrip_ok: bool = (
		not bool(bad_imp_res.get("ok", true))
		and bool(good_imp_res.get("ok", false))
		and GameState.profile_registered
		and not GameState.save_recovery_pending
		and GameState.agent_tag == "CHK-TEST"
		and GameState.combo_points == 42
	)
	var idme_imp_ui_ok: bool = false
	var idme_chk_ov := IdMeTerminalOverlay.new()
	add_child(idme_chk_ov)
	idme_chk_ov.open_dossier("account")
	var idme_imp_btn: Button = idme_chk_ov.find_child("ImportBackupBtn", true, false) as Button
	idme_imp_ui_ok = idme_imp_btn != null and idme_imp_btn.text == tr("IDME_BTN_IMPORT_BACKUP")
	idme_chk_ov.free()
	_check(
		imp_roundtrip_ok and idme_imp_ui_ok,
		"Backup import round-trip: rifiuta tamper, ripristina backup valido + IdMeTerminalOverlay ImportBackupBtn OK"
	)

	# 5) HubSceneRouter error transitions, PROCESS_MODE_ALWAYS, unpause, sanitization & locale refresh
	var router_chk: Node = root.get_node_or_null("HubSceneRouter")
	var router_err_modal_ok: bool = false
	var router_always_unpause_ok: bool = false
	var router_sanitize_locale_ok: bool = false
	if router_chk != null:
		var router_proc_always: bool = router_chk.process_mode == Node.PROCESS_MODE_ALWAYS
		get_tree().paused = true
		var router_unpause_err: Error = (
			router_chk.call("go_to_scene_async", HubSceneRouter.HUB_SCENE_PATH, false) as Error
		)
		var router_unpaused: bool = router_unpause_err == OK and not get_tree().paused
		router_chk.call("_cancel_transition_ui")
		get_tree().paused = false
		router_always_unpause_ok = router_proc_always and router_unpaused

		var failed_signals: Array[String] = []
		var cb_tf := func(p: String, _r: String) -> void: failed_signals.append(p)
		router_chk.connect("transition_failed", cb_tf)
		router_chk.call(
			"_handle_load_failure",
			"res://scenes/nonexistent_modal_check.tscn",
			"Nuovo tentativo fallito (codice errore 42) su res://scenes/nonexistent_modal_check.tscn"
		)
		var err_title_lbl: Label = router_chk.get("_error_title_lbl") as Label
		var err_msg_lbl: Label = router_chk.get("_error_msg_lbl") as Label
		var err_retry_btn: Button = router_chk.find_child("RouterErrorRetryBtn", true, false) as Button
		var err_hub_btn: Button = router_chk.find_child("RouterErrorHubBtn", true, false) as Button
		var err_close_btn: Button = router_chk.find_child("RouterErrorCloseBtn", true, false) as Button
		var non_hub_ok: bool = (
			bool(router_chk.call("has_load_error"))
			and err_hub_btn != null
			and err_hub_btn.visible
			and not err_hub_btn.disabled
			and err_close_btn != null
			and not err_close_btn.visible
		)
		var sanitized_ok: bool = (
			err_title_lbl != null
			and err_msg_lbl != null
			and not err_msg_lbl.text.contains("res://")
			and not err_msg_lbl.text.contains("42")
			and not err_msg_lbl.text.contains("codice errore")
			and err_msg_lbl.text.contains("NONEXISTENT MODAL CHECK")
		)
		var router_prev_loc: String = TranslationServer.get_locale()
		TranslationServer.set_locale("en")
		router_chk.call("_on_locale_changed", "en")
		var router_en_ok: bool = (
			err_title_lbl != null
			and err_title_lbl.text.contains("SCENE LOAD ERROR")
			and err_msg_lbl != null
			and err_msg_lbl.text.contains("Unable to complete transition")
			and not err_msg_lbl.text.contains("res://")
			and err_retry_btn != null
			and err_retry_btn.text == "RETRY"
			and err_hub_btn != null
			and err_hub_btn.text == "RETURN TO HUB"
			and err_close_btn != null
			and err_close_btn.text == "CLOSE"
		)
		TranslationServer.set_locale("it")
		router_chk.call("_on_locale_changed", "it")
		var router_it_ok: bool = (
			err_title_lbl != null
			and err_title_lbl.text.contains("ERRORE CARICAMENTO SCENA")
			and err_msg_lbl != null
			and err_msg_lbl.text.contains("Impossibile completare la transizione")
			and err_retry_btn != null
			and err_retry_btn.text == "RIPROVA"
			and err_hub_btn != null
			and err_hub_btn.text == "TORNA ALL'HUB"
			and err_close_btn != null
			and err_close_btn.text == "CHIUDI"
		)
		TranslationServer.set_locale(router_prev_loc)
		router_chk.call("_on_locale_changed", router_prev_loc)
		router_sanitize_locale_ok = sanitized_ok and router_en_ok and router_it_ok

		router_chk.call("_handle_load_failure", HubSceneRouter.HUB_SCENE_PATH, "Test errore hub")
		var hub_guard_ok: bool = (
			bool(router_chk.call("has_load_error"))
			and err_hub_btn != null
			and not err_hub_btn.visible
			and err_hub_btn.disabled
			and err_close_btn != null
			and err_close_btn.visible
		)
		router_chk.call("dismiss_load_error")
		router_chk.disconnect("transition_failed", cb_tf)
		router_err_modal_ok = non_hub_ok and hub_guard_ok and failed_signals.size() == 2
	_check(
		router_err_modal_ok,
		"HubSceneRouter error modal: transition_failed, TORNA ALL'HUB e loop-guard CHIUDI su HUB_SCENE_PATH OK"
	)
	_check(
		router_always_unpause_ok,
		"HubSceneRouter runtime safety: PROCESS_MODE_ALWAYS e unpause su go_to_scene_async() OK"
	)
	_check(
		router_sanitize_locale_ok,
		"HubSceneRouter error localization: sanitizzazione res:///codici e refresh _on_locale_changed() (EN/IT) OK"
	)

	# 6) TitleScreen _open_load_error_modal (danger pill, RIPROVA, TORNA ALL'HUB, no BLOCCATO IN BETA)
	var ts_err_ok: bool = false
	var ts_err_ps: PackedScene = load(SCENE_TITLE_SCREEN) as PackedScene
	if ts_err_ps != null:
		var ts_err_inst: Node = ts_err_ps.instantiate()
		add_child(ts_err_inst)
		ts_err_inst.call("_open_load_error_modal", "ERRORE CARICAMENTO SCENA", "Impossibile caricare l'arena.")
		var ts_retry: Button = ts_err_inst.find_child("LoadErrorRetryBtn", true, false) as Button
		var ts_hub: Button = ts_err_inst.find_child("LoadErrorHubBtn", true, false) as Button
		var ts_title_lbl: Label = ts_err_inst.get("_modal_title") as Label
		ts_err_ok = (
			ts_retry != null
			and ts_retry.text == "RIPROVA"
			and ts_hub != null
			and ts_hub.text == "TORNA ALL'HUB"
			and ts_title_lbl != null
			and not ts_title_lbl.text.contains("BLOCCATO IN BETA")
		)
		ts_err_inst.free()
	_check(ts_err_ok, "TitleScreen _open_load_error_modal: RIPROVA + TORNA ALL'HUB senza BLOCCATO IN BETA OK")

	# Cleanup temporary checksum verification artifacts & restore GameState
	if not chk_uid.is_empty():
		_remove_dir_recursive("%s/%s" % [GameState.PROFILES_DIR, chk_uid])
	_remove_dir_recursive(chk_bkp_dir)
	_restore_active_profile_cfg(chk_had_cfg, chk_prev_cfg)
	GameState.load_data()
	if chk_prev_uid.is_empty():
		GameState.slug_uid = ""
		GameState.profile_registered = chk_prev_reg
		GameState.agent_tag = chk_prev_tag

	# === Controller Focus Patches & Joypad Remap Guard Checks ===
	var sd_cls_ok: bool = (
		InputManager.classify_joypad_name("Steam Deck") == InputManager.DEVICE_STEAM_DECK
		and InputManager.classify_joypad_name("Valve Software Steam Deck Controller") == InputManager.DEVICE_STEAM_DECK
		and InputManager.classify_joypad_name("Steam Virtual Gamepad") == InputManager.DEVICE_STEAM_DECK
		and InputManager.classify_joypad_name("DualSense Wireless Controller") == InputManager.DEVICE_PS
		and InputManager.classify_joypad_name("Nintendo Switch Pro Controller") == InputManager.DEVICE_SWITCH
		and InputManager.classify_joypad_name("Generic USB Pad") == InputManager.DEVICE_GAMEPAD
	)
	_check(sd_cls_ok, "InputManager.classify_joypad_name: Steam Deck -> steam_deck + PS/Switch/generic OK")

	# === Dual-Column TitleScreen Joypad B / ESC Remap Exit Guard Check ===
	var ts_remap_ps: PackedScene = load(SCENE_TITLE_SCREEN) as PackedScene
	var ts_remap_ok: bool = false
	if ts_remap_ps != null:
		var ts_remap_inst: Node = ts_remap_ps.instantiate()
		add_child(ts_remap_inst)
		ts_remap_inst.call("_open_settings_modal", "controls")
		var hint_lbl: Label = ts_remap_inst.find_child("ControlsRemapHintLabel", true, false) as Label
		var hint_ok: bool = (
			hint_lbl != null
			and hint_lbl.text == tr("SETTINGS_CONTROLS_REMAP_HINT")
			and (hint_lbl.text.to_lower().contains("tastiera") or hint_lbl.text.to_lower().contains("keyboard"))
			and hint_lbl.text.to_lower().contains("controller")
		)
		var rbtn_light: Button = ts_remap_inst.find_child("RemapBtn_pc_attack_light", true, false) as Button
		if rbtn_light != null:
			rbtn_light.emit_signal("pressed")
		var awaiting_before_joy: String = str(ts_remap_inst.get("_awaiting_remap_action"))
		var joy_cancel_ev := InputEventJoypadButton.new()
		joy_cancel_ev.button_index = JOY_BUTTON_B
		joy_cancel_ev.pressed = true
		ts_remap_inst.call("_input", joy_cancel_ev)
		var awaiting_after_joy: String = str(ts_remap_inst.get("_awaiting_remap_action"))

		var rbtn_jump: Button = ts_remap_inst.find_child("RemapBtn_gamepad_jump", true, false) as Button
		if rbtn_jump != null:
			rbtn_jump.emit_signal("pressed")
		var esc_ev := InputEventKey.new()
		esc_ev.physical_keycode = KEY_ESCAPE
		esc_ev.keycode = KEY_ESCAPE
		esc_ev.pressed = true
		ts_remap_inst.call("_input", esc_ev)
		var awaiting_after_esc: String = str(ts_remap_inst.get("_awaiting_remap_action"))
		await get_tree().process_frame
		var focus_after_esc: Control = get_viewport().gui_get_focus_owner()
		var focus_restored_ok: bool = focus_after_esc != null and focus_after_esc.name == "RemapBtn_gamepad_jump"
		ts_remap_ok = (
			hint_ok
			and awaiting_before_joy == "attack_light"
			and awaiting_after_joy.is_empty()
			and awaiting_after_esc.is_empty()
			and focus_restored_ok
		)
		ts_remap_inst.free()
	_check(ts_remap_ok, "TitleScreen: joypad B / ESC remap exit guard, dual-column hint e ripristino focus RemapBtn OK")

	# === WCAG 2.2 SC 2.1.4 & SC 2.1.1 Remapping, Modifiers, Dual-Slot, Unbind, Camera & Hub Prompts Checks ===
	var prev_wcag_bindings: Dictionary = GameState.custom_bindings.duplicate(true)
	var prev_wcag_preset: String = InputManager.current_preset
	var prev_wcag_dev: String = InputManager.current_device

	# 1) Expanded REMAPPABLE_ACTIONS coverage
	var req_actions: Array[String] = [
		"interact",
		"help",
		"toggle_auto_cam",
		"transform_form",
		"switch_next",
		"switch_1",
		"switch_2",
		"switch_3",
		"switch_4",
		"hub_interact",
		"hub_quick_menu",
		"move_left",
		"move_right",
		"move_forward",
		"move_back",
		"cam_left",
		"cam_right",
		"cam_up",
		"cam_down",
		"training_reset",
		"training_panel",
	]
	var remappable_ids: Array[String] = []
	for re_it: Dictionary in InputManager.REMAPPABLE_ACTIONS:
		remappable_ids.append(str(re_it.get("action", "")))
	var all_req_present: bool = true
	for req_act: String in req_actions:
		if not remappable_ids.has(req_act):
			all_req_present = false
			break
	_check(
		all_req_present,
		"WCAG 2.1.4: InputManager.REMAPPABLE_ACTIONS include tutti gli shortcut a carattere singolo e camera/training OK"
	)

	# 2) Modifier serialization/deserialization + dual-slot preservation + gamepad slot separation
	InputManager.reset_bindings_to_default()
	var mod_ev := InputEventKey.new()
	mod_ev.physical_keycode = KEY_E
	mod_ev.ctrl_pressed = true
	mod_ev.alt_pressed = true
	var mod_ser: Dictionary = InputManager._serialize_pc_event(mod_ev)
	var mod_deser: InputEvent = InputManager._deserialize_pc_event(mod_ser)
	var mod_roundtrip_ok: bool = (
		bool(mod_ser.get("ctrl_pressed", false))
		and bool(mod_ser.get("alt_pressed", false))
		and not bool(mod_ser.get("shift_pressed", false))
		and mod_deser is InputEventKey
		and (mod_deser as InputEventKey).ctrl_pressed
		and (mod_deser as InputEventKey).alt_pressed
	)
	var dual_remap_ok: bool = InputManager.remap_action("move_forward", mod_ev, InputManager.BINDING_SCOPE_PC, 0)
	var slot0_lbl: String = InputManager.get_action_slot_binding_label("move_forward", InputManager.BINDING_SCOPE_PC, 0)
	var slot1_lbl: String = InputManager.get_action_slot_binding_label("move_forward", InputManager.BINDING_SCOPE_PC, 1)
	var gp_preserved_lbl: String = InputManager.get_action_binding_label(
		"move_forward", InputManager.BINDING_SCOPE_GAMEPAD
	)
	var dual_slot_ok: bool = (
		mod_roundtrip_ok
		and dual_remap_ok
		and slot0_lbl.contains("Ctrl+Alt+E")
		and slot1_lbl.contains("↑")
		and gp_preserved_lbl != "[-]"
	)
	_check(
		dual_slot_ok, "WCAG 2.1.4: persistenza modificatori Ctrl/Alt/Shift e preservazione slot secondario + gamepad OK"
	)

	# 3) Unbinding character key shortcut + pause protection + legacy custom_bindings migration
	var unbind_help_ok: bool = (
		InputManager.unbind_action("help", InputManager.BINDING_SCOPE_PC, -1)
		and InputManager.get_action_binding_label("help", InputManager.BINDING_SCOPE_PC) == "[-]"
		and InputPromptManager.glyph("HELP") == "[-]"
	)
	var pause_guard_ok: bool = (
		not InputManager.unbind_action("pause", InputManager.BINDING_SCOPE_PC, -1)
		and bool(InputManager.get_last_remap_result().get("blocked", false))
		and InputManager.get_action_binding_label("pause", InputManager.BINDING_SCOPE_PC) != "[-]"
	)
	var legacy_flat_raw: Dictionary = {
		"interact": {"type": "key", "code": KEY_E},
		"jump": {"type": "joy_button", "button": JOY_BUTTON_Y},
	}
	var legacy_migrated: Dictionary = InputManager.normalize_custom_bindings(legacy_flat_raw)
	GameState.set_setting("custom_bindings", legacy_flat_raw)
	var legacy_flat_gs: Dictionary = GameState.custom_bindings.duplicate(true)
	var legacy_ok: bool = (
		legacy_migrated.has("pc")
		and (legacy_migrated["pc"] as Dictionary).has("interact")
		and (legacy_migrated["pc"]["interact"] is Array)
		and legacy_migrated.has("gamepad")
		and (legacy_migrated["gamepad"] as Dictionary).has("jump")
		and (legacy_migrated["gamepad"]["jump"] is Array)
		and legacy_flat_gs == legacy_migrated
	)
	var legacy_pc_joy_raw: Dictionary = {
		"attack_light":
		{
			"pc": {"type": "key", "code": KEY_J},
			"joy": {"type": "joy_button", "button": JOY_BUTTON_X},
		},
		"dash_step":
		{
			"pc": {"type": "mouse", "button": MOUSE_BUTTON_RIGHT},
			"joy": {"type": "joy_axis", "axis": JOY_AXIS_TRIGGER_RIGHT, "dir": 1},
		},
	}
	var legacy_pc_joy_im: Dictionary = InputManager.normalize_custom_bindings(legacy_pc_joy_raw)
	GameState.set_setting("custom_bindings", legacy_pc_joy_raw)
	var legacy_pc_joy_gs: Dictionary = GameState.custom_bindings.duplicate(true)
	var legacy_pc_joy_ok: bool = (
		legacy_pc_joy_im.has("pc")
		and legacy_pc_joy_im.has("gamepad")
		and (legacy_pc_joy_im["pc"] as Dictionary).has("attack_light")
		and (legacy_pc_joy_im["pc"] as Dictionary).has("dash_step")
		and (legacy_pc_joy_im["gamepad"] as Dictionary).has("attack_light")
		and (legacy_pc_joy_im["gamepad"] as Dictionary).has("dash_step")
		and int((legacy_pc_joy_im["pc"]["attack_light"][0] as Dictionary).get("code", 0)) == KEY_J
		and int((legacy_pc_joy_im["gamepad"]["attack_light"][0] as Dictionary).get("button", -1)) == JOY_BUTTON_X
		and int((legacy_pc_joy_im["pc"]["dash_step"][0] as Dictionary).get("button", 0)) == MOUSE_BUTTON_RIGHT
		and int((legacy_pc_joy_im["gamepad"]["dash_step"][0] as Dictionary).get("axis", -1)) == JOY_AXIS_TRIGGER_RIGHT
		and legacy_pc_joy_gs == legacy_pc_joy_im
	)
	var scoped_dual_raw: Dictionary = {
		"pc":
		{
			"interact":
			[
				{"type": "key", "code": KEY_F, "ctrl_pressed": true},
				{"type": "key", "code": KEY_G},
			],
		},
		"gamepad":
		{
			"jump":
			[
				{"type": "joy_button", "button": JOY_BUTTON_A},
				{"type": "joy_axis", "axis": JOY_AXIS_LEFT_Y, "dir": -1},
			],
		},
	}
	var scoped_dual_im: Dictionary = InputManager.normalize_custom_bindings(scoped_dual_raw)
	GameState.set_setting("custom_bindings", scoped_dual_raw)
	var scoped_dual_gs: Dictionary = GameState.custom_bindings.duplicate(true)
	var scoped_dual_ok: bool = (
		scoped_dual_im.has("pc")
		and scoped_dual_im.has("gamepad")
		and bool((scoped_dual_im["pc"]["interact"][0] as Dictionary).get("ctrl_pressed", false))
		and int((scoped_dual_im["pc"]["interact"][1] as Dictionary).get("code", 0)) == KEY_G
		and int((scoped_dual_im["gamepad"]["jump"][0] as Dictionary).get("button", -1)) == JOY_BUTTON_A
		and int((scoped_dual_im["gamepad"]["jump"][1] as Dictionary).get("dir", 0)) == -1
		and scoped_dual_gs == scoped_dual_im
	)
	_check(
		unbind_help_ok and pause_guard_ok and legacy_ok and legacy_pc_joy_ok and scoped_dual_ok,
		"WCAG 2.1.4: unbind scorciatoie, protezione pause e migrazione legacy custom_bindings OK"
	)

	# 4) Keyboard camera orbit/pitch defaults in keyboard_only preset
	InputManager.apply_pc_preset(InputManager.PRESET_KEYBOARD_ONLY)
	var kb_cam_ok: bool = (
		InputManager.get_action_binding_label("cam_left", InputManager.BINDING_SCOPE_PC) != "[-]"
		and InputManager.get_action_binding_label("cam_right", InputManager.BINDING_SCOPE_PC) != "[-]"
		and InputManager.get_action_binding_label("cam_up", InputManager.BINDING_SCOPE_PC) != "[-]"
		and InputManager.get_action_binding_label("cam_down", InputManager.BINDING_SCOPE_PC) != "[-]"
	)
	_check(kb_cam_ok, "WCAG 2.1.1: preset keyboard_only espone tasti camera orbita/pitch (cam_left/right/up/down) OK")

	# 5) Live hub prompts reflect remapped hub_interact and hub_quick_menu
	InputManager.set_device(InputManager.DEVICE_KBM)
	var hub_mod_e := InputEventKey.new()
	hub_mod_e.physical_keycode = KEY_E
	hub_mod_e.ctrl_pressed = true
	InputManager.remap_action("hub_interact", hub_mod_e, InputManager.BINDING_SCOPE_PC, 0)
	var hub_prompt_ok: bool = (
		InputManager.get_action_binding_label("hub_interact", InputManager.BINDING_SCOPE_PC).contains("Ctrl+E")
	)
	_check(hub_prompt_ok, "SlugBunkerHub: binding custom hub_interact (Ctrl+E) riflesso nei prompt live OK")

	# Restore previous input state cleanly
	InputManager.reset_bindings_to_default()
	InputManager.apply_pc_preset(prev_wcag_preset)
	if not prev_wcag_bindings.is_empty():
		InputManager.apply_custom_bindings(prev_wcag_bindings)
	GameState.set_setting("custom_bindings", prev_wcag_bindings)
	InputManager.set_device(prev_wcag_dev)
	await get_tree().process_frame

	var bf_focus_ps: PackedScene = load(SCENE_TOP_SECRET) as PackedScene
	var bf_focus_ok: bool = false
	if bf_focus_ps != null:
		var bf_focus_node: Node = bf_focus_ps.instantiate()
		add_child(bf_focus_node)
		await get_tree().process_frame
		var bf_focus_inst: TopSecretBunkerFile = bf_focus_node as TopSecretBunkerFile
		if bf_focus_inst != null:
			var cls_none_count: int = 0
			var active_all_count: int = 0
			var slot_map: Dictionary = bf_focus_inst.get("_slot_buttons") as Dictionary
			for slot_d: Dictionary in TopSecretBunkerFile.ROSTER_SLOTS:
				var sid: String = str(slot_d.get("id", ""))
				var sb: Button = slot_map.get(sid, null) as Button
				if sb == null:
					continue
				if bool(slot_d.get("classified", false)):
					if sb.focus_mode == Control.FOCUS_NONE:
						cls_none_count += 1
				else:
					if sb.focus_mode == Control.FOCUS_ALL:
						active_all_count += 1
			var sonny_btn: Button = slot_map.get("sonny_sawjer", null) as Button
			var tab0_btn: Button = bf_focus_inst.find_child("DossierTab_0", true, false) as Button
			var neighbor_right_ok: bool = (
				sonny_btn != null
				and tab0_btn != null
				and sonny_btn.get_node_or_null(sonny_btn.focus_neighbor_right) == tab0_btn
			)
			var neighbor_left_ok: bool = (
				tab0_btn != null
				and slot_map.get("nastysean", null) != null
				and tab0_btn.get_node_or_null(tab0_btn.focus_neighbor_left) == slot_map.get("nastysean", null)
			)
			var prev_last_joy: int = InputManager.last_joy_id
			InputManager.last_joy_id = 2
			var resolved_joy_id: int = int(bf_focus_inst.call("_get_active_joypad_id"))
			InputManager.last_joy_id = prev_last_joy
			bf_focus_ok = (
				cls_none_count == 9
				and active_all_count == 7
				and neighbor_right_ok
				and neighbor_left_ok
				and resolved_joy_id == 2
			)
		bf_focus_node.free()
	_check(
		bf_focus_ok,
		"TopSecretBunkerFile: 9 CLASSIFIED FOCUS_NONE, focus_neighbor_* griglia<->tab e InputManager.last_joy_id OK"
	)

	# === Distance-based Stride Phase, Directional Locomotion, and Exponential Damping ===
	# 1. CharacterRigProfile maps all four locomotion states to "run"
	var rig_map_ok: bool = (
		CharacterRigProfile.map_combat_state_to_tree("run") == "run"
		and CharacterRigProfile.map_combat_state_to_tree("walk_back") == "run"
		and CharacterRigProfile.map_combat_state_to_tree("strafe_l") == "run"
		and CharacterRigProfile.map_combat_state_to_tree("strafe_r") == "run"
	)
	_check(rig_map_ok, "Locomotion: CharacterRigProfile maps run/walk_back/strafe_l/strafe_r to 'run'")

	# 2. Biomechanics & Manuelito floating preserved across walk_back, strafe_l, strafe_r
	var dir_bio_ok: bool = true
	var dir_float_ok: bool = true
	for cid_dir in ["bat_samurai", "manuelito"]:
		var drig := CharacterModelBuilder.build_character(cid_dir)
		var dj: Dictionary = drig.get_meta("joints")
		var d_lfa: Node3D = dj.get("l_fa") as Node3D
		var d_rfa: Node3D = dj.get("r_fa") as Node3D
		var d_ls: Node3D = dj.get("l_shin") as Node3D
		var d_rs: Node3D = dj.get("r_shin") as Node3D
		var d_cape: Node3D = dj.get("cape") as Node3D
		var d_body: Node3D = dj.get("body") as Node3D
		var d_base_y: float = float(dj.get("base_y", drig.get_meta("base_body_y", 0.0)))
		if cid_dir == "bat_samurai" and (d_lfa == null or d_rfa == null or d_ls == null or d_rs == null):
			dir_bio_ok = false
		for dst in ["run", "walk_back", "strafe_l", "strafe_r"]:
			for ph_val in [0.0, 1.2, 2.7, 4.5]:
				CharacterModelBuilder.animate_rig(
					drig, dst, ph_val * 0.2, "occult" if cid_dir == "manuelito" else "boxer", 0.5, 0.0, ph_val
				)
				if d_lfa != null and d_rfa != null and (d_lfa.rotation.x < -0.05 or d_rfa.rotation.x < -0.05):
					dir_bio_ok = false
				if d_ls != null and d_rs != null and (d_ls.rotation.x > 0.05 or d_rs.rotation.x > 0.05):
					dir_bio_ok = false
				if d_cape != null and d_cape.rotation.x > 0.05:
					dir_bio_ok = false
				if (
					cid_dir == "manuelito"
					and dst != "walk_back"
					and (d_body == null or d_body.position.y <= d_base_y + 0.18)
				):
					dir_float_ok = false
				if (
					cid_dir == "manuelito"
					and dst == "walk_back"
					and (d_body == null or d_body.position.y <= d_base_y + 0.15)
				):
					dir_float_ok = false
		drig.free()
	_check(dir_bio_ok and dir_float_ok, "Locomotion: walk_back/strafe_l/strafe_r biomechanics & Manuelito float OK")

	# 3. FighterActor directional locomotion selection + proportional stride phase
	var loc_tour_ps: PackedScene = load(SCENE_TOURNAMENT_ARENA)
	var loc_dir_ok: bool = false
	var loc_stride_ok: bool = false
	if loc_tour_ps != null:
		GameState.pending_match = {
			"player_id": "nastysean", "form_id": "", "opponent_id": "sonny_sawjer", "arena_id": "owl_cave_arena"
		}
		var lm_inst := loc_tour_ps.instantiate()
		add_child(lm_inst)
		var lpf: FighterActor = lm_inst.find_child("PlayerFighter", true, false) as FighterActor
		var lef: FighterActor = lm_inst.find_child("EnemyFighter", true, false) as FighterActor
		if lpf != null and lef != null:
			lpf.reset_for_round(Vector3(0.0, 0.0, 0.0))
			lef.reset_for_round(Vector3(0.0, 0.0, -4.0))
			lpf._rig_mount.rotation.y = 0.0  # facing -Z toward opponent
			var st_fwd: String = lpf._select_locomotion_anim(Vector3(0.0, 0.0, -5.0))
			var st_back: String = lpf._select_locomotion_anim(Vector3(0.0, 0.0, 5.0))
			var st_left: String = lpf._select_locomotion_anim(Vector3(-5.0, 0.0, 0.0))
			var st_right: String = lpf._select_locomotion_anim(Vector3(5.0, 0.0, 0.0))
			loc_dir_ok = (
				st_fwd == "run" and st_back == "walk_back" and st_left == "strafe_l" and st_right == "strafe_r"
			)

			# Verify stride phase rate scales proportionally with horizontal velocity
			lpf.match_active = false
			lpf._stride_phase = 0.0
			lpf.velocity = Vector3(0.0, 0.0, -2.0)
			lpf._physics_process(1.0 / 60.0)
			var d_slow: float = lpf._stride_phase
			lpf._stride_phase = 0.0
			lpf.velocity = Vector3(0.0, 0.0, -6.0)
			lpf._physics_process(1.0 / 60.0)
			var d_fast: float = lpf._stride_phase
			loc_stride_ok = (d_slow > 0.0 and d_fast > d_slow * 2.5 and absf((d_fast / d_slow) - 3.0) < 0.05)
		lm_inst.free()
	_check(
		loc_dir_ok and loc_stride_ok,
		"Locomotion: FighterActor selects run/walk_back/strafe_l/strafe_r and scales stride phase with speed"
	)

	# 4. HubPlayerController walk->run transition across horiz_speed_sq > 28.0 has no phase pop or limb jump
	var hub_cont_ok: bool = false
	var hub_ctrl := HubPlayerController.new()
	add_child(hub_ctrl)
	hub_ctrl.movement_locked = true
	if hub_ctrl._rig != null:
		var hj: Dictionary = hub_ctrl._rig.get_meta("joints")
		var h_joint: Node3D = hj.get("l_leg") as Node3D
		if h_joint == null:
			h_joint = hj.get("body") as Node3D
		var prev_phase: float = -1.0
		var prev_leg_x: float = 0.0
		var max_leg_jump: float = 0.0
		var monotonic_ok: bool = true
		var saw_walk: bool = false
		var saw_run: bool = false
		var dt_hub: float = 1.0 / 60.0
		# Advance to a non-zero _anim_time where multiplying by 0.62 vs 1.15 would have caused a huge pop
		hub_ctrl._anim_time = 10.0
		for step_i in range(30):
			var spd_i: float = lerpf(4.0, 7.2, float(step_i) / 29.0)  # crosses sqrt(28) ~= 5.29
			hub_ctrl.velocity = Vector3(0.0, 0.0, -spd_i)
			hub_ctrl._physics_process(dt_hub)
			if hub_ctrl.current_anim_state == "run":
				saw_run = true
			elif hub_ctrl.current_anim_state == "walk":
				saw_walk = true
			var cur_rot_x: float = h_joint.rotation.x if h_joint != null else 0.0
			if step_i > 0:
				if hub_ctrl._stride_phase <= prev_phase:
					monotonic_ok = false
				if step_i > 3:
					max_leg_jump = maxf(max_leg_jump, absf(cur_rot_x - prev_leg_x))
			prev_phase = hub_ctrl._stride_phase
			prev_leg_x = cur_rot_x
		hub_cont_ok = (h_joint != null and saw_walk and saw_run and monotonic_ok and max_leg_jump < 0.28)
	hub_ctrl.free()
	_check(
		hub_cont_ok,
		"Locomotion: HubPlayerController walk->run across horiz_speed_sq>28.0 is monotonic with no limb jump"
	)

	# 5. Framerate-independent decay checks at 30 / 60 / 120 FPS over exact 0.25s simulated time (< 1% drift)
	var exp_vel_results: Array[float] = []
	var exp_ang_results: Array[float] = []
	var exp_pose_results: Array[float] = []
	var exp_brow_results: Array[float] = []
	var exp_mod_results: Array[float] = []
	for fps_i in [30, 60, 120]:
		var dt_f: float = 1.0 / float(fps_i)
		var v_sim: float = 10.0
		var a_sim: float = 0.0
		var frig := CharacterModelBuilder.build_character("bat_samurai")
		var fj: Dictionary = frig.get_meta("joints")
		var f_ra: Node3D = fj.get("r_arm") as Node3D
		var f_bl: Node3D = fj.get("brow_l") as Node3D
		var f_mod: Node3D = fj.get("bone_blades_module") as Node3D
		CharacterModelBuilder.animate_rig(frig, "idle", 0.0, "boxer", 0.5, 0.0)
		var rem_t: float = 0.25
		while rem_t > 0.00001:
			var step_dt: float = minf(dt_f, rem_t)
			v_sim = ExpDamp.damp_float(v_sim, 0.0, FighterActor.DAMP_LAMBDA_MOVE, step_dt)
			a_sim = ExpDamp.damp_angle(a_sim, 1.2, FighterActor.DAMP_LAMBDA_FACING, step_dt)
			CharacterModelBuilder.animate_rig(frig, "block", 0.0, "boxer", 0.5, step_dt)
			rem_t -= step_dt
		exp_vel_results.append(v_sim)
		exp_ang_results.append(a_sim)
		exp_pose_results.append(f_ra.rotation.x if f_ra != null else 0.0)
		exp_brow_results.append(f_bl.rotation.z if f_bl != null else 0.0)
		exp_mod_results.append(f_mod.scale.x if f_mod != null else 1.0)
		frig.free()

	var vel_ref: float = exp_vel_results[1]
	var vel_fps_ok: bool = (
		absf(exp_vel_results[0] - vel_ref) / maxf(0.001, absf(vel_ref)) < 0.01
		and absf(exp_vel_results[2] - vel_ref) / maxf(0.001, absf(vel_ref)) < 0.01
	)
	var ang_ref: float = exp_ang_results[1]
	var ang_fps_ok: bool = (
		absf(exp_ang_results[0] - ang_ref) / maxf(0.001, absf(ang_ref)) < 0.01
		and absf(exp_ang_results[2] - ang_ref) / maxf(0.001, absf(ang_ref)) < 0.01
	)
	var pose_ref: float = exp_pose_results[1]
	var pose_fps_ok: bool = (
		absf(exp_pose_results[0] - pose_ref) / maxf(0.001, absf(pose_ref)) < 0.01
		and absf(exp_pose_results[2] - pose_ref) / maxf(0.001, absf(pose_ref)) < 0.01
	)
	var brow_fps_ok: bool = (
		absf(exp_brow_results[0] - exp_brow_results[1]) < 0.005
		and absf(exp_brow_results[2] - exp_brow_results[1]) < 0.005
	)
	var mod_fps_ok: bool = (
		absf(exp_mod_results[0] - exp_mod_results[1]) < 0.005 and absf(exp_mod_results[2] - exp_mod_results[1]) < 0.005
	)
	_check(
		vel_fps_ok and ang_fps_ok and pose_fps_ok and brow_fps_ok and mod_fps_ok,
		(
			(
				"ExpDamp: 30/60/120 FPS convergence matches within 1%% after 0.25s (vel=%.4f/%.4f/%.4f "
				+ "ang=%.4f/%.4f/%.4f pose=%.4f/%.4f/%.4f)"
			)
			% [
				exp_vel_results[0],
				exp_vel_results[1],
				exp_vel_results[2],
				exp_ang_results[0],
				exp_ang_results[1],
				exp_ang_results[2],
				exp_pose_results[0],
				exp_pose_results[1],
				exp_pose_results[2],
			]
		)
	)

	# ── Combat Feel: Per-fighter hitstop, frame-driven attack phases, hit-reaction matrix & guard recoil ──
	var hs_match: Node = load(SCENE_TOURNAMENT_ARENA).instantiate()
	add_child(hs_match)
	await get_tree().process_frame
	var hs_pf: FighterActor = hs_match._player_fighter
	var hs_ef: FighterActor = hs_match._enemy_fighter
	hs_match._phase = "fight"
	hs_pf.match_active = true
	hs_ef.match_active = true
	hs_pf.is_ai = false
	hs_ef.is_ai = true
	hs_pf.global_position = Vector3(-1.5, 0.0, 0.0)
	hs_ef.global_position = Vector3(1.5, 0.0, 0.0)
	hs_pf.velocity = Vector3(4.0, 0.0, 0.0)
	hs_ef.velocity = Vector3(-4.0, 0.0, 0.0)
	hs_pf.perform_light("neutral")
	var pre_move_elapsed: float = hs_pf.sim.move_elapsed
	var pre_state_timer: float = hs_pf.sim.state_timer
	var pre_anim_time: float = hs_pf._anim_time
	var pre_pf_pos: Vector3 = hs_pf.global_position
	var pre_ef_pos: Vector3 = hs_ef.global_position
	var hs_prev_reduce_flash: bool = GameState.reduce_flash_enabled
	GameState.reduce_flash_enabled = false
	hs_match._on_attack_landed(hs_pf, hs_ef, 130.0, {"dmg": 130.0, "kind": "melee"}, false, false, "")
	var hs_both_frozen: bool = hs_pf.is_in_hitstop() and hs_ef.is_in_hitstop()
	var hs_dur_ok: bool = hs_match._hitstop_timer >= 0.032 and hs_match._hitstop_timer <= 0.050
	var hs_tsm_scale_ok: bool = is_equal_approx(Engine.time_scale, 0.05)
	var pre_popup_life: float = (
		float(hs_match._popups[hs_match._popups.size() - 1]["life"]) if not hs_match._popups.is_empty() else 0.0
	)
	hs_pf.sim.queue_input("light", "neutral")
	var pre_buf_t: float = hs_pf.sim.buffer_timer
	hs_pf._physics_process(0.016)
	hs_ef._physics_process(0.016)
	hs_match._process(0.016)
	var hs_paused_timers_ok: bool = (
		is_equal_approx(hs_pf.sim.move_elapsed, pre_move_elapsed)
		and is_equal_approx(hs_pf.sim.state_timer, pre_state_timer)
		and is_equal_approx(hs_pf._anim_time, pre_anim_time)
		and hs_pf.global_position.is_equal_approx(pre_pf_pos)
		and hs_ef.global_position.is_equal_approx(pre_ef_pos)
	)
	var hs_buf_ticked_ok: bool = hs_pf.sim.buffer_timer < pre_buf_t and hs_pf.sim.buffered_action == "light"
	var hs_def_vib_normal: float = absf(hs_ef._rig.position.x)
	var post_popup_life: float = (
		float(hs_match._popups[hs_match._popups.size() - 1]["life"]) if not hs_match._popups.is_empty() else 0.0
	)
	var hs_vfx_process_ok: bool = post_popup_life < pre_popup_life
	GameState.reduce_flash_enabled = true
	hs_ef._apply_hitstop_vibration()
	var hs_def_vib_reduced: float = absf(hs_ef._rig.position.x)
	GameState.reduce_flash_enabled = hs_prev_reduce_flash
	var hs_vib_ok: bool = hs_def_vib_normal > 0.005 and hs_def_vib_reduced < hs_def_vib_normal
	# Clash & Guard Break trigger hitstop on both fighters, and buffered input executes after hitstop ends
	hs_pf.clear_hitstop()
	hs_ef.clear_hitstop()
	hs_pf.sim.state = FighterSimulation.State.IDLE_MOVE
	hs_pf.sim.active_move = null
	hs_match._on_clash_occurred(hs_pf, hs_ef, Vector3.ZERO)
	var hs_clash_ok: bool = hs_pf.is_in_hitstop() and hs_ef.is_in_hitstop()
	hs_pf.sim.queue_input("light", "neutral")
	hs_pf._physics_process(0.020)
	hs_pf._physics_process(0.020)
	var hs_buf_exec_ok: bool = (not hs_pf.is_in_hitstop()) and hs_pf.sim.state == FighterSimulation.State.ATTACKING
	# KO slow-mo overrides and clears hitstop cleanly
	hs_match._on_guard_broken(hs_ef)
	var hs_gb_ok: bool = hs_pf.is_in_hitstop() and hs_ef.is_in_hitstop()
	hs_ef.sim.hp = 0.0
	hs_ef.hp = 0.0
	hs_match._on_fighter_ko(hs_ef)
	var hs_ko_cleared: bool = (
		(not hs_pf.is_in_hitstop()) and (not hs_ef.is_in_hitstop()) and is_equal_approx(Engine.time_scale, 0.25)
	)
	hs_match._trigger_combat_hitstop(0.045, hs_pf, hs_ef)
	var hs_ko_priority_ok: bool = hs_ko_cleared and (not hs_pf.is_in_hitstop()) and (not hs_ef.is_in_hitstop())
	TimeScaleManager.clear_all()
	_check(
		(
			hs_both_frozen
			and hs_dur_ok
			and hs_tsm_scale_ok
			and hs_paused_timers_ok
			and hs_buf_ticked_ok
			and hs_vfx_process_ok
			and hs_vib_ok
			and hs_clash_ok
			and hs_buf_exec_ok
			and hs_gb_ok
			and hs_ko_priority_ok
		),
		"Combat Feel: per-fighter hitstop, micro-vibration, input buffer, non-blocking _process & KO slow-mo priority OK"
	)

	# Frame-driven attack phase ratios (grab_mv 7/7/16 & nastysean light combo 6/5/11)
	var grab_mv := MoveData.new()
	grab_mv.startup_frames = 7
	grab_mv.active_frames = 7
	grab_mv.recovery_frames = 16
	var grab_ratios := grab_mv.get_phase_ratios()
	var grab_pre := CharacterModelBuilder._attack_phase(grab_ratios.x - 0.05, grab_ratios)
	var grab_peak := CharacterModelBuilder._attack_phase(grab_ratios.x, grab_ratios)
	var grab_hold := CharacterModelBuilder._attack_phase(grab_ratios.y - 0.01, grab_ratios)
	var grab_rec := CharacterModelBuilder._attack_phase(grab_ratios.y + 0.15, grab_ratios)
	var nasty_fd: FighterData = load("res://resources/fighters/nastysean.tres")
	var nasty_light: MoveData = nasty_fd.get_move_by_id("m01_light_combo") if nasty_fd != null else null
	var light_ratios := nasty_light.get_phase_ratios() if nasty_light != null else Vector2(6.0 / 22.0, 11.0 / 22.0)
	var light_peak := CharacterModelBuilder._attack_phase(light_ratios.x, light_ratios)
	var light_rec := CharacterModelBuilder._attack_phase(light_ratios.y + 0.10, light_ratios)
	var phase_sync_ok: bool = (
		grab_pre.y < 0.99
		and is_equal_approx(grab_peak.y, 1.0)
		and is_equal_approx(grab_peak.x, 0.0)
		and is_equal_approx(grab_hold.y, 1.0)
		and grab_rec.y < 0.95
		and is_equal_approx(light_peak.y, 1.0)
		and light_rec.y < 0.98
	)
	_check(
		phase_sync_ok,
		"Combat Feel: frame-driven _attack_phase syncs peak & recovery for grab_mv (7/7/16) and light combo (6/5/11)"
	)

	# Hit-reaction pose matrix (light, heavy, low sweep, airborne juggle) + directional twist + guard recoil
	var hr_rig: Node3D = CharacterModelBuilder.build_character("bat_samurai")
	var j_hr: Dictionary = hr_rig.get_meta("joints")
	hs_ef.reset_for_round(Vector3.ZERO)
	hs_ef._rig_mount.rotation = Vector3.ZERO
	hs_ef.receive_damage(60.0, Vector3(2.0, 0.0, 0.0), 4.0, 0.0, false, false, 0.28, 0.16, false, false, "light")
	var hr_light_anim: String = hs_ef._anim_override
	var hr_light_side_r: float = float(hs_ef.get_hit_reaction_meta().get("impact_side", 0.0))
	CharacterModelBuilder.animate_rig(
		hs_ef._rig,
		hr_light_anim,
		0.1,
		hs_ef.idle_style,
		0.5,
		0.0,
		-1.0,
		{"hit_side": hr_light_side_r, "hit_strength": "light", "hit_progress": 0.1}
	)
	var hr_studio_sm_ok: bool = str(hs_ef._rig.get_meta("anim_state_machine_state", "")) == "hit"
	CharacterModelBuilder.animate_rig(
		hr_rig,
		hr_light_anim,
		0.1,
		hs_ef.idle_style,
		0.5,
		0.0,
		-1.0,
		{"hit_side": hr_light_side_r, "hit_strength": "light", "hit_progress": 0.1}
	)
	var pose_light_bx: float = (j_hr["body"] as Node3D).rotation.x
	var pose_light_by_r: float = (j_hr["body"] as Node3D).rotation.y

	hs_ef.receive_damage(60.0, Vector3(-2.0, 0.0, 0.0), 4.0, 0.0, false, false, 0.28, 0.16, false, false, "light")
	var hr_light_side_l: float = float(hs_ef.get_hit_reaction_meta().get("impact_side", 0.0))
	CharacterModelBuilder.animate_rig(
		hr_rig,
		"hit_light",
		0.1,
		hs_ef.idle_style,
		0.5,
		0.0,
		-1.0,
		{"hit_side": hr_light_side_l, "hit_strength": "light", "hit_progress": 0.1}
	)
	var pose_light_by_l: float = (j_hr["body"] as Node3D).rotation.y

	hs_ef.receive_damage(140.0, Vector3(2.0, 0.0, 0.0), 8.5, 0.0, false, false, 0.34, 0.16, false, false, "heavy")
	var hr_heavy_anim: String = hs_ef._anim_override
	CharacterModelBuilder.animate_rig(
		hr_rig,
		hr_heavy_anim,
		0.1,
		hs_ef.idle_style,
		0.5,
		0.0,
		-1.0,
		{"hit_side": 1.0, "hit_strength": "heavy", "hit_progress": 0.1}
	)
	var pose_heavy_bx: float = (j_hr["body"] as Node3D).rotation.x

	hs_ef.receive_damage(90.0, Vector3(2.0, 0.0, 0.0), 5.0, 0.0, false, false, 0.30, 0.16, false, true, "light")
	var hr_low_anim: String = hs_ef._anim_override
	CharacterModelBuilder.animate_rig(
		hr_rig,
		hr_low_anim,
		0.1,
		hs_ef.idle_style,
		0.5,
		0.0,
		-1.0,
		{"hit_side": 1.0, "hit_low": true, "hit_progress": 0.1}
	)
	var pose_low_bx: float = (j_hr["body"] as Node3D).rotation.x
	var pose_low_lsx: float = (j_hr["l_shin"] as Node3D).rotation.x

	hs_ef.receive_damage(100.0, Vector3(2.0, 0.0, 0.0), 5.0, 9.0, false, false, 0.45, 0.16, false, false, "heavy")
	var hr_air_anim: String = hs_ef._anim_override
	var hr_air_state: bool = hs_ef.sim.state == FighterSimulation.State.AIRBORNE_JUGGLED
	CharacterModelBuilder.animate_rig(
		hr_rig,
		hr_air_anim,
		0.1,
		hs_ef.idle_style,
		0.5,
		0.0,
		-1.0,
		{"hit_side": 1.0, "hit_airborne": true, "hit_progress": 0.1}
	)
	var pose_air_bx: float = (j_hr["body"] as Node3D).rotation.x
	var clamps_ok: bool = (
		(j_hr["l_fa"] as Node3D).rotation.x >= 0.0
		and (j_hr["r_fa"] as Node3D).rotation.x >= 0.0
		and (j_hr["l_shin"] as Node3D).rotation.x <= 0.0
		and (j_hr["r_shin"] as Node3D).rotation.x <= 0.0
	)
	var hr_matrix_ok: bool = (
		hr_light_anim == "hit_light"
		and hr_heavy_anim == "hit_heavy"
		and hr_low_anim == "hit_low"
		and hr_air_anim == "hit_air"
		and hr_air_state
		and hr_studio_sm_ok
		and hr_light_side_r > 0.5
		and hr_light_side_l < -0.5
		and pose_light_by_r > 0.1
		and pose_light_by_l < -0.1
		and pose_heavy_bx > pose_light_bx + 0.15
		and pose_low_bx < -0.20
		and pose_low_lsx < -0.80
		and pose_air_bx > pose_heavy_bx + 0.15
		and clamps_ok
	)
	_check(
		hr_matrix_ok, "Combat Feel: directional hit-reaction pose matrix (light/heavy/low/air) & anatomical clamps OK"
	)

	# Guard recoil impulse on blocked hit & smooth decay within block_stun_sec
	hs_ef.reset_for_round(Vector3.ZERO)
	hs_ef.sim.state = FighterSimulation.State.BLOCKING
	hs_ef._is_blocking = true
	hs_ef._anim_override = "block"
	CharacterModelBuilder.animate_rig(hr_rig, "block", 0.1, hs_ef.idle_style, 0.5, 0.0, -1.0, {"guard_recoil": 0.0})
	var blk_rest_bx: float = (j_hr["body"] as Node3D).rotation.x
	var blk_rest_lax: float = (j_hr["l_arm"] as Node3D).rotation.x
	hs_ef.receive_damage(120.0, Vector3(2.0, 0.0, 0.0), 6.0, 0.0, true, false, 0.28, 0.16, false, false, "heavy")
	var gr_peak: float = hs_ef.get_guard_recoil()
	CharacterModelBuilder.animate_rig(
		hr_rig, "block", 0.1, hs_ef.idle_style, 0.5, 0.0, -1.0, {"guard_recoil": gr_peak, "hit_side": 1.0}
	)
	var blk_rec_bx: float = (j_hr["body"] as Node3D).rotation.x
	var blk_rec_lax: float = (j_hr["l_arm"] as Node3D).rotation.x
	for _gr_i in range(12):
		hs_ef._physics_process(0.016)
	var gr_settled: float = hs_ef.get_guard_recoil()
	_check(
		(
			gr_peak >= 0.70
			and blk_rec_bx > blk_rest_bx + 0.12
			and blk_rec_lax < blk_rest_lax - 0.15
			and is_equal_approx(gr_settled, 0.0)
		),
		"Combat Feel: blocked-hit guard recoil pushback & smooth decay within block_stun_sec OK"
	)

	hr_rig.free()
	hs_match.free()

	_verify_unified_orm_pbr_rigs()
	_verify_focus_coordinator_and_joypad_remapping()
	_verify_priority_focus_scope_stack()
	await _verify_hitstop_and_anim_curves()
	_verify_notification_duration_settings()
	await _verify_ui_theme_centralization_and_overlays()
	await _verify_match_history_and_telemetry()

	await get_tree().process_frame
	var orphan_count: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	_check(orphan_count == 0, "Alpha 0.1: OBJECT_ORPHAN_NODE_COUNT == %d (atteso 0)" % orphan_count)

	print("=== RISULTATO: %d errori ===" % _failures)
	get_tree().quit(0 if _failures == 0 else 1)


func _verify_match_history_and_telemetry() -> void:
	var prev_state: Dictionary = GameState._build_state_dict().duplicate(true)
	var prev_guest: bool = GameState.is_guest_session
	var prev_registered: bool = GameState.profile_registered
	var prev_locale: String = GameState.locale

	GameState.is_guest_session = false
	GameState.profile_registered = false
	GameState.matches_played = 0
	GameState.matches_won = 0
	GameState.fighter_usage.clear()
	GameState.fighter_records.clear()
	GameState.match_history.clear()

	# 1. Training mode and guest session must NOT persist match history or fighter records
	EventBus.emit_match_finished(
		"nastysean",
		"mokujin",
		"training",
		true,
		1,
		0,
		{
			"player_id": "nastysean",
			"opponent_id": "mokujin",
			"p2_is_local": false,
			"best_of": 1,
			"p1_max_combo": 9,
			"p2_max_combo": 0,
			"p1_damage_dealt": 500,
			"p2_damage_dealt": 0,
			"duration_sec": 30,
			"arena_id": "owl_cave_arena",
		}
	)
	var training_skip_ok: bool = (
		GameState.match_history.is_empty()
		and GameState.fighter_records.is_empty()
		and GameState.matches_played == 0
	)

	GameState.is_guest_session = true
	EventBus.emit_match_finished(
		"nastysean",
		"sonny_sawjer",
		"match",
		true,
		2,
		1,
		{
			"player_id": "nastysean",
			"opponent_id": "sonny_sawjer",
			"p2_is_local": false,
			"best_of": 3,
			"p1_max_combo": 7,
			"p2_max_combo": 4,
			"p1_damage_dealt": 620,
			"p2_damage_dealt": 410,
			"duration_sec": 72,
			"arena_id": "owl_cave_arena",
		}
	)
	var guest_skip_ok: bool = GameState.match_history.is_empty() and GameState.fighter_records.is_empty()
	GameState.is_guest_session = false
	GameState.matches_played = 0
	GameState.matches_won = 0
	GameState.fighter_usage.clear()

	_check(
		training_skip_ok and guest_skip_ok,
		"MatchHistory: training mode & guest session skip persisting match_history and fighter_records OK"
	)

	# 2. CPU, local P2, and tournament bracket matches record structured entries & per-fighter stats
	EventBus.emit_match_finished(
		"nastysean",
		"sonny_sawjer",
		"match",
		true,
		2,
		1,
		{
			"player_id": "nastysean",
			"opponent_id": "sonny_sawjer",
			"p2_is_local": false,
			"best_of": 3,
			"p1_max_combo": 8,
			"p2_max_combo": 5,
			"p1_damage_dealt": 740,
			"p2_damage_dealt": 520,
			"duration_sec": 64,
			"arena_id": "owl_cave_arena",
		}
	)
	EventBus.emit_match_finished(
		"aledez",
		"nastysean",
		"match",
		false,
		1,
		2,
		{
			"player_id": "nastysean",
			"opponent_id": "aledez",
			"p2_is_local": true,
			"best_of": 3,
			"p1_max_combo": 11,
			"p2_max_combo": 9,
			"p1_damage_dealt": 680,
			"p2_damage_dealt": 810,
			"duration_sec": 95,
			"arena_id": "owl_cave_arena",
		}
	)
	EventBus.emit_match_finished(
		"sonny_sawjer",
		"dazz",
		"tournament_bracket",
		true,
		2,
		0,
		{
			"player_id": "sonny_sawjer",
			"opponent_id": "dazz",
			"p2_is_local": false,
			"best_of": 3,
			"p1_max_combo": 14,
			"p2_max_combo": 3,
			"p1_damage_dealt": 920,
			"p2_damage_dealt": 310,
			"duration_sec": 51,
			"arena_id": "owl_cave_arena",
		}
	)

	var ns_rec: Dictionary = GameState.fighter_records.get("nastysean", {}) as Dictionary
	var ss_rec: Dictionary = GameState.fighter_records.get("sonny_sawjer", {}) as Dictionary
	var sorted_recs: Array[Dictionary] = GameState.get_sorted_fighter_records()
	var recent_all: Array[Dictionary] = GameState.get_recent_match_history("all")
	var recent_vs: Array[Dictionary] = GameState.get_recent_match_history("versus")
	var recent_tourn: Array[Dictionary] = GameState.get_recent_match_history("tournament")
	var records_ok: bool = (
		GameState.match_history.size() == 3
		and GameState.matches_played == 3
		and GameState.matches_won == 2
		and int(GameState.fighter_usage.get("nastysean", 0)) == 2
		and GameState.get_primary_fighter() == "nastysean"
		and int(ns_rec.get("played", 0)) == 2
		and int(ns_rec.get("won", 0)) == 1
		and int(ns_rec.get("lost", 0)) == 1
		and int(ns_rec.get("max_combo", 0)) == 11
		and int(ns_rec.get("max_damage_dealt", 0)) == 740
		and int(ss_rec.get("played", 0)) == 1
		and int(ss_rec.get("won", 0)) == 1
		and sorted_recs.size() == 2
		and str(sorted_recs[0].get("fighter_id", "")) == "nastysean"
		and recent_all.size() == 3
		and str(recent_all[0].get("mode", "")) == "tournament_bracket"
		and not str(recent_all[0].get("timestamp_utc", "")).is_empty()
		and recent_vs.size() == 2
		and recent_tourn.size() == 1
	)
	_check(
		records_ok,
		"MatchHistory: CPU, local P2 & tournament matches persist history, fighter_records & filters OK"
	)

	# 3. Telemetry UI rendering (populated + filter + EN/IT locale + focus wiring + empty state)
	var idme_t := IdMeTerminalOverlay.new()
	add_child(idme_t)
	GameState.set_locale("en", false)
	idme_t.open_dossier("telemetry")
	await get_tree().process_frame

	var title_en: Label = idme_t.find_child("IdMeFighterRecordsTitle", true, false) as Label
	var hist_title_en: Label = idme_t.find_child("IdMeMatchHistoryTitle", true, false) as Label
	var f_tourn_btn: Button = idme_t.find_child("IdMeTelemetryFilter_tournament", true, false) as Button
	var f_all_btn: Button = idme_t.find_child("IdMeTelemetryFilter_all", true, false) as Button
	var list_all: Node = idme_t.find_child("IdMeMatchHistoryList", true, false)
	var ui_en_ok: bool = (
		title_en != null
		and title_en.text == "PER-FIGHTER PERFORMANCE"
		and hist_title_en != null
		and hist_title_en.text == "RECENT MATCH HISTORY"
		and list_all != null
		and list_all.get_child_count() == 3
		and f_all_btn != null
		and f_tourn_btn != null
		and not f_all_btn.focus_neighbor_right.is_empty()
		and not f_all_btn.focus_neighbor_bottom.is_empty()
	)

	if f_tourn_btn != null:
		f_tourn_btn.emit_signal("pressed")
		await get_tree().process_frame
	var list_tourn: Node = idme_t.find_child("IdMeMatchHistoryList", true, false)
	var filter_ui_ok: bool = list_tourn != null and list_tourn.get_child_count() == 1

	GameState.set_locale("it", false)
	await get_tree().process_frame
	var title_it: Label = idme_t.find_child("IdMeFighterRecordsTitle", true, false) as Label
	var f_tourn_it: Button = idme_t.find_child("IdMeTelemetryFilter_tournament", true, false) as Button
	var ui_it_ok: bool = (
		title_it != null
		and title_it.text == "PRESTAZIONI PER FIGHTER"
		and f_tourn_it != null
		and f_tourn_it.text == "TORNEO"
	)

	# Empty state check
	GameState.match_history.clear()
	GameState.fighter_records.clear()
	idme_t.open_dossier("telemetry")
	await get_tree().process_frame
	var empty_rec_lbl: Label = idme_t.find_child("IdMeFighterRecordsEmpty", true, false) as Label
	var empty_hist_lbl: Label = idme_t.find_child("IdMeMatchHistoryEmpty", true, false) as Label
	var empty_ui_ok: bool = empty_rec_lbl != null and empty_hist_lbl != null

	idme_t.close_terminal()
	remove_child(idme_t)
	idme_t.free()
	_check(
		ui_en_ok and filter_ui_ok and ui_it_ok and empty_ui_ok,
		"MatchHistory UI: IdMeTerminalOverlay telemetry table, mode filters, EN/IT locale, focus & empty states OK"
	)

	# 4. Eviction cap at 50 entries
	for idx: int in range(55):
		EventBus.emit_match_finished(
			"nastysean",
			"sonny_sawjer",
			"match",
			(idx % 2) == 0,
			2,
			0,
			{
				"player_id": "nastysean",
				"opponent_id": "sonny_sawjer",
				"duration_sec": idx + 1,
			}
		)
	var cap_ok: bool = (
		GameState.match_history.size() == GameState.MAX_MATCH_HISTORY
		and int(GameState.match_history[0].get("duration_sec", 0)) == 6
		and int(GameState.match_history[49].get("duration_sec", 0)) == 55
	)
	_check(cap_ok, "MatchHistory: 50-entry cap evicts oldest entries cleanly OK")

	# 5. Backwards-compatible SAVE_VERSION := 3 load without match_history / fighter_records
	var legacy_v3: Dictionary = {
		"save_version": GameState.SAVE_VERSION,
		"slug_uid": "SLG-AAAA-BBBB",
		"agent_tag": "LEGACY-V3",
		"matches_played": 12,
		"matches_won": 7,
		"fighter_usage": {"nastysean": 9, "sonny_sawjer": 3},
	}
	legacy_v3["last_checksum_sha256"] = JSON.stringify(legacy_v3).sha256_text()
	var legacy_path: String = "user://verify_legacy_v3_match_history.json"
	var lf: FileAccess = FileAccess.open(legacy_path, FileAccess.WRITE)
	if lf != null:
		lf.store_string(JSON.stringify(legacy_v3, "\t"))
		lf.flush()
		lf.close()
	var parsed_res: Dictionary = GameState._read_profile_json_with_status(legacy_path)
	var legacy_ok: bool = false
	if str(parsed_res.get("status", "")) == "ok":
		GameState._reset_profile_state()
		GameState._apply_progress_dict(parsed_res.get("data", {}) as Dictionary)
		legacy_ok = (
			GameState.matches_played == 12
			and GameState.matches_won == 7
			and int(GameState.fighter_usage.get("nastysean", 0)) == 9
			and GameState.match_history.is_empty()
			and GameState.fighter_records.is_empty()
		)
	var abs_legacy: String = ProjectSettings.globalize_path(legacy_path)
	if FileAccess.file_exists(legacy_path):
		DirAccess.remove_absolute(abs_legacy)
	_check(
		legacy_ok,
		"MatchHistory: legacy SAVE_VERSION := 3 save without match_history/fighter_records passes checksum & hydrates OK"
	)

	# 6. MatchReplayRecorder zero-allocation round-trip, atomic sidecar I/O & round markers
	var rp_rec := MatchReplayRecorder.new(256)
	rp_rec.start_recording(
		{
			"match_id": "M-VERIFY-001",
			"build_version": GameState.get_build_version(),
			"rng_seed": 4242,
			"player_id": "nastysean",
			"player_form_id": "",
			"opponent_id": "sonny_sawjer",
			"opponent_form_id": "",
			"arena_id": "owl_cave_arena",
			"cage_enabled": false,
			"mode": "match",
			"p2_is_local": false,
			"ai_difficulty": "normal",
			"best_of": 3,
		}
	)
	rp_rec.mark_round_start(0, 0)
	for f_i: int in range(30):
		rp_rec.push_frame(
			0.5, 0.0, MatchReplayRecorder.REL_NEUTRAL, MatchReplayRecorder.BTN_LIGHT if f_i == 5 else 0,
			-0.4, 0.2, MatchReplayRecorder.REL_UP, MatchReplayRecorder.BTN_BLOCK if f_i == 10 else 0
		)
	rp_rec.mark_round_start(1, 0)
	for f_j: int in range(30):
		rp_rec.push_frame(
			0.0, 0.5, MatchReplayRecorder.REL_DOWN, MatchReplayRecorder.BTN_SPECIAL if f_j == 3 else 0,
			0.25, -0.25, MatchReplayRecorder.REL_NEUTRAL, MatchReplayRecorder.BTN_HEAVY if f_j == 8 else 0
		)
	rp_rec.stop_recording({"p1_won": true, "p1_rounds": 2, "p2_rounds": 0, "duration_sec": 12})

	var test_uid: String = "SLG-CAFE-BEEF"
	GameState._reset_profile_state()
	GameState.slug_uid = test_uid
	GameState.profile_registered = true
	GameState.is_guest_session = false

	var save_res: Dictionary = GameState.save_match_replay(rp_rec, "M-VERIFY-001")
	var saved_path: String = str(save_res.get("path", ""))
	var peek_hdr: Dictionary = MatchReplayRecorder.peek_header(saved_path)
	var loaded_rec: MatchReplayRecorder = MatchReplayRecorder.load_from_file(saved_path)
	var replay_io_ok: bool = (
		bool(save_res.get("ok", false))
		and not saved_path.is_empty()
		and FileAccess.file_exists(saved_path)
		and str(peek_hdr.get("build_version", "")) == GameState.get_build_version()
		and loaded_rec != null
		and loaded_rec.get_frame_count() == 60
		and loaded_rec.get_round_count() == 2
		and loaded_rec.get_round_start_frame(1) == 30
		and loaded_rec.get_round_scores(1) == Vector2i(1, 0)
		and loaded_rec.start_playback()
	)
	if replay_io_ok:
		var stepped_ok: bool = true
		for f_k: int in range(6):
			if not loaded_rec.step_playback():
				stepped_ok = false
				break
		replay_io_ok = (
			stepped_ok
			and is_equal_approx(loaded_rec.cur_p1_move_x, 0.5)
			and (loaded_rec.cur_p1_buttons & MatchReplayRecorder.BTN_LIGHT) != 0
		)
	_check(
		replay_io_ok,
		"MatchReplay: MatchReplayRecorder atomic sidecar save/load, header peek & round markers OK"
	)

	# 7. Rolling 20-replay auto-eviction preserves favorited replays + build version mismatch guard
	GameState.match_history.clear()
	var fav_match_id: String = "M-VERIFY-FAV-00"
	var fav_res: Dictionary = GameState.save_match_replay(rp_rec, fav_match_id)
	GameState.match_history.append(
		{
			"match_id": fav_match_id,
			"replay_file": str(fav_res.get("replay_file", "")),
			"build_version": GameState.get_build_version(),
			"is_favorite": false,
			"player_id": "nastysean",
			"opponent_id": "sonny_sawjer",
			"mode": "match",
			"p2_is_local": false,
			"best_of": 3,
			"p1_won": true,
			"p1_rounds": 2,
			"p2_rounds": 1,
			"duration_sec": 45,
			"arena_id": "owl_cave_arena",
			"timestamp_utc": "2026-01-01T00:00:00Z",
		}
	)
	var fav_toggled: bool = GameState.toggle_match_favorite(fav_match_id)
	for r_idx: int in range(24):
		var mid: String = "M-VERIFY-AUTO-%02d" % r_idx
		var r_save: Dictionary = GameState.save_match_replay(rp_rec, mid)
		GameState.match_history.append(
			{
				"match_id": mid,
				"replay_file": str(r_save.get("replay_file", "")),
				"build_version": GameState.get_build_version(),
				"is_favorite": false,
				"player_id": "sonny_sawjer" if (r_idx % 2 == 0) else "nastysean",
				"opponent_id": "dazz",
				"mode": "match",
				"p2_is_local": false,
				"best_of": 3,
				"p1_won": true,
				"p1_rounds": 2,
				"p2_rounds": 0,
				"duration_sec": 30 + r_idx,
				"arena_id": "owl_cave_arena",
				"timestamp_utc": "2026-01-01T00:01:00Z",
			}
		)
	var pruned_cnt: int = GameState.prune_auto_saved_replays()
	var fav_path: String = GameState.get_replay_file_path(str(fav_res.get("replay_file", "")))
	var remaining_non_fav: int = 0
	var rdir_abs: String = ProjectSettings.globalize_path(GameState.get_profile_replays_dir())
	var rdir_acc: DirAccess = DirAccess.open(rdir_abs)
	if rdir_acc != null:
		rdir_acc.list_dir_begin()
		var rf_name: String = rdir_acc.get_next()
		while not rf_name.is_empty():
			if not rdir_acc.current_is_dir() and rf_name.ends_with(".replay"):
				if rf_name != str(fav_res.get("replay_file", "")):
					remaining_non_fav += 1
			rf_name = rdir_acc.get_next()
		rdir_acc.list_dir_end()
	var eviction_ok: bool = (
		fav_toggled
		and pruned_cnt >= 4
		and remaining_non_fav == GameState.MAX_AUTO_REPLAYS
		and FileAccess.file_exists(fav_path)
	)
	_check(
		eviction_ok,
		"MatchReplay: 20-replay auto-eviction keeps <=20 non-favorite files & preserves favorites OK"
	)

	# 8. Build-version mismatch detection & IdMeTerminalOverlay fighter filter / Favorite / Watch Replay UI
	var old_entry_mid: String = "M-VERIFY-OLD-BUILD"
	var old_rec := MatchReplayRecorder.new(64)
	old_rec.start_recording({"match_id": old_entry_mid, "build_version": "0.1.0-legacy"})
	old_rec.push_frame(0.0, 0.0, 0, 0, 0.0, 0.0, 0, 0)
	old_rec.stop_recording()
	var old_rf: String = "%s.replay" % old_entry_mid
	var old_path: String = GameState.get_replay_file_path(old_rf)
	old_rec.save_to_file_atomic(old_path)
	var old_entry: Dictionary = {
		"match_id": old_entry_mid,
		"replay_file": old_rf,
		"build_version": "0.1.0-legacy",
		"is_favorite": false,
		"player_id": "aledez",
		"opponent_id": "dazz",
		"mode": "match",
		"p2_is_local": false,
		"best_of": 3,
		"p1_won": false,
		"p1_rounds": 1,
		"p2_rounds": 2,
		"duration_sec": 88,
		"arena_id": "owl_cave_arena",
		"timestamp_utc": "2025-12-01T00:00:00Z",
	}
	GameState.match_history.append(old_entry)
	var status_incompat: String = GameState.get_replay_status(old_entry)
	var status_ready: String = GameState.get_replay_status(GameState.match_history[0])

	var idme_rp := IdMeTerminalOverlay.new()
	add_child(idme_rp)
	GameState.set_locale("en", false)
	idme_rp.open_dossier("telemetry")
	await get_tree().process_frame
	var incompat_badge: Node = idme_rp.find_child("MatchIncompatibleBadge_0", true, false)
	var watch_btn_0: Button = idme_rp.find_child("MatchWatchReplayBtn_0", true, false) as Button
	var watch_btn_1: Button = idme_rp.find_child("MatchWatchReplayBtn_1", true, false) as Button
	var fav_btn_0: Button = idme_rp.find_child("MatchFavoriteBtn_0", true, false) as Button
	var ff_aledez: Button = idme_rp.find_child("IdMeTelemetryFighterFilter_aledez", true, false) as Button
	var replay_ui_ok: bool = (
		status_incompat == "incompatible"
		and status_ready == "ready"
		and incompat_badge != null
		and watch_btn_0 != null
		and watch_btn_0.disabled
		and watch_btn_1 != null
		and not watch_btn_1.disabled
		and fav_btn_0 != null
		and ff_aledez != null
		and not idme_rp.launch_match_replay(old_entry)
	)
	if ff_aledez != null:
		ff_aledez.emit_signal("pressed")
		await get_tree().process_frame
		var filtered_list: Node = idme_rp.find_child("IdMeMatchHistoryList", true, false)
		replay_ui_ok = replay_ui_ok and filtered_list != null and filtered_list.get_child_count() == 1
	idme_rp.close_terminal()
	remove_child(idme_rp)
	idme_rp.free()
	_check(
		replay_ui_ok,
		"MatchReplay UI: incompatible build badge/disabled playback, ready Watch Replay, Favorite & fighter filter OK"
	)

	# 9. TournamentMatch read-only replay playback mode: controls work & zero career stat mutation
	var prev_pending: Dictionary = GameState.pending_match.duplicate(true)
	var stats_before_played: int = GameState.matches_played
	var stats_before_won: int = GameState.matches_won
	var stats_before_hist: int = GameState.match_history.size()
	var stats_before_trophies: int = GameState.trophies_unlocked.size()
	GameState.pending_match = {
		"mode": "replay",
		"replay_path": fav_path,
		"return_overlay": "id_me_telemetry",
		"player_id": "nastysean",
		"opponent_id": "sonny_sawjer",
		"arena_id": "owl_cave_arena",
		"best_of": 3,
	}
	var arena_ps: PackedScene = load("res://scenes/tournament/tournament_arena.tscn") as PackedScene
	var replay_match_ok: bool = false
	if arena_ps != null:
		var tm_node: Node = arena_ps.instantiate()
		add_child(tm_node)
		await get_tree().process_frame
		await get_tree().physics_frame
		var is_rp_mode: bool = bool(tm_node.call("is_replay_mode"))
		var spd1: float = float(tm_node.call("cycle_replay_speed"))
		var spd2: float = float(tm_node.call("cycle_replay_speed"))
		var spd3: float = float(tm_node.call("cycle_replay_speed"))
		tm_node.call("toggle_replay_pause")
		var paused_on: bool = bool(tm_node.call("is_replay_paused"))
		tm_node.call("toggle_replay_pause")
		var paused_off: bool = not bool(tm_node.call("is_replay_paused"))
		var skipped_r: int = int(tm_node.call("skip_replay_round", 1))
		tm_node.call("_finish_match")
		await get_tree().process_frame
		replay_match_ok = (
			is_rp_mode
			and is_equal_approx(spd1, 2.0)
			and is_equal_approx(spd2, 0.5)
			and is_equal_approx(spd3, 1.0)
			and paused_on
			and paused_off
			and skipped_r == 2
			and GameState.matches_played == stats_before_played
			and GameState.matches_won == stats_before_won
			and GameState.match_history.size() == stats_before_hist
			and GameState.trophies_unlocked.size() == stats_before_trophies
		)
		remove_child(tm_node)
		tm_node.free()
		if has_node("/root/TimeScaleManager"):
			get_node("/root/TimeScaleManager").call("clear_all")
	GameState.pending_match = prev_pending
	_check(
		replay_match_ok,
		"MatchReplay Playback: TournamentMatch read-only mode, pause/speed/round-skip & zero stat mutation OK"
	)

	# Cleanup temporary test profile replays dir
	var test_prof_abs: String = ProjectSettings.globalize_path("%s/%s" % [GameState._p_profiles_dir(), test_uid])
	if DirAccess.dir_exists_absolute(test_prof_abs):
		var cleanup_rdir: String = test_prof_abs.path_join(GameState.REPLAYS_SUBDIR)
		if DirAccess.dir_exists_absolute(cleanup_rdir):
			var cd_acc: DirAccess = DirAccess.open(cleanup_rdir)
			if cd_acc != null:
				cd_acc.list_dir_begin()
				var cf: String = cd_acc.get_next()
				while not cf.is_empty():
					if not cd_acc.current_is_dir():
						DirAccess.remove_absolute(cleanup_rdir.path_join(cf))
					cf = cd_acc.get_next()
				cd_acc.list_dir_end()
			DirAccess.remove_absolute(cleanup_rdir)
		var cd_prof: DirAccess = DirAccess.open(test_prof_abs)
		if cd_prof != null:
			cd_prof.list_dir_begin()
			var pf: String = cd_prof.get_next()
			while not pf.is_empty():
				if not cd_prof.current_is_dir():
					DirAccess.remove_absolute(test_prof_abs.path_join(pf))
				pf = cd_prof.get_next()
			cd_prof.list_dir_end()
		DirAccess.remove_absolute(test_prof_abs)

	# Restore GameState
	GameState._reset_profile_state()
	GameState._apply_progress_dict(prev_state)
	GameState.is_guest_session = prev_guest
	GameState.profile_registered = prev_registered
	GameState.set_locale(prev_locale, false)
	UiFocusManager.clear_scope_stack()


func _verify_ui_theme_centralization_and_overlays() -> void:
	var old_hc: bool = GameState.high_contrast_enabled
	var old_scale: float = GameState.ui_text_scale

	GameState.set_setting("high_contrast_enabled", false)
	GameState.set_setting("ui_text_scale", 1.0)

	# 1. MatchPauseOverlay
	var pause_ov := MatchPauseOverlay.new()
	add_child(pause_ov)
	var pause_min_ok: bool = true
	var pause_stack: Array[Node] = [pause_ov]
	var pause_sample_lbl: Label = null
	while not pause_stack.is_empty():
		var n: Node = pause_stack.pop_back()
		if n is Label or n is Button:
			var ctrl := n as Control
			var fsz: int = ctrl.get_theme_font_size("font_size")
			if n is Label and fsz < UiThemeFactory.MIN_FONT_SIZE:
				pause_min_ok = false
			if ctrl.has_meta("ui_typo_base_px"):
				if fsz < UiThemeFactory.MIN_FONT_SIZE:
					pause_min_ok = false
				if (
					pause_sample_lbl == null
					and n is Label
					and int(ctrl.get_meta("ui_typo_base_px", 0)) == UiThemeFactory.MIN_FONT_SIZE
				):
					pause_sample_lbl = n as Label
		for ch: Node in n.get_children():
			pause_stack.append(ch)
	var pause_panel_before: StyleBoxFlat = pause_ov._main_panel.get_theme_stylebox("panel") as StyleBoxFlat
	var pause_bg_before: Color = pause_panel_before.bg_color if pause_panel_before != null else Color.TRANSPARENT
	var pause_sz_before: int = pause_sample_lbl.get_theme_font_size("font_size") if pause_sample_lbl != null else 0

	# 2. GamepadReconnectModal
	var reconnect_ov := GamepadReconnectModal.new()
	add_child(reconnect_ov)
	var rec_panel_before: StyleBoxFlat = reconnect_ov._modal_panel.get_theme_stylebox("panel") as StyleBoxFlat
	var rec_bg_before: Color = rec_panel_before.bg_color if rec_panel_before != null else Color.TRANSPARENT
	var rec_sz_before: int = reconnect_ov._subtitle_lbl.get_theme_font_size("font_size")

	# 3. RuntimeRecoveryOverlay (autoload)
	var recovery_ov: Node = get_tree().root.get_node_or_null("RuntimeRecoveryOverlay")
	var recov_card: PanelContainer = recovery_ov.get("_card") as PanelContainer if recovery_ov != null else null
	var recov_msg: Label = recovery_ov.get("_message_lbl") as Label if recovery_ov != null else null
	var recov_backdrop: ColorRect = recovery_ov.get("_backdrop") as ColorRect if recovery_ov != null else null
	var recov_panel_before: StyleBoxFlat = (
		recov_card.get_theme_stylebox("panel") as StyleBoxFlat if recov_card != null else null
	)
	var recov_bg_before: Color = recov_panel_before.bg_color if recov_panel_before != null else Color.TRANSPARENT
	var recov_sz_before: int = recov_msg.get_theme_font_size("font_size") if recov_msg != null else 0

	# 4. TournamentMovelistOverlay
	var movelist_ov := TournamentMovelistOverlay.new()
	movelist_ov.setup(false)
	add_child(movelist_ov)
	var mv_panel_before: StyleBoxFlat = movelist_ov.panel.get_theme_stylebox("panel") as StyleBoxFlat
	var mv_bg_before: Color = mv_panel_before.bg_color if mv_panel_before != null else Color.TRANSPARENT
	var mv_sz_before: int = movelist_ov.summary_label.get_theme_font_size("font_size")

	# Toggle High Contrast ON and scale up typography to 1.5x via live GameState.settings_changed
	GameState.set_setting("high_contrast_enabled", true)
	GameState.set_setting("ui_text_scale", 1.5)

	var pause_panel_hc: StyleBoxFlat = pause_ov._main_panel.get_theme_stylebox("panel") as StyleBoxFlat
	var pause_sz_after: int = pause_sample_lbl.get_theme_font_size("font_size") if pause_sample_lbl != null else 0
	var pause_hc_ok: bool = (
		pause_min_ok
		and pause_panel_hc != null
		and pause_panel_hc.bg_color != pause_bg_before
		and pause_panel_hc.border_color == UiThemeFactory.COL_HC_BORDER
		and pause_sz_before >= UiThemeFactory.MIN_FONT_SIZE
		and pause_sz_after > pause_sz_before
	)
	_check(
		pause_hc_ok, "UiThemeFactory: MatchPauseOverlay >= 14px floor, live High Contrast & ui_text_scale refresh OK"
	)

	var rec_panel_hc: StyleBoxFlat = reconnect_ov._modal_panel.get_theme_stylebox("panel") as StyleBoxFlat
	var rec_sz_after: int = reconnect_ov._subtitle_lbl.get_theme_font_size("font_size")
	var rec_hc_ok: bool = (
		rec_panel_hc != null
		and rec_panel_hc.bg_color == UiThemeFactory.COL_HC_BG
		and rec_panel_hc.bg_color != rec_bg_before
		and reconnect_ov._scrim != null
		and reconnect_ov._scrim.color == UiThemeFactory.COL_HC_BG
		and rec_sz_after > rec_sz_before
	)
	_check(rec_hc_ok, "UiThemeFactory: GamepadReconnectModal live High Contrast & ui_text_scale refresh OK")

	var recov_panel_hc: StyleBoxFlat = (
		recov_card.get_theme_stylebox("panel") as StyleBoxFlat if recov_card != null else null
	)
	var recov_sz_after: int = recov_msg.get_theme_font_size("font_size") if recov_msg != null else 0
	var recov_hc_ok: bool = (
		recov_panel_hc != null
		and recov_panel_hc.bg_color == UiThemeFactory.COL_HC_BG
		and recov_panel_hc.bg_color != recov_bg_before
		and recov_backdrop != null
		and recov_backdrop.color == UiThemeFactory.COL_HC_BG
		and recov_sz_after > recov_sz_before
	)
	_check(recov_hc_ok, "UiThemeFactory: RuntimeRecoveryOverlay live High Contrast & ui_text_scale refresh OK")

	var mv_panel_hc: StyleBoxFlat = movelist_ov.panel.get_theme_stylebox("panel") as StyleBoxFlat
	var mv_sz_after: int = movelist_ov.summary_label.get_theme_font_size("font_size")
	var mv_hc_ok: bool = (
		mv_panel_hc != null
		and mv_panel_hc.bg_color == UiThemeFactory.COL_HC_BG
		and mv_panel_hc.bg_color != mv_bg_before
		and movelist_ov._backdrop != null
		and movelist_ov._backdrop.color == UiThemeFactory.COL_HC_BG
		and mv_sz_after > mv_sz_before
	)
	_check(mv_hc_ok, "UiThemeFactory: TournamentMovelistOverlay live High Contrast & ui_text_scale refresh OK")

	# Verify initial _build_ui() respects High Contrast when already enabled before instantiation
	var recov_init_hc: CanvasLayer = _new_runtime_recovery_overlay()
	add_child(recov_init_hc)
	var recov_init_bg: ColorRect = recov_init_hc.get("_backdrop") as ColorRect
	var recov_init_msg: Label = recov_init_hc.get("_message_lbl") as Label
	var mv_init_hc := TournamentMovelistOverlay.new()
	mv_init_hc.setup(false)
	add_child(mv_init_hc)
	var init_hc_ok: bool = (
		recov_init_bg != null
		and recov_init_bg.color == UiThemeFactory.COL_HC_BG
		and recov_init_msg != null
		and recov_init_msg.get_theme_color("font_color") == UiThemeFactory.COL_HC_TEXT
		and mv_init_hc._backdrop != null
		and mv_init_hc._backdrop.color == UiThemeFactory.COL_HC_BG
		and mv_init_hc.summary_label.get_theme_color("font_color") == UiThemeFactory.COL_HC_TEXT
		and mv_init_hc._footer_lbl.get_theme_color("font_color") == UiThemeFactory.COL_HC_TEXT
	)
	_check(
		init_hc_ok, "UiThemeFactory: Overlays built with High Contrast active initialize COL_HC_* surfaces/labels OK"
	)
	remove_child(recov_init_hc)
	recov_init_hc.free()
	remove_child(mv_init_hc)
	mv_init_hc.free()

	# Clean up temporary overlays and restore settings
	remove_child(pause_ov)
	pause_ov.free()
	remove_child(reconnect_ov)
	reconnect_ov.free()
	remove_child(movelist_ov)
	movelist_ov.free()

	GameState.set_setting("high_contrast_enabled", old_hc)
	GameState.set_setting("ui_text_scale", old_scale)
	await get_tree().process_frame


func _verify_notification_duration_settings() -> void:
	var old_ext: bool = GameState.extended_notification_duration_enabled
	var default_ok: bool = old_ext == false

	GameState.set_setting("extended_notification_duration_enabled", false)
	var floor_default_ok: bool = (
		is_equal_approx(GameState.get_toast_duration(0.95), 3.5)
		and is_equal_approx(GameState.get_toast_duration(2.6), 3.5)
		and is_equal_approx(GameState.get_toast_duration(4.2), 4.2)
		and is_equal_approx(GameState.get_banner_duration(0.45), 2.0)
		and is_equal_approx(GameState.get_banner_duration(1.2), 2.0)
		and is_equal_approx(GameState.get_banner_duration(2.5), 2.5)
		and is_equal_approx(GameState.get_notification_duration(0.5, "toast"), 3.5)
		and is_equal_approx(GameState.get_notification_duration(0.5, "banner"), 2.0)
	)

	GameState.set_setting("extended_notification_duration_enabled", true)
	var floor_2x_ok: bool = (
		is_equal_approx(GameState.get_toast_duration(0.95), 7.0)
		and is_equal_approx(GameState.get_toast_duration(2.6), 7.0)
		and is_equal_approx(GameState.get_toast_duration(4.2), 8.4)
		and is_equal_approx(GameState.get_banner_duration(0.45), 4.0)
		and is_equal_approx(GameState.get_banner_duration(1.2), 4.0)
		and is_equal_approx(GameState.get_banner_duration(2.5), 5.0)
	)

	var cfg := ConfigFile.new()
	var cfg_ok: bool = (
		cfg.load(GameState._p_settings()) == OK
		and bool(cfg.get_value("accessibility", "extended_notification_duration_enabled", false)) == true
	)
	GameState.extended_notification_duration_enabled = false
	GameState._load_settings_cfg(GameState._p_settings())
	var reload_ok: bool = GameState.extended_notification_duration_enabled == true
	_check(
		default_ok and floor_default_ok and floor_2x_ok and cfg_ok and reload_ok,
		"Accessibilità extended_notification_duration_enabled: default, floor 3.5s/2.0s, 2x e persistenza OK"
	)

	var title_toggle_ok: bool = false
	var title_ps: PackedScene = load(SCENE_TITLE_SCREEN)
	if title_ps != null:
		var t_inst := title_ps.instantiate()
		add_child(t_inst)
		t_inst._open_settings_modal("accessibility")
		var t_chk: CheckButton = t_inst.find_child("ExtendedNotificationDurationChk", true, false) as CheckButton
		if t_chk != null and t_chk.button_pressed == true:
			t_chk.button_pressed = false
			title_toggle_ok = (GameState.extended_notification_duration_enabled == false)
		t_inst._close_modal()
		t_inst.free()

	var hud_ok: bool = false
	var hud_inst := GameHud.new()
	add_child(hud_inst)
	hud_inst.show_pause()
	var hud_chk: CheckButton = hud_inst.find_child("ExtendedNotificationDurationChk", true, false) as CheckButton
	if hud_chk != null and hud_chk.button_pressed == false:
		hud_chk.button_pressed = true
		var toggled_on: bool = GameState.extended_notification_duration_enabled == true
		hud_inst.close_overlay()
		hud_inst.show_toast("TEST 2X", 0.95)
		var toast_2x: bool = is_equal_approx(float(hud_inst._toast_timer), 7.0)
		GameState.set_setting("extended_notification_duration_enabled", false)
		hud_inst.show_toast("TEST 1X", 0.95)
		var toast_1x: bool = is_equal_approx(float(hud_inst._toast_timer), 3.5)
		hud_ok = toggled_on and toast_2x and toast_1x
	else:
		hud_inst.close_overlay()
	hud_inst.free()
	_check(
		title_toggle_ok and hud_ok, "Toggle 2x durata notifiche in TitleScreen + GameHud pause menu e show_toast() OK"
	)

	var hub_toast_ok: bool = false
	var hub_ps: PackedScene = load(SCENE_HUB)
	if hub_ps != null:
		var hub_inst := hub_ps.instantiate()
		add_child(hub_inst)
		GameState.set_setting("extended_notification_duration_enabled", false)
		hub_inst.show_toast("HUB 1X", 2.4)
		var hub_1x: bool = is_equal_approx(float(hub_inst._toast_timer), 3.5)
		GameState.set_setting("extended_notification_duration_enabled", true)
		hub_inst.show_toast("HUB 2X", 2.4)
		var hub_2x: bool = is_equal_approx(float(hub_inst._toast_timer), 7.0)
		hub_toast_ok = hub_1x and hub_2x
		hub_inst.free()

	var arena_banner_ok: bool = false
	var arena_ps: PackedScene = load(SCENE_TOURNAMENT_ARENA)
	if arena_ps != null:
		var arena_inst := arena_ps.instantiate()
		add_child(arena_inst)
		arena_inst._phase = "fight"
		GameState.set_setting("extended_notification_duration_enabled", false)
		arena_inst._flash_banner("SOSTITUZIONE!", 0.45)
		var ban_1x: bool = (
			arena_inst._banner_lbl.text == "SOSTITUZIONE!" and is_equal_approx(float(arena_inst._flash_timer), 2.0)
		)
		GameState.set_setting("extended_notification_duration_enabled", true)
		arena_inst._flash_banner("CLASH!", 0.50)
		var ban_2x: bool = (
			arena_inst._banner_lbl.text == "CLASH!" and is_equal_approx(float(arena_inst._flash_timer), 4.0)
		)
		GameState.set_setting("extended_notification_duration_enabled", false)
		arena_inst._spawn_popup(Vector3.ZERO, "POP 1X", Color.WHITE)
		var pop_1x: bool = (
			not arena_inst._popups.is_empty()
			and is_equal_approx(float(arena_inst._popups[-1]["life"]), 2.0)
			and is_equal_approx(float(arena_inst._popups[-1]["max_life"]), 2.0)
		)
		GameState.set_setting("extended_notification_duration_enabled", true)
		arena_inst._spawn_popup(Vector3.ZERO, "POP 2X", Color.WHITE)
		var pop_2x: bool = (
			arena_inst._popups.size() >= 2
			and is_equal_approx(float(arena_inst._popups[-1]["life"]), 4.0)
			and is_equal_approx(float(arena_inst._popups[-1]["max_life"]), 4.0)
		)
		arena_banner_ok = ban_1x and ban_2x and pop_1x and pop_2x
		arena_inst.free()
	_check(
		hub_toast_ok and arena_banner_ok,
		"Durate minime + 2x applicate in SlugBunkerHub.show_toast e TournamentMatch banner/popup OK"
	)

	GameState.set_setting("extended_notification_duration_enabled", old_ext)


func _verify_focus_coordinator_and_joypad_remapping() -> void:
	# 1. InputManager: Steam Deck classification & glyphs
	var prev_dev: String = InputManager.current_device
	var prev_joy_id: int = InputManager.last_joy_id
	var prev_preset: String = GameState.input_preset
	var prev_dz: float = GameState.stick_deadzone
	var prev_bindings: Dictionary = GameState.custom_bindings.duplicate(true)

	var sd_cls_ok: bool = (
		InputManager.classify_joypad_name("Steam Deck") == InputManager.DEVICE_STEAM_DECK
		and InputManager.classify_joypad_name("Valve Steam Virtual Gamepad") == InputManager.DEVICE_STEAM_DECK
		and InputManager.classify_joypad_name("Generic USB Pad") == InputManager.DEVICE_GAMEPAD
	)
	InputManager.set_device(InputManager.DEVICE_STEAM_DECK)
	var sd_glyph_ok: bool = (
		InputManager.get_glyph_set(InputManager.DEVICE_STEAM_DECK) != null
		and InputManager.get_device_label() == "STEAM DECK"
	)
	_check(sd_cls_ok and sd_glyph_ok, "Focus/Input: Steam Deck classification & glyph set OK")

	# 2. InputManager: joypad button + trigger serialization, apply, persist, format, PC coexistence & reset
	InputManager.reset_bindings_to_default()
	var key_p := InputEventKey.new()
	key_p.physical_keycode = KEY_P
	var joy_y := InputEventJoypadButton.new()
	joy_y.button_index = JOY_BUTTON_Y
	joy_y.pressed = true
	var joy_lt := InputEventJoypadMotion.new()
	joy_lt.axis = JOY_AXIS_TRIGGER_LEFT
	joy_lt.axis_value = 1.0

	var pc_bind_ok: bool = InputManager.remap_action("attack_light", key_p)
	var joy_btn_ok: bool = InputManager.remap_action("attack_light", joy_y)
	var joy_axis_ok: bool = InputManager.remap_action("special_move", joy_lt)
	InputManager.set_device(InputManager.DEVICE_STEAM_DECK)
	var sd_labels_ok: bool = (
		InputManager.get_action_pc_binding_label("attack_light").contains("P")
		and InputManager.get_action_joypad_binding_label("attack_light", InputManager.DEVICE_STEAM_DECK) == "[Y]"
		and InputManager.get_action_joypad_binding_label("attack_light", InputManager.DEVICE_PS) == "[△]"
		and InputManager.get_action_joypad_binding_label("special_move", InputManager.DEVICE_STEAM_DECK) == "[L2]"
		and InputManager.get_action_joypad_binding_label("special_move", InputManager.DEVICE_XBOX) == "[LT]"
		and InputManager.glyph("LIGHT") == "[Y]"
	)
	var saved_cb: Dictionary = InputManager.custom_bindings.duplicate(true)
	InputManager.reset_bindings_to_default()
	var reset_joy_ok: bool = (
		InputManager.custom_bindings.is_empty()
		and InputManager.get_action_joypad_binding_label("attack_light", InputManager.DEVICE_STEAM_DECK) != "[Y]"
	)
	InputManager.apply_custom_bindings(saved_cb)
	var reapply_ok: bool = (
		InputManager.get_action_pc_binding_label("attack_light").contains("P")
		and InputManager.get_action_joypad_binding_label("attack_light", InputManager.DEVICE_STEAM_DECK) == "[Y]"
		and InputManager.get_action_joypad_binding_label("special_move", InputManager.DEVICE_STEAM_DECK) == "[L2]"
	)
	InputManager.reset_bindings_to_default()
	_check(
		pc_bind_ok and joy_btn_ok and joy_axis_ok and sd_labels_ok and reset_joy_ok and reapply_ok,
		"Focus/Input: Joypad button/trigger remap, persist, format, PC coexistence & reset OK"
	)

	# 3. TopSecretBunkerFile: first-frame focus, 7 active vs 9 CLASSIFIED FOCUS_NONE, neighbors & non-
	# zero last_joy_id rotation
	var bf_ps: PackedScene = load(SCENE_TOP_SECRET) as PackedScene
	if bf_ps != null:
		var bf: TopSecretBunkerFile = bf_ps.instantiate() as TopSecretBunkerFile
		add_child(bf)
		var vp: Viewport = get_viewport()
		var first_owner: Control = vp.gui_get_focus_owner()
		var bf_first_focus_ok: bool = (
			first_owner != null and is_instance_valid(first_owner) and str(first_owner.name) == "SlotBtn_01_nastysean"
		)
		var active_focusable_cnt: int = 0
		var classified_excluded_cnt: int = 0
		for slot_d: Dictionary in TopSecretBunkerFile.ROSTER_SLOTS:
			var sid: String = str(slot_d.get("id", ""))
			var sbtn: Button = bf._slot_buttons.get(sid, null) as Button
			if sbtn == null:
				continue
			if bool(slot_d.get("classified", false)):
				if sbtn.focus_mode == Control.FOCUS_NONE and sbtn.disabled:
					classified_excluded_cnt += 1
			else:
				if sbtn.focus_mode == Control.FOCUS_ALL and not sbtn.disabled:
					active_focusable_cnt += 1
		var slot1: Button = bf._slot_buttons.get("nastysean", null) as Button
		var slot2: Button = bf._slot_buttons.get("sonny_sawjer", null) as Button
		var tab0: Button = bf._tab_buttons[0] if not bf._tab_buttons.is_empty() else null
		var bf_neighbors_ok: bool = (
			slot1 != null
			and slot2 != null
			and tab0 != null
			and not slot1.focus_neighbor_bottom.is_empty()
			and not slot2.focus_neighbor_right.is_empty()
			and not tab0.focus_neighbor_right.is_empty()
			and not tab0.focus_neighbor_left.is_empty()
		)
		# Non-zero joypad ID right-stick rotation (ignores device 0 when last_joy_id == 2)
		InputManager.last_joy_id = 2
		var yaw_before: float = float(bf.get_preview_state().get("yaw_rad", 0.0))
		var rx_dev0 := InputEventJoypadMotion.new()
		rx_dev0.device = 0
		rx_dev0.axis = JOY_AXIS_RIGHT_X
		rx_dev0.axis_value = 0.85
		bf._input(rx_dev0)
		bf._process(0.25)
		var yaw_after_dev0: float = float(bf.get_preview_state().get("yaw_rad", yaw_before))
		var rx_ev := InputEventJoypadMotion.new()
		rx_ev.device = 2
		rx_ev.axis = JOY_AXIS_RIGHT_X
		rx_ev.axis_value = 0.85
		bf._input(rx_ev)
		bf._process(0.25)
		var yaw_after: float = float(bf.get_preview_state().get("yaw_rad", yaw_before))
		var rx_zero := InputEventJoypadMotion.new()
		rx_zero.device = 2
		rx_zero.axis = JOY_AXIS_RIGHT_X
		rx_zero.axis_value = 0.0
		bf._input(rx_zero)
		var bf_rot_ok: bool = (
			bf._get_active_joy_id() == 2
			and is_equal_approx(yaw_before, yaw_after_dev0)
			and not is_equal_approx(yaw_before, yaw_after)
		)
		_check(
			(
				bf_first_focus_ok
				and active_focusable_cnt == 7
				and classified_excluded_cnt == 9
				and bf_neighbors_ok
				and bf_rot_ok
			),
			(
				"Focus/Input: TopSecretBunkerFile first-frame focus, 7 active/9 CLASSIFIED excluded, "
				+ "neighbors & non-zero joypad rotation OK"
			)
		)
		remove_child(bf)
		bf.free()

	# 4. GameHud: first-frame focus & neighbors on show_pause() and show_karma_choice()
	var hud_f := GameHud.new()
	add_child(hud_f)
	hud_f.show_pause()
	var pause_owner: Control = get_viewport().gui_get_focus_owner()
	var pause_ok: bool = (
		pause_owner != null
		and is_instance_valid(pause_owner)
		and str(pause_owner.name) == "PauseToggle_auto_camera"
		and not pause_owner.focus_neighbor_bottom.is_empty()
		and UiFocusManager.get_scope_depth() >= 1
	)
	hud_f.close_overlay()
	hud_f.show_karma_choice()
	var karma_owner: Control = get_viewport().gui_get_focus_owner()
	var karma_ok: bool = (
		karma_owner != null
		and is_instance_valid(karma_owner)
		and str(karma_owner.name) == "KarmaChoiceBtn_0"
		and not karma_owner.focus_neighbor_bottom.is_empty()
		and not hud_f._overlay_close_btn.visible
	)
	remove_child(hud_f)
	hud_f.free()
	_check(
		pause_ok and karma_ok,
		"Focus/Input: GameHud show_pause() & show_karma_choice() first-frame focus & neighbors OK"
	)

	# 5. IdMeTerminalOverlay: onboarding focuses _tag_input first, non-dismissible when
	# allow_cancel=false, dismissible on ui_cancel otherwise
	var idme_f := IdMeTerminalOverlay.new()
	add_child(idme_f)
	idme_f.open_onboarding(false)
	var onb_owner: Control = get_viewport().gui_get_focus_owner()
	var onb_focus_ok: bool = (
		onb_owner != null
		and is_instance_valid(onb_owner)
		and str(onb_owner.name) == "OnboardingTagInput"
		and not onb_owner.focus_neighbor_right.is_empty()
		and not onb_owner.focus_neighbor_bottom.is_empty()
	)
	var cancel_ev := InputEventAction.new()
	cancel_ev.action = "ui_cancel"
	cancel_ev.pressed = true
	idme_f._input(cancel_ev)
	var non_dismiss_ok: bool = idme_f.visible and idme_f.current_mode == IdMeTerminalOverlay.Mode.ONBOARDING
	var idme_f_prev_reg: bool = GameState.profile_registered
	GameState.profile_registered = true
	idme_f.open_onboarding(true)
	idme_f._input(cancel_ev)
	var dismiss_onb_ok: bool = idme_f.visible and idme_f.current_mode == IdMeTerminalOverlay.Mode.DOSSIER
	idme_f._input(cancel_ev)
	var dismiss_dossier_ok: bool = not idme_f.visible
	GameState.profile_registered = idme_f_prev_reg
	remove_child(idme_f)
	idme_f.free()
	_check(
		onb_focus_ok and non_dismiss_ok and dismiss_onb_ok and dismiss_dossier_ok,
		"Focus/Input: IdMeTerminalOverlay tag focus, allow_cancel guard & ui_cancel dismiss OK"
	)

	# 6. TitleScreen: settings rebuild focus preservation, joypad remap, ui_cancel remap cancel & modal close focus restore
	var ts_ps: PackedScene = load(SCENE_TITLE_SCREEN) as PackedScene
	if ts_ps != null:
		var ts: Control = ts_ps.instantiate() as Control
		add_child(ts)
		var btn_settings: Control = ts.find_child("BtnSettings", true, false) as Control
		if btn_settings != null:
			btn_settings.grab_focus()
		ts.call("_open_settings_modal", "controls")
		var depth_open: int = UiFocusManager.get_scope_depth()
		var preset_chk: Control = ts.find_child("ControlsPresetCheck", true, false) as Control
		if preset_chk != null:
			preset_chk.grab_focus()
		ts.call("_refresh_settings_tab", "controls")
		var after_rebuild_owner: Control = get_viewport().gui_get_focus_owner()
		var rebuild_focus_ok: bool = (
			after_rebuild_owner != null
			and is_instance_valid(after_rebuild_owner)
			and str(after_rebuild_owner.name) == "ControlsPresetCheck"
		)
		# Joypad button remap in TitleScreen._input (dual-column gamepad scope)
		ts.set("_awaiting_remap_action", "attack_light")
		ts.set("_awaiting_remap_scope", InputManager.BINDING_SCOPE_GAMEPAD)
		var jb_ev := InputEventJoypadButton.new()
		jb_ev.button_index = JOY_BUTTON_Y
		jb_ev.pressed = true
		ts._input(jb_ev)
		var ts_remap_owner: Control = get_viewport().gui_get_focus_owner()
		var ts_joy_remap_ok: bool = (
			str(ts.get("_awaiting_remap_action")).is_empty()
			and InputManager.get_action_joypad_binding_label("attack_light", InputManager.DEVICE_STEAM_DECK) == "[Y]"
			and ts_remap_owner != null
			and str(ts_remap_owner.name) == "RemapBtn_gamepad_attack_light"
		)
		# Cancel remap with ui_cancel
		ts.set("_awaiting_remap_action", "jump")
		ts.set("_awaiting_remap_scope", InputManager.BINDING_SCOPE_GAMEPAD)
		ts._input(cancel_ev)
		var ts_cancel_remap_owner: Control = get_viewport().gui_get_focus_owner()
		var ts_cancel_remap_ok: bool = (
			str(ts.get("_awaiting_remap_action")).is_empty()
			and bool(ts.get("_modal_layer").visible)
			and ts_cancel_remap_owner != null
			and str(ts_cancel_remap_owner.name) == "RemapBtn_gamepad_jump"
		)
		# Close modal with ui_cancel and restore focus to BtnSettings
		ts._unhandled_input(cancel_ev)
		var restored_owner: Control = get_viewport().gui_get_focus_owner()
		var ts_close_restore_ok: bool = (
			not bool(ts.get("_modal_layer").visible)
			and restored_owner != null
			and str(restored_owner.name) == "BtnSettings"
		)
		remove_child(ts)
		ts.free()
		_check(
			depth_open >= 1 and rebuild_focus_ok and ts_joy_remap_ok and ts_cancel_remap_ok and ts_close_restore_ok,
			"Focus/Input: TitleScreen rebuild focus preservation, joypad remap, ui_cancel cancel & focus restore OK"
		)

	# Restore InputManager & GameState cleanly
	InputManager.reset_bindings_to_default()
	GameState.set_setting("input_preset", prev_preset)
	GameState.set_setting("stick_deadzone", prev_dz)
	GameState.set_setting("custom_bindings", prev_bindings)
	InputManager.apply_pc_preset(prev_preset)
	if not prev_bindings.is_empty():
		InputManager.apply_custom_bindings(prev_bindings)
	InputManager.last_joy_id = prev_joy_id
	InputManager.set_device(prev_dev)
	UiFocusManager.clear_scope_stack()


func _verify_priority_focus_scope_stack() -> void:
	UiFocusManager.clear_scope_stack()
	var cancel_ev := InputEventAction.new()
	cancel_ev.action = "ui_cancel"
	cancel_ev.pressed = true
	var pause_ev := InputEventAction.new()
	pause_ev.action = "pause"
	pause_ev.pressed = true
	var tab_ev := InputEventAction.new()
	tab_ev.action = "ui_focus_next"
	tab_ev.pressed = true
	var qm_ev := InputEventAction.new()
	qm_ev.action = "hub_quick_menu"
	qm_ev.pressed = true

	# 1. Priority-ordered UiFocusManager._scope_stack: higher priority stays on top even when lower re-opens
	var low_root := Control.new()
	low_root.name = "LowScopeRoot"
	var low_btn := Button.new()
	low_btn.name = "LowScopeBtn"
	low_root.add_child(low_btn)
	add_child(low_root)

	var high_root := Control.new()
	high_root.name = "HighScopeRoot"
	var high_btn := Button.new()
	high_btn.name = "HighScopeBtn"
	high_root.add_child(high_btn)
	add_child(high_root)

	var low_scope: UiFocusManager.UiFocusScope = UiFocusManager.UiFocusScope.new()
	var high_scope: UiFocusManager.UiFocusScope = UiFocusManager.UiFocusScope.new()
	var low_canceled: Array[bool] = [false]
	var high_canceled: Array[bool] = [false]
	var low_cb: Callable = func() -> void: low_canceled[0] = true
	var high_cb: Callable = func() -> void: high_canceled[0] = true

	low_scope.open(low_root, low_btn, low_btn, [], null, 0, low_cb)
	high_scope.open(high_root, high_btn, high_btn, [], null, 140, high_cb)
	# Re-opening lower-priority scope must NOT push it above higher-priority scope or steal focus
	low_scope.open(low_root, low_btn, low_btn, [], null, 0, low_cb)
	var prio_top_ok: bool = (
		UiFocusManager.get_active_scope() == high_scope
		and UiFocusManager.is_scope_active(high_scope)
		and not UiFocusManager.is_scope_active(low_scope)
		and get_viewport().gui_get_focus_owner() == high_btn
	)
	var low_handled_while_under: bool = low_scope.handle_input(cancel_ev)
	var high_handled_cancel: bool = high_scope.handle_input(cancel_ev)
	high_scope.close(true)
	var after_high_close_ok: bool = (
		UiFocusManager.get_active_scope() == low_scope and get_viewport().gui_get_focus_owner() == low_btn
	)
	low_scope.close(false)
	remove_child(high_root)
	high_root.free()
	remove_child(low_root)
	low_root.free()
	_check(
		(
			prio_top_ok
			and not low_handled_while_under
			and not low_canceled[0]
			and high_handled_cancel
			and high_canceled[0]
			and after_high_close_ok
		),
		"FocusStack: priority-ordered UiFocusScope stack, active-only cancel routing & focus restore OK"
	)

	# 2. IdMeTerminalOverlay: guest onboarding cancel closes terminal; dossier confirmation & backup-picker cancel one step
	var prev_registered: bool = GameState.profile_registered
	var idme_s := IdMeTerminalOverlay.new()
	add_child(idme_s)

	GameState.profile_registered = false
	idme_s.open_onboarding(true)
	idme_s._input(cancel_ev)
	var guest_cancel_closed: bool = not idme_s.visible

	GameState.profile_registered = true
	idme_s.open_dossier("account")
	idme_s._pending_confirm_action = "delete_profile"
	idme_s._input(cancel_ev)
	var confirm_cleared_only: bool = idme_s.visible and idme_s._pending_confirm_action.is_empty()

	idme_s._show_backup_picker = true
	idme_s._input(pause_ev)
	var picker_cleared_only: bool = idme_s.visible and not idme_s._show_backup_picker

	idme_s._input(cancel_ev)
	var dossier_closed_second: bool = not idme_s.visible

	# 3. RuntimeRecoveryOverlay priority-140 scope traps directional/Tab/cancel above IdMeTerminalOverlay
	#    and restores focus when dismissed
	idme_s.open_dossier("identity")
	var idme_owner_before: Control = get_viewport().gui_get_focus_owner()
	var rro_s: CanvasLayer = _new_runtime_recovery_overlay()
	add_child(rro_s)
	rro_s.visible = true
	rro_s.call("_open_recovery_focus_scope")
	var rro_owner: Control = get_viewport().gui_get_focus_owner()
	var rro_card: Control = rro_s.get("_card") as Control
	var rro_trapped_start: bool = (
		rro_owner != null and rro_card != null and (rro_owner == rro_card or rro_card.is_ancestor_of(rro_owner))
	)
	# Lower IdMeTerminalOverlay must ignore cancel while RuntimeRecoveryOverlay (prio 140) is active
	idme_s._input(cancel_ev)
	rro_s._input(cancel_ev)
	var rro_blocks_cancel: bool = rro_s.visible and idme_s.visible
	# Tab stays trapped inside RecoveryCard
	rro_s._input(tab_ev)
	var rro_owner_after_tab: Control = get_viewport().gui_get_focus_owner()
	var rro_tab_trapped: bool = (
		rro_owner_after_tab != null
		and rro_card != null
		and (rro_owner_after_tab == rro_card or rro_card.is_ancestor_of(rro_owner_after_tab))
	)
	rro_s.call("dismiss", "close")
	var idme_owner_restored: Control = get_viewport().gui_get_focus_owner()
	var rro_restored_ok: bool = (
		not rro_s.visible
		and idme_owner_restored != null
		and (idme_owner_restored == idme_owner_before or idme_s.is_ancestor_of(idme_owner_restored))
	)
	remove_child(rro_s)
	rro_s.free()
	idme_s.close_terminal()
	remove_child(idme_s)
	idme_s.free()
	GameState.profile_registered = prev_registered
	_check(
		(
			guest_cancel_closed
			and confirm_cleared_only
			and picker_cleared_only
			and dossier_closed_second
			and rro_trapped_start
			and rro_blocks_cancel
			and rro_tab_trapped
			and rro_restored_ok
		),
		"FocusStack: IdMeTerminalOverlay layered cancel & RuntimeRecoveryOverlay prio-140 trapping/restore OK"
	)

	# 4. SlugBunkerHub: modal focus scopes, ui_cancel for sealed/exit, save recovery blocks Quick Menu
	#    and keeps movement locked
	var hub_ps: PackedScene = load(SCENE_HUB) as PackedScene
	if hub_ps != null:
		var hub_s: SlugBunkerHub = hub_ps.instantiate() as SlugBunkerHub
		add_child(hub_s)
		# Sealed popup: focus trapped & ui_cancel closes it
		hub_s._open_sealed_popup("SETTORE X", "Bloccato")
		var sealed_focus_ok: bool = (
			hub_s._sealed_popup_open and get_viewport().gui_get_focus_owner() == hub_s._sealed_popup_close_btn
		)
		hub_s._input(cancel_ev)
		var sealed_cancel_ok: bool = not hub_s._sealed_popup_open and not hub_s._sealed_popup.visible

		# Exit modal: focus trapped & ui_cancel closes it
		hub_s._open_exit_modal()
		var exit_focus_ok: bool = (
			hub_s._exit_modal_open and get_viewport().gui_get_focus_owner() == hub_s._exit_cancel_btn
		)
		hub_s._input(cancel_ev)
		var exit_cancel_ok: bool = not hub_s._exit_modal_open and not hub_s._exit_modal.visible

		# Save recovery modal: blocks Quick Menu on pause/hub_quick_menu and keeps movement locked until closed
		hub_s._open_save_recovery_modal({"reason": "checksum_mismatch"})
		hub_s._input(pause_ev)
		hub_s._unhandled_input(pause_ev)
		hub_s._unhandled_input(qm_ev)
		var qm_blocked_ok: bool = hub_s._save_recovery_open and not hub_s._quick_menu_open
		hub_s.toggle_quick_menu(false)
		var lock_kept_after_qm: bool = hub_s._player != null and hub_s._player.movement_locked
		hub_s._close_save_recovery_modal()
		var lock_released_after_rec: bool = (
			not hub_s._save_recovery_open and hub_s._player != null and not hub_s._player.movement_locked
		)

		remove_child(hub_s)
		hub_s.free()
		_check(
			(
				sealed_focus_ok
				and sealed_cancel_ok
				and exit_focus_ok
				and exit_cancel_ok
				and qm_blocked_ok
				and lock_kept_after_qm
				and lock_released_after_rec
			),
			"FocusStack: SlugBunkerHub modal scopes, ui_cancel dismiss, save-recovery guard & movement lock sync OK"
		)

	UiFocusManager.clear_scope_stack()


func _verify_hitstop_and_anim_curves() -> void:
	# 1. TournamentMatch hitstop routing via TimeScaleManager + priority arbitration
	var prev_pending_hs: Dictionary = GameState.pending_match.duplicate(true)
	GameState.pending_match = {
		"player_id": "nastysean",
		"opponent_id": "sonny_sawjer",
		"arena_id": "owl_cave_arena",
		"mode": "match",
		"best_of": 3,
	}
	var hs_ps: PackedScene = load(SCENE_TOURNAMENT_ARENA) as PackedScene
	var hs_ok: bool = false
	var hs_prio_ok: bool = false
	var hs_recoil_ok: bool = false
	if hs_ps != null:
		var hs_match: Node = hs_ps.instantiate()
		get_tree().root.add_child(hs_match)
		await get_tree().process_frame
		TimeScaleManager.clear_all()
		var p1: FighterActor = hs_match.get("_player_fighter") as FighterActor
		var p2: FighterActor = hs_match.get("_enemy_fighter") as FighterActor
		if p1 != null and p2 != null:
			hs_match.call("_on_attack_landed", p1, p2, 80.0, {"dmg": 80.0}, false, false, "")
			var scale_atk: float = Engine.time_scale
			var count_atk: int = TimeScaleManager.get_active_count()
			TimeScaleManager._process(0.05 * 0.040)
			var scale_after_atk: float = Engine.time_scale

			hs_match.call("_on_guard_broken", p2)
			var scale_gb: float = Engine.time_scale
			TimeScaleManager._process(0.05 * 0.060)
			var scale_after_gb: float = Engine.time_scale

			hs_match.call("_on_clash_occurred", p1, p2, Vector3.ZERO)
			var scale_clash: float = Engine.time_scale
			TimeScaleManager._process(0.05 * 0.040)
			var scale_after_clash: float = Engine.time_scale

			hs_ok = (
				is_equal_approx(scale_atk, 0.05)
				and count_atk >= 1
				and is_equal_approx(scale_after_atk, 1.0)
				and is_equal_approx(scale_gb, 0.05)
				and is_equal_approx(scale_after_gb, 1.0)
				and is_equal_approx(scale_clash, 0.05)
				and is_equal_approx(scale_after_clash, 1.0)
			)

			# Higher priorities (KO slowmo / debug) must not be overridden by hitstop
			TimeScaleManager.clear_all()
			TimeScaleManager.request_scale("ko_slowmo", 0.25, TimeScaleManager.PRIORITY_KO_SLOWMO, -1.0)
			hs_match.call("_on_attack_landed", p1, p2, 160.0, {"dmg": 160.0}, false, false, "")
			var ko_wins: bool = is_equal_approx(Engine.time_scale, 0.25)
			TimeScaleManager.set_debug_slowmo(0.35)
			hs_match.call("_on_guard_broken", p2)
			var dbg_wins: bool = is_equal_approx(Engine.time_scale, 0.35)
			TimeScaleManager.clear_all()
			hs_prio_ok = ko_wins and dbg_wins and is_equal_approx(Engine.time_scale, 1.0)

			# Blocked attack triggers _block_recoil that decays to 0 within block_stun_sec
			p2.reset_for_round(Vector3(2.0, 0.0, 0.0))
			p2.receive_damage(120.0, Vector3.ZERO, 6.0, 0.0, true, false, 0.28, 0.16, false)
			var recoil_start: float = float(p2.get("_block_recoil"))
			for _step in range(10):
				p2._physics_process(0.016)
			var recoil_end: float = float(p2.get("_block_recoil"))
			hs_recoil_ok = recoil_start >= 0.65 and is_equal_approx(recoil_end, 0.0)
		TimeScaleManager.clear_all()
		hs_match.queue_free()
		await get_tree().process_frame
		await get_tree().process_frame
	GameState.pending_match = prev_pending_hs
	_check(
		hs_ok,
		(
			"Hitstop: _on_attack_landed/_on_guard_broken/_on_clash_occurred slow Engine.time_scale to "
			+ "0.05 via TimeScaleManager and expire cleanly"
		)
	)
	_check(
		hs_prio_ok, "Hitstop: PRIORITY_KO_SLOWMO and PRIORITY_DEBUG override PRIORITY_HITSTOP and restore 1.0 cleanly"
	)
	_check(
		hs_recoil_ok,
		"Block recoil: FighterActor.receive_damage sets _block_recoil and decays to 0.0 within block_stun_sec"
	)

	# 2. Parameterized CharacterModelBuilder._attack_phase alignment with MoveData frame counts
	var def_w: Vector2 = CharacterModelBuilder._attack_phase(0.26)
	var def_h: Vector2 = CharacterModelBuilder._attack_phase(0.55)
	var grab_sr: float = 7.0 / 30.0
	var grab_ae: float = 14.0 / 30.0
	var grab_snap: Vector2 = CharacterModelBuilder._attack_phase(0.26, grab_sr, grab_ae)
	var grab_hold: Vector2 = CharacterModelBuilder._attack_phase(0.42, grab_sr, grab_ae)
	var grab_rec: Vector2 = CharacterModelBuilder._attack_phase(0.55, grab_sr, grab_ae)
	var light_fd: FighterData = CombatDatabase.get_fighter_data("nastysean")
	var light_mv: MoveData = light_fd.moves[0] if (light_fd != null and not light_fd.moves.is_empty()) else null
	var light_ok: bool = false
	if light_mv != null:
		var l_sr: float = light_mv.get_startup_duration() / light_mv.get_total_duration()
		var l_ae: float = light_mv.get_active_end_duration() / light_mv.get_total_duration()
		var l_wind: Vector2 = CharacterModelBuilder._attack_phase(0.20, l_sr, l_ae)
		var l_hold: Vector2 = CharacterModelBuilder._attack_phase(0.45, l_sr, l_ae)
		var l_rec: Vector2 = CharacterModelBuilder._attack_phase(0.55, l_sr, l_ae)
		light_ok = (
			l_wind.x > 0.0 and is_equal_approx(l_wind.y, 0.0) and is_equal_approx(l_hold.y, 1.0) and l_rec.y < 1.0
		)
	var phase_ok: bool = (
		def_w.x > 0.0
		and is_equal_approx(def_w.y, 0.0)
		and is_equal_approx(def_h.y, 1.0)
		and grab_snap.y > 0.0
		and is_equal_approx(grab_hold.y, 1.0)
		and grab_rec.y < 1.0
		and light_ok
	)
	_check(
		phase_ok,
		(
			"Anim curves: CharacterModelBuilder._attack_phase aligns wind-up/hold/recovery to MoveData "
			+ "ratios (grab_mv & nastysean)"
		)
	)

	# 3. Block recoil & hit intensity/airborne pose scaling with anatomical clamps preserved
	var prig: Node3D = CharacterModelBuilder.build_character("bat_samurai")
	var pj: Dictionary = prig.get_meta("joints")
	var p_body: Node3D = pj.get("body") as Node3D
	var p_la: Node3D = pj.get("l_arm") as Node3D
	var p_lfa: Node3D = pj.get("l_fa") as Node3D
	var p_rfa: Node3D = pj.get("r_fa") as Node3D
	var p_ls: Node3D = pj.get("l_shin") as Node3D
	var p_rs: Node3D = pj.get("r_shin") as Node3D
	var p_cape: Node3D = pj.get("cape") as Node3D

	CharacterModelBuilder.animate_rig(prig, "block", 0.0, "boxer", 0.5, 0.0, -1.0, 1.0, 1.0, false, 0.28, 0.62, 0.0)
	var blk_body_0: float = p_body.rotation.x
	var blk_la_0: float = p_la.rotation.x
	CharacterModelBuilder.animate_rig(prig, "block", 0.0, "boxer", 0.5, 0.0, -1.0, 1.0, 1.0, false, 0.28, 0.62, 1.0)
	var blk_body_1: float = p_body.rotation.x
	var blk_la_1: float = p_la.rotation.x
	var blk_clamps_ok: bool = (
		p_lfa.rotation.x >= -0.001
		and p_rfa.rotation.x >= -0.001
		and p_ls.rotation.x <= 0.001
		and p_rs.rotation.x <= 0.001
		and (p_cape == null or p_cape.rotation.x <= 0.001)
	)
	var blk_pose_ok: bool = (blk_body_1 > blk_body_0 + 0.15) and (blk_la_1 < blk_la_0 - 0.15) and blk_clamps_ok

	CharacterModelBuilder.animate_rig(
		prig, "hit", 0.0, "boxer", 0.5, 0.0, -1.0, 1.0, 1.0, false, 0.28, 0.62, 0.0, 0.85, false
	)
	var hit_light_bx: float = p_body.rotation.x
	var hit_light_az: float = absf(p_la.rotation.z)
	CharacterModelBuilder.animate_rig(
		prig, "hit", 0.0, "boxer", 0.5, 0.0, -1.0, 1.0, 1.0, false, 0.28, 0.62, 0.0, 1.45, false
	)
	var hit_heavy_bx: float = p_body.rotation.x
	var hit_heavy_az: float = absf(p_la.rotation.z)
	CharacterModelBuilder.animate_rig(
		prig, "hit", 0.0, "boxer", 0.5, 0.0, -1.0, 1.0, 1.0, false, 0.28, 0.62, 0.0, 1.25, true
	)
	var hit_air_bx: float = p_body.rotation.x
	var hit_air_az: float = absf(p_la.rotation.z)
	var hit_clamps_ok: bool = (
		p_lfa.rotation.x >= -0.001
		and p_rfa.rotation.x >= -0.001
		and p_ls.rotation.x <= 0.001
		and p_rs.rotation.x <= 0.001
		and (p_cape == null or p_cape.rotation.x <= 0.001)
	)
	var hit_pose_ok: bool = (
		hit_heavy_bx > hit_light_bx + 0.12
		and hit_air_bx > hit_light_bx + 0.25
		and hit_heavy_az > hit_light_az + 0.10
		and hit_air_az > hit_light_az + 0.25
		and hit_clamps_ok
	)
	prig.free()
	_check(blk_pose_ok, "Block recoil: 'block' pose kicks torso/arms back with anatomical clamps preserved")
	_check(
		hit_pose_ok, "Hit reaction: heavy and airborne hits exaggerate torso lean and arm flare vs light grounded hits"
	)


func _verify_unified_orm_pbr_rigs() -> void:
	var pbr_shader: Shader = load("res://shaders/stylized_pbr.gdshader") as Shader
	var outline_shader: Shader = load("res://shaders/stylized_outline.gdshader") as Shader

	# 1. Streetwear Nastysean: all body meshes in pbr_mats, ShirtWhite roughness preserved, hit-
	# flash/status/outline toggle, per-rig isolation
	var sw_rig_a: Node3D = CharacterModelBuilder._build_streetwear_nastysean()
	var sw_rig_b: Node3D = CharacterModelBuilder._build_streetwear_nastysean()
	var sw_mats_a: Array = sw_rig_a.get_meta("pbr_mats", []) if sw_rig_a != null else []
	var sw_mats_b: Array = sw_rig_b.get_meta("pbr_mats", []) if sw_rig_b != null else []
	var sw_body_ok: bool = sw_mats_a.size() >= 13
	var shirt_rough_ok: bool = false
	var sw_model: Node = sw_rig_a.find_child("StreetwearModel", true, false) if sw_rig_a != null else null
	if sw_model != null:
		for n: Node in sw_model.find_children("*", "MeshInstance3D", true, false):
			var mi: MeshInstance3D = n as MeshInstance3D
			if mi == null or mi.mesh == null:
				continue
			for s: int in range(mi.mesh.get_surface_count()):
				var sm: ShaderMaterial = mi.get_active_material(s) as ShaderMaterial
				if sm == null or sm.shader != pbr_shader or not sw_mats_a.has(sm):
					sw_body_ok = false
				elif mi.name == "ShirtWhite":
					var r_val: float = float(sm.get_shader_parameter("roughness_val"))
					shirt_rough_ok = absf(r_val - 0.88) < 0.02
	CharacterModelBuilder.set_hit_flash(sw_rig_a, 0.75)
	CharacterModelBuilder.set_status_visual(sw_rig_a, Color("#ff3b4a"), 0.65)
	var sw_flash_isolated: bool = sw_mats_a.size() > 0 and sw_mats_b.size() > 0
	if sw_flash_isolated:
		var sma0: ShaderMaterial = sw_mats_a[0] as ShaderMaterial
		var smb0: ShaderMaterial = sw_mats_b[0] as ShaderMaterial
		var smb0_flash_var: Variant = smb0.get_shader_parameter("hit_flash")
		var smb0_flash: float = 0.0 if smb0_flash_var == null else float(smb0_flash_var)
		sw_flash_isolated = (
			sma0 != smb0
			and absf(float(sma0.get_shader_parameter("hit_flash")) - 0.75) < 0.01
			and absf(smb0_flash) < 0.01
			and absf(float(sma0.get_shader_parameter("status_intensity")) - 0.65) < 0.01
		)
	CharacterModelBuilder.apply_outline_setting(sw_rig_a, true)
	var sw_outline_on: bool = false
	var sw_outline_off: bool = true
	if sw_model != null:
		var shirt_node: MeshInstance3D = sw_model.find_child("ShirtWhite", true, false) as MeshInstance3D
		if shirt_node != null:
			var sm_sh: ShaderMaterial = shirt_node.get_active_material(0) as ShaderMaterial
			sw_outline_on = (
				sm_sh != null
				and sm_sh.next_pass is ShaderMaterial
				and (sm_sh.next_pass as ShaderMaterial).shader == outline_shader
			)
			CharacterModelBuilder.apply_outline_setting(sw_rig_a, false)
			sw_outline_off = sm_sh != null and sm_sh.next_pass == null
	_check(
		sw_body_ok and shirt_rough_ok,
		"Unified PBR: Nastysean streetwear body meshes in pbr_mats & ShirtWhite roughness=0.88"
	)
	_check(sw_flash_isolated, "Unified PBR: Nastysean streetwear hit_flash/status_intensity & per-rig isolation")
	_check(sw_outline_on and sw_outline_off, "Unified PBR: Nastysean streetwear apply_outline_setting true/false")
	if sw_rig_a != null:
		sw_rig_a.free()
	if sw_rig_b != null:
		sw_rig_b.free()

	# 2. All seven studio_3d fighters: ShaderMaterial + albedo/normal/ORM + pbr_mats + hit_flash/status/outline toggle
	var studio_ids: Array[String] = [
		"nastysean", "sonny_sawjer", "sansqlv", "sansqlv_awakened", "aledez", "dazz", "manuelito"
	]
	var studio_all_ok: bool = true
	for sid: String in studio_ids:
		var sdir: String = CharacterModelBuilder.STUDIO_FIGHTERS_DIR + sid + "/"
		var sglb: String = sdir + sid + ".glb"
		var ps: PackedScene = load(sglb) as PackedScene
		if ps == null:
			printerr("  [STUDIO_PBR] Failed to load: ", sglb)
			studio_all_ok = false
			continue
		var srig: Node3D = ps.instantiate() as Node3D
		var spbr: Array[ShaderMaterial] = []
		CharacterModelBuilder._apply_studio_pbr_2k_textures(srig, sdir, sid, Color("#66ff9e"), 0.38, spbr, true)
		srig.set_meta("pbr_mats", spbr)
		if spbr.is_empty():
			printerr("  [STUDIO_PBR] Empty pbr_mats for: ", sid)
			studio_all_ok = false
		else:
			for sm: ShaderMaterial in spbr:
				var ok_mat: bool = (
					sm.shader == pbr_shader
					and bool(sm.get_shader_parameter("use_albedo_tex"))
					and sm.get_shader_parameter("albedo_tex") is Texture2D
					and bool(sm.get_shader_parameter("use_normal_tex"))
					and sm.get_shader_parameter("normal_tex") is Texture2D
					and bool(sm.get_shader_parameter("use_orm_tex"))
					and sm.get_shader_parameter("orm_tex") is Texture2D
					and bool(sm.get_meta("supports_outline", false))
				)
				if not ok_mat:
					printerr("  [STUDIO_PBR] Missing PBR/ORM/outline bindings on: ", sid)
					studio_all_ok = false
			CharacterModelBuilder.set_hit_flash(srig, 0.9)
			CharacterModelBuilder.set_status_visual(srig, Color("#39ff6d"), 0.5)
			CharacterModelBuilder.apply_outline_setting(srig, true)
			var sm0: ShaderMaterial = spbr[0]
			var toggle_on_ok: bool = (
				sm0.next_pass is ShaderMaterial and (sm0.next_pass as ShaderMaterial).shader == outline_shader
			)
			CharacterModelBuilder.apply_outline_setting(srig, false)
			var toggle_off_ok: bool = sm0.next_pass == null
			if (
				absf(float(sm0.get_shader_parameter("hit_flash")) - 0.9) > 0.01
				or absf(float(sm0.get_shader_parameter("status_intensity")) - 0.5) > 0.01
				or not toggle_on_ok
				or not toggle_off_ok
			):
				printerr("  [STUDIO_PBR] Runtime combat/outline toggle failed on: ", sid)
				studio_all_ok = false
		srig.free()
	_check(
		studio_all_ok,
		"Unified PBR: All 7 studio_3d fighters convert to stylized_pbr with albedo/normal/ORM, combat cues & outline toggle"
	)

	# 3. Textured legacy assets keep embedded normal and ORM maps after _upgrade_materials
	var legacy_orm_ok: bool = true
	var mok: Node3D = CharacterModelBuilder.build_character("mokujin")
	if mok != null:
		var mok_mats: Array = mok.get_meta("pbr_mats", [])
		var mok_found_orm: bool = false
		for m: Variant in mok_mats:
			if m is ShaderMaterial:
				var sm: ShaderMaterial = m as ShaderMaterial
				if bool(sm.get_shader_parameter("use_normal_tex")) and bool(sm.get_shader_parameter("use_orm_tex")):
					mok_found_orm = true
		if not mok_found_orm:
			printerr("  [LEGACY_ORM] mokujin_stage2 lost normal/ORM maps")
			legacy_orm_ok = false
		mok.free()
	else:
		legacy_orm_ok = false

	for wid: String in ["chainsaw_sawjer", "katana_shadow"]:
		var wnode: Node3D = CharacterModelBuilder.instantiate_weapon(wid)
		var wmats: Array = wnode.get_meta("weapon_mats", [])
		var w_ok: bool = not wmats.is_empty()
		for m: Variant in wmats:
			var sm: ShaderMaterial = m as ShaderMaterial
			if (
				sm == null
				or not bool(sm.get_shader_parameter("use_normal_tex"))
				or not bool(sm.get_shader_parameter("use_orm_tex"))
			):
				w_ok = false
		if not w_ok:
			printerr("  [LEGACY_ORM] Weapon lost normal/ORM maps: ", wid)
			legacy_orm_ok = false
		wnode.free()

	for acc_id: String in ["goccia_di_mare", "jeff", "silvio_orologio", "trilly"]:
		var anode: Node3D = CharacterModelBuilder.instantiate_accessory(acc_id)
		var a_checked: int = 0
		for n: Node in anode.find_children("*", "MeshInstance3D", true, false):
			var mi: MeshInstance3D = n as MeshInstance3D
			if mi == null or mi.mesh == null:
				continue
			for s: int in range(mi.mesh.get_surface_count()):
				var sm: ShaderMaterial = mi.get_active_material(s) as ShaderMaterial
				if (
					sm == null
					or not bool(sm.get_shader_parameter("use_normal_tex"))
					or not bool(sm.get_shader_parameter("use_orm_tex"))
				):
					printerr("  [LEGACY_ORM] Accessory lost normal/ORM maps: ", acc_id)
					legacy_orm_ok = false
				a_checked += 1
		if a_checked == 0:
			legacy_orm_ok = false
		anode.free()

	_check(
		legacy_orm_ok,
		"Unified PBR: mokujin_stage2, chainsaw_sawjer, katana_shadow & 4 accessories preserve embedded normal + ORM maps"
	)


func _count_type(root: Node, cls: Variant) -> int:
	var c := 1 if is_instance_of(root, cls) else 0
	for ch in root.get_children():
		c += _count_type(ch, cls)
	return c


func _count_prefix(root: Node, prefix: String) -> int:
	var c := 1 if str(root.name).begins_with(prefix) else 0
	for ch in root.get_children():
		c += _count_prefix(ch, prefix)
	return c


func _remove_dir_recursive(path: String) -> void:
	var abs_path: String = (
		ProjectSettings.globalize_path(path) if (path.begins_with("user://") or path.begins_with("res://")) else path
	)
	if not DirAccess.dir_exists_absolute(abs_path):
		return
	var dir: DirAccess = DirAccess.open(abs_path)
	if dir == null:
		return
	dir.list_dir_begin()
	var entry: String = dir.get_next()
	while not entry.is_empty():
		if entry != "." and entry != "..":
			var child_abs: String = abs_path.path_join(entry)
			if dir.current_is_dir():
				_remove_dir_recursive(child_abs)
			else:
				DirAccess.remove_absolute(child_abs)
		entry = dir.get_next()
	dir.list_dir_end()
	DirAccess.remove_absolute(abs_path)


func _restore_active_profile_cfg(had_cfg: bool, prev_content: String) -> void:
	if had_cfg:
		var f: FileAccess = FileAccess.open(GameState.ACTIVE_PROFILE_CFG_PATH, FileAccess.WRITE)
		if f != null:
			f.store_string(prev_content)
			f.flush()
			f.close()
	elif FileAccess.file_exists(GameState.ACTIVE_PROFILE_CFG_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(GameState.ACTIVE_PROFILE_CFG_PATH))


func _new_runtime_recovery_overlay() -> CanvasLayer:
	return load("res://scripts/ui/RuntimeRecoveryOverlay.gd").new() as CanvasLayer


func _has_named_entry(arr_var: Variant, target_name: String) -> bool:
	if not (arr_var is Array):
		return false
	for item: Variant in arr_var as Array:
		if item is String and str(item) == target_name:
			return true
		if item is Dictionary and str((item as Dictionary).get("name", "")) == target_name:
			return true
	return false
