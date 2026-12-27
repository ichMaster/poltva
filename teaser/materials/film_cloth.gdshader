shader_type spatial;
render_mode diffuse_lambert, cull_disabled;
// One layer of cloth. A lamp behind it makes it glow. The colour comes from the model.

#include "res://teaser/materials/film_surface.gdshaderinc"

uniform sampler2D weave_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D relief_map : filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
uniform float weave_tile = 0.3;
uniform float weave_strength : hint_range(0.0, 1.5) = 0.6;
uniform float crumple_strength : hint_range(0.0, 1.5) = 0.45;
uniform vec3 cloth_color : source_color = vec3(0.78, 0.74, 0.66);
uniform vec3 stain_color : source_color = vec3(0.36, 0.3, 0.22);
uniform float stains : hint_range(0.0, 1.0) = 0.6;
uniform vec3 passing_color : source_color = vec3(1.0, 0.88, 0.7);
uniform float passing : hint_range(0.0, 1.0) = 0.55;
// Metres that the lower edge moves in the draught. The alpha of the model tells how freely a place hangs.
uniform float draught = 0.02;

varying vec3 world_position;
varying vec3 world_normal;

void vertex() {
	vec3 world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float free = 1.0 - COLOR.a;
	VERTEX += NORMAL * free * draught * (sin(TIME * 0.9 + world.x * 1.3 + world.z * 1.7) + 0.5 * sin(TIME * 1.7 + world.y * 2.0 + world.x * 2.9));
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 normal = normalize(world_normal) * (FRONT_FACING ? 1.0 : -1.0);
	Placement place = place_by_uv(world_position, UV, normal);
	vec4 weave = texture(weave_map, UV / weave_tile);
	vec4 crumple = texture(relief_map, UV / 0.7);
	vec4 patches = texture(noise_map, UV / 1.7);
	float soaked = patches.r + (patches.a - 0.5) * 0.1;
	float stain = (0.4 * smoothstep(0.58, 0.64, soaked) + 0.3 * smoothstep(0.7, 0.76, soaked)
			+ 0.28 * smoothstep(0.035, 0.0, abs(soaked - 0.62))) * stains;
	vec3 albedo = mix(cloth_color, stain_color, stain) * (0.55 + 0.9 * weave.b) * (0.85 + 0.3 * patches.a);
	NORMAL = normalize(mat3(VIEW_MATRIX) * lean_normal(normal, place,
			(weave.xy * 2.0 - 1.0) * weave_strength + (crumple.xy * 2.0 - 1.0) * crumple_strength));
	ALBEDO = albedo * COLOR.rgb;
	BACKLIGHT = passing_color * COLOR.rgb * passing * (1.0 - 0.7 * stain) * max(1.0 + (weave.a - 0.5) * 1.2, 0.0);
	ROUGHNESS = 0.92;
	SPECULAR = 0.15;
}
