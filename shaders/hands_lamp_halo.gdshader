shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
// The lit damp air right before the glass of her lamp, a soft round spot that faces her.

group_uniforms driven_by_the_script;
/** How strongly the lamp shines, 0 to 1. */
uniform float own_lamp : hint_range(0.0, 1.0) = 0.0;
group_uniforms look;
uniform vec3 color : source_color = vec3(1.0, 0.68, 0.36);
uniform float strength = 0.55;

void fragment() {
	float beyond = length(UV * 2.0 - 1.0);
	float soft = max(1.0 - beyond, 0.0);
	ALBEDO = color * own_lamp * strength * (soft * soft * 0.7 + smoothstep(0.75, 1.0, soft) * 0.8);
}
