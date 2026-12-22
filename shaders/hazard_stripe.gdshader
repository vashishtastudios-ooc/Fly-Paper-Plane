shader_type spatial;
// Yellow and black safety stripes, in object space so they ride along with a machine.
varying vec3 at;
varying vec3 n;

void vertex() {
	at = VERTEX;
	n = abs(NORMAL);
}

void fragment() {
	float d = n.y > 0.7 ? at.x + at.z : (n.x > 0.7 ? at.z + at.y : at.x + at.y);
	float k = fract(d * 1.1);
	float w = fwidth(d * 1.1);
	float s = smoothstep(0.5 - w, 0.5 + w, k) * (1.0 - smoothstep(1.0 - w, 1.0, k));
	ALBEDO = mix(vec3(0.035, 0.035, 0.05), vec3(1.0, 0.56, 0.02), s);
	ROUGHNESS = 0.6;
}
