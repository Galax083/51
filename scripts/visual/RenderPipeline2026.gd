class_name RenderPipeline2026
extends RefCounted

## Pipeline di rendering unificata v1.2 (Godot 4.8 Forward+).
## Centralizza WorldEnvironment (AgX/ACES, SSIL, SSAO, VolumetricFog, Glow HDR, SDFGI/LightmapGI),
## occluder architettonici, visibility range e tetto rigido alle luci con ombra attiva.

const MAX_SHADOW_LIGHTS_ARENA: int = 1
const MAX_SHADOW_LIGHTS_SCENE: int = 1
const MAX_FOG_DENSITY: float = 0.022
const MAX_DIR_SHADOW_DIST: float = 48.0
const COMPACT_DIR_SHADOW_DIST: float = 28.0
const ARENA_RENDER_PROFILES: Dictionary = {
	"parcheggio_slug":
	{
		"gi_mode": "lightmap",
		"tonemap": "agx",
		"fog_density": 0.009,
		"sky_top": Color("#050916"),
		"sky_horizon": Color("#1a2438"),
		"ambient_energy": 0.46,
		"fog_color": Color("#151e2c"),
	},
	"waiting_room":
	{
		"gi_mode": "sdfgi",
		"tonemap": "agx",
		"fog_density": 0.010,
		"sky_top": Color("#040914"),
		"sky_horizon": Color("#142420"),
		"ambient_energy": 0.48,
		"fog_color": Color("#13221c"),
	},
	"sala_attesa":
	{
		"gi_mode": "sdfgi",
		"tonemap": "agx",
		"fog_density": 0.016,
		"bg_color": Color("#07080a"),
		"ambient_color": Color("#221214"),
		"ambient_energy": 0.50,
		"fog_color": Color("#181a1e"),
	},
	"owl_cave_arena":
	{
		"gi_mode": "sdfgi",
		"tonemap": "agx",
		"fog_density": 0.014,
		"bg_color": Color("#0c0908"),
		"ambient_color": Color("#291c14"),
		"ambient_energy": 0.56,
		"fog_color": Color("#24150e"),
	},
	"monastero_shadowslug":
	{
		"gi_mode": "sdfgi",
		"tonemap": "agx",
		"fog_density": 0.008,
		"bg_color": Color("#13110e"),
		"ambient_color": Color("#3a3228"),
		"ambient_energy": 0.62,
		"fog_color": Color("#2c2720"),
	},
	"sparkwood_esterna":
	{
		"gi_mode": "lightmap",
		"tonemap": "agx",
		"fog_density": 0.010,
		"sky_top": Color("#050b1d"),
		"sky_horizon": Color("#1c2e4a"),
		"ambient_energy": 0.50,
		"fog_color": Color("#162336"),
	},
	"silence_forest":
	{
		"gi_mode": "sdfgi",
		"tonemap": "agx",
		"fog_density": 0.015,
		"sky_top": Color("#050d14"),
		"sky_horizon": Color("#1a3038"),
		"ambient_energy": 0.48,
		"fog_color": Color("#182c32"),
	},
	"ny_piazza_centrale":
	{
		"gi_mode": "lightmap",
		"tonemap": "agx",
		"fog_density": 0.007,
		"sky_top": Color("#060b1c"),
		"sky_horizon": Color("#222d44"),
		"ambient_energy": 0.54,
		"fog_color": Color("#1c2434"),
	},
	"ny_cimitero":
	{
		"gi_mode": "sdfgi",
		"tonemap": "agx",
		"fog_density": 0.013,
		"sky_top": Color("#050816"),
		"sky_horizon": Color("#1c2236"),
		"ambient_energy": 0.46,
		"fog_color": Color("#1a1e2a"),
	},
	"ny_madonnina":
	{
		"gi_mode": "lightmap",
		"tonemap": "agx",
		"fog_density": 0.011,
		"sky_top": Color("#040814"),
		"sky_horizon": Color("#162230"),
		"ambient_energy": 0.48,
		"fog_color": Color("#15202c"),
	},
}


static func get_preset_max_shadow_lights(preset: String = "") -> int:
	var p: String = preset.to_lower()
	if p.is_empty() and has_class_gamestate():
		p = str(GameState.graphics_preset).to_lower()
	match p:
		"high":
			return 2
		"ultra":
			return 3
		_:
			return 1


static func get_arena_profile(arena_id: String) -> Dictionary:
	if ARENA_RENDER_PROFILES.has(arena_id):
		return ARENA_RENDER_PROFILES[arena_id]
	return ARENA_RENDER_PROFILES["owl_cave_arena"]


static func create_environment(cfg: Dictionary = {}) -> Environment:
	var env := Environment.new()
	var use_sky := bool(cfg.get("use_sky", false))
	var bg_col: Color = cfg.get("bg_color", Color("#050908"))
	var amb_col: Color = cfg.get("ambient_color", Color("#162320"))
	var amb_en: float = float(cfg.get("ambient_energy", 0.50))
	var fog_col: Color = cfg.get("fog_color", Color("#122026"))
	var fog_den: float = clampf(float(cfg.get("fog_density", 0.012)), 0.0, MAX_FOG_DENSITY)
	var gi_mode := str(cfg.get("gi_mode", "sdfgi")).to_lower()
	var tonemap_def := str(cfg.get("tonemap", "agx")).to_lower()
	var is_preview := bool(cfg.get("is_preview", false))

	if use_sky:
		var sky_top: Color = cfg.get("sky_top", bg_col)
		var sky_horizon: Color = cfg.get("sky_horizon", amb_col)
		var sky_mat := ShaderMaterial.new()
		sky_mat.shader = load("res://shaders/night_sky.gdshader")
		sky_mat.set_shader_parameter("sky_top", sky_top)
		sky_mat.set_shader_parameter("sky_mid", sky_top.lerp(sky_horizon, 0.45))
		sky_mat.set_shader_parameter("horizon_col", sky_horizon)
		var sky := Sky.new()
		sky.sky_material = sky_mat
		sky.process_mode = cfg.get("sky_process_mode", Sky.PROCESS_MODE_QUALITY)
		if cfg.has("sky_radiance_size"):
			sky.radiance_size = cfg.get("sky_radiance_size")
			env.set_meta("sky_radiance_size_override", true)
		else:
			sky.radiance_size = _get_default_sky_radiance_size()
		env.background_mode = Environment.BG_SKY
		env.sky = sky
		env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
		env.ambient_light_energy = amb_en
	else:
		env.background_mode = Environment.BG_COLOR
		env.background_color = bg_col
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = amb_col
		env.ambient_light_energy = amb_en

	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 1.08

	# Calibrated HDR Glow
	env.glow_normalized = false
	env.glow_intensity = 0.68
	env.glow_strength = 0.92
	env.glow_bloom = 0.18
	env.glow_hdr_threshold = 1.05
	env.glow_blend_mode = Environment.GLOW_BLEND_MODE_SOFTLIGHT

	# SSAO & SSIL
	env.ssao_radius = 1.25
	env.ssao_intensity = 1.85
	env.ssil_radius = 3.5
	env.ssil_intensity = 0.75
	env.ssil_sharpness = 0.92

	# Lightweight Volumetric Fog
	env.volumetric_fog_albedo = fog_col
	env.volumetric_fog_density = fog_den
	env.volumetric_fog_emission = fog_col * 0.14
	env.volumetric_fog_emission_energy = 0.42
	env.volumetric_fog_anisotropy = 0.60
	env.volumetric_fog_length = 32.0
	env.volumetric_fog_temporal_reprojection_enabled = true

	# SDFGI baseline tuning (active only when gi_mode == "sdfgi" and not preview)
	env.sdfgi_cascades = 2
	env.sdfgi_min_cell_size = 0.40
	env.sdfgi_use_occlusion = false
	env.sdfgi_bounce_feedback = 0.40
	env.sdfgi_energy = 0.85

	env.set_meta("gi_mode", gi_mode)
	env.set_meta("tonemap_default", tonemap_def)
	env.set_meta("is_preview", is_preview)

	apply_environment_settings(env)
	return env


static func apply_environment_settings(env: Environment) -> void:
	if env == null:
		return
	var is_preview := bool(env.get_meta("is_preview", false))
	var gi_mode := str(env.get_meta("gi_mode", "sdfgi"))
	var tmode := str(GameState.tonemap_mode).to_lower()
	if tmode != "agx" and tmode != "aces":
		tmode = str(env.get_meta("tonemap_default", "agx")).to_lower()

	if tmode == "aces":
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		env.tonemap_exposure = 1.12
	else:
		env.tonemap_mode = Environment.TONE_MAPPER_AGX
		env.tonemap_exposure = 1.08

	env.glow_enabled = GameState.bloom_enabled
	env.ssao_enabled = (not is_preview) and GameState.ssao_enabled
	env.ssil_enabled = (not is_preview) and GameState.ssil_enabled
	env.volumetric_fog_enabled = (not is_preview) and GameState.volumetric_fog_enabled
	env.sdfgi_enabled = (not is_preview) and (gi_mode == "sdfgi") and GameState.sdfgi_enabled
	if env.sky != null and not bool(env.get_meta("sky_radiance_size_override", false)):
		env.sky.radiance_size = _get_default_sky_radiance_size()


static func _get_default_sky_radiance_size() -> Sky.RadianceSize:
	if has_class_gamestate() and str(GameState.graphics_preset).to_lower() == "low":
		return Sky.RADIANCE_SIZE_64
	return Sky.RADIANCE_SIZE_128


static func attach_arena_gi_nodes(root: Node3D, env: Environment, arena_id: String) -> void:
	if root == null or env == null:
		return
	var profile := get_arena_profile(arena_id)
	var gi_mode := str(profile.get("gi_mode", "sdfgi"))
	env.set_meta("gi_mode", gi_mode)
	apply_environment_settings(env)

	var existing := root.get_node_or_null("ArenaLightmapGI")
	if gi_mode == "lightmap":
		if existing == null:
			var lm := LightmapGI.new()
			lm.name = "ArenaLightmapGI"
			lm.quality = LightmapGI.BAKE_QUALITY_MEDIUM
			lm.bounces = 2
			lm.directional = true
			lm.use_denoiser = true
			lm.max_texture_size = 2048
			root.add_child(lm)
	elif existing != null:
		existing.queue_free()


static func add_box_occluder(
	parent: Node3D, node_name: String, size: Vector3, pos: Vector3, rot_deg: Vector3 = Vector3.ZERO
) -> OccluderInstance3D:
	var occ := OccluderInstance3D.new()
	occ.name = node_name
	var box := BoxOccluder3D.new()
	box.size = size
	occ.occluder = box
	occ.position = pos
	occ.rotation_degrees = rot_deg
	parent.add_child(occ)
	return occ


static func apply_visibility_range(root: Node, range_end: float, fade_margin: float = 8.0) -> void:
	if root is MeshInstance3D:
		var mi := root as MeshInstance3D
		if mi.visibility_range_end <= 0.0:
			mi.visibility_range_end = range_end
			mi.visibility_range_end_margin = fade_margin
			mi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
	for child in root.get_children():
		apply_visibility_range(child, range_end, fade_margin)


static func _collect_lights(node: Node, out_lights: Array[Light3D]) -> void:
	if node is Light3D:
		out_lights.append(node as Light3D)
	for child in node.get_children():
		_collect_lights(child, out_lights)


static func _light_priority(light: Light3D) -> int:
	if light is DirectionalLight3D:
		return 3
	if light is SpotLight3D:
		return 2
	return 1


static func enforce_shadow_light_budget(root: Node, max_shadow_lights: int = MAX_SHADOW_LIGHTS_ARENA) -> Dictionary:
	var lights: Array[Light3D] = []
	_collect_lights(root, lights)

	# Keep directional shadow cascades bounded for predictable Forward+ frame time
	var preset_id: String = str(GameState.graphics_preset).to_lower() if has_class_gamestate() else "medium"
	var use_orthogonal: bool = preset_id == "low" or preset_id == "medium"
	for l in lights:
		if l is DirectionalLight3D:
			var dl := l as DirectionalLight3D
			if use_orthogonal:
				dl.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
				dl.directional_shadow_max_distance = COMPACT_DIR_SHADOW_DIST
			else:
				dl.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
				dl.directional_shadow_max_distance = MAX_DIR_SHADOW_DIST
		elif l is OmniLight3D:
			var ol := l as OmniLight3D
			ol.omni_shadow_mode = OmniLight3D.SHADOW_DUAL_PARABOLOID

	var shadow_candidates: Array[Light3D] = []
	for l in lights:
		if l.shadow_enabled:
			shadow_candidates.append(l)

	shadow_candidates.sort_custom(
		func(a: Light3D, b: Light3D) -> bool:
			var pa := _light_priority(a)
			var pb := _light_priority(b)
			if pa != pb:
				return pa > pb
			return a.light_energy > b.light_energy
	)

	var kept := 0
	var clamped := 0
	for i in range(shadow_candidates.size()):
		var l := shadow_candidates[i]
		if i < max_shadow_lights:
			kept += 1
		else:
			l.shadow_enabled = false
			if l is OmniLight3D or l is SpotLight3D:
				l.distance_fade_enabled = true
				l.distance_fade_begin = 28.0
				l.distance_fade_length = 10.0
			clamped += 1

	return {
		"total_lights": lights.size(),
		"shadow_lights": kept,
		"clamped": clamped,
	}


static func count_active_shadow_lights(root: Node) -> int:
	if root == null:
		return 0
	var lights: Array[Light3D] = []
	_collect_lights(root, lights)
	var count := 0
	for l in lights:
		if l.visible and l.shadow_enabled:
			count += 1
	return count


static func configure_viewport(vp: Viewport) -> void:
	if vp == null:
		return
	vp.use_occlusion_culling = true
	if has_class_gamestate():
		var mode := str(GameState.scaling_3d_mode).to_lower()
		match mode:
			"bilinear":
				vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
			"fsr":
				vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR
			_:
				vp.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR2
		vp.scaling_3d_scale = clampf(GameState.scaling_3d_scale, 0.5, 1.0)
		match str(GameState.graphics_preset).to_lower():
			"low":
				vp.msaa_3d = Viewport.MSAA_DISABLED
				vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED
			"medium":
				vp.msaa_3d = Viewport.MSAA_DISABLED
				vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
			"high":
				vp.msaa_3d = Viewport.MSAA_4X
				vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
			"ultra":
				vp.msaa_3d = Viewport.MSAA_4X
				vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA
			_:
				vp.msaa_3d = Viewport.MSAA_DISABLED
				vp.screen_space_aa = Viewport.SCREEN_SPACE_AA_FXAA


static func has_class_gamestate() -> bool:
	return GameState != null
