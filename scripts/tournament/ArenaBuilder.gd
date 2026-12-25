class_name ArenaBuilder
extends RefCounted

## Costruttore PBR Forward+ v0.5 per tutte e 5 le arene ufficiali
## con prop scolpiti in Blender (.glb), texture procedurali PBR,
## cielo stellato con aurora/luna e coni di luce volumetrici.

static func _add_mesh(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi

static func _add_floor_disc(parent: Node3D, radius: float, mat: Material, sides: int = 32) -> void:
	var body := StaticBody3D.new()
	body.name = "ArenaFloor"
	body.collision_layer = CollisionLayers.WORLD
	body.collision_mask = 0
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius + 0.65
	cm.height = 0.6
	cm.radial_segments = sides
	_add_mesh(body, cm, mat, Vector3(0, -0.3, 0))
	var col := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = radius
	cs.height = 0.6
	col.shape = cs
	col.position = Vector3(0, -0.3, 0)
	body.add_child(col)
	parent.add_child(body)

static func _add_box(parent: Node3D, size: Vector3, mat: Material, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	return _add_mesh(parent, bm, mat, pos, rot_deg)

static func _add_solid_box(parent: Node3D, size: Vector3, mat: Material, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, layer: int = CollisionLayers.WORLD, body_name: String = "SolidBox") -> StaticBody3D:
	var body := StaticBody3D.new()
	body.name = body_name
	body.position = pos
	body.rotation_degrees = rot_deg
	body.collision_layer = layer
	body.collision_mask = 0
	var bm := BoxMesh.new()
	bm.size = size
	_add_mesh(body, bm, mat, Vector3.ZERO)
	var col := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = size
	col.shape = bs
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

static func _add_pine(parent: Node3D, pos: Vector3, height_scale: float = 1.0) -> void:
	var tree := MaterialLibrary.instantiate_prefab("pine_tree", Vector3.ONE * height_scale)
	tree.position = pos
	tree.rotation_degrees = Vector3(0, pos.x * 17.0, 0)
	parent.add_child(tree)

static func _add_owl_statue(parent: Node3D, pos: Vector3, rot_y: float) -> void:
	var owl := MaterialLibrary.instantiate_prefab("owl_statue", Vector3.ONE)
	owl.position = pos
	owl.rotation_degrees = Vector3(0, rot_y, 0)
	parent.add_child(owl)

static func _add_embers(parent: Node3D, color: Color, amount: int = 90) -> void:
	var fx := GPUParticles3D.new()
	fx.amount = amount
	fx.lifetime = 3.8
	fx.position = Vector3(0, 1.5, -2.0)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(11.0, 1.8, 9.0)
	pm.direction = Vector3(0.08, 1.0, 0.0)
	pm.spread = 28.0
	pm.initial_velocity_min = 0.5
	pm.initial_velocity_max = 1.6
	pm.gravity = Vector3(0, 0.25, 0)
	fx.process_material = pm
	var speck := BoxMesh.new()
	speck.size = Vector3(0.06, 0.06, 0.06)
	speck.material = CharacterModelBuilder.make_pbr_mat(color, 0.1, 0.0, false, color, 4.2)
	fx.draw_pass_1 = speck
	parent.add_child(fx)

static func build_arena(arena_id: String) -> Dictionary:
	var root := Node3D.new()
	root.name = "Arena_" + arena_id
	var bounds := 9.2
	var profile := RenderPipeline2026.get_arena_profile(arena_id)
	var env: Environment

	match arena_id:
		"owl_cave_arena":
			env = RenderPipeline2026.create_environment({
				"use_sky": false,
				"bg_color": profile["bg_color"],
				"ambient_color": profile["ambient_color"],
				"ambient_energy": profile["ambient_energy"],
				"fog_color": profile["fog_color"],
				"fog_density": profile["fog_density"],
				"gi_mode": profile["gi_mode"],
				"tonemap": profile["tonemap"],
			})
			var stone := MaterialLibrary.get_material("stone")
			var rune_ring := CharacterModelBuilder.make_pbr_mat(Color("#ff8e2b"), 0.14, 0.2, false, Color("#ff8e2b"), 3.2)
			_add_floor_disc(root, 10.6, stone, 8)
			var torus := TorusMesh.new()
			torus.inner_radius = 7.4
			torus.outer_radius = 7.68
			_add_mesh(root, torus, rune_ring, Vector3(0, 0.04, 0), Vector3(90, 0, 0))
			_add_owl_statue(root, Vector3(-5.8, 0, -9.8), 24.0)
			_add_owl_statue(root, Vector3(5.8, 0, -9.8), -24.0)
			for tx in [-7.4, 7.4]:
				_add_solid_box(root, Vector3(0.8, 3.6, 0.8), stone, Vector3(tx, 1.8, -5.4), Vector3.ZERO, CollisionLayers.WORLD, "CavePillar")
				var flame := OmniLight3D.new()
				flame.position = Vector3(tx, 4.2, -5.4)
				flame.light_color = Color("#ff8a2e")
				flame.light_energy = 6.2
				flame.omni_range = 18.0
				flame.shadow_enabled = false
				root.add_child(flame)
				CharacterModelBuilder.add_volumetric_cone(root, Vector3(tx, 4.6, -5.4), Color("#ff9d3b"), 2.4, 5.2, 0.16)
			var ring_fill := OmniLight3D.new()
			ring_fill.position = Vector3(0.0, 5.8, 4.6)
			ring_fill.light_color = Color("#ffd09b")
			ring_fill.light_energy = 4.6
			ring_fill.omni_range = 22.0
			ring_fill.shadow_enabled = true
			root.add_child(ring_fill)
			var cave_wall := CylinderMesh.new()
			cave_wall.top_radius = 18.5
			cave_wall.bottom_radius = 16.5
			cave_wall.height = 13.0
			var wall_mat := MaterialLibrary.get_material("stone_interior")
			_add_mesh(root, cave_wall, wall_mat, Vector3(0, 6.0, 0))
			RenderPipeline2026.add_box_occluder(root, "Occ_CaveBack", Vector3(26.0, 12.0, 1.4), Vector3(0.0, 6.0, -16.8))
			_add_embers(root, Color("#ff942e"), 85)

		"night_garden":
			env = RenderPipeline2026.create_environment({
				"use_sky": true,
				"sky_top": profile["sky_top"],
				"sky_horizon": profile["sky_horizon"],
				"ambient_energy": profile["ambient_energy"],
				"fog_color": profile["fog_color"],
				"fog_density": profile["fog_density"],
				"gi_mode": profile["gi_mode"],
				"tonemap": profile["tonemap"],
			})
			var ground_mat := MaterialLibrary.get_material("vegetation")
			_add_floor_disc(root, 12.4, ground_mat, 32)
			var slamp := MaterialLibrary.instantiate_prefab("street_lamp", Vector3.ONE)
			slamp.position = Vector3(-4.2, 0.0, -10.2)
			slamp.rotation_degrees = Vector3(0, -18, 0)
			root.add_child(slamp)
			CharacterModelBuilder.add_volumetric_cone(root, Vector3(-3.8, 5.2, -8.9), Color("#ffaa42"), 3.6, 5.4, 0.22)
			var bench := MaterialLibrary.instantiate_prefab("park_bench", Vector3.ONE)
			bench.position = Vector3(0.0, 0.0, -10.8)
			root.add_child(bench)
			var lamp := OmniLight3D.new()
			lamp.position = Vector3(-3.6, 4.9, -8.8)
			lamp.light_color = Color("#ffa03b")
			lamp.light_energy = 8.4
			lamp.omni_range = 22.0
			lamp.shadow_enabled = true
			root.add_child(lamp)
			for p in [Vector3(-9.8, 0, -8.2), Vector3(9.8, 0, -8.0), Vector3(-6.4, 0, -12.0), Vector3(6.8, 0, -11.6)]:
				_add_pine(root, p, 1.1)
			RenderPipeline2026.add_box_occluder(root, "Occ_GardenWall", Vector3(22.0, 4.5, 1.2), Vector3(0.0, 2.25, -14.5))
			_add_embers(root, Color("#ffdf7a"), 65)

		"moonlit_clearing":
			env = RenderPipeline2026.create_environment({
				"use_sky": true,
				"sky_top": profile["sky_top"],
				"sky_horizon": profile["sky_horizon"],
				"ambient_energy": profile["ambient_energy"],
				"fog_color": profile["fog_color"],
				"fog_density": profile["fog_density"],
				"gi_mode": profile["gi_mode"],
				"tonemap": profile["tonemap"],
			})
			var dirt := MaterialLibrary.get_material("stone")
			_add_floor_disc(root, 12.4, dirt, 28)
			var post_mat := MaterialLibrary.get_material("wood_monastery")
			for i in range(16):
				var ang := float(i) * TAU / 16.0
				_add_box(root, Vector3(0.28, 1.55, 0.28), post_mat, Vector3(cos(ang) * 10.6, 0.77, sin(ang) * 10.6))
			var moon_light := DirectionalLight3D.new()
			moon_light.rotation_degrees = Vector3(-40, 22, 0)
			moon_light.light_color = Color("#c8e2ff")
			moon_light.light_energy = 1.95
			moon_light.shadow_enabled = true
			root.add_child(moon_light)
			for p in [Vector3(-12.2, 0, -8.4), Vector3(12.2, 0, -8.4), Vector3(-3.2, 0, -14.5), Vector3(5.2, 0, -14.0)]:
				_add_pine(root, p, 1.25)
			RenderPipeline2026.add_box_occluder(root, "Occ_ClearingRidge", Vector3(24.0, 4.0, 1.4), Vector3(0.0, 2.0, -16.5))
			_add_embers(root, Color("#c8e4ff"), 70)

		"night_courtyard":
			env = RenderPipeline2026.create_environment({
				"use_sky": true,
				"sky_top": profile["sky_top"],
				"sky_horizon": profile["sky_horizon"],
				"ambient_energy": profile["ambient_energy"],
				"fog_color": profile["fog_color"],
				"fog_density": profile["fog_density"],
				"gi_mode": profile["gi_mode"],
				"tonemap": profile["tonemap"],
			})
			var asphalt := MaterialLibrary.get_material("asphalt")
			var stone := MaterialLibrary.get_material("concrete")
			var metal := MaterialLibrary.get_material("rusted_iron")
			var win_glow := CharacterModelBuilder.make_pbr_mat(Color("#ffd17a"), 0.1, 0.0, false, Color("#ffb84d"), 4.2)
			_add_floor_disc(root, 11.2, asphalt, 16)
			_add_solid_box(root, Vector3(8.5, 5.2, 4.0), stone, Vector3(-5.0, 2.6, -12.5), Vector3.ZERO, CollisionLayers.WORLD, "CourtyardBuilding")
			_add_box(root, Vector3(1.5, 1.5, 0.15), win_glow, Vector3(-5.0, 3.0, -10.4))
			_add_solid_box(root, Vector3(6.2, 3.2, 3.2), metal, Vector3(6.2, 1.6, -11.5), Vector3.ZERO, CollisionLayers.WORLD, "CourtyardShed")
			var slamp := MaterialLibrary.instantiate_prefab("street_lamp", Vector3.ONE)
			slamp.position = Vector3(4.5, 0.0, -10.2)
			slamp.rotation_degrees = Vector3(0, 155, 0)
			root.add_child(slamp)
			var key := OmniLight3D.new()
			key.position = Vector3(0.0, 6.2, 2.5)
			key.light_color = Color("#ffd59c")
			key.light_energy = 5.6
			key.omni_range = 24.0
			key.shadow_enabled = true
			root.add_child(key)
			RenderPipeline2026.add_box_occluder(root, "Occ_CourtyardLeft", Vector3(8.0, 4.8, 3.2), Vector3(-5.0, 2.4, -12.5))
			RenderPipeline2026.add_box_occluder(root, "Occ_CourtyardRight", Vector3(5.6, 2.8, 2.6), Vector3(6.2, 1.4, -11.5))

		_: # griglia_blu
			env = RenderPipeline2026.create_environment({
				"use_sky": false,
				"bg_color": profile["bg_color"],
				"ambient_color": profile["ambient_color"],
				"ambient_energy": profile["ambient_energy"],
				"fog_color": profile["fog_color"],
				"fog_density": profile["fog_density"],
				"gi_mode": profile["gi_mode"],
				"tonemap": profile["tonemap"],
			})
			var grid_mat := ShaderMaterial.new()
			grid_mat.shader = load("res://shaders/blue_grid.gdshader")
			_add_floor_disc(root, 12.2, grid_mat, 24)
			var mono_mat := MaterialLibrary.get_material("marble")
			for p in [Vector3(-8.5, 2.5, -8.5), Vector3(8.5, 2.5, -8.5), Vector3(-8.5, 2.5, 8.5), Vector3(8.5, 2.5, 8.5)]:
				_add_solid_box(root, Vector3(0.85, 5.2, 0.85), mono_mat, p, Vector3.ZERO, CollisionLayers.WORLD, "GridMonolith")
				CharacterModelBuilder.add_volumetric_cone(root, p + Vector3(0, 3.0, 0), Color("#29a3ff"), 2.0, 5.5, 0.14)
			var blue := OmniLight3D.new()
			blue.position = Vector3(0.0, 6.2, 1.5)
			blue.light_color = Color("#3db3ff")
			blue.light_energy = 6.5
			blue.omni_range = 24.0
			blue.shadow_enabled = true
			root.add_child(blue)
			RenderPipeline2026.add_box_occluder(root, "Occ_GridNorth", Vector3(18.0, 4.0, 1.0), Vector3(0.0, 2.0, -14.0))
			_add_embers(root, Color("#40b8ff"), 70)

	_add_arena_walls(root, bounds)
	RenderPipeline2026.attach_arena_gi_nodes(root, env, arena_id)
	RenderPipeline2026.apply_visibility_range(root, 88.0, 10.0)
	RenderPipeline2026.enforce_shadow_light_budget(root, RenderPipeline2026.MAX_SHADOW_LIGHTS_ARENA)
	return {"root": root, "env": env, "bounds_radius": bounds}
