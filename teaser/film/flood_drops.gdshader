shader_type spatial;
render_mode cull_disabled, depth_draw_never, diffuse_lambert_wrap, specular_disabled;
// The drops that fly off the flood. Each is a small soft streak along its way through the picture.

uniform float beyond_s = 0.0;
uniform float time_s = 0.0;
uniform vec3 drop_color : source_color = vec3(0.78, 0.75, 0.70);
uniform float drop_size = 0.028;
uniform float streak_s = 0.012;
uniform float opacity = 0.55;

varying float dim;

void vertex() {
	vec3 velocity = INSTANCE_CUSTOM.xyz;
	float lot = INSTANCE_CUSTOM.w;
	vec3 at = MODEL_MATRIX[3].xyz + velocity * beyond_s;
	vec3 view_at = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	vec3 view_move = mat3(VIEW_MATRIX) * velocity;
	// Few large drops, many small ones.
	float size = drop_size * (0.35 + 1.9 * lot * lot * lot);
	vec2 along = view_move.xy * streak_s;
	float length_m = length(along);
	vec2 axis = length_m > 0.0005 ? along / length_m : vec2(0.0, 1.0);
	vec2 across = vec2(-axis.y, axis.x);
	vec2 corner = VERTEX.xy;
	view_at.xy += across * corner.x * size + axis * corner.y * (size + length_m);
	dim = size / (size + length_m) * 0.7 + 0.3;
	VERTEX = view_at;
	NORMAL = vec3(0.0, 0.3, 1.0);
	POSITION = PROJECTION_MATRIX * vec4(view_at, 1.0);
}

void fragment() {
	vec2 from = UV * 2.0 - 1.0;
	float soft = clamp(1.0 - dot(from, from), 0.0, 1.0);
	ALBEDO = drop_color;
	ROUGHNESS = 1.0;
	NORMAL = normalize(vec3(from * 0.7, 1.0));
	BACKLIGHT = drop_color * 0.5;
	// Before the lens a drop is a blur.
	ALPHA = soft * soft * dim * opacity * smoothstep(0.25, 1.2, -VERTEX.z);
}
