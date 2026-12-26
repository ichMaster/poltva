class_name GuardWay
extends RefCounted
## The way of a guard: over the navigation mesh, round water that is too deep for him, and
## straight up and down rungs. It knows nothing of why he goes there.

enum Leg {
	GROUND,
	## Straight up or down, on rungs or out of the water.
	RUNGS,
	## Between the rungs and the floor at their top, level.
	EDGE,
}

const BALANCE: Balance = preload("res://data/balance.tres")
## Two points of a way with rungs between them lie this far apart in height, and by this
## factor farther apart in height than in plan. No ground is that steep.
const CLIMB_FROM_M: float = 0.6
const CLIMB_STEEPNESS: float = 1.2
## The mesh of deep water lies on its surface, this exactly, and only links shorter than this
## join it to a floor. The feet of a swimmer are far below: he has to pull himself up to any
## floor that is higher above them than a step.
const SURFACE_M: float = 0.02
const OUT_OF_WATER_M: float = 1.2
const STEP_M: float = 0.3
## Water up to this depth does not matter to him.
const WADE_M: float = 0.5
## A corner of the way is reached at this distance, and the foot of rungs and the end at the
## other one.
const CORNER_M: float = 0.15
const EXACT_M: float = 0.02
## Beside deep water he looks for ground up to this far away. The way goes there this long
## before the water is deep, because its shore is a slope.
const PIECE_M: float = 0.5
const ASIDE_M: float = 5.5
const ASIDE_STEP_M: float = 0.2
## He goes in the middle of that ground, but no farther from the water than half of this.
const LEDGE_M: float = 0.8
const SHORE_M: float = 2.0
## Whoever does not go in stops this far before it.
const EDGE_M: float = 0.4
## The ground beside the water may be this much higher or lower.
const ASIDE_HEIGHT_M: float = 0.4
## And nothing may stand between it and the way, felt for this high above the ground.
const FREE_AT_M: float = 1.0
## A way that was found some time ago is of no use from farther away than this.
const OFF_THE_WAY_M: float = 3.0

## The direction he moves in, or the wall he climbs. Level.
var ahead: Vector3 = Vector3.ZERO

var _map: RID
var _space: PhysicsDirectSpaceState3D
var _ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
var _points: PackedVector3Array = []
var _legs: Array[Leg] = []
## For every leg on rungs the direction toward the wall.
var _walls: PackedVector3Array = []
var _next: int = 0


func _init(world: World3D) -> void:
	_map = world.navigation_map
	_space = world.direct_space_state
	_ray.collision_mask = Enemy.SOLID


## The way over the mesh of these navigation layers, or as near to the goal as they lead.
## Empty if the mesh does not begin where he is.
func search(from: Vector3, goal: Vector3, layers: int) -> PackedVector3Array:
	if NavigationServer3D.map_get_iteration_id(_map) == 0:
		# In the first frame of a level the map is not ready yet, and asking it is an error.
		return PackedVector3Array()
	var path: PackedVector3Array = NavigationServer3D.map_get_path(_map, from, goal, true, layers)
	if path.is_empty() or _in_plan(path[0], from) > LevelNavigation.START_REACH_M \
			or absf(path[0].y - from.y) > LevelNavigation.START_REACH_UP_M:
		return PackedVector3Array()
	return path


static func reaches(path: PackedVector3Array, goal: Vector3) -> bool:
	return not path.is_empty() and path[-1].distance_to(goal) <= LevelNavigation.TARGET_REACH_M


## Goes this way from now on, starting at its point nearest to him. Without "wades" the way
## ends where deep water begins and there is no ground beside it. False if he is too far away.
func take(path: PackedVector3Array, from: Vector3, water_y: float, wades: bool) -> bool:
	forget()
	# _round_water counts pieces and compares heights. With a place that is no number, or at no end of
	# the way, it would not come to an end.
	if not is_finite(water_y) or not Array(path).all(func(place: Vector3) -> bool: return place.is_finite()):
		push_error("The way of a guard has a place or a water level that is no number")
		return false
	var nearest: float = OFF_THE_WAY_M
	var begin: int = -1
	var entry: Vector3
	for index: int in path.size():
		var before: Vector3 = path[maxi(index - 1, 0)]
		var place: Vector3 = Geometry3D.get_closest_point_to_segment(from, before, path[index])
		if place.distance_to(from) < nearest - EXACT_M:
			nearest = place.distance_to(from)
			begin = index
			entry = place
	if begin < 0:
		return false
	# On a slope the nearest point of the mesh is not right above or below him.
	if _in_plan(entry, from) < CORNER_M:
		entry = Vector3(from.x, entry.y, from.z)
	var rest: PackedVector3Array = [entry]
	rest.append_array(path.slice(maxi(begin, 1)))
	_set_legs(_round_water(rest, water_y, wades))
	return true


func forget() -> void:
	_points.clear()
	_legs.clear()
	_walls.clear()
	_next = 0
	ahead = Vector3.ZERO


## Whether he has come to the end. Also true if there is no way.
func is_done() -> bool:
	return _next >= _points.size()


func is_empty() -> bool:
	return _points.is_empty()


## The end of the way.
func get_end() -> Vector3:
	return _points[-1]


## The corner of the way that he goes to now, or its end once he is there.
func get_next() -> Vector3:
	return _points[mini(_next, _points.size() - 1)]


## Between two floors he cannot turn to another goal.
func is_on_rungs() -> bool:
	return not is_done() and _legs[_next] != Leg.GROUND


## Leaves the way at the top of the rungs that he is on, whether he was going up or down.
func climb_back_up() -> void:
	if not is_on_rungs():
		return
	var goes_down: bool = _legs[_next] == Leg.EDGE and _legs[_next - 1] == Leg.GROUND or _legs[_next - 1] == Leg.EDGE
	var is_level: bool = _legs[_next] == Leg.EDGE
	var corner: Vector3 = _points[_next - 1] if goes_down else _points[_next]
	var landing: Vector3
	var wall: Vector3 = _walls[_next]
	if is_level:
		landing = _points[_next - 1] if goes_down else _points[_next]
	else:
		landing = _points[_next - 2] if goes_down else _points[_next + 1]
	forget()
	if not is_level:
		_add_leg(corner, Leg.RUNGS, wall)
	_add_leg(landing, Leg.EDGE)


## Leaves out the corners of the way that are taken by somebody who stands there.
func skip(place: Vector3, radius: float) -> void:
	while _next < _points.size() - 1 and not is_on_rungs() and _in_plan(_points[_next], place) < radius:
		_next += 1


## Goes on from a place and returns the new one. Its height is that of the rungs while he is
## on them, and otherwise the one from before: the ground decides.
func go(place: Vector3, walked_m: float, climbed_m: float) -> Vector3:
	while not is_done():
		var next: Vector3 = _points[_next]
		if _legs[_next] == Leg.RUNGS:
			ahead = _walls[_next]
			place = Vector3(next.x, move_toward(place.y, next.y, climbed_m), next.z)
			if place.y == next.y:
				_next += 1
			return place
		var distance: float = _in_plan(place, next)
		var is_exact: bool = _next == _points.size() - 1 or _legs[_next + 1] != Leg.GROUND or _legs[_next] == Leg.EDGE
		if distance <= (EXACT_M if is_exact else CORNER_M):
			_next += 1
			continue
		var step: float = minf(minf(walked_m, climbed_m) if _legs[_next] == Leg.EDGE else walked_m, distance)
		if step <= 0.0:
			return place
		if _legs[_next] == Leg.GROUND or _legs[_next - 1] == Leg.RUNGS:
			ahead = _level(next - place) / distance
		else:
			# Backwards over the edge.
			ahead = _level(place - next) / distance
		var moved: Vector3 = _level(next - place) / distance * step
		return place + moved
	return place


## Turns the points into legs. On a way over rungs the mesh shows only the floors at their
## foot and at their top.
func _set_legs(path: PackedVector3Array) -> void:
	for index: int in path.size():
		var place: Vector3 = path[index]
		if index == 0 or not _is_climb(path[index - 1], place):
			_add_leg(place, Leg.GROUND)
			continue
		var before: Vector3 = path[index - 1]
		if place.y > before.y or _comes_out_of_water(before, place):
			_add_leg(Vector3(before.x, place.y, before.z), Leg.RUNGS, _level(place - before).normalized())
			_add_leg(place, Leg.EDGE)
		else:
			_add_leg(Vector3(place.x, before.y, place.z), Leg.EDGE)
			_add_leg(place, Leg.RUNGS, _level(before - place).normalized())


func _add_leg(place: Vector3, leg: Leg, wall: Vector3 = Vector3.ZERO) -> void:
	_points.append(place)
	_legs.append(leg)
	_walls.append(wall)


func _is_climb(from: Vector3, to: Vector3) -> bool:
	var rise: float = absf(to.y - from.y)
	return rise > CLIMB_FROM_M and rise > _in_plan(from, to) * CLIMB_STEEPNESS \
			or _comes_out_of_water(from, to)


func _comes_out_of_water(from: Vector3, to: Vector3) -> bool:
	if _in_plan(from, to) > OUT_OF_WATER_M:
		return false
	for state: WaterSystem.State in WaterSystem.State.values():
		var surface: float = WaterSystem.level_of(state)
		if absf(from.y - surface) < SURFACE_M and absf(to.y - surface) >= SURFACE_M:
			return to.y > surface - BALANCE.swim_from_m + STEP_M and _is_deep(from)
	return false


## Whether it is a place on the surface of deep water and not a floor at that height.
func _is_deep(place: Vector3) -> bool:
	_ray.from = place + Vector3.UP * STEP_M
	_ray.to = place + Vector3.DOWN * (BALANCE.swim_from_m - STEP_M)
	return _space.intersect_ray(_ray).is_empty()


## Leads the way past deep water over ground beside it, if there is such ground along the
## whole water. The mesh does not tell shallow water from deep one that can still be waded.
func _round_water(path: PackedVector3Array, water_y: float, wades: bool) -> PackedVector3Array:
	var lowest: float = INF
	for place: Vector3 in path:
		lowest = minf(lowest, place.y)
	if water_y - lowest <= WADE_M:
		return path
	# The part before the first rungs, in short pieces.
	var pieces: PackedVector3Array = [path[0]]
	var rest: int = path.size()
	for index: int in range(1, path.size()):
		if _is_climb(path[index - 1], path[index]):
			rest = index
			break
		var count: int = maxi(ceili(path[index - 1].distance_to(path[index]) / PIECE_M), 1)
		for part: int in count:
			pieces.append(path[index - 1].lerp(path[index], (part + 1.0) / count))
	var result: PackedVector3Array = pieces.duplicate()
	var at: int = 0
	while at < pieces.size():
		if water_y - pieces[at].y <= WADE_M:
			at += 1
			continue
		var end: int = at
		while end < pieces.size() and water_y - pieces[end].y > WADE_M:
			end += 1
		# Whoever stands in the water already just goes on, if it leads out of it.
		var goes_round: bool = at > 0 and end < pieces.size() and _lead_beside(pieces, result, at, end, water_y)
		if not goes_round and not wades and (at > 0 or end == pieces.size()):
			return result.slice(0, _find_piece(pieces, at, -1, EDGE_M) + 1)
		at = end
	result.append_array(path.slice(rest))
	return result


## Moves the pieces of the result beside the deep water between these two pieces, if there is ground
## along all of it and along its shores. Only where the way goes on through a ford, the ground may end
## at that shore. True if they were moved.
func _lead_beside(
	pieces: PackedVector3Array, result: PackedVector3Array, at: int, end: int, water_y: float
) -> bool:
	var from: int = _find_piece(pieces, at, -1, SHORE_M)
	var until: int = _find_piece(pieces, end, 1, SHORE_M)
	var parts: Array[Vector2i] = [Vector2i(from, until)]
	if pieces[until].y < pieces[from].y - ASIDE_HEIGHT_M:
		parts.append(Vector2i(from, end))
	elif pieces[from].y < pieces[until].y - ASIDE_HEIGHT_M:
		parts.append(Vector2i(at, until))
	for part: Vector2i in parts:
		var ground_y: float = maxf(pieces[part.x].y, pieces[part.y].y)
		var aside: Vector3 = _find_ground_beside(pieces, part.x, part.y, ground_y, water_y)
		if aside != Vector3.ZERO:
			_move_aside(pieces, result, part.x, part.y, aside, ground_y)
			return true
	return false


## The first piece is where he is, and the last one where he wants to be, so they stay.
static func _move_aside(
	pieces: PackedVector3Array, result: PackedVector3Array, from: int, until: int, aside: Vector3, ground_y: float
) -> void:
	for index: int in range(maxi(from, 1), mini(until, pieces.size() - 1)):
		result[index] = pieces[index] + aside
		result[index].y = ground_y


## The piece that lies so far before this one, or behind it.
static func _find_piece(pieces: PackedVector3Array, at: int, direction: int, distance: float) -> int:
	var length: float = 0.0
	while length < distance and at + direction >= 0 and at + direction < pieces.size():
		length += pieces[at].distance_to(pieces[at + direction])
		at += direction
	return at


## How far beside the way there is dry ground of about this height all along the pieces between
## these two, or zero.
func _find_ground_beside(pieces: PackedVector3Array, from: int, until: int, ground_y: float, water_y: float) -> Vector3:
	var side: Vector3 = _level(pieces[until] - pieces[from]).normalized().cross(Vector3.UP) * ASIDE_STEP_M
	for steps: int in range(1, floori(ASIDE_M / ASIDE_STEP_M) + 1):
		for aside: Vector3 in [side * steps, side * -steps]:
			if not _has_ground_along(pieces, from, until, aside, ground_y, water_y):
				continue
			var more: int = 1
			var step: Vector3 = aside / steps
			while more * ASIDE_STEP_M <= LEDGE_M and _has_ground_along(pieces, from, until, aside + step * more, ground_y, water_y):
				more += 1
			return aside + step * (more - 1) * 0.5
	return Vector3.ZERO


func _has_ground_along(
	pieces: PackedVector3Array, from: int, until: int, aside: Vector3, ground_y: float, water_y: float
) -> bool:
	for index: int in range(from, until + 1):
		if not _has_ground(pieces[index] + aside, ground_y, water_y):
			return false
	# The floor of another room may lie at this height too, behind the wall.
	return _is_free(pieces[from], aside, ground_y) and _is_free(pieces[until], aside, ground_y)


func _is_free(from: Vector3, aside: Vector3, ground_y: float) -> bool:
	_ray.from = Vector3(from.x, ground_y + FREE_AT_M, from.z)
	_ray.to = _ray.from + aside
	return _space.intersect_ray(_ray).is_empty()


## Whether there is floor at about this height, with nothing standing on it.
func _has_ground(place: Vector3, ground_y: float, water_y: float) -> bool:
	_ray.from = Vector3(place.x, ground_y + 1.5, place.z)
	_ray.to = Vector3(place.x, ground_y - ASIDE_HEIGHT_M, place.z)
	var hit: Dictionary = _space.intersect_ray(_ray)
	if hit.is_empty():
		return false
	var y: float = (hit["position"] as Vector3).y
	return y <= ground_y + ASIDE_HEIGHT_M and water_y - y <= WADE_M


static func _level(way: Vector3) -> Vector3:
	return Vector3(way.x, 0.0, way.z)


static func _in_plan(one: Vector3, other: Vector3) -> float:
	return Vector2(one.x - other.x, one.z - other.z).length()
