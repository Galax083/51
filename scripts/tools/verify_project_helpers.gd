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
