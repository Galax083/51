class_name VfxFactory
extends RefCounted

## Factory statica condivisa per mesh primitive VFX (scintille, ring, slash, raggi, proiettili, detriti).
## Elimina le allocazioni di Mesh ad ogni colpo/esplosione e deduplica gli helper tra Hub, Prologo e Torneo.

const SHADER_PATHS_BY_KEY: Dictionary = {
	"slash_arc": "res://assets/library/vfx/vfx_slash_arc.gdshader",
	"energy_beam": "res://assets/library/vfx/vfx_energy_beam.gdshader",
	"shockwave_ring": "res://assets/library/vfx/vfx_shockwave_ring.gdshader",
	"fresnel_aura": "res://assets/library/vfx/vfx_fresnel_aura.gdshader",
}
const VFX_STYLE_PRESETS: Dictionary = {
	"impact_ring": {"ring_width": 0.14, "thickness": 0.35, "speed": 3.0, "intensity": 2.0, "power": 3.0},
	"shockwave_ring": {"ring_width": 0.16, "thickness": 0.38, "speed": 3.2, "intensity": 2.2, "power": 2.8},
	"heavy_shockwave": {"ring_width": 0.22, "thickness": 0.48, "speed": 2.4, "intensity": 2.5, "power": 2.4},
	"kinetic_ring": {"ring_width": 0.12, "thickness": 0.32, "speed": 4.2, "intensity": 2.2, "power": 3.2},
	"slash_arc": {"ring_width": 0.14, "thickness": 0.36, "speed": 3.6, "intensity": 2.1, "power": 3.0},
	"chainsaw_slash": {"ring_width": 0.18, "thickness": 0.46, "speed": 4.8, "intensity": 2.4, "power": 2.6},
	"chainsaw_sparks": {"ring_width": 0.20, "thickness": 0.44, "speed": 4.6, "intensity": 2.3, "power": 2.6},
	"bone_slash": {"ring_width": 0.15, "thickness": 0.40, "speed": 3.4, "intensity": 2.1, "power": 3.2},
	"bone_pillars": {"ring_width": 0.20, "thickness": 0.42, "speed": 2.6, "intensity": 2.3, "power": 2.8},
	"occult_slash": {"ring_width": 0.15, "thickness": 0.42, "speed": 2.8, "intensity": 2.2, "power": 2.5},
	"occult_seal": {"ring_width": 0.18, "thickness": 0.45, "speed": 2.2, "intensity": 2.4, "power": 2.2},
	"plasma_arc": {"ring_width": 0.11, "thickness": 0.30, "speed": 5.0, "intensity": 2.5, "power": 3.4},
	"energy_beam": {"ring_width": 0.12, "thickness": 0.34, "speed": 5.4, "intensity": 2.6, "power": 3.0},
	"fresnel_aura": {"ring_width": 0.14, "thickness": 0.35, "speed": 3.0, "intensity": 1.8, "power": 2.8},
}

static var _spark_box_sm: BoxMesh = null
static var _spark_box_lg: BoxMesh = null
static var _unit_box: BoxMesh = null
static var _ring_torus: TorusMesh = null
static var _ring_plane: PlaneMesh = null
static var _slash_torus: TorusMesh = null
static var _slash_quad: QuadMesh = null
static var _aura_capsule: CapsuleMesh = null
static var _exp_torus: TorusMesh = null
static var _muzzle_sphere: SphereMesh = null
static var _orb_sphere: SphereMesh = null
static var _proj_sphere_sm: SphereMesh = null
static var _proj_sphere_lg: SphereMesh = null
static var _exp_sphere: SphereMesh = null
static var _bolt_capsule: CapsuleMesh = null
static var _unit_cyl: CylinderMesh = null
static var _spike_cone: CylinderMesh = null
static var _shader_cache: Dictionary = {}
static var _beam_mat_cache: Dictionary = {}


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


static func get_ring_plane() -> PlaneMesh:
	if _ring_plane == null:
		_ring_plane = PlaneMesh.new()
		_ring_plane.size = Vector2(2.0, 2.0)
	return _ring_plane


static func get_slash_quad() -> QuadMesh:
	if _slash_quad == null:
		_slash_quad = QuadMesh.new()
		_slash_quad.size = Vector2(2.4, 1.4)
	return _slash_quad


static func get_aura_capsule() -> CapsuleMesh:
	if _aura_capsule == null:
		_aura_capsule = CapsuleMesh.new()
		_aura_capsule.radius = 0.58
		_aura_capsule.height = 1.95
	return _aura_capsule


static func get_combat_shader(shader_key: String) -> Shader:
	if _shader_cache.has(shader_key):
		return _shader_cache[shader_key] as Shader
	var path: String = str(SHADER_PATHS_BY_KEY.get(shader_key, ""))
	if path.is_empty():
		return null
	var sh: Shader = load(path) as Shader
	if sh != null:
		_shader_cache[shader_key] = sh
	return sh


static func get_style_preset(style: String) -> Dictionary:
	if not style.is_empty() and VFX_STYLE_PRESETS.has(style):
		return VFX_STYLE_PRESETS[style] as Dictionary
	return VFX_STYLE_PRESETS["impact_ring"] as Dictionary


static func apply_shader_preset(mat: ShaderMaterial, shader_key: String, color: Color, style: String = "") -> void:
	if mat == null:
		return
	var preset: Dictionary = get_style_preset(style)
	mat.set_shader_parameter("color", color)
	match shader_key:
		"slash_arc":
			mat.set_shader_parameter("progress", 0.0)
			mat.set_shader_parameter("thickness", float(preset.get("thickness", 0.35)))
		"shockwave_ring":
			mat.set_shader_parameter("progress", 0.0)
			mat.set_shader_parameter("ring_width", float(preset.get("ring_width", 0.14)))
		"energy_beam":
			mat.set_shader_parameter("speed", float(preset.get("speed", 3.0)))
			mat.set_shader_parameter("intensity", float(preset.get("intensity", 2.0)))
		"fresnel_aura":
			mat.set_shader_parameter("power", float(preset.get("power", 3.0)))
			var base_i: float = float(preset.get("intensity", 1.6))
			mat.set_shader_parameter("intensity", 0.0 if GameState.reduce_flash_enabled else base_i)


static func make_shader_material(
	shader_key: String, color: Color, style: String = "", unique: bool = true
) -> ShaderMaterial:
	var sh: Shader = get_combat_shader(shader_key)
	if sh == null:
		return null
	if not unique and shader_key == "energy_beam":
		var cache_key: String = "%s:%s:%s" % [shader_key, style, color.to_html(true)]
		if _beam_mat_cache.has(cache_key):
			return _beam_mat_cache[cache_key] as ShaderMaterial
		var cached := ShaderMaterial.new()
		cached.shader = sh
		apply_shader_preset(cached, shader_key, color, style)
		if _beam_mat_cache.size() < 64:
			_beam_mat_cache[cache_key] = cached
		return cached
	var mat := ShaderMaterial.new()
	mat.shader = sh
	apply_shader_preset(mat, shader_key, color, style)
	return mat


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
	var mat := CharacterModelBuilder.make_pbr_mat(color, 0.12, 0.0, false, color, 4.6)
	var mesh := get_spark_box(large)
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
			out_list.append({"kind": "spark", "node": mi, "vel": v, "life": life})
		else:
			out_list.append({"node": mi, "vel": v, "life": life, "gravity": true})


static func spawn_ring(
	parent: Node3D,
	out_list: Array[Dictionary],
	pos: Vector3,
	color: Color,
	target_scale: float,
	dur: float = 0.40,
	emission_energy: float = 4.4,
	style: String = "shockwave_ring"
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var smat: ShaderMaterial = make_shader_material("shockwave_ring", color, style, true)
	if smat != null:
		mi.mesh = get_ring_plane()
		mi.material_override = smat
	else:
		mi.mesh = get_ring_torus()
		mi.material_override = CharacterModelBuilder.make_pbr_mat(color, 0.1, 0.0, false, color, emission_energy)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	mi.scale = Vector3(0.3, 0.3, 0.3)
	parent.add_child(mi)
	out_list.append({"kind": "ring", "node": mi, "t": 0.0, "dur": dur, "target": target_scale})
	return mi


static func spawn_slash_arc(
	parent: Node3D,
	out_list: Array[Dictionary],
	origin: Vector3,
	color: Color,
	target: Vector3,
	style: String = "slash_arc"
) -> void:
	var mi := MeshInstance3D.new()
	var smat: ShaderMaterial = make_shader_material("slash_arc", color, style, true)
	if smat != null:
		mi.mesh = get_slash_quad()
		mi.material_override = smat
	else:
		mi.mesh = get_slash_torus()
		mi.material_override = CharacterModelBuilder.make_pbr_mat(color, 0.08, 0.0, false, color, 4.4)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = origin
	mi.rotation_degrees = Vector3(
		randf_range(-30, 30), atan2(target.x - origin.x, target.z - origin.z) * 57.3, randf_range(-40, 40)
	)
	mi.scale = Vector3(0.65, 0.28, 0.65)
	parent.add_child(mi)
	out_list.append({"kind": "slash", "node": mi, "t": 0.0, "dur": 0.16, "target": 1.35})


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
	sp.material_override = CharacterModelBuilder.make_pbr_mat(color, 0.05, 0.0, false, color, 6.5)
	sp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	sp.position = pos
	parent.add_child(sp)
	out_list.append({"kind": "ring", "node": sp, "t": 0.0, "dur": 0.12, "target": 1.8})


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
	dur: float,
	style: String = "energy_beam"
) -> void:
	var vec := end_pos - origin
	var length := maxf(0.1, vec.length())
	var mi := MeshInstance3D.new()
	mi.mesh = get_unit_cylinder()
	var smat: ShaderMaterial = make_shader_material("energy_beam", color, style, false)
	if smat != null:
		mi.material_override = smat
	else:
		mi.material_override = CharacterModelBuilder.make_pbr_mat(color, 0.06, 0.0, false, color, 6.2)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	mi.global_position = (origin + end_pos) * 0.5
	var up := vec.normalized()
	if absf(up.dot(Vector3.UP)) < 0.99:
		mi.look_at(end_pos, Vector3.UP)
		mi.rotate_object_local(Vector3.RIGHT, PI * 0.5)
	mi.scale = Vector3(radius, length, radius)
	out_list.append(
		{"kind": "beam", "node": mi, "t": 0.0, "dur": dur, "target": 0.05, "base_r": radius, "base_len": length}
	)


static func spawn_fresnel_aura(
	parent: Node3D,
	out_list: Array[Dictionary],
	pos: Vector3,
	color: Color,
	style: String = "fresnel_aura",
	dur: float = 0.34,
	target_scale: float = 1.25
) -> MeshInstance3D:
	if GameState.reduce_flash_enabled:
		return null
	var smat: ShaderMaterial = make_shader_material("fresnel_aura", color, style, true)
	if smat == null:
		return null
	var mi := MeshInstance3D.new()
	mi.mesh = get_aura_capsule()
	mi.material_override = smat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = pos
	mi.scale = Vector3.ONE
	parent.add_child(mi)
	var base_i: float = float(get_style_preset(style).get("intensity", 1.6))
	(
		out_list
		. append(
			{
				"kind": "aura",
				"node": mi,
				"t": 0.0,
				"dur": dur,
				"target": target_scale,
				"base_intensity": base_i,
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
		vfx_pool.spawn_ring(out_list, center + Vector3(0.0, 0.10, 0.0), color, radius * 1.15, 0.50, 5.2, "occult_seal")
		vfx_pool.spawn_ring(
			out_list, center + Vector3(0.0, 0.32, 0.0), color.lightened(0.28), radius * 0.65, 0.42, 6.0, "occult_seal"
		)
		vfx_pool.spawn_line_beam(
			out_list,
			center + Vector3(0.0, 0.05, 0.0),
			center + Vector3(0.0, 3.45, 0.0),
			color,
			radius * 0.24,
			0.48,
			"occult_seal"
		)
	else:
		spawn_ring(parent, out_list, center + Vector3(0.0, 0.10, 0.0), color, radius * 1.15, 0.50, 5.2, "occult_seal")
		spawn_ring(
			parent,
			out_list,
			center + Vector3(0.0, 0.32, 0.0),
			color.lightened(0.28),
			radius * 0.65,
			0.42,
			6.0,
			"occult_seal"
		)
		spawn_line_beam(
			parent,
			out_list,
			center + Vector3(0.0, 0.05, 0.0),
			center + Vector3(0.0, 3.45, 0.0),
			color,
			radius * 0.24,
			0.48,
			"occult_seal"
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
			if is_instance_valid(n) and n is Node3D:
				(n as Node3D).position += vel * delta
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
			expired = prog >= 1.0
		elif kind == "pillar":
			entry["t"] = float(entry.get("t", 0.0)) + delta
			var dur := maxf(0.001, float(entry.get("dur", 0.001)))
			var prog := clampf(float(entry["t"]) / dur, 0.0, 1.0)
			if is_instance_valid(n) and n is Node3D:
				var sy := sin(prog * PI) * float(entry.get("target", 1.35))
				(n as Node3D).scale = Vector3(1.0, maxf(0.08, sy), 1.0)
			expired = prog >= 1.0
		elif kind == "aura":
			entry["t"] = float(entry.get("t", 0.0)) + delta
			var dur := maxf(0.001, float(entry.get("dur", 0.001)))
			var prog := clampf(float(entry["t"]) / dur, 0.0, 1.0)
			if is_instance_valid(n) and n is Node3D:
				var s := lerpf(1.0, float(entry.get("target", 1.25)), prog)
				(n as Node3D).scale = Vector3(s, s, s)
				if n is MeshInstance3D:
					var smat := (n as MeshInstance3D).material_override as ShaderMaterial
					if smat != null:
						var base_i := float(entry.get("base_intensity", 1.6))
						var eff_i := 0.0 if GameState.reduce_flash_enabled else lerpf(base_i, 0.0, prog)
						smat.set_shader_parameter("intensity", eff_i)
			expired = prog >= 1.0
		else:
			entry["t"] = float(entry.get("t", 0.0)) + delta
			var dur := maxf(0.001, float(entry.get("dur", 0.001)))
			var prog := clampf(float(entry["t"]) / dur, 0.0, 1.0)
			if is_instance_valid(n) and n is Node3D:
				var s := lerpf(0.35, float(entry.get("target", 1.0)), prog)
				(n as Node3D).scale = Vector3(s, 0.25 if kind == "slash" else s, s)
				if (kind == "slash" or kind == "ring") and n is MeshInstance3D:
					var smat := (n as MeshInstance3D).material_override as ShaderMaterial
					if smat != null:
						smat.set_shader_parameter("progress", prog)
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
