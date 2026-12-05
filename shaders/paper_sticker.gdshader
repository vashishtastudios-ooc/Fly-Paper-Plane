shader_type spatial;
render_mode cull_disabled;

// A sticker on the wings, bending with them (same flex as paper_plane.gdshader).
#include "res://shaders/paper_flex.gdshaderinc"

uniform sampler2D sticker_tex : source_color, filter_linear_mipmap_anisotropic;

void vertex() {
	VERTEX = paper_flex(VERTEX, TIME);
}

void fragment() {
	vec4 c = texture(sticker_tex, UV);
	ALBEDO = c.rgb;
	ALPHA = c.a;
	ALPHA_SCISSOR_THRESHOLD = 0.4;
	ROUGHNESS = 0.6;
	NORMAL = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
}
