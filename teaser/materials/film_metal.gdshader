shader_type spatial;
render_mode diffuse_lambert;
// Iron eaten by rust, paint that comes off, brass. After shaders/surface_metal.gdshaderinc, laid by UV.

#include "res://teaser/materials/film_surface.gdshaderinc"

uniform sampler2D relief_map : filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
uniform float tile = 0.4;
uniform vec3 metal_color : source_color = vec3(0.42, 0.41, 0.4);
uniform float metallic : hint_range(0.0, 1.0) = 0.85;
uniform vec3 rust_color : source_color = vec3(0.35, 0.185, 0.105);
uniform vec3 deep_rust_color : source_color = vec3(0.17, 0.1, 0.07);
uniform float bare : hint_range(0.0, 1.0) = 0.25;
uniform float bare_edge : hint_range(0.01, 0.5) = 0.2;
uniform float pits : hint_range(0.0, 1.0) = 1.0;
uniform float relief_strength : hint_range(0.0, 2.0) = 0.8;
uniform float roughness_metal : hint_range(0.0, 1.0) = 0.38;
uniform float roughness_rust : hint_range(0.0, 1.0) = 0.85;
uniform float wet : hint_range(0.0, 1.0) = 0.4;
// The colour of the model is that of the paint, and rust takes only a part of it. On bare iron it is that of all.
uniform bool all_bare = false;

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
	vec4 relief = texture(relief_map, place.metres / tile);
	vec4 patches = texture(noise_map, place.metres * 0.47 + world_position.xz * 0.05);
	float worth = patches.r * 0.7 + relief.b * 0.5;
	float metal = ramp(0.85 - bare_edge * 0.5 - bare, 0.85 + bare_edge * 0.5 - bare, worth) * (1.0 - relief.a * pits);
	vec3 rust = mix(deep_rust_color, rust_color, clamp(relief.b * 1.3 - 0.75 + patches.a * 0.8, 0.0, 1.0)) * (1.0 - 0.5 * relief.a);
	float stain = ramp(0.16, 0.0, worth - 0.85 + bare) * 0.6 + patches.b * 0.35 * (1.0 - bare);
	vec3 paint = all_bare ? vec3(1.0) : COLOR.rgb;
	vec3 albedo = mix(rust * mix(vec3(1.0), paint, 0.3), mix(metal_color * (0.75 + 0.5 * patches.a) * paint, rust_color * 0.8, stain), metal);
	albedo *= all_bare ? COLOR.rgb : vec3(1.0);
	float damp = max(ramp(0.5, 0.75, patches.g) * wet, clamp(1.0 - world_position.y * 2.0, 0.0, 1.0));
	NORMAL = normalize(mat3(VIEW_MATRIX) * lean_normal(normal, place, (relief.xy * 2.0 - 1.0) * relief_strength * (1.0 - 0.6 * metal) * (1.0 - 0.5 * damp)));
	ALBEDO = albedo * (1.0 - damp * 0.45);
	METALLIC = metal * metallic * (1.0 - 0.4 * stain);
	float roughness = mix(roughness_rust, roughness_metal + (relief.b - 0.55) * 0.3 + stain * 0.2, metal);
	ROUGHNESS = clamp(mix(roughness, 0.2 + 0.2 * relief.a, damp), 0.05, 1.0);
}
