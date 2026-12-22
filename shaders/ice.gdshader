shader_type spatial;
render_mode cull_disabled;

// Ice shapes (arches, icicles, crystals, the cave): pale blue, brighter and see-through looking
// at the edges, with streaks inside and a soft glow so caves never go black.
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float glow = 0.12;
varying vec3 wpos;

void vertex() {
	wpos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec3 to_linear(vec3 c) {
	return pow(c, vec3(2.2));
}

void fragment() {
	float a = texture(noise_tex, vec2((wpos.x + wpos.z) * 0.12, wpos.y * 0.03)).r;
	float b = texture(noise_tex, wpos.xz * 0.05 + wpos.y * 0.02).r;
	float inside = smoothstep(0.3, 0.7, a * 0.6 + b * 0.4);
	vec3 deep = vec3(0.13, 0.42, 0.62);
	vec3 pale = vec3(0.62, 0.86, 0.95);
	vec3 col = mix(deep, pale, inside) * to_linear(COLOR.rgb);
	float rim = pow(1.0 - clamp(abs(dot(NORMAL, VIEW)), 0.0, 1.0), 2.5);
	ALBEDO = col + rim * 0.25;
	ROUGHNESS = 0.14;
	SPECULAR = 0.8;
	EMISSION = (col * (0.6 + inside) + rim * vec3(0.3, 0.6, 0.75)) * glow * COLOR.a * 2.0;
}
