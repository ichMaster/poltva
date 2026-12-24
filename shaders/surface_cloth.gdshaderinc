// One layer of cloth, drawn from both sides. Light from behind passes through it, so a
// lamp makes it glow and people behind it show as silhouettes. With GLOSS defined it shines.

#include "res://shaders/surface_common.gdshaderinc"

uniform sampler2D weave_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief_map : filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
// One tile of the weave, metres. The texture holds 192 threads.
uniform float weave_tile = 0.42;
uniform float weave_strength : hint_range(0.0, 1.5) = 0.8;
uniform float crumple_tile = 0.7;
uniform float crumple_strength : hint_range(0.0, 1.5) = 0.4;
uniform vec3 cloth_color : source_color = vec3(0.75, 0.7, 0.6);
uniform vec3 stain_color : source_color = vec3(0.36, 0.3, 0.22);
uniform float stains : hint_range(0.0, 1.0) = 0.5;
// Colour and share of the light that passes through.
uniform vec3 passing_color : source_color = vec3(1.0, 0.85, 0.65);
uniform float passing : hint_range(0.0, 1.0) = 0.5;
// How much brighter the thin places of the weave are against the light.
uniform float passing_contrast : hint_range(0.0, 2.0) = 0.9;
#ifdef GLOSS
uniform float roughness : hint_range(0.0, 1.0) = 0.95;
uniform float roughness_spread : hint_range(0.0, 1.0) = 0.1;
uniform float specular : hint_range(0.0, 1.0) = 0.25;
#endif

varying vec3 world_position;
varying vec3 world_normal;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 normal = normalize(FRONT_FACING ? world_normal : -world_normal);
	Placement place = place_flat(world_position, normal);
	vec4 weave = texture(weave_map, place.metres / weave_tile);
	vec4 crumple = texture(relief_map, place.metres / crumple_tile);
	vec4 patches = texture(noise_map, place.metres / 2.3);

	// Water stains: a faint patch with a dark line where it dried.
	float soaked = patches.r + (patches.a - 0.5) * 0.1;
	float stain = (0.4 * smoothstep(0.58, 0.64, soaked) + 0.3 * smoothstep(0.7, 0.76, soaked)
			+ 0.28 * smoothstep(0.035, 0.0, abs(soaked - 0.62))) * stains;
	vec3 albedo = mix(cloth_color, stain_color, stain) * (0.55 + 0.9 * weave.b) * (0.9 + 0.2 * patches.a);

	vec3 bent = bend_normal(normal, place, weave.xy, weave_strength);
	bent = bend_normal(bent, place, crumple.xy, crumple_strength);
	NORMAL = normalize((VIEW_MATRIX * vec4(bent, 0.0)).xyz);
	ALBEDO = albedo * COLOR.rgb;
	BACKLIGHT = passing_color * COLOR.rgb * passing * (1.0 - 0.7 * stain) * max(1.0 + (weave.a - 0.5) * 2.0 * passing_contrast, 0.0);
#ifdef GLOSS
	ROUGHNESS = clamp(roughness + (crumple.b - 0.5) * 2.0 * roughness_spread, 0.05, 1.0);
	SPECULAR = specular;
	EMISSION = mirrored_hall(NORMAL, VIEW, ROUGHNESS, 0.16 * specular * specular);
#endif
}
