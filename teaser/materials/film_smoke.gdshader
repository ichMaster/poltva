shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled, ambient_light_disabled, specular_disabled;
// Smoke, steam or mist on an upright card that turns to the camera. The lamps shine into it from all sides.

uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
uniform sampler2D depth_map : hint_depth_texture, filter_nearest, repeat_disable;
uniform vec3 tone : source_color = vec3(0.6, 0.57, 0.52);
uniform vec3 own_light : source_color = vec3(0.0);
instance uniform float thickness : hint_range(0.0, 2.0) = 0.5;
instance uniform float rise = 0.12;
// Width of the plume at its foot as a share of its width at the top. 1 fills the whole card.
instance uniform float foot : hint_range(0.0, 1.0) = 0.15;
instance uniform float shift = 0.0;
instance uniform float lean = 0.0;

void vertex() {
	vec3 to_eye = CAMERA_POSITION_WORLD - NODE_POSITION_WORLD;
	vec3 z = normalize(vec3(to_eye.x, 0.0, to_eye.z));
	vec3 x = vec3(z.z, 0.0, -z.x);
	float w = length(MODEL_MATRIX[0].xyz);
	float h = length(MODEL_MATRIX[1].xyz);
	MODELVIEW_MATRIX = VIEW_MATRIX * mat4(vec4(x * w, 0.0), vec4(0.0, h, 0.0, 0.0), vec4(z, 0.0), MODEL_MATRIX[3]);
}

void fragment() {
	float up = 1.0 - UV.y;
	float t = TIME * rise + shift * 7.0;
	float middle = 0.5 + lean * up * up + (texture(noise_map, vec2(up * 0.5 - t * 0.8, shift)).r - 0.5) * 0.5 * up * (1.0 - foot);
	float half_width = mix(foot, 1.0, pow(up, 0.7)) * 0.5;
	float across = (UV.x - middle) / max(half_width, 0.01);
	vec2 q = vec2(across * mix(0.12, 0.3, up), up * 0.55 - t) + shift;
	float puff = texture(noise_map, q).r * 0.6 + texture(noise_map, q * 2.3 + vec2(0.3, -t * 0.7)).g * 0.4;
	float body = smoothstep(1.0, 0.1, abs(across) + (0.5 - puff) * 1.4);
	float ends = smoothstep(0.0, mix(0.03, 0.4, foot), up) * smoothstep(1.0, 0.45, up);
	float edge = smoothstep(0.0, 0.08, UV.x) * smoothstep(1.0, 0.92, UV.x);
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, textureLod(depth_map, SCREEN_UV, 0.0).r, 1.0);
	float soft = clamp((VERTEX.z - behind.z / behind.w) * 1.5, 0.0, 1.0);
	ALPHA = clamp(body * ends * edge * thickness * smoothstep(0.2, 0.75, puff) * soft * smoothstep(1.0, 6.0, -VERTEX.z), 0.0, 1.0);
	ALBEDO = tone;
	EMISSION = own_light;
}

void light() {
	DIFFUSE_LIGHT += LIGHT_COLOR * ATTENUATION * 0.35;
}
