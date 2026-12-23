class_name CharacterModelBuilder
extends RefCounted

## Builder procedurale di materiali PBR moderni (Forward+), Environment ACES/Volumetrico
## e rig 3D stilizzati articolati per tutti i personaggi principali e Mokujin-X.
## Nessuna texture o asset esterno: tutto generato in-engine con dettaglio procedurale.

const OUTLINE_SHADER_PATH := "res://shaders/stylized_outline.gdshader"
static var _outline_material: ShaderMaterial = null
static var _fabric_normal: NoiseTexture2D = null
static var _concrete_normal: NoiseTexture2D = null
static var _metal_roughness: NoiseTexture2D = null

static func get_outline_material() -> ShaderMaterial:
	if _outline_material == null:
		var shader: Shader = load(OUTLINE_SHADER_PATH)
		_outline_material = ShaderMaterial.new()
		_outline_material.shader = shader
		_outline_material.set_shader_parameter("outline_color", Color(0.02, 0.03, 0.03, 1.0))
		_outline_material.set_shader_parameter("outline_width", 0.016)
	return _outline_material

static func get_fabric_normal_tex() -> NoiseTexture2D:
	if _fabric_normal == null:
		var noise := FastNoiseLite.new()
		noise.seed = 42
		noise.frequency = 0.08
		noise.fractal_octaves = 3
		_fabric_normal = NoiseTexture2D.new()
		_fabric_normal.width = 256
		_fabric_normal.height = 256
		_fabric_normal.seamless = true
		_fabric_normal.as_normal_map = true
		_fabric_normal.bump_strength = 1.6
		_fabric_normal.noise = noise
	return _fabric_normal

static func get_concrete_normal_tex() -> NoiseTexture2D:
	if _concrete_normal == null:
		var noise := FastNoiseLite.new()
		noise.seed = 108
		noise.frequency = 0.035
		noise.fractal_octaves = 5
		_concrete_normal = NoiseTexture2D.new()
		_concrete_normal.width = 256
		_concrete_normal.height = 256
		_concrete_normal.seamless = true
		_concrete_normal.as_normal_map = true
		_concrete_normal.bump_strength = 3.2
		_concrete_normal.noise = noise
	return _concrete_normal

static func get_metal_roughness_tex() -> NoiseTexture2D:
	if _metal_roughness == null:
		var noise := FastNoiseLite.new()
		noise.seed = 777
		noise.frequency = 0.06
		noise.fractal_octaves = 4
		_metal_roughness = NoiseTexture2D.new()
		_metal_roughness.width = 256
		_metal_roughness.height = 256
		_metal_roughness.seamless = true
		_metal_roughness.noise = noise
	return _metal_roughness

static func make_pbr_mat(
	color: Color,
	roughness: float = 0.55,
	metallic: float = 0.0,
	with_outline: bool = true,
	emission_color: Color = Color.BLACK,
	emission_energy: float = 0.0,
	use_fabric_normal: bool = false,
	use_concrete_normal: bool = false
) -> StandardMaterial3D:
	var mat := StandardMaterial3D.new()
	mat.albedo_color = color
	mat.roughness = roughness
	mat.metallic = metallic
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS
	mat.rim_enabled = true
	mat.rim = 0.28
	mat.rim_tint = 0.55
	if use_fabric_normal:
		mat.normal_enabled = true
		mat.normal_scale = 0.45
		mat.normal_texture = get_fabric_normal_tex()
	elif use_concrete_normal:
		mat.normal_enabled = true
		mat.normal_scale = 0.85
		mat.normal_texture = get_concrete_normal_tex()
	if emission_energy > 0.0:
		mat.emission_enabled = true
		mat.emission = emission_color
		mat.emission_energy_multiplier = emission_energy
	if with_outline:
		mat.set_meta("supports_outline", true)
		mat.next_pass = get_outline_material() if GameState.outline_enabled else null
	return mat

static func apply_outline_setting(root: Node, enabled: bool) -> void:
	if root is MeshInstance3D:
		var mi := root as MeshInstance3D
		if mi.material_override is StandardMaterial3D:
			var sm := mi.material_override as StandardMaterial3D
			if sm.has_meta("supports_outline"):
				sm.next_pass = get_outline_material() if enabled else null
		var mesh := mi.mesh
		if mesh != null:
			for i in range(mesh.get_surface_count()):
				var sm := mi.get_active_material(i)
				if sm is StandardMaterial3D and sm.has_meta("supports_outline"):
					sm.next_pass = get_outline_material() if enabled else null
	for child in root.get_children():
		apply_outline_setting(child, enabled)

static func create_modern_environment(
	bg_color: Color,
	ambient_color: Color,
	ambient_energy: float,
	fog_color: Color,
	fog_density: float = 0.018
) -> Environment:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = bg_color
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = ambient_color
	env.ambient_light_energy = ambient_energy
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.08
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.10

	env.glow_normalized = false
	env.glow_intensity = 0.72
	env.glow_strength = 0.95
	env.glow_bloom = 0.22
	env.glow_hdr_threshold = 0.92
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT

	env.ssao_radius = 1.2
	env.ssao_intensity = 1.8

	env.volumetric_fog_albedo = fog_color
	env.volumetric_fog_density = fog_density
	env.volumetric_fog_emission = fog_color * 0.14
	env.volumetric_fog_emission_energy = 0.45
	env.volumetric_fog_anisotropy = 0.55

	apply_environment_settings(env)
	return env

static func apply_environment_settings(env: Environment) -> void:
	if env == null:
		return
	env.glow_enabled = GameState.bloom_enabled
	env.ssao_enabled = GameState.ssao_enabled
	env.volumetric_fog_enabled = GameState.volumetric_fog_enabled

static func _add_part(
	parent: Node3D,
	part_name: String,
	mesh: Mesh,
	mat: Material,
	pos: Vector3,
	rot_deg: Vector3 = Vector3.ZERO
) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = part_name
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation_degrees = rot_deg
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
	parent.add_child(mi)
	return mi

static func _box(size: Vector3) -> BoxMesh:
	var m := BoxMesh.new()
	m.size = size
	return m

static func _capsule(radius: float, height: float, radial_segs: int = 20) -> CapsuleMesh:
	var m := CapsuleMesh.new()
	m.radius = radius
	m.height = height
	m.radial_segments = radial_segs
	m.rings = 8
	return m

static func _sphere(radius: float, segs: int = 20) -> SphereMesh:
	var m := SphereMesh.new()
	m.radius = radius
	m.height = radius * 2.0
	m.radial_segments = segs
	m.rings = int(segs / 2)
	return m

static func _cyl(top_r: float, bot_r: float, height: float, segs: int = 20) -> CylinderMesh:
	var m := CylinderMesh.new()
	m.top_radius = top_r
	m.bottom_radius = bot_r
	m.height = height
	m.radial_segments = segs
	return m

static func build_character(char_id: String) -> Node3D:
	var root := Node3D.new()
	root.name = "Rig_" + char_id

	var body_pivot := Node3D.new()
	body_pivot.name = "BodyPivot"
	root.add_child(body_pivot)

	var head_pivot := Node3D.new()
	head_pivot.name = "HeadPivot"
	head_pivot.position = Vector3(0.0, 1.48, 0.0)
	body_pivot.add_child(head_pivot)

	var left_arm := Node3D.new()
	left_arm.name = "LeftArm"
	left_arm.position = Vector3(-0.34, 1.18, 0.0)
	body_pivot.add_child(left_arm)

	var right_arm := Node3D.new()
	right_arm.name = "RightArm"
	right_arm.position = Vector3(0.34, 1.18, 0.0)
	body_pivot.add_child(right_arm)

	var left_leg := Node3D.new()
	left_leg.name = "LeftLeg"
	left_leg.position = Vector3(-0.14, 0.68, 0.0)
	body_pivot.add_child(left_leg)

	var right_leg := Node3D.new()
	right_leg.name = "RightLeg"
	right_leg.position = Vector3(0.14, 0.68, 0.0)
	body_pivot.add_child(right_leg)

	var skin_warm := make_pbr_mat(Color("#d9a986"), 0.58, 0.0)
	var dark_boot := make_pbr_mat(Color("#15181c"), 0.42, 0.15)
	var white_eye := make_pbr_mat(Color("#f4fbff"), 0.18, 0.0, false, Color("#d8f2ff"), 3.2)
	var red_eye := make_pbr_mat(Color("#ff1f3d"), 0.12, 0.0, false, Color("#ff1f3d"), 4.2)

	match char_id:
		"nastysean":
			var tee := make_pbr_mat(Color("#eef2f5"), 0.72, 0.0, true, Color.BLACK, 0.0, true)
			var cargo := make_pbr_mat(Color("#e86614"), 0.66, 0.0, true, Color.BLACK, 0.0, true)
			var beanie := make_pbr_mat(Color("#181a1e"), 0.85, 0.0, true, Color.BLACK, 0.0, true)
			var gold := make_pbr_mat(Color("#ffd15c"), 0.22, 0.92, true)
			var straw := make_pbr_mat(Color("#e8c85b"), 0.65, 0.0, false)

			_add_part(body_pivot, "Torso", _capsule(0.24, 0.62), tee, Vector3(0, 1.0, 0))
			_add_part(body_pivot, "GoldChain", _cyl(0.18, 0.19, 0.055), gold, Vector3(0, 1.24, 0.03), Vector3(14, 0, 0))
			_add_part(head_pivot, "Head", _sphere(0.22), skin_warm, Vector3(0, 0.05, 0))
			_add_part(head_pivot, "Beanie", _sphere(0.235), beanie, Vector3(0, 0.12, -0.01))
			_add_part(head_pivot, "WheatStraw", _cyl(0.012, 0.012, 0.26, 8), straw, Vector3(0.09, -0.02, -0.24), Vector3(78, 22, 0))
			_add_part(head_pivot, "EyeL", _sphere(0.026, 12), dark_boot, Vector3(-0.075, 0.05, -0.195))
			_add_part(head_pivot, "EyeR", _sphere(0.026, 12), dark_boot, Vector3(0.075, 0.05, -0.195))
			_add_part(left_arm, "Arm", _capsule(0.085, 0.50), skin_warm, Vector3(0, -0.22, 0))
			_add_part(right_arm, "Arm", _capsule(0.085, 0.50), skin_warm, Vector3(0, -0.22, 0))
			_add_part(left_leg, "Leg", _capsule(0.11, 0.56), cargo, Vector3(0, -0.28, 0))
			_add_part(right_leg, "Leg", _capsule(0.11, 0.56), cargo, Vector3(0, -0.28, 0))
			_add_part(left_leg, "Boot", _box(Vector3(0.18, 0.12, 0.30)), dark_boot, Vector3(0, -0.60, -0.05))
			_add_part(right_leg, "Boot", _box(Vector3(0.18, 0.12, 0.30)), dark_boot, Vector3(0, -0.60, -0.05))

		"sansqlv":
			var hoodie := make_pbr_mat(Color("#15191c"), 0.80, 0.0, true, Color.BLACK, 0.0, true)
			var pants := make_pbr_mat(Color("#202624"), 0.78, 0.0, true, Color.BLACK, 0.0, true)
			var shadow_face := make_pbr_mat(Color("#080a0b"), 0.90, 0.0, true)
			var pale_grin := make_pbr_mat(Color("#b6ffca"), 0.25, 0.0, false, Color("#5cff88"), 2.4)
			var bone := make_pbr_mat(Color("#e6eedf"), 0.34, 0.1, true, Color("#3bff78"), 0.45)

			body_pivot.scale = Vector3(1.16, 1.06, 1.16)
			_add_part(body_pivot, "Torso", _capsule(0.28, 0.68), hoodie, Vector3(0, 1.02, 0))
			_add_part(body_pivot, "Hood", _sphere(0.27), hoodie, Vector3(0, 1.48, 0.02))
			_add_part(head_pivot, "ShadowFace", _sphere(0.205), shadow_face, Vector3(0, 0.04, -0.03))
			_add_part(head_pivot, "Grin", _box(Vector3(0.18, 0.038, 0.04)), pale_grin, Vector3(0, -0.03, -0.205))
			_add_part(left_arm, "Arm", _capsule(0.105, 0.56), hoodie, Vector3(0, -0.24, 0))
			_add_part(right_arm, "Arm", _capsule(0.105, 0.56), hoodie, Vector3(0, -0.24, 0))
			_add_part(left_leg, "Leg", _capsule(0.125, 0.58), pants, Vector3(0, -0.28, 0))
			_add_part(right_leg, "Leg", _capsule(0.125, 0.58), pants, Vector3(0, -0.28, 0))
			_add_part(left_leg, "Boot", _box(Vector3(0.21, 0.14, 0.33)), dark_boot, Vector3(0, -0.60, -0.05))
			_add_part(right_leg, "Boot", _box(Vector3(0.21, 0.14, 0.33)), dark_boot, Vector3(0, -0.60, -0.05))
			# Spine d'osso sulle spalle (visibili in attacco pesante / aura)
			var spikes := Node3D.new()
			spikes.name = "BoneSpikes"
			spikes.visible = false
			body_pivot.add_child(spikes)
			_add_part(spikes, "SpikeL", _cyl(0.01, 0.075, 0.62, 10), bone, Vector3(-0.34, 1.44, 0.05), Vector3(0, 0, 32))
			_add_part(spikes, "SpikeR", _cyl(0.01, 0.075, 0.62, 10), bone, Vector3(0.34, 1.44, 0.05), Vector3(0, 0, -32))
			_add_part(spikes, "SpikeC", _cyl(0.01, 0.06, 0.55, 10), bone, Vector3(0.0, 1.50, 0.28), Vector3(-28, 0, 0))

		"aledez":
			var tank := make_pbr_mat(Color("#f0f0f5"), 0.68, 0.0, true, Color.BLACK, 0.0, true)
			var jeans := make_pbr_mat(Color("#2a4a7d"), 0.76, 0.0, true, Color.BLACK, 0.0, true)
			var glasses := make_pbr_mat(Color("#12101a"), 0.10, 0.85, false, Color("#c85cff"), 1.6)
			var plasma_metal := make_pbr_mat(Color("#252936"), 0.26, 0.86, true)
			var plasma_core := make_pbr_mat(Color("#d966ff"), 0.10, 0.0, false, Color("#d966ff"), 3.8)
			var hair := make_pbr_mat(Color("#1e1b18"), 0.75, 0.0, true)

			_add_part(body_pivot, "Torso", _capsule(0.21, 0.60), tank, Vector3(0, 1.0, 0))
			_add_part(head_pivot, "Head", _sphere(0.21), skin_warm, Vector3(0, 0.05, 0))
			_add_part(head_pivot, "Hair", _box(Vector3(0.38, 0.16, 0.36)), hair, Vector3(0, 0.20, 0.02))
			_add_part(head_pivot, "Glasses", _box(Vector3(0.34, 0.095, 0.08)), glasses, Vector3(0, 0.065, -0.19))
			_add_part(left_arm, "Arm", _capsule(0.075, 0.50), skin_warm, Vector3(0, -0.22, 0))
			_add_part(right_arm, "Arm", _capsule(0.075, 0.50), skin_warm, Vector3(0, -0.22, 0))
			_add_part(right_arm, "PlasmaGun", _box(Vector3(0.09, 0.13, 0.38)), plasma_metal, Vector3(0.02, -0.44, -0.18))
			_add_part(right_arm, "PlasmaCoil", _cyl(0.036, 0.036, 0.20, 12), plasma_core, Vector3(0.02, -0.42, -0.28), Vector3(90, 0, 0))
			_add_part(left_leg, "Leg", _capsule(0.115, 0.56), jeans, Vector3(0, -0.28, 0))
			_add_part(right_leg, "Leg", _capsule(0.115, 0.56), jeans, Vector3(0, -0.28, 0))
			_add_part(left_leg, "Shoe", _box(Vector3(0.17, 0.11, 0.28)), tank, Vector3(0, -0.60, -0.04))
			_add_part(right_leg, "Shoe", _box(Vector3(0.17, 0.11, 0.28)), tank, Vector3(0, -0.60, -0.04))

		"manuelito":
			var cloak := make_pbr_mat(Color("#12131c"), 0.72, 0.05, true, Color.BLACK, 0.0, true)
			var rune_trim := make_pbr_mat(Color("#3fa6ff"), 0.15, 0.2, false, Color("#3fa6ff"), 2.8)
			var skull_mat := make_pbr_mat(Color("#e8dfd2"), 0.42, 0.05, true)
			var mullet := make_pbr_mat(Color("#251a14"), 0.75, 0.0, true)

			_add_part(body_pivot, "Torso", _capsule(0.22, 0.60), cloak, Vector3(0, 1.0, 0))
			_add_part(body_pivot, "Cape", _cyl(0.24, 0.46, 0.96, 12), cloak, Vector3(0, 0.80, 0.14), Vector3(12, 0, 0))
			_add_part(body_pivot, "RuneBelt", _cyl(0.23, 0.24, 0.055), rune_trim, Vector3(0, 0.76, 0.0))
			_add_part(body_pivot, "GoatSkull", _sphere(0.10, 12), skull_mat, Vector3(0.14, 0.72, -0.22))
			_add_part(head_pivot, "Head", _sphere(0.21), skin_warm, Vector3(0, 0.05, 0))
			_add_part(head_pivot, "Mullet", _box(Vector3(0.36, 0.34, 0.24)), mullet, Vector3(0, 0.02, 0.16))
			_add_part(head_pivot, "EyeL", _sphere(0.032, 12), white_eye, Vector3(-0.075, 0.055, -0.19))
			_add_part(head_pivot, "EyeR", _sphere(0.032, 12), white_eye, Vector3(0.075, 0.055, -0.19))
			_add_part(left_arm, "Arm", _capsule(0.08, 0.50), cloak, Vector3(0, -0.22, 0))
			_add_part(right_arm, "Arm", _capsule(0.08, 0.50), cloak, Vector3(0, -0.22, 0))
			_add_part(right_arm, "RuneOrb", _sphere(0.075, 14), rune_trim, Vector3(0, -0.48, -0.12))
			_add_part(left_leg, "Leg", _capsule(0.10, 0.56), cloak, Vector3(0, -0.28, 0))
			_add_part(right_leg, "Leg", _capsule(0.10, 0.56), cloak, Vector3(0, -0.28, 0))
			_add_part(left_leg, "Boot", _box(Vector3(0.17, 0.12, 0.28)), dark_boot, Vector3(0, -0.60, -0.04))
			_add_part(right_leg, "Boot", _box(Vector3(0.17, 0.12, 0.28)), dark_boot, Vector3(0, -0.60, -0.04))

		"sonny_sawjer":
			var dark_jacket := make_pbr_mat(Color("#1f0f14"), 0.52, 0.15, true, Color.BLACK, 0.0, true)
			var blood_pants := make_pbr_mat(Color("#6b111c"), 0.45, 0.05, true, Color.BLACK, 0.0, true)
			var pale_skin := make_pbr_mat(Color("#cbb7ad"), 0.52, 0.0, true)
			var saw_body := make_pbr_mat(Color("#ff5b14"), 0.28, 0.42, true)
			var saw_blade := make_pbr_mat(Color("#b6c0c8"), 0.22, 0.94, true)
			var mouth_glow := make_pbr_mat(Color("#ff1f3d"), 0.15, 0.0, false, Color("#ff1f3d"), 2.4)

			body_pivot.scale = Vector3(1.06, 1.04, 1.06)
			_add_part(body_pivot, "Torso", _capsule(0.25, 0.64), dark_jacket, Vector3(0, 1.0, 0))
			_add_part(body_pivot, "ChestMaw", _box(Vector3(0.26, 0.10, 0.06)), mouth_glow, Vector3(0, 1.02, -0.24))
			_add_part(head_pivot, "Head", _sphere(0.225), pale_skin, Vector3(0, 0.05, 0))
			_add_part(head_pivot, "EyeL", _sphere(0.036, 12), red_eye, Vector3(-0.08, 0.06, -0.20))
			_add_part(head_pivot, "EyeR", _sphere(0.036, 12), red_eye, Vector3(0.08, 0.06, -0.20))
			_add_part(head_pivot, "JaggedGrin", _box(Vector3(0.24, 0.048, 0.05)), mouth_glow, Vector3(0, -0.045, -0.21))
			_add_part(left_arm, "Arm", _capsule(0.09, 0.52), pale_skin, Vector3(0, -0.22, 0))
			_add_part(right_arm, "Arm", _capsule(0.09, 0.52), pale_skin, Vector3(0, -0.22, 0))
			# Motosega arancione iconica
			_add_part(right_arm, "ChainsawMotor", _box(Vector3(0.20, 0.22, 0.34)), saw_body, Vector3(0.02, -0.44, -0.18))
			_add_part(right_arm, "ChainsawBlade", _box(Vector3(0.05, 0.16, 0.78)), saw_blade, Vector3(0.02, -0.42, -0.68))
			_add_part(left_leg, "Leg", _capsule(0.115, 0.56), blood_pants, Vector3(0, -0.28, 0))
			_add_part(right_leg, "Leg", _capsule(0.115, 0.56), blood_pants, Vector3(0, -0.28, 0))
			_add_part(left_leg, "Boot", _box(Vector3(0.19, 0.13, 0.31)), dark_boot, Vector3(0, -0.60, -0.05))
			_add_part(right_leg, "Boot", _box(Vector3(0.19, 0.13, 0.31)), dark_boot, Vector3(0, -0.60, -0.05))

		"mokujin":
			var wood := make_pbr_mat(Color("#9e6b3f"), 0.78, 0.0, true, Color.BLACK, 0.0, false, true)
			var flesh := make_pbr_mat(Color("#541322"), 0.24, 0.10, true, Color("#8a0f2b"), 0.35)
			var sclera := make_pbr_mat(Color("#f2ece1"), 0.12, 0.0, true, Color("#ffdad0"), 0.45)
			var iris := make_pbr_mat(Color("#ff2947"), 0.08, 0.0, false, Color("#ff2947"), 3.2)

			_add_part(body_pivot, "Torso", _cyl(0.24, 0.20, 0.78, 16), wood, Vector3(0, 1.0, 0))
			_add_part(head_pivot, "Head", _cyl(0.20, 0.19, 0.40, 16), wood, Vector3(0, 0.12, 0))
			_add_part(head_pivot, "Nose", _cyl(0.025, 0.04, 0.14, 10), wood, Vector3(0, 0.10, -0.22), Vector3(90, 0, 0))
			_add_part(left_arm, "Arm", _cyl(0.085, 0.075, 0.62, 12), wood, Vector3(0, -0.24, 0))
			_add_part(right_arm, "Arm", _cyl(0.085, 0.075, 0.62, 12), wood, Vector3(0, -0.24, 0))
			_add_part(left_leg, "Leg", _cyl(0.095, 0.085, 0.66, 12), wood, Vector3(0, -0.32, 0))
			_add_part(right_leg, "Leg", _cyl(0.095, 0.085, 0.66, 12), wood, Vector3(0, -0.32, 0))
			# Occhio gigante infetto sulla spalla sinistra + tentacoli
			_add_part(body_pivot, "InfectedEyeBase", _sphere(0.165, 18), sclera, Vector3(-0.30, 1.38, -0.08))
			_add_part(body_pivot, "InfectedIris", _sphere(0.075, 14), iris, Vector3(-0.32, 1.38, -0.22))
			_add_part(body_pivot, "Tentacle1", _cyl(0.015, 0.065, 0.72, 10), flesh, Vector3(0.28, 1.28, 0.16), Vector3(-25, 18, -36))
			_add_part(body_pivot, "Tentacle2", _cyl(0.012, 0.055, 0.64, 10), flesh, Vector3(-0.24, 0.92, 0.22), Vector3(32, -20, 42))
			_add_part(body_pivot, "Tentacle3", _cyl(0.015, 0.05, 0.54, 10), flesh, Vector3(0.16, 1.48, 0.22), Vector3(-42, 0, -18))

		_:
			var fallback := make_pbr_mat(Color("#4e7a5e"), 0.5, 0.2, true)
			_add_part(body_pivot, "Torso", _capsule(0.24, 0.64), fallback, Vector3(0, 1.0, 0))
			_add_part(head_pivot, "Head", _sphere(0.22), fallback, Vector3(0, 0.05, 0))

	return root

static func animate_rig(rig: Node3D, state: String, time_sec: float) -> void:
	if rig == null:
		return
	var body := rig.get_node_or_null("BodyPivot") as Node3D
	var head := rig.get_node_or_null("BodyPivot/HeadPivot") as Node3D
	var l_arm := rig.get_node_or_null("BodyPivot/LeftArm") as Node3D
	var r_arm := rig.get_node_or_null("BodyPivot/RightArm") as Node3D
	var l_leg := rig.get_node_or_null("BodyPivot/LeftLeg") as Node3D
	var r_leg := rig.get_node_or_null("BodyPivot/RightLeg") as Node3D
	if body == null:
		return

	match state:
		"run":
			var swing := sin(time_sec * 12.0)
			body.position.y = absf(swing) * 0.065
			body.rotation.x = -0.14
			if l_arm: l_arm.rotation.x = swing * 0.72
			if r_arm: r_arm.rotation.x = -swing * 0.72
			if l_leg: l_leg.rotation.x = -swing * 0.78
			if r_leg: r_leg.rotation.x = swing * 0.78
			if head: head.rotation.x = 0.08
		"jump":
			body.position.y = 0.06
			body.rotation.x = -0.06
			if l_arm: l_arm.rotation.x = -0.85
			if r_arm: r_arm.rotation.x = -0.85
			if l_leg: l_leg.rotation.x = 0.45
			if r_leg: r_leg.rotation.x = -0.35
		"attack":
			body.position.y = -0.04
			body.rotation.x = -0.22
			if l_arm: l_arm.rotation.x = 0.4
			if r_arm: r_arm.rotation.x = -1.35
			if l_leg: l_leg.rotation.x = -0.3
			if r_leg: r_leg.rotation.x = 0.45
		"hit":
			body.position.y = 0.02
			body.rotation.x = 0.28
			body.rotation.z = sin(time_sec * 35.0) * 0.16
			if l_arm: l_arm.rotation.x = -0.45
			if r_arm: r_arm.rotation.x = -0.65
		_:
			var breathe := sin(time_sec * 2.4)
			body.position.y = breathe * 0.024
			body.rotation.x = 0.0
			body.rotation.z = 0.0
			if l_arm: l_arm.rotation.x = breathe * 0.07
			if r_arm: r_arm.rotation.x = -breathe * 0.07
			if l_leg: l_leg.rotation.x = 0.0
			if r_leg: r_leg.rotation.x = 0.0
			if head: head.rotation.x = breathe * 0.03
