extends TeaserShot
## Shot 11: the camera runs behind Myroslava and the child. The water overtakes it and reaches for their
## heels. The child looks back, she does not.

const SPEED: float = 3.9

var _flood: TeaserFlood
var _her: TeaserFigure
var _child: TeaserFigure
var _full: Dictionary[Light3D, float] = {}


func build() -> void:
	add_set("11_run")
	add_camera(52.0)
	(stage as TeaserSet).swing = 16.0
	_her = add_person(&"myroslava", 1)
	_her.set_light(0.15)
	_her.walk_along(way("Run"), &"run_holding_hand", 15.6, SPEED)
	_child = add_person(&"child_1", 3)
	_child.aside_m = 0.38
	_child.walk_along(way("Run"), &"run_led", 15.6 - 0.42, SPEED)
	_child.hold_hand_of(_her)
	_flood = TeaserFlood.new()
	_flood.place = "11_run"
	# So the front is beside the camera after 1.5 s and at their heels after 3.
	_flood.starts_at_s = 0.2
	_flood.pace = 0.76
	_flood.water.set_shader_parameter(&"foam_gain", 0.4)
	_flood.water.set_shader_parameter(&"tears", 0.6)
	_flood.mist.set_shader_parameter(&"spray", 0.10)
	_flood.water.set_shader_parameter(&"end_plane", Vector4(0.0, 0.0, -1.0, 18.8))
	_flood.mist.set_shader_parameter(&"opacity", 0.02)
	air.volumetric_fog_density *= 0.25
	add_child(_flood)
	for lamp: Node in stage.get_node("Lanterns").find_children("*", "OmniLight3D", true, false):
		_full[lamp as Light3D] = (lamp as Light3D).light_energy
	# Its beam lies across the way where the water overtakes them, and would light all the spray there.
	light("Side1").light_energy *= 0.4
	light("Side1").light_volumetric_fog_energy *= 0.3


func show_at(time_s: float, _step_s: float) -> void:
	_flood.show_at(time_s)
	# The lanterns are nearer to the camera at the end. The picture stays as dark as at the beginning.
	for lamp: Light3D in _full:
		lamp.light_energy = _full[lamp] * lerpf(1.0, 0.5, ease_between(0.8, 2.3, time_s))
	# She does not look round to the child: one would see her cheek.
	_her.look_at_point(_her.global_position + Vector3(-0.4, 1.4, -8.0), 0.9)
	# The camera runs a little slower than they do, so they get away from it.
	var along: Vector3 = Vector3(0.0, 0.0, -3.45 * time_s)
	var from: Vector3 = mark("Cameras/From").global_position + along + Vector3(0.2, 0.72, 0.0)
	var step: float = sin(time_s * TAU * 2.7)
	aim(from + Vector3(0.0, 0.03 * absf(step), 0.0), _her.global_position + Vector3(0.1, 0.75, -0.6), 0.012 * sin(time_s * TAU * 1.35))
	hold_by_hand(time_s, 1.5, 2.2)
