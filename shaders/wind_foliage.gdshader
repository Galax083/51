shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

uniform vec3 albedo_color : source_color = vec3(0.24, 0.36, 0.20);
uniform float wind_strength = 0.16;
uniform float wind_speed = 1.6;
uniform float roughness_val = 0.85;

void vertex() {
	float height_mask = clamp(VERTEX.y, 0.0, 2.0) * 0.5;
	vec2 world_origin = MODEL_MATRIX[3].xz;
	float phase = dot(world_origin, vec2(0.73, 1.17)) + dot(VERTEX.xz, vec2(0.9, 0.6));
	float sway_x = sin(TIME * wind_speed + phase) * wind_strength * height_mask;
	float sway_z = cos(TIME * (wind_speed * 0.78) + phase * 1.13) * wind_strength * 0.55 * height_mask;
	VERTEX.x += sway_x;
	VERTEX.z += sway_z;
}

void fragment() {
	ALBEDO = albedo_color * COLOR.rgb;
	ROUGHNESS = roughness_val;
	METALLIC = 0.0;
}
