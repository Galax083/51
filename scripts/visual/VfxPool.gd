class_name VfxPool
extends Node3D

## Libreria VFX a pool (v1.10): particelle GPU e Decal riutilizzati, shader pre-warming.

const SHADER_PATHS: Array[String] = [
	"res://assets/library/vfx/vfx_slash_arc.gdshader",
	"res://assets/library/vfx/vfx_energy_beam.gdshader",
	"res://assets/library/vfx/vfx_shockwave_ring.gdshader",
	"res://assets/library/vfx/vfx_fresnel_aura.gdshader",
	"res://assets/library/vfx/vfx_patto_bw_red.gdshader",
]
const POOL_SIZES: Dictionary = {"sparks": 16, "smoke": 4, "blood_dust": 6}
const DECAL_COUNT := 4
const RING_COUNT := 16
const FLASH_COUNT := 12
const MUZZLE_SPHERE_COUNT := 8
const SLASH_COUNT := 12
const BEAM_COUNT := 8
const AURA_COUNT := 6

var shaders_warmed_up: bool = false
var _particles: Dictionary = {}
var _cursors: Dictionary = {}
var _decals: Array[Decal] = []
var _decal_cursor: int = 0
var _rings: Array[MeshInstance3D] = []
var _ring_cursor: int = 0
var _flashes: Array[OmniLight3D] = []
var _flash_cursor: int = 0
var _muzzle_spheres: Array[MeshInstance3D] = []
var _muzzle_cursor: int = 0
var _slashes: Array[MeshInstance3D] = []
var _slash_cursor: int = 0
var _beams: Array[MeshInstance3D] = []
var _beam_cursor: int = 0
var _auras: Array[MeshInstance3D] = []
var _aura_cursor: int = 0
var _pool_gen_counter: int = 0
var _initialized: bool = false


func initialize_pools() -> void:
	if _initialized:
		return
	_initialized = true
	for kind in POOL_SIZES.keys():
		var arr: Array[GPUParticles3D] = []
		for i in range(int(POOL_SIZES[kind])):
			var p := _make_particles(String(kind))
			add_child(p)
			arr.append(p)
		_particles[kind] = arr
		_cursors[kind] = 0
	for i in range(DECAL_COUNT):
		var d := Decal.new()
		d.size = Vector3(1.6, 1.0, 1.6)
		d.visible = false
		d.texture_albedo = _make_decal_texture()
		add_child(d)
		_decals.append(d)
	for i in range(RING_COUNT):
		var mi := MeshInstance3D.new()
		mi.mesh = VfxFactory.get_ring_quad()
		mi.material_override = VfxFactory.make_shockwave_ring_mat(Color.WHITE, 0.14)
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.visible = false
		mi.set_meta("pool_gen", 0)
		add_child(mi)
		_rings.append(mi)
	for i in range(FLASH_COUNT):
		var fl := OmniLight3D.new()
		fl.shadow_enabled = false
		fl.light_energy = 0.0
		fl.omni_range = 8.0
		fl.visible = false
		fl.set_meta("pool_gen", 0)
		add_child(fl)
		_flashes.append(fl)
	for i in range(MUZZLE_SPHERE_COUNT):
		var sp := MeshInstance3D.new()
		sp.mesh = VfxFactory.get_muzzle_sphere()
		sp.material_override = VfxFactory.make_fresnel_aura_mat(Color.WHITE, 1.3, 2.6)
		sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sp.visible = false
		sp.set_meta("pool_gen", 0)
		add_child(sp)
		_muzzle_spheres.append(sp)
	for i in range(SLASH_COUNT):
		var sl := MeshInstance3D.new()
		sl.mesh = VfxFactory.get_slash_arc_mesh()
		sl.material_override = VfxFactory.make_slash_arc_mat(Color.WHITE, 0.38)
		sl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sl.visible = false
		sl.set_meta("pool_gen", 0)
		add_child(sl)
		_slashes.append(sl)
	for i in range(BEAM_COUNT):
		var bm := MeshInstance3D.new()
		bm.mesh = VfxFactory.get_beam_mesh()
		bm.material_override = VfxFactory.make_energy_beam_mat(Color.WHITE, 2.2, 3.5)
		bm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		bm.visible = false
		bm.set_meta("pool_gen", 0)
		add_child(bm)
		_beams.append(bm)
	for i in range(AURA_COUNT):
		var au := MeshInstance3D.new()
		au.mesh = VfxFactory.get_aura_capsule()
		au.material_override = VfxFactory.make_fresnel_aura_mat(Color.WHITE, 2.6, 1.9)
		au.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		au.visible = false
		au.set_meta("pool_gen", 0)
		add_child(au)
		_auras.append(au)


func _make_decal_texture() -> Texture2D:
	var grad := Gradient.new()
	grad.set_color(0, Color(1, 1, 1, 0.9))
	grad.set_color(1, Color(1, 1, 1, 0.0))
	var t := GradientTexture2D.new()
	t.gradient = grad
	t.fill = GradientTexture2D.FILL_RADIAL
	t.fill_from = Vector2(0.5, 0.5)
	t.fill_to = Vector2(1.0, 0.5)
	t.width = 64
	t.height = 64
	return t


func _make_particles(kind: String) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.one_shot = true
	p.emitting = false
	p.explosiveness = 0.95
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.direction = Vector3.UP
	pm.spread = 70.0
	pm.gravity = Vector3(0, -9.0, 0)
	var mesh := QuadMesh.new()
	var grad := Gradient.new()
	var a_curve := Curve.new()
	var s_curve := Curve.new()
	var use_add := false
	match kind:
		"sparks":
			p.amount = 24
			p.lifetime = 0.35
			pm.initial_velocity_min = 3.0
			pm.initial_velocity_max = 7.0
			mesh.size = Vector2(0.11, 0.11)
			use_add = true
			grad.offsets = PackedFloat32Array([0.0, 0.45, 1.0])
			grad.colors = PackedColorArray(
				[Color(1.0, 1.0, 1.0, 1.0), Color(1.0, 0.92, 0.78, 0.85), Color(1.0, 0.62, 0.35, 0.0)]
			)
			a_curve.add_point(Vector2(0.0, 1.0))
			a_curve.add_point(Vector2(0.45, 0.82))
			a_curve.add_point(Vector2(1.0, 0.0))
			s_curve.add_point(Vector2(0.0, 1.15))
			s_curve.add_point(Vector2(0.50, 0.72))
			s_curve.add_point(Vector2(1.0, 0.05))
		"smoke":
			p.amount = 10
			p.lifetime = 1.0
			pm.initial_velocity_min = 0.4
			pm.initial_velocity_max = 1.2
			pm.gravity = Vector3(0, 0.8, 0)
			mesh.size = Vector2(0.55, 0.55)
			grad.offsets = PackedFloat32Array([0.0, 0.22, 0.72, 1.0])
			grad.colors = PackedColorArray(
				[
					Color(0.95, 0.95, 0.95, 0.0),
					Color(0.88, 0.88, 0.88, 0.65),
					Color(0.65, 0.65, 0.65, 0.35),
					Color(0.45, 0.45, 0.45, 0.0),
				]
			)
			a_curve.add_point(Vector2(0.0, 0.0))
			a_curve.add_point(Vector2(0.22, 0.78))
			a_curve.add_point(Vector2(0.68, 0.42))
			a_curve.add_point(Vector2(1.0, 0.0))
			s_curve.add_point(Vector2(0.0, 0.45))
			s_curve.add_point(Vector2(0.48, 1.0))
			s_curve.add_point(Vector2(1.0, 1.45))
		_:
			p.amount = 14
			p.lifetime = 0.6
			pm.initial_velocity_min = 1.5
			pm.initial_velocity_max = 4.0
			mesh.size = Vector2(0.14, 0.14)
			grad.offsets = PackedFloat32Array([0.0, 0.50, 1.0])
			grad.colors = PackedColorArray(
				[Color(1.0, 1.0, 1.0, 0.95), Color(0.82, 0.82, 0.82, 0.65), Color(0.45, 0.45, 0.45, 0.0)]
			)
			a_curve.add_point(Vector2(0.0, 0.95))
			a_curve.add_point(Vector2(0.50, 0.68))
			a_curve.add_point(Vector2(1.0, 0.0))
			s_curve.add_point(Vector2(0.0, 0.60))
			s_curve.add_point(Vector2(0.35, 1.05))
			s_curve.add_point(Vector2(1.0, 0.18))
	var ramp := GradientTexture1D.new()
	ramp.gradient = grad
	pm.color_ramp = ramp
	var a_tex := CurveTexture.new()
	a_tex.curve = a_curve
	pm.alpha_curve = a_tex
	var s_tex := CurveTexture.new()
	s_tex.curve = s_curve
	pm.scale_curve = s_tex
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.vertex_color_use_as_albedo = true
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	if use_add:
		mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_texture = VfxFactory.get_soft_particle_texture()
	mesh.material = mat
	p.process_material = pm
	p.draw_pass_1 = mesh
	return p


func prewarm_shaders() -> Dictionary:
	var loaded := 0
	var failed: Array[String] = []
	for path in SHADER_PATHS:
		var sh := load(path) as Shader
		if sh == null:
			failed.append(path)
		else:
			loaded += 1
	shaders_warmed_up = failed.is_empty()
	return {
		"loaded": loaded,
		"failed": failed,
		"pools": _particles.size(),
		"decals": _decals.size(),
		"rings": _rings.size(),
		"flashes": _flashes.size(),
		"muzzle_spheres": _muzzle_spheres.size(),
		"slashes": _slashes.size(),
		"beams": _beams.size(),
		"auras": _auras.size(),
	}


func emit_particles(kind: String, pos: Vector3, color: Color = Color.WHITE, amount_override: int = -1) -> bool:
	if not _particles.has(kind):
		return false
	var arr: Array = _particles[kind]
	var idx: int = _cursors[kind]
	_cursors[kind] = (idx + 1) % arr.size()
	var p: GPUParticles3D = arr[idx]
	if p.is_inside_tree():
		p.global_position = pos
	else:
		p.position = pos
	p.rotation = Vector3.ZERO
	p.scale = Vector3.ONE
	if amount_override > 0:
		p.amount_ratio = clampf(float(amount_override) / float(maxi(1, p.amount)), 0.1, 1.0)
	else:
		p.amount_ratio = 1.0
	var m := (p.draw_pass_1 as QuadMesh).material as StandardMaterial3D
	if m != null:
		m.albedo_color = color
	p.visible = true
	p.restart()
	p.emitting = true
	return true


func spawn_ring(
	out_list: Array[Dictionary],
	pos: Vector3,
	color: Color,
	target_scale: float,
	dur: float = 0.40,
	_emission_energy: float = 4.4
) -> MeshInstance3D:
	if _rings.is_empty():
		return null
	var mi: MeshInstance3D = _rings[_ring_cursor]
	_ring_cursor = (_ring_cursor + 1) % _rings.size()
	_pool_gen_counter += 1
	mi.set_meta("pool_gen", _pool_gen_counter)
	if mi.is_inside_tree():
		mi.global_position = pos
	else:
		mi.position = pos
	mi.rotation = Vector3.ZERO
	mi.scale = Vector3(0.3, 0.3, 0.3)
	var mat := mi.material_override as ShaderMaterial
	if mat != null:
		var col_a := 0.55 if GameState.reduce_flash_enabled else 1.0
		mat.set_shader_parameter("color", Color(color.r, color.g, color.b, col_a))
		mat.set_shader_parameter("progress", 0.0)
		mat.set_shader_parameter("ring_width", 0.14)
	mi.visible = true
	(
		out_list
		. append(
			{
				"kind": "ring",
				"node": mi,
				"t": 0.0,
				"dur": dur,
				"target": target_scale,
				"base_color": color,
				"shader_kind": "ring",
				"pooled": true,
				"pool_gen": _pool_gen_counter,
			}
		)
	)
	return mi


func spawn_slash_arc(
	out_list: Array[Dictionary],
	origin: Vector3,
	color: Color,
	target: Vector3,
	dur: float = 0.18,
	target_scale: float = 1.35
) -> MeshInstance3D:
	if _slashes.is_empty():
		return null
	var mi: MeshInstance3D = _slashes[_slash_cursor]
	_slash_cursor = (_slash_cursor + 1) % _slashes.size()
	_pool_gen_counter += 1
	mi.set_meta("pool_gen", _pool_gen_counter)
	if mi.is_inside_tree():
		mi.global_position = origin
	else:
		mi.position = origin
	mi.rotation_degrees = Vector3(
		randf_range(-30.0, 30.0), atan2(target.x - origin.x, target.z - origin.z) * 57.3, randf_range(-40.0, 40.0)
	)
	mi.scale = Vector3(0.65, 0.28, 0.65)
	var mat := mi.material_override as ShaderMaterial
	if mat != null:
		var col_a := 0.55 if GameState.reduce_flash_enabled else 1.0
		mat.set_shader_parameter("color", Color(color.r, color.g, color.b, col_a))
		mat.set_shader_parameter("progress", 0.0)
		mat.set_shader_parameter("thickness", 0.38)
	mi.visible = true
	(
		out_list
		. append(
			{
				"kind": "slash",
				"node": mi,
				"t": 0.0,
				"dur": dur,
				"target": target_scale,
				"base_color": color,
				"shader_kind": "slash",
				"pooled": true,
				"pool_gen": _pool_gen_counter,
			}
		)
	)
	return mi


func spawn_line_beam(
	out_list: Array[Dictionary], origin: Vector3, end_pos: Vector3, color: Color, radius: float, dur: float
) -> MeshInstance3D:
	if _beams.is_empty():
		return null
	var mi: MeshInstance3D = _beams[_beam_cursor]
	_beam_cursor = (_beam_cursor + 1) % _beams.size()
	_pool_gen_counter += 1
	mi.set_meta("pool_gen", _pool_gen_counter)
	var vec := end_pos - origin
	var length := maxf(0.1, vec.length())
	var mid := (origin + end_pos) * 0.5
	if mi.is_inside_tree():
		mi.global_position = mid
	else:
		mi.position = mid
	mi.rotation = Vector3.ZERO
	var up := vec.normalized()
	if mi.is_inside_tree() and absf(up.dot(Vector3.UP)) < 0.99:
		mi.look_at(end_pos, Vector3.UP)
		mi.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	mi.scale = Vector3(radius, length, radius)
	var base_int := 1.1 if GameState.reduce_flash_enabled else 2.2
	var mat := mi.material_override as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter("color", Color(color.r, color.g, color.b, 1.0))
		mat.set_shader_parameter("speed", 3.5)
		mat.set_shader_parameter("intensity", base_int)
	mi.visible = true
	(
		out_list
		. append(
			{
				"kind": "beam",
				"node": mi,
				"t": 0.0,
				"dur": dur,
				"target": 0.05,
				"base_r": radius,
				"base_len": length,
				"base_color": color,
				"base_intensity": base_int,
				"shader_kind": "beam",
				"pooled": true,
				"pool_gen": _pool_gen_counter,
			}
		)
	)
	return mi


func spawn_aura_burst(
	out_list: Array[Dictionary],
	pos: Vector3,
	color: Color,
	target_scale: float = 1.25,
	dur: float = 0.32,
	power: float = 2.6,
	intensity: float = 1.9
) -> MeshInstance3D:
	if _auras.is_empty():
		return null
	var mi: MeshInstance3D = _auras[_aura_cursor]
	_aura_cursor = (_aura_cursor + 1) % _auras.size()
	_pool_gen_counter += 1
	mi.set_meta("pool_gen", _pool_gen_counter)
	if mi.is_inside_tree():
		mi.global_position = pos
	else:
		mi.position = pos
	mi.rotation = Vector3.ZERO
	mi.scale = Vector3(0.85, 0.85, 0.85)
	var eff_int := minf(intensity, 0.95) if GameState.reduce_flash_enabled else intensity
	var mat := mi.material_override as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter("color", Color(color.r, color.g, color.b, 1.0))
		mat.set_shader_parameter("power", power)
		mat.set_shader_parameter("intensity", eff_int)
	mi.visible = true
	(
		out_list
		. append(
			{
				"kind": "aura",
				"node": mi,
				"t": 0.0,
				"dur": dur,
				"target": target_scale,
				"base_color": color,
				"base_intensity": eff_int,
				"shader_kind": "fresnel",
				"pooled": true,
				"pool_gen": _pool_gen_counter,
			}
		)
	)
	return mi


func spawn_flash(
	out_list: Array[Dictionary],
	pos: Vector3,
	color: Color,
	base_energy: float = 8.5,
	omni_range: float = 8.0,
	dur: float = 0.12
) -> OmniLight3D:
	if GameState.reduce_flash_enabled:
		return null
	if _flashes.is_empty():
		return null
	var fl: OmniLight3D = _flashes[_flash_cursor]
	_flash_cursor = (_flash_cursor + 1) % _flashes.size()
	_pool_gen_counter += 1
	fl.set_meta("pool_gen", _pool_gen_counter)
	var start_energy := base_energy
	if fl.is_inside_tree():
		fl.global_position = pos
	else:
		fl.position = pos
	fl.light_color = color
	fl.light_energy = start_energy
	fl.omni_range = omni_range
	fl.shadow_enabled = false
	fl.visible = true
	(
		out_list
		. append(
			{
				"kind": "flash",
				"node": fl,
				"t": 0.0,
				"dur": dur,
				"base_energy": start_energy,
				"pooled": true,
				"pool_gen": _pool_gen_counter,
			}
		)
	)
	return fl


func spawn_muzzle_flash(out_list: Array[Dictionary], pos: Vector3, color: Color) -> void:
	if GameState.reduce_flash_enabled:
		return
	spawn_flash(out_list, pos, color, 8.5, 8.0, 0.12)
	if _muzzle_spheres.is_empty():
		return
	var sp: MeshInstance3D = _muzzle_spheres[_muzzle_cursor]
	_muzzle_cursor = (_muzzle_cursor + 1) % _muzzle_spheres.size()
	_pool_gen_counter += 1
	sp.set_meta("pool_gen", _pool_gen_counter)
	if sp.is_inside_tree():
		sp.global_position = pos
	else:
		sp.position = pos
	sp.rotation = Vector3.ZERO
	sp.scale = Vector3(0.3, 0.3, 0.3)
	var mat := sp.material_override as ShaderMaterial
	if mat != null:
		mat.set_shader_parameter("color", Color(color.r, color.g, color.b, 1.0))
		mat.set_shader_parameter("power", 1.3)
		mat.set_shader_parameter("intensity", 2.6)
	sp.visible = true
	(
		out_list
		. append(
			{
				"kind": "ring",
				"node": sp,
				"t": 0.0,
				"dur": 0.12,
				"target": 1.8,
				"base_color": color,
				"base_intensity": 2.6,
				"shader_kind": "fresnel",
				"pooled": true,
				"pool_gen": _pool_gen_counter,
			}
		)
	)


func release_node(node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	if node is OmniLight3D:
		(node as OmniLight3D).light_energy = 0.0
		(node as OmniLight3D).visible = false
	elif node is Node3D:
		(node as Node3D).visible = false


func spawn_decal(
	pos: Vector3, color: Color = Color(0.4, 0.0, 0.0), radius: float = 0.8, lifetime: float = 4.0
) -> Decal:
	if _decals.is_empty():
		return null
	var d: Decal = _decals[_decal_cursor]
	_decal_cursor = (_decal_cursor + 1) % _decals.size()
	if d.has_meta("_decal_tween"):
		var prev_tw = d.get_meta("_decal_tween")
		if prev_tw is Tween and (prev_tw as Tween).is_valid():
			(prev_tw as Tween).kill()
	d.size = Vector3(radius * 2.0, 1.0, radius * 2.0)
	if d.is_inside_tree():
		d.global_position = pos
	else:
		d.position = pos
	d.modulate = color
	d.visible = true
	var tw: Tween = d.create_tween()
	tw.tween_interval(lifetime)
	tw.tween_property(d, "visible", false, 0.0)
	d.set_meta("_decal_tween", tw)
	return d
