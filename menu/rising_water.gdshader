// The water of the loading screen. It rises with the loading and mirrors one lamp, which hangs
// above the picture.
shader_type canvas_item;

/** How high the water stands, from 0 to 1. */
uniform float level : hint_range(0.0, 1.0) = 0.0;
/** Where its surface is for 0 and for 1, as a share of the height of the screen from the top. */
uniform vec2 surface_at = vec2(0.95, 0.72);
uniform vec3 dark : source_color = vec3(0.02, 0.02, 0.018);
uniform vec3 water : source_color = vec3(0.05, 0.085, 0.066);
uniform vec3 edge : source_color = vec3(0.2, 0.25, 0.2);
uniform vec3 lamp : source_color = vec3(1.0, 0.7, 0.38);
/** Where the lamp hangs across the screen, how wide its light lies on the water, and how strong. */
uniform vec3 light = vec3(0.72, 0.05, 0.85);

float random(vec2 cell) {
	return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
}

// Smooth noise from 0 to 1.
float noise(vec2 at) {
	vec2 cell = floor(at);
	vec2 part = smoothstep(0.0, 1.0, at - cell);
	return mix(
		mix(random(cell), random(cell + vec2(1.0, 0.0)), part.x),
		mix(random(cell + vec2(0.0, 1.0)), random(cell + vec2(1.0, 1.0)), part.x), part.y);
}

void fragment() {
	float line = fwidth(UV.y);
	float top = mix(surface_at.x, surface_at.y, level);
	top += (noise(vec2(UV.x * 7.0 + TIME * 0.25, TIME * 0.2)) - 0.5) * 0.004;
	float depth = UV.y - top;
	vec3 below = mix(water, dark, smoothstep(0.0, 0.3, depth));
	// The surface as it lies there: the way to a point on it grows toward the edge.
	float away = pow(max(depth, 0.0) + 0.035, -0.8);
	vec2 at = vec2((UV.x - light.x) * away * 3.0, away * 3.2);
	float ripples = noise(at * vec2(3.0, 1.0) + vec2(TIME * 0.2, TIME * 0.9)) * 0.6
			+ noise(at * vec2(7.0, 2.3) + vec2(-TIME * 0.3, TIME * 1.6)) * 0.4;
	// Ripples throw the light to the sides, the nearer the farther.
	float across = (UV.x - light.x) / (light.y * (0.55 + depth * 5.0));
	float glints = smoothstep(0.5, 0.68, ripples - abs(across) * 0.13) * exp(-across * across * 0.7);
	below += lamp * light.z * glints * exp(-depth * 4.0) * smoothstep(0.0, 0.01, depth);
	below += lamp * 0.03 * exp(-across * across * 0.25) * exp(-depth * 6.0);
	below = mix(below, edge, (1.0 - smoothstep(0.0, line * 2.5, depth)) * 0.6);
	// A little noise, because so dark a glow would show steps.
	vec2 from_lamp = vec2((UV.x - light.x) * 1.8, UV.y + 0.12);
	vec3 above = dark + lamp * 0.045 * exp(-dot(from_lamp, from_lamp) * 4.0) + (random(FRAGCOORD.xy) - 0.5) / 255.0;
	COLOR = vec4(mix(above, below, smoothstep(-line, line, depth)), 1.0);
}
