shader_type spatial;
render_mode cull_disabled;
// A guard of the Masons: cloth, leather, skin, metal, wood, hair and what glows, in one material,
// so that a man is one draw call. The renderer has bent the points already, so the place of a
// point on the resting body comes in UV (x and y) and UV2.x (z), and what it is made of in UV2.y,
// as tools/blender/masons/sculpt.py counts. Patterns are drawn there and stay on the body while
// it moves. The vertex colour is the colour, and its alpha says how much lime is on it.

// All light and dark spots of a man, so that three of them are not stained alike.
instance uniform float seed = 0.0;

uniform vec3 lime_color : source_color = vec3(0.66, 0.64, 0.58);
uniform vec3 eye_color : source_color = vec3(0.30, 0.33, 0.33);
// How deep the folds of cloth and the creases of leather look.
uniform float fold_depth : hint_range(0.0, 0.1) = 0.030;
uniform float glow = 3.2;
// Beyond this distance the finest grain is not drawn any more.
uniform float grain_until_m = 5.0;

const int CLOTH = 0;
const int LEATHER = 1;
const int SKIN = 2;
const int METAL = 3;
const int WOOD = 4;
const int HAIR = 5;
const int GLOW = 6;

varying vec3 rest;
varying flat int matter;

void vertex() {
	rest = vec3(UV, UV2.x);
	matter = int(UV2.y + 0.5);
}

float hash(vec3 p) {
	p = fract(p * 0.3183099 + 0.1);
	p *= 17.0;
	return fract(p.x * p.y * p.z * (p.x + p.y + p.z));
}

// Value noise in x and its gradient in yzw.
vec4 noise(vec3 p) {
	vec3 cell = floor(p);
	vec3 f = fract(p);
	vec3 u = f * f * (3.0 - 2.0 * f);
	vec3 du = 6.0 * f * (1.0 - f);
	float a = hash(cell);
	float b = hash(cell + vec3(1.0, 0.0, 0.0));
	float c = hash(cell + vec3(0.0, 1.0, 0.0));
	float d = hash(cell + vec3(1.0, 1.0, 0.0));
	float e = hash(cell + vec3(0.0, 0.0, 1.0));
	float g = hash(cell + vec3(1.0, 0.0, 1.0));
	float h = hash(cell + vec3(0.0, 1.0, 1.0));
	float i = hash(cell + vec3(1.0, 1.0, 1.0));
	float k1 = b - a;
	float k2 = c - a;
	float k3 = e - a;
	float k4 = a - b - c + d;
	float k5 = a - c - e + h;
	float k6 = a - b - e + g;
	float k7 = -a + b + c - d + e - g - h + i;
	return vec4(
			a + k1 * u.x + k2 * u.y + k3 * u.z + k4 * u.x * u.y + k5 * u.y * u.z + k6 * u.z * u.x + k7 * u.x * u.y * u.z,
			du * vec3(
					k1 + k4 * u.y + k6 * u.z + k7 * u.y * u.z,
					k2 + k5 * u.z + k4 * u.x + k7 * u.z * u.x,
					k3 + k6 * u.x + k5 * u.y + k7 * u.x * u.y));
}

// The eyes on the skin: the white, the iris, the pupil and the lash above. Returns how much of
// an eye is there.
float draw_eyes(inout vec3 color) {
	vec2 eye = vec2(abs(rest.x) - 0.0315, rest.y - 1.6812);
	// The inner corner lies a little lower.
	eye.y -= eye.x * 0.10;
	float half_height = 0.0045 * (1.0 - pow(abs(eye.x) / 0.0148, 2.2));
	float open = smoothstep(0.0, 0.0010, half_height - abs(eye.y)) * step(abs(eye.x), 0.0148) * step(rest.z, -0.05);
	float iris = smoothstep(0.0060, 0.0053, length(eye - vec2(0.0, 0.0008)));
	float pupil = smoothstep(0.0028, 0.0022, length(eye - vec2(0.0, 0.0008)));
	vec3 ball = vec3(0.50, 0.44, 0.39) * (1.0 - 0.55 * smoothstep(0.0, 0.0055, eye.y));
	ball = mix(ball, eye_color * 0.45, iris);
	ball = mix(ball, vec3(0.006), pupil);
	float lash = smoothstep(0.0016, 0.0004, abs(eye.y - half_height)) * step(abs(eye.x), 0.0150) * step(rest.z, -0.05);
	color = mix(color, ball, open);
	color *= 1.0 - 0.75 * lash;
	return open;
}

void fragment() {
	vec3 offset = vec3(37.0, 11.0, 23.0) * seed;
	float away = -VERTEX.z;
	float near = smoothstep(grain_until_m, 1.0, away);
	vec3 color = COLOR.rgb;
	float lime = COLOR.a;
	float roughness = 0.9;
	float metallic = 0.0;
	float specular = 0.3;
	vec3 gradient = vec3(0.0);
	vec3 emission = vec3(0.0);
	vec4 stains = noise(rest * 11.0 + offset.yzx);

	if (matter == CLOTH) {
		const vec3 fold_scale = vec3(15.0, 7.0, 15.0);
		const vec3 crease_scale = vec3(26.0, 40.0, 26.0);
		vec4 folds = noise(rest * fold_scale + offset);
		vec4 creases = noise(rest * crease_scale + offset.zxy + folds.x * 1.5);
		// Sharp creases where an arm bends.
		float bends = exp(-pow((rest.y - 1.13) * 9.0, 2.0)) * smoothstep(0.16, 0.20, abs(rest.x));
		float sharp = 0.16 + 0.30 * bends;
		gradient = folds.yzw * fold_scale * 1.5 + creases.yzw * crease_scale * sharp;
		color *= 0.58 + 0.52 * folds.x + 0.34 * creases.x;
		// Thick wool: a nap of short hairs.
		vec4 nap = noise(rest * vec3(520.0, 380.0, 520.0));
		color *= 1.0 + near * (nap.x - 0.5) * 0.55;
		gradient += nap.yzw * 450.0 * 0.0035 * near;
		specular = 0.18;
	} else if (matter == LEATHER) {
		const vec3 bend_scale = vec3(9.0, 13.0, 9.0);
		const vec3 grain_scale = vec3(210.0);
		vec4 bends = noise(rest * bend_scale + offset);
		vec4 grain = noise(rest * grain_scale);
		vec4 scratches = noise(rest * vec3(34.0, 9.0, 34.0) + offset.zxy);
		gradient = bends.yzw * bend_scale * 0.7 + grain.yzw * grain_scale * 0.006 * near;
		float worn = smoothstep(0.60, 0.82, scratches.x);
		// Water and oil have made it dark in places.
		color *= (0.62 + 0.55 * bends.x) * (1.0 - 0.45 * smoothstep(0.50, 0.72, stains.y * 0.18 + stains.x));
		color = mix(color, color * 1.7 + 0.012, worn * 0.55);
		color *= 1.0 + (grain.x - 0.5) * 0.35 * near;
		roughness = 0.52 + 0.20 * bends.x + 0.12 * worn;
		specular = 0.42;
	} else if (matter == SKIN) {
		vec4 pores = noise(rest * vec3(420.0));
		vec4 blotches = noise(rest * 46.0 + offset);
		color *= 0.88 + 0.24 * blotches.x + (pores.x - 0.5) * 0.16 * near;
		gradient = blotches.yzw * 46.0 * 0.06 + pores.yzw * 420.0 * 0.0022 * near;
		float eye = rest.y > 1.6 ? draw_eyes(color) : 0.0;
		color *= 1.0 - 0.32 * smoothstep(0.52, 0.80, stains.x) * (1.0 - eye);
		roughness = mix(0.56, 0.12, eye);
		specular = 0.42;
		lime *= 1.0 - eye;
	} else if (matter == METAL) {
		vec4 dents = noise(rest * 90.0 + offset);
		vec4 rust = noise(rest * 38.0 + offset.zxy);
		// Steel that is used every day does not rust as iron does.
		float rusty = smoothstep(0.52, 0.80, rust.x) * 0.8 * smoothstep(0.36, 0.14, COLOR.g);
		gradient = dents.yzw * 90.0 * 0.010;
		color = mix(color * (0.85 + 0.3 * dents.x), vec3(0.075, 0.034, 0.016), rusty);
		metallic = 0.75 * (1.0 - rusty);
		roughness = mix(0.40 + 0.15 * dents.x, 0.92, rusty);
		specular = 0.5;
	} else if (matter == WOOD) {
		vec4 grain = noise(rest * vec3(160.0, 160.0, 9.0) + offset);
		color *= 0.66 + 0.62 * grain.x;
		gradient = grain.yzw * vec3(160.0, 160.0, 9.0) * 0.006;
		roughness = 0.62;
	} else if (matter == HAIR) {
		const vec3 strand_scale = vec3(330.0, 26.0, 330.0);
		const vec3 lock_scale = vec3(95.0, 15.0, 95.0);
		vec4 strands = noise(rest * strand_scale + rest.y * 60.0);
		vec4 locks = noise(rest * lock_scale + offset);
		color *= 0.35 + 0.75 * locks.x + 0.55 * mix(0.5, strands.x, near);
		gradient = locks.yzw * lock_scale * 0.045 + strands.yzw * strand_scale * 0.008 * near;
		roughness = 0.62;
		lime *= 0.3;
	} else {
		// A flame is brightest in its middle.
		float facing = abs(dot(NORMAL, VIEW));
		emission = color * glow * mix(0.35, 1.0, facing * facing);
		lime = 0.0;
	}

	// Lime is wiped down the cloth and leaves dust. Fine drops lie only where there is much of it.
	vec4 wiped = noise(rest * vec3(46.0, 6.5, 46.0) + offset.xzy);
	vec4 rubbed = noise(rest * vec3(130.0, 46.0, 130.0) + offset.zyx);
	float drops = noise(rest * vec3(240.0, 200.0, 240.0) + offset.yxz).x;
	float where = smoothstep(0.86 - lime * 0.60, 1.25 - lime * 0.60, stains.x * 0.55 + wiped.x * 0.45);
	float white = where * smoothstep(0.20, 0.80, rubbed.x * 0.65 + wiped.x * 0.35) * 0.70;
	white = max(white, 0.55 * smoothstep(0.80, 0.90, drops) * smoothstep(0.15, 0.55, lime * (0.5 + stains.x)));
	white = max(white, 0.13 * lime * (0.5 + rubbed.x));
	color = mix(color, lime_color * 0.62, white * step(0.001, lime));
	roughness = mix(roughness, 0.96, white);
	metallic *= 1.0 - white;

	ALBEDO = color;
	EMISSION = emission;
	ROUGHNESS = roughness;
	METALLIC = metallic;
	SPECULAR = specular;
	// The gradient is that of the resting body. A bent arm turns it a little wrong, which nobody
	// sees in folds.
	vec3 slope = (VIEW_MATRIX * MODEL_MATRIX * vec4(gradient, 0.0)).xyz;
	slope -= NORMAL * dot(slope, NORMAL);
	NORMAL = normalize(NORMAL - slope * fold_depth);
	// Most lamps cast no shadow, so lamps below a floor would light a man from under it.
	float downward = -(INV_VIEW_MATRIX * vec4(NORMAL, 0.0)).y;
	AO = 1.0 - 0.7 * smoothstep(0.25, 0.8, downward);
	AO_LIGHT_AFFECT = 1.0;
}
