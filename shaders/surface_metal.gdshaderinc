// Metal that is no longer new: iron eaten by rust and bare where hands and chains rub it, paint
// that comes off, brass and bronze under their dull skin. A shader that moves its vertices in a way
// of its own defines OWN_VERTEX and sets the three varyings itself.

#include "res://shaders/surface_common.gdshaderinc"

uniform sampler2D relief_map : filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
uniform float tile = 0.4;
// The whole surface, or what is left of its paint.
uniform vec3 metal_color : source_color = vec3(0.42, 0.41, 0.4);
uniform float metallic : hint_range(0.0, 1.0) = 0.85;
uniform vec3 rust_color : source_color = vec3(0.35, 0.185, 0.105);
uniform vec3 deep_rust_color : source_color = vec3(0.17, 0.1, 0.07);
// Share of the surface that shows metal, how soft its edges are, and how much rust sits in its pits.
uniform float bare : hint_range(0.0, 1.0) = 0.25;
uniform float bare_edge : hint_range(0.01, 0.5) = 0.2;
uniform float pits : hint_range(0.0, 1.0) = 1.0;
uniform float relief_strength : hint_range(0.0, 2.0) = 0.8;
uniform float roughness_metal : hint_range(0.0, 1.0) = 0.42;
uniform float roughness_rust : hint_range(0.0, 1.0) = 0.9;
uniform float wet_below = 1.6;
// Keeps the pattern on things that move.
uniform bool moves = false;

varying vec3 pattern_position;
varying vec3 pattern_normal;
varying float height;

#ifndef OWN_VERTEX
void vertex() {
	vec3 world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	height = world_position.y;
	pattern_position = moves ? VERTEX : world_position;
	pattern_normal = moves ? NORMAL : normalize(mat3(MODEL_MATRIX) * NORMAL);
}
#endif

void fragment() {
	vec3 normal = normalize(pattern_normal);
	Placement place = place_flat(pattern_position, normal);
	vec4 relief = texture(relief_map, place.metres / tile);
	// Drawn out downward on upright things, as the rust runs.
	vec4 patches = texture(noise_map, place.metres * vec2(0.59, abs(normal.y) > 0.75 ? 0.59 : 0.37));

	float worth = patches.r * 0.7 + relief.b * 0.5;
	float metal = ramp(0.85 - bare_edge * 0.5 - bare, 0.85 + bare_edge * 0.5 - bare, worth) * (1.0 - relief.a * pits);
	vec3 rust = mix(deep_rust_color, rust_color, clamp(relief.b * 1.3 - 0.75 + patches.a * 0.8, 0.0, 1.0)) * (1.0 - 0.5 * relief.a);
	// Rust bleeds onto the metal around it.
	float stain = ramp(0.16, 0.0, worth - 0.85 + bare) * 0.6 + patches.b * 0.35 * (1.0 - bare);
	vec3 albedo = mix(rust, mix(metal_color * (0.75 + 0.5 * patches.a), rust_color * 0.8, stain), metal);

	float damp = ramp(wet_below + 1.0, wet_below - 1.0, height + (patches.g - 0.5) * 2.0);
	float film = moves ? 0.0 : water_film(height, patches.a);
	// Below the working level it wears a thin coat of slime, not that of the walls: one must see
	// the rungs that lead out of the empty canal.
	float coat = moves ? 0.0 : ramp(0.01, -0.01, height + (patches.a - 0.5) * 0.05);
	albedo = mix(albedo, SLIME_COLOR * (0.6 + relief.b), coat * 0.18);

	vec3 bent = bend_normal(normal, place, relief.xy, relief_strength * (1.0 - 0.6 * metal) * (1.0 - 0.3 * film));
	NORMAL = normalize((VIEW_MATRIX * vec4(moves ? mat3(MODEL_MATRIX) * bent : bent, 0.0)).xyz);
	ALBEDO = albedo * COLOR.rgb * (1.0 - max(damp * 0.35, film * 0.5));
	METALLIC = metal * metallic * (1.0 - 0.4 * stain);
	float roughness = mix(mix(roughness_rust, 0.5, damp * 0.8), roughness_metal + (relief.b - 0.55) * 0.3 + stain * 0.2, metal);
	ROUGHNESS = clamp(mix(roughness, 0.2 + 0.2 * relief.a, film), 0.05, 1.0);
	EMISSION = mirrored_hall(NORMAL, VIEW, ROUGHNESS, mix(0.04, metal_color.g, METALLIC));
}
