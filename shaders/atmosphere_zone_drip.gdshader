shader_type particles;
render_mode disable_velocity, disable_force;
// Water dripping from the ceilings of a zone other than the hall. Every particle is one wet
// place that lets a drop go once in a lifetime. The zone is given as up to MAX_AREAS rectangles,
// each with a ceiling and a floor that may slope along z. See ZoneLook.
// CUSTOM and COLOR are described in atmosphere_fall.gdshaderinc.

#include "res://shaders/atmosphere_fall.gdshaderinc"

const int MAX_AREAS = 8;

uniform int places = 40;
uniform float water_height = 0.0;
uniform int area_count = 0;
/** x from, x to, z from, z to. */
uniform vec4 areas[MAX_AREAS];
/** Height of the ceiling at the first and the second z, then of the floor. */
uniform vec4 heights[MAX_AREAS];
/** The share of the places that lies in this area and in those before it. */
uniform float shares[MAX_AREAS];

void start() {
	TRANSFORM = mat4(1.0);
	CUSTOM = vec4(0.0, 0.0, -1.0, 0.0);
}

void process() {
	uint place = INDEX * 7U + 3U;
	// The places are dealt out in turn, so that every area gets its share evenly along z.
	float share = (float(INDEX) + 0.5) / float(places);
	int area = 0;
	float before = 0.0;
	while (area < area_count - 1 && share > shares[area]) {
		before = shares[area];
		area++;
	}
	float along = clamp((share - before) / max(shares[area] - before, 0.0001), 0.0, 1.0);
	along = clamp(along + (hash(place) - 0.5) * 0.8 / float(places), 0.0, 1.0);
	float x = mix(areas[area].x, areas[area].y, hash(place + 1U));
	float z = mix(areas[area].z, areas[area].w, along);
	float top = mix(heights[area].x, heights[area].y, along);
	float floor_y = mix(heights[area].z, heights[area].w, along);

	CUSTOM.y += DELTA;
	float y;
	CUSTOM = let_fall(top, floor_y, water_height, CUSTOM.y, NUMBER, y);
	COLOR = vec4(vec3(mix(0.55, 1.0, hash(place + 4U))), 1.0);
	TRANSFORM = mat4(1.0);
	TRANSFORM[3].xyz = vec3(x, y, z);
}
