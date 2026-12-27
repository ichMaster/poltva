shader_type spatial;
render_mode diffuse_burley;
// Knitted wool. UV counts stitches: around, and along. UV2.x: 1 where the wool is ribbed, UV2.y: 1 where it was darned.
// A colour in the mesh is the root of twice the light that comes back, and its alpha says how much light reaches the place.

#include "res://teaser/people/figure_common.gdshaderinc"

uniform float relief_m = 0.0013;
uniform vec2 stitch_m = vec2(0.0042, 0.0034);
uniform float fuzz : hint_range(0.0, 4.0) = 1.6;

varying vec3 tone;
varying float open_to_light;

void vertex() {
	tone = COLOR.rgb * COLOR.rgb * 0.5;
	open_to_light = COLOR.a;
}

// Rows of loops: each is a V of two strands.
float loops(vec2 at) {
	float column = abs(fract(at.x) - 0.5) * 2.0;
	float strand = 0.5 + 0.5 * cos(TAU * (at.y - 0.62 * column));
	return pow(strand, 0.8) * (0.22 + 0.78 * pow(max(sin(PI * clamp(column * 0.92 + 0.04, 0.0, 1.0)), 0.0), 0.6));
}

float height(vec2 at, float ribs, float darned) {
	float knit = loops(at);
	float rib = smoothstep(-0.5, 0.5, sin(at.x * PI));
	float weave = 0.5 + 0.5 * sin(at.x * TAU * 1.5) * sin(at.y * TAU * 1.5);
	return mix(mix(knit, knit * (0.35 + 0.65 * rib) + 0.55 * rib - 0.25, ribs), weave, darned);
}

void fragment() {
	// Hand-spun wool is uneven.
	vec4 uneven = texture(cloth_texture, UV * 0.021);
	vec4 hairs = texture(cloth_texture, UV * 0.11);
	vec2 at = UV + (uneven.rg - 0.5) * 0.55;
	float seen = smoothstep(0.75, 0.25, max(fwidth(UV.x), fwidth(UV.y)));
	float here = height(at, UV2.x, UV2.y);
	const float STEP = 0.05;
	vec2 rise = vec2(height(at + vec2(STEP, 0.0), UV2.x, UV2.y) - here, height(at + vec2(0.0, STEP), UV2.x, UV2.y) - here) / STEP;
	rise = clamp(rise, -4.0, 4.0) * seen;
	NORMAL = with_relief(normalize(NORMAL), VERTEX, UV * stitch_m, (rise * relief_m / stitch_m) + (hairs.rg - 0.5) * 0.5);
	float shown = mix(0.55, here, seen);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.5);
	ALBEDO = tone * (0.30 + 1.05 * shown) * (0.75 + 0.5 * hairs.b) * (1.0 + fuzz * rim) * mix(0.5, 1.0, open_to_light);
	ROUGHNESS = 0.95;
	SPECULAR = 0.2;
	AO = open_to_light * mix(0.6, 1.0, smoothstep(0.0, 0.5, shown));
	AO_LIGHT_AFFECT = 0.45;
}
