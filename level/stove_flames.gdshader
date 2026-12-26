shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, depth_draw_never, shadows_disabled, fog_disabled;
// Flames on upright sheets of the model small_things.glb. The colour of a corner says where on its
// sheet it is: r across and g up, both 0 to 1, and b which flame it is. The light is added, so what
// is thin is not seen. Stove sets the strength.

uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
uniform vec3 hot_color : source_color = vec3(1.0, 0.78, 0.36);
uniform vec3 cool_color : source_color = vec3(0.95, 0.26, 0.04);
uniform float energy = 1.5;
// 0 when the fire is out, 1 when it burns as always.
uniform float strength = 1.0;
// How fast the flames rise, in heights of a sheet per second.
uniform float rise = 0.9;

varying vec3 place;

void vertex() {
	place = COLOR.rgb;
	// The tips lean to and fro, each flame at its own time.
	float lean = sin(TIME * 3.1 + place.b * 40.0) * 0.6 + sin(TIME * 7.7 + place.b * 90.0) * 0.4;
	VERTEX.x += lean * 0.022 * place.g * place.g;
}

void fragment() {
	float across = place.r * 2.0 - 1.0;
	float up = place.g;
	vec2 own = vec2(place.b * 7.3, place.b * 3.1);
	float slow = texture(noise_map, own + vec2(place.r * 0.22, up * 0.30 - TIME * rise * 0.30)).r;
	float fast = texture(noise_map, own.yx + vec2(place.r * 0.45, up * 0.42 - TIME * rise * 0.62)).a;
	// Tongues: narrower toward the tip, and torn by what rises through them.
	float bent = across + (slow - 0.5) * 1.5 * up;
	float width = mix(0.95, 0.12, pow(up, 0.75));
	float body = 1.0 - smoothstep(width * 0.35, width, abs(bent));
	float top = (0.42 + 1.05 * (slow - 0.25)) * (0.55 + 0.45 * strength);
	body *= 1.0 - smoothstep(top - 0.22, top + 0.18, up + (fast - 0.5) * 0.35);
	body *= smoothstep(0.0, 0.08, up) * smoothstep(1.0, 0.86, up);
	float heat = body * (1.0 - up * 0.75) * (0.65 + 0.7 * fast);
	ALBEDO = mix(cool_color, hot_color, smoothstep(0.25, 0.85, heat)) * energy * strength;
	ALPHA = body * (0.45 + 0.55 * heat);
}
