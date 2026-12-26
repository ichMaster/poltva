shader_type canvas_item;
// The paper of the map: a cheap grey-brown sheet that was carried in a pocket, folded twice across and once
// along. It is drawn once for each map, into the texture that the player then sees, so its cost does not matter.

uniform sampler2D noise_map : filter_linear_mipmap, repeat_enable;
uniform sampler2D relief_map : filter_linear_mipmap, repeat_enable;
/** The size of the sheet in its own pixels. */
uniform vec2 sheet = vec2(1180.0, 720.0);
/** Moves the stains: each map has others. PlayerMap sets it. */
uniform float number = 0.0;
uniform vec3 paper : source_color = vec3(0.90, 0.79, 0.57);
uniform vec3 worn : source_color = vec3(0.55, 0.42, 0.26);
uniform vec3 tea : source_color = vec3(0.42, 0.25, 0.11);
uniform vec3 grime : source_color = vec3(0.23, 0.19, 0.15);

float hill(float x, float width) {
	return exp(-x * x / (width * width));
}

// The dark line where a wet spot has dried, and a little of its inside.
float dried(vec2 at, vec2 middle, float radius, float wobble) {
	float beyond = length(at - middle) - radius - wobble;
	return hill(beyond + 1.0, 2.6) * 0.9 + smoothstep(3.0, -radius * 0.6, beyond) * 0.20;
}

void fragment() {
	vec2 at = UV * sheet;
	vec4 large = texture(noise_map, at / 1500.0 + vec2(0.17, 0.37) * number);
	vec4 middle = texture(noise_map, at / 520.0 + vec2(0.31, 0.11) * number);
	vec4 fine = texture(noise_map, at / 150.0);
	vec4 pulp = texture(relief_map, at / 260.0);
	float wobble = (middle.r - 0.5) * 2.0;

	// The outline: four edges that are not straight, round corners, and a piece of one that is torn off.
	vec2 half_size = sheet * 0.5 - vec2(7.0);
	vec2 bow = vec2(sin(UV.y * PI), sin(UV.x * PI)) * vec2(3.0, 4.0);
	vec2 corner = abs(at - sheet * 0.5) - half_size + bow + wobble * 3.0 + (fine.g - 0.5) * 3.0;
	float inside = -(length(max(corner + 16.0, 0.0)) + min(max(corner.x + 16.0, corner.y + 16.0), 0.0) - 16.0);
	float torn = dot(at - vec2(0.0, 58.0), normalize(vec2(1.0, 0.82))) + (fine.g - 0.5) * 16.0 + wobble * 9.0;
	inside = min(inside, torn - 8.0);

	vec3 colour = paper * (0.90 + 0.16 * large.r + 0.10 * (middle.g - 0.5) + 0.10 * (fine.r - 0.5));
	// Pieces of straw in the pulp.
	float straw = texture(noise_map, at.yx / vec2(190.0, 300.0)).b;
	colour *= 1.0 - 0.09 * smoothstep(0.35, 0.8, straw);
	colour = mix(colour, worn, 0.34 * exp(-max(inside, 0.0) / 26.0) * (0.55 + 0.9 * middle.g));
	colour = mix(colour, worn, 0.22 * smoothstep(0.52, 0.80, large.g));

	// The six fields between the folds do not lie quite flat, and paper creases beside a fold.
	vec2 folds = vec2(3.0, 2.0);
	vec2 field = floor(UV * folds);
	vec2 part = fract(UV * folds);
	float tilt = mod(field.x + field.y, 2.0) * 2.0 - 1.0;
	float light = 1.0 + 0.055 * tilt * (part.x - 0.5) * 2.0 - 0.050 * (part.y - 0.5) * tilt;
	vec2 bends = pulp.xy * 2.0 - 1.0;
	light += (bends.x * 0.4 + bends.y) * 0.05;
	// Soft waves over the whole sheet, and sharp small creases where it was pressed.
	light += (texture(noise_map, at / 900.0 + 0.004).r - texture(noise_map, at / 900.0 - 0.004).r) * 0.9;
	float crease = abs(texture(noise_map, at / 760.0 + 0.6 * number).g - 0.5);
	light -= 0.10 * hill(crease, 0.010) * smoothstep(0.45, 0.65, large.r);
	light += 0.07 * hill(crease - 0.014, 0.010) * smoothstep(0.45, 0.65, large.r);

	float rubbed = 0.0;
	vec3 lines = vec3(at.x - sheet.x / 3.0, at.x - sheet.x * 2.0 / 3.0, at.y - sheet.y * 0.5);
	lines += (fine.r - 0.5) * 2.4;
	for (int fold = 0; fold < 3; fold++) {
		float from = lines[fold];
		light -= 0.17 * hill(from + 1.2, 2.0);
		light += 0.15 * hill(from - 2.4, 2.4);
		light -= 0.05 * hill(from, 26.0) * (fold == 1 ? -0.6 : 1.0);
		rubbed = max(rubbed, hill(from, 5.0) * smoothstep(0.35, 0.75, middle.a + fine.a * 0.3));
	}
	colour = mix(colour, paper * 1.12, rubbed * 0.45);

	// A mug of tea stood on it, some of it ran over, and water has dried in one corner.
	vec2 mug = vec2(1010.0 - 60.0 * number, 612.0 - 24.0 * number);
	float ring = length(at - mug) + wobble * 1.5;
	float stain = hill(ring - 61.0, 2.6) * (0.25 + 1.1 * smoothstep(0.35, 0.65, large.g + 0.3 * wobble));
	stain += hill(ring - 55.0, 5.0) * 0.18;
	stain += dried(at, mug + vec2(-74.0, 31.0), 6.0, wobble * 2.0) * 0.8 + dried(at, mug + vec2(-91.0, 22.0), 2.5, 0.0) * 0.7;
	colour = mix(colour, tea, clamp(stain, 0.0, 1.0) * 0.46);
	float water = dried(at, vec2(210.0 + 220.0 * number, 742.0), 150.0, wobble * 34.0 + (fine.r - 0.5) * 6.0)
			+ dried(at, vec2(1190.0, 90.0 + 60.0 * number), 84.0, wobble * 26.0);
	colour = mix(colour, worn * 0.8, clamp(water, 0.0, 1.0) * 0.42);
	// Soot from hands that held it, most of it at the sides.
	float held = max(hill(at.x, 120.0), hill(at.x - sheet.x, 120.0)) * hill(at.y - 500.0, 190.0);
	float dirt = held * smoothstep(0.42, 0.75, middle.r * 0.7 + fine.a * 0.4) + 0.5 * smoothstep(0.66, 0.86, middle.g);
	colour = mix(colour, grime, dirt * 0.24);

	// Where two folds meet the paper is worn through.
	float hole = 1.0;
	for (int side = 0; side < 2; side++) {
		vec2 from = at - vec2(sheet.x * float(side + 1) / 3.0, sheet.y * 0.5);
		float open = length(from * vec2(1.0, 1.5)) - 5.5 * float(1 - side) - 2.0 + (fine.r - 0.5) * 9.0;
		hole = min(hole, smoothstep(-0.8, 0.8, open));
		light -= 0.20 * hill(max(open, 0.0), 4.0);
	}
	// The edge catches the light, and right inside of it is a shadow.
	light += 0.10 * hill(inside - 1.0, 1.4);
	COLOR = vec4(colour * light, smoothstep(0.0, 1.6, inside) * hole);
}
