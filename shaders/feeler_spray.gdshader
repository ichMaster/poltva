shader_type spatial;
render_mode skip_vertex_transform, blend_mix, cull_disabled, depth_draw_never, shadows_disabled;
// Drops that fly when a feeler breaks out of the water or falls back into it. FeelerTraces writes a
// splash only when it begins, and here its drops rise and fall.

const int SPLASHES = 4;

group_uniforms driven_by_the_script;
/** Where in the world, at the surface, and the second at which it began. */
uniform vec4 splashes[SPLASHES];
/** Which way most of it goes, x and z, how fast, in metres per second, and how wide it is, in metres. */
uniform vec4 throws[SPLASHES];
uniform float now = 0.0;

group_uniforms look;
uniform float lasts_s = 1.1;
uniform float drop_m = 0.011;
uniform float exposure_s = 0.022;
uniform vec3 color : source_color = vec3(0.62, 0.68, 0.62);
uniform float strength : hint_range(0.0, 1.0) = 0.5;

varying flat float fades;

float value_at(float number) {
	return fract(sin(number * 78.233) * 43758.5453);
}

void vertex() {
	int splash = int(UV2.x + 0.5);
	float drop = UV2.y;
	float seconds = now - splashes[splash].w;
	vec4 way = throws[splash];
	float turn = value_at(drop + 1.0) * TAU;
	vec2 out_way = vec2(cos(turn), sin(turn));
	// Those thrown up most steeply are the fastest ones.
	float quick = 0.35 + 0.65 * value_at(drop + 17.0);
	vec3 speed = vec3(out_way.x * 0.42 + way.x * 0.6, 0.0, out_way.y * 0.42 + way.y * 0.6) * quick * way.z;
	speed.y = (0.45 + 0.75 * value_at(drop + 31.0)) * way.z;
	vec3 place = splashes[splash].xyz + vec3(out_way.x, 0.0, out_way.y) * way.w * value_at(drop + 53.0);
	place += speed * seconds - vec3(0.0, 4.9, 0.0) * seconds * seconds;
	speed.y -= 9.8 * seconds;
	bool flies = seconds >= 0.0 && seconds < lasts_s && way.z > 0.0 && place.y > splashes[splash].y - 0.6;
	fades = 1.0 - smoothstep(0.55, 1.0, seconds / lasts_s);
	vec3 seen_at = (VIEW_MATRIX * vec4(place, 1.0)).xyz;
	vec3 streak = (VIEW_MATRIX * vec4(speed * exposure_s, 0.0)).xyz;
	float size = drop_m * (0.5 + 1.1 * value_at(drop + 71.0)) * (flies ? 1.0 : 0.0);
	vec3 along = normalize(streak + vec3(0.0, 1e-4, 0.0));
	vec3 across = normalize(cross(along, seen_at) + vec3(1e-5, 0.0, 0.0));
	VERTEX = seen_at + across * (UV.x - 0.5) * size + along * (UV.y - 0.5) * (flies ? size + length(streak) : 0.0);
	NORMAL = normalize(-seen_at);
}

void fragment() {
	float across = 1.0 - abs(UV.x * 2.0 - 1.0);
	float along = 1.0 - abs(UV.y * 2.0 - 1.0);
	ALBEDO = color;
	ROUGHNESS = 0.25;
	SPECULAR = 0.6;
	ALPHA = across * smoothstep(0.0, 0.4, along) * strength * fades;
}
