shader_type spatial;
render_mode blend_add, unshaded, cull_disabled;
uniform vec4 color : source_color = vec4(1.0, 0.9, 0.6, 1.0);
uniform float progress : hint_range(0.0, 1.0) = 0.5;
uniform float thickness : hint_range(0.05, 1.0) = 0.35;
void fragment() {
	float a = UV.x;
	float head = smoothstep(progress - 0.5, progress, a) * (1.0 - smoothstep(progress, progress + 0.02, a));
	float band = 1.0 - abs(UV.y - 0.5) / thickness;
	band = clamp(band, 0.0, 1.0);
	ALBEDO = color.rgb * 2.0;
	ALPHA = head * band * color.a;
}
