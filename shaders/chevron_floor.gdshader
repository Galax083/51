shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 color_light : source_color = vec3(0.88, 0.84, 0.76);
uniform vec3 color_dark : source_color = vec3(0.09, 0.06, 0.05);
uniform float tile_scale = 0.85;
uniform float chevron_freq = 1.6;
uniform float roughness_val = 0.28;
uniform float specular_val = 0.55;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 world_uv = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xz * tile_scale;
	float zig = abs(fract(world_uv.x * 0.5) - 0.5) * 2.0;
	float stripe_coord = world_uv.y * chevron_freq + zig * 1.15;
	float wave = fract(stripe_coord);
	float aa = max(fwidth(stripe_coord) * 0.9, 0.015);
	float mask = smoothstep(0.5 - aa, 0.5 + aa, wave);

	// Subtle marble micro-grain without external textures
	float g1 = hash21(floor(world_uv * 28.0));
	float g2 = sin(world_uv.x * 14.0 + sin(world_uv.y * 9.0) * 1.2) * 0.5 + 0.5;
	float grain = mix(g1, g2, 0.65) * 0.055;

	vec3 col = mix(color_dark, color_light, mask) + vec3(grain - 0.025);
	ALBEDO = clamp(col, vec3(0.0), vec3(1.0));
	ROUGHNESS = clamp(roughness_val + (mask * 0.04) - (grain * 0.4), 0.16, 0.5);
	SPECULAR = specular_val;
	METALLIC = 0.04;
}
