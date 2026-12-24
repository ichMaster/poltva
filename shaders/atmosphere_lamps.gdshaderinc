// The light of the station lamps at a place, worked out by the shader itself. The Mobile
// renderer gives a mesh at most 8 lamps, and dust and drips span the whole hall with its 28.
// The falloff is the engine's own for an OmniLight3D; shadows are left out.
// HallAtmosphere fills the list every frame with the lamps that burn.

/** The same number as MAX_LAMPS in hall_atmosphere.gd. */
const int MAX_LAMPS = 32;

uniform int lamp_count = 0;
/** Place in the world; w is the range in metres. */
uniform vec4 lamp_places[MAX_LAMPS];
/** Colour times energy, linear; w is the exponent of the falloff. */
uniform vec4 lamp_lights[MAX_LAMPS];

vec3 light_of_lamp(int lamp, vec3 place) {
	float away = distance(place, lamp_places[lamp].xyz);
	float edge = away / lamp_places[lamp].w;
	edge *= edge;
	edge = max(1.0 - edge * edge, 0.0);
	return lamp_lights[lamp].rgb * edge * edge * pow(max(away, 0.0001), -lamp_lights[lamp].w);
}

vec3 light_of_lamps(vec3 place) {
	vec3 sum = vec3(0.0);
	for (int lamp = 0; lamp < min(lamp_count, MAX_LAMPS); lamp++) {
		sum += light_of_lamp(lamp, place);
	}
	return sum;
}
