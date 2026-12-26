shader_type spatial;
render_mode diffuse_lambert;
// The chains of the hall: the look of surface_metal.gdshader, and what hangs free below the
// middle tier can swing. The chains of all three tiers share meshes, so the ends that the lost
// lowest tier leaves cannot be moved as nodes. TierBreak sets the parameters of the swing.

#define OWN_VERTEX
#include "res://shaders/surface_metal.gdshaderinc"

group_uniforms swing;
// The chains of the lowest tier hang from this height.
uniform float hook_y = 5.3;
// How far a chain swings to each side, in radians, and where in its swing it is.
uniform float swing_angle = 0.0;
uniform float swing_phase = 0.0;

void vertex() {
	vec3 world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	height = world_position.y;
	pattern_position = moves ? VERTEX : world_position;
	pattern_normal = moves ? NORMAL : normalize(mat3(MODEL_MATRIX) * NORMAL);
	// Neighbours swing at different moments. Over the width of one chain the phase hardly changes.
	float phase = swing_phase + dot(world_position.xz, vec2(0.31, 0.45));
	float below = max(hook_y - world_position.y, 0.0);
	VERTEX.xz += vec2(sin(phase), 0.7 * sin(phase * 1.13 + 1.0)) * swing_angle * below;
}
