shader_type spatial;
render_mode diffuse_lambert, cull_disabled;
// Heavy water that falls: dark and smooth where it leaves the hole, white and torn further down.
// It is opaque and has holes where it tears, because a large transparent sheet would cost too much.
// The same water makes the boiling foam where the jet meets the surface.
// UV: metres around and along the water. UV2: x how torn it is, y how near an edge, both 0 to 1.
// CUSTOM0: in the jet, where the point lies when only the rest of it runs, and in w how far along.

uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
uniform sampler2D relief_map : filter_linear_mipmap, repeat_enable;
uniform vec3 water_color : source_color = vec3(0.13, 0.15, 0.1);
uniform vec3 foam_color : source_color = vec3(0.54, 0.56, 0.49);
// How far the water has run, in metres. Dam sets it.
uniform float flow = 0.0;
// How much of the jet runs: 1 all of it, 0 only the rest. Dam sets it.
uniform float full : hint_range(0.0, 1.0) = 1.0;
// How far the surface heaves, in metres.
uniform float heave = 0.16;
// Lengths of the streaks along the water, in metres.
uniform float streak_m = 5.0;

varying vec2 torn;

void vertex() {
	torn = UV2;
	VERTEX = mix(CUSTOM0.xyz, VERTEX, full);
	UV.y = mix(CUSTOM0.w, UV.y, full);
	float lump = textureLod(noise_map, vec2(UV.x * 0.21, (UV.y - flow) * 0.17), 0.0).r;
	float ripple = textureLod(noise_map, vec2(UV.x * 0.55 + 0.3, (UV.y - flow * 1.1) * 0.4), 0.0).g;
	VERTEX += NORMAL * ((lump - 0.5) * 2.0 + (ripple - 0.5)) * heave * mix(0.2, 1.0, full) * (0.35 + torn.x);
}

void fragment() {
	// Two layers of streaks run at different speeds, so no pattern is seen to repeat.
	vec4 broad = texture(noise_map, vec2(UV.x * 0.8, (UV.y - flow) / streak_m));
	vec4 fine = texture(noise_map, vec2(UV.x * 2.6 + 0.4, (UV.y - flow * 1.25) / streak_m * 1.7));
	vec4 relief = texture(relief_map, vec2(UV.x * 1.4, (UV.y - flow * 1.1) * 0.35));
	float strands = broad.r * 0.55 + fine.g * 0.45;
	if (strands + relief.b * 0.12 < torn.y * 0.62 + torn.x * torn.y * 0.18) {
		discard;
	}
	float white = smoothstep(0.62 - 0.38 * torn.x, 0.86 - 0.36 * torn.x, strands + relief.b * 0.22);
	vec3 slope = (relief.xyz * 2.0 - 1.0) * (0.35 + 0.35 * white);
	NORMAL = normalize(NORMAL + slope.x * TANGENT + slope.y * BINORMAL);
	ALBEDO = mix(water_color, foam_color, white) * clamp(0.2 + 0.55 * fine.a + 0.75 * relief.b, 0.25, 1.15);
	ROUGHNESS = mix(0.16, 0.85, white);
	SPECULAR = mix(0.6, 0.3, white);
	// White water passes light on from drop to drop.
	BACKLIGHT = foam_color * white * 0.35;
}
