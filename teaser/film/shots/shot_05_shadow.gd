extends TeaserShot
## Shot 05: a narrow passage. A lamp stands low before her at the pipes and throws her shadow back over the
## wall, toward the camera and much larger than she is: the head, the shoulders, the arm on the pipe, the gun.
## It comes along the wall and shrinks to her as she reaches the lamp. One sees her only from behind.
##
## The set is turned round like in a mirror, so that the pipes are at her right hand.

const ENERGY: float = 3.4
const PIPE: Vector3 = Vector3(0.70, 1.385, 0.0)
const SPEED: float = 0.52
## Where the lamp burns: it hangs at the pipe. Its height and distance from her make the shadow fill the wall and not the ceiling.
const FLAME: Vector3 = Vector3(0.56, 1.27, -0.75)

var _her: TeaserFigure
var _flame: OmniLight3D


func build() -> void:
	add_set("05_shadow")
	stage.scale = Vector3(-1.0, 1.0, 1.0)
	add_camera(54.0)
	air.volumetric_fog_density *= 0.3
	light("LowLamp").visible = false
	light("LowLampGlow").light_energy *= 0.5
	var lamp: Node3D = stage.find_child("LampModel", true, false) as Node3D
	lamp.position = Vector3(-FLAME.x, FLAME.y + 0.19, FLAME.z)
	(lamp.find_child("LampCrate", true, false) as Node3D).visible = false
	no_shadow_of(lamp)
	_flame = add_light(FLAME, Color(1.0, 0.62, 0.34), ENERGY, 12.0, true, 0.25)
	_flame.light_size = 0.012
	_flame.omni_attenuation = 0.8
	# All of the shadow map for this one light: the edge of the shadow is what one looks at.
	get_viewport().positional_shadow_atlas_quad_0 = Viewport.SHADOW_ATLAS_QUADRANT_SUBDIV_1
	_her = add_person(&"myroslava", 1)
	_her.set_light(0.0)
	_her.walk_along(add_way([Vector3(-0.17, 0.0, 3.0), Vector3(-0.17, 0.0, -2.0), Vector3(-0.17, 0.0, -8.0), Vector3(-0.15, 0.0, -16.0)]), &"slide_hand", 2.0, SPEED)


func show_at(time_s: float, _step_s: float) -> void:
	_flame.light_energy = ENERGY * flicker(time_s, 2.0, 0.05)
	_her.touch(PIPE + Vector3(0.0, 0.0, _her.global_position.z - 0.22), Vector3.UP, 1.0)
	# At the flame: from there the outline of her head is the one from the front, so the shadow has no profile.
	# When she comes near to it she looks ahead again, or one would see her cheek.
	_her.look_at_point((FLAME + Vector3(-0.12, 0.1, 0.0)).lerp(Vector3(-0.25, 1.5, -5.0), ease_between(1.3, 2.3, time_s)), 0.9)
	var share: float = ease_between(-0.8, length_s + 0.8, time_s)
	aim(Vector3(0.45, 1.5, 4.85 - 0.35 * share), Vector3(-1.3, 1.52, 1.0 - 0.9 * share))
	hold_by_hand(time_s, 0.2, 0.5)
