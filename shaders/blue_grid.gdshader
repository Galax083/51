shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

uniform vec4 base_color : source_color = vec4(0.02, 0.05, 0.12, 1.0);
uniform vec4 grid_color : source_color = vec4(0.12, 0.62, 1.0, 1.0);
uniform float cell_size : hint_range(0.5, 4.0) = 1.5;
uniform float line_thickness : hint_range(0.01, 0.12) = 0.038;
uniform float emission_strength : hint_range(0.5, 6.0) = 2.6;

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 coord = world_pos.xz / cell_size;
	vec2 grid = abs(fract(coord - 0.5) - 0.5) / max(fwidth(coord), vec2(0.001));
	float line = 1.0 - min(min(grid.x, grid.y), 1.0);

	vec2 sub_coord = world_pos.xz / (cell_size * 0.25);
	vec2 sub_grid = abs(fract(sub_coord - 0.5) - 0.5) / max(fwidth(sub_coord), vec2(0.001));
	float sub_line = (1.0 - min(min(sub_grid.x, sub_grid.y), 1.0)) * 0.22;

	float pulse = 0.88 + 0.12 * sin(TIME * 2.1 + length(world_pos.xz) * 0.25);
	float dist_fade = clamp(1.0 - length(world_pos.xz - vec2(20.0, -19.0)) / 42.0, 0.4, 1.0);

	float mask = clamp(max(line * (0.75 + line_thickness * 5.0), sub_line), 0.0, 1.0) * dist_fade;

	ALBEDO = mix(base_color.rgb, grid_color.rgb * 0.4, mask);
	ROUGHNESS = mix(0.28, 0.12, mask);
	METALLIC = 0.35;
	EMISSION = grid_color.rgb * mask * emission_strength * pulse;
}
