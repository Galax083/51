class_name ArenaBuilder
extends RefCounted

## Costruttore PBR Forward+ v1.7 — Batch A (5 Arene Beta Ufficiali):
##   01. parcheggio_slug      — Parcheggio Slug (esterna notturna, tettoia, serra)
##   02. waiting_room         — Waiting Room (radura notturna, panchina, faretto)
##   05. sala_attesa          — Sala d'Attesa (chevron, tende cremisi, torre ascensore)
##   06. owl_cave_arena       — Owl Cave: Arena (ring runico + modulo gabbia toggleabile)
##   07. monastero_shadowslug — Antico Monastero ShadowSlug ~Sala Addestramento
## Architettura a 3 strati: ArenaFloor/ArenaWalls + GreyboxArchitecture (CSGBox3D) + DressingProps.
## Tutti i materiali/prefab provengono da res://assets/library/ (e shaders/chevron_floor.gdshader).

const DEFAULT_ARENA_ID := "owl_cave_arena"

static var _tinted_mat_cache: Dictionary = {}
static var _wind_mat_cache: Dictionary = {}
static var _unit_box_mesh: BoxMesh = null


static func _get_unit_box_mesh() -> BoxMesh:
	if _unit_box_mesh == null:
		_unit_box_mesh = BoxMesh.new()
		_unit_box_mesh.size = Vector3.ONE
	return _unit_box_mesh


static func _add_dressing_box(
	parent: Node3D,
	node_name: String,
	size: Vector3,
	mat: Material,
	pos: Vector3,
	rot_deg: Vector3 = Vector3.ZERO,
	cast_shadows: bool = false
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = node_name
	mi.mesh = _get_unit_box_mesh()
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.scale = size
	mi.cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	parent.add_child(mi)
	return mi


static func _disable_shadows_recursive(node: Node) -> void:
	if node is LibraryPrefab:
		(node as LibraryPrefab).cast_shadows = false
	if node is GeometryInstance3D:
		(node as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for ch: Node in node.get_children():
		_disable_shadows_recursive(ch)


static func _add_mesh(
	parent: Node3D,
	mesh: Mesh,
	mat: Material,
	pos: Vector3,
	rot_deg: Vector3 = Vector3.ZERO,
	node_name: String = "",
	cast_shadows: bool = false
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	if not node_name.is_empty():
		mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	parent.add_child(mi)
	return mi


static func _add_csg_box(
	parent: Node3D,
	node_name: String,
	size: Vector3,
	mat: Material,
	pos: Vector3,
	rot_deg: Vector3 = Vector3.ZERO,
	use_col: bool = false
) -> CSGBox3D:
	var csg := CSGBox3D.new()
	csg.name = node_name
	csg.size = size
	csg.material = mat
	csg.position = pos
	csg.rotation_degrees = rot_deg
	csg.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	csg.use_collision = use_col
	if use_col:
		csg.collision_layer = CollisionLayers.WORLD
		csg.collision_mask = 0
	parent.add_child(csg)
	return csg


static func _add_floor_disc(
	parent: Node3D, radius: float, mat: Material, sides: int = 32, height: float = 0.6
) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = "ArenaFloor"
	body.collision_layer = CollisionLayers.WORLD
	body.collision_mask = 0
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius + 0.55
	cm.height = height
	cm.radial_segments = sides
	_add_mesh(body, cm, mat, Vector3(0.0, -height * 0.5, 0.0), Vector3.ZERO, "FloorMesh")
	var col := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = radius
	cs.height = height
	col.shape = cs
	col.position = Vector3(0.0, -height * 0.5, 0.0)
	body.add_child(col)
	parent.add_child(body)
	return body


static func _add_arena_walls(parent: Node3D, radius: float, height: float = 8.0, segments: int = 16) -> StaticBody3D:
	var walls := StaticBody3D.new()
	walls.name = "ArenaWalls"
	walls.collision_layer = CollisionLayers.ARENA_WALL
	walls.collision_mask = 0
	var wall_thick := 0.8
	var seg_len := 2.0 * (radius + wall_thick * 0.5) * tan(PI / float(segments)) + 0.15
	var center_r := radius + wall_thick * 0.5
	for i in range(segments):
		var ang := float(i) * TAU / float(segments)
		var col := CollisionShape3D.new()
		col.name = "Wall_%d" % i
		var bs := BoxShape3D.new()
		bs.size = Vector3(wall_thick, height, seg_len)
		col.shape = bs
		col.position = Vector3(cos(ang) * center_r, height * 0.5 - 0.5, sin(ang) * center_r)
		col.rotation.y = -ang
		walls.add_child(col)
	parent.add_child(walls)
	return walls


static func _add_rect_arena_walls(parent: Node3D, half_w: float, half_d: float, height: float = 8.0) -> StaticBody3D:
	var walls := StaticBody3D.new()
	walls.name = "ArenaWalls"
	walls.collision_layer = CollisionLayers.ARENA_WALL
	walls.collision_mask = 0
	var wall_thick: float = 0.8
	var cy: float = height * 0.5 - 0.5
	var specs: Array[Dictionary] = [
		{
			"name": "Wall_North",
			"size": Vector3(half_w * 2.0 + wall_thick * 2.0, height, wall_thick),
			"pos": Vector3(0.0, cy, -(half_d + wall_thick * 0.5))
		},
		{
			"name": "Wall_South",
			"size": Vector3(half_w * 2.0 + wall_thick * 2.0, height, wall_thick),
			"pos": Vector3(0.0, cy, half_d + wall_thick * 0.5)
		},
		{
			"name": "Wall_West",
			"size": Vector3(wall_thick, height, half_d * 2.0 + wall_thick * 2.0),
			"pos": Vector3(-(half_w + wall_thick * 0.5), cy, 0.0)
		},
		{
			"name": "Wall_East",
			"size": Vector3(wall_thick, height, half_d * 2.0 + wall_thick * 2.0),
			"pos": Vector3(half_w + wall_thick * 0.5, cy, 0.0)
		},
	]
	for spec in specs:
		var col := CollisionShape3D.new()
		col.name = str(spec["name"])
		var bs := BoxShape3D.new()
		bs.size = spec["size"] as Vector3
		col.shape = bs
		col.position = spec["pos"] as Vector3
		walls.add_child(col)
	parent.add_child(walls)
	return walls


static func _add_3dforge_prop(
	parent: Node3D, prop_name: String, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, scale_vec: Vector3 = Vector3.ONE
) -> Node3D:
	var p: Node3D = CharacterModelBuilder.instantiate_prop(prop_name, scale_vec)
	p.position = pos
	p.rotation_degrees = rot_deg
	_disable_shadows_recursive(p)
	parent.add_child(p)
	return p


static func _make_tinted_library_mat(
	family: String,
	tint: Color,
	roughness_override: float = -1.0,
	emission_col: Color = Color.BLACK,
	emission_energy: float = 0.0
) -> StandardMaterial3D:
	var cache_key := (
		"%s|%s|%.2f|%s|%.2f"
		% [family, tint.to_html(true), roughness_override, emission_col.to_html(true), emission_energy]
	)
	if _tinted_mat_cache.has(cache_key):
		return _tinted_mat_cache[cache_key] as StandardMaterial3D
	var base := MaterialLibrary.get_material(family)
	var mat: StandardMaterial3D
	if base != null:
		mat = base.duplicate() as StandardMaterial3D
	else:
		mat = StandardMaterial3D.new()
	mat.albedo_color = tint
	if roughness_override >= 0.0:
		mat.roughness = roughness_override
	if emission_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = emission_col
		mat.emission_energy_multiplier = emission_energy
	_tinted_mat_cache[cache_key] = mat
	return mat


static func _add_prefab(
	parent: Node3D, prefab_id: String, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, scale_vec: Vector3 = Vector3.ONE
) -> Node3D:
	var p := MaterialLibrary.instantiate_prefab(prefab_id, scale_vec)
	p.position = pos
	p.rotation_degrees = rot_deg
	_disable_shadows_recursive(p)
	parent.add_child(p)
	return p


static func _add_embers(
	parent: Node3D,
	color: Color,
	amount: int = 75,
	box_extents: Vector3 = Vector3(10.5, 1.8, 8.5),
	pos: Vector3 = Vector3(0.0, 1.5, -2.5)
) -> void:
	var fx := GPUParticles3D.new()
	fx.name = "AmbientParticles"
	fx.amount = amount
	fx.lifetime = 3.8
	fx.position = pos
	fx.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = box_extents
	pm.direction = Vector3(0.06, 1.0, 0.0)
	pm.spread = 28.0
	pm.initial_velocity_min = 0.35
	pm.initial_velocity_max = 1.25
	pm.gravity = Vector3(0.0, 0.18, 0.0)
	var grad := Gradient.new()
	grad.offsets = PackedFloat32Array([0.0, 0.22, 0.72, 1.0])
	grad.colors = PackedColorArray(
		[
			Color(1.0, 1.0, 1.0, 0.0),
			Color(1.0, 1.0, 1.0, 1.0),
			Color(1.0, 0.88, 0.72, 0.8),
			Color(1.0, 0.72, 0.5, 0.0),
		]
	)
	var ramp := GradientTexture1D.new()
	ramp.gradient = grad
	pm.color_ramp = ramp
	var a_curve := Curve.new()
	a_curve.add_point(Vector2(0.0, 0.0))
	a_curve.add_point(Vector2(0.20, 0.92))
	a_curve.add_point(Vector2(0.70, 0.78))
	a_curve.add_point(Vector2(1.0, 0.0))
	var a_tex := CurveTexture.new()
	a_tex.curve = a_curve
	pm.alpha_curve = a_tex
	var s_curve := Curve.new()
	s_curve.add_point(Vector2(0.0, 0.25))
	s_curve.add_point(Vector2(0.32, 1.0))
	s_curve.add_point(Vector2(1.0, 0.15))
	var s_tex := CurveTexture.new()
	s_tex.curve = s_curve
	pm.scale_curve = s_tex
	fx.process_material = pm
	var speck := QuadMesh.new()
	speck.size = Vector2(0.11, 0.11)
	var mat := StandardMaterial3D.new()
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.blend_mode = BaseMaterial3D.BLEND_MODE_ADD
	mat.vertex_color_use_as_albedo = true
	mat.albedo_color = color
	mat.albedo_texture = VfxFactory.get_soft_particle_texture()
	speck.material = mat
	fx.draw_pass_1 = speck
	parent.add_child(fx)


static func _make_wind_material(albedo: Color, strength: float = 0.16, speed: float = 1.6) -> ShaderMaterial:
	var cache_key := "%s|%.3f|%.3f" % [albedo.to_html(true), strength, speed]
	if _wind_mat_cache.has(cache_key):
		return _wind_mat_cache[cache_key] as ShaderMaterial
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/wind_foliage.gdshader")
	mat.set_shader_parameter("albedo_color", albedo)
	mat.set_shader_parameter("wind_strength", strength)
	mat.set_shader_parameter("wind_speed", speed)
	_wind_mat_cache[cache_key] = mat
	return mat


static func _add_ground_fog_plane(
	parent: Node3D, radius: float, color: Color, opacity: float = 0.22, y_pos: float = 0.35
) -> MeshInstance3D:
	var pm := PlaneMesh.new()
	pm.size = Vector2(radius * 2.2, radius * 2.2)
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/ground_fog_drift.gdshader")
	mat.set_shader_parameter("fog_color", color)
	mat.set_shader_parameter("opacity", opacity)
	mat.set_shader_parameter("drift_speed", 0.055)
	var mi := MeshInstance3D.new()
	mi.name = "GroundFogDrift"
	mi.mesh = pm
	mi.material_override = mat
	mi.position = Vector3(0.0, y_pos, -1.5)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


static func _add_multimesh_scatter(
	parent: Node3D,
	node_name: String,
	mesh: Mesh,
	mat: Material,
	transforms: Array[Transform3D],
	colors: Array[Color] = [],
	cast_shadows: bool = false
) -> MultiMeshInstance3D:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = not colors.is_empty()
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i])
		if i < colors.size():
			mm.set_instance_color(i, colors[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.name = node_name
	mmi.multimesh = mm
	mmi.material_override = mat
	mmi.cast_shadow = (
		GeometryInstance3D.SHADOW_CASTING_SETTING_ON if cast_shadows else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	)
	parent.add_child(mmi)
	return mmi


static func _add_arena_physics_prop(
	parent: Node3D, kind: String, pos: Vector3, scale_val: float = 0.85
) -> InteractivePhysicsProp:
	var prop := InteractivePhysicsProp.new()
	prop.name = "ArenaProp_%s" % kind
	prop.setup(kind, pos, scale_val, true)
	parent.add_child(prop)
	return prop


static func _build_owl_cage_module(parent: Node3D, radius: float = 9.45, height: float = 5.6, sides: int = 8) -> Node3D:
	var cage := Node3D.new()
	cage.name = "OwlCageModule"
	var iron := MaterialLibrary.get_material("rusted_iron")
	var beam_dark := _make_tinted_library_mat("rusted_iron", Color("#6a645e"), 0.58)
	var post_xforms: Array[Transform3D] = []
	var rail_bar_xforms: Array[Transform3D] = []
	# MultiMesh batching: 88 CSGBox3D -> 2 draw calls; ArenaWalls handles physics.
	for i in range(sides):
		var ang := float(i) * TAU / float(sides) + PI / float(sides)
		var px := cos(ang) * radius
		var pz := sin(ang) * radius
		var post_b := Basis().rotated(Vector3.UP, -ang).scaled(Vector3(0.24, height, 0.24))
		post_xforms.append(Transform3D(post_b, Vector3(px, height * 0.5, pz)))

		var next_ang := float((i + 1) % sides) * TAU / float(sides) + PI / float(sides)
		var nx := cos(next_ang) * radius
		var nz := sin(next_ang) * radius
		var mid := Vector3((px + nx) * 0.5, 0.0, (pz + nz) * 0.5)
		var span := Vector2(nx - px, nz - pz).length()
		var seg_rot_rad := -atan2(nz - pz, nx - px)
		var seg_rot_basis := Basis().rotated(Vector3.UP, seg_rot_rad)

		for rail_y in [0.95, 2.75, 4.65, height - 0.1]:
			rail_bar_xforms.append(
				Transform3D(seg_rot_basis.scaled(Vector3(span, 0.12, 0.12)), Vector3(mid.x, rail_y, mid.z))
			)

		var bar_count := 7
		for b in range(1, bar_count):
			var t := float(b) / float(bar_count)
			var bx := lerpf(px, nx, t)
			var bz := lerpf(pz, nz, t)
			rail_bar_xforms.append(
				Transform3D(seg_rot_basis.scaled(Vector3(0.045, height - 0.2, 0.045)), Vector3(bx, height * 0.5, bz))
			)

	_add_multimesh_scatter(cage, "CagePostsMM", _get_unit_box_mesh(), beam_dark, post_xforms, [], false)
	_add_multimesh_scatter(cage, "CageRailsBarsMM", _get_unit_box_mesh(), iron, rail_bar_xforms, [], false)
	parent.add_child(cage)
	return cage


static func set_owl_cage_enabled(arena_root: Node3D, enabled: bool) -> bool:
	if arena_root == null:
		return false
	var cage := arena_root.find_child("OwlCageModule", true, false) as Node3D
	if cage == null:
		return false
	cage.visible = enabled
	return true


static func build_arena(arena_id: String, options: Dictionary = {}) -> Dictionary:
	var resolved_id := arena_id if RenderPipeline2026.ARENA_RENDER_PROFILES.has(arena_id) else DEFAULT_ARENA_ID
	var root := Node3D.new()
	root.name = "Arena_" + resolved_id
	var greybox := Node3D.new()
	greybox.name = "GreyboxArchitecture"
	root.add_child(greybox)
	var dressing := Node3D.new()
	dressing.name = "DressingProps"
	root.add_child(dressing)

	var bounds: float = 9.2
	var bounds_rect: Vector2 = Vector2.ZERO
	var canopy_ceiling_zone: Dictionary = {}
	var cage_enabled: bool = bool(options.get("cage_enabled", false))
	var profile: Dictionary = RenderPipeline2026.get_arena_profile(resolved_id)
	var env: Environment

	match resolved_id:
		"parcheggio_slug":
			bounds = 7.5
			bounds_rect = Vector2(7.5, 5.0)
			canopy_ceiling_zone = {"min_x": -7.5, "max_x": -4.2, "min_z": -5.0, "max_z": 5.0, "ceiling_y": 3.45}
			env = (
				RenderPipeline2026
				. create_environment(
					{
						"use_sky": true,
						"sky_top": profile["sky_top"],
						"sky_horizon": profile["sky_horizon"],
						"ambient_energy": profile["ambient_energy"],
						"fog_color": profile["fog_color"],
						"fog_density": profile["fog_density"],
						"gi_mode": profile["gi_mode"],
						"tonemap": profile["tonemap"],
					}
				)
			)
			var asphalt := MaterialLibrary.get_material("asphalt")
			var concrete := MaterialLibrary.get_material("concrete")
			var stone := MaterialLibrary.get_material("stone")
			var iron := MaterialLibrary.get_material("rusted_iron")
			var veg := MaterialLibrary.get_material("vegetation")
			var stripe_mat := _make_tinted_library_mat("concrete", Color("#d8d1be"), 0.88)
			var blue_door_mat := _make_tinted_library_mat("rusted_iron", Color("#3c7eb8"), 0.58)
			var cactus_mat := _make_tinted_library_mat("vegetation", Color("#4f7842"), 0.82)
			var pothole_mat := _make_tinted_library_mat("asphalt", Color("#232528"), 0.96)
			var win_glow := CharacterModelBuilder.make_pbr_mat(
				Color("#ffd28a"), 0.12, 0.0, false, Color("#ffa638"), 4.6
			)
			var roof_mat := _make_tinted_library_mat("rusted_iron", Color("#5c4a3d"), 0.72)

			_add_floor_disc(root, 12.6, asphalt, 32)
			# Painted parking bay border lines (batched MultiMesh, non-colliding)
			var line_xforms: Array[Transform3D] = [
				Transform3D(Basis().scaled(Vector3(11.4, 0.03, 0.24)), Vector3(0.0, 0.015, -4.8)),
				Transform3D(Basis().scaled(Vector3(0.24, 0.03, 9.6)), Vector3(-5.7, 0.015, 0.0)),
				Transform3D(Basis().scaled(Vector3(0.24, 0.03, 9.6)), Vector3(5.7, 0.015, 0.0)),
			]
			_add_multimesh_scatter(dressing, "ParkLinesMM", _get_unit_box_mesh(), stripe_mat, line_xforms, [], false)
			_add_csg_box(greybox, "ParkEdgeStones", Vector3(4.8, 0.08, 0.9), stone, Vector3(3.4, 0.03, -4.6))

			# Purely visual pothole decal on asphalt (zero collision)
			var pothole_mesh := CylinderMesh.new()
			pothole_mesh.top_radius = 1.05
			pothole_mesh.bottom_radius = 1.15
			pothole_mesh.height = 0.02
			pothole_mesh.radial_segments = 16
			var pothole_mi := _add_mesh(
				dressing, pothole_mesh, pothole_mat, Vector3(1.8, 0.012, 1.35), Vector3.ZERO, "GroundPotholeDecal"
			)
			pothole_mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

			# Left corrugated metal canopy shed (3.45m clearance over x in [-7.5, -4.2], z in [-5.0, 5.0]) + BlueMetalDoor
			_add_csg_box(
				greybox,
				"LeftStoneWall",
				Vector3(1.0, 3.9, 11.4),
				concrete,
				Vector3(-8.0, 1.95, 0.0),
				Vector3.ZERO,
				false
			)
			_add_csg_box(
				greybox,
				"BlueMetalDoor",
				Vector3(0.14, 2.85, 2.55),
				blue_door_mat,
				Vector3(-7.48, 1.425, -0.4),
				Vector3.ZERO,
				false
			)
			_add_csg_box(
				greybox, "CanopyRoof", Vector3(3.35, 0.20, 10.0), iron, Vector3(-5.85, 3.55, 0.0), Vector3.ZERO, false
			)
			_add_csg_box(
				greybox,
				"CanopyPost_A",
				Vector3(0.24, 3.45, 0.24),
				iron,
				Vector3(-7.35, 1.725, -4.85),
				Vector3.ZERO,
				false
			)
			_add_csg_box(
				greybox,
				"CanopyPost_B",
				Vector3(0.24, 3.45, 0.24),
				iron,
				Vector3(-7.35, 1.725, 4.85),
				Vector3.ZERO,
				false
			)
			_add_csg_box(
				greybox,
				"HoistArm",
				Vector3(2.8, 0.18, 0.18),
				iron,
				Vector3(-5.95, 3.32, -3.1),
				Vector3(0.0, -14.0, 8.0),
				false
			)

			# Right fenced Slug greenhouse garden bed, metal hoops & prickly pear cacti
			_add_csg_box(
				greybox, "GardenBed", Vector3(7.0, 0.35, 11.5), veg, Vector3(13.2, 0.17, -4.8), Vector3.ZERO, false
			)
			_add_csg_box(
				greybox,
				"GardenFenceBack",
				Vector3(0.18, 1.5, 11.2),
				iron,
				Vector3(10.8, 0.75, -5.0),
				Vector3.ZERO,
				false
			)
			var gh_xforms: Array[Transform3D] = []
			for hoop_z in [-9.0, -6.5, -4.0, -1.5]:
				gh_xforms.append(Transform3D(Basis().scaled(Vector3(4.6, 0.08, 0.08)), Vector3(13.1, 2.15, hoop_z)))
				gh_xforms.append(Transform3D(Basis().scaled(Vector3(0.08, 2.1, 0.08)), Vector3(10.85, 1.05, hoop_z)))
				gh_xforms.append(Transform3D(Basis().scaled(Vector3(0.08, 2.1, 0.08)), Vector3(15.35, 1.05, hoop_z)))
			_add_multimesh_scatter(dressing, "GreenhouseFrameMM", _get_unit_box_mesh(), iron, gh_xforms, [], false)
			var crop_xforms: Array[Transform3D] = []
			for row_i in range(4):
				crop_xforms.append(
					Transform3D(
						Basis().scaled(Vector3(0.75, 1.05, 8.2)), Vector3(11.6 + float(row_i) * 1.15, 0.72, -4.8)
					)
				)
			_add_multimesh_scatter(dressing, "CropRowsMM", _get_unit_box_mesh(), veg, crop_xforms, [], false)
			var cactus_xforms: Array[Transform3D] = []
			for cz_i in [-7.2, -3.8, -0.4]:
				var s_ang: float = deg_to_rad(12.0 * signf(cz_i + 3.0))
				cactus_xforms.append(
					Transform3D(
						Basis.from_euler(Vector3(0.0, s_ang, deg_to_rad(-6.0))).scaled(Vector3(0.42, 1.15, 0.22)),
						Vector3(10.2, 0.58, cz_i)
					)
				)
				cactus_xforms.append(
					Transform3D(
						Basis.from_euler(Vector3(0.0, deg_to_rad(18.0), deg_to_rad(22.0))).scaled(
							Vector3(0.48, 0.56, 0.18)
						),
						Vector3(9.85, 1.18, cz_i + 0.12)
					)
				)
				cactus_xforms.append(
					Transform3D(
						Basis.from_euler(Vector3(0.0, deg_to_rad(-14.0), deg_to_rad(-18.0))).scaled(
							Vector3(0.46, 0.54, 0.18)
						),
						Vector3(10.52, 1.32, cz_i - 0.08)
					)
				)
			_add_multimesh_scatter(
				dressing, "PricklyPearsMM", _get_unit_box_mesh(), cactus_mat, cactus_xforms, [], false
			)

			# Distant Italian house with warm glowing windows on -Z right side
			_add_csg_box(
				greybox,
				"HouseBody",
				Vector3(11.0, 5.4, 7.0),
				concrete,
				Vector3(8.5, 2.7, -21.0),
				Vector3(0.0, -14.0, 0.0),
				false
			)
			_add_csg_box(
				greybox,
				"HouseRoof",
				Vector3(12.2, 1.4, 8.0),
				roof_mat,
				Vector3(8.5, 6.0, -21.0),
				Vector3(0.0, -14.0, 0.0),
				false
			)
			var win_xforms: Array[Transform3D] = []
			var win_rot: Basis = Basis().rotated(Vector3.UP, deg_to_rad(-14.0))
			for wx in [5.5, 7.6, 9.6, 11.4]:
				win_xforms.append(Transform3D(win_rot.scaled(Vector3(1.15, 0.9, 0.14)), Vector3(wx, 3.6, -17.3)))
			win_xforms.append(Transform3D(win_rot.scaled(Vector3(4.2, 0.55, 0.14)), Vector3(7.2, 5.1, -17.6)))
			_add_multimesh_scatter(dressing, "HouseWindowsMM", _get_unit_box_mesh(), win_glow, win_xforms, [], false)
			_add_csg_box(
				greybox,
				"BackLowWall",
				Vector3(26.0, 1.8, 0.9),
				concrete,
				Vector3(-2.0, 0.9, -14.5),
				Vector3.ZERO,
				false
			)

			# Background parked white car beyond low wall + lateral barricades & 3DForge props
			_add_3dforge_prop(
				dressing, "car_white_parked", Vector3(-2.6, 0.0, -16.6), Vector3(0.0, 78.0, 0.0), Vector3.ONE
			)
			_add_3dforge_prop(
				dressing, "pallet_barricade", Vector3(-8.4, 0.0, -0.6), Vector3(0.0, 82.0, 0.0), Vector3.ONE
			)
			_add_3dforge_prop(
				dressing, "pallet_barricade", Vector3(8.5, 0.0, -1.2), Vector3(0.0, -86.0, 0.0), Vector3.ONE
			)
			_add_3dforge_prop(dressing, "blue_drum", Vector3(-7.9, 0.0, 2.2), Vector3.ZERO, Vector3.ONE)
			_add_3dforge_prop(dressing, "green_chair", Vector3(8.0, 0.0, 2.0), Vector3(0.0, -34.0, 0.0), Vector3.ONE)
			_add_3dforge_prop(dressing, "oil_barrel", Vector3(-8.1, 0.0, -3.4), Vector3.ZERO, Vector3.ONE * 0.92)
			_add_3dforge_prop(
				dressing, "wooden_crate", Vector3(8.2, 0.0, -3.6), Vector3(0.0, 14.0, 0.0), Vector3.ONE * 0.85
			)

			_add_prefab(
				dressing, "concrete_ruin", Vector3(-11.2, 0.0, -10.8), Vector3(0.0, 22.0, 0.0), Vector3.ONE * 1.1
			)
			for p in [
				Vector3(-12.5, 0.0, -14.5),
				Vector3(-6.0, 0.0, -16.8),
				Vector3(1.0, 0.0, -18.5),
				Vector3(16.0, 0.0, -13.5)
			]:
				_add_prefab(dressing, "pine_tree", p, Vector3(0.0, p.x * 13.0, 0.0), Vector3.ONE * 1.15)

			var moon_dir := DirectionalLight3D.new()
			moon_dir.name = "MoonKeyLight"
			moon_dir.rotation_degrees = Vector3(-38.0, 24.0, 0.0)
			moon_dir.light_color = Color("#bdd8ff")
			moon_dir.light_energy = 1.65
			moon_dir.shadow_enabled = true
			root.add_child(moon_dir)
			var canopy_lamp := OmniLight3D.new()
			canopy_lamp.name = "CanopyWarmFill"
			canopy_lamp.position = Vector3(-6.0, 3.15, -1.6)
			canopy_lamp.light_color = Color("#ffba6b")
			canopy_lamp.light_energy = 4.4
			canopy_lamp.omni_range = 20.0
			canopy_lamp.shadow_enabled = false
			root.add_child(canopy_lamp)
			var right_barricade_lamp := OmniLight3D.new()
			right_barricade_lamp.name = "RightBarricadeWarmSpot"
			right_barricade_lamp.position = Vector3(9.4, 2.55, -1.4)
			right_barricade_lamp.light_color = Color("#ff9c42")
			right_barricade_lamp.light_energy = 4.0
			right_barricade_lamp.omni_range = 16.0
			right_barricade_lamp.shadow_enabled = false
			root.add_child(right_barricade_lamp)
			_add_ground_fog_plane(root, 12.0, Color("#56667c"), 0.18, 0.28)
			RenderPipeline2026.add_box_occluder(root, "Occ_House", Vector3(10.5, 5.2, 6.0), Vector3(8.5, 2.6, -21.0))
			RenderPipeline2026.add_box_occluder(root, "Occ_LeftWall", Vector3(1.0, 3.6, 11.0), Vector3(-8.0, 1.8, 0.0))
			_add_embers(root, Color("#d4e4ff"), 38)
			_add_embers(root, Color("#ffe3a8"), 18, Vector3(1.8, 0.9, 1.8), Vector3(-5.9, 2.8, -1.5))
			_add_embers(root, Color("#ffd598"), 14, Vector3(1.6, 0.9, 1.6), Vector3(9.1, 2.2, -1.4))

		"waiting_room":
			env = (
				RenderPipeline2026
				. create_environment(
					{
						"use_sky": true,
						"sky_top": profile["sky_top"],
						"sky_horizon": profile["sky_horizon"],
						"ambient_energy": profile["ambient_energy"],
						"fog_color": profile["fog_color"],
						"fog_density": profile["fog_density"],
						"gi_mode": profile["gi_mode"],
						"tonemap": profile["tonemap"],
					}
				)
			)
			var veg := MaterialLibrary.get_material("vegetation")
			var stone := MaterialLibrary.get_material("stone")
			var wood := MaterialLibrary.get_material("wood_monastery")
			var concrete := MaterialLibrary.get_material("concrete")
			var iron := MaterialLibrary.get_material("rusted_iron")
			var brick_tint := _make_tinted_library_mat("concrete", Color("#9a523c"), 0.86)
			var cactus_mat := _make_tinted_library_mat("vegetation", Color("#587a4a"), 0.82)

			_add_floor_disc(root, 12.6, veg, 32)
			# Subtle beaten dirt fighting path across the clearing
			_add_csg_box(
				greybox, "DirtPath", Vector3(14.0, 0.04, 5.6), stone, Vector3(0.0, 0.015, 0.2), Vector3(0.0, -8.0, 0.0)
			)
			# Raised grassy hills behind arena (-Z and flanks, keeping +Z clear)
			_add_csg_box(
				greybox,
				"HillBackLeft",
				Vector3(12.0, 2.4, 6.0),
				veg,
				Vector3(-12.0, 1.1, -13.0),
				Vector3(0.0, 18.0, 0.0)
			)
			_add_csg_box(
				greybox,
				"HillBackRight",
				Vector3(14.0, 3.2, 7.0),
				veg,
				Vector3(12.2, 1.5, -11.5),
				Vector3(0.0, -22.0, 0.0)
			)
			# Distant brick house on far left
			_add_csg_box(
				greybox,
				"DistantBrickHouse",
				Vector3(7.0, 4.8, 5.5),
				brick_tint,
				Vector3(-16.5, 2.4, -14.5),
				Vector3(0.0, 28.0, 0.0)
			)
			_add_csg_box(
				greybox,
				"DistantBrickBase",
				Vector3(7.2, 1.2, 5.7),
				concrete,
				Vector3(-16.5, 0.6, -14.5),
				Vector3(0.0, 28.0, 0.0)
			)
			# Cactus / prickly pear silhouette on left edge
			_add_dressing_box(
				dressing,
				"CactusStem",
				Vector3(0.45, 1.4, 0.28),
				cactus_mat,
				Vector3(-10.8, 0.7, -5.8),
				Vector3(0.0, 15.0, -6.0),
				false
			)
			_add_dressing_box(
				dressing,
				"CactusPadL",
				Vector3(0.55, 0.62, 0.22),
				cactus_mat,
				Vector3(-11.2, 1.35, -5.7),
				Vector3(0.0, 20.0, 18.0),
				false
			)
			_add_dressing_box(
				dressing,
				"CactusPadR",
				Vector3(0.52, 0.60, 0.22),
				cactus_mat,
				Vector3(-10.4, 1.55, -5.9),
				Vector3(0.0, 12.0, -16.0),
				false
			)
			# Wooden pallet & tools near bench
			_add_dressing_box(
				dressing,
				"WoodPallet",
				Vector3(2.2, 0.14, 1.2),
				wood,
				Vector3(-3.8, 0.07, -10.8),
				Vector3(0.0, 14.0, 0.0),
				false
			)
			_add_dressing_box(
				dressing,
				"ShovelA",
				Vector3(0.08, 1.85, 0.08),
				iron,
				Vector3(3.4, 0.92, -10.2),
				Vector3(8.0, 0.0, -6.0),
				false
			)
			_add_dressing_box(
				dressing,
				"ShovelB",
				Vector3(0.08, 1.85, 0.08),
				iron,
				Vector3(4.1, 0.92, -10.0),
				Vector3(-5.0, 0.0, 9.0),
				false
			)

			_add_prefab(dressing, "park_bench", Vector3(0.2, 0.0, -11.0), Vector3(0.0, 4.0, 0.0), Vector3.ONE * 1.15)
			_add_prefab(dressing, "street_lamp", Vector3(-6.2, 0.0, -10.6), Vector3(0.0, -24.0, 0.0), Vector3.ONE)
			CharacterModelBuilder.add_volumetric_cone(root, Vector3(-5.8, 5.1, -9.5), Color("#ffd89b"), 3.6, 5.4, 0.20)
			_add_prefab(
				dressing, "rock_cluster", Vector3(8.6, 0.0, -10.4), Vector3(0.0, -30.0, 0.0), Vector3.ONE * 1.25
			)
			for p in [
				Vector3(-11.0, 0.0, -11.5),
				Vector3(-4.5, 0.0, -14.2),
				Vector3(2.5, 0.0, -15.0),
				Vector3(8.8, 0.0, -13.6),
				Vector3(13.0, 0.0, -9.8),
				Vector3(-13.8, 0.0, -6.5)
			]:
				_add_prefab(dressing, "pine_tree", p, Vector3(0.0, p.x * 17.0, 0.0), Vector3.ONE * 1.15)

			var moon_dir := DirectionalLight3D.new()
			moon_dir.name = "MoonLight"
			moon_dir.rotation_degrees = Vector3(-42.0, -22.0, 0.0)
			moon_dir.light_color = Color("#b8d6ff")
			moon_dir.light_energy = 1.15
			moon_dir.shadow_enabled = true
			root.add_child(moon_dir)
			var spot := OmniLight3D.new()
			spot.name = "WaitingLampLight"
			spot.position = Vector3(-5.6, 4.9, -9.3)
			spot.light_color = Color("#ffcf87")
			spot.light_energy = 7.8
			spot.omni_range = 24.0
			spot.shadow_enabled = false
			root.add_child(spot)
			RenderPipeline2026.add_box_occluder(
				root, "Occ_ClearingBack", Vector3(22.0, 4.2, 1.2), Vector3(0.0, 2.1, -16.5)
			)
			_add_embers(root, Color("#c8ffb8"), 55)

		"sala_attesa":
			bounds = 9.0
			env = (
				RenderPipeline2026
				. create_environment(
					{
						"use_sky": false,
						"bg_color": profile["bg_color"],
						"ambient_color": profile["ambient_color"],
						"ambient_energy": profile["ambient_energy"],
						"fog_color": profile["fog_color"],
						"fog_density": profile["fog_density"],
						"gi_mode": profile["gi_mode"],
						"tonemap": profile["tonemap"],
					}
				)
			)
			var chevron_mat := ShaderMaterial.new()
			chevron_mat.shader = load("res://shaders/chevron_floor.gdshader")
			var stone := MaterialLibrary.get_material("stone")
			var iron := MaterialLibrary.get_material("rusted_iron")
			var curtain_mat := _make_tinted_library_mat("char_fabric", Color("#8e1118"), 0.86)
			var lamp_glow := CharacterModelBuilder.make_pbr_mat(
				Color("#fff0c4"), 0.12, 0.0, false, Color("#ffbe5c"), 5.5
			)
			var eye_glow := CharacterModelBuilder.make_pbr_mat(Color("#ff2222"), 0.1, 0.0, false, Color("#ff1e1e"), 7.0)

			_add_floor_disc(root, 9.6, chevron_mat, 40, 0.65)
			# Floating rocky underside below y=-0.65
			var under := CylinderMesh.new()
			under.top_radius = 9.2
			under.bottom_radius = 3.2
			under.height = 4.5
			under.radial_segments = 16
			_add_mesh(greybox, under, stone, Vector3(0.0, -2.9, 0.0), Vector3.ZERO, "FloatingBase")

			# Crimson curtains arranged in semi-circle along -Z and flanks (keeping +Z camera side open)
			var curtain_specs := [
				{"pos": Vector3(-8.2, 3.6, -2.2), "rot": Vector3(0.0, 74.0, 0.0), "size": Vector3(3.4, 7.2, 0.35)},
				{"pos": Vector3(-6.2, 3.6, -7.2), "rot": Vector3(0.0, 38.0, 0.0), "size": Vector3(4.0, 7.2, 0.35)},
				{"pos": Vector3(-3.4, 3.6, -10.8), "rot": Vector3(0.0, 12.0, 0.0), "size": Vector3(2.8, 7.2, 0.35)},
				{"pos": Vector3(3.4, 3.6, -10.8), "rot": Vector3(0.0, -12.0, 0.0), "size": Vector3(2.8, 7.2, 0.35)},
				{"pos": Vector3(6.2, 3.6, -7.2), "rot": Vector3(0.0, -38.0, 0.0), "size": Vector3(4.0, 7.2, 0.35)},
				{"pos": Vector3(8.2, 3.6, -2.2), "rot": Vector3(0.0, -74.0, 0.0), "size": Vector3(3.4, 7.2, 0.35)},
			]
			for ci in range(curtain_specs.size()):
				var spec: Dictionary = curtain_specs[ci]
				_add_csg_box(
					greybox, "CrimsonCurtain_%d" % ci, spec["size"], curtain_mat, spec["pos"], spec["rot"], false
				)

			# Central stone elevator tower with stairs & iron gate at -Z
			_add_csg_box(
				greybox, "ElevatorTower", Vector3(3.6, 12.5, 2.8), stone, Vector3(0.0, 5.8, -13.4), Vector3.ZERO, false
			)
			_add_csg_box(
				greybox, "ElevatorStep1", Vector3(3.8, 0.35, 1.4), stone, Vector3(0.0, 0.17, -11.4), Vector3.ZERO, false
			)
			_add_csg_box(
				greybox, "ElevatorStep2", Vector3(3.2, 0.35, 0.9), stone, Vector3(0.0, 0.52, -11.8), Vector3.ZERO, false
			)
			_add_csg_box(
				greybox, "ElevatorGate", Vector3(1.9, 3.2, 0.16), iron, Vector3(0.0, 2.1, -11.95), Vector3.ZERO, false
			)
			# Side floating satellite islands in background
			for sx in [-15.5, 15.5]:
				_add_csg_box(
					greybox,
					"SideIsland_%.0f" % sx,
					Vector3(5.2, 1.1, 4.4),
					stone,
					Vector3(sx, 2.4, -10.0),
					Vector3.ZERO,
					false
				)
				_add_dressing_box(
					dressing,
					"SideCurtain_%.0f" % sx,
					Vector3(4.0, 4.6, 0.25),
					curtain_mat,
					Vector3(sx, 5.2, -11.8),
					Vector3.ZERO,
					false
				)
				_add_dressing_box(
					dressing,
					"SideLampShade_%.0f" % sx,
					Vector3(0.55, 0.6, 0.55),
					lamp_glow,
					Vector3(sx - signf(sx) * 1.4, 4.1, -9.0),
					Vector3.ZERO,
					false
				)

			# Two warm floor lamps flanking the elevator approach
			for lx in [-4.4, 4.4]:
				_add_3dforge_prop(dressing, "lodge_floor_lamp", Vector3(lx, 0.0, -6.8), Vector3.ZERO, Vector3.ONE)
				var l_warm := OmniLight3D.new()
				l_warm.position = Vector3(lx, 2.35, -6.5)
				l_warm.light_color = Color("#ffcf80")
				l_warm.light_energy = 4.2
				l_warm.omni_range = 15.0
				l_warm.shadow_enabled = false
				root.add_child(l_warm)
			_add_prefab(dressing, "stone_brazier", Vector3(-2.3, 0.0, -11.0), Vector3.ZERO, Vector3.ONE * 0.85)
			_add_prefab(dressing, "stone_brazier", Vector3(2.3, 0.0, -11.0), Vector3.ZERO, Vector3.ONE * 0.85)

			# Glowing red watcher eyes floating in the fog (batched MultiMesh)
			var eye_xforms: Array[Transform3D] = []
			for eye_pos in [
				Vector3(-9.5, 4.8, -11.5),
				Vector3(-6.2, 6.2, -12.8),
				Vector3(-3.0, 3.8, -14.8),
				Vector3(3.2, 4.2, -14.8),
				Vector3(6.8, 6.0, -12.6),
				Vector3(9.8, 4.6, -11.2),
			]:
				var eye_b := Basis().scaled(Vector3(0.16, 0.09, 0.06))
				eye_xforms.append(Transform3D(eye_b, eye_pos + Vector3(-0.14, 0.0, 0.0)))
				eye_xforms.append(Transform3D(eye_b, eye_pos + Vector3(0.14, 0.0, 0.0)))
			_add_multimesh_scatter(dressing, "WatcherEyesMM", _get_unit_box_mesh(), eye_glow, eye_xforms, [], false)

			var key_top := DirectionalLight3D.new()
			key_top.name = "LodgeKeyLight"
			key_top.rotation_degrees = Vector3(-46.0, 12.0, 0.0)
			key_top.light_color = Color("#ffe5d0")
			key_top.light_energy = 1.45
			key_top.shadow_enabled = true
			root.add_child(key_top)
			var key_fill := OmniLight3D.new()
			key_fill.name = "LodgeFillOmni"
			key_fill.position = Vector3(0.0, 6.2, 2.8)
			key_fill.light_color = Color("#ffe5d0")
			key_fill.light_energy = 2.8
			key_fill.omni_range = 24.0
			key_fill.shadow_enabled = false
			root.add_child(key_fill)
			RenderPipeline2026.add_box_occluder(root, "Occ_Elevator", Vector3(3.4, 10.0, 2.2), Vector3(0.0, 5.0, -13.4))
			_add_embers(root, Color("#d8d8e0"), 60, Vector3(11.0, 2.2, 9.0), Vector3(0.0, 1.0, -3.0))

		"owl_cave_arena":
			env = (
				RenderPipeline2026
				. create_environment(
					{
						"use_sky": false,
						"bg_color": profile["bg_color"],
						"ambient_color": profile["ambient_color"],
						"ambient_energy": profile["ambient_energy"],
						"fog_color": profile["fog_color"],
						"fog_density": profile["fog_density"],
						"gi_mode": profile["gi_mode"],
						"tonemap": profile["tonemap"],
					}
				)
			)
			var stone := MaterialLibrary.get_material("stone")
			var wall_mat := MaterialLibrary.get_material("stone_interior")
			var rune_ring := CharacterModelBuilder.make_pbr_mat(
				Color("#ff8e2b"), 0.14, 0.2, false, Color("#ff8e2b"), 3.2
			)
			var owl_eye := CharacterModelBuilder.make_pbr_mat(Color("#ffe2a3"), 0.1, 0.0, false, Color("#ffb64d"), 6.0)

			_add_floor_disc(root, 10.4, stone, 8)
			# Concentric amber rune rings
			var torus_outer := TorusMesh.new()
			torus_outer.inner_radius = 7.45
			torus_outer.outer_radius = 7.72
			_add_mesh(dressing, torus_outer, rune_ring, Vector3(0.0, 0.03, 0.0), Vector3.ZERO, "OuterRuneRing")
			var torus_inner := TorusMesh.new()
			torus_inner.inner_radius = 3.2
			torus_inner.outer_radius = 3.36
			_add_mesh(dressing, torus_inner, rune_ring, Vector3(0.0, 0.03, 0.0), Vector3.ZERO, "InnerRuneRing")

			# Low carved octagonal curb around the ring outside fighting bounds (batched MultiMesh)
			var curb_xforms: Array[Transform3D] = []
			for i in range(8):
				var ang := float(i) * TAU / 8.0 + PI / 8.0
				var curb_b := Basis().rotated(Vector3.UP, -ang).scaled(Vector3(0.55, 0.72, 7.6))
				curb_xforms.append(Transform3D(curb_b, Vector3(cos(ang) * 10.1, 0.34, sin(ang) * 10.1)))
			_add_multimesh_scatter(dressing, "RingCurbMM", _get_unit_box_mesh(), stone, curb_xforms, [], false)

			# Giant owl statues on pedestals flanking the cave back (batched eyes MultiMesh)
			var owl_eye_xforms: Array[Transform3D] = []
			for sx in [-5.8, 5.8]:
				var rot_y := 24.0 if sx < 0.0 else -24.0
				_add_csg_box(
					greybox,
					"OwlPedestal_%.0f" % sx,
					Vector3(2.8, 0.9, 2.4),
					stone,
					Vector3(sx, 0.45, -10.8),
					Vector3(0.0, rot_y, 0.0),
					false
				)
				var owl := _add_prefab(
					dressing, "owl_statue", Vector3(sx, 0.9, -10.8), Vector3(0.0, rot_y, 0.0), Vector3.ONE * 1.15
				)
				owl.name = "OwlStatue_%s" % ("L" if sx < 0.0 else "R")
				var e_b := Basis().scaled(Vector3(0.18, 0.12, 0.12))
				owl_eye_xforms.append(Transform3D(e_b, Vector3(sx - 0.24, 3.6, -9.9)))
				owl_eye_xforms.append(Transform3D(e_b, Vector3(sx + 0.24, 3.6, -9.9)))
			_add_multimesh_scatter(dressing, "OwlEyeGlowMM", _get_unit_box_mesh(), owl_eye, owl_eye_xforms, [], false)

			# Carved cave pillars & braziers along -Z and flanks
			for tx in [-8.6, 8.6]:
				_add_csg_box(
					greybox,
					"CavePillar_%.0f" % tx,
					Vector3(1.4, 7.5, 1.4),
					stone,
					Vector3(tx, 3.75, -8.8),
					Vector3.ZERO,
					false
				)
				_add_prefab(dressing, "stone_brazier", Vector3(tx * 0.92, 0.0, -6.2), Vector3.ZERO, Vector3.ONE)
				var flame := OmniLight3D.new()
				flame.position = Vector3(tx * 0.92, 2.6, -6.2)
				flame.light_color = Color("#ff8a2e")
				flame.light_energy = 5.4
				flame.omni_range = 18.0
				flame.shadow_enabled = false
				root.add_child(flame)
				CharacterModelBuilder.add_volumetric_cone(
					root, Vector3(tx * 0.92, 4.4, -6.2), Color("#ff9d3b"), 2.4, 5.2, 0.16
				)
			_add_csg_box(
				greybox,
				"CentralStalagmite",
				Vector3(1.6, 9.5, 1.6),
				stone,
				Vector3(0.0, 4.75, -14.2),
				Vector3.ZERO,
				false
			)

			var ring_key := DirectionalLight3D.new()
			ring_key.name = "CaveRingKey"
			ring_key.rotation_degrees = Vector3(-48.0, 18.0, 0.0)
			ring_key.light_color = Color("#ffd09b")
			ring_key.light_energy = 1.55
			ring_key.shadow_enabled = true
			root.add_child(ring_key)
			var ring_fill := OmniLight3D.new()
			ring_fill.name = "CaveRingFill"
			ring_fill.position = Vector3(0.0, 5.8, 4.6)
			ring_fill.light_color = Color("#ffd09b")
			ring_fill.light_energy = 2.4
			ring_fill.omni_range = 24.0
			ring_fill.shadow_enabled = false
			root.add_child(ring_fill)

			var cave_wall := CylinderMesh.new()
			cave_wall.top_radius = 19.5
			cave_wall.bottom_radius = 17.5
			cave_wall.height = 13.5
			_add_mesh(greybox, cave_wall, wall_mat, Vector3(0.0, 6.2, 0.0), Vector3.ZERO, "CaveShell")

			# Modular toggleable metallic cage (Owl Cage / Open)
			var cage := _build_owl_cage_module(root, 9.45, 5.6, 8)
			cage.visible = cage_enabled

			RenderPipeline2026.add_box_occluder(
				root, "Occ_CaveBack", Vector3(26.0, 12.0, 1.4), Vector3(0.0, 6.0, -17.2)
			)
			_add_embers(root, Color("#ff942e"), 85)

		"monastero_shadowslug":
			env = (
				RenderPipeline2026
				. create_environment(
					{
						"use_sky": false,
						"bg_color": profile["bg_color"],
						"ambient_color": profile["ambient_color"],
						"ambient_energy": profile["ambient_energy"],
						"fog_color": profile["fog_color"],
						"fog_density": profile["fog_density"],
						"gi_mode": profile["gi_mode"],
						"tonemap": profile["tonemap"],
					}
				)
			)
			var stone := MaterialLibrary.get_material("stone")
			var wood := MaterialLibrary.get_material("wood_monastery")
			var concrete := MaterialLibrary.get_material("concrete")
			var iron := MaterialLibrary.get_material("rusted_iron")
			var sash_red := _make_tinted_library_mat("char_fabric", Color("#9a2620"), 0.85)
			var bag_mat := _make_tinted_library_mat("char_fabric", Color("#6a5844"), 0.90)
			var lantern_glow := CharacterModelBuilder.make_pbr_mat(
				Color("#ffd898"), 0.14, 0.0, false, Color("#ffaa42"), 4.6
			)

			_add_floor_disc(root, 12.8, stone, 32)
			# Monastery back walls framing the open double doorway to courtyard
			_add_csg_box(
				greybox,
				"BackWallLeft",
				Vector3(11.0, 7.6, 1.1),
				concrete,
				Vector3(-8.4, 3.8, -12.6),
				Vector3.ZERO,
				false
			)
			_add_csg_box(
				greybox,
				"BackWallRight",
				Vector3(11.0, 7.6, 1.1),
				concrete,
				Vector3(8.4, 3.8, -12.6),
				Vector3.ZERO,
				false
			)
			_add_csg_box(
				greybox, "DoorLintel", Vector3(6.8, 2.2, 1.2), wood, Vector3(0.0, 6.5, -12.6), Vector3.ZERO, false
			)
			var door_xforms: Array[Transform3D] = [
				Transform3D(
					Basis().rotated(Vector3.UP, deg_to_rad(26.0)).scaled(Vector3(0.18, 4.8, 1.9)),
					Vector3(-2.6, 2.4, -12.0)
				),
				Transform3D(
					Basis().rotated(Vector3.UP, deg_to_rad(-26.0)).scaled(Vector3(0.18, 4.8, 1.9)),
					Vector3(2.6, 2.4, -12.0)
				),
				Transform3D(Basis().scaled(Vector3(27.0, 0.65, 0.7)), Vector3(0.0, 7.6, -10.8)),
				Transform3D(Basis().scaled(Vector3(27.0, 0.65, 0.7)), Vector3(0.0, 7.6, -5.2)),
			]
			_add_multimesh_scatter(
				dressing, "MonasteryTimberTrimMM", _get_unit_box_mesh(), wood, door_xforms, [], false
			)
			# Distant courtyard pagoda silhouette seen through the open door
			_add_csg_box(
				greybox,
				"CourtyardBackdrop",
				Vector3(14.0, 8.0, 0.8),
				_make_tinted_library_mat("concrete", Color("#b4bcb8"), 0.92),
				Vector3(0.0, 4.0, -22.5),
				Vector3.ZERO,
				false
			)
			var side_wall_xforms: Array[Transform3D] = [
				Transform3D(Basis().scaled(Vector3(1.1, 7.6, 20.0)), Vector3(-13.6, 3.8, -4.0)),
				Transform3D(Basis().scaled(Vector3(1.1, 7.6, 20.0)), Vector3(13.6, 3.8, -4.0)),
			]
			_add_multimesh_scatter(
				dressing, "MonasterySideWallsMM", _get_unit_box_mesh(), concrete, side_wall_xforms, [], false
			)

			# Four timber columns wrapped with red sashes (batched MultiMesh)
			var col_xforms: Array[Transform3D] = []
			var sash_xforms: Array[Transform3D] = []
			for cx in [-8.2, 8.2]:
				for cz in [-10.8, -5.2]:
					col_xforms.append(Transform3D(Basis().scaled(Vector3(0.92, 7.6, 0.92)), Vector3(cx, 3.8, cz)))
					sash_xforms.append(Transform3D(Basis().scaled(Vector3(1.02, 0.8, 1.02)), Vector3(cx, 2.7, cz)))
			_add_multimesh_scatter(dressing, "TimberColsMM", _get_unit_box_mesh(), wood, col_xforms, [], false)
			_add_multimesh_scatter(dressing, "ColSashesMM", _get_unit_box_mesh(), sash_red, sash_xforms, [], false)

			# Guardian statues & incense braziers flanking the open door
			for sx in [-4.5, 4.5]:
				_add_csg_box(
					greybox,
					"GuardianPedestal_%.1f" % sx,
					Vector3(1.8, 0.85, 1.8),
					stone,
					Vector3(sx, 0.42, -10.6),
					Vector3.ZERO,
					false
				)
				_add_prefab(
					dressing,
					"owl_statue",
					Vector3(sx, 0.85, -10.6),
					Vector3(0.0, 12.0 if sx < 0.0 else -12.0, 0.0),
					Vector3.ONE * 0.95
				)
				_add_prefab(dressing, "stone_brazier", Vector3(sx * 0.62, 0.0, -10.4), Vector3.ZERO, Vector3.ONE * 0.82)

			# Hanging training bags (batched MultiMesh)
			var bag_xforms: Array[Transform3D] = []
			var chain_xforms: Array[Transform3D] = []
			for bx in [-6.8, 6.8]:
				bag_xforms.append(Transform3D(Basis().scaled(Vector3(0.62, 1.75, 0.62)), Vector3(bx, 2.85, -10.4)))
				chain_xforms.append(Transform3D(Basis().scaled(Vector3(0.08, 3.0, 0.08)), Vector3(bx, 5.2, -10.4)))
			_add_multimesh_scatter(dressing, "PunchBagsMM", _get_unit_box_mesh(), bag_mat, bag_xforms, [], false)
			_add_multimesh_scatter(dressing, "PunchBagChainsMM", _get_unit_box_mesh(), iron, chain_xforms, [], false)

			# Wooden Wing Chun dummy (Mook Yan Jong) on the right side
			_add_3dforge_prop(
				dressing, "mook_yan_jong", Vector3(10.8, 0.0, -3.2), Vector3(0.0, -90.0, 0.0), Vector3.ONE
			)

			# Weapon racks along left & right walls (batched poles MultiMesh)
			var rack_xforms: Array[Transform3D] = []
			var rack_pole_xforms: Array[Transform3D] = []
			for rx in [-12.2, 12.2]:
				rack_xforms.append(Transform3D(Basis().scaled(Vector3(0.45, 1.2, 4.2)), Vector3(rx, 0.6, -6.5)))
				for wi in range(4):
					rack_pole_xforms.append(
						Transform3D(
							Basis().scaled(Vector3(0.07, 2.25, 0.07)), Vector3(rx, 1.35, -8.0 + float(wi) * 1.0)
						)
					)
			_add_multimesh_scatter(dressing, "WeaponRacksMM", _get_unit_box_mesh(), wood, rack_xforms, [], false)
			_add_multimesh_scatter(dressing, "RackPolesMM", _get_unit_box_mesh(), iron, rack_pole_xforms, [], false)

			# Front stone lanterns flanking the foreground (batched MultiMesh)
			var lbase_xforms: Array[Transform3D] = []
			var lglow_xforms: Array[Transform3D] = []
			for lx in [-9.8, 9.8]:
				lbase_xforms.append(Transform3D(Basis().scaled(Vector3(0.55, 1.6, 0.55)), Vector3(lx, 0.8, 1.2)))
				lglow_xforms.append(Transform3D(Basis().scaled(Vector3(0.38, 0.36, 0.38)), Vector3(lx, 1.75, 1.2)))
			_add_multimesh_scatter(dressing, "LanternBasesMM", _get_unit_box_mesh(), stone, lbase_xforms, [], false)
			_add_multimesh_scatter(
				dressing, "LanternGlowsMM", _get_unit_box_mesh(), lantern_glow, lglow_xforms, [], false
			)

			# Daylight shafts from high side windows & open door
			var door_sun := DirectionalLight3D.new()
			door_sun.name = "MonasterySunLight"
			door_sun.rotation_degrees = Vector3(-34.0, 16.0, 0.0)
			door_sun.light_color = Color("#ffdfb5")
			door_sun.light_energy = 1.9
			door_sun.shadow_enabled = true
			root.add_child(door_sun)
			CharacterModelBuilder.add_volumetric_cone(root, Vector3(0.0, 4.6, -9.8), Color("#ffecd0"), 3.2, 6.2, 0.14)
			var warm_hall := OmniLight3D.new()
			warm_hall.name = "MonasteryHallFill"
			warm_hall.position = Vector3(0.0, 5.2, 2.6)
			warm_hall.light_color = Color("#ffcb8c")
			warm_hall.light_energy = 3.8
			warm_hall.omni_range = 24.0
			warm_hall.shadow_enabled = false
			root.add_child(warm_hall)
			RenderPipeline2026.add_box_occluder(
				root, "Occ_MonasteryBackL", Vector3(10.5, 7.2, 1.0), Vector3(-8.4, 3.6, -12.6)
			)
			RenderPipeline2026.add_box_occluder(
				root, "Occ_MonasteryBackR", Vector3(10.5, 7.2, 1.0), Vector3(8.4, 3.6, -12.6)
			)
			_add_embers(root, Color("#ffdca6"), 40, Vector3(10.0, 2.0, 8.0), Vector3(0.0, 1.6, -3.5))

		"sparkwood_esterna":
			env = (
				RenderPipeline2026
				. create_environment(
					{
						"use_sky": true,
						"sky_top": profile["sky_top"],
						"sky_horizon": profile["sky_horizon"],
						"ambient_energy": profile["ambient_energy"],
						"fog_color": profile["fog_color"],
						"fog_density": profile["fog_density"],
						"gi_mode": profile["gi_mode"],
						"tonemap": profile["tonemap"],
					}
				)
			)
			var dirt := MaterialLibrary.get_material("stone")
			var veg := MaterialLibrary.get_material("vegetation")
			var wood := MaterialLibrary.get_material("wood_monastery")
			var iron := MaterialLibrary.get_material("rusted_iron")
			var sign_red := CharacterModelBuilder.make_pbr_mat(Color("#d92a2a"), 0.5, 0.0, false)
			var sign_white := CharacterModelBuilder.make_pbr_mat(Color("#f0f0f0"), 0.5, 0.0, false)

			_add_floor_disc(root, 12.6, dirt, 32)
			_add_csg_box(
				greybox, "OuterTurfBack", Vector3(26.0, 0.14, 7.5), veg, Vector3(0.0, 0.02, -13.2), Vector3.ZERO, false
			)
			# Pointed wooden fence posts & wires around rear semicircle (-Z and flanks)
			for i in range(9):
				var ang := PI + float(i) * (PI / 8.0)
				var px := cos(ang) * 10.6
				var pz := sin(ang) * 10.6
				_add_csg_box(
					greybox,
					"FencePost_%d" % i,
					Vector3(0.32, 2.25, 0.32),
					wood,
					Vector3(px, 1.12, pz),
					Vector3.ZERO,
					false
				)
				if i == 1 or i == 5:
					_add_dressing_box(
						dressing,
						"NoEntrySign_%d" % i,
						Vector3(0.62, 0.62, 0.06),
						sign_white,
						Vector3(px, 1.55, pz + 0.2),
						Vector3.ZERO,
						false
					)
					_add_dressing_box(
						dressing,
						"NoEntryBar_%d" % i,
						Vector3(0.46, 0.12, 0.07),
						sign_red,
						Vector3(px, 1.55, pz + 0.22),
						Vector3.ZERO,
						false
					)
				if i < 8:
					var ang_n := PI + float(i + 1) * (PI / 8.0)
					var mx := (px + cos(ang_n) * 10.6) * 0.5
					var mz := (pz + sin(ang_n) * 10.6) * 0.5
					var rot_y := -rad_to_deg(atan2(sin(ang_n) * 10.6 - pz, cos(ang_n) * 10.6 - px))
					_add_csg_box(
						greybox,
						"FenceWire_%d" % i,
						Vector3(4.15, 0.05, 0.05),
						iron,
						Vector3(mx, 1.35, mz),
						Vector3(0.0, rot_y, 0.0),
						false
					)

			# Big gnarled tree backdrop
			_add_csg_box(
				greybox,
				"HeroTreeTrunk",
				Vector3(1.5, 8.2, 1.5),
				wood,
				Vector3(1.2, 4.1, -13.8),
				Vector3(0.0, 12.0, -4.0),
				false
			)
			var canopy_mesh := BoxMesh.new()
			canopy_mesh.size = Vector3(1.8, 1.25, 1.8)
			var canopy_xforms: Array[Transform3D] = []
			var canopy_cols: Array[Color] = []
			for ci in range(18):
				var ca := float(ci) * 1.15
				var cr := 1.4 + float(ci % 4) * 1.05
				var pos := Vector3(1.2 + cos(ca) * cr, 6.2 + float(ci % 3) * 1.4, -13.4 + sin(ca) * (cr * 0.7))
				var b := Basis().rotated(Vector3.UP, ca).scaled(Vector3(1.2 + float(ci % 2) * 0.3, 0.9, 1.2))
				canopy_xforms.append(Transform3D(b, pos))
				canopy_cols.append(Color("#7c9c64").lerp(Color("#4c6e44"), float(ci % 5) / 4.0))
			_add_multimesh_scatter(
				dressing,
				"HeroCanopyMM",
				canopy_mesh,
				_make_wind_material(Color.WHITE, 0.22, 1.35),
				canopy_xforms,
				canopy_cols,
				false
			)

			# GPU-driven swaying reeds & tall grass MultiMesh
			var reed_mesh := BoxMesh.new()
			reed_mesh.size = Vector3(0.14, 1.85, 0.14)
			var reed_xforms: Array[Transform3D] = []
			var reed_cols: Array[Color] = []
			for ri in range(48):
				var ra := PI * 0.9 + float(ri) * (PI * 1.2 / 47.0)
				var rr := 11.1 + fmod(float(ri) * 1.37, 2.8)
				var rpos := Vector3(cos(ra) * rr, 0.85, sin(ra) * rr)
				var rb := Basis().rotated(Vector3.UP, float(ri) * 0.7).scaled(
					Vector3(1.0, 0.7 + fmod(float(ri) * 0.23, 0.8), 1.0)
				)
				reed_xforms.append(Transform3D(rb, rpos))
				reed_cols.append(Color("#6b8c4e").lerp(Color("#a89a56"), fmod(float(ri) * 0.31, 1.0)))
			_add_multimesh_scatter(
				dressing,
				"FoliageReedsMM",
				reed_mesh,
				_make_wind_material(Color.WHITE, 0.26, 1.9),
				reed_xforms,
				reed_cols,
				false
			)

			_add_prefab(dressing, "park_bench", Vector3(2.8, 0.0, -10.8), Vector3(0.0, -10.0, 0.0), Vector3.ONE)
			_add_prefab(dressing, "stone_brazier", Vector3(-6.2, 0.0, -9.8), Vector3.ZERO, Vector3.ONE * 0.85)
			_add_prefab(dressing, "stone_brazier", Vector3(6.8, 0.0, -9.6), Vector3.ZERO, Vector3.ONE * 0.85)
			for p in [
				Vector3(-12.5, 0.0, -11.5),
				Vector3(-7.5, 0.0, -14.8),
				Vector3(9.0, 0.0, -13.6),
				Vector3(13.5, 0.0, -9.8)
			]:
				_add_prefab(dressing, "pine_tree", p, Vector3(0.0, p.x * 11.0, 0.0), Vector3.ONE * 1.15)

			_add_arena_physics_prop(root, "explosive_barrel", Vector3(-6.8, 0.05, -2.8), 0.82)
			_add_arena_physics_prop(root, "crate", Vector3(6.6, 0.05, -3.2), 0.82)
			_add_arena_physics_prop(root, "crate", Vector3(-5.8, 0.05, 4.4), 0.78)
			_add_ground_fog_plane(root, 12.5, Color("#6a7d96"), 0.20, 0.32)

			var moon_dir := DirectionalLight3D.new()
			moon_dir.name = "SparkwoodMoonLight"
			moon_dir.rotation_degrees = Vector3(-36.0, -28.0, 0.0)
			moon_dir.light_color = Color("#bdd8ff")
			moon_dir.light_energy = 1.75
			moon_dir.shadow_enabled = true
			root.add_child(moon_dir)
			var torch_fill := OmniLight3D.new()
			torch_fill.position = Vector3(-6.0, 2.5, -9.6)
			torch_fill.light_color = Color("#ffa44a")
			torch_fill.light_energy = 4.2
			torch_fill.omni_range = 16.0
			torch_fill.shadow_enabled = false
			root.add_child(torch_fill)
			RenderPipeline2026.add_box_occluder(
				root, "Occ_SparkwoodBack", Vector3(22.0, 4.5, 1.2), Vector3(0.0, 2.25, -16.2)
			)
			_add_embers(root, Color("#d8f0ff"), 55)

		"silence_forest":
			env = (
				RenderPipeline2026
				. create_environment(
					{
						"use_sky": true,
						"sky_top": profile["sky_top"],
						"sky_horizon": profile["sky_horizon"],
						"ambient_energy": profile["ambient_energy"],
						"fog_color": profile["fog_color"],
						"fog_density": profile["fog_density"],
						"gi_mode": profile["gi_mode"],
						"tonemap": profile["tonemap"],
					}
				)
			)
			var veg := MaterialLibrary.get_material("vegetation")
			var stone := MaterialLibrary.get_material("stone")
			var wood := MaterialLibrary.get_material("wood_monastery")
			var birch_mat := _make_tinted_library_mat("wood_monastery", Color("#d2ccc0"), 0.88)
			var blue_flame_mat := CharacterModelBuilder.make_pbr_mat(
				Color("#5ce1ff"), 0.08, 0.0, false, Color("#2da8ff"), 6.5
			)

			_add_floor_disc(root, 12.6, veg, 32)
			_add_csg_box(greybox, "ForestPath", Vector3(11.0, 0.04, 6.2), stone, Vector3(0.0, 0.015, 0.4))
			# Monumental ancient tree trunk & flanking stone totems
			_add_csg_box(
				greybox,
				"AncientTreeTrunk",
				Vector3(2.8, 10.5, 2.6),
				wood,
				Vector3(0.0, 5.25, -13.2),
				Vector3.ZERO,
				false
			)
			_add_csg_box(
				greybox,
				"AncientRootL",
				Vector3(3.4, 0.85, 1.1),
				wood,
				Vector3(-2.4, 0.35, -12.0),
				Vector3(0.0, 24.0, -12.0),
				false
			)
			_add_csg_box(
				greybox,
				"AncientRootR",
				Vector3(3.4, 0.85, 1.1),
				wood,
				Vector3(2.4, 0.35, -12.0),
				Vector3(0.0, -24.0, -12.0),
				false
			)
			for tx in [-4.4, 4.4]:
				_add_3dforge_prop(
					dressing,
					"totem_pillar",
					Vector3(tx, 0.0, -10.8),
					Vector3(0.0, 14.0 if tx < 0.0 else -14.0, 0.0),
					Vector3.ONE
				)
				_add_prefab(
					dressing,
					"rock_cluster",
					Vector3(tx * 1.9, 0.0, -9.8),
					Vector3(0.0, tx * 8.0, 0.0),
					Vector3.ONE * 1.1
				)

			# Four blue-flame braziers
			for bp in [
				Vector3(-6.2, 0.0, -7.8), Vector3(6.2, 0.0, -7.8), Vector3(-9.4, 0.0, -2.6), Vector3(9.4, 0.0, -2.6)
			]:
				_add_prefab(dressing, "stone_brazier", bp, Vector3.ZERO, Vector3.ONE * 0.88)
				_add_dressing_box(
					dressing,
					"BlueFlameCore",
					Vector3(0.32, 0.52, 0.32),
					blue_flame_mat,
					bp + Vector3(0.0, 1.25, 0.0),
					Vector3.ZERO,
					false
				)
				CharacterModelBuilder.add_volumetric_cone(
					root, bp + Vector3(0.0, 2.6, 0.0), Color("#3ea8ff"), 1.6, 3.8, 0.16
				)
			var blue_light := OmniLight3D.new()
			blue_light.position = Vector3(0.0, 3.8, -7.2)
			blue_light.light_color = Color("#48b4ff")
			blue_light.light_energy = 5.0
			blue_light.omni_range = 20.0
			blue_light.shadow_enabled = false
			root.add_child(blue_light)

			# MultiMesh birch trunks, swaying ferns & rocks
			var birch_mesh := CylinderMesh.new()
			birch_mesh.top_radius = 0.24
			birch_mesh.bottom_radius = 0.34
			birch_mesh.height = 10.0
			birch_mesh.radial_segments = 8
			var birch_xforms: Array[Transform3D] = []
			for bi in range(28):
				var ba := PI * 0.88 + float(bi) * (PI * 1.24 / 27.0)
				var br := 12.2 + fmod(float(bi) * 2.13, 6.0)
				birch_xforms.append(Transform3D(Basis(), Vector3(cos(ba) * br, 4.8, sin(ba) * br)))
			_add_multimesh_scatter(dressing, "ForestBirchMM", birch_mesh, birch_mat, birch_xforms, [], true)

			var fern_mesh := BoxMesh.new()
			fern_mesh.size = Vector3(0.68, 0.72, 0.18)
			var fern_xforms: Array[Transform3D] = []
			var fern_cols: Array[Color] = []
			for fi in range(42):
				var fa := PI * 0.85 + float(fi) * (PI * 1.3 / 41.0)
				var fr := 9.8 + fmod(float(fi) * 1.19, 3.8)
				var fb := Basis().rotated(Vector3.UP, float(fi) * 1.4).scaled(
					Vector3(1.0, 0.65 + fmod(float(fi) * 0.19, 0.75), 1.0)
				)
				fern_xforms.append(Transform3D(fb, Vector3(cos(fa) * fr, 0.32, sin(fa) * fr)))
				fern_cols.append(Color("#4f7a44").lerp(Color("#7aa458"), fmod(float(fi) * 0.29, 1.0)))
			_add_multimesh_scatter(
				dressing,
				"ForestFernsMM",
				fern_mesh,
				_make_wind_material(Color.WHITE, 0.20, 1.5),
				fern_xforms,
				fern_cols,
				false
			)

			var rock_mesh := BoxMesh.new()
			rock_mesh.size = Vector3(0.85, 0.52, 0.75)
			var rock_xforms: Array[Transform3D] = []
			for ri in range(24):
				var ra := PI * 0.9 + float(ri) * (PI * 1.2 / 23.0)
				var rr := 10.2 + fmod(float(ri) * 1.63, 4.2)
				var rb := Basis().rotated(Vector3.UP, float(ri) * 0.9).scaled(
					Vector3(0.6 + fmod(float(ri) * 0.21, 0.8), 0.7, 0.7)
				)
				rock_xforms.append(Transform3D(rb, Vector3(cos(ra) * rr, 0.2, sin(ra) * rr)))
			_add_multimesh_scatter(dressing, "ForestRocksMM", rock_mesh, stone, rock_xforms, [], false)

			_add_arena_physics_prop(root, "crate", Vector3(-6.4, 0.05, -2.4), 0.8)
			_add_arena_physics_prop(root, "crate", Vector3(6.4, 0.05, -2.8), 0.8)
			_add_ground_fog_plane(root, 13.0, Color("#5a8aa0"), 0.26, 0.36)

			var moon_dir := DirectionalLight3D.new()
			moon_dir.name = "ForestMoonLight"
			moon_dir.rotation_degrees = Vector3(-40.0, 18.0, 0.0)
			moon_dir.light_color = Color("#a8d4ff")
			moon_dir.light_energy = 1.45
			moon_dir.shadow_enabled = true
			root.add_child(moon_dir)
			RenderPipeline2026.add_box_occluder(
				root, "Occ_ForestBack", Vector3(24.0, 5.0, 1.4), Vector3(0.0, 2.5, -16.8)
			)
			_add_embers(root, Color("#62d4ff"), 65)

		"ny_piazza_centrale":
			env = (
				RenderPipeline2026
				. create_environment(
					{
						"use_sky": true,
						"sky_top": profile["sky_top"],
						"sky_horizon": profile["sky_horizon"],
						"ambient_energy": profile["ambient_energy"],
						"fog_color": profile["fog_color"],
						"fog_density": profile["fog_density"],
						"gi_mode": profile["gi_mode"],
						"tonemap": profile["tonemap"],
					}
				)
			)
			var stone := MaterialLibrary.get_material("stone")
			var marble := MaterialLibrary.get_material("marble")
			var concrete := MaterialLibrary.get_material("concrete")
			var iron := MaterialLibrary.get_material("rusted_iron")
			var terracotta := _make_tinted_library_mat("concrete", Color("#9e6c64"), 0.86)
			var win_glow := CharacterModelBuilder.make_pbr_mat(
				Color("#ffd898"), 0.12, 0.0, false, Color("#ffaa42"), 4.2
			)

			_add_floor_disc(root, 13.2, stone, 32)
			# Central emblem medallion
			var emblem := CylinderMesh.new()
			emblem.top_radius = 2.6
			emblem.bottom_radius = 2.6
			emblem.height = 0.04
			_add_mesh(dressing, emblem, marble, Vector3(0.0, 0.02, 0.0), Vector3.ZERO, "PiazzaEmblem")

			# Terracotta amphitheater steps & side stairs on -Z
			for si in range(3):
				_add_csg_box(
					greybox,
					"PiazzaStep_%d" % si,
					Vector3(18.0, 0.55, 1.6),
					terracotta,
					Vector3(0.0, 0.28 + float(si) * 0.55, -11.4 - float(si) * 1.4),
					Vector3.ZERO,
					false
				)
			for sx in [-10.8, 10.8]:
				_add_csg_box(
					greybox,
					"RailPost_%.1f" % sx,
					Vector3(0.2, 1.1, 4.4),
					iron,
					Vector3(sx, 1.2, -12.6),
					Vector3.ZERO,
					false
				)
			# Background Italian town buildings
			for bdef in [
				{"pos": Vector3(-11.0, 4.6, -20.0), "size": Vector3(8.5, 9.2, 5.5)},
				{"pos": Vector3(0.0, 3.6, -21.5), "size": Vector3(10.5, 7.2, 5.0)},
				{"pos": Vector3(11.5, 5.0, -20.0), "size": Vector3(8.2, 10.0, 5.5)},
			]:
				_add_csg_box(greybox, "TownBuilding", bdef["size"], concrete, bdef["pos"], Vector3.ZERO, false)
				_add_dressing_box(
					dressing,
					"BuildingWindow",
					Vector3(1.1, 1.3, 0.14),
					win_glow,
					bdef["pos"] + Vector3(0.0, 0.6, 2.8),
					Vector3.ZERO,
					false
				)

			for lx in [-8.4, 8.4]:
				_add_prefab(
					dressing,
					"street_lamp",
					Vector3(lx, 0.0, -9.8),
					Vector3(0.0, 0.0 if lx < 0.0 else 180.0, 0.0),
					Vector3.ONE
				)

			# MultiMesh planters foliage & urban stone debris
			var shrub_mesh := BoxMesh.new()
			shrub_mesh.size = Vector3(0.9, 0.78, 0.9)
			var sh_xforms: Array[Transform3D] = []
			var sh_cols: Array[Color] = []
			for i in range(24):
				var side := -1.0 if i < 12 else 1.0
				var zoff := -10.0 + float(i % 12) * 0.95
				sh_xforms.append(
					Transform3D(
						Basis().rotated(Vector3.UP, float(i) * 0.6),
						Vector3(side * (11.8 + fmod(float(i) * 0.4, 1.2)), 0.42, zoff)
					)
				)
				sh_cols.append(Color("#3e6438").lerp(Color("#628848"), fmod(float(i) * 0.27, 1.0)))
			_add_multimesh_scatter(
				dressing,
				"PiazzaFoliageMM",
				shrub_mesh,
				_make_wind_material(Color.WHITE, 0.12, 1.4),
				sh_xforms,
				sh_cols,
				false
			)

			var deb_mesh := BoxMesh.new()
			deb_mesh.size = Vector3(0.32, 0.18, 0.28)
			var deb_xforms: Array[Transform3D] = []
			for di in range(20):
				var da := float(di) * TAU / 20.0
				deb_xforms.append(
					Transform3D(Basis().rotated(Vector3.UP, da), Vector3(cos(da) * 9.8, 0.09, sin(da) * 9.8))
				)
			_add_multimesh_scatter(dressing, "PiazzaDebrisMM", deb_mesh, concrete, deb_xforms, [], false)

			_add_arena_physics_prop(root, "barricade", Vector3(-6.4, 0.05, -5.2), 0.72)
			_add_arena_physics_prop(root, "crate", Vector3(6.6, 0.05, -4.6), 0.82)
			_add_arena_physics_prop(root, "crate", Vector3(-6.2, 0.05, 4.2), 0.78)

			var moon_dir := DirectionalLight3D.new()
			moon_dir.name = "PiazzaMoonLight"
			moon_dir.rotation_degrees = Vector3(-40.0, 22.0, 0.0)
			moon_dir.light_color = Color("#bdd4ff")
			moon_dir.light_energy = 1.45
			moon_dir.shadow_enabled = true
			root.add_child(moon_dir)
			var lamp_key := OmniLight3D.new()
			lamp_key.name = "PiazzaLampLight"
			lamp_key.position = Vector3(-7.4, 4.9, -9.2)
			lamp_key.light_color = Color("#ffd598")
			lamp_key.light_energy = 6.2
			lamp_key.omni_range = 24.0
			lamp_key.shadow_enabled = false
			root.add_child(lamp_key)
			RenderPipeline2026.add_box_occluder(
				root, "Occ_PiazzaTown", Vector3(24.0, 7.0, 2.0), Vector3(0.0, 3.5, -18.5)
			)
			_add_embers(root, Color("#ffe4b0"), 35)

		"ny_cimitero":
			env = (
				RenderPipeline2026
				. create_environment(
					{
						"use_sky": true,
						"sky_top": profile["sky_top"],
						"sky_horizon": profile["sky_horizon"],
						"ambient_energy": profile["ambient_energy"],
						"fog_color": profile["fog_color"],
						"fog_density": profile["fog_density"],
						"gi_mode": profile["gi_mode"],
						"tonemap": profile["tonemap"],
					}
				)
			)
			var stone := MaterialLibrary.get_material("stone")
			var concrete := MaterialLibrary.get_material("concrete")
			var iron := MaterialLibrary.get_material("rusted_iron")
			var ochre_wall := _make_tinted_library_mat("concrete", Color("#b8934a"), 0.88)
			var roof_tile := _make_tinted_library_mat("rusted_iron", Color("#6a3f2d"), 0.78)
			var bulb_glow := CharacterModelBuilder.make_pbr_mat(
				Color("#fff2c2"), 0.1, 0.0, false, Color("#ffd36e"), 6.5
			)

			_add_floor_disc(root, 12.8, stone, 32)
			# Ochre cemetery perimeter walls framing central wrought-iron gate
			_add_csg_box(
				greybox,
				"CemeteryWallL",
				Vector3(11.5, 3.4, 0.9),
				ochre_wall,
				Vector3(-7.6, 1.7, -11.4),
				Vector3.ZERO,
				false
			)
			_add_csg_box(
				greybox,
				"CemeteryWallR",
				Vector3(11.5, 3.4, 0.9),
				ochre_wall,
				Vector3(7.6, 1.7, -11.4),
				Vector3.ZERO,
				false
			)
			_add_csg_box(
				greybox,
				"WallCapL",
				Vector3(11.8, 0.45, 1.25),
				roof_tile,
				Vector3(-7.6, 3.55, -11.4),
				Vector3.ZERO,
				false
			)
			_add_csg_box(
				greybox,
				"WallCapR",
				Vector3(11.8, 0.45, 1.25),
				roof_tile,
				Vector3(7.6, 3.55, -11.4),
				Vector3.ZERO,
				false
			)
			_add_csg_box(
				greybox,
				"GatePillarL",
				Vector3(0.95, 4.1, 0.95),
				stone,
				Vector3(-1.85, 2.05, -11.4),
				Vector3.ZERO,
				false
			)
			_add_csg_box(
				greybox, "GatePillarR", Vector3(0.95, 4.1, 0.95), stone, Vector3(1.85, 2.05, -11.4), Vector3.ZERO, false
			)
			_add_csg_box(
				greybox,
				"GateDoorL",
				Vector3(1.5, 3.2, 0.12),
				iron,
				Vector3(-1.1, 1.6, -11.0),
				Vector3(0.0, 28.0, 0.0),
				false
			)
			_add_csg_box(
				greybox,
				"GateDoorR",
				Vector3(1.5, 3.2, 0.12),
				iron,
				Vector3(1.1, 1.6, -10.8),
				Vector3(0.0, -48.0, 0.0),
				false
			)
			# High cemetery floodlight pole & chapel silhouette
			_add_csg_box(
				greybox, "FloodPole", Vector3(0.24, 9.8, 0.24), iron, Vector3(2.4, 4.9, -14.8), Vector3.ZERO, false
			)
			_add_dressing_box(
				dressing,
				"FloodHead",
				Vector3(1.2, 0.35, 0.55),
				bulb_glow,
				Vector3(2.4, 9.6, -14.6),
				Vector3.ZERO,
				false
			)
			CharacterModelBuilder.add_volumetric_cone(root, Vector3(2.4, 7.6, -13.4), Color("#ffe4a8"), 5.8, 9.5, 0.15)
			_add_csg_box(
				greybox, "ChapelBody", Vector3(5.6, 5.2, 5.2), concrete, Vector3(9.8, 2.6, -18.5), Vector3.ZERO, false
			)

			# Landmark gravestone monoliths (3DForge)
			_add_3dforge_prop(
				dressing, "gravestone_monolith", Vector3(-3.8, 0.0, -9.8), Vector3(0.0, 12.0, 0.0), Vector3.ONE
			)
			_add_3dforge_prop(
				dressing, "gravestone_monolith", Vector3(3.8, 0.0, -9.8), Vector3(0.0, -12.0, 0.0), Vector3.ONE
			)

			# MultiMesh gravestones beyond the gate & swaying cypress trees
			var grave_mesh := BoxMesh.new()
			grave_mesh.size = Vector3(0.68, 1.25, 0.24)
			var grave_xforms: Array[Transform3D] = []
			for gi in range(32):
				var gx := -10.5 + float(gi % 8) * 3.0
				var gz := -13.6 - float(gi / 8) * 2.2
				grave_xforms.append(
					Transform3D(Basis().rotated(Vector3.UP, fmod(float(gi) * 0.21, 0.35) - 0.17), Vector3(gx, 0.62, gz))
				)
			_add_multimesh_scatter(dressing, "GravestonesMM", grave_mesh, stone, grave_xforms, [], false)

			var cypress_mesh := CylinderMesh.new()
			cypress_mesh.top_radius = 0.22
			cypress_mesh.bottom_radius = 1.05
			cypress_mesh.height = 6.8
			cypress_mesh.radial_segments = 8
			var cypress_xforms: Array[Transform3D] = []
			var cypress_cols: Array[Color] = []
			for ci in range(18):
				var cx := -14.0 + float(ci) * 1.65
				var cz := -15.5 - fmod(float(ci) * 1.3, 4.5)
				cypress_xforms.append(Transform3D(Basis(), Vector3(cx, 3.4, cz)))
				cypress_cols.append(Color("#2d472c").lerp(Color("#446238"), fmod(float(ci) * 0.37, 1.0)))
			_add_multimesh_scatter(
				dressing,
				"CypressTreesMM",
				cypress_mesh,
				_make_wind_material(Color.WHITE, 0.18, 1.45),
				cypress_xforms,
				cypress_cols,
				true
			)

			_add_arena_physics_prop(root, "crate", Vector3(-6.4, 0.05, -3.4), 0.8)
			_add_arena_physics_prop(root, "crate", Vector3(6.6, 0.05, -3.0), 0.8)
			_add_ground_fog_plane(root, 12.8, Color("#7d8694"), 0.22, 0.34)

			var moon_dir := DirectionalLight3D.new()
			moon_dir.name = "CemeteryMoonLight"
			moon_dir.rotation_degrees = Vector3(-38.0, -20.0, 0.0)
			moon_dir.light_color = Color("#b8ceff")
			moon_dir.light_energy = 1.35
			moon_dir.shadow_enabled = true
			root.add_child(moon_dir)
			var flood := OmniLight3D.new()
			flood.name = "CemeteryFloodLight"
			flood.position = Vector3(2.4, 8.8, -11.8)
			flood.light_color = Color("#ffe09e")
			flood.light_energy = 7.2
			flood.omni_range = 28.0
			flood.shadow_enabled = false
			root.add_child(flood)
			RenderPipeline2026.add_box_occluder(
				root, "Occ_CemeteryWallL", Vector3(11.0, 3.2, 0.8), Vector3(-7.6, 1.6, -11.4)
			)
			RenderPipeline2026.add_box_occluder(
				root, "Occ_CemeteryWallR", Vector3(11.0, 3.2, 0.8), Vector3(7.6, 1.6, -11.4)
			)
			_add_embers(root, Color("#d4d8e4"), 45)

		"ny_madonnina":
			env = (
				RenderPipeline2026
				. create_environment(
					{
						"use_sky": true,
						"sky_top": profile["sky_top"],
						"sky_horizon": profile["sky_horizon"],
						"ambient_energy": profile["ambient_energy"],
						"fog_color": profile["fog_color"],
						"fog_density": profile["fog_density"],
						"gi_mode": profile["gi_mode"],
						"tonemap": profile["tonemap"],
					}
				)
			)
			var asphalt := MaterialLibrary.get_material("asphalt")
			var stone := MaterialLibrary.get_material("stone")
			var iron := MaterialLibrary.get_material("rusted_iron")
			var veg := MaterialLibrary.get_material("vegetation")
			var stripe_mat := _make_tinted_library_mat("concrete", Color("#dcd8cc"), 0.88)
			var lantern_glow := CharacterModelBuilder.make_pbr_mat(
				Color("#ffe2a0"), 0.12, 0.0, false, Color("#ffb040"), 5.6
			)

			_add_floor_disc(root, 12.6, asphalt, 32)
			# Road edge painted stripes
			_add_csg_box(greybox, "RoadStripeL", Vector3(0.22, 0.03, 18.0), stripe_mat, Vector3(-5.8, 0.015, -1.5))
			_add_csg_box(greybox, "RoadStripeR", Vector3(0.22, 0.03, 18.0), stripe_mat, Vector3(5.8, 0.015, -1.5))
			# Madonnina roadside shrine on left flank
			_add_csg_box(
				greybox,
				"ShrineTerrace",
				Vector3(5.2, 0.35, 8.8),
				stone,
				Vector3(-11.2, 0.17, -4.6),
				Vector3.ZERO,
				false
			)
			_add_3dforge_prop(
				dressing, "shrine_madonnina", Vector3(-10.8, 0.35, -4.6), Vector3(0.0, 90.0, 0.0), Vector3.ONE
			)
			_add_csg_box(
				greybox, "ShrineFence", Vector3(0.14, 1.25, 8.4), iron, Vector3(-8.7, 0.82, -4.6), Vector3.ZERO, false
			)
			_add_dressing_box(
				dressing,
				"ShrineLanternL",
				Vector3(0.28, 0.36, 0.28),
				lantern_glow,
				Vector3(-9.9, 1.45, -3.9),
				Vector3.ZERO,
				false
			)
			_add_dressing_box(
				dressing,
				"ShrineLanternR",
				Vector3(0.28, 0.36, 0.28),
				lantern_glow,
				Vector3(-9.9, 1.45, -5.3),
				Vector3.ZERO,
				false
			)
			_add_prefab(dressing, "park_bench", Vector3(-11.6, 0.35, -7.2), Vector3(0.0, 90.0, 0.0), Vector3.ONE * 0.9)

			# Curved metal guardrail along back curve & solitary lamp
			for gi in range(6):
				var ga := PI * 1.15 + float(gi) * 0.22
				var gx := cos(ga) * 10.8
				var gz := sin(ga) * 10.8
				_add_csg_box(
					greybox,
					"Guardrail_%d" % gi,
					Vector3(2.8, 0.42, 0.18),
					iron,
					Vector3(gx, 0.85, gz),
					Vector3(0.0, -rad_to_deg(ga) + 90.0, 0.0),
					false
				)
			_add_prefab(dressing, "street_lamp", Vector3(-2.6, 0.0, -11.4), Vector3(0.0, -15.0, 0.0), Vector3.ONE)
			CharacterModelBuilder.add_volumetric_cone(root, Vector3(-2.2, 5.0, -10.2), Color("#ffd898"), 3.6, 5.8, 0.20)
			_add_prefab(
				dressing, "rock_cluster", Vector3(11.4, 0.0, -6.4), Vector3(0.0, -24.0, 0.0), Vector3.ONE * 1.35
			)

			# Hillside swaying shrubs & loose road pebbles via MultiMesh
			var bush_mesh := BoxMesh.new()
			bush_mesh.size = Vector3(1.1, 0.85, 1.1)
			var b_xforms: Array[Transform3D] = []
			var b_cols: Array[Color] = []
			for bi in range(36):
				var bz := -13.0 + float(bi % 12) * 1.65
				var bx := 10.4 + float(bi / 12) * 2.1
				var by := 0.45 + float(bi / 12) * 1.35
				b_xforms.append(Transform3D(Basis().rotated(Vector3.UP, float(bi) * 0.8), Vector3(bx, by, bz)))
				b_cols.append(Color("#365432").lerp(Color("#587846"), fmod(float(bi) * 0.23, 1.0)))
			_add_multimesh_scatter(
				dressing,
				"HillsideShrubsMM",
				bush_mesh,
				_make_wind_material(Color.WHITE, 0.18, 1.55),
				b_xforms,
				b_cols,
				false
			)

			var peb_mesh := BoxMesh.new()
			peb_mesh.size = Vector3(0.24, 0.12, 0.22)
			var p_xforms: Array[Transform3D] = []
			for pi in range(22):
				var pa := float(pi) * TAU / 22.0
				p_xforms.append(
					Transform3D(Basis().rotated(Vector3.UP, pa), Vector3(cos(pa) * 9.4, 0.06, sin(pa) * 9.4))
				)
			_add_multimesh_scatter(dressing, "RoadDebrisMM", peb_mesh, stone, p_xforms, [], false)

			_add_arena_physics_prop(root, "barricade", Vector3(6.8, 0.05, -5.0), 0.72)
			_add_arena_physics_prop(root, "explosive_barrel", Vector3(-6.4, 0.05, -2.6), 0.8)
			_add_ground_fog_plane(root, 12.2, Color("#637282"), 0.20, 0.30)

			var moon_dir := DirectionalLight3D.new()
			moon_dir.name = "MadonninaMoonLight"
			moon_dir.rotation_degrees = Vector3(-42.0, 26.0, 0.0)
			moon_dir.light_color = Color("#aecaff")
			moon_dir.light_energy = 1.25
			moon_dir.shadow_enabled = true
			root.add_child(moon_dir)
			var street_spot := OmniLight3D.new()
			street_spot.name = "MadonninaLampLight"
			street_spot.position = Vector3(-2.0, 4.9, -10.0)
			street_spot.light_color = Color("#ffcf87")
			street_spot.light_energy = 6.8
			street_spot.omni_range = 24.0
			street_spot.shadow_enabled = false
			root.add_child(street_spot)
			RenderPipeline2026.add_box_occluder(
				root, "Occ_MadonninaHill", Vector3(4.0, 5.5, 16.0), Vector3(13.5, 2.75, -5.0)
			)
			_add_embers(root, Color("#ffdca6"), 40)

	if bool(options.get("is_training", false)):
		var pedana := _add_3dforge_prop(
			dressing, "pedana_allenamento", Vector3(0.0, 0.025, 0.0), Vector3.ZERO, Vector3(1.15, 1.0, 1.15)
		)
		pedana.name = "PedanaAllenamento"

	if bounds_rect != Vector2.ZERO:
		_add_rect_arena_walls(root, bounds_rect.x, bounds_rect.y)
	else:
		_add_arena_walls(root, bounds)
	if resolved_id == "parcheggio_slug" or resolved_id == "sala_attesa":
		ArenaMaterialKitLoader.apply_material_kit_if_present(root, resolved_id)
	RenderPipeline2026.attach_arena_gi_nodes(root, env, resolved_id)
	RenderPipeline2026.apply_visibility_range(root, 88.0, 10.0)
	RenderPipeline2026.enforce_shadow_light_budget(root, RenderPipeline2026.MAX_SHADOW_LIGHTS_ARENA)
	return {
		"root": root,
		"env": env,
		"bounds_radius": bounds,
		"bounds_rect": bounds_rect,
		"canopy_ceiling_zone": canopy_ceiling_zone,
		"arena_id": resolved_id,
		"cage_enabled": cage_enabled if resolved_id == "owl_cave_arena" else false,
	}
