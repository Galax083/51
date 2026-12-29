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


static func audit_scene_prop_batching(root: Node) -> Dictionary:
	var stats: Dictionary = {
		"prop_mi_surfaces": 0,
		"prop_mi_shadow": 0,
		"prop_mm_surfaces": 0,
		"prop_mm_shadow": 0,
		"pine_mm_surfaces": 0,
		"pine_tree_instances": 0,
		"rock_mm_surfaces": 0,
		"rock_cluster_instances": 0,
	}
	_audit_prop_batching_walk(root, stats, false)
	stats["prop_total_surfaces"] = int(stats["prop_mi_surfaces"]) + int(stats["prop_mm_surfaces"])
	stats["prop_total_shadow"] = int(stats["prop_mi_shadow"]) + int(stats["prop_mm_shadow"])
	return stats


static func _audit_prop_batching_walk(node: Node, stats: Dictionary, in_prop: bool) -> void:
	var now_prop: bool = in_prop
	var nname: String = str(node.name)
	if (
		nname.begins_with("Prop_")
		or nname.begins_with("PropBatch_")
		or nname.ends_with("Batch")
		or nname.begins_with("PineGrove_")
		or node is InteractivePhysicsProp
		or nname == "SculptedBuggyBody"
	):
		now_prop = true
	if node is MeshInstance3D:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi.mesh != null and (now_prop or nname.begins_with("MergedSurface_")):
			var sc: int = mi.mesh.get_surface_count()
			stats["prop_mi_surfaces"] = int(stats["prop_mi_surfaces"]) + sc
			if mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				stats["prop_mi_shadow"] = int(stats["prop_mi_shadow"]) + sc
	elif node is MultiMeshInstance3D:
		var mmi: MultiMeshInstance3D = node as MultiMeshInstance3D
		if mmi.multimesh != null and mmi.multimesh.mesh != null and nname != "PerimeterMountains":
			var sc: int = mmi.multimesh.mesh.get_surface_count()
			stats["prop_mm_surfaces"] = int(stats["prop_mm_surfaces"]) + sc
			if mmi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
				stats["prop_mm_shadow"] = int(stats["prop_mm_shadow"]) + sc
			if nname.begins_with("pine_tree_MM_"):
				stats["pine_mm_surfaces"] = int(stats["pine_mm_surfaces"]) + sc
				if nname == "pine_tree_MM_0":
					stats["pine_tree_instances"] = int(stats["pine_tree_instances"]) + mmi.multimesh.instance_count
			elif nname.begins_with("rock_cluster_MM_"):
				stats["rock_mm_surfaces"] = int(stats["rock_mm_surfaces"]) + sc
				if nname == "rock_cluster_MM_0":
					stats["rock_cluster_instances"] = (
						int(stats["rock_cluster_instances"]) + mmi.multimesh.instance_count
					)
	for ch: Node in node.get_children():
		_audit_prop_batching_walk(ch, stats, now_prop)


static func verify_prop_merging_contract() -> bool:
	var expected_max: Dictionary = {
		"pine_tree": 3,
		"rock_cluster": 2,
		"owl_statue": 4,
		"buggy": 6,
		"radio_beacon": 2,
	}
	for pn: String in expected_max.keys():
		var entries: Array = CharacterModelBuilder.get_merged_prop_entries(pn)
		if entries.is_empty() or entries.size() > int(expected_max[pn]):
			printerr("  [PROP_MERGE] %s merged entries=%d (max=%d)" % [pn, entries.size(), int(expected_max[pn])])
			return false
	var no_shadow_prop: Node3D = CharacterModelBuilder.instantiate_prop("bunker_console", Vector3.ONE, false)
	var shadow_ok: bool = no_shadow_prop != null and no_shadow_prop.get_child_count() > 0
	if no_shadow_prop != null:
		for ch: Node in no_shadow_prop.get_children():
			if ch is MeshInstance3D:
				var mi: MeshInstance3D = ch as MeshInstance3D
				if mi.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
					shadow_ok = false
				if not (mi.material_override is ShaderMaterial):
					shadow_ok = false
		no_shadow_prop.free()
	return shadow_ok
