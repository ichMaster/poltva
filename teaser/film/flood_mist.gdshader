shader_type spatial;
render_mode cull_disabled, depth_draw_never, diffuse_lambert_wrap, specular_disabled;
// The finest drops over the flood: soft clouds that grow and fade, lit by the lanterns. The small ones are
// the torn white edge of the water and are drawn out along their way, the large ones are mist.

#include "res://teaser/film/flood_noise.gdshaderinc"

uniform sampler2D depth_map : hint_depth_texture, filter_nearest;
uniform float beyond_s = 0.0;
uniform float time_s = 0.0;
// A little cold: all lamps are yellow, and it should look white.
uniform vec3 mist_color : source_color = vec3(0.68, 0.67, 0.65);
// Of the large clouds.
uniform float opacity = 0.16;
// Of the small ones.
uniform float spray = 0.5;
uniform vec2 size_m = vec2(0.5, 1.9);
uniform float streak_s = 0.03;

varying float age;
varying flat float lot;
varying flat float strong;
varying float soft_m;

void vertex() {
	vec3 velocity = MODEL_MATRIX[0].xyz;
	lot = INSTANCE_CUSTOM.y;
	float large = INSTANCE_CUSTOM.z;
	age = min(INSTANCE_CUSTOM.x + beyond_s / max(INSTANCE_CUSTOM.w, 0.1), 1.0);
	strong = mix(spray, opacity, step(0.9, large));
	vec4 at = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz + velocity * beyond_s, 1.0);
	float size = mix(size_m.x, size_m.y, sqrt(age)) * (0.6 + 0.8 * lot) * large;
	soft_m = 0.5 * large;
	vec2 along = (mat3(VIEW_MATRIX) * velocity).xy * streak_s;
	float length_m = length(along);
	float turn = lot * 40.0 + age * (lot - 0.5) * 2.0;
	vec2 axis = length_m > 0.02 ? along / length_m : vec2(cos(turn), sin(turn));
	at.xy += vec2(-axis.y, axis.x) * VERTEX.x * size + axis * VERTEX.y * (size + length_m);
	VERTEX = at.xyz;
	NORMAL = vec3(0.0, 0.2, 1.0);
	POSITION = PROJECTION_MATRIX * at;
}

void fragment() {
	vec2 from = UV * 2.0 - 1.0;
	float round_part = clamp(1.0 - dot(from, from), 0.0, 1.0);
	float n = fbm(vec3(from * 1.6, lot * 60.0 + age * 0.7));
	float cloud = round_part * round_part * smoothstep(0.25, 0.75, n + round_part * 0.25);
	vec4 behind = INV_PROJECTION_MATRIX * vec4(SCREEN_UV * 2.0 - 1.0, texture(depth_map, SCREEN_UV).r, 1.0);
	float gap = VERTEX.z - behind.z / behind.w;
	ALBEDO = mist_color;
	ROUGHNESS = 1.0;
	NORMAL = normalize(vec3(from * 0.6, 1.0));
	BACKLIGHT = mist_color * 0.7;
	ALPHA = cloud * strong * smoothstep(0.0, 0.08, age) * (1.0 - age) * smoothstep(0.0, soft_m, gap) * smoothstep(0.5, 3.0, -VERTEX.z);
}
