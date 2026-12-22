shader_type spatial;
render_mode cull_back;

// The flight rings: a pink hoop wrapped in a pale ribbon that slowly winds round it (UV.x runs
// round the ring, UV.y round the tube), with a bright edge so it stands out against anything.
uniform vec3 main_color : source_color = vec3(1.0, 0.24, 0.55);
uniform vec3 ribbon_color : source_color = vec3(1.0, 0.86, 0.92);
uniform float turns = 14.0;
uniform float ribbon_width = 0.3;
uniform float speed = 0.35;
uniform float glow = 0.9;

void fragment() {
	float u = fract(UV.x * turns + UV.y - TIME * speed);
	float e = fwidth(UV.x * turns + UV.y) + 0.001;
	// fwidth jumps at the seam of the tube; keep the edge soft but never smeared.
	e = min(e, 0.12);
	float r = smoothstep(0.0, e, u) * (1.0 - smoothstep(ribbon_width, ribbon_width + e, u));
	vec3 c = mix(main_color, ribbon_color, r);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	ALBEDO = c;
	ROUGHNESS = 0.35;
	METALLIC = 0.1;
	EMISSION = c * glow * mix(1.0, 0.62, r) + vec3(1.0, 0.8, 0.88) * rim * 0.35;
}
