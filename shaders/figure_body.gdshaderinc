// What cloth, skin and hair of a figure near the camera have in common: the pose, the head that
// looks at somebody, and the relief of the surface.

#include "res://shaders/figure_pose.gdshaderinc"

// Red and green: the slope of small creases, blue: stains, alpha: the weave.
uniform sampler2D cloth_texture : filter_linear_mipmap, repeat_enable;
uniform int head_bone = 3;
// Figures darken over the last metres before they turn into silhouettes.
uniform vec3 silhouette_color : source_color = vec3(0.045, 0.042, 0.038);
uniform float fade_start_m = 12.0;
uniform float fade_end_m = 20.0;

// x and y: how far the head is turned to the left and up, in radians. z: how loudly they speak,
// from 0 to 1. w: how closely the eyes follow the camera. Only named characters get it.
instance uniform vec4 face : instance_index(3) = vec4(0.0);

const vec3 NECK = vec3(0.0, 1.47, 0.0);
// The line between the lips, by the second number of UV.
const float MOUTH_Y = 1.5235;
const float JAW_DROPS_M = 0.0085;

// Turns up and then to the left.
vec3 turned(vec3 v, vec2 turn) {
	vec2 s = sin(turn);
	vec2 c = cos(turn);
	v = vec3(v.x, v.y * c.y - v.z * s.y, v.y * s.y + v.z * c.y);
	return vec3(v.x * c.x + v.z * s.x, v.y, v.z * c.x - v.x * s.x);
}

vec3 turned_back(vec3 v, vec2 turn) {
	vec2 s = sin(turn);
	vec2 c = cos(turn);
	v = vec3(v.x * c.x - v.z * s.x, v.y, v.x * s.x + v.z * c.x);
	return vec3(v.x, v.y * c.y + v.z * s.y, v.z * c.y - v.y * s.y);
}

// Poses a point and its normal. Returns the lines of its matrix.
mat4 pose_body(inout vec3 point, inout vec3 normal, uvec4 bones, vec4 weights) {
	mat4 lines = mat4(0.0);
	float head = 0.0;
	for (int i = 0; i < 4; i++) {
		if (weights[i] > 0.0) {
			lines += posed_bone(bones[i]) * weights[i];
			head += bones[i] == uint(head_bone) ? weights[i] : 0.0;
		}
	}
	point = with_measures(point);
	if (head > 0.0 && dot(face.xy, face.xy) > 0.0) {
		point = NECK + turned(point - NECK, face.xy * head);
		normal = turned(normal, face.xy * head);
	}
	point = (vec4(point, 1.0) * lines).xyz;
	normal = normalize((vec4(normal, 0.0) * lines).xyz);
	return lines;
}

// How far the mouth is open now, in metres: syllables of uneven length.
float jaw_open(float time) {
	if (face.z <= 0.0) {
		return 0.0;
	}
	float syllables = 0.42 + 0.40 * sin(time * 23.0) + 0.34 * sin(time * 14.3 + 1.7);
	float words = smoothstep(-0.75, -0.25, sin(time * 5.1 + 0.6) + 0.35 * sin(time * 2.3));
	return JAW_DROPS_M * face.z * clamp(syllables, 0.0, 1.0) * words;
}

// Most lamps cast no shadow, so lamps below the deck would light a figure from under it. normal: of
// the body without its relief.
float shade_below(vec3 normal, mat4 to_world) {
	return 1.0 - 0.75 * smoothstep(0.35, 0.90, -(to_world * vec4(normal, 0.0)).y);
}

// The normal of a surface with a relief. slope: metres up for each metre along uv.
vec3 with_relief(vec3 normal, vec3 vertex, vec2 uv, vec2 slope) {
	// In millimetres: the numbers get very small otherwise.
	vec3 across = dFdx(vertex) * 1000.0;
	vec3 up = dFdy(vertex) * 1000.0;
	vec3 a = cross(up, normal);
	vec3 b = cross(normal, across);
	float area = dot(across, a);
	vec2 rise = vec2(dot(slope, dFdx(uv)), dot(slope, dFdy(uv))) * 1000.0;
	return normalize((abs(area) + 0.0001) * normal - sign(area) * (rise.x * a + rise.y * b));
}
