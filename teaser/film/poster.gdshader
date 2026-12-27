shader_type canvas_item;
render_mode unshaded;
// The poster of the owner, menu/poster.jpg, in the last shot. Its left edge passes into the picture behind it.

uniform float left_until : hint_range(0.0, 1.0) = 0.40;
// Its lamps burn with the lamp of the shot, and all of it gets dark with them.
uniform float light = 1.0;
uniform float brighter = 1.45;

void fragment() {
	vec3 color = texture(TEXTURE, UV).rgb;
	float lamps = smoothstep(0.25, 0.7, dot(color, vec3(0.3, 0.6, 0.1)));
	// The look of the film makes the corners darker. This gives the poster back what it has lost.
	color *= brighter * mix(light, light * light, lamps);
	COLOR = vec4(color, smoothstep(0.0, left_until, UV.x));
}
