shader_type spatial;
render_mode unshaded, blend_premul_alpha, cull_disabled, skip_vertex_transform, depth_draw_never, shadows_disabled, fog_disabled;
// One puff of steam. It widens and thins out with age, which comes in INSTANCE_CUSTOM.y, and
// fades where it meets a surface and close to the eye. Blended premultiplied like the mist.

uniform sampler2D depth_texture : hint_depth_texture, repeat_disable, filter_nearest;
uniform sampler2D noise_texture : repeat_enable, filter_linear_mipmap;
uniform vec3 light = vec3(0.02);
uniform float brightness = 5.0;
uniform float opacity : hint_range(0.0, 1.0) = 0.5;
uniform float young_size = 0.55;
uniform float old_size = 1.7;
uniform float haze_density = 0.01;

varying flat float age;
varying flat vec2 seed;

void vertex() {
	age = clamp(INSTANCE_CUSTOM.y, 0.0, 1.0);
	seed = fract(vec2(0.618, 0.367) * float(INSTANCE_ID));
	float turn = (seed.x - 0.5) * (2.0 + 2.5 * age);
	mat2 rotation = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn)));
	vec4 center = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	VERTEX = center.xyz + vec3(rotation * VERTEX.xy * mix(young_size, old_size, sqrt(age)), 0.0);
}

void fragment() {
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, textureLod(depth_texture, SCREEN_UV, 0.0).r, 1.0);
	float gap = VERTEX.z - behind.z / behind.w;
	float disc = smoothstep(1.0, 0.1, length(UV * 2.0 - 1.0));
	float wisps = smoothstep(0.22, 0.7, texture(noise_texture, UV * 0.45 + seed + vec2(0.0, 0.05 * age)).r);
	float life = smoothstep(0.0, 0.12, age) * pow(1.0 - age, 1.5);
	ALBEDO = light * brightness;
	ALPHA = opacity * disc * wisps * life * smoothstep(0.0, 0.5, gap) * smoothstep(0.3, 1.5, -VERTEX.z) * exp(VERTEX.z * haze_density);
	PREMUL_ALPHA_FACTOR = ALPHA;
}
