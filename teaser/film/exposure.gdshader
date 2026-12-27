shader_type canvas_item;
render_mode unshaded, blend_mix;
// Lays an exposure over the mean of those before it: with 1/1, 1/2, 1/3 … all of them count the same.

uniform float weight = 1.0;

void fragment() {
	COLOR = vec4(texture(TEXTURE, UV).rgb, weight);
}
