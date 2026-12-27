shader_type spatial;
render_mode cull_disabled, shadows_disabled, diffuse_lambert_wrap;
// Falling drops. INSTANCE_CUSTOM: metres it falls, seconds between two drops, phase, size.

uniform vec3 tone : source_color = vec3(0.8, 0.82, 0.8);

varying float seen;

void vertex() {
	float height = INSTANCE_CUSTOM.x;
	float age = fract(TIME / INSTANCE_CUSTOM.y + INSTANCE_CUSTOM.z) * INSTANCE_CUSTOM.y;
	float fallen = 4.9 * age * age;
	seen = step(fallen, height);
	// Longer the faster it is, as a film camera with 1/50 s sees it.
	float streak = clamp(9.8 * age * 0.02, 0.012, 0.22);
	vec3 place = MODEL_MATRIX[3].xyz - vec3(0.0, fallen, 0.0);
	vec3 to_eye = CAMERA_POSITION_WORLD - place;
	vec3 x = normalize(vec3(to_eye.z, 0.0, -to_eye.x));
	vec3 world = place + x * VERTEX.x * 0.011 * INSTANCE_CUSTOM.w + vec3(0.0, VERTEX.y * streak, 0.0);
	VERTEX = (inverse(MODEL_MATRIX) * vec4(world, 1.0)).xyz * seen;
	NORMAL = normalize(to_eye);
}

void fragment() {
	ALBEDO = tone;
	ROUGHNESS = 0.1;
	SPECULAR = 0.8;
	ALPHA = seen * 0.6 * smoothstep(0.5, 0.2, abs(UV.x - 0.5)) * smoothstep(0.5, 0.25, abs(UV.y - 0.5));
	// Close to the camera a drop would be a bright line over the picture.
	ALPHA *= smoothstep(1.5, 5.0, -VERTEX.z);
}
