shader_type spatial;
render_mode diffuse_lambert;
// Everything without a pattern of its own: rope, lime, clay, paper, mud, sacks. Laid by UV.

#include "res://teaser/materials/film_surface.gdshaderinc"

uniform sampler2D relief_map : filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
uniform float tile = 0.6;
uniform vec3 color : source_color = vec3(0.5);
uniform vec3 worn_color : source_color = vec3(0.3);
uniform float wear : hint_range(0.0, 1.0) = 0.4;
uniform float mottle : hint_range(0.0, 1.0) = 0.4;
uniform float relief_strength : hint_range(0.0, 2.0) = 0.6;
uniform float roughness_low : hint_range(0.0, 1.0) = 0.7;
uniform float roughness_high : hint_range(0.0, 1.0) = 0.95;
// Strands of a rope per metre of its length. 0 turns them off.
uniform float strands = 0.0;
uniform vec3 passing_color : source_color = vec3(0.0);

varying vec3 world_position;
varying vec3 world_normal;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 normal = normalize(world_normal) * (FRONT_FACING ? 1.0 : -1.0);
	Placement place = place_by_uv(world_position, UV, normal);
	vec4 relief = texture(relief_map, place.metres / tile);
	vec4 patches = texture(noise_map, vec2(place.metres.x * 0.88 - place.metres.y * 0.47, place.metres.x * 0.47 + place.metres.y * 0.88) / (tile * 3.7));
	vec3 albedo = mix(color, worn_color, ramp(0.45, 0.7, patches.r * 0.75 + relief.a * 0.3) * wear);
	albedo *= 1.0 + (relief.b + patches.a - 1.0) * mottle;
	if (strands > 0.0) {
		float turn = (UV.x + UV.y * 1.4) * strands;
		float groove = abs(fract(turn) - 0.5) * 2.0;
		float seen = 1.0 - smoothstep(0.3, 0.8, fwidth(turn));
		albedo *= mix(0.8, mix(0.45, 1.05, smoothstep(0.0, 0.7, 1.0 - groove)), seen);
	}
	NORMAL = normalize(mat3(VIEW_MATRIX) * lean_normal(normal, place, (relief.xy * 2.0 - 1.0) * relief_strength));
	ALBEDO = albedo * COLOR.rgb;
	BACKLIGHT = passing_color * COLOR.rgb;
	ROUGHNESS = mix(roughness_low, roughness_high, clamp(relief.b * 0.6 + patches.g * 0.7 - 0.15, 0.0, 1.0));
	SPECULAR = 0.35;
}
