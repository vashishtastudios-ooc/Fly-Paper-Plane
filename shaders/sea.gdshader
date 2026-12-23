shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_schlick_ggx;

// The harbour's sea: ripples from a soft noise picture (so no straight stripes, and it calms down
// by itself toward the horizon), turquoise shallows over the sand, waves that roll in and break
// along the beach, and foam lapping at the quay, the breakwater and the rocks.
uniform vec3 deep_color : source_color = vec3(0.24, 0.47, 0.55);
uniform vec3 shallow_color : source_color = vec3(0.45, 0.80, 0.76);
uniform vec3 sand_color : source_color = vec3(0.86, 0.80, 0.62);
uniform vec3 sky_color : source_color = vec3(0.96, 0.82, 0.68);
// Direction toward the sun (world) and its glint color; set by the town for the time of day.
uniform vec3 sun_dir = vec3(0.62, 0.36, -0.7);
uniform vec3 sun_color : source_color = vec3(1.0, 0.86, 0.62);
uniform float sparkle = 1.0;
// Ripple slopes (rg) and foam patches (b), tiling.
uniform sampler2D ripples : filter_linear_mipmap_anisotropic, repeat_enable;
// r = water depth, g = distance to the nearest wall or rock; covers map_rect (x, z, width, depth).
uniform sampler2D shore_map : filter_linear, repeat_disable;
uniform vec4 map_rect = vec4(-280.0, -260.0, 560.0, 500.0);

varying vec3 world_pos;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

float hash(vec2 p) {
	return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453);
}

void fragment() {
	float t = TIME;
	vec2 p = world_pos.xz;
	vec2 q = vec2(p.x * 0.8 - p.y * 0.6, p.x * 0.6 + p.y * 0.8);
	vec2 s1 = texture(ripples, p * 0.021 + t * vec2(0.006, 0.009)).rg - 0.5;
	vec2 s2 = texture(ripples, q * 0.057 + t * vec2(-0.013, 0.008)).rg - 0.5;
	vec2 s3 = texture(ripples, p.yx * 0.16 + t * vec2(0.021, -0.026)).rg - 0.5;
	vec2 g = s1 * 0.16 + s2 * 0.17 + s3 * 0.13;
	vec3 n_world = normalize(vec3(-g.x, 1.0, -g.y));

	vec2 uv = (p - map_rect.xy) / map_rect.zw;
	vec2 shore = vec2(4.0, 20.0);
	if (uv.x > 0.0 && uv.x < 1.0 && uv.y > 0.0 && uv.y < 1.0) {
		shore = texture(shore_map, uv).rg;
	}
	float depth = max(shore.r, 0.0);
	float patches = texture(ripples, p * 0.045 + g * 0.3 + t * 0.004).b;
	float lace = texture(ripples, q * 0.19 - t * vec2(0.012, 0.005)).b;

	// Rolling in: lines of foam that travel toward the beach and fade behind the crest.
	float w = fract(depth * 0.95 + t * 0.11 + patches * 0.5);
	float crest = smoothstep(0.0, 0.05, w) * (1.0 - smoothstep(0.05, 0.42, w));
	float foam = crest * smoothstep(1.7, 0.25, depth) * smoothstep(0.36, 0.62, lace + crest * 0.22);
	// The water's edge itself, washing up and down.
	float edge = 0.17 + 0.09 * sin(t * 0.7 + patches * 9.0);
	foam = max(foam, 1.0 - smoothstep(edge * 0.55, edge, depth));
	// Lapping at the walls and rocks.
	float lap = 0.45 + 0.25 * sin(t * 1.1 + patches * 12.0) + (lace - 0.5) * 1.4;
	foam = max(foam, 0.85 * (1.0 - smoothstep(lap * 0.6, lap + 0.25, shore.g)));
	// A few white horses out at sea.
	foam = max(foam, 0.55 * smoothstep(0.71, 0.8, patches) * smoothstep(0.5, 0.68, lace) * smoothstep(2.0, 2.4, depth));
	foam = clamp(foam, 0.0, 1.0);

	n_world = normalize(mix(n_world, vec3(0.0, 1.0, 0.0), foam * 0.6));
	NORMAL = normalize((VIEW_MATRIX * vec4(n_world, 0.0)).xyz);
	float fres = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 base = mix(shallow_color, deep_color * (0.9 + 0.35 * patches), 1.0 - exp(-depth * 1.15));
	base = mix(sand_color, base, smoothstep(0.0, 0.55, depth));
	vec3 col = mix(base * 0.8, sky_color, fres * 0.35);
	ALBEDO = mix(col, vec3(0.97, 0.97, 0.94), foam);
	float far = smoothstep(40.0, 320.0, length(VERTEX));
	ROUGHNESS = mix(mix(0.05, 0.22, far), 0.8, foam);
	METALLIC = 0.0;
	SPECULAR = mix(0.85, 0.2, foam);
}

// Round twinkling dots that come and go on the ripples.
float twinkle(vec2 p, float t) {
	vec2 q = p * 3.0 + vec2(t * 0.6, 0.0);
	vec2 cell = floor(q);
	vec2 f = fract(q);
	vec2 c = vec2(hash(cell), hash(cell + 17.3)) * 0.6 + 0.2;
	float on = step(0.9, hash(cell + floor(t * 5.0) * 0.731));
	return on * smoothstep(0.22, 0.0, length(f - c));
}

// Glints only where light actually reaches (respects shadows).
void light() {
	float ndl = max(dot(NORMAL, LIGHT), 0.0);
	DIFFUSE_LIGHT += ndl * ATTENUATION * LIGHT_COLOR / PI;
	vec3 h = normalize(LIGHT + VIEW);
	float nh = max(dot(NORMAL, h), 0.0);
	float spec = pow(nh, 600.0) * 4.0 + pow(nh, 60.0) * 0.25;
	float dots = pow(nh, 25.0) * twinkle(world_pos.xz, TIME) * 3.5;
	SPECULAR_LIGHT += (spec + dots) * sparkle * SPECULAR_AMOUNT * ATTENUATION * LIGHT_COLOR;
}
