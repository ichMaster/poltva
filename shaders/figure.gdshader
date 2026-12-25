shader_type spatial;
// A resident seen from near: skinned by the pose texture, with worn cloth, skin or leather
// drawn from the rest position, so the pattern stays on the body while it walks.

#include "res://shaders/figure_pose.gdshaderinc"

uniform vec3 base_color : source_color = vec3(0.3, 0.27, 0.23);
// How much of the colour comes from the person instead of the material.
uniform float person_tint : hint_range(0.0, 1.0) = 0.0;
uniform float cloth_roughness : hint_range(0.0, 1.0) = 0.9;
uniform float stain_strength : hint_range(0.0, 1.0) = 0.5;
uniform float fold_strength : hint_range(0.0, 0.1) = 0.02;
uniform float seam_strength : hint_range(0.0, 1.0) = 0.0;
uniform float face_strength : hint_range(0.0, 1.0) = 0.0;
// Figures darken over the last metres before they turn into silhouettes.
uniform vec3 silhouette_color : source_color = vec3(0.045, 0.042, 0.038);
uniform float fade_start_m = 12.0;
uniform float fade_end_m = 20.0;

// rgb: the colour of this person's clothes, a: a random number for everything else.
instance uniform vec4 person : source_color = vec4(0.3, 0.27, 0.23, 0.5);

const float GLOW = 2.5;

varying vec3 rest;
// Where the vertex would be, x and y, if the head of this build were the usual one. The face is
// drawn there, so it also fits a bent neck and the large head of a child.
varying vec2 place;
varying flat float seed;

void vertex() {
	rest = VERTEX;
	place = UV;
	seed = person.a;
	mat4 lines = mat4(0.0);
	for (int i = 0; i < 4; i++) {
		if (BONE_WEIGHTS[i] > 0.0) {
			lines += posed_bone(BONE_INDICES[i]) * BONE_WEIGHTS[i];
		}
	}
	VERTEX = (vec4(rest, 1.0) * lines).xyz;
	NORMAL = normalize((vec4(NORMAL, 0.0) * lines).xyz);
}

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

// Value noise in x and its gradient in yzw.
vec4 noise(vec3 p) {
	vec3 cell = floor(p);
	vec3 f = fract(p);
	vec3 u = f * f * (3.0 - 2.0 * f);
	vec3 du = 6.0 * f * (1.0 - f);
	float a = hash(cell);
	float b = hash(cell + vec3(1.0, 0.0, 0.0));
	float c = hash(cell + vec3(0.0, 1.0, 0.0));
	float d = hash(cell + vec3(1.0, 1.0, 0.0));
	float e = hash(cell + vec3(0.0, 0.0, 1.0));
	float g = hash(cell + vec3(1.0, 0.0, 1.0));
	float h = hash(cell + vec3(0.0, 1.0, 1.0));
	float i = hash(cell + vec3(1.0, 1.0, 1.0));
	float k1 = b - a;
	float k2 = c - a;
	float k3 = e - a;
	float k4 = a - b - c + d;
	float k5 = a - c - e + h;
	float k6 = a - b - e + g;
	float k7 = -a + b + c - d + e - g - h + i;
	return vec4(
			a + k1 * u.x + k2 * u.y + k3 * u.z + k4 * u.x * u.y + k5 * u.y * u.z + k6 * u.z * u.x + k7 * u.x * u.y * u.z,
			du * vec3(
					k1 + k4 * u.y + k6 * u.z + k7 * u.y * u.z,
					k2 + k5 * u.z + k4 * u.x + k7 * u.z * u.x,
					k3 + k6 * u.x + k5 * u.y + k7 * u.x * u.y));
}

void fragment() {
	vec3 offset = vec3(seed * 37.0, seed * 11.0, seed * 23.0);
	const vec3 fold_scale = vec3(16.0, 5.0, 16.0);
	const vec3 crease_scale = vec3(26.0, 37.0, 26.0);
	vec4 folds = noise(rest * fold_scale + offset);
	vec4 creases = noise(rest * crease_scale + offset.zxy);
	vec4 stains = noise(rest * 7.0 + offset.yzx);
	float grain = noise(rest * vec3(140.0, 95.0, 140.0)).x;
	float grain_fade = smoothstep(6.0, 1.5, -VERTEX.z);

	vec3 color = mix(base_color, person.rgb, person_tint);
	// Every person's materials differ a little in brightness and warmth.
	color *= mix(vec3(0.72, 0.70, 0.70), vec3(1.18, 1.14, 1.06), fract(seed * 7.31));
	color *= COLOR.rgb;
	color *= 1.0 - stain_strength * smoothstep(0.42, 0.85, stains.x * 0.7 + folds.x * 0.3);
	color *= 1.0 + (grain - 0.5) * 0.45 * grain_fade;
	color *= 0.74 + 0.38 * folds.x + 0.14 * creases.x;

	// The front edge of a coat, its buttons and the vent behind.
	float edge = rest.x - 0.035;
	float front = step(rest.z, -0.08) * step(abs(rest.x), 0.12) * smoothstep(1.43, 1.40, rest.y);
	float seam = smoothstep(0.007, 0.002, abs(edge));
	float button = smoothstep(0.013, 0.010, length(vec2(edge + 0.03, (fract(rest.y * 7.0) - 0.5) / 7.0)));
	float vent = step(0.08, rest.z) * smoothstep(0.006, 0.002, abs(rest.x)) * smoothstep(1.40, 1.36, rest.y);
	color *= 1.0 - seam_strength * max(front * max(seam * 0.75, button * 0.6), vent * 0.6);

	if (face_strength > 0.0 && place.y > 1.48 && rest.z < -0.06) {
		vec2 eye = vec2(abs(place.x) - 0.031, place.y - 1.5975);
		float lids = smoothstep(1.25, 0.85, length((eye + vec2(0.0, 0.001)) / vec2(0.0135, 0.0054)));
		float iris = smoothstep(0.0056, 0.0040, length(eye));
		float brow = smoothstep(1.3, 0.6, length((eye - vec2(0.002, 0.021 - abs(eye.x) * 0.25)) / vec2(0.021, 0.0048)));
		float mouth = smoothstep(1.3, 0.5, length((place - vec2(0.0, 1.5235)) / vec2(0.024, 0.0028)));
		vec3 face = mix(color, color * 0.5 + 0.10, lids);
		face = mix(face, vec3(0.03, 0.025, 0.02), max(iris * lids, brow * 0.7));
		face *= 1.0 - 0.65 * mouth;
		color = mix(color, face, face_strength);
	}

	// The real distance, not the depth: Figure changes the mesh by it too.
	float away = smoothstep(fade_start_m, fade_end_m, length(VERTEX));
	ALBEDO = mix(color, silhouette_color, away);
	// A flame or a disc in the light of a lamp: the less alpha, the brighter.
	EMISSION = COLOR.rgb * (1.0 - COLOR.a) * GLOW;
	ROUGHNESS = mix(cloth_roughness, 1.0, away);
	SPECULAR = mix(0.35, 0.0, away);
	vec3 gradient = folds.yzw * fold_scale + creases.yzw * crease_scale * 0.09;
	vec3 slope = (VIEW_MATRIX * MODEL_MATRIX * vec4(gradient, 0.0)).xyz;
	slope -= NORMAL * dot(slope, NORMAL);
	NORMAL = normalize(mix(NORMAL - slope * fold_strength, VIEW, away));
	// Most lamps cast no shadow, so lamps below the deck would light a figure from under it.
	float downward = -(INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	AO = 1.0 - 0.8 * smoothstep(0.15, 0.7, downward);
	AO_LIGHT_AFFECT = 1.0;
}
