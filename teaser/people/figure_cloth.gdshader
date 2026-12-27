shader_type spatial;
render_mode diffuse_burley, cull_disabled;
// Cloth and leather. The alpha of a colour in the mesh: 1 is plain cloth, below DYED_BELOW it has the second colour
// of the person.

#include "res://teaser/people/figure_common.gdshaderinc"

uniform vec3 base_color : source_color = vec3(0.3, 0.27, 0.23);
// Colours in the mesh end at 1. A material that needs lighter ones multiplies them.
uniform float headroom = 1.0;
// How much of the colour comes from the person instead of the material.
uniform float person_tint : hint_range(0.0, 1.0) = 0.0;
uniform float cloth_roughness : hint_range(0.0, 1.0) = 0.9;
uniform float stain_strength : hint_range(0.0, 1.0) = 0.5;
uniform float weave_strength : hint_range(0.0, 1.0) = 0.5;
uniform float crease_strength : hint_range(0.0, 4.0) = 1.0;
// Fine hairs of wool catch the light at the outline.
uniform float fuzz : hint_range(0.0, 1.0) = 0.25;

// Knitted wool: how deep the loops are, 0 for woven cloth.
uniform float knit_strength : hint_range(0.0, 1.0) = 0.0;
// Quilted cloth: the way from one seam to the next around the body, in metres, 0 for none.
uniform float quilt_m = 0.0;
uniform float shine : hint_range(0.0, 1.0) = 0.35;

const float DYED_BELOW = 0.985;
// Madder, ochre, moss green, grey blue, undyed wool and walnut.
const vec3 DYES[6] = {
	vec3(0.155, 0.046, 0.034), vec3(0.230, 0.128, 0.040), vec3(0.075, 0.098, 0.044),
	vec3(0.058, 0.080, 0.118), vec3(0.330, 0.285, 0.205), vec3(0.098, 0.058, 0.036)
};

varying vec3 tone;
varying float wetness;

const vec2 STITCH = vec2(0.0056, 0.0044);

// Rows of loops: each is a V of two strands.
float loops(vec2 at) {
	float column = abs(fract(at.x) - 0.5) * 2.0;
	float strand = 0.5 + 0.5 * cos(TAU * (at.y - 0.62 * column));
	return (0.30 + 0.70 * pow(strand, 0.7)) * pow(max(sin(PI * clamp(column * 0.92 + 0.04, 0.0, 1.0)), 0.0), 0.75);
}

void vertex() {
	vec3 color = mix(base_color, person.rgb, person_tint);
	if (person_tint < 1.0 && COLOR.a < DYED_BELOW) {
		color = DYES[int(chance(53.0) * 6.0)];
	}
	// Every person's things differ a little in brightness and warmth.
	color *= mix(vec3(0.72, 0.70, 0.70), vec3(1.20, 1.15, 1.06), chance(7.31));
	tone = color * COLOR.rgb * headroom;
	// Loose cloth lags behind its owner and flutters. UV2.x says how loose it is.
	float loose = UV2.x;
	vec3 at = VERTEX;
	float moves = sin(at.y * 23.0 + TIME * 15.0 + at.x * 11.0) * sin(at.x * 19.0 - TIME * 11.0 + at.z * 15.0) + 0.5 * sin(at.y * 47.0 - TIME * 25.0 + at.z * 31.0);
	// The air presses it on the body in front and draws it off behind, and it does not go into the body.
	float free = smoothstep(-0.6, 0.4, dot(NORMAL, sway) / max(length(sway), 0.0001));
	VERTEX += loose * (sway * 0.55 * mix(0.12, 1.0, free) + NORMAL * max(moves, -0.2) * 0.010 * state.x);
	// Legs below a coat are drawn as if they were UV2.y metres further away, so that a knee does not come through.
	vec4 place = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
	POSITION = PROJECTION_MATRIX * place;
	vec4 behind = PROJECTION_MATRIX * (place - vec4(0.0, 0.0, UV2.y, 0.0));
	POSITION.z = behind.z / behind.w * POSITION.w;
	wetness = max(smoothstep(0.42, 0.05, VERTEX.y), state.y * smoothstep(state.z + 0.15, state.z - 0.15, VERTEX.y));
}

void fragment() {
	vec4 wide = texture(cloth_texture, UV * 1.7 + vec2(chance(23.0), chance(37.0)));
	vec4 fine = texture(cloth_texture, UV * 7.5);
	vec4 thread = texture(cloth_texture, UV * 26.0);
	vec3 color = tone;
	color *= 1.0 - stain_strength * smoothstep(0.45, 0.95, wide.b);
	color *= 1.0 + (fine.a - 0.5) * weave_strength + (fine.b - 0.5) * 0.18 + (thread.a - 0.5) * 0.35 * weave_strength;
	float wet = smoothstep(0.25, 0.65, wetness + (wide.b - 0.5) * 0.5);
	color *= 1.0 - 0.42 * wet;
	vec2 slope = ((wide.rg - 0.5) + (fine.rg - 0.5) * 0.30 + (thread.rg - 0.5) * 0.12) * crease_strength;
	if (knit_strength > 0.0) {
		vec2 at = UV / STITCH + (fine.rg - 0.5) * 0.6;
		float seen = knit_strength * smoothstep(0.8, 0.25, max(fwidth(UV.x), fwidth(UV.y)) / STITCH.y);
		float here = loops(at);
		vec2 rise = (vec2(loops(at + vec2(0.05, 0.0)), loops(at + vec2(0.0, 0.05))) - here) / 0.05;
		slope += clamp(rise, -4.0, 4.0) * 0.0012 / STITCH * seen;
		color *= mix(1.0, 0.42 + 1.05 * here, seen);
	}
	if (quilt_m > 0.0) {
		float across = fract(UV.x / quilt_m) - 0.5;
		// Between two seams the wadding stands out; the seams draw small creases after them.
		float bulge = sign(across) * pow(abs(across) * 2.0, 3.0);
		float along = sin(UV.y * 260.0 + (wide.b - 0.5) * 9.0) * pow(abs(across) * 2.0, 2.0);
		slope.x += bulge * -0.85;
		slope.y += along * 0.28;
		color *= 1.0 - 0.45 * smoothstep(0.44, 0.50, abs(across));
	}
	NORMAL = with_relief(normalize(NORMAL), VERTEX, UV, slope);
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	// Below a shawl and in a sleeve one sees the inner side.
	color *= FRONT_FACING ? 1.0 : 0.4;
	ALBEDO = color * (1.0 + fuzz * rim * (1.0 - wet));
	ROUGHNESS = cloth_roughness - 0.45 * wet * cloth_roughness;
	SPECULAR = shine;
	AO_LIGHT_AFFECT = 0.0;
}
