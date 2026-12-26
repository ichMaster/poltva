shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, skip_vertex_transform, depth_draw_never, shadows_disabled, fog_disabled;
// One drop from atmosphere_drip: a thin streak while it falls, a few droplets thrown up when
// it lands. It has no light of its own and shows only where lamps reach it.

#include "res://shaders/atmosphere_lamps.gdshaderinc"

uniform float drop_width = 0.009;
uniform float exposure_s = 0.016;
uniform float brightness = 0.7;
// Little of the ambient light, or the drops would glow when the lamps are out.
uniform float ambient_share : hint_range(0.0, 1.0) = 0.35;
uniform vec3 ambient = vec3(0.0);
uniform float crown_height = 0.1;
uniform float haze_density = 0.01;

varying flat vec3 light;
varying flat float splash;

void vertex() {
	vec4 center = VIEW_MATRIX * vec4(MODEL_MATRIX[3].xyz, 1.0);
	vec3 up = (VIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz;
	vec3 across = normalize(cross(up, center.xyz) + vec3(1e-5, 0.0, 0.0));
	float pixel = 2.0 * max(-center.z, 0.0) / (abs(PROJECTION_MATRIX[1][1]) * VIEWPORT_SIZE.y);
	splash = INSTANCE_CUSTOM.z;
	vec2 size = vec2(0.0);
	float visibility = 0.0;
	if (splash >= 0.0) {
		size = vec2(1.6, 1.0) * crown_height;
		visibility = 0.6;
	} else if (INSTANCE_CUSTOM.x > 0.0) {
		// Never thinner than a pixel and a half; what is widened is made fainter instead.
		float drawn = max(drop_width, 1.5 * pixel);
		size = vec2(drawn, drop_width + INSTANCE_CUSTOM.x * exposure_s);
		visibility = drop_width / drawn;
	}
	visibility *= exp(center.z * haze_density) * smoothstep(0.6, 2.5, -center.z);
	VERTEX = center.xyz + across * VERTEX.x * size.x + up * (VERTEX.y + 0.5) * size.y;
	light = vec3(0.0);
	if (visibility > 0.0) {
		light = light_of_lamps(MODEL_MATRIX[3].xyz) + light_of_spot(MODEL_MATRIX[3].xyz) + ambient * ambient_share;
		light *= vec3(0.92, 1.0, 0.95) * visibility * brightness;
	}
}

float droplet(vec2 at, float angle, float reach) {
	float time = splash * 2.2;
	vec2 center = vec2(angle * time * 0.45, reach * (time * 3.2 - time * time * 3.2));
	return smoothstep(0.075, 0.02, length((at - center) * vec2(1.6, 1.0))) * step(0.0, center.y);
}

void fragment() {
	float shape;
	if (splash >= 0.0) {
		vec2 at = vec2(UV.x * 2.0 - 1.0, 1.0 - UV.y);
		shape = droplet(at, -1.0, 0.7) + droplet(at, -0.45, 1.05) + droplet(at, 0.15, 0.85) + droplet(at, 0.6, 1.1) + droplet(at, 1.05, 0.6);
	} else {
		float across = 1.0 - abs(UV.x * 2.0 - 1.0);
		shape = across * smoothstep(0.0, 0.35, UV.y) * smoothstep(1.0, 0.85, UV.y);
	}
	ALBEDO = light;
	ALPHA = min(shape, 1.0);
}
