// Surface of the canal: murky green water that flows toward +z and mirrors the lamps.
//
// The surface is a flat plane, and the ripples live in the normals. They move only with
// flow_distance, which WaterSurface advances. The hall's reflection is traced through the
// depth buffer. Lamps are too small for that trace and hang too high for their light range
// to reach the water, so their glints and their light in the water are computed here from
// the lamp list. The shader is unshaded because the engine's own light loop would double
// the cost of the water.
//
// The station lamps light only the water of the hall. The water of the other zones takes the
// few lamps near the camera instead, because the shader does not see the walls between them.
// The lamp that the player carries lights the water of all zones, with the cone and the fading
// that the engine gives it on everything else, but without its shadow. It is so near the eyes
// that they see hardly any of the places it does not reach.
shader_type spatial;
render_mode unshaded, depth_draw_always, cull_disabled;

/** The same numbers as in water_surface.gd. */
const int MAX_LAMPS = 32;
const int MAX_ZONE_LAMPS = 8;
const float WATER_F0 = 0.02;

group_uniforms driven_by_the_script;
/** How far the current has carried the surface, in metres. */
uniform float flow_distance = 0.0;
/** 0 = calm, 1 = the level is moving. */
uniform float agitation : hint_range(0.0, 1.0) = 0.0;
/** Position of each lamp in the world, and its energy. The station lamps come first, and the
	lamps of the other zones start at MAX_LAMPS. */
uniform vec4 lamps[MAX_LAMPS + MAX_ZONE_LAMPS];
uniform int lamp_count = 0;
uniform vec3 lamp_color : source_color = vec3(1.0, 0.72, 0.38);
uniform int zone_lamp_count = 0;
uniform vec3 zone_lamp_color : source_color = vec3(1.0, 0.72, 0.38);
/** The hall's water lies between these two places along z. */
uniform vec2 hall_ends = vec2(-26.5, 29.0);
/** Whether a spot light burns, such as the player's lamp. Without one its work is skipped. */
uniform bool has_spot = false;
/** Its colour times its energy, linear. */
uniform vec3 spot_light = vec3(0.0);
/** Its place in the world, and 1 / its range. */
uniform vec4 spot_place = vec4(0.0, 0.0, 0.0, 1.0);
/** Where it points, and 1 / (1 - the cosine of the angle of its cone). */
uniform vec4 spot_direction = vec4(0.0, 0.0, -1.0, 1.0);
/** How it fades: the exponents for the distance and for the edge of the cone. */
uniform vec2 spot_fading = vec2(1.0);
/** Strength of its glint. */
uniform float spot_specular = 1.0;

group_uniforms water;
uniform vec3 murk_color : source_color = vec3(0.095, 0.185, 0.135);
/** Light lost per metre of water, for red, green and blue. */
uniform vec3 absorption = vec3(3.4, 2.5, 3.2);
uniform float refraction : hint_range(0.0, 0.5) = 0.12;
/** Lamp light scattered inside the water. */
uniform float lamp_haze : hint_range(0.0, 4.0) = 0.8;
/** The same for the spot light, which shines from near the eye. */
uniform float spot_haze : hint_range(0.0, 4.0) = 0.6;
/** Spot light that the scum and the foam send back. */
uniform float spot_scum : hint_range(0.0, 2.0) = 0.6;
/** Light of the hall that is there without any lamp. */
uniform vec3 base_light : source_color = vec3(0.12, 0.13, 0.13);
/** The same in the other zones, where few lamps show the water. */
uniform vec3 zone_base_light : source_color = vec3(0.42, 0.45, 0.42);

group_uniforms ripples;
uniform sampler2D ripple_texture : filter_linear_mipmap, repeat_enable, hint_default_black;
/** Typical slope of the surface: calm, and while the level moves. */
uniform float ripple_slope : hint_range(0.0, 0.4) = 0.055;
uniform float ripple_slope_agitated : hint_range(0.0, 0.4) = 0.13;
/** Water thinner than this lies still, in metres. */
uniform float still_depth = 0.25;

group_uniforms reflections;
uniform float reflection_strength : hint_range(0.0, 2.0) = 1.0;
uniform float lamp_glint : hint_range(0.0, 4.0) = 1.0;
/** How much of a glint is left where a deck or a post hides the lamp. */
uniform float hidden_glint : hint_range(0.0, 1.0) = 0.25;
/** What the water mirrors where the screen holds no answer: the dim vault. */
uniform vec3 vault_color : source_color = vec3(0.16, 0.11, 0.07);
/** Brighter parts of a traced reflection are cut, because lamps are added separately. */
uniform float traced_maximum = 1.5;

group_uniforms scum;
uniform sampler2D scum_texture : filter_linear_mipmap, repeat_enable, hint_default_black;
uniform vec3 scum_color : source_color = vec3(0.36, 0.37, 0.27);
uniform float film_amount : hint_range(0.0, 1.0) = 0.34;
/** Width of the foam line along walls and posts, in metres. */
uniform float edge_width = 0.1;

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap, repeat_disable;

varying vec3 world_position;


void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}


/** Distance from the camera plane of what is drawn at a point of the screen. */
float scene_distance(vec2 uv, mat4 projection) {
	return projection[3][2] / (textureLod(depth_texture, uv, 0.0).r + projection[2][2]);
}


/** Adds a layer of ripples: slope in xy, height in z. Ripples that the mipmap has averaged
	away are added to the variance of the slope instead, so distant water stays rough. */
void add_ripples(inout vec3 sum, inout float variance, vec2 metres, float angle, float weight) {
	mat2 turn = mat2(vec2(cos(angle), sin(angle)), vec2(-sin(angle), cos(angle)));
	vec4 stored = texture(ripple_texture, turn * metres);
	vec2 slope = (stored.xy * 2.0 - 1.0) * 4.0;
	variance += max(stored.z * 8.0 - dot(slope, slope), 0.0) * 0.5 * weight * weight;
	sum += vec3((slope * weight) * turn, (stored.w * 2.0 - 1.0) * weight);
}


/** Follows a mirrored ray through the depth buffer. Returns the colour it meets and how
	sure the hit is; reach is the length of the ray. All positions are in view space. */
vec4 trace_reflection(vec3 origin, vec3 direction, float blur, mat4 projection, out float reach) {
	const int STEPS = 9;
	const int REFINEMENTS = 4;
	const float GROWTH = 1.8;
	vec2 scale = vec2(projection[0][0], projection[1][1]) * 0.5;
	reach = 1000.0;
	float stride = 0.22;
	float clear = 0.0;
	float travelled = stride;
	for (int i = 0; i < STEPS; i++) {
		vec3 point = origin + direction * travelled;
		vec2 uv = point.xy * scale / -point.z + 0.5;
		if (point.z > -0.05 || any(greaterThan(abs(uv - 0.5), vec2(0.5)))) {
			break;
		}
		float behind = -point.z - scene_distance(uv, projection);
		if (behind > 0.0) {
			for (int j = 0; j < REFINEMENTS; j++) {
				float middle = (clear + travelled) * 0.5;
				point = origin + direction * middle;
				vec2 middle_uv = point.xy * scale / -point.z + 0.5;
				float middle_behind = -point.z - scene_distance(middle_uv, projection);
				if (middle_behind > 0.0) {
					travelled = middle;
					uv = middle_uv;
					behind = middle_behind;
				} else {
					clear = middle;
				}
			}
			// A large gap means that the ray passed behind something in the foreground.
			float solid = 1.0 - smoothstep(0.3, 1.0, behind / (0.4 + travelled * 0.12));
			vec2 border = smoothstep(vec2(0.0), vec2(0.08, 0.12), 0.5 - abs(uv - 0.5));
			reach = travelled;
			vec3 color = min(textureLod(screen_texture, uv, blur).rgb, vec3(traced_maximum));
			return vec4(color, solid * border.x * border.y);
		}
		clear = travelled;
		stride *= GROWTH;
		travelled += stride;
	}
	return vec4(0.0);
}


/** How much of the surface around this pixel is tilted so that it mirrors the lamp. */
float glint(vec3 to_lamp, vec3 to_eye, vec2 slope, float variance) {
	vec3 between = to_lamp + to_eye;
	vec2 miss = between.xz / between.y + slope;
	return exp(-dot(miss, miss) / (2.0 * variance)) / (TAU * variance);
}


void fragment() {
	vec3 to_eye = CAMERA_POSITION_WORLD - world_position;
	float eye_distance = length(to_eye);
	to_eye /= eye_distance;
	bool from_below = to_eye.y < 0.0;

	// What lies under this pixel, and how thick the water above it is.
	float own = -VERTEX.z;
	float scene = scene_distance(SCREEN_UV, PROJECTION_MATRIX);
	vec3 bed = mix(CAMERA_POSITION_WORLD, world_position, scene / own);
	float depth = max(world_position.y - bed.y, 0.0);
	// Distance to the plane that the water touches here, from its slope on the screen. At the
	// outline of something under water that plane is false: it runs along the view ray, so the
	// distance falls to zero. The depth keeps the foam away from there. It also makes the foam
	// at a wall narrower for someone who looks down at it steeply.
	vec3 across = cross(dFdx(bed), dFdy(bed));
	float plane_distance = abs(dot(bed - world_position, across)) / max(length(across), 1e-10);
	float contact = max(max(plane_distance, depth), distance(bed, world_position) * 0.06);

	// Ripples.
	vec2 place = world_position.xz;
	vec2 drift = vec2(0.0, flow_distance);
	vec3 patches = texture(scum_texture, (place - drift * 0.8) * vec2(0.11, 0.06)).rgb;
	vec3 waves = vec3(0.0);
	float variance = 0.0;
	add_ripples(waves, variance, (place - drift) / 1.9, 0.0, 0.62);
	add_ripples(waves, variance, (place - drift * 0.72) / 1.23, 0.65, 0.5);
	add_ripples(waves, variance, (place - drift * 0.86) / 6.7, -0.4, 0.6);
	float strength = mix(ripple_slope, ripple_slope_agitated, agitation)
			* mix(0.45, 1.5, smoothstep(0.3, 0.7, patches.b))
			* mix(0.15, 1.0, smoothstep(0.0, still_depth, depth));
	vec2 slope = waves.xy * strength;
	variance = variance * strength * strength + 0.0004;
	vec3 normal = normalize(vec3(-slope.x, 1.0, -slope.y));

	// The bed seen through the water. A bent ray must not pick up something above the water.
	vec2 bent_uv = SCREEN_UV + (VIEW_MATRIX * vec4(slope.x, 0.0, slope.y, 0.0)).xy
			* refraction * min(depth * 4.0, 1.0) / max(own * 0.2, 0.4);
	float bent_scene = scene_distance(bent_uv, PROJECTION_MATRIX);
	if (bent_scene > own) {
		bed = mix(CAMERA_POSITION_WORLD, world_position, bent_scene / own);
	} else {
		bent_uv = SCREEN_UV;
	}
	float path = from_below ? eye_distance : distance(bed, world_position);
	vec3 passed = exp(-absorption * path);
	vec3 under = textureLod(screen_texture, bent_uv, 0.0).rgb * passed;

	// The hall mirrored by the water.
	float facing = max(abs(dot(normal, to_eye)), 0.03);
	float fresnel = WATER_F0
			+ (1.0 - WATER_F0) * pow(1.0 - facing, 5.0) / (1.0 + 14.0 * variance);
	vec3 mirrored = reflect(-to_eye, normal);
	mirrored.y = abs(mirrored.y);
	float reach = 1000.0;
	vec4 traced = vec4(0.0);
	if (fresnel > 0.035 && !from_below) {
		float blur = clamp(sqrt(variance) * 22.0, 0.5, 4.0);
		traced = trace_reflection(VERTEX, (VIEW_MATRIX * vec4(mirrored, 0.0)).xyz, blur,
				PROJECTION_MATRIX, reach);
	}

	// Lamps.
	bool in_hall = world_position.z > hall_ends.x && world_position.z < hall_ends.y;
	int first = in_hall ? 0 : MAX_LAMPS;
	int last = in_hall ? lamp_count : MAX_LAMPS + zone_lamp_count;
	vec3 color = in_hall ? lamp_color : zone_lamp_color;
	float glints = 0.0;
	float haze = 0.0;
	for (int i = first; i < last; i++) {
		vec3 way = lamps[i].xyz - world_position;
		float square = dot(way, way);
		float near = inversesqrt(square);
		haze += lamps[i].w / (square + 0.3);
		// A lamp behind the traced obstacle is hidden, and one under water mirrors nothing.
		float open = near * (reach + 0.8) > 1.0 ? 1.0 : mix(1.0, hidden_glint, traced.a);
		open = way.y > 0.1 ? open : 0.0;
		glints += glint(way * near, to_eye, slope, variance) * lamps[i].w * near * near * open;
	}
	vec3 light = (in_hall ? base_light : zone_base_light) + color * haze * lamp_haze;
	vec3 mirror = mix(vault_color * light * (1.0 - mirrored.y), traced.rgb, traced.a)
			* reflection_strength
			+ color * (glints * lamp_glint * PI / (4.0 * max(facing, 0.12)));

	// Scum: threads of film that drift with the current, and foam where the water touches
	// something.
	vec3 film = texture(scum_texture, (place - drift * 0.9 + slope * 0.4) * vec2(0.42, 0.16)).rgb;
	vec3 bubbles = texture(scum_texture, (place - drift * 0.9 + slope * 0.1) * 1.3).rgb;
	float width = edge_width * mix(0.1, 1.9, film.r) * (1.0 + agitation) * (1.0 + 0.6 * waves.z);
	float edge = (1.0 - smoothstep(0.0, width, contact)) * smoothstep(0.004, 0.02, contact);
	float threads = smoothstep(1.1, 1.4, film.r + (patches.b - 0.5) * 0.9 + film_amount)
			* smoothstep(0.02, 0.12, depth);
	float cover = min(edge * mix(0.1, 0.8, bubbles.g) + threads * mix(0.1, 0.6, bubbles.g), 1.0);
	cover = from_below ? 0.0 : cover;

	vec3 body = mix(murk_color * (1.0 - passed), scum_color, cover) * light;

	// The spot light. What it lights above the water is in the traced reflection already.
	if (has_spot) {
		vec3 way = spot_place.xyz - world_position;
		float spot_distance = length(way);
		way /= spot_distance;
		float rim = clamp((1.0 + dot(way, spot_direction.xyz)) * spot_direction.w, 0.0001, 1.0);
		float left = max(1.0 - pow(spot_distance * spot_place.w, 4.0), 0.0);
		vec3 received = spot_light * (left * left * pow(spot_distance, -spot_fading.x)
				* (1.0 - pow(rim, spot_fading.y)));
		// The part that does not depend on the slope keeps distant water visible.
		float murk_share = spot_haze * (0.3 + 0.7 * max(dot(normal, way), 0.0));
		body += received * mix(murk_color * (1.0 - passed) * murk_share, scum_color * spot_scum, cover);
		// A lamp under water mirrors nothing.
		float spot_glint = way.y > 0.0 ? glint(way, to_eye, slope, variance) : 0.0;
		mirror += received
				* (spot_glint * spot_specular * lamp_glint * PI / (4.0 * max(facing, 0.12)));
	}
	ALBEDO = body + (under * (1.0 - fresnel) + mirror * fresnel) * (1.0 - cover * 0.8);
}
