// What eyes under the surface see: murky green water that hides everything after a few metres,
// specks of silt, and the surface from below. There the hall shows only through a round window
// overhead; farther out the surface mirrors the murk.
//
// It is one picture over the whole screen, and WaterSurface shows it only while the eyes are
// under water or just above it. Every pixel asks for itself whether it starts under water: on the
// near plane of the camera, against the waves of the surface. So the water line passes through
// the picture when she goes under, and nothing changes at once.
shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, shadows_disabled, fog_disabled, skip_vertex_transform;

#include "res://shaders/water_waves.gdshaderinc"

/** The same numbers as in water_surface.gd. */
const int MAX_LAMPS = 32;
const int MAX_ZONE_LAMPS = 8;

group_uniforms driven_by_the_script;
uniform float water_height = 0.0;
uniform float flow_distance = 0.0;
uniform float pool_distance = 0.0;
uniform float agitation : hint_range(0.0, 1.0) = 0.0;
uniform float flood : hint_range(0.0, 1.0) = 0.0;
uniform vec4 lamps[MAX_LAMPS + MAX_ZONE_LAMPS];
uniform int lamp_count = 0;
uniform vec3 lamp_color : source_color = vec3(1.0, 0.72, 0.38);
uniform int zone_lamp_count = 0;
uniform vec3 zone_lamp_color : source_color = vec3(1.0, 0.72, 0.38);
uniform vec2 hall_ends = vec2(-26.5, 29.0);
uniform bool has_spot = false;
uniform vec3 spot_light = vec3(0.0);
uniform vec4 spot_place = vec4(0.0, 0.0, 0.0, 1.0);
uniform vec4 spot_direction = vec4(0.0, 0.0, -1.0, 1.0);

group_uniforms look;
uniform vec3 murk_color : source_color = vec3(0.17, 0.25, 0.165);
/** Light lost per metre. Less than in water.gdshader, or she would not see her hands. */
uniform float murkiness = 1.4;
uniform vec3 base_light : source_color = vec3(0.30, 0.33, 0.30);
/** Light of the lamps on the water, and of her own lamp in it. */
uniform float lamp_haze : hint_range(0.0, 4.0) = 0.9;
uniform float spot_haze : hint_range(0.0, 1.0) = 0.05;
uniform float ripple_slope = 0.12;
uniform vec3 speck_color : source_color = vec3(0.38, 0.40, 0.29);

uniform sampler2D ripple_texture : filter_linear_mipmap, repeat_enable, hint_default_black;
uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap, repeat_disable;

/** The place of the pixel on the near plane. */
varying vec3 start;
varying vec3 light;


void vertex() {
	// The near plane has the depth 1, because Godot's depth runs from 1 to 0.
	vec4 near_corner = INV_PROJECTION_MATRIX * vec4(VERTEX.xy, 1.0, 1.0);
	POSITION = vec4(VERTEX.xy, 1.0, 1.0);
	VERTEX = near_corner.xyz / near_corner.w;
	start = (INV_VIEW_MATRIX * vec4(VERTEX, 1.0)).xyz;

	bool in_hall = start.z > hall_ends.x && start.z < hall_ends.y;
	float haze = 0.0;
	int first = in_hall ? 0 : MAX_LAMPS;
	int last = in_hall ? lamp_count : MAX_LAMPS + zone_lamp_count;
	for (int i = first; i < last; i++) {
		vec3 way = lamps[i].xyz - start;
		haze += lamps[i].w / (dot(way, way) + 0.3);
	}
	light = base_light + (in_hall ? lamp_color : zone_lamp_color) * haze * lamp_haze;
}


float random(vec3 cell) {
	vec3 mixed = fract(cell * vec3(0.1031, 0.1030, 0.0973));
	mixed += dot(mixed, mixed.yzx + 33.33);
	return fract((mixed.x + mixed.y) * mixed.z);
}


/** Specks of silt that hang in the water at one distance from the eyes. */
float specks(vec3 place, float size) {
	const float CELL = 0.05;
	vec3 cell = floor(place / CELL);
	float kind = random(cell);
	vec3 middle = 0.2 + 0.6 * vec3(kind, fract(kind * 17.0), fract(kind * 41.0));
	float away = distance(place / CELL - cell, middle) * CELL;
	return (1.0 - smoothstep(size * 0.3, size, away)) * step(0.7, fract(kind * 7.0));
}


void fragment() {
	float rough = max(agitation, flood * 0.75);
	float carried = start.z > hall_ends.x ? flow_distance : pool_distance;
	float below = water_height + long_waves(start.xz).z - start.y;
	vec3 ray = normalize(start - CAMERA_POSITION_WORLD);
	float forward = dot(ray, -INV_VIEW_MATRIX[2].xyz);
	float scene = PROJECTION_MATRIX[3][2]
			/ (textureLod(depth_texture, SCREEN_UV, 0.0).r + PROJECTION_MATRIX[2][2]) / forward;
	float to_surface = ray.y > 0.0001 ? max(below, 0.0) / ray.y : 1000.0;
	float path = min(scene, to_surface);

	// The surface from below: a window to the hall overhead, and a dim mirror around it.
	vec3 place = start + ray * to_surface;
	bool sees_surface = to_surface < scene;
	vec2 slope = vec2(0.0);
	if (sees_surface) {
		vec2 at = place.xz - vec2(0.0, carried);
		vec2 fine = textureLod(ripple_texture, at / 1.7 + vec2(0.01, 0.02) * seconds, to_surface * 0.4).xy;
		vec2 coarse = textureLod(ripple_texture, at / 5.3 - vec2(0.02, 0.01) * seconds, 0.0).yx;
		slope = (fine + coarse - 1.0) * 4.0 * ripple_slope * mix(0.7, 1.5, rough);
	}
	// Overhead the hall shows through the surface; beyond this angle light no longer leaves the
	// water, and the surface mirrors what lies in it. Everything wavers a little.
	float steep = dot(ray, normalize(vec3(-slope.x, 1.0, -slope.y)));
	float window = sees_surface ? smoothstep(0.60, 0.76, steep) : 1.0;
	vec2 seen_at = SCREEN_UV + (sees_surface ? slope * 0.18
			: vec2(sin(SCREEN_UV.y * 21.0 + seconds * 1.7), sin(SCREEN_UV.x * 17.0 + seconds * 1.3)) * 0.0025);
	if (window < 0.5) {
		vec4 mirrored = PROJECTION_MATRIX * (VIEW_MATRIX * vec4(place + vec3(ray.x, -ray.y, ray.z) * 0.7, 1.0));
		seen_at = mirrored.xy / mirrored.w * 0.5 + 0.5 + slope * 0.1;
	}
	vec3 seen = textureLod(screen_texture, seen_at, 1.0 + min(path, 3.0) * 0.6).rgb;

	vec3 murk = murk_color * light * (0.85 + 0.45 * ray.y);
	if (sees_surface) {
		seen = mix(mix(murk * 1.4, seen, 0.4), seen + light * 0.10, window);
		// The rim of the window glitters where the waves tilt it toward the lamps.
		seen += light * 0.35 * smoothstep(0.08, 0.0, abs(steep - 0.70));
	}
	if (has_spot) {
		float rim = clamp((1.0 - dot(ray, spot_direction.xyz)) * spot_direction.w, 0.0, 1.0);
		murk += spot_light * murk_color * spot_haze * (1.0 - rim);
	}
	vec3 color = mix(murk, seen, exp(-murkiness * path));

	for (int i = 0; i < 3; i++) {
		float distance_to = 0.22 + 0.33 * float(i);
		if (distance_to < path) {
			vec3 hanging = start + ray * distance_to - vec3(0.02 * sin(seconds * 0.4), -0.01 * seconds, carried);
			float speck = specks(hanging, 0.0022 + 0.0012 * float(i));
			color = mix(color, speck_color * (light + (has_spot ? spot_light * 0.15 : vec3(0.0))), speck * 0.45);
		}
	}

	// The water line on the eyes: a thin dark rim, and above it nothing.
	float line = smoothstep(0.0, 0.0008, below);
	ALBEDO = color * mix(0.35, 1.0, smoothstep(0.0002, 0.0022, below));
	ALPHA = line;
}
