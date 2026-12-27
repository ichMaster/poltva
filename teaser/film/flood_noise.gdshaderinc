// Noise in three dimensions for the flood.

float hash1(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.zyx + 31.32);
	return fract((p.x + p.y) * p.z);
}

vec3 hash3(vec3 p) {
	p = fract(p * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yxx) * p.zyx);
}

float noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = p - i;
	f = f * f * (3.0 - 2.0 * f);
	return mix(
			mix(mix(hash1(i), hash1(i + vec3(1, 0, 0)), f.x), mix(hash1(i + vec3(0, 1, 0)), hash1(i + vec3(1, 1, 0)), f.x), f.y),
			mix(mix(hash1(i + vec3(0, 0, 1)), hash1(i + vec3(1, 0, 1)), f.x), mix(hash1(i + vec3(0, 1, 1)), hash1(i + vec3(1, 1, 1)), f.x), f.y), f.z);
}

float fbm(vec3 p) {
	return noise3(p) * 0.52 + noise3(p * 2.03 + 11.0) * 0.26 + noise3(p * 4.1 + 23.0) * 0.14 + noise3(p * 8.3 + 5.0) * 0.08;
}

float ridges(vec3 p) {
	float a = 1.0 - abs(noise3(p) * 2.0 - 1.0);
	float b = 1.0 - abs(noise3(p * 2.1 + 7.0) * 2.0 - 1.0);
	return a * a * 0.65 + b * b * 0.35;
}

// Distance to the nearest of scattered points, 0 to about 1.
float cells(vec3 p) {
	vec3 i = floor(p);
	vec3 f = p - i;
	float best = 1.0;
	for (int x = -1; x <= 1; x++) {
		for (int y = -1; y <= 1; y++) {
			for (int z = -1; z <= 1; z++) {
				vec3 o = vec3(float(x), float(y), float(z));
				vec3 d = o + hash3(i + o) - f;
				best = min(best, dot(d, d));
			}
		}
	}
	return sqrt(best);
}
