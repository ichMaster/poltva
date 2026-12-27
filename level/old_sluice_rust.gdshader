shader_type spatial;
render_mode diffuse_lambert, cull_disabled, shadows_disabled;
// Rust that comes off the old leaf and falls down before it. Each grain is a small opaque square
// that begins again and again at its place on the leaf.
// INSTANCE_CUSTOM: x when it begins, 0 to 1, y and z how fast it leaves the leaf and goes along it in
// metres per second, w how strongly the leaf has to shake before it falls at all, 0 to 1.
// The colour of the instance: red where the grain falls on the balcony and ends there.

uniform vec3 rust_color : source_color = vec3(0.42, 0.2, 0.09);
// Seconds that have passed, how strongly the leaf shakes, 0 to 1, and the height of the floor or of
// the water in the world. OldSluice sets them.
uniform float passed_s = 0.0;
uniform float strength : hint_range(0.0, 1.0) = 0.0;
uniform float ends_y = 0.0;
// The floor of the balcony, on which the wheel stands.
uniform float balcony_y = 0.0;
uniform float gravity = 9.8;
uniform float falls_again_s = 1.7;

void vertex() {
	float age_s = fract(passed_s / falls_again_s + INSTANCE_CUSTOM.x) * falls_again_s;
	vec3 from = MODEL_MATRIX[3].xyz;
	vec3 aside = normalize(MODEL_MATRIX[0].xyz) * INSTANCE_CUSTOM.y + normalize(MODEL_MATRIX[2].xyz) * INSTANCE_CUSTOM.z;
	// The air slows such small grains.
	vec3 middle = from + aside * age_s - vec3(0.0, 0.5 * gravity * age_s * age_s * 0.55, 0.0);
	float size = length(MODEL_MATRIX[0].xyz) * step(INSTANCE_CUSTOM.w, strength) * step(mix(ends_y, balcony_y, COLOR.r), middle.y);
	vec3 place = middle + (INV_VIEW_MATRIX[0].xyz * VERTEX.x + INV_VIEW_MATRIX[1].xyz * VERTEX.y) * size;
	VERTEX = (inverse(MODEL_MATRIX) * vec4(place, 1.0)).xyz;
	NORMAL = normalize(inverse(mat3(MODEL_MATRIX)) * INV_VIEW_MATRIX[2].xyz);
}

void fragment() {
	ALBEDO = rust_color;
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
}
