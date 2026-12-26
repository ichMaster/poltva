shader_type spatial;
render_mode skip_vertex_transform, blend_mix, depth_draw_never, shadows_disabled;
// The rings that whiskers and the head of a feeler leave on the water. FeelerBody writes a ring
// only when it begins, and here it grows and fades.

const int RINGS = 12;

group_uniforms driven_by_the_script;
/** x and z in the world, the second at which the ring began, and how far it goes, in metres. */
uniform vec4 rings[RINGS];
uniform float now = 0.0;
uniform float water_height = 0.0;

group_uniforms look;
uniform float lasts_s = 2.2;
uniform vec3 crest_color : source_color = vec3(0.5, 0.56, 0.48);
uniform float strength : hint_range(0.0, 1.0) = 0.22;

varying flat float age;
varying flat float ring_number;

void vertex() {
	vec4 ring = rings[int(UV2.x + 0.5)];
	ring_number = UV2.x;
	age = (now - ring.z) / lasts_s;
	bool lives = age >= 0.0 && age < 1.0 && ring.w > 0.0;
	vec2 place = ring.xy + (lives ? VERTEX.xz * ring.w : vec2(0.0));
	VERTEX = (VIEW_MATRIX * vec4(place.x, water_height + 0.008, place.y, 1.0)).xyz;
	NORMAL = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
}

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float far = length(at);
	float front = 0.12 + 0.86 * sqrt(age);
	float from_front = far - front;
	// Two waves behind the front.
	float wave = sin(from_front * 38.0) * smoothstep(0.02, -0.02, from_front) * smoothstep(-0.34, -0.05, from_front);
	vec2 outward = at / max(far, 0.001);
	NORMAL = normalize((VIEW_MATRIX * vec4(outward.x * wave * 0.55, 1.0, outward.y * wave * 0.55, 0.0)).xyz);
	ALBEDO = crest_color;
	ROUGHNESS = 0.18;
	SPECULAR = 0.6;
	// The current and the other waves break it up.
	float broken = 0.55 + 0.45 * sin(atan(at.y, at.x) * 3.0 + ring_number * 2.1) * sin(atan(at.y, at.x) * 5.0 - age * 4.0);
	ALPHA = abs(wave) * broken * strength * (1.0 - age) * smoothstep(0.0, 0.06, age);
}
