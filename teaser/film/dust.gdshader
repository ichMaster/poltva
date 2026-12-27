shader_type spatial;
// Falling dust: small soft clouds that lose speed in the air, and crumbs that do not.
render_mode blend_mix, depth_draw_never, cull_disabled, specular_disabled;

uniform float time_s = 0.0;
uniform float falls_m = 12.0;

varying float seen;
varying float grain;

void vertex() {
	float age = time_s - INSTANCE_CUSTOM.x;
	float lot = INSTANCE_CUSTOM.w;
	grain = step(0.72, INSTANCE_CUSTOM.z);
	float slow = INSTANCE_CUSTOM.y;
	// Crumbs fall freely, dust soon falls at an even speed.
	float fallen = mix(slow * (age - 0.35 * (1.0 - exp(-age / 0.35))), 4.7 * age * age, grain);
	vec3 place = MODEL_MATRIX[3].xyz - vec3(0.0, fallen, 0.0);
	place.xz += vec2(sin(lot * 40.0 + age * 1.3), cos(lot * 70.0 + age * 1.1)) * 0.10 * age * (1.0 - grain);
	float size = mix(mix(0.05, 0.30, lot) * (0.5 + 0.9 * max(age, 0.0)), 0.022, grain);
	vec2 stretch = mix(vec2(1.0, 1.7), vec2(1.0, 1.0 + 5.0 * clamp(age, 0.0, 1.0)), grain);
	vec3 side = normalize(cross(INV_VIEW_MATRIX[2].xyz, vec3(0.0, 1.0, 0.0)));
	vec3 corner = place + (-side * VERTEX.x * stretch.x + vec3(0.0, 1.0, 0.0) * VERTEX.y * stretch.y) * size;
	seen = step(0.0, age) * smoothstep(0.0, 0.12, age) * smoothstep(falls_m, falls_m * 0.8, fallen) * mix(0.10, 0.85, grain) * (1.0 - 0.5 * clamp(age * 0.4, 0.0, 1.0) * (1.0 - grain));
	VERTEX = (inverse(MODEL_MATRIX) * vec4(seen > 0.0 ? corner : place, 1.0)).xyz;
	NORMAL = (inverse(MODEL_MATRIX) * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
}

void fragment() {
	float r = length(UV - 0.5) * 2.0;
	ALBEDO = vec3(0.42, 0.37, 0.30);
	ROUGHNESS = 1.0;
	BACKLIGHT = vec3(0.5);
	ALPHA = seen * smoothstep(1.0, mix(0.0, 0.6, grain), r);
}
