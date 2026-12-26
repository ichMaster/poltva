shader_type spatial;
render_mode skip_vertex_transform, cull_disabled, diffuse_lambert, shadows_disabled;
// The feelers of the swarm, all in one draw call. FeelerSwarm gives each of them a way of its own,
// a small circle that goes round a larger one, and the time. The rest happens here: every part of a
// body is where the head was a little earlier, so the body bends along its way.
//
// Places are measured from the middle of the ground of their water, x and z in "half".

#include "res://shaders/surface_common.gdshaderinc"

/** The same numbers as in feeler_swarm.gd. */
const int MOST = 32;
const float SPEED = 0.5;
const float HANGS = 0.2;
const float GATHERED = 0.42;

/** Where the lips are. */
const float REACH = 0.9;

group_uniforms driven_by_the_script;
/** Of each of them: the middle of the circle, x and z, its radius, less than 0 if it goes round the
	other way, and where on the circle it began. */
uniform vec4 loops[MOST];
/** The slow second circle: its radius, how fast, in radians for a second, and where it began. How much
	lower it hangs than the highest one. */
uniform vec4 turns[MOST];
/** Half of the size of their water. */
uniform vec2 half = vec2(2.0);
/** x and z: the noise. z: 1 while all gather there, -1 while they draw back from it. w: how far the
	whiskers have risen. */
uniform vec4 heard = vec4(0.0);
/** Seconds, which go faster while they are roused. */
uniform float clock = 0.0;
/** Height of the water over the ground on which they lie without water, and how deep they have dived. */
uniform vec2 water = vec2(1.0, 0.0);

group_uniforms skin;
uniform sampler2D skin_map : filter_linear_mipmap, repeat_enable, hint_default_black;
uniform vec3 pale_color : source_color = vec3(0.42, 0.38, 0.35);
uniform vec3 blotch_color : source_color = vec3(0.17, 0.14, 0.145);
uniform vec3 vein_color : source_color = vec3(0.14, 0.06, 0.09);
uniform vec3 whisker_color : source_color = vec3(0.3, 0.25, 0.21);
uniform float dark_back : hint_range(0.0, 1.0) = 0.8;
uniform float wet_roughness : hint_range(0.0, 1.0) = 0.13;
/** A whisker is never thinner than this share of its distance, about half a pixel, or it would flicker. */
uniform float thinnest = 0.0007;

/** 1 on a whisker. */
varying float is_whisker;
varying float thin;


/** How much this one takes part in what all do: not all alike. */
float zeal_of(int i) {
	return 0.6 + 0.4 * fract(float(i) * 0.618);
}


/** Where the head of one is at this second, x and z. */
vec2 way_at(int i, float second) {
	vec4 a = loops[i];
	vec4 b = turns[i];
	float around = a.w + second * SPEED / a.z;
	vec2 place = a.xy + abs(a.z) * vec2(cos(around), sin(around))
			+ b.x * vec2(cos(b.z + b.y * second), sin(b.z * 1.7 + b.y * 1.3 * second));
	float zeal = zeal_of(i);
	place = mix(place, heard.xy + place * GATHERED, max(heard.z, 0.0) * zeal);
	vec2 off = place - heard.xy;
	place += off / max(length(off), 0.05) * max(-heard.z, 0.0) * (0.8 + 2.4 * fract(float(i) * 0.755)) * exp(-dot(off, off) * 0.12);
	// A soft edge: whoever gets there bends along it and is not cut off.
	vec2 share = place / half;
	share *= share;
	return place / sqrt(sqrt(1.0 + share * share));
}


/** The axis of a body so far behind the snout, and the direction to the tail. */
vec3 axis_at(int i, float behind, float second, out vec3 along) {
	float pace = SPEED * mix(1.0, GATHERED, max(heard.z, 0.0) * zeal_of(i));
	vec2 here = way_at(i, second - behind / pace);
	vec2 next = way_at(i, second - (behind + 0.06) / pace);
	along = normalize(vec3(next.x - here.x, 0.0, next.y - here.y) + vec3(1e-4, 0.0, 1e-4));
	// A wave runs along the body from side to side, and a slower one up and down, so that now this
	// part of a back is above the water and now that one.
	float wave = second * 5.0 - behind * 4.2 + float(i) * 1.9;
	vec2 aside = vec2(-along.z, along.x) * sin(wave) * 0.05 * behind;
	float hump = sin(second * 0.9 - behind * 2.6 + float(i) * 2.4);
	// Those that gather climb over each other.
	float heap = max(heard.z, 0.0) * zeal_of(i) * 0.24 * fract(float(i) * 0.37);
	float height = water.x - HANGS + 0.1 + 0.07 * hump - turns[i].w - 0.04 * behind + heap - water.y;
	return vec3(here.x + aside.x, max(height, 0.1 + 0.03 * hump + heap), here.y + aside.y);
}


void vertex() {
	int i = INSTANCE_ID;
	vec3 along;
	vec3 place;
	vec3 normal;
	thin = COLOR.g;
	if (UV2.x > 0.5) {
		is_whisker = 1.0;
		float side = (UV2.x - 3.5) / 2.5;
		float t = VERTEX.z;
		vec3 neck = axis_at(i, UV2.y, clock, along);
		vec3 aside = normalize(cross(vec3(0.0, 1.0, 0.0), along));
		vec3 root = neck + aside * UV.x + vec3(0.0, UV.y, 0.0);
		// Calm they lie on the water around the head. Roused they rise and point to the noise.
		float sway = sin(clock * (0.7 + 0.13 * UV2.x) + UV2.x * 2.4 + float(i));
		float fan = side * mix(1.9, 0.7, heard.w) + 0.16 * sway;
		vec3 way = -along * cos(fan) + aside * sin(fan);
		vec3 noise_way = vec3(heard.x - root.x, 0.0, heard.y - root.z);
		noise_way /= max(length(noise_way), 0.4);
		way = normalize(way + noise_way * heard.w * sign(heard.z) * 0.9 + vec3(1e-4, 0.0, 0.0));
		float risen = heard.w * (0.45 + 0.3 * sway);
		float surface = max(water.x, 0.0) + 0.012 - water.y;
		vec3 tip = root + way * REACH * (0.75 + 0.25 * fract(UV2.x * 0.37 + float(i) * 0.29));
		// They feel for the edge of their water, but they do not lie far over it.
		tip.xz = clamp(tip.xz, -half - 0.12, half + 0.12);
		tip.y = surface + 0.03 + risen + 0.05 * max(sway, 0.0);
		vec3 middle = mix(root, tip, 0.45) + vec3(0.0, 0.14 + 0.35 * risen, 0.0) + aside * (0.16 * sway + 0.2 * side);
		float r = 1.0 - t;
		vec3 there = r * r * root + 2.0 * r * t * middle + t * t * tip;
		there.y = max(there.y, mix(root.y, surface, smoothstep(0.0, 0.3, t)));
		vec3 stretch = normalize(r * (middle - root) + t * (tip - middle));
		vec3 beside = normalize(cross(stretch, vec3(0.0, 1.0, 0.0)) + vec3(1e-4, 0.0, 0.0));
		vec3 over = cross(beside, stretch);
		vec3 there_in_world = (MODEL_MATRIX * vec4(there, 1.0)).xyz;
		float widen = max(1.0, distance(there_in_world, CAMERA_POSITION_WORLD) * thinnest / 0.006);
		place = there + (beside * VERTEX.x + over * VERTEX.y) * widen;
		normal = beside * NORMAL.x + over * NORMAL.y;
	} else {
		is_whisker = 0.0;
		vec3 middle = axis_at(i, VERTEX.z, clock, along);
		vec3 aside = normalize(cross(vec3(0.0, 1.0, 0.0), along));
		vec3 up = cross(along, aside);
		place = middle + aside * VERTEX.x + up * VERTEX.y;
		normal = aside * NORMAL.x + up * NORMAL.y + along * NORMAL.z;
	}
	VERTEX = (VIEW_MATRIX * MODEL_MATRIX * vec4(place, 1.0)).xyz;
	NORMAL = normalize((VIEW_MATRIX * MODEL_MATRIX * vec4(normal, 0.0)).xyz);
}


void fragment() {
	vec3 normal = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	vec3 albedo = whisker_color;
	float relief = 0.0;
	if (is_whisker < 0.5) {
		vec4 picture = texture(skin_map, UV);
		float back = smoothstep(0.62, 0.05, abs(UV.x - 0.5) * 2.0) * dark_back;
		albedo = mix(pale_color, blotch_color, clamp(smoothstep(0.35, 0.95, picture.a) * 0.75 + back, 0.0, 1.0));
		albedo = mix(albedo, vein_color, picture.r * 0.7);
		relief = picture.a - 0.5;
	}
	NORMAL = normal;
	ALBEDO = albedo;
	ROUGHNESS = clamp(wet_roughness + relief * 0.12, 0.08, 1.0);
	SPECULAR = 0.6;
	EMISSION = mirrored_hall(normal, VIEW, ROUGHNESS, 0.058) + albedo * 0.02;
}
