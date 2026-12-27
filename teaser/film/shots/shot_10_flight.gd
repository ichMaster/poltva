extends TeaserTown
## Shot 10: the water breaks out of the large tunnel into the town, and the people run over bridges and
## stairs with their lanterns. Two pictures: the tunnel with a bridge full of people before it, then the
## end of that bridge, to which they run.

const CUT_S: float = 5.0 / 3.0
const FLIGHT_SPEED: float = 3.7
## How fast the front runs over the reservoir, for what floats on it.
const FRONT_SPEED: float = 11.0
## The flood alone, so that the cold light of the dome does not make its foam blue.
const FLOOD_LAYER: int = 1 << 9
const DOME_ON_FLOOD: Color = Color(0.60, 0.56, 0.50)

var _flood: TeaserFlood
var _boats: Array[Node3D] = []
var _boats_rest: Array[Transform3D] = []


func build() -> void:
	cuts = [CUT_S]
	add_town()
	add_camera(50.0)
	(stage as TeaserSet).swing = 20.0
	for w: int in 6:
		for k: int in (13 if w == 3 or w == 4 else 8):
			var things: StringName = [&"lantern", &"none", &"bundle", &"none"][(k + w) % 4]
			var person: TeaserFigure = add_walker("Flee%d" % (w + 1), &"run_scared" if k % 3 != 1 else &"run", 1.0 + (2.7 if w == 3 or w == 4 else 3.6) * k + 0.9 * fposmod(k * 0.618 + w * 0.3, 1.0), FLIGHT_SPEED + 0.25 * sin(k * 2.0 + w), things, 0.32 * sin(k * 1.9 + w))
			person.time_s += fposmod(k * 1.7 + w, 4.8)
			person.open_mouth(0.75 if k % 2 else 0.3)
	for node: Node in stage.get_node("Smoke").get_children():
		(node as Node3D).visible = (node as Node3D).position.z < -16.0
	_flood = TeaserFlood.new()
	_flood.place = "10_flight"
	_flood.drops.set_shader_parameter(&"drop_size", 0.04)
	_flood.water.set_shader_parameter(&"foam_gain", 0.7)
	_flood.water.set_shader_parameter(&"foam_color", Color(0.52, 0.43, 0.32))
	_flood.water.set_shader_parameter(&"hides_calm", 0.10)
	add_child(_flood)
	for part: Node in _flood.get_children():
		(part as GeometryInstance3D).layers = FLOOD_LAYER
	for lift: String in ["LiftMiddle", "LiftDome"]:
		var cold: Light3D = light(lift)
		var plain: Light3D = cold.duplicate() as Light3D
		cold.light_cull_mask &= ~FLOOD_LAYER
		plain.light_cull_mask = FLOOD_LAYER
		plain.light_color = DOME_ON_FLOOD
		plain.light_energy *= 0.6
		plain.light_volumetric_fog_energy = 0.0
		cold.get_parent().add_child(plain)
	# The lanterns of the tunnel, behind and beside the water that comes out of it.
	add_light(Vector3(0.0, 5.6, -33.5), Color(1.0, 0.70, 0.42), 6.0, 13.0, false, 0.3)
	add_light(Vector3(-5.2, 5.2, -24.5), Color(1.0, 0.66, 0.38), 2.4, 12.0, false, 0.2)
	for node: Node in stage.get_node("Boats").get_children():
		_boats.append(node as Node3D)
		_boats_rest.append((node as Node3D).transform)


func show_at(time_s: float, _step_s: float) -> void:
	# The second picture begins a little earlier than the first one ends.
	var is_first: bool = time_s < CUT_S - 0.001
	_flood.starts_at_s = 0.85 if is_first else 0.35
	_flood.pace = 1.2 if is_first else 0.93
	_flood.show_at(time_s)
	if time_s < CUT_S - 0.001:
		var share: float = time_s / CUT_S
		camera.fov = 40.0
		aim(Vector3(6.4, 4.9, 3.4).lerp(Vector3(6.1, 5.0, 2.2), share), Vector3(0.4, 3.3, -22.0))
	else:
		var share: float = (time_s - CUT_S) / (length_s - CUT_S)
		camera.fov = 48.0
		aim(at(22.7, 61.5, 5.75).lerp(at(23.1, 62.5, 5.85), share), Vector3(5.0, 3.3, -15.5))
	hold_by_hand(time_s, 1.1, 1.8)
	for i: int in _boats.size():
		_carry_off(_boats[i], _boats_rest[i], time_s, i)


## A boat waits until the front has come, then it is lifted, turned over and carried along.
func _carry_off(boat: Node3D, rest: Transform3D, time_s: float, number: int) -> void:
	var away: Vector3 = (rest.origin - Vector3(0.0, 0.0, -29.0))
	var for_s: float = maxf(time_s - _flood_reaches(away.length()), 0.0)
	var along: Vector3 = away.normalized() * FRONT_SPEED * 0.6 * (for_s - 0.3 * (1.0 - exp(-for_s / 0.3)))
	var up: float = 1.3 * (1.0 - exp(-for_s * 3.0))
	var side: float = 1.0 if number % 2 else -1.0
	boat.transform = Transform3D(Basis(away.normalized().cross(Vector3.UP), -minf(for_s * 1.6, 1.1)) * Basis(Vector3.UP, side * for_s * 1.2) * rest.basis, rest.origin + along + Vector3.UP * up)


func _flood_reaches(distance_m: float) -> float:
	return 0.25 + distance_m / FRONT_SPEED
