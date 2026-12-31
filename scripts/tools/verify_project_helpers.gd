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


static func verify_animation_tree_and_posture(host: Node) -> Array[Dictionary]:
	var results: Array[Dictionary] = []
	var studio_fighters: Array[String] = [
		"nastysean",
		"sonny_sawjer",
		"sansqlv",
		"sansqlv_awakened",
		"aledez",
		"dazz",
		"manuelito",
	]

	# 1. State routing for grounded, wakeup, grabbed, charge_heavy + 9 attack-specific clips + locomotion
	var routing_ok: bool = (
		CharacterRigProfile.map_combat_state_to_tree("grounded") == "ko"
		and CharacterRigProfile.map_combat_state_to_tree("wakeup") == "idle"
		and CharacterRigProfile.map_combat_state_to_tree("grabbed") == "hit"
		and CharacterRigProfile.map_combat_state_to_tree("charge_heavy") == "block"
		and CharacterRigProfile.map_combat_state_to_tree("run") == "run"
		and CharacterRigProfile.map_combat_state_to_tree("walk_back") == "run"
		and CharacterRigProfile.map_combat_state_to_tree("strafe_l") == "run"
		and CharacterRigProfile.map_combat_state_to_tree("strafe_r") == "run"
	)
	for atk_clip: String in CharacterRigProfile.ATTACK_CLIP_NAMES:
		if CharacterRigProfile.map_combat_state_to_tree(atk_clip) != atk_clip:
			routing_ok = false
	(
		results
		. append(
			{
				"ok": routing_ok,
				"label":
				"AnimTree: grounded/wakeup/grabbed/charge_heavy routing, 9 attack clips & locomotion mapping OK",
			}
		)
	)

	# 2. All 17 clips registered, 1-hop transitions (0.06s-0.10s), and TimeScale node present
	var rig := CharacterModelBuilder.build_character("nastysean")
	host.add_child(rig)
	var tree: AnimationTree = rig.get_node_or_null("FighterAnimationTree") as AnimationTree
	var bt: AnimationNodeBlendTree = tree.tree_root as AnimationNodeBlendTree if tree != null else null
	var sm: AnimationNodeStateMachine = (
		bt.get_node("state_machine") as AnimationNodeStateMachine if bt != null else null
	)
	var ts_node: AnimationNodeTimeScale = bt.get_node("time_scale") as AnimationNodeTimeScale if bt != null else null
	var all_clips_ok: bool = sm != null and ts_node != null
	if sm != null:
		for sname: String in CharacterRigProfile.get_all_state_names():
			if not sm.has_node(sname):
				printerr("  [ANIM_GRAPH] Missing state node: ", sname)
				all_clips_ok = false

	var one_hop_ok: bool = sm != null
	if sm != null:
		var required_pairs: Array[Array] = [
			["hit", "block"],
			["attack", "block"],
			["run", "block"],
			["run", "hit"],
			["jump", "hit"],
			["jab_l", "jab_r"],
			["jab_l", "block"],
			["hit", "jab_l"],
		]
		for pair: Array in required_pairs:
			var from_s: String = str(pair[0])
			var to_s: String = str(pair[1])
			if not sm.has_transition(from_s, to_s):
				printerr("  [ANIM_GRAPH] Missing 1-hop transition: %s -> %s" % [from_s, to_s])
				one_hop_ok = false
			else:
				var tr_found: bool = false
				for idx in range(sm.get_transition_count()):
					if str(sm.get_transition_from(idx)) == from_s and str(sm.get_transition_to(idx)) == to_s:
						var tr: AnimationNodeStateMachineTransition = sm.get_transition(idx)
						if tr == null or tr.xfade_time < 0.059 or tr.xfade_time > 0.101:
							printerr("  [ANIM_GRAPH] Bad xfade_time on %s -> %s" % [from_s, to_s])
							one_hop_ok = false
						tr_found = true
						break
				if not tr_found:
					one_hop_ok = false

	# Verify runtime 1-hop travel path never visits idle
	if tree != null and one_hop_ok:
		tree.active = true
		tree.advance(0.05)
		var pb: AnimationNodeStateMachinePlayback = (
			tree.get("parameters/state_machine/playback") as AnimationNodeStateMachinePlayback
		)
		if pb != null:
			CharacterRigProfile.travel_state(rig, "hit", 1)
			tree.advance(0.12)
			CharacterRigProfile.travel_state(rig, "block", 2)
			var path_hb: PackedStringArray = pb.get_travel_path()
			if path_hb.size() > 1 or (path_hb.size() == 1 and str(path_hb[0]) != "block"):
				printerr("  [ANIM_GRAPH] hit -> block took multi-hop path: ", path_hb)
				one_hop_ok = false
			tree.advance(0.12)
			CharacterRigProfile.travel_state(rig, "run", 3)
			tree.advance(0.12)
			CharacterRigProfile.travel_state(rig, "hit", 4)
			var path_rh: PackedStringArray = pb.get_travel_path()
			if path_rh.size() > 1 or (path_rh.size() == 1 and str(path_rh[0]) != "hit"):
				printerr("  [ANIM_GRAPH] run -> hit took multi-hop path: ", path_rh)
				one_hop_ok = false
		else:
			one_hop_ok = false

	(
		results
		. append(
			{
				"ok": all_clips_ok,
				"label": "AnimTree: All 17 full-body clips & AnimationNodeTimeScale registered in BlendTree",
			}
		)
	)
	(
		results
		. append(
			{
				"ok": one_hop_ok,
				"label":
				"AnimTree: 1-hop direct combat transitions (hit->block, attack->block, run->block, run->hit, jump->hit) OK",
			}
		)
	)

	# 3. Clip restart on repeated identical move (jab_l -> jab_l) and consecutive hits (hit -> hit)
	var restart_ok: bool = false
	if tree != null:
		var pb2: AnimationNodeStateMachinePlayback = (
			tree.get("parameters/state_machine/playback") as AnimationNodeStateMachinePlayback
		)
		if pb2 != null:
			CharacterRigProfile.travel_state(rig, "jab_l", 10, 0.0, {"move_duration": 0.40})
			for _step in range(7):
				tree.advance(0.05)
			var pos_before_jab: float = pb2.get_current_play_position()
			var rc_before: int = int(rig.get_meta("anim_restart_count", 0))
			CharacterRigProfile.travel_state(rig, "jab_l", 11, 0.0, {"move_duration": 0.40})
			tree.advance(0.016)
			var pos_after_jab: float = pb2.get_current_play_position()
			var rc_after_jab: int = int(rig.get_meta("anim_restart_count", 0))

			CharacterRigProfile.travel_state(rig, "hit_light", 12)
			for _step in range(7):
				tree.advance(0.05)
			var pos_before_hit: float = pb2.get_current_play_position()
			CharacterRigProfile.travel_state(rig, "hit_heavy", 13)
			tree.advance(0.016)
			var pos_after_hit: float = pb2.get_current_play_position()
			var rc_after_hit: int = int(rig.get_meta("anim_restart_count", 0))

			restart_ok = (
				pos_before_jab > 0.15
				and pos_after_jab < 0.08
				and rc_after_jab == rc_before + 1
				and pos_before_hit > 0.15
				and pos_after_hit < 0.08
				and rc_after_hit == rc_after_jab + 1
			)
	(
		results
		. append(
			{
				"ok": restart_ok,
				"label": "AnimTree: Chained identical moves (jab_l->jab_l) and consecutive hits restart from frame 0",
			}
		)
	)

	# 4. Attack AnimationNodeTimeScale aligns with move_duration & phase_ratios and resets to 1.0 outside attacks
	var timescale_ok: bool = false
	if tree != null:
		CharacterRigProfile.travel_state(
			rig, "jab_l", 20, 0.10, {"move_duration": 0.80, "phase_ratios": Vector2(0.35, 0.65)}
		)
		var slow_scale: float = float(tree.get("parameters/time_scale/scale"))
		CharacterRigProfile.travel_state(
			rig, "sans_quake_slam", 21, 0.10, {"move_duration": 0.35, "phase_ratios": Vector2(0.35, 0.65)}
		)
		var fast_scale: float = float(tree.get("parameters/time_scale/scale"))
		CharacterRigProfile.travel_state(rig, "idle", 22)
		var idle_scale: float = float(tree.get("parameters/time_scale/scale"))
		timescale_ok = (
			absf(slow_scale - 0.5) < 0.08 and absf(fast_scale - 2.0) < 0.15 and is_equal_approx(idle_scale, 1.0)
		)
	(
		results
		. append(
			{
				"ok": timescale_ok,
				"label": "AnimTree: AnimationNodeTimeScale scales attack playback to move_duration & resets to 1.0",
			}
		)
	)
	rig.free()

	# 5. SkeletonModifier3D ordering before SpringBoneSimulator3D & postural bone deltas across all 7 Studio 3D fighters
	var order_all_ok: bool = true
	var posture_all_ok: bool = true
	for fid: String in studio_fighters:
		var frig := CharacterModelBuilder.build_character(fid)
		host.add_child(frig)
		var skel: Skeleton3D = frig.find_child("GeneralSkeleton", true, false) as Skeleton3D
		var pmod: FighterPostureModifier3D = (
			skel.find_child("FighterPostureModifier3D", false, false) as FighterPostureModifier3D
			if skel != null
			else null
		)
		var spring: SpringBoneSimulator3D = (
			skel.find_child("SpringBoneSimulator3D", false, false) as SpringBoneSimulator3D if skel != null else null
		)
		if pmod == null or spring == null or pmod.get_index() >= spring.get_index():
			printerr("  [POSTURE] Modifier ordering invalid for ", fid)
			order_all_ok = false
			frig.free()
			continue

		var spine_b: int = skel.find_bone("Spine")
		var rleg_b: int = skel.find_bone("RightLowerLeg")
		if spine_b < 0 or rleg_b < 0:
			posture_all_ok = false
			frig.free()
			continue

		# Neutral idle baseline
		CharacterModelBuilder.animate_rig(frig, "idle", 0.5, "boxer", 0.5, 0.0, -1.0, 1.0, 1.0, false)
		var q_idle_spine: Quaternion = skel.get_bone_pose_rotation(spine_b)

		# Low-HP fatigue slump
		CharacterModelBuilder.animate_rig(frig, "idle", 0.5, "boxer", 0.5, 0.0, -1.0, 0.15, 1.0, false)
		var q_fatigue_spine: Quaternion = skel.get_bone_pose_rotation(spine_b)
		var fatigue_delta: float = q_idle_spine.angle_to(q_fatigue_spine)

		# Guard-strain tremor (two time samples)
		CharacterModelBuilder.animate_rig(frig, "block", 0.035, "boxer", 0.5, 0.0, -1.0, 1.0, 0.10, false)
		var q_guard_a: Quaternion = skel.get_bone_pose_rotation(spine_b)
		CharacterModelBuilder.animate_rig(frig, "block", 0.105, "boxer", 0.5, 0.0, -1.0, 1.0, 0.10, false)
		var q_guard_b: Quaternion = skel.get_bone_pose_rotation(spine_b)
		var guard_tremor_delta: float = q_guard_a.angle_to(q_guard_b)

		# Directional hit lean (left vs right)
		CharacterModelBuilder.animate_rig(
			frig,
			"hit_heavy",
			0.1,
			"boxer",
			0.5,
			0.0,
			-1.0,
			1.0,
			1.0,
			false,
			0.28,
			0.62,
			0.0,
			1.2,
			false,
			{"hit_side": 1.0, "hit_strength": "heavy", "hit_progress": 0.1, "action_seq": 30}
		)
		var q_hit_r: Quaternion = skel.get_bone_pose_rotation(spine_b)
		CharacterModelBuilder.animate_rig(
			frig,
			"hit_heavy",
			0.1,
			"boxer",
			0.5,
			0.0,
			-1.0,
			1.0,
			1.0,
			false,
			0.28,
			0.62,
			0.0,
			1.2,
			false,
			{"hit_side": -1.0, "hit_strength": "heavy", "hit_progress": 0.1, "action_seq": 31}
		)
		var q_hit_l: Quaternion = skel.get_bone_pose_rotation(spine_b)
		var hit_dir_delta: float = q_hit_r.angle_to(q_hit_l)

		# Air-juggle tumble vs grounded/wakeup/grabbed/charge_heavy distinct offsets
		CharacterModelBuilder.animate_rig(
			frig,
			"hit_air",
			0.2,
			"boxer",
			0.5,
			0.0,
			-1.0,
			1.0,
			1.0,
			false,
			0.28,
			0.62,
			0.0,
			1.2,
			true,
			{"hit_side": 0.5, "hit_airborne": true, "action_seq": 32}
		)
		var air_off: Dictionary = pmod.get_last_applied_offsets()
		CharacterModelBuilder.animate_rig(frig, "grounded", 0.2, "boxer", 0.5, 0.0, -1.0, 1.0, 1.0, false)
		var grd_off: Dictionary = pmod.get_last_applied_offsets()
		CharacterModelBuilder.animate_rig(frig, "wakeup", 0.2, "boxer", 0.15, 0.0, -1.0, 1.0, 1.0, false)
		var wake_off: Dictionary = pmod.get_last_applied_offsets()
		CharacterModelBuilder.animate_rig(frig, "grabbed", 0.2, "boxer", 0.5, 0.0, -1.0, 1.0, 1.0, false)
		var grab_off: Dictionary = pmod.get_last_applied_offsets()
		CharacterModelBuilder.animate_rig(frig, "charge_heavy", 0.2, "boxer", 0.5, 0.0, -1.0, 1.0, 1.0, false)
		var chg_off: Dictionary = pmod.get_last_applied_offsets()

		var air_hips: Vector3 = (air_off["rot"] as Dictionary).get("Hips", Vector3.ZERO) as Vector3
		var grd_hips_y: float = float(grd_off.get("hips_y", 0.0))
		var wake_spine: Vector3 = (wake_off["rot"] as Dictionary).get("Spine", Vector3.ZERO) as Vector3
		var grab_spine: Vector3 = (grab_off["rot"] as Dictionary).get("Spine", Vector3.ZERO) as Vector3
		var chg_spine: Vector3 = (chg_off["rot"] as Dictionary).get("Spine", Vector3.ZERO) as Vector3

		if (
			fatigue_delta < 0.12
			or guard_tremor_delta < 0.02
			or hit_dir_delta < 0.15
			or air_hips.length() < 0.20
			or absf(grd_hips_y) < 0.04
			or wake_spine.length() < 0.15
			or grab_spine.length() < 0.15
			or absf(chg_spine.y) < 0.20
		):
			printerr(
				(
					"  [POSTURE] Insufficient bone deltas for %s: fat=%.3f trm=%.3f hit=%.3f air=%.3f"
					% [fid, fatigue_delta, guard_tremor_delta, hit_dir_delta, air_hips.length()]
				)
			)
			posture_all_ok = false
		frig.free()

	(
		results
		. append(
			{
				"ok": order_all_ok,
				"label":
				"Posture: FighterPostureModifier3D ordered before SpringBoneSimulator3D on all 7 Studio 3D fighters",
			}
		)
	)
	(
		results
		. append(
			{
				"ok": posture_all_ok,
				"label":
				(
					"Posture: Low-HP fatigue, guard tremor, directional hit/air tumble"
					+ " & grounded/wakeup/grabbed/charge_heavy deltas OK"
				),
			}
		)
	)
	return results


static func verify_priority_focus_scope_stack(host: Node, scene_hub: String) -> void:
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
	host.add_child(low_root)

	var high_root := Control.new()
	high_root.name = "HighScopeRoot"
	var high_btn := Button.new()
	high_btn.name = "HighScopeBtn"
	high_root.add_child(high_btn)
	host.add_child(high_root)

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
		and host.get_viewport().gui_get_focus_owner() == high_btn
	)
	var low_handled_while_under: bool = low_scope.handle_input(cancel_ev)
	var high_handled_cancel: bool = high_scope.handle_input(cancel_ev)
	high_scope.close(true)
	var after_high_close_ok: bool = (
		UiFocusManager.get_active_scope() == low_scope and host.get_viewport().gui_get_focus_owner() == low_btn
	)
	low_scope.close(false)
	host.remove_child(high_root)
	high_root.free()
	host.remove_child(low_root)
	low_root.free()
	host.call(
		"_check",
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

	# 2. IdMeTerminalOverlay: guest onboarding cancel closes terminal;
	#    dossier confirmation & backup-picker cancel one step
	var prev_registered: bool = GameState.profile_registered
	var idme_s := IdMeTerminalOverlay.new()
	host.add_child(idme_s)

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
	var idme_owner_before: Control = host.get_viewport().gui_get_focus_owner()
	var rro_s: CanvasLayer = host.call("_new_runtime_recovery_overlay") as CanvasLayer
	host.add_child(rro_s)
	rro_s.visible = true
	rro_s.call("_open_recovery_focus_scope")
	var rro_owner: Control = host.get_viewport().gui_get_focus_owner()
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
	var rro_owner_after_tab: Control = host.get_viewport().gui_get_focus_owner()
	var rro_tab_trapped: bool = (
		rro_owner_after_tab != null
		and rro_card != null
		and (rro_owner_after_tab == rro_card or rro_card.is_ancestor_of(rro_owner_after_tab))
	)
	rro_s.call("dismiss", "close")
	var idme_owner_restored: Control = host.get_viewport().gui_get_focus_owner()
	var rro_restored_ok: bool = (
		not rro_s.visible
		and idme_owner_restored != null
		and (idme_owner_restored == idme_owner_before or idme_s.is_ancestor_of(idme_owner_restored))
	)
	host.remove_child(rro_s)
	rro_s.free()
	idme_s.close_terminal()
	host.remove_child(idme_s)
	idme_s.free()
	GameState.profile_registered = prev_registered
	host.call(
		"_check",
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
	var hub_ps: PackedScene = load(scene_hub) as PackedScene
	if hub_ps != null:
		var hub_s: SlugBunkerHub = hub_ps.instantiate() as SlugBunkerHub
		host.add_child(hub_s)
		# Sealed popup: focus trapped & ui_cancel closes it
		hub_s._open_sealed_popup("SETTORE X", "Bloccato")
		var sealed_focus_ok: bool = (
			hub_s._sealed_popup_open and host.get_viewport().gui_get_focus_owner() == hub_s._sealed_popup_close_btn
		)
		hub_s._input(cancel_ev)
		var sealed_cancel_ok: bool = not hub_s._sealed_popup_open and not hub_s._sealed_popup.visible

		# Exit modal: focus trapped & ui_cancel closes it
		hub_s._open_exit_modal()
		var exit_focus_ok: bool = (
			hub_s._exit_modal_open and host.get_viewport().gui_get_focus_owner() == hub_s._exit_cancel_btn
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

		host.remove_child(hub_s)
		hub_s.free()
		host.call(
			"_check",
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


static func verify_hitstop_and_anim_curves(host: Node, scene_tournament_arena: String) -> void:
	# 1. TournamentMatch hitstop routing via TimeScaleManager + priority arbitration
	var prev_pending_hs: Dictionary = GameState.pending_match.duplicate(true)
	GameState.pending_match = {
		"player_id": "nastysean",
		"opponent_id": "sonny_sawjer",
		"arena_id": "owl_cave_arena",
		"mode": "match",
		"best_of": 3,
	}
	var hs_ps: PackedScene = load(scene_tournament_arena) as PackedScene
	var hs_ok: bool = false
	var hs_prio_ok: bool = false
	var hs_recoil_ok: bool = false
	if hs_ps != null:
		var hs_match: Node = hs_ps.instantiate()
		host.get_tree().root.add_child(hs_match)
		await host.get_tree().process_frame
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
		await host.get_tree().process_frame
		await host.get_tree().process_frame
	GameState.pending_match = prev_pending_hs
	host.call(
		"_check",
		hs_ok,
		(
			"Hitstop: _on_attack_landed/_on_guard_broken/_on_clash_occurred slow Engine.time_scale to "
			+ "0.05 via TimeScaleManager and expire cleanly"
		)
	)
	host.call(
		"_check",
		hs_prio_ok,
		"Hitstop: PRIORITY_KO_SLOWMO and PRIORITY_DEBUG override PRIORITY_HITSTOP and restore 1.0 cleanly"
	)
	host.call(
		"_check",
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
	host.call(
		"_check",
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
	host.call(
		"_check", blk_pose_ok, "Block recoil: 'block' pose kicks torso/arms back with anatomical clamps preserved"
	)
	host.call(
		"_check",
		hit_pose_ok,
		"Hit reaction: heavy and airborne hits exaggerate torso lean and arm flare vs light grounded hits"
	)


static func verify_unified_orm_pbr_rigs(host: Node) -> void:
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
	host.call(
		"_check",
		sw_body_ok and shirt_rough_ok,
		"Unified PBR: Nastysean streetwear body meshes in pbr_mats & ShirtWhite roughness=0.88"
	)
	host.call(
		"_check", sw_flash_isolated, "Unified PBR: Nastysean streetwear hit_flash/status_intensity & per-rig isolation"
	)
	host.call(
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
	host.call(
		"_check",
		studio_all_ok,
		(
			"Unified PBR: All 7 studio_3d fighters convert to stylized_pbr with albedo/normal/ORM,"
			+ " combat cues & outline toggle"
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
		host
		. call(
			"_check",
			legacy_orm_ok,
			"Unified PBR: mokujin_stage2, chainsaw_sawjer, katana_shadow & 4 accessories preserve embedded normal + ORM maps"
		)
	)
