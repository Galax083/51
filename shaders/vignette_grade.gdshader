shader_type canvas_item;

uniform float vignette_strength : hint_range(0.0, 1.0) = 0.22;
uniform float scanline_strength : hint_range(0.0, 0.25) = 0.0;
uniform vec4 edge_tint : source_color = vec4(0.0, 0.0, 0.0, 1.0);

void fragment() {
	vec2 center = UV - vec2(0.5);
	float dist = length(center);

	float vig = smoothstep(0.95, 0.28, dist);
	float vig_factor = mix(1.0 - vignette_strength, 1.0, vig);

	float scan_factor = 1.0 - scanline_strength * (0.5 + 0.5 * sin(FRAGCOORD.y * 1.5707963));
	float alpha = clamp(1.0 - vig_factor * scan_factor, 0.0, 1.0);

	COLOR = vec4(edge_tint.rgb, alpha);
}
