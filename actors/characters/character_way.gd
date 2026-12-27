class_name CharacterWay
extends RefCounted
## The way of a character between the place of every day and a higher one that stays dry: a
## line of points, with ladders where it goes up or down steeply. It can be walked to and fro
## and turned round anywhere. The heights are those of the points, so nothing asks the physics.

## Somebody who stands in the way is passed at this distance, middle to middle.
const PASSES_AT_M: float = 0.8
## So far ahead somebody in the way is noticed.
const NOTICES_AT_M: float = 2.0
const STEPS_ASIDE_M_S: float = 1.2
## Whoever follows is let past from this distance on.
const NOTICES_BEHIND_M: float = 1.5
## Somebody nearly on the line does not make them change the side to which they have stepped.
const KEEPS_SIDE_M: float = 0.2
## Nobody walks up to somebody who stands at the end of the way nearer than this.
const STOPS_AT_M: float = 0.75
## Where the way is too narrow to pass, whoever lets others go first stops before somebody who
## stands closer to the line than the first number, and squeezes past after so many seconds.
const TOO_NARROW_M: float = 0.45
const PATIENCE_S: float = 2.5

## Where the feet are.
var position: Vector3
## Rotation around y in radians. Zero looks along -z.
var heading: float = 0.0
var is_climbing: bool = false
## Of the last step, metres per second.
var speed: float = 0.0
## Whether they stop before somebody whom they cannot pass. Whoever flees from the water does not.
var lets_others_go_first: bool = false

var _points: PackedVector3Array
## The way from the first point to each of them.
var _until: PackedFloat64Array = [0.0]
var _passed_m: float = 0.0
## Beside the line, and how far that may be on the part that ends with each point.
var _aside: Vector3 = Vector3.ZERO
var _rooms_m: PackedFloat64Array = [0.0]
## The point at which they wait until open() is called, or -1.
var _shut_at: int = -1
var _waited_s: float = 0.0


func _init(points: PackedVector3Array, room_beside_m: float) -> void:
	_points = points.slice(0, 1)
	for index: int in range(1, points.size()):
		append(points[index], room_beside_m)
	put_at(false)


## The way goes on to another point, which is the upper end now. Whoever is on the way or at the
## end has it before them.
func append(point: Vector3, room_beside_m: float) -> void:
	_until.append(_until[-1] + point.distance_to(_points[-1]))
	_points.append(point)
	_rooms_m.append(room_beside_m)


## Only the first points are left, so many of them. Whoever was farther has to be put at an end.
func cut(count: int) -> void:
	_points.resize(count)
	_until.resize(count)
	_rooms_m.resize(count)
	_shut_at = -1


## Something at the last point keeps them from going on, until open() is called.
func shut() -> void:
	_shut_at = _points.size() - 1


func open() -> void:
	_shut_at = -1


## Whether they stand where the way is shut.
func is_before_shut() -> bool:
	return _shut_at >= 0 and _passed_m >= _until[_shut_at]


## Where the way goes on from the point at which it is shut.
func get_point_beyond_shut() -> Vector3:
	return _points[mini(_shut_at + 1, _points.size() - 1)]


## Whether this end is reached: the upper one, or the one of every day.
func is_at(upper: bool) -> bool:
	return _passed_m >= _until[-1] if upper else _passed_m <= 0.0


func put_at(upper: bool) -> void:
	_passed_m = _until[-1] if upper else 0.0
	_aside = Vector3.ZERO
	_waited_s = 0.0
	speed = 0.0
	is_climbing = false
	position = _points[-1] if upper else _points[0]


## One step toward an end. "others" are the feet of whoever could be in the way.
func advance(delta: float, upward: bool, walks_m_s: float, climbs_m_s: float, others: PackedVector3Array) -> void:
	speed = 0.0
	if is_at(upward) or (upward and is_before_shut()):
		return
	var part: int = _part_at(_passed_m, upward)
	var from: Vector3 = _points[part - 1]
	var to: Vector3 = _points[part]
	var ahead: Vector3 = Vector3(to.x - from.x, 0.0, to.z - from.z)
	is_climbing = absf(to.y - from.y) > ahead.length()
	var goal: Vector3 = _points[-1] if upward else _points[0]
	for other: Vector3 in others:
		if position.distance_to(goal) < STOPS_AT_M + 0.5 and other.distance_to(goal) < STOPS_AT_M \
				and position.distance_to(other) < STOPS_AT_M + 0.1:
			return
	var along: Vector3 = _wall_of(part) if is_climbing else ahead.normalized() * (1.0 if upward else -1.0)
	heading = atan2(-along.x, -along.z)
	var left: Vector3 = Vector3(ahead.z, 0.0, -ahead.x).normalized()
	var aside_m: float = _wanted_aside(_point_at(part), along, left, others, _room_at(part, upward))
	speed = climbs_m_s if is_climbing else walks_m_s
	if lets_others_go_first and _has_to_wait(delta, along, left, aside_m, others):
		speed = 0.0
	var end_m: float = _until[_shut_at] if upward and _shut_at >= 0 else _until[-1]
	_passed_m = clampf(_passed_m + speed * delta * (1.0 if upward else -1.0), 0.0, end_m)
	_aside = _aside.move_toward(left * aside_m, STEPS_ASIDE_M_S * delta)
	position = _point_at(part) + _aside


## How far to the left of the line it goes on now, so that somebody ahead or behind can pass.
func _wanted_aside(line: Vector3, along: Vector3, left: Vector3, others: PackedVector3Array, room_m: float) -> float:
	var near_end: float = minf(_passed_m, _until[-1] - _passed_m)
	if is_climbing or near_end < PASSES_AT_M:
		return 0.0
	for other: Vector3 in others:
		var way: Vector3 = other - line
		if absf(way.y) > 1.5 or way.dot(along) < -NOTICES_BEHIND_M or way.dot(along) > NOTICES_AT_M:
			continue
		var beside: float = way.dot(left)
		if absf(beside) < PASSES_AT_M:
			var side: float = -1.0 if beside > 0.0 else 1.0
			if absf(beside) < KEEPS_SIDE_M and not _aside.is_zero_approx():
				side = signf(_aside.dot(left))
			return clampf(beside + side * PASSES_AT_M, -room_m, room_m)
	return 0.0


## The room beside a part. Right before a narrower one they are in line for it already.
func _room_at(part: int, upward: bool) -> float:
	var next: int = part + 1 if upward else part - 1
	var left_m: float = _until[part] - _passed_m if upward else _passed_m - _until[part - 1]
	if next < 1 or next >= _points.size() or left_m > PASSES_AT_M:
		return _rooms_m[part]
	return minf(_rooms_m[part], _rooms_m[next])


## Whether somebody stands right before them whom they cannot pass, for the first seconds.
func _has_to_wait(delta: float, along: Vector3, left: Vector3, aside_m: float, others: PackedVector3Array) -> bool:
	for other: Vector3 in others:
		var way: Vector3 = other - position
		var beside_m: float = (other - (position - _aside)).dot(left) - aside_m
		if not is_climbing and absf(way.y) < 1.5 and way.dot(along) > 0.0 and way.dot(along) < STOPS_AT_M \
				and absf(beside_m) < TOO_NARROW_M:
			_waited_s += delta
			return _waited_s < PATIENCE_S
	_waited_s = 0.0
	return false


## The number of the point at the end of the part in which a place of the way lies.
func _part_at(passed_m: float, upward: bool) -> int:
	for index: int in range(1, _until.size()):
		if passed_m < _until[index] or (not upward and passed_m <= _until[index]):
			return index
	return _until.size() - 1


func _point_at(part: int) -> Vector3:
	var share: float = inverse_lerp(_until[part - 1], _until[part], _passed_m)
	return _points[part - 1].lerp(_points[part], clampf(share, 0.0, 1.0))


## Whoever climbs, up or down, looks to where the way goes on at the top.
func _wall_of(part: int) -> Vector3:
	var top: int = part if _points[part].y > _points[part - 1].y else part - 1
	var beyond: int = clampi(top + (1 if top == part else -1), 0, _points.size() - 1)
	var way: Vector3 = _points[beyond] - _points[top]
	return Vector3(way.x, 0.0, way.z).normalized()
