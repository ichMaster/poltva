shader_type spatial;
render_mode diffuse_lambert, cull_disabled, shadows_disabled;
// Drops that the falling jet throws up. Each is a small opaque sliver on a curve of its own, worked
// out here, so nothing has to be moved by a script.
// INSTANCE_CUSTOM: speed along x, y and z in metres per second, and when it starts, 0 to 1.

uniform vec3 drop_color : source_color = vec3(0.5, 0.52, 0.47);
// Seconds that the water has run. Dam sets it.
uniform float passed_s = 0.0;
uniform float gravity = 9.8;

void vertex() {
	vec3 speed = INSTANCE_CUSTOM.xyz;
	// From the surface up and back to it.
	float lasts_s = max(2.0 * speed.y / gravity, 0.05);
	float age_s = fract(passed_s / lasts_s + INSTANCE_CUSTOM.w) * lasts_s;
	vec3 now = speed - vec3(0.0, gravity * age_s, 0.0);
	vec3 along = normalize(now);
	vec3 middle = MODEL_MATRIX[3].xyz + speed * age_s - vec3(0.0, 0.5 * gravity * age_s * age_s, 0.0);
	// The sliver lies along its way and faces the camera.
	vec3 view = normalize(CAMERA_POSITION_WORLD - middle);
	vec3 across = normalize(cross(along, view));
	float size = length(MODEL_MATRIX[0].xyz);
	float length_m = size * (1.0 + 0.55 * length(now));
	vec3 place = middle + across * VERTEX.x * size + along * VERTEX.y * length_m;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(place, 1.0)).xyz;
	NORMAL = normalize(inverse(mat3(MODEL_MATRIX)) * normalize(view + vec3(0.0, 0.6, 0.0)));
}

void fragment() {
	// A drop, not a tile.
	if (length((UV - 0.5) * vec2(2.0, 2.0)) > 1.0) {
		discard;
	}
	ALBEDO = drop_color;
	ROUGHNESS = 0.4;
	BACKLIGHT = drop_color * 0.5;
}
