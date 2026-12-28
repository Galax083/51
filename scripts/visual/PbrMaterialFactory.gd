class_name PbrMaterialFactory
extends RefCounted

## Generatore procedurale di mappe PBR seamless (Albedo + Normal + Roughness)
## a 128px con caching shader per eliminare l'aspetto piatto e velocizzare il caricamento.

static var _cache: Dictionary = {}
static var _pbr_shader: Shader = null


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

	var albedo_img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var rough_img := Image.create(size, size, false, Image.FORMAT_RGBA8)
	var height_img := Image.create(size, size, false, Image.FORMAT_L8)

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
	if _pbr_shader == null:
		_pbr_shader = load("res://shaders/stylized_pbr.gdshader")
	mat.shader = _pbr_shader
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
