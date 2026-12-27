shader_type spatial;
render_mode cull_disabled, depth_draw_never, diffuse_lambert_wrap;
// Dusty window glass through which one sees the room behind it.

uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
uniform vec3 dust : source_color = vec3(0.5, 0.42, 0.3);
uniform float dirt : hint_range(0.0, 1.0) = 0.35;

void fragment() {
	vec4 broad = texture(noise_map, UV * 0.7);
	vec4 fine = texture(noise_map, UV * 3.1);
	float d = clamp(broad.r * 1.3 - 0.35 + (fine.g - 0.5) * 0.4, 0.0, 1.0) * dirt;
	ALBEDO = dust;
	ROUGHNESS = 0.12 + d;
	SPECULAR = 0.7;
	ALPHA = 0.06 + d;
}
