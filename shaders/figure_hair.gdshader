shader_type spatial;
// Hair, beards and moustaches of a person who stands before the camera. UV runs across the strands
// and along them, in metres. The alpha of a colour in the mesh says how much of it stays still
// while the lower jaw moves.

#include "res://shaders/figure_body.gdshaderinc"

uniform float hair_roughness : hint_range(0.0, 1.0) = 0.62;
uniform float strand_strength : hint_range(0.0, 4.0) = 1.1;

varying vec3 tone;
varying vec2 place;

void vertex() {
	if (is_worn(UV2)) {
		place = UV;
		tone = COLOR.rgb;
		if (person.a < 1.0) {
			tone *= mix(vec3(0.62, 0.60, 0.58), vec3(1.35, 1.25, 1.15), chance(31.0));
		}
		vec3 point = VERTEX;
		vec3 normal = NORMAL;
		point.y -= jaw_open(TIME) * (1.0 - COLOR.a);
		pose_body(point, normal, BONE_INDICES, BONE_WEIGHTS);
		VERTEX = point;
		NORMAL = normal;
	} else {
		VERTEX = vec3(0.0);
	}
}

void fragment() {
	vec4 strands = texture(cloth_texture, place * vec2(62.0, 3.2));
	vec4 locks = texture(cloth_texture, place * vec2(19.0, 1.6) + 0.3);
	vec3 color = tone * (0.40 + 0.70 * strands.b + 0.50 * locks.b);
	float away = smoothstep(fade_start_m, fade_end_m, length(VERTEX));
	ALBEDO = mix(color, silhouette_color, away);
	ROUGHNESS = mix(hair_roughness, 1.0, away);
	SPECULAR = mix(0.30, 0.0, away);
	vec2 slope = vec2((strands.r - 0.5) + (locks.r - 0.5) * 0.7, 0.0) * strand_strength;
	AO = shade_below(normalize(NORMAL), INV_VIEW_MATRIX);
	NORMAL = normalize(mix(with_relief(NORMAL, VERTEX, place, slope), VIEW, away));
	AO_LIGHT_AFFECT = 1.0;
}
