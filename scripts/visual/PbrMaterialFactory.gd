class_name PbrMaterialFactory
extends RefCounted

## Generatore procedurale di mappe PBR seamless (Albedo + Normal + Roughness)
## a 128px con caching shader per eliminare l'aspetto piatto e velocizzare il caricamento.

static var _cache: Dictionary = {}
static var _pbr_shader: Shader = null
static var _fresnel_rim_shader: Shader = null


static func _get_textures(preset: String) -> Dictionary:
	if _cache.has(preset):
		return _cache[preset]

	var size := 128
	var n1 := FastNoiseLite.new()
	var n2 := FastNoiseLite.new()
	n1.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	n2.noise_type = FastNoiseLite.TYPE_CELLULAR

	match preset:
		"concrete":
			n1.seed = 11
			n1.frequency = 0.045
			n1.fractal_octaves = 5
			n2.seed = 22
			n2.frequency = 0.032
			n2.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
		"stone":
			n1.seed = 33
			n1.frequency = 0.055
			n1.fractal_octaves = 5
			n2.seed = 44
			n2.frequency = 0.025
			n2.cellular_return_type = FastNoiseLite.RETURN_DISTANCE2_SUB
		"fabric":
			n1.seed = 55
			n1.frequency = 0.14
			n1.fractal_octaves = 3
			n2.seed = 66
			n2.frequency = 0.22
		"metal":
			n1.seed = 77
			n1.frequency = 0.08
			n1.fractal_octaves = 4
			n2.seed = 88
			n2.frequency = 0.04
		"wood":
			n1.seed = 99
			n1.frequency = 0.09
			n1.fractal_octaves = 4
			n2.seed = 101
			n2.frequency = 0.03
		"snow":
			n1.seed = 111
			n1.frequency = 0.04
			n1.fractal_octaves = 4
			n2.seed = 122
			n2.frequency = 0.16
		_:
			n1.seed = 133
			n1.frequency = 0.06
			n1.fractal_octaves = 4
			n2.seed = 144
			n2.frequency = 0.04

	var albedo_img := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	var rough_img := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	var height_img := Image.create_empty(size, size, false, Image.FORMAT_L8)

	for y in range(size):
		for x in range(size):
			var u := float(x) / float(size)
			var v := float(y) / float(size)
			var nx := n1.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
			var ny := n2.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
			var a := 0.85
			var r := 0.55
			var h := nx

			match preset:
				"concrete":
					var slab_x := 1.0 if (x % 64 < 2) else 0.0
					var slab_y := 1.0 if (y % 64 < 2) else 0.0
					var seam := maxf(slab_x, slab_y)
					var crack := clampf((0.14 - ny) * 6.0, 0.0, 1.0) * 0.55
					h = clampf(nx * 0.72 + ny * 0.28 - seam * 0.42 - crack * 0.3, 0.0, 1.0)
					a = clampf(0.72 + nx * 0.28 - seam * 0.34 - crack * 0.28, 0.25, 1.0)
					r = clampf(0.42 + nx * 0.38 + seam * 0.25, 0.15, 0.95)
				"stone":
					var block_seam := clampf((0.12 - ny) * 8.0, 0.0, 1.0)
					h = clampf(nx * 0.58 + ny * 0.42 - block_seam * 0.5, 0.0, 1.0)
					a = clampf(0.65 + nx * 0.35 - block_seam * 0.38, 0.22, 1.0)
					r = clampf(0.55 + nx * 0.32 + block_seam * 0.2, 0.25, 0.95)
				"fabric":
					var weave := 0.5 + 0.5 * sin(u * TAU * 48.0) * sin(v * TAU * 48.0)
					h = clampf(nx * 0.45 + weave * 0.55, 0.0, 1.0)
					a = clampf(0.82 + (weave - 0.5) * 0.14 + (nx - 0.5) * 0.18, 0.55, 1.0)
					r = clampf(0.74 + weave * 0.18, 0.5, 0.98)
				"metal":
					var brush := 0.5 + 0.5 * sin(v * TAU * 36.0 + nx * 4.5)
					var scratch := clampf(absf(n1.get_noise_2d(float(x) * 3.0, float(y) * 0.4)), 0.0, 1.0)
					h = clampf(brush * 0.45 + scratch * 0.55, 0.0, 1.0)
					a = clampf(0.8 + brush * 0.16 - scratch * 0.14, 0.5, 1.0)
					r = clampf(0.22 + scratch * 0.42, 0.08, 0.85)
				"wood":
					var grain := 0.5 + 0.5 * sin(u * TAU * 10.0 + nx * 9.0)
					h = clampf(grain * 0.65 + nx * 0.35, 0.0, 1.0)
					a = clampf(0.68 + grain * 0.32, 0.38, 1.0)
					r = clampf(0.6 + (1.0 - grain) * 0.32, 0.35, 0.95)
				"snow":
					var drift := nx * 0.78 + 0.22 * sin(u * TAU * 2.0 + v * TAU * 1.5)
					var sparkle := 1.0 if ny > 0.94 else 0.0
					h = clampf(drift, 0.0, 1.0)
					a = clampf(0.86 + drift * 0.12 + sparkle * 0.08, 0.72, 1.0)
					r = clampf(0.72 - sparkle * 0.55 - (1.0 - drift) * 0.15, 0.12, 0.95)
				_:
					var grit := nx * 0.7 + ny * 0.3
					h = grit
					a = 0.74 + grit * 0.26
					r = 0.48 + grit * 0.42

			albedo_img.set_pixel(x, y, Color(a, a, a, 1.0))
			rough_img.set_pixel(x, y, Color(r, r, r, 1.0))
			height_img.set_pixel(x, y, Color(h, h, h, 1.0))

	albedo_img.generate_mipmaps()
	rough_img.generate_mipmaps()
	height_img.bump_map_to_normal_map(3.2 if preset in ["concrete", "stone"] else 1.8)
	height_img.generate_mipmaps()

	var result := {
		"albedo": ImageTexture.create_from_image(albedo_img),
		"normal": ImageTexture.create_from_image(height_img),
		"roughness": ImageTexture.create_from_image(rough_img),
	}
	_cache[preset] = result
	return result


static func make_material(
	color: Color,
	preset: String = "concrete",
	roughness: float = 0.55,
	metallic: float = 0.0,
	uv_scale: Vector2 = Vector2(2.0, 2.0),
	rim_color: Color = Color("#5cff8f"),
	rim_strength: float = 0.22,
	emission_color: Color = Color.BLACK,
	emission_energy: float = 0.0
) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = _get_pbr_shader()
	var tex := _get_textures(preset)
	mat.set_shader_parameter("albedo_color", color)
	mat.set_shader_parameter("albedo_tex", tex["albedo"])
	mat.set_shader_parameter("use_albedo_tex", true)
	mat.set_shader_parameter("normal_tex", tex["normal"])
	mat.set_shader_parameter("use_normal_tex", true)
	mat.set_shader_parameter("normal_depth", 1.25 if preset in ["concrete", "stone"] else 0.72)
	mat.set_shader_parameter("roughness_tex", tex["roughness"])
	mat.set_shader_parameter("use_roughness_tex", true)
	mat.set_shader_parameter("roughness_val", roughness)
	mat.set_shader_parameter("metallic_val", metallic)
	mat.set_shader_parameter("uv_scale", uv_scale)
	mat.set_shader_parameter("rim_color", rim_color)
	mat.set_shader_parameter("rim_strength", rim_strength)
	mat.set_shader_parameter("emission_color", emission_color)
	mat.set_shader_parameter("emission_energy", emission_energy)
	return mat


static func load_first_existing_texture(paths: Array[String]) -> Texture2D:
	for path: String in paths:
		if not path.is_empty() and ResourceLoader.exists(path):
			var res: Resource = load(path)
			if res is Texture2D:
				return res as Texture2D
	return null


static func _get_pbr_shader() -> Shader:
	if _pbr_shader == null:
		_pbr_shader = load("res://shaders/stylized_pbr.gdshader")
	return _pbr_shader


static func make_fresnel_rim_material(
	rim_color: Color = Color("#88ccff"), rim_strength: float = 0.50, rim_power: float = 3.0
) -> ShaderMaterial:
	if _fresnel_rim_shader == null:
		_fresnel_rim_shader = load("res://shaders/fresnel_rim_pass.gdshader")
	var mat := ShaderMaterial.new()
	mat.shader = _fresnel_rim_shader
	mat.set_shader_parameter("rim_color", rim_color)
	mat.set_shader_parameter("rim_strength", rim_strength)
	mat.set_shader_parameter("rim_power", rim_power)
	mat.set_meta("is_fresnel_rim", true)
	return mat


static func apply_fresnel_rim_to_hierarchy(
	root: Node3D,
	rim_color: Color = Color("#88ccff"),
	rim_strength: float = 0.50,
	out_rim_mats: Array[ShaderMaterial] = []
) -> void:
	if root == null or rim_strength <= 0.0:
		return
	var pbr_shader: Shader = _get_pbr_shader()
	var meshes: Array[Node] = root.find_children("*", "MeshInstance3D", true, false)
	for node: Node in meshes:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		var surf_count: int = mi.mesh.get_surface_count()
		for s: int in range(surf_count):
			var cur_mat: Material = mi.get_active_material(s)
			if cur_mat == null:
				continue
			if cur_mat is ShaderMaterial and cur_mat.shader == pbr_shader:
				if not out_rim_mats.has(cur_mat as ShaderMaterial):
					out_rim_mats.append(cur_mat as ShaderMaterial)
				continue
			var mat_copy: Material = cur_mat.duplicate() as Material
			if mat_copy == null:
				continue
			var rim_pass: ShaderMaterial = make_fresnel_rim_material(rim_color, rim_strength, 3.0)
			if mat_copy.next_pass != null and not bool(mat_copy.next_pass.get_meta("is_fresnel_rim", false)):
				rim_pass.next_pass = mat_copy.next_pass
			mat_copy.next_pass = rim_pass
			mi.set_surface_override_material(s, mat_copy)
			out_rim_mats.append(rim_pass)


static func apply_studio_glb_pbr_overrides(
	root: Node3D,
	albedo_tex: Texture2D = null,
	normal_tex: Texture2D = null,
	orm_tex: Texture2D = null,
	cast_shadow_mode: int = -1,
	rim_color: Color = Color("#66ff9e"),
	rim_strength: float = 0.38,
	with_outline: bool = true,
	outline_material: Material = null,
	outline_enabled: bool = false,
	emissive_mask_tex: Texture2D = null,
	out_emissive_mats: Array = []
) -> Array[ShaderMaterial]:
	var created_mats: Array[ShaderMaterial] = []
	if root == null:
		return created_mats

	var pbr_shader: Shader = _get_pbr_shader()
	var meshes: Array[Node] = root.find_children("*", "MeshInstance3D", true, false)
	for node: Node in meshes:
		var mi: MeshInstance3D = node as MeshInstance3D
		if mi == null or mi.mesh == null:
			continue
		if cast_shadow_mode >= 0:
			mi.cast_shadow = cast_shadow_mode as GeometryInstance3D.ShadowCastingSetting
		var surf_count: int = mi.mesh.get_surface_count()
		for s: int in range(surf_count):
			var cur_mat: Material = mi.get_active_material(s)
			if cur_mat is ShaderMaterial and (cur_mat as ShaderMaterial).shader == pbr_shader:
				var existing_sm: ShaderMaterial = cur_mat as ShaderMaterial
				if emissive_mask_tex != null:
					existing_sm.set_shader_parameter("emission_mask_tex", emissive_mask_tex)
					existing_sm.set_shader_parameter("use_emission_mask_tex", true)
					if not out_emissive_mats.has(existing_sm):
						out_emissive_mats.append(existing_sm)
				existing_sm.set_meta("supports_outline", with_outline)
				if with_outline and outline_enabled and outline_material != null:
					existing_sm.next_pass = outline_material
				created_mats.append(existing_sm)
				continue

			var base_col: Color = Color.WHITE
			var rough_val: float = 1.0
			var metal_val: float = 1.0
			var normal_depth: float = 1.0
			var emb_albedo: Texture2D = null
			var emb_normal: Texture2D = null
			var emb_orm: Texture2D = null
			var emb_em_tex: Texture2D = null
			var emb_em_col: Color = Color.BLACK
			var emb_em_en: float = 0.0

			if cur_mat is BaseMaterial3D:
				var bm: BaseMaterial3D = cur_mat as BaseMaterial3D
				base_col = bm.albedo_color
				rough_val = bm.roughness
				metal_val = bm.metallic
				emb_albedo = bm.albedo_texture
				if bm.normal_enabled and bm.normal_texture != null:
					emb_normal = bm.normal_texture
					normal_depth = bm.normal_scale
				if bm.roughness_texture != null:
					emb_orm = bm.roughness_texture
				elif bm.metallic_texture != null:
					emb_orm = bm.metallic_texture
				elif bm.ao_texture != null:
					emb_orm = bm.ao_texture
				emb_em_tex = bm.emission_texture
				if bm.emission_enabled:
					emb_em_col = bm.emission
					emb_em_en = maxf(bm.emission_energy_multiplier, 1.0)

			var has_2k_albedo: bool = emb_albedo != null and emb_albedo.get_width() >= 2048
			var eff_albedo: Texture2D = (
				emb_albedo if has_2k_albedo else (albedo_tex if albedo_tex != null else emb_albedo)
			)
			var eff_normal: Texture2D = (
				emb_normal
				if (emb_normal != null and emb_normal.get_width() >= 2048)
				else (normal_tex if normal_tex != null else emb_normal)
			)
			var eff_orm: Texture2D = (
				emb_orm
				if (emb_orm != null and emb_orm.get_width() >= 2048)
				else (orm_tex if orm_tex != null else emb_orm)
			)

			var sm: ShaderMaterial = ShaderMaterial.new()
			sm.shader = pbr_shader
			sm.set_shader_parameter("albedo_color", base_col)
			sm.set_shader_parameter("uv_scale", Vector2(1.0, 1.0))

			if eff_albedo != null:
				sm.set_shader_parameter("albedo_tex", eff_albedo)
				sm.set_shader_parameter("use_albedo_tex", true)
			else:
				sm.set_shader_parameter("use_albedo_tex", false)

			if eff_normal != null:
				sm.set_shader_parameter("normal_tex", eff_normal)
				sm.set_shader_parameter("use_normal_tex", true)
				sm.set_shader_parameter("normal_depth", normal_depth)
			else:
				sm.set_shader_parameter("use_normal_tex", false)

			if eff_orm != null:
				# Convenzione ORM impacchettata: R=AO, G=Roughness, B=Metallic
				sm.set_shader_parameter("orm_tex", eff_orm)
				sm.set_shader_parameter("use_orm_tex", true)
				sm.set_shader_parameter("use_roughness_tex", false)
				sm.set_shader_parameter("ao_strength", 1.0)
				sm.set_shader_parameter("roughness_val", rough_val)
				sm.set_shader_parameter("metallic_val", metal_val)
			else:
				sm.set_shader_parameter("use_orm_tex", false)
				sm.set_shader_parameter("use_roughness_tex", false)
				sm.set_shader_parameter("roughness_val", rough_val)
				sm.set_shader_parameter("metallic_val", metal_val)

			if emb_em_tex != null:
				sm.set_shader_parameter("emission_tex", emb_em_tex)
				sm.set_shader_parameter("use_emission_tex", true)
				var em_tint: Color = emb_em_col if (emb_em_col.r + emb_em_col.g + emb_em_col.b > 0.001) else Color.WHITE
				sm.set_shader_parameter("emission_color", em_tint)
				sm.set_shader_parameter("emission_energy", maxf(emb_em_en, 1.0))
			else:
				sm.set_shader_parameter("use_emission_tex", false)
				sm.set_shader_parameter("emission_color", emb_em_col)
				sm.set_shader_parameter("emission_energy", emb_em_en)

			if emissive_mask_tex != null:
				sm.set_shader_parameter("emission_mask_tex", emissive_mask_tex)
				sm.set_shader_parameter("use_emission_mask_tex", true)
				if not out_emissive_mats.has(sm):
					out_emissive_mats.append(sm)
			else:
				sm.set_shader_parameter("use_emission_mask_tex", false)

			var eff_rim_str: float = rim_strength if emb_em_en <= 0.0 else 0.12
			sm.set_shader_parameter("rim_color", rim_color)
			sm.set_shader_parameter("rim_strength", eff_rim_str)

			var outline_flag: bool = with_outline and emb_em_en <= 0.0
			sm.set_meta("supports_outline", outline_flag)
			if outline_flag and outline_enabled and outline_material != null:
				sm.next_pass = outline_material

			mi.set_surface_override_material(s, sm)
			created_mats.append(sm)

	return created_mats
