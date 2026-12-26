// The picture behind the main menu: the hall as the player first sees it, a still picture whose
// water and lamps move a little. The left side is dark, because the entries stand there.
shader_type canvas_item;

/** The colour of the first screen, into which the picture fades. */
uniform vec3 dark : source_color = vec3(0.02, 0.02, 0.018);
/** How far the picture is moved to the right, as a share of its width. */
uniform float moved : hint_range(0.0, 0.5) = 0.16;
/** From the first to the second of these places across the screen the picture comes out of the dark. */
uniform vec2 dark_until = vec2(0.12, 0.62);
/** The canal in the picture: the point in which its edges meet, and where they reach the lower edge. */
uniform vec2 canal_end = vec2(0.475, 0.535);
uniform vec2 canal_sides = vec2(0.07, 0.865);
/** How far the water moves the lights on it, as a share of the picture. */
uniform float ripples : hint_range(0.0, 0.02) = 0.0045;
/** How much the lamps grow dimmer and brighter. */
uniform float flicker : hint_range(0.0, 0.5) = 0.1;
/** 0 before the picture has come, 1 when it is there. */
uniform float shown : hint_range(0.0, 1.0) = 1.0;

// Waves that run toward the viewer and never repeat visibly.
float wave(vec2 at, float time) {
	return sin(at.x * 7.0 + at.y * 31.0 - time * 1.7) * 0.5
			+ sin(at.x * -11.0 + at.y * 47.0 - time * 2.3) * 0.3
			+ sin(at.x * 23.0 + at.y * 13.0 - time * 1.1) * 0.2;
}

void fragment() {
	vec2 at = vec2(UV.x - moved, UV.y);
	// 0 at the far end of the canal, 1 at the lower edge of the picture.
	float near = clamp((at.y - canal_end.y) / (1.0 - canal_end.y), 0.0, 1.0);
	vec2 sides = mix(vec2(canal_end.x), canal_sides, near);
	float edge = mix(0.004, 0.05, near);
	float water = smoothstep(sides.x, sides.x + edge, at.x) * (1.0 - smoothstep(sides.y - edge, sides.y, at.x))
			* smoothstep(0.0, 0.08, near);
	// On the water as it lies there, so the waves grow toward the viewer.
	vec2 surface = vec2((at.x - canal_end.x) / max(near, 0.05), 1.0 / max(near, 0.05));
	float height = wave(surface, TIME);
	vec2 bent = at + vec2(height, wave(surface.yx, TIME * 0.8)) * ripples * water * mix(0.3, 1.0, near);
	vec3 color = textureLod(TEXTURE, clamp(bent, 0.0, 1.0), 0.0).rgb;
	float light = dot(color, vec3(0.3, 0.6, 0.1));
	color *= 1.0 + water * height * 0.35 * smoothstep(0.1, 0.5, light);
	// Each side of the hall flickers in its own time.
	float beat = sin(TIME * 2.1 + at.x * 5.0) * 0.5 + sin(TIME * 5.3 + at.x * 9.0) * 0.3 + sin(TIME * 0.7) * 0.4;
	color *= 1.0 + flicker * beat * smoothstep(0.12, 0.6, light) * (1.0 - water);
	float seen = smoothstep(dark_until.x, dark_until.y, UV.x);
	seen *= 1.0 - 0.55 * smoothstep(0.55, 1.05, distance(UV, vec2(0.66, 0.5)));
	COLOR = vec4(mix(dark, color, seen * shown), 1.0);
}
