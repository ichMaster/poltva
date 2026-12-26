shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled;
// Fine spray that hangs where the jet comes down: a few soft patches that rise, grow and fade.
// INSTANCE_CUSTOM: x when it starts, 0 to 1, y how fast it goes, z how strong it is.

uniform vec3 mist_color : source_color = vec3(0.2, 0.2, 0.165);
uniform float strength : hint_range(0.0, 1.0) = 0.15;
uniform float rises_m = 0.7;
// Seconds that the water has run. Dam sets it.
uniform float passed_s = 0.0;

varying float seen;

void vertex() {
	float age = fract(passed_s * INSTANCE_CUSTOM.y + INSTANCE_CUSTOM.x);
	seen = sin(age * PI) * INSTANCE_CUSTOM.z;
	float size = length(MODEL_MATRIX[0].xyz) * (0.7 + 0.6 * age);
	vec3 middle = MODEL_MATRIX[3].xyz + vec3(0.0, age * rises_m, 0.0);
	vec3 place = middle + (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y) * size;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(place, 1.0)).xyz;
}

void fragment() {
	float soft = max(1.0 - length(UV - 0.5) * 2.0, 0.0);
	ALBEDO = mist_color;
	ALPHA = smoothstep(0.0, 1.0, soft) * soft * seen * strength;
}
