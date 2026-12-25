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

static func _add_mesh(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, node_name: String = "") -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	if not node_name.is_empty():
		mi.name = node_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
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
	csg.use_collision = use_col
	if use_col:
		csg.collision_layer = CollisionLayers.WORLD
		csg.collision_mask = 0
	parent.add_child(csg)
	return csg

static func _add_floor_disc(parent: Node3D, radius: float, mat: Material, sides: int = 32, height: float = 0.6) -> StaticBody3D:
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

static func _make_tinted_library_mat(family: String, tint: Color, roughness_override: float = -1.0, emission_col: Color = Color.BLACK, emission_energy: float = 0.0) -> StandardMaterial3D:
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
	return mat

static func _add_prefab(parent: Node3D, prefab_id: String, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO, scale_vec: Vector3 = Vector3.ONE) -> Node3D:
	var p := MaterialLibrary.instantiate_prefab(prefab_id, scale_vec)
	p.position = pos
	p.rotation_degrees = rot_deg
	parent.add_child(p)
	return p

static func _add_embers(parent: Node3D, color: Color, amount: int = 75, box_extents: Vector3 = Vector3(10.5, 1.8, 8.5), pos: Vector3 = Vector3(0.0, 1.5, -2.5)) -> void:
	var fx := GPUParticles3D.new()
	fx.name = "AmbientParticles"
	fx.amount = amount
	fx.lifetime = 3.8
	fx.position = pos
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = box_extents
	pm.direction = Vector3(0.06, 1.0, 0.0)
	pm.spread = 28.0
	pm.initial_velocity_min = 0.35
	pm.initial_velocity_max = 1.25
	pm.gravity = Vector3(0.0, 0.18, 0.0)
	fx.process_material = pm
	var speck := BoxMesh.new()
	speck.size = Vector3(0.055, 0.055, 0.055)
	speck.material = CharacterModelBuilder.make_pbr_mat(color, 0.12, 0.0, false, color, 3.8)
	fx.draw_pass_1 = speck
	parent.add_child(fx)

static func _build_owl_cage_module(parent: Node3D, radius: float = 9.45, height: float = 5.6, sides: int = 8) -> Node3D:
	var cage := Node3D.new()
	cage.name = "OwlCageModule"
	var iron := MaterialLibrary.get_material("rusted_iron")
	var beam_dark := _make_tinted_library_mat("rusted_iron", Color("#6a645e"), 0.58)
	# Keep use_collision=false so SpringArm3D never collapses on the bars; ArenaWalls handles physics.
	for i in range(sides):
		var ang := float(i) * TAU / float(sides) + PI / float(sides)
		var px := cos(ang) * radius
		var pz := sin(ang) * radius
		_add_csg_box(cage, "CagePost_%d" % i, Vector3(0.24, height, 0.24), beam_dark, Vector3(px, height * 0.5, pz), Vector3(0.0, -rad_to_deg(ang), 0.0), false)

		var next_ang := float((i + 1) % sides) * TAU / float(sides) + PI / float(sides)
		var nx := cos(next_ang) * radius
		var nz := sin(next_ang) * radius
		var mid := Vector3((px + nx) * 0.5, 0.0, (pz + nz) * 0.5)
		var span := Vector2(nx - px, nz - pz).length()
		var seg_rot_y := -rad_to_deg(atan2(nz - pz, nx - px))

		for rail_y in [0.95, 2.75, 4.65, height - 0.1]:
			_add_csg_box(cage, "CageRail_%d_%.1f" % [i, rail_y], Vector3(span, 0.12, 0.12), iron, Vector3(mid.x, rail_y, mid.z), Vector3(0.0, seg_rot_y, 0.0), false)

		var bar_count := 7
		for b in range(1, bar_count):
			var t := float(b) / float(bar_count)
			var bx := lerpf(px, nx, t)
			var bz := lerpf(pz, nz, t)
			_add_csg_box(cage, "CageBar_%d_%d" % [i, b], Vector3(0.045, height - 0.2, 0.045), iron, Vector3(bx, height * 0.5, bz), Vector3(0.0, seg_rot_y, 0.0), false)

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

	var bounds := 9.2
	var cage_enabled := bool(options.get("cage_enabled", false))
	var profile := RenderPipeline2026.get_arena_profile(resolved_id)
	var env: Environment

	match resolved_id:
		"parcheggio_slug":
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
			var concrete := MaterialLibrary.get_material("concrete")
			var stone := MaterialLibrary.get_material("stone")
			var iron := MaterialLibrary.get_material("rusted_iron")
			var veg := MaterialLibrary.get_material("vegetation")
			var stripe_mat := _make_tinted_library_mat("concrete", Color("#d8d1be"), 0.88)
			var win_glow := CharacterModelBuilder.make_pbr_mat(Color("#ffd28a"), 0.12, 0.0, false, Color("#ffa638"), 4.6)
			var roof_mat := _make_tinted_library_mat("rusted_iron", Color("#5c4a3d"), 0.72)

			_add_floor_disc(root, 12.6, asphalt, 32)
			# Painted parking bay border lines (slightly above y=0, non-colliding)
			_add_csg_box(greybox, "ParkLine_Back", Vector3(11.4, 0.03, 0.24), stripe_mat, Vector3(0.0, 0.015, -4.8))
			_add_csg_box(greybox, "ParkLine_Left", Vector3(0.24, 0.03, 9.6), stripe_mat, Vector3(-5.7, 0.015, 0.0))
			_add_csg_box(greybox, "ParkLine_Right", Vector3(0.24, 0.03, 9.6), stripe_mat, Vector3(5.7, 0.015, 0.0))
			_add_csg_box(greybox, "ParkEdgeStones", Vector3(4.8, 0.08, 0.9), stone, Vector3(3.4, 0.03, -4.6))

			# Left corrugated metal canopy shed & rusty hoist arm (outside auto-cam corridor)
			_add_csg_box(greybox, "LeftStoneWall", Vector3(1.2, 2.0, 14.5), concrete, Vector3(-11.4, 1.0, -3.5), Vector3.ZERO, true)
			_add_csg_box(greybox, "CanopyRoof", Vector3(6.2, 0.22, 13.5), iron, Vector3(-11.6, 5.2, -3.0), Vector3(0.0, 0.0, -14.0), false)
			_add_csg_box(greybox, "CanopyPost_A", Vector3(0.32, 4.6, 0.32), iron, Vector3(-10.8, 2.3, -8.2), Vector3.ZERO, false)
			_add_csg_box(greybox, "CanopyPost_B", Vector3(0.32, 4.6, 0.32), iron, Vector3(-10.8, 2.3, 1.8), Vector3.ZERO, false)
			_add_csg_box(greybox, "HoistArm", Vector3(3.8, 0.22, 0.22), iron, Vector3(-8.4, 4.35, -3.6), Vector3(0.0, -18.0, 12.0), false)

			# Right fenced Slug greenhouse garden bed & metal hoops
			_add_csg_box(greybox, "GardenBed", Vector3(7.0, 0.35, 11.5), veg, Vector3(13.2, 0.17, -4.8), Vector3.ZERO, false)
			_add_csg_box(greybox, "GardenFenceBack", Vector3(0.18, 1.5, 11.2), iron, Vector3(10.8, 0.75, -5.0), Vector3.ZERO, false)
			for hoop_z in [-9.0, -6.5, -4.0, -1.5]:
				_add_csg_box(greybox, "GreenhouseHoop_%.1f" % hoop_z, Vector3(4.6, 0.08, 0.08), iron, Vector3(13.1, 2.15, hoop_z), Vector3.ZERO, false)
				_add_csg_box(greybox, "GreenhouseLegL_%.1f" % hoop_z, Vector3(0.08, 2.1, 0.08), iron, Vector3(10.85, 1.05, hoop_z), Vector3.ZERO, false)
				_add_csg_box(greybox, "GreenhouseLegR_%.1f" % hoop_z, Vector3(0.08, 2.1, 0.08), iron, Vector3(15.35, 1.05, hoop_z), Vector3.ZERO, false)
			for row_i in range(4):
				_add_csg_box(dressing, "CropRow_%d" % row_i, Vector3(0.75, 1.05, 8.2), veg, Vector3(11.6 + float(row_i) * 1.15, 0.72, -4.8))

			# Distant Italian house with warm glowing windows on -Z right side
			_add_csg_box(greybox, "HouseBody", Vector3(11.0, 5.4, 7.0), concrete, Vector3(8.5, 2.7, -21.0), Vector3(0.0, -14.0, 0.0), false)
			_add_csg_box(greybox, "HouseRoof", Vector3(12.2, 1.4, 8.0), roof_mat, Vector3(8.5, 6.0, -21.0), Vector3(0.0, -14.0, 0.0), false)
			for wx in [5.5, 7.6, 9.6, 11.4]:
				_add_csg_box(greybox, "HouseWindow_%.1f" % wx, Vector3(1.15, 0.9, 0.14), win_glow, Vector3(wx, 3.6, -17.3), Vector3(0.0, -14.0, 0.0), false)
			_add_csg_box(greybox, "HouseAtticGlow", Vector3(4.2, 0.55, 0.14), win_glow, Vector3(7.2, 5.1, -17.6), Vector3(0.0, -14.0, 0.0), false)
			_add_csg_box(greybox, "BackLowWall", Vector3(26.0, 1.8, 0.9), concrete, Vector3(-2.0, 0.9, -14.5), Vector3.ZERO, false)

			_add_prefab(dressing, "concrete_ruin", Vector3(-11.2, 0.0, -10.8), Vector3(0.0, 22.0, 0.0), Vector3.ONE * 1.1)
			_add_prefab(dressing, "fuel_barrel", Vector3(-9.8, 0.0, -5.8), Vector3.ZERO, Vector3.ONE)
			_add_prefab(dressing, "wood_crate", Vector3(-10.1, 0.0, -2.5), Vector3(0.0, 16.0, 0.0), Vector3.ONE)
			for p in [Vector3(-12.5, 0.0, -14.5), Vector3(-6.0, 0.0, -16.8), Vector3(1.0, 0.0, -18.5), Vector3(16.0, 0.0, -13.5)]:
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
			canopy_lamp.position = Vector3(-7.6, 4.4, -3.2)
			canopy_lamp.light_color = Color("#ffba6b")
			canopy_lamp.light_energy = 4.4
			canopy_lamp.omni_range = 20.0
			canopy_lamp.shadow_enabled = false
			root.add_child(canopy_lamp)
			RenderPipeline2026.add_box_occluder(root, "Occ_House", Vector3(10.5, 5.2, 6.0), Vector3(8.5, 2.6, -21.0))
			RenderPipeline2026.add_box_occluder(root, "Occ_LeftWall", Vector3(1.0, 1.9, 13.0), Vector3(-11.4, 0.95, -3.5))
			_add_embers(root, Color("#d4e4ff"), 45)

		"waiting_room":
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
			var veg := MaterialLibrary.get_material("vegetation")
			var stone := MaterialLibrary.get_material("stone")
			var wood := MaterialLibrary.get_material("wood_monastery")
			var concrete := MaterialLibrary.get_material("concrete")
			var iron := MaterialLibrary.get_material("rusted_iron")
			var brick_tint := _make_tinted_library_mat("concrete", Color("#9a523c"), 0.86)
			var cactus_mat := _make_tinted_library_mat("vegetation", Color("#587a4a"), 0.82)

			_add_floor_disc(root, 12.6, veg, 32)
			# Subtle beaten dirt fighting path across the clearing
			_add_csg_box(greybox, "DirtPath", Vector3(14.0, 0.04, 5.6), stone, Vector3(0.0, 0.015, 0.2), Vector3(0.0, -8.0, 0.0))
			# Raised grassy hills behind arena (-Z and flanks, keeping +Z clear)
			_add_csg_box(greybox, "HillBackLeft", Vector3(12.0, 2.4, 6.0), veg, Vector3(-12.0, 1.1, -13.0), Vector3(0.0, 18.0, 0.0))
			_add_csg_box(greybox, "HillBackRight", Vector3(14.0, 3.2, 7.0), veg, Vector3(12.2, 1.5, -11.5), Vector3(0.0, -22.0, 0.0))
			# Distant brick house on far left
			_add_csg_box(greybox, "DistantBrickHouse", Vector3(7.0, 4.8, 5.5), brick_tint, Vector3(-16.5, 2.4, -14.5), Vector3(0.0, 28.0, 0.0))
			_add_csg_box(greybox, "DistantBrickBase", Vector3(7.2, 1.2, 5.7), concrete, Vector3(-16.5, 0.6, -14.5), Vector3(0.0, 28.0, 0.0))
			# Cactus / prickly pear silhouette on left edge
			_add_csg_box(dressing, "CactusStem", Vector3(0.45, 1.4, 0.28), cactus_mat, Vector3(-10.8, 0.7, -5.8), Vector3(0.0, 15.0, -6.0))
			_add_csg_box(dressing, "CactusPadL", Vector3(0.55, 0.62, 0.22), cactus_mat, Vector3(-11.2, 1.35, -5.7), Vector3(0.0, 20.0, 18.0))
			_add_csg_box(dressing, "CactusPadR", Vector3(0.52, 0.60, 0.22), cactus_mat, Vector3(-10.4, 1.55, -5.9), Vector3(0.0, 12.0, -16.0))
			# Wooden pallet & tools near bench
			_add_csg_box(dressing, "WoodPallet", Vector3(2.2, 0.14, 1.2), wood, Vector3(-3.8, 0.07, -10.8), Vector3(0.0, 14.0, 0.0))
			_add_csg_box(dressing, "ShovelA", Vector3(0.08, 1.85, 0.08), iron, Vector3(3.4, 0.92, -10.2), Vector3(8.0, 0.0, -6.0))
			_add_csg_box(dressing, "ShovelB", Vector3(0.08, 1.85, 0.08), iron, Vector3(4.1, 0.92, -10.0), Vector3(-5.0, 0.0, 9.0))

			_add_prefab(dressing, "park_bench", Vector3(0.2, 0.0, -11.0), Vector3(0.0, 4.0, 0.0), Vector3.ONE * 1.15)
			_add_prefab(dressing, "street_lamp", Vector3(-6.2, 0.0, -10.6), Vector3(0.0, -24.0, 0.0), Vector3.ONE)
			CharacterModelBuilder.add_volumetric_cone(root, Vector3(-5.8, 5.1, -9.5), Color("#ffd89b"), 3.6, 5.4, 0.20)
			_add_prefab(dressing, "rock_cluster", Vector3(8.6, 0.0, -10.4), Vector3(0.0, -30.0, 0.0), Vector3.ONE * 1.25)
			for p in [
				Vector3(-11.0, 0.0, -11.5), Vector3(-4.5, 0.0, -14.2), Vector3(2.5, 0.0, -15.0),
				Vector3(8.8, 0.0, -13.6), Vector3(13.0, 0.0, -9.8), Vector3(-13.8, 0.0, -6.5)
			]:
				_add_prefab(dressing, "pine_tree", p, Vector3(0.0, p.x * 17.0, 0.0), Vector3.ONE * 1.15)

			var moon_dir := DirectionalLight3D.new()
			moon_dir.name = "MoonLight"
			moon_dir.rotation_degrees = Vector3(-42.0, -22.0, 0.0)
			moon_dir.light_color = Color("#b8d6ff")
			moon_dir.light_energy = 1.15
			moon_dir.shadow_enabled = false
			root.add_child(moon_dir)
			var spot := OmniLight3D.new()
			spot.name = "WaitingLampLight"
			spot.position = Vector3(-5.6, 4.9, -9.3)
			spot.light_color = Color("#ffcf87")
			spot.light_energy = 7.8
			spot.omni_range = 24.0
			spot.shadow_enabled = true
			root.add_child(spot)
			RenderPipeline2026.add_box_occluder(root, "Occ_ClearingBack", Vector3(22.0, 4.2, 1.2), Vector3(0.0, 2.1, -16.5))
			_add_embers(root, Color("#c8ffb8"), 55)

		"sala_attesa":
			bounds = 9.0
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
			var chevron_mat := ShaderMaterial.new()
			chevron_mat.shader = load("res://shaders/chevron_floor.gdshader")
			var stone := MaterialLibrary.get_material("stone")
			var iron := MaterialLibrary.get_material("rusted_iron")
			var curtain_mat := _make_tinted_library_mat("char_fabric", Color("#8e1118"), 0.86)
			var lamp_glow := CharacterModelBuilder.make_pbr_mat(Color("#fff0c4"), 0.12, 0.0, false, Color("#ffbe5c"), 5.5)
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
				_add_csg_box(greybox, "CrimsonCurtain_%d" % ci, spec["size"], curtain_mat, spec["pos"], spec["rot"], false)

			# Central stone elevator tower with stairs & iron gate at -Z
			_add_csg_box(greybox, "ElevatorTower", Vector3(3.6, 12.5, 2.8), stone, Vector3(0.0, 5.8, -13.4), Vector3.ZERO, false)
			_add_csg_box(greybox, "ElevatorStep1", Vector3(3.8, 0.35, 1.4), stone, Vector3(0.0, 0.17, -11.4), Vector3.ZERO, false)
			_add_csg_box(greybox, "ElevatorStep2", Vector3(3.2, 0.35, 0.9), stone, Vector3(0.0, 0.52, -11.8), Vector3.ZERO, false)
			_add_csg_box(greybox, "ElevatorGate", Vector3(1.9, 3.2, 0.16), iron, Vector3(0.0, 2.1, -11.95), Vector3.ZERO, false)
			# Side floating satellite islands in background
			for sx in [-15.5, 15.5]:
				_add_csg_box(greybox, "SideIsland_%.0f" % sx, Vector3(5.2, 1.1, 4.4), stone, Vector3(sx, 2.4, -10.0), Vector3.ZERO, false)
				_add_csg_box(dressing, "SideCurtain_%.0f" % sx, Vector3(4.0, 4.6, 0.25), curtain_mat, Vector3(sx, 5.2, -11.8), Vector3.ZERO, false)
				_add_csg_box(dressing, "SideLampShade_%.0f" % sx, Vector3(0.55, 0.6, 0.55), lamp_glow, Vector3(sx - signf(sx) * 1.4, 4.1, -9.0))

			# Two warm floor lamps flanking the elevator approach
			for lx in [-4.4, 4.4]:
				_add_csg_box(dressing, "FloorLampStem_%.1f" % lx, Vector3(0.08, 1.85, 0.08), iron, Vector3(lx, 0.92, -6.8))
				_add_csg_box(dressing, "FloorLampShade_%.1f" % lx, Vector3(0.42, 0.38, 0.42), lamp_glow, Vector3(lx, 1.98, -6.8))
				var l_warm := OmniLight3D.new()
				l_warm.position = Vector3(lx, 2.35, -6.5)
				l_warm.light_color = Color("#ffcf80")
				l_warm.light_energy = 4.2
				l_warm.omni_range = 15.0
				l_warm.shadow_enabled = false
				root.add_child(l_warm)
			_add_prefab(dressing, "stone_brazier", Vector3(-2.3, 0.0, -11.0), Vector3.ZERO, Vector3.ONE * 0.85)
			_add_prefab(dressing, "stone_brazier", Vector3(2.3, 0.0, -11.0), Vector3.ZERO, Vector3.ONE * 0.85)

			# Glowing red watcher eyes floating in the fog
			for eye_pos in [
				Vector3(-9.5, 4.8, -11.5), Vector3(-6.2, 6.2, -12.8), Vector3(-3.0, 3.8, -14.8),
				Vector3(3.2, 4.2, -14.8), Vector3(6.8, 6.0, -12.6), Vector3(9.8, 4.6, -11.2),
			]:
				_add_csg_box(dressing, "WatcherEyeL", Vector3(0.16, 0.09, 0.06), eye_glow, eye_pos + Vector3(-0.14, 0.0, 0.0))
				_add_csg_box(dressing, "WatcherEyeR", Vector3(0.16, 0.09, 0.06), eye_glow, eye_pos + Vector3(0.14, 0.0, 0.0))

			var key_top := OmniLight3D.new()
			key_top.name = "LodgeKeyLight"
			key_top.position = Vector3(0.0, 6.2, 2.8)
			key_top.light_color = Color("#ffe5d0")
			key_top.light_energy = 5.2
			key_top.omni_range = 24.0
			key_top.shadow_enabled = true
			root.add_child(key_top)
			RenderPipeline2026.add_box_occluder(root, "Occ_Elevator", Vector3(3.4, 10.0, 2.2), Vector3(0.0, 5.0, -13.4))
			_add_embers(root, Color("#d8d8e0"), 60, Vector3(11.0, 2.2, 9.0), Vector3(0.0, 1.0, -3.0))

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
			var wall_mat := MaterialLibrary.get_material("stone_interior")
			var rune_ring := CharacterModelBuilder.make_pbr_mat(Color("#ff8e2b"), 0.14, 0.2, false, Color("#ff8e2b"), 3.2)
			var owl_eye := CharacterModelBuilder.make_pbr_mat(Color("#ffe2a3"), 0.1, 0.0, false, Color("#ffb64d"), 6.0)

			_add_floor_disc(root, 10.4, stone, 8)
			# Concentric amber rune rings
			var torus_outer := TorusMesh.new()
			torus_outer.inner_radius = 7.45
			torus_outer.outer_radius = 7.72
			_add_mesh(dressing, torus_outer, rune_ring, Vector3(0.0, 0.03, 0.0), Vector3(90.0, 0.0, 0.0), "OuterRuneRing")
			var torus_inner := TorusMesh.new()
			torus_inner.inner_radius = 3.2
			torus_inner.outer_radius = 3.36
			_add_mesh(dressing, torus_inner, rune_ring, Vector3(0.0, 0.03, 0.0), Vector3(90.0, 0.0, 0.0), "InnerRuneRing")

			# Low carved octagonal curb around the ring outside fighting bounds
			for i in range(8):
				var ang := float(i) * TAU / 8.0 + PI / 8.0
				_add_csg_box(greybox, "RingCurb_%d" % i, Vector3(0.55, 0.72, 7.6), stone, Vector3(cos(ang) * 10.1, 0.34, sin(ang) * 10.1), Vector3(0.0, -rad_to_deg(ang), 0.0), false)

			# Giant owl statues on pedestals flanking the cave back
			for sx in [-5.8, 5.8]:
				var rot_y := 24.0 if sx < 0.0 else -24.0
				_add_csg_box(greybox, "OwlPedestal_%.0f" % sx, Vector3(2.8, 0.9, 2.4), stone, Vector3(sx, 0.45, -10.8), Vector3(0.0, rot_y, 0.0), false)
				var owl := _add_prefab(dressing, "owl_statue", Vector3(sx, 0.9, -10.8), Vector3(0.0, rot_y, 0.0), Vector3.ONE * 1.15)
				owl.name = "OwlStatue_%s" % ("L" if sx < 0.0 else "R")
				_add_csg_box(dressing, "OwlEyeGlowL_%.0f" % sx, Vector3(0.18, 0.12, 0.12), owl_eye, Vector3(sx - 0.24, 3.6, -9.9))
				_add_csg_box(dressing, "OwlEyeGlowR_%.0f" % sx, Vector3(0.18, 0.12, 0.12), owl_eye, Vector3(sx + 0.24, 3.6, -9.9))

			# Carved cave pillars & braziers along -Z and flanks
			for tx in [-8.6, 8.6]:
				_add_csg_box(greybox, "CavePillar_%.0f" % tx, Vector3(1.4, 7.5, 1.4), stone, Vector3(tx, 3.75, -8.8), Vector3.ZERO, false)
				_add_prefab(dressing, "stone_brazier", Vector3(tx * 0.92, 0.0, -6.2), Vector3.ZERO, Vector3.ONE)
				var flame := OmniLight3D.new()
				flame.position = Vector3(tx * 0.92, 2.6, -6.2)
				flame.light_color = Color("#ff8a2e")
				flame.light_energy = 5.4
				flame.omni_range = 18.0
				flame.shadow_enabled = false
				root.add_child(flame)
				CharacterModelBuilder.add_volumetric_cone(root, Vector3(tx * 0.92, 4.4, -6.2), Color("#ff9d3b"), 2.4, 5.2, 0.16)
			_add_csg_box(greybox, "CentralStalagmite", Vector3(1.6, 9.5, 1.6), stone, Vector3(0.0, 4.75, -14.2), Vector3.ZERO, false)

			var ring_fill := OmniLight3D.new()
			ring_fill.name = "CaveRingKey"
			ring_fill.position = Vector3(0.0, 5.8, 4.6)
			ring_fill.light_color = Color("#ffd09b")
			ring_fill.light_energy = 4.9
			ring_fill.omni_range = 24.0
			ring_fill.shadow_enabled = true
			root.add_child(ring_fill)

			var cave_wall := CylinderMesh.new()
			cave_wall.top_radius = 19.5
			cave_wall.bottom_radius = 17.5
			cave_wall.height = 13.5
			_add_mesh(greybox, cave_wall, wall_mat, Vector3(0.0, 6.2, 0.0), Vector3.ZERO, "CaveShell")

			# Modular toggleable metallic cage (Owl Cage / Open)
			var cage := _build_owl_cage_module(root, 9.45, 5.6, 8)
			cage.visible = cage_enabled

			RenderPipeline2026.add_box_occluder(root, "Occ_CaveBack", Vector3(26.0, 12.0, 1.4), Vector3(0.0, 6.0, -17.2))
			_add_embers(root, Color("#ff942e"), 85)

		"monastero_shadowslug":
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
			var wood := MaterialLibrary.get_material("wood_monastery")
			var concrete := MaterialLibrary.get_material("concrete")
			var iron := MaterialLibrary.get_material("rusted_iron")
			var sash_red := _make_tinted_library_mat("char_fabric", Color("#9a2620"), 0.85)
			var bag_mat := _make_tinted_library_mat("char_fabric", Color("#6a5844"), 0.90)
			var lantern_glow := CharacterModelBuilder.make_pbr_mat(Color("#ffd898"), 0.14, 0.0, false, Color("#ffaa42"), 4.6)

			_add_floor_disc(root, 12.8, stone, 32)
			# Monastery back walls framing the open double doorway to courtyard
			_add_csg_box(greybox, "BackWallLeft", Vector3(11.0, 7.6, 1.1), concrete, Vector3(-8.4, 3.8, -12.6), Vector3.ZERO, false)
			_add_csg_box(greybox, "BackWallRight", Vector3(11.0, 7.6, 1.1), concrete, Vector3(8.4, 3.8, -12.6), Vector3.ZERO, false)
			_add_csg_box(greybox, "DoorLintel", Vector3(6.8, 2.2, 1.2), wood, Vector3(0.0, 6.5, -12.6), Vector3.ZERO, false)
			_add_csg_box(greybox, "OpenDoorL", Vector3(0.18, 4.8, 1.9), wood, Vector3(-2.6, 2.4, -12.0), Vector3(0.0, 26.0, 0.0), false)
			_add_csg_box(greybox, "OpenDoorR", Vector3(0.18, 4.8, 1.9), wood, Vector3(2.6, 2.4, -12.0), Vector3(0.0, -26.0, 0.0), false)
			# Distant courtyard pagoda silhouette seen through the open door
			_add_csg_box(greybox, "CourtyardBackdrop", Vector3(14.0, 8.0, 0.8), _make_tinted_library_mat("concrete", Color("#b4bcb8"), 0.92), Vector3(0.0, 4.0, -22.5), Vector3.ZERO, false)
			_add_csg_box(greybox, "SideWallLeft", Vector3(1.1, 7.6, 20.0), concrete, Vector3(-13.6, 3.8, -4.0), Vector3.ZERO, false)
			_add_csg_box(greybox, "SideWallRight", Vector3(1.1, 7.6, 20.0), concrete, Vector3(13.6, 3.8, -4.0), Vector3.ZERO, false)
			# High wooden roof beam crossbars (well above camera spring)
			_add_csg_box(greybox, "CeilingBeamBack", Vector3(27.0, 0.65, 0.7), wood, Vector3(0.0, 7.6, -10.8), Vector3.ZERO, false)
			_add_csg_box(greybox, "CeilingBeamMid", Vector3(27.0, 0.65, 0.7), wood, Vector3(0.0, 7.6, -5.2), Vector3.ZERO, false)

			# Six timber columns wrapped with red sashes
			for cx in [-8.2, 8.2]:
				for cz in [-10.8, -5.2]:
					_add_csg_box(greybox, "TimberCol_%.0f_%.0f" % [cx, cz], Vector3(0.92, 7.6, 0.92), wood, Vector3(cx, 3.8, cz), Vector3.ZERO, false)
					_add_csg_box(dressing, "ColSash_%.0f_%.0f" % [cx, cz], Vector3(1.02, 0.8, 1.02), sash_red, Vector3(cx, 2.7, cz))

			# Guardian statues & incense braziers flanking the open door
			for sx in [-4.5, 4.5]:
				_add_csg_box(greybox, "GuardianPedestal_%.1f" % sx, Vector3(1.8, 0.85, 1.8), stone, Vector3(sx, 0.42, -10.6), Vector3.ZERO, false)
				_add_prefab(dressing, "owl_statue", Vector3(sx, 0.85, -10.6), Vector3(0.0, 12.0 if sx < 0.0 else -12.0, 0.0), Vector3.ONE * 0.95)
				_add_prefab(dressing, "stone_brazier", Vector3(sx * 0.62, 0.0, -10.4), Vector3.ZERO, Vector3.ONE * 0.82)

			# Hanging training bags
			for bx in [-6.8, 6.8]:
				_add_csg_box(dressing, "PunchBag_%.1f" % bx, Vector3(0.62, 1.75, 0.62), bag_mat, Vector3(bx, 2.85, -10.4))
				_add_csg_box(dressing, "PunchBagChain_%.1f" % bx, Vector3(0.08, 3.0, 0.08), iron, Vector3(bx, 5.2, -10.4))

			# Wooden Wing Chun dummy (Mook Yan Jong) on the right side
			_add_csg_box(dressing, "MookYanPost", Vector3(0.32, 1.75, 0.32), wood, Vector3(11.4, 0.88, -3.2))
			_add_csg_box(dressing, "MookYanFrame", Vector3(0.18, 1.25, 1.55), wood, Vector3(11.75, 0.85, -3.2))
			_add_csg_box(dressing, "MookYanArmA", Vector3(0.75, 0.12, 0.12), wood, Vector3(11.05, 1.32, -3.05), Vector3(0.0, 14.0, 0.0))
			_add_csg_box(dressing, "MookYanArmB", Vector3(0.75, 0.12, 0.12), wood, Vector3(11.05, 1.15, -3.35), Vector3(0.0, -14.0, 0.0))
			_add_csg_box(dressing, "MookYanLeg", Vector3(0.72, 0.14, 0.14), wood, Vector3(11.05, 0.56, -3.2), Vector3(0.0, 0.0, -18.0))

			# Weapon racks along left & right walls
			for rx in [-12.2, 12.2]:
				_add_csg_box(dressing, "WeaponRack_%.0f" % rx, Vector3(0.45, 1.2, 4.2), wood, Vector3(rx, 0.6, -6.5))
				for wi in range(4):
					_add_csg_box(dressing, "RackPole_%.0f_%d" % [rx, wi], Vector3(0.07, 2.25, 0.07), iron, Vector3(rx, 1.35, -8.0 + float(wi) * 1.0))

			# Front stone lanterns flanking the foreground
			for lx in [-9.8, 9.8]:
				_add_csg_box(dressing, "LanternBase_%.1f" % lx, Vector3(0.55, 1.6, 0.55), stone, Vector3(lx, 0.8, 1.2))
				_add_csg_box(dressing, "LanternGlow_%.1f" % lx, Vector3(0.38, 0.36, 0.38), lantern_glow, Vector3(lx, 1.75, 1.2))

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
			RenderPipeline2026.add_box_occluder(root, "Occ_MonasteryBackL", Vector3(10.5, 7.2, 1.0), Vector3(-8.4, 3.6, -12.6))
			RenderPipeline2026.add_box_occluder(root, "Occ_MonasteryBackR", Vector3(10.5, 7.2, 1.0), Vector3(8.4, 3.6, -12.6))
			_add_embers(root, Color("#ffdca6"), 40, Vector3(10.0, 2.0, 8.0), Vector3(0.0, 1.6, -3.5))

	_add_arena_walls(root, bounds)
	RenderPipeline2026.attach_arena_gi_nodes(root, env, resolved_id)
	RenderPipeline2026.apply_visibility_range(root, 88.0, 10.0)
	RenderPipeline2026.enforce_shadow_light_budget(root, RenderPipeline2026.MAX_SHADOW_LIGHTS_ARENA)
	return {
		"root": root,
		"env": env,
		"bounds_radius": bounds,
		"arena_id": resolved_id,
		"cage_enabled": cage_enabled if resolved_id == "owl_cave_arena" else false,
	}
