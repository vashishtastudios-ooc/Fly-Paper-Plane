shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled;

// Soft vertical light beam over the landing pad.
uniform vec4 tint : source_color = vec4(1.0, 0.86, 0.5, 1.0);
uniform float intensity = 0.35;

void fragment() {
	// Clamped: at the rim the UV can land just outside 0..1, and a negative pow() draws black specks.
	float h = clamp(1.0 - UV.y, 0.0, 1.0);
	float edge = pow(abs(dot(NORMAL, VIEW)), 1.6);
	float pulse = 0.85 + 0.15 * sin(TIME * 2.0 - h * 6.0);
	float a = intensity * pow(1.0 - h, 1.8) * edge * pulse;
	ALBEDO = tint.rgb * a;
}
