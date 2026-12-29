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


static func _count_direct_meshes(node: Node) -> int:
	if node == null:
		return 0
	var count: int = 0
	for ch in node.get_children():
		if ch is MeshInstance3D:
			count += 1
	return count


static func _has_bone_attachment_ancestor(node: Node) -> bool:
	var cur: Node = node.get_parent() if node != null else null
	while cur != null:
		if cur is BoneAttachment3D:
			return true
		cur = cur.get_parent()
	return false


static func verify_studio_anchors_morphs_and_springs(host: Node) -> Dictionary:
	var form_anchors_ok: bool = true
	var modular_kits_ok: bool = true
	var morph_smooth_ok: bool = true
	var spring_clean_ok: bool = true

	var form_cases: Array[Dictionary] = [
		{"char_id": "aledez", "form_id": "aledez_demon", "head_min": 2, "torso_min": 0, "pelvis_min": 0},
		{"char_id": "aledez", "form_id": "aledez_katana_grip", "head_min": 2, "torso_min": 4, "pelvis_min": 2},
		{"char_id": "aledez", "form_id": "aledez_shadow_grip", "head_min": 1, "torso_min": 2, "pelvis_min": 1},
		{"char_id": "nastysean", "form_id": "nasty_katana_grip", "head_min": 2, "torso_min": 4, "pelvis_min": 2},
		{"char_id": "sansqlv", "form_id": "sansqlv_awakened", "head_min": 1, "torso_min": 0, "pelvis_min": 0},
		{"char_id": "sansqlv", "form_id": "sansqlv_katana_grip", "head_min": 2, "torso_min": 4, "pelvis_min": 2},
		{"char_id": "sansqlv", "form_id": "sansqlv_shadow_grip", "head_min": 1, "torso_min": 2, "pelvis_min": 1},
		{"char_id": "sansqlv_awakened", "form_id": "sansqlv_awakened", "head_min": 1, "torso_min": 0, "pelvis_min": 0},
		{"char_id": "manuelito", "form_id": "manuelito_demon", "head_min": 0, "torso_min": 2, "pelvis_min": 0},
		{"char_id": "sonny_sawjer", "form_id": "sonny_risveglio", "head_min": 0, "torso_min": 2, "pelvis_min": 0},
		{"char_id": "dazz", "form_id": "", "head_min": 0, "torso_min": 0, "pelvis_min": 0},
	]
	for spec: Dictionary in form_cases:
		var cid: String = str(spec["char_id"])
		var fid: String = str(spec["form_id"])
		var rig: Node3D = CharacterModelBuilder.build_character(cid, fid)
		host.add_child(rig)
		var ba_head: BoneAttachment3D = rig.find_child("BoneAttach_Head", true, false) as BoneAttachment3D
		var ba_torso: BoneAttachment3D = rig.find_child("BoneAttach_Torso", true, false) as BoneAttachment3D
		var ba_pelvis: BoneAttachment3D = rig.find_child("BoneAttach_Pelvis", true, false) as BoneAttachment3D
		var h_cnt: int = _count_direct_meshes(ba_head)
		var t_cnt: int = _count_direct_meshes(ba_torso)
		var p_cnt: int = _count_direct_meshes(ba_pelvis)
		if (
			ba_head == null
			or ba_torso == null
			or ba_pelvis == null
			or h_cnt < int(spec["head_min"])
			or t_cnt < int(spec["torso_min"])
			or p_cnt < int(spec["pelvis_min"])
		):
			printerr(
				"  [STUDIO_ANCHOR] Form %s/%s failed: head=%d torso=%d pelvis=%d" % [cid, fid, h_cnt, t_cnt, p_cnt]
			)
			form_anchors_ok = false
		host.remove_child(rig)
		rig.free()

	for fid_mod: String in ["nastysean", "sonny_sawjer", "sansqlv", "sansqlv_awakened", "aledez", "dazz", "manuelito"]:
		var rig_m: Node3D = CharacterModelBuilder.build_character(fid_mod)
		host.add_child(rig_m)
		if fid_mod == "aledez":
			var rifle: Node3D = rig_m.find_child("EnergyRifleModule", true, false) as Node3D
			if (
				rifle == null
				or not _has_bone_attachment_ancestor(rifle)
				or rifle.get_parent().name != "BoneAttach_Torso"
			):
				printerr("  [STUDIO_ANCHOR] EnergyRifleModule not under BoneAttach_Torso on aledez")
				modular_kits_ok = false
		elif fid_mod == "manuelito":
			var chains: Node3D = rig_m.find_child("OccultChainsModule", true, false) as Node3D
			if (
				chains == null
				or not _has_bone_attachment_ancestor(chains)
				or chains.get_parent().name != "BoneAttach_Pelvis"
			):
				printerr("  [STUDIO_ANCHOR] OccultChainsModule not under BoneAttach_Pelvis on manuelito")
				modular_kits_ok = false
		var sim: SpringBoneSimulator3D = rig_m.find_child("SpringBoneSimulator3D", true, false) as SpringBoneSimulator3D
		if sim == null or sim.setting_count != 0 or sim.active:
			printerr(
				(
					"  [SPRING_CLEAN] Unexpected SpringBoneSimulator3D on %s: count=%d active=%s"
					% [fid_mod, sim.setting_count if sim != null else -1, str(sim.active if sim != null else false)]
				)
			)
			spring_clean_ok = false
		elif sim != null:
			for si: int in range(sim.setting_count):
				var rb: String = sim.get_root_bone_name(si)
				var eb: String = sim.get_end_bone_name(si)
				if rb in ["Spine", "Torso", "Head"] or eb in ["Spine", "Torso", "Head"]:
					printerr("  [SPRING_CLEAN] Forbidden spring chain %s->%s on %s" % [rb, eb, fid_mod])
					spring_clean_ok = false
		host.remove_child(rig_m)
		rig_m.free()

	var rig_f: Node3D = CharacterModelBuilder.build_character("aledez")
	host.add_child(rig_f)
	CharacterModelBuilder.animate_rig(rig_f, "idle", 0.0, "boxer", 0.5, 0.0)
	var j_f: Dictionary = rig_f.get_meta("joints", {}) as Dictionary
	var bs_targets: Array = j_f.get("blend_shape_targets", []) as Array
	var od_mesh: MeshInstance3D = null
	var od_idx: int = -1
	for entry in bs_targets:
		var slots: Dictionary = (entry as Dictionary).get("slots", {}) as Dictionary
		if slots.has("overdrive"):
			od_mesh = (entry as Dictionary).get("mesh") as MeshInstance3D
			od_idx = int(slots["overdrive"])
			break
	if od_mesh == null or od_idx < 0:
		printerr("  [MORPH_SMOOTH] Missing overdrive blend shape target on aledez")
		morph_smooth_ok = false
	else:
		CharacterModelBuilder.animate_rig(rig_f, "overdrive_pose", 0.016, "boxer", 0.5, 0.016)
		var w1: float = od_mesh.get_blend_shape_value(od_idx)
		CharacterModelBuilder.animate_rig(rig_f, "overdrive_pose", 0.032, "boxer", 0.5, 0.016)
		var w2: float = od_mesh.get_blend_shape_value(od_idx)
		CharacterModelBuilder.animate_rig(rig_f, "idle", 0.048, "boxer", 0.5, 0.016)
		var w3: float = od_mesh.get_blend_shape_value(od_idx)
		if not (w1 > 0.5 and w1 < 0.99 and w2 > w1 and w2 < 1.0 and w3 < w2 and w3 > 0.0):
			printerr("  [MORPH_SMOOTH] Non-smooth morph progression: w1=%f w2=%f w3=%f" % [w1, w2, w3])
			morph_smooth_ok = false

		CharacterModelBuilder.animate_rig(rig_f, "idle", 0.1, "boxer", 0.5, 0.0, -1.0, 1.0, 1.0, false)
		var fw_base: Dictionary = rig_f.get_meta("facial_weights", {}) as Dictionary
		CharacterModelBuilder.animate_rig(
			rig_f, "block", 0.12, "boxer", 0.5, 0.0, -1.0, 1.0, 0.1, false, 0.28, 0.62, 0.6
		)
		var fw_guard: Dictionary = rig_f.get_meta("facial_weights", {}) as Dictionary
		CharacterModelBuilder.animate_rig(rig_f, "idle", 0.14, "boxer", 0.5, 0.0, -1.0, 1.0, 0.0, true)
		var fw_broken: Dictionary = rig_f.get_meta("facial_weights", {}) as Dictionary
		CharacterModelBuilder.animate_rig(rig_f, "idle", 0.16, "boxer", 0.5, 0.0, -1.0, 0.15, 1.0, false)
		var fw_low_hp: Dictionary = rig_f.get_meta("facial_weights", {}) as Dictionary
		if not (
			float(fw_base.get("pain", 1.0)) < 0.01
			and float(fw_guard.get("pain", 0.0)) > 0.5
			and float(fw_guard.get("angry", 0.0)) > 0.5
			and float(fw_broken.get("pain", 0.0)) >= 0.8
			and float(fw_low_hp.get("pain", 0.0)) > 0.2
			and float(fw_low_hp.get("angry", 0.0)) > 0.15
		):
			printerr(
				(
					"  [MORPH_SMOOTH] Guard/HP strain cues failed: guard=%s broken=%s low_hp=%s"
					% [str(fw_guard), str(fw_broken), str(fw_low_hp)]
				)
			)
			morph_smooth_ok = false
	host.remove_child(rig_f)
	rig_f.free()

	return {
		"form_anchors_ok": form_anchors_ok,
		"modular_kits_ok": modular_kits_ok,
		"morph_smooth_ok": morph_smooth_ok,
		"spring_clean_ok": spring_clean_ok,
	}
