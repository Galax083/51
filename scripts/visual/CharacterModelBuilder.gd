class_name CharacterModelBuilder
extends RefCounted

## Carica i modelli 3D scolpiti e texturizzati (.glb) di personaggi, armi e prop,
## preserva le texture PBR ad alta risoluzione incorporate nei GLB, aggancia le armi
## esterne ai socket, gestisce espressioni facciali, levitazione di Manuelito,
## e applica animazioni biomeccanicamente corrette (-Z forward, limiti hard-clamp).

const CHAR_GLB_DIR := "res://assets/models/characters/"
const WEAPON_GLB_DIR := "res://assets/models/weapons/"
const PROP_GLB_DIR := "res://assets/models/props/"
const OUTLINE_SHADER_PATH := "res://shaders/stylized_outline.gdshader"

static var _outline_material: ShaderMaterial = null
static var _glb_cache: Dictionary = {}
static var _pbr_mat_cache: Dictionary = {}

static func get_outline_material() -> ShaderMaterial:
	if _outline_material == null:
		var shader: Shader = load(OUTLINE_SHADER_PATH)
		_outline_material = ShaderMaterial.new()
		_outline_material.shader = shader
		_outline_material.set_shader_parameter("outline_color", Color(0.015, 0.02, 0.025, 1.0))
		_outline_material.set_shader_parameter("outline_width", 0.007)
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
	var outline_on := with_outline and GameState.outline_enabled
	var cache_key := "%s|%s|%.2f|%.2f|%d|%s|%.2f" % [
		preset, color.to_html(true), roughness, metallic, 1 if outline_on else 0,
		emission_color.to_html(true), emission_energy
	]
	if _pbr_mat_cache.has(cache_key):
		return _pbr_mat_cache[cache_key]
	var mat := PbrMaterialFactory.make_material(
		color,
		preset,
		roughness,
		metallic,
		Vector2(2.0, 2.0),
		emission_color if emission_energy > 0.0 else Color("#66ff9e"),
		0.28 if with_outline else 0.14,
		emission_color,
		emission_energy
	)
	if outline_on:
		mat.set_meta("supports_outline", true)
		mat.next_pass = get_outline_material()
	else:
		mat.set_meta("supports_outline", with_outline)
	_pbr_mat_cache[cache_key] = mat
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
	env.tonemap_exposure = 1.14
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.12
	env.adjustment_saturation = 1.14

	env.glow_normalized = false
	env.glow_intensity = 0.85
	env.glow_strength = 1.02
	env.glow_bloom = 0.25
	env.glow_hdr_threshold = 0.88
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT

	env.ssao_radius = 1.35
	env.ssao_intensity = 2.1

	env.volumetric_fog_albedo = fog_color
	env.volumetric_fog_density = fog_density
	env.volumetric_fog_emission = fog_color * 0.16
	env.volumetric_fog_emission_energy = 0.5
	env.volumetric_fog_anisotropy = 0.62

	apply_environment_settings(env)
	return env

static func create_sky_environment(
	sky_top: Color,
	sky_horizon: Color,
	_ground_color: Color,
	ambient_energy: float = 0.48,
	fog_color: Color = Color("#13222e"),
	fog_density: float = 0.01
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

static func instantiate_weapon(weapon_id: String, glow_tint: Color = Color.BLACK, glow_boost: float = 0.0) -> Node3D:
	var ps := _load_packed(WEAPON_GLB_DIR + weapon_id + ".glb")
	if ps == null:
		var fb := Node3D.new()
		fb.name = "MissingWeapon_" + weapon_id
		return fb
	var w := ps.instantiate() as Node3D
	w.name = "ExternalWeapon_" + weapon_id
	var wmats: Array[ShaderMaterial] = []
	_upgrade_materials(w, glow_tint if glow_boost > 0.0 else Color("#d8e8ff"), 0.34, wmats, true)
	if glow_boost > 0.0:
		for sm in wmats:
			var cur_e: float = float(sm.get_shader_parameter("emission_energy"))
			if cur_e > 0.2:
				sm.set_shader_parameter("emission_color", glow_tint)
				sm.set_shader_parameter("emission_energy", maxf(cur_e, glow_boost))
	w.set_meta("weapon_id", weapon_id)
	w.set_meta("weapon_mats", wmats)
	return w

static func _guess_preset(mat_name: String, rough: float, metal: float) -> String:
	var ln := mat_name.to_lower()
	if "wood" in ln or "bark" in ln or "staff" in ln or "haft" in ln or "crate" in ln:
		return "wood"
	if "stone" in ln or "plinth" in ln or "conc" in ln or "rock" in ln:
		return "stone"
	if "snow" in ln:
		return "snow"
	if "metal" in ln or "steel" in ln or "armor" in ln or "iron" in ln or "gold" in ln or "bronze" in ln or "brass" in ln or "chrome" in ln or "chain" in ln or "rim" in ln or "blade" in ln or "tsuba" in ln or "gun" in ln or "barrel" in ln or "saw" in ln or metal > 0.55:
		return "metal"
	if "tee" in ln or "hoodie" in ln or "cargo" in ln or "denim" in ln or "robe" in ln or "coat" in ln or "cloak" in ln or "cape" in ln or "beanie" in ln or "burlap" in ln or "bandage" in ln or "vest" in ln or "hat" in ln or "wrap" in ln or "tape" in ln or "paper" in ln or rough > 0.72:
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
				var orig_tex: Texture2D = null
				var orig_em_tex: Texture2D = null
				if orig is BaseMaterial3D:
					var bm := orig as BaseMaterial3D
					col = bm.albedo_color
					rough = bm.roughness
					metal = bm.metallic
					mname = bm.resource_name
					orig_tex = bm.albedo_texture
					orig_em_tex = bm.emission_texture
					if bm.emission_enabled:
						em_col = bm.emission
						em_en = maxf(bm.emission_energy_multiplier, 1.4)
				# Preserva le texture PBR incorporate nei GLB v5.1.4 (personaggi, armi, jukebox WAV)
				if orig_tex != null or orig_em_tex != null:
					var sm_tex := PbrMaterialFactory.make_material(
						Color.WHITE if orig_tex != null else col,
						_guess_preset(mname, rough, metal),
						rough,
						metal,
						Vector2(1.0, 1.0),
						rim_col,
						rim_str if em_en <= 0.0 else 0.12,
						em_col,
						em_en
					)
					if orig_tex != null:
						sm_tex.set_shader_parameter("albedo_tex", orig_tex)
						sm_tex.set_shader_parameter("use_albedo_tex", true)
						sm_tex.set_shader_parameter("use_roughness_tex", false)
						sm_tex.set_shader_parameter("use_normal_tex", false)
					if orig_em_tex != null and em_en <= 0.0:
						sm_tex.set_shader_parameter("emission_color", Color.WHITE)
						sm_tex.set_shader_parameter("emission_energy", 1.35)
					sm_tex.set_meta("supports_outline", add_outline and em_en <= 0.0)
					if add_outline and em_en <= 0.0 and GameState.outline_enabled:
						sm_tex.next_pass = get_outline_material()
					mi.set_surface_override_material(s, sm_tex)
					out_mats.append(sm_tex)
					continue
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

static func get_weapon_loadout(char_id: String, form_id: String = "") -> Dictionary:
	if form_id == "nasty_katana_grip":
		return {"socket": "RightWeaponSocket", "weapon": "katana_shadow", "tint": Color("#ff8e2b"), "glow": 2.4, "rot": Vector3(0, 0, 0), "scale": 1.04}
	if form_id == "sansqlv_katana_grip":
		return {"socket": "RightWeaponSocket", "weapon": "katana_shadow", "tint": Color("#6bff8a"), "glow": 2.4, "rot": Vector3(0, 0, 0), "scale": 1.12}
	if form_id == "sansqlv_awakened":
		return {"socket": "RightWeaponSocket", "weapon": "bone_blade", "tint": Color("#39ff6d"), "glow": 3.0, "rot": Vector3(0, 0, 0), "scale": 1.14}
	if form_id == "aledez_katana_grip":
		return {"socket": "LeftWeaponSocket", "weapon": "katana_shadow", "tint": Color("#b46bff"), "glow": 2.4, "rot": Vector3(0, 0, 0), "scale": 1.02, "secondary": {"socket": "RightWeaponSocket", "weapon": "plasma_pistol", "tint": Color("#b46bff"), "glow": 3.0, "rot": Vector3(-90, 0, 0), "scale": 1.06}}
	if form_id == "aledez_demon":
		return {"socket": "RightWeaponSocket", "weapon": "plasma_pistol", "tint": Color("#ff2442"), "glow": 4.2, "rot": Vector3(-90, 0, 0), "scale": 1.1}
	if form_id == "manuelito_demon":
		return {"socket": "FloatingSocket_R", "weapon": "occult_grimoire", "tint": Color("#ff2b4a"), "glow": 4.0, "rot": Vector3(12, -20, 0), "scale": 1.18}
	if form_id == "sonny_final":
		return {"socket": "RightWeaponSocket", "weapon": "chainsaw_sawjer", "tint": Color("#ff1233"), "glow": 3.6, "rot": Vector3(0, 0, 0), "scale": 1.16}

	match char_id:
		"nastysean":
			return {"socket": "RightWeaponSocket", "weapon": "brass_knuckles", "tint": Color("#ff9c42"), "glow": 0.0, "rot": Vector3(0, 0, 0), "scale": 1.05, "secondary": {"socket": "LeftWeaponSocket", "weapon": "brass_knuckles", "tint": Color("#ff9c42"), "glow": 0.0}}
		"sansqlv":
			return {"socket": "RightWeaponSocket", "weapon": "brass_knuckles", "tint": Color("#6bff8a"), "glow": 0.0, "rot": Vector3(0, 0, 0), "scale": 1.24, "secondary": {"socket": "LeftWeaponSocket", "weapon": "brass_knuckles", "tint": Color("#6bff8a"), "glow": 0.0}}
		"aledez":
			return {"socket": "RightWeaponSocket", "weapon": "plasma_pistol", "tint": Color("#d066ff"), "glow": 3.6, "rot": Vector3(-90, 0, 0), "scale": 1.06}
		"manuelito":
			return {"socket": "FloatingSocket_R", "weapon": "occult_grimoire", "tint": Color("#4da8ff"), "glow": 3.4, "rot": Vector3(14, -22, 0), "scale": 1.08}
		"sonny_sawjer":
			return {"socket": "RightWeaponSocket", "weapon": "chainsaw_sawjer", "tint": Color("#ff3b4a"), "glow": 2.4, "rot": Vector3(0, 0, 0), "scale": 1.08}
		"vecchio_mihay":
			return {"socket": "RightWeaponSocket", "weapon": "owl_staff", "tint": Color("#ff9b42"), "glow": 3.6, "rot": Vector3(-78, 0, 0), "scale": 1.02}
		"scarecrow_fighter":
			return {"socket": "RightWeaponSocket", "weapon": "slaughter_scythe", "tint": Color("#39ff6d"), "glow": 3.4, "rot": Vector3(0, 0, 0), "scale": 1.06}
		"bat_samurai":
			return {"socket": "RightWeaponSocket", "weapon": "katana_shadow", "tint": Color("#a06bff"), "glow": 2.8, "rot": Vector3(0, 0, 0), "scale": 1.12}
		_:
			return {}

static func _attach_single_weapon(rig: Node3D, socket_name: String, weapon_id: String, tint: Color, glow: float, rot_deg: Vector3, sc: float, pbr_mats: Array[ShaderMaterial]) -> Node3D:
	var sock := rig.find_child(socket_name, true, false) as Node3D
	if sock == null:
		return null
	var w := instantiate_weapon(weapon_id, tint, glow)
	w.rotation_degrees = rot_deg
	w.scale = Vector3.ONE * sc
	sock.add_child(w)
	if w.has_meta("weapon_mats"):
		for sm in w.get_meta("weapon_mats"):
			pbr_mats.append(sm)
	return w

static func attach_character_weapons(rig: Node3D, char_id: String, form_id: String, pbr_mats: Array[ShaderMaterial]) -> Node3D:
	var loadout := get_weapon_loadout(char_id, form_id)
	if loadout.is_empty():
		return null
	var primary := _attach_single_weapon(
		rig,
		str(loadout.get("socket", "RightWeaponSocket")),
		str(loadout.get("weapon", "")),
		loadout.get("tint", Color.WHITE),
		float(loadout.get("glow", 0.0)),
		loadout.get("rot", Vector3.ZERO),
		float(loadout.get("scale", 1.0)),
		pbr_mats
	)
	if loadout.has("secondary"):
		var sec: Dictionary = loadout["secondary"]
		_attach_single_weapon(
			rig,
			str(sec.get("socket", "LeftWeaponSocket")),
			str(sec.get("weapon", "")),
			sec.get("tint", Color.WHITE),
			float(sec.get("glow", 0.0)),
			sec.get("rot", Vector3.ZERO),
			float(sec.get("scale", 1.0)),
			pbr_mats
		)
	if primary:
		rig.set_meta("primary_weapon", primary)
		var tip := primary.find_child("TipAnchor", true, false) as Node3D
		if tip:
			rig.set_meta("weapon_tip", tip)
	return primary

static func get_weapon_tip_global(rig: Node3D) -> Vector3:
	if rig == null:
		return Vector3.ZERO
	if rig.has_meta("weapon_tip"):
		var tip: Node3D = rig.get_meta("weapon_tip")
		if is_instance_valid(tip):
			return tip.global_position
	return rig.global_position + Vector3(0, 1.2, 0)

static func detach_primary_weapon(rig: Node3D) -> Node3D:
	if rig == null or not rig.has_meta("primary_weapon"):
		return null
	var w: Node3D = rig.get_meta("primary_weapon")
	if not is_instance_valid(w) or w.get_parent() == null:
		return null
	var gt := w.global_transform
	w.get_parent().remove_child(w)
	rig.remove_meta("primary_weapon")
	rig.remove_meta("weapon_tip")
	w.set_meta("detached_global_transform", gt)
	return w

static func _apply_form_visuals(rig: Node3D, _char_id: String, form_id: String, pbr_mats: Array[ShaderMaterial]) -> void:
	var head := rig.find_child("HeadPivot", true, false) as Node3D
	var body := rig.find_child("BodyPivot", true, false) as Node3D
	var spikes := rig.find_child("BoneSpikes", true, false) as Node3D

	if spikes:
		spikes.visible = (form_id == "sansqlv_awakened")
	var skull_mask := rig.find_child("V514_SkullHalfMask", true, false) as Node3D
	if skull_mask:
		skull_mask.visible = (form_id == "sansqlv_awakened")

	if form_id.is_empty():
		return

	var aura_col := Color("#39ff6d")
	match form_id:
		"nasty_katana_grip":
			aura_col = Color("#ff8e2b")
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
		"sansqlv_awakened":
			aura_col = Color("#39ff6d")
			if head and skull_mask == null:
				var mask := MeshInstance3D.new()
				var mm := BoxMesh.new()
				mm.size = Vector3(0.24, 0.16, 0.1)
				mask.mesh = mm
				mask.position = Vector3(0.05, 0.02, -0.14)
				mask.material_override = make_pbr_mat(Color("#e8f2e4"), 0.28, 0.1, false, aura_col, 1.4)
				head.add_child(mask)
		"aledez_shadow_grip":
			aura_col = Color("#d066ff")
		"aledez_katana_grip":
			aura_col = Color("#b46bff")
		"aledez_demon":
			aura_col = Color("#ff2442")
			if head:
				for sx in [-1.0, 1.0]:
					var horn := MeshInstance3D.new()
					var hm := CylinderMesh.new()
					hm.top_radius = 0.01; hm.bottom_radius = 0.048; hm.height = 0.32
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
					bm.size = Vector3(0.95, 0.58, 0.05)
					wing.mesh = bm
					wing.position = Vector3(sx * 0.58, 0.36, 0.24)
					wing.rotation_degrees = Vector3(10, sx * 24, -sx * 24)
					wing.material_override = wm
					body.add_child(wing)
		"sonny_risveglio":
			aura_col = Color("#ff3b4a")
		"sonny_final":
			aura_col = Color("#ff1233")
			if body:
				body.scale = Vector3(1.08, 1.06, 1.08)

	for sm in pbr_mats:
		sm.set_shader_parameter("rim_color", aura_col)
		sm.set_shader_parameter("rim_strength", 0.72)

	var aura := OmniLight3D.new()
	aura.name = "FormAuraLight"
	aura.position = Vector3(0, 1.25, 0)
	aura.light_color = aura_col
	aura.light_energy = 1.9
	aura.omni_range = 3.9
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
	_upgrade_materials(rig, rim_col, 0.38, pbr_mats, true)
	attach_character_weapons(rig, char_id, form_id, pbr_mats)
	_apply_form_visuals(rig, char_id, form_id, pbr_mats)

	var float_halo: MeshInstance3D = null
	if char_id == "manuelito":
		float_halo = MeshInstance3D.new()
		float_halo.name = "FloatHalo"
		var tm := TorusMesh.new()
		tm.inner_radius = 0.42
		tm.outer_radius = 0.50
		tm.rings = 24
		tm.ring_segments = 10
		float_halo.mesh = tm
		var hcol := Color("#ff2b4a") if form_id == "manuelito_demon" else Color("#4da8ff")
		float_halo.material_override = make_pbr_mat(hcol, 0.1, 0.0, false, hcol, 3.4)
		float_halo.position = Vector3(0.0, 0.08, 0.0)
		rig.add_child(float_halo)

	var brow_l := rig.find_child("Brow_L", true, false) as Node3D
	var brow_r := rig.find_child("Brow_R", true, false) as Node3D
	var eye_l := rig.find_child("Eye_L", true, false) as Node3D
	var eye_r := rig.find_child("Eye_R", true, false) as Node3D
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
		"float_r": rig.find_child("FloatingSocket_R", true, false) as Node3D,
		"w_sock_r": rig.find_child("RightWeaponSocket", true, false) as Node3D,
		"brow_l": brow_l,
		"brow_r": brow_r,
		"eye_l": eye_l,
		"eye_r": eye_r,
		"wheat": rig.find_child("WheatStraw", true, false) as Node3D,
		"float_halo": float_halo,
	}
	var body: Node3D = joints["body"]
	joints["base_y"] = body.position.y if body else 0.96
	joints["base_scale"] = body.scale if body else Vector3.ONE
	joints["float_r_base"] = joints["float_r"].position if joints["float_r"] else Vector3(0.48, 0.28, -0.24)
	joints["brow_l_base"] = brow_l.rotation if brow_l else Vector3.ZERO
	joints["brow_r_base"] = brow_r.rotation if brow_r else Vector3.ZERO
	joints["eye_l_sy"] = eye_l.scale.y if eye_l else 1.0
	joints["eye_r_sy"] = eye_r.scale.y if eye_r else 1.0
	joints["blink_offset"] = float(abs(char_id.hash()) % 100) * 0.037

	rig.set_meta("joints", joints)
	rig.set_meta("pbr_mats", pbr_mats)
	rig.set_meta("char_id", char_id)
	rig.set_meta("form_id", form_id)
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

static func _attack_phase(p: float) -> Vector2:
	var t := clampf(p, 0.0, 1.0)
	if t < 0.28:
		var u := t / 0.28
		return Vector2(sin(u * PI * 0.5), 0.0) # wind-up 0..1
	elif t < 0.44:
		var u := (t - 0.28) / 0.16
		var e := 1.0 - pow(1.0 - u, 3.0)
		return Vector2(1.0 - e, e) # fast strike snap
	elif t < 0.62:
		return Vector2(0.0, 1.0) # impact follow-through
	else:
		var u := (t - 0.62) / 0.38
		return Vector2(0.0, 1.0 - u * u) # smooth recovery

static func _blend_vec3(node: Node3D, target: Vector3, w: float) -> void:
	if node == null:
		return
	if w >= 0.999:
		node.rotation = target
	else:
		node.rotation = Vector3(
			lerp_angle(node.rotation.x, target.x, w),
			lerp_angle(node.rotation.y, target.y, w),
			lerp_angle(node.rotation.z, target.z, w)
		)

static func animate_rig(
	rig: Node3D,
	state: String,
	time_sec: float,
	idle_style: String = "boxer",
	move_progress: float = 0.5,
	delta: float = 0.016
) -> void:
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
	var float_r: Node3D = j.get("float_r")
	var base_y := float(j.get("base_y", 0.96))

	# Regole biomeccaniche GLB (-Z = avanti, arti appesi lungo -Y):
	# - Spalle (.x): > 0 = avanti (-Z)
	# - Gomiti (.x): SEMPRE >= 0 (piega in avanti verso -Z)
	# - Anche (.x): > 0 = calcio/passo avanti (-Z), < 0 = spinta dietro (+Z)
	# - Ginocchia (.x): SEMPRE <= 0 (piega indietro verso +Z)
	# - Busto (.x): < 0 = inclina avanti (-Z), > 0 = inclina indietro (+Z)
	# - Mantello (.x): SEMPRE <= 0 (svolazza indietro verso +Z)
	var t_by := base_y
	var t_body := Vector3.ZERO
	var t_head := Vector3.ZERO
	var t_la := Vector3.ZERO
	var t_ra := Vector3.ZERO
	var t_lfa := Vector3(0.25, 0.0, 0.0)
	var t_rfa := Vector3(0.25, 0.0, 0.0)
	var t_ll := Vector3.ZERO
	var t_rl := Vector3.ZERO
	var t_ls := Vector3(-0.08, 0.0, 0.0)
	var t_rs := Vector3(-0.08, 0.0, 0.0)
	var t_cape := Vector3(-0.08 - absf(sin(time_sec * 3.0)) * 0.08, 0.0, 0.0)

	if float_r:
		var fb: Vector3 = j.get("float_r_base", Vector3(0.48, 0.28, -0.24))
		float_r.position = fb + Vector3(0.0, sin(time_sec * 3.1) * 0.075, cos(time_sec * 2.0) * 0.03)
		float_r.rotation.y = sin(time_sec * 1.4) * 0.22

	var p := clampf(move_progress, 0.0, 1.0)
	var ph := _attack_phase(p)
	var wind := ph.x
	var hit := ph.y

	var is_floater: bool = str(rig.get_meta("char_id", "")) == "manuelito"
	var float_halo: Node3D = j.get("float_halo")
	if float_halo:
		float_halo.rotation.y = time_sec * (2.6 if state == "run" else 1.4)
		var hscale := 1.0 + sin(time_sec * 3.8) * 0.08 + (0.14 if state == "run" or state == "dash_step" else 0.0)
		float_halo.scale = Vector3(hscale, 1.0, hscale)
		float_halo.position.y = 0.08 + sin(time_sec * 2.8) * 0.03

	match state:
		"run":
			if is_floater:
				# Animazione di fluttuazione distintiva del 4° personaggio (Manuelito)
				var hover := sin(time_sec * 4.2)
				var drift := sin(time_sec * 2.1)
				t_by = base_y + 0.30 + hover * 0.085
				t_body = Vector3(-0.32, drift * 0.14, -drift * 0.07)
				t_head = Vector3(0.24, -drift * 0.08, 0.0)
				t_ll = Vector3(-0.26 + hover * 0.08, 0.0, -0.06)
				t_rl = Vector3(-0.42 - hover * 0.08, 0.0, 0.06)
				t_ls = Vector3(-0.38 - maxf(0.0, hover) * 0.12, 0.0, 0.0)
				t_rs = Vector3(-0.56 - maxf(0.0, -hover) * 0.12, 0.0, 0.0)
				t_la = Vector3(0.32 + hover * 0.10, -0.18, -0.34)
				t_ra = Vector3(0.46 - hover * 0.10, 0.22, 0.36)
				t_lfa = Vector3(0.62, 0.0, 0.0)
				t_rfa = Vector3(0.74, 0.0, 0.0)
				t_cape = Vector3(-0.74 - absf(hover) * 0.18, drift * 0.12, 0.0)
			else:
				var phase := time_sec * 11.5
				var s := sin(phase)
				t_ll = Vector3(s * 0.78, 0.0, 0.0)
				t_rl = Vector3(-s * 0.78, 0.0, 0.0)
				t_ls = Vector3(-clampf(sin(phase - 1.1) * 0.95 + 0.35, 0.05, 1.35), 0.0, 0.0)
				t_rs = Vector3(-clampf(sin(phase + PI - 1.1) * 0.95 + 0.35, 0.05, 1.35), 0.0, 0.0)
				t_la = Vector3(-s * 0.65, 0.0, -0.14)
				t_ra = Vector3(s * 0.65, 0.0, 0.14)
				t_lfa = Vector3(0.55 + maxf(0.0, -s) * 0.45, 0.0, 0.0)
				t_rfa = Vector3(0.55 + maxf(0.0, s) * 0.45, 0.0, 0.0)
				t_body = Vector3(-0.15, -s * 0.14, 0.0)
				t_head = Vector3(0.10, s * 0.06, 0.0)
				t_by = base_y + absf(cos(phase)) * 0.06
				t_cape = Vector3(-0.45 - absf(s) * 0.14, 0.0, 0.0)
		"walk_back":
			var swb := sin(time_sec * 8.5)
			if is_floater:
				t_by = base_y + 0.24 + sin(time_sec * 3.6) * 0.07
				t_body = Vector3(0.12, swb * 0.1, 0.0)
				t_ll = Vector3(0.16, 0.0, -0.05); t_rl = Vector3(-0.18, 0.0, 0.05)
				t_ls = Vector3(-0.32, 0.0, 0.0); t_rs = Vector3(-0.44, 0.0, 0.0)
				t_la = Vector3(0.84, -0.16, -0.22); t_ra = Vector3(0.76, 0.16, 0.22)
				t_lfa = Vector3(1.02, 0.0, 0.0); t_rfa = Vector3(0.96, 0.0, 0.0)
				t_cape = Vector3(-0.08, 0.0, 0.0)
			else:
				t_by = base_y + absf(swb) * 0.035 - 0.015
				t_body = Vector3(0.06, swb * 0.1, 0.0)
				t_ll = Vector3(-swb * 0.48, 0.0, 0.0)
				t_rl = Vector3(swb * 0.48, 0.0, 0.0)
				t_ls = Vector3(-maxf(0.0, -swb) * 0.46 - 0.08, 0.0, 0.0)
				t_rs = Vector3(-maxf(0.0, swb) * 0.46 - 0.08, 0.0, 0.0)
				t_la = Vector3(0.76, -0.14, -0.12)
				t_ra = Vector3(0.68, 0.14, 0.12)
				t_lfa = Vector3(1.18, 0.0, 0.0); t_rfa = Vector3(1.12, 0.0, 0.0)
				t_cape = Vector3(-0.05, 0.0, 0.0)
		"dash_step":
			t_by = (base_y + 0.26) if is_floater else (base_y - 0.10)
			t_body = Vector3(-0.46 if is_floater else -0.42, 0.0, 0.0)
			t_head = Vector3(0.32, 0.0, 0.0)
			t_la = Vector3(-0.78, 0.0, -0.28); t_ra = Vector3(-0.78, 0.0, 0.28)
			t_lfa = Vector3(0.32, 0.0, 0.0); t_rfa = Vector3(0.32, 0.0, 0.0)
			t_ll = Vector3(-0.35 if is_floater else 0.62, 0.0, 0.0)
			t_ls = Vector3(-0.52 if is_floater else -0.72, 0.0, 0.0)
			t_rl = Vector3(-0.68, 0.0, 0.0); t_rs = Vector3(-0.34, 0.0, 0.0)
			t_cape = Vector3(-0.92 if is_floater else -0.82, 0.0, 0.0)
		"jump":
			t_by = base_y + (0.28 if is_floater else 0.08)
			t_body = Vector3(-0.12, 0.0, 0.0)
			t_head = Vector3(-0.10, 0.0, 0.0)
			t_la = Vector3(0.75, 0.0, -0.26); t_ra = Vector3(0.75, 0.0, 0.26)
			t_lfa = Vector3(0.75, 0.0, 0.0); t_rfa = Vector3(0.75, 0.0, 0.0)
			t_ll = Vector3(0.22 if is_floater else 0.55, 0.0, 0.0)
			t_ls = Vector3(-0.55 if is_floater else -1.05, 0.0, 0.0)
			t_rl = Vector3(0.25, 0.0, 0.0); t_rs = Vector3(-0.65, 0.0, 0.0)
			t_cape = Vector3(-0.55, 0.0, 0.0)
		"block":
			t_by = (base_y + 0.20) if is_floater else (base_y - 0.08)
			t_body = Vector3(-0.08, 0.0, 0.0)
			t_la = Vector3(1.25, -0.28, -0.18); t_ra = Vector3(1.25, 0.28, 0.18)
			t_lfa = Vector3(1.35, 0.0, 0.0); t_rfa = Vector3(1.35, 0.0, 0.0)
			t_ll = Vector3(0.22, 0.0, 0.0); t_ls = Vector3(-0.35, 0.0, 0.0)
			t_rl = Vector3(-0.18, 0.0, 0.0); t_rs = Vector3(-0.35, 0.0, 0.0)
			t_cape = Vector3(-0.18, 0.0, 0.0)
		"jab_l":
			t_body = Vector3(-0.06 - hit * 0.10, wind * 0.28 - hit * 0.38, 0.0)
			t_la = Vector3(0.45 - wind * 0.25 + hit * 1.15, 0.0, -0.10)
			t_lfa = Vector3(lerpf(0.95, 0.08, hit), 0.0, 0.0)
			t_ra = Vector3(0.68, 0.12, 0.16); t_rfa = Vector3(1.18, 0.0, 0.0)
			t_ll = Vector3(0.20, 0.0, 0.0); t_ls = Vector3(-0.26, 0.0, 0.0)
			t_rl = Vector3(-0.18, 0.0, 0.0); t_rs = Vector3(-0.22, 0.0, 0.0)
		"jab_r", "palm_r", "attack":
			t_body = Vector3(-0.06 - hit * 0.10, -wind * 0.28 + hit * 0.40, 0.0)
			t_ra = Vector3(0.45 - wind * 0.25 + hit * 1.18, 0.0, 0.10)
			t_rfa = Vector3(lerpf(0.95, 0.08, hit), 0.0, 0.0)
			t_la = Vector3(0.68, -0.12, -0.16); t_lfa = Vector3(1.18, 0.0, 0.0)
			t_ll = Vector3(0.18, 0.0, 0.0); t_ls = Vector3(-0.24, 0.0, 0.0)
			t_rl = Vector3(-0.20, 0.0, 0.0); t_rs = Vector3(-0.24, 0.0, 0.0)
		"hook_l", "elbow_l":
			t_body = Vector3(-0.14 * hit, wind * 0.46 - hit * 0.62, -0.06 * hit)
			t_la = Vector3(0.95 + hit * 0.42, -wind * 0.42 + hit * 0.48, -0.45)
			t_lfa = Vector3(1.15, 0.0, 0.0)
			t_ra = Vector3(0.62, 0.14, 0.18); t_rfa = Vector3(1.12, 0.0, 0.0)
			t_ls = Vector3(-0.28, 0.0, 0.0); t_rs = Vector3(-0.22, 0.0, 0.0)
		"hook_r":
			t_body = Vector3(-0.14 * hit, -wind * 0.46 + hit * 0.62, 0.06 * hit)
			t_ra = Vector3(0.95 + hit * 0.42, wind * 0.42 - hit * 0.48, 0.45)
			t_rfa = Vector3(1.15, 0.0, 0.0)
			t_la = Vector3(0.62, -0.14, -0.18); t_lfa = Vector3(1.12, 0.0, 0.0)
			t_ls = Vector3(-0.22, 0.0, 0.0); t_rs = Vector3(-0.28, 0.0, 0.0)
		"uppercut", "sans_bone_upper":
			t_by = base_y - wind * 0.14 + hit * 0.24
			t_body = Vector3(wind * 0.10 - hit * 0.24, -wind * 0.32 + hit * 0.48, 0.0)
			t_ra = Vector3(0.25 - wind * 0.45 + hit * 2.15, 0.0, 0.16)
			t_rfa = Vector3(lerpf(1.20, 0.48, hit), 0.0, 0.0)
			t_la = Vector3(0.35 - hit * 0.35, 0.0, -0.22); t_lfa = Vector3(0.95, 0.0, 0.0)
			t_rl = Vector3(hit * 0.72, 0.0, 0.0); t_rs = Vector3(-0.35 - hit * 0.72, 0.0, 0.0)
			t_ll = Vector3(-hit * 0.25, 0.0, 0.0); t_ls = Vector3(-0.20, 0.0, 0.0)
		"sans_shoulder_ram":
			t_by = base_y - 0.14
			t_body = Vector3(-0.36, -0.62 * hit + 0.28 * (1.0 - p), -0.14)
			t_head = Vector3(0.22, 0.42 * hit, 0.0)
			t_ra = Vector3(1.18, 0.52, 0.42); t_rfa = Vector3(1.48, 0.0, 0.0)
			t_la = Vector3(-0.42, -0.18, -0.34); t_lfa = Vector3(0.75, 0.0, 0.0)
			t_ll = Vector3(0.62, 0.0, -0.1); t_ls = Vector3(-0.56, 0.0, 0.0)
			t_rl = Vector3(-0.58, 0.0, 0.1); t_rs = Vector3(-0.32, 0.0, 0.0)
		"sans_quake_slam":
			var phase_slam := clampf((p - 0.12) / 0.42, 0.0, 1.0)
			var follow := clampf((p - 0.54) / 0.46, 0.0, 1.0)
			t_by = base_y + (0.18 * sin(phase_slam * PI)) - (0.34 * maxf(phase_slam, 1.0 - follow) if p > 0.35 else 0.12)
			t_body = Vector3(lerpf(0.28, -0.68, phase_slam), 0.35 * sin(p * PI), 0.0)
			t_ra = Vector3(lerpf(1.75, 0.82, phase_slam), 0.18, 0.32)
			t_la = Vector3(lerpf(1.65, 0.78, phase_slam), -0.18, -0.32)
			t_rfa = Vector3(lerpf(1.15, 0.28, phase_slam), 0.0, 0.0)
			t_lfa = Vector3(lerpf(1.15, 0.28, phase_slam), 0.0, 0.0)
			t_ll = Vector3(0.78, 0.0, -0.14); t_ls = Vector3(-1.24, 0.0, 0.0)
			t_rl = Vector3(-0.52, 0.0, 0.14); t_rs = Vector3(-0.62, 0.0, 0.0)
		"kick_low", "kick_l", "sweep_low":
			t_body = Vector3(hit * 0.20, -hit * 0.34, hit * 0.12)
			t_ll = Vector3(-wind * 0.32 + hit * 1.15, 0.0, 0.0)
			t_ls = Vector3(-0.68 * wind - 0.12, 0.0, 0.0)
			t_rl = Vector3(-hit * 0.20, 0.0, 0.0); t_rs = Vector3(-0.18, 0.0, 0.0)
			t_la = Vector3(-hit * 0.35, 0.0, -0.28); t_ra = Vector3(0.60, 0.0, 0.22)
			t_lfa = Vector3(0.85, 0.0, 0.0); t_rfa = Vector3(0.92, 0.0, 0.0)
		"kick_high", "kick_r":
			t_body = Vector3(hit * 0.28, hit * 0.38, -hit * 0.18)
			t_rl = Vector3(-wind * 0.35 + hit * 1.62, 0.0, 0.0)
			t_rs = Vector3(-0.75 * wind - 0.08, 0.0, 0.0)
			t_ll = Vector3(-hit * 0.22, 0.0, 0.0); t_ls = Vector3(-0.16, 0.0, 0.0)
			t_ra = Vector3(-hit * 0.38, 0.0, 0.28); t_la = Vector3(0.62, 0.0, -0.22)
			t_lfa = Vector3(0.85, 0.0, 0.0); t_rfa = Vector3(0.82, 0.0, 0.0)
		"spin_kick":
			t_by = base_y + sin(p * PI) * 0.22
			t_body = Vector3(0.18, p * TAU, -0.32 * sin(p * PI))
			t_rl = Vector3(0.45 + hit * 1.15, 0.0, 0.0); t_rs = Vector3(-0.15, 0.0, 0.0)
			t_ll = Vector3(0.32, 0.0, 0.0); t_ls = Vector3(-0.85, 0.0, 0.0)
			t_la = Vector3(0.48, 0.0, -0.45); t_ra = Vector3(0.48, 0.0, 0.45)
			t_lfa = Vector3(0.65, 0.0, 0.0); t_rfa = Vector3(0.65, 0.0, 0.0)
			t_cape = Vector3(-0.62, 0.0, 0.0)
		"dash_knee":
			t_by = base_y + hit * 0.16
			t_body = Vector3(-0.32, hit * 0.14, 0.0)
			t_rl = Vector3(0.45 + hit * 1.05, 0.0, 0.0); t_rs = Vector3(-1.45, 0.0, 0.0)
			t_ll = Vector3(-0.35 * hit, 0.0, 0.0); t_ls = Vector3(-0.32, 0.0, 0.0)
			t_la = Vector3(-0.48, 0.0, -0.22); t_ra = Vector3(-0.48, 0.0, 0.22)
			t_lfa = Vector3(0.65, 0.0, 0.0); t_rfa = Vector3(0.65, 0.0, 0.0)
			t_cape = Vector3(-0.58, 0.0, 0.0)
		"slash_h", "dash_slash", "iaido_draw":
			t_body = Vector3(-0.18 * hit, -wind * 0.58 + hit * 0.72, 0.0)
			t_ra = Vector3(0.95 + hit * 0.55, wind * 0.72 - hit * 0.68, 0.35)
			t_rfa = Vector3(0.28 + wind * 0.42, 0.0, 0.0)
			t_la = Vector3(-0.28, 0.0, -0.26); t_lfa = Vector3(0.62, 0.0, 0.0)
			t_ll = Vector3(0.22, 0.0, 0.0); t_ls = Vector3(-0.28, 0.0, 0.0)
			t_cape = Vector3(-0.42, 0.0, 0.0)
		"slash_v", "chainsaw_rip":
			var arc := lerpf(2.35, 0.68, clampf(p * 1.4, 0.0, 1.0))
			t_body = Vector3(0.18 - 0.52 * p, 0.22, 0.0)
			t_ra = Vector3(arc, 0.0, -0.10)
			t_rfa = Vector3(0.28, 0.0, 0.0)
			t_la = Vector3(0.45, 0.0, -0.18); t_lfa = Vector3(0.68, 0.0, 0.0)
			t_ls = Vector3(-0.28, 0.0, 0.0); t_rs = Vector3(-0.24, 0.0, 0.0)
		"spin_slash", "scythe_reap":
			t_body = Vector3(-0.20, p * TAU, 0.0)
			t_ra = Vector3(1.38, -0.45, 0.36); t_rfa = Vector3(0.22, 0.0, 0.0)
			t_la = Vector3(0.88, 0.35, -0.30); t_lfa = Vector3(0.55, 0.0, 0.0)
			t_ls = Vector3(-0.32, 0.0, 0.0); t_rs = Vector3(-0.32, 0.0, 0.0)
			t_cape = Vector3(-0.62, 0.0, 0.0)
		"overhead_slam", "slam_double", "staff_smash":
			var swing_t := clampf((p - 0.14) / 0.42, 0.0, 1.0)
			var swing_curve := swing_t * swing_t * (3.0 - 2.0 * swing_t)
			t_by = base_y + (0.08 * (1.0 - swing_curve)) - (0.24 * swing_curve)
			t_body = Vector3(lerpf(0.22, -0.62, swing_curve), -0.25 * (1.0 - swing_curve) + 0.2 * swing_curve, 0.0)
			t_head = Vector3(lerpf(-0.18, 0.28, swing_curve), 0.0, 0.0)
			t_ra = Vector3(lerpf(1.72, 0.68, swing_curve), lerpf(0.42, -0.22, swing_curve), 0.28)
			t_la = Vector3(lerpf(1.48, 0.72, swing_curve), lerpf(-0.32, 0.18, swing_curve), -0.28)
			t_rfa = Vector3(lerpf(1.38, 0.36, swing_curve), 0.0, 0.0)
			t_lfa = Vector3(lerpf(1.22, 0.42, swing_curve), 0.0, 0.0)
			t_ll = Vector3(0.44 * swing_curve + 0.16, 0.0, -0.1); t_ls = Vector3(-0.62 * swing_curve - 0.18, 0.0, 0.0)
			t_rl = Vector3(-0.34 * swing_curve - 0.12, 0.0, 0.1); t_rs = Vector3(-0.38 * swing_curve - 0.12, 0.0, 0.0)
		"ground_pound":
			t_by = base_y + wind * 0.14 - hit * 0.26
			t_body = Vector3(wind * 0.18 - hit * 0.56, 0.0, 0.0)
			t_la = Vector3(wind * 2.35 + hit * 1.25, 0.0, -0.18)
			t_ra = Vector3(wind * 2.35 + hit * 1.25, 0.0, 0.18)
			t_lfa = Vector3(0.38, 0.0, 0.0); t_rfa = Vector3(0.38, 0.0, 0.0)
			t_ll = Vector3(hit * 0.78, 0.0, 0.0); t_ls = Vector3(-hit * 1.18 - 0.12, 0.0, 0.0)
			t_rl = Vector3(hit * 0.78, 0.0, 0.0); t_rs = Vector3(-hit * 1.18 - 0.12, 0.0, 0.0)
			t_cape = Vector3(-0.48, 0.0, 0.0)
		"gun_shot", "gun_blast", "gun_spin":
			var recoil := maxf(0.0, sin(clampf((p - 0.22) * 2.4, 0.0, 1.0) * PI))
			t_body = Vector3(0.04 * recoil, 0.32 + (p * TAU if state == "gun_spin" else 0.0), 0.0)
			t_head = Vector3(-0.04 * recoil, -0.24, 0.0)
			t_ra = Vector3(1.54 + 0.16 * recoil, 0.04, 0.0)
			t_rfa = Vector3(0.04 + 0.10 * recoil, 0.0, 0.0)
			t_la = Vector3(0.74, -0.26, -0.22); t_lfa = Vector3(0.98, 0.0, 0.0)
			t_ll = Vector3(0.22, 0.0, -0.06); t_ls = Vector3(-0.24, 0.0, 0.0)
			t_rl = Vector3(-0.24, 0.0, 0.06); t_rs = Vector3(-0.18, 0.0, 0.0)
		"gun_backflip":
			t_by = base_y + sin(p * PI) * 0.36
			t_body = Vector3(p * TAU * 0.5, 0.25, 0.0)
			t_ra = Vector3(1.52, 0.0, 0.08); t_rfa = Vector3(0.08, 0.0, 0.0)
			t_la = Vector3(1.18, 0.0, -0.22); t_lfa = Vector3(0.28, 0.0, 0.0)
			t_ll = Vector3(0.65, 0.0, 0.0); t_ls = Vector3(-1.10, 0.0, 0.0)
			t_rl = Vector3(0.32, 0.0, 0.0); t_rs = Vector3(-0.82, 0.0, 0.0)
		"occult_palm_slash":
			var swp := clampf((p - 0.10) / 0.55, 0.0, 1.0)
			var cs := swp * swp * (3.0 - 2.0 * swp)
			t_by = base_y + 0.30 + sin(p * PI) * 0.08
			t_body = Vector3(-0.26, lerpf(-0.72, 0.78, cs), -0.08)
			t_head = Vector3(0.12, lerpf(0.38, -0.44, cs), 0.0)
			t_ra = Vector3(lerpf(1.22, 1.56, cs), lerpf(-0.85, 0.96, cs), 0.34)
			t_rfa = Vector3(lerpf(0.95, 0.18, cs), 0.0, 0.0)
			t_la = Vector3(0.34, -0.26, -0.46); t_lfa = Vector3(0.84, 0.0, 0.0)
			t_ll = Vector3(-0.22, 0.0, -0.08); t_ls = Vector3(-0.44, 0.0, 0.0)
			t_rl = Vector3(-0.36, 0.0, 0.08); t_rs = Vector3(-0.56, 0.0, 0.0)
			t_cape = Vector3(-0.82, lerpf(0.32, -0.32, cs), 0.0)
		"occult_whip_arc":
			var swl := clampf((p - 0.10) / 0.55, 0.0, 1.0)
			var cl := swl * swl * (3.0 - 2.0 * swl)
			t_by = base_y + 0.34 + sin(p * PI) * 0.10
			t_body = Vector3(-0.24, lerpf(0.76, -0.78, cl), 0.10)
			t_head = Vector3(0.10, lerpf(-0.38, 0.42, cl), 0.0)
			t_la = Vector3(lerpf(1.18, 1.62, cl), lerpf(0.88, -0.92, cl), -0.38)
			t_lfa = Vector3(lerpf(1.02, 0.16, cl), 0.0, 0.0)
			t_ra = Vector3(0.68, 0.28, 0.38); t_rfa = Vector3(0.74, 0.0, 0.0)
			t_ll = Vector3(-0.34, 0.0, -0.06); t_ls = Vector3(-0.52, 0.0, 0.0)
			t_rl = Vector3(-0.20, 0.0, 0.06); t_rs = Vector3(-0.42, 0.0, 0.0)
			t_cape = Vector3(-0.88, lerpf(-0.36, 0.36, cl), 0.0)
		"occult_nova":
			t_by = base_y + 0.38 + sin(p * PI) * 0.22
			t_body = Vector3(-0.18, p * TAU, 0.0)
			t_head = Vector3(-0.10, 0.0, 0.0)
			t_la = Vector3(1.56, -0.45, -0.62); t_ra = Vector3(1.56, 0.45, 0.62)
			t_lfa = Vector3(0.26, 0.0, 0.0); t_rfa = Vector3(0.26, 0.0, 0.0)
			t_ll = Vector3(-0.28, 0.0, -0.14); t_ls = Vector3(-0.68, 0.0, 0.0)
			t_rl = Vector3(-0.28, 0.0, 0.14); t_rs = Vector3(-0.68, 0.0, 0.0)
			t_cape = Vector3(-0.98, 0.0, 0.0)
		"cast_rune", "cast_wave", "grimoire_beam":
			var cast_t := clampf((p - 0.18) / 0.44, 0.0, 1.0)
			var thrust := cast_t * cast_t * (3.0 - 2.0 * cast_t)
			t_by = base_y + (0.30 if is_floater else 0.08) + 0.12 * sin(p * PI)
			t_body = Vector3(lerpf(0.20, -0.34, thrust), lerpf(0.42, -0.46, thrust), 0.0)
			t_head = Vector3(lerpf(-0.10, 0.18, thrust), lerpf(-0.26, 0.28, thrust), 0.0)
			t_ra = Vector3(lerpf(0.62, 1.62, thrust), lerpf(0.35, -0.12, thrust), 0.22)
			t_rfa = Vector3(lerpf(1.24, 0.12, thrust), 0.0, 0.0)
			t_la = Vector3(lerpf(1.12, -0.36, thrust), -0.32, -0.48)
			t_lfa = Vector3(lerpf(0.55, 0.92, thrust), 0.0, 0.0)
			t_ll = Vector3(-0.24, 0.0, -0.08); t_ls = Vector3(-0.48, 0.0, 0.0)
			t_rl = Vector3(-0.32, 0.0, 0.08); t_rs = Vector3(-0.52, 0.0, 0.0)
			t_cape = Vector3(lerpf(-0.28, -0.88, thrust), 0.18 * sin(p * PI), 0.0)
		"tentacle_whip":
			t_body = Vector3(-0.16 * hit, -wind * 0.44 + hit * 0.52, 0.0)
			t_ra = Vector3(lerpf(0.45, 1.62, hit), wind * 0.55 - hit * 0.35, 0.32)
			t_rfa = Vector3(lerpf(0.85, 0.08, hit), 0.0, 0.0)
			t_la = Vector3(lerpf(0.55, 1.38, hit), 0.0, -0.26)
			t_lfa = Vector3(lerpf(0.88, 0.22, hit), 0.0, 0.0)
			t_ls = Vector3(-0.28, 0.0, 0.0); t_rs = Vector3(-0.22, 0.0, 0.0)
		"grab_throw":
			t_body = Vector3(-0.26 * hit, -wind * 0.25 + hit * 0.65, 0.0)
			t_la = Vector3(1.52, -0.22, -0.18); t_ra = Vector3(1.52, 0.22, 0.18)
			t_lfa = Vector3(lerpf(0.78, 0.20, hit), 0.0, 0.0)
			t_rfa = Vector3(lerpf(0.78, 0.20, hit), 0.0, 0.0)
			t_ll = Vector3(0.32, 0.0, 0.0); t_ls = Vector3(-0.48, 0.0, 0.0)
			t_rl = Vector3(-0.24, 0.0, 0.0); t_rs = Vector3(-0.22, 0.0, 0.0)
		"super_art", "overdrive_pose":
			t_by = base_y + (0.42 if is_floater else 0.26) * sin(p * PI)
			t_body = Vector3(wind * 0.24 - hit * 0.26, sin(p * PI * 2.0) * 0.25, 0.0)
			t_la = Vector3(lerpf(1.95, 1.62, hit), -0.35, -0.58 * wind - 0.15)
			t_ra = Vector3(lerpf(1.95, 1.62, hit), 0.35, 0.58 * wind + 0.15)
			t_lfa = Vector3(lerpf(0.45, 0.10, hit), 0.0, 0.0)
			t_rfa = Vector3(lerpf(0.45, 0.10, hit), 0.0, 0.0)
			t_ll = Vector3(0.28, 0.0, 0.0); t_ls = Vector3(-0.45, 0.0, 0.0)
			t_rl = Vector3(-0.20, 0.0, 0.0); t_rs = Vector3(-0.40, 0.0, 0.0)
			t_cape = Vector3(-0.88, 0.0, 0.0)
		"hit":
			t_by = (base_y + 0.16) if is_floater else (base_y - 0.04)
			t_body = Vector3(0.32, sin(time_sec * 38.0) * 0.12, sin(time_sec * 32.0) * 0.10)
			t_la = Vector3(0.45, 0.0, -0.28); t_ra = Vector3(0.55, 0.0, 0.28)
			t_lfa = Vector3(0.65, 0.0, 0.0); t_rfa = Vector3(0.65, 0.0, 0.0)
			t_head = Vector3(0.24, 0.0, 0.0)
			t_ls = Vector3(-0.25, 0.0, 0.0); t_rs = Vector3(-0.25, 0.0, 0.0)
		"stun":
			t_by = (base_y + 0.14) if is_floater else (base_y - 0.06)
			t_body = Vector3(0.12, sin(time_sec * 6.0) * 0.14, cos(time_sec * 5.0) * 0.12)
			t_head = Vector3(0.10, 0.0, sin(time_sec * 8.0) * 0.22)
			t_la = Vector3(0.35, 0.0, -0.22); t_ra = Vector3(0.35, 0.0, 0.22)
			t_lfa = Vector3(0.48, 0.0, 0.0); t_rfa = Vector3(0.48, 0.0, 0.0)
			t_ls = Vector3(-0.28, 0.0, 0.0); t_rs = Vector3(-0.28, 0.0, 0.0)
		"ko":
			t_by = 0.22
			t_body = Vector3(1.50, 0.0, 0.10)
			t_la = Vector3(0.35, 0.0, -0.52); t_ra = Vector3(0.25, 0.0, 0.45)
			t_lfa = Vector3(0.18, 0.0, 0.0); t_rfa = Vector3(0.18, 0.0, 0.0)
			t_ls = Vector3(-0.12, 0.0, 0.0); t_rs = Vector3(-0.18, 0.0, 0.0)
			t_cape = Vector3(-0.08, 0.0, 0.0)
		"victory":
			var bounce := absf(sin(time_sec * 4.5))
			t_by = base_y + (0.34 if is_floater else 0.0) + bounce * 0.10
			t_body = Vector3(-0.04, sin(time_sec * 2.0) * 0.16, 0.0)
			t_la = Vector3(2.42, 0.0, -0.32); t_ra = Vector3(2.42, 0.0, 0.32)
			t_lfa = Vector3(0.35, 0.0, 0.0); t_rfa = Vector3(0.35, 0.0, 0.0)
			t_cape = Vector3(-0.22 - bounce * 0.12, 0.0, 0.0)
		_:
			var b := sin(time_sec * 2.8)
			var sway := sin(time_sec * 1.45)
			t_by = base_y + b * 0.028
			t_head = Vector3(-b * 0.04, sway * 0.08, sway * 0.025)
			match idle_style:
				"grappler":
					t_body = Vector3(-0.14, sway * 0.05, 0.0)
					t_la = Vector3(0.55 + b * 0.04, -0.10, -0.26)
					t_ra = Vector3(0.55 - b * 0.04, 0.10, 0.26)
					t_lfa = Vector3(0.95, 0.0, 0.0); t_rfa = Vector3(0.95, 0.0, 0.0)
					t_ll = Vector3(0.18, 0.0, -0.08); t_ls = Vector3(-0.28, 0.0, 0.0)
					t_rl = Vector3(-0.14, 0.0, 0.08); t_rs = Vector3(-0.18, 0.0, 0.0)
				"gun_kata":
					t_body = Vector3(-0.04, 0.26 + sway * 0.04, 0.0)
					t_ra = Vector3(0.95 + b * 0.04, 0.06, 0.08)
					t_rfa = Vector3(0.56, 0.0, 0.0)
					t_la = Vector3(0.32 - b * 0.04, -0.10, -0.18)
					t_lfa = Vector3(0.75, 0.0, 0.0)
					t_ls = Vector3(-0.16, 0.0, 0.0); t_rs = Vector3(-0.12, 0.0, 0.0)
				"occult":
					t_by = base_y + (0.24 if is_floater else 0.06) + b * 0.06
					t_body = Vector3(-0.04 + sway * 0.03, sway * 0.10, sway * 0.035)
					t_la = Vector3(0.35 + b * 0.05, -0.12, -0.26)
					t_ra = Vector3(0.78 - b * 0.05, 0.14, 0.16)
					t_rfa = Vector3(0.52 + b * 0.10, 0.0, 0.0)
					t_lfa = Vector3(0.45, 0.0, 0.0)
					t_ll = Vector3(-0.12, 0.0, -0.04); t_ls = Vector3(-0.30, 0.0, 0.0)
					t_rl = Vector3(0.06, 0.0, 0.04); t_rs = Vector3(-0.40, 0.0, 0.0)
					t_cape = Vector3(-0.22 - absf(b) * 0.12, sway * 0.06, 0.0)
				"chainsaw":
					t_body = Vector3(-0.12, 0.18, sin(time_sec * 18.0) * 0.012)
					t_ra = Vector3(0.88, 0.10, 0.18)
					t_rfa = Vector3(0.58 + sin(time_sec * 24.0) * 0.03, 0.0, 0.0)
					t_la = Vector3(0.42, -0.10, -0.24); t_lfa = Vector3(0.72, 0.0, 0.0)
					t_ls = Vector3(-0.18, 0.0, 0.0); t_rs = Vector3(-0.14, 0.0, 0.0)
				"samurai":
					t_body = Vector3(-0.08, -0.26 + sway * 0.03, 0.0)
					t_ra = Vector3(0.78, 0.30, 0.18); t_rfa = Vector3(0.92, 0.0, 0.0)
					t_la = Vector3(0.56, -0.22, -0.18); t_lfa = Vector3(0.86, 0.0, 0.0)
					t_ll = Vector3(0.24, 0.0, -0.1); t_rl = Vector3(-0.22, 0.0, 0.1)
					t_ls = Vector3(-0.28, 0.0, 0.0); t_rs = Vector3(-0.16, 0.0, 0.0)
				_: # boxer
					t_by = base_y + absf(sin(time_sec * 3.8)) * 0.034
					t_body = Vector3(-0.06, 0.18 + sway * 0.06, 0.0)
					t_la = Vector3(0.78 + b * 0.04, -0.14, -0.16)
					t_ra = Vector3(0.68 - b * 0.04, 0.14, 0.16)
					t_lfa = Vector3(1.28, 0.0, 0.0); t_rfa = Vector3(1.20, 0.0, 0.0)
					t_ls = Vector3(-0.18, 0.0, 0.0); t_rs = Vector3(-0.14, 0.0, 0.0)

	# Limiti anatomici hard-clamp
	t_lfa.x = maxf(0.0, t_lfa.x)
	t_rfa.x = maxf(0.0, t_rfa.x)
	t_ls.x = minf(0.0, t_ls.x)
	t_rs.x = minf(0.0, t_rs.x)
	t_cape.x = minf(0.0, t_cape.x)

	var w := 1.0 if delta <= 0.0 else clampf(delta * 20.0, 0.0, 1.0)
	if w >= 0.999:
		body.position.y = t_by
	else:
		body.position.y = lerpf(body.position.y, t_by, w)
	_blend_vec3(body, t_body, w)
	_blend_vec3(head, t_head, w)
	_blend_vec3(la, t_la, w)
	_blend_vec3(ra, t_ra, w)
	_blend_vec3(lfa, t_lfa, w)
	_blend_vec3(rfa, t_rfa, w)
	_blend_vec3(ll, t_ll, w)
	_blend_vec3(rl, t_rl, w)
	_blend_vec3(ls, t_ls, w)
	_blend_vec3(rs, t_rs, w)
	_blend_vec3(cape, t_cape, w)

	# Espressività corporea e facciale (respiro, battito ciglia, sopracciglia, spiga di grano)
	var base_sc: Vector3 = j.get("base_scale", Vector3.ONE)
	var breath := sin(time_sec * 3.0) * 0.014
	body.scale = Vector3(base_sc.x * (1.0 - breath * 0.4), base_sc.y * (1.0 + breath), base_sc.z * (1.0 - breath * 0.4))

	var eye_l: Node3D = j.get("eye_l")
	var eye_r: Node3D = j.get("eye_r")
	if eye_l or eye_r:
		var bt := fmod(time_sec + float(j.get("blink_offset", 0.0)), 3.7)
		var blink_mul := 0.12 if (bt > 3.55 and state != "hit") else (0.35 if state == "hit" or state == "ko" else 1.0)
		if eye_l:
			eye_l.scale.y = float(j.get("eye_l_sy", 1.0)) * blink_mul
		if eye_r:
			eye_r.scale.y = float(j.get("eye_r_sy", 1.0)) * blink_mul

	var brow_l: Node3D = j.get("brow_l")
	var brow_r: Node3D = j.get("brow_r")
	if brow_l or brow_r:
		var bl_base: Vector3 = j.get("brow_l_base", Vector3.ZERO)
		var br_base: Vector3 = j.get("brow_r_base", Vector3.ZERO)
		var brow_tilt := 0.0
		if state in ["jab_l", "jab_r", "hook_l", "hook_r", "kick_l", "kick_r", "kick_low", "kick_high", "spin_kick", "uppercut", "slam_double", "overhead_slam", "ground_pound", "sans_shoulder_ram", "sans_bone_upper", "sans_quake_slam", "gun_shot", "gun_blast", "gun_spin", "occult_palm_slash", "occult_whip_arc", "occult_nova", "cast_rune", "cast_wave", "grimoire_beam", "super_art", "overdrive_pose"]:
			brow_tilt = -0.32
		elif state in ["hit", "stun"]:
			brow_tilt = 0.28
		elif state in ["jump", "victory"]:
			brow_tilt = 0.14
		if brow_l:
			brow_l.rotation.z = lerpf(brow_l.rotation.z, bl_base.z + brow_tilt, 0.35)
		if brow_r:
			brow_r.rotation.z = lerpf(brow_r.rotation.z, br_base.z - brow_tilt, 0.35)

	var wheat: Node3D = j.get("wheat")
	if wheat:
		wheat.rotation.z = sin(time_sec * 5.2) * 0.08
