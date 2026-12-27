shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled, specular_schlick_ggx, diffuse_lambert_wrap;
// Water that falls out of a pipe or over an edge. v runs down in metres.

uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
uniform float speed = 4.5;
uniform vec3 tone : source_color = vec3(0.62, 0.62, 0.55);
uniform float thickness : hint_range(0.0, 2.0) = 0.8;

void fragment() {
	float down = UV.y;
	float run = down * 0.16 - TIME * speed * 0.16;
	float threads = texture(noise_map, vec2(UV.x * 1.6, run * 0.35)).r * 0.6 + texture(noise_map, vec2(UV.x * 5.3, run)).g * 0.4;
	float side = smoothstep(0.0, 0.2, COLOR.a) * smoothstep(1.0, 0.8, COLOR.a);
	float torn = smoothstep(0.32 + 0.1 * clamp(down * 0.12, 0.0, 1.5), 0.62, threads);
	ALPHA = clamp((torn * 0.9 + 0.12) * side * thickness, 0.0, 0.92);
	ALBEDO = tone;
	ROUGHNESS = 0.25;
	SPECULAR = 0.6;
	NORMAL = normalize(NORMAL + vec3((threads - 0.5) * 1.2, (threads - 0.5) * 0.5, 0.0));
	BACKLIGHT = vec3(0.4, 0.38, 0.32);
}
