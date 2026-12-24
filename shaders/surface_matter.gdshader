shader_type spatial;
render_mode diffuse_lambert;
// Everything without a pattern of its own: mud, paint, rope, leaves, coats and skin.

#include "res://shaders/surface_common.gdshaderinc"

uniform sampler2D relief_map : filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
uniform float tile = 0.6;
uniform vec3 color : source_color = vec3(0.5);
uniform vec3 worn_color : source_color = vec3(0.3);
uniform float wear : hint_range(0.0, 1.0) = 0.4;
uniform float mottle : hint_range(0.0, 1.0) = 0.4;
uniform float relief_strength : hint_range(0.0, 2.0) = 0.5;
uniform float roughness_low : hint_range(0.0, 1.0) = 0.8;
uniform float roughness_high : hint_range(0.0, 1.0) = 0.95;
uniform float specular : hint_range(0.0, 1.0) = 0.4;
uniform vec3 passing_color : source_color = vec3(0.0);
// Strands of a rope per metre. 0 turns them off.
uniform float strands = 0.0;
// Keeps the pattern on things that move.
uniform bool moves = false;

varying vec3 pattern_position;
varying vec3 pattern_normal;
varying vec3 world_normal;

void vertex() {
	pattern_position = moves ? VERTEX : (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
	pattern_normal = moves ? NORMAL : world_normal;
}

void fragment() {
	Placement place = place_flat(pattern_position, normalize(pattern_normal));
	vec4 relief = texture(relief_map, place.metres / tile);
	vec4 patches = texture(noise_map, place.metres / (tile * 3.7));

	float worn = smoothstep(0.45, 0.7, patches.r * 0.75 + relief.a * 0.3) * wear;
	vec3 albedo = mix(color, worn_color, worn);
	albedo *= 1.0 + (relief.b + patches.a - 1.0) * mottle;

	vec3 normal = normalize(world_normal);
	if (strands > 0.0) {
		// Strands wind around the rope: they shift with the facing.
		float turn = dot(pattern_position, vec3(1.0, 0.93, 1.07)) * strands + dot(normal, vec3(0.45, 0.4, -0.45));
		float width = fwidth(turn);
		float groove = abs(fract(turn) - 0.5) * 2.0;
		albedo *= mix(0.82, mix(0.55, 1.02, smoothstep(0.0, 0.7, 1.0 - groove)), 1.0 - smoothstep(0.3, 0.8, width));
	}
	if (!moves) {
		normal = bend_normal(normal, place, relief.xy, relief_strength);
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(normal, 0.0)).xyz);
	ALBEDO = albedo * COLOR.rgb;
	BACKLIGHT = passing_color * COLOR.rgb;
	ROUGHNESS = mix(roughness_low, roughness_high, clamp(relief.b * 0.6 + patches.g * 0.7 - 0.15, 0.0, 1.0));
	SPECULAR = specular;
	EMISSION = mirrored_hall(NORMAL, VIEW, ROUGHNESS, 0.16 * specular * specular);
}
