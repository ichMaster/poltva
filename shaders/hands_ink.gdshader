shader_type canvas_item;
// What is drawn on the map: a soft pencil and crayons that take on the grain of the paper, rubbed off where
// it was folded. Like the paper it is drawn once for each map.

uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
uniform sampler2D relief_map : filter_linear_mipmap, repeat_enable;
uniform vec2 sheet = vec2(1180.0, 720.0);
/** How much of a line the grain takes away. */
uniform float grain : hint_range(0.0, 1.0) = 0.42;
uniform float rubbed_off : hint_range(0.0, 1.0) = 0.45;

varying vec2 at;

void vertex() {
	at = VERTEX;
}

void fragment() {
	float rough = texture(relief_map, at / 34.0).b * 0.6 + texture(noise_map, at / 46.0).a * 0.4;
	float pressed = 0.75 + 0.5 * texture(noise_map, at / 210.0).r;
	float left = 1.0 - grain * smoothstep(0.62, 0.30, rough * pressed);
	vec3 folds = abs(vec3(at.x - sheet.x / 3.0, at.x - sheet.x * 2.0 / 3.0, at.y - sheet.y * 0.5));
	float fold = min(min(folds.x, folds.y), folds.z);
	left *= 1.0 - rubbed_off * smoothstep(5.0, 1.0, fold);
	COLOR.a *= left;
}
