shader_type spatial;
render_mode unshaded, shadows_disabled;

// Fairy lights: each bulb brightens and dims on its own time.
varying vec3 v_col;

void vertex() {
	vec3 at = MODEL_MATRIX[3].xyz;
	float h = fract(sin(dot(at, vec3(12.99, 78.23, 37.72))) * 43758.5);
	v_col = pow(COLOR.rgb, vec3(2.2)) * (1.5 + 1.1 * sin(TIME * (1.6 + h * 2.4) + h * 40.0));
}

void fragment() {
	ALBEDO = v_col;
}
