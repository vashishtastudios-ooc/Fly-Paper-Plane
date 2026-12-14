shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;

// Air you can see round the paper plane (scenes/plane/plane_wind.gd). Ribbon vertices sit on a
// streamline with the flow direction in NORMAL; they are widened here to face the camera into a
// brush stroke of air, thin at both ends, that runs along the streamline. With `is_puff`, a pair
// of crescents that open off the nose and sweep back past the wings.
uniform vec4 tint : source_color = vec4(1.0, 0.99, 0.97, 1.0);
// 0 still air .. 1 top speed.
uniform float strength = 0.0;
// How far the strokes have run along their streamlines (0..1, wrapping).
uniform float flow = 0.0;
// Sideways and upward curve of the air while turning or climbing (metres at 1 m behind).
uniform vec2 bend = vec2(0.0);
uniform bool is_puff = false;
// The puff: 0 just starting .. 1 gone, and how strong this one is.
uniform float puff_t = 1.0;
uniform float puff_power = 1.0;

varying float v_fade;
varying float v_b;

void vertex() {
	if (is_puff) {
		float o = 1.0 - pow(1.0 - puff_t, 2.4);
		VERTEX.xy *= mix(0.3, 1.75, o);
		VERTEX.z = VERTEX.z * mix(0.5, 1.1, o) + mix(-0.8, 0.35, o);
		v_fade = 1.0;
		v_b = 0.0;
		// (POSITION is written for the ribbons, so the puff has to set it too.)
		POSITION = PROJECTION_MATRIX * MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	} else {
		// Where along the stroke this vertex is: 0 at its leading tip, 1 at the end of its tail.
		float len = mix(0.75, 1.05, strength);
		v_b = (fract(flow + UV2.x) * (1.0 + len) - UV.x) / len;
		float stroke = clamp(v_b, 0.0, 1.0);
		float body = pow(stroke, 0.45) * pow(1.0 - stroke, 0.9) * 1.9;
		vec3 p = VERTEX;
		p.xy += bend * p.z * p.z;
		vec3 c = (MODELVIEW_MATRIX * vec4(p, 1.0)).xyz;
		vec3 dir = normalize(mat3(MODELVIEW_MATRIX) * NORMAL);
		vec3 side = cross(dir, normalize(-c));
		float l = length(side);
		// Seen end-on a ribbon has no side to show: let it go.
		v_fade = smoothstep(0.02, 0.12, l);
		c += side / max(l, 0.001) * (UV.y * 2.0 - 1.0) * UV2.y * body * mix(0.8, 1.2, strength);
		POSITION = PROJECTION_MATRIX * vec4(c, 1.0);
	}
}

void fragment() {
	float a;
	if (is_puff) {
		float ang = UV.x * 6.2831853;
		// A fine bright rim with soft air trailing inside it, on the left and right.
		float rim = smoothstep(0.66, 0.92, UV.y) * (1.0 - smoothstep(0.92, 1.0, UV.y));
		float sides = smoothstep(0.35, 1.0, abs(cos(ang)));
		a = rim * rim * sides * (1.0 - smoothstep(0.3, 1.0, puff_t)) * smoothstep(0.0, 0.1, puff_t) * 0.8 * puff_power;
	} else {
		float along = clamp(v_b, 0.0, 1.0);
		float on = step(0.0, v_b) * step(v_b, 1.0);
		float x = abs(UV.y * 2.0 - 1.0);
		// Soft air round a finer, brighter thread.
		float soft = pow(1.0 - x, 1.6) * 0.5;
		float thread = exp(-x * x * 22.0) * 0.75;
		float tail = smoothstep(0.0, 0.1, along) * pow(1.0 - along, 0.8);
		float ends = smoothstep(0.0, 0.18, UV.x) * (1.0 - smoothstep(0.72, 1.0, UV.x));
		a = on * (soft + thread) * tail * ends * v_fade * smoothstep(0.0, 0.2, strength) * mix(0.75, 1.0, strength);
	}
	ALBEDO = tint.rgb;
	ALPHA = clamp(a, 0.0, 1.0);
}
