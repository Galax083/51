class_name CharacterModelBuilder
extends RefCounted

## Carica i modelli 3D scolpiti da Blender (.glb) in res://assets/models/,
## li potenzia con il nostro shader stylized_pbr.gdshader + mappe normal/roughness
## procedurali + Fresnel Rim Light + hit flash / aura effetti di stato,
## e gestisce animazioni multi-articolazione (gomiti, ginocchia, busto, arma).

const CHAR_GLB_DIR := "res://assets/models/characters/"
const PROP_GLB_DIR := "res://assets/models/props/"
const OUTLINE_SHADER_PATH := "res://shaders/stylized_outline.gdshader"

static var _outline_material: ShaderMaterial = null
static var _glb_cache: Dictionary = {}

static func get_outline_material() -> ShaderMaterial:
	if _outline_material == null:
		var shader: Shader = load(OUTLINE_SHADER_PATH)
		_outline_material = ShaderMaterial.new()
		_outline_material.shader = shader
		_outline_material.set_shader_parameter("outline_color", Color(0.015, 0.02, 0.025, 1.0))
		_outline_material.set_shader_parameter("outline_width", 0.008)
	return _outline_material

static func make_pbr_mat(
	color: Color,
	roughness: float = 0.55,
	metallic: float = 0.0,
	with_outline: bool = false,
	emission_color: Color = Color.BLACK,
	emission_energy: float = 0.0,
	use_fabric_normal: bool = false,
	use_concrete_normal: bool = false
) -> Material:
	var preset := "concrete" if use_concrete_normal else ("fabric" if use_fabric_normal else ("metal" if metallic > 0.5 else "concrete"))
	var mat := PbrMaterialFactory.make_material(
		color,
		preset,
		roughness,
		metallic,
		Vector2(2.0, 2.0),
		emission_color if emission_energy > 0.0 else Color("#66ff9e"),
		0.30 if with_outline else 0.14,
		emission_color,
		emission_energy
	)
	if with_outline and GameState.outline_enabled:
		mat.set_meta("supports_outline", true)
		mat.next_pass = get_outline_material()
	else:
		mat.set_meta("supports_outline", with_outline)
	return mat

static func apply_outline_setting(root: Node, enabled: bool) -> void:
	if root is MeshInstance3D:
		var mi := root as MeshInstance3D
		if mi.material_override is Material and mi.material_override.has_meta("supports_outline") and bool(mi.material_override.get_meta("supports_outline")):
			mi.material_override.next_pass = get_outline_material() if enabled else null
		if mi.mesh != null:
			for i in range(mi.mesh.get_surface_count()):
				var sm := mi.get_active_material(i)
				if sm is Material and sm.has_meta("supports_outline") and bool(sm.get_meta("supports_outline")):
					sm.next_pass = get_outline_material() if enabled else null
	for child in root.get_children():
		apply_outline_setting(child, enabled)

static func create_modern_environment(
	bg_color: Color,
	ambient_color: Color,
	ambient_energy: float,
	fog_color: Color,
	fog_density: float = 0.016
) -> Environment:
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = bg_color
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = ambient_color
	env.ambient_light_energy = ambient_energy
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.12
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.12
	env.adjustment_saturation = 1.14

	env.glow_normalized = false
	env.glow_intensity = 0.85
	env.glow_strength = 1.02
	env.glow_bloom = 0.26
	env.glow_hdr_threshold = 0.88
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT

	env.ssao_radius = 1.35
	env.ssao_intensity = 2.1

	env.volumetric_fog_albedo = fog_color
	env.volumetric_fog_density = fog_density
	env.volumetric_fog_emission = fog_color * 0.16
	env.volumetric_fog_emission_energy = 0.50
	env.volumetric_fog_anisotropy = 0.62

	apply_environment_settings(env)
	return env

static func create_sky_environment(
	sky_top: Color,
	sky_horizon: Color,
	_ground_color: Color,
	ambient_energy: float = 0.48,
	fog_color: Color = Color("#13222e"),
	fog_density: float = 0.010
) -> Environment:
	var env := create_modern_environment(sky_top, sky_horizon, ambient_energy, fog_color, fog_density)
	var sky_mat := ShaderMaterial.new()
	sky_mat.shader = load("res://shaders/night_sky.gdshader")
	sky_mat.set_shader_parameter("sky_top", sky_top)
	sky_mat.set_shader_parameter("sky_mid", sky_top.lerp(sky_horizon, 0.45))
	sky_mat.set_shader_parameter("horizon_col", sky_horizon)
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

static func add_volumetric_cone(parent: Node3D, pos: Vector3, color: Color, radius: float = 3.2, height: float = 6.2, intensity: float = 0.18) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var cm := CylinderMesh.new()
	cm.top_radius = 0.18
	cm.bottom_radius = radius
	cm.height = height
	cm.radial_segments = 24
	mi.mesh = cm
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/volumetric_cone.gdshader")
	mat.set_shader_parameter("cone_color", color)
	mat.set_shader_parameter("intensity", intensity)
	mi.material_override = mat
	mi.position = pos - Vector3(0, height * 0.5, 0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

static func _load_packed(path: String) -> PackedScene:
	if _glb_cache.has(path):
		return _glb_cache[path]
	if not ResourceLoader.exists(path):
		return null
	var ps := load(path) as PackedScene
	_glb_cache[path] = ps
	return ps

static func instantiate_prop(prop_name: String, scale_vec: Vector3 = Vector3.ONE) -> Node3D:
	var ps := _load_packed(PROP_GLB_DIR + prop_name + ".glb")
	if ps == null:
		var fallback := Node3D.new()
		fallback.name = "MissingProp_" + prop_name
		return fallback
	var node := ps.instantiate() as Node3D
	node.name = "Prop_" + prop_name
	node.scale = scale_vec
	var dummy_mats: Array[ShaderMaterial] = []
	_upgrade_materials(node, Color("#c8e8d8"), 0.16, dummy_mats, false)
	return node

static func _guess_preset(mat_name: String, rough: float, metal: float) -> String:
	var ln := mat_name.to_lower()
	if "wood" in ln or "bark" in ln or "staff" in ln:
		return "wood"
	if "stone" in ln or "plinth" in ln:
		return "stone"
	if "snow" in ln:
		return "snow"
	if "metal" in ln or "steel" in ln or "armor" in ln or "iron" in ln or "gold" in ln or "chain" in ln or "rim" in ln or "blade" in ln or "tsuba" in ln or "gun" in ln or metal > 0.55:
		return "metal"
	if "tee" in ln or "hoodie" in ln or "cargo" in ln or "denim" in ln or "robe" in ln or "coat" in ln or "cloak" in ln or "cape" in ln or "beanie" in ln or "burlap" in ln or "bandage" in ln or "vest" in ln or "hat" in ln or rough > 0.72:
		return "fabric"
	return "concrete"

static func _upgrade_materials(root: Node, rim_col: Color, rim_str: float, out_mats: Array[ShaderMaterial], add_outline: bool) -> void:
	if root is MeshInstance3D:
		var mi := root as MeshInstance3D
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		var mesh := mi.mesh
		if mesh != null:
			for s in range(mesh.get_surface_count()):
				var orig := mi.get_active_material(s)
				var col := Color("#cccccc")
				var rough := 0.55
				var metal := 0.0
				var em_col := Color.BLACK
				var em_en := 0.0
				var mname := ""
				if orig is BaseMaterial3D:
					var bm := orig as BaseMaterial3D
					col = bm.albedo_color
					rough = bm.roughness
					metal = bm.metallic
					mname = bm.resource_name
					if bm.emission_enabled:
						em_col = bm.emission
						em_en = maxf(bm.emission_energy_multiplier, 1.4)
				var preset := _guess_preset(mname, rough, metal)
				var sm := PbrMaterialFactory.make_material(
					col,
					preset,
					rough,
					metal,
					Vector2(2.4, 2.4),
					rim_col,
					rim_str if em_en <= 0.0 else 0.12,
					em_col,
					em_en
				)
				sm.set_meta("supports_outline", add_outline and em_en <= 0.0)
				if add_outline and em_en <= 0.0 and GameState.outline_enabled:
					sm.next_pass = get_outline_material()
				mi.set_surface_override_material(s, sm)
				out_mats.append(sm)
	for child in root.get_children():
		_upgrade_materials(child, rim_col, rim_str, out_mats, add_outline)

static func _add_form_katana(parent: Node3D, glow_color: Color) -> void:
	var k := Node3D.new()
	k.name = "FormKatana"
	k.position = Vector3(0.02, -0.28, -0.06)
	k.rotation_degrees = Vector3(12, 0, 0)
	parent.add_child(k)
	var hilt := MeshInstance3D.new()
	var hm := CylinderMesh.new()
	hm.top_radius = 0.022; hm.bottom_radius = 0.024; hm.height = 0.28
	hilt.mesh = hm
	hilt.rotation_degrees = Vector3(90, 0, 0)
	hilt.material_override = make_pbr_mat(Color("#151314"), 0.72, 0.2, false)
	k.add_child(hilt)
	var blade := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.018, 0.056, 1.18)
	blade.mesh = bm
	blade.position = Vector3(0, 0, -0.68)
	blade.material_override = make_pbr_mat(Color("#e8f0ff"), 0.12, 0.96, false, glow_color, 1.6)
	k.add_child(blade)

static func _apply_form_visuals(rig: Node3D, char_id: String, form_id: String, pbr_mats: Array[ShaderMaterial]) -> void:
	var head := rig.find_child("HeadPivot", true, false) as Node3D
	var body := rig.find_child("BodyPivot", true, false) as Node3D
	var r_fa := rig.find_child("RightForearm", true, false) as Node3D
	var l_fa := rig.find_child("LeftForearm", true, false) as Node3D
	var spikes := rig.find_child("BoneSpikes", true, false) as Node3D

	if spikes:
		spikes.visible = (form_id == "sansqlv_awakened")

	if form_id.is_empty():
		return

	var aura_col := Color("#39ff6d")
	match form_id:
		"nasty_katana_grip":
			aura_col = Color("#ff8e2b")
			if r_fa: _add_form_katana(r_fa, aura_col)
			if head:
				var hat := MeshInstance3D.new()
				var cm := CylinderMesh.new()
				cm.top_radius = 0.04; cm.bottom_radius = 0.48; cm.height = 0.22
				hat.mesh = cm
				hat.position = Vector3(0, 0.26, 0)
				hat.material_override = make_pbr_mat(Color("#c99d4a"), 0.72, 0.05, false, Color.BLACK, 0.0, true)
				head.add_child(hat)
		"sansqlv_shadow_grip":
			aura_col = Color("#6bff8a")
		"sansqlv_katana_grip":
			aura_col = Color("#6bff8a")
			if r_fa: _add_form_katana(r_fa, aura_col)
		"sansqlv_awakened":
			aura_col = Color("#39ff6d")
			if r_fa: _add_form_katana(r_fa, aura_col)
			if head:
				var mask := MeshInstance3D.new()
				var mm := BoxMesh.new()
				mm.size = Vector3(0.24, 0.16, 0.10)
				mask.mesh = mm
				mask.position = Vector3(0.05, 0.02, -0.14)
				mask.material_override = make_pbr_mat(Color("#e8f2e4"), 0.28, 0.1, false, aura_col, 1.4)
				head.add_child(mask)
		"aledez_shadow_grip":
			aura_col = Color("#d066ff")
		"aledez_katana_grip":
			aura_col = Color("#b46bff")
			if l_fa: _add_form_katana(l_fa, aura_col)
		"aledez_demon":
			aura_col = Color("#ff2442")
			if head:
				for sx in [-1.0, 1.0]:
					var horn := MeshInstance3D.new()
					var hm := CylinderMesh.new()
					hm.top_radius = 0.01; hm.bottom_radius = 0.048; hm.height = 0.30
					horn.mesh = hm
					horn.position = Vector3(sx * 0.12, 0.26, -0.02)
					horn.rotation_degrees = Vector3(16, 0, -sx * 28)
					horn.material_override = make_pbr_mat(Color("#22070d"), 0.24, 0.4, false, aura_col, 1.8)
					head.add_child(horn)
		"manuelito_demon":
			aura_col = Color("#ff2b4a")
			if body:
				var wm := make_pbr_mat(Color("#0d0810"), 0.42, 0.3, false, aura_col, 1.1)
				for sx in [-1.0, 1.0]:
					var wing := MeshInstance3D.new()
					var bm := BoxMesh.new()
					bm.size = Vector3(0.92, 0.56, 0.05)
					wing.mesh = bm
					wing.position = Vector3(sx * 0.56, 0.36, 0.24)
					wing.rotation_degrees = Vector3(10, sx * 24, -sx * 24)
					wing.material_override = wm
					body.add_child(wing)
		"sonny_risveglio":
			aura_col = Color("#ff3b4a")
		"sonny_final":
			aura_col = Color("#ff1233")
			if body: body.scale = Vector3(1.08, 1.06, 1.08)

	# Tint rim glow dei materiali della forma attiva
	for sm in pbr_mats:
		sm.set_shader_parameter("rim_color", aura_col)
		sm.set_shader_parameter("rim_strength", 0.72)

	# Aggiunge luce aura discreta
	var aura := OmniLight3D.new()
	aura.name = "FormAuraLight"
	aura.position = Vector3(0, 1.25, 0)
	aura.light_color = aura_col
	aura.light_energy = 1.85
	aura.omni_range = 3.8
	rig.add_child(aura)

static func build_character(char_id: String, form_id: String = "") -> Node3D:
	var ps := _load_packed(CHAR_GLB_DIR + char_id + ".glb")
	var rig: Node3D
	if ps != null:
		rig = ps.instantiate() as Node3D
	else:
		rig = Node3D.new()
		rig.name = "Fallback_" + char_id

	rig.name = "Rig_" + char_id
	var prof := GameDatabase.get_fighter_profile(char_id)
	var rim_col: Color = prof.get("accent_color", Color("#66ff9e"))

	var pbr_mats: Array[ShaderMaterial] = []
	_upgrade_materials(rig, rim_col, 0.42, pbr_mats, true)
	_apply_form_visuals(rig, char_id, form_id, pbr_mats)

	var joints := {
		"body": rig.find_child("BodyPivot", true, false) as Node3D,
		"head": rig.find_child("HeadPivot", true, false) as Node3D,
		"l_arm": rig.find_child("LeftArm", true, false) as Node3D,
		"r_arm": rig.find_child("RightArm", true, false) as Node3D,
		"l_fa": rig.find_child("LeftForearm", true, false) as Node3D,
		"r_fa": rig.find_child("RightForearm", true, false) as Node3D,
		"l_leg": rig.find_child("LeftLeg", true, false) as Node3D,
		"r_leg": rig.find_child("RightLeg", true, false) as Node3D,
		"l_shin": rig.find_child("LeftShin", true, false) as Node3D,
		"r_shin": rig.find_child("RightShin", true, false) as Node3D,
		"cape": rig.find_child("CapePivot", true, false) as Node3D,
	}
	var body: Node3D = joints["body"]
	if body:
		joints["base_y"] = body.position.y
	else:
		joints["base_y"] = 0.96

	rig.set_meta("joints", joints)
	rig.set_meta("pbr_mats", pbr_mats)
	return rig

static func set_hit_flash(rig: Node3D, amount: float) -> void:
	if rig == null or not rig.has_meta("pbr_mats"):
		return
	var mats: Array = rig.get_meta("pbr_mats")
	for sm in mats:
		if sm is ShaderMaterial:
			sm.set_shader_parameter("hit_flash", clampf(amount, 0.0, 1.0))

static func set_status_visual(rig: Node3D, color: Color, intensity: float) -> void:
	if rig == null or not rig.has_meta("pbr_mats"):
		return
	var mats: Array = rig.get_meta("pbr_mats")
	for sm in mats:
		if sm is ShaderMaterial:
			sm.set_shader_parameter("status_color", color)
			sm.set_shader_parameter("status_intensity", clampf(intensity, 0.0, 1.0))

static func _reset_joints(j: Dictionary) -> void:
	for k in ["body", "head", "l_arm", "r_arm", "l_fa", "r_fa", "l_leg", "r_leg", "l_shin", "r_shin", "cape"]:
		var n: Node3D = j.get(k)
		if n:
			n.rotation = Vector3.ZERO
	var body: Node3D = j.get("body")
	if body:
		body.position.y = float(j.get("base_y", 0.96))

static func animate_rig(rig: Node3D, state: String, time_sec: float, idle_style: String = "boxer") -> void:
	if rig == null or not rig.has_meta("joints"):
		return
	var j: Dictionary = rig.get_meta("joints")
	var body: Node3D = j.get("body")
	if body == null:
		return
	var head: Node3D = j.get("head")
	var la: Node3D = j.get("l_arm")
	var ra: Node3D = j.get("r_arm")
	var lfa: Node3D = j.get("l_fa")
	var rfa: Node3D = j.get("r_fa")
	var ll: Node3D = j.get("l_leg")
	var rl: Node3D = j.get("r_leg")
	var ls: Node3D = j.get("l_shin")
	var rs: Node3D = j.get("r_shin")
	var cape: Node3D = j.get("cape")
	var base_y := float(j.get("base_y", 0.96))

	_reset_joints(j)
	if cape:
		cape.rotation.x = 0.08 + sin(time_sec * 3.0) * 0.08

	match state:
		"run":
			var sw := sin(time_sec * 13.0)
			body.position.y = base_y + absf(sw) * 0.065
			body.rotation = Vector3(-0.18, sw * 0.08, 0.0)
			if la: la.rotation.x = sw * 0.78
			if ra: ra.rotation.x = -sw * 0.78
			if lfa: lfa.rotation.x = -0.75 + maxf(0.0, -sw) * 0.35
			if rfa: rfa.rotation.x = -0.75 + maxf(0.0, sw) * 0.35
			if ll: ll.rotation.x = -sw * 0.85
			if rl: rl.rotation.x = sw * 0.85
			if ls: ls.rotation.x = maxf(0.0, sw) * 0.85
			if rs: rs.rotation.x = maxf(0.0, -sw) * 0.85
			if cape: cape.rotation.x = 0.42 + absf(sw) * 0.14
		"jump":
			body.position.y = base_y + 0.06
			body.rotation.x = -0.10
			if la: la.rotation = Vector3(-0.9, 0, -0.3)
			if ra: ra.rotation = Vector3(-0.9, 0, 0.3)
			if lfa: lfa.rotation.x = -0.6
			if rfa: rfa.rotation.x = -0.6
			if ll: ll.rotation.x = -0.55
			if ls: ls.rotation.x = 0.95
			if rl: rl.rotation.x = 0.25
			if rs: rs.rotation.x = 0.55
		"jab_l":
			body.rotation = Vector3(-0.12, -0.34, 0.0)
			if la: la.rotation.x = -1.52
			if lfa: lfa.rotation.x = -0.12
			if ra: ra.rotation.x = -0.65
			if rfa: rfa.rotation.x = -1.15
		"jab_r", "palm_r":
			body.rotation = Vector3(-0.14, 0.36, 0.0)
			if ra: ra.rotation.x = -1.58
			if rfa: rfa.rotation.x = -0.08
			if la: la.rotation.x = -0.72
			if lfa: lfa.rotation.x = -1.12
		"hook_l", "elbow_l":
			body.rotation = Vector3(-0.16, -0.52, -0.08)
			if la: la.rotation = Vector3(-1.25, 0.45, -0.45)
			if lfa: lfa.rotation.x = -1.10
		"hook_r":
			body.rotation = Vector3(-0.16, 0.52, 0.08)
			if ra: ra.rotation = Vector3(-1.25, -0.45, 0.45)
			if rfa: rfa.rotation.x = -1.10
		"kick_l":
			body.rotation = Vector3(0.24, -0.35, 0.14)
			if ll: ll.rotation.x = -1.48
			if ls: ls.rotation.x = 0.12
			if rl: rl.rotation.x = 0.20
			if la: la.rotation.x = 0.35
			if ra: ra.rotation.x = -0.55
		"kick_r":
			body.rotation = Vector3(0.24, 0.35, -0.14)
			if rl: rl.rotation.x = -1.52
			if rs: rs.rotation.x = 0.12
			if ll: ll.rotation.x = 0.22
			if ra: ra.rotation.x = 0.35
			if la: la.rotation.x = -0.55
		"spin_kick":
			body.position.y = base_y + 0.18
			body.rotation = Vector3(0.18, fmod(time_sec * 16.0, TAU), -0.38)
			if rl: rl.rotation.x = -1.62
			if ll: ll.rotation.x = -0.45
			if ls: ls.rotation.x = 0.9
		"uppercut":
			body.position.y = base_y + 0.22
			body.rotation = Vector3(-0.22, 0.42, 0.0)
			if ra: ra.rotation.x = -2.45
			if rfa: rfa.rotation.x = -0.45
			if rl: rl.rotation.x = -0.75
			if rs: rs.rotation.x = 1.05
		"dash_knee":
			body.position.y = base_y + 0.16
			body.rotation = Vector3(-0.34, 0.12, 0.0)
			if rl: rl.rotation.x = -1.35
			if rs: rs.rotation.x = 1.45
			if la: la.rotation.x = 0.65
			if ra: ra.rotation.x = 0.65
		"slash_h", "dash_slash":
			body.rotation = Vector3(-0.20, 0.62, 0.0)
			if ra: ra.rotation = Vector3(-1.35, -0.82, -0.35)
			if rfa: rfa.rotation.x = -0.25
			if la: la.rotation.x = 0.35
		"slash_v":
			body.rotation = Vector3(-0.26, 0.18, 0.0)
			if ra: ra.rotation = Vector3(-1.82, 0.0, 0.12)
			if rfa: rfa.rotation.x = -0.18
		"spin_slash":
			body.rotation = Vector3(-0.22, fmod(time_sec * 18.0, TAU), 0.0)
			if ra: ra.rotation = Vector3(-1.42, -0.55, 0.0)
			if la: la.rotation = Vector3(-0.85, 0.35, 0.0)
		"slam_double", "overhead_slam":
			body.position.y = base_y - 0.08
			body.rotation = Vector3(-0.42, 0.0, 0.0)
			if la: la.rotation.x = -1.78
			if ra: ra.rotation.x = -1.78
			if lfa: lfa.rotation.x = -0.32
			if rfa: rfa.rotation.x = -0.32
		"ground_pound":
			body.position.y = base_y - 0.24
			body.rotation = Vector3(-0.52, 0.0, 0.0)
			if la: la.rotation.x = -1.25
			if ra: ra.rotation.x = -1.25
			if ll: ll.rotation.x = -0.78
			if ls: ls.rotation.x = 1.25
			if rl: rl.rotation.x = -0.78
			if rs: rs.rotation.x = 1.25
		"gun_blast":
			body.rotation = Vector3(-0.08, 0.42, 0.0)
			if ra: ra.rotation.x = -1.58
			if rfa: rfa.rotation.x = -0.04
			if la: la.rotation.x = 0.28
		"cast_wave":
			body.rotation = Vector3(-0.18, 0.0, 0.0)
			if la: la.rotation = Vector3(-1.45, 0.22, -0.25)
			if ra: ra.rotation = Vector3(-1.45, -0.22, 0.25)
			if lfa: lfa.rotation.x = -0.22
			if rfa: rfa.rotation.x = -0.22
		"block":
			body.position.y = base_y - 0.08
			body.rotation = Vector3(0.08, 0.0, 0.0)
			if la: la.rotation = Vector3(-1.08, 0.28, -0.18)
			if ra: ra.rotation = Vector3(-1.08, -0.28, 0.18)
			if lfa: lfa.rotation.x = -1.15
			if rfa: rfa.rotation.x = -1.15
			if ll: ll.rotation.x = -0.22
			if ls: ls.rotation.x = 0.36
			if rl: rl.rotation.x = 0.18
			if rs: rs.rotation.x = 0.22
		"hit":
			body.position.y = base_y - 0.04
			body.rotation = Vector3(0.32, sin(time_sec * 38.0) * 0.12, sin(time_sec * 32.0) * 0.10)
			if la: la.rotation.x = -0.5
			if ra: ra.rotation.x = -0.6
			if head: head.rotation.x = 0.24
		"stun":
			body.position.y = base_y - 0.06
			body.rotation = Vector3(0.12, sin(time_sec * 6.0) * 0.14, cos(time_sec * 5.0) * 0.12)
			if head: head.rotation.z = sin(time_sec * 8.0) * 0.22
			if la: la.rotation.x = -0.35
			if ra: ra.rotation.x = -0.35
		"ko":
			body.position.y = 0.18
			body.rotation = Vector3(1.52, 0.0, 0.10)
			if la: la.rotation.x = -0.45
			if ra: ra.rotation.x = -0.25
		"victory":
			var bounce := absf(sin(time_sec * 4.5))
			body.position.y = base_y + bounce * 0.10
			body.rotation = Vector3(0.0, sin(time_sec * 2.0) * 0.16, 0.0)
			if la: la.rotation.x = -2.45
			if ra: ra.rotation.x = -2.45
		"attack":
			# Alias legacy per Story Mode / Nuovo Mondo
			body.rotation = Vector3(-0.18, 0.34, 0.0)
			if ra: ra.rotation.x = -1.52
			if rfa: rfa.rotation.x = -0.15
		_:
			# Stance idle differenziate per personaggio!
			var b := sin(time_sec * 2.8)
			body.position.y = base_y + b * 0.025
			match idle_style:
				"grappler":
					body.rotation = Vector3(-0.14, 0.0, 0.0)
					if la: la.rotation = Vector3(-0.55, 0.0, -0.28)
					if ra: ra.rotation = Vector3(-0.55, 0.0, 0.28)
					if lfa: lfa.rotation.x = -0.95
					if rfa: rfa.rotation.x = -0.95
					if ll: ll.rotation.x = -0.18
					if ls: ls.rotation.x = 0.28
					if rl: rl.rotation.x = 0.14
				"gun_kata":
					body.rotation = Vector3(-0.04, 0.26, 0.0)
					if ra: ra.rotation.x = -0.88
					if rfa: rfa.rotation.x = -0.58
					if la: la.rotation = Vector3(-0.28, 0.0, -0.18)
					if lfa: lfa.rotation.x = -0.75
				"occult":
					body.position.y = base_y + 0.04 + b * 0.038
					if la: la.rotation = Vector3(-0.35, 0.0, -0.22)
					if ra: ra.rotation = Vector3(-0.78, 0.0, 0.14)
					if rfa: rfa.rotation.x = -0.52 + b * 0.10
				"chainsaw":
					body.rotation = Vector3(-0.12, 0.18, sin(time_sec * 18.0) * 0.015)
					if ra: ra.rotation = Vector3(-0.85, 0.0, 0.18)
					if rfa: rfa.rotation.x = -0.55 + sin(time_sec * 24.0) * 0.03
					if la: la.rotation = Vector3(-0.42, 0.0, -0.26)
					if lfa: lfa.rotation.x = -0.68
				_: # boxer
					body.position.y = base_y + absf(sin(time_sec * 3.8)) * 0.03
					body.rotation = Vector3(-0.06, 0.18, 0.0)
					if la: la.rotation = Vector3(-0.78, 0.14, -0.16)
					if ra: ra.rotation = Vector3(-0.68, -0.14, 0.16)
					if lfa: lfa.rotation.x = -1.28
					if rfa: rfa.rotation.x = -1.20
			if head:
				head.rotation.x = b * 0.035
