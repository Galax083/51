shader_type spatial;
render_mode blend_add, depth_draw_never, cull_back, unshaded;

uniform vec4 rim_color : source_color = vec4(0.65, 0.85, 1.0, 1.0);
uniform float rim_strength : hint_range(0.0, 2.5) = 0.50;
uniform float rim_power : hint_range(1.0, 8.0) = 3.0;
uniform float hit_flash : hint_range(0.0, 1.0) = 0.0;
uniform vec4 status_color : source_color = vec4(0.0);
uniform float status_intensity : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	float fresnel = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), rim_power);
	vec3 rim = rim_color.rgb * fresnel * rim_strength;
	vec3 status_glow = status_color.rgb * status_intensity * (0.45 + 0.55 * fresnel) * (0.8 + 0.2 * sin(TIME * 8.0));
	vec3 flash = vec3(1.0, 0.96, 0.9) * hit_flash * 1.4;
	ALBEDO = rim + status_glow + flash;
}
