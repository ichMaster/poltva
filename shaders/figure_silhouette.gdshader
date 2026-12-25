shader_type spatial;
render_mode specular_disabled;
// A resident seen from afar: one bone per vertex, one dark colour, and the same light on
// the whole body, so that it reads as a flat shape.

#include "res://shaders/figure_pose.gdshaderinc"

const float GLOW = 2.5;

uniform vec3 silhouette_color : source_color = vec3(0.045, 0.042, 0.038);

void vertex() {
	VERTEX = (vec4(VERTEX, 1.0) * posed_bone(BONE_INDICES.x)).xyz;
}

void fragment() {
	ALBEDO = silhouette_color;
	// The lantern of a guard is seen from afar too.
	EMISSION = COLOR.rgb * (1.0 - COLOR.a) * GLOW;
	ROUGHNESS = 1.0;
	NORMAL = VIEW;
}
