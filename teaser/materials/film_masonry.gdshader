shader_type spatial;
render_mode diffuse_lambert;
// Brickwork and stone of the teaser: the masonry of the game (shaders/surface_masonry.gdshaderinc) with
// relief as far as a camera sees it, laid by UV everywhere. The height of the water is 0 in every set.

#include "res://teaser/materials/film_surface.gdshaderinc"

uniform sampler2D relief_map : filter_linear_mipmap_anisotropic, repeat_enable;
global uniform sampler2D wall_stains : filter_linear_mipmap, repeat_enable;
global uniform sampler2D wall_runs : filter_linear_mipmap, repeat_enable;
global uniform sampler2D wall_trickles : filter_linear_mipmap, repeat_enable;
global uniform sampler2D wall_grain : filter_linear_mipmap, repeat_enable;
uniform vec2 block_size = vec2(0.26, 0.075);
uniform vec2 blocks_in_tile = vec2(8.0, 28.0);
uniform bool gaps = false;
uniform float relief_strength : hint_range(0.0, 1.5) = 1.0;
uniform float relief_reach_m = 14.0;

uniform vec3 block_color_a : source_color = vec3(0.4, 0.27, 0.22);
uniform vec3 block_color_b : source_color = vec3(0.33, 0.25, 0.22);
uniform vec3 block_color_burnt : source_color = vec3(0.18, 0.15, 0.15);
uniform vec3 joint_color : source_color = vec3(0.4, 0.37, 0.32);
uniform vec3 salt_color : source_color = vec3(0.56, 0.55, 0.51);
uniform vec3 algae_color : source_color = vec3(0.12, 0.14, 0.085);
uniform vec3 grime_color : source_color = vec3(0.17, 0.16, 0.135);
uniform float tone_spread : hint_range(0.0, 1.0) = 0.5;
uniform float grime : hint_range(0.0, 1.0) = 0.5;
uniform float roughness_dry : hint_range(0.0, 1.0) = 0.9;

uniform float wet_below = 1.6;
uniform float wet_fade = 1.8;
uniform float roughness_wet : hint_range(0.0, 1.0) = 0.2;
uniform float wet_darkening : hint_range(0.0, 1.0) = 0.5;
uniform float seep : hint_range(0.0, 1.0) = 0.8;
uniform float streaks : hint_range(0.0, 1.0) = 0.9;
uniform float trickle_speed = 0.05;
uniform float salts : hint_range(0.0, 1.0) = 0.7;
uniform float algae_below = 0.35;
uniform float soot_above = 60.0;
uniform float soot : hint_range(0.0, 1.0) = 0.5;
uniform float puddles : hint_range(0.0, 1.0) = 0.0;
// Share of the wall that still wears its old render.
uniform float render_left : hint_range(0.0, 1.0) = 0.0;
uniform vec3 render_color : source_color = vec3(0.5, 0.46, 0.38);

varying vec3 world_position;
varying vec3 world_normal;

const float HEADERS_EVERY = 6.0;
const float HOLE_M = 0.1;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

struct Block {
	vec2 uv;
	vec2 inside;
	vec4 lot;
};

Block find_block(vec2 blocks) {
	Block block;
	bool bricks = blocks_in_tile.y > 20.0;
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

float level_of(float blue) {
	return blue < 0.45 ? mix(-0.018, -0.003, blue * 2.5) : mix(-0.010, 0.014, blue * 2.0 - 1.0);
}

void fragment() {
	vec3 normal = normalize(world_normal);
	Placement place = place_by_uv(world_position, UV, normal);
	float away = -VERTEX.z;
	vec2 metres = place.metres;
	vec2 blocks = metres / block_size;
	vec2 step_x = dFdx(blocks);
	vec2 step_y = dFdy(blocks);
	float melt = ramp(0.35, 1.0, abs(step_x.y) + abs(step_y.y));
	step_x /= blocks_in_tile;
	step_y /= blocks_in_tile;

	Block block = find_block(blocks);
	vec4 relief;
	if (COLOR.a < 0.6) {
		// A single brick or stone with a tone of its own.
		block.lot = chance(vec2(floor(COLOR.a * 255.0 + 0.5) + floor(lot_of_place(NODE_POSITION_WORLD) * 90.0), 5.0));
		relief = vec4(0.5, 0.5, 0.75, 0.6);
	} else {
		float hole = -1.0;
		float near = 0.0;
		if (away < relief_reach_m) {
			near = 1.0 - ramp(relief_reach_m * 0.6, relief_reach_m, away);
			vec3 view = normalize(CAMERA_POSITION_WORLD - world_position);
			vec3 ray = vec3(dot(view, place.tangent), dot(view, place.bitangent), max(dot(view, normal), 0.12));
			float blue = textureGrad(relief_map, block.uv, step_x, step_y).b;
			vec2 from_gap = abs(block.uv * blocks_in_tile - vec2(0.5, blocks_in_tile.y - 5.5));
			if (gaps && blue < 0.04 && max(from_gap.x, from_gap.y) < 0.5) {
				vec2 at = (block.inside - 0.5) * block_size;
				vec2 to_side = (0.5 * block_size + sign(ray.xy) * at) / (abs(ray.xy) + 1e-4);
				hole = min(HOLE_M, min(to_side.x, to_side.y) * ray.z);
				metres -= ray.xy * hole / ray.z;
			} else {
				// Down through the relief in small steps until the ray lies below the face.
				vec2 slide = ray.xy / ray.z / block_size;
				float level = 0.014;
				float face = level_of(blue) * relief_strength;
				for (int i = 0; i < 10; i++) {
					if (level <= face) {
						break;
					}
					level -= 0.0032;
					block = find_block(blocks + slide * level * near);
					face = level_of(textureGrad(relief_map, block.uv, step_x, step_y).b) * relief_strength;
				}
				blocks += slide * level * near;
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

	vec4 stains = texture(wall_stains, vec2(metres.x * 0.094 - metres.y * 0.064, metres.x * 0.064 + metres.y * 0.094));
	vec4 broad = texture(wall_stains, vec2(metres.x * 0.023 + metres.y * 0.014, metres.y * 0.021 - metres.x * 0.012) + 0.37);
	vec4 runs = texture(wall_runs, vec2(metres.x * 0.27, metres.y * (puddles > 0.0 ? 0.27 : 0.116) + metres.x * 0.167));

	vec4 lot = mix(block.lot, vec4(0.5, 0.5, 0.5, 0.75), melt);
	vec3 color = mix(block_color_a, block_color_b, lot.z);
	color = mix(color, block_color_burnt, clamp(lot.w * 4.0 - 2.9, 0.0, 0.95));
	color *= (lot.x + lot.y) * tone_spread + 1.0 - tone_spread;
	vec3 albedo = mix(joint_color, color, on_block);
	albedo = mix(albedo, grime_color, clamp(runs.r + 0.62 - relief.b, 0.0, 1.0) * grime);

	float height = world_position.y;
	float upright = clamp(4.5 - 5.0 * abs(normal.y), 0.0, 1.0);
	float flood = ramp(wet_below + wet_fade, wet_below - wet_fade, height + stains.r * 3.0 - 1.5);
	float seeping = max(stains.g, broad.g * 0.8) * seep;
	float run = runs.b * streaks * upright;
	float damp = min(max(flood, seeping) + run, 1.0);

	// Old render that has come off in most places. Its broken edge lies in shadow.
	float cover = 0.0;
	if (render_left > 0.0 && COLOR.a > 0.6) {
		float worth = broad.r * 0.75 + stains.r * 0.35 + runs.a * 0.12 - 0.1;
		float edge = 1.0 - render_left;
		cover = ramp(edge, edge + 0.025, worth);
		float rim = ramp(edge - 0.05, edge, worth) * (1.0 - cover);
		vec4 rough = texture(wall_grain, metres * 0.9);
		albedo = mix(albedo * (1.0 - 0.45 * rim), render_color * (0.72 + 0.5 * rough.b) * (0.7 + 0.5 * stains.a), cover);
		relief = mix(relief, vec4(rough.xy, 0.7, 0.62), cover);
		shade = mix(shade, 1.0, cover);
	}

	float bloom = (stains.b * (1.0 - flood) + runs.g) * salts * (1.45 - relief.b);
	albedo = mix(albedo, salt_color, min(bloom, 1.0));
	albedo *= shade * (0.66 + 0.5 * stains.r + 0.35 * broad.r - 0.35 * run);
	albedo *= 1.0 - clamp((height - soot_above + stains.r * 6.0) / 7.0, 0.0, 1.0) * soot * (0.6 + 0.4 * runs.a);

	// Wet right above the water, and green where it has stood.
	float film = max(damp * stains.a, clamp(1.15 + runs.a - height * 7.0, 0.0, 1.0));
	float green = clamp(algae_below + 0.9 - height - runs.a * 0.7 - stains.r * 1.1, 0.0, 1.0) * clamp(height * 6.0 + 1.3, 0.0, 1.0);
	albedo = mix(albedo, algae_color * (shade * (0.4 + 0.6 * stains.r + 0.4 * runs.b)), green * 0.75);

	vec2 slope = (relief.xy * 2.0 - 1.0) * relief_strength * (1.0 - 0.35 * film);
	float grip = max(damp * 0.7, film);
	if (upright > 0.5) {
		float flow = ramp(0.3, 0.75, run + seeping * 0.35 + film * 0.75) * (1.0 - ramp(12.0, 22.0, away));
		if (flow > 0.01) {
			vec4 water = texture(wall_trickles, vec2(metres.x * 1.15, metres.y * 0.45 + TIME * trickle_speed));
			film = max(film, water.b * flow);
			grip = max(grip, water.a * flow);
			slope += (water.xy * 2.0 - 1.0) * flow * 0.7;
		}
	}
	albedo *= 1.0 - wet_darkening * grip;

	float roughness = mix(mix(roughness_dry, 0.55, damp), roughness_wet + 0.12 - relief.b * 0.12, film);
	roughness = max(roughness, min(away * 0.008 - 0.05, 0.4));
	if (puddles > 0.0) {
		float puddle = puddles * clamp(5.0 * normal.y - 3.5, 0.0, 1.0) * ramp(0.5, 0.62, stains.r * 0.6 + runs.a * 0.12 + 0.4 - relief.b * 0.4 + film * 0.06);
		roughness = mix(roughness, 0.04, puddle);
		slope *= 1.0 - 0.97 * puddle;
		albedo *= 1.0 - 0.5 * puddle;
	}
	float share = 1.0 - ramp(5.0, 12.0, away);
	if (share > 0.0) {
		vec4 grain = texture(wall_grain, metres * 4.3);
		slope += (grain.xy * 2.0 - 1.0) * share * 0.5 * (1.0 - 0.6 * film);
		albedo *= 1.0 + (grain.b - 0.55) * share * 0.8;
	}
	NORMAL = normalize(mat3(VIEW_MATRIX) * (normal + place.tangent * slope.x + place.bitangent * slope.y));
	ALBEDO = albedo * COLOR.rgb;
	ROUGHNESS = roughness;
	SPECULAR = 0.5 * min(shade, 1.0);
	AO = clamp(0.35 + shade * 0.65, 0.0, 1.0);
}
