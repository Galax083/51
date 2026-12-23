class_name ArenaBuilder
extends RefCounted

## Costruttore procedurale PBR Forward+ per tutte e 5 le arene ufficiali
## dell'Antico Torneo Shadow Slug.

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
	cm.bottom_radius = radius + 0.6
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
	var wood := CharacterModelBuilder.make_pbr_mat(Color("#473020"), 0.85, 0.0, true)
	var foliage := CharacterModelBuilder.make_pbr_mat(Color("#122b20"), 0.86, 0.0, true)
	var trunk := CylinderMesh.new()
	trunk.top_radius = 0.16 * height_scale
	trunk.bottom_radius = 0.28 * height_scale
	trunk.height = 2.4 * height_scale
	_add_mesh(parent, trunk, wood, pos + Vector3(0, 1.2 * height_scale, 0))
	var cone := CylinderMesh.new()
	cone.top_radius = 0.08
	cone.bottom_radius = 1.85 * height_scale
	cone.height = 4.6 * height_scale
	_add_mesh(parent, cone, foliage, pos + Vector3(0, 3.8 * height_scale, 0))

static func _add_owl_statue(parent: Node3D, pos: Vector3, rot_y: float) -> void:
	var stone := CharacterModelBuilder.make_pbr_mat(Color("#383430"), 0.78, 0.08, true, Color.BLACK, 0.0, false, true)
	var amber := CharacterModelBuilder.make_pbr_mat(Color("#ffaa33"), 0.1, 0.0, false, Color("#ff9824"), 4.2)
	var owl := Node3D.new()
	owl.position = pos
	owl.rotation_degrees = Vector3(0, rot_y, 0)
	parent.add_child(owl)
	_add_box(owl, Vector3(2.2, 1.4, 2.2), stone, Vector3(0, 0.7, 0))
	var torso := CylinderMesh.new()
	torso.top_radius = 0.85
	torso.bottom_radius = 1.15
	torso.height = 3.2
	_add_mesh(owl, torso, stone, Vector3(0, 3.0, 0))
	var head := SphereMesh.new()
	head.radius = 0.92
	head.height = 1.65
	_add_mesh(owl, head, stone, Vector3(0, 4.9, 0.1))
	for sx in [-0.34, 0.34]:
		var eye := SphereMesh.new()
		eye.radius = 0.17
		eye.height = 0.34
		_add_mesh(owl, eye, amber, Vector3(sx, 5.05, 0.88))
		var ear := CylinderMesh.new()
		ear.top_radius = 0.02
		ear.bottom_radius = 0.22
		ear.height = 0.55
		_add_mesh(owl, ear, stone, Vector3(sx * 1.9, 5.75, 0.05), Vector3(0, 0, -18 if sx > 0 else 18))

static func build_arena(arena_id: String) -> Dictionary:
	var root := Node3D.new()
	root.name = "Arena_" + arena_id
	var bounds := 9.2
	var env: Environment

	match arena_id:
		"owl_cave_arena":
			env = CharacterModelBuilder.create_modern_environment(Color("#0c0908"), Color("#291c14"), 0.55, Color("#24150e"), 0.024)
			var stone := CharacterModelBuilder.make_pbr_mat(Color("#2a2623"), 0.68, 0.08, false, Color.BLACK, 0.0, false, true)
			var rune_ring := CharacterModelBuilder.make_pbr_mat(Color("#ff8e2b"), 0.15, 0.2, false, Color("#ff8e2b"), 2.4)
			_add_floor_disc(root, 10.5, stone, 8)
			var torus := TorusMesh.new()
			torus.inner_radius = 7.4
			torus.outer_radius = 7.65
			_add_mesh(root, torus, rune_ring, Vector3(0, 0.04, 0), Vector3(90, 0, 0))
			_add_owl_statue(root, Vector3(-5.8, 0, -9.8), 24.0)
			_add_owl_statue(root, Vector3(5.8, 0, -9.8), -24.0)
			for tx in [-7.5, 7.5]:
				_add_box(root, Vector3(0.7, 3.6, 0.7), stone, Vector3(tx, 1.8, -5.5))
				var flame := OmniLight3D.new()
				flame.position = Vector3(tx, 4.1, -5.5)
				flame.light_color = Color("#ff8a2e")
				flame.light_energy = 5.4
				flame.omni_range = 16.0
				flame.shadow_enabled = true
				root.add_child(flame)
			var ring_fill := OmniLight3D.new()
			ring_fill.position = Vector3(0.0, 5.4, 4.2)
			ring_fill.light_color = Color("#ffcf99")
			ring_fill.light_energy = 4.2
			ring_fill.omni_range = 20.0
			root.add_child(ring_fill)
			var cave_wall := CylinderMesh.new()
			cave_wall.top_radius = 18.0
			cave_wall.bottom_radius = 16.5
			cave_wall.height = 12.0
			var wall_mat := CharacterModelBuilder.make_pbr_mat(Color("#1a1512"), 0.88, 0.0, false, Color.BLACK, 0.0, false, true)
			wall_mat.cull_mode = BaseMaterial3D.CULL_FRONT
			_add_mesh(root, cave_wall, wall_mat, Vector3(0, 5.5, 0))

		"night_garden":
			env = CharacterModelBuilder.create_sky_environment(Color("#050914"), Color("#182033"), Color("#0a120f"), 0.45, Color("#18212b"), 0.015)
			var grass := CharacterModelBuilder.make_pbr_mat(Color("#16281c"), 0.82, 0.0, false, Color.BLACK, 0.0, false, true)
			_add_floor_disc(root, 12.0, grass, 28)
			var iron := CharacterModelBuilder.make_pbr_mat(Color("#1e2328"), 0.30, 0.85, true)
			var wood := CharacterModelBuilder.make_pbr_mat(Color("#543622"), 0.80, 0.0, true)
			_add_box(root, Vector3(0.24, 5.6, 0.24), iron, Vector3(-3.8, 2.8, -6.5))
			var bulb := SphereMesh.new()
			bulb.radius = 0.36
			bulb.height = 0.72
			_add_mesh(root, bulb, CharacterModelBuilder.make_pbr_mat(Color("#ffb84d"), 0.1, 0.0, false, Color("#ff9824"), 5.5), Vector3(-3.8, 5.7, -6.5))
			_add_box(root, Vector3(2.8, 0.62, 0.9), wood, Vector3(0.0, 0.31, -6.8))
			var lamp := OmniLight3D.new()
			lamp.position = Vector3(-3.8, 5.1, -6.2)
			lamp.light_color = Color("#ffa03b")
			lamp.light_energy = 7.8
			lamp.omni_range = 20.0
			lamp.shadow_enabled = true
			root.add_child(lamp)
			for p in [Vector3(-9.5, 0, -7.5), Vector3(9.5, 0, -7.2), Vector3(-6.2, 0, -11.5), Vector3(6.8, 0, -11.0)]:
				_add_pine(root, p, 1.05)

		"moonlit_clearing":
			env = CharacterModelBuilder.create_sky_environment(Color("#081126"), Color("#243b5e"), Color("#10171f"), 0.56, Color("#1c2d45"), 0.012)
			var dirt := CharacterModelBuilder.make_pbr_mat(Color("#242a26"), 0.86, 0.0, false, Color.BLACK, 0.0, false, true)
			_add_floor_disc(root, 12.2, dirt, 24)
			var moon := SphereMesh.new()
			moon.radius = 4.2
			moon.height = 8.4
			_add_mesh(root, moon, CharacterModelBuilder.make_pbr_mat(Color("#dcebff"), 0.2, 0.0, false, Color("#b8d7ff"), 3.8), Vector3(0, 12.0, -34.0))
			var post_mat := CharacterModelBuilder.make_pbr_mat(Color("#4f3b28"), 0.85, 0.0, true)
			for i in range(16):
				var ang := float(i) * TAU / 16.0
				_add_box(root, Vector3(0.28, 1.5, 0.28), post_mat, Vector3(cos(ang) * 10.6, 0.75, sin(ang) * 10.6))
			var moon_light := DirectionalLight3D.new()
			moon_light.rotation_degrees = Vector3(-42, 18, 0)
			moon_light.light_color = Color("#b8d8ff")
			moon_light.light_energy = 1.65
			moon_light.shadow_enabled = true
			root.add_child(moon_light)
			for p in [Vector3(-12.0, 0, -8.0), Vector3(12.0, 0, -8.0), Vector3(0, 0, -14.5)]:
				_add_pine(root, p, 1.2)

		"night_courtyard":
			env = CharacterModelBuilder.create_sky_environment(Color("#090d16"), Color("#202a38"), Color("#121518"), 0.44, Color("#1c242e"), 0.015)
			var stone := CharacterModelBuilder.make_pbr_mat(Color("#3b3f42"), 0.64, 0.1, false, Color.BLACK, 0.0, false, true)
			var metal := CharacterModelBuilder.make_pbr_mat(Color("#465056"), 0.36, 0.82, true)
			var win_glow := CharacterModelBuilder.make_pbr_mat(Color("#ffd17a"), 0.1, 0.0, false, Color("#ffb84d"), 3.6)
			_add_floor_disc(root, 10.8, stone, 16)
			_add_box(root, Vector3(8.5, 5.2, 4.0), stone, Vector3(-5.0, 2.6, -12.5))
			_add_box(root, Vector3(1.5, 1.5, 0.15), win_glow, Vector3(-5.0, 3.0, -10.4))
			_add_box(root, Vector3(6.2, 3.2, 3.2), metal, Vector3(6.2, 1.6, -11.5))
			var key := OmniLight3D.new()
			key.position = Vector3(0.0, 6.2, 1.5)
			key.light_color = Color("#ffd59c")
			key.light_energy = 5.2
			key.omni_range = 24.0
			key.shadow_enabled = true
			root.add_child(key)

		_: # griglia_blu
			env = CharacterModelBuilder.create_modern_environment(Color("#040b18"), Color("#10284d"), 0.65, Color("#0a2042"), 0.014)
			var grid_mat := ShaderMaterial.new()
			grid_mat.shader = load("res://shaders/blue_grid.gdshader")
			_add_floor_disc(root, 12.0, grid_mat, 24)
			var mono_mat := CharacterModelBuilder.make_pbr_mat(Color("#0c1d36"), 0.25, 0.65, true, Color("#29a3ff"), 2.1)
			for p in [Vector3(-8.5, 2.5, -8.5), Vector3(8.5, 2.5, -8.5), Vector3(-8.5, 2.5, 8.5), Vector3(8.5, 2.5, 8.5)]:
				_add_box(root, Vector3(0.85, 5.0, 0.85), mono_mat, p)
			var blue := OmniLight3D.new()
			blue.position = Vector3(0.0, 6.0, 0.0)
			blue.light_color = Color("#3db3ff")
			blue.light_energy = 6.2
			blue.omni_range = 24.0
			blue.shadow_enabled = true
			root.add_child(blue)

	return {"root": root, "env": env, "bounds_radius": bounds}
