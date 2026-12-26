class_name ViewPath
extends RefCounted
## A movement given by some of its moments: [time, place in metres, turn in degrees around x, y and
## z]. Between them it runs without a jump of the speed, stands still where two moments are the
## same, and never goes farther than they say.


## The place and the turn at a time.
static func at(path: Array[Array], time: float) -> Array[Vector3]:
	var last: int = path.size() - 1
	if time <= (path[0][0] as float):
		return [path[0][1], path[0][2]]
	if time >= (path[last][0] as float):
		return [path[last][1], path[last][2]]
	var index: int = 1
	while time > (path[index][0] as float):
		index += 1
	var result: Array[Vector3] = []
	for part: int in [1, 2]:
		result.append(_between(path, index - 1, part, time))
	return result


static func transform_at(path: Array[Array], time: float) -> Transform3D:
	var found: Array[Vector3] = at(path, time)
	return Transform3D(Basis.from_euler(found[1] * (PI / 180.0)), found[0])


static func _between(path: Array[Array], index: int, part: int, time: float) -> Vector3:
	var from: float = path[index][0]
	var length: float = (path[index + 1][0] as float) - from
	var t: float = (time - from) / length
	var start: Vector3 = path[index][part]
	var end: Vector3 = path[index + 1][part]
	var first: Vector3 = _speed(path, index, part) * length
	var second: Vector3 = _speed(path, index + 1, part) * length
	var t2: float = t * t
	var t3: float = t2 * t
	return (
		start * (2.0 * t3 - 3.0 * t2 + 1.0) + first * (t3 - 2.0 * t2 + t)
		+ end * (3.0 * t2 - 2.0 * t3) + second * (t3 - t2)
	)


## How fast it goes through one of its moments. It stands where it turns back.
static func _speed(path: Array[Array], index: int, part: int) -> Vector3:
	if index == 0 or index == path.size() - 1:
		return Vector3.ZERO
	var before: Vector3 = _slope(path, index - 1, part)
	var after: Vector3 = _slope(path, index, part)
	var speed: Vector3 = Vector3.ZERO
	for axis: int in 3:
		if before[axis] * after[axis] > 0.0:
			speed[axis] = 2.0 * before[axis] * after[axis] / (before[axis] + after[axis])
	return speed


static func _slope(path: Array[Array], index: int, part: int) -> Vector3:
	var length: float = (path[index + 1][0] as float) - (path[index][0] as float)
	return ((path[index + 1][part] as Vector3) - (path[index][part] as Vector3)) / length
