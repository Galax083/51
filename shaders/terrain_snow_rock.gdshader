shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Shader PBR per terreno artico/vulcanico post-nucleare di Nuovo Mondo:
// mescola neve granulosa sulle zone piatte, roccia basaltica sui pendii
// e asfalto ghiacciato/crepato lungo la strada centrale (|x| < 4.8, -66 < z < 22).

varying vec3 v_world_pos;
varying vec3 v_world_normal;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.53);
	return fract(p.x * p.y);
}

float noise2d(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

float fbm3(vec2 p) {
	float v = 0.0;
	float amp = 0.5;
	for (int i = 0; i < 3; i++) {
		v += amp * noise2d(p);
		p = p * 2.07 + vec2(13.1, 7.7);
		amp *= 0.5;
	}
	return v;
}

vec3 noise2d_grad(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	vec2 du = 6.0 * f * (1.0 - f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	float val = mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
	vec2 grad = du * vec2(
		(b - a) + (a - b - c + d) * u.y,
		(c - a) + (a - b - c + d) * u.x
	);
	return vec3(val, grad.x, grad.y);
}

vec3 fbm2_grad(vec2 p) {
	vec3 g1 = noise2d_grad(p);
	vec2 p2 = p * 2.07 + vec2(13.1, 7.7);
	vec3 g2 = noise2d_grad(p2);
	return vec3(
		g1.x * 0.5 + g2.x * 0.25,
		g1.y * 0.5 + g2.y * 0.25 * 2.07,
		g1.z * 0.5 + g2.z * 0.25 * 2.07
	);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec2 wp = v_world_pos.xz;
	float n_macro = fbm3(wp * 0.085);
	vec3 micro_g = fbm2_grad(wp * 0.65);
	float n_micro = micro_g.x;
	float n_fine = noise2d(wp * 3.8);

	// Base neve post-nucleare leggermente cinerea con creste ghiacciate
	vec3 snow_col = mix(vec3(0.56, 0.63, 0.68), vec3(0.76, 0.82, 0.88), n_macro * 0.7 + n_micro * 0.3);
	snow_col = mix(snow_col, vec3(0.42, 0.49, 0.55), smoothstep(0.65, 0.92, n_micro) * 0.25);

	// Roccia basaltica scura sui pendii e sulle creste alte
	vec3 rock_col = mix(vec3(0.09, 0.11, 0.13), vec3(0.22, 0.24, 0.27), n_macro * 0.6 + n_micro * 0.4);
	float slope = clamp(v_world_normal.y, 0.0, 1.0);
	float rock_mask = 1.0 - smoothstep(0.74, 0.89, slope + (n_micro - 0.5) * 0.08);
	float elev_rock = smoothstep(5.5, 11.0, v_world_pos.y) * 0.65;
	rock_mask = clamp(max(rock_mask, elev_rock), 0.0, 1.0);

	vec3 col = mix(snow_col, rock_col, rock_mask);
	float rough = mix(0.62, 0.88, rock_mask);
	float metal = mix(0.04, 0.08, rock_mask);

	// Strada centrale in asfalto ghiacciato/crepato con doppia linea centrale consumata
	float road_x = abs(v_world_pos.x);
	float in_road_z = smoothstep(-68.0, -62.0, v_world_pos.z) * (1.0 - smoothstep(18.0, 24.0, v_world_pos.z));
	float road_mask = (1.0 - smoothstep(3.8, 5.1, road_x + (n_micro - 0.5) * 0.7)) * in_road_z;

	if (road_mask > 0.01) {
		vec3 asphalt = mix(vec3(0.08, 0.09, 0.10), vec3(0.16, 0.18, 0.20), n_micro);
		// Crepe e chiazze di ghiaccio (riusa macro/micro senza ulteriore fbm)
		float crack = smoothstep(0.78, 0.90, abs(noise2d(wp * 0.55) - 0.5) * 2.0);
		float ice_patch = smoothstep(0.56, 0.80, n_macro * 0.65 + n_micro * 0.35);
		asphalt = mix(asphalt, vec3(0.32, 0.42, 0.48), ice_patch * 0.55);
		asphalt *= (1.0 - crack * 0.42);
		// Strisce centrali giallastre sbiadite
		float stripe_line = (1.0 - smoothstep(0.09, 0.16, abs(road_x - 0.20))) * step(0.38, fract(v_world_pos.z * 0.25));
		float edge_line = 1.0 - smoothstep(0.08, 0.15, abs(road_x - 3.35));
		float paint_fade = clamp(0.45 + n_micro * 0.5, 0.0, 1.0);
		asphalt = mix(asphalt, vec3(0.76, 0.62, 0.26), clamp((stripe_line * 0.85 + edge_line * 0.45) * paint_fade, 0.0, 0.85));

		col = mix(col, asphalt, road_mask);
		rough = mix(rough, mix(0.78, 0.20, ice_patch), road_mask);
		metal = mix(metal, 0.16 * ice_patch, road_mask);
	}

	// Micro-bump analitico da fbm2_grad (elimina 3 fbm() extra per pixel)
	vec3 perturbed = normalize(vec3(-micro_g.y * 0.65, 1.0, -micro_g.z * 0.65));
	float snow_glint = smoothstep(0.86, 0.98, n_fine) * (1.0 - rock_mask) * (1.0 - road_mask);

	ALBEDO = col;
	ROUGHNESS = clamp(rough + (n_fine - 0.5) * 0.08 - snow_glint * 0.28, 0.15, 0.96);
	METALLIC = metal;
	SPECULAR = mix(0.45, 0.65, road_mask) + snow_glint * 0.22;
	NORMAL = normalize((VIEW_MATRIX * vec4(normalize(v_world_normal + perturbed * 0.24), 0.0)).xyz);
}
