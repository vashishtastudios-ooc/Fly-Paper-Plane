// Paper wings that flex: each wingtip lifts (or sags) by bend_l / bend_r metres, growing with
// the square of the distance from the keel, and the trailing edges flutter at speed.
// All zero (the default) leaves the paper flat, so static paper planes are unaffected.
uniform float bend_l = 0.0;
uniform float bend_r = 0.0;
uniform float flutter = 0.0;
uniform float half_span = 0.45;
// A crash scrunches the paper up (0 = flat, 1 = a proper crumple).
uniform float crumple = 0.0;

vec3 paper_crumple(vec3 v, float c) {
	// Wings fold in and up, the nose is pushed back and bent over, and the sheet creases all over.
	float d = abs(v.x) / half_span;
	vec3 o = v;
	o.x *= 1.0 - 0.42 * c * d;
	o.y += c * half_span * d * (0.62 * d + 0.2 * sin(v.z * 7.0 + v.x * 5.0));
	float nose = clamp((-v.z - 0.02) / 0.5, 0.0, 1.0);
	o.z += c * nose * 0.26;
	o.x += c * nose * nose * 0.13;
	o.y += c * nose * 0.09;
	vec3 n = sin(v.yzx * vec3(31.0, 19.0, 23.0) + v.zxy * vec3(13.0, 29.0, 17.0) + vec3(0.7, 2.1, 4.0));
	n += 0.6 * sin(v.zxy * vec3(47.0, 41.0, 53.0) + vec3(1.9, 0.4, 3.3));
	return o + n * 0.026 * c;
}

vec3 paper_flex(vec3 v, float t) {
	float right = step(0.0, v.x);
	float d = clamp(abs(v.x) / half_span, 0.0, 1.0);
	float d2 = d * d;
	// Forward is -Z: the trailing edge (z > 0) flutters most.
	float trail = clamp((v.z + 0.35) / 0.85, 0.0, 1.0);
	v.y += mix(bend_l, bend_r, right) * d2;
	v.y += sin(t * 23.0 + v.z * 9.0 + right * 1.9) * flutter * d2 * (0.35 + 0.65 * trail);
	if (crumple > 0.0) {
		v = paper_crumple(v, crumple);
	}
	return v;
}

vec3 srgb_to_linear(vec3 c) {
	return mix(pow((c + vec3(0.055)) * (1.0 / 1.055), vec3(2.4)), c * (1.0 / 12.92), lessThan(c, vec3(0.04045)));
}
