shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, diffuse_lambert, shadows_disabled;
// Water that is drawn to an overflow and runs over its lip: dark and smooth, with threads of foam
// that come together, get faster and tear at the bars. OverflowWater makes the sheet and says what
// UV and UV2 hold. It lies over the surface of the water, which knows nothing of the overflow.

uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
uniform sampler2D relief_map : filter_linear_mipmap, repeat_enable;
uniform vec3 water_color : source_color = vec3(0.1, 0.13, 0.08);
uniform vec3 foam_color : source_color = vec3(0.6, 0.6, 0.5);
// Light that is there without a lamp, as on the surface of the water around it.
uniform vec3 own_light : source_color = vec3(0.42, 0.45, 0.42);
// How far the water has run, in metres at the lip, and how much of it runs, 0 to 1. Overflow sets them.
uniform float flow = 0.0;
uniform float amount : hint_range(0.0, 1.0) = 1.0;
// The bars: how far apart, the first one from the middle, and how far behind the face of the wall.
uniform float bar_gap_m = 0.2167;
uniform float bars_at_m = 0.13;
// The fan is drawn so much nearer to the eye, or the waves of the surface would cover it.
uniform float nearer_m = 0.35;

varying float after_wall;

void vertex() {
	after_wall = -VERTEX.z;
	vec3 to_eye = (inverse(MODEL_MATRIX) * vec4(CAMERA_POSITION_WORLD, 1.0)).xyz - VERTEX;
	VERTEX += to_eye / max(length(to_eye), 0.01) * nearer_m * smoothstep(0.0, 0.6, -after_wall);
}

void fragment() {
	vec4 broad = texture(noise_map, vec2(UV.x * 0.62, (UV.y - flow) * 0.16));
	vec4 fine = texture(noise_map, vec2(UV.x * 1.9 + 0.4, (UV.y - flow * 1.12) * 0.42));
	vec4 relief = texture(relief_map, vec2(UV.x * 1.3, (UV.y - flow) * 0.5));
	float strands = broad.r * 0.55 + fine.g * 0.45 + relief.b * 0.12;
	float foam = UV2.y * mix(0.35, 1.0, amount);
	float white = smoothstep(0.86 - 0.36 * foam, 1.04 - 0.36 * foam, strands) * step(0.01, UV2.y);
	// Behind each bar the water closes again in a white seam.
	float behind = after_wall - bars_at_m;
	float to_bar = abs(fract(UV.x / bar_gap_m + 0.5) - 0.5) * bar_gap_m;
	float seam = smoothstep(0.022 + 0.06 * clamp(behind, 0.0, 1.0), 0.0, to_bar) * smoothstep(-0.05, 0.02, behind) * exp(-max(behind, 0.0) * 1.1);
	white = max(white, seam * smoothstep(0.3, 0.6, strands) * amount);
	vec3 slope = (relief.xyz * 2.0 - 1.0) * (0.25 + 0.35 * white);
	NORMAL = normalize(NORMAL + slope.x * TANGENT + slope.y * BINORMAL);
	vec3 color = mix(water_color, foam_color * (0.6 + 0.5 * fine.a), white);
	ALBEDO = color;
	EMISSION = color * own_light * mix(0.25, 0.6, white);
	ROUGHNESS = mix(0.14, 0.85, white);
	SPECULAR = mix(0.6, 0.3, white);
	ALPHA = max(UV2.x, white * smoothstep(0.0, 0.25, UV2.y)) * smoothstep(0.0, 0.2, amount);
}
