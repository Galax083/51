extends RefCounted

## Static filesystem and asset-import audit helpers shared by verify_project.gd.


static func read_png_ihdr_size(path: String) -> Vector2i:
	if not FileAccess.file_exists(path):
		return Vector2i(-1, -1)
	var f: FileAccess = FileAccess.open(path, FileAccess.READ)
	if f == null:
		return Vector2i(-1, -1)
	var hdr: PackedByteArray = f.get_buffer(24)
	f.close()
	if hdr.size() < 24:
		return Vector2i(-1, -1)
	if (
		hdr[0] != 0x89
		or hdr[1] != 0x50
		or hdr[2] != 0x4E
		or hdr[3] != 0x47
		or hdr[4] != 0x0D
		or hdr[5] != 0x0A
		or hdr[6] != 0x1A
		or hdr[7] != 0x0A
	):
		return Vector2i(-1, -1)
	if hdr[12] != 0x49 or hdr[13] != 0x48 or hdr[14] != 0x44 or hdr[15] != 0x52:
		return Vector2i(-1, -1)
	var w: int = (int(hdr[16]) << 24) | (int(hdr[17]) << 16) | (int(hdr[18]) << 8) | int(hdr[19])
	var h: int = (int(hdr[20]) << 24) | (int(hdr[21]) << 16) | (int(hdr[22]) << 8) | int(hdr[23])
	return Vector2i(w, h)


static func scan_dir(path: String, forbidden: Array, out_found: Array[String]) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	dir.list_dir_begin()
	var entry_name := dir.get_next()
	while entry_name != "":
		if not entry_name.begins_with("."):
			var full := path.path_join(entry_name)
			if dir.current_is_dir():
				scan_dir(full, forbidden, out_found)
			else:
				if forbidden.has(entry_name.get_extension().to_lower()):
					out_found.append(full)
		entry_name = dir.get_next()
	dir.list_dir_end()


static func audit_texture_imports_recursive(path: String, stats: Dictionary) -> void:
	var dir := DirAccess.open(path)
	if dir == null:
		return
	dir.list_dir_begin()
	var entry := dir.get_next()
	while entry != "":
		if not entry.begins_with("."):
			var full := path.path_join(entry)
			if dir.current_is_dir():
				audit_texture_imports_recursive(full, stats)
			else:
				var lower := entry.to_lower()
				if (
					lower.ends_with(".png.import")
					or lower.ends_with(".jpg.import")
					or lower.ends_with(".jpeg.import")
					or lower.ends_with(".webp.import")
				):
					var cfg := ConfigFile.new()
					var err := cfg.load(full)
					var is_ui := full.begins_with("res://assets/ui/")
					if is_ui:
						stats["checked_ui"] = int(stats["checked_ui"]) + 1
						if err != OK:
							(stats["bad_ui"] as Array).append("%s (parse_err=%d)" % [full, err])
						else:
							var ui_mode := int(cfg.get_value("params", "compress/mode", -1))
							var ui_mip := bool(cfg.get_value("params", "mipmaps/generate", false))
							var ui_meta: Variant = cfg.get_value("remap", "metadata", {})
							var ui_vram_ok := (
								(ui_meta is Dictionary) and bool((ui_meta as Dictionary).get("vram_texture", false))
							)
							if ui_mode != 2 or not ui_mip or not ui_vram_ok:
								(stats["bad_ui"] as Array).append(
									"%s (mode=%d mip=%s vram=%s)" % [full, ui_mode, str(ui_mip), str(ui_vram_ok)]
								)
					else:
						stats["checked_3d"] = int(stats["checked_3d"]) + 1
						if err != OK:
							(stats["bad_3d"] as Array).append("%s (parse_err=%d)" % [full, err])
						else:
							var mode := int(cfg.get_value("params", "compress/mode", -1))
							var mip := bool(cfg.get_value("params", "mipmaps/generate", false))
							var norm := int(cfg.get_value("params", "compress/normal_map", 0))
							var meta_var: Variant = cfg.get_value("remap", "metadata", {})
							var vram_ok := (
								(meta_var is Dictionary) and bool((meta_var as Dictionary).get("vram_texture", false))
							)
							var is_normal := (
								("_normal" in lower) or lower.begins_with("normal_") or lower.begins_with("normal.")
							)
							var norm_ok := (not is_normal) or norm == 1
							if mode != 2 or not mip or not vram_ok or not norm_ok:
								(stats["bad_3d"] as Array).append(
									"%s (mode=%d mip=%s vram=%s norm=%d)" % [full, mode, str(mip), str(vram_ok), norm]
								)
		entry = dir.get_next()
	dir.list_dir_end()


static func verify_arena_thumbnails_random_and_p2_preview(
	host: Node, check_cb: Callable, scene_title_screen: String
) -> void:
	var prev_pending: Dictionary = GameState.pending_match.duplicate(true)
	var ts_ps: PackedScene = load(scene_title_screen)
	var ts := ts_ps.instantiate()
	host.add_child(ts)

	# 1. Arenas tab: all 10 thumbnails + Random Stage card
	ts._open_tournament_modal("arenas")
	var all_thumbs_ok: bool = ts.find_child("ArenaSelectBtn_random", true, false) != null
	for raw_ar in GameDatabase.ARENAS:
		var aid: String = str((raw_ar as Dictionary).get("id", ""))
		var trect: TextureRect = ts.find_child("ArenaThumb_" + aid, true, false) as TextureRect
		if trect == null or trect.texture == null:
			all_thumbs_ok = false
			printerr("  [ARENA_UI] Missing ArenaThumb texture for: ", aid)
	check_cb.call(all_thumbs_ok, "Arenas tab renders all 10 imported stage thumbnails and Random Stage card")

	# 2. Random Stage selection hides OwlCageToggle and resolves cleanly
	var rnd_stage_btn: Button = ts.find_child("ArenaSelectBtn_random", true, false) as Button
	if rnd_stage_btn != null:
		rnd_stage_btn.pressed.emit()
	ts._open_tournament_modal("roster")
	var cage_chk: CheckButton = ts.find_child("OwlCageToggle", true, false) as CheckButton
	var launch_thumb: TextureRect = ts.find_child("LaunchArenaThumb", true, false) as TextureRect
	var launch_rnd_badge: Label = ts.find_child("LaunchArenaRandomBadge", true, false) as Label
	var resolved_ar: String = str(ts._resolve_arena_id(ts._selected_arena_id))
	var resolved_ar_ok: bool = (
		ts._selected_arena_id == "random"
		and cage_chk != null
		and not cage_chk.visible
		and launch_rnd_badge != null
		and launch_rnd_badge.visible
		and not GameDatabase.get_arena(resolved_ar).is_empty()
	)
	# Switch launch bar ArenaSelect to owl_cave_arena and verify compact thumbnail + cage toggle appear
	var ar_opt: OptionButton = ts.find_child("ArenaSelect", true, false) as OptionButton
	var owl_idx: int = -1
	for i in range(GameDatabase.ARENAS.size()):
		if str((GameDatabase.ARENAS[i] as Dictionary).get("id", "")) == "owl_cave_arena":
			owl_idx = i + 1
			break
	if ar_opt != null and owl_idx >= 0:
		ar_opt.item_selected.emit(owl_idx)
	var launch_thumb_ok: bool = (
		ts._selected_arena_id == "owl_cave_arena"
		and cage_chk != null
		and cage_chk.visible
		and launch_thumb != null
		and launch_thumb.visible
		and launch_thumb.texture != null
	)
	check_cb.call(
		resolved_ar_ok and launch_thumb_ok,
		"Random Stage hides OwlCageToggle, resolves to valid arena, and launch bar displays active stage thumbnail"
	)

	# 3. Random Character in CharacterSelectGrid rolls P1 when P1 active and P2 when P2 active
	var cg: GridContainer = ts.find_child("CharacterSelectGrid", true, false) as GridContainer
	var rnd_char_btn: Button = ts.find_child("RosterRandomBtn", true, false) as Button
	var p1_before: String = str(ts._selected_roster_id)
	if rnd_char_btn != null:
		rnd_char_btn.pressed.emit()
	var p1_after: String = str(ts._selected_roster_id)
	var p1_rnd_ok: bool = (
		cg != null and cg.get_child_count() == 16 and GameDatabase.ROSTER_ORDER.has(p1_after) and p1_after != p1_before
	)

	var p2_btn: Button = ts.find_child("PickTargetP2Btn", true, false) as Button
	if p2_btn != null:
		p2_btn.pressed.emit()
	var p2_before: String = str(ts._selected_opponent_id)
	var rnd_char_btn_p2: Button = ts.find_child("RosterRandomBtn", true, false) as Button
	if rnd_char_btn_p2 != null:
		rnd_char_btn_p2.pressed.emit()
	var p2_after: String = str(ts._selected_opponent_id)
	var p2_rnd_ok: bool = GameDatabase.ROSTER_ORDER.has(p2_after) and p2_after != p2_before
	check_cb.call(
		p1_rnd_ok and p2_rnd_ok,
		"Random Character button keeps 16-slot grid and rolls valid fighters for active P1/P2 target"
	)

	# 4. Active-target P2 preview updates 3D rig, portrait card, header badge, and alternate form controls
	ts._selected_roster_id = "nastysean"
	ts._selected_form_id = ""
	ts._selected_opponent_id = "sonny_sawjer"
	ts._selected_opponent_form_id = ""
	ts._selected_pick_target = "p1"
	ts._open_tournament_modal("roster")
	var p2_toggle_btn: Button = ts.find_child("PickTargetP2Btn", true, false) as Button
	if p2_toggle_btn != null:
		p2_toggle_btn.pressed.emit()
	var p2_badge: PanelContainer = ts.find_child("PreviewTargetBadge", true, false) as PanelContainer
	var p2_badge_txt: String = (
		(p2_badge.get_child(0) as Label).text
		if (p2_badge != null and p2_badge.get_child_count() > 0 and p2_badge.get_child(0) is Label)
		else ""
	)
	var p2_header: Label = ts.find_child("PreviewFighterHeader", true, false) as Label
	var p2_card_base: TextureRect = ts.find_child("FighterCardPortrait", true, false) as TextureRect
	var p2_form_btn: Button = ts.find_child("FormBtn_sonny_risveglio", true, false) as Button
	var p2_preview_base_ok: bool = (
		ts._preview_rig != null
		and "P2" in p2_badge_txt
		and p2_header != null
		and "Sonny" in p2_header.text
		and p2_card_base != null
		and p2_card_base.texture == GameDatabase.get_card_texture("sonny_sawjer", "")
		and p2_form_btn != null
	)
	if p2_form_btn != null:
		p2_form_btn.pressed.emit()
	var p2_card_alt: TextureRect = ts.find_child("FighterCardPortrait", true, false) as TextureRect
	var p2_preview_form_ok: bool = (
		ts._selected_opponent_form_id == "sonny_risveglio"
		and ts._selected_form_id == ""
		and p2_card_alt != null
		and p2_card_alt.texture == GameDatabase.get_card_texture("sonny_sawjer", "sonny_risveglio")
	)
	check_cb.call(
		p2_preview_base_ok and p2_preview_form_ok,
		"PickTargetP2Btn binds 3D rig, portrait card, header badge, and alternate forms to P2"
	)

	ts.close_overlay()
	ts.free()
	await host.get_tree().process_frame

	# 5. Match startup spawns _enemy_fighter with opponent_form_id active and resolves random arena
	GameState.pending_match = {
		"player_id": "nastysean",
		"form_id": "",
		"opponent_id": "sonny_sawjer",
		"opponent_form_id": "sonny_risveglio",
		"arena_id": "random",
		"mode": "match",
		"best_of": 3,
		"dummy_mode": "stand",
		"cage_enabled": false,
		"p2_control_mode": "cpu",
		"ai_difficulty": "normal",
	}
	var tm_ps: PackedScene = load("res://scenes/tournament/tournament_arena.tscn")
	var tm_inst := tm_ps.instantiate()
	host.add_child(tm_inst)
	var p2_spawn_ok: bool = (
		tm_inst._enemy_fighter != null
		and str(tm_inst._enemy_fighter.fighter_id) == "sonny_sawjer"
		and str(tm_inst._enemy_fighter.active_form_id) == "sonny_risveglio"
		and not GameDatabase.get_arena(str(tm_inst._arena_id_cached)).is_empty()
	)
	check_cb.call(
		p2_spawn_ok, "TournamentMatch spawns _enemy_fighter with opponent_form_id active and resolves random arena"
	)
	tm_inst.free()
	GameState.pending_match = prev_pending
	await host.get_tree().process_frame


static func verify_unified_orm_pbr_rigs(check_cb: Callable) -> void:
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
	check_cb.call(
		sw_body_ok and shirt_rough_ok,
		"Unified PBR: Nastysean streetwear body meshes in pbr_mats & ShirtWhite roughness=0.88"
	)
	check_cb.call(sw_flash_isolated, "Unified PBR: Nastysean streetwear hit_flash/status_intensity & per-rig isolation")
	check_cb.call(
		sw_outline_on and sw_outline_off, "Unified PBR: Nastysean streetwear apply_outline_setting true/false"
	)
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
	(
		check_cb
		. call(
			studio_all_ok,
			"Unified PBR: All 7 studio_3d fighters convert to stylized_pbr with albedo/normal/ORM, combat cues & outline toggle"
		)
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

	(
		check_cb
		. call(
			legacy_orm_ok,
			"Unified PBR: mokujin_stage2, chainsaw_sawjer, katana_shadow & 4 accessories preserve embedded normal + ORM maps"
		)
	)
