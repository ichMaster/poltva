shader_type spatial;
render_mode cull_disabled, alpha_to_coverage;
// Bands of hair. UV.x: centimetres across, UV.y: metres along. UV2.x: how loose it hangs, UV2.y: from one edge of the band to the other.
// A colour in the mesh is the root of four times the light that comes back, and its alpha says how much light reaches the place.

#include "res://teaser/people/figure_common.gdshaderinc"

uniform float shine_strength = 0.085;
uniform float through_strength = 1.0;
// Where hair that hangs from the head would be if the head were not bent, in metres.
instance uniform vec3 hangs : instance_index(4) = vec3(0.0);

varying vec3 tone;
varying float open_to_light;
varying vec3 strand;
varying float shown;

void vertex() {
	tone = COLOR.rgb * COLOR.rgb * 0.25 * mix(vec3(0.80), vec3(1.15), chance(31.0));
	open_to_light = COLOR.a;
	float loose = UV2.x * UV2.x * 0.7 + UV2.x * 0.3;
	vec3 shake = vec3(sin(TIME * 9.0 + UV.y * 5.0), 0.4 * sin(TIME * 13.0 + UV.y * 9.0), sin(TIME * 11.0 + UV.y * 7.0));
	VERTEX += loose * ((sway + hangs) * (0.75 + 0.5 * fract(UV.y * 7.3)) + shake * 0.006 * (0.12 + state.x));
}

void fragment() {
	vec4 single = texture(cloth_texture, vec2(UV.x * 0.55, UV.y * 0.9));
	vec4 lock = texture(cloth_texture, vec2(UV.x * 0.17 + 0.3, UV.y * 0.5));
	float edge = abs(UV2.y * 2.0 - 1.0);
	// The hairs of a band end at different places.
	float hair = smoothstep(1.02, 0.60, edge + (single.b - 0.5) * 0.9);
	float wide = smoothstep(0.012, 0.030, 1.0 / max(fwidth(UV2.y), 0.001) * 0.01);
	ALPHA = mix(1.0, hair, wide);
	ALPHA_SCISSOR_THRESHOLD = 0.42;
	ALPHA_ANTIALIASING_EDGE = 0.3;
	ALPHA_TEXTURE_COORDINATE = UV * vec2(100.0);
	vec3 way = normalize(BINORMAL + TANGENT * (single.r - 0.5) * 0.5 + NORMAL * (lock.g - 0.5) * 0.25);
	ALBEDO = tone * (0.50 + 0.75 * single.b + 0.35 * lock.b) * mix(0.22, 1.0, open_to_light);
	NORMAL = normalize(NORMAL);
	strand = way;
	ROUGHNESS = 0.45;
	SPECULAR = 0.4;
	AO = open_to_light;
	AO_LIGHT_AFFECT = 0.5;
	shown = open_to_light;
}

void light() {
	float along = dot(strand, LIGHT);
	float seen_along = dot(strand, VIEW);
	float across = sqrt(max(1.0 - along * along, 0.0));
	float seen_across = sqrt(max(1.0 - seen_along * seen_along, 0.0));
	// Light wraps around the head, but does not come from below the hair.
	float faces = clamp((dot(NORMAL, LIGHT) + 0.35) / 1.35, 0.0, 1.0);
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * across * faces * 0.85 / PI;
	float meets = max(across * seen_across - along * seen_along, 0.0);
	float first = pow(meets, 90.0) * 0.55;
	float second = pow(max(meets - 0.012, 0.0), 22.0) * 0.40;
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * shine_strength * shown * (vec3(first) + ALBEDO * 7.0 * second) * smoothstep(-0.25, 0.35, dot(NORMAL, LIGHT)) * 0.5;
	// Thin hair before a lamp glows.
	float before = pow(clamp(dot(-LIGHT, VIEW), 0.0, 1.0), 7.0);
	SPECULAR_LIGHT += LIGHT_COLOR * ATTENUATION * ALBEDO * before * through_strength * shown * across * 0.7;
}
