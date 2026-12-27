shader_type canvas_item;
render_mode unshaded;
// The iron letters of the title in the light of a lamp that hangs beside them. The two pictures come from
// tools/blender/teaser/title_letters.py.

uniform sampler2D relief : filter_linear_mipmap;
// Where the lamp hangs, in widths of the picture from its middle, and how far before the letters.
uniform vec3 lamp = vec3(0.75, -0.25, 0.35);
uniform vec3 lamp_color : source_color = vec3(1.0, 0.82, 0.58);
uniform float lamp_light = 1.0;
uniform vec3 dark_color : source_color = vec3(0.45, 0.55, 0.60);
uniform float dark_light = 0.22;
uniform float slope = 1.5;
uniform float shadow = 0.8;
uniform float shown : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec4 iron = texture(TEXTURE, UV);
	// Old rust is brown, not orange.
	iron.rgb = mix(vec3(dot(iron.rgb, vec3(0.25, 0.65, 0.1))), iron.rgb, 0.88);
	vec4 form = texture(relief, UV);
	vec3 normal = normalize(vec3(-(form.rg * 2.0 - 1.0) * slope, 1.0));
	vec2 shape = vec2(1.0, TEXTURE_PIXEL_SIZE.x / TEXTURE_PIXEL_SIZE.y);
	vec3 to_lamp = lamp - vec3((UV - 0.5) * shape, 0.0);
	float near = 1.0 / (1.0 + 2.2 * dot(to_lamp, to_lamp));
	to_lamp = normalize(to_lamp);
	float falls = max(dot(normal, to_lamp), 0.0);
	float shines = pow(max(dot(normal, normalize(to_lamp + vec3(0.0, 0.0, 1.0))), 0.0), 28.0) * form.b;
	vec3 color = iron.rgb * (lamp_color * falls * near * 4.0 * lamp_light + dark_color * dark_light);
	color += lamp_color * shines * near * 0.8 * lamp_light;
	float behind = form.a * shadow * (1.0 - iron.a);
	float seen = iron.a + behind;
	COLOR = vec4(color * iron.a / max(seen, 0.001), seen * shown);
}
