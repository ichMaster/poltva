// The poster beside the entries of the main menu. At its left edge it passes into the picture of the hall
// behind it, and at the top too if the screen is higher than the poster. Its lamps grow a little dimmer and
// brighter.
shader_type canvas_item;

/** The colour of the first screen, out of which it comes. */
uniform vec3 dark : source_color = vec3(0.02, 0.02, 0.018);
/** Up to these shares of the width and of the height it passes into what is behind it. */
uniform float left_until : hint_range(0.0, 1.0) = 0.42;
uniform float top_until : hint_range(0.0, 1.0) = 0.0;
/** How much the lamps grow dimmer and brighter. */
uniform float flicker : hint_range(0.0, 0.5) = 0.12;
/** 0 before the picture has come, 1 when it is there. */
uniform float shown : hint_range(0.0, 1.0) = 1.0;

void fragment() {
	vec3 color = texture(TEXTURE, UV).rgb;
	float light = dot(color, vec3(0.3, 0.6, 0.1));
	// Each lamp flickers in its own time. Her skin is lit by them, but stays still.
	float beat = sin(TIME * 2.1 + UV.x * 23.0) * 0.5 + sin(TIME * 5.3 + UV.x * 41.0) * 0.3 + sin(TIME * 0.7 + UV.y * 9.0) * 0.4;
	color *= 1.0 + flicker * beat * smoothstep(0.35, 0.75, light);
	float seen = smoothstep(0.0, left_until, UV.x) * smoothstep(0.0, max(top_until, 0.0001), UV.y);
	COLOR = vec4(mix(dark, color, shown), seen);
}
