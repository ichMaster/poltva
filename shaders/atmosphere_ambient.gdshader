shader_type sky;
// Never visible: the background of the hall is black. It only colours the ambient light
// by direction, so that brick in shadow keeps its relief.

uniform vec3 vault_color : source_color = vec3(0.19, 0.21, 0.19);
uniform vec3 hall_color : source_color = vec3(0.35, 0.33, 0.27);
uniform vec3 water_color : source_color = vec3(0.24, 0.32, 0.27);

void sky() {
	float height = EYEDIR.y;
	vec3 end = height > 0.0 ? vault_color : water_color;
	// The lamps stand in rows along z, so more light comes from the two ends of the hall.
	vec3 middle = hall_color * mix(0.6, 1.3, abs(EYEDIR.z));
	COLOR = mix(middle, end, smoothstep(0.0, 0.75, abs(height)));
}
