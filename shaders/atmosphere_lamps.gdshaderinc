// The light of the lamps at a place, worked out by the shader itself. The Mobile renderer gives
// a mesh at most 8 lamps, and dust and drips span the whole hall with its 28, or many zones.
// The falloff is the engine's own for an OmniLight3D and a SpotLight3D; shadows are left out.
// HallAtmosphere fills the list every frame with the lamps of the hall that burn, and ZoneAir
// with those of the other zones. The spot light is the lamp of the player.

/** The same number as MAX_LAMPS in hall_atmosphere.gd. */
const int MAX_LAMPS = 32;

uniform int lamp_count = 0;
/** Place in the world; w is the range in metres. */
uniform vec4 lamp_places[MAX_LAMPS];
/** Colour times energy, linear; w is the exponent of the falloff. */
uniform vec4 lamp_lights[MAX_LAMPS];
/** Colour times energy, linear, black while it is off; w is the exponent of its falloff. */
uniform vec4 spot_light = vec4(0.0);
/** Place in the world; w is one divided by the range. */
uniform vec4 spot_place = vec4(0.0);
/** Where it shines; w is one divided by one minus the cosine of its angle. */
uniform vec4 spot_direction = vec4(0.0, 0.0, -1.0, 1.0);
/** Exponent of the falloff towards the edge of the cone. */
uniform float spot_edge = 1.0;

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

vec3 light_of_spot(vec3 place) {
	vec3 way = place - spot_place.xyz;
	float away = max(length(way), 0.0001);
	float rim = clamp((1.0 - dot(way / away, spot_direction.xyz)) * spot_direction.w, 0.0001, 1.0);
	float left = away * spot_place.w;
	left *= left;
	left = max(1.0 - left * left, 0.0);
	return spot_light.rgb * left * left * pow(away, -spot_light.w) * (1.0 - pow(rim, spot_edge));
}
