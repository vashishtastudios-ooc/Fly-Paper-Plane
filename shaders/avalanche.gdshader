shader_type spatial;
render_mode specular_disabled;
// The tumbling snow of the avalanche: lumpy balls, bright on top and blue below.

uniform vec3 top_color : source_color = vec3(0.96, 0.98, 1.0);
uniform vec3 under_color : source_color = vec3(0.42, 0.53, 0.76);

varying vec3 world_n;

void vertex() {
	float lump = sin(VERTEX.x * 5.0 + float(INSTANCE_ID)) * sin(VERTEX.y * 6.0) * sin(VERTEX.z * 5.5 + 1.0);
	VERTEX *= 1.0 + 0.16 * lump;
	world_n = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float up = smoothstep(-0.55, 0.75, world_n.y);
	ALBEDO = mix(under_color, top_color, up);
	ROUGHNESS = 1.0;
}
