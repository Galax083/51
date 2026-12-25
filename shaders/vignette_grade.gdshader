shader_type canvas_item;

uniform sampler2D SCREEN_TEXTURE : hint_screen_texture, filter_linear_mipmap;
uniform float vignette_strength : hint_range(0.0, 1.0) = 0.22;
uniform float chromatic_edge : hint_range(0.0, 0.005) = 0.0004;
uniform float scanline_strength : hint_range(0.0, 0.25) = 0.0;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 center = uv - vec2(0.5);
	float dist = length(center);

	vec2 offset = center * dist * chromatic_edge * 2.2;
	float r = texture(SCREEN_TEXTURE, uv + offset).r;
	float g = texture(SCREEN_TEXTURE, uv).g;
	float b = texture(SCREEN_TEXTURE, uv - offset).b;
	vec3 col = vec3(r, g, b);

	float vig = smoothstep(0.95, 0.28, dist);
	col *= mix(1.0 - vignette_strength, 1.0, vig);

	float scan = 1.0 - scanline_strength * (0.5 + 0.5 * sin(FRAGCOORD.y * 1.5707963));
	col *= scan;

	COLOR = vec4(col, 1.0);
}
