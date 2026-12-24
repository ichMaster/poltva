shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, skip_vertex_transform, depth_draw_never, shadows_disabled, fog_disabled;
// Mist lying on the water. The amount of mist between the eye and the scene is an integral with
// an exact solution, so there is no ray marching.
//
// The mesh is a box around the mist, but only its top is drawn: from above it covers just the
// mist that is not hidden, by the depth test. From inside the mist it is spread over the screen.
// The colour is blended premultiplied, because the Mobile renderer dithers its 10-bit colours
// before the blending: multiplied by a small alpha, the dither would be lost and bands appear.

uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D noise_texture : repeat_enable, filter_linear_mipmap;
uniform float water_height = 0.0;
uniform float thickness = 2.0;
uniform float density = 0.05;
uniform float haze_density = 0.01;
uniform vec3 light = vec3(0.02);
uniform float patchiness : hint_range(0.0, 1.0) = 0.75;
uniform vec2 drift = vec2(0.012, 0.035);
uniform float patch_size = 14.0;

const int SAMPLES = 2;
/** The top is drawn in its place only if the eye is this far above it. */
const float CLEARANCE = 0.2;

varying vec3 ray_end;

void vertex() {
	vec3 eye = CAMERA_POSITION_WORLD;
	vec2 corner = VERTEX.xz * 2.0;
	bool over_screen = false;
	if (NORMAL.y < 0.5 || eye.y < water_height) {
		VERTEX = vec3(0.0);
	} else if (eye.y > water_height + thickness + CLEARANCE) {
		VERTEX = (VIEW_MATRIX * MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	} else {
		vec4 far_corner = INV_PROJECTION_MATRIX * vec4(corner, 0.5, 1.0);
		VERTEX = far_corner.xyz / far_corner.w;
		over_screen = true;
	}
	// Once POSITION is written anywhere, the engine uses it for every vertex.
	POSITION = over_screen ? vec4(corner, 1.0, 1.0) : PROJECTION_MATRIX * vec4(VERTEX, 1.0);
	ray_end = (INV_VIEW_MATRIX * vec4(VERTEX, 0.0)).xyz;
}

void fragment() {
	vec3 ray = normalize(ray_end);
	float depth = PROJECTION_MATRIX[3][2] / (textureLod(depth_texture, SCREEN_UV, 0.0).r + PROJECTION_MATRIX[2][2]);
	float scene_distance = depth / dot(ray, -INV_VIEW_MATRIX[2].xyz);

	// Heights are counted in the mist: 1 at the water, 0 at the top.
	float eye_height = 1.0 - (CAMERA_POSITION_WORLD.y - water_height) / thickness;
	float fall = -ray.y / thickness;
	fall = abs(fall) < 1e-5 ? 1e-5 : fall;
	float at_top = -eye_height / fall;
	float at_water = (1.0 - eye_height) / fall;
	float from = max(min(at_top, at_water), 0.0);
	float to = min(max(at_top, at_water), scene_distance);
	float path = max(to - from, 0.0);

	// Density falls to zero at the top as the square of this height.
	float near_end = clamp(eye_height + fall * from, 0.0, 1.0);
	float far_end = clamp(eye_height + fall * to, 0.0, 1.0);
	float average = (near_end * near_end + near_end * far_end + far_end * far_end) / 3.0;

	float patches = 0.0;
	for (int i = 0; i < SAMPLES; i++) {
		vec3 point = CAMERA_POSITION_WORLD + ray * mix(from, to, (float(i) + 0.5) / float(SAMPLES));
		patches += texture(noise_texture, point.xz / patch_size + drift * TIME).r;
	}
	patches = smoothstep(0.25, 0.75, patches / float(SAMPLES)) * 2.0;

	float amount = 1.0 - exp(-path * average * density * mix(1.0, patches, patchiness));
	ALBEDO = light;
	ALPHA = amount * exp(-from * haze_density);
	PREMUL_ALPHA_FACTOR = ALPHA;
}
