shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, skip_vertex_transform, depth_draw_never, shadows_disabled, fog_disabled;
// Air lit by a station lamp. One instance per lamp; INSTANCE_CUSTOM holds colour times energy.
// The light a ray collects past a point lamp has an exact solution, so there is no ray marching.
// Under water there are no halos: what the eye sees of the lamps then is up to the water.
//
// The halo is a ball, drawn as a square that covers it and touches its near side. What stands
// in front of the ball hides the square by the depth test, so hidden halos cost nothing.

uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
uniform float strength = 0.01;
uniform float haze_density = 0.01;
uniform float water_height = 0.0;
// Lamps hang under the decks: their light must not appear in the air above the boards.
uniform vec3 deck_undersides = vec3(2.25, 5.45, 8.65);
uniform vec2 deck_x = vec2(1.5, 6.5);
uniform float ceiling_reach = 1.0;
uniform float bulb_radius = 0.12;

const float NO_CEILING = 1000.0;
/** An eye nearer than this many radii gets a square over the whole screen. */
const float NEAR_RADII = 1.25;

varying vec3 ray_end;
varying flat vec3 to_lamp;
varying flat vec3 light;
varying flat float reach;
varying flat float lamp_ceiling;

void vertex() {
	vec3 eye = CAMERA_POSITION_WORLD;
	vec3 lamp = MODEL_MATRIX[3].xyz;
	to_lamp = lamp - eye;
	reach = length(MODEL_MATRIX[0].xyz);
	light = INSTANCE_CUSTOM.rgb * strength * step(water_height, eye.y);

	lamp_ceiling = NO_CEILING;
	float side = abs(lamp.x);
	if (side > deck_x.x && side < deck_x.y) {
		for (int i = 0; i < 3; i++) {
			float gap = deck_undersides[i] - lamp.y;
			if (gap > 0.0 && gap < ceiling_reach) {
				lamp_ceiling = deck_undersides[i];
			}
		}
	}

	vec2 corner = VERTEX.xy * 2.0;
	float away = length(to_lamp);
	bool over_screen = false;
	if (dot(to_lamp, -INV_VIEW_MATRIX[2].xyz) < -reach || max(light.r, max(light.g, light.b)) <= 0.0) {
		VERTEX = vec3(0.0);
	} else if (away < reach * NEAR_RADII) {
		vec4 far_corner = INV_PROJECTION_MATRIX * vec4(corner, 0.5, 1.0);
		VERTEX = far_corner.xyz / far_corner.w;
		over_screen = true;
	} else {
		vec3 forward = to_lamp / away;
		vec3 right = normalize(cross(forward, vec3(0.0, 1.0, 0.0)) + vec3(1e-5, 0.0, 0.0));
		vec3 up = cross(right, forward);
		float front = away - reach;
		float half_size = front * reach / sqrt(away * away - reach * reach);
		VERTEX = (VIEW_MATRIX * vec4(eye + forward * front + (right * corner.x + up * corner.y) * half_size, 1.0)).xyz;
	}
	// Once POSITION is written anywhere, the engine uses it for every vertex.
	POSITION = over_screen ? vec4(corner, 1.0, 1.0) : PROJECTION_MATRIX * vec4(VERTEX, 1.0);
	ray_end = (INV_VIEW_MATRIX * vec4(VERTEX, 0.0)).xyz;
}

void fragment() {
	vec3 ray = normalize(ray_end);
	float depth = PROJECTION_MATRIX[3][2] / (textureLod(depth_texture, SCREEN_UV, 0.0).r + PROJECTION_MATRIX[2][2]);
	float scene_distance = depth / dot(ray, -INV_VIEW_MATRIX[2].xyz);
	float eye_y = CAMERA_POSITION_WORLD.y;
	float nearest = dot(to_lamp, ray);
	float miss_squared = max(dot(to_lamp, to_lamp) - nearest * nearest, 0.0);
	float outside = min(miss_squared / (reach * reach), 1.0);
	float half_chord = reach * sqrt(1.0 - outside);

	float from = max(nearest - half_chord, 0.0);
	float to = min(nearest + half_chord, scene_distance);
	float slope = abs(ray.y) < 1e-4 ? 1e-4 : ray.y;
	float at_ceiling = (lamp_ceiling - eye_y) / slope;
	float at_water = (water_height - eye_y) / slope;
	to = min(to, slope > 0.0 ? at_ceiling : at_water);
	from = max(from, slope > 0.0 ? at_water : at_ceiling);

	// The angle under which the lamp sees this part of the ray, divided by the distance of the ray.
	float miss = sqrt(miss_squared + bulb_radius * bulb_radius);
	float length_lit = max(to - from, 0.0);
	float angle = atan(miss * length_lit, miss * miss + (to - nearest) * (from - nearest));
	ALBEDO = light * angle / miss * (1.0 - outside) * (1.0 - outside) * exp(-max(nearest, 0.0) * haze_density);
}
