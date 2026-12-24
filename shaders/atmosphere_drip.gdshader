shader_type particles;
render_mode disable_velocity, disable_force;
// Water dripping from the vault and from the decks. Every particle is one wet place that lets a
// drop go once in a lifetime. Where the drop lands follows from the shape of the hall.
// CUSTOM: x speed of the fall in m/s, y age in seconds, z progress of the splash from 0 to 1 or
// -1 while there is none, w 1 if the drop landed on water. COLOR: size of the ring.

uniform int places = 160;
uniform float water_height = 0.0;
uniform float half_width = 9.0;
uniform float half_length = 22.5;
uniform float vault_spring_y = 6.3;
uniform float vault_apex_y = 14.3;
uniform float quay_y = 0.3;
uniform float canal_half_width = 3.0;
uniform float canal_bed_y = -1.45;
uniform vec3 deck_y = vec3(2.4, 5.6, 8.8);
uniform float deck_thickness = 0.15;
uniform vec2 deck_x = vec2(1.5, 6.5);
uniform float bridge_z = 11.0;
uniform float bridge_half_width = 0.75;
uniform float longest_wait_s = 1.4;
uniform float splash_s = 0.6;

const float GRAVITY = 9.8;

float hash(uint n) {
	n = (n << 13U) ^ n;
	n = n * (n * n * 15731U + 789221U) + 1376312589U;
	return float(n & 0x7fffffffU) / 2147483647.0;
}

void start() {
	TRANSFORM = mat4(1.0);
	CUSTOM = vec4(0.0, 0.0, -1.0, 0.0);
}

void process() {
	uint place = INDEX * 7U + 3U;
	// Even steps along z, so that no part of the hall is dry.
	float along = (float(INDEX) + 0.15 + 0.7 * hash(place)) / float(places);
	float z = (along * 2.0 - 1.0) * (half_length - 1.0);
	float side = hash(place + 1U) < 0.5 ? -1.0 : 1.0;
	float spread = hash(place + 2U);
	float kind = fract(float(INDEX) * 0.618034);

	float x;
	float top;
	float floor_y;
	if (kind < 0.5) {
		// Between the tiers, from the vault down to the canal, clear of the bridges.
		x = side * spread * (deck_x.x - 0.15);
		float from_bridge = abs(z) - bridge_z;
		if (abs(from_bridge) < bridge_half_width + 0.1) {
			z = sign(z) * (bridge_z + (from_bridge < 0.0 ? -1.0 : 1.0) * (bridge_half_width + 0.2));
		}
		top = vault_spring_y + (vault_apex_y - vault_spring_y) * sqrt(1.0 - x * x / (half_width * half_width));
		floor_y = canal_bed_y;
	} else if (kind < 0.72) {
		// Along the walls, from the vault down to the quay.
		x = side * mix(deck_x.y + 0.15, half_width - 0.4, spread);
		top = vault_spring_y + (vault_apex_y - vault_spring_y) * sqrt(1.0 - x * x / (half_width * half_width));
		floor_y = quay_y;
	} else {
		// Through the boards of a tier onto what is below it, or from the vault onto the top tier.
		x = side * mix(deck_x.x + 0.1, deck_x.y - 0.1, spread);
		z = clamp(z, 1.5 - half_length, half_length - 1.5);
		int tier = int(hash(place + 3U) * 3.999);
		if (tier == 3) {
			top = vault_spring_y + (vault_apex_y - vault_spring_y) * sqrt(1.0 - x * x / (half_width * half_width));
		} else {
			top = deck_y[tier] - deck_thickness;
		}
		floor_y = tier > 0 ? deck_y[tier - 1] : (abs(x) < canal_half_width ? canal_bed_y : quay_y);
	}

	float land_y = max(floor_y, water_height);
	float drop_height = top - land_y;
	CUSTOM.y += DELTA;
	float falling = CUSTOM.y - longest_wait_s * hash(NUMBER * 3U + 11U);
	float fall_time = sqrt(2.0 * max(drop_height, 0.0) / GRAVITY);
	float splash = (falling - fall_time) / splash_s;

	bool in_air = falling > 0.0 && splash < 0.0 && drop_height > 0.3;
	bool landed = splash >= 0.0 && splash < 1.0 && drop_height > 0.3;
	CUSTOM.x = in_air ? GRAVITY * falling : 0.0;
	CUSTOM.z = landed ? splash : -1.0;
	CUSTOM.w = water_height >= floor_y ? 1.0 : 0.0;
	COLOR = vec4(vec3(mix(0.55, 1.0, hash(place + 4U))), 1.0);
	TRANSFORM = mat4(1.0);
	TRANSFORM[3].xyz = vec3(x, in_air ? top - 0.5 * GRAVITY * falling * falling : land_y, z);
}
