// How a drop falls and splashes, for the two shaders that let water drip: that of the hall and
// that of the other zones.
// CUSTOM: x speed of the fall in m/s, y age in seconds, z progress of the splash from 0 to 1 or
// -1 while there is none, w 1 if the drop landed on water. COLOR: size of the ring.

uniform float longest_wait_s = 1.4;
uniform float splash_s = 0.6;

const float GRAVITY = 9.8;

float hash(uint n) {
	n = (n << 13U) ^ n;
	n = n * (n * n * 15731U + 789221U) + 1376312589U;
	return float(n & 0x7fffffffU) / 2147483647.0;
}

/** The value for CUSTOM, and in y the height of the drop. number is NUMBER, another one for
every drop, so that no wet place has a rhythm. */
vec4 let_fall(float top, float floor_y, float water_y, float age, uint number, out float y) {
	float land_y = max(floor_y, water_y);
	float drop_height = top - land_y;
	float falling = age - longest_wait_s * hash(number * 3U + 11U);
	float fall_time = sqrt(2.0 * max(drop_height, 0.0) / GRAVITY);
	float splash = (falling - fall_time) / splash_s;
	bool in_air = falling > 0.0 && splash < 0.0 && drop_height > 0.3;
	bool landed = splash >= 0.0 && splash < 1.0 && drop_height > 0.3;
	y = in_air ? top - 0.5 * GRAVITY * falling * falling : land_y;
	return vec4(in_air ? GRAVITY * falling : 0.0, age, landed ? splash : -1.0, water_y >= floor_y ? 1.0 : 0.0);
}
