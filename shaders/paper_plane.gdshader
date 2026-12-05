shader_type spatial;
render_mode cull_disabled;

// The folded paper plane: paper texture times the fold shading in the vertex colours, with
// wings that flex (see paper_flex.gdshaderinc).
#include "res://shaders/paper_flex.gdshaderinc"

uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic;

void vertex() {
	VERTEX = paper_flex(VERTEX, TIME);
}

void fragment() {
	ALBEDO = texture(albedo_tex, UV).rgb * srgb_to_linear(COLOR.rgb);
	ROUGHNESS = 0.9;
	// Flat facets that follow the bent paper.
	NORMAL = normalize(cross(dFdy(VERTEX), dFdx(VERTEX)));
}
