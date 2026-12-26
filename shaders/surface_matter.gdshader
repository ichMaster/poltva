shader_type spatial;
render_mode diffuse_lambert;
// Everything without a pattern of its own: mud, moss, plaster, clay, paint, rope, leaves, coats
// and skin.

#include "res://shaders/surface_common.gdshaderinc"

uniform sampler2D relief_map : filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
uniform float tile = 0.6;
uniform vec3 color : source_color = vec3(0.5);
uniform vec3 worn_color : source_color = vec3(0.3);
uniform float wear : hint_range(0.0, 1.0) = 0.4;
// How soft the edges of the worn places are. Plaster and paint break off sharply.
uniform float wear_edge : hint_range(0.01, 0.5) = 0.25;
uniform float mottle : hint_range(0.0, 1.0) = 0.4;
uniform float relief_strength : hint_range(0.0, 2.0) = 0.5;
uniform float roughness_low : hint_range(0.0, 1.0) = 0.8;
uniform float roughness_high : hint_range(0.0, 1.0) = 0.95;
uniform float specular : hint_range(0.0, 1.0) = 0.4;
uniform vec3 passing_color : source_color = vec3(0.0);
// Share of what faces up that lies under a thin sheet of water.
uniform float puddles : hint_range(0.0, 1.0) = 0.0;
// How much of the damp below the working level and above the water it takes on.
uniform float soaks : hint_range(0.0, 1.0) = 1.0;
// Strands of a rope per metre. 0 turns them off.
uniform float strands = 0.0;
// Keeps the pattern on things that move.
uniform bool moves = false;

varying vec3 pattern_position;
varying vec3 pattern_normal;
varying vec3 world_normal;
varying float height;

void vertex() {
	vec3 world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	height = world_position.y;
	pattern_position = moves ? VERTEX : world_position;
	world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
	pattern_normal = moves ? NORMAL : world_normal;
}

void fragment() {
	Placement place = place_flat(pattern_position, normalize(pattern_normal));
	vec4 relief = texture(relief_map, place.metres / tile);
	// Askew to the relief, so that the two never repeat together.
	vec4 patches = texture(noise_map, vec2(place.metres.x * 0.88 - place.metres.y * 0.47, place.metres.x * 0.47 + place.metres.y * 0.88) / (tile * 3.7));

	float worth = patches.r * 0.75 + relief.a * (0.05 + wear_edge);
	float worn = ramp(0.575 - wear_edge * 0.5, 0.575 + wear_edge * 0.5, worth) * wear;
	vec3 albedo = mix(color, worn_color, worn);
	// A broken edge lies in shadow.
	albedo *= 1.0 - ramp(0.03, 0.0, abs(worth - 0.575)) * wear * max(0.45 - wear_edge * 3.0, 0.0);
	albedo *= 1.0 + (relief.b + patches.a - 1.0) * mottle;

	vec3 normal = normalize(world_normal);
	if (strands > 0.0) {
		// Strands wind around the rope: they shift with the facing.
		float turn = dot(pattern_position, vec3(1.0, 0.93, 1.07)) * strands + dot(normal, vec3(0.45, 0.4, -0.45));
		float width = fwidth(turn);
		float groove = abs(fract(turn) - 0.5) * 2.0;
		albedo *= mix(0.82, mix(0.55, 1.02, smoothstep(0.0, 0.7, 1.0 - groove)), 1.0 - smoothstep(0.3, 0.8, width));
	}
	float film = 0.0;
	float puddle = 0.0;
	if (!moves) {
		film = water_film(height, patches.a) * soaks;
		puddle = puddles * ramp(0.8, 0.95, normal.y) * ramp(0.56, 0.44, patches.g * 0.75 + relief.b * 0.25);
		normal = bend_normal(normal, place, relief.xy, relief_strength * (1.0 - 0.96 * puddle));
	}
	NORMAL = normalize((VIEW_MATRIX * vec4(normal, 0.0)).xyz);
	ALBEDO = albedo * COLOR.rgb * (1.0 - 0.45 * max(film, puddle));
	BACKLIGHT = passing_color * COLOR.rgb;
	float roughness = mix(roughness_low, roughness_high, clamp(relief.b * 0.6 + patches.g * 0.7 - 0.15, 0.0, 1.0));
	ROUGHNESS = mix(mix(roughness, 0.2, film), 0.05, puddle);
	SPECULAR = specular;
	EMISSION = mirrored_hall(NORMAL, VIEW, ROUGHNESS, 0.16 * specular * specular);
}
