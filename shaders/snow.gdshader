shader_type spatial;

// Snowy ground: soft blue-white snow with wind ripples and tiny glints, bare rock where it is too
// steep for snow to lie, and clear blue ice where the vertex colour asks for it.
// COLOR.r = how much rock may show, COLOR.g = ice, COLOR.b = tone (0.5 = plain).
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform vec3 snow_lit : source_color = vec3(0.86, 0.9, 0.96);
uniform vec3 snow_shade : source_color = vec3(0.76, 0.82, 0.92);
uniform float tracks = 0.0;
uniform vec3 rock_a : source_color = vec3(0.45, 0.42, 0.46);
uniform vec3 rock_b : source_color = vec3(0.6, 0.55, 0.55);
uniform vec3 ice_a : source_color = vec3(0.45, 0.75, 0.88);
uniform vec3 ice_b : source_color = vec3(0.8, 0.94, 0.98);

varying vec3 wpos;
varying vec3 wnrm;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wnrm = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 n = normalize(wnrm);
	float big = texture(noise_tex, wpos.xz * 0.011).r;
	float mid = texture(noise_tex, wpos.xz * 0.07).r;
	float side = texture(noise_tex, vec2(wpos.x + wpos.z, wpos.y * 2.2) * 0.045).r;
	// Snow: broad soft patches and gentle ripples across the fall line.
	vec3 snow = mix(snow_shade, snow_lit, smoothstep(0.25, 0.7, big * 0.6 + mid * 0.4));
	float ripple = texture(noise_tex, vec2(wpos.x * 0.05, wpos.z * 0.35)).r;
	snow *= 0.95 + 0.09 * ripple;
	if (tracks > 0.5) {
		// The groomed piste: fine corduroy down the fall line, and pairs of ski tracks swinging
		// from side to side. They fade away with distance and off the run.
		float dist0 = length(VERTEX);
		float on = smoothstep(0.75, 0.9, n.y) * (1.0 - COLOR.g);
		float cord = sin(UV.x * 21.0) * 0.5 + 0.5;
		snow *= 1.0 - 0.10 * cord * on * smoothstep(26.0, 5.0, dist0);
		float seam = smoothstep(0.12, 0.0, abs(fract(UV.x / 5.2 + 0.5) - 0.5) * 5.2);
		snow *= 1.0 - 0.08 * seam * on * smoothstep(70.0, 20.0, dist0);
		float cut = 0.0;
		for (int i = 0; i < 5; i++) {
			float fi = float(i);
			float mid_u = (fi - 2.0) * 4.6 + sin(UV.y * (0.055 + 0.012 * fi) + fi * 2.1) * (3.0 + fi * 0.7);
			float d = abs(abs(UV.x - mid_u) - 0.16);
			cut = max(cut, smoothstep(0.09 + dist0 * 0.0012, 0.03, d));
		}
		snow *= 1.0 - 0.2 * cut * on * smoothstep(110.0, 30.0, dist0);
	}
	// Rock: layered bands on the steep faces.
	float band = fract(wpos.y * 0.16 + side * 1.3);
	vec3 rock = mix(rock_a, rock_b, smoothstep(0.15, 0.85, band) * 0.7 + side * 0.4 - 0.1);
	float steep = 1.0 - n.y;
	float bare = smoothstep(0.34, 0.5, steep + (side - 0.5) * 0.35) * COLOR.r;
	vec3 col = mix(snow, rock, bare);
	// Ice: long vertical streaks on the walls, soft swirls on the flat.
	float streak = texture(noise_tex, vec2((wpos.x + wpos.z) * 0.16, wpos.y * 0.022)).r;
	float swirl = texture(noise_tex, wpos.xz * 0.03 + vec2(mid * 0.12)).r;
	float ip = mix(swirl, streak, smoothstep(0.2, 0.6, steep));
	vec3 ice = mix(ice_a, ice_b, smoothstep(0.3, 0.68, ip));
	col = mix(col, ice, COLOR.g);
	ALBEDO = col * (0.6 + 0.8 * COLOR.b);
	ROUGHNESS = mix(0.92, 0.2, COLOR.g);
	SPECULAR = mix(0.2, 0.7, COLOR.g);
	EMISSION = ice * COLOR.g * 0.07;
	// Glints: single bright grains close to the camera, twinkling as the view moves.
	float dist = length(VERTEX);
	if (dist < 30.0) {
		vec2 cell = floor(wpos.xz * 9.0);
		float h = fract(sin(dot(cell, vec2(12.9898, 78.233))) * 43758.5453);
		float tw = fract(h * 57.0 + dot(VIEW, vec3(3.1, 2.3, 4.7)));
		vec2 inc = fract(wpos.xz * 9.0) - 0.5;
		float g = step(0.985, h) * smoothstep(0.88, 1.0, tw) * smoothstep(0.35, 0.05, length(inc)) * (1.0 - bare) * (1.0 - COLOR.g);
		EMISSION += vec3(1.0, 0.97, 0.9) * g * 1.6 * smoothstep(30.0, 12.0, dist);
	}
}
