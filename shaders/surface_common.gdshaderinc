// Shared by the surface shaders. The models have no UVs, so every surface shader works
// from the world position and lays its textures along the axis the surface faces most.
// They work it out themselves: with render_mode world_vertex_coords the engine would need
// a shader of its own for the shadows of every material.

// Light of the dim hall that a glossy surface mirrors. HallAtmosphere sets it.
global uniform vec3 hall_sheen;

// A place on a surface: metres along and across it, and the directions in which they grow.
struct Placement {
	vec2 metres;
	vec3 tangent;
	vec3 bitangent;
};

// Walls: x along the wall, y up. Floors and ceilings: x along the canal, y across it.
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
	place.tangent = normalize(place.tangent - normal * dot(place.tangent, normal));
	place.bitangent = normalize(place.bitangent - normal * dot(place.bitangent, normal));
	return place;
}

// Turns the world normal by a normal texture value given as 0 to 1 in xy.
vec3 bend_normal(vec3 normal, Placement place, vec2 relief, float strength) {
	vec2 slope = (relief * 2.0 - 1.0) * strength;
	float rest = sqrt(max(1.0 - dot(slope, slope), 0.05));
	return normalize(normal * rest + place.tangent * slope.x + place.bitangent * slope.y);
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
