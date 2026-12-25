// Blocks of the grey box: one colour with a line at every metre, so that sizes can be judged.
shader_type spatial;
render_mode specular_disabled;

uniform vec3 color : source_color = vec3(0.4);
uniform float line_width = 0.012;
uniform float line_strength : hint_range(0.0, 1.0) = 0.35;

varying vec3 world_position;
varying vec3 world_normal;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = (MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

float lines(vec2 place) {
	vec2 away = abs(fract(place - 0.5) - 0.5);
	vec2 blur = fwidth(place) + 0.0001;
	vec2 near = 1.0 - smoothstep(vec2(line_width), vec2(line_width) + blur, away);
	// Far away the lines would only flicker.
	return max(near.x, near.y) * (1.0 - smoothstep(0.15, 0.5, max(blur.x, blur.y)));
}

void fragment() {
	vec3 side = abs(normalize(world_normal));
	vec2 place = world_position.xz;
	if (side.x > side.y && side.x > side.z) {
		place = world_position.zy;
	} else if (side.z > side.y) {
		place = world_position.xy;
	}
	ALBEDO = color * (1.0 - line_strength * lines(place));
	ROUGHNESS = 1.0;
}
