shader_type spatial;
render_mode diffuse_lambert;
// Worn damp timber. u runs along the grain, and every piece has a shift of its own in its UV.

#include "res://teaser/materials/film_surface.gdshaderinc"

uniform sampler2D grain_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
uniform vec2 grain_tile = vec2(2.4, 0.6);
uniform vec3 wood_color : source_color = vec3(0.4, 0.31, 0.22);
uniform vec3 grain_color : source_color = vec3(0.15, 0.11, 0.08);
uniform vec3 grey_color : source_color = vec3(0.37, 0.35, 0.31);
uniform float weathering : hint_range(0.0, 1.0) = 0.5;
uniform float relief_strength : hint_range(0.0, 2.0) = 1.1;
uniform float roughness_dry : hint_range(0.0, 1.0) = 0.8;
uniform float roughness_wet : hint_range(0.0, 1.0) = 0.28;
uniform float wet_below = 1.0;
uniform float damp_patches : hint_range(0.0, 1.0) = 0.6;

varying vec3 world_position;
varying vec3 world_normal;
varying flat vec2 shift;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
	shift = vec2(lot_of_place(NODE_POSITION_WORLD) * 7.0, lot_of_place(NODE_POSITION_WORLD.zxy) * 5.0);
}

void fragment() {
	vec3 normal = normalize(world_normal) * (FRONT_FACING ? 1.0 : -1.0);
	Placement place = place_by_uv(world_position, UV + shift, normal);
	vec4 wood = texture(grain_map, place.metres / grain_tile);
	vec4 fine = texture(grain_map, place.metres / grain_tile * vec2(1.7, 3.1) + 0.31);
	vec4 patches = texture(noise_map, place.metres * vec2(0.21, 0.33) + world_position.y * vec2(0.13, 0.17));

	vec3 albedo = mix(grain_color, wood_color, ramp(0.15, 0.8, wood.b * 0.75 + fine.b * 0.25));
	albedo = mix(albedo, grey_color * (0.55 + 0.7 * wood.b), weathering * ramp(0.35, 0.7, patches.g));
	albedo *= (0.25 + 0.75 * wood.a) * (0.65 + 0.7 * patches.a);

	float height = world_position.y;
	float damp = ramp(wet_below + 0.9, wet_below - 0.9, height + (patches.r - 0.5) * 1.6);
	damp = max(damp, ramp(0.5, 0.75, patches.r) * damp_patches);
	float film = clamp(1.1 + patches.a - height * 9.0, 0.0, 1.0);
	albedo *= 1.0 - max(damp * 0.42, film * 0.62);

	NORMAL = normalize(mat3(VIEW_MATRIX) * lean_normal(normal, place, (wood.xy * 2.0 - 1.0) * relief_strength + (fine.xy * 2.0 - 1.0) * 0.4));
	ALBEDO = albedo * COLOR.rgb;
	float roughness = mix(roughness_dry, roughness_wet + 0.3 * (1.0 - wood.b), damp);
	ROUGHNESS = mix(roughness, 0.16 + 0.2 * (1.0 - wood.b), film);
	SPECULAR = 0.4 * wood.a;
	AO = wood.a;
}
