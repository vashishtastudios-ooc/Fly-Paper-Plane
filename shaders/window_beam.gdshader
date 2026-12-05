shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// A shaft of sunlight through a window: a soft additive volume (the window's shape pushed along
// the light) that fades in from the window, out toward the floor, and toward its own edges, so it
// reads as hazy light from any side, even looking straight down it. With `is_pool`, the warm pool
// of light where it lands.
uniform vec4 tint : source_color = vec4(1.0, 0.86, 0.62, 1.0);
uniform float intensity = 0.07;
uniform bool is_pool = false;

void fragment() {
	float a;
	if (is_pool) {
		vec2 d = abs(UV * 2.0 - 1.0);
		a = (1.0 - smoothstep(0.45, 1.0, d.x)) * (1.0 - smoothstep(0.45, 1.0, d.y));
	} else {
		// UV.x runs across each face (0..1), UV.y along the beam (0 at the window).
		float across = sin(UV.x * PI);
		float along = smoothstep(0.0, 0.12, UV.y) * (1.0 - smoothstep(0.4, 1.0, UV.y));
		a = across * across * along * mix(0.4, 1.0, abs(dot(NORMAL, VIEW)));
	}
	// Flying through it shouldn't flash.
	float near = smoothstep(0.25, 1.5, length(VERTEX));
	float breathe = 0.86 + 0.14 * sin(TIME * 0.4 + UV.y * 2.0);
	ALBEDO = tint.rgb * intensity * a * near * breathe;
}
