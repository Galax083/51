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
	var cm := CylinderMesh.new()
	cm.top_radius = radius
	cm.bottom_radius = radius + 0.65
	cm.height = 0.6
	cm.radial_segments = sides
	_add_mesh(body, cm, mat, Vector3(0, -0.3, 0))
	var col := CollisionShape3D.new()
	var cs := CylinderShape3D.new()
	cs.radius = radius + 2.0
	cs.height = 0.6
	col.shape = cs
	col.position = Vector3(0, -0.3, 0)
	body.add_child(col)
	parent.add_child(body)

static func _add_box(parent: Node3D, size: Vector3, mat: Material, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO) -> MeshInstance3D:
	var bm := BoxMesh.new()
	bm.size = size
	return _add_mesh(parent, bm, mat, pos, rot_deg)

static func _add_pine(parent: Node3D, pos: Vector3, height_scale: float = 1.0) -> void:
	var tree := CharacterModelBuilder.instantiate_prop("pine_tree", Vector3.ONE * height_scale)
	tree.position = pos
	tree.rotation_degrees = Vector3(0, pos.x * 17.0, 0)
	parent.add_child(tree)

static func _add_owl_statue(parent: Node3D, pos: Vector3, rot_y: float) -> void:
	var owl := CharacterModelBuilder.instantiate_prop("owl_statue", Vector3.ONE)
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
	var env: Environment

	match arena_id:
		"owl_cave_arena":
			env = CharacterModelBuilder.create_modern_environment(Color("#0c0908"), Color("#291c14"), 0.56, Color("#24150e"), 0.022)
			var stone := PbrMaterialFactory.make_material(Color("#36302b"), "stone", 0.66, 0.08, Vector2(4.0, 4.0), Color("#ff9b42"), 0.16)
			var rune_ring := CharacterModelBuilder.make_pbr_mat(Color("#ff8e2b"), 0.14, 0.2, false, Color("#ff8e2b"), 3.2)
			_add_floor_disc(root, 10.6, stone, 8)
			var torus := TorusMesh.new()
			torus.inner_radius = 7.4
			torus.outer_radius = 7.68
			_add_mesh(root, torus, rune_ring, Vector3(0, 0.04, 0), Vector3(90, 0, 0))
			_add_owl_statue(root, Vector3(-5.8, 0, -9.8), 24.0)
			_add_owl_statue(root, Vector3(5.8, 0, -9.8), -24.0)
			for tx in [-7.4, 7.4]:
				_add_box(root, Vector3(0.8, 3.6, 0.8), stone, Vector3(tx, 1.8, -5.4))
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
			root.add_child(ring_fill)
			var cave_wall := CylinderMesh.new()
			cave_wall.top_radius = 18.5
			cave_wall.bottom_radius = 16.5
			cave_wall.height = 13.0
			var wall_mat := StandardMaterial3D.new()
			wall_mat.albedo_color = Color("#1f1916")
			wall_mat.roughness = 0.88
			wall_mat.cull_mode = BaseMaterial3D.CULL_FRONT
			_add_mesh(root, cave_wall, wall_mat, Vector3(0, 6.0, 0))
			_add_embers(root, Color("#ff942e"), 85)

		"night_garden":
			env = CharacterModelBuilder.create_sky_environment(Color("#030714"), Color("#182236"), Color("#09100e"), 0.48, Color("#151f2b"), 0.012)
			var grass := PbrMaterialFactory.make_material(Color("#193020"), "concrete", 0.80, 0.0, Vector2(5.0, 5.0), Color("#ffb84d"), 0.12)
			_add_floor_disc(root, 12.4, grass, 32)
			var slamp := CharacterModelBuilder.instantiate_prop("street_lamp", Vector3.ONE)
			slamp.position = Vector3(-4.2, 0.0, -7.2)
			slamp.rotation_degrees = Vector3(0, -18, 0)
			root.add_child(slamp)
			CharacterModelBuilder.add_volumetric_cone(root, Vector3(-3.8, 5.2, -5.9), Color("#ffaa42"), 3.6, 5.4, 0.22)
			var wood := PbrMaterialFactory.make_material(Color("#5e3c24"), "wood", 0.78, 0.0, Vector2(2.0, 2.0), Color("#ffaa42"), 0.14)
			_add_box(root, Vector3(2.9, 0.62, 0.85), wood, Vector3(0.0, 0.31, -6.8))
			var lamp := OmniLight3D.new()
			lamp.position = Vector3(-3.6, 4.9, -5.8)
			lamp.light_color = Color("#ffa03b")
			lamp.light_energy = 8.4
			lamp.omni_range = 22.0
			lamp.shadow_enabled = true
			root.add_child(lamp)
			for p in [Vector3(-9.5, 0, -7.5), Vector3(9.5, 0, -7.2), Vector3(-6.2, 0, -11.5), Vector3(6.8, 0, -11.0)]:
				_add_pine(root, p, 1.1)
			_add_embers(root, Color("#ffdf7a"), 65)

		"moonlit_clearing":
			env = CharacterModelBuilder.create_sky_environment(Color("#060e24"), Color("#243e66"), Color("#10171f"), 0.56, Color("#1c2d45"), 0.010)
			var dirt := PbrMaterialFactory.make_material(Color("#2a312c"), "stone", 0.84, 0.0, Vector2(5.0, 5.0), Color("#b8d8ff"), 0.14)
			_add_floor_disc(root, 12.4, dirt, 28)
			var post_mat := PbrMaterialFactory.make_material(Color("#543d28"), "wood", 0.82, 0.0, Vector2(1.0, 2.0), Color("#b8d8ff"), 0.12)
			for i in range(16):
				var ang := float(i) * TAU / 16.0
				_add_box(root, Vector3(0.28, 1.55, 0.28), post_mat, Vector3(cos(ang) * 10.6, 0.77, sin(ang) * 10.6))
			var moon_light := DirectionalLight3D.new()
			moon_light.rotation_degrees = Vector3(-40, 22, 0)
			moon_light.light_color = Color("#c8e2ff")
			moon_light.light_energy = 1.95
			moon_light.shadow_enabled = true
			root.add_child(moon_light)
			for p in [Vector3(-12.0, 0, -8.0), Vector3(12.0, 0, -8.0), Vector3(-3.0, 0, -14.5), Vector3(5.0, 0, -14.0)]:
				_add_pine(root, p, 1.25)
			_add_embers(root, Color("#c8e4ff"), 70)

		"night_courtyard":
			env = CharacterModelBuilder.create_sky_environment(Color("#070b14"), Color("#202a38"), Color("#121518"), 0.48, Color("#1c242e"), 0.012)
			var stone := PbrMaterialFactory.make_material(Color("#44494d"), "concrete", 0.58, 0.08, Vector2(4.5, 4.5), Color("#ffd59c"), 0.14)
			var metal := PbrMaterialFactory.make_material(Color("#4b555c"), "metal", 0.34, 0.85, Vector2(3.0, 2.0), Color("#ffd59c"), 0.18)
			var win_glow := CharacterModelBuilder.make_pbr_mat(Color("#ffd17a"), 0.1, 0.0, false, Color("#ffb84d"), 4.2)
			_add_floor_disc(root, 11.2, stone, 16)
			_add_box(root, Vector3(8.5, 5.2, 4.0), stone, Vector3(-5.0, 2.6, -12.5))
			_add_box(root, Vector3(1.5, 1.5, 0.15), win_glow, Vector3(-5.0, 3.0, -10.4))
			_add_box(root, Vector3(6.2, 3.2, 3.2), metal, Vector3(6.2, 1.6, -11.5))
			var slamp := CharacterModelBuilder.instantiate_prop("street_lamp", Vector3.ONE)
			slamp.position = Vector3(4.5, 0.0, -6.5)
			slamp.rotation_degrees = Vector3(0, 155, 0)
			root.add_child(slamp)
			var key := OmniLight3D.new()
			key.position = Vector3(0.0, 6.2, 2.5)
			key.light_color = Color("#ffd59c")
			key.light_energy = 5.6
			key.omni_range = 24.0
			key.shadow_enabled = true
			root.add_child(key)

		_: # griglia_blu
			env = CharacterModelBuilder.create_modern_environment(Color("#030a18"), Color("#122d54"), 0.68, Color("#0a2042"), 0.014)
			var grid_mat := ShaderMaterial.new()
			grid_mat.shader = load("res://shaders/blue_grid.gdshader")
			_add_floor_disc(root, 12.2, grid_mat, 24)
			var mono_mat := PbrMaterialFactory.make_material(Color("#0c1f3c"), "metal", 0.22, 0.72, Vector2(2.0, 4.0), Color("#29a3ff"), 0.45, Color("#1c7fff"), 1.6)
			for p in [Vector3(-8.5, 2.5, -8.5), Vector3(8.5, 2.5, -8.5), Vector3(-8.5, 2.5, 8.5), Vector3(8.5, 2.5, 8.5)]:
				_add_box(root, Vector3(0.85, 5.2, 0.85), mono_mat, p)
				CharacterModelBuilder.add_volumetric_cone(root, p + Vector3(0, 3.0, 0), Color("#29a3ff"), 2.0, 5.5, 0.14)
			var blue := OmniLight3D.new()
			blue.position = Vector3(0.0, 6.2, 1.5)
			blue.light_color = Color("#3db3ff")
			blue.light_energy = 6.5
			blue.omni_range = 24.0
			blue.shadow_enabled = true
			root.add_child(blue)
			_add_embers(root, Color("#40b8ff"), 70)

	return {"root": root, "env": env, "bounds_radius": bounds}
