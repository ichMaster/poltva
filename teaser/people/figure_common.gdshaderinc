// What cloth, leather, skin and hair of the people of the teaser have in common. The meshes come from the scripts in
// tools/blender/teaser/people/ and are skinned by the engine. UV lies on the body in metres.

// Red and green: the slope of small creases, blue: stains, alpha: the weave.
uniform sampler2D cloth_texture : filter_linear_mipmap_anisotropic, repeat_enable;

// rgb: the colour of this person's clothes. a: a random number for everything else.
instance uniform vec4 person : source_color, instance_index(0) = vec4(0.3, 0.27, 0.23, 0.5);
// x: how fast the person moves, 0 to 1, for cloth that flutters. y: how wet they are, 0 to 1. z: up to which height, in
// metres above the ground. w: how far the mouth is open, 0 to 1.
instance uniform vec4 state : instance_index(1) = vec4(0.0);
// How far a thing that hangs loose lags behind the body now, in metres in the space of the figure.
instance uniform vec3 sway : instance_index(3) = vec3(0.0);

float chance(float salt) {
	return fract(person.a * salt);
}

// The normal of a surface with a relief. slope: metres up for each metre along uv.
vec3 with_relief(vec3 normal, vec3 vertex, vec2 uv, vec2 slope) {
	// In millimetres: the numbers get very small otherwise.
	vec3 across = dFdx(vertex) * 1000.0;
	vec3 up = dFdy(vertex) * 1000.0;
	vec3 a = cross(up, normal);
	vec3 b = cross(normal, across);
	float area = dot(across, a);
	vec2 rise = vec2(dot(slope, dFdx(uv)), dot(slope, dFdy(uv))) * 1000.0;
	return normalize((abs(area) + 0.0001) * normal - sign(area) * (rise.x * a + rise.y * b));
}
