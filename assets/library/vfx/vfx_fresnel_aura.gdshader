shader_type spatial;
render_mode blend_add, unshaded, cull_back;
uniform vec4 color : source_color = vec4(0.8, 0.2, 1.0, 1.0);
uniform float power : hint_range(0.5, 8.0) = 3.0;
uniform float intensity = 1.6;
void fragment() {
	float f = pow(1.0 - clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0), power);
	ALBEDO = color.rgb * intensity;
	ALPHA = clamp(f, 0.0, 1.0) * color.a;
}
