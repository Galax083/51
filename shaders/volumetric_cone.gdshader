shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec4 cone_color : source_color = vec4(0.25, 1.0, 0.55, 1.0);
uniform float intensity : hint_range(0.0, 2.0) = 0.22;

void fragment() {
	float v_fade = smoothstep(0.0, 0.85, 1.0 - UV.y);
	float edge = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float soft = pow(edge, 1.45);
	ALBEDO = cone_color.rgb;
	ALPHA = v_fade * soft * intensity;
}
