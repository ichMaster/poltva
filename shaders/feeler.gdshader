shader_type spatial;
render_mode skip_vertex_transform, cull_disabled, diffuse_lambert;
// The feeler: pale wet skin with veins under it, and thin parts that let light through.
//
// tools/blender/feeler.py says what the vertices carry. The body is bent along the points of
// "spine", and each whisker along a curve between four places. FeelerBody gives all of them in
// the world, so the transform of the node does not count.

#include "res://shaders/surface_common.gdshaderinc"

/** The same numbers as in feeler_body.gd and feeler.py. */
const int SPINE = 8;
const int WHISKERS = 8;
/** Distance of two points of the spine at rest, in metres. */
const float SPINE_STEP = 0.28;
/** The line around which the jaw turns: y and z. */
const vec2 JAW = vec2(-0.012, 0.265);
/** Joints of a whisker. */
const float JOINTS = 30.0;

group_uniforms driven_by_the_script;
/** From the snout to the tail. */
uniform vec3 spine[SPINE];
/** Two bends and the tip of each whisker. The root is on the head. */
uniform vec3 whiskers[WHISKERS * 3];
/** x: how far the mouth is open. y: how far the body has turned belly up. z: how much it hurts.
	w: how flat it lies on the ground, where it also dries. */
uniform vec4 condition = vec4(0.0);
/** x: the wave that runs along the swimming body, in turns, and y how wide it is, in metres.
	z: the breath, in turns. w: seconds, for all that ripples. */
uniform vec4 motion = vec4(0.0);
/** Nothing of a whisker hangs below this height, except where it begins. */
uniform float whiskers_lie_at = -1000.0;

group_uniforms form;
uniform float mouth_angle = 0.8;
/** How far the breath lifts the lids of the gills, in metres. */
uniform float breath_lift = 0.02;
/** A whisker is never thinner than this share of its distance, about half a pixel, or it would flicker. */
uniform float thinnest = 0.0009;

group_uniforms skin;
/** Red: the veins. Green and blue: the slope of the relief. Alpha: the blotches. */
uniform sampler2D skin_map : filter_linear_mipmap_anisotropic, repeat_enable, hint_default_black;
uniform vec3 pale_color : source_color = vec3(0.66, 0.6, 0.57);
uniform vec3 blotch_color : source_color = vec3(0.42, 0.35, 0.36);
uniform vec3 vein_color : source_color = vec3(0.27, 0.13, 0.19);
/** Mouth and gills. */
uniform vec3 raw_color : source_color = vec3(0.47, 0.13, 0.11);
uniform vec3 whisker_color : source_color = vec3(0.6, 0.5, 0.43);
uniform vec3 dead_color : source_color = vec3(0.5, 0.52, 0.47);
/** How much darker the back is than the belly. */
uniform float dark_back : hint_range(0.0, 1.0) = 0.45;
uniform float vein_strength : hint_range(0.0, 1.0) = 0.75;
uniform float relief_strength : hint_range(0.0, 2.0) = 0.6;
/** Light that passes through the thin parts. */
uniform vec3 passing_color : source_color = vec3(1.0, 0.45, 0.3);
uniform float passing : hint_range(0.0, 1.0) = 0.7;
uniform float wet_roughness : hint_range(0.0, 1.0) = 0.2;
uniform float dry_roughness : hint_range(0.0, 1.0) = 0.6;
uniform float specular : hint_range(0.0, 1.0) = 0.6;
/** What the skin gives back of the light that has spread in it, so it is never quite black. */
uniform float inner_glow : hint_range(0.0, 0.2) = 0.03;

varying vec3 along_skin;
/** Red: raw flesh, green: how thin, blue: light that reaches the place, alpha: 1 on a whisker. */
varying vec4 matter;
/** From the root to the tip of a whisker. */
varying float along_whisker;


/** A smooth curve through the points of the spine. The direction leads to the tail. */
vec3 spine_at(float place, out vec3 direction) {
	int i = clamp(int(floor(place)), 0, SPINE - 2);
	float t = place - float(i);
	vec3 from = spine[i];
	vec3 to = spine[i + 1];
	vec3 before = i > 0 ? spine[i - 1] : 2.0 * from - to;
	vec3 after = i < SPINE - 2 ? spine[i + 2] : 2.0 * to - from;
	vec3 leave = (to - before) * 0.5;
	vec3 arrive = (after - from) * 0.5;
	float t2 = t * t;
	float t3 = t2 * t;
	direction = (6.0 * t2 - 6.0 * t) * (from - to) + (3.0 * t2 - 4.0 * t + 1.0) * leave + (3.0 * t2 - 2.0 * t) * arrive;
	return (2.0 * t3 - 3.0 * t2 + 1.0) * from + (t3 - 2.0 * t2 + t) * leave
			+ (3.0 * t2 - 2.0 * t3) * to + (t3 - t2) * arrive;
}


/** Where a place of the body at rest is now, and how the body is turned there. */
vec3 place_on_body(vec3 rest, out mat3 turn) {
	vec3 along;
	float place = rest.z / SPINE_STEP;
	vec3 middle = spine_at(place, along);
	vec3 aside = normalize(cross(vec3(0.0, 1.0, 0.0), along));
	middle += aside * sin((motion.x - place * 0.13) * TAU) * motion.y * max(place, 0.0) / float(SPINE);
	along = normalize(along);
	vec3 up = cross(along, aside);
	// The dead body turns from the head on.
	float roll = PI * smoothstep(0.0, 1.0, condition.y * 1.6 - place * 0.6 / float(SPINE - 1));
	turn = mat3(aside * cos(roll) + up * sin(roll), up * cos(roll) - aside * sin(roll), along);
	return middle + turn * vec3(rest.xy, 0.0);
}


void vertex() {
	vec3 place;
	vec3 normal;
	if (UV2.x > 0.5) {
		int first = (int(UV2.x + 0.5) - 1) * 3;
		mat3 turn;
		vec3 root = place_on_body(vec3(UV, UV2.y), turn);
		vec3 a = whiskers[first];
		vec3 b = whiskers[first + 1];
		vec3 tip = whiskers[first + 2];
		float t = VERTEX.z;
		float r = 1.0 - t;
		vec3 middle = r * r * r * root + 3.0 * r * r * t * a + 3.0 * r * t * t * b + t * t * t * tip;
		vec3 along = normalize(r * r * (a - root) + 2.0 * r * t * (b - a) + t * t * (tip - b) + vec3(0.0, 0.0, 1e-5));
		// Straight up is no rare direction for a whisker, so this is measured from the side.
		vec3 way = tip - root;
		vec3 aside = normalize(cross(vec3(0.0, 1.0, 0.0), vec3(way.x, 0.0, way.z) - turn[2] * vec3(0.05, 0.0, 0.05)));
		vec3 up = normalize(cross(along, aside));
		aside = cross(up, along);
		float phase = motion.w * 1.7 + UV2.x * 2.4;
		float loose = t * (1.0 - t) * 4.0;
		middle += (aside * sin(phase - t * 7.0) + up * cos(phase * 0.8 - t * 5.0) * 0.6) * 0.022 * loose;
		float widen = max(1.0, distance(middle, CAMERA_POSITION_WORLD) * thinnest / 0.005);
		vec2 around = VERTEX.xy * widen;
		// The lips may be under water, so a whisker comes up to the surface on its first part.
		middle.y = max(middle.y, mix(root.y, whiskers_lie_at + 0.006, smoothstep(0.0, 0.1, t)));
		place = middle + aside * around.x + up * around.y;
		normal = aside * NORMAL.x + up * NORMAL.y + along * NORMAL.z;
		matter = vec4(0.0, COLOR.g, 1.0, 1.0);
		along_whisker = t;
		along_skin = vec3(0.0);
	} else {
		vec3 rest = VERTEX;
		vec3 facing = NORMAL;
		// The breath runs from the first gill to the last one.
		float breath = 0.5 + 0.5 * sin((motion.z - rest.z * 1.4) * TAU);
		rest += facing * COLOR.b * breath * breath_lift;
		float thin = COLOR.g;
		// The free edges of fins and fringes ripple.
		rest.y += thin * thin * (1.0 - condition.w) * 0.012 * sin(rest.z * 34.0 - motion.w * 2.6 + rest.x * 9.0)
				* step(0.3, rest.z);
		float open = condition.x * mouth_angle * COLOR.a;
		if (open > 0.0) {
			mat2 swing = mat2(vec2(cos(open), -sin(open)), vec2(sin(open), cos(open)));
			rest.yz = JAW + swing * (rest.yz - JAW);
			facing.yz = swing * facing.yz;
		}
		// On the ground it is flat and wide.
		rest.xy *= vec2(1.0 + 0.16 * condition.w, 1.0 - 0.3 * condition.w);
		mat3 turn;
		place = place_on_body(rest, turn);
		normal = turn * facing;
		along_skin = turn[2];
		matter = vec4(COLOR.r, thin, UV2.y, 0.0);
		along_whisker = 0.0;
	}
	VERTEX = (VIEW_MATRIX * vec4(place, 1.0)).xyz;
	NORMAL = (VIEW_MATRIX * vec4(normal, 0.0)).xyz;
}


void fragment() {
	vec3 normal = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	float raw = matter.r;
	float thin = matter.g;
	float hurt = condition.z;
	float dead = condition.y;
	vec3 albedo;
	float relief = 0.0;
	if (matter.a > 0.5) {
		float joint = fract(along_whisker * JOINTS);
		float sharp = 1.0 - smoothstep(0.25, 0.8, fwidth(along_whisker * JOINTS));
		// Between the swellings the skin is thinner, and more of the flesh shows.
		float neck = smoothstep(0.68, 0.95, joint) + smoothstep(0.16, 0.0, joint);
		albedo = mix(whisker_color, vein_color * 1.5, neck * 0.4 * sharp);
		albedo = mix(albedo, passing_color * whisker_color, 0.35 * smoothstep(0.55, 1.0, along_whisker));
	} else {
		vec4 skin = texture(skin_map, UV);
		vec3 along = normalize((VIEW_MATRIX * vec4(along_skin, 0.0)).xyz);
		vec3 aside = normalize(cross(normal, along));
		vec2 slope = (skin.gb * 2.0 - 1.0) * relief_strength * (1.0 - 0.6 * raw);
		normal = normalize(normal - aside * slope.x - along * slope.y);
		float back = smoothstep(0.62, 0.05, abs(UV.x - 0.5) * 2.0) * dark_back * (1.0 - thin);
		albedo = mix(pale_color, blotch_color, clamp(smoothstep(0.35, 0.95, skin.a) * 0.75 + back, 0.0, 1.0));
		albedo = mix(albedo, vein_color, skin.r * vein_strength * (1.0 - 0.6 * thin));
		albedo = mix(albedo, raw_color * (0.7 + 0.6 * skin.a), raw);
		relief = skin.a - 0.5;
	}
	// Blood under the skin after a blow, and none in the dead.
	albedo = mix(albedo, albedo * vec3(0.95, 0.5, 0.45), hurt * (0.45 + 0.55 * smoothstep(-0.1, 0.3, relief)));
	albedo = mix(albedo, dead_color * (0.4 + dot(albedo, vec3(0.6))), dead * 0.7);
	// Where one looks along the skin, the light has spread in it and comes out redder.
	float rim = pow(1.0 - clamp(dot(normal, VIEW), 0.0, 1.0), 3.0);
	albedo = mix(albedo, albedo * mix(vec3(1.0), passing_color, 0.5) * 1.35, rim * (1.0 - dead) * 0.8);
	albedo *= matter.b;

	NORMAL = normal;
	ALBEDO = albedo;
	BACKLIGHT = passing_color * albedo * passing * mix(0.12, 1.0, thin) * (1.0 - 0.5 * dead);
	ROUGHNESS = clamp(mix(wet_roughness, dry_roughness, condition.w) + relief * 0.12 + 0.1 * raw, 0.08, 1.0);
	SPECULAR = specular;
	EMISSION = mirrored_hall(NORMAL, VIEW, ROUGHNESS, 0.16 * specular * specular) * matter.b
			+ albedo * inner_glow * (1.0 - 0.6 * dead);
}
