shader_type spatial;
// Painted factory floor: big glossy tiles in two close shades, thin joints, scuffs, and a striped
// safety line along each side. COLOR = tint; UV = (metres right of the middle, metres down the run);
// UV2.x = half width of the room.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;

void fragment() {
	vec2 cell = UV / 2.0;
	vec2 id = floor(cell);
	vec2 f = abs(fract(cell) - 0.5);
	float w = fwidth(cell.y) + fwidth(cell.x);
	float joint = smoothstep(0.485 - w, 0.497, max(f.x, f.y)) * clamp(1.0 - w * 3.0, 0.0, 1.0);
	float checker = mod(id.x + id.y, 2.0);
	float wear = texture(noise_tex, UV * 0.06).r;
	vec3 col = pow(COLOR.rgb, vec3(2.2)) * mix(0.86, 1.06, checker) * (0.86 + 0.28 * wear);
	col *= 1.0 - 0.35 * joint;
	// Safety stripes.
	float edge = UV2.x - 1.75;
	float line = smoothstep(0.24 + w, 0.24, abs(abs(UV.x) - edge));
	float stripe = step(0.5, fract((UV.y + abs(UV.x)) * 0.8));
	col = mix(col, mix(vec3(0.05, 0.05, 0.07), vec3(0.95, 0.58, 0.04), stripe), line * 0.9);
	ALBEDO = col;
	ROUGHNESS = 0.32 + 0.4 * wear;
	SPECULAR = 0.45;
}
