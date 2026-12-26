class_name FrameWay
extends RefCounted
## The way of a camera that runs through a part of the level, worked out before the run: it costs
## nothing while frames are recorded, and it is the same in every run. The camera looks round once
## where the way begins and then to where it goes.

const BALANCE: Balance = preload("res://data/balance.tres")
const STEP_S: float = 1.0 / 60.0
const LOOK_ROUND_S: float = 2.5
## It looks to the place where it will be after this time.
const LOOK_AHEAD_S: float = 0.7
## Below this distance that place gives no direction, as on a ladder.
const LEAST_AHEAD_M: float = 0.25
const TURN_DEGREES_PER_S: float = 240.0

## One entry per STEP_S.
var _places: PackedVector3Array = []
## In radians, not limited to one turn, so that two of them can be mixed.
var _turns: PackedFloat32Array = []


## `start_turn` is the direction in which the camera looks before it begins, or NAN if it has none.
static func along(points: PackedVector3Array, start_turn: float = NAN) -> FrameWay:
	var way: FrameWay = FrameWay.new()
	var ends_s: PackedFloat64Array = [0.0]
	for index: int in range(1, points.size()):
		ends_s.append(ends_s[-1] + _seconds_between(points[index - 1], points[index]))
	var first: Vector3 = _at_time(points, ends_s, LOOK_AHEAD_S) - points[0]
	var ahead: float = _turn_to(first, 0.0)
	var from: float = ahead if is_nan(start_turn) else start_turn
	ahead = from + TAU + angle_difference(from, ahead)
	for step: int in ceili(LOOK_ROUND_S / STEP_S):
		way._add(points[0], lerpf(from, ahead, smoothstep(0.0, LOOK_ROUND_S, step * STEP_S)))
	var turn: float = ahead
	for step: int in ceili(ends_s[-1] / STEP_S) + 1:
		var place: Vector3 = _at_time(points, ends_s, step * STEP_S)
		var wanted: float = _turn_to(_at_time(points, ends_s, step * STEP_S + LOOK_AHEAD_S) - place, turn)
		var most: float = deg_to_rad(TURN_DEGREES_PER_S) * STEP_S
		turn += clampf(angle_difference(turn, wanted), -most, most)
		way._add(place, turn)
	return way


func seconds() -> float:
	return (_places.size() - 1) * STEP_S


func place_at(elapsed_s: float) -> Vector3:
	return view_at(elapsed_s).origin


func view_at(elapsed_s: float) -> Transform3D:
	var step: float = clampf(elapsed_s / STEP_S, 0.0, _places.size() - 1.0)
	var before: int = floori(step)
	var after: int = mini(before + 1, _places.size() - 1)
	return Transform3D(
		Basis(Vector3.UP, lerpf(_turns[before], _turns[after], step - before)),
		_places[before].lerp(_places[after], step - before)
	)


func last_turn() -> float:
	return _turns[-1]


func _add(place: Vector3, turn: float) -> void:
	_places.append(place)
	_turns.append(turn)


## She runs, but climbs what is steeper than 45 degrees.
static func _seconds_between(from: Vector3, to: Vector3) -> float:
	var way: Vector3 = to - from
	var climbs: bool = absf(way.y) > Vector2(way.x, way.z).length()
	return way.length() / (BALANCE.climb_speed_m_s if climbs else BALANCE.run_speed_m_s)


static func _at_time(points: PackedVector3Array, ends_s: PackedFloat64Array, time_s: float) -> Vector3:
	var next: int = ends_s.bsearch(time_s)
	if next >= points.size():
		return points[-1]
	if next == 0:
		return points[0]
	return points[next - 1].lerp(points[next], inverse_lerp(ends_s[next - 1], ends_s[next], time_s))


## The turn about the vertical axis that looks along `direction`, or `otherwise` if it has none.
static func _turn_to(direction: Vector3, otherwise: float) -> float:
	if Vector2(direction.x, direction.z).length() < LEAST_AHEAD_M:
		return otherwise
	return atan2(-direction.x, -direction.z)
