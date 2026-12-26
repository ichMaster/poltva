// Shared by what the player sees of herself: hands_skin.gdshader and hands_thing.gdshader.
//
// All of it is drawn much smaller than it is and right before her eyes, so that it never reaches
// into a wall (see weapon_view.gd). The lamps of the station light it as everything else. Her
// own lamp cannot, because its light begins ahead of her hands. What comes back from the walls ahead and what
// leaves the lamp to the side is worked out here instead, for one light and without a shadow.

// Light of the dim hall that a glossy surface mirrors. HallAtmosphere sets it.
global uniform vec3 hall_sheen;

group_uniforms driven_by_the_script;
/** How strongly her own lamp shines, 0 to 1. */
uniform float own_lamp : hint_range(0.0, 1.0) = 0.0;
/** Where its glass is, seen from her eyes, in metres. */
uniform vec3 own_lamp_place = vec3(-0.25, -0.17, -0.6);
/** Water on the surface, 0 to 1. */
uniform float wet : hint_range(0.0, 1.0) = 0.0;

group_uniforms light;
/** The size in which her things are drawn, as in the scale of their views. */
uniform float drawn_size = 0.24;
uniform vec3 own_color : source_color = vec3(1.0, 0.72, 0.42);
/** Light that leaves the lamp to the side, at the distance of a hand. */
uniform float beside = 0.55;
/** Light that comes back from the walls ahead. */
uniform float returned = 0.34;
/** She keeps her things close, and her body takes some of the light of the place away. */
uniform float in_her_shade : hint_range(0.0, 1.0) = 0.62;
/** What eyes still see in the dark, as a share of the colour. */
uniform float in_the_dark = 0.022;

struct Lit {
	vec3 diffuse;
	vec3 shine;
};

float shine_of(vec3 normal, vec3 view, vec3 way, float roughness) {
	float a = roughness * roughness;
	float a2 = a * a;
	float h = max(dot(normal, normalize(view + way)), 0.0);
	float d = h * h * (a2 - 1.0) + 1.0;
	// The usual lobe, with everything that changes slowly put together into one number.
	return min(a2 / (d * d) * 0.09, 6.0) * smoothstep(0.0, 0.2, dot(normal, way));
}

// The light of her own lamp on a place. normal and view are in the space of the view, soft lets
// the light go around an edge as it does in skin.
Lit light_of_own_lamp(vec3 vertex, vec3 normal, vec3 view, float roughness, float air, float soft) {
	Lit lit;
	vec3 to_lamp = own_lamp_place - vertex / drawn_size;
	float distance = length(to_lamp);
	vec3 way = to_lamp / distance;
	float side = clamp((dot(normal, way) + soft) / (1.0 + soft), 0.0, 1.0) / (1.0 + distance * distance * 9.0) * beside * 3.0;
	// The lit walls ahead and above are one large soft light.
	vec3 ahead = normalize(vec3(-0.25, 0.45, -0.85));
	float back = (0.55 + 0.45 * dot(normal, ahead)) * returned * air;
	vec3 light = own_color * own_lamp;
	lit.diffuse = light * (side * mix(0.35, 1.0, air) + back);
	lit.shine = light * (shine_of(normal, view, way, roughness) * side * 2.0 + shine_of(normal, view, ahead, max(roughness, 0.45)) * returned) * air;
	// Never quite black, a little lighter from above.
	lit.diffuse += vec3(0.8, 1.0, 0.95) * in_the_dark * (0.65 + 0.35 * normal.y) * air;
	return lit;
}

// What a smooth surface shows of the place around her. way is the mirrored look, in the space of the view.
vec3 seen_around(vec3 way, float roughness) {
	float up = smoothstep(-0.5, 0.9, way.y);
	vec3 around = hall_sheen * (0.35 + 1.1 * up);
	float ahead = smoothstep(0.35 - 0.5 * roughness, 1.0, dot(way, normalize(vec3(-0.2, 0.1, -1.0))));
	return around + own_color * own_lamp * (0.05 + 0.10 * up + 0.42 * ahead);
}

float hash_of(vec2 cell) {
	return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
}

// Drops that stand on a wet surface: how they bend the normal in xy, the share of the place that
// is under a drop in z, and the dark edge of the drop in w. metres is the place on the surface.
vec4 drops_at(vec2 metres, float cell_m, float amount) {
	vec2 grid = metres / cell_m;
	vec2 cell = floor(grid);
	float chance = hash_of(cell);
	if (chance > amount * 0.85) {
		return vec4(0.0);
	}
	vec2 middle = 0.5 + 0.34 * (vec2(hash_of(cell + 17.3), hash_of(cell + 41.9)) - 0.5);
	float radius = mix(0.12, 0.33, hash_of(cell + 5.1)) * smoothstep(chance - 0.05, chance + 0.25, amount * 0.85);
	vec2 from = (fract(grid) - middle) / max(radius, 0.01);
	from.y *= 0.8;
	float beyond = length(from);
	float inside = 1.0 - smoothstep(0.85, 1.0, beyond);
	return vec4(from * inside * 0.95, inside, smoothstep(0.55, 0.95, beyond) * inside);
}
