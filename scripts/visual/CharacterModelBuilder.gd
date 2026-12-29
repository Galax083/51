class_name CharacterModelBuilder
extends RefCounted

## Carica i modelli 3D scolpiti e texturizzati (.glb) di personaggi, armi e prop,
## preserva le texture PBR ad alta risoluzione incorporate nei GLB, aggancia le armi
## esterne ai socket, gestisce espressioni facciali, levitazione di Manuelito,
## e applica animazioni biomeccanicamente corrette (-Z forward, limiti hard-clamp).

const CHAR_GLB_DIR := "res://assets/models/characters/"
const WEAPON_GLB_DIR := "res://assets/models/weapons/"
const PROP_GLB_DIR := "res://assets/models/props/"
const ACCESSORY_GLB_DIR := "res://assets/models/accessories/"
const STUDIO_FIGHTERS_DIR := "res://assets/studio_3d/fighters/"
const STUDIO_WEAPONS_DIR := "res://assets/studio_3d/weapons/"
const OUTLINE_SHADER_PATH := "res://shaders/stylized_outline.gdshader"
const STANDARD_SOCKETS: Array[String] = [
	"Socket_Hand_R",
	"Socket_Hand_L",
	"Socket_Back",
	"Socket_Hip_R",
	"Socket_Hip_L",
]
const STANDARD_SOCKET_LEGACY_PARENTS: Dictionary = {
	"Socket_Hand_R": "RightWeaponSocket",
	"Socket_Hand_L": "LeftWeaponSocket",
}
const STANDARD_SOCKET_DEFAULT_OFFSETS: Dictionary = {
	"Socket_Hand_R": Vector3(0.32, 0.05, -0.25),
	"Socket_Hand_L": Vector3(-0.32, 0.05, -0.25),
	"Socket_Back": Vector3(0.0, 0.25, 0.22),
	"Socket_Hip_R": Vector3(0.24, -0.05, 0.05),
	"Socket_Hip_L": Vector3(-0.24, -0.05, 0.05),
}

const ATTACK_BROW_STATES: Dictionary = {
	"jab_l": true,
	"jab_r": true,
	"palm_r": true,
	"attack": true,
	"hook_l": true,
	"hook_r": true,
	"elbow_l": true,
	"kick_l": true,
	"kick_r": true,
	"kick_low": true,
	"kick_high": true,
	"spin_kick": true,
	"sweep_low": true,
	"dash_knee": true,
	"uppercut": true,
	"slam_double": true,
	"overhead_slam": true,
	"ground_pound": true,
	"sans_shoulder_ram": true,
	"sans_bone_upper": true,
	"sans_quake_slam": true,
	"slash_h": true,
	"dash_slash": true,
	"iaido_draw": true,
	"slash_v": true,
	"chainsaw_rip": true,
	"spin_slash": true,
	"scythe_reap": true,
	"grab_throw": true,
	"gun_shot": true,
	"gun_blast": true,
	"gun_spin": true,
	"gun_rail_beam": true,
	"occult_palm_slash": true,
	"occult_whip_arc": true,
	"occult_nova": true,
	"cast_rune": true,
	"cast_wave": true,
	"grimoire_beam": true,
	"super_art": true,
	"overdrive_pose": true,
}
const HIT_BROW_STATES: Dictionary = {
	"hit": true,
	"hit_light": true,
	"hit_heavy": true,
	"hit_low": true,
	"hit_air": true,
	"stun": true,
}
const UP_BROW_STATES: Dictionary = {"jump": true, "victory": true}

const DEFAULT_STRIDE_LENGTH: float = 3.6  # meters per full 2-step (L+R) stride cycle
const BODY_BLEND_LAMBDA: float = 24.327906  # calibrated to 20/60 per frame @ 60 FPS
const WEAPON_BLEND_LAMBDA: float = 27.405044  # calibrated to 22/60 per frame @ 60 FPS
const BROW_BLEND_LAMBDA: float = 25.846974  # calibrated to 0.35 per frame @ 60 FPS
const WEAPON_MODULE_SCALE_LAMBDA: float = 17.260924  # calibrated to 0.25 per frame @ 60 FPS
const WEAPON_MODULE_POS_LAMBDA: float = 14.907731  # calibrated to 0.22 per frame @ 60 FPS

static var _outline_material: ShaderMaterial = null
static var _glb_cache: Dictionary = {}
static var _studio_texture_cache: Dictionary = {}
static var _pbr_mat_cache: Dictionary = {}
static var _prop_mat_cache: Dictionary = {}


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
	var preset := (
		"concrete"
		if use_concrete_normal
		else ("fabric" if use_fabric_normal else ("metal" if metallic > 0.5 else "concrete"))
	)
	var outline_on := with_outline and GameState.outline_enabled
	var cache_key := (
		"%s|%s|%.2f|%.2f|%d|%s|%.2f"
		% [
			preset,
			color.to_html(true),
			roughness,
			metallic,
			1 if outline_on else 0,
			emission_color.to_html(true),
			emission_energy
		]
	)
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
		if (
			mi.material_override is Material
			and mi.material_override.has_meta("supports_outline")
			and bool(mi.material_override.get_meta("supports_outline"))
		):
			mi.material_override.next_pass = get_outline_material() if enabled else null
		if mi.mesh != null:
			for i in range(mi.mesh.get_surface_count()):
				var sm := mi.get_active_material(i)
				if sm is Material and sm.has_meta("supports_outline") and bool(sm.get_meta("supports_outline")):
					sm.next_pass = get_outline_material() if enabled else null
	for child in root.get_children():
		apply_outline_setting(child, enabled)


static func create_modern_environment(
	bg_color: Color, ambient_color: Color, ambient_energy: float, fog_color: Color, fog_density: float = 0.016
) -> Environment:
	return (
		RenderPipeline2026
		. create_environment(
			{
				"use_sky": false,
				"bg_color": bg_color,
				"ambient_color": ambient_color,
				"ambient_energy": ambient_energy,
				"fog_color": fog_color,
				"fog_density": fog_density,
				"gi_mode": "sdfgi",
				"tonemap": "agx",
			}
		)
	)


static func create_sky_environment(
	sky_top: Color,
	sky_horizon: Color,
	_ground_color: Color,
	ambient_energy: float = 0.48,
	fog_color: Color = Color("#13222e"),
	fog_density: float = 0.01
) -> Environment:
	return (
		RenderPipeline2026
		. create_environment(
			{
				"use_sky": true,
				"sky_top": sky_top,
				"sky_horizon": sky_horizon,
				"ambient_energy": ambient_energy,
				"fog_color": fog_color,
				"fog_density": fog_density,
				"gi_mode": "sdfgi",
				"tonemap": "agx",
			}
		)
	)


static func apply_environment_settings(env: Environment) -> void:
	RenderPipeline2026.apply_environment_settings(env)


static func add_volumetric_cone(
	parent: Node3D, pos: Vector3, color: Color, radius: float = 3.2, height: float = 6.2, intensity: float = 0.18
) -> MeshInstance3D:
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
	_upgrade_materials(node, Color("#c8e8d8"), 0.16, dummy_mats, false, true)
	return node


static func instantiate_accessory(acc_id: String, scale_vec: Vector3 = Vector3.ONE) -> Node3D:
	var resolved: String = "silvio_orologio" if acc_id == "orologio_fermo" else acc_id
	var ps: PackedScene = _load_packed(ACCESSORY_GLB_DIR + resolved + ".glb")
	if ps == null:
		var fallback: Node3D = Node3D.new()
		fallback.name = "MissingAccessory_" + resolved
		return fallback
	var node: Node3D = ps.instantiate() as Node3D
	if node == null:
		var fallback_inst: Node3D = Node3D.new()
		fallback_inst.name = "MissingAccessory_" + resolved
		return fallback_inst
	node.name = "Accessory_" + resolved
	node.scale = scale_vec
	var dummy_mats: Array[ShaderMaterial] = []
	_upgrade_materials(node, Color("#c8e8d8"), 0.22, dummy_mats, false, true)
	return node


static func instantiate_weapon(weapon_id: String, glow_tint: Color = Color.BLACK, glow_boost: float = 0.0) -> Node3D:
	var clean_id: String = weapon_id.to_lower()
	var studio_dir: String = STUDIO_WEAPONS_DIR + clean_id + "/"
	var studio_glb_path: String = studio_dir + clean_id + ".glb"
	var ps: PackedScene = null
	var is_studio_weapon: bool = false
	if not clean_id.is_empty() and ResourceLoader.exists(studio_glb_path):
		ps = _load_packed(studio_glb_path)
		if ps != null:
			is_studio_weapon = true
	if ps == null:
		ps = _load_packed(WEAPON_GLB_DIR + weapon_id + ".glb")
	if ps == null:
		var fb := Node3D.new()
		fb.name = "MissingWeapon_" + weapon_id
		fb.set_meta("studio_3d_source", false)
		return fb
	var w := ps.instantiate() as Node3D
	w.name = "ExternalWeapon_" + weapon_id
	var wmats: Array[ShaderMaterial] = []
	if is_studio_weapon:
		_apply_studio_pbr_2k_textures(
			w, studio_dir, clean_id, glow_tint if glow_boost > 0.0 else Color("#d8e8ff"), 0.34, wmats, true
		)
		w.set_meta("studio_3d_source", true)
		w.set_meta("studio_3d_path", studio_glb_path)
	else:
		_upgrade_materials(w, glow_tint if glow_boost > 0.0 else Color("#d8e8ff"), 0.34, wmats, true)
		if glow_boost > 0.0:
			for sm in wmats:
				var cur_e: float = float(sm.get_shader_parameter("emission_energy"))
				if cur_e > 0.2:
					sm.set_shader_parameter("emission_color", glow_tint)
					sm.set_shader_parameter("emission_energy", maxf(cur_e, glow_boost))
		w.set_meta("studio_3d_source", false)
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
	if (
		"metal" in ln
		or "steel" in ln
		or "armor" in ln
		or "iron" in ln
		or "gold" in ln
		or "bronze" in ln
		or "brass" in ln
		or "chrome" in ln
		or "chain" in ln
		or "rim" in ln
		or "blade" in ln
		or "tsuba" in ln
		or "gun" in ln
		or "barrel" in ln
		or "saw" in ln
		or metal > 0.55
	):
		return "metal"
	if (
		"tee" in ln
		or "hoodie" in ln
		or "cargo" in ln
		or "denim" in ln
		or "robe" in ln
		or "coat" in ln
		or "cloak" in ln
		or "cape" in ln
		or "beanie" in ln
		or "burlap" in ln
		or "bandage" in ln
		or "vest" in ln
		or "hat" in ln
		or "wrap" in ln
		or "tape" in ln
		or "paper" in ln
		or rough > 0.72
	):
		return "fabric"
	return "concrete"


static func _upgrade_materials(
	root: Node,
	rim_col: Color,
	rim_str: float,
	out_mats: Array[ShaderMaterial],
	add_outline: bool,
	cache_materials: bool = false
) -> void:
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
				var orig_normal_tex: Texture2D = null
				var orig_normal_scale: float = 1.0
				var orig_rough_tex: Texture2D = null
				var orig_metal_tex: Texture2D = null
				var orig_ao_tex: Texture2D = null
				var orig_orm_tex: Texture2D = null
				var orig_em_tex: Texture2D = null
				if orig is BaseMaterial3D:
					var bm := orig as BaseMaterial3D
					col = bm.albedo_color
					rough = bm.roughness
					metal = bm.metallic
					mname = bm.resource_name
					orig_tex = bm.albedo_texture
					if bm.normal_enabled and bm.normal_texture != null:
						orig_normal_tex = bm.normal_texture
						orig_normal_scale = bm.normal_scale
					orig_rough_tex = bm.roughness_texture
					orig_metal_tex = bm.metallic_texture
					orig_ao_tex = bm.ao_texture if bm.ao_enabled else bm.ao_texture
					if (
						orig_rough_tex != null
						and (
							orig_rough_tex == orig_metal_tex
							or orig_rough_tex == orig_ao_tex
							or bm.roughness_texture_channel == BaseMaterial3D.TEXTURE_CHANNEL_GREEN
						)
					):
						orig_orm_tex = orig_rough_tex
					elif (
						orig_metal_tex != null
						and (
							orig_metal_tex == orig_ao_tex
							or bm.metallic_texture_channel == BaseMaterial3D.TEXTURE_CHANNEL_BLUE
						)
					):
						orig_orm_tex = orig_metal_tex
					elif orig_ao_tex != null and bm.ao_texture_channel == BaseMaterial3D.TEXTURE_CHANNEL_RED:
						orig_orm_tex = orig_ao_tex
					orig_em_tex = bm.emission_texture
					if bm.emission_enabled:
						em_col = bm.emission
						em_en = maxf(bm.emission_energy_multiplier, 1.4)
				var preset := _guess_preset(mname, rough, metal)
				var eff_rim_str := rim_str if em_en <= 0.0 else 0.12
				var outline_flag := add_outline and em_en <= 0.0
				# Preserva le texture PBR incorporate nei GLB (albedo, normal, ORM, emission)
				if (
					orig_tex != null
					or orig_normal_tex != null
					or orig_orm_tex != null
					or orig_rough_tex != null
					or orig_em_tex != null
				):
					var tex_id := orig_tex.get_instance_id() if orig_tex != null else 0
					var norm_tex_id := orig_normal_tex.get_instance_id() if orig_normal_tex != null else 0
					var orm_tex_id := orig_orm_tex.get_instance_id() if orig_orm_tex != null else 0
					var rough_tex_id := orig_rough_tex.get_instance_id() if orig_rough_tex != null else 0
					var em_tex_id := orig_em_tex.get_instance_id() if orig_em_tex != null else 0
					var tkey := (
						"T|%d|%d|%d|%d|%d|%s|%s|%.2f|%.2f|%.2f|%s|%.2f|%s|%.2f|%d"
						% [
							tex_id,
							norm_tex_id,
							orm_tex_id,
							rough_tex_id,
							em_tex_id,
							preset,
							col.to_html(true),
							rough,
							metal,
							orig_normal_scale,
							rim_col.to_html(true),
							eff_rim_str,
							em_col.to_html(true),
							em_en,
							1 if outline_flag else 0
						]
					)
					if cache_materials and _prop_mat_cache.has(tkey):
						var cached_tex: ShaderMaterial = _prop_mat_cache[tkey]
						mi.set_surface_override_material(s, cached_tex)
						out_mats.append(cached_tex)
						continue
					var sm_tex := PbrMaterialFactory.make_material(
						Color.WHITE if orig_tex != null else col,
						preset,
						rough,
						metal,
						Vector2(1.0, 1.0),
						rim_col,
						eff_rim_str,
						em_col,
						em_en
					)
					if orig_tex != null:
						sm_tex.set_shader_parameter("albedo_tex", orig_tex)
						sm_tex.set_shader_parameter("use_albedo_tex", true)
					if orig_normal_tex != null:
						sm_tex.set_shader_parameter("normal_tex", orig_normal_tex)
						sm_tex.set_shader_parameter("use_normal_tex", true)
						sm_tex.set_shader_parameter("normal_depth", orig_normal_scale)
					elif orig_tex != null:
						sm_tex.set_shader_parameter("use_normal_tex", false)
					if orig_orm_tex != null:
						sm_tex.set_shader_parameter("orm_tex", orig_orm_tex)
						sm_tex.set_shader_parameter("use_orm_tex", true)
						sm_tex.set_shader_parameter("ao_strength", 1.0)
						sm_tex.set_shader_parameter("use_roughness_tex", false)
					elif orig_rough_tex != null:
						sm_tex.set_shader_parameter("roughness_tex", orig_rough_tex)
						sm_tex.set_shader_parameter("use_roughness_tex", true)
						sm_tex.set_shader_parameter("use_orm_tex", false)
					elif orig_tex != null:
						sm_tex.set_shader_parameter("use_roughness_tex", false)
						sm_tex.set_shader_parameter("use_orm_tex", false)
					if orig_em_tex != null:
						sm_tex.set_shader_parameter("emission_tex", orig_em_tex)
						sm_tex.set_shader_parameter("use_emission_tex", true)
						if em_en <= 0.0:
							sm_tex.set_shader_parameter("emission_color", Color.WHITE)
							sm_tex.set_shader_parameter("emission_energy", 1.35)
						elif em_col.r + em_col.g + em_col.b <= 0.001:
							sm_tex.set_shader_parameter("emission_color", Color.WHITE)
					sm_tex.set_meta("supports_outline", outline_flag)
					if outline_flag and GameState.outline_enabled:
						sm_tex.next_pass = get_outline_material()
					if cache_materials:
						_prop_mat_cache[tkey] = sm_tex
					mi.set_surface_override_material(s, sm_tex)
					out_mats.append(sm_tex)
					continue
				var nkey := (
					"N|%s|%s|%.2f|%.2f|%s|%.2f|%s|%.2f|%d"
					% [
						preset,
						col.to_html(true),
						rough,
						metal,
						rim_col.to_html(true),
						eff_rim_str,
						em_col.to_html(true),
						em_en,
						1 if outline_flag else 0
					]
				)
				if cache_materials and _prop_mat_cache.has(nkey):
					var cached_sm: ShaderMaterial = _prop_mat_cache[nkey]
					mi.set_surface_override_material(s, cached_sm)
					out_mats.append(cached_sm)
					continue
				var sm := PbrMaterialFactory.make_material(
					col, preset, rough, metal, Vector2(2.4, 2.4), rim_col, eff_rim_str, em_col, em_en
				)
				sm.set_meta("supports_outline", outline_flag)
				if outline_flag and GameState.outline_enabled:
					sm.next_pass = get_outline_material()
				if cache_materials:
					_prop_mat_cache[nkey] = sm
				mi.set_surface_override_material(s, sm)
				out_mats.append(sm)
	for child in root.get_children():
		_upgrade_materials(child, rim_col, rim_str, out_mats, add_outline, cache_materials)


static func get_weapon_loadout(char_id: String, form_id: String = "") -> Dictionary:
	if form_id == "nasty_katana_grip":
		return {
			"socket": "RightWeaponSocket",
			"weapon": "katana_shadow",
			"tint": Color("#ff8e2b"),
			"glow": 2.4,
			"rot": Vector3(-74, 0, 0),
			"scale": 1.04
		}
	if form_id == "sansqlv_katana_grip":
		return {
			"socket": "RightWeaponSocket",
			"weapon": "katana_shadow",
			"tint": Color("#6bff8a"),
			"glow": 2.6,
			"rot": Vector3(-74, 0, 0),
			"scale": 1.12
		}
	if form_id == "sansqlv_awakened":
		return {
			"socket": "RightWeaponSocket",
			"weapon": "bone_blade",
			"tint": Color("#39ff6d"),
			"glow": 3.0,
			"rot": Vector3(-74, 0, 0),
			"scale": 1.14
		}
	if form_id == "aledez_katana_grip":
		return {
			"socket": "LeftWeaponSocket",
			"weapon": "katana_shadow",
			"tint": Color("#b46bff"),
			"glow": 2.6,
			"rot": Vector3(-74, 0, 0),
			"scale": 1.02,
			"secondary":
			{
				"socket": "RightWeaponSocket",
				"weapon": "plasma_pistol",
				"tint": Color("#b46bff"),
				"glow": 3.0,
				"rot": Vector3(-90, 0, 0),
				"scale": 1.06
			}
		}
	if form_id == "aledez_demon":
		return {
			"socket": "RightWeaponSocket",
			"weapon": "plasma_pistol",
			"tint": Color("#ff2442"),
			"glow": 4.2,
			"rot": Vector3(-90, 0, 0),
			"scale": 1.1
		}
	if form_id == "manuelito_demon":
		return {
			"socket": "FloatingSocket_R",
			"weapon": "occult_grimoire",
			"tint": Color("#ff2b4a"),
			"glow": 4.0,
			"rot": Vector3(12, -20, 0),
			"scale": 1.18
		}
	if form_id == "sonny_risveglio":
		return {
			"socket": "RightWeaponSocket",
			"weapon": "chainsaw_sawjer",
			"tint": Color("#ff2b4a"),
			"glow": 3.0,
			"rot": Vector3(-72, 0, 0),
			"scale": 1.12
		}
	if form_id == "sonny_final":
		return {
			"socket": "RightWeaponSocket",
			"weapon": "chainsaw_sawjer",
			"tint": Color("#ff1233"),
			"glow": 4.2,
			"rot": Vector3(-72, 0, 0),
			"scale": 1.20
		}

	match char_id:
		"nastysean":
			return {
				"socket": "RightWeaponSocket",
				"weapon": "brass_knuckles",
				"tint": Color("#ff9c42"),
				"glow": 0.0,
				"rot": Vector3(0, 0, 0),
				"scale": 1.05,
				"secondary":
				{"socket": "LeftWeaponSocket", "weapon": "brass_knuckles", "tint": Color("#ff9c42"), "glow": 0.0}
			}
		"sansqlv":
			return {
				"socket": "RightWeaponSocket",
				"weapon": "brass_knuckles",
				"tint": Color("#6bff8a"),
				"glow": 0.0,
				"rot": Vector3(0, 0, 0),
				"scale": 1.24,
				"secondary":
				{"socket": "LeftWeaponSocket", "weapon": "brass_knuckles", "tint": Color("#6bff8a"), "glow": 0.0}
			}
		"aledez":
			return {
				"socket": "RightWeaponSocket",
				"weapon": "plasma_pistol",
				"tint": Color("#d066ff"),
				"glow": 3.6,
				"rot": Vector3(-90, 0, 0),
				"scale": 1.06,
				"secondary":
				{
					"socket": "LeftWeaponSocket",
					"weapon": "plasma_pistol",
					"tint": Color("#ff7b1c"),
					"glow": 3.2,
					"rot": Vector3(-90, 0, 0),
					"scale": 1.04
				}
			}
		"manuelito":
			return {
				"socket": "FloatingSocket_R",
				"weapon": "occult_grimoire",
				"tint": Color("#4da8ff"),
				"glow": 3.4,
				"rot": Vector3(14, -22, 0),
				"scale": 1.08
			}
		"sonny_sawjer":
			return {
				"socket": "RightWeaponSocket",
				"weapon": "chainsaw_sawjer",
				"tint": Color("#ff3b4a"),
				"glow": 2.4,
				"rot": Vector3(-72, 0, 0),
				"scale": 1.08
			}
		"sansqlv_awakened":
			return {
				"socket": "RightWeaponSocket",
				"weapon": "bone_blade",
				"tint": Color("#39ff6d"),
				"glow": 3.0,
				"rot": Vector3(-74, 0, 0),
				"scale": 1.14
			}
		"dazz":
			return {
				"socket": "RightWeaponSocket",
				"weapon": "brass_knuckles",
				"tint": Color("#ff4d8d"),
				"glow": 1.6,
				"rot": Vector3(0, 0, 0),
				"scale": 1.05,
				"secondary":
				{"socket": "LeftWeaponSocket", "weapon": "brass_knuckles", "tint": Color("#ff4d8d"), "glow": 1.6}
			}
		"vecchio_mihay":
			return {
				"socket": "RightWeaponSocket",
				"weapon": "owl_staff",
				"tint": Color("#ff9b42"),
				"glow": 3.6,
				"rot": Vector3(-78, 0, 0),
				"scale": 1.02
			}
		"scarecrow_fighter":
			return {
				"socket": "RightWeaponSocket",
				"weapon": "slaughter_scythe",
				"tint": Color("#39ff6d"),
				"glow": 3.4,
				"rot": Vector3(-70, 0, 0),
				"scale": 1.06
			}
		"bat_samurai":
			return {
				"socket": "RightWeaponSocket",
				"weapon": "katana_shadow",
				"tint": Color("#a06bff"),
				"glow": 2.8,
				"rot": Vector3(-74, 0, 0),
				"scale": 1.12
			}
		_:
			return {}


static func _find_skeleton(node: Node) -> Skeleton3D:
	if node is Skeleton3D:
		return node as Skeleton3D
	for c in node.get_children():
		var found := _find_skeleton(c)
		if found != null:
			return found
	return null


static func _strip_blocking_colliders(node: Node) -> void:
	if node is StaticBody3D or node is RigidBody3D or node is CharacterBody3D:
		var po := node as CollisionObject3D
		po.collision_layer = 0
		po.collision_mask = 0
	for c in node.get_children():
		_strip_blocking_colliders(c)


static func attach_via_bone_or_socket(
	rig: Node3D, socket_name: String, bone_candidates: Array[String], child: Node3D
) -> Node3D:
	if rig == null or child == null:
		return null
	var alias_sock_name: String = ""
	if socket_name == "RightWeaponSocket":
		alias_sock_name = "Socket_Hand_R"
	elif socket_name == "LeftWeaponSocket":
		alias_sock_name = "Socket_Hand_L"
	if not alias_sock_name.is_empty():
		var alias_sock: Node3D = rig.find_child(alias_sock_name, true, false) as Node3D
		if alias_sock != null:
			alias_sock.add_child(child)
			return alias_sock
	var skel := _find_skeleton(rig)
	if skel != null:
		for bone_cand in bone_candidates:
			var b_idx := skel.find_bone(bone_cand)
			if b_idx >= 0:
				var attach := BoneAttachment3D.new()
				attach.name = "BoneAttach_" + socket_name
				attach.bone_name = bone_cand
				skel.add_child(attach)
				attach.add_child(child)
				return attach
	var sock := rig.find_child(socket_name, true, false) as Node3D
	if sock != null:
		sock.add_child(child)
		return sock
	return null


static func _bone_candidates_for_socket(socket_name: String) -> Array[String]:
	match socket_name:
		"RightWeaponSocket":
			return ["RightHand", "Hand_R", "hand.R", "mixamorig:RightHand"]
		"LeftWeaponSocket":
			return ["LeftHand", "Hand_L", "hand.L", "mixamorig:LeftHand"]
		"FloatingSocket_R":
			return ["Spine2", "Chest", "UpperChest"]
		_:
			return []


static func _attach_single_weapon(
	rig: Node3D,
	socket_name: String,
	weapon_id: String,
	tint: Color,
	glow: float,
	rot_deg: Vector3,
	sc: float,
	pbr_mats: Array[ShaderMaterial]
) -> Node3D:
	if weapon_id.is_empty():
		return null
	var w := instantiate_weapon(weapon_id, tint, glow)
	_strip_blocking_colliders(w)
	w.rotation_degrees = rot_deg
	w.scale = Vector3.ONE * sc
	var parent_anchor := attach_via_bone_or_socket(rig, socket_name, _bone_candidates_for_socket(socket_name), w)
	if parent_anchor == null:
		w.free()
		return null
	if w.has_meta("weapon_mats"):
		for sm in w.get_meta("weapon_mats"):
			pbr_mats.append(sm)
	return w


static func _parse_hitbox_vec3(raw: Variant, fallback: Vector3) -> Vector3:
	if raw is Vector3:
		return raw as Vector3
	if raw is Array:
		var arr: Array = raw as Array
		if arr.size() >= 3:
			return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
	return fallback


static func configure_hitbox_shape(
	area: Area3D, shape_type: String, extents: Vector3, offset: Vector3
) -> CollisionShape3D:
	if area == null or not is_instance_valid(area):
		return null
	var cs: CollisionShape3D = area.get_node_or_null("WeaponHitboxShape") as CollisionShape3D
	if cs == null:
		for child in area.get_children():
			if child is CollisionShape3D:
				cs = child as CollisionShape3D
				cs.name = "WeaponHitboxShape"
				break
	if cs == null:
		cs = CollisionShape3D.new()
		cs.name = "WeaponHitboxShape"
		area.add_child(cs)
	var shape_kind: String = shape_type.strip_edges().to_lower()
	if shape_kind == "capsule":
		var cap := CapsuleShape3D.new()
		cap.radius = maxf(0.06, maxf(extents.x, extents.y) * 0.5)
		cap.height = maxf(cap.radius * 2.0 + 0.02, extents.z)
		cs.shape = cap
		cs.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	else:
		var bs := BoxShape3D.new()
		bs.size = Vector3(maxf(0.08, extents.x), maxf(0.08, extents.y), maxf(0.08, extents.z))
		cs.shape = bs
		cs.rotation_degrees = Vector3.ZERO
	cs.position = offset
	return cs


static func apply_weapon_hitbox_spec(area: Area3D, weapon_spec: Dictionary) -> CollisionShape3D:
	var shape_kind: String = str(weapon_spec.get("hitbox_shape", "box")).to_lower()
	var extents: Vector3 = _parse_hitbox_vec3(
		weapon_spec.get("hitbox_extents", Vector3(0.32, 0.32, 1.15)), Vector3(0.32, 0.32, 1.15)
	)
	var offset: Vector3 = _parse_hitbox_vec3(
		weapon_spec.get("hitbox_offset", Vector3(0.0, 0.0, -0.45)), Vector3(0.0, 0.0, -0.45)
	)
	return configure_hitbox_shape(area, shape_kind, extents, offset)


static func attach_weapon_hitbox(rig: Node3D, is_enemy: bool, weapon_spec: Dictionary = {}) -> Area3D:
	if rig == null:
		return null
	if rig.has_meta("weapon_hitbox"):
		var old_hb: Variant = rig.get_meta("weapon_hitbox")
		if old_hb is Area3D and is_instance_valid(old_hb):
			old_hb.queue_free()
	var area := Area3D.new()
	area.name = "WeaponHitbox"
	area.collision_layer = CollisionLayers.ENEMY_HITBOX if is_enemy else CollisionLayers.PLAYER_HITBOX
	area.collision_mask = (
		(CollisionLayers.PLAYER_HURTBOX if is_enemy else CollisionLayers.ENEMY_HURTBOX) | CollisionLayers.DESTRUCTIBLES
	)
	area.monitoring = false
	area.monitorable = true
	apply_weapon_hitbox_spec(area, weapon_spec)
	var mounted := false
	var hand_sock := rig.find_child("Socket_Hand_R", true, false) as Node3D
	if hand_sock != null:
		hand_sock.add_child(area)
		mounted = true
	if not mounted and rig.has_meta("primary_weapon"):
		var pw: Variant = rig.get_meta("primary_weapon")
		if pw is Node3D and is_instance_valid(pw):
			(pw as Node3D).add_child(area)
			mounted = true
	if not mounted:
		var anchor := attach_via_bone_or_socket(
			rig, "RightWeaponSocket", _bone_candidates_for_socket("RightWeaponSocket"), area
		)
		if anchor == null:
			var rfa := rig.find_child("RightForearm", true, false) as Node3D
			if rfa != null:
				rfa.add_child(area)
			else:
				rig.add_child(area)
				area.position = Vector3(0.3, 1.1, -0.5)
	rig.set_meta("weapon_hitbox", area)
	return area


static func attach_character_weapons(
	rig: Node3D, char_id: String, form_id: String, pbr_mats: Array[ShaderMaterial]
) -> Node3D:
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
		var secondary := _attach_single_weapon(
			rig,
			str(sec.get("socket", "LeftWeaponSocket")),
			str(sec.get("weapon", "")),
			sec.get("tint", Color.WHITE),
			float(sec.get("glow", 0.0)),
			sec.get("rot", Vector3.ZERO),
			float(sec.get("scale", 1.0)),
			pbr_mats
		)
		if secondary:
			rig.set_meta("secondary_weapon", secondary)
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
	rig.remove_meta("weapon_hitbox")
	w.set_meta("detached_global_transform", gt)
	return w


static func _resolve_attachment_anchor(rig: Node3D, slot: String) -> Node3D:
	if rig == null:
		return null
	var is_anim_skel: bool = bool(rig.get_meta("animation_driven_skeleton", false))
	match slot:
		"head":
			if is_anim_skel:
				var head_ba := rig.find_child("BoneAttach_Head", true, false) as Node3D
				if head_ba != null:
					return head_ba
			return rig.find_child("HeadPivot", true, false) as Node3D
		"torso":
			if is_anim_skel:
				var torso_ba := rig.find_child("BoneAttach_Torso", true, false) as Node3D
				if torso_ba != null:
					return torso_ba
			return rig.find_child("BodyPivot", true, false) as Node3D
		"pelvis":
			if is_anim_skel:
				var pelvis_ba := rig.find_child("BoneAttach_Pelvis", true, false) as Node3D
				if pelvis_ba != null:
					return pelvis_ba
			return rig.find_child("BodyPivot", true, false) as Node3D
	return rig.find_child("BodyPivot", true, false) as Node3D


static func _add_samurai_gear(
	head: Node3D,
	torso: Node3D,
	pelvis: Node3D,
	hat_col: Color,
	armor_col: Color,
	trim_col: Color,
	use_bone_local: bool = false
) -> void:
	var hat_mat := make_pbr_mat(hat_col, 0.58, 0.14, true, trim_col, 0.35, true)
	var armor_mat := make_pbr_mat(armor_col, 0.38, 0.45, true, trim_col, 0.55)
	var trim_mat := make_pbr_mat(trim_col, 0.24, 0.2, false, trim_col, 1.8)
	var waist_anchor: Node3D = pelvis if pelvis != null else torso
	if head:
		var hat := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 0.04
		cm.bottom_radius = 0.50
		cm.height = 0.23
		cm.radial_segments = 16
		hat.mesh = cm
		hat.position = Vector3(0.0, 0.22, 0.0) if use_bone_local else Vector3(0, 0.26, 0)
		hat.material_override = hat_mat
		head.add_child(hat)

		var band := MeshInstance3D.new()
		var tm := TorusMesh.new()
		tm.inner_radius = 0.17
		tm.outer_radius = 0.21
		tm.rings = 16
		tm.ring_segments = 8
		band.mesh = tm
		band.position = Vector3(0.0, 0.13, 0.0) if use_bone_local else Vector3(0, 0.15, 0)
		band.material_override = trim_mat
		head.add_child(band)
	if torso:
		for sx in [-1.0, 1.0]:
			var sode := MeshInstance3D.new()
			var sm := BoxMesh.new()
			sm.size = Vector3(0.24, 0.20, 0.30)
			sode.mesh = sm
			sode.position = Vector3(sx * 0.30, 0.14, 0.0) if use_bone_local else Vector3(sx * 0.30, 0.24, 0.0)
			sode.rotation_degrees = Vector3(0, 0, -sx * 24.0)
			sode.material_override = armor_mat
			torso.add_child(sode)

			var edge := MeshInstance3D.new()
			var em := BoxMesh.new()
			em.size = Vector3(0.25, 0.035, 0.31)
			edge.mesh = em
			edge.position = Vector3(sx * 0.31, 0.05, 0.0) if use_bone_local else Vector3(sx * 0.31, 0.15, 0.0)
			edge.rotation_degrees = Vector3(0, 0, -sx * 24.0)
			edge.material_override = trim_mat
			torso.add_child(edge)
	if waist_anchor:
		var obi := MeshInstance3D.new()
		var om := CylinderMesh.new()
		om.top_radius = 0.24
		om.bottom_radius = 0.25
		om.height = 0.11
		obi.mesh = om
		obi.position = Vector3(0.0, 0.06, 0.0) if use_bone_local else Vector3(0, -0.02, 0.0)
		obi.material_override = trim_mat
		waist_anchor.add_child(obi)

		var saya := MeshInstance3D.new()
		var sym := CylinderMesh.new()
		sym.top_radius = 0.026
		sym.bottom_radius = 0.020
		sym.height = 1.05
		saya.mesh = sym
		saya.position = Vector3(-0.22, 0.08, 0.20) if use_bone_local else Vector3(-0.22, 0.06, 0.22)
		saya.rotation_degrees = Vector3(58, -14, 34)
		saya.material_override = armor_mat
		waist_anchor.add_child(saya)


static func _add_shadow_gear(
	head: Node3D, torso: Node3D, pelvis: Node3D, cloth_col: Color, accent_col: Color, use_bone_local: bool = false
) -> void:
	var cloth_mat := make_pbr_mat(cloth_col, 0.72, 0.08, true, accent_col, 0.45, true)
	var accent_mat := make_pbr_mat(accent_col, 0.20, 0.1, false, accent_col, 2.2)
	var waist_anchor: Node3D = pelvis if pelvis != null else torso
	if head:
		var band := MeshInstance3D.new()
		var bm := TorusMesh.new()
		bm.inner_radius = 0.15
		bm.outer_radius = 0.19
		bm.rings = 16
		bm.ring_segments = 8
		band.mesh = bm
		band.position = Vector3(0, 0.10, 0.0)
		band.material_override = accent_mat
		head.add_child(band)
	if torso:
		for sx in [-1.0, 1.0]:
			var tail := MeshInstance3D.new()
			var tm := BoxMesh.new()
			tm.size = Vector3(0.09, 0.56, 0.03)
			tail.mesh = tm
			tail.position = Vector3(sx * 0.08, -0.04, 0.23) if use_bone_local else Vector3(sx * 0.08, 0.10, 0.23)
			tail.rotation_degrees = Vector3(22.0, sx * 12.0, sx * 8.0)
			tail.material_override = cloth_mat
			torso.add_child(tail)
	if waist_anchor:
		var sash := MeshInstance3D.new()
		var sm := CylinderMesh.new()
		sm.top_radius = 0.25
		sm.bottom_radius = 0.26
		sm.height = 0.10
		sash.mesh = sm
		sash.position = Vector3(0.0, 0.06, 0.0) if use_bone_local else Vector3(0, 0.0, 0.0)
		sash.material_override = accent_mat
		waist_anchor.add_child(sash)


static func _apply_form_visuals(rig: Node3D, char_id: String, form_id: String, pbr_mats: Array[ShaderMaterial]) -> void:
	var is_anim_skel: bool = bool(rig.get_meta("animation_driven_skeleton", false))
	var head := _resolve_attachment_anchor(rig, "head")
	var torso := _resolve_attachment_anchor(rig, "torso")
	var pelvis := _resolve_attachment_anchor(rig, "pelvis")
	var body := rig.find_child("BodyPivot", true, false) as Node3D
	var spikes := rig.find_child("BoneSpikes", true, false) as Node3D
	var tent_l := rig.find_child("TentacleL", true, false) as Node3D
	var tent_r := rig.find_child("TentacleR", true, false) as Node3D
	var chest_maw := rig.find_child("ChestMaw", true, false) as Node3D

	if spikes:
		spikes.visible = (form_id == "sansqlv_awakened")
	var skull_mask := rig.find_child("V514_SkullHalfMask", true, false) as Node3D
	if skull_mask:
		skull_mask.visible = (form_id == "sansqlv_awakened")

	# Nascondi il grimorio statico integrato se è montato l'external occult_grimoire animato
	if char_id == "manuelito":
		var builtin_grim := rig.find_child("V514_FloatingGrimoire", true, false) as Node3D
		if builtin_grim:
			builtin_grim.visible = false

	# Gestione esplicita di Tentacoli e ChestMaw su Sonny Sawjer (BASE pulita vs RISVEGLIO vs FINALE)
	if char_id == "sonny_sawjer":
		var show_tents := form_id == "sonny_risveglio" or form_id == "sonny_final"
		if tent_l:
			tent_l.visible = show_tents
		if tent_r:
			tent_r.visible = show_tents
		if chest_maw:
			chest_maw.visible = (form_id == "sonny_final")

	if form_id.is_empty():
		return

	var aura_col := Color("#39ff6d")
	match form_id:
		"nasty_katana_grip":
			aura_col = Color("#ff8e2b")
			_add_samurai_gear(head, torso, pelvis, Color("#d4a84f"), Color("#cc3a18"), Color("#ff9c42"), is_anim_skel)
		"sansqlv_shadow_grip":
			aura_col = Color("#39ff6d")
			_add_shadow_gear(head, torso, pelvis, Color("#111714"), aura_col, is_anim_skel)
		"sansqlv_katana_grip":
			aura_col = Color("#6bff8a")
			_add_samurai_gear(head, torso, pelvis, Color("#1d2822"), Color("#18291f"), Color("#6bff8a"), is_anim_skel)
			if body:
				body.scale = Vector3(1.06, 1.03, 1.06)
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
			_add_shadow_gear(head, torso, pelvis, Color("#240b18"), aura_col, is_anim_skel)
		"aledez_katana_grip":
			aura_col = Color("#b46bff")
			_add_samurai_gear(head, torso, pelvis, Color("#182038"), Color("#20183a"), Color("#b46bff"), is_anim_skel)
		"aledez_demon":
			aura_col = Color("#ff2442")
			if head:
				for sx in [-1.0, 1.0]:
					var horn := MeshInstance3D.new()
					var hm := CylinderMesh.new()
					hm.top_radius = 0.01
					hm.bottom_radius = 0.048
					hm.height = 0.32
					horn.mesh = hm
					horn.position = (
						Vector3(sx * 0.12, 0.22, -0.02) if is_anim_skel else Vector3(sx * 0.12, 0.26, -0.02)
					)
					horn.rotation_degrees = Vector3(16, 0, -sx * 28)
					horn.material_override = make_pbr_mat(Color("#22070d"), 0.24, 0.4, false, aura_col, 1.8)
					head.add_child(horn)
		"manuelito_demon":
			aura_col = Color("#ff2b4a")
			if torso:
				var wm := make_pbr_mat(Color("#0d0810"), 0.42, 0.3, false, aura_col, 1.1)
				for sx in [-1.0, 1.0]:
					var wing := MeshInstance3D.new()
					var bm := BoxMesh.new()
					bm.size = Vector3(0.95, 0.58, 0.05)
					wing.mesh = bm
					wing.position = (Vector3(sx * 0.58, 0.14, 0.24) if is_anim_skel else Vector3(sx * 0.58, 0.36, 0.24))
					wing.rotation_degrees = Vector3(10, sx * 24, -sx * 24)
					wing.material_override = wm
					torso.add_child(wing)
		"sonny_risveglio":
			aura_col = Color("#ff3b4a")
			if tent_l:
				tent_l.scale = Vector3(1.28, 1.32, 1.28)
			if tent_r:
				tent_r.scale = Vector3(1.28, 1.32, 1.28)
			if torso:
				var sp_mat := make_pbr_mat(Color("#380a12"), 0.30, 0.25, false, aura_col, 2.4)
				for sx in [-1.0, 1.0]:
					var sp := MeshInstance3D.new()
					var cm := CylinderMesh.new()
					cm.top_radius = 0.015
					cm.bottom_radius = 0.065
					cm.height = 0.42
					sp.mesh = cm
					sp.position = (Vector3(sx * 0.28, 0.18, 0.16) if is_anim_skel else Vector3(sx * 0.28, 0.38, 0.16))
					sp.rotation_degrees = Vector3(36, 0, -sx * 32)
					sp.material_override = sp_mat
					torso.add_child(sp)
		"sonny_final":
			aura_col = Color("#ff1233")
			if body:
				body.scale = Vector3(1.10, 1.08, 1.10)
			if tent_l:
				tent_l.scale = Vector3(1.52, 1.55, 1.52)
			if tent_r:
				tent_r.scale = Vector3(1.52, 1.55, 1.52)
			if chest_maw:
				chest_maw.scale = Vector3(1.28, 1.28, 1.28)
				var maw_core := MeshInstance3D.new()
				var mm := SphereMesh.new()
				mm.radius = 0.095
				mm.height = 0.14
				maw_core.mesh = mm
				maw_core.position = Vector3(0.0, 0.0, -0.02)
				maw_core.material_override = make_pbr_mat(Color("#ff1233"), 0.12, 0.0, false, Color("#ff1233"), 4.2)
				chest_maw.add_child(maw_core)

	for sm in pbr_mats:
		sm.set_shader_parameter("rim_color", aura_col)
		sm.set_shader_parameter("rim_strength", 0.72)

	var aura := OmniLight3D.new()
	aura.name = "FormAuraLight"
	aura.position = Vector3(0, 1.25, 0)
	aura.light_color = aura_col
	aura.light_energy = 1.9
	aura.omni_range = 3.9
	aura.shadow_enabled = false
	aura.distance_fade_enabled = true
	aura.distance_fade_begin = 28.0
	aura.distance_fade_length = 10.0
	rig.add_child(aura)


static func _clear_owner_matching(node: Node, target_owner: Node) -> void:
	if node.owner == target_owner:
		node.owner = null
	for child: Node in node.get_children():
		_clear_owner_matching(child, target_owner)


static func _is_missing_legacy_joints(rig: Node3D) -> bool:
	for jname: String in [
		"HeadPivot",
		"LeftArm",
		"RightArm",
		"LeftForearm",
		"RightForearm",
		"LeftLeg",
		"RightLeg",
		"LeftShin",
		"RightShin"
	]:
		if rig.find_child(jname, true, false) == null:
			return true
	return false


static func _ensure_proxy_joint(
	rig: Node3D, parent: Node3D, node_name: String, skel: Skeleton3D, bone_name: String, fallback_pos: Vector3
) -> Node3D:
	var existing: Node = rig.find_child(node_name, true, false)
	if existing is Node3D and not (existing is BoneAttachment3D):
		return existing as Node3D
	var proxy: Node3D = Node3D.new()
	proxy.name = node_name
	var b_idx: int = skel.find_bone(bone_name) if skel != null and not bone_name.is_empty() else -1
	if b_idx >= 0:
		proxy.position = skel.get_bone_rest(b_idx).origin
	else:
		proxy.position = fallback_pos
	parent.add_child(proxy)
	return proxy


static func _ensure_studio_rig_proxies(rig: Node3D, skel: Skeleton3D) -> Dictionary:
	var body_pivot: Node3D = rig.find_child("BodyPivot", true, false) as Node3D
	if body_pivot == null:
		body_pivot = Node3D.new()
		body_pivot.name = "BodyPivot"
		var existing_children: Array[Node] = rig.get_children()
		for child: Node in existing_children:
			_clear_owner_matching(child, rig)
			rig.remove_child(child)
			body_pivot.add_child(child)
		rig.add_child(body_pivot)

	var pelvis_p: Node3D = _ensure_proxy_joint(rig, body_pivot, "PelvisProxy", skel, "Pelvis", Vector3(0.0, 0.86, 0.0))
	var torso_p: Node3D = _ensure_proxy_joint(rig, pelvis_p, "TorsoProxy", skel, "Torso", Vector3(0.0, 0.33, 0.0))
	var head_p: Node3D = _ensure_proxy_joint(rig, torso_p, "HeadPivot", skel, "Head", Vector3(0.0, 0.38, 0.0))

	var l_arm_p: Node3D = _ensure_proxy_joint(rig, torso_p, "LeftArm", skel, "UpperArm_L", Vector3(-0.30, 0.10, 0.0))
	var l_fa_p: Node3D = _ensure_proxy_joint(
		rig, l_arm_p, "LeftForearm", skel, "Forearm_L", Vector3(-0.03, -0.24, -0.015)
	)
	var l_hand_p: Node3D = _ensure_proxy_joint(rig, l_fa_p, "LeftHand", skel, "Hand_L", Vector3(-0.02, -0.23, -0.01))

	var r_arm_p: Node3D = _ensure_proxy_joint(rig, torso_p, "RightArm", skel, "UpperArm_R", Vector3(0.30, 0.10, 0.0))
	var r_fa_p: Node3D = _ensure_proxy_joint(
		rig, r_arm_p, "RightForearm", skel, "Forearm_R", Vector3(0.03, -0.24, -0.015)
	)
	var r_hand_p: Node3D = _ensure_proxy_joint(rig, r_fa_p, "RightHand", skel, "Hand_R", Vector3(0.02, -0.23, -0.01))

	var l_leg_p: Node3D = _ensure_proxy_joint(rig, pelvis_p, "LeftLeg", skel, "Thigh_L", Vector3(-0.12, -0.13, 0.0))
	var l_shin_p: Node3D = _ensure_proxy_joint(rig, l_leg_p, "LeftShin", skel, "Shin_L", Vector3(0.0, -0.30, 0.01))
	var r_leg_p: Node3D = _ensure_proxy_joint(rig, pelvis_p, "RightLeg", skel, "Thigh_R", Vector3(0.12, -0.13, 0.0))
	var r_shin_p: Node3D = _ensure_proxy_joint(rig, r_leg_p, "RightShin", skel, "Shin_R", Vector3(0.0, -0.30, 0.01))

	var float_r_p: Node3D = rig.find_child("FloatingSocket_R", true, false) as Node3D
	if float_r_p == null:
		float_r_p = Node3D.new()
		float_r_p.name = "FloatingSocket_R"
		float_r_p.position = Vector3(0.48, 1.24, -0.24)
		body_pivot.add_child(float_r_p)

	var socket_specs: Array[Dictionary] = [
		{"name": "Socket_Hand_R", "parent": r_hand_p, "pos": Vector3(0.02, -0.02, -0.06)},
		{"name": "Socket_Hand_L", "parent": l_hand_p, "pos": Vector3(-0.02, -0.02, -0.06)},
		{"name": "Socket_Back", "parent": torso_p, "pos": Vector3(0.0, 0.08, 0.20)},
		{"name": "Socket_Hip_R", "parent": pelvis_p, "pos": Vector3(0.22, 0.0, 0.02)},
		{"name": "Socket_Hip_L", "parent": pelvis_p, "pos": Vector3(-0.22, 0.0, 0.02)},
	]
	for spec: Dictionary in socket_specs:
		var sname: String = spec["name"] as String
		if rig.find_child(sname, true, false) == null:
			var marker: Marker3D = Marker3D.new()
			marker.name = sname
			marker.position = spec["pos"] as Vector3
			(spec["parent"] as Node3D).add_child(marker)

	var proxy_joints: Dictionary = {
		"torso": torso_p,
		"head": head_p,
		"l_arm": l_arm_p,
		"l_fa": l_fa_p,
		"l_hand": l_hand_p,
		"r_arm": r_arm_p,
		"r_fa": r_fa_p,
		"r_hand": r_hand_p,
		"l_leg": l_leg_p,
		"l_shin": l_shin_p,
		"r_leg": r_leg_p,
		"r_shin": r_shin_p,
	}

	var bone_name_map: Dictionary = {
		"torso": "Torso",
		"head": "Head",
		"l_arm": "UpperArm_L",
		"l_fa": "Forearm_L",
		"l_hand": "Hand_L",
		"r_arm": "UpperArm_R",
		"r_fa": "Forearm_R",
		"r_hand": "Hand_R",
		"l_leg": "Thigh_L",
		"l_shin": "Shin_L",
		"r_leg": "Thigh_R",
		"r_shin": "Shin_R",
	}

	var bone_map: Dictionary = {}
	var sync_nodes: Array[Node3D] = []
	var sync_bones: PackedInt32Array = PackedInt32Array()
	var sync_rests: Array[Quaternion] = []

	for jkey_var: Variant in bone_name_map.keys():
		var jkey: String = jkey_var as String
		var bname: String = bone_name_map[jkey] as String
		var b_idx: int = skel.find_bone(bname) if skel != null else -1
		if b_idx >= 0:
			bone_map[jkey] = b_idx
			sync_nodes.append(proxy_joints[jkey] as Node3D)
			sync_bones.append(b_idx)
			sync_rests.append(skel.get_bone_rest(b_idx).basis.get_rotation_quaternion())

	if skel != null:
		rig.set_meta("studio_skeleton", skel)
		rig.set_meta("studio_bone_map", bone_map)
	return {
		"proxies": proxy_joints,
		"studio_skeleton": skel,
		"studio_sync_nodes": sync_nodes,
		"studio_sync_bones": sync_bones,
		"studio_sync_rests": sync_rests,
	}


static func _attach_spring_bone_simulator(rig: Node3D, skel: Skeleton3D) -> SpringBoneSimulator3D:
	if skel == null:
		return null
	var existing: SpringBoneSimulator3D = (
		skel.find_child("SpringBoneSimulator3D", false, false) as SpringBoneSimulator3D
	)
	if existing != null:
		return existing
	var sim := SpringBoneSimulator3D.new()
	sim.name = "SpringBoneSimulator3D"
	var root_bone := ""
	var end_bone := ""
	for pair in [
		["CapeRoot", "CapeTip"],
		["Cape", "CapeEnd"],
		["Coat", "CoatEnd"],
		["ChainRoot", "ChainTip"],
	]:
		if skel.find_bone(str(pair[0])) >= 0 and skel.find_bone(str(pair[1])) >= 0:
			root_bone = str(pair[0])
			end_bone = str(pair[1])
			break
	if not root_bone.is_empty() and not end_bone.is_empty():
		sim.setting_count = 1
		sim.set_root_bone_name(0, root_bone)
		sim.set_end_bone_name(0, end_bone)
		sim.set_extend_end_bone(0, true)
		sim.set_end_bone_length(0, 0.18)
		sim.set_stiffness(0, 0.85)
		sim.set_drag(0, 0.45)
		sim.set_gravity(0, 0.25)
		sim.active = true
	else:
		sim.setting_count = 0
		sim.active = false
	skel.add_child(sim)
	if rig != null:
		rig.set_meta("spring_bone_simulator", sim)
	return sim


static func _ensure_studio_bone_sockets(rig: Node3D, skel: Skeleton3D) -> Dictionary:
	var result: Dictionary = {}
	if skel == null:
		return result
	var socket_bone_specs: Array[Dictionary] = [
		{"name": "Socket_Hand_R", "bones": ["RightHand", "Hand_R"], "pos": Vector3(0.02, -0.02, -0.06)},
		{"name": "Socket_Hand_L", "bones": ["LeftHand", "Hand_L"], "pos": Vector3(-0.02, -0.02, -0.06)},
		{"name": "Socket_Back", "bones": ["Spine", "Torso"], "pos": Vector3(0.0, 0.08, 0.20)},
		{"name": "Socket_Hip_R", "bones": ["Hips", "Pelvis"], "pos": Vector3(0.22, 0.0, 0.02)},
		{"name": "Socket_Hip_L", "bones": ["Hips", "Pelvis"], "pos": Vector3(-0.22, 0.0, 0.02)},
	]
	for spec: Dictionary in socket_bone_specs:
		var sname: String = spec["name"] as String
		var existing_sock: Node3D = rig.find_child(sname, true, false) as Node3D
		if existing_sock != null:
			result[sname] = existing_sock
			continue
		var matched_bone := ""
		for cand in spec["bones"]:
			if skel.find_bone(str(cand)) >= 0:
				matched_bone = str(cand)
				break
		if not matched_bone.is_empty():
			var ba := BoneAttachment3D.new()
			ba.name = "BoneAttach_" + sname
			ba.bone_name = matched_bone
			skel.add_child(ba)
			var marker := Marker3D.new()
			marker.name = sname
			marker.position = spec["pos"] as Vector3
			ba.add_child(marker)
			result[sname] = marker
	# Also ensure Head, Torso, Pelvis, and Forearm BoneAttachment3D anchors for modular kits & form gear
	for aux in [
		{"key": "head", "name": "BoneAttach_Head", "bones": ["Head"]},
		{"key": "torso", "name": "BoneAttach_Torso", "bones": ["Spine", "Torso"]},
		{"key": "pelvis", "name": "BoneAttach_Pelvis", "bones": ["Hips", "Pelvis"]},
		{"key": "r_fa", "name": "BoneAttach_RightForearm", "bones": ["RightLowerArm", "Forearm_R"]},
		{"key": "l_fa", "name": "BoneAttach_LeftForearm", "bones": ["LeftLowerArm", "Forearm_L"]},
	]:
		var matched_aux := ""
		for cand in aux["bones"]:
			if skel.find_bone(str(cand)) >= 0:
				matched_aux = str(cand)
				break
		if not matched_aux.is_empty():
			var existing_ba: Node3D = skel.find_child(str(aux["name"]), false, false) as Node3D
			if existing_ba == null:
				var ba_aux := BoneAttachment3D.new()
				ba_aux.name = str(aux["name"])
				ba_aux.bone_name = matched_aux
				skel.add_child(ba_aux)
				existing_ba = ba_aux
			result[str(aux["key"])] = existing_ba
	return result


static func _sync_studio_skeleton_from_proxy(j: Dictionary) -> void:
	if bool(j.get("animation_driven_skeleton", false)):
		return
	if not j.has("studio_skeleton"):
		return
	var skel: Skeleton3D = j["studio_skeleton"] as Skeleton3D
	if skel == null or not is_instance_valid(skel):
		return
	var sync_nodes: Array[Node3D] = j.get("studio_sync_nodes", [])
	var sync_bones: PackedInt32Array = j.get("studio_sync_bones", PackedInt32Array())
	var sync_rests: Array[Quaternion] = j.get("studio_sync_rests", [])
	var count: int = mini(sync_nodes.size(), mini(sync_bones.size(), sync_rests.size()))
	for i: int in range(count):
		var joint_node: Node3D = sync_nodes[i]
		var bone_idx: int = sync_bones[i]
		if joint_node != null and bone_idx >= 0:
			var rest_rot: Quaternion = sync_rests[i]
			skel.set_bone_pose_rotation(bone_idx, rest_rot * Quaternion.from_euler(joint_node.rotation))
	skel.force_update_all_bone_transforms()


static func _is_studio_fighter_visual_approved(studio_dir: String) -> bool:
	var meta_path: String = studio_dir + "asset_meta.json"
	var meta: Dictionary = StudioOverridesLoader.load_json_safe(meta_path)
	if meta.is_empty() or not meta.has("visual_approved"):
		return false
	var approved: Variant = meta["visual_approved"]
	return typeof(approved) == TYPE_BOOL and (approved as bool)


static func ensure_standard_sockets(
	rig: Node3D, fallback_anchor: Node3D = null, fallback_offsets: Dictionary = {}
) -> Dictionary:
	var sockets: Dictionary = {}
	var rig_valid: bool = rig != null and is_instance_valid(rig)
	var anchor: Node3D = null
	if fallback_anchor != null and is_instance_valid(fallback_anchor):
		anchor = fallback_anchor
	elif rig_valid:
		anchor = rig.find_child("BodyPivot", true, false) as Node3D
		if anchor == null:
			anchor = rig
	var offsets: Dictionary = STANDARD_SOCKET_DEFAULT_OFFSETS if fallback_offsets.is_empty() else fallback_offsets
	for sock_name: String in STANDARD_SOCKETS:
		var found: Node3D = null
		if rig_valid:
			var existing: Node = rig.find_child(sock_name, true, false)
			if existing is Node3D:
				found = existing as Node3D
			elif STANDARD_SOCKET_LEGACY_PARENTS.has(sock_name):
				var legacy_name: String = str(STANDARD_SOCKET_LEGACY_PARENTS[sock_name])
				var legacy_node: Node = rig.find_child(legacy_name, true, false)
				if legacy_node is Node3D:
					var marker: Marker3D = Marker3D.new()
					marker.name = sock_name
					marker.transform = Transform3D.IDENTITY
					(legacy_node as Node3D).add_child(marker)
					found = marker
		if found == null and anchor != null:
			var mk_fb: Marker3D = Marker3D.new()
			mk_fb.name = sock_name
			var default_pos: Vector3 = STANDARD_SOCKET_DEFAULT_OFFSETS.get(sock_name, Vector3.ZERO) as Vector3
			mk_fb.position = offsets.get(sock_name, default_pos) as Vector3
			anchor.add_child(mk_fb)
			found = mk_fb
		if found != null:
			sockets[sock_name] = found
	return sockets


static func _load_studio_texture(path: String) -> Texture2D:
	if _studio_texture_cache.has(path):
		return _studio_texture_cache[path] as Texture2D
	var tex: Texture2D = null
	if ResourceLoader.exists(path):
		var res: Resource = load(path)
		if res is Texture2D:
			tex = res as Texture2D
	_studio_texture_cache[path] = tex
	return tex


static func _load_studio_pbr_role_texture(studio_dir: String, clean_id: String, role: String) -> Texture2D:
	var tex: Texture2D = _load_studio_texture(studio_dir + clean_id + "_" + role + ".png")
	if tex != null:
		return tex
	return _load_studio_texture(studio_dir + role + ".png")


static func _prewarm_weapon(weapon_id: String) -> void:
	if weapon_id.is_empty():
		return
	var clean_id: String = weapon_id.to_lower()
	var studio_dir: String = STUDIO_WEAPONS_DIR + clean_id + "/"
	var studio_glb_path: String = studio_dir + clean_id + ".glb"
	if ResourceLoader.exists(studio_glb_path) and _load_packed(studio_glb_path) != null:
		_load_studio_pbr_role_texture(studio_dir, clean_id, "albedo")
		_load_studio_pbr_role_texture(studio_dir, clean_id, "normal_gl")
		_load_studio_pbr_role_texture(studio_dir, clean_id, "orm")
		return
	_load_packed(WEAPON_GLB_DIR + weapon_id + ".glb")


static func prewarm_character(char_id: String, form_id: String = "") -> void:
	if char_id.is_empty():
		return
	var clean_id: String = char_id.to_lower()
	var studio_dir: String = STUDIO_FIGHTERS_DIR + clean_id + "/"
	var studio_glb_path: String = studio_dir + clean_id + ".glb"
	var is_studio_3d: bool = false
	if ResourceLoader.exists(studio_glb_path) and _is_studio_fighter_visual_approved(studio_dir):
		if _load_packed(studio_glb_path) != null:
			is_studio_3d = true
			_load_studio_pbr_role_texture(studio_dir, clean_id, "albedo")
			_load_studio_pbr_role_texture(studio_dir, clean_id, "normal_gl")
			_load_studio_pbr_role_texture(studio_dir, clean_id, "orm")
			_load_studio_pbr_role_texture(studio_dir, clean_id, "emissive_mask")
	if not is_studio_3d:
		if char_id == "sansqlv_awakened":
			prewarm_character("sansqlv", "sansqlv_awakened" if form_id.is_empty() else form_id)
			return
		if char_id == "nastysean" and ResourceLoader.exists(CHAR_GLB_DIR + "nastysean_streetwear.glb"):
			_load_packed(CHAR_GLB_DIR + "nastysean_streetwear.glb")
		else:
			var model_id: String = "nastysean" if char_id == "dazz" else char_id
			if model_id == "mokujin" and ResourceLoader.exists(CHAR_GLB_DIR + "mokujin_stage2.glb"):
				model_id = "mokujin_stage2"
			var ps: PackedScene = _load_packed(CHAR_GLB_DIR + model_id + ".glb")
			if ps == null and model_id == "mokujin_stage2":
				_load_packed(CHAR_GLB_DIR + "mokujin.glb")
	var loadout: Dictionary = get_weapon_loadout(char_id, form_id)
	if not loadout.is_empty():
		var primary_w: String = str(loadout.get("weapon", ""))
		if not primary_w.is_empty():
			_prewarm_weapon(primary_w)
		if loadout.has("secondary") and loadout["secondary"] is Dictionary:
			var sec_w: String = str((loadout["secondary"] as Dictionary).get("weapon", ""))
			if not sec_w.is_empty():
				_prewarm_weapon(sec_w)


static func _apply_studio_pbr_2k_textures(
	rig: Node3D,
	studio_dir: String,
	clean_id: String,
	rim_col: Color = Color("#66ff9e"),
	rim_str: float = 0.48,
	out_mats: Array[ShaderMaterial] = [],
	add_outline: bool = true,
	out_emissive_mats: Array = []
) -> Array[ShaderMaterial]:
	var albedo_tex: Texture2D = _load_studio_pbr_role_texture(studio_dir, clean_id, "albedo")
	var normal_tex: Texture2D = _load_studio_pbr_role_texture(studio_dir, clean_id, "normal_gl")
	var orm_tex: Texture2D = _load_studio_pbr_role_texture(studio_dir, clean_id, "orm")
	var emissive_mask_tex: Texture2D = _load_studio_pbr_role_texture(studio_dir, clean_id, "emissive_mask")
	var outline_on: bool = add_outline and GameState != null and GameState.outline_enabled
	var created: Array[ShaderMaterial] = PbrMaterialFactory.apply_studio_glb_pbr_overrides(
		rig,
		albedo_tex,
		normal_tex,
		orm_tex,
		GeometryInstance3D.SHADOW_CASTING_SETTING_ON,
		rim_col,
		rim_str,
		add_outline,
		get_outline_material() if outline_on else null,
		outline_on,
		emissive_mask_tex,
		out_emissive_mats
	)
	for sm: ShaderMaterial in created:
		out_mats.append(sm)
	return created


static func build_character(char_id: String, form_id: String = "") -> Node3D:
	var clean_id: String = char_id.to_lower()
	var studio_dir: String = STUDIO_FIGHTERS_DIR + clean_id + "/"
	var studio_glb_path: String = studio_dir + clean_id + ".glb"
	var is_studio_3d: bool = false
	var ps: PackedScene = null
	if ResourceLoader.exists(studio_glb_path) and _is_studio_fighter_visual_approved(studio_dir):
		ps = _load_packed(studio_glb_path)
		if ps != null:
			is_studio_3d = true

	if not is_studio_3d:
		if char_id == "sansqlv_awakened":
			var awakened_rig := build_character("sansqlv", "sansqlv_awakened" if form_id.is_empty() else form_id)
			awakened_rig.name = "Rig_sansqlv_awakened"
			return awakened_rig

		if char_id == "nastysean" and ResourceLoader.exists(CHAR_GLB_DIR + "nastysean_streetwear.glb"):
			return _build_streetwear_nastysean(form_id)

		var model_id: String = "nastysean" if char_id == "dazz" else char_id
		if model_id == "mokujin" and ResourceLoader.exists(CHAR_GLB_DIR + "mokujin_stage2.glb"):
			model_id = "mokujin_stage2"
		ps = _load_packed(CHAR_GLB_DIR + model_id + ".glb")
		if ps == null and model_id == "mokujin_stage2":
			ps = _load_packed(CHAR_GLB_DIR + "mokujin.glb")

	var rig: Node3D
	if ps != null:
		rig = ps.instantiate() as Node3D
	else:
		rig = Node3D.new()
		rig.name = "Fallback_" + char_id
		is_studio_3d = false

	rig.name = "Rig_" + char_id
	if rig.find_child("BodyPivot", true, false) == null:
		var body_pivot := Node3D.new()
		body_pivot.name = "BodyPivot"
		var existing_children: Array[Node] = rig.get_children()
		for child: Node in existing_children:
			_clear_owner_matching(child, rig)
			rig.remove_child(child)
			body_pivot.add_child(child)
		rig.add_child(body_pivot)

	var prof := GameDatabase.get_fighter_profile(char_id)
	var rim_col: Color = prof.get("accent_color", Color("#66ff9e"))
	var dark_palette_fighter: bool = clean_id in ["sansqlv", "sansqlv_awakened", "dazz", "manuelito"]
	var base_rim_str: float = 0.56 if dark_palette_fighter else 0.48

	var pbr_mats: Array[ShaderMaterial] = []
	var studio_eye_mats: Array[ShaderMaterial] = []
	var studio_skel: Skeleton3D = _find_skeleton(rig)
	var skinned_skel: Skeleton3D = rig.find_child("OriginalSkeleton", true, false) as Skeleton3D
	if skinned_skel == null:
		skinned_skel = studio_skel
	var studio_proxy_data: Dictionary = {}
	var studio_bone_anchors: Dictionary = {}
	if is_studio_3d and studio_skel != null:
		studio_bone_anchors = _ensure_studio_bone_sockets(rig, skinned_skel)
		_attach_spring_bone_simulator(rig, skinned_skel)
		rig.set_meta("studio_skeleton", studio_skel)
		rig.set_meta("animation_driven_skeleton", true)
	elif studio_skel != null and _is_missing_legacy_joints(rig):
		studio_proxy_data = _ensure_studio_rig_proxies(rig, studio_skel)
	if is_studio_3d:
		ensure_standard_sockets(rig)
		_apply_studio_pbr_2k_textures(rig, studio_dir, clean_id, rim_col, base_rim_str, pbr_mats, true, studio_eye_mats)
		rig.set_meta("studio_3d_source", true)
		rig.set_meta("studio_3d_path", studio_glb_path)
	else:
		rig.set_meta("studio_3d_source", false)
		rig.set_meta("animation_driven_skeleton", false)
		_upgrade_materials(rig, rim_col, base_rim_str, pbr_mats, true)
	attach_character_weapons(rig, char_id, form_id, pbr_mats)
	if not is_studio_3d:
		ensure_standard_sockets(rig)
	_apply_form_visuals(rig, char_id, form_id, pbr_mats)

	if char_id == "dazz":
		var wheat := rig.find_child("WheatStraw", true, false) as Node3D
		if wheat:
			wheat.visible = false
		else:
			for node in rig.find_children("*", "Node3D", true, false):
				var lname := node.name.to_lower()
				if "wheat" in lname or "straw" in lname:
					(node as Node3D).visible = false
		var dazz_col := Color("#ff4d8d")
		for sm in pbr_mats:
			sm.set_shader_parameter("rim_color", dazz_col)
			sm.set_shader_parameter("rim_strength", 0.68)
		var dazz_aura := OmniLight3D.new()
		dazz_aura.name = "FormAuraLight"
		dazz_aura.position = Vector3(0, 1.2, 0)
		dazz_aura.light_color = dazz_col
		dazz_aura.light_energy = 1.45
		dazz_aura.omni_range = 3.6
		dazz_aura.shadow_enabled = false
		dazz_aura.distance_fade_enabled = true
		dazz_aura.distance_fade_begin = 28.0
		dazz_aura.distance_fade_length = 10.0
		rig.add_child(dazz_aura)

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
		float_halo.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		float_halo.position = Vector3(0.0, 0.08, 0.0)
		rig.add_child(float_halo)

	var brow_l := rig.find_child("Brow_L", true, false) as Node3D
	var brow_r := rig.find_child("Brow_R", true, false) as Node3D
	var eye_l := rig.find_child("Eye_L", true, false) as Node3D
	var eye_r := rig.find_child("Eye_R", true, false) as Node3D
	var primary_w: Node3D = (rig.get_meta("primary_weapon") as Node3D) if rig.has_meta("primary_weapon") else null
	var secondary_w: Node3D = (rig.get_meta("secondary_weapon") as Node3D) if rig.has_meta("secondary_weapon") else null
	var tent_l := rig.find_child("TentacleL", true, false) as Node3D
	var tent_r := rig.find_child("TentacleR", true, false) as Node3D
	var chest_maw := rig.find_child("ChestMaw", true, false) as Node3D
	var bone_spikes := rig.find_child("BoneSpikes", true, false) as Node3D

	var w_sock_r: Node3D = rig.find_child("RightWeaponSocket", true, false) as Node3D
	if w_sock_r == null:
		w_sock_r = rig.find_child("Socket_Hand_R", true, false) as Node3D
	var w_sock_l: Node3D = rig.find_child("LeftWeaponSocket", true, false) as Node3D
	if w_sock_l == null:
		w_sock_l = rig.find_child("Socket_Hand_L", true, false) as Node3D
	var studio_proxies: Dictionary = studio_proxy_data.get("proxies", {}) as Dictionary

	var joints := {
		"body": rig.find_child("BodyPivot", true, false) as Node3D,
		"torso": studio_bone_anchors.get("torso", studio_proxies.get("torso", null)) as Node3D,
		"pelvis": studio_bone_anchors.get("pelvis", null) as Node3D,
		"head": studio_bone_anchors.get("head", rig.find_child("HeadPivot", true, false)) as Node3D,
		"l_arm": rig.find_child("LeftArm", true, false) as Node3D,
		"r_arm": rig.find_child("RightArm", true, false) as Node3D,
		"l_fa": studio_bone_anchors.get("l_fa", rig.find_child("LeftForearm", true, false)) as Node3D,
		"r_fa": studio_bone_anchors.get("r_fa", rig.find_child("RightForearm", true, false)) as Node3D,
		"l_hand": studio_proxies.get("l_hand", null) as Node3D,
		"r_hand": studio_proxies.get("r_hand", null) as Node3D,
		"l_leg": rig.find_child("LeftLeg", true, false) as Node3D,
		"r_leg": rig.find_child("RightLeg", true, false) as Node3D,
		"l_shin": rig.find_child("LeftShin", true, false) as Node3D,
		"r_shin": rig.find_child("RightShin", true, false) as Node3D,
		"cape": rig.find_child("CapePivot", true, false) as Node3D,
		"float_r": rig.find_child("FloatingSocket_R", true, false) as Node3D,
		"animation_driven_skeleton": bool(rig.get_meta("animation_driven_skeleton", false)),
		"w_sock_r": w_sock_r,
		"w_sock_l": w_sock_l,
		"brow_l": brow_l,
		"brow_r": brow_r,
		"eye_l": eye_l,
		"eye_r": eye_r,
		"wheat": rig.find_child("WheatStraw", true, false) as Node3D,
		"float_halo": float_halo,
		"bone_spikes": bone_spikes,
		"bone_spikes_base_sc": bone_spikes.scale if bone_spikes else Vector3.ONE,
		"tentacle_l": tent_l,
		"tentacle_r": tent_r,
		"tent_l_base_sc": tent_l.scale if tent_l else Vector3.ONE,
		"tent_r_base_sc": tent_r.scale if tent_r else Vector3.ONE,
		"chest_maw": chest_maw,
		"chest_maw_base_sc": chest_maw.scale if chest_maw else Vector3.ONE,
		"primary_w": primary_w,
		"primary_w_id": str(primary_w.get_meta("weapon_id")) if primary_w and primary_w.has_meta("weapon_id") else "",
		"primary_w_base_rot": primary_w.rotation if primary_w else Vector3.ZERO,
		"primary_w_base_pos": primary_w.position if primary_w else Vector3.ZERO,
		"secondary_w": secondary_w,
		"secondary_w_id":
		str(secondary_w.get_meta("weapon_id")) if secondary_w and secondary_w.has_meta("weapon_id") else "",
		"secondary_w_base_rot": secondary_w.rotation if secondary_w else Vector3.ZERO,
		"secondary_w_base_pos": secondary_w.position if secondary_w else Vector3.ZERO,
	}

	if primary_w:
		var pw_id: String = joints["primary_w_id"]
		if pw_id == "chainsaw_sawjer":
			var t_top: Array = []
			var t_bot: Array = []
			var t_tip: Array = []
			for i in range(10):
				var nt := primary_w.find_child("ToothT_%d" % i, true, false) as Node3D
				if nt:
					t_top.append({"node": nt, "base": nt.position})
				var nb := primary_w.find_child("ToothB_%d" % i, true, false) as Node3D
				if nb:
					t_bot.append({"node": nb, "base": nb.position})
			for i in range(5):
				var ntp := primary_w.find_child("ToothTip_%d" % i, true, false) as Node3D
				if ntp:
					t_tip.append({"node": ntp, "base": ntp.position})
			joints["saw_teeth_t"] = t_top
			joints["saw_teeth_b"] = t_bot
			joints["saw_teeth_tip"] = t_tip
		elif pw_id == "occult_grimoire":
			var cl := primary_w.find_child("Cover_-1_0", true, false) as Node3D
			var cr := primary_w.find_child("Cover_1_0", true, false) as Node3D
			var pl := primary_w.find_child("Pages_-1_0", true, false) as Node3D
			var pr := primary_w.find_child("Pages_1_0", true, false) as Node3D
			joints["grim_cov_l"] = cl
			joints["grim_cov_r"] = cr
			joints["grim_pg_l"] = pl
			joints["grim_pg_r"] = pr
			joints["grim_cov_l_rz"] = cl.rotation.z if cl else -0.34
			joints["grim_cov_r_rz"] = cr.rotation.z if cr else 0.34
			joints["grim_ring"] = primary_w.find_child("RuneRing", true, false) as Node3D
			joints["grim_core"] = primary_w.find_child("RuneCore", true, false) as Node3D
		elif pw_id == "owl_staff":
			joints["staff_orb"] = primary_w.find_child("AmberOrb", true, false) as Node3D

	var pistol_node: Node3D = null
	if joints["primary_w_id"] == "plasma_pistol":
		pistol_node = primary_w
	elif joints["secondary_w_id"] == "plasma_pistol":
		pistol_node = secondary_w
	if pistol_node:
		var slide := pistol_node.find_child("UpperSlide", true, false) as Node3D
		if slide:
			joints["pistol_slide"] = slide
			joints["pistol_slide_base_pos"] = slide.position

	var body: Node3D = joints["body"]
	joints["base_y"] = body.position.y if body else 0.96
	joints["base_scale"] = body.scale if body else Vector3.ONE
	joints["float_r_base"] = joints["float_r"].position if joints["float_r"] else Vector3(0.48, 0.28, -0.24)
	joints["brow_l_base"] = brow_l.rotation if brow_l else Vector3.ZERO
	joints["brow_r_base"] = brow_r.rotation if brow_r else Vector3.ZERO
	joints["eye_l_sy"] = eye_l.scale.y if eye_l else 1.0
	joints["eye_r_sy"] = eye_r.scale.y if eye_r else 1.0
	joints["blink_offset"] = float(abs(char_id.hash()) % 100) * 0.037

	# v1.9: Eye material collection for dynamic emissive swap
	var eye_mats: Array[ShaderMaterial] = []
	for sm_studio in studio_eye_mats:
		if not eye_mats.has(sm_studio):
			eye_mats.append(sm_studio)
	for enode in [eye_l, eye_r]:
		if enode is MeshInstance3D:
			var emi := enode as MeshInstance3D
			if emi.mesh != null:
				for es in range(emi.mesh.get_surface_count()):
					var esm := emi.get_active_material(es)
					if esm is ShaderMaterial and not eye_mats.has(esm):
						eye_mats.append(esm as ShaderMaterial)
			if emi.material_override is ShaderMaterial and not eye_mats.has(emi.material_override):
				eye_mats.append(emi.material_override as ShaderMaterial)
	joints["eye_mats"] = eye_mats
	var eye_base_col: Color = rim_col
	var eye_base_energy: float = 1.2
	if clean_id == "dazz":
		eye_base_col = Color("#FF2424")
		eye_base_energy = 2.6
	elif clean_id == "sansqlv_awakened" or form_id == "sansqlv_awakened":
		eye_base_col = Color("#FFFFFF")
		eye_base_energy = 2.8
	elif clean_id == "sonny_sawjer":
		eye_base_col = Color("#FF1E1E")
		eye_base_energy = 1.6
	joints["eye_base_col"] = eye_base_col
	joints["eye_base_energy"] = eye_base_energy
	_cache_facial_blend_shapes(rig, joints)

	# v1.9: Signature modular kits for the 7 official Beta fighters
	var head_p: Node3D = joints["head"]
	var rfa_p: Node3D = joints["r_fa"]
	if char_id == "sansqlv" and form_id.is_empty():
		var blunt := Node3D.new()
		blunt.name = "BluntObjectModule"
		var pipe := MeshInstance3D.new()
		var pm := CylinderMesh.new()
		pm.top_radius = 0.045
		pm.bottom_radius = 0.055
		pm.height = 0.95
		pipe.mesh = pm
		pipe.material_override = make_pbr_mat(Color("#7a828a"), 0.42, 0.82, true, Color("#6bff8a"), 0.35)
		pipe.position = Vector3(0.0, 0.0, -0.32)
		pipe.rotation_degrees = Vector3(90.0, 0.0, 0.0)
		blunt.add_child(pipe)
		blunt.visible = false
		if rfa_p:
			rfa_p.add_child(blunt)
		else:
			rig.add_child(blunt)
		joints["blunt_module"] = blunt
	elif (form_id == "sansqlv_awakened" or char_id == "sansqlv_awakened") and not is_studio_3d:
		if bone_spikes:
			bone_spikes.visible = true
		var blades_root := Node3D.new()
		blades_root.name = "BoneBladesModule"
		var bone_mat := make_pbr_mat(Color("#e8f5e6"), 0.32, 0.12, true, Color("#39ff6d"), 2.4)
		for side in [-1.0, 1.0]:
			var bm := MeshInstance3D.new()
			var bmesh := BoxMesh.new()
			bmesh.size = Vector3(0.06, 0.10, 0.62)
			bm.mesh = bmesh
			bm.material_override = bone_mat
			bm.position = Vector3(side * 0.24, 0.0, -0.26)
			blades_root.add_child(bm)
		if body:
			body.add_child(blades_root)
		else:
			rig.add_child(blades_root)
		joints["bone_blades_module"] = blades_root
	elif char_id == "aledez":
		var rifle := Node3D.new()
		rifle.name = "EnergyRifleModule"
		var rbody := MeshInstance3D.new()
		var rmesh := BoxMesh.new()
		rmesh.size = Vector3(0.11, 0.16, 1.08)
		rbody.mesh = rmesh
		rbody.material_override = make_pbr_mat(Color("#282238"), 0.36, 0.78, true, Color("#d066ff"), 2.6)
		rifle.add_child(rbody)
		var rifle_anchor: Node3D = _resolve_attachment_anchor(rig, "torso")
		var rifle_use_bone: bool = (
			bool(rig.get_meta("animation_driven_skeleton", false)) and rifle_anchor is BoneAttachment3D
		)
		rifle.position = Vector3(0.16, 0.04, 0.22) if rifle_use_bone else Vector3(0.16, 0.18, 0.24)
		rifle.rotation_degrees = Vector3(-18.0, 8.0, 26.0)
		if rifle_anchor:
			rifle_anchor.add_child(rifle)
		elif body:
			body.add_child(rifle)
		else:
			rig.add_child(rifle)
		joints["energy_rifle_module"] = rifle
	elif char_id == "dazz" and not is_studio_3d:
		var mask := Node3D.new()
		mask.name = "WolfMaskModule"
		var dark_mat := make_pbr_mat(Color("#1c1a24"), 0.48, 0.25, true, Color("#ff4d8d"), 0.9)
		var neon_mat := make_pbr_mat(Color("#ff4d8d"), 0.18, 0.1, false, Color("#ff4d8d"), 3.2)
		for sx in [-1.0, 1.0]:
			var ear := MeshInstance3D.new()
			var em := CylinderMesh.new()
			em.top_radius = 0.01
			em.bottom_radius = 0.075
			em.height = 0.22
			ear.mesh = em
			ear.position = Vector3(sx * 0.14, 0.24, -0.02)
			ear.rotation_degrees = Vector3(12.0, 0.0, -sx * 18.0)
			ear.material_override = dark_mat
			mask.add_child(ear)
		var visor := MeshInstance3D.new()
		var vm := BoxMesh.new()
		vm.size = Vector3(0.28, 0.07, 0.08)
		visor.mesh = vm
		visor.position = Vector3(0.0, 0.06, -0.17)
		visor.material_override = neon_mat
		mask.add_child(visor)
		if head_p:
			head_p.add_child(mask)
		else:
			rig.add_child(mask)
		joints["wolf_mask_module"] = mask

		var claws := Node3D.new()
		claws.name = "WolfClawsModule"
		for sx in [-1.0, 1.0]:
			var claw := MeshInstance3D.new()
			var cm := BoxMesh.new()
			cm.size = Vector3(0.09, 0.05, 0.34)
			claw.mesh = cm
			claw.position = Vector3(sx * 0.26, -0.04, -0.22)
			claw.material_override = neon_mat
			claws.add_child(claw)
		if body:
			body.add_child(claws)
		else:
			rig.add_child(claws)
		joints["wolf_claws_module"] = claws
	elif char_id == "manuelito":
		var chains := Node3D.new()
		chains.name = "OccultChainsModule"
		var cmat := make_pbr_mat(Color("#b466ff"), 0.22, 0.45, false, Color("#4da8ff"), 2.8)
		var c_torus := TorusMesh.new()
		c_torus.inner_radius = 0.56
		c_torus.outer_radius = 0.61
		c_torus.rings = 24
		c_torus.ring_segments = 8
		var ring_mi := MeshInstance3D.new()
		ring_mi.mesh = c_torus
		ring_mi.material_override = cmat
		ring_mi.position = Vector3(0.0, 0.08, 0.0)
		chains.add_child(ring_mi)
		var chains_anchor: Node3D = _resolve_attachment_anchor(rig, "pelvis")
		if chains_anchor:
			chains_anchor.add_child(chains)
		elif body:
			body.add_child(chains)
		else:
			rig.add_child(chains)
		joints["occult_chains_module"] = chains
	elif char_id == "nastysean" and not is_studio_3d:
		_apply_nastysean_reference_look(rig, joints)

	if not studio_proxy_data.is_empty() and studio_proxy_data.get("studio_skeleton") != null:
		joints["studio_skeleton"] = studio_proxy_data["studio_skeleton"]
		joints["studio_sync_nodes"] = studio_proxy_data["studio_sync_nodes"]
		joints["studio_sync_bones"] = studio_proxy_data["studio_sync_bones"]
		joints["studio_sync_rests"] = studio_proxy_data["studio_sync_rests"]

	rig.set_meta("body_pivot", joints.get("body"))
	rig.set_meta("joints", joints)
	rig.set_meta("pbr_mats", pbr_mats)
	rig.set_meta("char_id", char_id)
	rig.set_meta("form_id", form_id)
	CharacterRigProfile.attach_animation_tree(rig)
	apply_facial_expression(rig, "idle", 0.0)
	if not is_studio_3d:
		_apply_legacy_drawcall_opt(rig)
	return rig


static func _apply_legacy_drawcall_opt(root: Node) -> void:
	if root is MeshInstance3D:
		var mi: MeshInstance3D = root as MeshInstance3D
		var nm: String = str(mi.name).to_lower()
		var is_core_silhouette: bool = (
			nm.begins_with("torso")
			or nm.begins_with("head")
			or nm.begins_with("thigh")
			or nm.begins_with("calf")
			or nm.begins_with("upperarm")
			or nm.begins_with("forearm")
			or nm.begins_with("pelvis")
			or nm.contains("bark")
			or nm.contains("body")
			or nm.contains("coat")
			or nm.contains("jacket")
			or nm.contains("hoodie")
			or nm.contains("pants")
			or nm.contains("shirt")
			or nm.contains("jeans")
			or nm.contains("chest")
			or nm.contains("cloak")
			or nm.contains("cape")
			or nm.contains("robe")
			or nm.contains("vest")
		)
		if not is_core_silhouette:
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var low_med_preset: bool = false
		if GameState != null:
			var pid: String = str(GameState.graphics_preset).to_lower()
			low_med_preset = (pid == "low" or pid == "medium")
		var is_tiny_detail: bool = (
			nm.contains("eye")
			or nm.contains("brow")
			or nm.contains("grin")
			or nm.contains("teeth")
			or nm.contains("pupil")
			or nm.contains("sclera")
			or nm.contains("vein")
			or nm.contains("barb")
			or nm.contains("spike")
			or nm.contains("belt")
			or nm.contains("bootsole")
			or nm.contains("strap")
			or nm.contains("button")
			or nm.contains("pocket")
			or nm.contains("spore")
			or nm.contains("neck")
			or nm.contains("rootcluster")
		)
		var strip_for_preset: bool = low_med_preset and not is_core_silhouette
		if is_tiny_detail or strip_for_preset:
			if mi.material_override is Material and mi.material_override.next_pass != null:
				if not (is_core_silhouette and bool(mi.material_override.next_pass.get_meta("is_fresnel_rim", false))):
					mi.material_override.next_pass = null
			elif mi.mesh != null:
				for s: int in range(mi.mesh.get_surface_count()):
					var sm: Material = mi.get_active_material(s)
					if sm != null and sm.next_pass != null:
						if not (is_core_silhouette and bool(sm.next_pass.get_meta("is_fresnel_rim", false))):
							sm.next_pass = null
		elif (
			nm.begins_with("knee_")
			or nm.begins_with("fist_")
			or nm.begins_with("bootupper")
			or nm.begins_with("hoodcowl")
			or nm.begins_with("v514_")
			or nm.begins_with("boneedge")
		):
			if mi.material_override is Material and mi.material_override.next_pass != null:
				mi.material_override.next_pass = null
			elif mi.mesh != null:
				for s: int in range(mi.mesh.get_surface_count()):
					var sm2: Material = mi.get_active_material(s)
					if sm2 != null and sm2.next_pass != null:
						sm2.next_pass = null
	for ch: Node in root.get_children():
		_apply_legacy_drawcall_opt(ch)


static func _build_streetwear_nastysean(form_id: String = "") -> Node3D:
	var ps: PackedScene = _load_packed(CHAR_GLB_DIR + "nastysean_streetwear.glb")
	var rig := Node3D.new()
	rig.name = "Rig_nastysean"
	if ps == null:
		return rig

	var model_root: Node3D = ps.instantiate() as Node3D
	model_root.name = "StreetwearModel"
	# GLB faces +Z; Godot fighters face -Z -> rotate PI around Y and scale to ~1.75m
	model_root.rotation.y = PI
	model_root.scale = Vector3.ONE * 1.12
	rig.add_child(model_root)

	var skel: Skeleton3D = model_root.find_child("Skeleton3D", true, false) as Skeleton3D
	var proxy_root := Node3D.new()
	proxy_root.name = "RigProxy"
	proxy_root.visible = false
	rig.add_child(proxy_root)

	var body_p := Node3D.new()
	body_p.name = "BodyPivot"
	body_p.position = Vector3(0.0, 0.96, 0.0)
	proxy_root.add_child(body_p)

	var head_p := Node3D.new()
	head_p.name = "HeadPivot"
	body_p.add_child(head_p)

	var l_arm_p := Node3D.new()
	l_arm_p.name = "LeftArm"
	body_p.add_child(l_arm_p)
	var r_arm_p := Node3D.new()
	r_arm_p.name = "RightArm"
	body_p.add_child(r_arm_p)
	var l_fa_p := Node3D.new()
	l_fa_p.name = "LeftForearm"
	l_arm_p.add_child(l_fa_p)
	var r_fa_p := Node3D.new()
	r_fa_p.name = "RightForearm"
	r_arm_p.add_child(r_fa_p)
	var l_leg_p := Node3D.new()
	l_leg_p.name = "LeftLeg"
	body_p.add_child(l_leg_p)
	var r_leg_p := Node3D.new()
	r_leg_p.name = "RightLeg"
	body_p.add_child(r_leg_p)
	var l_shin_p := Node3D.new()
	l_shin_p.name = "LeftShin"
	l_leg_p.add_child(l_shin_p)
	var r_shin_p := Node3D.new()
	r_shin_p.name = "RightShin"
	r_leg_p.add_child(r_shin_p)

	var w_sock_r: Node3D = null
	var w_sock_l: Node3D = null
	var bone_ids: Dictionary = {}
	if skel != null:
		for bname: String in [
			"Hips",
			"Spine",
			"Chest",
			"Neck",
			"Head",
			"RightUpperArm",
			"RightLowerArm",
			"RightHand",
			"LeftUpperArm",
			"LeftLowerArm",
			"LeftHand",
			"RightUpperLeg",
			"RightLowerLeg",
			"RightFoot",
			"LeftUpperLeg",
			"LeftLowerLeg",
			"LeftFoot",
		]:
			bone_ids[bname] = skel.find_bone(bname)

		if int(bone_ids.get("RightHand", -1)) >= 0:
			var ba_r := BoneAttachment3D.new()
			ba_r.name = "RightHandAttach"
			ba_r.bone_name = "RightHand"
			skel.add_child(ba_r)
			w_sock_r = Node3D.new()
			w_sock_r.name = "RightWeaponSocket"
			w_sock_r.scale = Vector3.ONE * 0.72
			ba_r.add_child(w_sock_r)

		if int(bone_ids.get("LeftHand", -1)) >= 0:
			var ba_l := BoneAttachment3D.new()
			ba_l.name = "LeftHandAttach"
			ba_l.bone_name = "LeftHand"
			skel.add_child(ba_l)
			w_sock_l = Node3D.new()
			w_sock_l.name = "LeftWeaponSocket"
			w_sock_l.scale = Vector3.ONE * 0.72
			ba_l.add_child(w_sock_l)

		# Solleva leggermente la collana/bracciale d'argento per evitare clipping sul colletto in idle
		var jewelry_mi := skel.get_node_or_null("SilverJewelry") as MeshInstance3D
		if jewelry_mi != null:
			jewelry_mi.position = Vector3(0.0, 0.018, 0.022)
		# Rifinitura leggera dei materiali PBR per la resa Forward+
		var shirt_mi := skel.get_node_or_null("ShirtWhite") as MeshInstance3D
		if shirt_mi != null and shirt_mi.mesh != null and shirt_mi.mesh.get_surface_count() > 0:
			var sm_shirt := shirt_mi.get_active_material(0) as BaseMaterial3D
			if sm_shirt != null:
				sm_shirt.roughness = 0.88

	var prof := GameDatabase.get_fighter_profile("nastysean")
	var rim_col: Color = prof.get("accent_color", Color("#66ff9e"))
	var pbr_mats: Array[ShaderMaterial] = []
	_upgrade_materials(model_root, rim_col, 0.48, pbr_mats, true)
	attach_character_weapons(rig, "nastysean", form_id, pbr_mats)
	ensure_standard_sockets(rig)
	_apply_form_visuals(rig, "nastysean", form_id, pbr_mats)

	var primary_w: Node3D = (rig.get_meta("primary_weapon") as Node3D) if rig.has_meta("primary_weapon") else null
	var secondary_w: Node3D = (rig.get_meta("secondary_weapon") as Node3D) if rig.has_meta("secondary_weapon") else null

	var joints := {
		"body": body_p,
		"head": head_p,
		"l_arm": l_arm_p,
		"r_arm": r_arm_p,
		"l_fa": l_fa_p,
		"r_fa": r_fa_p,
		"l_leg": l_leg_p,
		"r_leg": r_leg_p,
		"l_shin": l_shin_p,
		"r_shin": r_shin_p,
		"cape": null,
		"float_r": null,
		"w_sock_r": w_sock_r,
		"w_sock_l": w_sock_l,
		"brow_l": null,
		"brow_r": null,
		"eye_l": null,
		"eye_r": null,
		"wheat": null,
		"float_halo": null,
		"primary_w": primary_w,
		"primary_w_id": str(primary_w.get_meta("weapon_id")) if primary_w and primary_w.has_meta("weapon_id") else "",
		"primary_w_base_rot": primary_w.rotation if primary_w else Vector3.ZERO,
		"primary_w_base_pos": primary_w.position if primary_w else Vector3.ZERO,
		"secondary_w": secondary_w,
		"secondary_w_id":
		str(secondary_w.get_meta("weapon_id")) if secondary_w and secondary_w.has_meta("weapon_id") else "",
		"secondary_w_base_rot": secondary_w.rotation if secondary_w else Vector3.ZERO,
		"secondary_w_base_pos": secondary_w.position if secondary_w else Vector3.ZERO,
		"base_y": 0.96,
		"base_scale": Vector3.ONE,
		"float_r_base": Vector3.ZERO,
		"brow_l_base": Vector3.ZERO,
		"brow_r_base": Vector3.ZERO,
		"eye_l_sy": 1.0,
		"eye_r_sy": 1.0,
		"blink_offset": 0.13,
		"eye_mats": [],
		"eye_base_col": Color.WHITE,
		"eye_base_energy": 1.2,
		"skel": skel,
		"sw_bones": bone_ids,
		"sw_model_root": model_root,
	}
	_cache_facial_blend_shapes(rig, joints)

	rig.set_meta("joints", joints)
	rig.set_meta("pbr_mats", pbr_mats)
	rig.set_meta("char_id", "nastysean")
	rig.set_meta("form_id", form_id)
	rig.set_meta("base_body_y", 0.96)
	CharacterRigProfile.attach_animation_tree(rig)
	_sync_streetwear_skeleton_from_proxy(joints)
	_apply_legacy_drawcall_opt(rig)
	return rig


static func _sync_streetwear_skeleton_from_proxy(j: Dictionary) -> void:
	var skel: Skeleton3D = j.get("skel") as Skeleton3D
	if skel == null or not is_instance_valid(skel):
		return
	var bm: Dictionary = j.get("sw_bones", {})
	var body_p: Node3D = j.get("body") as Node3D
	var head_p: Node3D = j.get("head") as Node3D
	var l_arm_p: Node3D = j.get("l_arm") as Node3D
	var r_arm_p: Node3D = j.get("r_arm") as Node3D
	var l_fa_p: Node3D = j.get("l_fa") as Node3D
	var r_fa_p: Node3D = j.get("r_fa") as Node3D
	var l_leg_p: Node3D = j.get("l_leg") as Node3D
	var r_leg_p: Node3D = j.get("r_leg") as Node3D
	var l_shin_p: Node3D = j.get("l_shin") as Node3D
	var r_shin_p: Node3D = j.get("r_shin") as Node3D

	var hips_id: int = int(bm.get("Hips", -1))
	if hips_id >= 0 and body_p != null:
		skel.set_bone_pose_rotation(
			hips_id,
			Quaternion.from_euler(Vector3(-body_p.rotation.x * 0.45, body_p.rotation.y, -body_p.rotation.z * 0.45))
		)
		var base_y: float = float(j.get("base_y", 0.96))
		var dy: float = body_p.position.y - base_y
		var rest_pos: Vector3 = skel.get_bone_rest(hips_id).origin
		skel.set_bone_pose_position(hips_id, rest_pos + Vector3(0.0, dy * 0.55, 0.0))

	var chest_id: int = int(bm.get("Chest", -1))
	if chest_id >= 0 and body_p != null:
		skel.set_bone_pose_rotation(
			chest_id,
			Quaternion.from_euler(
				Vector3(-body_p.rotation.x * 0.15, body_p.rotation.y * 0.25, -body_p.rotation.z * 0.25)
			)
		)

	var head_id: int = int(bm.get("Head", -1))
	if head_id >= 0 and head_p != null:
		skel.set_bone_pose_rotation(
			head_id, Quaternion.from_euler(Vector3(-head_p.rotation.x, head_p.rotation.y, -head_p.rotation.z))
		)

	# In streetwear_character.glb (+Z forward): Right is -X, Left is +X.
	# Relax arms inward from A-pose toward torso (+Z brings RightUpperArm down, -Z brings LeftUpperArm down).
	var r_arm_id: int = int(bm.get("RightUpperArm", -1))
	if r_arm_id >= 0 and r_arm_p != null:
		skel.set_bone_pose_rotation(
			r_arm_id, Quaternion.from_euler(Vector3(-r_arm_p.rotation.x, r_arm_p.rotation.y, r_arm_p.rotation.z + 0.34))
		)
	var l_arm_id: int = int(bm.get("LeftUpperArm", -1))
	if l_arm_id >= 0 and l_arm_p != null:
		skel.set_bone_pose_rotation(
			l_arm_id, Quaternion.from_euler(Vector3(-l_arm_p.rotation.x, l_arm_p.rotation.y, l_arm_p.rotation.z - 0.34))
		)

	var r_fa_id: int = int(bm.get("RightLowerArm", -1))
	if r_fa_id >= 0 and r_fa_p != null:
		skel.set_bone_pose_rotation(r_fa_id, Quaternion.from_euler(Vector3(-r_fa_p.rotation.x, 0.0, 0.0)))
	var l_fa_id: int = int(bm.get("LeftLowerArm", -1))
	if l_fa_id >= 0 and l_fa_p != null:
		skel.set_bone_pose_rotation(l_fa_id, Quaternion.from_euler(Vector3(-l_fa_p.rotation.x, 0.0, 0.0)))

	var r_leg_id: int = int(bm.get("RightUpperLeg", -1))
	if r_leg_id >= 0 and r_leg_p != null:
		skel.set_bone_pose_rotation(
			r_leg_id, Quaternion.from_euler(Vector3(-r_leg_p.rotation.x, 0.0, -r_leg_p.rotation.z))
		)
	var l_leg_id: int = int(bm.get("LeftUpperLeg", -1))
	if l_leg_id >= 0 and l_leg_p != null:
		skel.set_bone_pose_rotation(
			l_leg_id, Quaternion.from_euler(Vector3(-l_leg_p.rotation.x, 0.0, -l_leg_p.rotation.z))
		)

	var r_shin_id: int = int(bm.get("RightLowerLeg", -1))
	if r_shin_id >= 0 and r_shin_p != null:
		skel.set_bone_pose_rotation(r_shin_id, Quaternion.from_euler(Vector3(-r_shin_p.rotation.x, 0.0, 0.0)))
	var l_shin_id: int = int(bm.get("LeftLowerLeg", -1))
	if l_shin_id >= 0 and l_shin_p != null:
		skel.set_bone_pose_rotation(l_shin_id, Quaternion.from_euler(Vector3(-l_shin_p.rotation.x, 0.0, 0.0)))


static func _apply_nastysean_reference_look(rig: Node3D, joints: Dictionary) -> void:
	# Allineamento visivo alle 3 reference ufficiali (docs/references/nastysean/):
	# t-shirt bianca opaca, cargo arancio saturo, sneaker nero/arancio, occhi bianchi,
	# catena d'argento al collo (senza medaglione), bracciale destro e visiera snapback arancio.
	var mat_tee := StandardMaterial3D.new()
	mat_tee.albedo_color = Color(0.95, 0.95, 0.96, 1.0)
	mat_tee.roughness = 0.84
	mat_tee.metallic = 0.0

	var mat_cargo := StandardMaterial3D.new()
	mat_cargo.albedo_color = Color(0.94, 0.36, 0.07, 1.0)
	mat_cargo.roughness = 0.80
	mat_cargo.metallic = 0.0

	var mat_black := StandardMaterial3D.new()
	mat_black.albedo_color = Color(0.09, 0.09, 0.11, 1.0)
	mat_black.roughness = 0.72
	mat_black.metallic = 0.04

	var mat_orange_accent := StandardMaterial3D.new()
	mat_orange_accent.albedo_color = Color(0.96, 0.39, 0.07, 1.0)
	mat_orange_accent.roughness = 0.55
	mat_orange_accent.metallic = 0.0

	var mat_silver := StandardMaterial3D.new()
	mat_silver.albedo_color = Color(0.84, 0.87, 0.90, 1.0)
	mat_silver.metallic = 0.94
	mat_silver.roughness = 0.22

	var mat_white_eye := StandardMaterial3D.new()
	mat_white_eye.albedo_color = Color(0.97, 0.97, 0.99, 1.0)
	mat_white_eye.roughness = 0.35
	mat_white_eye.emission_enabled = true
	mat_white_eye.emission = Color(0.92, 0.94, 0.98, 1.0)
	mat_white_eye.emission_energy_multiplier = 0.45

	var mat_skin := StandardMaterial3D.new()
	mat_skin.albedo_color = Color(0.90, 0.72, 0.58, 1.0)
	mat_skin.roughness = 0.68
	mat_skin.metallic = 0.0

	var skin_names: Array[String] = ["HeadMesh", "Neck", "Nose", "Forearm_L", "Forearm_R", "Fist_L", "Fist_R"]
	for nm: String in skin_names:
		var smi := rig.find_child(nm, true, false) as MeshInstance3D
		if smi != null:
			smi.material_override = mat_skin

	var tee_names: Array[String] = ["Torso", "UpperArm_L", "UpperArm_R"]
	for nm: String in tee_names:
		var mi := rig.find_child(nm, true, false) as MeshInstance3D
		if mi != null:
			mi.material_override = mat_tee

	var cargo_names: Array[String] = [
		"Thigh_L", "Thigh_R", "Calf_L", "Calf_R", "Knee_L", "Knee_R", "Pocket", "Pocket_001"
	]
	for nm: String in cargo_names:
		var mi := rig.find_child(nm, true, false) as MeshInstance3D
		if mi != null:
			mi.material_override = mat_cargo

	var blk_names: Array[String] = [
		"BeanieCuff", "BeanieDome", "Belt", "BootUpper", "BootUpper_001", "BootSole", "BootSole_001"
	]
	for nm: String in blk_names:
		var mi := rig.find_child(nm, true, false) as MeshInstance3D
		if mi != null:
			mi.material_override = mat_black

	for en_nm: String in ["Eye_L", "Eye_R"]:
		var emi := rig.find_child(en_nm, true, false) as MeshInstance3D
		if emi != null:
			emi.material_override = mat_white_eye
			emi.position.y -= 0.014
			emi.position.z -= 0.008

	# Nascondi GoldChain e medaglione originali per usare la catena d'argento Cuban-link pulita
	var gold_chain := rig.find_child("GoldChain", true, false) as MeshInstance3D
	if gold_chain != null:
		gold_chain.visible = false
	var medallion := rig.find_child("V514_ChainMedallion", true, false) as Node3D
	if medallion != null:
		medallion.visible = false

	# Catena d'argento Cuban-link stratificata sul collo
	var body_p: Node3D = joints.get("body") as Node3D
	if body_p != null:
		var neck_chain := MeshInstance3D.new()
		neck_chain.name = "NastyNeckChain"
		var ntm := TorusMesh.new()
		ntm.inner_radius = 0.095
		ntm.outer_radius = 0.128
		ntm.rings = 24
		ntm.ring_segments = 10
		neck_chain.mesh = ntm
		neck_chain.material_override = mat_silver
		neck_chain.position = Vector3(0.0, 0.435, -0.048)
		neck_chain.rotation_degrees = Vector3(24.0, 0.0, 0.0)
		body_p.add_child(neck_chain)

	# Bracciale a catena d'argento sul polso destro
	var rfa_p: Node3D = joints.get("r_fa") as Node3D
	if rfa_p != null:
		var wrist := MeshInstance3D.new()
		wrist.name = "NastyWristBracelet"
		var wtm := TorusMesh.new()
		wtm.inner_radius = 0.036
		wtm.outer_radius = 0.056
		wtm.rings = 18
		wtm.ring_segments = 8
		wrist.mesh = wtm
		wrist.material_override = mat_silver
		wrist.position = Vector3(0.0, -0.225, -0.005)
		rfa_p.add_child(wrist)

	# Dettagli snapback nero/arancio girato all'indietro (visiera sul retro +Z, bottone sopra, cinturino davanti -Z)
	var head_p: Node3D = joints.get("head") as Node3D
	if head_p != null:
		var brim := MeshInstance3D.new()
		brim.name = "NastyCapBrim"
		var bbm := BoxMesh.new()
		bbm.size = Vector3(0.24, 0.018, 0.14)
		brim.mesh = bbm
		brim.material_override = mat_orange_accent
		brim.position = Vector3(0.0, 0.115, 0.165)
		brim.rotation_degrees = Vector3(-12.0, 0.0, 0.0)
		head_p.add_child(brim)

		var cap_btn := MeshInstance3D.new()
		cap_btn.name = "NastyCapButton"
		var cbm := SphereMesh.new()
		cbm.radius = 0.018
		cbm.height = 0.022
		cap_btn.mesh = cbm
		cap_btn.material_override = mat_orange_accent
		cap_btn.position = Vector3(0.0, 0.295, 0.0)
		head_p.add_child(cap_btn)

		var strap := MeshInstance3D.new()
		strap.name = "NastyCapStrap"
		var sbm := BoxMesh.new()
		sbm.size = Vector3(0.11, 0.022, 0.018)
		strap.mesh = sbm
		strap.material_override = mat_orange_accent
		strap.position = Vector3(0.0, 0.125, -0.138)
		head_p.add_child(strap)

	# Accenti lacci arancioni sulle sneaker
	for sh_nm: String in ["LeftShin", "RightShin"]:
		var sh := rig.find_child(sh_nm, true, false) as Node3D
		if sh != null:
			var laces := MeshInstance3D.new()
			laces.name = "NastyLaces_" + sh_nm
			var lbm := BoxMesh.new()
			lbm.size = Vector3(0.075, 0.045, 0.095)
			laces.mesh = lbm
			laces.material_override = mat_orange_accent
			laces.position = Vector3(0.0, -0.39, -0.068)
			laces.rotation_degrees = Vector3(22.0, 0.0, 0.0)
			sh.add_child(laces)


static func _cache_facial_blend_shapes(rig: Node3D, joints: Dictionary) -> void:
	var cached: Array[Dictionary] = []
	if rig == null:
		joints["blend_shape_targets"] = cached
		return
	for mesh_n in rig.find_children("*", "MeshInstance3D", true, false):
		var mi := mesh_n as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var bs_count: int = mi.get_blend_shape_count()
		if bs_count <= 0:
			continue
		var slots: Dictionary = {}
		for bi in range(bs_count):
			var bname: String = str(mi.mesh.get_blend_shape_name(bi)).to_lower()
			if bname == "blink" or "blink" in bname:
				slots["blink"] = bi
			elif bname == "victory" or "smile" in bname or "win" in bname:
				slots["victory"] = bi
			elif bname == "ko" or "knockout" in bname:
				slots["ko"] = bi
			elif bname == "overdrive" or "rage" in bname:
				slots["overdrive"] = bi
			elif bname == "angry" or "brow" in bname:
				slots["angry"] = bi
			elif bname == "pain" or "hit" in bname:
				slots["pain"] = bi
		if not slots.is_empty():
			cached.append({"mesh": mi, "slots": slots})
	joints["blend_shape_targets"] = cached


static func apply_facial_expression(
	rig: Node3D,
	state: String,
	time_sec: float,
	delta: float = 0.0,
	hp_ratio: float = 1.0,
	guard_ratio: float = 1.0,
	is_guard_broken: bool = false,
	block_recoil: float = 0.0
) -> Dictionary:
	if rig == null or not rig.has_meta("joints"):
		return {}
	var j: Dictionary = rig.get_meta("joints")
	var is_overdrive := state == "overdrive_pose" or state == "super_art" or state == "jankie_link"
	var is_victory := state == "victory"
	var is_ko := state == "ko"
	var is_atk := ATTACK_BROW_STATES.has(state)
	var is_hit := HIT_BROW_STATES.has(state)
	var blink_phase := fmod(time_sec + float(j.get("blink_offset", 0.0)), 3.8)
	var blink_active := (
		blink_phase > 3.66 and not is_atk and not is_overdrive and not is_ko and not is_hit and not is_guard_broken
	)
	var blink_t := clampf((blink_phase - 3.66) / 0.14, 0.0, 1.0)
	var blink_val := sin(blink_t * PI) if blink_active else 0.0

	var clamped_hp := clampf(hp_ratio, 0.0, 1.0)
	var clamped_guard := clampf(guard_ratio, 0.0, 1.0)
	var clamped_recoil := clampf(block_recoil, 0.0, 1.0)
	var low_hp_strain := clampf((0.35 - clamped_hp) / 0.35, 0.0, 1.0) if (not is_ko and not is_victory) else 0.0
	var low_guard_strain := clampf((0.45 - clamped_guard) / 0.45, 0.0, 1.0) if (not is_ko and not is_victory) else 0.0
	var guard_pain := 0.0
	var guard_angry := 0.0
	if not is_ko and not is_victory:
		if is_guard_broken:
			guard_pain = maxf(guard_pain, 0.85)
			guard_angry = maxf(guard_angry, 0.45)
		if state == "block":
			guard_pain = maxf(guard_pain, low_guard_strain * 0.55 + clamped_recoil * 0.45)
			guard_angry = maxf(guard_angry, 0.30 + low_guard_strain * 0.40 + clamped_recoil * 0.25)
		elif low_guard_strain > 0.0:
			guard_pain = maxf(guard_pain, low_guard_strain * 0.30)
			guard_angry = maxf(guard_angry, low_guard_strain * 0.25)

	var base_angry := 1.0 if (is_atk and not is_overdrive) else (0.75 if is_overdrive else 0.0)
	var base_pain := 1.0 if is_hit else 0.0
	var target_angry := (
		0.0 if (is_ko or is_victory) else clampf(maxf(base_angry, maxf(low_hp_strain * 0.35, guard_angry)), 0.0, 1.0)
	)
	var target_pain := (
		0.0 if (is_ko or is_victory) else clampf(maxf(base_pain, maxf(low_hp_strain * 0.45, guard_pain)), 0.0, 1.0)
	)
	var target_weights := {
		"angry": target_angry,
		"pain": target_pain,
		"focus": 0.85 if (state == "block" or state == "run" or is_atk) else (0.0 if is_ko else 0.25),
		"overdrive": 1.0 if is_overdrive else 0.0,
		"victory": 1.0 if is_victory else 0.0,
		"ko": 1.0 if is_ko else 0.0,
		"blink": blink_val,
	}

	var weights: Dictionary = {}
	if delta > 0.0 and j.has("facial_weights_state") and (j["facial_weights_state"] is Dictionary):
		var prev_weights: Dictionary = j["facial_weights_state"] as Dictionary
		const RISE_RATE := 48.0
		const DECAY_RATE := 10.0
		const BLINK_DECAY_RATE := 22.0
		for key_var in target_weights.keys():
			var key: String = str(key_var)
			var prev_val: float = float(prev_weights.get(key, 0.0))
			var tgt_val: float = float(target_weights[key])
			var rate: float = RISE_RATE if tgt_val >= prev_val else (BLINK_DECAY_RATE if key == "blink" else DECAY_RATE)
			var alpha: float = clampf(1.0 - exp(-rate * delta), 0.0, 1.0)
			weights[key] = lerpf(prev_val, tgt_val, alpha)
	else:
		weights = target_weights.duplicate()
	j["facial_weights_state"] = weights.duplicate()
	var base_col: Color = j.get("eye_base_col", Color("#66ff9e"))
	var base_energy: float = float(j.get("eye_base_energy", 1.2))
	var eye_state := "idle"
	var eye_col: Color = base_col
	var eye_energy := base_energy
	if is_overdrive:
		eye_state = "overdrive"
		eye_col = base_col.lerp(Color("#fff4c4"), 0.55)
		eye_energy = 4.8
	elif is_victory:
		eye_state = "victory"
		eye_col = base_col.lerp(Color("#fff2b2"), 0.28)
		eye_energy = maxf(2.2, base_energy * 1.35)
	elif is_ko:
		eye_state = "ko"
		eye_col = base_col.darkened(0.85)
		eye_energy = 0.0
	elif is_atk:
		eye_state = "attack"
		eye_energy = maxf(2.8, base_energy * 1.4)
	elif is_hit:
		eye_state = "dim"
		eye_energy = 0.15

	var eye_mats: Array = j.get("eye_mats", [])
	for em in eye_mats:
		if em is ShaderMaterial:
			(em as ShaderMaterial).set_shader_parameter("emission_color", eye_col)
			(em as ShaderMaterial).set_shader_parameter("emission_energy", eye_energy)

	var bs_targets: Array = j.get("blend_shape_targets", [])
	for entry in bs_targets:
		var mi: MeshInstance3D = entry.get("mesh") as MeshInstance3D
		if mi == null or not is_instance_valid(mi):
			continue
		var slots: Dictionary = entry.get("slots", {})
		for key: String in slots.keys():
			var idx: int = int(slots[key])
			mi.set_blend_shape_value(idx, float(weights.get(key, 0.0)))

	rig.set_meta("facial_weights", weights)
	rig.set_meta("eye_emissive_state", eye_state)
	rig.set_meta("eye_emissive_energy", eye_energy)
	return weights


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


static func apply_slot_identity_visuals(rig: Node3D, slot: int, is_mirror: bool) -> void:
	if rig == null:
		return
	var clean_slot: int = clampi(slot, 1, 2)
	rig.set_meta("player_slot", clean_slot)
	rig.set_meta("is_mirror_match", is_mirror)

	const P1_COOL_RIM := Color("#5bb4ff")
	const P2_WARM_RIM := Color("#ff6b57")
	const P2_MIRROR_RIM := Color("#ff3b3b")

	if rig.has_meta("pbr_mats"):
		var mats: Array = rig.get_meta("pbr_mats")
		for m in mats:
			if not (m is ShaderMaterial):
				continue
			var sm: ShaderMaterial = m as ShaderMaterial
			if not sm.has_meta("base_rim_color"):
				var cur_rc: Variant = sm.get_shader_parameter("rim_color")
				sm.set_meta("base_rim_color", cur_rc if cur_rc is Color else Color("#88ccff"))
			if not sm.has_meta("base_rim_strength"):
				var cur_rs: Variant = sm.get_shader_parameter("rim_strength")
				sm.set_meta("base_rim_strength", float(cur_rs) if (cur_rs is float or cur_rs is int) else 0.48)
			var base_rc: Color = sm.get_meta("base_rim_color") as Color
			var base_rs: float = float(sm.get_meta("base_rim_strength"))

			var has_albedo_param: bool = not bool(sm.get_meta("is_fresnel_rim", false))
			if has_albedo_param and not sm.has_meta("base_albedo_color"):
				var cur_alb: Variant = sm.get_shader_parameter("albedo_color")
				if cur_alb is Color:
					sm.set_meta("base_albedo_color", cur_alb)

			if clean_slot == 1:
				var cool_blend: float = 0.55 if is_mirror else 0.35
				sm.set_shader_parameter("rim_color", base_rc.lerp(P1_COOL_RIM, cool_blend))
				sm.set_shader_parameter("rim_strength", maxf(base_rs, 0.50))
				if sm.has_meta("base_albedo_color"):
					sm.set_shader_parameter("albedo_color", sm.get_meta("base_albedo_color"))
			else:
				if is_mirror:
					sm.set_shader_parameter("rim_color", P2_MIRROR_RIM)
					sm.set_shader_parameter("rim_strength", maxf(base_rs, 0.68))
					if sm.has_meta("base_albedo_color"):
						var base_alb: Color = sm.get_meta("base_albedo_color") as Color
						var swapped := Color(
							clampf(base_alb.r * 1.18 + 0.14, 0.0, 1.0),
							clampf(base_alb.g * 0.76, 0.0, 1.0),
							clampf(base_alb.b * 0.72, 0.0, 1.0),
							base_alb.a
						)
						sm.set_shader_parameter("albedo_color", swapped)
				else:
					sm.set_shader_parameter("rim_color", base_rc.lerp(P2_WARM_RIM, 0.28))
					sm.set_shader_parameter("rim_strength", maxf(base_rs, 0.50))
					if sm.has_meta("base_albedo_color"):
						sm.set_shader_parameter("albedo_color", sm.get_meta("base_albedo_color"))

	# Also apply reversible albedo tint to BaseMaterial3D surfaces (studio_3d and streetwear rigs)
	var meshes: Array[Node] = rig.find_children("*", "MeshInstance3D", true, false)
	for node: Node in meshes:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		for s: int in range(mi.mesh.get_surface_count()):
			var surf_mat: Material = mi.get_active_material(s)
			if not (surf_mat is BaseMaterial3D):
				continue
			var bm: BaseMaterial3D = surf_mat as BaseMaterial3D
			if not bm.has_meta("base_albedo_color"):
				bm.set_meta("base_albedo_color", bm.albedo_color)
			var orig_col: Color = bm.get_meta("base_albedo_color") as Color
			if clean_slot == 2 and is_mirror:
				if bm.albedo_texture != null:
					bm.albedo_color = Color(
						clampf(orig_col.r * 1.05, 0.0, 1.0),
						clampf(orig_col.g * 0.74, 0.0, 1.0),
						clampf(orig_col.b * 0.68, 0.0, 1.0),
						orig_col.a
					)
				else:
					bm.albedo_color = Color(
						clampf(orig_col.r * 1.18 + 0.14, 0.0, 1.0),
						clampf(orig_col.g * 0.76, 0.0, 1.0),
						clampf(orig_col.b * 0.72, 0.0, 1.0),
						orig_col.a
					)
			else:
				bm.albedo_color = orig_col


static func _attack_phase(p: float, startup_or_ratios: Variant = 0.28, active_end_ratio: float = 0.62) -> Vector2:
	var t := clampf(p, 0.0, 1.0)
	if startup_or_ratios is Vector2:
		var phase_ratios: Vector2 = startup_or_ratios
		if phase_ratios.x > 0.0 and phase_ratios.y > phase_ratios.x:
			var start_r := clampf(phase_ratios.x, 0.02, 0.90)
			var active_end_r := clampf(phase_ratios.y, start_r + 0.02, 0.98)
			var wind_peak := maxf(0.01, start_r * 0.65)
			if t < wind_peak:
				var u := t / wind_peak
				return Vector2(sin(u * PI * 0.5), 0.0)  # wind-up 0..1
			if t < start_r:
				var u := (t - wind_peak) / maxf(0.005, start_r - wind_peak)
				var e := 1.0 - pow(1.0 - u, 3.0)
				return Vector2(1.0 - e, e)  # fast strike snap reaching peak at startup_frames
			if t < active_end_r:
				return Vector2(0.0, 1.0)  # impact hold across active_frames
			var u := clampf((t - active_end_r) / maxf(0.02, 1.0 - active_end_r), 0.0, 1.0)
			return Vector2(0.0, 1.0 - u * u)  # smooth recovery across recovery_frames
		startup_or_ratios = 0.28
	var s_ratio := clampf(float(startup_or_ratios), 0.05, 0.85)
	var ae_ratio := clampf(active_end_ratio, s_ratio + 0.05, 0.96)
	var active_span := ae_ratio - s_ratio
	var snap_span := clampf(active_span * (0.16 / 0.34), 0.02, active_span * 0.75)
	var snap_end := s_ratio + snap_span
	if t < s_ratio:
		var u := t / s_ratio
		return Vector2(sin(u * PI * 0.5), 0.0)  # wind-up 0..1
	if t < snap_end:
		var u := (t - s_ratio) / maxf(0.01, snap_span)
		var e := 1.0 - pow(1.0 - u, 3.0)
		return Vector2(1.0 - e, e)  # fast strike snap
	if t < ae_ratio:
		return Vector2(0.0, 1.0)  # impact follow-through
	var u := (t - ae_ratio) / maxf(0.01, 1.0 - ae_ratio)
	return Vector2(0.0, 1.0 - u * u)  # smooth recovery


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


static func _animate_studio_rig_extras(
	rig: Node3D,
	j: Dictionary,
	state: String,
	time_sec: float,
	idle_style: String,
	move_progress: float,
	delta: float,
	startup_ratio: float = 0.28,
	active_end_ratio: float = 0.62,
	anim_meta: Dictionary = {}
) -> void:
	var float_r: Node3D = j.get("float_r")
	if float_r:
		var fb: Vector3 = j.get("float_r_base", Vector3(0.48, 0.28, -0.24))
		float_r.position = fb + Vector3(0.0, sin(time_sec * 3.1) * 0.075, cos(time_sec * 2.0) * 0.03)
		float_r.rotation.y = sin(time_sec * 1.4) * 0.22
	var float_halo: Node3D = j.get("float_halo")
	if float_halo:
		float_halo.rotation.y = time_sec * (2.6 if state == "run" else 1.4)
		var hscale := 1.0 + sin(time_sec * 3.8) * 0.08 + (0.14 if state == "run" or state == "dash_step" else 0.0)
		float_halo.scale = Vector3(hscale, 1.0, hscale)
		float_halo.position.y = 0.08 + sin(time_sec * 2.8) * 0.03
	var is_floater: bool = str(rig.get_meta("char_id", "")) == "manuelito"
	var body: Node3D = j.get("body")
	if is_floater and body != null:
		var base_y := float(j.get("base_y", 0.0))
		var hover := sin(time_sec * 4.2) * 0.06
		var target_y := (
			base_y
			+ (
				0.30 + hover
				if state == "run" or state == "dash_step"
				else (0.0 if state == "ko" or state == "grounded" else 0.24 + hover * 0.5)
			)
		)
		if delta <= 0.0:
			body.position.y = target_y
		else:
			body.position.y = lerpf(body.position.y, target_y, clampf(delta * 16.0, 0.0, 1.0))
	var p := clampf(move_progress, 0.0, 1.0)
	var phase_ratios_v: Variant = (
		anim_meta.get("phase_ratios", Vector2(-1.0, -1.0)) if anim_meta is Dictionary else Vector2(-1.0, -1.0)
	)
	var phase_ratios: Vector2 = phase_ratios_v if phase_ratios_v is Vector2 else Vector2(-1.0, -1.0)
	var ph := (
		_attack_phase(p, phase_ratios)
		if (phase_ratios.x > 0.0 and phase_ratios.y > phase_ratios.x)
		else _attack_phase(p, startup_ratio, active_end_ratio)
	)
	_animate_dynamic_weapons(j, state, time_sec, idle_style, p, ph.x, ph.y, delta)
	# Drive AnimationTree deterministically when delta <= 0 (immediate pose snapshot) or outside scene tree
	var tree: AnimationTree = rig.get_meta("anim_tree") as AnimationTree if rig.has_meta("anim_tree") else null
	if tree != null and is_instance_valid(tree) and tree.active:
		if delta <= 0.0:
			tree.advance(0.30)
			var anim_skel: Skeleton3D = rig.find_child("GeneralSkeleton", true, false) as Skeleton3D
			if anim_skel != null:
				anim_skel.force_update_all_bone_transforms()
				for ch in anim_skel.get_children():
					if ch is BoneAttachment3D:
						(ch as BoneAttachment3D).on_skeleton_update()
		elif not rig.is_inside_tree():
			tree.advance(delta)


static func animate_rig(
	rig: Node3D,
	state: String,
	time_sec: float,
	idle_style: String = "boxer",
	move_progress: float = 0.5,
	delta: float = 0.016,
	stride_phase: float = -1.0,
	hp_ratio_or_meta: Variant = 1.0,
	guard_ratio: float = 1.0,
	is_guard_broken: bool = false,
	startup_ratio: float = 0.28,
	active_end_ratio: float = 0.62,
	block_recoil: float = 0.0,
	hit_intensity: float = 1.0,
	hit_airborne: bool = false,
	anim_meta: Dictionary = {}
) -> void:
	if rig == null or not rig.has_meta("joints"):
		return
	var j: Dictionary = rig.get_meta("joints")
	var hp_ratio: float = 1.0
	var meta: Dictionary = anim_meta
	if hp_ratio_or_meta is Dictionary:
		meta = hp_ratio_or_meta
	else:
		hp_ratio = float(hp_ratio_or_meta)
	CharacterRigProfile.travel_state(rig, state)
	apply_facial_expression(rig, state, time_sec, delta, hp_ratio, guard_ratio, is_guard_broken, block_recoil)
	if bool(rig.get_meta("animation_driven_skeleton", false)):
		_animate_studio_rig_extras(
			rig, j, state, time_sec, idle_style, move_progress, delta, startup_ratio, active_end_ratio, meta
		)
		return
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
	var phase_ratios_v: Variant = meta.get("phase_ratios", Vector2(-1.0, -1.0))
	var phase_ratios: Vector2 = phase_ratios_v if phase_ratios_v is Vector2 else Vector2(-1.0, -1.0)
	var ph := (
		_attack_phase(p, phase_ratios)
		if (phase_ratios.x > 0.0 and phase_ratios.y > phase_ratios.x)
		else _attack_phase(p, startup_ratio, active_end_ratio)
	)
	var wind := ph.x
	var hit := ph.y

	var has_explicit_phase: bool = stride_phase >= 0.0
	var meta_phase: float = (
		float(rig.get_meta("stride_phase", -1.0)) if (not has_explicit_phase and rig.has_meta("stride_phase")) else -1.0
	)
	var use_stride_phase: bool = has_explicit_phase or meta_phase >= 0.0
	var active_stride_phase: float = stride_phase if has_explicit_phase else meta_phase

	var is_floater: bool = str(rig.get_meta("char_id", "")) == "manuelito"
	var is_locomotion: bool = state == "run" or state == "walk_back" or state == "strafe_l" or state == "strafe_r"
	var float_halo: Node3D = j.get("float_halo")
	if float_halo:
		float_halo.rotation.y = time_sec * (2.6 if is_locomotion else 1.4)
		var hscale := 1.0 + sin(time_sec * 3.8) * 0.08 + (0.14 if is_locomotion or state == "dash_step" else 0.0)
		float_halo.scale = Vector3(hscale, 1.0, hscale)
		float_halo.position.y = 0.08 + sin(time_sec * 2.8) * 0.03

	match state:
		"run":
			var run_phase: float = active_stride_phase if use_stride_phase else time_sec * 11.5
			rig.set_meta("last_stride_phase", run_phase)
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
				var phase := run_phase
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
			var wb_phase: float = active_stride_phase if use_stride_phase else time_sec * 8.5
			rig.set_meta("last_stride_phase", wb_phase)
			var swb := sin(wb_phase)
			if is_floater:
				t_by = base_y + 0.24 + sin(time_sec * 3.6) * 0.07
				t_body = Vector3(0.12, swb * 0.1, 0.0)
				t_ll = Vector3(0.16, 0.0, -0.05)
				t_rl = Vector3(-0.18, 0.0, 0.05)
				t_ls = Vector3(-0.32, 0.0, 0.0)
				t_rs = Vector3(-0.44, 0.0, 0.0)
				t_la = Vector3(0.84, -0.16, -0.22)
				t_ra = Vector3(0.76, 0.16, 0.22)
				t_lfa = Vector3(1.02, 0.0, 0.0)
				t_rfa = Vector3(0.96, 0.0, 0.0)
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
				t_lfa = Vector3(1.18, 0.0, 0.0)
				t_rfa = Vector3(1.12, 0.0, 0.0)
				t_cape = Vector3(-0.05, 0.0, 0.0)
		"strafe_l", "strafe_r":
			var dir_sign: float = -1.0 if state == "strafe_l" else 1.0
			var st_phase: float = active_stride_phase if use_stride_phase else time_sec * 9.5
			rig.set_meta("last_stride_phase", st_phase)
			var sst := sin(st_phase)
			var cst := cos(st_phase)
			if is_floater:
				var hover := sin(time_sec * 4.0)
				t_by = base_y + 0.28 + hover * 0.075
				t_body = Vector3(-0.14, dir_sign * 0.18, -dir_sign * 0.20)
				t_head = Vector3(0.12, -dir_sign * 0.14, dir_sign * 0.10)
				t_ll = Vector3(-0.18 + hover * 0.06, 0.0, -0.08 - dir_sign * 0.08)
				t_rl = Vector3(-0.32 - hover * 0.06, 0.0, 0.08 - dir_sign * 0.08)
				t_ls = Vector3(-0.36 - maxf(0.0, hover) * 0.10, 0.0, 0.0)
				t_rs = Vector3(-0.48 - maxf(0.0, -hover) * 0.10, 0.0, 0.0)
				t_la = Vector3(0.56 + hover * 0.08, -0.18, -0.32)
				t_ra = Vector3(0.62 - hover * 0.08, 0.18, 0.32)
				t_lfa = Vector3(0.78, 0.0, 0.0)
				t_rfa = Vector3(0.84, 0.0, 0.0)
				t_cape = Vector3(-0.56 - absf(hover) * 0.14, -dir_sign * 0.26, dir_sign * 0.18)
			else:
				t_by = base_y - 0.04 + absf(cst) * 0.04
				t_body = Vector3(-0.10, dir_sign * 0.16 + sst * 0.08, -dir_sign * 0.12)
				t_head = Vector3(0.08, -t_body.y * 0.7, -t_body.z * 0.6)
				t_ll = Vector3(0.16 + sst * 0.28, 0.0, -0.16 - maxf(0.0, -dir_sign * sst) * 0.24)
				t_rl = Vector3(0.16 - sst * 0.28, 0.0, 0.16 + maxf(0.0, dir_sign * sst) * 0.24)
				t_ls = Vector3(-0.22 - maxf(0.0, sst) * 0.42, 0.0, 0.0)
				t_rs = Vector3(-0.22 - maxf(0.0, -sst) * 0.42, 0.0, 0.0)
				t_la = Vector3(0.72 - sst * 0.16, -0.16, -0.18 - dir_sign * 0.06)
				t_ra = Vector3(0.68 + sst * 0.16, 0.16, 0.18 - dir_sign * 0.06)
				t_lfa = Vector3(1.12 + maxf(0.0, -sst) * 0.16, 0.0, 0.0)
				t_rfa = Vector3(1.08 + maxf(0.0, sst) * 0.16, 0.0, 0.0)
				t_cape = Vector3(-0.26 - absf(sst) * 0.10, -dir_sign * 0.22, dir_sign * 0.14)
		"dash_step":
			t_by = (base_y + 0.26) if is_floater else (base_y - 0.10)
			t_body = Vector3(-0.46 if is_floater else -0.42, 0.0, 0.0)
			t_head = Vector3(0.32, 0.0, 0.0)
			t_la = Vector3(-0.78, 0.0, -0.28)
			t_ra = Vector3(-0.78, 0.0, 0.28)
			t_lfa = Vector3(0.32, 0.0, 0.0)
			t_rfa = Vector3(0.32, 0.0, 0.0)
			t_ll = Vector3(-0.35 if is_floater else 0.62, 0.0, 0.0)
			t_ls = Vector3(-0.52 if is_floater else -0.72, 0.0, 0.0)
			t_rl = Vector3(-0.68, 0.0, 0.0)
			t_rs = Vector3(-0.34, 0.0, 0.0)
			t_cape = Vector3(-0.92 if is_floater else -0.82, 0.0, 0.0)
		"jump":
			t_by = base_y + (0.28 if is_floater else 0.08)
			t_body = Vector3(-0.12, 0.0, 0.0)
			t_head = Vector3(-0.10, 0.0, 0.0)
			t_la = Vector3(0.75, 0.0, -0.26)
			t_ra = Vector3(0.75, 0.0, 0.26)
			t_lfa = Vector3(0.75, 0.0, 0.0)
			t_rfa = Vector3(0.75, 0.0, 0.0)
			t_ll = Vector3(0.22 if is_floater else 0.55, 0.0, 0.0)
			t_ls = Vector3(-0.55 if is_floater else -1.05, 0.0, 0.0)
			t_rl = Vector3(0.25, 0.0, 0.0)
			t_rs = Vector3(-0.65, 0.0, 0.0)
			t_cape = Vector3(-0.55, 0.0, 0.0)
		"block":
			var recoil := clampf(maxf(block_recoil, float(meta.get("guard_recoil", 0.0))), 0.0, 1.0)
			var b_side := clampf(float(meta.get("hit_side", 0.0)), -1.0, 1.0)
			t_by = ((base_y + 0.20) if is_floater else (base_y - 0.08)) - recoil * 0.05
			t_body = Vector3(-0.08 + recoil * 0.26, b_side * recoil * 0.16, b_side * recoil * 0.06)
			t_head = Vector3(recoil * 0.14, b_side * recoil * 0.10, 0.0)
			t_la = Vector3(1.25 - recoil * 0.28, -0.28 - recoil * 0.14, -0.18 - recoil * 0.16)
			t_ra = Vector3(1.25 - recoil * 0.28, 0.28 + recoil * 0.14, 0.18 + recoil * 0.16)
			t_lfa = Vector3(1.35 + recoil * 0.24, 0.0, 0.0)
			t_rfa = Vector3(1.35 + recoil * 0.24, 0.0, 0.0)
			t_ll = Vector3(0.22 + recoil * 0.08, 0.0, 0.0)
			t_ls = Vector3(-0.35 - recoil * 0.14, 0.0, 0.0)
			t_rl = Vector3(-0.18 - recoil * 0.08, 0.0, 0.0)
			t_rs = Vector3(-0.35 - recoil * 0.14, 0.0, 0.0)
			t_cape = Vector3(-0.18 - recoil * 0.18, 0.0, 0.0)
		"jab_l":
			t_by = base_y - hit * 0.05
			t_body = Vector3(-0.06 - hit * 0.10, wind * 0.28 - hit * 0.38, 0.0)
			t_head = Vector3(0.06 * hit, -t_body.y * 0.55, 0.0)
			t_la = Vector3(0.45 - wind * 0.25 + hit * 1.15, 0.0, -0.10)
			t_lfa = Vector3(lerpf(0.95, 0.08, hit), 0.0, 0.0)
			t_ra = Vector3(0.68, 0.12, 0.16)
			t_rfa = Vector3(1.18, 0.0, 0.0)
			t_ll = Vector3(0.20, 0.0, 0.0)
			t_ls = Vector3(-0.26, 0.0, 0.0)
			t_rl = Vector3(-0.18, 0.0, 0.0)
			t_rs = Vector3(-0.22, 0.0, 0.0)
		"jab_r", "palm_r", "attack":
			t_by = base_y - hit * 0.05
			t_body = Vector3(-0.06 - hit * 0.10, -wind * 0.28 + hit * 0.40, 0.0)
			t_head = Vector3(0.06 * hit, -t_body.y * 0.55, 0.0)
			t_ra = Vector3(0.45 - wind * 0.25 + hit * 1.18, 0.0, 0.10)
			t_rfa = Vector3(lerpf(0.95, 0.08, hit), 0.0, 0.0)
			t_la = Vector3(0.68, -0.12, -0.16)
			t_lfa = Vector3(1.18, 0.0, 0.0)
			t_ll = Vector3(0.18, 0.0, 0.0)
			t_ls = Vector3(-0.24, 0.0, 0.0)
			t_rl = Vector3(-0.20, 0.0, 0.0)
			t_rs = Vector3(-0.24, 0.0, 0.0)
		"hook_l", "elbow_l":
			t_body = Vector3(-0.14 * hit, wind * 0.46 - hit * 0.62, -0.06 * hit)
			t_la = Vector3(0.95 + hit * 0.42, -wind * 0.42 + hit * 0.48, -0.45)
			t_lfa = Vector3(1.15, 0.0, 0.0)
			t_ra = Vector3(0.62, 0.14, 0.18)
			t_rfa = Vector3(1.12, 0.0, 0.0)
			t_ls = Vector3(-0.28, 0.0, 0.0)
			t_rs = Vector3(-0.22, 0.0, 0.0)
		"hook_r":
			t_body = Vector3(-0.14 * hit, -wind * 0.46 + hit * 0.62, 0.06 * hit)
			t_ra = Vector3(0.95 + hit * 0.42, wind * 0.42 - hit * 0.48, 0.45)
			t_rfa = Vector3(1.15, 0.0, 0.0)
			t_la = Vector3(0.62, -0.14, -0.18)
			t_lfa = Vector3(1.12, 0.0, 0.0)
			t_ls = Vector3(-0.22, 0.0, 0.0)
			t_rs = Vector3(-0.28, 0.0, 0.0)
		"uppercut", "sans_bone_upper":
			t_by = base_y - wind * 0.14 + hit * 0.24
			t_body = Vector3(wind * 0.10 - hit * 0.24, -wind * 0.32 + hit * 0.48, 0.0)
			t_ra = Vector3(0.25 - wind * 0.45 + hit * 2.15, 0.0, 0.16)
			t_rfa = Vector3(lerpf(1.20, 0.48, hit), 0.0, 0.0)
			t_la = Vector3(0.35 - hit * 0.35, 0.0, -0.22)
			t_lfa = Vector3(0.95, 0.0, 0.0)
			t_rl = Vector3(hit * 0.72, 0.0, 0.0)
			t_rs = Vector3(-0.35 - hit * 0.72, 0.0, 0.0)
			t_ll = Vector3(-hit * 0.25, 0.0, 0.0)
			t_ls = Vector3(-0.20, 0.0, 0.0)
		"sans_shoulder_ram":
			t_by = base_y - 0.17
			t_body = Vector3(-0.42, -0.68 * hit + 0.30 * (1.0 - p), -0.18)
			t_head = Vector3(0.28, 0.46 * hit, 0.0)
			t_ra = Vector3(1.18, 0.52, 0.42)
			t_rfa = Vector3(1.48, 0.0, 0.0)
			t_la = Vector3(-0.42, -0.18, -0.34)
			t_lfa = Vector3(0.75, 0.0, 0.0)
			t_ll = Vector3(0.62, 0.0, -0.1)
			t_ls = Vector3(-0.56, 0.0, 0.0)
			t_rl = Vector3(-0.58, 0.0, 0.1)
			t_rs = Vector3(-0.32, 0.0, 0.0)
		"sans_quake_slam":
			# Schianto sismico pesante a terra (nessuna capriola in avanti)
			var wind_up := clampf(p / 0.36, 0.0, 1.0)
			var slam_t := clampf((p - 0.34) / 0.22, 0.0, 1.0)
			var slam_e := slam_t * slam_t * (3.0 - 2.0 * slam_t)
			var rec := clampf((p - 0.68) / 0.32, 0.0, 1.0)
			var down := slam_e * (1.0 - rec)
			t_by = base_y + 0.04 * (wind_up * (1.0 - slam_e)) - 0.14 * down
			t_body = Vector3(lerpf(0.14 * wind_up, -0.32, down), -0.06 * sin(p * PI), 0.0)
			t_head = Vector3(lerpf(-0.12 * wind_up, 0.22, down), 0.0, 0.0)
			t_ra = Vector3(lerpf(2.12 * wind_up + 0.65 * (1.0 - wind_up), 0.88, down), 0.12, 0.34)
			t_la = Vector3(lerpf(2.12 * wind_up + 0.65 * (1.0 - wind_up), 0.88, down), -0.12, -0.34)
			t_rfa = Vector3(lerpf(0.58, 0.24, down), 0.0, 0.0)
			t_lfa = Vector3(lerpf(0.58, 0.24, down), 0.0, 0.0)
			t_ll = Vector3(lerpf(0.24, 0.42, down), 0.0, -0.18)
			t_ls = Vector3(lerpf(-0.22, -0.58, down), 0.0, 0.0)
			t_rl = Vector3(lerpf(-0.20, -0.32, down), 0.0, 0.18)
			t_rs = Vector3(lerpf(-0.22, -0.54, down), 0.0, 0.0)
		"kick_low", "kick_l", "sweep_low":
			t_body = Vector3(hit * 0.20, -hit * 0.34, hit * 0.12)
			t_ll = Vector3(-wind * 0.32 + hit * 1.15, 0.0, 0.0)
			t_ls = Vector3(-0.68 * wind - 0.12, 0.0, 0.0)
			t_rl = Vector3(-hit * 0.20, 0.0, 0.0)
			t_rs = Vector3(-0.18, 0.0, 0.0)
			t_la = Vector3(-hit * 0.35, 0.0, -0.28)
			t_ra = Vector3(0.60, 0.0, 0.22)
			t_lfa = Vector3(0.85, 0.0, 0.0)
			t_rfa = Vector3(0.92, 0.0, 0.0)
		"kick_high", "kick_r":
			t_by = base_y + hit * 0.10
			t_body = Vector3(hit * 0.28, hit * 0.38, -hit * 0.18)
			t_head = Vector3(-0.12 * hit, -hit * 0.25, hit * 0.10)
			t_rl = Vector3(-wind * 0.35 + hit * 1.62, 0.0, 0.0)
			t_rs = Vector3(-0.75 * wind - 0.08, 0.0, 0.0)
			t_ll = Vector3(-hit * 0.22, 0.0, 0.0)
			t_ls = Vector3(-0.16, 0.0, 0.0)
			t_ra = Vector3(-hit * 0.38, 0.0, 0.28)
			t_la = Vector3(0.62, 0.0, -0.22)
			t_lfa = Vector3(0.85, 0.0, 0.0)
			t_rfa = Vector3(0.82, 0.0, 0.0)
		"spin_kick":
			t_by = base_y + sin(p * PI) * 0.22
			t_body = Vector3(0.18, p * TAU, -0.32 * sin(p * PI))
			t_rl = Vector3(0.45 + hit * 1.15, 0.0, 0.0)
			t_rs = Vector3(-0.15, 0.0, 0.0)
			t_ll = Vector3(0.32, 0.0, 0.0)
			t_ls = Vector3(-0.85, 0.0, 0.0)
			t_la = Vector3(0.48, 0.0, -0.45)
			t_ra = Vector3(0.48, 0.0, 0.45)
			t_lfa = Vector3(0.65, 0.0, 0.0)
			t_rfa = Vector3(0.65, 0.0, 0.0)
			t_cape = Vector3(-0.62, 0.0, 0.0)
		"dash_knee":
			t_by = base_y + hit * 0.16
			t_body = Vector3(-0.32, hit * 0.14, 0.0)
			t_rl = Vector3(0.45 + hit * 1.05, 0.0, 0.0)
			t_rs = Vector3(-1.45, 0.0, 0.0)
			t_ll = Vector3(-0.35 * hit, 0.0, 0.0)
			t_ls = Vector3(-0.32, 0.0, 0.0)
			t_la = Vector3(-0.48, 0.0, -0.22)
			t_ra = Vector3(-0.48, 0.0, 0.22)
			t_lfa = Vector3(0.65, 0.0, 0.0)
			t_rfa = Vector3(0.65, 0.0, 0.0)
			t_cape = Vector3(-0.58, 0.0, 0.0)
		"slash_h", "iaido_draw":
			t_body = Vector3(-0.18 * hit, -wind * 0.62 + hit * 0.78, 0.0)
			t_ra = Vector3(1.02 + hit * 0.50, wind * 0.76 - hit * 0.72, 0.34)
			t_rfa = Vector3(0.24 + wind * 0.36, 0.0, 0.0)
			t_la = Vector3(-0.24 if state == "iaido_draw" else 0.72, -0.34, -0.20)
			t_lfa = Vector3(0.58, 0.0, 0.0)
			t_ll = Vector3(0.24, 0.0, 0.0)
			t_ls = Vector3(-0.28, 0.0, 0.0)
			t_cape = Vector3(-0.44, 0.0, 0.0)
		"dash_slash":
			t_by = base_y - 0.10
			t_body = Vector3(-0.30, -wind * 0.30 + hit * 0.48, 0.0)
			t_head = Vector3(0.20, -t_body.y * 0.5, 0.0)
			t_ra = Vector3(1.45, wind * 0.42 - hit * 0.26, 0.18)
			t_rfa = Vector3(0.12, 0.0, 0.0)
			t_la = Vector3(0.95, -0.46, -0.14)
			t_lfa = Vector3(0.52, 0.0, 0.0)
			t_ll = Vector3(0.56, 0.0, 0.0)
			t_ls = Vector3(-0.58, 0.0, 0.0)
			t_rl = Vector3(-0.48, 0.0, 0.0)
			t_rs = Vector3(-0.30, 0.0, 0.0)
			t_cape = Vector3(-0.72, 0.0, 0.0)
		"slash_v", "chainsaw_rip":
			var arc := lerpf(2.15, 0.72, clampf(p * 1.45, 0.0, 1.0))
			t_by = base_y - 0.06 * hit
			t_body = Vector3(0.14 - 0.46 * p, -wind * 0.22 + hit * 0.34, 0.0)
			t_ra = Vector3(arc, 0.08 * wind - 0.16 * hit, -0.06)
			t_rfa = Vector3(0.24 + 0.16 * wind, 0.0, 0.0)
			t_la = Vector3(lerpf(1.42, 0.74, clampf(p * 1.35, 0.0, 1.0)), -0.42, -0.12)
			t_lfa = Vector3(0.62, 0.0, 0.0)
			t_ls = Vector3(-0.28, 0.0, 0.0)
			t_rs = Vector3(-0.24, 0.0, 0.0)
		"spin_slash", "scythe_reap":
			t_body = Vector3(-0.20, p * TAU, 0.0)
			t_ra = Vector3(1.38, -0.45, 0.36)
			t_rfa = Vector3(0.22, 0.0, 0.0)
			t_la = Vector3(0.88, 0.35, -0.30)
			t_lfa = Vector3(0.55, 0.0, 0.0)
			t_ls = Vector3(-0.32, 0.0, 0.0)
			t_rs = Vector3(-0.32, 0.0, 0.0)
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
			t_ll = Vector3(0.44 * swing_curve + 0.16, 0.0, -0.1)
			t_ls = Vector3(-0.62 * swing_curve - 0.18, 0.0, 0.0)
			t_rl = Vector3(-0.34 * swing_curve - 0.12, 0.0, 0.1)
			t_rs = Vector3(-0.38 * swing_curve - 0.12, 0.0, 0.0)
		"ground_pound":
			t_by = base_y + wind * 0.14 - hit * 0.26
			t_body = Vector3(wind * 0.18 - hit * 0.56, 0.0, 0.0)
			t_la = Vector3(wind * 2.35 + hit * 1.25, 0.0, -0.18)
			t_ra = Vector3(wind * 2.35 + hit * 1.25, 0.0, 0.18)
			t_lfa = Vector3(0.38, 0.0, 0.0)
			t_rfa = Vector3(0.38, 0.0, 0.0)
			t_ll = Vector3(hit * 0.78, 0.0, 0.0)
			t_ls = Vector3(-hit * 1.18 - 0.12, 0.0, 0.0)
			t_rl = Vector3(hit * 0.78, 0.0, 0.0)
			t_rs = Vector3(-hit * 1.18 - 0.12, 0.0, 0.0)
			t_cape = Vector3(-0.48, 0.0, 0.0)
		"gun_shot", "gun_blast", "gun_spin":
			var recoil := maxf(0.0, sin(clampf((p - 0.22) * 2.4, 0.0, 1.0) * PI))
			t_body = Vector3(0.04 * recoil, 0.32 + (p * TAU if state == "gun_spin" else 0.0), 0.0)
			t_head = Vector3(-0.04 * recoil, -0.24, 0.0)
			t_ra = Vector3(1.54 + 0.16 * recoil, 0.04, 0.0)
			t_rfa = Vector3(0.04 + 0.10 * recoil, 0.0, 0.0)
			t_la = Vector3(0.74, -0.26, -0.22)
			t_lfa = Vector3(0.98, 0.0, 0.0)
			t_ll = Vector3(0.22, 0.0, -0.06)
			t_ls = Vector3(-0.24, 0.0, 0.0)
			t_rl = Vector3(-0.24, 0.0, 0.06)
			t_rs = Vector3(-0.18, 0.0, 0.0)
		"gun_rail_beam":
			# Stance tattica a due mani stabile per il Cannone Rail al Plasma
			var rail_rec := maxf(0.0, sin(clampf((p - 0.32) * 2.2, 0.0, 1.0) * PI))
			t_by = base_y - 0.08
			t_body = Vector3(-0.04 + rail_rec * 0.06, 0.44, 0.0)
			t_head = Vector3(0.0, -0.34, 0.0)
			t_ra = Vector3(1.56 + rail_rec * 0.10, 0.04, 0.0)
			t_rfa = Vector3(0.04 + rail_rec * 0.06, 0.0, 0.0)
			t_la = Vector3(1.32, -0.44, -0.14)
			t_lfa = Vector3(0.72, 0.0, 0.0)
			t_ll = Vector3(0.28, 0.0, -0.08)
			t_ls = Vector3(-0.34, 0.0, 0.0)
			t_rl = Vector3(-0.30, 0.0, 0.08)
			t_rs = Vector3(-0.24, 0.0, 0.0)
		"gun_backflip":
			t_by = base_y + sin(p * PI) * 0.36
			t_body = Vector3(p * TAU * 0.5, 0.25, 0.0)
			t_ra = Vector3(1.52, 0.0, 0.08)
			t_rfa = Vector3(0.08, 0.0, 0.0)
			t_la = Vector3(1.18, 0.0, -0.22)
			t_lfa = Vector3(0.28, 0.0, 0.0)
			t_ll = Vector3(0.65, 0.0, 0.0)
			t_ls = Vector3(-1.10, 0.0, 0.0)
			t_rl = Vector3(0.32, 0.0, 0.0)
			t_rs = Vector3(-0.82, 0.0, 0.0)
		"occult_palm_slash":
			# Levitazione costante: gesto rituale di taglio destro guidando il grimorio
			var swp := clampf((p - 0.10) / 0.55, 0.0, 1.0)
			var cs := swp * swp * (3.0 - 2.0 * swp)
			t_by = base_y + 0.26 + sin(time_sec * 4.0) * 0.025
			t_body = Vector3(-0.18, lerpf(-0.56, 0.62, cs), -0.05)
			t_head = Vector3(0.10, lerpf(0.28, -0.32, cs), 0.0)
			t_ra = Vector3(lerpf(1.26, 1.58, cs), lerpf(-0.68, 0.82, cs), 0.32)
			t_rfa = Vector3(lerpf(0.84, 0.16, cs), 0.0, 0.0)
			t_la = Vector3(0.88, 0.26, -0.22)
			t_lfa = Vector3(1.06, 0.0, 0.0)
			t_ll = Vector3(-0.22, 0.0, -0.08)
			t_ls = Vector3(-0.44, 0.0, 0.0)
			t_rl = Vector3(-0.34, 0.0, 0.08)
			t_rs = Vector3(-0.52, 0.0, 0.0)
			t_cape = Vector3(-0.68, lerpf(0.26, -0.26, cs), 0.0)
		"occult_whip_arc":
			# Levitazione costante: taglio incrociato sinistro + frusta del mantello
			var swl := clampf((p - 0.10) / 0.55, 0.0, 1.0)
			var cl := swl * swl * (3.0 - 2.0 * swl)
			t_by = base_y + 0.26 + sin(time_sec * 4.0) * 0.025
			t_body = Vector3(-0.18, lerpf(0.62, -0.62, cl), 0.06)
			t_head = Vector3(0.10, lerpf(-0.30, 0.32, cl), 0.0)
			t_la = Vector3(lerpf(1.22, 1.60, cl), lerpf(0.72, -0.82, cl), -0.34)
			t_lfa = Vector3(lerpf(0.92, 0.16, cl), 0.0, 0.0)
			t_ra = Vector3(0.84, -0.24, 0.26)
			t_rfa = Vector3(0.88, 0.0, 0.0)
			t_ll = Vector3(-0.32, 0.0, -0.06)
			t_ls = Vector3(-0.50, 0.0, 0.0)
			t_rl = Vector3(-0.20, 0.0, 0.06)
			t_rs = Vector3(-0.40, 0.0, 0.0)
			t_cape = Vector3(-0.78, lerpf(-0.32, 0.32, cl), 0.0)
		"occult_nova":
			# Sigillo Gravitazionale in levitazione fissa: apertura carica -> chiusura/applauso runico
			var seal_t := clampf((p - 0.38) / 0.20, 0.0, 1.0)
			var seal_e := seal_t * seal_t * (3.0 - 2.0 * seal_t)
			t_by = base_y + 0.26 + sin(time_sec * 4.0) * 0.025
			t_body = Vector3(lerpf(0.08, -0.24, seal_e), 0.0, 0.0)
			t_head = Vector3(lerpf(-0.08, 0.14, seal_e), 0.0, 0.0)
			t_la = Vector3(lerpf(1.38, 1.54, seal_e), lerpf(-0.18, 0.36, seal_e), lerpf(-0.62, -0.08, seal_e))
			t_ra = Vector3(lerpf(1.38, 1.54, seal_e), lerpf(0.18, -0.36, seal_e), lerpf(0.62, 0.08, seal_e))
			t_lfa = Vector3(lerpf(0.28, 0.62, seal_e), 0.0, 0.0)
			t_rfa = Vector3(lerpf(0.28, 0.62, seal_e), 0.0, 0.0)
			t_ll = Vector3(-0.26, 0.0, -0.10)
			t_ls = Vector3(-0.56, 0.0, 0.0)
			t_rl = Vector3(-0.26, 0.0, 0.10)
			t_rs = Vector3(-0.56, 0.0, 0.0)
			t_cape = Vector3(lerpf(-0.42, -0.92, seal_e), 0.0, 0.0)
			if float_halo:
				var hpulse := 1.0 + sin(p * PI) * 0.55
				float_halo.scale = Vector3(hpulse, 1.0, hpulse)
		"cast_wave":
			# Spinta runica a doppio palmo con levitazione costante
			var cw_t := clampf((p - 0.16) / 0.38, 0.0, 1.0)
			var cw_e := cw_t * cw_t * (3.0 - 2.0 * cw_t)
			t_by = base_y + (0.26 + sin(time_sec * 4.0) * 0.025 if is_floater else 0.04)
			t_body = Vector3(lerpf(0.14, -0.26, cw_e), 0.0, 0.0)
			t_head = Vector3(lerpf(-0.08, 0.14, cw_e), 0.0, 0.0)
			t_la = Vector3(lerpf(0.92, 1.48, cw_e), lerpf(-0.18, 0.10, cw_e), -0.18)
			t_ra = Vector3(lerpf(0.92, 1.48, cw_e), lerpf(0.18, -0.10, cw_e), 0.18)
			t_lfa = Vector3(lerpf(1.12, 0.20, cw_e), 0.0, 0.0)
			t_rfa = Vector3(lerpf(1.12, 0.20, cw_e), 0.0, 0.0)
			t_ll = Vector3(-0.22, 0.0, -0.08)
			t_ls = Vector3(-0.46, 0.0, 0.0)
			t_rl = Vector3(-0.30, 0.0, 0.08)
			t_rs = Vector3(-0.50, 0.0, 0.0)
			t_cape = Vector3(lerpf(-0.34, -0.84, cw_e), 0.0, 0.0)
		"cast_rune", "grimoire_beam":
			var cast_t := clampf((p - 0.18) / 0.44, 0.0, 1.0)
			var thrust := cast_t * cast_t * (3.0 - 2.0 * cast_t)
			t_by = base_y + (0.26 + sin(time_sec * 4.0) * 0.025 if is_floater else 0.06)
			t_body = Vector3(lerpf(0.20, -0.34, thrust), lerpf(0.42, -0.46, thrust), 0.0)
			t_head = Vector3(lerpf(-0.10, 0.18, thrust), lerpf(-0.26, 0.28, thrust), 0.0)
			t_ra = Vector3(lerpf(0.62, 1.62, thrust), lerpf(0.35, -0.12, thrust), 0.22)
			t_rfa = Vector3(lerpf(1.24, 0.12, thrust), 0.0, 0.0)
			t_la = Vector3(lerpf(1.12, -0.36, thrust), -0.32, -0.48)
			t_lfa = Vector3(lerpf(0.55, 0.92, thrust), 0.0, 0.0)
			t_ll = Vector3(-0.24, 0.0, -0.08)
			t_ls = Vector3(-0.48, 0.0, 0.0)
			t_rl = Vector3(-0.32, 0.0, 0.08)
			t_rs = Vector3(-0.52, 0.0, 0.0)
			t_cape = Vector3(lerpf(-0.28, -0.88, thrust), 0.18 * sin(p * PI), 0.0)
		"tentacle_whip":
			t_body = Vector3(-0.16 * hit, -wind * 0.44 + hit * 0.52, 0.0)
			t_ra = Vector3(lerpf(0.45, 1.62, hit), wind * 0.55 - hit * 0.35, 0.32)
			t_rfa = Vector3(lerpf(0.85, 0.08, hit), 0.0, 0.0)
			t_la = Vector3(lerpf(0.55, 1.38, hit), 0.0, -0.26)
			t_lfa = Vector3(lerpf(0.88, 0.22, hit), 0.0, 0.0)
			t_ls = Vector3(-0.28, 0.0, 0.0)
			t_rs = Vector3(-0.22, 0.0, 0.0)
		"grab_throw":
			t_body = Vector3(-0.26 * hit, -wind * 0.25 + hit * 0.65, 0.0)
			t_la = Vector3(1.52, -0.22, -0.18)
			t_ra = Vector3(1.52, 0.22, 0.18)
			t_lfa = Vector3(lerpf(0.78, 0.20, hit), 0.0, 0.0)
			t_rfa = Vector3(lerpf(0.78, 0.20, hit), 0.0, 0.0)
			t_ll = Vector3(0.32, 0.0, 0.0)
			t_ls = Vector3(-0.48, 0.0, 0.0)
			t_rl = Vector3(-0.24, 0.0, 0.0)
			t_rs = Vector3(-0.22, 0.0, 0.0)
		"super_art", "overdrive_pose":
			t_by = base_y + (0.30 if is_floater else 0.26 * sin(p * PI))
			t_body = Vector3(wind * 0.24 - hit * 0.26, sin(p * PI * 2.0) * 0.25, 0.0)
			t_la = Vector3(lerpf(1.95, 1.62, hit), -0.35, -0.58 * wind - 0.15)
			t_ra = Vector3(lerpf(1.95, 1.62, hit), 0.35, 0.58 * wind + 0.15)
			t_lfa = Vector3(lerpf(0.45, 0.10, hit), 0.0, 0.0)
			t_rfa = Vector3(lerpf(0.45, 0.10, hit), 0.0, 0.0)
			t_ll = Vector3(0.28, 0.0, 0.0)
			t_ls = Vector3(-0.45, 0.0, 0.0)
			t_rl = Vector3(-0.20, 0.0, 0.0)
			t_rs = Vector3(-0.40, 0.0, 0.0)
			t_cape = Vector3(-0.88, 0.0, 0.0)
		"hit", "hit_light", "hit_heavy", "hit_low", "hit_air":
			if state == "hit" and meta.is_empty():
				var hi := clampf(hit_intensity, 0.5, 2.0)
				var air_bonus := 0.28 if hit_airborne else 0.0
				var lean_pitch := 0.32 * hi + air_bonus
				var arm_flare := 0.28 * hi + (0.26 if hit_airborne else 0.0)
				var air_arm_lift := 0.25 if hit_airborne else 0.0
				var fa_bend := maxf(0.15, 0.65 - (hi - 1.0) * 0.20 - (0.20 if hit_airborne else 0.0))
				t_by = (base_y + 0.16) if is_floater else (base_y - 0.04 + (0.08 if hit_airborne else 0.0))
				t_body = Vector3(lean_pitch, sin(time_sec * 38.0) * 0.12 * hi, sin(time_sec * 32.0) * 0.10 * hi)
				t_la = Vector3(0.45 + air_arm_lift, 0.0, -arm_flare)
				t_ra = Vector3(0.55 + air_arm_lift, 0.0, arm_flare)
				t_lfa = Vector3(fa_bend, 0.0, 0.0)
				t_rfa = Vector3(fa_bend, 0.0, 0.0)
				t_head = Vector3(0.24 * hi + (0.14 if hit_airborne else 0.0), 0.0, 0.0)
				t_ll = Vector3(0.32 if hit_airborne else 0.0, 0.0, 0.0)
				t_rl = Vector3(-0.22 if hit_airborne else 0.0, 0.0, 0.0)
				t_ls = Vector3(-0.25 - (0.40 if hit_airborne else 0.0), 0.0, 0.0)
				t_rs = Vector3(-0.25 - (0.30 if hit_airborne else 0.0), 0.0, 0.0)
			else:
				var h_side := clampf(float(meta.get("hit_side", 0.0)), -1.0, 1.0)
				var h_strength := str(meta.get("hit_strength", "heavy" if state == "hit_heavy" else "light"))
				var h_low := (state == "hit_low") or bool(meta.get("hit_low", false))
				var h_air := (state == "hit_air") or hit_airborne or bool(meta.get("hit_airborne", false))
				var h_prog := clampf(float(meta.get("hit_progress", 0.25)), 0.0, 1.0)
				var snap := lerpf(1.15, 0.65, h_prog)
				var micro_jit := sin(time_sec * 28.0) * 0.04 * (1.0 - h_prog)
				if h_air:
					# Airborne juggle tumble
					t_by = base_y + 0.22
					t_body = Vector3(
						0.88 + sin(time_sec * 12.0) * 0.16,
						h_side * 0.58 + micro_jit,
						h_side * 0.34 + cos(time_sec * 10.0) * 0.12
					)
					t_head = Vector3(0.32, h_side * 0.26, h_side * 0.16)
					t_la = Vector3(1.42, -0.24, -0.68)
					t_ra = Vector3(1.28, 0.24, 0.68)
					t_lfa = Vector3(0.42, 0.0, 0.0)
					t_rfa = Vector3(0.42, 0.0, 0.0)
					t_ll = Vector3(0.66, 0.0, -0.12)
					t_rl = Vector3(0.32, 0.0, 0.12)
					t_ls = Vector3(-0.88, 0.0, 0.0)
					t_rs = Vector3(-0.72, 0.0, 0.0)
					t_cape = Vector3(-0.72, 0.0, 0.0)
				elif h_low:
					# Low-hit leg buckle: torso crunches forward, knees buckle sharply
					t_by = (base_y + 0.04) if is_floater else (base_y - 0.22)
					t_body = Vector3(-0.42 * snap, h_side * 0.40 * snap + micro_jit, h_side * 0.16 * snap)
					t_head = Vector3(-0.24 * snap, h_side * 0.20 * snap, h_side * 0.14 * snap)
					t_la = Vector3(0.22, -0.18, -0.56)
					t_ra = Vector3(0.26, 0.18, 0.56)
					t_lfa = Vector3(0.52, 0.0, 0.0)
					t_rfa = Vector3(0.52, 0.0, 0.0)
					t_ll = Vector3(0.58, 0.0, -0.10)
					t_rl = Vector3(0.46, 0.0, 0.10)
					t_ls = Vector3(-1.08, 0.0, 0.0)
					t_rs = Vector3(-0.96, 0.0, 0.0)
					t_cape = Vector3(-0.26, 0.0, 0.0)
				elif state == "hit_heavy" or h_strength == "heavy" or h_strength == "finisher":
					# Grounded heavy stagger / finisher recoil
					var heavy_mult := 1.22 if h_strength == "finisher" else 1.0
					t_by = (base_y + 0.10) if is_floater else (base_y - 0.12)
					t_body = Vector3(0.56 * heavy_mult * snap, h_side * 0.52 * snap + micro_jit, h_side * 0.20 * snap)
					t_head = Vector3(0.38 * snap, h_side * 0.34 * snap, h_side * 0.18 * snap)
					t_la = Vector3(0.32, -0.28, -0.78)
					t_ra = Vector3(0.36, 0.28, 0.78)
					t_lfa = Vector3(0.38, 0.0, 0.0)
					t_rfa = Vector3(0.38, 0.0, 0.0)
					t_ll = Vector3(0.28, 0.0, -0.08)
					t_rl = Vector3(-0.24, 0.0, 0.08)
					t_ls = Vector3(-0.44, 0.0, 0.0)
					t_rs = Vector3(-0.48, 0.0, 0.0)
					t_cape = Vector3(-0.52, 0.0, 0.0)
				else:
					# Grounded light flinch
					t_by = (base_y + 0.16) if is_floater else (base_y - 0.03)
					t_body = Vector3(0.24 * snap, h_side * 0.30 * snap + micro_jit, h_side * 0.10 * snap)
					t_head = Vector3(0.22 * snap, h_side * 0.24 * snap, h_side * 0.12 * snap)
					t_la = Vector3(0.58, -0.10, -0.32)
					t_ra = Vector3(0.64, 0.10, 0.32)
					t_lfa = Vector3(0.85, 0.0, 0.0)
					t_rfa = Vector3(0.85, 0.0, 0.0)
					t_ll = Vector3(0.14, 0.0, 0.0)
					t_rl = Vector3(-0.12, 0.0, 0.0)
					t_ls = Vector3(-0.22, 0.0, 0.0)
					t_rs = Vector3(-0.22, 0.0, 0.0)
					t_cape = Vector3(-0.22, 0.0, 0.0)
		"stun":
			t_by = (base_y + 0.14) if is_floater else (base_y - 0.06)
			t_body = Vector3(0.12, sin(time_sec * 6.0) * 0.14, cos(time_sec * 5.0) * 0.12)
			t_head = Vector3(0.10, 0.0, sin(time_sec * 8.0) * 0.22)
			t_la = Vector3(0.35, 0.0, -0.22)
			t_ra = Vector3(0.35, 0.0, 0.22)
			t_lfa = Vector3(0.48, 0.0, 0.0)
			t_rfa = Vector3(0.48, 0.0, 0.0)
			t_ls = Vector3(-0.28, 0.0, 0.0)
			t_rs = Vector3(-0.28, 0.0, 0.0)
		"guard_broken":
			t_by = (base_y + 0.10) if is_floater else (base_y - 0.14)
			t_body = Vector3(0.36, sin(time_sec * 12.0) * 0.14, sin(time_sec * 9.0) * 0.12)
			t_head = Vector3(0.26, 0.0, sin(time_sec * 14.0) * 0.18)
			t_la = Vector3(0.42, -0.25, -0.92)
			t_ra = Vector3(0.42, 0.25, 0.92)
			t_lfa = Vector3(0.38, 0.0, 0.0)
			t_rfa = Vector3(0.38, 0.0, 0.0)
			t_ll = Vector3(0.24, 0.0, -0.10)
			t_rl = Vector3(-0.18, 0.0, 0.10)
			t_ls = Vector3(-0.34, 0.0, 0.0)
			t_rs = Vector3(-0.38, 0.0, 0.0)
		"grabbed":
			t_by = base_y + 0.12
			t_body = Vector3(0.28, 0.0, sin(time_sec * 20.0) * 0.06)
			t_head = Vector3(0.24, 0.0, 0.0)
			t_la = Vector3(0.28, 0.0, -0.58)
			t_ra = Vector3(0.28, 0.0, 0.58)
			t_lfa = Vector3(0.54, 0.0, 0.0)
			t_rfa = Vector3(0.54, 0.0, 0.0)
			t_ll = Vector3(0.32, 0.0, 0.0)
			t_rl = Vector3(0.22, 0.0, 0.0)
			t_ls = Vector3(-0.62, 0.0, 0.0)
			t_rs = Vector3(-0.55, 0.0, 0.0)
		"grounded":
			t_by = 0.24
			t_body = Vector3(1.45, 0.0, 0.06)
			t_head = Vector3(0.12, 0.0, 0.0)
			t_la = Vector3(0.28, 0.0, -0.45)
			t_ra = Vector3(0.22, 0.0, 0.42)
			t_lfa = Vector3(0.18, 0.0, 0.0)
			t_rfa = Vector3(0.18, 0.0, 0.0)
			t_ls = Vector3(-0.10, 0.0, 0.0)
			t_rs = Vector3(-0.14, 0.0, 0.0)
			t_cape = Vector3(-0.08, 0.0, 0.0)
		"wakeup":
			t_by = lerpf(0.35, base_y, p)
			t_body = Vector3(lerpf(-0.58, -0.06, p), 0.0, 0.0)
			t_head = Vector3(lerpf(0.36, 0.04, p), 0.0, 0.0)
			t_la = Vector3(lerpf(1.12, 0.65, p), -0.14, -0.22)
			t_ra = Vector3(lerpf(1.12, 0.65, p), 0.14, 0.22)
			t_lfa = Vector3(lerpf(0.86, 1.05, p), 0.0, 0.0)
			t_rfa = Vector3(lerpf(0.86, 1.05, p), 0.0, 0.0)
			t_ll = Vector3(lerpf(0.85, 0.18, p), 0.0, 0.0)
			t_rl = Vector3(lerpf(0.55, -0.12, p), 0.0, 0.0)
			t_ls = Vector3(lerpf(-1.25, -0.22, p), 0.0, 0.0)
			t_rs = Vector3(lerpf(-1.05, -0.20, p), 0.0, 0.0)
			t_cape = Vector3(-0.16, 0.0, 0.0)
		"charge_heavy":
			t_by = (base_y + 0.18) if is_floater else (base_y - 0.14)
			t_body = Vector3(-0.18, -0.46, 0.06)
			t_head = Vector3(0.14, 0.36, 0.0)
			t_ra = Vector3(-0.34, 0.22, 0.36)
			t_rfa = Vector3(1.12, 0.0, 0.0)
			t_la = Vector3(0.88, -0.20, -0.24)
			t_lfa = Vector3(0.95, 0.0, 0.0)
			t_ll = Vector3(0.32, 0.0, -0.10)
			t_rl = Vector3(-0.28, 0.0, 0.10)
			t_ls = Vector3(-0.42, 0.0, 0.0)
			t_rs = Vector3(-0.36, 0.0, 0.0)
			t_cape = Vector3(-0.28, 0.0, 0.0)
		"ko":
			t_by = 0.22
			t_body = Vector3(1.50, 0.0, 0.10)
			t_la = Vector3(0.35, 0.0, -0.52)
			t_ra = Vector3(0.25, 0.0, 0.45)
			t_lfa = Vector3(0.18, 0.0, 0.0)
			t_rfa = Vector3(0.18, 0.0, 0.0)
			t_ls = Vector3(-0.12, 0.0, 0.0)
			t_rs = Vector3(-0.18, 0.0, 0.0)
			t_cape = Vector3(-0.08, 0.0, 0.0)
		"victory":
			var bounce := absf(sin(time_sec * 4.5))
			t_by = base_y + (0.34 if is_floater else 0.0) + bounce * 0.10
			t_body = Vector3(-0.04, sin(time_sec * 2.0) * 0.16, 0.0)
			t_la = Vector3(2.42, 0.0, -0.32)
			t_ra = Vector3(2.42, 0.0, 0.32)
			t_lfa = Vector3(0.35, 0.0, 0.0)
			t_rfa = Vector3(0.35, 0.0, 0.0)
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
					t_lfa = Vector3(0.95, 0.0, 0.0)
					t_rfa = Vector3(0.95, 0.0, 0.0)
					t_ll = Vector3(0.18, 0.0, -0.08)
					t_ls = Vector3(-0.28, 0.0, 0.0)
					t_rl = Vector3(-0.14, 0.0, 0.08)
					t_rs = Vector3(-0.18, 0.0, 0.0)
				"gun_kata":
					t_body = Vector3(-0.04, 0.26 + sway * 0.04, 0.0)
					t_ra = Vector3(0.95 + b * 0.04, 0.06, 0.08)
					t_rfa = Vector3(0.56, 0.0, 0.0)
					t_la = Vector3(0.32 - b * 0.04, -0.10, -0.18)
					t_lfa = Vector3(0.75, 0.0, 0.0)
					t_ls = Vector3(-0.16, 0.0, 0.0)
					t_rs = Vector3(-0.12, 0.0, 0.0)
				"occult":
					t_by = base_y + (0.24 if is_floater else 0.06) + b * 0.06
					t_body = Vector3(-0.04 + sway * 0.03, sway * 0.10, sway * 0.035)
					t_la = Vector3(0.35 + b * 0.05, -0.12, -0.26)
					t_ra = Vector3(0.78 - b * 0.05, 0.14, 0.16)
					t_rfa = Vector3(0.52 + b * 0.10, 0.0, 0.0)
					t_lfa = Vector3(0.45, 0.0, 0.0)
					t_ll = Vector3(-0.12, 0.0, -0.04)
					t_ls = Vector3(-0.30, 0.0, 0.0)
					t_rl = Vector3(0.06, 0.0, 0.04)
					t_rs = Vector3(-0.40, 0.0, 0.0)
					t_cape = Vector3(-0.22 - absf(b) * 0.12, sway * 0.06, 0.0)
				"chainsaw":
					t_body = Vector3(-0.14, 0.22, sin(time_sec * 22.0) * 0.015)
					t_ra = Vector3(0.98, 0.10, 0.16)
					t_rfa = Vector3(0.48 + sin(time_sec * 28.0) * 0.03, 0.0, 0.0)
					t_la = Vector3(0.86, -0.42, -0.14)
					t_lfa = Vector3(0.62, 0.0, 0.0)
					t_ll = Vector3(0.20, 0.0, -0.08)
					t_ls = Vector3(-0.22, 0.0, 0.0)
					t_rl = Vector3(-0.18, 0.0, 0.08)
					t_rs = Vector3(-0.18, 0.0, 0.0)
				"samurai":
					t_body = Vector3(-0.08, -0.26 + sway * 0.03, 0.0)
					t_ra = Vector3(0.78, 0.30, 0.18)
					t_rfa = Vector3(0.92, 0.0, 0.0)
					t_la = Vector3(0.56, -0.22, -0.18)
					t_lfa = Vector3(0.86, 0.0, 0.0)
					t_ll = Vector3(0.24, 0.0, -0.1)
					t_rl = Vector3(-0.22, 0.0, 0.1)
					t_ls = Vector3(-0.28, 0.0, 0.0)
					t_rs = Vector3(-0.16, 0.0, 0.0)
				_:  # boxer
					t_by = base_y + absf(sin(time_sec * 3.8)) * 0.034
					t_body = Vector3(-0.06, 0.18 + sway * 0.06, 0.0)
					t_la = Vector3(0.78 + b * 0.04, -0.14, -0.16)
					t_ra = Vector3(0.68 - b * 0.04, 0.14, 0.16)
					t_lfa = Vector3(1.28, 0.0, 0.0)
					t_rfa = Vector3(1.20, 0.0, 0.0)
					t_ls = Vector3(-0.18, 0.0, 0.0)
					t_rs = Vector3(-0.14, 0.0, 0.0)

	# Modificatori posturali additivi guidati da vitali (low-HP, low-guard, guard_broken, overdrive)
	var hp_r := clampf(hp_ratio, 0.0, 1.0)
	var guard_r := clampf(guard_ratio, 0.0, 1.0)
	var fatigue_amt := 0.0
	var is_idle_pose := state == "idle" or state == "" or state == "neutral"
	if is_idle_pose and hp_r < 0.30:
		fatigue_amt = clampf(0.35 + 0.65 * ((0.30 - hp_r) / 0.30), 0.0, 1.0)
		var heavy_breath := sin(time_sec * 4.4)
		t_by -= (0.045 + 0.055 * fatigue_amt) * (0.45 if is_floater else 1.0)
		t_by += heavy_breath * (0.014 + 0.012 * fatigue_amt)
		t_body.x -= 0.14 + 0.12 * fatigue_amt
		t_head.x += 0.08 + 0.08 * fatigue_amt
		t_la.x -= 0.14 * fatigue_amt
		t_ra.x -= 0.14 * fatigue_amt
		t_lfa.x -= 0.10 * fatigue_amt
		t_rfa.x -= 0.10 * fatigue_amt
		t_ls.x -= 0.12 * fatigue_amt
		t_rs.x -= 0.12 * fatigue_amt

	if state == "block" and (guard_r < 0.25 or is_guard_broken):
		var strain_raw := 1.0 if is_guard_broken else clampf((0.25 - guard_r) / 0.25, 0.0, 1.0)
		var strain_eff := clampf(0.35 + 0.65 * strain_raw, 0.0, 1.0)
		var tremor := sin(time_sec * 44.0) * (0.025 + 0.032 * strain_eff)
		var head_tremor := cos(time_sec * 38.0) * (0.020 * strain_eff)
		t_by -= (0.045 * strain_eff) * (0.4 if is_floater else 1.0)
		t_body.x -= 0.10 * strain_eff
		t_body.z += tremor
		t_head.z += head_tremor
		t_la.y -= 0.16 * strain_eff
		t_ra.y += 0.16 * strain_eff
		t_la.z += tremor * 0.85
		t_ra.z -= tremor * 0.85
		t_lfa.x += 0.18 * strain_eff
		t_rfa.x += 0.18 * strain_eff
		t_ls.x -= 0.14 * strain_eff
		t_rs.x -= 0.14 * strain_eff
	elif is_guard_broken or state == "guard_broken":
		var break_tremor := sin(time_sec * 36.0) * 0.045
		t_body.z += break_tremor
		t_head.z -= break_tremor * 0.8
		t_la.z += break_tremor * 0.6
		t_ra.z -= break_tremor * 0.6

	if state == "overdrive_pose" or state == "super_art" or state == "jankie_link":
		var od_hum := sin(time_sec * 26.0) * 0.015
		t_by += 0.025
		t_body.z += od_hum
		t_la.z -= 0.08
		t_ra.z += 0.08
		t_cape.x -= 0.10

	# Limiti anatomici hard-clamp
	t_lfa.x = maxf(0.0, t_lfa.x)
	t_rfa.x = maxf(0.0, t_rfa.x)
	t_ls.x = minf(0.0, t_ls.x)
	t_rs.x = minf(0.0, t_rs.x)
	t_cape.x = minf(0.0, t_cape.x)

	var w := 1.0 if delta <= 0.0 else ExpDamp.weight(BODY_BLEND_LAMBDA, delta)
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
	var breath_freq := 3.0 + 1.8 * fatigue_amt
	var breath_amp := 0.014 * (1.0 + 1.15 * fatigue_amt)
	var breath := sin(time_sec * breath_freq) * breath_amp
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
		if ATTACK_BROW_STATES.has(state):
			brow_tilt = -0.32
		elif HIT_BROW_STATES.has(state):
			brow_tilt = 0.28
		elif UP_BROW_STATES.has(state):
			brow_tilt = 0.14
		var brow_w := 1.0 if delta <= 0.0 else ExpDamp.weight(BROW_BLEND_LAMBDA, delta)
		if brow_l:
			brow_l.rotation.z = lerpf(brow_l.rotation.z, bl_base.z + brow_tilt, brow_w)
		if brow_r:
			brow_r.rotation.z = lerpf(brow_r.rotation.z, br_base.z - brow_tilt, brow_w)

	var wheat: Node3D = j.get("wheat")
	if wheat:
		var wheat_freq := 8.5 if (is_locomotion or ATTACK_BROW_STATES.has(state)) else 5.2
		wheat.rotation.z = sin(time_sec * wheat_freq) * 0.08

	_animate_dynamic_weapons(j, state, time_sec, idle_style, p, wind, hit, delta)
	if rig.has_meta("studio_skeleton") and not bool(rig.get_meta("animation_driven_skeleton", false)):
		_sync_studio_skeleton_from_proxy(j)


static func _animate_dynamic_weapons(
	j: Dictionary, state: String, time_sec: float, _idle_style: String, p: float, wind: float, hit: float, delta: float
) -> void:
	var is_atk := ATTACK_BROW_STATES.has(state)
	var ww := 1.0 if delta <= 0.0 else ExpDamp.weight(WEAPON_BLEND_LAMBDA, delta)

	# 1. Spine ossee di SansQlv: si espandono durante sans_quake_slam / attacchi
	var bone_spikes: Node3D = j.get("bone_spikes")
	if bone_spikes and bone_spikes.visible:
		var bsc: Vector3 = j.get("bone_spikes_base_sc", Vector3.ONE)
		var flare := (
			1.0
			+ (
				sin(p * PI) * 0.38
				if state == "sans_quake_slam" or state == "ground_pound"
				else (0.14 if is_atk else 0.0)
			)
		)
		bone_spikes.scale = bsc * flare

	# 2. Tentacoli e fauci toraciche di Sonny Sawjer
	var tent_l: Node3D = j.get("tentacle_l")
	var tent_r: Node3D = j.get("tentacle_r")
	if tent_l and tent_l.visible:
		var tl_sc: Vector3 = j.get("tent_l_base_sc", Vector3.ONE)
		var lash := (
			hit * 0.95
			if (
				state == "tentacle_whip"
				or state == "grab_throw"
				or state == "chainsaw_rip"
				or state == "overdrive_pose"
			)
			else 0.0
		)
		tent_l.rotation = Vector3(sin(time_sec * 3.8) * 0.14 + lash, cos(time_sec * 2.9) * 0.16, -0.10 - lash * 0.25)
		tent_l.scale = Vector3(tl_sc.x, tl_sc.y, tl_sc.z * (1.0 + lash * 0.45))
	if tent_r and tent_r.visible:
		var tr_sc: Vector3 = j.get("tent_r_base_sc", Vector3.ONE)
		var lash_r := (
			hit * 0.95
			if (
				state == "tentacle_whip"
				or state == "grab_throw"
				or state == "chainsaw_rip"
				or state == "overdrive_pose"
			)
			else 0.0
		)
		tent_r.rotation = Vector3(
			cos(time_sec * 4.1) * 0.14 + lash_r, -sin(time_sec * 3.2) * 0.16, 0.10 + lash_r * 0.25
		)
		tent_r.scale = Vector3(tr_sc.x, tr_sc.y, tr_sc.z * (1.0 + lash_r * 0.45))
	var chest_maw: Node3D = j.get("chest_maw")
	if chest_maw and chest_maw.visible:
		var cm_sc: Vector3 = j.get("chest_maw_base_sc", Vector3.ONE)
		var pulse := 1.0 + absf(sin(time_sec * 6.0)) * 0.24 + (0.20 * hit if is_atk else 0.0)
		chest_maw.scale = Vector3(cm_sc.x * (1.0 + (pulse - 1.0) * 0.25), cm_sc.y * pulse, cm_sc.z)

	# 3. Arma primaria dinamica
	var pw: Node3D = j.get("primary_w")
	var pw_id: String = str(j.get("primary_w_id", ""))
	if pw and is_instance_valid(pw):
		var base_rot: Vector3 = j.get("primary_w_base_rot", Vector3.ZERO)
		var base_pos: Vector3 = j.get("primary_w_base_pos", Vector3.ZERO)
		var tgt_rot := base_rot
		var tgt_pos := base_pos

		if pw_id == "chainsaw_sawjer":
			var chain_spd := 1.65 if is_atk else 0.38
			var off := fmod(time_sec * chain_spd, 0.078)
			var teeth_t: Array = j.get("saw_teeth_t", [])
			for td in teeth_t:
				var tn: Node3D = td["node"]
				var tb: Vector3 = td["base"]
				if is_instance_valid(tn):
					tn.position = Vector3(tb.x, tb.y, tb.z - off)
			var teeth_b: Array = j.get("saw_teeth_b", [])
			for bd in teeth_b:
				var bn: Node3D = bd["node"]
				var bb: Vector3 = bd["base"]
				if is_instance_valid(bn):
					bn.position = Vector3(bb.x, bb.y, bb.z + off)
			var teeth_tip: Array = j.get("saw_teeth_tip", [])
			for tid in teeth_tip:
				var tpn: Node3D = tid["node"]
				var tpb: Vector3 = tid["base"]
				if is_instance_valid(tpn):
					var jit := sin(time_sec * (48.0 if is_atk else 14.0)) * 0.014
					tpn.position = Vector3(tpb.x, tpb.y + jit, tpb.z)

			var vib := 0.018 if is_atk else 0.006
			tgt_pos += Vector3(sin(time_sec * 62.0) * vib, cos(time_sec * 54.0) * vib, 0.0)
			if state == "slash_h" or state == "spin_slash":
				tgt_rot.z += PI * 0.42
				tgt_rot.y += -wind * 0.55 + hit * 0.62
				tgt_pos.z -= hit * 0.10
			elif state == "chainsaw_rip" or state == "overhead_slam":
				tgt_rot.x += lerpf(-0.28, 0.48, clampf(p * 1.4, 0.0, 1.0))
				tgt_pos.z -= hit * 0.14
			elif state == "dash_slash":
				tgt_rot.x = deg_to_rad(-86.0)
				tgt_pos.z -= 0.16
			elif state == "block":
				tgt_rot.z += 0.65
				tgt_rot.y += 0.42

		elif pw_id == "katana_shadow" or pw_id == "bone_blade":
			if state == "iaido_draw":
				tgt_rot.y += lerpf(1.15, -0.85, hit)
				tgt_rot.z += lerpf(1.10, 0.25, hit)
				tgt_pos.z -= hit * 0.12
			elif state == "slash_h" or state == "dash_slash" or state == "spin_slash":
				tgt_rot.z += 0.95
				tgt_rot.y += -wind * 0.58 + hit * 0.68
				tgt_pos.z -= hit * 0.10
			elif state == "slash_v" or state == "overhead_slam" or state == "uppercut":
				tgt_rot.x += -wind * 0.45 + hit * 0.52
				tgt_pos.z -= hit * 0.08
			elif state == "block":
				tgt_rot.z += 0.72
				tgt_rot.y += 0.45

		elif pw_id == "plasma_pistol":
			if state == "gun_rail_beam":
				var charge_jit := 0.008 * sin(time_sec * 85.0) if p < 0.35 else 0.0
				var rail_rec := maxf(0.0, sin(clampf((p - 0.32) * 2.2, 0.0, 1.0) * PI))
				tgt_pos += Vector3(charge_jit, charge_jit, rail_rec * 0.06)
				tgt_rot.x += rail_rec * 0.10
			elif state == "gun_shot" or state == "gun_blast" or state == "gun_spin":
				var g_rec := maxf(0.0, sin(clampf((p - 0.22) * 2.4, 0.0, 1.0) * PI))
				tgt_rot.x += g_rec * 0.12

		elif pw_id == "occult_grimoire":
			var ring: Node3D = j.get("grim_ring")
			if ring and is_instance_valid(ring):
				ring.rotation.y = time_sec * (7.5 if is_atk else 2.2)
			var core: Node3D = j.get("grim_core")
			if core and is_instance_valid(core):
				core.position.y = 0.12 + sin(time_sec * (8.0 if is_atk else 3.2)) * 0.025
				var cs := 1.0 + (0.35 * sin(p * PI) if is_atk else sin(time_sec * 3.0) * 0.08)
				core.scale = Vector3.ONE * cs
			var open_amt := 0.52 if is_atk else 0.18 + sin(time_sec * 2.6) * 0.06
			var cl: Node3D = j.get("grim_cov_l")
			var cr: Node3D = j.get("grim_cov_r")
			var pl: Node3D = j.get("grim_pg_l")
			var pr: Node3D = j.get("grim_pg_r")
			var base_l_rz := float(j.get("grim_cov_l_rz", -0.34))
			var base_r_rz := float(j.get("grim_cov_r_rz", 0.34))
			if cl:
				cl.rotation.z = lerpf(cl.rotation.z, base_l_rz - open_amt, ww)
			if pl:
				pl.rotation.z = lerpf(pl.rotation.z, base_l_rz - open_amt * 0.85, ww)
			if cr:
				cr.rotation.z = lerpf(cr.rotation.z, base_r_rz + open_amt, ww)
			if pr:
				pr.rotation.z = lerpf(pr.rotation.z, base_r_rz + open_amt * 0.85, ww)

			var float_r: Node3D = j.get("float_r")
			if float_r and is_instance_valid(float_r):
				var fb: Vector3 = j.get("float_r_base", Vector3(0.48, 0.28, -0.24))
				if state == "occult_palm_slash":
					float_r.position = fb + Vector3(0.18, 0.06, -0.45 * hit)
					float_r.rotation = Vector3(-0.35 * hit, 0.45 * hit, 0.25)
				elif state == "occult_whip_arc":
					float_r.position = fb + Vector3(lerpf(-0.65, 0.35, p), 0.10, -0.42)
					float_r.rotation = Vector3(-0.20, lerpf(0.75, -0.75, p), -0.30)
				elif state == "cast_wave" or state == "cast_rune" or state == "grimoire_beam":
					float_r.position = Vector3(0.0, fb.y + 0.14, -0.68)
					float_r.rotation = Vector3(0.48, 0.0, 0.0)
				elif state == "occult_nova":
					var ang := p * TAU * 2.0
					float_r.position = Vector3(cos(ang) * 0.68, fb.y + 0.08, sin(ang) * 0.68)
					float_r.rotation = Vector3(0.25, -ang, 0.0)

		elif pw_id == "brass_knuckles":
			if (
				state == "jab_l"
				or state == "jab_r"
				or state == "hook_l"
				or state == "hook_r"
				or state == "uppercut"
				or state == "sans_quake_slam"
				or state == "slam_double"
			):
				tgt_rot.y += hit * 0.32
				tgt_pos.z -= hit * 0.06

		elif pw_id == "owl_staff" or pw_id == "slaughter_scythe":
			var orb: Node3D = j.get("staff_orb")
			if orb and is_instance_valid(orb):
				orb.rotation.y = time_sec * (5.0 if is_atk else 1.8)
				orb.scale = Vector3.ONE * (1.0 + (0.25 * hit if is_atk else sin(time_sec * 3.0) * 0.05))
			if state == "slash_h" or state == "scythe_reap" or state == "spin_slash":
				tgt_rot.z += 0.78
				tgt_rot.y += -wind * 0.50 + hit * 0.65
			elif state == "staff_smash" or state == "ground_pound" or state == "cast_rune":
				tgt_rot.x += -wind * 0.35 + hit * 0.58

		_blend_vec3(pw, tgt_rot, ww)
		pw.position = pw.position.lerp(tgt_pos, ww)

	# 4. Carrello della plasma_pistol (primary o secondary, es. AleDez Katana-grip)
	var slide: Node3D = j.get("pistol_slide")
	if slide and is_instance_valid(slide):
		var sb: Vector3 = j.get("pistol_slide_base_pos", slide.position)
		var recoil := 0.0
		if state == "gun_rail_beam":
			recoil = maxf(0.0, sin(clampf((p - 0.32) * 2.2, 0.0, 1.0) * PI))
		elif state == "gun_shot" or state == "gun_blast" or state == "gun_spin":
			recoil = maxf(0.0, sin(clampf((p - 0.22) * 2.4, 0.0, 1.0) * PI))
		slide.position = Vector3(sb.x, sb.y, sb.z + 0.075 * recoil)

	# 5. Moduli firma v1.9 dei 7 fighter ufficiali
	var mod_scale_w := 1.0 if delta <= 0.0 else ExpDamp.weight(WEAPON_MODULE_SCALE_LAMBDA, delta)
	var mod_pos_w := 1.0 if delta <= 0.0 else ExpDamp.weight(WEAPON_MODULE_POS_LAMBDA, delta)
	var blunt_mod: Node3D = j.get("blunt_module")
	if blunt_mod and is_instance_valid(blunt_mod):
		blunt_mod.visible = (
			state == "overhead_slam" or state == "sans_quake_slam" or state == "overdrive_pose" or state == "super_art"
		)
	var blades_mod: Node3D = j.get("bone_blades_module")
	if blades_mod and is_instance_valid(blades_mod):
		var bsc := (
			1.28
			if (
				state == "spin_slash" or state == "sans_quake_slam" or state == "overdrive_pose" or state == "super_art"
			)
			else 1.0
		)
		blades_mod.scale = blades_mod.scale.lerp(Vector3(bsc, 1.0, bsc), mod_scale_w)
	var rifle_mod: Node3D = j.get("energy_rifle_module")
	if rifle_mod and is_instance_valid(rifle_mod):
		var active_rifle := state == "gun_rail_beam" or state == "overdrive_pose" or state == "super_art"
		var rifle_use_bone: bool = (
			bool(j.get("animation_driven_skeleton", false)) and (rifle_mod.get_parent() is BoneAttachment3D)
		)
		var rifle_target: Vector3 = (
			(Vector3(0.28, 0.08, -0.35) if active_rifle else Vector3(0.16, 0.04, 0.22))
			if rifle_use_bone
			else (Vector3(0.28, 0.22, -0.35) if active_rifle else Vector3(0.16, 0.18, 0.24))
		)
		rifle_mod.position = rifle_mod.position.lerp(rifle_target, mod_pos_w)
		rifle_mod.rotation_degrees = Vector3(0.0, 0.0, 0.0) if active_rifle else Vector3(-18.0, 8.0, 26.0)
	var claws_mod: Node3D = j.get("wolf_claws_module")
	if claws_mod and is_instance_valid(claws_mod):
		var c_sc := 1.25 if ATTACK_BROW_STATES.has(state) else 0.95
		claws_mod.scale = claws_mod.scale.lerp(Vector3.ONE * c_sc, mod_scale_w)
	var chains_mod: Node3D = j.get("occult_chains_module")
	if chains_mod and is_instance_valid(chains_mod):
		var c_atk := (
			state == "cast_wave"
			or state == "cast_rune"
			or state == "tentacle_whip"
			or state == "overdrive_pose"
			or state == "super_art"
		)
		chains_mod.rotation.y = time_sec * (5.2 if c_atk else 1.6)
		var ch_sc := 1.22 if c_atk else (1.0 + sin(time_sec * 2.8) * 0.06)
		chains_mod.scale = Vector3(ch_sc, 1.0, ch_sc)

	if j.has("skel"):
		_sync_streetwear_skeleton_from_proxy(j)
