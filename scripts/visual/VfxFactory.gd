class_name VfxFactory
extends RefCounted

## Factory statica condivisa per mesh primitive VFX (scintille, ring, slash, raggi, proiettili, detriti).
## Elimina le allocazioni di Mesh ad ogni colpo/esplosione e deduplica gli helper tra Hub, Prologo e Torneo.

static var _spark_box_sm: BoxMesh = null
static var _spark_box_lg: BoxMesh = null
static var _unit_box: BoxMesh = null
static var _ring_torus: TorusMesh = null
static var _slash_torus: TorusMesh = null
static var _exp_torus: TorusMesh = null
static var _muzzle_sphere: SphereMesh = null
static var _orb_sphere: SphereMesh = null
static var _proj_sphere_sm: SphereMesh = null
static var _proj_sphere_lg: SphereMesh = null
static var _exp_sphere: SphereMesh = null
static var _bolt_capsule: CapsuleMesh = null
static var _unit_cyl: CylinderMesh = null
static var _spike_cone: CylinderMesh = null
static var _soft_particle_tex: Texture2D = null
static var _spark_quad_sm: QuadMesh = null
static var _spark_quad_lg: QuadMesh = null
static var _ring_quad: PlaneMesh = null
static var _slash_arc_mesh: ArrayMesh = null
static var _beam_mesh: ArrayMesh = null
static var _aura_capsule: CapsuleMesh = null
static var _sh_shockwave_ring: Shader = null
static var _sh_slash_arc: Shader = null
static var _sh_energy_beam: Shader = null
static var _sh_fresnel_aura: Shader = null


static func get_soft_particle_texture() -> Texture2D:
	if _soft_particle_tex == null:
		var grad := Gradient.new()
		grad.offsets = PackedFloat32Array([0.0, 0.32, 0.68, 1.0])
		grad.colors = PackedColorArray(
			[
				Color(1.0, 1.0, 1.0, 1.0),
				Color(1.0, 1.0, 1.0, 0.85),
				Color(1.0, 1.0, 1.0, 0.24),
				Color(1.0, 1.0, 1.0, 0.0),
			]
		)
		var tex := GradientTexture2D.new()
		tex.gradient = grad
		tex.fill = GradientTexture2D.FILL_RADIAL
		tex.fill_from = Vector2(0.5, 0.5)
		tex.fill_to = Vector2(1.0, 0.5)
		tex.width = 64
		tex.height = 64
		_soft_particle_tex = tex
	return _soft_particle_tex


static func get_shockwave_ring_shader() -> Shader:
	if _sh_shockwave_ring == null:
		_sh_shockwave_ring = load("res://assets/library/vfx/vfx_shockwave_ring.gdshader") as Shader
	return _sh_shockwave_ring


static func get_slash_arc_shader() -> Shader:
	if _sh_slash_arc == null:
		_sh_slash_arc = load("res://assets/library/vfx/vfx_slash_arc.gdshader") as Shader
	return _sh_slash_arc


static func get_energy_beam_shader() -> Shader:
	if _sh_energy_beam == null:
		_sh_energy_beam = load("res://assets/library/vfx/vfx_energy_beam.gdshader") as Shader
	return _sh_energy_beam


static func get_fresnel_aura_shader() -> Shader:
	if _sh_fresnel_aura == null:
		_sh_fresnel_aura = load("res://assets/library/vfx/vfx_fresnel_aura.gdshader") as Shader
	return _sh_fresnel_aura


static func get_spark_quad(large: bool = false) -> QuadMesh:
	if large:
		if _spark_quad_lg == null:
			_spark_quad_lg = QuadMesh.new()
			_spark_quad_lg.size = Vector2(0.24, 0.24)
		return _spark_quad_lg
	if _spark_quad_sm == null:
		_spark_quad_sm = QuadMesh.new()
		_spark_quad_sm.size = Vector2(0.16, 0.16)
	return _spark_quad_sm


static func get_ring_quad() -> PlaneMesh:
	if _ring_quad == null:
		_ring_quad = PlaneMesh.new()
		_ring_quad.size = Vector2(2.0, 2.0)
	return _ring_quad


static func get_slash_arc_mesh() -> ArrayMesh:
	if _slash_arc_mesh == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
		var segs := 18
		var inner_r := 0.72
		var outer_r := 1.24
		var sweep := PI * 1.15
		var start_ang := -sweep * 0.5
		for i in range(segs + 1):
			var u := float(i) / float(segs)
			var ang := start_ang + sweep * u
			var ca := cos(ang)
			var sa := sin(ang)
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(u, 0.0))
			st.add_vertex(Vector3(ca * inner_r, 0.0, sa * inner_r))
			st.set_normal(Vector3.UP)
			st.set_uv(Vector2(u, 1.0))
			st.add_vertex(Vector3(ca * outer_r, 0.0, sa * outer_r))
		_slash_arc_mesh = st.commit()
	return _slash_arc_mesh


static func get_beam_mesh() -> ArrayMesh:
	if _beam_mesh == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var planes := [
			[Vector3(-1.0, -0.5, 0.0), Vector3(1.0, -0.5, 0.0), Vector3(1.0, 0.5, 0.0), Vector3(-1.0, 0.5, 0.0)],
			[Vector3(0.0, -0.5, -1.0), Vector3(0.0, -0.5, 1.0), Vector3(0.0, 0.5, 1.0), Vector3(0.0, 0.5, -1.0)],
		]
		for quad in planes:
			var v0: Vector3 = quad[0]
			var v1: Vector3 = quad[1]
			var v2: Vector3 = quad[2]
			var v3: Vector3 = quad[3]
			st.set_uv(Vector2(0.0, 0.0))
			st.add_vertex(v0)
			st.set_uv(Vector2(0.0, 1.0))
			st.add_vertex(v1)
			st.set_uv(Vector2(1.0, 1.0))
			st.add_vertex(v2)
			st.set_uv(Vector2(0.0, 0.0))
			st.add_vertex(v0)
			st.set_uv(Vector2(1.0, 1.0))
			st.add_vertex(v2)
			st.set_uv(Vector2(1.0, 0.0))
			st.add_vertex(v3)
		_beam_mesh = st.commit()
	return _beam_mesh


static func get_aura_capsule() -> CapsuleMesh:
	if _aura_capsule == null:
		_aura_capsule = CapsuleMesh.new()
		_aura_capsule.radius = 0.62
		_aura_capsule.height = 1.88
		_aura_capsule.radial_segments = 16
		_aura_capsule.rings = 6
	return _aura_capsule


static func make_shockwave_ring_mat(color: Color, ring_width: float = 0.14) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = get_shockwave_ring_shader()
	mat.set_shader_parameter("color", Color(color.r, color.g, color.b, 1.0))
	mat.set_shader_parameter("progress", 0.0)
	mat.set_shader_parameter("ring_width", ring_width)
	return mat


static func make_slash_arc_mat(color: Color, thickness: float = 0.38) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = get_slash_arc_shader()
	mat.set_shader_parameter("color", Color(color.r, color.g, color.b, 1.0))
	mat.set_shader_parameter("progress", 0.0)
	mat.set_shader_parameter("thickness", thickness)
	return mat


static func make_energy_beam_mat(color: Color, intensity: float = 2.2, speed: float = 3.5) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = get_energy_beam_shader()
	mat.set_shader_parameter("color", Color(color.r, color.g, color.b, 1.0))
	mat.set_shader_parameter("speed", speed)
	mat.set_shader_parameter("intensity", intensity)
	return mat


static func make_fresnel_aura_mat(color: Color, power: float = 2.8, intensity: float = 1.8) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = get_fresnel_aura_shader()
	mat.set_shader_parameter("color", Color(color.r, color.g, color.b, 1.0))
	mat.set_shader_parameter("power", power)
	mat.set_shader_parameter("intensity", intensity)
	return mat


static func get_spike_cone() -> CylinderMesh:
	if _spike_cone == null:
		_spike_cone = CylinderMesh.new()
		_spike_cone.top_radius = 0.02
		_spike_cone.bottom_radius = 0.22
		_spike_cone.height = 1.8
		_spike_cone.radial_segments = 6
	return _spike_cone


static func get_spark_box(large: bool = false) -> BoxMesh:
	if large:
		if _spark_box_lg == null:
			_spark_box_lg = BoxMesh.new()
			_spark_box_lg.size = Vector3(0.14, 0.14, 0.14)
		return _spark_box_lg
	if _spark_box_sm == null:
		_spark_box_sm = BoxMesh.new()
		_spark_box_sm.size = Vector3(0.10, 0.10, 0.10)
	return _spark_box_sm


static func get_unit_box() -> BoxMesh:
	if _unit_box == null:
		_unit_box = BoxMesh.new()
		_unit_box.size = Vector3.ONE
	return _unit_box


static func get_ring_torus() -> TorusMesh:
	if _ring_torus == null:
		_ring_torus = TorusMesh.new()
		_ring_torus.inner_radius = 0.78
		_ring_torus.outer_radius = 0.96
	return _ring_torus


static func get_slash_torus() -> TorusMesh:
	if _slash_torus == null:
		_slash_torus = TorusMesh.new()
		_slash_torus.inner_radius = 0.95
		_slash_torus.outer_radius = 1.18
	return _slash_torus


static func get_explosion_torus() -> TorusMesh:
	if _exp_torus == null:
		_exp_torus = TorusMesh.new()
		_exp_torus.inner_radius = 1.0
		_exp_torus.outer_radius = 1.35
	return _exp_torus


static func get_muzzle_sphere() -> SphereMesh:
	if _muzzle_sphere == null:
		_muzzle_sphere = SphereMesh.new()
		_muzzle_sphere.radius = 0.24
		_muzzle_sphere.height = 0.48
	return _muzzle_sphere


static func get_orb_sphere() -> SphereMesh:
	if _orb_sphere == null:
		_orb_sphere = SphereMesh.new()
		_orb_sphere.radius = 0.20
		_orb_sphere.height = 0.40
	return _orb_sphere


static func get_proj_sphere(is_burst: bool) -> SphereMesh:
	if is_burst:
		if _proj_sphere_sm == null:
			_proj_sphere_sm = SphereMesh.new()
			_proj_sphere_sm.radius = 0.25
			_proj_sphere_sm.height = 0.50
		return _proj_sphere_sm
	if _proj_sphere_lg == null:
		_proj_sphere_lg = SphereMesh.new()
		_proj_sphere_lg.radius = 0.30
		_proj_sphere_lg.height = 0.60
	return _proj_sphere_lg


static func get_explosion_sphere() -> SphereMesh:
	if _exp_sphere == null:
		_exp_sphere = SphereMesh.new()
		_exp_sphere.radius = 1.65
		_exp_sphere.height = 3.30
	return _exp_sphere


static func get_bolt_capsule() -> CapsuleMesh:
	if _bolt_capsule == null:
		_bolt_capsule = CapsuleMesh.new()
		_bolt_capsule.radius = 0.12
		_bolt_capsule.height = 0.78
	return _bolt_capsule


static func get_unit_cylinder() -> CylinderMesh:
	if _unit_cyl == null:
		_unit_cyl = CylinderMesh.new()
		_unit_cyl.top_radius = 1.0
		_unit_cyl.bottom_radius = 1.15
		_unit_cyl.height = 1.0
	return _unit_cyl


static func spawn_spark_burst(
	parent: Node3D,
	out_list: Array[Dictionary],
	pos: Vector3,
	color: Color,
	count: int,
	life: float = 0.44,
	large: bool = false,
	use_kind: bool = true
) -> void:
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.albedo_color = Color(color.r, color.g, color.b, 1.0)
	mat.albedo_texture = get_soft_particle_texture()
	var mesh := get_spark_quad(large)
	for i in range(count):
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = pos
		parent.add_child(mi)
		var v := (
			Vector3(randf_range(-1.0, 1.0), randf_range(0.3, 1.6), randf_range(-1.0, 1.0)).normalized()
			* randf_range(4.0, 10.0)
		)
		if use_kind:
			out_list.append(
				{"kind": "spark", "node": mi, "vel": v, "life": life, "max_life": life, "base_color": color}
			)
		else:
			out_list.append(
				{"node": mi, "vel": v, "life": life, "max_life": life, "base_color": color, "gravity": true}
			)


static func spawn_ring(
	parent: Node3D,
	out_list: Array[Dictionary],
	pos: Vector3,
	color: Color,
	target_scale: float,
	dur: float = 0.40,
	_emission_energy: float = 4.4
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = get_ring_quad()
	mi.material_override = make_shockwave_ring_mat(color, 0.14)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	mi.scale = Vector3(0.3, 0.3, 0.3)
	parent.add_child(mi)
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
			}
		)
	)
	return mi


static func spawn_slash_arc(
	parent: Node3D, out_list: Array[Dictionary], origin: Vector3, color: Color, target: Vector3
) -> void:
	var mi := MeshInstance3D.new()
	mi.mesh = get_slash_arc_mesh()
	mi.material_override = make_slash_arc_mat(color, 0.38)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = origin
	mi.rotation_degrees = Vector3(
		randf_range(-30, 30), atan2(target.x - origin.x, target.z - origin.z) * 57.3, randf_range(-40, 40)
	)
	mi.scale = Vector3(0.65, 0.28, 0.65)
	parent.add_child(mi)
	(
		out_list
		. append(
			{
				"kind": "slash",
				"node": mi,
				"t": 0.0,
				"dur": 0.16,
				"target": 1.35,
				"base_color": color,
				"shader_kind": "slash",
			}
		)
	)


static func spawn_muzzle_flash(parent: Node3D, out_list: Array[Dictionary], pos: Vector3, color: Color) -> void:
	if GameState.reduce_flash_enabled:
		return
	var flash := OmniLight3D.new()
	flash.position = pos
	flash.light_color = color
	flash.light_energy = 8.5
	flash.omni_range = 8.0
	flash.shadow_enabled = false
	parent.add_child(flash)
	out_list.append({"kind": "flash", "node": flash, "t": 0.0, "dur": 0.12, "base_energy": flash.light_energy})

	var sp := MeshInstance3D.new()
	sp.mesh = get_muzzle_sphere()
	sp.material_override = make_fresnel_aura_mat(color, 1.3, 2.6)
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sp.position = pos
	parent.add_child(sp)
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
			}
		)
	)


static func spawn_bolt_node(
	parent: Node3D, pos: Vector3, dir: Vector3, color: Color, with_light: bool = true
) -> MeshInstance3D:
	var bolt := MeshInstance3D.new()
	bolt.mesh = get_bolt_capsule()
	bolt.material_override = CharacterModelBuilder.make_pbr_mat(color, 0.06, 0.0, false, color, 6.0)
	bolt.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	bolt.position = pos
	parent.add_child(bolt)
	if dir.length_squared() > 0.001:
		bolt.look_at(pos + dir, Vector3.UP)
		bolt.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	if with_light:
		var pl := OmniLight3D.new()
		pl.light_color = color
		pl.light_energy = 3.2
		pl.omni_range = 5.8
		pl.shadow_enabled = false
		bolt.add_child(pl)
	return bolt


static func spawn_line_beam(
	parent: Node3D,
	out_list: Array[Dictionary],
	origin: Vector3,
	end_pos: Vector3,
	color: Color,
	radius: float,
	dur: float
) -> void:
	var vec := end_pos - origin
	var length := maxf(0.1, vec.length())
	var mi := MeshInstance3D.new()
	mi.mesh = get_beam_mesh()
	var base_int := 1.1 if GameState.reduce_flash_enabled else 2.2
	mi.material_override = make_energy_beam_mat(color, base_int, 3.5)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.global_position = (origin + end_pos) * 0.5
	var up := vec.normalized()
	if absf(up.dot(Vector3.UP)) < 0.99:
		mi.look_at(end_pos, Vector3.UP)
		mi.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	mi.scale = Vector3(radius, length, radius)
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
			}
		)
	)


static func spawn_aura_burst(
	parent: Node3D,
	out_list: Array[Dictionary],
	pos: Vector3,
	color: Color,
	target_scale: float = 1.25,
	dur: float = 0.32,
	power: float = 2.6,
	intensity: float = 1.9
) -> MeshInstance3D:
	var eff_int := minf(intensity, 0.95) if GameState.reduce_flash_enabled else intensity
	var mi := MeshInstance3D.new()
	mi.mesh = get_aura_capsule()
	mi.material_override = make_fresnel_aura_mat(color, power, eff_int)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	mi.scale = Vector3(0.85, 0.85, 0.85)
	parent.add_child(mi)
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
			}
		)
	)
	return mi


static func spawn_bone_pillars(
	parent: Node3D, out_list: Array[Dictionary], center: Vector3, forward: Vector3, color: Color, count: int = 5
) -> void:
	var fwd := Vector3(forward.x, 0.0, forward.z).normalized()
	if fwd.length_squared() < 0.01:
		fwd = Vector3.FORWARD
	var mat := CharacterModelBuilder.make_pbr_mat(Color("#e8f7e4"), 0.30, 0.08, false, color, 2.8)
	var mesh := get_spike_cone()
	for i in range(count):
		var spread := (float(i) - float(count - 1) * 0.5) * 0.34
		var dir := fwd.rotated(Vector3.UP, spread)
		var dist := 1.4 + absf(float(i) - float(count - 1) * 0.5) * 0.45
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = center + dir * dist + Vector3(0.0, 0.55, 0.0)
		mi.rotation_degrees = Vector3(-16.0, atan2(dir.x, dir.z) * 57.3, spread * 24.0)
		mi.scale = Vector3(1.0, 0.1, 1.0)
		parent.add_child(mi)
		out_list.append({"kind": "pillar", "node": mi, "t": 0.0, "dur": 0.52, "target": 1.35})


static func spawn_occult_seal(
	parent: Node3D,
	out_list: Array[Dictionary],
	center: Vector3,
	color: Color,
	radius: float = 2.6,
	vfx_pool: VfxPool = null
) -> void:
	if vfx_pool != null:
		vfx_pool.spawn_ring(out_list, center + Vector3(0.0, 0.10, 0.0), color, radius * 1.15, 0.50, 5.2)
		vfx_pool.spawn_ring(out_list, center + Vector3(0.0, 0.32, 0.0), color.lightened(0.28), radius * 0.65, 0.42, 6.0)
	else:
		spawn_ring(parent, out_list, center + Vector3(0.0, 0.10, 0.0), color, radius * 1.15, 0.50, 5.2)
		spawn_ring(parent, out_list, center + Vector3(0.0, 0.32, 0.0), color.lightened(0.28), radius * 0.65, 0.42, 6.0)
	spawn_line_beam(
		parent, out_list, center + Vector3(0.0, 0.05, 0.0), center + Vector3(0.0, 3.45, 0.0), color, radius * 0.24, 0.48
	)
	if GameState.reduce_flash_enabled:
		return
	if vfx_pool != null:
		vfx_pool.spawn_flash(out_list, center + Vector3(0.0, 1.1, 0.0), color, 7.0, radius * 3.0, 0.24)
	else:
		var flash := OmniLight3D.new()
		flash.position = center + Vector3(0.0, 1.1, 0.0)
		flash.light_color = color
		var start_energy := 7.0
		flash.light_energy = start_energy
		flash.omni_range = radius * 3.0
		flash.shadow_enabled = false
		parent.add_child(flash)
		out_list.append({"kind": "flash", "node": flash, "t": 0.0, "dur": 0.24, "base_energy": start_energy})


static func spawn_debris_chunks(
	parent: Node,
	origin: Vector3,
	color: Color,
	count: int,
	z_bias: float = 0.0,
	lifetime: float = 4.5,
	spread_xy: float = 0.4
) -> void:
	var mat := CharacterModelBuilder.make_pbr_mat(color, 0.82, 0.05, false)
	var mesh := get_unit_box()
	for i in range(count):
		var rb := RigidBody3D.new()
		rb.mass = 2.0
		rb.collision_layer = CollisionLayers.DESTRUCTIBLES
		rb.collision_mask = CollisionLayers.DEBRIS_MASK
		rb.position = (
			origin
			+ Vector3(randf_range(-spread_xy, spread_xy), randf_range(-0.2, 0.45), randf_range(-spread_xy, spread_xy))
		)
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		var sz := Vector3(randf_range(0.28, 0.56), randf_range(0.10, 0.24), randf_range(0.16, 0.36))
		bs.size = sz
		cs.shape = bs
		rb.add_child(cs)
		var mi := MeshInstance3D.new()
		mi.mesh = mesh
		mi.scale = sz
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		rb.add_child(mi)
		parent.add_child(rb)
		rb.apply_central_impulse(
			Vector3(randf_range(-5.8, 5.8), randf_range(4.0, 8.4), randf_range(-5.8, 5.8) + z_bias)
		)
		rb.apply_torque_impulse(Vector3(randf_range(-6.5, 6.5), randf_range(-6.5, 6.5), randf_range(-6.5, 6.5)))
		var tw: Tween = rb.create_tween()
		tw.tween_interval(lifetime)
		tw.tween_callback(rb.queue_free)


static func update_vfx_list(vfx_list: Array[Dictionary], delta: float, vfx_pool: VfxPool = null) -> void:
	for i in range(vfx_list.size() - 1, -1, -1):
		var entry: Dictionary = vfx_list[i]
		var kind := str(entry.get("kind", "spark"))
		var n_var: Variant = entry.get("node")
		var n: Node = n_var if (is_instance_valid(n_var) and n_var is Node) else null
		var is_pooled := bool(entry.get("pooled", false))
		if is_pooled and (n == null or int(n.get_meta("pool_gen", -1)) != int(entry.get("pool_gen", -2))):
			var stale_last := vfx_list.size() - 1
			if i != stale_last:
				vfx_list[i] = vfx_list[stale_last]
			vfx_list.pop_back()
			continue
		var expired := false
		if kind == "spark":
			entry["life"] = float(entry.get("life", 0.0)) - delta
			var vel: Vector3 = entry.get("vel", Vector3.ZERO)
			vel.y -= 16.0 * delta
			entry["vel"] = vel
			var max_life := maxf(0.001, float(entry.get("max_life", 0.44)))
			var life_ratio := clampf(float(entry["life"]) / max_life, 0.0, 1.0)
			if is_instance_valid(n) and n is Node3D:
				(n as Node3D).position += vel * delta
				var sc := lerpf(0.15, 1.0, life_ratio)
				(n as Node3D).scale = Vector3(sc, sc, sc)
				if n is MeshInstance3D:
					var smat := (n as MeshInstance3D).material_override as StandardMaterial3D
					if smat != null:
						var bc: Color = entry.get("base_color", smat.albedo_color)
						smat.albedo_color = Color(bc.r, bc.g, bc.b, life_ratio)
			expired = float(entry["life"]) <= 0.0
		elif kind == "flash":
			entry["t"] = float(entry.get("t", 0.0)) + delta
			var dur := maxf(0.001, float(entry.get("dur", 0.001)))
			var prog := clampf(float(entry["t"]) / dur, 0.0, 1.0)
			if is_instance_valid(n) and n is OmniLight3D:
				if GameState.reduce_flash_enabled:
					(n as OmniLight3D).light_energy = 0.0
				else:
					var base_e := float(entry.get("base_energy", 7.5))
					(n as OmniLight3D).light_energy = lerpf(base_e, 0.0, prog)
			expired = prog >= 1.0
		elif kind == "beam":
			entry["t"] = float(entry.get("t", 0.0)) + delta
			var dur := maxf(0.001, float(entry.get("dur", 0.001)))
			var prog := clampf(float(entry["t"]) / dur, 0.0, 1.0)
			if is_instance_valid(n) and n is Node3D:
				var br := float(entry.get("base_r", 0.14)) * lerpf(1.0, 0.08, prog)
				(n as Node3D).scale = Vector3(br, float(entry.get("base_len", 1.0)), br)
				if n is MeshInstance3D:
					var bmat := (n as MeshInstance3D).material_override as ShaderMaterial
					if bmat != null:
						var bcol: Color = entry.get("base_color", Color.WHITE)
						var fade := clampf(1.0 - prog * prog, 0.0, 1.0)
						var base_i := float(entry.get("base_intensity", 2.2))
						bmat.set_shader_parameter("color", Color(bcol.r, bcol.g, bcol.b, fade))
						bmat.set_shader_parameter("intensity", lerpf(base_i, 0.0, prog))
			expired = prog >= 1.0
		elif kind == "aura":
			entry["t"] = float(entry.get("t", 0.0)) + delta
			var dur := maxf(0.001, float(entry.get("dur", 0.001)))
			var prog := clampf(float(entry["t"]) / dur, 0.0, 1.0)
			if is_instance_valid(n) and n is Node3D:
				var ease_out := 1.0 - pow(1.0 - prog, 2.0)
				var s_a := lerpf(0.85, float(entry.get("target", 1.25)), ease_out)
				(n as Node3D).scale = Vector3(s_a, s_a, s_a)
				if n is MeshInstance3D:
					var amat := (n as MeshInstance3D).material_override as ShaderMaterial
					if amat != null:
						var acol: Color = entry.get("base_color", Color.WHITE)
						var base_ai := float(entry.get("base_intensity", 1.8))
						var afade := clampf(1.0 - prog, 0.0, 1.0)
						amat.set_shader_parameter("color", Color(acol.r, acol.g, acol.b, afade))
						amat.set_shader_parameter("intensity", lerpf(base_ai, 0.0, prog))
			expired = prog >= 1.0
		elif kind == "pillar":
			entry["t"] = float(entry.get("t", 0.0)) + delta
			var dur := maxf(0.001, float(entry.get("dur", 0.001)))
			var prog := clampf(float(entry["t"]) / dur, 0.0, 1.0)
			if is_instance_valid(n) and n is Node3D:
				var sy := sin(prog * PI) * float(entry.get("target", 1.35))
				(n as Node3D).scale = Vector3(1.0, maxf(0.08, sy), 1.0)
			expired = prog >= 1.0
		else:
			entry["t"] = float(entry.get("t", 0.0)) + delta
			var dur := maxf(0.001, float(entry.get("dur", 0.001)))
			var prog := clampf(float(entry["t"]) / dur, 0.0, 1.0)
			if is_instance_valid(n) and n is Node3D:
				var s := lerpf(0.35, float(entry.get("target", 1.0)), prog)
				(n as Node3D).scale = Vector3(s, 0.25 if kind == "slash" else s, s)
				if n is MeshInstance3D:
					var sm := (n as MeshInstance3D).material_override as ShaderMaterial
					if sm != null:
						var sh_kind := str(entry.get("shader_kind", kind))
						var col_base: Color = entry.get("base_color", Color.WHITE)
						if sh_kind == "fresnel":
							var f_int := float(entry.get("base_intensity", 2.4))
							sm.set_shader_parameter("color", Color(col_base.r, col_base.g, col_base.b, 1.0 - prog))
							sm.set_shader_parameter("intensity", lerpf(f_int, 0.0, prog))
						elif sh_kind == "slash":
							sm.set_shader_parameter("progress", prog)
							var s_fade := clampf(1.0 - maxf(0.0, (prog - 0.45) / 0.55), 0.0, 1.0)
							sm.set_shader_parameter("color", Color(col_base.r, col_base.g, col_base.b, s_fade))
						else:
							sm.set_shader_parameter("progress", prog)
							var r_fade := clampf(1.0 - prog * 0.65, 0.0, 1.0)
							sm.set_shader_parameter("color", Color(col_base.r, col_base.g, col_base.b, r_fade))
			expired = prog >= 1.0
		if expired:
			if is_pooled:
				if is_instance_valid(n):
					if vfx_pool != null:
						vfx_pool.release_node(n)
					elif n is Node3D:
						(n as Node3D).visible = false
			elif is_instance_valid(n):
				n.queue_free()
			var last_idx := vfx_list.size() - 1
			if i != last_idx:
				vfx_list[i] = vfx_list[last_idx]
			vfx_list.pop_back()
