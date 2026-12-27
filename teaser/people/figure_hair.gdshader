shader_type spatial;
render_mode diffuse_burley, cull_disabled;
// Hair, beards and brows. UV runs across the strands and along them, in metres.

#include "res://teaser/people/figure_common.gdshaderinc"

uniform float hair_roughness : hint_range(0.0, 1.0) = 0.62;
uniform float strand_strength : hint_range(0.0, 4.0) = 1.1;

varying vec3 tone;

void vertex() {
	tone = COLOR.rgb * mix(vec3(0.62, 0.60, 0.58), vec3(1.35, 1.25, 1.15), chance(31.0));
}

void fragment() {
	vec4 strands = texture(cloth_texture, UV * vec2(62.0, 3.2));
	vec4 locks = texture(cloth_texture, UV * vec2(19.0, 1.6) + 0.3);
	ALBEDO = tone * (0.22 + 0.95 * strands.b + 0.55 * locks.b);
	ROUGHNESS = hair_roughness;
	SPECULAR = 0.20;
	vec2 slope = vec2((strands.r - 0.5) + (locks.r - 0.5) * 0.7, 0.0) * strand_strength;
	NORMAL = with_relief(normalize(NORMAL), VERTEX, UV, slope);
	AO_LIGHT_AFFECT = 0.0;
}
