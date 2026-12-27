// Shared by the surfaces of the teaser. They are laid by the UV of the model, which is in metres.
// They have no regard for time: the film is rendered picture by picture.

struct Placement {
	vec2 metres;
	vec3 tangent;
	vec3 bitangent;
};

float ramp(float from, float to, float x) {
	return clamp((x - from) / (to - from), 0.0, 1.0);
}

// Two directions along the surface in which u and v grow, from the changes between pixels.
Placement place_by_uv(vec3 position, vec2 uv, vec3 normal) {
	vec3 across_x = dFdx(position);
	vec3 across_y = dFdy(position);
	vec2 uv_x = dFdx(uv);
	vec2 uv_y = dFdy(uv);
	float turn = uv_x.x * uv_y.y - uv_y.x * uv_x.y < 0.0 ? -1.0 : 1.0;
	Placement place;
	place.metres = uv;
	place.tangent = turn * (across_x * uv_y.y - across_y * uv_x.y);
	place.tangent = normalize(place.tangent - normal * dot(place.tangent, normal) + vec3(0.0, 0.0, 1e-9));
	place.bitangent = turn * (across_y * uv_x.x - across_x * uv_y.x);
	place.bitangent = normalize(place.bitangent - normal * dot(place.bitangent, normal) + vec3(0.0, 1e-9, 0.0));
	return place;
}

vec3 lean_normal(vec3 normal, Placement place, vec2 slope) {
	return normalize(normal * sqrt(max(1.0 - dot(slope, slope), 0.05)) + place.tangent * slope.x + place.bitangent * slope.y);
}

vec4 chance(vec2 of) {
	vec2 p = fract(of * vec2(0.1031, 0.0973));
	p += dot(p, p.yx + 33.33);
	float both = p.x + p.y;
	return fract(vec4(p.x * both, p.y * both, p.x * p.y, both * both * 1.37));
}

// A number from 0 to 1 for the place where an instance of a model stands.
float lot_of_place(vec3 origin) {
	return fract(sin(dot(origin, vec3(12.9898, 78.233, 37.719))) * 4375.5453);
}
