shader_type spatial;
render_mode diffuse_lambert, specular_disabled;
// Worn damp timber. MaterialLibrary stores the direction of the grain and a variant of
// every board in COLOR.a. Without them the grain is guessed from the facing: boards and
// beams lie across the hall, long timbers run along it. Wet timber mirrors the hall, but not the
// lamps, because that would cost GPU time for every one of them.

#include "res://shaders/surface_common.gdshaderinc"

uniform sampler2D grain_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
// Size of one tile of grain_map along and across the grain, metres.
uniform vec2 grain_tile = vec2(2.4, 0.6);
uniform vec3 wood_color : source_color = vec3(0.5, 0.4, 0.3);
uniform vec3 grain_color : source_color = vec3(0.24, 0.17, 0.12);
uniform vec3 grey_color : source_color = vec3(0.45, 0.43, 0.39);
uniform float weathering : hint_range(0.0, 1.0) = 0.45;
uniform float relief_strength : hint_range(0.0, 2.0) = 1.0;
uniform float roughness_dry : hint_range(0.0, 1.0) = 0.82;
uniform float roughness_wet : hint_range(0.0, 1.0) = 0.36;
// Below this height the timber stays wet, metres.
uniform float wet_below = 1.6;
uniform float damp_patches : hint_range(0.0, 1.0) = 0.5;
// Keeps the pattern on things that move.
uniform bool moves = false;

varying vec3 pattern_position;
varying vec3 pattern_normal;
varying float height;
varying flat vec3 known_grain;
varying flat float variant;

// The same as MaterialLibrary.grain_direction().
vec3 grain_direction(float index) {
	float turn = (index < 7.5 ? index : (index < 11.5 ? index - 8.0 : index - 7.0)) * PI / 8.0;
	return index < 7.5 ? vec3(0.0, sin(turn), cos(turn)) : vec3(cos(turn), sin(turn), 0.0);
}

void vertex() {
	vec3 world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	height = world_position.y;
	pattern_position = moves ? VERTEX : world_position;
	pattern_normal = moves ? NORMAL : normalize(mat3(MODEL_MATRIX) * NORMAL);
	float code = floor(COLOR.a * 255.0 + 0.5);
	variant = code > 254.5 ? 8.0 : mod(code, 17.0);
	vec3 grain = grain_direction(floor(code / 17.0));
	known_grain = code > 254.5 ? vec3(0.0) : (moves ? grain : normalize(mat3(MODEL_MATRIX) * grain));
}

void fragment() {
	vec3 normal = normalize(pattern_normal);
	vec3 facing = abs(normal);
	vec3 grain = known_grain;
	if (dot(grain, grain) < 0.5) {
		grain = facing.x > max(facing.y, facing.z) ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
	}
	// Two sides of the timber around the grain. The texture lies on the one faced most.
	vec3 side_a = normalize(cross(grain, abs(grain.y) > 0.7 ? vec3(1.0, 0.0, 0.0) : vec3(0.0, 1.0, 0.0)));
	vec3 side_b = cross(side_a, grain);
	vec3 across = abs(dot(normal, side_a)) > abs(dot(normal, side_b)) ? side_b : side_a;
	Placement place;
	place.metres = vec2(dot(pattern_position, grain) + variant * 0.83, dot(pattern_position, across) + variant * 0.137);
	place.tangent = grain;
	place.bitangent = across;

	// The sawn end of a timber shows short, dark fibres.
	float end = step(0.8, abs(dot(normal, grain)));
	if (end > 0.0) {
		place.metres = vec2(dot(pattern_position, side_a) * 9.0, dot(pattern_position, side_b)) + variant;
		place.tangent = side_a;
		place.bitangent = side_b;
	}

	vec4 wood = texture(grain_map, place.metres / grain_tile);
	vec4 patches = texture(noise_map, pattern_position.xz / 3.1 + pattern_position.y * vec2(0.31, 0.17));

	vec3 albedo = mix(grain_color, wood_color, ramp(0.15, 0.8, wood.b));
	albedo = mix(albedo, grey_color * (0.55 + 0.7 * wood.b), weathering * ramp(0.35, 0.7, patches.g));
	// Every board has a tone of its own.
	albedo *= (0.25 + 0.75 * wood.a) * (0.7 + 0.6 * patches.a) * (0.82 + 0.022 * variant) * (1.0 - 0.45 * end);

	float damp = ramp(wet_below + 1.3, wet_below - 1.3, height + (patches.r - 0.5) * 2.0);
	damp = max(damp, ramp(0.55, 0.75, patches.r) * damp_patches);
	float film = moves ? 0.0 : water_film(height, patches.a);
	// Below the working level the timber is black and slimy, with green at the edge.
	float coat = moves ? 0.0 : ramp(0.01, -0.01, height + (patches.a - 0.5) * 0.06);
	float green = moves ? 0.0 : ramp(0.5, 0.0, height + (patches.g - 0.5) * 0.7) * (1.0 - coat);
	albedo = mix(albedo, SLIME_COLOR * (0.5 + wood.b) * (1.0 + 1.5 * green), max(coat * 0.96, green * 0.6));
	albedo *= 1.0 - max(damp * 0.42, film * 0.62);

	vec3 bent = bend_normal(normal, place, wood.xy, relief_strength * (1.0 - 0.3 * damp));
	NORMAL = normalize((VIEW_MATRIX * vec4(moves ? mat3(MODEL_MATRIX) * bent : bent, 0.0)).xyz);
	ALBEDO = albedo * COLOR.rgb;
	float roughness = mix(roughness_dry, roughness_wet + 0.2 * (1.0 - wood.b), damp);
	roughness = mix(roughness, 0.16 + 0.2 * (1.0 - wood.b), max(film, coat * 0.7));
	EMISSION = mirrored_dimly(NORMAL, VIEW, roughness) * wood.a;
}
