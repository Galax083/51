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


static func verify_hub_render_pipeline(host: Node) -> void:
	var prev_preset: String = GameState.graphics_preset
	var vp: Viewport = host.get_viewport()

	# 1. NuovoMondoHub RenderPipeline2026 wiring & shadow cascade scaling
	if vp != null:
		vp.use_occlusion_culling = false
	GameState.apply_graphics_preset("medium")
	var nm_ps: PackedScene = load("res://scenes/open_world/nuovo_mondo.tscn") as PackedScene
	var nm_ok: bool = nm_ps != null
	if nm_ps != null:
		var nm_inst: Node = nm_ps.instantiate()
		host.add_child(nm_inst)
		var nm_occ_ok: bool = vp == null or vp.use_occlusion_culling
		var nm_moon: DirectionalLight3D = null
		for n: Node in nm_inst.find_children("*", "DirectionalLight3D", true, false):
			var dl: DirectionalLight3D = n as DirectionalLight3D
			if dl != null and dl.shadow_enabled:
				nm_moon = dl
				break
		var nm_med_ok: bool = (
			nm_moon != null
			and nm_moon.directional_shadow_mode == DirectionalLight3D.SHADOW_ORTHOGONAL
			and is_equal_approx(nm_moon.directional_shadow_max_distance, RenderPipeline2026.COMPACT_DIR_SHADOW_DIST)
		)
		GameState.apply_graphics_preset("low")
		var nm_low_ok: bool = (
			nm_moon != null
			and nm_moon.directional_shadow_mode == DirectionalLight3D.SHADOW_ORTHOGONAL
			and is_equal_approx(nm_moon.directional_shadow_max_distance, RenderPipeline2026.COMPACT_DIR_SHADOW_DIST)
		)
		GameState.apply_graphics_preset("high")
		var nm_high_ok: bool = (
			nm_moon != null
			and nm_moon.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			and is_equal_approx(nm_moon.directional_shadow_max_distance, RenderPipeline2026.MAX_DIR_SHADOW_DIST)
			and (vp == null or vp.use_occlusion_culling)
		)
		var nm_snow: GPUParticles3D = nm_inst.find_child("BlizzardParticles", true, false) as GPUParticles3D
		var nm_snow_ok: bool = nm_snow != null and nm_snow.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var nm_budget_ok: bool = (
			RenderPipeline2026.count_active_shadow_lights(nm_inst)
			<= RenderPipeline2026.get_preset_max_shadow_lights(GameState.graphics_preset)
		)
		nm_ok = nm_occ_ok and nm_med_ok and nm_low_ok and nm_high_ok and nm_snow_ok and nm_budget_ok
		nm_inst.free()
	host.call(
		"_check",
		nm_ok,
		"Hub RenderPipeline2026: NuovoMondoHub occlusion, shadow cascades (28m/48m) & BlizzardParticles shadow OFF OK"
	)

	# 2. BunkerPrologue RenderPipeline2026 wiring, MoonLight z < -25 toggle, BoxOccluder3D & RadioactiveSnow shadow OFF
	if vp != null:
		vp.use_occlusion_culling = false
	GameState.apply_graphics_preset("low")
	var bp_ps: PackedScene = load("res://scenes/story/bunker_prologue.tscn") as PackedScene
	var bp_ok: bool = bp_ps != null
	if bp_ps != null:
		var bp_inst: Node = bp_ps.instantiate()
		host.add_child(bp_inst)
		var bp_occ_vp_ok: bool = vp == null or vp.use_occlusion_culling
		var moon_light: DirectionalLight3D = bp_inst.find_child("MoonLight", true, false) as DirectionalLight3D
		var bp_low_indoor_ok: bool = (
			moon_light != null
			and not moon_light.shadow_enabled
			and moon_light.directional_shadow_mode == DirectionalLight3D.SHADOW_ORTHOGONAL
			and is_equal_approx(moon_light.directional_shadow_max_distance, RenderPipeline2026.COMPACT_DIR_SHADOW_DIST)
		)
		GameState.apply_graphics_preset("medium")
		var bp_med_indoor_ok: bool = (
			moon_light != null
			and not moon_light.shadow_enabled
			and moon_light.directional_shadow_mode == DirectionalLight3D.SHADOW_ORTHOGONAL
			and is_equal_approx(moon_light.directional_shadow_max_distance, RenderPipeline2026.COMPACT_DIR_SHADOW_DIST)
		)
		GameState.apply_graphics_preset("high")
		var bp_high_indoor_ok: bool = (
			moon_light != null
			and not moon_light.shadow_enabled
			and moon_light.directional_shadow_mode == DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
			and is_equal_approx(moon_light.directional_shadow_max_distance, RenderPipeline2026.MAX_DIR_SHADOW_DIST)
		)
		var bp_player: Node3D = bp_inst.find_child("Player", true, false) as Node3D
		var bp_snow: GPUParticles3D = bp_inst.find_child("RadioactiveSnow", true, false) as GPUParticles3D
		var bp_toggle_ok: bool = false
		if bp_player != null and moon_light != null and bp_snow != null:
			bp_player.global_position = Vector3(0.0, 0.2, -30.0)
			bp_inst.call("_process", 0.016)
			var ext_on: bool = (
				moon_light.shadow_enabled
				and bp_snow.emitting
				and (
					RenderPipeline2026.count_active_shadow_lights(bp_inst)
					<= RenderPipeline2026.get_preset_max_shadow_lights(GameState.graphics_preset)
				)
			)
			bp_player.global_position = Vector3(0.0, 0.2, -10.0)
			bp_inst.call("_process", 0.016)
			var int_off: bool = (not moon_light.shadow_enabled) and (not bp_snow.emitting)
			bp_toggle_ok = ext_on and int_off
		var bp_snow_sh_ok: bool = (
			bp_snow != null and bp_snow.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		)
		var box_occ_count: int = 0
		for occ_n: Node in bp_inst.find_children("*", "OccluderInstance3D", true, false):
			var occ_inst: OccluderInstance3D = occ_n as OccluderInstance3D
			if occ_inst != null and occ_inst.occluder is BoxOccluder3D:
				box_occ_count += 1
		var bp_occ_nodes_ok: bool = box_occ_count >= 6
		bp_ok = (
			bp_occ_vp_ok
			and bp_low_indoor_ok
			and bp_med_indoor_ok
			and bp_high_indoor_ok
			and bp_toggle_ok
			and bp_snow_sh_ok
			and bp_occ_nodes_ok
		)
		bp_inst.free()
	host.call(
		"_check",
		bp_ok,
		"Hub RenderPipeline2026: BunkerPrologue occlusion, MoonLight toggle, BoxOccluder3D & RadioactiveSnow OFF OK"
	)

	# 3. SlugBunkerHub PostNuclearSnow & SnowRockTerrain shadow casting OFF
	GameState.apply_graphics_preset("medium")
	var hub_ps: PackedScene = load("res://scenes/hub/SlugBunkerHub.tscn") as PackedScene
	var hub_ok: bool = hub_ps != null
	if hub_ps != null:
		var hub_inst: Node = hub_ps.instantiate()
		host.add_child(hub_inst)
		var hub_snow: GPUParticles3D = hub_inst.find_child("PostNuclearSnow", true, false) as GPUParticles3D
		var hub_terrain: MeshInstance3D = hub_inst.find_child("SnowRockTerrain", true, false) as MeshInstance3D
		hub_ok = (
			hub_snow != null
			and hub_snow.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			and hub_terrain != null
			and hub_terrain.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			and (vp == null or vp.use_occlusion_culling)
		)
		hub_inst.free()
	host.call(
		"_check",
		hub_ok,
		"Hub RenderPipeline2026: SlugBunkerHub PostNuclearSnow & SnowRockTerrain shadow casting OFF OK"
	)

	GameState.apply_graphics_preset(prev_preset if prev_preset in ["low", "medium", "high", "ultra"] else "medium")
