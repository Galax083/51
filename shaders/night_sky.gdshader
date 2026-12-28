shader_type sky;

uniform vec3 sky_top : source_color = vec3(0.015, 0.03, 0.065);
uniform vec3 sky_mid : source_color = vec3(0.04, 0.08, 0.14);
uniform vec3 horizon_col : source_color = vec3(0.11, 0.19, 0.26);
uniform vec3 moon_dir = vec3(-0.35, 0.42, -0.84);
uniform vec3 moon_color : source_color = vec3(0.84, 0.92, 1.0);
uniform vec3 aurora_color : source_color = vec3(0.16, 0.72, 0.44);
uniform float aurora_strength : hint_range(0.0, 1.0) = 0.28;

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453123);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	return mix(
		mix(hash(i + vec2(0.0, 0.0)), hash(i + vec2(1.0, 0.0)), u.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), u.x),
		u.y
	);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.5;
	for (int i = 0; i < 4; i++) {
		v += a * noise(p);
		p *= 2.05;
		a *= 0.5;
	}
	return v;
}

void sky() {
	vec3 d = normalize(EYEDIR);
	float h = clamp(d.y, 0.0, 1.0);
	vec3 col = mix(horizon_col, sky_mid, smoothstep(0.0, 0.26, h));
	col = mix(col, sky_top, smoothstep(0.22, 0.78, h));

	// Nuvole basse illuminate dall'orizzonte, aurora e stelle solo nel pass visibile (no rebake cubemap)
	if (!AT_CUBEMAP_PASS && d.y > 0.01) {
		vec2 cuv = d.xz / (d.y + 0.18) * 1.6 + vec2(TIME * 0.008, -TIME * 0.004);
		float cl = fbm(cuv);
		col = mix(col, col * 1.45 + horizon_col * 0.25, smoothstep(0.45, 0.78, cl) * smoothstep(0.01, 0.25, d.y) * 0.5);

		// Aurora radioattiva tenue
		float aur = fbm(vec2(d.x * 3.5 + TIME * 0.015, d.z * 2.0 - TIME * 0.01));
		float band = smoothstep(0.55, 0.90, aur) * exp(-pow((h - 0.34) * 5.0, 2.0));
		col += aurora_color * band * aurora_strength;

		// Stelle nitide
		vec2 suv = floor(d.xz / (d.y + 0.12) * 120.0);
		float star = hash(suv);
		if (star > 0.992) {
			float twinkle = 0.65 + 0.35 * sin(TIME * 3.0 + star * 90.0);
			col += vec3(0.9, 0.95, 1.0) * smoothstep(0.06, 0.3, h) * twinkle * 1.6;
		}
	}

	// Luna e alone volumetrico
	vec3 md = normalize(moon_dir);
	float m_dot = max(dot(d, md), 0.0);
	float halo = pow(m_dot, 12.0) * 0.32 + pow(m_dot, 96.0) * 0.65;
	float disc = smoothstep(0.9985, 0.9993, m_dot) * 2.8;
	col += moon_color * (halo + disc);

	COLOR = col;
}
