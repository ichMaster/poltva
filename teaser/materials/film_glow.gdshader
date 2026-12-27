shader_type spatial;
render_mode unshaded, cull_disabled;
// What gives light itself: panes with a lamp behind them, flames in their glass, embers. The colour comes
// from the model, the strength from the material. Panes are uneven and dirty.

uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
uniform vec3 tone : source_color = vec3(1.0, 0.62, 0.27);
uniform float strength = 3.0;
uniform float dirt : hint_range(0.0, 1.0) = 0.5;
uniform float flicker : hint_range(0.0, 1.0) = 0.06;

void fragment() {
	vec4 patches = texture(noise_map, UV * 0.55);
	vec4 fine = texture(noise_map, UV * 2.3 + 0.3);
	float phase = dot(NODE_POSITION_WORLD, vec3(1.7, 2.3, 3.1));
	float flame = 1.0 + flicker * (sin(TIME * 7.3 + phase) * 0.5 + sin(TIME * 12.7 + phase * 1.7) * 0.3 + sin(TIME * 3.1 + phase) * 0.4);
	ALBEDO = tone * COLOR.rgb * strength * flame * mix(1.0, (0.15 + 1.3 * patches.r) * (0.6 + 0.7 * fine.g), dirt);
}
