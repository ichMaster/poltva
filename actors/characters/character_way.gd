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
## Nobody walks up to somebody who stands at the end of the way nearer than this.
const STOPS_AT_M: float = 0.75

## Where the feet are.
var position: Vector3
## Rotation around y in radians. Zero looks along -z.
var heading: float = 0.0
var is_climbing: bool = false
## Of the last step, metres per second.
var speed: float = 0.0

var _points: PackedVector3Array
## The way from the first point to each of them.
var _until: PackedFloat64Array = [0.0]
var _passed_m: float = 0.0
## Beside the line, and how far that may be.
var _aside: Vector3 = Vector3.ZERO
var _room_m: float


func _init(points: PackedVector3Array, room_beside_m: float) -> void:
	_points = points
	_room_m = room_beside_m
	for index: int in range(1, points.size()):
		_until.append(_until[-1] + points[index].distance_to(points[index - 1]))
	put_at(false)


## Whether this end is reached: the upper one, or the one of every day.
func is_at(upper: bool) -> bool:
	return _passed_m >= _until[-1] if upper else _passed_m <= 0.0


func put_at(upper: bool) -> void:
	_passed_m = _until[-1] if upper else 0.0
	_aside = Vector3.ZERO
	speed = 0.0
	is_climbing = false
	position = _points[-1] if upper else _points[0]


## One step toward an end. "others" are the feet of whoever could be in the way.
func advance(delta: float, upward: bool, walks_m_s: float, climbs_m_s: float, others: PackedVector3Array) -> void:
	speed = 0.0
	if is_at(upward):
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
	speed = climbs_m_s if is_climbing else walks_m_s
	_passed_m = clampf(_passed_m + speed * delta * (1.0 if upward else -1.0), 0.0, _until[-1])
	var along: Vector3 = _wall_of(part) if is_climbing else ahead.normalized() * (1.0 if upward else -1.0)
	heading = atan2(-along.x, -along.z)
	var left: Vector3 = Vector3(ahead.z, 0.0, -ahead.x).normalized()
	var line: Vector3 = _point_at(part)
	_aside = _aside.move_toward(left * _wanted_aside(line, along, left, others), STEPS_ASIDE_M_S * delta)
	position = line + _aside


## How far to the left of the line it goes on now, so that somebody ahead is passed.
func _wanted_aside(line: Vector3, along: Vector3, left: Vector3, others: PackedVector3Array) -> float:
	var near_end: float = minf(_passed_m, _until[-1] - _passed_m)
	if is_climbing or near_end < PASSES_AT_M:
		return 0.0
	for other: Vector3 in others:
		var way: Vector3 = other - line
		if absf(way.y) > 1.5 or way.dot(along) < -PASSES_AT_M or way.dot(along) > NOTICES_AT_M:
			continue
		var beside: float = way.dot(left)
		if absf(beside) < PASSES_AT_M:
			return clampf(beside - PASSES_AT_M if beside > 0.0 else beside + PASSES_AT_M, -_room_m, _room_m)
	return 0.0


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
