shader_type spatial;
render_mode diffuse_lambert, depth_draw_always;
// The still water of the sets. It shows the picture of a second camera below the surface, which
// still_water.gd keeps in the mirrored place of the first one, bent by small waves and rings.

uniform sampler2D mirror : filter_linear, repeat_disable;
uniform sampler2D wave_map : filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
uniform sampler2D screen : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D depth_map : hint_depth_texture, filter_nearest, repeat_disable;

uniform float clock = 0.0;
// How steep the small waves are, how far apart, and where they go in metres per second.
uniform float ripples = 0.02;
uniform float ripple_size_m = 1.6;
uniform vec2 stream = vec2(0.0);
// Spread of the mirrored light by waves too small to see.
uniform float blur = 0.012;
uniform float mirror_strength = 1.0;
// Share that is mirrored when one looks straight down. Real water has 0.02.
uniform float mirror_least = 0.03;
uniform vec3 body_color : source_color = vec3(0.07, 0.075, 0.05);
// Share of the light that is left after one metre of water. 0 hides the bottom.
uniform vec3 clear_after_1m : source_color = vec3(0.0);
// Rings of falling drops for each square metre and second.
uniform float drops = 0.0;
// x, z, time of birth, strength.
uniform vec4 rings[32];
uniform int ring_count = 0;

varying vec3 world;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

vec3 lot(vec2 of) {
	vec3 p = fract(vec3(of.xyx) * vec3(0.1031, 0.1030, 0.0973));
	p += dot(p, p.yxz + 33.33);
	return fract((p.xxy + p.yzz) * p.zyx);
}

vec2 ring_slope(vec2 from, float age, float speed, float width, float reach) {
	float r = length(from) + 1e-4;
	float front = age * speed;
	float x = (r - front) / width;
	// Small waves run behind the first one.
	float wave = sin(x * 6.0) * exp(-x * x * (x > 0.0 ? 3.0 : 0.35));
	return from / r * wave * exp(-front / reach) * smoothstep(0.0, 0.12, age);
}

void fragment() {
	vec2 p = world.xz;
	float t = clock;
	vec2 run = stream * t;
	vec2 slope = (texture(wave_map, (p - run) / ripple_size_m + vec2(0.021, 0.013) * t).xy - 0.5);
	slope += (texture(wave_map, (p - run * 1.15).yx / (ripple_size_m * 0.47) - vec2(0.033, 0.019) * t).yx - 0.5) * 0.6;
	slope += (texture(wave_map, (p - run * 0.8) / (ripple_size_m * 4.3) + vec2(-0.004, 0.006) * t).xy - 0.5) * 1.1;
	// Calm and uneven places lie side by side.
	float breeze = texture(noise_map, p * 0.043 + 0.002 * t).r;
	slope *= ripples * (0.35 + 1.3 * smoothstep(0.35, 0.7, breeze)) * 2.0;

	if (drops > 0.0) {
		for (int layer = 0; layer < 3; layer++) {
			float cell_m = 1.7 + float(layer) * 0.45;
			float period = 1.0 / max(drops * cell_m * cell_m / 3.0, 0.001);
			vec2 q = p + float(layer) * 7.3;
			vec2 base = floor(q / cell_m);
			for (int k = 0; k < 9; k++) {
				vec2 cell = base + vec2(float(k % 3) - 1.0, float(k / 3) - 1.0);
				vec3 l = lot(cell + float(layer) * 31.0);
				float phase = t / period + l.z;
				vec3 now = lot(cell + floor(phase) * 13.7 + float(layer) * 91.0);
				float age = fract(phase) * period;
				if (age < 2.6) {
					slope += ring_slope(q - (cell + 0.15 + 0.7 * now.xy) * cell_m, age, 0.42, 0.075, 0.55) * 0.22 * (0.4 + 0.6 * now.z);
				}
			}
		}
	}
	for (int k = 0; k < ring_count; k++) {
		float age = t - rings[k].z;
		if (age > 0.0) {
			slope += ring_slope(p - rings[k].xy, age, 1.1, 0.34, 9.0) * rings[k].w;
		}
	}

	vec3 normal = normalize(vec3(-slope.x, 1.0, -slope.y));
	vec3 view = normalize(CAMERA_POSITION_WORLD - world);
	float facing = clamp(dot(normal, view), 0.0, 1.0);
	float share = mirror_least + (1.0 - mirror_least) * pow(1.0 - facing, 5.0);

	// A slope along the view moves what is mirrored up and down by twice its angle, one across it
	// moves it aside, but much less where one looks at the water from low down.
	vec2 to_eye = normalize(view.xz + vec2(1e-5));
	float along = dot(slope, to_eye);
	float aside = dot(slope, vec2(to_eye.y, -to_eye.x)) * max(view.y, 0.12);
	vec2 scale = vec2(PROJECTION_MATRIX[0][0], abs(PROJECTION_MATRIX[1][1]));
	vec2 at = vec2(1.0 - SCREEN_UV.x, SCREEN_UV.y);
	float grain = fract(52.9829189 * fract(dot(FRAGCOORD.xy, vec2(0.06711056, 0.00583715))));
	vec3 seen = vec3(0.0);
	float total = 0.0;
	for (int i = 0; i < 14; i++) {
		float x = (float(i) + grain) / 14.0 * 2.0 - 1.0;
		float weight = exp(-x * x * 2.5);
		vec2 bend = vec2(aside + blur * 0.35 * sin(float(i) * 2.4) * max(view.y, 0.12), along + blur * x * 1.6);
		vec2 place = clamp(at + bend * scale * vec2(-1.0, 1.0), vec2(0.001), vec2(0.999));
		seen += textureLod(mirror, place, 0.0).rgb * weight;
		total += weight;
	}
	seen /= total;

	vec3 below = vec3(0.0);
	if (clear_after_1m.g > 0.0) {
		vec2 through = SCREEN_UV + slope * vec2(0.05, 0.03);
		float depth = textureLod(depth_map, through, 0.0).r;
		vec4 behind = INV_PROJECTION_MATRIX * vec4(through * 2.0 - 1.0, depth, 1.0);
		float thickness = VERTEX.z - behind.z / behind.w;
		if (thickness < 0.0) {
			through = SCREEN_UV;
			depth = textureLod(depth_map, through, 0.0).r;
			behind = INV_PROJECTION_MATRIX * vec4(through * 2.0 - 1.0, depth, 1.0);
			thickness = max(VERTEX.z - behind.z / behind.w, 0.0);
		}
		below = textureLod(screen, through, 0.0).rgb * pow(clear_after_1m, vec3(thickness * 2.0));
	}

	NORMAL = normalize((VIEW_MATRIX * vec4(normal, 0.0)).xyz);
	ALBEDO = body_color * (1.0 - share);
	ROUGHNESS = 0.09;
	// The lamps show in the mirrored picture.
	SPECULAR = 0.0;
	EMISSION = seen * share * mirror_strength + below * (1.0 - share);
}
