shader_type spatial;
// Light goes a little way through skin, so the edge of the shade is soft.
render_mode diffuse_lambert_wrap;
// Skin and eyes of a person seen from near. The eyes are balls behind real lids: what looks at the
// camera, blinks and reflects is drawn on them. From a few metres on the eyes, the brows and the
// mouth are only drawn on the face.

#include "res://shaders/figure_body.gdshaderinc"

uniform vec3 base_color : source_color = vec3(0.64, 0.545, 0.485);
uniform float skin_roughness : hint_range(0.0, 1.0) = 0.64;
uniform float pore_strength : hint_range(0.0, 1.0) = 0.16;

// The alpha of a colour in the mesh: 1 is skin, a half the skin of a face whose eyes are drawn on it,
// and 0 an eye.
const float FACE_BELOW = 0.75;
const float EYE_BELOW = 0.25;
// By UV, which are x and y of the usual head.
const vec2 EYE = vec2(0.0315, 1.5975);
// Halves of the angles under which the iris and the pupil lie on the ball.
const float IRIS = 0.47;
const float PUPIL = 0.17;
// How far the eyes turn in the head, to the side and up, and from how near they notice somebody.
const vec2 EYES_TURN = vec2(0.50, 0.32);
const float NOTICES_M = 4.5;

varying vec3 tone;
varying vec2 place;
// How far the mouth is open, as a share.
varying float gape;
varying float kind;
varying vec3 ball;
varying vec3 gaze;
varying float lid;

void vertex() {
	if (is_worn(UV2)) {
		place = UV;
		kind = COLOR.a;
		// People underground are pale, some of them ruddy or sallow.
		vec3 complexion = mix(vec3(0.86, 0.83, 0.80), vec3(1.08, 1.04, 1.00), chance(11.0));
		complexion *= mix(vec3(1.05, 0.95, 0.92), vec3(0.98, 1.0, 0.93), chance(19.0));
		tone = base_color * COLOR.rgb * complexion;
		ball = NORMAL;
		vec3 point = VERTEX;
		vec3 normal = NORMAL;
		// The lower jaw with the lower lip; the corners of the mouth move less.
		float open = jaw_open(TIME) * step(EYE_BELOW, kind);
		float jaw = smoothstep(MOUTH_Y + 0.0012, MOUTH_Y - 0.0024, place.y) * smoothstep(1.455, 1.495, place.y) * smoothstep(-0.005, -0.055, point.z);
		jaw *= 1.0 - smoothstep(1.500, 1.520, place.y) * smoothstep(0.011, 0.027, abs(place.x));
		point += vec3(0.0, -1.0, 0.25) * open * jaw;
		gape = open / JAW_DROPS_M;
		mat4 lines = pose_body(point, normal, BONE_INDICES, BONE_WEIGHTS);
		VERTEX = point;
		NORMAL = normal;
		if (kind < EYE_BELOW) {
			// Where the camera is, seen from the head at rest.
			vec3 to_her = CAMERA_POSITION_WORLD - (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
			float away = length(to_her);
			to_her = normalize(transpose(mat3(MODEL_MATRIX)) * to_her);
			to_her = turned_back(lines[0].xyz * to_her.x + lines[1].xyz * to_her.y + lines[2].xyz * to_her.z, face.xy);
			vec2 turn = vec2(atan(to_her.x, -to_her.z), asin(clamp(to_her.y, -1.0, 1.0)));
			// Eyes never rest: they jump to another point every second or so.
			float moment = TIME * 0.9 + chance(61.0) * 50.0;
			float jump = floor(moment);
			vec2 aside = fract(sin(vec2(jump * 12.99, jump * 78.23)) * 4375.85);
			// The residents only glance at whoever is near.
			float glances = person.a >= 1.0 ? face.w : step(0.55, fract(sin(jump * 0.5 + chance(71.0) * 9.0) * 437.5));
			float notices = glances * smoothstep(1.25, 0.85, abs(turn.x)) * smoothstep(NOTICES_M, NOTICES_M - 1.0, away);
			turn = clamp(turn, -EYES_TURN, EYES_TURN) * notices + (aside - 0.5) * mix(vec2(0.34, 0.16), vec2(0.06, 0.04), notices);
			gaze = vec3(sin(turn.x) * cos(turn.y), sin(turn.y), -cos(turn.x) * cos(turn.y));
			float blink = fract(TIME / (3.0 + 2.4 * chance(67.0)) + chance(83.0));
			blink = smoothstep(0.0, 0.016, blink) * smoothstep(0.050, 0.026, blink);
			lid = mix(0.0100, -0.0062, blink);
		}
	} else {
		VERTEX = vec3(0.0);
	}
}

vec3 eye_color(vec2 eye) {
	float off = acos(clamp(dot(normalize(ball), normalize(gaze)), -1.0, 1.0));
	// Brown, grey, blue or green.
	float which = chance(97.0);
	vec3 iris = which < 0.4 ? vec3(0.075, 0.034, 0.014) : which < 0.7 ? vec3(0.115, 0.125, 0.115) : which < 0.88 ? vec3(0.075, 0.120, 0.165) : vec3(0.085, 0.100, 0.045);
	iris *= 0.75 + 0.9 * smoothstep(IRIS, PUPIL, off);
	vec3 color = mix(vec3(0.44, 0.40, 0.35), vec3(0.38, 0.22, 0.18), smoothstep(0.008, 0.013, abs(eye.x)));
	color = mix(color, iris * smoothstep(IRIS + 0.03, IRIS - 0.10, off), smoothstep(IRIS + 0.05, IRIS - 0.03, off));
	color *= smoothstep(PUPIL - 0.03, PUPIL + 0.04, off) * 0.98 + 0.02;
	// The shade of the upper lid.
	return color * mix(0.30, 1.0, smoothstep(0.0052, -0.0010, eye.y));
}

vec3 drawn_face(vec3 color, vec2 eye) {
	float lids = smoothstep(1.25, 0.85, length((eye + vec2(0.0, 0.001)) / vec2(0.0140, 0.0052)));
	float iris = smoothstep(0.0062, 0.0045, length(eye));
	float brow = smoothstep(1.3, 0.6, length((eye - vec2(0.001, 0.0175 - abs(eye.x) * 0.20)) / vec2(0.021, 0.0042)));
	float socket = smoothstep(1.0, 0.3, length((eye - vec2(0.0, 0.002)) / vec2(0.022, 0.014)));
	color *= 1.0 - 0.35 * socket;
	color = mix(color, vec3(0.30, 0.26, 0.22), lids);
	return mix(color, vec3(0.03, 0.022, 0.016), max(iris * lids, brow * 0.65));
}

void fragment() {
	vec2 eye = vec2(abs(place.x) - EYE.x, place.y - EYE.y);
	bool is_eye = kind < EYE_BELOW;
	vec4 wide = texture(cloth_texture, place * 6.0 + vec2(chance(23.0), chance(37.0)));
	vec4 fine = texture(cloth_texture, place * 24.0);
	// Uneven blood under the skin, and what sticks to people who live in a drain.
	vec3 color = tone * mix(vec3(0.90, 0.86, 0.85), vec3(1.08, 1.05, 1.03), wide.b);
	color *= 1.0 - 0.22 * smoothstep(0.62, 0.98, texture(cloth_texture, place * 2.1 + chance(43.0)).b);
	color *= 1.0 + (fine.b - 0.5) * 0.10;
	float roughness = skin_roughness + 0.16 * (fine.b - 0.5);
	vec2 slope = (fine.rg - 0.5) * pore_strength + (wide.rg - 0.5) * pore_strength * 0.6;
	if (is_eye) {
		float closed = smoothstep(lid - 0.0006, lid + 0.0006, eye.y);
		color = mix(eye_color(eye), base_color * vec3(0.62, 0.52, 0.48), closed);
		color *= 1.0 - 0.8 * closed * smoothstep(0.0016, 0.0002, eye.y - lid);
		roughness = mix(0.20, skin_roughness, closed);
		slope = vec2(0.0);
	} else {
		if (kind < FACE_BELOW) {
			color = drawn_face(color, eye);
		}
		// Between the lips it is dark.
		float inside = smoothstep(0.0017, 0.0009, abs(place.y - MOUTH_Y + 0.0004)) * smoothstep(0.027, 0.020, abs(place.x));
		color = mix(color, vec3(0.022, 0.007, 0.006), inside * smoothstep(0.05, 0.30, gape));
	}

	float away = smoothstep(fade_start_m, fade_end_m, length(VERTEX));
	ALBEDO = mix(color, silhouette_color, away);
	ROUGHNESS = mix(roughness, 1.0, away);
	SPECULAR = mix(is_eye ? 0.6 : 0.26, 0.0, away);
	AO = shade_below(normalize(NORMAL), INV_VIEW_MATRIX);
	NORMAL = normalize(mix(with_relief(NORMAL, VERTEX, place, slope), VIEW, away));
	AO_LIGHT_AFFECT = 1.0;
}
