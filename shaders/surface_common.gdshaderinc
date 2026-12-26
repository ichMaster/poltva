// Shared by the surface shaders. Most models have no UVs, so every surface shader works
// from the world position and lays its textures along the axis the surface faces most.
// They work it out themselves: with render_mode world_vertex_coords the engine would need
// a shader of its own for the shadows of every material.

// Light of the dim hall that a glossy surface mirrors. HallAtmosphere sets it.
global uniform vec3 hall_sheen;
// The water and what it has left behind, from WetWalls. x: height of the water. Between it and
// y, the highest place it has fallen from, the surfaces are wet by z + w * height, which goes
// from 1 to 0 while they dry.
global uniform vec4 left_wet;

// A place on a surface: metres along and across it, and the directions in which they grow.
struct Placement {
	vec2 metres;
	vec3 tangent;
	vec3 bitangent;
};

// Walls: x along the wall, y up. Floors and ceilings: x along the canal, y across it. On a surface
// that does not face the axis the directions are not in its plane, which nobody sees in a relief.
Placement place_flat(vec3 position, vec3 normal) {
	vec3 facing = abs(normal);
	Placement place;
	if (facing.y > 0.75) {
		place.metres = position.zx;
		place.tangent = vec3(0.0, 0.0, 1.0);
		place.bitangent = vec3(1.0, 0.0, 0.0);
	} else {
		bool faces_x = facing.x > facing.z;
		place.metres = vec2(faces_x ? position.z : position.x, position.y);
		place.tangent = faces_x ? vec3(0.0, 0.0, 1.0) : vec3(1.0, 0.0, 0.0);
		place.bitangent = vec3(0.0, 1.0, 0.0);
	}
	return place;
}

// From 0 to 1 while x goes from one value to the other. A smoothstep costs three times as much, and
// where the edge comes from a noise nobody sees a difference.
float ramp(float from, float to, float x) {
	return clamp((x - from) / (to - from), 0.0, 1.0);
}

// Turns the world normal by a slope along the two directions of the surface. The length is not 1.
vec3 lean_normal(vec3 normal, Placement place, vec2 slope) {
	return normal * sqrt(max(1.0 - dot(slope, slope), 0.05)) + place.tangent * slope.x + place.bitangent * slope.y;
}

// The same with the value of a normal texture, given as 0 to 1 in xy.
vec3 bend_normal(vec3 normal, Placement place, vec2 relief, float strength) {
	return lean_normal(normal, place, (relief * 2.0 - 1.0) * strength);
}

// What a surface mirrors of the hall, without the lamps: most at a flat angle and on wet, smooth
// places. It keeps wet stone and mud readable in the dark. The engine can take this from the
// sky, but that costs more GPU time. After "Physically Based Shading on Mobile" by
// B. Karis; f0 is the share that is mirrored when looking straight at the surface.
vec3 mirrored_hall(vec3 normal, vec3 view, float roughness, float f0) {
	vec4 r = roughness * vec4(-1.0, -0.0275, -0.572, 0.022) + vec4(1.0, 0.0425, 1.04, -0.04);
	float grazing = min(r.x * r.x, exp2(-9.28 * max(dot(normal, view), 0.0))) * r.x + r.y;
	return hall_sheen * max(f0 * (r.z - 1.04 * grazing) + r.w + 1.04 * grazing, 0.0);
}

// The same for a surface that is no metal: f0 is 0.04, and what this makes small is left out.
vec3 mirrored_dimly(vec3 normal, vec3 view, float roughness) {
	float smoothness = 1.0 - roughness;
	float grazing = min(smoothness * smoothness, exp2(-9.28 * clamp(dot(normal, view), 0.0, 1.0)));
	return hall_sheen * (grazing * smoothness + smoothness * 0.0275 + 0.016);
}

// The film of water on a place: 1 right after the water has fallen below it, 0 when it is dry again,
// and close to 1 in the strip right above the water. "uneven" from 0 to 1 is a noise: where it is
// high the place dries first. Nothing shines below the surface.
float water_film(float height, float uneven) {
	float above = height - left_wet.x;
	float left = min((left_wet.z + left_wet.w * height) * 1.6 - uneven * 0.6, (left_wet.y - height) * 40.0 + 1.5 - uneven);
	return above < -0.03 ? 0.0 : clamp(max(left, 1.15 + uneven - above * 9.0), 0.0, 1.0);
}

// The slime on everything that lies under water between two droughts.
const vec3 SLIME_COLOR = vec3(0.026, 0.029, 0.012);
