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


static func verify_combat_vfx_shaders_and_cues(host: Node, scene_tournament_arena: String) -> Dictionary:
	var details: Array[String] = []
	var prev_rf: bool = GameState.reduce_flash_enabled
	GameState.reduce_flash_enabled = false

	var ps: PackedScene = load(scene_tournament_arena) as PackedScene
	var m: Node3D = ps.instantiate() as Node3D
	host.add_child(m)

	var pool: VfxPool = m.find_child("VfxPool", true, false) as VfxPool
	var shaders_bound_ok := false
	if pool != null:
		var ring_sh := (
			(pool._rings[0].material_override as ShaderMaterial).shader if not pool._rings.is_empty() else null
		)
		var slash_sh := (
			(pool._slashes[0].material_override as ShaderMaterial).shader if not pool._slashes.is_empty() else null
		)
		var beam_sh := (
			(pool._beams[0].material_override as ShaderMaterial).shader if not pool._beams.is_empty() else null
		)
		var aura_sh := (
			(pool._auras[0].material_override as ShaderMaterial).shader if not pool._auras.is_empty() else null
		)
		shaders_bound_ok = (
			ring_sh != null
			and ring_sh.resource_path.ends_with("vfx_shockwave_ring.gdshader")
			and slash_sh != null
			and slash_sh.resource_path.ends_with("vfx_slash_arc.gdshader")
			and beam_sh != null
			and beam_sh.resource_path.ends_with("vfx_energy_beam.gdshader")
			and aura_sh != null
			and aura_sh.resource_path.ends_with("vfx_fresnel_aura.gdshader")
		)
	if not shaders_bound_ok:
		details.append("shaders_bound_fail")

	var particles_ok := pool != null
	if pool != null:
		for kind in ["sparks", "smoke", "blood_dust"]:
			var arr: Array = pool._particles.get(kind, [])
			if arr.is_empty():
				particles_ok = false
				break
			var gp: GPUParticles3D = arr[0] as GPUParticles3D
			var pm := gp.process_material as ParticleProcessMaterial
			var qm := gp.draw_pass_1 as QuadMesh
			var smat := qm.material as StandardMaterial3D if qm != null else null
			if (
				pm == null
				or pm.color_ramp == null
				or pm.alpha_curve == null
				or pm.scale_curve == null
				or smat == null
				or smat.albedo_texture == null
			):
				particles_ok = false
	var embers_host := Node3D.new()
	host.add_child(embers_host)
	ArenaBuilder._add_embers(embers_host, Color("#ffaa44"), 16)
	var embers_gp := embers_host.find_child("AmbientParticles", true, false) as GPUParticles3D
	var embers_ok := false
	if embers_gp != null:
		var epm := embers_gp.process_material as ParticleProcessMaterial
		var eqm := embers_gp.draw_pass_1 as QuadMesh
		var emat := eqm.material as StandardMaterial3D if eqm != null else null
		embers_ok = (
			epm != null
			and epm.color_ramp != null
			and epm.alpha_curve != null
			and epm.scale_curve != null
			and emat != null
			and emat.albedo_texture != null
		)
	embers_host.free()
	if not particles_ok or not embers_ok:
		details.append("particles_or_embers_fail")

	var prog_fade_ok := false
	if pool != null:
		var test_list: Array[Dictionary] = []
		var r_mi := pool.spawn_ring(test_list, Vector3.ZERO, Color("#ff8a24"), 2.0, 0.40)
		var s_mi := pool.spawn_slash_arc(test_list, Vector3.ZERO, Color("#ffffff"), Vector3.FORWARD, 0.20)
		var b_mi := pool.spawn_line_beam(test_list, Vector3.ZERO, Vector3(0, 2, 0), Color("#4da8ff"), 0.2, 0.20)
		var a_mi := pool.spawn_aura_burst(test_list, Vector3.ZERO, Color("#f5c84c"), 1.3, 0.30)
		VfxFactory.update_vfx_list(test_list, 0.12, pool)
		var r_mat := r_mi.material_override as ShaderMaterial
		var s_mat := s_mi.material_override as ShaderMaterial
		var b_mat := b_mi.material_override as ShaderMaterial
		var a_mat := a_mi.material_override as ShaderMaterial
		var r_prog := float(r_mat.get_shader_parameter("progress"))
		var s_prog := float(s_mat.get_shader_parameter("progress"))
		var b_col: Color = b_mat.get_shader_parameter("color")
		var a_col: Color = a_mat.get_shader_parameter("color")
		prog_fade_ok = r_prog > 0.2 and s_prog > 0.5 and b_col.a < 0.9 and a_col.a < 0.9
		for _t in range(8):
			VfxFactory.update_vfx_list(test_list, 0.10, pool)
		prog_fade_ok = prog_fade_ok and test_list.is_empty()
	if not prog_fade_ok:
		details.append("prog_fade_fail")

	var ribbon_ok := false
	var w_host := Node3D.new()
	host.add_child(w_host)
	var wa := WeaponActor.new()
	w_host.add_child(wa)
	wa.setup("chainsaw_sawjer")
	wa.state = WeaponActor.State.EQUIPPED
	wa.is_holstered = false
	wa.set_trail_active(true)
	wa.position = Vector3.ZERO
	wa._process(0.016)
	wa.position = Vector3(0.45, 0.12, -0.25)
	wa._process(0.016)
	var ribbon_active_vis := wa._trail_mesh != null and wa._trail_mesh.mesh is ImmediateMesh and wa._trail_mesh.visible
	wa.set_trail_active(false)
	var ribbon_idle_hidden := wa._trail_mesh != null and not wa._trail_mesh.visible
	ribbon_ok = ribbon_active_vis and ribbon_idle_hidden
	w_host.free()
	if not ribbon_ok:
		details.append("ribbon_fail")

	var pf: FighterActor = m.find_child("PlayerFighter", true, false) as FighterActor
	var ef: FighterActor = m.find_child("EnemyFighter", true, false) as FighterActor
	var cues_ok := false
	var vignette_ok := false
	if pf != null and ef != null:
		m._vfx_list.clear()
		m._on_attack_landed(pf, ef, 40.0, {"dmg": 40.0}, true, false, "")
		var light_blk_vfx: int = m._vfx_list.size()
		m._vfx_list.clear()
		m._on_attack_landed(pf, ef, 140.0, {"dmg": 140.0}, true, false, "")
		var heavy_blk_vfx: int = m._vfx_list.size()
		m._vfx_list.clear()
		ef.last_hit_absorbed_armor = true
		m._on_attack_landed(pf, ef, 90.0, {"dmg": 90.0}, false, false, "")
		var armor_vfx: int = m._vfx_list.size()
		ef.last_hit_absorbed_armor = false
		m._vfx_list.clear()
		pf.last_hit_classification = "counter"
		m._on_attack_landed(pf, ef, 90.0, {"dmg": 90.0}, false, false, "")
		var counter_vfx: int = m._vfx_list.size()
		pf.last_hit_classification = ""
		var vig_mat: ShaderMaterial = m._vignette_mat
		m._update_vignette(0.016)
		var vig_after_counter := float(vig_mat.get_shader_parameter("vignette_strength")) if vig_mat != null else 0.0
		var tint_after_counter: Color = vig_mat.get_shader_parameter("edge_tint") if vig_mat != null else Color.BLACK
		pf.active_form_id = "awakened"
		m._on_fighter_form_changed(pf, false)
		var form_aura: MeshInstance3D = pf.find_child("FormPersistentAura", true, false) as MeshInstance3D
		var form_aura_ok := (
			form_aura != null
			and form_aura.visible
			and form_aura.material_override is ShaderMaterial
			and (form_aura.material_override as ShaderMaterial).shader.resource_path.ends_with(
				"vfx_fresnel_aura.gdshader"
			)
		)
		cues_ok = heavy_blk_vfx > light_blk_vfx and armor_vfx >= 2 and counter_vfx >= 2 and form_aura_ok
		m._start_round()
		var vig_after_reset := float(vig_mat.get_shader_parameter("vignette_strength")) if vig_mat != null else -1.0
		GameState.reduce_flash_enabled = true
		m._pulse_vignette(0.5, Color.RED, 0.4)
		m._update_vignette(0.016)
		var vig_rf := float(vig_mat.get_shader_parameter("vignette_strength")) if vig_mat != null else -1.0
		vignette_ok = (
			vig_mat != null
			and vig_after_counter > 0.25
			and tint_after_counter != Color.BLACK
			and is_equal_approx(vig_after_reset, 0.22)
			and is_equal_approx(vig_rf, 0.22)
		)
	if not cues_ok:
		details.append("cues_fail")
	if not vignette_ok:
		details.append("vignette_fail")

	m.free()
	GameState.reduce_flash_enabled = prev_rf
	return {"ok": details.is_empty(), "details": ", ".join(details)}
