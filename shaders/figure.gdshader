shader_type spatial;
// Cloth and leather of a person seen from near. The pattern lies on the body by UV, in metres, so it
// stays there while the person walks.

#include "res://shaders/figure_body.gdshaderinc"

uniform vec3 base_color : source_color = vec3(0.3, 0.27, 0.23);
// Colours in the mesh end at 1. A material that needs lighter ones multiplies them, see HEADROOM
// in tools/blender/figures/body.py.
uniform float headroom = 1.0;
// How much of the colour comes from the person instead of the material.
uniform float person_tint : hint_range(0.0, 1.0) = 0.0;
uniform float cloth_roughness : hint_range(0.0, 1.0) = 0.9;
uniform float stain_strength : hint_range(0.0, 1.0) = 0.5;
uniform float weave_strength : hint_range(0.0, 1.0) = 0.5;
uniform float crease_strength : hint_range(0.0, 4.0) = 1.0;

const float GLOW = 2.5;
// The alpha of a colour in the mesh: 1 is plain cloth, below this number it is dyed in the second
// colour of the person, and below the next one it shines by itself, the more the less it is.
const float DYED_BELOW = 0.985;
const float SHINES_BELOW = 0.92;
// Madder, ochre, moss green, grey blue, undyed wool and walnut.
const vec3 DYES[6] = {
	vec3(0.155, 0.046, 0.034), vec3(0.230, 0.128, 0.040), vec3(0.075, 0.098, 0.044),
	vec3(0.058, 0.080, 0.118), vec3(0.330, 0.285, 0.205), vec3(0.098, 0.058, 0.036)
};

varying vec3 tone;
varying vec2 place;
varying float wetness;
varying float shine;

void vertex() {
	if (is_worn(UV2)) {
		place = UV;
		wetness = smoothstep(0.52, 0.08, VERTEX.y);
		shine = max(SHINES_BELOW - COLOR.a, 0.0) / SHINES_BELOW;
		vec3 color = mix(base_color, person.rgb, person_tint);
		if (person_tint < 1.0 && COLOR.a < DYED_BELOW && shine <= 0.0) {
			color = DYES[int(chance(53.0) * 6.0)];
		}
		// Every person's things differ a little in brightness and warmth.
		color *= mix(vec3(0.72, 0.70, 0.70), vec3(1.20, 1.15, 1.06), chance(7.31));
		tone = mix(color * COLOR.rgb, COLOR.rgb, step(0.0001, shine)) * headroom;
		vec3 point = VERTEX;
		vec3 normal = NORMAL;
		pose_body(point, normal, BONE_INDICES, BONE_WEIGHTS);
		VERTEX = point;
		NORMAL = normal;
	} else {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	vec4 wide = texture(cloth_texture, place * 1.7 + vec2(chance(23.0), chance(37.0)));
	vec4 fine = texture(cloth_texture, place * 7.5);
	vec3 color = tone;
	color *= 1.0 - stain_strength * smoothstep(0.45, 0.95, wide.b);
	color *= 1.0 + (fine.a - 0.5) * weave_strength + (fine.b - 0.5) * 0.18;
	// The water of the canal in the hems, with an uneven edge.
	float wet = smoothstep(0.25, 0.65, wetness + (wide.b - 0.5) * 0.5);
	color *= 1.0 - 0.42 * wet;

	// The real distance, not the depth: Figure changes the mesh by it too.
	float away = smoothstep(fade_start_m, fade_end_m, length(VERTEX));
	ALBEDO = mix(color, silhouette_color, away) * (1.0 - step(0.5, shine));
	EMISSION = tone * shine * GLOW;
	ROUGHNESS = mix(cloth_roughness - 0.38 * wet * cloth_roughness, 1.0, away);
	SPECULAR = mix(0.35, 0.0, away);
	vec2 slope = ((wide.rg - 0.5) + (fine.rg - 0.5) * 0.30) * crease_strength;
	AO = shade_below(normalize(NORMAL), INV_VIEW_MATRIX);
	NORMAL = normalize(mix(with_relief(NORMAL, VERTEX, place, slope), VIEW, away));
	AO_LIGHT_AFFECT = 1.0;
}
