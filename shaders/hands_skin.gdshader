shader_type spatial;
render_mode diffuse_lambert;
// Her hands: skin, a knitted glove and a sleeve in one mesh. Everything fine comes from two pictures
// that tools/blender/player_hands.py makes.

#include "res://shaders/hands_common.gdshaderinc"

group_uniforms pictures;
/** The colour, and in A how rough the place is. */
uniform sampler2D colour_map : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
/** The normal in RG, how much air the place has in B, and in A 0 for wool, 0.5 for cloth, 1 for skin. */
uniform sampler2D relief_map : filter_linear_mipmap_anisotropic, repeat_disable;
uniform float relief : hint_range(0.0, 2.0) = 1.0;
uniform vec3 blood : source_color = vec3(0.55, 0.13, 0.07);

void fragment() {
	vec4 colour = texture(colour_map, UV);
	vec4 shape = texture(relief_map, UV);
	float skin = smoothstep(0.7, 0.95, shape.a);
	vec2 bent = (shape.xy * 2.0 - 1.0) * relief;
	vec3 normal = normalize(TANGENT * bent.x + BINORMAL * bent.y + NORMAL * sqrt(max(1.0 - dot(bent, bent), 0.05)));
	float air = shape.b;

	// Wet wool and cloth get darker, wet skin only shines.
	vec3 albedo = colour.rgb * (1.0 - 0.45 * wet * (1.0 - skin));
	float rough = mix(colour.a, mix(0.55, 0.24, skin), wet * 0.85);

	NORMAL = normal;
	Lit lit = light_of_own_lamp(VERTEX, normal, VIEW, rough, air, 0.35 * skin);
	ALBEDO = albedo;
	ROUGHNESS = rough;
	SPECULAR = mix(0.25, 0.45, skin);
	AO = air * in_her_shade;
	AO_LIGHT_AFFECT = 0.6;
	// Light goes a little way through a finger.
	BACKLIGHT = blood * skin * 0.16;
	float edge = pow(1.0 - max(dot(normal, VIEW), 0.0), 4.0);
	EMISSION = albedo * lit.diffuse + lit.shine * mix(0.05, 0.14, skin)
			+ hall_sheen * edge * air * mix(0.10, 0.32, max(skin, wet)) * (1.0 - rough * 0.6);
}
