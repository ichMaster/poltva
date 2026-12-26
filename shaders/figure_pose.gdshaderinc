// Poses a figure on the GPU. FigureModel bakes every clip into pose_texture: one row per
// frame, three texels per bone, each texel one line of the bone's 3x4 matrix. It also makes people
// of one build differ: by what they wear, and a little by their measures.

uniform sampler2D pose_texture : filter_linear, repeat_disable, hint_default_black;
uniform int head_bone = 3;

// x and y: the frames of two clips, z: the share of the second clip. w: how much still shows
// of the movement before this one.
instance uniform vec4 pose : instance_index(0) = vec4(0.0);
// The movement before: x, y and z as in pose. It stands still while it fades.
instance uniform vec4 pose_before : instance_index(1) = vec4(0.0);
// rgb: the colour of this person's clothes. a: a random number below 1 for everything else. From 1
// on it belongs to a named character, whose looks do not depend on chance.
instance uniform vec4 person : source_color, instance_index(2) = vec4(0.3, 0.27, 0.23, 0.5);

// x and y: how far the head is turned to the left and up, in radians. z: how loudly they speak,
// from 0 to 1. w: how closely the eyes follow the camera. Only named characters get it.
instance uniform vec4 face : instance_index(3) = vec4(0.0);

const vec3 NECK = vec3(0.0, 1.47, 0.0);

// The lines of a bone's matrix as the columns of a mat4: a point moves with point * lines.
mat4 bone_lines(uint bone, float frame) {
	vec2 texel = 1.0 / vec2(textureSize(pose_texture, 0));
	float u = (float(bone) * 3.0 + 0.5) * texel.x;
	float v = (frame + 0.5) * texel.y;
	return mat4(
			textureLod(pose_texture, vec2(u, v), 0.0),
			textureLod(pose_texture, vec2(u + texel.x, v), 0.0),
			textureLod(pose_texture, vec2(u + 2.0 * texel.x, v), 0.0),
			vec4(0.0, 0.0, 0.0, 1.0));
}

mat4 blended_lines(uint bone, vec3 frames) {
	mat4 lines = bone_lines(bone, frames.x);
	if (frames.z > 0.0) {
		lines = lines * (1.0 - frames.z) + bone_lines(bone, frames.y) * frames.z;
	}
	return lines;
}

mat4 posed_bone(uint bone) {
	mat4 lines = blended_lines(bone, pose.xyz);
	if (pose.w > 0.0) {
		lines = lines * (1.0 - pose.w) + blended_lines(bone, pose_before.xyz) * pose.w;
	}
	return lines;
}

// Turns up and then to the left.
vec3 turned(vec3 v, vec2 turn) {
	vec2 s = sin(turn);
	vec2 c = cos(turn);
	v = vec3(v.x, v.y * c.y - v.z * s.y, v.y * s.y + v.z * c.y);
	return vec3(v.x * c.x + v.z * s.x, v.y, v.z * c.x - v.x * s.x);
}

// One of many random numbers of a person. Each salt gives another one.
float chance(float salt) {
	return fract(person.a * salt);
}

// UV2 of a part says between which numbers of a person it is worn. FigureModel.wears() does the same.
bool is_worn(vec2 option) {
	float look = chance(5.0);
	return look >= option.x && look < option.y;
}

// Wider or narrower, and with a longer or shorter head.
vec3 with_measures(vec3 point) {
	if (person.a >= 1.0) {
		return point;
	}
	float head = smoothstep(1.46, 1.54, point.y);
	point.xz *= 1.0 + 0.055 * (2.0 * chance(17.0) - 1.0) * (1.0 - head);
	point.x *= 1.0 + 0.060 * (2.0 * chance(29.0) - 1.0) * head;
	point.y += 0.050 * (2.0 * chance(41.0) - 1.0) * head * (point.y - 1.47);
	return point;
}
