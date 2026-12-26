shader_type spatial;
render_mode diffuse_lambert;
// Everything that she holds, in one shader so that each moving part is drawn at once. The vertices say
// what a place is: see tools/blender/player/kit.py.

#include "res://shaders/hands_common.gdshaderinc"

const int STEEL = 0;
const int BRASS = 1;
const int PAINT = 2;
const int WOOD = 3;
const int CORD = 4;
const int DIAL = 5;
const int GLASS = 6;
const int LEATHER = 7;

group_uniforms pictures;
uniform sampler2D relief_map : filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
uniform sampler2D grain_map : filter_linear_mipmap_anisotropic, repeat_enable;

group_uniforms colours;
uniform vec3 bright_steel : source_color = vec3(0.60, 0.58, 0.55);
uniform vec3 rust : source_color = vec3(0.36, 0.17, 0.08);
uniform vec3 bright_brass : source_color = vec3(0.74, 0.56, 0.29);
uniform vec3 tarnish : source_color = vec3(0.20, 0.19, 0.11);
/** Her lamp shines from her eyes, so a smooth end that faces her would blaze. */
uniform float least_roughness : hint_range(0.0, 1.0) = 0.05;
/** How strongly the glass of the lamp glows at full strength. */
uniform float glow = 3.0;

varying flat int made_of;

void vertex() {
	made_of = int(floor(UV2.y * 8.0 + 0.5));
}

void fragment() {
	vec2 metres = UV;
	float air = COLOR.a;
	float worn = UV2.x;
	vec4 fine = texture(relief_map, metres / 0.11);
	vec4 patches = texture(noise_map, metres / 0.23 + vec2(0.13, 0.41));
	vec4 grain = texture(noise_map, metres / 0.045);
	vec3 albedo = COLOR.rgb;
	vec2 bent = fine.xy * 2.0 - 1.0;
	float strength = 0.2;
	float metal = 0.0;
	float rough = 0.6;
	float specular = 0.4;
	vec3 mirrored = vec3(0.04);
	vec3 glowing = vec3(0.0);

	if (made_of == STEEL) {
		float rubbed = smoothstep(0.42, 0.85, worn * 0.75 + fine.b * 0.35 + (patches.r - 0.5) * 0.5);
		float rusty = smoothstep(0.50, 0.72, patches.g * 0.6 + grain.a * 0.25 + fine.a * 0.35 + (0.75 - air) * 0.35) * (1.0 - 0.8 * rubbed);
		albedo = mix(albedo * (0.75 + 0.5 * grain.a), bright_steel, rubbed * 0.65);
		albedo = mix(albedo, rust * (0.55 + 0.7 * fine.b), rusty * 0.62);
		metal = mix(0.75, 0.05, rusty);
		rough = mix(mix(0.42, 0.27, rubbed), 0.85, rusty) + (grain.a - 0.5) * 0.12;
		strength = 0.12 + 0.4 * rusty;
		mirrored = mix(albedo, vec3(0.05), rusty);
	} else if (made_of == BRASS) {
		float dull = smoothstep(0.22, 0.72, patches.r * 0.7 + (1.0 - air) * 0.9 + fine.a * 0.25 - worn * 0.30);
		float rubbed = smoothstep(0.5, 0.95, worn * 0.8 + fine.b * 0.3);
		albedo = mix(albedo, bright_brass * (albedo.g / 0.33 * 0.35 + 0.65), rubbed * 0.6);
		albedo = mix(albedo, tarnish * (0.6 + 0.6 * grain.a), dull * 0.62);
		metal = mix(0.75, 0.35, dull);
		rough = mix(mix(0.36, 0.22, rubbed), 0.62, dull) + (grain.a - 0.5) * 0.14;
		strength = 0.15;
		mirrored = albedo;
	} else if (made_of == PAINT) {
		// Paint that has come off at the edges and in spots, first to a dull primer and then to iron.
		float gone = worn * 0.62 + patches.r * 0.45 + grain.a * 0.22 + fine.a * 0.12;
		float primer = smoothstep(0.66, 0.70, gone);
		float iron = smoothstep(0.74, 0.77, gone);
		float edge = primer - smoothstep(0.70, 0.76, gone);
		vec3 bare = mix(vec3(0.13, 0.125, 0.12), rust * (0.5 + 0.6 * fine.b), smoothstep(0.4, 0.65, patches.g));
		albedo *= 0.80 + 0.35 * patches.a - 0.25 * smoothstep(0.55, 0.8, patches.b);
		albedo = mix(albedo, vec3(0.16, 0.085, 0.06), primer);
		albedo = mix(albedo, bare, iron);
		albedo *= 1.0 - 0.35 * edge;
		metal = iron * 0.5;
		rough = mix(0.34 + 0.2 * patches.g, 0.6, primer);
		strength = 0.10 + 0.25 * primer;
		mirrored = mix(vec3(0.05), albedo, iron);
	} else if (made_of == WOOD) {
		vec4 board = texture(grain_map, metres.yx * vec2(1.0, 1.6) / vec2(0.75, 0.22));
		albedo *= (0.45 + 0.95 * board.b) * (0.45 + 0.55 * board.a) * (0.8 + 0.4 * patches.a);
		// Hands have made it dark and smooth.
		float oiled = smoothstep(0.35, 0.75, patches.r + worn * 0.3);
		albedo *= 1.0 - 0.28 * oiled;
		bent = board.xy * 2.0 - 1.0;
		bent = bent.yx;
		strength = 0.45;
		rough = mix(0.62, 0.40, oiled);
	} else if (made_of == CORD) {
		// Two strands turned around each other, and the shadow between two windings.
		float across = UV.y * 2.0 - 1.0;
		float strand = 0.5 + 0.5 * cos((UV.x / 0.0042 + across * 0.55) * TAU);
		albedo *= (0.55 + 0.45 * strand) * (1.0 - 0.55 * across * across) * (0.70 + 0.6 * patches.r) * (0.75 + 0.5 * grain.a);
		bent = vec2(0.0);
		rough = 0.88;
		specular = 0.2;
	} else if (made_of == DIAL) {
		albedo *= 0.82 - 0.24 * smoothstep(0.45, 0.8, patches.r);
		bent = vec2(0.0);
		rough = 0.30;
		specular = 0.5;
	} else if (made_of == GLASS) {
		// The glass is dark while the lamp is out.
		float facing = max(dot(normalize(NORMAL), VIEW), 0.0);
		glowing = COLOR.rgb * own_color * own_lamp * glow * (0.35 + 0.65 * facing);
		albedo *= 0.10;
		bent = vec2(0.0);
		rough = 0.12;
		specular = 0.6;
		mirrored = vec3(0.08);
	} else {
		albedo *= (0.65 + 0.7 * grain.a) * (0.8 + 0.5 * worn);
		strength = 0.5;
		rough = 0.50 + 0.2 * patches.g;
	}

	vec3 normal = normalize(NORMAL);
	bent *= strength;
	// Wood, cord and leather soak the water up. On what is left it stands in drops.
	bool soaks = made_of == WOOD || made_of == CORD || made_of == LEATHER;
	if (wet > 0.0 && !soaks && made_of != GLASS) {
		vec4 big = drops_at(metres, 0.0130, wet * 0.75);
		vec4 small = drops_at(metres + 0.37, 0.0068, wet * 0.60);
		vec4 drop = big.z > 0.0 ? big : small;
		bent = mix(bent, drop.xy, drop.z);
		albedo *= (1.0 - 0.22 * wet) * (1.0 - 0.45 * drop.w);
		rough = mix(rough, mix(rough * 0.6, 0.06, drop.z), wet);
		mirrored = mix(mirrored, max(mirrored, vec3(0.10)), drop.z);
		specular = mix(specular, 0.7, drop.z);
	} else {
		albedo *= 1.0 - 0.45 * wet * float(soaks);
		rough = mix(rough, rough * 0.62, wet * float(soaks));
	}
	normal = normalize(TANGENT * bent.x + BINORMAL * bent.y + normal * sqrt(max(1.0 - dot(bent, bent), 0.05)));

	NORMAL = normal;
	Lit lit = light_of_own_lamp(VERTEX, normal, VIEW, rough, air, 0.0);
	ALBEDO = albedo;
	METALLIC = metal;
	ROUGHNESS = clamp(rough, least_roughness, 1.0);
	SPECULAR = specular;
	AO = air * in_her_shade;
	AO_LIGHT_AFFECT = 0.55;
	float facing = max(dot(normal, VIEW), 0.0);
	vec3 mirror = mirrored + (max(vec3(1.0 - rough), mirrored) - mirrored) * pow(1.0 - facing, 5.0);
	EMISSION = albedo * lit.diffuse * (1.0 - 0.5 * metal) + lit.shine * mix(vec3(0.05), mirrored * 1.6, metal)
			+ seen_around(reflect(-VIEW, normal), rough) * mirror * air * (1.15 - rough) + glowing;
}
