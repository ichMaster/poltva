// Brickwork and stone slabs: laid pattern, tone of every block, damp, running water, salts,
// slime and soot. For surface_masonry.gdshader and, with VAULTED, for the brick of the hall.
//
// The relief texture holds a small number of blocks. Every block of a wall takes one of them by
// chance, so a tunnel of any length shows no repetition. What differs from block to block
// comes from the same chance and costs no texture. The stains lie askew for the same reason.
// Relief in depth, fine grain and running water are read only as near as one can see them.
//
// Every pixel of the level goes through here: measure before you add a line.

#include "res://shaders/surface_common.gdshaderinc"

group_uniforms pattern;
uniform sampler2D relief_map : filter_linear_mipmap_anisotropic, repeat_enable;
// What has settled on the walls, ready made so that no pixel has to work it out, and the same for
// all masonry. Large patches: height of the damp in R, places where it seeps through in G, salts
// at their rims in B, where the film of water shines in A.
global uniform sampler2D wall_stains : filter_linear_mipmap, repeat_enable;
// And what has run down: grime in R, lime in G, water in B, and a fine grain in A.
global uniform sampler2D wall_runs : filter_linear_mipmap, repeat_enable;
// Threads of running water: normal in RG, thickness in B, the wet bed in A.
global uniform sampler2D wall_trickles : filter_linear_mipmap, repeat_enable;
// Fine grain of a broken face: normal in RG, height in B.
global uniform sampler2D wall_grain : filter_linear_mipmap, repeat_enable;
// Length and height of one block with its joint, metres.
uniform vec2 block_size = vec2(0.26, 0.075);
// Blocks along and courses up in one tile of relief_map. A tile of bricks, which has more than 20
// courses, ends in a pair of courses with one missing brick and two pairs that are cut into headers.
uniform vec2 blocks_in_tile = vec2(8.0, 28.0);
// Whether a brick may be missing here and there.
uniform bool gaps = false;
uniform vec3 pattern_origin = vec3(0.0);
uniform float relief_strength : hint_range(0.0, 1.5) = 1.0;
// For arches and vaults outside the hall: the script of the model gives the metres along and
// across the courses as UV. Everything else is laid from the world position.
uniform bool laid_by_uv = false;

#ifdef VAULTED
group_uniforms arches;
// Half width, height of the spring line, rise. A rise of 0 turns the arches off.
uniform vec3 vault = vec3(0.0);
// Radius, height of the centre, distance of the end walls from the middle, width of the ring.
uniform vec4 tunnel = vec4(0.0);
#endif

group_uniforms colour;
uniform vec3 block_color_a : source_color = vec3(0.4, 0.27, 0.22);
uniform vec3 block_color_b : source_color = vec3(0.33, 0.25, 0.22);
uniform vec3 block_color_burnt : source_color = vec3(0.18, 0.15, 0.15);
uniform vec3 joint_color : source_color = vec3(0.4, 0.37, 0.32);
uniform vec3 salt_color : source_color = vec3(0.56, 0.55, 0.51);
uniform vec3 algae_color : source_color = vec3(0.16, 0.2, 0.1);
uniform vec3 grime_color : source_color = vec3(0.17, 0.16, 0.135);
uniform float tone_spread : hint_range(0.0, 1.0) = 0.5;
uniform float grime : hint_range(0.0, 1.0) = 0.5;
uniform float roughness_dry : hint_range(0.0, 1.0) = 0.92;

group_uniforms damp;
// Below this height the surface stays damp from the floods, metres.
uniform float wet_below = 3.0;
uniform float wet_fade = 2.2;
uniform float roughness_wet : hint_range(0.0, 1.0) = 0.24;
uniform float wet_darkening : hint_range(0.0, 1.0) = 0.5;
uniform float seep : hint_range(0.0, 1.0) = 0.7;
uniform float streaks : hint_range(0.0, 1.0) = 0.8;
uniform float trickle_speed = 0.05;
uniform float salts : hint_range(0.0, 1.0) = 0.6;
uniform float algae_below = 0.7;
// What is always under water between two droughts is slimy up to a sharp line at the working level.
uniform float slime : hint_range(0.0, 1.0) = 1.0;
uniform float soot_above = 9.0;
uniform float soot : hint_range(0.0, 1.0) = 0.5;
// Standing water on surfaces that face up.
uniform float puddles : hint_range(0.0, 1.0) = 0.0;

varying vec3 world_position;
varying vec3 world_normal;
#ifdef VAULTED
varying flat vec2 arch_scale;
#endif

// Up to these distances the relief has depth, the face shows its fine grain, and water runs.
const float DEPTH_M = 4.0;
const float GRAIN_M = 3.5;
const float TRICKLE_M = 6.5;
// One of so many courses of a brick wall shows headers.
const float HEADERS_EVERY = 6.0;
// How deep the hole of a missing brick is.
const float HOLE_M = 0.1;
// Two walls that face each other lie at the same place of the pattern. One of them takes its blocks
// from so many blocks further on, or both would miss the same bricks.
const float APART = 37.0;

#ifdef VAULTED
// Length along a quarter of an ellipse from its spring line, close to exact for flat arches.
float arc_length(float angle, float half_width, float rise) {
	return 0.5 * (half_width + rise) * angle - 0.25 * (half_width - rise) * sin(2.0 * angle);
}

// Stretches an arc a little so that a course sits exactly in the crown.
float fit_courses(float start, float arc) {
	return ((floor((start + arc) / block_size.y) + 0.5) * block_size.y - start) / arc;
}
#endif

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
#ifdef VAULTED
	arch_scale = vec2(
			fit_courses(vault.y, arc_length(PI * 0.5, vault.x, vault.z + 0.001)),
			fit_courses(tunnel.y, PI * 0.5 * (tunnel.x + 0.001)));
#endif
}

// Courses follow the arches: they run along the canal over the vault and the tunnels, and
// stand on end in the ring around a tunnel mouth. The shift is a number of blocks, see APART.
Placement place_masonry(vec3 position, vec3 normal, out float shift) {
	Placement place = place_flat(position, normal);
	vec3 facing = abs(normal);
	shift = facing.y <= 0.75 && (facing.x > facing.z ? normal.x : normal.z) < 0.0 ? APART : 0.0;
	float most = max(facing.x, max(facing.y, facing.z));
	// A slope or a diagonal wall is longer than its shadow on the axis. On rounded edges, where the
	// normal turns from pixel to pixel, this would only smear the pattern.
	if (most < 0.97 && fwidth(most) < 0.00004) {
		if (facing.y > 0.75) {
			place.tangent = normalize(vec3(0.0, -normal.z, normal.y));
			place.bitangent = cross(normal, place.tangent);
		} else {
			place.tangent = normalize(vec3(normal.z, 0.0, -normal.x));
			place.bitangent = cross(normal, place.tangent);
		}
		place.metres = vec2(dot(position, place.tangent), dot(position, place.bitangent));
		return place;
	}
#ifdef VAULTED
	if (vault.z <= 0.0) {
		return place;
	}
	float side = position.x < 0.0 ? -1.0 : 1.0;
	float out_x = abs(position.x);
	// The two halves of a vault share the course in the crown.
	float half_shift = position.x > 0.5 * block_size.y ? APART : 0.0;
	bool beyond_hall = abs(position.z) > tunnel.z + 0.02;
	if (abs(normal.z) < 0.5) {
		vec3 centre = beyond_hall ? vec3(tunnel.x, tunnel.y, tunnel.x) : vault;
		if (position.y > centre.y && normal.y < 0.1) {
			float angle = atan((position.y - centre.y) / centre.z, out_x / centre.x);
			float scale = beyond_hall ? arch_scale.y : arch_scale.x;
			place.metres = vec2(position.z, centre.y + arc_length(angle, centre.x, centre.z) * scale);
			place.tangent = vec3(0.0, 0.0, 1.0);
			place.bitangent = side * vec3(normal.y, -normal.x, 0.0);
			shift = half_shift;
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
			shift = half_shift;
		}
	}
#endif
	return place;
}

// The directions in which the UV of the model grows.
Placement place_by_uv(vec3 position, vec2 uv, vec3 normal) {
	vec3 across_x = dFdx(position);
	vec3 across_y = dFdy(position);
	vec2 uv_x = dFdx(uv);
	vec2 uv_y = dFdy(uv);
	float turn = uv_x.x * uv_y.y - uv_y.x * uv_x.y < 0.0 ? -1.0 : 1.0;
	Placement place;
	place.metres = uv;
	place.tangent = turn * (across_x * uv_y.y - across_y * uv_x.y);
	place.tangent = normalize(place.tangent - normal * dot(place.tangent, normal) + vec3(0.0, 0.0, 1e-9));
	place.bitangent = turn * (across_y * uv_x.x - across_x * uv_y.x);
	place.bitangent = normalize(place.bitangent - normal * dot(place.bitangent, normal) + vec3(0.0, 1e-9, 0.0));
	return place;
}

// Four even numbers from 0 to 1 for a pair of whole numbers. Shorter than "Hash without Sine" by
// D. Hoskins, after which it is made, and as even.
vec4 chance(vec2 of) {
	vec2 p = fract(of * vec2(0.1031, 0.0973));
	p += dot(p, p.yx + 33.33);
	float both = p.x + p.y;
	return fract(vec4(p.x * both, p.y * both, p.x * p.y, both * both * 1.37));
}

struct Block {
	// Place in relief_map.
	vec2 uv;
	// From the lower left corner of the block with its joints, in blocks.
	vec2 inside;
	// What fell to this block by chance.
	vec4 lot;
};

// The block at a place given in blocks, and the one of the texture that it shows.
Block find_block(vec2 blocks) {
	Block block;
	bool bricks = blocks_in_tile.y > 20.0;
	// Pairs of courses, because the odd ones are shifted by half a block.
	float pairs = blocks_in_tile.y * 0.5 - (bricks ? (gaps ? 2.0 : 3.0) : 0.0);
	float course = floor(blocks.y);
	float odd = 2.0 * fract(course * 0.5);
	float along = blocks.x + 0.5 * odd;
	float column = floor(along);
	block.inside = vec2(along - column, blocks.y - course);
	block.lot = chance(vec2(column, course) + 71.0);
	float pair = floor(block.lot.y * pairs);
	if (bricks && fract(course / HEADERS_EVERY) < 0.5 / HEADERS_EVERY) {
		pair = blocks_in_tile.y * 0.5 - (block.lot.y < 0.5 ? 1.0 : 2.0);
		block.lot.zw = fract(block.lot.zw + step(0.5, block.inside.x) * vec2(0.37, 0.61));
	}
	vec2 from = vec2(floor(block.lot.x * blocks_in_tile.x) - 0.5 * odd, pair * 2.0 + odd);
	block.uv = (from + block.inside) * (1.0 / blocks_in_tile);
	return block;
}

// Metres above the middle of the face, from the blue channel of the relief. The numbers are
// those of tools/textures/make_textures.gd.
float level_of(float blue) {
	return blue < 0.45 ? mix(-0.018, -0.003, blue * 2.5) : mix(-0.010, 0.014, blue * 2.0 - 1.0);
}

void fragment() {
	vec3 normal = world_normal;
	Placement place;
	float shift = 0.0;
	if (laid_by_uv) {
		place = place_by_uv(world_position, UV, normal);
	} else {
		place = place_masonry(world_position - pattern_origin, normal, shift);
	}
	float away = -VERTEX.z;
	vec2 metres = place.metres;
	vec2 blocks = metres * (1.0 / block_size);
	vec2 step_x = dFdx(blocks);
	vec2 step_y = dFdy(blocks);
	// Courses per pixel. Where they get thinner than a pixel, their tones melt into one.
	float melt = ramp(0.35, 1.0, abs(step_x.y) + abs(step_y.y));
	step_x *= 1.0 / blocks_in_tile;
	step_y *= 1.0 / blocks_in_tile;
	// After the derivatives, which must not see where the shift begins.
	blocks.x += shift;
#ifndef VAULTED
	// Under a vault the stains of the two halves meet in the crown, so they stay where they are.
	metres.x += shift * block_size.x;
#endif

	Block block = find_block(blocks);
	vec4 relief;
	if (COLOR.a < 0.6) {
		// A brick that is a piece of its own, such as one of an arch, shows no joints and one tone
		// all over. Its alpha comes from MaterialLibrary.
		block.lot = chance(vec2(floor(COLOR.a * 255.0 + 0.5), 5.0));
		relief = vec4(0.5, 0.5, 0.75, 0.6);
	} else {
		float hole = -1.0;
		float near = 0.0;
		if (away < DEPTH_M) {
			// The eye sees the joints behind the edges of the blocks: move the place along the view by
			// the depth of the relief.
			near = 1.0 - ramp(DEPTH_M * 0.6, DEPTH_M, away);
			vec3 view = normalize(CAMERA_POSITION_WORLD - world_position);
			vec3 ray = vec3(dot(view, place.tangent), dot(view, place.bitangent), max(dot(view, normal), 0.2));
			float blue = textureGrad(relief_map, block.uv, step_x, step_y).b;
			vec2 from_gap = abs(block.uv * blocks_in_tile - vec2(0.5, blocks_in_tile.y - 5.5));
			if (gaps && blue < 0.04 && max(from_gap.x, from_gap.y) < 0.5) {
				// The hole of a missing brick is a box behind the face of the wall. The ray ends at its
				// back or at a side.
				vec2 at = (block.inside - 0.5) * block_size;
				vec2 to_side = (0.5 * block_size + sign(ray.xy) * at) / (abs(ray.xy) + 1e-4);
				hole = min(HOLE_M, min(to_side.x, to_side.y) * ray.z);
				metres -= ray.xy * hole / ray.z;
			} else {
				blocks += ray.xy / ray.z * level_of(blue) * relief_strength * near / block_size;
				block = find_block(blocks);
			}
		}
		relief = textureGrad(relief_map, block.uv, step_x, step_y);
		if (hole >= 0.0) {
			relief.a = mix(relief.a, 0.24 / (1.0 + 900.0 * hole * hole), near);
		}
	}
	float on_block = ramp(mix(0.38, 0.2, melt), mix(0.5, 0.75, melt), relief.b);
	float shade = relief.a * 1.6;

	// Large patches, laid askew, and what runs down, each column from another height: so the two
	// never repeat together.
	vec4 stains = texture(wall_stains, vec2(metres.x * 0.094 - metres.y * 0.064, metres.x * 0.064 + metres.y * 0.094));
	// On a floor nothing runs: there the same dirt lies in patches.
	vec4 runs = texture(wall_runs, vec2(metres.x * 0.27, metres.y * (puddles > 0.0 ? 0.27 : 0.116) + metres.x * 0.167));

	// Colour of the blocks and joints, before the damp.
	vec4 lot = mix(block.lot, vec4(0.5, 0.5, 0.5, 0.75), melt);
	vec3 color = mix(block_color_a, block_color_b, lot.z);
	color = mix(color, block_color_burnt, clamp(lot.w * 4.0 - 2.9, 0.0, 0.95));
	color *= (lot.x + lot.y) * tone_spread + 1.0 - tone_spread;
	vec3 albedo = mix(joint_color, color, on_block);
	albedo = mix(albedo, grime_color, clamp(runs.r + 0.62 - relief.b, 0.0, 1.0) * grime);

	// Damp rises from the water, seeps through in patches and runs down in streaks.
	float height = world_position.y;
	// Water runs on walls and arches, not on floors and ceilings.
	float upright = clamp(4.5 - 5.0 * abs(normal.y), 0.0, 1.0);
	float flood = ramp(wet_below + wet_fade, wet_below - wet_fade, height + stains.r * 3.6 - 1.8);
	float seeping = stains.g * seep;
	float run = runs.b * streaks * upright;
	float damp = min(max(flood, seeping) + run, 1.0);

	// Salts bloom where the damp dries out, thickest in the joints, and lime runs down from them.
	float bloom = (stains.b * (1.0 - flood) + runs.g) * salts * (1.45 - relief.b);
	albedo = mix(albedo, salt_color, min(bloom, 1.0));
	// Whole stretches of a wall are lighter or darker than others.
	albedo *= shade * (0.7 + 0.6 * stains.r - 0.35 * run);
	albedo *= 1.0 - clamp((height - soot_above + stains.r * 6.0) / 7.0, 0.0, 1.0) * soot * (0.6 + 0.4 * runs.a);

	// The film of water that shines: patches in the damp, what the falling water has left, and
	// the slime.
	float film = max(damp * stains.a, water_film(height, runs.a));
	if (height < algae_below + 1.3) {
		// Algae fade out above the water. Below the working level the wall is under a coat of slime,
		// which ends in a sharp line with a pale rim.
		float green = clamp(algae_below + 1.75 - height - runs.a * 0.9 - stains.r * 1.6, 0.0, 1.0);
		albedo = mix(albedo, algae_color * (shade * (0.4 + 0.6 * stains.r + 0.4 * runs.b)), green * (0.55 + 0.3 * runs.a));
		if (height < 0.1) {
			float above_tide = height + runs.a * 0.05 + stains.a * 0.02 - 0.03;
			float coat = clamp(0.5 - above_tide * 60.0, 0.0, 1.0) * slime * upright;
			float rim = clamp(1.0 - abs(above_tide - 0.012) * 30.0, 0.0, 1.0) * runs.a * upright;
			albedo = mix(albedo, salt_color * 0.45, rim * slime * 0.6);
			albedo = mix(albedo, SLIME_COLOR * (shade * (0.8 + 1.6 * runs.b + 0.6 * runs.a)), coat * 0.9);
			film = max(film, coat * step(left_wet.x, height));
		}
	}

	vec2 slope = (relief.xy * 2.0 - 1.0) * relief_strength * (1.0 - 0.35 * film);
	float grip = max(damp * 0.7, film);
	if (away < TRICKLE_M && upright > 0.5) {
		// Water that runs down in threads and glitters.
		float flow = ramp(0.3, 0.75, run + seeping * 0.35 + film * 0.75) * (1.0 - ramp(TRICKLE_M * 0.6, TRICKLE_M, away));
		if (flow > 0.01) {
			vec4 water = texture(wall_trickles, vec2(metres.x * 1.15, metres.y * 0.45 + TIME * trickle_speed));
			film = max(film, water.b * flow);
			grip = max(grip, water.a * flow);
			slope += (water.xy * 2.0 - 1.0) * flow * 0.7;
		}
	}
	albedo *= 1.0 - wet_darkening * grip;

	// In the distance the relief that one no longer sees spreads the glints.
	float roughness = mix(mix(roughness_dry, 0.55, damp), roughness_wet + 0.12 - relief.b * 0.12, film);
	roughness = max(roughness, min(away * 0.018 - 0.07, 0.46));
	if (puddles > 0.0) {
		float puddle = puddles * clamp(5.0 * normal.y - 3.5, 0.0, 1.0) * ramp(0.5, 0.62, stains.r * 0.6 + runs.a * 0.12 + 0.4 - relief.b * 0.4 + film * 0.06);
		roughness = mix(roughness, 0.06, puddle);
		slope *= 1.0 - 0.95 * puddle;
		albedo *= 1.0 - 0.3 * puddle;
	}
	if (away < GRAIN_M) {
		vec4 grain = texture(wall_grain, metres * 4.3);
		float share = 1.0 - ramp(GRAIN_M * 0.5, GRAIN_M, away);
		slope += (grain.xy * 2.0 - 1.0) * share * 0.45 * (1.0 - 0.6 * film);
		albedo *= 1.0 + (grain.b - 0.55) * share * 0.8;
	}
	NORMAL = normalize(mat3(VIEW_MATRIX) * (normal + place.tangent * slope.x + place.bitangent * slope.y));
	ALBEDO = albedo * COLOR.rgb;
	ROUGHNESS = roughness;
	float open = min(shade, 1.0);
	SPECULAR = 0.5 * open;
	EMISSION = mirrored_dimly(NORMAL, VIEW, roughness) * open;
}
