shader_type spatial;
render_mode blend_add, unshaded, cull_disabled;
uniform vec4 color : source_color = vec4(0.3, 0.8, 1.0, 1.0);
uniform float speed = 3.0;
uniform float intensity = 2.0;
void fragment() {
	float core = 1.0 - abs(UV.y - 0.5) * 2.0;
	float pulse = 0.65 + 0.35 * sin(UV.x * 18.0 - TIME * speed * 3.0);
	ALBEDO = color.rgb * intensity * pulse;
	ALPHA = clamp(core * core * pulse, 0.0, 1.0) * color.a;
}
