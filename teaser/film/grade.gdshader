shader_type canvas_item;
render_mode unshaded, blend_disabled;
// The look of the film over every picture: cool shadows and warm lights, darker corners, grain that is
// new in every picture, and black bars.

uniform sampler2D screen : hint_screen_texture, filter_nearest;
uniform float picture = 0.0;
uniform float darkness : hint_range(0.0, 1.0) = 0.0;
uniform float grain : hint_range(0.0, 0.2) = 0.045;
uniform float vignette : hint_range(0.0, 1.0) = 0.35;
// Width to height of the picture between the bars.
uniform float shape = 2.39;

float chance(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

void fragment() {
	vec2 size = 1.0 / SCREEN_PIXEL_SIZE;
	// The pictures before this one hold linear light. What comes out is what a screen gets.
	vec3 color = clamp(texture(screen, SCREEN_UV).rgb, 0.0, 1.0);
	color = mix(color * 12.92, 1.055 * pow(color, vec3(1.0 / 2.4)) - 0.055, step(vec3(0.0031308), color));
	float light = dot(color, vec3(0.2126, 0.7152, 0.0722));
	color = mix(color, color * vec3(0.93, 1.0, 1.05), (1.0 - smoothstep(0.0, 0.35, light)) * 0.8);
	color = mix(color, color * vec3(1.04, 1.0, 0.94), smoothstep(0.35, 0.9, light));
	// Lantern light on brick turns olive under the curve of the sets. This leads it back to amber.
	float warm = clamp((color.r - color.b) / max(color.r, 0.02), 0.0, 1.0);
	color.g *= 1.0 - 0.13 * warm * smoothstep(0.08, 0.30, light) * (1.0 - 0.6 * smoothstep(0.45, 0.95, light));
	color = mix(vec3(light), color, 0.92);
	vec2 from = (SCREEN_UV - 0.5) * vec2(1.0, 0.72);
	color *= 1.0 - vignette * smoothstep(0.25, 0.75, length(from) * 1.35);
	// Grain of about one and a half pixels of a picture 1080 high, or wide if it is upright, strongest in the middle tones.
	vec2 at = SCREEN_UV * size * (1080.0 / min(size.x, size.y)) / 1.5;
	float n = chance(floor(at) + picture * vec2(17.0, 31.0)) + chance(floor(at + 0.5) + picture * vec2(41.0, 11.0) + 71.0) - 1.0;
	color += n * grain * (0.25 + 0.75 * smoothstep(0.0, 0.3, light)) * (1.0 - 0.6 * light);
	color *= 1.0 - darkness;
	float half_height = 0.5 * (size.x / size.y) / shape;
	color *= step(abs(SCREEN_UV.y - 0.5), half_height);
	COLOR = vec4(color, 1.0);
}
