// Paper wings that flex: each wingtip lifts (or sags) by bend_l / bend_r metres, growing with
// the square of the distance from the keel, and the trailing edges flutter at speed.
// All zero (the default) leaves the paper flat, so static paper planes are unaffected.
uniform float bend_l = 0.0;
uniform float bend_r = 0.0;
uniform float flutter = 0.0;
uniform float half_span = 0.45;

vec3 paper_flex(vec3 v, float t) {
	float right = step(0.0, v.x);
	float d = clamp(abs(v.x) / half_span, 0.0, 1.0);
	float d2 = d * d;
	// Forward is -Z: the trailing edge (z > 0) flutters most.
	float trail = clamp((v.z + 0.35) / 0.85, 0.0, 1.0);
	v.y += mix(bend_l, bend_r, right) * d2;
	v.y += sin(t * 23.0 + v.z * 9.0 + right * 1.9) * flutter * d2 * (0.35 + 0.65 * trail);
	return v;
}

vec3 srgb_to_linear(vec3 c) {
	return mix(pow((c + vec3(0.055)) * (1.0 / 1.055), vec3(2.4)), c * (1.0 / 12.92), lessThan(c, vec3(0.04045)));
}
