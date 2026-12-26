shader_type particles;
render_mode disable_velocity, disable_force;
// Water dripping from the vault and from the decks. Every particle is one wet place that lets a
// drop go once in a lifetime. Where the drop lands follows from the shape of the hall.
// CUSTOM and COLOR are described in atmosphere_fall.gdshaderinc.

#include "res://shaders/atmosphere_fall.gdshaderinc"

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

	CUSTOM.y += DELTA;
	float y;
	CUSTOM = let_fall(top, floor_y, water_height, CUSTOM.y, NUMBER, y);
	COLOR = vec4(vec3(mix(0.55, 1.0, hash(place + 4U))), 1.0);
	TRANSFORM = mat4(1.0);
	TRANSFORM[3].xyz = vec3(x, y, z);
}
