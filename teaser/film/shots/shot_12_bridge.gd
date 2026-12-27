extends TeaserShot
## Shot 12: from behind and a little above. The water shoots out of the mouth below the camera and takes the
## bridge plank by plank. She pushes the child ahead and leaps after it, away from the camera.

const LONG_M: float = 15.0
const SPEED: float = 4.4
## When the front takes the first plank, and how fast it goes along the bridge.
const BREAKS_AT: float = 0.62
const BREAKS_WITH: float = 7.3
const LEAPS_AT_S: float = 1.62
## When the water takes the lamps in the niches and the lantern at the near end of the bridge.
const LAMPS_OUT_AT: Dictionary[String, float] = {"Lights/NicheLeft": 1.95, "Lights/NicheRight": 2.15, "Lanterns/NearPost/Light": 1.45}

var _flood: TeaserFlood
var _her: TeaserFigure
var _child: TeaserFigure
## Every part of the bridge with its place, the moment when it tears off, its speed then and its spin.
var _parts: Array[Dictionary] = []
var _behind: OmniLight3D
var _full: Dictionary[String, float] = {}
var _leaps: bool = false


func build() -> void:
	add_set("12_bridge")
	add_camera(50.0)
	air.volumetric_fog_density *= 0.3
	air.adjustment_contrast = 1.16
	air.adjustment_saturation *= 0.82
	(stage as TeaserSet).swing = 14.0
	_her = add_person(&"myroslava", 1)
	_her.set_light(0.12)
	_her.walk_along(way("Cross"), &"run", 8.6, SPEED)
	_child = add_person(&"child_1", 3)
	_child.aside_m = 0.22
	_child.walk_along(way("Cross"), &"run", 10.1, SPEED * 1.03)
	for number: int in 3:
		add_person_at(StringName("resident_%d" % [3, 8, 11][number]), 30 + number, "Places/Waiting%d" % (number + 1), &"reach_out" if number < 2 else &"help", 0.4 * number, &"lantern" if number == 2 else &"none")
	_flood = TeaserFlood.new()
	_flood.place = "12_bridge"
	_flood.starts_at_s = 0.5
	_flood.pace = 0.85
	_flood.drops.set_shader_parameter(&"drop_size", 0.04)
	_flood.water.set_shader_parameter(&"hides_calm", 0.12)
	_flood.mist.set_shader_parameter(&"spray", 0.08)
	# What is thrown higher than the platform hangs there like a cloth.
	_flood.water.set_shader_parameter(&"end_plane", Vector4(0.0, 1.0, 0.0, 8.6))
	_flood.water.set_shader_parameter(&"deep_color", Color(0.16, 0.125, 0.09))
	add_child(_flood)
	# What the water has of the light behind the camera: cold, so that it stands out before the gate.
	add_light(Vector3(-3.5, 12.5, 1.5), Color(0.90, 0.88, 0.84), 24.0, 17.0, false, 0.0)
	# What the gate gives the water from behind, once the lamps in the niches are gone.
	_flood.water.set_shader_parameter(&"foam_gain", 0.8)
	_behind = add_light(Vector3(0.0, 8.3, -15.5), Color(1.0, 0.88, 0.72), 0.0, 16.0, false, 0.0)
	_behind.light_specular = 2.0
	for lamp: String in LAMPS_OUT_AT:
		_full[lamp] = (stage.get_node(lamp) as Light3D).light_energy
	var chance: RandomNumberGenerator = RandomNumberGenerator.new()
	chance.seed = 12
	for node: Node in stage.get_node("Bridge").find_children("*", "MeshInstance3D", true, false):
		var part: Node3D = node as Node3D
		var is_plank: bool = String(part.name).begins_with("Plank")
		var along: float = -part.global_position.z
		_parts.append({
			"node": part, "rest": part.global_transform,
			"at": BREAKS_AT + along / BREAKS_WITH + chance.randf_range(-0.06, 0.10),
			"speed": Vector3(chance.randfn(0.0, 1.3), chance.randf_range(-0.5, 3.6), -chance.randf_range(2.0, 6.0)) * (1.0 if is_plank else 0.5),
			"axis": Vector3(chance.randfn(), chance.randfn() * 0.6, chance.randfn()).normalized(),
			"spin": chance.randf_range(3.0, 11.0) if is_plank else chance.randf_range(0.8, 2.2),
		})


## How far the bridge is thrown up and down at a place, more and more before the tear reaches it.
func _throw(along_m: float, time_s: float) -> float:
	var near: float = clampf(1.0 - (along_m - (time_s - BREAKS_AT) * BREAKS_WITH) / 9.0, 0.0, 1.0)
	var end: float = sin(clampf(along_m / LONG_M, 0.0, 1.0) * PI)
	return end * (0.035 * sin(time_s * 13.0 - along_m * 1.1) + near * 0.16 * sin(time_s * 21.0 - along_m * 1.5))


func show_at(time_s: float, _step_s: float) -> void:
	_flood.show_at(time_s)
	for lamp: String in LAMPS_OUT_AT:
		(stage.get_node(lamp) as Light3D).light_energy = _full[lamp] * (1.0 - clampf((time_s - LAMPS_OUT_AT[lamp]) / 0.15, 0.0, 1.0))
	_behind.light_energy = 2.6 * ease_between(1.8, 2.3, time_s)
	# At first the mist is before the camera, later it stands over the water.
	_flood.mist.set_shader_parameter(&"opacity", lerpf(0.015, 0.07, ease_between(1.6, 2.4, time_s)))
	# After them, above the bridge that falls to pieces.
	var share: float = ease_between(-0.9, length_s + 1.3, time_s)
	aim(Vector3(0.45, 10.3, 1.9).lerp(Vector3(0.75, 11.1, -7.4), share), Vector3(0.0, 8.1, -7.0).lerp(Vector3(-0.1, 6.4, -16.0), share))
	hold_by_hand(time_s, 1.5 + 1.2 * ease_between(0.4, 1.2, time_s), 2.2)
	if not _leaps and time_s >= LEAPS_AT_S:
		_leaps = true
		_her.walk_along(way("Cross"), &"leap", _her.get_along_m(), SPEED)
		_her.time_s = 0.0
	for part: Dictionary in _parts:
		var node: Node3D = part["node"]
		var rest: Transform3D = part["rest"]
		var gone_s: float = time_s - float(part["at"])
		if gone_s <= 0.0:
			node.global_transform = Transform3D(rest.basis, rest.origin + Vector3.UP * _throw(-rest.origin.z, time_s))
			continue
		var speed: Vector3 = part["speed"]
		var place: Vector3 = rest.origin + speed * gone_s + Vector3.DOWN * 4.9 * gone_s * gone_s
		node.global_transform = Transform3D(Basis(part["axis"] as Vector3, float(part["spin"]) * gone_s) * rest.basis, place)
		node.visible = place.y > -0.3


func settle(time_s: float) -> void:
	for person: TeaserFigure in [_her, _child] as Array[TeaserFigure]:
		person.global_position.y += _throw(-person.global_position.z, time_s)
