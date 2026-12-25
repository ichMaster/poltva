shader_type spatial;
render_mode diffuse_lambert;
// The chains of the hall: the look of surface_metal.gdshader, and what hangs free below the
// middle tier can swing. The chains of all three tiers share meshes, so the ends that the lost
// lowest tier leaves cannot be moved as nodes. TierBreak sets the parameters of the swing.

#include "res://shaders/surface_common.gdshaderinc"

uniform sampler2D relief_map : filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
uniform float tile = 0.4;
uniform vec3 metal_color : source_color = vec3(0.42, 0.41, 0.4);
uniform vec3 rust_color : source_color = vec3(0.4, 0.2, 0.1);
uniform vec3 deep_rust_color : source_color = vec3(0.17, 0.1, 0.07);
// Share of the surface that shows metal.
uniform float bare : hint_range(0.0, 1.0) = 0.25;
uniform float relief_strength : hint_range(0.0, 2.0) = 0.8;
uniform float roughness_metal : hint_range(0.0, 1.0) = 0.42;
uniform float roughness_rust : hint_range(0.0, 1.0) = 0.9;
uniform float wet_below = 1.6;
// Keeps the pattern on things that move. The chains do not move as nodes.
uniform bool moves = false;

group_uniforms swing;
// The chains of the lowest tier hang from this height.
uniform float hook_y = 5.3;
// How far a chain swings to each side, in radians, and where in its swing it is.
uniform float swing_angle = 0.0;
uniform float swing_phase = 0.0;

varying vec3 pattern_position;
varying vec3 pattern_normal;
varying float height;

void vertex() {
	vec3 world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	height = world_position.y;
	pattern_position = moves ? VERTEX : world_position;
	pattern_normal = moves ? NORMAL : normalize(mat3(MODEL_MATRIX) * NORMAL);
	// Neighbours swing at different moments. Over the width of one chain the phase hardly changes.
	float phase = swing_phase + dot(world_position.xz, vec2(0.31, 0.45));
	float below = max(hook_y - world_position.y, 0.0);
	VERTEX.xz += vec2(sin(phase), 0.7 * sin(phase * 1.13 + 1.0)) * swing_angle * below;
}

void fragment() {
	vec3 normal = normalize(pattern_normal);
	Placement place = place_flat(pattern_position, normal);
	vec4 relief = texture(relief_map, place.metres / tile);
	vec4 patches = texture(noise_map, place.metres / 1.7);

	float metal = smoothstep(0.75 - bare, 0.95 - bare, patches.r * 0.7 + relief.b * 0.5) * (1.0 - relief.a);
	vec3 rust = mix(deep_rust_color, rust_color, clamp(relief.b * 1.3 - 0.35 + (patches.a - 0.5) * 0.8, 0.0, 1.0));
	float wet = 1.0 - smoothstep(wet_below - 1.0, wet_below + 1.0, height + (patches.g - 0.5) * 2.0);

	vec3 bent = bend_normal(normal, place, relief.xy, relief_strength * (1.0 - 0.6 * metal));
	NORMAL = normalize((VIEW_MATRIX * vec4(moves ? mat3(MODEL_MATRIX) * bent : bent, 0.0)).xyz);
	ALBEDO = mix(rust, metal_color, metal) * COLOR.rgb * (1.0 - 0.35 * wet);
	METALLIC = metal * 0.85;
	ROUGHNESS = mix(mix(roughness_rust, 0.45, wet * 0.8), roughness_metal, metal);
	EMISSION = mirrored_hall(NORMAL, VIEW, ROUGHNESS, mix(0.04, metal_color.g, METALLIC));
}
