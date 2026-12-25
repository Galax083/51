shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

uniform vec3 fog_color : source_color = vec3(0.45, 0.55, 0.60);
uniform float opacity = 0.24;
uniform float drift_speed = 0.06;

void fragment() {
	vec2 centered = UV - vec2(0.5);
	float dist = length(centered) * 2.0;
	float edge_fade = 1.0 - smoothstep(0.42, 0.98, dist);

	vec2 uv1 = UV * 3.4 + vec2(TIME * drift_speed, TIME * drift_speed * 0.35);
	vec2 uv2 = UV * 5.2 - vec2(TIME * drift_speed * 0.65, -TIME * drift_speed * 0.45);
	float w1 = sin(uv1.x * 6.28318 + cos(uv1.y * 4.5)) * 0.5 + 0.5;
	float w2 = sin(uv2.y * 6.28318 + sin(uv2.x * 3.9)) * 0.5 + 0.5;
	float cloud = mix(w1, w2, 0.5);

	ALBEDO = fog_color;
	ALPHA = clamp(cloud * edge_fade * opacity, 0.0, 1.0);
}
