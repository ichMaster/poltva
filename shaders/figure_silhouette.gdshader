shader_type spatial;
render_mode specular_disabled;
// A resident seen from afar: one bone per vertex, one dark colour, and the same light on
// the whole body, so that it reads as a flat shape.

#include "res://shaders/figure_pose.gdshaderinc"

const float GLOW = 2.5;

uniform vec3 silhouette_color : source_color = vec3(0.045, 0.042, 0.038);

void vertex() {
	vec3 point = with_measures(VERTEX);
	// The shadow of a hat has to fall on the face that is seen, so the head is turned as there.
	if (BONE_INDICES.x == uint(head_bone) && dot(face.xy, face.xy) > 0.0) {
		point = NECK + turned(point - NECK, face.xy);
	}
	VERTEX = is_worn(UV2) ? (vec4(point, 1.0) * posed_bone(BONE_INDICES.x)).xyz : vec3(0.0);
}

void fragment() {
	ALBEDO = silhouette_color;
	// The lantern of a guard is seen from afar too.
	EMISSION = COLOR.rgb * max(0.92 - COLOR.a, 0.0) / 0.92 * GLOW;
	ROUGHNESS = 1.0;
	NORMAL = VIEW;
}
