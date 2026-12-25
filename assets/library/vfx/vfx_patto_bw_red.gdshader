shader_type canvas_item;
uniform sampler2D screen_tex : hint_screen_texture, filter_linear_mipmap;
uniform float intensity : hint_range(0.0, 1.0) = 0.9;
uniform float vignette : hint_range(0.0, 1.0) = 0.6;
void fragment() {
	vec3 c = textureLod(screen_tex, SCREEN_UV, 0.0).rgb;
	float lum = dot(c, vec3(0.299, 0.587, 0.114));
	float redness = clamp(c.r - max(c.g, c.b), 0.0, 1.0) * 3.0;
	vec3 bw = vec3(lum);
	vec3 res = mix(bw, vec3(lum * 0.6 + redness, lum * 0.2, lum * 0.2), clamp(redness, 0.0, 1.0));
	float v = 1.0 - smoothstep(0.35, 0.95, length(SCREEN_UV - vec2(0.5)) * 1.4) * vignette;
	res *= v;
	COLOR = vec4(mix(c, res, intensity), 1.0);
}
