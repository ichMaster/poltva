shader_type spatial;
render_mode diffuse_lambert;
// Brickwork and stone slabs: laid pattern, tone of every block, damp, streaks, salts, soot.

#include "res://shaders/surface_common.gdshaderinc"

group_uniforms pattern;
uniform sampler2D relief_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D detail_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D tone_map : filter_nearest_mipmap_anisotropic, repeat_enable;
uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
// Length and height of one block with its joint, metres.
uniform vec2 block_size = vec2(0.26, 0.075);
// Blocks along and courses up in one tile of relief_map and detail_map.
uniform vec2 blocks_in_tile = vec2(8.0, 28.0);
// Blocks in one tile of tone_map.
uniform float blocks_in_tones = 64.0;
uniform vec3 pattern_origin = vec3(0.0);
uniform float relief_strength : hint_range(0.0, 1.5) = 1.0;

group_uniforms arches;
// Half width, height of the spring line, rise. A rise of 0 turns the arches off.
uniform vec3 vault = vec3(0.0);
// Radius, height of the centre, distance of the end walls from the middle, width of the ring.
uniform vec4 tunnel = vec4(0.0);

group_uniforms colour;
uniform vec3 block_color_a : source_color = vec3(0.4, 0.27, 0.22);
uniform vec3 block_color_b : source_color = vec3(0.33, 0.25, 0.22);
uniform vec3 block_color_burnt : source_color = vec3(0.18, 0.15, 0.15);
uniform vec3 joint_color : source_color = vec3(0.4, 0.37, 0.32);
uniform vec3 salt_color : source_color = vec3(0.62, 0.6, 0.55);
uniform vec3 algae_color : source_color = vec3(0.16, 0.2, 0.1);
uniform float tone_spread : hint_range(0.0, 1.0) = 0.5;
uniform float roughness_dry : hint_range(0.0, 1.0) = 0.92;

group_uniforms damp;
// Below this height the surface stays wet from the floods, metres.
uniform float wet_below = 3.0;
uniform float wet_fade = 2.2;
uniform float roughness_wet : hint_range(0.0, 1.0) = 0.34;
uniform float wet_darkening : hint_range(0.0, 1.0) = 0.5;
uniform float seep : hint_range(0.0, 1.0) = 0.7;
uniform float streaks : hint_range(0.0, 1.0) = 0.8;
uniform float trickle_speed = 0.035;
uniform float salts : hint_range(0.0, 1.0) = 0.6;
uniform float algae_below = 0.7;
uniform float soot_above = 9.0;
uniform float soot : hint_range(0.0, 1.0) = 0.5;
// Standing water on surfaces that face up.
uniform float puddles : hint_range(0.0, 1.0) = 0.0;

varying vec3 world_position;
varying vec3 world_normal;
varying flat vec2 arch_scale;

// Length along a quarter of an ellipse from its spring line, close to exact for flat arches.
float arc_length(float angle, float half_width, float rise) {
	return 0.5 * (half_width + rise) * angle - 0.25 * (half_width - rise) * sin(2.0 * angle);
}

// Stretches an arc a little so that a course sits exactly in the crown.
float fit_courses(float start, float arc) {
	return ((floor((start + arc) / block_size.y) + 0.5) * block_size.y - start) / arc;
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
	arch_scale = vec2(
			fit_courses(vault.y, arc_length(PI * 0.5, vault.x, vault.z + 0.001)),
			fit_courses(tunnel.y, PI * 0.5 * (tunnel.x + 0.001)));
}

// Courses follow the arches: they run along the canal over the vault and the tunnels, and
// stand on end in the ring around a tunnel mouth.
Placement place_masonry(vec3 position, vec3 normal) {
	Placement place = place_flat(position, normal);
	vec3 facing = abs(normal);
	// A diagonal wall is longer than its shadow on the axis. On rounded edges, where the
	// normal turns from pixel to pixel, this would only smear the pattern.
	if (facing.y < 0.2 && fwidth(normal.x) + fwidth(normal.z) < 0.0001) {
		place.metres.x /= max(facing.x, facing.z);
	}
	if (vault.z <= 0.0) {
		return place;
	}
	float side = position.x < 0.0 ? -1.0 : 1.0;
	float out_x = abs(position.x);
	bool beyond_hall = abs(position.z) > tunnel.z + 0.02;
	if (abs(normal.z) < 0.5) {
		vec3 centre = beyond_hall ? vec3(tunnel.x, tunnel.y, tunnel.x) : vault;
		if (position.y > centre.y && normal.y < 0.1) {
			float angle = atan((position.y - centre.y) / centre.z, out_x / centre.x);
			float scale = beyond_hall ? arch_scale.y : arch_scale.x;
			place.metres = vec2(position.z, centre.y + arc_length(angle, centre.x, centre.z) * scale);
			place.tangent = vec3(0.0, 0.0, 1.0);
			place.bitangent = side * vec3(normal.y, -normal.x, 0.0);
		}
	} else if (position.y > tunnel.y) {
		vec2 from_centre = vec2(out_x, position.y - tunnel.y);
		float distance_out = length(from_centre) - tunnel.x;
		if (distance_out < tunnel.w) {
			vec2 outward = normalize(from_centre);
			float angle = atan(outward.y, outward.x);
			place.metres = vec2(distance_out, tunnel.y + angle * tunnel.x * arch_scale.y);
			place.tangent = vec3(side * outward.x, outward.y, 0.0);
			place.bitangent = vec3(-side * outward.y, outward.x, 0.0);
		}
	}
	return place;
}

void fragment() {
	vec3 normal = normalize(world_normal);
	Placement place = place_masonry(world_position - pattern_origin, normal);
	vec2 metres = place.metres;
	vec2 blocks = metres / block_size;

	vec4 relief = texture(relief_map, blocks / blocks_in_tile);
	vec3 detail = texture(detail_map, blocks / blocks_in_tile).rgb;
	// A brick that is a piece of its own, such as one of an arch, shows no joints. Its
	// alpha comes from MaterialLibrary.
	relief = mix(vec4(0.5, 0.5, 1.0, 1.0), relief, COLOR.a);
	vec4 tone = texture(tone_map, blocks / blocks_in_tones);
	vec4 patches = texture(noise_map, metres / 7.3);
	float run = texture(noise_map, metres / vec2(3.7, 8.6) + vec2(0.37, 0.0)).b;
	float trickle = texture(noise_map, vec2(metres.x * 1.3, metres.y * 0.22 + TIME * trickle_speed)).a;

	// Colour of the blocks and joints, before the damp.
	vec3 block = mix(block_color_a, block_color_b, tone.g);
	block = mix(block, block_color_burnt, tone.b);
	block *= 1.0 + (tone.r - 0.5) * 2.0 * tone_spread;
	vec3 albedo = mix(joint_color, block, relief.a);
	albedo *= 0.45 + 1.1 * detail.r;

	// Damp rises from the water, seeps through in patches and runs down in streaks.
	float height = world_position.y;
	float facing_up = smoothstep(0.7, 0.9, normal.y);
	float flood = 1.0 - smoothstep(wet_below - wet_fade, wet_below + wet_fade, height + (patches.r - 0.5) * 3.6);
	float seeping = smoothstep(0.52, 0.72, patches.g + (detail.g - 0.5) * 0.08) * seep;
	float running = run * streaks * (1.0 - facing_up);
	float wet = clamp(max(flood, seeping) + running, 0.0, 1.0);

	// Salts bloom where the damp dries out, thickest in the joints and on worn edges.
	float drying = smoothstep(0.02, 0.3, wet) * (1.0 - smoothstep(0.35, 0.8, wet));
	float salt = drying * smoothstep(0.35, 0.8, detail.g + (patches.a - 0.5) * 0.5) * smoothstep(0.45, 0.65, patches.r) * salts;
	albedo = mix(albedo, salt_color, salt);

	float sooty = smoothstep(soot_above - 3.0, soot_above + 4.0, height + (patches.g - 0.5) * 6.0) * soot;
	albedo *= 1.0 - sooty * (0.6 + 0.4 * detail.g);

	float slime = 1.0 - smoothstep(algae_below - 0.5, algae_below + 0.5, height + (patches.a - 0.5) * 0.9 + (patches.r - 0.5) * 1.2);
	albedo = mix(albedo, algae_color * (0.5 + detail.r), slime * 0.75);

	albedo *= mix(vec3(1.0), vec3(1.0, 0.97, 0.94) * (1.0 - wet_darkening), wet);
	albedo *= relief.b * relief.b;

	// A film of water evens out the relief and shines. It is thinnest on dry, rough grain.
	float film = wet * smoothstep(0.1, 0.75, wet + (trickle - 0.5) * 0.7 * (1.0 - facing_up));
	float puddle = puddles * facing_up * smoothstep(0.5, 0.62, patches.g * 0.6 + patches.a * 0.12 + (1.0 - detail.b) * 0.4);
	float roughness = mix(roughness_dry, roughness_wet + (detail.r - 0.5) * 0.25 - tone.a * 0.08 + (1.0 - relief.a) * 0.18, film);
	roughness = mix(roughness, 0.06, puddle);

	vec3 bent = bend_normal(normal, place, relief.xy, relief_strength * (1.0 - 0.3 * film) * (1.0 - 0.95 * puddle));
	NORMAL = normalize((VIEW_MATRIX * vec4(bent, 0.0)).xyz);
	ALBEDO = albedo * COLOR.rgb * (1.0 - 0.3 * puddle);
	ROUGHNESS = clamp(roughness, 0.05, 1.0);
	SPECULAR = 0.5 * relief.b;
	EMISSION = mirrored_hall(NORMAL, VIEW, ROUGHNESS, 0.04) * relief.b;
}
