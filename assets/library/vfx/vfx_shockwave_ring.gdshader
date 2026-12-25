shader_type spatial;
render_mode blend_add, unshaded, cull_disabled;
uniform vec4 color : source_color = vec4(1.0, 0.8, 0.5, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.3;
uniform float ring_width : hint_range(0.01, 0.5) = 0.12;
void fragment() {
	float d = length(UV - vec2(0.5)) * 2.0;
	float ring = 1.0 - clamp(abs(d - progress) / ring_width, 0.0, 1.0);
	ALBEDO = color.rgb * 2.0;
	ALPHA = ring * (1.0 - progress) * color.a;
}
