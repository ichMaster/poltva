// Poses a figure on the GPU. FigureModel bakes every clip into pose_texture: one row per
// frame, three texels per bone, each texel one line of the bone's 3x4 matrix.

uniform sampler2D pose_texture : filter_linear, repeat_disable, hint_default_black;

// x and y: the frames of two clips, z: the share of the second clip. w: how much still shows
// of the movement before this one.
instance uniform vec4 pose = vec4(0.0);
// The movement before: x, y and z as in pose. It stands still while it fades.
instance uniform vec4 pose_before = vec4(0.0);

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
