class_name CharacterModelBuilder
extends RefCounted

## Builder procedurale di materiali PBR moderni (Forward+), Environment ACES/Volumetrico,
## cielo stellato procedurale e rig 3D stilizzati multi-parte per personaggi principali,
## forme Grip/Risveglio, sfidanti ospiti del Torneo e Mokujin-X.

const OUTLINE_SHADER_PATH := "res://shaders/stylized_outline.gdshader"
static var _outline_material: ShaderMaterial = null
static var _fabric_normal: NoiseTexture2D = null
static var _concrete_normal: NoiseTexture2D = null

static func get_outline_material() -> ShaderMaterial:
	if _outline_material == null:
		var shader: Shader = load(OUTLINE_SHADER_PATH)
		_outline_material = ShaderMaterial.new()
		_outline_material.shader = shader
		_outline_material.set_shader_parameter("outline_color", Color(0.02, 0.03, 0.03, 1.0))
		_outline_material.set_shader_parameter("outline_width", 0.015)
	return _outline_material

static func get_fabric_normal_tex() -> NoiseTexture2D:
	if _fabric_normal == null:
		var noise := FastNoiseLite.new()
		noise.seed = 42
		noise.frequency = 0.09
		noise.fractal_octaves = 3
		_fabric_normal = NoiseTexture2D.new()
		_fabric_normal.width = 256
		_fabric_normal.height = 256
		_fabric_normal.seamless = true
		_fabric_normal.as_normal_map = true
		_fabric_normal.bump_strength = 1.8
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
	mat.rim = 0.34
	mat.rim_tint = 0.62
	if use_fabric_normal:
		mat.normal_enabled = true
		mat.normal_scale = 0.52
		mat.normal_texture = get_fabric_normal_tex()
	elif use_concrete_normal:
		mat.normal_enabled = true
		mat.normal_scale = 0.90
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
	env.tonemap_exposure = 1.10
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.10
	env.adjustment_saturation = 1.12

	env.glow_normalized = false
	env.glow_intensity = 0.78
	env.glow_strength = 0.98
	env.glow_bloom = 0.24
	env.glow_hdr_threshold = 0.90
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT

	env.ssao_radius = 1.25
	env.ssao_intensity = 1.9

	env.volumetric_fog_albedo = fog_color
	env.volumetric_fog_density = fog_density
	env.volumetric_fog_emission = fog_color * 0.14
	env.volumetric_fog_emission_energy = 0.45
	env.volumetric_fog_anisotropy = 0.55

	apply_environment_settings(env)
	return env

static func create_sky_environment(
	sky_top: Color,
	sky_horizon: Color,
	ground_color: Color,
	ambient_energy: float = 0.42,
	fog_color: Color = Color("#13222e"),
	fog_density: float = 0.012
) -> Environment:
	var env := create_modern_environment(sky_top, sky_horizon, ambient_energy, fog_color, fog_density)
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = sky_top
	sky_mat.sky_horizon_color = sky_horizon
	sky_mat.ground_bottom_color = ground_color
	sky_mat.ground_horizon_color = sky_horizon * 0.75
	sky_mat.sun_angle_max = 12.0
	var sky := Sky.new()
	sky.sky_material = sky_mat
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = ambient_energy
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

static func _capsule(radius: float, height: float, radial_segs: int = 22) -> CapsuleMesh:
	var m := CapsuleMesh.new()
	m.radius = radius
	m.height = height
	m.radial_segments = radial_segs
	m.rings = 8
	return m

static func _sphere(radius: float, segs: int = 22) -> SphereMesh:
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

static func _add_katana(parent: Node3D, pos: Vector3, rot_deg: Vector3, glow_color: Color = Color("#d8ecff")) -> void:
	var hilt_mat := make_pbr_mat(Color("#1e1a18"), 0.72, 0.2, true)
	var guard_mat := make_pbr_mat(Color("#d4af37"), 0.25, 0.9, true)
	var blade_mat := make_pbr_mat(Color("#dce6f2"), 0.14, 0.95, true, glow_color, 0.45)
	var k := Node3D.new()
	k.name = "Katana"
	k.position = pos
	k.rotation_degrees = rot_deg
	parent.add_child(k)
	_add_part(k, "Hilt", _cyl(0.024, 0.026, 0.30, 10), hilt_mat, Vector3(0, 0, 0.06), Vector3(90, 0, 0))
	_add_part(k, "Tsuba", _cyl(0.075, 0.075, 0.025, 12), guard_mat, Vector3(0, 0, -0.09), Vector3(90, 0, 0))
	_add_part(k, "Blade", _box(Vector3(0.018, 0.065, 1.15)), blade_mat, Vector3(0, 0, -0.66))

static func _add_conical_hat(parent: Node3D, color: Color) -> void:
	var hat_mat := make_pbr_mat(color, 0.76, 0.05, true, Color.BLACK, 0.0, true)
	_add_part(parent, "ConicalHat", _cyl(0.04, 0.56, 0.28, 18), hat_mat, Vector3(0, 0.26, 0.0))

static func build_character(char_id: String, form_id: String = "") -> Node3D:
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
	left_arm.position = Vector3(-0.35, 1.20, 0.0)
	body_pivot.add_child(left_arm)

	var right_arm := Node3D.new()
	right_arm.name = "RightArm"
	right_arm.position = Vector3(0.35, 1.20, 0.0)
	body_pivot.add_child(right_arm)

	var left_leg := Node3D.new()
	left_leg.name = "LeftLeg"
	left_leg.position = Vector3(-0.14, 0.68, 0.0)
	body_pivot.add_child(left_leg)

	var right_leg := Node3D.new()
	right_leg.name = "RightLeg"
	right_leg.position = Vector3(0.14, 0.68, 0.0)
	body_pivot.add_child(right_leg)

	var skin_warm := make_pbr_mat(Color("#d9a986"), 0.56, 0.0)
	var dark_boot := make_pbr_mat(Color("#15181c"), 0.36, 0.18)
	var white_eye := make_pbr_mat(Color("#f4fbff"), 0.16, 0.0, false, Color("#d8f2ff"), 3.4)
	var red_eye := make_pbr_mat(Color("#ff1f3d"), 0.10, 0.0, false, Color("#ff1f3d"), 4.6)

	match char_id:
		"nastysean":
			var tee := make_pbr_mat(Color("#f0f4f7") if form_id != "nasty_katana_grip" else Color("#d94c1a"), 0.70, 0.0, true, Color.BLACK, 0.0, true)
			var cargo := make_pbr_mat(Color("#e86614") if form_id != "nasty_katana_grip" else Color("#241b1a"), 0.64, 0.0, true, Color.BLACK, 0.0, true)
			var beanie := make_pbr_mat(Color("#181a1e"), 0.85, 0.0, true, Color.BLACK, 0.0, true)
			var gold := make_pbr_mat(Color("#ffd15c"), 0.20, 0.94, true)
			var straw := make_pbr_mat(Color("#e8c85b"), 0.62, 0.0, false)

			_add_part(body_pivot, "Torso", _capsule(0.24, 0.56), tee, Vector3(0, 1.03, 0))
			_add_part(body_pivot, "Waist", _cyl(0.21, 0.22, 0.16), dark_boot, Vector3(0, 0.72, 0))
			_add_part(body_pivot, "ShoulderL", _sphere(0.11, 14), tee, Vector3(-0.30, 1.22, 0))
			_add_part(body_pivot, "ShoulderR", _sphere(0.11, 14), tee, Vector3(0.30, 1.22, 0))
			_add_part(body_pivot, "GoldChain", _cyl(0.18, 0.19, 0.055), gold, Vector3(0, 1.25, 0.03), Vector3(14, 0, 0))
			_add_part(head_pivot, "Head", _sphere(0.22), skin_warm, Vector3(0, 0.05, 0))
			_add_part(head_pivot, "WheatStraw", _cyl(0.012, 0.012, 0.28, 8), straw, Vector3(0.09, -0.02, -0.25), Vector3(78, 22, 0))
			_add_part(head_pivot, "EyeL", _sphere(0.026, 12), dark_boot, Vector3(-0.075, 0.05, -0.195))
			_add_part(head_pivot, "EyeR", _sphere(0.026, 12), dark_boot, Vector3(0.075, 0.05, -0.195))
			if form_id == "nasty_katana_grip":
				_add_conical_hat(head_pivot, Color("#c99d4a"))
				_add_katana(right_arm, Vector3(0.02, -0.46, -0.14), Vector3(10, 0, 0), Color("#ff9833"))
			else:
				_add_part(head_pivot, "Beanie", _sphere(0.236), beanie, Vector3(0, 0.12, -0.01))
			_add_part(left_arm, "Arm", _capsule(0.082, 0.48), skin_warm, Vector3(0, -0.24, 0))
			_add_part(left_arm, "Fist", _sphere(0.088, 12), skin_warm, Vector3(0, -0.49, 0))
			_add_part(right_arm, "Arm", _capsule(0.082, 0.48), skin_warm, Vector3(0, -0.24, 0))
			_add_part(right_arm, "Fist", _sphere(0.088, 12), skin_warm, Vector3(0, -0.49, 0))
			_add_part(left_leg, "Leg", _capsule(0.112, 0.56), cargo, Vector3(0, -0.28, 0))
			_add_part(right_leg, "Leg", _capsule(0.112, 0.56), cargo, Vector3(0, -0.28, 0))
			_add_part(left_leg, "Boot", _box(Vector3(0.18, 0.13, 0.31)), dark_boot, Vector3(0, -0.60, -0.05))
			_add_part(right_leg, "Boot", _box(Vector3(0.18, 0.13, 0.31)), dark_boot, Vector3(0, -0.60, -0.05))

		"sansqlv":
			var is_awakened := form_id == "sansqlv_awakened"
			var is_shadow := form_id == "sansqlv_shadow_grip"
			var is_katana := form_id == "sansqlv_katana_grip"
			var hoodie := make_pbr_mat(Color("#0f1512") if is_shadow else Color("#15191c"), 0.78, 0.0, true, Color("#1f6e37") if is_awakened else Color.BLACK, 0.35 if is_awakened else 0.0, true)
			var pants := make_pbr_mat(Color("#202624"), 0.76, 0.0, true, Color.BLACK, 0.0, true)
			var shadow_face := make_pbr_mat(Color("#080a0b"), 0.90, 0.0, true)
			var pale_grin := make_pbr_mat(Color("#b6ffca"), 0.22, 0.0, false, Color("#5cff88"), 3.2 if is_awakened else 2.4)
			var bone := make_pbr_mat(Color("#e6eedf"), 0.28, 0.12, true, Color("#3bff78"), 1.6 if is_awakened else 0.45)

			body_pivot.scale = Vector3(1.18, 1.08, 1.18)
			_add_part(body_pivot, "Torso", _capsule(0.28, 0.66), hoodie, Vector3(0, 1.04, 0))
			_add_part(body_pivot, "ShoulderL", _sphere(0.15, 14), hoodie, Vector3(-0.34, 1.24, 0))
			_add_part(body_pivot, "ShoulderR", _sphere(0.15, 14), hoodie, Vector3(0.34, 1.24, 0))
			_add_part(body_pivot, "Hood", _sphere(0.275), hoodie, Vector3(0, 1.48, 0.02))
			_add_part(head_pivot, "ShadowFace", _sphere(0.205), shadow_face, Vector3(0, 0.04, -0.03))
			_add_part(head_pivot, "Grin", _box(Vector3(0.19, 0.042, 0.04)), pale_grin, Vector3(0, -0.03, -0.205))
			if is_shadow:
				_add_part(body_pivot, "SlugSash", _cyl(0.29, 0.30, 0.10), pale_grin, Vector3(0, 0.78, 0))
			if is_katana:
				_add_conical_hat(head_pivot, Color("#1f2622"))
				_add_katana(right_arm, Vector3(0.02, -0.48, -0.14), Vector3(10, 0, 0), Color("#6bff8a"))
			if is_awakened:
				_add_part(head_pivot, "BoneMask", _box(Vector3(0.24, 0.18, 0.10)), bone, Vector3(0.06, 0.02, -0.18))
				_add_katana(right_arm, Vector3(0.04, -0.48, -0.10), Vector3(0, 0, 0), Color("#39ff6d"))
			_add_part(left_arm, "Arm", _capsule(0.108, 0.56), hoodie, Vector3(0, -0.24, 0))
			_add_part(right_arm, "Arm", _capsule(0.108, 0.56), hoodie, Vector3(0, -0.24, 0))
			_add_part(left_leg, "Leg", _capsule(0.128, 0.58), pants, Vector3(0, -0.28, 0))
			_add_part(right_leg, "Leg", _capsule(0.128, 0.58), pants, Vector3(0, -0.28, 0))
			_add_part(left_leg, "Boot", _box(Vector3(0.21, 0.14, 0.34)), dark_boot, Vector3(0, -0.60, -0.05))
			_add_part(right_leg, "Boot", _box(Vector3(0.21, 0.14, 0.34)), dark_boot, Vector3(0, -0.60, -0.05))
			var spikes := Node3D.new()
			spikes.name = "BoneSpikes"
			spikes.visible = is_awakened
			body_pivot.add_child(spikes)
			_add_part(spikes, "SpikeL", _cyl(0.01, 0.075, 0.68, 10), bone, Vector3(-0.34, 1.46, 0.05), Vector3(0, 0, 32))
			_add_part(spikes, "SpikeR", _cyl(0.01, 0.075, 0.68, 10), bone, Vector3(0.34, 1.46, 0.05), Vector3(0, 0, -32))
			_add_part(spikes, "SpikeC", _cyl(0.01, 0.06, 0.60, 10), bone, Vector3(0.0, 1.52, 0.28), Vector3(-28, 0, 0))

		"aledez":
			var is_demon := form_id == "aledez_demon"
			var is_ronin := form_id == "aledez_katana_grip"
			var is_shadow := form_id == "aledez_shadow_grip"
			var top_col := Color("#54101c") if (is_shadow or is_demon) else (Color("#182240") if is_ronin else Color("#f0f0f5"))
			var tank := make_pbr_mat(top_col, 0.66, 0.05, true, Color("#ff1e3a") if is_demon else Color.BLACK, 0.55 if is_demon else 0.0, true)
			var jeans := make_pbr_mat(Color("#1f2c48"), 0.74, 0.0, true, Color.BLACK, 0.0, true)
			var glasses := make_pbr_mat(Color("#12101a"), 0.10, 0.85, false, Color("#ff2442") if is_demon else Color("#c85cff"), 2.6)
			var plasma_metal := make_pbr_mat(Color("#252936"), 0.24, 0.88, true)
			var plasma_core := make_pbr_mat(Color("#ff3352") if is_demon else Color("#d966ff"), 0.08, 0.0, false, Color("#ff3352") if is_demon else Color("#d966ff"), 4.2)
			var hair := make_pbr_mat(Color("#1e1b18"), 0.75, 0.0, true)

			_add_part(body_pivot, "Torso", _capsule(0.215, 0.60), tank, Vector3(0, 1.02, 0))
			_add_part(body_pivot, "ShoulderL", _sphere(0.095, 14), tank, Vector3(-0.27, 1.22, 0))
			_add_part(body_pivot, "ShoulderR", _sphere(0.095, 14), tank, Vector3(0.27, 1.22, 0))
			_add_part(head_pivot, "Head", _sphere(0.21), skin_warm, Vector3(0, 0.05, 0))
			_add_part(head_pivot, "Hair", _box(Vector3(0.38, 0.16, 0.36)), hair, Vector3(0, 0.20, 0.02))
			_add_part(head_pivot, "Glasses", _box(Vector3(0.34, 0.095, 0.08)), glasses, Vector3(0, 0.065, -0.19))
			if is_demon:
				var horn_mat := make_pbr_mat(Color("#1a070b"), 0.25, 0.4, true, Color("#ff1e3a"), 1.6)
				_add_part(head_pivot, "HornL", _cyl(0.01, 0.05, 0.32, 10), horn_mat, Vector3(-0.14, 0.30, -0.02), Vector3(16, 0, 28))
				_add_part(head_pivot, "HornR", _cyl(0.01, 0.05, 0.32, 10), horn_mat, Vector3(0.14, 0.30, -0.02), Vector3(16, 0, -28))
			_add_part(left_arm, "Arm", _capsule(0.075, 0.50), skin_warm if not is_demon else tank, Vector3(0, -0.22, 0))
			_add_part(right_arm, "Arm", _capsule(0.075, 0.50), skin_warm if not is_demon else tank, Vector3(0, -0.22, 0))
			if is_ronin:
				_add_katana(left_arm, Vector3(-0.02, -0.46, -0.14), Vector3(10, 0, 0), Color("#b46bff"))
			_add_part(right_arm, "PlasmaGun", _box(Vector3(0.09, 0.13, 0.38)), plasma_metal, Vector3(0.02, -0.44, -0.18))
			_add_part(right_arm, "PlasmaCoil", _cyl(0.036, 0.036, 0.20, 12), plasma_core, Vector3(0.02, -0.42, -0.28), Vector3(90, 0, 0))
			_add_part(left_leg, "Leg", _capsule(0.115, 0.56), jeans, Vector3(0, -0.28, 0))
			_add_part(right_leg, "Leg", _capsule(0.115, 0.56), jeans, Vector3(0, -0.28, 0))
			_add_part(left_leg, "Shoe", _box(Vector3(0.17, 0.11, 0.28)), plasma_core if is_demon else tank, Vector3(0, -0.60, -0.04))
			_add_part(right_leg, "Shoe", _box(Vector3(0.17, 0.11, 0.28)), plasma_core if is_demon else tank, Vector3(0, -0.60, -0.04))

		"manuelito":
			var is_demon := form_id == "manuelito_demon"
			var cloak := make_pbr_mat(Color("#12131c"), 0.70, 0.06, true, Color.BLACK, 0.0, true)
			var rune_col := Color("#ff2b4a") if is_demon else Color("#3fa6ff")
			var rune_trim := make_pbr_mat(rune_col, 0.14, 0.2, false, rune_col, 3.2)
			var skull_mat := make_pbr_mat(Color("#e8dfd2"), 0.40, 0.05, true)
			var mullet := make_pbr_mat(Color("#251a14"), 0.75, 0.0, true)

			_add_part(body_pivot, "Torso", _capsule(0.22, 0.60), cloak, Vector3(0, 1.0, 0))
			_add_part(body_pivot, "Cape", _cyl(0.24, 0.48, 0.98, 12), cloak, Vector3(0, 0.80, 0.15), Vector3(12, 0, 0))
			_add_part(body_pivot, "RuneBelt", _cyl(0.23, 0.24, 0.055), rune_trim, Vector3(0, 0.76, 0.0))
			_add_part(body_pivot, "GoatSkull", _sphere(0.10, 12), skull_mat, Vector3(0.14, 0.72, -0.22))
			_add_part(head_pivot, "Head", _sphere(0.21), skin_warm, Vector3(0, 0.05, 0))
			_add_part(head_pivot, "Mullet", _box(Vector3(0.36, 0.34, 0.24)), mullet, Vector3(0, 0.02, 0.16))
			_add_part(head_pivot, "EyeL", _sphere(0.032, 12), red_eye if is_demon else white_eye, Vector3(-0.075, 0.055, -0.19))
			_add_part(head_pivot, "EyeR", _sphere(0.032, 12), red_eye if is_demon else white_eye, Vector3(0.075, 0.055, -0.19))
			if is_demon:
				var wing_mat := make_pbr_mat(Color("#0c0910"), 0.45, 0.25, true, Color("#ff1f3d"), 0.75)
				_add_part(body_pivot, "WingL", _box(Vector3(0.88, 0.56, 0.06)), wing_mat, Vector3(-0.56, 1.38, 0.26), Vector3(8, -24, 24))
				_add_part(body_pivot, "WingR", _box(Vector3(0.88, 0.56, 0.06)), wing_mat, Vector3(0.56, 1.38, 0.26), Vector3(8, 24, -24))
				_add_part(left_arm, "Grimoire", _box(Vector3(0.24, 0.32, 0.06)), rune_trim, Vector3(-0.22, -0.24, -0.32), Vector3(-20, 22, 0))
			_add_part(left_arm, "Arm", _capsule(0.08, 0.50), cloak, Vector3(0, -0.22, 0))
			_add_part(right_arm, "Arm", _capsule(0.08, 0.50), cloak, Vector3(0, -0.22, 0))
			_add_part(right_arm, "RuneOrb", _sphere(0.08, 14), rune_trim, Vector3(0, -0.48, -0.12))
			_add_part(left_leg, "Leg", _capsule(0.10, 0.56), cloak, Vector3(0, -0.28, 0))
			_add_part(right_leg, "Leg", _capsule(0.10, 0.56), cloak, Vector3(0, -0.28, 0))
			_add_part(left_leg, "Boot", _box(Vector3(0.17, 0.12, 0.28)), dark_boot, Vector3(0, -0.60, -0.04))
			_add_part(right_leg, "Boot", _box(Vector3(0.17, 0.12, 0.28)), dark_boot, Vector3(0, -0.60, -0.04))

		"sonny_sawjer":
			var is_final := form_id == "sonny_final"
			var is_risv := form_id == "sonny_risveglio"
			var dark_jacket := make_pbr_mat(Color("#1f0f14"), 0.48, 0.18, true, Color.BLACK, 0.0, true)
			var blood_pants := make_pbr_mat(Color("#6b111c"), 0.42, 0.05, true, Color.BLACK, 0.0, true)
			var pale_skin := make_pbr_mat(Color("#cbb7ad"), 0.50, 0.0, true)
			var saw_body := make_pbr_mat(Color("#ff5b14"), 0.24, 0.45, true, Color("#ff3b00"), 1.2 if is_final else 0.0)
			var saw_blade := make_pbr_mat(Color("#b6c0c8"), 0.20, 0.94, true)
			var mouth_glow := make_pbr_mat(Color("#ff1f3d"), 0.12, 0.0, false, Color("#ff1f3d"), 3.4 if is_final else 2.4)
			var flesh := make_pbr_mat(Color("#540f1e"), 0.24, 0.12, true, Color("#991128"), 0.65)

			body_pivot.scale = Vector3(1.10 if is_final else 1.06, 1.08 if is_final else 1.04, 1.10 if is_final else 1.06)
			_add_part(body_pivot, "Torso", _capsule(0.25, 0.64), dark_jacket, Vector3(0, 1.0, 0))
			_add_part(body_pivot, "ChestMaw", _box(Vector3(0.30 if is_final else 0.26, 0.16 if is_final else 0.10, 0.07)), mouth_glow, Vector3(0, 1.02, -0.24))
			_add_part(head_pivot, "Head", _sphere(0.225), pale_skin, Vector3(0, 0.05, 0))
			_add_part(head_pivot, "EyeL", _sphere(0.036, 12), red_eye, Vector3(-0.08, 0.06, -0.20))
			_add_part(head_pivot, "EyeR", _sphere(0.036, 12), red_eye, Vector3(0.08, 0.06, -0.20))
			_add_part(head_pivot, "JaggedGrin", _box(Vector3(0.24, 0.052, 0.05)), mouth_glow, Vector3(0, -0.045, -0.21))
			if is_risv or is_final:
				_add_part(body_pivot, "TentacleL", _cyl(0.015, 0.065, 0.92, 10), flesh, Vector3(-0.34, 1.28, 0.18), Vector3(-32, -20, 44))
				_add_part(body_pivot, "TentacleR", _cyl(0.015, 0.065, 0.92, 10), flesh, Vector3(0.34, 1.38, 0.18), Vector3(-36, 18, -42))
			_add_part(left_arm, "Arm", _capsule(0.09, 0.52), pale_skin, Vector3(0, -0.22, 0))
			_add_part(right_arm, "Arm", _capsule(0.09, 0.52), pale_skin, Vector3(0, -0.22, 0))
			_add_part(right_arm, "ChainsawMotor", _box(Vector3(0.20, 0.22, 0.34)), saw_body, Vector3(0.02, -0.44, -0.18))
			_add_part(right_arm, "ChainsawBlade", _box(Vector3(0.05, 0.17, 0.86 if is_final else 0.78)), saw_blade, Vector3(0.02, -0.42, -0.70))
			_add_part(left_leg, "Leg", _capsule(0.115, 0.56), blood_pants, Vector3(0, -0.28, 0))
			_add_part(right_leg, "Leg", _capsule(0.115, 0.56), blood_pants, Vector3(0, -0.28, 0))
			_add_part(left_leg, "Boot", _box(Vector3(0.19, 0.13, 0.31)), dark_boot, Vector3(0, -0.60, -0.05))
			_add_part(right_leg, "Boot", _box(Vector3(0.19, 0.13, 0.31)), dark_boot, Vector3(0, -0.60, -0.05))

		"vecchio_mihay":
			var robe := make_pbr_mat(Color("#3a3128"), 0.82, 0.0, true, Color.BLACK, 0.0, true)
			var beard := make_pbr_mat(Color("#d8d6cf"), 0.86, 0.0, true)
			var staff_wood := make_pbr_mat(Color("#543a24"), 0.72, 0.0, true)
			var amber := make_pbr_mat(Color("#ffaa33"), 0.14, 0.2, false, Color("#ff9b2e"), 3.2)

			_add_part(body_pivot, "Robe", _cyl(0.24, 0.38, 1.18, 14), robe, Vector3(0, 0.82, 0))
			_add_part(head_pivot, "Head", _sphere(0.21), make_pbr_mat(Color("#c49a7e"), 0.65, 0.0), Vector3(0, 0.04, 0))
			_add_part(head_pivot, "Beard", _cyl(0.12, 0.04, 0.34, 10), beard, Vector3(0, -0.14, -0.14))
			_add_part(head_pivot, "EyeL", _sphere(0.028, 12), amber, Vector3(-0.07, 0.06, -0.19))
			_add_part(head_pivot, "EyeR", _sphere(0.028, 12), amber, Vector3(0.07, 0.06, -0.19))
			_add_part(left_arm, "Arm", _capsule(0.08, 0.48), robe, Vector3(0, -0.22, 0))
			_add_part(right_arm, "Arm", _capsule(0.08, 0.48), robe, Vector3(0, -0.22, 0))
			_add_part(right_arm, "Staff", _cyl(0.032, 0.038, 1.85, 10), staff_wood, Vector3(0.06, -0.26, -0.22))
			_add_part(right_arm, "StaffOrb", _sphere(0.11, 14), amber, Vector3(0.06, 0.68, -0.22))
			_add_part(left_leg, "Leg", _capsule(0.095, 0.50), robe, Vector3(0, -0.28, 0))
			_add_part(right_leg, "Leg", _capsule(0.095, 0.50), robe, Vector3(0, -0.28, 0))

		"scarecrow_fighter":
			var burlap := make_pbr_mat(Color("#8c734b"), 0.90, 0.0, true, Color.BLACK, 0.0, true)
			var coat := make_pbr_mat(Color("#1f2920"), 0.80, 0.05, true, Color("#1f6e33"), 0.45, true)
			var tox := make_pbr_mat(Color("#39ff6d"), 0.12, 0.0, false, Color("#39ff6d"), 4.0)

			body_pivot.scale = Vector3(1.04, 1.12, 1.04)
			_add_part(body_pivot, "Coat", _cyl(0.24, 0.40, 1.06, 12), coat, Vector3(0, 0.92, 0))
			_add_part(head_pivot, "SackHead", _sphere(0.235), burlap, Vector3(0, 0.06, 0))
			_add_part(head_pivot, "Hat", _cyl(0.03, 0.34, 0.38, 12), dark_boot, Vector3(0, 0.34, 0))
			_add_part(head_pivot, "EyeL", _sphere(0.038, 12), tox, Vector3(-0.08, 0.08, -0.205))
			_add_part(head_pivot, "EyeR", _sphere(0.038, 12), tox, Vector3(0.08, 0.08, -0.205))
			_add_part(head_pivot, "Smile", _box(Vector3(0.24, 0.045, 0.05)), tox, Vector3(0, -0.04, -0.21))
			_add_part(left_arm, "Arm", _capsule(0.082, 0.54), coat, Vector3(0, -0.24, 0))
			_add_part(right_arm, "Arm", _capsule(0.082, 0.54), coat, Vector3(0, -0.24, 0))
			_add_part(right_arm, "Claw", _box(Vector3(0.05, 0.08, 0.42)), tox, Vector3(0.0, -0.48, -0.22))
			_add_part(left_leg, "Leg", _capsule(0.095, 0.56), dark_boot, Vector3(0, -0.28, 0))
			_add_part(right_leg, "Leg", _capsule(0.095, 0.56), dark_boot, Vector3(0, -0.28, 0))

		"bat_samurai":
			var armor := make_pbr_mat(Color("#1a1c28"), 0.28, 0.86, true)
			var skull := make_pbr_mat(Color("#e8e4dc"), 0.38, 0.0, true)
			var purple_glow := make_pbr_mat(Color("#a06bff"), 0.12, 0.0, false, Color("#a06bff"), 3.6)

			_add_part(body_pivot, "ChestPlate", _box(Vector3(0.54, 0.64, 0.34)), armor, Vector3(0, 1.04, 0))
			_add_part(body_pivot, "PauldronL", _box(Vector3(0.26, 0.18, 0.32)), armor, Vector3(-0.36, 1.28, 0), Vector3(0, 0, 18))
			_add_part(body_pivot, "PauldronR", _box(Vector3(0.26, 0.18, 0.32)), armor, Vector3(0.36, 1.28, 0), Vector3(0, 0, -18))
			_add_part(body_pivot, "BatWingL", _box(Vector3(0.84, 0.52, 0.05)), armor, Vector3(-0.56, 1.38, 0.22), Vector3(6, -22, 20))
			_add_part(body_pivot, "BatWingR", _box(Vector3(0.84, 0.52, 0.05)), armor, Vector3(0.56, 1.38, 0.22), Vector3(6, 22, -20))
			_add_part(head_pivot, "SkullMask", _sphere(0.21), skull, Vector3(0, 0.04, 0))
			_add_conical_hat(head_pivot, Color("#171822"))
			_add_part(head_pivot, "EyeL", _sphere(0.032, 12), purple_glow, Vector3(-0.075, 0.05, -0.195))
			_add_part(head_pivot, "EyeR", _sphere(0.032, 12), purple_glow, Vector3(0.075, 0.05, -0.195))
			_add_part(left_arm, "Arm", _capsule(0.09, 0.50), armor, Vector3(0, -0.22, 0))
			_add_part(right_arm, "Arm", _capsule(0.09, 0.50), armor, Vector3(0, -0.22, 0))
			_add_katana(right_arm, Vector3(0.02, -0.46, -0.12), Vector3(8, 0, 0), Color("#a06bff"))
			_add_part(left_leg, "Leg", _capsule(0.115, 0.56), armor, Vector3(0, -0.28, 0))
			_add_part(right_leg, "Leg", _capsule(0.115, 0.56), armor, Vector3(0, -0.28, 0))

		"mokujin":
			var wood := make_pbr_mat(Color("#9e6b3f"), 0.78, 0.0, true, Color.BLACK, 0.0, false, true)
			var flesh := make_pbr_mat(Color("#541322"), 0.24, 0.10, true, Color("#8a0f2b"), 0.45)
			var sclera := make_pbr_mat(Color("#f2ece1"), 0.12, 0.0, true, Color("#ffdad0"), 0.45)
			var iris := make_pbr_mat(Color("#ff2947"), 0.08, 0.0, false, Color("#ff2947"), 3.6)

			_add_part(body_pivot, "Torso", _cyl(0.24, 0.20, 0.78, 16), wood, Vector3(0, 1.0, 0))
			_add_part(head_pivot, "Head", _cyl(0.20, 0.19, 0.40, 16), wood, Vector3(0, 0.12, 0))
			_add_part(head_pivot, "Nose", _cyl(0.025, 0.04, 0.14, 10), wood, Vector3(0, 0.10, -0.22), Vector3(90, 0, 0))
			_add_part(left_arm, "Arm", _cyl(0.085, 0.075, 0.62, 12), wood, Vector3(0, -0.24, 0))
			_add_part(right_arm, "Arm", _cyl(0.085, 0.075, 0.62, 12), wood, Vector3(0, -0.24, 0))
			_add_part(left_leg, "Leg", _cyl(0.095, 0.085, 0.66, 12), wood, Vector3(0, -0.32, 0))
			_add_part(right_leg, "Leg", _cyl(0.095, 0.085, 0.66, 12), wood, Vector3(0, -0.32, 0))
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
			body.rotation = Vector3(-0.14, 0.0, 0.0)
			if l_arm: l_arm.rotation.x = swing * 0.72
			if r_arm: r_arm.rotation.x = -swing * 0.72
			if l_leg: l_leg.rotation.x = -swing * 0.78
			if r_leg: r_leg.rotation.x = swing * 0.78
			if head: head.rotation.x = 0.08
		"jump":
			body.position.y = 0.06
			body.rotation = Vector3(-0.06, 0.0, 0.0)
			if l_arm: l_arm.rotation.x = -0.85
			if r_arm: r_arm.rotation.x = -0.85
			if l_leg: l_leg.rotation.x = 0.45
			if r_leg: r_leg.rotation.x = -0.35
		"attack":
			body.position.y = -0.04
			body.rotation = Vector3(-0.20, -0.22, 0.0)
			if l_arm: l_arm.rotation.x = 0.45
			if r_arm: r_arm.rotation.x = -1.42
			if l_leg: l_leg.rotation.x = -0.28
			if r_leg: r_leg.rotation.x = 0.42
		"attack_heavy":
			body.position.y = -0.08
			body.rotation = Vector3(-0.34, 0.24, 0.0)
			if l_arm: l_arm.rotation.x = -1.25
			if r_arm: r_arm.rotation.x = -1.72
			if l_leg: l_leg.rotation.x = -0.45
			if r_leg: r_leg.rotation.x = 0.52
		"block":
			body.position.y = -0.06
			body.rotation = Vector3(0.08, 0.0, 0.0)
			if l_arm: l_arm.rotation.x = -1.18
			if r_arm: r_arm.rotation.x = -1.18
			if l_leg: l_leg.rotation.x = 0.18
			if r_leg: r_leg.rotation.x = -0.18
		"hit":
			body.position.y = 0.02
			body.rotation = Vector3(0.30, 0.0, sin(time_sec * 35.0) * 0.16)
			if l_arm: l_arm.rotation.x = -0.45
			if r_arm: r_arm.rotation.x = -0.65
		"ko":
			body.position.y = -0.58
			body.rotation = Vector3(1.48, 0.0, 0.12)
			if l_arm: l_arm.rotation.x = -0.6
			if r_arm: r_arm.rotation.x = -0.2
			if l_leg: l_leg.rotation.x = 0.15
			if r_leg: r_leg.rotation.x = -0.1
		"victory":
			var bounce := absf(sin(time_sec * 4.5))
			body.position.y = bounce * 0.12
			body.rotation = Vector3(0.0, sin(time_sec * 2.0) * 0.15, 0.0)
			if l_arm: l_arm.rotation.x = -2.4
			if r_arm: r_arm.rotation.x = -2.4
			if l_leg: l_leg.rotation.x = 0.0
			if r_leg: r_leg.rotation.x = 0.0
		_:
			var breathe := sin(time_sec * 2.4)
			body.position.y = breathe * 0.024
			body.rotation = Vector3.ZERO
			if l_arm: l_arm.rotation.x = breathe * 0.07
			if r_arm: r_arm.rotation.x = -breathe * 0.07
			if l_leg: l_leg.rotation.x = 0.0
			if r_leg: r_leg.rotation.x = 0.0
			if head: head.rotation.x = breathe * 0.03
