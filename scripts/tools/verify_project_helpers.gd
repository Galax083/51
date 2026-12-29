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
