shader_type spatial;
render_mode cull_disabled, specular_schlick_ggx;
// The water of the flood: one heavy dark brown mass. It is only a little lighter at its crests, and dull
// white where the simulation has foam. What is really white are the drops and the clouds before it, see
// flood_drops and flood_mist. The low waves and the grey of the foam are carried by the velocity that the
// simulation gives every corner: two layers of them start anew in turns, so nothing stretches or slides.

#include "res://teaser/film/flood_noise.gdshaderinc"

uniform float beyond_s = 0.0;
uniform float time_s = 0.0;
uniform vec3 deep_color : source_color = vec3(0.115, 0.084, 0.055);
uniform vec3 thin_color : source_color = vec3(0.24, 0.18, 0.115);
uniform vec3 foam_color : source_color = vec3(0.52, 0.46, 0.37);
// More or less foam everywhere.
uniform float foam_gain = 1.0;
// How much foam the front of the wave carries on its face.
uniform float front_foam = 0.0;
// The height of the waves that the simulation is too coarse for.
uniform float ripple = 1.0;
// Metres at which waves and foam repeat.
uniform float grain = 1.0;
// How much waves and foam are drawn out along the current.
uniform float stretch = 0.75;
uniform float roughness = 0.42;
// How much of the torn crests is not there: drops and clouds take their place.
uniform float tears = 1.0;

// Nothing is shown before this plane: a direction and how far along it. For the end of the simulated piece.
uniform vec4 end_plane = vec4(0.0, 0.0, 0.0, 1.0);
// Water that stands still is left to the mirror of the set, up to this height. 0: none.
uniform float hides_calm = 0.0;

const float SPEED_RANGE = 24.0;
const float LAYER_S = 0.45;

varying vec3 place;
varying vec3 moving;
varying float foam;

void vertex() {
	moving = CUSTOM1.xyz * SPEED_RANGE;
	NORMAL = normalize(CUSTOM0.xyz + vec3(1e-5));
	foam = CUSTOM0.w;
	VERTEX += moving * beyond_s;
	place = VERTEX;
}

// Height of the low waves in x, light and dark of the foam in y.
vec2 detail(vec3 p, float seed) {
	// Everything is drawn out along the current.
	float fast = length(moving);
	vec3 along = moving / max(fast, 0.01);
	p -= along * dot(p, along) * stretch * smoothstep(1.0, 6.0, fast);
	p = p / grain + seed;
	float waves = noise3(p * 1.3) * 0.7 + noise3(p * 2.9 + 11.0) * 0.3;
	float streaks = noise3(p * 3.1 + 5.0) * 0.55 + noise3(p * 7.7 + 9.0) * 0.30 + noise3(p * 17.0) * 0.15;
	return vec2(waves, streaks);
}

vec2 carried(vec3 p) {
	float turn = time_s / LAYER_S;
	float a = fract(turn);
	float b = fract(turn + 0.5);
	vec2 first = detail(p - moving * (a - 0.5) * LAYER_S, floor(turn) * 3.7);
	vec2 second = detail(p - moving * (b - 0.5) * LAYER_S, floor(turn + 0.5) * 5.3 + 40.0);
	return mix(first, second, abs(a * 2.0 - 1.0));
}

void fragment() {
	if (dot(place, end_plane.xyz) > end_plane.w || (place.y < hides_calm && foam < 0.16 && length(moving) < 1.6 + hides_calm * 4.0)) {
		discard;
	}
	vec2 here = carried(place);
	float torn = foam * foam_gain;
	if (front_foam > 0.0) {
		float fast = length(moving);
		vec3 turned = normalize(mat3(INV_VIEW_MATRIX) * NORMAL);
		torn = max(torn, front_foam * smoothstep(0.1, 0.8, dot(turned, moving) / max(fast, 0.1)) * smoothstep(4.0, 9.0, fast));
	}
	// Torn crests are not a skin. The exposures of a picture leave out other points of them, so they get thin.
	float hole = tears * smoothstep(0.30, 0.72, foam + (here.y - 0.5) * 0.9);
	if (hash1(vec3(FRAGCOORD.xy, time_s * 977.0)) < hole * 0.9) {
		discard;
	}
	// Soft at its edges: the foam becomes thinner, it has no line.
	float white = smoothstep(0.10, 0.75, torn * (0.45 + 1.1 * here.y));
	float height = here.x * 0.07 * ripple * grain;
	// The slope of the height over the picture gives the relief.
	vec3 dx = dFdx(VERTEX);
	vec3 dy = dFdy(VERTEX);
	vec3 n = normalize(NORMAL);
	vec3 r1 = cross(dy, n);
	vec3 r2 = cross(n, dx);
	float det = dot(dx, r1);
	vec3 gradient = sign(det) * (dFdx(height) * r1 + dFdy(height) * r2);
	n = normalize(abs(det) * n - gradient);
	float facing = clamp(dot(n, VIEW), 0.0, 1.0);
	// Thin crests let a little light through.
	float crest = smoothstep(0.15, 0.7, foam) * 0.5 + pow(1.0 - facing, 3.0) * 0.3;
	vec3 body = mix(deep_color, thin_color, crest * 0.6);
	ALBEDO = mix(body, foam_color * (0.62 + 0.5 * here.y), white * 0.75);
	ROUGHNESS = mix(roughness, 0.9, white);
	SPECULAR = mix(0.3, 0.2, white);
	BACKLIGHT = mix(thin_color * 0.15, foam_color * 0.20, white);
	NORMAL = n;
}
