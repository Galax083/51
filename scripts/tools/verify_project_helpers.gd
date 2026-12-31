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


static func verify_training_demo_hud_pin_and_move_metadata(
	runner: Node, scene_tournament_arena: String, scene_top_secret: String
) -> void:
	# 1. MoveData AttackHeight enum, hits_low sync & frame advantage helpers
	var md_test := MoveData.new()
	md_test.startup_frames = 8
	md_test.active_frames = 6
	md_test.recovery_frames = 14
	md_test.hit_stun_frames = 20
	md_test.block_stun_frames = 10
	md_test.attack_height = MoveData.AttackHeight.LOW
	var low_sync_ok: bool = md_test.hits_low and md_test.get_attack_height_label() == "LOW"
	md_test.attack_height = MoveData.AttackHeight.OVERHEAD
	var oh_sync_ok: bool = (not md_test.hits_low) and md_test.get_attack_height_label() == "OVERHEAD"
	md_test.hits_low = true
	var rev_sync_ok: bool = md_test.get_attack_height() == MoveData.AttackHeight.LOW
	var adv_ok: bool = (
		md_test.get_advantage_on_hit() == (md_test.hit_stun_frames - md_test.recovery_frames)
		and md_test.get_advantage_on_block() == (md_test.block_stun_frames - md_test.recovery_frames)
		and md_test.get_advantage_on_hit() == 6
		and md_test.get_advantage_on_block() == -4
	)
	runner.call(
		"_check",
		low_sync_ok and oh_sync_ok and rev_sync_ok and adv_ok,
		"MoveData: AttackHeight enum, hits_low sync e get_advantage_on_hit/block OK"
	)

	# 2. Competitive match: Play Demo & Pin to HUD must be disabled outside Training Mode
	var prev_pending: Dictionary = GameState.pending_match.duplicate(true)
	GameState.pending_match = {
		"player_id": "nastysean",
		"opponent_id": "sonny_sawjer",
		"arena_id": "owl_cave_arena",
		"mode": "match",
		"best_of": 3,
	}
	var comp_subvp_count: int = -1
	var comp_ps: PackedScene = load(scene_tournament_arena) as PackedScene
	if comp_ps != null:
		var comp_m: Node = comp_ps.instantiate()
		runner.add_child(comp_m)
		await runner.get_tree().process_frame
		comp_subvp_count = comp_m.find_children("*", "SubViewport", true, false).size()
		comp_m.call("_open_movelist", 1)
		await runner.get_tree().process_frame
		var comp_ov: TournamentMovelistOverlay = comp_m.call("get_movelist_overlay") as TournamentMovelistOverlay
		var comp_no_training_btns: bool = (
			comp_ov != null
			and not comp_ov.is_training_mode()
			and comp_ov.find_child("PlayDemoButton", true, false) == null
			and comp_ov.find_child("PinHudButton", true, false) == null
			and comp_ov.find_child("AttackHeightBadge", true, false) != null
			and comp_ov.find_child("OnHitAdvantageBadge", true, false) != null
			and comp_ov.find_child("OnBlockAdvantageBadge", true, false) != null
		)
		comp_m.call("_close_movelist", false)
		runner.remove_child(comp_m)
		comp_m.free()
		runner.call(
			"_check",
			comp_no_training_btns,
			"TournamentMovelistOverlay: badge AttackHeight/Advantage presenti e Demo/Pin disabilitati fuori Training OK"
		)

	# 3. Training Mode: Play Demo, Pin to HUD, device switch & zero new SubViewports
	GameState.pending_match = {
		"player_id": "nastysean",
		"opponent_id": "mokujin",
		"arena_id": "owl_cave_arena",
		"mode": "training",
	}
	if comp_ps != null:
		var tr_m: Node = comp_ps.instantiate()
		runner.add_child(tr_m)
		await runner.get_tree().process_frame
		var subvp_count: int = tr_m.find_children("*", "SubViewport", true, false).size()
		tr_m.call("_open_movelist", 1)
		await runner.get_tree().process_frame
		var tr_ov: TournamentMovelistOverlay = tr_m.call("get_movelist_overlay") as TournamentMovelistOverlay
		var tr_player: FighterActor = tr_m.get("_player_fighter") as FighterActor
		var tr_tel: TrainingTelemetry = tr_m.get("_training_telemetry") as TrainingTelemetry
		var fd: FighterData = tr_player.fighter_data if tr_player != null else null
		var sample_mv: MoveData = fd.moves[5] if (fd != null and fd.moves.size() > 5) else null

		var tr_cards_ok: bool = (
			tr_ov != null
			and tr_ov.is_training_mode()
			and tr_ov.find_child("PlayDemoButton", true, false) != null
			and tr_ov.find_child("PinHudButton", true, false) != null
			and subvp_count == comp_subvp_count
			and tr_ov.find_children("*", "SubViewport", true, false).size() == 0
		)

		# Pin to HUD + Telemetry advantage parity + device switch + unpin
		var pin_ok: bool = false
		if tr_ov != null and sample_mv != null:
			tr_ov.pin_toggled.emit(sample_mv)
			var pin_panel: PanelContainer = tr_m.call("get_pinned_move_panel") as PanelContainer
			var pin_input_lbl: Label = (
				pin_panel.find_child("PinnedMoveInputLabel", true, false) as Label if pin_panel != null else null
			)
			var pin_adv_lbl: Label = (
				pin_panel.find_child("PinnedMoveAdvantageLabel", true, false) as Label if pin_panel != null else null
			)
			if tr_tel != null:
				tr_tel.refresh_live_frame_data()
			var tel_match: bool = (
				tr_tel != null
				and tr_tel.live_advantage_hit == sample_mv.get_advantage_on_hit()
				and tr_tel.live_advantage_block == sample_mv.get_advantage_on_block()
			)
			var adv_txt: String = pin_adv_lbl.text if pin_adv_lbl != null else ""
			var prev_dev: String = InputPromptManager.current_device
			InputPromptManager.current_device = "kbm"
			var kb_txt: String = pin_input_lbl.text if pin_input_lbl != null else ""
			InputPromptManager.current_device = "xbox"
			var xb_txt: String = pin_input_lbl.text if pin_input_lbl != null else ""
			InputPromptManager.current_device = prev_dev
			tr_m.call("cycle_pinned_move", 1)
			var cycled_mv: MoveData = tr_m.call("get_pinned_move") as MoveData
			var pinned_vis_ok: bool = (
				pin_panel != null
				and pin_panel.visible
				and ("HIT %+d" % sample_mv.get_advantage_on_hit()) in adv_txt
				and ("BLK %+d" % sample_mv.get_advantage_on_block()) in adv_txt
				and tel_match
				and kb_txt != xb_txt
				and cycled_mv != null
				and cycled_mv != sample_mv
			)
			tr_m.call("unpin_move")
			pin_ok = pinned_vis_ok and (not pin_panel.visible) and tr_m.call("get_pinned_move") == null

		# Play Demo closes movelist, triggers move on FighterActor, and restores input lock
		var demo_ok: bool = false
		if tr_ov != null and sample_mv != null and tr_player != null:
			tr_ov.demo_requested.emit(sample_mv)
			var started_ok: bool = (
				not tr_ov.visible
				and not runner.get_tree().paused
				and bool(tr_m.call("is_training_demo_active"))
				and tr_player.training_input_suspended
				and tr_player.sim.active_move == sample_mv
			)
			var demo_steps: int = int(ceilf((sample_mv.get_total_duration() + 0.15) / 0.05))
			for _di: int in range(demo_steps):
				tr_m._process(0.05)
			demo_ok = (
				started_ok
				and (not bool(tr_m.call("is_training_demo_active")))
				and (not tr_player.training_input_suspended)
			)

		runner.remove_child(tr_m)
		tr_m.free()
		runner.call(
			"_check",
			tr_cards_ok and pin_ok and demo_ok,
			"Training Mode: Play Demo (zero input lock leak), Pin to HUD (glyph switch/unpin) e 0 nuovi SubViewport OK"
		)
	GameState.pending_match = prev_pending

	# 4. TopSecretBunkerFile: selecting a move row plays mv.anim on _preview_rig and returns to idle
	var bf_ps: PackedScene = load(scene_top_secret) as PackedScene
	if bf_ps != null:
		var bf_inst: TopSecretBunkerFile = bf_ps.instantiate() as TopSecretBunkerFile
		runner.add_child(bf_inst)
		await runner.get_tree().process_frame
		bf_inst.select_fighter("nastysean")
		bf_inst.select_tab(TopSecretBunkerFile.TAB_MOVES)
		await runner.get_tree().process_frame
		var fd_ns: FighterData = CombatDatabase.get_fighter_data("nastysean")
		var target_mv: MoveData = fd_ns.moves[5] if (fd_ns != null and fd_ns.moves.size() > 5) else null
		bf_inst.call("_on_move_row_selected", 5)
		var playing_ok: bool = (
			target_mv != null
			and bf_inst.is_playing_preview_move()
			and bf_inst.get_preview_move_anim() == target_mv.anim
		)
		var step_count: int = int(ceilf((target_mv.get_total_duration() + 0.12) / 0.05)) if target_mv != null else 10
		for _bi: int in range(step_count):
			bf_inst._process(0.05)
		var returned_idle_ok: bool = (
			not bf_inst.is_playing_preview_move() and bf_inst.get_preview_move_anim().is_empty()
		)
		runner.remove_child(bf_inst)
		bf_inst.free()
		runner.call(
			"_check",
			playing_ok and returned_idle_ok,
			"TopSecretBunkerFile: selezione mossa riproduce mv.anim su _preview_rig e ritorna a idle OK"
		)


static func verify_unified_orm_pbr_rigs(runner: Node) -> void:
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
	runner.call(
		"_check",
		sw_body_ok and shirt_rough_ok,
		"Unified PBR: Nastysean streetwear body meshes in pbr_mats & ShirtWhite roughness=0.88"
	)
	runner.call(
		"_check", sw_flash_isolated, "Unified PBR: Nastysean streetwear hit_flash/status_intensity & per-rig isolation"
	)
	runner.call(
		"_check", sw_outline_on and sw_outline_off, "Unified PBR: Nastysean streetwear apply_outline_setting true/false"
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
		runner
		. call(
			"_check",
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
		runner
		. call(
			"_check",
			legacy_orm_ok,
			"Unified PBR: mokujin_stage2, chainsaw_sawjer, katana_shadow & 4 accessories preserve embedded normal + ORM maps"
		)
	)
