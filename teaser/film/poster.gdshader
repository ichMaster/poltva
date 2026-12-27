shader_type canvas_item;
render_mode unshaded;
// The poster of the owner, menu/poster.jpg, in the last shot. It rules the picture up to the sluice at its left,
// and there it passes into it over a wide way. Its left side, where only the tunnel is, is drawn out for that.

// In shares of the width on the screen: by how much the poster is wider than it is, and where that ends.
uniform float wider : hint_range(0.0, 0.5) = 0.14;
uniform float drawn_out_until : hint_range(0.0, 1.0) = 0.42;
// From the left edge to these places the picture behind it goes and the poster comes.
uniform float gone_at : hint_range(0.0, 1.0) = 0.33;
uniform float full_at : hint_range(0.0, 1.0) = 0.42;
// Its lamps burn with the lamp of the shot, and all of it gets dark with them.
uniform float light = 1.0;
uniform float brighter = 1.45;

float soft(float until, float x) {
	float t = clamp(x / until, 0.0, 1.0);
	return t * t * t * (t * (t * 6.0 - 15.0) + 10.0);
}

void fragment() {
	// More and more drawn out towards the left edge, and without a step where it begins.
	float rest = max(drawn_out_until - UV.x, 0.0) / drawn_out_until;
	float x = UV.x - wider * (1.0 - rest * rest);
	vec3 color = texture(TEXTURE, vec2(x / (1.0 - wider), UV.y)).rgb;
	float lamps = smoothstep(0.25, 0.7, dot(color, vec3(0.3, 0.6, 0.1)));
	// The look of the film makes the corners darker. This gives the poster back what it has lost.
	color *= brighter * mix(light, light * light, lamps);
	float covers = soft(gone_at, UV.x);
	COLOR = vec4(color * soft(full_at, UV.x) / max(covers, 0.0001), covers);
}
