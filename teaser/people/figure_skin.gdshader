shader_type spatial;
render_mode diffuse_burley;
// Skin and eyes. The eyes are balls behind real lids: iris, pupil and a blink are drawn on them.

#include "res://teaser/people/figure_common.gdshaderinc"

uniform vec3 base_color : source_color = vec3(0.64, 0.545, 0.485);
uniform float skin_roughness : hint_range(0.0, 1.0) = 0.55;
uniform float pore_strength : hint_range(0.0, 1.0) = 0.16;
uniform float light_through : hint_range(0.0, 1.0) = 0.35;
// Where the eyes look, in the space of the head: to the left and up, in radians.
instance uniform vec2 eyes : instance_index(2) = vec2(0.0);

// The alpha of a colour in the mesh: 1 is skin and 0 an eye.
const float EYE_BELOW = 0.25;
const vec2 EYE = vec2(0.0315, 1.5975);
// Halves of the angles under which the iris and the pupil lie on the ball.
const float IRIS = 0.53;
const float PUPIL = 0.23;
const float MOUTH_Y = 1.5235;

varying vec3 tone;
varying float kind;

void vertex() {
	kind = COLOR.a;
	// People underground are pale, some of them ruddy or sallow.
	vec3 complexion = mix(vec3(0.86, 0.83, 0.80), vec3(1.08, 1.04, 1.00), chance(11.0));
	complexion *= mix(vec3(1.05, 0.95, 0.92), vec3(0.98, 1.0, 0.93), chance(19.0));
	tone = base_color * COLOR.rgb * complexion;
}

vec3 eye_color(vec2 eye) {
	// The ball by its place on the face: its middle looks ahead.
	vec2 at = eye / 0.0121;
	vec3 ball = vec3(at, sqrt(max(1.0 - dot(at, at), 0.02)));
	vec3 gaze = vec3(-sin(eyes.x) * cos(eyes.y), sin(eyes.y), cos(eyes.x) * cos(eyes.y));
	float off = acos(clamp(dot(normalize(ball), gaze), -1.0, 1.0));
	// Brown, grey, blue or green.
	float which = chance(97.0);
	vec3 iris = which < 0.4 ? vec3(0.036, 0.019, 0.010) : which < 0.7 ? vec3(0.070, 0.076, 0.072) : which < 0.88 ? vec3(0.050, 0.078, 0.105) : vec3(0.050, 0.056, 0.030);
	iris *= 0.75 + 0.9 * smoothstep(IRIS, PUPIL, off);
	vec3 color = mix(vec3(0.34, 0.31, 0.28), vec3(0.26, 0.14, 0.12), smoothstep(0.007, 0.0125, abs(eye.x)));
	color = mix(color, iris * smoothstep(IRIS + 0.03, IRIS - 0.12, off), smoothstep(IRIS + 0.07, IRIS - 0.04, off));
	color *= smoothstep(PUPIL - 0.03, PUPIL + 0.04, off) * 0.98 + 0.02;
	// The shade of the upper lid.
	return color * mix(0.16, 1.0, smoothstep(0.0050, -0.0008, eye.y));
}

// 1 at a place of the face and less around it.
float near(vec2 at, vec2 place, vec2 size) {
	vec2 off = (at - place) / size;
	return exp(-dot(off, off));
}

void fragment() {
	vec4 wide = texture(cloth_texture, UV * 6.0 + vec2(chance(23.0), chance(37.0)));
	vec4 fine = texture(cloth_texture, UV * 24.0);
	// Uneven blood under the skin, and what sticks to people who live in a drain.
	vec3 color = tone * mix(vec3(0.86, 0.79, 0.77), vec3(1.10, 1.07, 1.04), wide.b);
	color *= 1.0 - 0.34 * smoothstep(0.58, 0.96, texture(cloth_texture, UV * 2.1 + chance(43.0)).b);
	color *= 1.0 + (fine.b - 0.5) * 0.10;
	// Cheeks, nose and chin are redder, and it is dark below the eyes. UV is the place on a face, in metres.
	vec2 side = vec2(abs(UV.x), UV.y);
	float blood = near(side, vec2(0.041, 1.553), vec2(0.016, 0.019)) + 0.8 * near(side, vec2(0.0, 1.554), vec2(0.013, 0.013)) + 0.4 * near(side, vec2(0.0, 1.487), vec2(0.017, 0.012));
	color *= mix(vec3(1.0), vec3(1.02, 0.76, 0.70), clamp(blood * (0.25 + 0.55 * chance(131.0)) * (0.6 + 0.8 * wide.b), 0.0, 1.0));
	float tired = near(side, vec2(0.0285, 1.5845), vec2(0.0145, 0.0065)) + 0.7 * near(side, vec2(0.0175, 1.6000), vec2(0.0065, 0.0095));
	color *= 1.0 - vec3(0.20, 0.27, 0.23) * tired * (0.4 + 0.6 * chance(149.0));
	float roughness = skin_roughness + 0.16 * (fine.b - 0.5) - 0.2 * state.y;
	vec2 slope = (fine.rg - 0.5) * pore_strength + (wide.rg - 0.5) * pore_strength * 0.6;
	bool is_eye = kind < EYE_BELOW;
	if (is_eye) {
		vec2 eye = vec2(abs(UV.x) - EYE.x, UV.y - EYE.y);
		// The gaze goes to the same side in both eyes.
		eye.x *= sign(UV.x);
		float moment = TIME / (3.0 + 2.4 * chance(67.0)) + chance(83.0);
		float blink = smoothstep(0.0, 0.016, fract(moment)) * smoothstep(0.050, 0.026, fract(moment));
		float lid = mix(0.0100, -0.0044, blink);
		float closed = smoothstep(lid - 0.0006, lid + 0.0006, eye.y);
		color = mix(eye_color(eye), base_color * vec3(0.62, 0.52, 0.48), closed);
		// Lashes, and below them the line where the lids meet.
		color *= 1.0 - 0.80 * exp(-pow((eye.y - lid) / 0.0010, 2.0)) * blink;
		roughness = mix(0.08, skin_roughness, closed);
		slope = vec2(0.0);
	}
	ALBEDO = color;
	ROUGHNESS = roughness;
	SPECULAR = is_eye ? 0.6 : 0.35;
	SSS_STRENGTH = is_eye ? 0.0 : light_through;
	NORMAL = with_relief(normalize(NORMAL), VERTEX, UV, slope);
	AO_LIGHT_AFFECT = 0.0;
}
