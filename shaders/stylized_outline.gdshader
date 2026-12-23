shader_type spatial;
render_mode cull_front, unshaded, depth_draw_opaque;

uniform vec4 outline_color : source_color = vec4(0.03, 0.04, 0.04, 1.0);
uniform float outline_width : hint_range(0.0, 0.08) = 0.018;

void vertex() {
	float dist = length((MODELVIEW_MATRIX * vec4(VERTEX, 1.0)).xyz);
	float scale = clamp(dist * 0.14, 0.45, 1.8);
	VERTEX += normalize(NORMAL) * outline_width * scale;
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
