shader_type canvas_item;
render_mode unshaded, blend_premul_alpha;
// What the player suffers, over the whole picture: a dark red-brown edge after hits, a narrower
// view without air, and black after a failure. With all values at 0 nothing is changed, but
// the pass still costs time, so PlayerCondition hides it then.

group_uniforms driven_by_the_script;
/** How strongly the hits show, 0 to 1. */
uniform float hurt = 0.0;
/** Toward the last blow on the screen, x to the right and y down. Its length is the strength. */
uniform vec2 blow = vec2(0.0);
/** The share of the air that is gone, 0 to 1. */
uniform float breathless = 0.0;
/** 1 is black. */
uniform float darkness = 0.0;

group_uniforms colors;
uniform vec3 hurt_color : source_color = vec3(0.23, 0.05, 0.03);
uniform vec3 breathless_color : source_color = vec3(0.01, 0.03, 0.05);

/** No point of the picture lies farther out than this. */
const float OUTSIDE = 1.26;

/** 0 in the middle, 1 at the middle of every side, 1.19 in the corners. */
float distance_out(vec2 place) {
	vec2 square = place * place;
	return sqrt(sqrt(dot(square, square)));
}

void fragment() {
	vec2 place = UV * 2.0 - 1.0;
	float uneven = 0.04 * sin(place.x * 5.0 + 1.0) * sin(place.y * 4.0 + 2.0)
			+ 0.025 * sin(place.x * 11.0 - place.y * 7.0);

	// The blow pushes the edge into the picture on its side and out of it on the other one.
	float hurt_from = mix(1.0, 0.5, hurt);
	float hurt_edge = distance_out(place + blow * 0.22) + uneven;
	float red = smoothstep(hurt_from, hurt_from + 0.5, hurt_edge) * min(hurt * 4.0, 1.0);

	float view = mix(OUTSIDE, 0.2, breathless);
	float narrow = smoothstep(view, view + 0.4, distance_out(place) + uneven);

	vec3 color = mix(hurt_color * red, breathless_color, narrow);
	float cover = mix(red, 1.0, narrow);
	COLOR = vec4(color * (1.0 - darkness), mix(cover, 1.0, darkness));
}
