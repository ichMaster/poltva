shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, skip_vertex_transform, depth_draw_never, shadows_disabled, fog_disabled;
// Dust and droplets floating around the camera. The box moves with the camera, the motes keep
// their places in the world, and only those near a lamp catch enough light to be seen.

#include "res://shaders/atmosphere_lamps.gdshaderinc"

uniform vec3 box = vec3(14.0, 7.0, 14.0);
uniform float mote_size = 0.005;
uniform float brightness = 0.16;
uniform float drift_speed = 0.05;
// Dust that flies through the beam of the player's lamp, right before the eye, is easily too much.
uniform float spot_share : hint_range(0.0, 1.0) = 0.25;

varying flat vec3 light;

vec3 hash(float n) {
	return fract(sin(vec3(n, n + 71.3, n + 163.9) * vec3(12.9898, 39.3468, 73.1561)) * 43758.5453);
}

void vertex() {
	vec3 seed = hash(float(INSTANCE_ID) + 1.0);
	vec3 pace = hash(float(INSTANCE_ID) + 501.0) - 0.5;
	vec3 place = seed * box + (pace + vec3(0.0, -0.15, 0.25)) * drift_speed * TIME;
	place += 0.08 * sin(TIME * (0.4 + seed.yzx) * 0.9 + seed.zxy * TAU);
	vec3 offset = mod(place - CAMERA_POSITION_WORLD + 0.5 * box, box) - 0.5 * box;
	vec3 center = (VIEW_MATRIX * vec4(CAMERA_POSITION_WORLD + offset, 1.0)).xyz;

	float distance_to_eye = -center.z;
	float pixel = 2.0 * max(distance_to_eye, 0.0) / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	float size = mote_size * (0.6 + 0.9 * seed.x);
	// Never thinner than two pixels; what is widened is made fainter instead.
	float drawn = max(size, 2.0 * pixel);
	vec3 border = 1.0 - smoothstep(0.35, 0.5, abs(offset / box));
	float visibility = (size * size) / (drawn * drawn) * border.x * border.y * border.z * smoothstep(0.4, 1.2, distance_to_eye);
	vec3 at = CAMERA_POSITION_WORLD + offset;
	light = (light_of_lamps(at) + light_of_spot(at) * spot_share) * visibility * brightness;
	// A mote too dark to change the picture is not drawn.
	drawn *= step(0.0002, max(light.r, max(light.g, light.b)));
	VERTEX = center + vec3(VERTEX.xy * 2.0 * drawn, 0.0);
}

void fragment() {
	ALBEDO = light;
	ALPHA = smoothstep(1.0, 0.0, length(UV * 2.0 - 1.0));
}
