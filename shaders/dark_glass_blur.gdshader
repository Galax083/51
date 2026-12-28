shader_type canvas_item;

// Dark Glass Industrial backdrop blur shader (v1.7 — WCAG 2.2 AA/AAA contrast)
uniform sampler2D screen_texture : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform vec4 tint_color : source_color = vec4(0.032, 0.045, 0.065, 0.94);
uniform float blur_lod : hint_range(0.0, 5.0) = 2.4;
uniform float scanline_strength : hint_range(0.0, 0.15) = 0.025;
uniform float high_contrast : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	if (high_contrast >= 0.5) {
		COLOR = vec4(tint_color.rgb, 1.0);
	} else {
		vec4 bg = textureLod(screen_texture, SCREEN_UV, blur_lod);
		float scan = sin(SCREEN_UV.y * 420.0) * 0.5 + 0.5;
		float safe_alpha = max(tint_color.a, 0.92);
		vec3 glass = mix(bg.rgb, tint_color.rgb, safe_alpha);
		glass -= vec3(scan * scanline_strength);
		COLOR = vec4(glass, 0.98);
	}
}
