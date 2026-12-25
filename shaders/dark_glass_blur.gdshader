shader_type canvas_item;

// Dark Glass Industrial backdrop blur shader (v1.6)
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform vec4 tint_color : source_color = vec4(0.035, 0.048, 0.068, 0.78);
uniform float blur_lod : hint_range(0.0, 5.0) = 2.4;
uniform float scanline_strength : hint_range(0.0, 0.15) = 0.035;

void fragment() {
	vec4 bg = textureLod(screen_texture, SCREEN_UV, blur_lod);
	float scan = sin(SCREEN_UV.y * 420.0) * 0.5 + 0.5;
	vec3 glass = mix(bg.rgb, tint_color.rgb, tint_color.a);
	glass -= vec3(scan * scanline_strength);
	COLOR = vec4(glass, 0.94);
}
