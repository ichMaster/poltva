extends TeaserShot
## Shot 09: a dark tunnel. Seen from afar the water comes round the bend and puts out one lantern after the
## other. Then the camera is low over the channel, the last lantern goes out, and the water is there.

const CUT_S: float = 5.0 / 3.0
## When the water takes the lanterns of the set, from the farthest to the nearest.
const LAMPS_OUT_AT: Dictionary[String, float] = {"Lamp6": 0.40, "Lamp5": 0.80, "Lamp4": 1.15, "Lamp3": 1.50, "Lamp2": 2.35, "Lamp1": 2.95}

var _far: TeaserFlood
var _front: TeaserFlood
var _lamps: Dictionary[String, Light3D] = {}
var _full: Dictionary[String, float] = {}
var _near: OmniLight3D


func build() -> void:
	add_set("09_wave")
	add_camera(26.0)
	cuts = [CUT_S]
	air.volumetric_fog_density *= 0.05
	air.ambient_light_energy *= 0.25
	_far = _add_flood("09_wave", 0.62, 0.78, 2.2)
	_far.drops.set_shader_parameter(&"drop_size", 0.026)
	_far.mist.set_shader_parameter(&"opacity", 0.06)
	_far.water.set_shader_parameter(&"front_foam", 0.55)
	_far.water.set_shader_parameter(&"ripple", 2.5)
	_far.water.set_shader_parameter(&"grain", 1.6)
	_far.mist.set_shader_parameter(&"mist_color", Color(0.72, 0.62, 0.50))
	_front = _add_flood("09_front", 0.16 - CUT_S * 0.85, 0.85, 0.5)
	_front.water.set_shader_parameter(&"hides_calm", 0.45)
	# One dark mass, torn only at its crests.
	_front.water.set_shader_parameter(&"tears", 0.7)
	_front.mist.set_shader_parameter(&"spray", 0.3)
	_front.mist.set_shader_parameter(&"opacity", 0.22)
	for lamp: String in LAMPS_OUT_AT:
		_lamps[lamp] = stage.get_node("Lanterns/%s/Light" % lamp) as Light3D
		_full[lamp] = _lamps[lamp].light_energy
	for lift: String in ["Lift1", "Lift2", "Lift3"]:
		light(lift).light_specular = 0.0
	# Of the lantern behind the camera. It shows the front at the end, when all others are out.
	_near = add_light(Vector3(1.6, 3.6, 4.2), Color(1.0, 0.84, 0.66), 0.0, 16.0, false, 0.2)


func _add_flood(place: String, starts_at_s: float, pace: float, foam: float) -> TeaserFlood:
	var flood: TeaserFlood = TeaserFlood.new()
	flood.place = place
	flood.starts_at_s = starts_at_s
	flood.pace = pace
	flood.water.set_shader_parameter(&"foam_gain", foam)
	add_child(flood)
	return flood


func show_at(time_s: float, _step_s: float) -> void:
	var is_near: bool = time_s >= CUT_S - 0.001
	_far.visible = not is_near
	_front.visible = is_near
	for lamp: String in _lamps:
		var gone_s: float = time_s - LAMPS_OUT_AT[lamp]
		var left: float = 1.0 if gone_s < 0.0 else clampf(1.0 - gone_s / 0.12, 0.0, 1.0)
		_lamps[lamp].light_energy = _full[lamp] * left * flicker(time_s, float(lamp.unicode_at(4)), 0.2)
	if not is_near:
		# The place of the camera stays dark.
		_lamps["Lamp1"].light_energy *= 0.35
	if is_near:
		_front.show_at(time_s)
		_near.light_energy = 1.0
		camera.fov = 50.0
		var share: float = (time_s - CUT_S) / (length_s - CUT_S)
		aim(Vector3(-0.9, 0.75 + 0.25 * share, 3.6 + 0.5 * share), Vector3(0.5, 1.25, -10.0), 0.02)
		hold_by_hand(time_s, 0.6 + 2.4 * share, 1.8)
	else:
		_far.show_at(time_s)
		_near.light_energy = 0.0
		camera.fov = 26.0
		aim(Vector3(0.9, 1.5, 5.5 + 0.5 * time_s), Vector3(-0.35, 1.7, -30.0))
		hold_by_hand(time_s, 0.3 + 0.7 * time_s, 1.6)
