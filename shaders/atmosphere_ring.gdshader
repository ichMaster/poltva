shader_type spatial;
render_mode unshaded, blend_add, cull_disabled, skip_vertex_transform, depth_draw_never, shadows_disabled, fog_disabled;
// The ring a drop from atmosphere_drip leaves: wide and slow on water, a small wet flash on
// stone and wood. It is seen by the lamps it reflects: all of them light it softly, and the one
// that stands best for a reflection makes the glint.

#include "res://shaders/atmosphere_lamps.gdshaderinc"

uniform float water_radius = 0.34;
uniform float solid_radius = 0.09;
uniform float brightness = 0.9;
// Little of the ambient light, or the rings would glow when the lamps are out.
uniform float ambient_share : hint_range(0.0, 1.0) = 0.3;
uniform vec3 ambient = vec3(0.0);
uniform float soft_share = 0.3;
uniform float glint_share = 6.0;
uniform float haze_density = 0.01;

varying flat vec3 soft_light;
varying flat vec3 glint_light;
// Halfway between the eye and the lamp of the glint; a wave that faces this way flashes.
varying flat vec3 glint_normal;
varying flat float splash;
varying flat float on_water;

void vertex() {
	splash = INSTANCE_CUSTOM.z;
	on_water = INSTANCE_CUSTOM.w;
	float radius = splash < 0.0 ? 0.0 : mix(solid_radius, water_radius, on_water) * COLOR.r;
	vec3 middle = MODEL_MATRIX[3].xyz;
	vec4 place = VIEW_MATRIX * vec4(middle + vec3(VERTEX.x * 2.0 * radius, 0.015, VERTEX.z * 2.0 * radius), 1.0);
	float visibility = exp(place.z * haze_density) * (1.0 - splash) * step(0.0, splash);
	// Towards the eye by a few centimetres, so that waves and brick relief do not cut the ring.
	place.xyz *= 1.0 - 0.05 / max(length(place.xyz), 0.2);
	VERTEX = place.xyz;

	soft_light = vec3(0.0);
	glint_light = vec3(0.0);
	glint_normal = vec3(0.0, 1.0, 0.0);
	if (visibility > 0.0) {
		vec3 to_eye = normalize(CAMERA_POSITION_WORLD - middle);
		float best = 0.0;
		for (int lamp = 0; lamp < min(lamp_count, MAX_LAMPS); lamp++) {
			vec3 received = light_of_lamp(lamp, middle);
			soft_light += received;
			vec3 halfway = normalize(to_eye + normalize(lamp_places[lamp].xyz - middle));
			float chance = received.r * pow(max(halfway.y, 0.0), 8.0);
			if (chance > best) {
				best = chance;
				glint_light = received;
				glint_normal = halfway;
			}
		}
		vec3 of_spot = light_of_spot(middle);
		soft_light += of_spot;
		vec3 halfway = normalize(to_eye + normalize(spot_place.xyz - middle));
		if (of_spot.r * pow(max(halfway.y, 0.0), 8.0) > best) {
			glint_light = of_spot;
			glint_normal = halfway;
		}
		vec3 tint = vec3(0.85, 1.0, 0.9) * visibility * brightness;
		soft_light = (soft_light * soft_share + ambient * ambient_share) * tint;
		glint_light *= glint_share * tint;
	}
}

void fragment() {
	vec2 at = UV * 2.0 - 1.0;
	float r = length(at);
	float front = sqrt(splash);
	float wave = sin((r - front) * 22.0) * smoothstep(0.32, 0.0, abs(r - front + 0.12));
	float flash = smoothstep(1.0, 0.2, r) * (1.0 - smoothstep(0.0, 0.6, splash));
	vec2 outward = at / max(r, 0.001);
	vec3 slope = normalize(vec3(outward.x * wave * 0.5, 1.0, outward.y * wave * 0.5));
	ALBEDO = soft_light + glint_light * pow(max(dot(slope, glint_normal), 0.0), 60.0);
	ALPHA = mix(flash, max(wave, 0.0), on_water) * smoothstep(1.0, 0.85, r);
}
