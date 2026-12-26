// Surface of the canal: murky green water that flows toward +z and mirrors the lamps.
//
// Ripples, foam and rubbish are carried by flow_distance, which WaterSurface advances. Behind the
// brickwork pool_distance carries them, because the pools of a drought stand still while the
// stream in the hall runs on. The hall's reflection is traced through the depth buffer. Lamps
// are too small for that trace and hang too high for their light range to reach the water, so
// their glints and their light in the water are computed here from the lamp list. The shader is
// unshaded because the engine's own light loop would double the cost of the water. What changes
// slowly over the water is computed at the corners of its mesh, one every half metre: the long
// waves, the broad patches and the light of all lamps together.
//
// The station lamps light only the water of the hall. The water of the other zones takes the
// few lamps near the camera instead, because the shader does not see the walls between them.
// The lamp that the player carries lights the water of all zones, with the cone and the fading
// that the engine gives it on everything else, but without its shadow. It is so near the eyes
// that they see hardly any of the places it does not reach.
//
// At its end the canal turns aside into its outlet, a drain in the side wall of zone 2. A small table
// tells for the corners of the mesh there how the water runs, so that everything it carries follows
// the bend. A corner reads it once, and a pixel takes a few numbers more from its corners.
//
// The surface can stand higher in some rooms than everywhere else, so there the corners of the mesh are
// lifted. The steep strip around such a room lies inside of its walls.
//
// From below the surface is not drawn at all; water_below.gdshader shows it then.
shader_type spatial;
render_mode unshaded, depth_draw_always, cull_back;

#include "res://shaders/water_waves.gdshaderinc"

/** The same numbers as in water_surface.gd. */
const int MAX_LAMPS = 32;
const int MAX_ZONE_LAMPS = 8;
const float WATER_F0 = 0.02;

group_uniforms driven_by_the_script;
/** How far the current has carried the surface, in metres, and the same behind the brickwork. */
uniform float flow_distance = 0.0;
uniform float pool_distance = 0.0;
/** 0 = calm, 1 = the level moves as fast as it does when a surge comes. */
uniform float agitation : hint_range(0.0, 1.0) = 0.0;
/** 0 = no higher than the working level, 1 = the level of the surge. */
uniform float flood : hint_range(0.0, 1.0) = 0.0;
/** 0 = no lower than the working level, 1 = the level of the drought: a stream and pools. */
uniform float drought : hint_range(0.0, 1.0) = 0.0;
/** How the water runs around the outlet of the canal, from level/outlet_current.json. Two texels for
	each corner of the mesh, side by side: how far its line lies beside it and how far its water is
	behind, and the direction in which it runs; how far it drops, its foam, its light and its calm. */
uniform sampler2D outlet_current : filter_nearest, repeat_disable, hint_default_black;
/** The first corner of that table, x and z, and how many corners there are in a metre. */
uniform vec3 outlet_corner = vec3(0.0, 0.0, 2.0);
/** Columns and rows of the table. Without them the water runs straight on everywhere. */
uniform ivec2 outlet_size = ivec2(0);
/** The rooms in which the water stands higher: x and z of one corner, and of the opposite one. */
uniform vec4 raised_rooms[2];
/** So many metres higher. */
uniform float raised_m = 0.0;
/** Where the player stands in the water, x and z, and how strongly she stirs it. */
uniform vec3 wader = vec3(0.0);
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
uniform vec3 murk_color : source_color = vec3(0.10, 0.185, 0.115);
/** Clouds of silt that drift below the surface. */
uniform vec3 silt_color : source_color = vec3(0.14, 0.205, 0.125);
uniform float silt_amount : hint_range(0.0, 1.0) = 0.8;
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
/** Typical slope of the surface: calm, and in a flood. */
uniform float ripple_slope : hint_range(0.0, 0.4) = 0.055;
uniform float ripple_slope_agitated : hint_range(0.0, 0.4) = 0.13;
/** Water thinner than this lies still, in metres; in a drought the stream runs over its bed. */
uniform float still_depth = 0.25;
uniform float still_depth_stream = 0.05;
/** What is left of the ripples on the pools of a drought. */
uniform float pool_ripples : hint_range(0.0, 1.0) = 0.4;

group_uniforms reflections;
uniform float reflection_strength : hint_range(0.0, 2.0) = 1.0;
uniform float lamp_glint : hint_range(0.0, 4.0) = 1.0;
/** How much of a glint is left where a deck or a post hides the lamp. */
uniform float hidden_glint : hint_range(0.0, 1.0) = 0.25;
/** What the water mirrors where the screen holds no answer: the dim vault. */
uniform vec3 vault_color : source_color = vec3(0.16, 0.11, 0.07);
/** Brighter parts of a traced reflection are cut, because lamps are added separately. */
uniform float traced_maximum = 1.5;

group_uniforms scum_and_foam;
uniform sampler2D scum_texture : filter_linear_mipmap, repeat_enable, hint_default_black;
uniform vec3 scum_color : source_color = vec3(0.35, 0.385, 0.28);
uniform vec3 foam_color : source_color = vec3(0.60, 0.59, 0.48);
/** Film that drifts on calm water. */
uniform float film_amount : hint_range(0.0, 1.0) = 0.75;
/** Lines of foam on a flood. */
uniform float foam_amount : hint_range(0.0, 1.0) = 0.6;
/** Width of the foam line along walls and posts, in metres. */
uniform float edge_width = 0.07;
/** Foam behind posts and chains that stand in the current. */
uniform float wake_amount : hint_range(0.0, 2.0) = 0.7;
/** The share of the places of 1.7 metres along each side that hold a piece of rubbish. */
uniform float rubbish_amount : hint_range(0.0, 1.0) = 0.35;
/** Foam where the water is drawn through the bars of the outlet. */
uniform float outlet_foam : hint_range(0.0, 1.0) = 0.85;
/** The eddy in the corner beside the outlet: its middle, x and z, how far it reaches, and its turns
	in a second. It is drawn only where the table says that the water is calm. */
uniform vec4 outlet_eddy = vec4(0.0, 0.0, 1.0, 0.0);

uniform sampler2D depth_texture : hint_depth_texture, filter_nearest, repeat_disable;
uniform sampler2D screen_texture : hint_screen_texture, filter_linear_mipmap, repeat_disable;

varying vec3 world_position;
/** The place from which the current has carried the water that is here, had it run straight on. */
varying vec2 upstream;
/** The direction of the current in xy, foam of the outlet in z, how calm the water is in w. */
varying vec4 current;
/** Slope of the long waves in xy, broad patches in z, 0 to 1. */
varying vec3 broad;
/** Light of all lamps in the water here. */
varying vec3 light;
/** The first lamp in the list that lights this water. */
varying flat int first_lamp;
/** One bit for every lamp whose glint can show on the triangle of this corner, counted from that
	first one. It spares most pixels most of the lamps. */
varying flat uint near_glints;


/** How wild the water is, 0 to 1. */
float roughness() {
	return max(agitation, flood * 0.75);
}


/** Whether the surface can mirror a lamp to the eye anywhere within reach of a corner, if its
	slope is nowhere greater than steepest. The other arguments are directions and distances. */
bool can_glint(vec3 to_lamp, float lamp_distance, vec3 to_eye, float eye_distance, float steepest) {
	const float REACH = 0.71;
	vec3 between = to_lamp + to_eye;
	float change = REACH / lamp_distance + REACH / eye_distance;
	return length(between.xz) - change < steepest * (between.y + change);
}


void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec2 place = world_position.xz;
	bool in_hall = place.y > hall_ends.x && place.y < hall_ends.y;
	float carried = place.y > hall_ends.x ? flow_distance : pool_distance;
	vec3 wave = long_waves(place);
	upstream = place;
	current = vec4(0.0, 1.0, 0.0, 0.0);
	float daylight = 1.0;
	ivec2 cell = ivec2(round((place - outlet_corner.xy) * outlet_corner.z));
	if (all(greaterThanEqual(cell, ivec2(0))) && all(lessThan(cell, outlet_size))) {
		// A flood covers the outlet, and its surface runs on into the entrance tunnel.
		float shown = 1.0 - smoothstep(0.05, 0.6, flood);
		vec4 line = texelFetch(outlet_current, ivec2(cell.x * 2, cell.y), 0);
		vec4 look = texelFetch(outlet_current, ivec2(cell.x * 2 + 1, cell.y), 0);
		upstream += line.xy * shown;
		current = vec4(mix(vec2(0.0, 1.0), line.zw, shown), look.yw * shown);
		wave.z -= look.x * shown;
		daylight = look.z;
	}
	for (int i = 0; i < raised_rooms.length(); i++) {
		vec4 room = raised_rooms[i];
		wave.z += all(greaterThan(place, room.xy)) && all(lessThan(place, room.zw)) ? raised_m : 0.0;
	}
	VERTEX.y += wave.z;
	world_position.y += wave.z;
	broad = vec3(wave.xy, textureLod(scum_texture, vec2(upstream.x, upstream.y - carried * 0.8) * vec2(0.11, 0.06), 1.0).b);

	vec3 to_eye = CAMERA_POSITION_WORLD - world_position;
	float eye_distance = max(length(to_eye), 0.01);
	to_eye /= eye_distance;
	// The ripples reach four times their typical slope; the rest is for walls and the player.
	float steepest = 6.5 * mix(ripple_slope, ripple_slope_agitated, roughness()) + 0.2 + 0.4 * wader.z;
	near_glints = 0u;
	float haze = 0.0;
	first_lamp = in_hall ? 0 : MAX_LAMPS;
	int count = in_hall ? lamp_count : (daylight < 0.5 ? 0 : zone_lamp_count);
	for (int i = 0; i < count; i++) {
		vec3 way = lamps[first_lamp + i].xyz - world_position;
		float energy = lamps[first_lamp + i].w;
		float square = dot(way, way) + 0.0001;
		haze += energy / (square + 0.3);
		float lamp_distance = sqrt(square);
		if (energy > 0.0 && way.y > 0.05 && can_glint(way / lamp_distance, lamp_distance, to_eye, eye_distance, steepest)) {
			near_glints |= 1u << uint(i);
		}
	}
	light = (in_hall ? base_light + lamp_color * haze * lamp_haze
			: zone_base_light + zone_lamp_color * haze * lamp_haze) * daylight;
}


/** Distance from the camera plane of what is drawn at a point of the screen. */
float scene_distance(vec2 uv, mat4 projection) {
	return projection[3][2] / (textureLod(depth_texture, uv, 0.0).r + projection[2][2]);
}


/** Adds a layer of ripples: slope in xy, height in z. Ripples that the mipmap has averaged
	away are added to the variance of the slope instead, so distant water stays rough. */
void add_ripples(inout vec3 sum, inout float variance, vec2 metres, vec2 turned, float weight) {
	mat2 turn = mat2(turned, vec2(-turned.y, turned.x));
	// The bias takes the sparkle out of the lamps' streaks in the distance.
	vec4 stored = texture(ripple_texture, turn * metres, 0.6);
	vec2 slope = (stored.xy * 2.0 - 1.0) * 4.0;
	variance += max(stored.z * 8.0 - dot(slope, slope), 0.0) * 0.5 * weight * weight;
	sum += vec3((slope * weight) * turn, (stored.w * 2.0 - 1.0) * weight);
}


/** Follows a mirrored ray through the depth buffer. Returns the colour it meets and how
	sure the hit is; reach is the length of the ray. All positions are in view space. */
vec4 trace_reflection(vec3 origin, vec3 direction, float blur, mat4 projection, out float reach) {
	const int STEPS = 7;
	const int REFINEMENTS = 3;
	const float GROWTH = 2.2;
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


/** How much of the surface around this pixel is tilted so that it mirrors the lamp, without the
	factor 1 / (TAU * variance). */
float glint(vec3 to_lamp, vec3 to_eye, vec2 slope, float sharpness) {
	vec3 between = to_lamp + to_eye;
	vec2 miss = between.xz / between.y + slope;
	return exp(dot(miss, miss) * sharpness);
}


/** Whether something stands in the current just before this place: 1 at the thing, 0 where its
	foam ends. It is looked for in the depth buffer, a hand above the water, at three places.
	uneven tears the foam, or it would show the outline of the thing three times. */
float wake(vec3 view_position, mat3 view, mat4 projection, vec2 uneven, vec2 ahead) {
	const float LENGTH = 1.5;
	vec2 scale = vec2(projection[0][0], projection[1][1]) * 0.5;
	float found = 0.0;
	for (int i = 0; i < 3; i++) {
		float back = (float(i) + 0.55 + 0.45 * uneven.y) * LENGTH / 3.0;
		vec2 aside = vec2(ahead.y, -ahead.x) * ((float(i) - 1.0 + uneven.x) * back * 0.13);
		vec3 point = view_position + view * vec3(aside.x - ahead.x * back, 0.06, aside.y - ahead.y * back);
		vec2 uv = point.xy * scale / -point.z + 0.5;
		float gap = abs(-point.z - scene_distance(uv, projection));
		// Nothing is known of what lies outside the picture or behind the eyes.
		bool seen = point.z < -0.05 && all(lessThan(abs(uv - 0.5), vec2(0.5)));
		found = max(found, seen ? (1.0 - back / LENGTH) * smoothstep(0.24, 0.12, gap) : 0.0);
	}
	return found;
}


float random(vec2 cell) {
	vec3 mixed = fract(cell.xyx * vec3(0.1031, 0.1030, 0.0973));
	mixed += dot(mixed, mixed.yzx + 33.33);
	return fract((mixed.x + mixed.y) * mixed.z);
}


/** The slow eddy beside the outlet: the slope of its hollow in xy, and in z how much foam winds in it. */
vec3 eddy(vec2 place) {
	vec2 away = place - outlet_eddy.xy;
	float reach = length(away) / outlet_eddy.z;
	if (reach >= 1.0) {
		return vec3(0.0);
	}
	float strength = (1.0 - max(drought, flood)) * smoothstep(1.0, 0.7, reach);
	// The threads of film wound into a spiral. Around the middle the pattern fits a whole number of times.
	float turn = atan(away.y, away.x) / TAU + seconds * outlet_eddy.w;
	float inward = log(max(reach, 0.06));
	float thread = textureLod(scum_texture, vec2(inward * 0.8 + turn, turn), 1.0).r;
	return vec3(away * (-0.5 * strength * smoothstep(0.6, 0.0, reach)), thread * strength * smoothstep(0.03, 0.3, reach));
}


/** A piece of rubbish that drifts with the current, a splinter of a board or a scrap of rag: its
	colour, and how much of the pixel it covers. place is in metres on the moving surface, pixel is the
	size of a pixel there. */
vec4 rubbish(vec2 place, float pixel) {
	const float CELL = 1.7;
	vec2 cell = floor(place / CELL);
	float kind = random(cell);
	float size = 0.03 + 0.035 * fract(kind * 71.0);
	size *= smoothstep(0.0, 0.05, rubbish_amount - fract(kind * 7.0));
	if (size < 0.01) {
		return vec4(0.0);
	}
	vec2 middle = (vec2(fract(kind * 13.0), fract(kind * 29.0)) * 0.8 + 0.1) * CELL;
	float angle = kind * 40.0 + seconds * 0.12 * (fract(kind * 17.0) - 0.5);
	vec2 away = place - cell * CELL - middle;
	vec2 local = vec2(dot(away, vec2(cos(angle), sin(angle))), dot(away, vec2(-sin(angle), cos(angle)))) / size;
	// Four edges, each askew by another angle. A splinter is narrow and pale, a rag wide and dark.
	float wide = mix(0.16, 0.62, step(0.5, fract(kind * 23.0)));
	vec2 askew = vec2(fract(kind * 37.0), fract(kind * 43.0)) - 0.5;
	vec2 inside = vec2(1.0 + askew.y * local.y, wide + askew.x * 0.3 * local.x) - abs(local);
	float cover = clamp(min(inside.x, inside.y) * size / pixel + 0.5, 0.0, 1.0);
	vec3 color = mix(vec3(0.16, 0.115, 0.07), vec3(0.075, 0.07, 0.06), step(0.4, wide));
	return vec4(color * (0.7 + 0.6 * fract(kind * 53.0)), cover);
}


void fragment() {
	vec3 to_eye = CAMERA_POSITION_WORLD - world_position;
	float eye_distance = length(to_eye);
	to_eye /= eye_distance;
	to_eye.y = max(to_eye.y, 0.001);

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
	across /= max(length(across), 1e-10);
	float plane_distance = dot(world_position - bed, across);
	across *= sign(plane_distance);
	float contact = max(max(abs(plane_distance), depth), distance(bed, world_position) * 0.06);

	// Where the water runs, and how wildly.
	vec2 place = world_position.xz;
	bool in_pools = place.y < hall_ends.x;
	vec2 drift = vec2(0.0, in_pools ? pool_distance : flow_distance);
	float calm = current.w;
	float pool = in_pools ? drought : 0.0;
	float stream = in_pools ? 0.0 : drought;
	float rough = roughness();
	// A current that wells up from the bed smooths the surface in broad patches.
	float boil = rough * smoothstep(0.52, 0.66, broad.z);

	// Ripples. Besides the current every layer has a slow way of its own, or the pools would
	// look frozen.
	vec3 waves = vec3(0.0);
	float variance = 0.0;
	add_ripples(waves, variance, (upstream - drift + vec2(0.021, 0.014) * seconds) / 1.9, vec2(1.0, 0.0), 0.62);
	add_ripples(waves, variance, (upstream - drift * 0.72 - vec2(0.026, 0.017) * seconds) / 1.23, vec2(0.796, 0.605), 0.5);
	add_ripples(waves, variance, (upstream - drift * 0.86 + vec2(-0.03, 0.02) * seconds) / 6.7, vec2(0.921, -0.389), 0.6);
	float strength = mix(ripple_slope, ripple_slope_agitated, rough)
			* mix(0.45, 1.5, smoothstep(0.3, 0.7, broad.z)) * (1.0 - 0.6 * boil)
			* mix(1.0, pool_ripples, pool)
			* mix(0.15, 1.0, smoothstep(0.0, mix(still_depth, still_depth_stream, stream), depth));
	strength *= 1.0 - 0.6 * calm;
	// The ripples lie as the current has turned them.
	vec2 slope = vec2(waves.x * current.y + waves.y * current.x, waves.y * current.y - waves.x * current.x) * strength
			+ broad.xy;
	vec3 winding = vec3(0.0);
	if (calm > 0.01) {
		winding = eddy(place);
		slope += winding.xy;
	}
	variance = variance * strength * strength + 0.0004;

	// Small waves that run toward walls and posts, and rings around the player.
	float lapping = exp(-contact * 14.0) * (0.05 + 0.13 * rough) * (1.0 - pool);
	slope += across.xz * (cos(contact * 70.0 + seconds * 5.0 + waves.z * 3.0) * lapping);
	float stirred = 0.0;
	if (wader.z > 0.0) {
		vec2 from_her = place - wader.xy;
		float away = length(from_her);
		stirred = wader.z * exp(-away * 1.7);
		float ring = cos(away * 17.0 - seconds * 7.0);
		slope += from_her / max(away, 0.05) * (ring * stirred * 0.4);
		stirred *= 1.0 + 0.5 * ring;
	}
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
	vec3 passed = exp(-absorption * distance(bed, world_position));
	vec3 under = textureLod(screen_texture, bent_uv, 0.0).rgb * passed;

	// The hall mirrored by the water.
	float facing = max(abs(dot(normal, to_eye)), 0.03);
	float fresnel = WATER_F0
			+ (1.0 - WATER_F0) * pow(1.0 - facing, 5.0) / (1.0 + 14.0 * variance);
	vec3 mirrored = reflect(-to_eye, normal);
	mirrored.y = abs(mirrored.y);
	float reach = 1000.0;
	vec4 traced = vec4(0.0);
	if (fresnel > 0.035) {
		float blur = clamp(sqrt(variance) * 22.0, 0.5, 4.0);
		traced = trace_reflection(VERTEX, (VIEW_MATRIX * vec4(mirrored, 0.0)).xyz, blur,
				PROJECTION_MATRIX, reach);
	}

	// Lamps. One behind the traced obstacle is hidden, and one under water mirrors nothing.
	vec3 color = first_lamp == 0 ? lamp_color : zone_lamp_color;
	float sharpness = -0.5 / variance;
	float hidden = mix(1.0, hidden_glint, traced.a);
	float open_from = 1.0 / (reach + 0.8);
	float glints = 0.0;
	for (uint left = near_glints; left != 0u; left &= left - 1u) {
		int i = first_lamp + int(findLSB(left));
		vec3 way = lamps[i].xyz - world_position;
		float near = inversesqrt(dot(way, way));
		float shown = glint(way * near, to_eye, slope, sharpness) * lamps[i].w * near * near;
		glints += way.y > 0.1 ? shown * (near > open_from ? 1.0 : hidden) : 0.0;
	}
	// What a glint is brighter for: a narrow lobe, and a surface seen at a grazing angle.
	float gather = lamp_glint / (8.0 * variance * max(facing, 0.12));
	vec3 mirror = mix(vault_color * light * (1.0 - mirrored.y), traced.rgb, traced.a)
			* reflection_strength + color * (glints * gather);

	// Clouds of silt, seen a little below the surface.
	vec2 sunk = upstream - to_eye.xz * (0.3 / max(to_eye.y, 0.3));
	float cloud = texture(scum_texture, (sunk - drift * 0.55) * vec2(0.23, 0.15)).b;
	vec3 murk = mix(murk_color, silt_color, smoothstep(0.38, 0.78, cloud + 0.12 * rough) * silt_amount);
	murk *= 1.0 - passed;

	// Scum: threads of film that drift with the current. Foam: lines on a flood, rings around
	// the places where it wells up, and wherever the water touches something. How much there is
	// decides how far the holes of its lace are closed.
	vec2 carried = upstream - drift * 0.9 + slope * 0.07;
	vec3 film = texture(scum_texture, carried * vec2(0.42, 0.13)).rgb;
	vec4 fine = texture(scum_texture, carried * 1.9);
	float raft = smoothstep(0.70, 0.96, film.r * 0.72 + film.b * 0.42) * film_amount * smoothstep(0.02, 0.12, depth)
			* (1.0 - 0.8 * calm);
	float lines = smoothstep(0.42, 0.95, film.r) * rough;
	lines += rough * (1.0 - smoothstep(0.0, 0.07, abs(broad.z + (film.r - 0.57) * 0.15 - 0.55))) * 0.4;
	float torn = lines * foam_amount;
	float width = edge_width * mix(0.25, 1.9, film.r) * (1.0 + 1.6 * rough) * (1.0 + 0.6 * waves.z)
			* mix(1.0, 0.5, abs(across.y));
	float edge = (1.0 - smoothstep(0.0, width, contact)) * smoothstep(0.004, 0.02, contact);
	torn = max(torn, edge * mix(0.6, 1.0, rough));
	torn = max(torn, stirred * film.r);
	torn = max(torn, max(current.z * mix(0.3, 1.2, film.r), 0.42 * smoothstep(0.35, 0.9, winding.z)) * outlet_foam);
	if (eye_distance < 16.0 && pool < 0.5) {
		torn = max(torn, wake(VERTEX, mat3(VIEW_MATRIX), PROJECTION_MATRIX, vec2(film.r * 3.0 - 1.7, film.g * 3.4 - 2.6),
				normalize(current.xy)) * wake_amount * mix(0.45, 1.0, rough) * smoothstep(0.05, 0.2, depth));
	}
	float lace = clamp(fine.g * 1.9 - 0.95, 0.0, 1.0);
	float amount = max(raft, torn);
	float cover = amount * mix(0.3, 1.0, smoothstep(0.9 - amount, 1.5 - amount, lace));
	cover = max(cover, fine.a * smoothstep(0.15, 0.4, amount + film.r * 0.3) * 0.7);
	vec3 skin = mix(scum_color, foam_color, smoothstep(0.05, 0.5, torn)) * (0.55 + 0.45 * lace + 0.5 * fine.a);
	if (eye_distance < 12.0) {
		vec4 drifting = rubbish(carried, eye_distance * 0.0012 / max(to_eye.y, 0.2));
		skin = mix(skin, drifting.rgb, drifting.a);
		cover = max(cover, drifting.a);
	}

	vec3 body = mix(murk, skin, cover) * light;

	// The spot light. What it lights above the water is in the traced reflection already.
	if (has_spot) {
		vec3 way = spot_place.xyz - world_position;
		float spot_distance = length(way);
		way /= spot_distance;
		float rim = clamp((1.0 + dot(way, spot_direction.xyz)) * spot_direction.w, 0.0001, 1.0);
		float left = max(1.0 - pow(spot_distance * spot_place.w, 4.0), 0.0);
		vec3 received = spot_light * (left * left * pow(spot_distance, -spot_fading.x)
				* (1.0 - pow(rim, spot_fading.y)));
		// Turbid water looks less green the more light there is in it.
		murk = mix(murk, vec3(dot(murk, vec3(0.3, 0.6, 0.1))), 0.35);
		// The part that does not depend on the slope keeps distant water visible.
		float murk_share = spot_haze * (0.3 + 0.7 * max(dot(normal, way), 0.0));
		body += received * mix(murk * murk_share, skin * spot_scum, cover);
		// A lamp under water mirrors nothing.
		float spot_glint = way.y > 0.0 ? glint(way, to_eye, slope, sharpness) : 0.0;
		mirror += received * (spot_glint * spot_specular * gather);
	}
	ALBEDO = body + (under * (1.0 - fresnel) + mirror * fresnel) * (1.0 - cover * 0.8);
}
