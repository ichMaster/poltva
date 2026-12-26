shader_type spatial;
render_mode skip_vertex_transform, blend_mix, depth_draw_never, shadows_disabled, cull_disabled;
// The wet trail that feelers leave on the bed when they crawl out of the water. FeelerTraces writes
// a piece of the trail when a feeler has gone so far, and here it dries.

const int PIECES = 64;
/** The silt lies some centimetres above the ground on which a feeler crawls. Moved toward the eye by
 *  this factor the trail is seen at the same place on the screen, but before the silt. */
const float NEARER = 0.965;

group_uniforms driven_by_the_script;
/** Where a piece begins, in the world, and the second at which it was left. */
uniform vec4 begins[PIECES];
/** Where it ends, and how much of it is water, 0 to 1. */
uniform vec4 ends[PIECES];
/** Which way the feeler looked at both ends, x and z. */
uniform vec4 ways[PIECES];
uniform float now = 0.0;

group_uniforms look;
uniform float lasts_s = 40.0;
uniform float half_width_m = 0.24;
/** Wet silt is darker than dry silt, and at the edge lies the slime that the body has pushed aside. */
uniform vec3 color : source_color = vec3(0.075, 0.08, 0.055);
uniform vec3 edge_color : source_color = vec3(0.3, 0.31, 0.23);
uniform float strength : hint_range(0.0, 1.0) = 0.8;

varying flat float age;
varying flat float wetness;
varying vec2 on_ground;

void vertex() {
	int piece = int(UV2.x + 0.5);
	float along = UV.y;
	vec4 begin = begins[piece];
	vec4 end = ends[piece];
	age = (now - begin.w) / lasts_s;
	wetness = end.w;
	bool lives = age >= 0.0 && age < 1.0 && wetness > 0.0;
	vec3 place = mix(begin.xyz, end.xyz, along);
	vec2 way = normalize(mix(ways[piece].xy, ways[piece].zw, along) + vec2(1e-5, 0.0));
	place.xz += vec2(-way.y, way.x) * (UV.x * 2.0 - 1.0) * (lives ? half_width_m : 0.0);
	on_ground = place.xz;
	VERTEX = (VIEW_MATRIX * vec4(place + vec3(0.0, 0.012, 0.0), 1.0)).xyz * NEARER;
	NORMAL = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
}

float value_at(vec2 place) {
	return fract(sin(dot(place, vec2(127.1, 311.7))) * 43758.5453);
}

float noise(vec2 place) {
	vec2 cell = floor(place);
	vec2 part = smoothstep(0.0, 1.0, place - cell);
	return mix(
		mix(value_at(cell), value_at(cell + vec2(1.0, 0.0)), part.x),
		mix(value_at(cell + vec2(0.0, 1.0)), value_at(cell + vec2(1.0, 1.0)), part.x), part.y);
}

void fragment() {
	float aside = abs(UV.x * 2.0 - 1.0);
	float rough = noise(on_ground * 9.0) * 0.65 + noise(on_ground * 26.0) * 0.35;
	// The edges are torn, and from there it dries.
	float inside = 1.0 - aside - rough * 0.55 - age * 0.45;
	float film = smoothstep(0.0, 0.1, inside);
	float edge = film * (1.0 - smoothstep(0.05, 0.34, inside)) * smoothstep(0.25, 0.75, noise(on_ground * 6.0));
	NORMAL = normalize((VIEW_MATRIX * vec4((rough - 0.5) * 0.22, 1.0, (noise(on_ground * 17.0) - 0.5) * 0.22, 0.0)).xyz);
	ALBEDO = mix(color, edge_color, edge * 0.6);
	ROUGHNESS = mix(0.07, 0.45, age);
	SPECULAR = 0.8;
	ALPHA = film * strength * wetness * (1.0 - smoothstep(0.35, 1.0, age));
}
