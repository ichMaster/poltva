// The long waves of the water. They lift the plane itself, so that it laps against walls, and the
// view under water uses them too: its upper edge must lie where the surface lies.

/** Seconds for which the water has been moving. It stands still while the game is paused. */
uniform float seconds = 0.0;
/** How high the highest wave can get, in metres. */
uniform float swell = 0.0;

/** Slope along x and z in xy, and height in z, of the surface at a place on it. */
vec3 long_waves(vec2 place) {
	// Four waves, 5.2, 3.3, 2.4 and 1.7 metres long. Most of them run along the canal, and each as
	// fast as a wave of its length does. The shares add up to 1.
	const vec4 ALONG_X = vec4(0.35, -0.95, 1.40, -0.60);
	const vec4 ALONG_Z = vec4(1.16, 1.65, -2.21, 3.65);
	const vec4 PACE = vec4(3.44, 4.32, 5.07, 6.02);
	const vec4 SHARE = vec4(0.40, 0.27, 0.19, 0.14);
	vec4 phase = place.x * ALONG_X + place.y * ALONG_Z - seconds * PACE + vec4(0.0, 1.9, 4.1, 2.6);
	vec4 height = sin(phase) * SHARE * swell;
	vec4 steepness = cos(phase) * SHARE * swell;
	return vec3(dot(steepness, ALONG_X), dot(steepness, ALONG_Z), dot(height, vec4(1.0)));
}
