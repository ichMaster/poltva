shader_type spatial;
render_mode diffuse_burley;
// The clothes, the boots and the belt of Myroslava. A colour in the mesh is the root of twice the light that comes back, and its
// alpha says how much light reaches the place. UV: metres on the cloth. UV2.x: 0.5 on a seam, and 1 for each 5 cm
// away from it on both sides. UV2.y: metres along the seam.

#include "res://teaser/people/figure_common.gdshaderinc"

uniform float base_roughness : hint_range(0.0, 1.0) = 0.85;
uniform float shine : hint_range(0.0, 1.0) = 0.3;
uniform float metal : hint_range(0.0, 1.0) = 0.0;
// Slanted lines of a twill, metres from one to the next.
uniform float twill_m = 0.0017;
uniform float twill_strength : hint_range(0.0, 1.0) = 0.0;
uniform float crease_strength : hint_range(0.0, 4.0) = 0.8;
uniform float stain_strength : hint_range(0.0, 1.0) = 0.5;
uniform float stitch_strength : hint_range(0.0, 1.0) = 0.0;
uniform vec3 stitch_color : source_color = vec3(0.42, 0.36, 0.22);
uniform float fuzz : hint_range(0.0, 2.0) = 0.4;
// How far the cloth moves in and out while she runs, in metres.
uniform float flutter_m = 0.0;

varying vec3 tone;
varying float open_to_light;
varying float wetness;

void vertex() {
	tone = COLOR.rgb * COLOR.rgb * 0.5;
	open_to_light = COLOR.a;
	wetness = max(smoothstep(0.30, 0.02, VERTEX.y) * 0.8, state.y * smoothstep(state.z + 0.12, state.z - 0.12, VERTEX.y));
	vec3 at = VERTEX;
	float moves = sin(at.y * 41.0 + TIME * 19.0 + at.x * 13.0) * sin(at.x * 33.0 - TIME * 14.0 + at.z * 27.0) + 0.5 * sin(at.y * 83.0 - TIME * 31.0 + at.z * 40.0);
	VERTEX += NORMAL * moves * flutter_m * state.x;
}

void fragment() {
	vec4 wide = texture(cloth_texture, UV * 2.1);
	vec4 fine = texture(cloth_texture, UV * 8.5 + 0.37);
	vec4 thread = texture(cloth_texture, UV * 30.0);
	float across = (UV2.x - 0.5) * 0.05;
	float seam = abs(across);
	// Where the nearest seam changes, the number jumps: there is no seam then.
	float rate = length(vec2(dFdx(across), dFdy(across))) / max(length(dFdx(VERTEX)) + length(dFdy(VERTEX)), 0.000001);
	seam = mix(seam, 0.025, smoothstep(1.4, 2.2, rate));
	vec3 color = tone;
	color *= 1.0 - stain_strength * smoothstep(0.42, 0.90, wide.b);
	color *= 1.0 + (fine.b - 0.5) * 0.45 + (thread.b - 0.5) * 0.35;
	vec2 slope = ((wide.rg - 0.5) * 0.7 + (fine.rg - 0.5) * 0.45 + (thread.rg - 0.5) * 0.22) * crease_strength;
	// The threads.
	float line = (UV.x + UV.y * 1.7) / twill_m;
	// Not where the pattern is drawn wide, as on the top of a sleeve.
	float per_twill = length(vec2(dFdx(line), dFdy(line))) / max(length(dFdx(VERTEX)) + length(dFdy(VERTEX)), 0.000001) * twill_m;
	float seen = twill_strength * smoothstep(0.55, 0.20, fwidth(line)) * smoothstep(0.55, 1.0, per_twill);
	color *= 1.0 + 0.30 * seen * sin(line * TAU);
	slope += vec2(1.0, 1.7) * 0.10 * seen * cos(line * TAU);
	// Two rows of stitches run along each seam, and the edge of the cloth is rubbed.
	float width = max(fwidth(seam), 0.0005);
	float row = smoothstep(width + 0.0004, width * 0.4, abs(seam - 0.0034)) * smoothstep(0.004, 0.0012, fwidth(UV2.y));
	float dash = smoothstep(0.12, 0.24, abs(fract(UV2.y / 0.0046) - 0.5));
	float rubbed = smoothstep(0.0100, 0.0010, seam) * smoothstep(0.35, 0.75, fine.b + 0.25 * thread.b) * step(0.001, stitch_strength);
	color *= 1.0 + 0.70 * rubbed;
	color = mix(color, stitch_color, row * dash * stitch_strength);
	color *= 1.0 - 0.55 * stitch_strength * smoothstep(0.0016, 0.0004, seam);
	float wet = smoothstep(0.25, 0.65, wetness + (wide.b - 0.5) * 0.5);
	color *= 1.0 - 0.42 * wet;
	NORMAL = with_relief(normalize(NORMAL), VERTEX, UV, slope);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = color * (1.0 + fuzz * rim * (1.0 - wet)) * mix(0.55, 1.0, open_to_light);
	ROUGHNESS = clamp(base_roughness + (fine.b - 0.5) * 0.22 - 0.45 * wet * base_roughness, 0.05, 1.0);
	METALLIC = metal;
	SPECULAR = shine;
	AO = open_to_light;
	AO_LIGHT_AFFECT = 0.35;
}
