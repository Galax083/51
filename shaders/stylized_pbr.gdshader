shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform vec4 albedo_color : source_color = vec4(1.0);
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_albedo_tex = false;
uniform vec2 uv_scale = vec2(1.0, 1.0);

uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_normal_tex = false;
uniform float normal_depth : hint_range(0.0, 3.0) = 1.0;

uniform sampler2D roughness_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_roughness_tex = false;
uniform float roughness_val : hint_range(0.0, 1.0) = 0.52;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.0;

uniform sampler2D orm_tex : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_orm_tex = false;
uniform float ao_strength : hint_range(0.0, 2.0) = 1.0;

uniform vec4 emission_color : source_color = vec4(0.0);
uniform sampler2D emission_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool use_emission_tex = false;
uniform float emission_energy : hint_range(0.0, 8.0) = 0.0;
uniform sampler2D emission_mask_tex : hint_default_black, filter_linear_mipmap, repeat_enable;
uniform bool use_emission_mask_tex = false;

uniform vec4 rim_color : source_color = vec4(0.55, 0.95, 0.72, 1.0);
uniform float rim_strength : hint_range(0.0, 2.5) = 0.42;
uniform float rim_power : hint_range(1.0, 8.0) = 3.2;

uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 status_color : source_color = vec4(0.0);
uniform float status_intensity : hint_range(0.0, 1.0) = 0.0;

uniform float cel_strength : hint_range(0.0, 1.0) = 0.42;
uniform float cel_bands : hint_range(2.0, 5.0) = 3.0;
uniform float cel_rim_boost : hint_range(0.0, 2.0) = 0.65;

void fragment() {
	vec2 uv = UV * uv_scale;
	vec3 base = albedo_color.rgb;
	if (use_albedo_tex) {
		base *= texture(albedo_tex, uv).rgb;
	}

	if (use_normal_tex) {
		NORMAL_MAP = texture(normal_tex, uv).rgb;
		NORMAL_MAP_DEPTH = normal_depth;
	}

	float rough = roughness_val;
	float metal = metallic_val;
	if (use_orm_tex) {
		vec3 orm = texture(orm_tex, uv).rgb;
		AO = clamp(mix(1.0, orm.r, ao_strength), 0.0, 1.0);
		rough = clamp(orm.g * roughness_val, 0.04, 1.0);
		metal = clamp(orm.b * metallic_val, 0.0, 1.0);
	} else if (use_roughness_tex) {
		rough = clamp(roughness_val * (0.65 + texture(roughness_tex, uv).r * 0.7), 0.05, 1.0);
	}

	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), rim_power);
	vec3 rim = rim_color.rgb * fresnel * rim_strength;

	vec3 status_glow = status_color.rgb * status_intensity * (0.45 + 0.55 * fresnel) * (0.8 + 0.2 * sin(TIME * 8.0));
	vec3 flash = vec3(1.0, 0.96, 0.9) * hit_flash * 2.2;

	vec3 em_base = emission_color.rgb;
	if (use_emission_tex) {
		em_base *= texture(emission_tex, uv).rgb;
	}

	ALBEDO = mix(base, vec3(1.0), hit_flash * 0.85);
	ROUGHNESS = rough;
	METALLIC = metal;
	vec3 emission_contrib = em_base * emission_energy;
	if (use_emission_mask_tex) {
		emission_contrib *= texture(emission_mask_tex, uv).rgb;
	}
	EMISSION = emission_contrib + rim + status_glow + flash;
}

void light() {
	float ndotl = max(dot(NORMAL, LIGHT), 0.0);
	float quant = floor(ndotl * cel_bands + 0.35) / cel_bands;
	float cel_lit = mix(ndotl, quant, cel_strength);
	DIFFUSE_LIGHT += ALBEDO * LIGHT_COLOR * (ATTENUATION * cel_lit * 0.318309886);

	vec3 half_v = normalize(LIGHT + VIEW);
	float spec_dot = max(dot(NORMAL, half_v), 0.0);
	float spec_band = smoothstep(0.62, 0.72, pow(spec_dot, mix(6.0, 48.0, 1.0 - ROUGHNESS)));
	float rim_mask = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * (spec_band * 0.28 + rim_mask * ndotl * cel_rim_boost * 0.16);
}
