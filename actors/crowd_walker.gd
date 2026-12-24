class_name CrowdWalker
extends RefCounted
## The way one resident walks on a tier: along a gallery, over a bridge, or aside to stand
## for a while. It keeps to the right and goes around other people.

enum Leg { ALONG, ACROSS, ASIDE, STANDING }

## Nobody makes a step that brings two people nearer than this, centre to centre.
const BODY_SPACE_M: float = 0.5
## The distance people try to keep when they pass each other.
const PERSONAL_SPACE_M: float = 0.68
## Somebody nearer than this can be bumped into before the next look around.
const REACH_M: float = 1.2
## A resident whose way stays blocked this long gives up and walks elsewhere.
const PATIENCE_S: float = 1.5
const BLOCKED_SPEED: float = 0.15
## How far ahead in time people look for others in their way.
const FORESIGHT_S: float = 2.4
const NOTICE_M: float = 6.0
const LOOK_AHEAD_M: float = 1.3
const ARRIVED_M: float = 0.35
const SHORTEST_WALK_M: float = 8.0
const TURN_RATE: float = 3.0
const TURN_EASE: float = 4.5
const ACCELERATION: float = 1.6
## Directions to try around the wanted one, in radians. The right one comes first.
const DETOURS: PackedFloat64Array = [0.0, -0.3, 0.3, -0.65, 0.65, -1.1, 1.1, -1.7, 1.7, -2.4, 2.4]

var position: Vector2
## Rotation around y in radians. Zero looks along -z.
var heading: float = 0.0
var speed: float = 0.0
var velocity: Vector2
var turn_speed: float = 0.0
var cruise_speed: float = 1.0
var leg: Leg = Leg.ALONG
var goal: Vector2

var _plan: DeckPlan
var _random: RandomNumberGenerator
var _pause_share: float
var _cross_share: float
var _pause_s: Vector2
var _wait_s: float = 0.0
var _detour: float = 0.0
var _pace: float = 1.0
var _crossing: bool = false
var _blocked_s: float = 0.0
## Indices in the tier. References would keep the walkers alive in a circle.
var _within_reach: PackedInt32Array = []


func _init(plan: DeckPlan, random: RandomNumberGenerator, pause_share: float, cross_share: float, pause_s: Vector2) -> void:
	_plan = plan
	_random = random
	_pause_share = pause_share
	_cross_share = cross_share
	_pause_s = pause_s


## Puts the resident on a lane, already walking toward a far goal.
func start(side: float, z: float, direction: float, at_speed: float) -> void:
	cruise_speed = at_speed
	speed = at_speed
	position = Vector2(_plan.gallery_lane(side, direction), z)
	heading = 0.0 if direction < 0.0 else PI
	velocity = Vector2(0.0, direction * speed)
	_walk_to(z + direction * _random.randf_range(SHORTEST_WALK_M, _plan.end_z + absf(z)))


## Walks on by delta seconds. tier holds everybody on the same deck.
func advance(delta: float, tier: Array[CrowdWalker]) -> void:
	if leg == Leg.STANDING:
		_wait_s -= delta
		speed = 0.0
		velocity = Vector2.ZERO
		_turn_to(PI * 0.5 * signf(goal.x), delta, 0.5)
		if _wait_s <= 0.0:
			_choose_walk()
		return
	var way: Vector2 = _next_point() - position
	var wanted: float = atan2(-way.x, -way.y) + _detour
	var off_course: float = absf(angle_difference(heading, wanted))
	_turn_to(wanted, delta, 1.0)
	var target: float = cruise_speed * _pace * clampf(1.35 - off_course * 0.6, 0.35, 1.0)
	if leg == Leg.ASIDE:
		target = minf(target, sqrt(2.0 * ACCELERATION * 0.5 * way.length()) + 0.1)
	speed = move_toward(speed, target, ACCELERATION * delta)
	velocity = Vector2(-sin(heading), -cos(heading)) * speed
	var step: Vector2 = _plan.limit(position, position + velocity * delta)
	if _bumps(step, tier):
		speed = 0.0
		velocity = Vector2.ZERO
	else:
		position = step
	if speed < BLOCKED_SPEED:
		_blocked_s += delta
		if _blocked_s > PATIENCE_S:
			_turn_back()
	else:
		_blocked_s = maxf(_blocked_s - delta, 0.0)
		_check_arrival()


## Chooses the way around other people. Called a few times per second.
func look_around(tier: Array[CrowdWalker]) -> void:
	_detour = 0.0
	_pace = 1.0
	_within_reach.clear()
	if leg == Leg.STANDING:
		return
	var near: Array[CrowdWalker] = []
	for index: int in tier.size():
		var other: CrowdWalker = tier[index]
		if other == self:
			continue
		var distance_squared: float = position.distance_squared_to(other.position)
		if distance_squared < NOTICE_M * NOTICE_M:
			near.append(other)
			if distance_squared < REACH_M * REACH_M:
				_within_reach.append(index)
	if near.is_empty():
		return
	var way: Vector2 = _next_point() - position
	var straight: float = atan2(-way.x, -way.y)
	var best_cost: float = INF
	var best_time: float = FORESIGHT_S
	for detour: float in DETOURS:
		var direction: Vector2 = Vector2(-sin(straight + detour), -cos(straight + detour))
		if detour != 0.0 and not _plan.contains(position + direction * 0.45):
			continue
		var time: float = _time_to_meet(direction * cruise_speed, near)
		var cost: float = absf(detour) * 0.55 + (FORESIGHT_S - time) * 1.2
		if cost < best_cost:
			best_cost = cost
			best_time = time
			_detour = detour
		if time >= FORESIGHT_S and detour == 0.0:
			break
	_pace = clampf((best_time - 0.2) / 0.9, 0.0, 1.0)


## Seconds until this resident comes too near to somebody at the given velocity.
func _time_to_meet(own: Vector2, near: Array[CrowdWalker]) -> float:
	var soonest: float = FORESIGHT_S
	for other: CrowdWalker in near:
		var apart: Vector2 = other.position - position
		var closing: Vector2 = own - other.velocity
		var toward: float = apart.dot(closing)
		if toward <= 0.0:
			continue
		var gap: float = apart.length_squared() - PERSONAL_SPACE_M * PERSONAL_SPACE_M
		if gap <= 0.0:
			return 0.0
		var speed_squared: float = closing.length_squared()
		var reach: float = toward * toward - speed_squared * gap
		if reach > 0.0:
			soonest = minf(soonest, (toward - sqrt(reach)) / speed_squared)
	return soonest


func _bumps(step: Vector2, tier: Array[CrowdWalker]) -> bool:
	for index: int in _within_reach:
		var other: Vector2 = tier[index].position
		var after: float = step.distance_squared_to(other)
		if after < BODY_SPACE_M * BODY_SPACE_M and after < position.distance_squared_to(other):
			return true
	return false


func _turn_to(wanted: float, delta: float, share: float) -> void:
	turn_speed = clampf(angle_difference(heading, wanted) * TURN_EASE, -TURN_RATE, TURN_RATE) * share
	heading = wrapf(heading + turn_speed * delta, -PI, PI)


## A point a little ahead on the lane that leads to the goal.
func _next_point() -> Vector2:
	match leg:
		Leg.ALONG:
			var direction: float = signf(goal.y - position.y)
			var z: float = position.y + direction * minf(LOOK_AHEAD_M, absf(goal.y - position.y) + 0.1)
			return Vector2(_plan.gallery_lane(signf(goal.x), direction), z)
		Leg.ACROSS:
			var side: float = signf(goal.x)
			# From the gallery a person first gets in line with the bridge.
			if position.x * side < -_plan.inner_x and absf(position.y - goal.y) > 0.25:
				return Vector2(-side * _plan.inner_x, goal.y)
			return Vector2(position.x + side * LOOK_AHEAD_M, goal.y)
	return goal


func _check_arrival() -> void:
	match leg:
		Leg.ALONG:
			if absf(goal.y - position.y) < ARRIVED_M:
				if _crossing:
					_cross()
				elif _random.randf() < _pause_share:
					_step_aside()
				else:
					_choose_walk()
		Leg.ACROSS:
			if position.x * signf(goal.x) >= _plan.inner_x + 0.1:
				_choose_walk()
		Leg.ASIDE:
			if position.distance_to(goal) < ARRIVED_M:
				leg = Leg.STANDING
				_wait_s = _random.randf_range(_pause_s.x, _pause_s.y)


func _walk_to(z: float) -> void:
	leg = Leg.ALONG
	goal = Vector2(signf(position.x) * _plan.middle_x, clampf(z, -_plan.end_z + 0.3, _plan.end_z - 0.3))


## A new goal on this gallery, or a bridge to the other one.
func _choose_walk() -> void:
	_crossing = leg != Leg.ACROSS and _random.randf() < _cross_share
	if _crossing:
		var bridge: float = _plan.bridge_z[_random.randi_range(0, _plan.bridge_z.size() - 1)]
		if absf(bridge - position.y) > 1.5:
			_walk_to(_plan.bridge_lane(bridge, -signf(position.x)))
			return
		_crossing = false
	var room_back: float = position.y + _plan.end_z
	var room_ahead: float = _plan.end_z - position.y
	var ahead: bool = _random.randf() < 0.5
	if (room_ahead if ahead else room_back) < SHORTEST_WALK_M:
		ahead = not ahead
	var distance: float = _random.randf_range(SHORTEST_WALK_M, room_ahead if ahead else room_back)
	_walk_to(position.y + (distance if ahead else -distance))


func _cross() -> void:
	leg = Leg.ACROSS
	_crossing = false
	goal = Vector2(-signf(goal.x) * _plan.middle_x, goal.y)


## Leaves a blocked way: back over the bridge, or along the gallery in the other direction.
func _turn_back() -> void:
	_blocked_s = 0.0
	if leg == Leg.ACROSS and absf(position.x) < _plan.inner_x:
		var direction: float = -signf(goal.x)
		goal = Vector2(direction * _plan.middle_x, goal.y + direction * 2.0 * DeckPlan.BRIDGE_LANE_M)
		return
	_crossing = false
	var back: float = signf(cos(heading))
	if _plan.end_z - back * position.y < SHORTEST_WALK_M:
		back = -back
	_walk_to(position.y + back * SHORTEST_WALK_M)


## Stands at the rail to look at the canal, or by the curtains of the homes.
func _step_aside() -> void:
	var side: float = signf(position.x)
	var direction: float = -cos(heading)
	var at_rail: bool = _random.randf() < 0.6
	var place: Vector2 = Vector2(side * (_plan.inner_x + 0.03 if at_rail else _plan.outer_x - 0.03), position.y + direction * 1.2)
	for z: float in _plan.bridge_z:
		if absf(place.y - z) < 2.0:
			_choose_walk()
			return
	if absf(place.y) > _plan.end_z:
		_choose_walk()
		return
	leg = Leg.ASIDE
	goal = place
