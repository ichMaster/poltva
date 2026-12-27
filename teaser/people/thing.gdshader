shader_type spatial;
render_mode diffuse_burley;
// Lamps, tools and the gun. The vertices say what a place is made of, as tools/blender/player/kit.py writes them:
// the alpha of the colour is how much air a place has, UV is in metres, UV2.x the wear and UV2.y the matter.

const int STEEL = 0;
const int BRASS = 1;
const int PAINT = 2;
const int WOOD = 3;
const int CORD = 4;
const int DIAL = 5;
const int GLASS = 6;
const int LEATHER = 7;

uniform sampler2D relief_map : filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
uniform sampler2D grain_map : filter_linear_mipmap_anisotropic, repeat_enable;
uniform vec3 bright_steel : source_color = vec3(0.60, 0.58, 0.55);
uniform vec3 rust : source_color = vec3(0.36, 0.17, 0.08);
uniform vec3 bright_brass : source_color = vec3(0.74, 0.56, 0.29);
uniform vec3 tarnish : source_color = vec3(0.20, 0.19, 0.11);
uniform vec3 light_color : source_color = vec3(1.0, 0.72, 0.42);
uniform float glow = 9.0;
// How strongly it shines, 0 to 1.
instance uniform float burning : instance_index(0) = 0.0;

varying flat int made_of;

void vertex() {
	made_of = int(floor(UV2.y * 8.0 + 0.5));
}

void fragment() {
	float air = COLOR.a;
	float worn = UV2.x;
	vec4 fine = texture(relief_map, UV / 0.11);
	vec4 patches = texture(noise_map, UV / 0.23 + vec2(0.13, 0.41));
	vec4 grain = texture(noise_map, UV / 0.045);
	vec3 albedo = COLOR.rgb;
	vec2 bent = fine.xy * 2.0 - 1.0;
	float strength = 0.2;
	float metal = 0.0;
	float rough = 0.6;
	EMISSION = vec3(0.0);
	SPECULAR = 0.4;
	if (made_of == STEEL) {
		float rubbed = smoothstep(0.42, 0.85, worn * 0.75 + fine.b * 0.35 + (patches.r - 0.5) * 0.5);
		float rusty = smoothstep(0.50, 0.72, patches.g * 0.6 + grain.a * 0.25 + fine.a * 0.35 + (0.75 - air) * 0.35) * (1.0 - 0.8 * rubbed);
		albedo = mix(albedo * (0.75 + 0.5 * grain.a), bright_steel, rubbed * 0.65);
		albedo = mix(albedo, rust * (0.55 + 0.7 * fine.b), rusty * 0.62);
		metal = mix(0.75, 0.05, rusty);
		rough = mix(mix(0.42, 0.27, rubbed), 0.85, rusty) + (grain.a - 0.5) * 0.12;
		strength = 0.12 + 0.4 * rusty;
	} else if (made_of == BRASS) {
		float dull = smoothstep(0.22, 0.72, patches.r * 0.7 + (1.0 - air) * 0.9 + fine.a * 0.25 - worn * 0.30);
		float rubbed = smoothstep(0.5, 0.95, worn * 0.8 + fine.b * 0.3);
		albedo = mix(albedo, bright_brass * (albedo.g / 0.33 * 0.35 + 0.65), rubbed * 0.6);
		albedo = mix(albedo, tarnish * (0.6 + 0.6 * grain.a), dull * 0.62);
		metal = mix(0.75, 0.35, dull);
		rough = mix(mix(0.36, 0.22, rubbed), 0.62, dull) + (grain.a - 0.5) * 0.14;
		strength = 0.15;
	} else if (made_of == PAINT) {
		float gone = worn * 0.62 + patches.r * 0.45 + grain.a * 0.22 + fine.a * 0.12;
		float primer = smoothstep(0.66, 0.70, gone);
		float iron = smoothstep(0.74, 0.77, gone);
		vec3 bare = mix(vec3(0.13, 0.125, 0.12), rust * (0.5 + 0.6 * fine.b), smoothstep(0.4, 0.65, patches.g));
		albedo *= 0.80 + 0.35 * patches.a - 0.25 * smoothstep(0.55, 0.8, patches.b);
		albedo = mix(mix(albedo, vec3(0.16, 0.085, 0.06), primer), bare, iron);
		metal = iron * 0.5;
		rough = mix(0.34 + 0.2 * patches.g, 0.6, primer);
		strength = 0.10 + 0.25 * primer;
	} else if (made_of == WOOD) {
		vec4 board = texture(grain_map, UV.yx * vec2(1.0, 1.6) / vec2(0.75, 0.22));
		albedo *= (0.45 + 0.95 * board.b) * (0.45 + 0.55 * board.a) * (0.8 + 0.4 * patches.a);
		bent = (board.xy * 2.0 - 1.0).yx;
		strength = 0.45;
		rough = mix(0.62, 0.40, smoothstep(0.35, 0.75, patches.r + worn * 0.3));
	} else if (made_of == CORD) {
		float across = UV.y * 2.0 - 1.0;
		float strand = 0.5 + 0.5 * cos((UV.x / 0.0042 + across * 0.55) * TAU);
		albedo *= (0.55 + 0.45 * strand) * (1.0 - 0.55 * across * across) * (0.70 + 0.6 * patches.r) * (0.75 + 0.5 * grain.a);
		bent = vec2(0.0);
		rough = 0.88;
	} else if (made_of == DIAL) {
		albedo *= 0.82 - 0.24 * smoothstep(0.45, 0.8, patches.r);
		bent = vec2(0.0);
		rough = 0.30;
	} else if (made_of == GLASS) {
		float facing = max(dot(normalize(NORMAL), VIEW), 0.0);
		EMISSION = COLOR.rgb * light_color * burning * glow * (0.35 + 0.65 * facing * facing);
		albedo *= 0.10;
		bent = vec2(0.0);
		rough = 0.12;
		SPECULAR = 0.6;
	} else {
		albedo *= (0.65 + 0.7 * grain.a) * (0.8 + 0.5 * worn);
		strength = 0.5;
		rough = 0.50 + 0.2 * patches.g;
	}
	bent *= strength;
	NORMAL = normalize(TANGENT * bent.x + BINORMAL * bent.y + normalize(NORMAL) * sqrt(max(1.0 - dot(bent, bent), 0.05)));
	ALBEDO = albedo * mix(0.35, 1.0, air);
	METALLIC = metal;
	ROUGHNESS = rough;
	AO = air;
	AO_LIGHT_AFFECT = 0.0;
}
