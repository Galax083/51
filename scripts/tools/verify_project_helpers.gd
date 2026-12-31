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


static func verify_per_fighter_animation_packs(host: Node) -> Dictionary:
	var fighters: Array[String] = [
		"aledez",
		"dazz",
		"manuelito",
		"nastysean",
		"sansqlv",
		"sansqlv_awakened",
		"sonny_sawjer",
	]
	var sig_probes: Dictionary = {
		"sonny_sawjer": "chainsaw_rip",
		"aledez": "gun_shot",
		"manuelito": "occult_palm_slash",
		"sansqlv_awakened": "slash_h",
		"sansqlv": "sans_quake_slam",
		"nastysean": "hook_r",
		"dazz": "spin_kick",
	}
	var packs_ok: bool = true
	var filter_ok: bool = true
	var sig_travel_ok: bool = true
	var idle_poses: Dictionary = {}
	var attack_poses: Dictionary = {}

	for fid: String in fighters:
		var rig: Node3D = CharacterModelBuilder.build_character(fid)
		host.add_child(rig)
		var pack_id: String = str(rig.get_meta("anim_pack_id", ""))
		var lib_a: AnimationLibrary = CharacterRigProfile.get_animation_library_for_fighter(fid)
		var lib_b: AnimationLibrary = CharacterRigProfile.get_animation_library_for_fighter(fid)
		if pack_id != fid or lib_a == null or lib_a != lib_b:
			printerr("  [ANIM_PACK] Invalid pack_id or cache for %s: pack_id=%s" % [fid, pack_id])
			packs_ok = false

		var skel: Skeleton3D = rig.find_child("GeneralSkeleton", true, false) as Skeleton3D
		var tree: AnimationTree = rig.get_node_or_null("FighterAnimationTree") as AnimationTree
		if skel == null or tree == null:
			printerr("  [ANIM_PACK] Missing GeneralSkeleton or FighterAnimationTree for %s" % fid)
			packs_ok = false
			host.remove_child(rig)
			rig.free()
			continue

		for track_path: String in CharacterRigProfile.UPPER_BODY_FILTER_TRACKS:
			var bone_name: String = track_path.get_slice(":", 1)
			if skel.find_bone(bone_name) < 0:
				printerr("  [ANIM_PACK] UPPER_BODY_FILTER_TRACKS bone '%s' missing on %s" % [bone_name, fid])
				filter_ok = false

		tree.active = true
		tree.advance(0.12)
		var r_arm: int = skel.find_bone("RightUpperArm")
		var l_arm: int = skel.find_bone("LeftUpperArm")
		if r_arm >= 0 and l_arm >= 0:
			idle_poses[fid] = [skel.get_bone_pose_rotation(r_arm), skel.get_bone_pose_rotation(l_arm)]

		CharacterRigProfile.travel_state(rig, "attack")
		tree.advance(0.25)
		if r_arm >= 0 and l_arm >= 0:
			attack_poses[fid] = [skel.get_bone_pose_rotation(r_arm), skel.get_bone_pose_rotation(l_arm)]

		var sig_name: String = str(sig_probes.get(fid, ""))
		if not sig_name.is_empty():
			var travelled: String = CharacterRigProfile.travel_state(rig, sig_name)
			tree.advance(0.15)
			if travelled != sig_name:
				printerr(
					"  [ANIM_PACK] Signature travel failed for %s: expected %s got %s" % [fid, sig_name, travelled]
				)
				sig_travel_ok = false

		var fallback_state: String = CharacterRigProfile.travel_state(rig, "unauthored_future_move")
		if fallback_state != "attack":
			printerr("  [ANIM_PACK] Fallback travel failed for %s: got %s" % [fid, fallback_state])
			sig_travel_ok = false

		CharacterRigProfile.set_upper_body_add_amount(rig, 0.35)
		tree.advance(0.10)
		CharacterRigProfile.set_upper_body_add_amount(rig, 0.0)

		host.remove_child(rig)
		rig.free()

	var distinct_ok: bool = false
	if idle_poses.has("sonny_sawjer") and idle_poses.has("aledez"):
		var s_idle: Array = idle_poses["sonny_sawjer"] as Array
		var a_idle: Array = idle_poses["aledez"] as Array
		var s_atk: Array = attack_poses.get("sonny_sawjer", s_idle) as Array
		var a_atk: Array = attack_poses.get("aledez", a_idle) as Array
		var idle_diff: float = maxf(
			(s_idle[0] as Quaternion).angle_to(a_idle[0] as Quaternion),
			(s_idle[1] as Quaternion).angle_to(a_idle[1] as Quaternion)
		)
		var atk_diff: float = maxf(
			(s_atk[0] as Quaternion).angle_to(a_atk[0] as Quaternion),
			(s_atk[1] as Quaternion).angle_to(a_atk[1] as Quaternion)
		)
		distinct_ok = idle_diff > 0.05 and atk_diff > 0.05
		if not distinct_ok:
			printerr("  [ANIM_PACK] Poses not distinct: idle_diff=%.4f atk_diff=%.4f" % [idle_diff, atk_diff])

	return {
		"packs_ok": packs_ok,
		"filter_ok": filter_ok,
		"sig_travel_ok": sig_travel_ok,
		"distinct_ok": distinct_ok,
	}


static func verify_notification_duration_settings(
	host: Node, check_cb: Callable, scene_title_screen: String, scene_hub: String, scene_tournament_arena: String
) -> void:
	var gs: Node = host.get_node("/root/GameState")
	var old_ext: bool = bool(gs.get("extended_notification_duration_enabled"))
	var default_ok: bool = old_ext == false

	gs.call("set_setting", "extended_notification_duration_enabled", false)
	var floor_default_ok: bool = (
		is_equal_approx(float(gs.call("get_toast_duration", 0.95)), 3.5)
		and is_equal_approx(float(gs.call("get_toast_duration", 2.6)), 3.5)
		and is_equal_approx(float(gs.call("get_toast_duration", 4.2)), 4.2)
		and is_equal_approx(float(gs.call("get_banner_duration", 0.45)), 2.0)
		and is_equal_approx(float(gs.call("get_banner_duration", 1.2)), 2.0)
		and is_equal_approx(float(gs.call("get_banner_duration", 2.5)), 2.5)
		and is_equal_approx(float(gs.call("get_notification_duration", 0.5, "toast")), 3.5)
		and is_equal_approx(float(gs.call("get_notification_duration", 0.5, "banner")), 2.0)
	)

	gs.call("set_setting", "extended_notification_duration_enabled", true)
	var floor_2x_ok: bool = (
		is_equal_approx(float(gs.call("get_toast_duration", 0.95)), 7.0)
		and is_equal_approx(float(gs.call("get_toast_duration", 2.6)), 7.0)
		and is_equal_approx(float(gs.call("get_toast_duration", 4.2)), 8.4)
		and is_equal_approx(float(gs.call("get_banner_duration", 0.45)), 4.0)
		and is_equal_approx(float(gs.call("get_banner_duration", 1.2)), 4.0)
		and is_equal_approx(float(gs.call("get_banner_duration", 2.5)), 5.0)
	)

	var cfg := ConfigFile.new()
	var cfg_ok: bool = (
		cfg.load(str(gs.call("_p_settings"))) == OK
		and bool(cfg.get_value("accessibility", "extended_notification_duration_enabled", false)) == true
	)
	gs.set("extended_notification_duration_enabled", false)
	gs.call("_load_settings_cfg", str(gs.call("_p_settings")))
	var reload_ok: bool = bool(gs.get("extended_notification_duration_enabled")) == true
	check_cb.call(
		default_ok and floor_default_ok and floor_2x_ok and cfg_ok and reload_ok,
		"Accessibilità extended_notification_duration_enabled: default, floor 3.5s/2.0s, 2x e persistenza OK"
	)

	var title_toggle_ok: bool = false
	var title_ps: PackedScene = load(scene_title_screen) as PackedScene
	if title_ps != null:
		var t_inst: Node = title_ps.instantiate()
		host.add_child(t_inst)
		t_inst.call("_open_settings_modal", "accessibility")
		var t_chk: CheckButton = t_inst.find_child("ExtendedNotificationDurationChk", true, false) as CheckButton
		if t_chk != null and t_chk.button_pressed == true:
			t_chk.button_pressed = false
			title_toggle_ok = bool(gs.get("extended_notification_duration_enabled")) == false
		t_inst.call("_close_modal")
		t_inst.free()

	var hud_ok: bool = false
	var hud_inst := GameHud.new()
	host.add_child(hud_inst)
	hud_inst.show_pause()
	var hud_chk: CheckButton = hud_inst.find_child("ExtendedNotificationDurationChk", true, false) as CheckButton
	if hud_chk != null and hud_chk.button_pressed == false:
		hud_chk.button_pressed = true
		var toggled_on: bool = bool(gs.get("extended_notification_duration_enabled")) == true
		hud_inst.close_overlay()
		hud_inst.show_toast("TEST 2X", 0.95)
		var toast_2x: bool = is_equal_approx(float(hud_inst._toast_timer), 7.0)
		gs.call("set_setting", "extended_notification_duration_enabled", false)
		hud_inst.show_toast("TEST 1X", 0.95)
		var toast_1x: bool = is_equal_approx(float(hud_inst._toast_timer), 3.5)
		hud_ok = toggled_on and toast_2x and toast_1x
	else:
		hud_inst.close_overlay()
	hud_inst.free()
	check_cb.call(
		title_toggle_ok and hud_ok, "Toggle 2x durata notifiche in TitleScreen + GameHud pause menu e show_toast() OK"
	)

	var hub_toast_ok: bool = false
	var hub_ps: PackedScene = load(scene_hub) as PackedScene
	if hub_ps != null:
		var hub_inst: Node = hub_ps.instantiate()
		host.add_child(hub_inst)
		gs.call("set_setting", "extended_notification_duration_enabled", false)
		hub_inst.call("show_toast", "HUB 1X", 2.4)
		var hub_1x: bool = is_equal_approx(float(hub_inst.get("_toast_timer")), 3.5)
		gs.call("set_setting", "extended_notification_duration_enabled", true)
		hub_inst.call("show_toast", "HUB 2X", 2.4)
		var hub_2x: bool = is_equal_approx(float(hub_inst.get("_toast_timer")), 7.0)
		hub_toast_ok = hub_1x and hub_2x
		hub_inst.free()

	var arena_banner_ok: bool = false
	var arena_ps: PackedScene = load(scene_tournament_arena) as PackedScene
	if arena_ps != null:
		var arena_inst: Node = arena_ps.instantiate()
		host.add_child(arena_inst)
		arena_inst.set("_phase", "fight")
		gs.call("set_setting", "extended_notification_duration_enabled", false)
		arena_inst.call("_flash_banner", "SOSTITUZIONE!", 0.45)
		var ban_lbl: Label = arena_inst.get("_banner_lbl") as Label
		var ban_1x: bool = (
			ban_lbl != null
			and ban_lbl.text == "SOSTITUZIONE!"
			and is_equal_approx(float(arena_inst.get("_flash_timer")), 2.0)
		)
		gs.call("set_setting", "extended_notification_duration_enabled", true)
		arena_inst.call("_flash_banner", "CLASH!", 0.50)
		var ban_2x: bool = (
			ban_lbl != null and ban_lbl.text == "CLASH!" and is_equal_approx(float(arena_inst.get("_flash_timer")), 4.0)
		)
		gs.call("set_setting", "extended_notification_duration_enabled", false)
		arena_inst.call("_spawn_popup", Vector3.ZERO, "POP 1X", Color.WHITE)
		var popups_1x: Array = arena_inst.get("_popups") as Array
		var pop_1x: bool = (
			not popups_1x.is_empty()
			and is_equal_approx(float((popups_1x[-1] as Dictionary)["life"]), 2.0)
			and is_equal_approx(float((popups_1x[-1] as Dictionary)["max_life"]), 2.0)
		)
		gs.call("set_setting", "extended_notification_duration_enabled", true)
		arena_inst.call("_spawn_popup", Vector3.ZERO, "POP 2X", Color.WHITE)
		var popups_2x: Array = arena_inst.get("_popups") as Array
		var pop_2x: bool = (
			popups_2x.size() >= 2
			and is_equal_approx(float((popups_2x[-1] as Dictionary)["life"]), 4.0)
			and is_equal_approx(float((popups_2x[-1] as Dictionary)["max_life"]), 4.0)
		)
		arena_banner_ok = ban_1x and ban_2x and pop_1x and pop_2x
		arena_inst.free()
	check_cb.call(
		hub_toast_ok and arena_banner_ok,
		"Durate minime + 2x applicate in SlugBunkerHub.show_toast e TournamentMatch banner/popup OK"
	)

	gs.call("set_setting", "extended_notification_duration_enabled", old_ext)


static func verify_hitstop_and_anim_curves(host: Node, check_cb: Callable, scene_tournament_arena: String) -> void:
	var gs: Node = host.get_node("/root/GameState")
	var tsm: Node = host.get_node("/root/TimeScaleManager")
	# 1. TournamentMatch hitstop routing via TimeScaleManager + priority arbitration
	var prev_pending_hs: Dictionary = (gs.get("pending_match") as Dictionary).duplicate(true)
	(
		gs
		. set(
			"pending_match",
			{
				"player_id": "nastysean",
				"opponent_id": "sonny_sawjer",
				"arena_id": "owl_cave_arena",
				"mode": "match",
				"best_of": 3,
			}
		)
	)
	var hs_ps: PackedScene = load(scene_tournament_arena) as PackedScene
	var hs_ok: bool = false
	var hs_prio_ok: bool = false
	var hs_recoil_ok: bool = false
	if hs_ps != null:
		var hs_match: Node = hs_ps.instantiate()
		host.get_tree().root.add_child(hs_match)
		await host.get_tree().process_frame
		tsm.call("clear_all")
		var p1: FighterActor = hs_match.get("_player_fighter") as FighterActor
		var p2: FighterActor = hs_match.get("_enemy_fighter") as FighterActor
		if p1 != null and p2 != null:
			hs_match.call("_on_attack_landed", p1, p2, 80.0, {"dmg": 80.0}, false, false, "")
			var scale_atk: float = Engine.time_scale
			var count_atk: int = int(tsm.call("get_active_count"))
			tsm.call("_process", 0.05 * 0.040)
			var scale_after_atk: float = Engine.time_scale

			hs_match.call("_on_guard_broken", p2)
			var scale_gb: float = Engine.time_scale
			tsm.call("_process", 0.05 * 0.060)
			var scale_after_gb: float = Engine.time_scale

			hs_match.call("_on_clash_occurred", p1, p2, Vector3.ZERO)
			var scale_clash: float = Engine.time_scale
			tsm.call("_process", 0.05 * 0.040)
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
			tsm.call("clear_all")
			tsm.call("request_scale", "ko_slowmo", 0.25, int(tsm.get("PRIORITY_KO_SLOWMO")), -1.0)
			hs_match.call("_on_attack_landed", p1, p2, 160.0, {"dmg": 160.0}, false, false, "")
			var ko_wins: bool = is_equal_approx(Engine.time_scale, 0.25)
			tsm.call("set_debug_slowmo", 0.35)
			hs_match.call("_on_guard_broken", p2)
			var dbg_wins: bool = is_equal_approx(Engine.time_scale, 0.35)
			tsm.call("clear_all")
			hs_prio_ok = ko_wins and dbg_wins and is_equal_approx(Engine.time_scale, 1.0)

			# Blocked attack triggers _block_recoil that decays to 0 within block_stun_sec
			p2.reset_for_round(Vector3(2.0, 0.0, 0.0))
			p2.receive_damage(120.0, Vector3.ZERO, 6.0, 0.0, true, false, 0.28, 0.16, false)
			var recoil_start: float = float(p2.get("_block_recoil"))
			for _step in range(10):
				p2._physics_process(0.016)
			var recoil_end: float = float(p2.get("_block_recoil"))
			hs_recoil_ok = recoil_start >= 0.65 and is_equal_approx(recoil_end, 0.0)
		tsm.call("clear_all")
		hs_match.queue_free()
		await host.get_tree().process_frame
		await host.get_tree().process_frame
	gs.set("pending_match", prev_pending_hs)
	check_cb.call(
		hs_ok,
		(
			"Hitstop: _on_attack_landed/_on_guard_broken/_on_clash_occurred slow Engine.time_scale to "
			+ "0.05 via TimeScaleManager and expire cleanly"
		)
	)
	check_cb.call(
		hs_prio_ok, "Hitstop: PRIORITY_KO_SLOWMO and PRIORITY_DEBUG override PRIORITY_HITSTOP and restore 1.0 cleanly"
	)
	check_cb.call(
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
	check_cb.call(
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
	check_cb.call(blk_pose_ok, "Block recoil: 'block' pose kicks torso/arms back with anatomical clamps preserved")
	check_cb.call(
		hit_pose_ok, "Hit reaction: heavy and airborne hits exaggerate torso lean and arm flare vs light grounded hits"
	)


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
