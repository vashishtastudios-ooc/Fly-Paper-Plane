shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// Sparkles and paper bits (Mats.sparkle: plane trails, stars, landings, rising air), drawn by formula so
// they stay smooth at any size. As a sparkle: a four-pointed glint with a white heart that
// twinkles and turns to the camera. With `is_paper`: a little round of paper tumbling as it falls.
uniform vec4 tint : source_color = vec4(1.0);
uniform bool is_paper = false;
uniform float brightness = 1.35;

varying vec4 v_col;
varying float v_shine;

void vertex() {
	// Particles: CUSTOM.x angle, .y age (0..1), .z a random number each.
	float age = INSTANCE_CUSTOM.y;
	float seed = INSTANCE_CUSTOM.z * 6.2831853;
	float size = length(MODEL_MATRIX[0].xyz);
	v_col = COLOR * tint;
	vec3 c = (VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0)).xyz;
	vec3 p = vec3(VERTEX.xy, 0.0);
	if (is_paper) {
		float t1 = seed + age * 11.0;
		float t2 = seed * 2.7 + age * 7.0;
		p = vec3(p.x, p.y * cos(t1), p.y * sin(t1));
		p = vec3(p.x * cos(t2) + p.z * sin(t2), p.y, p.z * cos(t2) - p.x * sin(t2));
		v_shine = 0.78 + 0.32 * abs(cos(t1) * cos(t2));
	} else {
		float a = seed * 0.25 + age * 0.9;
		p.xy = mat2(vec2(cos(a), sin(a)), vec2(-sin(a), cos(a))) * p.xy;
		float twinkle = 0.62 + 0.38 * sin(seed * 3.0 + age * 19.0);
		p.xy *= twinkle * smoothstep(0.0, 0.12, age);
		v_shine = twinkle;
	}
	c += p * size;
	// Never a big shape right in front of the lens.
	v_col.a *= smoothstep(1.2, 3.2, -c.z);
	POSITION = PROJECTION_MATRIX * vec4(c, 1.0);
}

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	if (is_paper) {
		float w = fwidth(r) * 1.5;
		ALBEDO = v_col.rgb * v_shine;
		ALPHA = v_col.a * (1.0 - smoothstep(0.92 - w, 0.92, r));
	} else {
		vec2 q = abs(p);
		// Concave four-pointed star with long fine points, and a halo round it.
		float star = pow(clamp(1.0 - (pow(q.x, 0.55) + pow(q.y, 0.55)), 0.0, 1.0), 0.7);
		float halo = pow(clamp(1.0 - r, 0.0, 1.0), 3.0) * 0.5;
		float heart = smoothstep(0.3, 0.0, r);
		ALBEDO = mix(v_col.rgb, vec3(1.0), heart * 0.75) * brightness;
		ALPHA = v_col.a * clamp(star * 1.5 + halo + heart * 0.6, 0.0, 1.0);
	}
}
