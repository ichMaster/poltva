class_name ResidentWalker
extends RefCounted
## The way of one resident through the hall: along galleries and quays, over bridges, on stairs
## and ladders, round other people. Positions are global, with the lift of the lowest tier.
##
## People keep to the right, look ahead, and make no step that brings them too near to somebody.
## Stairs and ladders are narrow, so there they go one behind the other in one direction. Whoever
## comes from the other side, or to a ladder that is taken, waits beside it, in the order of
## coming. CrowdWays knows the ground and finds the ways.
##
## Somebody who is not led by this class, such as the player, can stand among the others too: a
## walker that is only put somewhere with place_at() is walked around.

enum Motion { STANDING, WALKING, CLIMBING }

const BALANCE: Balance = preload("res://data/balance.tres")

## Nobody makes a step that brings two people nearer than this, centre to centre.
const BODY_SPACE_M: float = 0.5
## The distance people try to keep when they pass each other.
const PERSONAL_SPACE_M: float = 0.68
## Two who keep to the right on a bridge of the tiers pass each other at 0.64 m.
const MEETING_SPACE_M: float = 0.6
## The distance at which people go round somebody who stands in their way.
const PASS_M: float = 0.74
## Somebody nearer than this can be bumped into before the next look around.
const REACH_M: float = 1.4
## Whoever stays blocked this long steps aside and looks for another way.
const PATIENCE_S: float = 1.5
const BLOCKED_SPEED: float = 0.15
## In an alarm two people can meet at a narrow place so near to each other that neither can go on.
## Whoever is blocked for so long moves away from the nearest person until there is this much room.
const GIVES_ROOM_AFTER_S: float = 0.5
const ROOM_GIVEN_M: float = 0.65
const GIVES_ROOM_M_S: float = 0.3
## So much longer may another way be. For more than that one waits.
const LONGER_WAY_M: float = 25.0
## How far ahead in time people look for others in their way, and how far they see them.
const FORESIGHT_S: float = 2.4
const NOTICE_M: float = 5.5
## People who stand close together look only so far ahead.
const SQUEEZE_S: float = 0.3
## People whose feet are this much higher or lower are on a stair or on another floor.
const SAME_HEIGHT_M: float = 1.0
const LOOK_AHEAD_M: float = 1.3
const TURN_RATE: float = 3.0
const HURRIED_TURN_RATE: float = 6.0
const TURN_EASE: float = 4.5
const ACCELERATION: float = 1.6
const HURRIED_ACCELERATION: float = 5.0
## Directions to try around the wanted one, in radians. The right one comes first.
const DETOURS: PackedFloat64Array = [0.0, -0.3, 0.3, -0.65, 0.65, -1.1, 1.1, -1.7, 1.7, -2.4, 2.4]
## Whoever goes round somebody on one side changes to the other only if that is much better.
const CHANGED_SIDES_COST: float = 0.4
## So often everybody looks around.
const LOOK_EVERY_S: float = 0.1
## So often somebody who flees from the water thinks again which way out is the quickest.
const PLAN_AGAIN_S: float = 1.0
const FIRST_PLANS: int = 4
## People keep to the right, this far from the middle of a gallery, and at least this share of the
## width beside them where it is narrow.
const LANE_M: float = 0.42
const LANE_SHARE: float = 0.8
## How far to both sides a walker looks for the middle of the way.
const WIDTH_SEEN_M: float = 1.2
## A corner of the way counts as passed this much before it.
const PASSED_M: float = 0.35
## The last steps to a place, or beside the free ground, are straight.
const LAST_STEPS_M: float = 0.7
const STEPS_ASIDE_M: float = 1.7
const EXACT_M: float = 0.002

## The slope to the canal bed is slower than level ground.
const RAMP_SHARE: float = 0.75
const FILE_SPACE_M: float = 0.75
## This near to a stair or ladder one waits for one's turn or goes on it.
const GATE_M: float = 1.7
const SEES_QUEUE_M: float = 5.0
## Between two people who follow each other on a ladder this much time is lost at its foot.
const TURN_TAKES_S: float = 0.2
## So near to the foot of a ladder comes only the next one when all press on to it.
const PRESS_ROOM_M: float = 1.1
const ENTERED_M: float = 0.3
## People come from their place before a stair or ladder to its line while they walk or climb.
const SHIFT_M_S: float = 0.5
## Whoever has the turn and comes no nearer for this time gives it up.
const CLAIM_S: float = 5.0
## In an alarm it is sooner: whoever has the turn and is blocked for so long by somebody who waits
## nearer to the stair or ladder lets that person go first.
const SWAPS_TURNS_AFTER_S: float = 1.0

const _NONE: int = CrowdWays.NO_LINK
## No numbers of waiting people are used twice.
static var _last_ticket: int = 0
static var _count: int = 0

var position: Vector3
## Rotation around y in radians. Zero looks along -z. On rungs it points at them, up and down.
var heading: float = 0.0
## Along the way, metres per second.
var speed: float = 0.0
var motion: Motion = Motion.STANDING
## The pace of this person when there is no hurry.
var cruise_speed: float = 1.0
## Radians per second, for the small steps of somebody who turns on the spot.
var turn_speed: float = 0.0
## Over the ground, as x and z.
var velocity: Vector2

var _ways: CrowdWays = CrowdWays.shared()
var _floor: CrowdWays.Floor = CrowdWays.Floor.NONE
## The free ground of that floor.
var _map: PackedByteArray
## How far the feet are above the floor, for a seat in the boat.
var _rise: float = 0.0

var _goal: Vector3
var _goal_footing: CrowdWays.Footing
var _hurries: bool = false
var _has_arrived: bool = true
var _needs_way: bool = false
## The points of the way, the link that is taken from each, and the way that is left from there.
var _points: PackedVector2Array = []
var _links: PackedInt32Array = []
var _left: PackedFloat32Array = []
var _next: int = 0
var _came_from: Vector2
## The way begins or ends with a step beside the free ground.
var _steps_out: bool = false
var _steps_in: bool = false

## The next stair or ladder on the way.
var _next_link: int = _NONE
var _next_goes_up: bool = false

## The stair or ladder on which this person is, the direction, and the metres from its lower end.
var _link: int = _NONE
var _goes_up: bool = false
var _along: float = 0.0
## The step from the free ground to the line of the link, which is made on the way.
var _shift: Vector2
var _wants_to_turn: bool = false
## The link whose turn this person has, but has not reached.
var _claim: int = _NONE
var _claim_up: bool = false
## For so long it has come no nearer than this.
var _claim_s: float = 0.0
var _claim_m: float = 0.0
## The link for which this person waits. Whoever has the smaller number goes first.
var _waits_for: int = _NONE
var _spot: Vector2
var _waits_behind: bool = false
var _ticket: int = 0

var _number: int
var _until_look_s: float = 0.0
var _until_plan_s: float = 0.0
var _plans: int = 0
var _aim: Vector2
var _detour: float = 0.0
## The number of the standing person who is being passed, and the side: 1 is the right one.
var _passes: int = 0
var _passes_on: float = 0.0
## The number of the person who closed the way last.
var _closed_by: int = 0
var _pace: float = 1.0
var _blocked_s: float = 0.0
## The shortest way that was left so far, and for how long it has not become shorter.
var _least_left: float = INF
var _stalled_s: float = 0.0
## People who stand in the way. The next way that is found goes round them.
var _avoided: PackedVector2Array = []
## A step aside for somebody who was blocked.
var _aside: Vector2
var _aside_s: float = 0.0
var _tries: int = 0
var _was_turned: bool = false
## Indices among the others. References would keep the walkers alive in a circle.
var _within_reach: PackedInt32Array = []


func _init() -> void:
	# Not everybody looks around in the same frame.
	_count += 1
	_number = _count
	_tries = _count
	_until_look_s = fposmod(_count * 0.0382, LOOK_EVERY_S)


## Puts the resident somewhere at once.
func place_at(place: Vector3, to_heading: float = 0.0) -> void:
	_forget_way()
	_leave_link()
	_goal_footing = null
	position = place
	heading = to_heading
	speed = 0.0
	turn_speed = 0.0
	velocity = Vector2.ZERO
	motion = Motion.STANDING
	_blocked_s = 0.0
	_has_arrived = true
	_stand_on(_ways.floor_of(place))
	_rise = 0.0
	if _floor != CrowdWays.Floor.NONE:
		if _floor != CrowdWays.Floor.TIER_1:
			_rise = place.y - _ways.height_of(_floor)
		position.y = _ways.height_of(_floor) + _rise


## Sets out for a place of the hall. "hurries" is for an alarm. False if there is no way: then
## the resident stops. A place on the lowest tier may be given with or without its lift.
func go_to(goal: Vector3, hurries: bool = false) -> bool:
	if not _is_going_to(goal, hurries):
		_forget_way()
		_avoided.clear()
		_closed_by = 0
		_goal = goal
		_goal_footing = _ways.footing(goal)
		_hurries = hurries
		_has_arrived = false
		_blocked_s = 0.0
		_plans = 0
		# The way itself is found at the next look around, together with the others.
		_needs_way = true
	if _can_reach_goal():
		return true
	stop()
	return false


## Stops here, for example to talk or to look at the water. Whoever is on a stair or ladder goes
## on to its end, and nobody stops where others leave one: they take a step aside.
func stop() -> void:
	_forget_way()
	_goal_footing = null
	speed = 0.0
	velocity = Vector2.ZERO
	motion = Motion.STANDING
	var from: Vector2 = Vector2(position.x, position.z)
	var level: CrowdWays.Floor = _floor
	if _link != _NONE:
		var link: CrowdWays.Link = _ways.links[_link]
		level = link.floor_at(not _goes_up)
		from = link.gate(not _goes_up)
		_append(from)
	if level != CrowdWays.Floor.NONE and _ways.cell(level, from) != CrowdWays.TAKEN and _ways.cell(level, from) != CrowdWays.FREE:
		var aside: Vector2 = _ways.get_place_aside(level, from)
		if aside != CrowdWays.NOWHERE:
			_append(aside)
	_measure_way()


## Whether the last goal has been reached. After stop() on the way it has not.
func has_arrived() -> bool:
	return _has_arrived


## Whether this person is on a ladder, a stair or the slope to the canal bed, also on the first and
## last steps. All of them are too narrow for two.
func is_on_stairs() -> bool:
	return _link != _NONE


## Turns on the spot.
func face(direction: Vector3, delta: float) -> void:
	if _link != _NONE or Vector2(direction.x, direction.z).is_zero_approx():
		return
	_turn_to(atan2(-direction.x, -direction.z), delta, 0.7)
	_was_turned = true


## One step. "others" are the walkers of all residents; whoever is near is not walked into.
func advance(delta: float, others: Array[ResidentWalker]) -> void:
	_until_look_s -= delta
	if _until_look_s <= 0.0:
		_until_look_s = maxf(_until_look_s + LOOK_EVERY_S, 0.0)
		_look_around(others)
	if _link != _NONE:
		_advance_on_link(delta, others)
	elif _next < _points.size():
		_advance_on_floor(delta, others)
	else:
		_stand()


## The way in metres that is still to go. If it has to be found first, "others" are the walkers of
## all residents, as in advance(): without them the way takes no notice of the queues.
func get_way_left_m(others: Array[ResidentWalker] = []) -> float:
	if _needs_way:
		_find_way(others)
	if _next >= _points.size():
		return 0.0
	var left: float = _left[_next]
	if _link == _NONE:
		return left + Vector2(position.x, position.z).distance_to(_points[_next])
	var link: CrowdWays.Link = _ways.links[_link]
	return left + (link.length - _along if _goes_up else _along)


# --- The way ------------------------------------------------------------------------------


func _is_going_to(goal: Vector3, hurries: bool) -> bool:
	return _goal_footing != null and not _has_arrived and hurries == _hurries and goal.is_equal_approx(_goal)


func _can_reach_goal() -> bool:
	if _goal_footing.level == CrowdWays.Floor.NONE or not _ways.is_connected_place(_goal_footing) or not _ways.is_dry(_goal_footing.level):
		return false
	if _link != _NONE:
		return true
	return _floor != CrowdWays.Floor.NONE and _ways.can_come(_floor, _goal_footing.level)


func _forget_way() -> void:
	_points.clear()
	_links.clear()
	_left.clear()
	_next = 0
	_steps_out = false
	_steps_in = false
	_next_link = _NONE
	_needs_way = false
	_wants_to_turn = false
	_claim = _NONE
	_waits_for = _NONE
	_ticket = 0
	_aside_s = 0.0


func _append(point: Vector2) -> void:
	_points.append(point)
	_links.append(_NONE)


func _measure_way() -> void:
	_left.resize(_points.size())
	var left: float = 0.0
	for index: int in range(_points.size() - 1, -1, -1):
		_left[index] = left
		if _links[index] != _NONE:
			_left[index] += _ways.links[_links[index] >> 1].length
			if index + 1 < _points.size():
				_left[index] -= _points[index].distance_to(_points[index + 1])
		if index > 0:
			left = _left[index] + _points[index].distance_to(_points[index - 1])


## Finds the way to the goal from here and now. Without the others it does not know the queues.
func _find_way(others: Array[ResidentWalker]) -> void:
	var keeps_to: int = _next_link if _plans >= FIRST_PLANS else _NONE
	_forget_way()
	# At first not everybody has a way, so the queues are not known.
	_plans += 1
	_until_plan_s = PLAN_AGAIN_S if _plans > FIRST_PLANS else 2.0 * LOOK_EVERY_S
	var at: Vector2 = Vector2(position.x, position.z)
	var paces: Vector4 = Vector4(_walk_pace(), _walk_pace() * RAMP_SHARE, _stair_pace(), _ladder_pace())
	var queues: Array[PackedFloat32Array] = []
	var spaces: PackedFloat32Array = []
	_read_queues(others, queues, spaces)
	var way: CrowdWays.Way
	var start: CrowdWays.Footing = null
	if _link != _NONE:
		var link: CrowdWays.Link = _ways.links[_link]
		var pace: float = _pace_on(link)
		var entries: Vector2 = Vector2(_along, link.length - _along) / pace
		# To turn round takes a moment, and is not always possible.
		if _goes_up:
			entries.x += 1.5
		else:
			entries.y += 1.5
		if not _may_turn(others):
			entries = Vector2(INF, entries.y) if _goes_up else Vector2(entries.x, INF)
		way = _ways.find_way(null, _link, entries, _goal_footing, _hurries, queues, spaces, paces)
	else:
		start = _ways.footing_at(_floor, at)
		if start.at == CrowdWays.NOWHERE:
			start = null
		else:
			way = _ways.find_way(start, _NONE, Vector2.ZERO, _goal_footing, _hurries, queues, spaces, paces, keeps_to)
	if way == null:
		# Closed since the goal was given, for example by the water. Tries again.
		_needs_way = true
		return
	if start != null and start.at.distance_squared_to(at) > 0.0001:
		_steps_out = true
		_append(start.at)
	if start != null and not _avoided.is_empty():
		_go_round_people(way, start)
	_points.append_array(way.points)
	_links.append_array(way.links)
	if _link != _NONE:
		_wants_to_turn = _points[0] == _ways.links[_link].gate(_goes_up)
	var end: Vector2 = Vector2(_goal.x, _goal.z)
	if _goal_footing.at.distance_squared_to(end) > 0.0001:
		_steps_in = true
		_append(end)
	_came_from = at
	_aim = at
	_until_look_s = 0.0
	_least_left = INF
	_measure_way()
	_find_next_link()


func _find_next_link() -> void:
	_next_link = _NONE
	for index: int in range(_next, _links.size()):
		if _links[index] != _NONE:
			_next_link = _links[index] >> 1
			_next_goes_up = _links[index] & 1 == 1
			return


## Changes the way over this floor so that it keeps away from the people who blocked it, if there
## is such a way that is not much longer.
func _go_round_people(way: CrowdWays.Way, start: CrowdWays.Footing) -> void:
	var last: int = 0
	while last < way.points.size() - 1 and way.links[last] == _NONE:
		last += 1
	var before: float = _length_of(start.at, way.points.slice(0, last + 1))
	var round_them: PackedVector2Array = _ways.find_walk_round(start, _ways.footing_at(_floor, way.points[last]), _avoided, BODY_SPACE_M + 0.04)
	_avoided.clear()
	if round_them.is_empty() or _length_of(start.at, round_them) > before + LONGER_WAY_M:
		return
	var link: int = way.links[last]
	var links: PackedInt32Array = []
	links.resize(round_them.size())
	links.fill(_NONE)
	links[-1] = link
	links.append_array(way.links.slice(last + 1))
	round_them.append_array(way.points.slice(last + 1))
	way.points = round_them
	way.links = links


func _length_of(from: Vector2, points: PackedVector2Array) -> float:
	var length: float = 0.0
	for point: Vector2 in points:
		length += from.distance_to(point)
		from = point
	return length


## For each link when others come to it, in seconds from now, and the time between two of them.
func _read_queues(others: Array[ResidentWalker], queues: Array[PackedFloat32Array], spaces: PackedFloat32Array) -> void:
	for link: CrowdWays.Link in _ways.links:
		queues.append(PackedFloat32Array())
		if link.kind == CrowdWays.Kind.LADDER and not _hurries:
			spaces.append(link.length / BALANCE.resident_climb_m_s)
		else:
			spaces.append(_climb_space() / _pace_on(link) + (TURN_TAKES_S if link.kind == CrowdWays.Kind.LADDER else 0.0))
	for other: ResidentWalker in others:
		if other == self:
			continue
		if other._link != _NONE:
			var link: CrowdWays.Link = _ways.links[other._link]
			queues[other._link].append(-(other._along if other._goes_up else link.length - other._along) / _pace_on(link))
		elif other._next_link != _NONE:
			queues[other._next_link].append(other._get_way_to_link() / other._walk_pace())
	for queue: PackedFloat32Array in queues:
		queue.sort()


## The way that is left to the next stair or ladder.
func _get_way_to_link() -> float:
	var there: int = _links.find(_next_link * 2 + int(_next_goes_up), _next)
	if there < 0:
		return 0.0
	return _left[_next] - _left[there] + Vector2(position.x, position.z).distance_to(_points[_next])


func _walk_pace() -> float:
	return BALANCE.resident_hurry_m_s if _hurries else cruise_speed


func _ladder_pace() -> float:
	return BALANCE.resident_hurry_climb_m_s if _hurries else BALANCE.resident_climb_m_s


func _stair_pace() -> float:
	return minf(_walk_pace() * BALANCE.resident_stair_share, BALANCE.resident_fastest_stair_m_s)


func _pace_on(link: CrowdWays.Link) -> float:
	match link.kind:
		CrowdWays.Kind.LADDER:
			return _ladder_pace()
		CrowdWays.Kind.STAIR:
			return _stair_pace()
	return _walk_pace() * RAMP_SHARE


## Two people who climb one behind the other keep this far apart, so that no foot meets a head.
func _climb_space() -> float:
	return BALANCE.resident_hurry_climb_apart_m if _hurries else BALANCE.resident_climb_apart_m


# --- Looking around -----------------------------------------------------------------------


## Everything that need not be done in every frame: the way, the turn at a stair or ladder, and
## the way around other people.
func _look_around(others: Array[ResidentWalker]) -> void:
	if _hurries and _link == _NONE and _next_link != _NONE and _aside_s <= 0.0 and not _ways.is_dry(_floor):
		# Where the water comes, the shortest way out changes with the queues and the closing deck.
		_until_plan_s -= LOOK_EVERY_S
		_needs_way = _needs_way or _until_plan_s <= 0.0
	if _link == _NONE and _next < _points.size() and _goal_footing != null and _is_beside_ground():
		_needs_way = true
	if _needs_way and not (_link != _NONE and _next < _points.size()):
		_find_way(others)
		_until_look_s = LOOK_EVERY_S
	_within_reach.clear()
	var last_detour: float = _detour
	_detour = 0.0
	_pace = 1.0
	_waits_behind = false
	if _link == _NONE and _next >= _points.size():
		return
	var near: Array[ResidentWalker] = []
	var here: Vector3 = position
	for index: int in others.size():
		var other: ResidentWalker = others[index]
		var apart: Vector3 = other.position - here
		if apart.y > SAME_HEIGHT_M or apart.y < -SAME_HEIGHT_M:
			continue
		var distance_squared: float = apart.x * apart.x + apart.z * apart.z
		if distance_squared < NOTICE_M * NOTICE_M and other != self:
			near.append(other)
			if distance_squared < REACH_M * REACH_M:
				_within_reach.append(index)
	if _link != _NONE:
		if _wants_to_turn and _may_turn(others):
			_wants_to_turn = false
			_goes_up = not _goes_up
		return
	var at: Vector2 = Vector2(here.x, here.z)
	if _goal_footing == null and _next == _points.size() - 1:
		_find_room_aside(at, near)
	_aim = _find_aim(at)
	if _hurries and _next_link != _NONE and _aside_s <= 0.0 and not _ways.is_dry(_floor):
		if not _ways.is_open(_ways.links[_next_link], _next_goes_up):
			_until_plan_s = 0.0
			return
		_press_on(others)
		if _claim != _NONE:
			return
	elif _links[_next] != _NONE and _aside_s <= 0.0:
		var gate_m: float = at.distance_to(_points[_next])
		if _waits_for != _NONE or _claim != _NONE or gate_m < SEES_QUEUE_M and gate_m < _get_ask_from():
			_ask_for_turn(at, others)
	if near.is_empty() or _is_on_last_steps(at):
		return
	_aim = _pass_standing(at, near)
	var way: Vector2 = _aim - at
	var straight: float = atan2(-way.x, -way.y)
	var pace: float = _walk_pace()
	var best_cost: float = INF
	var best_time: float = FORESIGHT_S
	for detour: float in DETOURS:
		var direction: Vector2 = Vector2(-sin(straight + detour), -cos(straight + detour))
		if detour != 0.0 and not _is_free(at + direction * 0.45):
			continue
		var time: float = _time_to_meet(at, direction * pace, near)
		var cost: float = absf(detour) * 0.55 + (FORESIGHT_S - time) * 1.2
		if detour * last_detour < 0.0:
			cost += CHANGED_SIDES_COST
		if cost < best_cost:
			best_cost = cost
			best_time = time
			_detour = detour
		if time >= FORESIGHT_S and detour == 0.0:
			break
	_pace = 0.0 if _waits_behind else clampf((best_time - 0.2) / 0.9, 0.0, 1.0)


## After stop() any place that is in nobody's way will do. If somebody stands at the one that was
## meant, for example the person who came off the same stair before, it is another one.
func _find_room_aside(at: Vector2, near: Array[ResidentWalker]) -> void:
	var standing: PackedVector2Array = []
	var is_taken: bool = false
	for other: ResidentWalker in near:
		if other.motion == Motion.STANDING:
			standing.append(Vector2(other.position.x, other.position.z))
			is_taken = is_taken or standing[-1].distance_squared_to(_points[_next]) < BODY_SPACE_M * BODY_SPACE_M
	if not is_taken:
		return
	var aside: Vector2 = _ways.get_place_beside(_floor, at, standing, PERSONAL_SPACE_M, BODY_SPACE_M + 0.04)
	if aside != CrowdWays.NOWHERE:
		_points[_next] = aside
		_came_from = at
		_least_left = INF
		_measure_way()


## Somebody who stands in the way does not go out of it, so the way leads round that person: on
## the side that is nearer, and then on that side until they are passed.
func _pass_standing(at: Vector2, near: Array[ResidentWalker]) -> Vector2:
	var way: Vector2 = _aim - at
	var length: float = way.length()
	if length < 0.05:
		return _aim
	var direction: Vector2 = way / length
	var first: float = length + PASS_M * 0.5
	var blocker: ResidentWalker = null
	for other: ResidentWalker in near:
		if other.motion != Motion.STANDING or other._next < other._points.size():
			continue
		var apart: Vector2 = Vector2(other.position.x, other.position.z) - at
		var ahead: float = apart.dot(direction)
		if ahead > -0.1 and ahead < first and absf(apart.cross(direction)) < PASS_M - 0.06:
			first = ahead
			blocker = other
	if blocker == null:
		_passes = 0
		return _aim
	var there: Vector2 = Vector2(blocker.position.x, blocker.position.z)
	var across: Vector2 = Vector2(-direction.y, direction.x)
	var best: Vector2 = _aim
	var best_cost: float = INF
	var side: float = 0.0
	for turn: float in [1.0, -1.0] as Array[float]:
		var beside: Vector2 = there + across * turn * PASS_M
		var past: Vector2 = beside + direction * BODY_SPACE_M
		if not _is_free(beside) or not _is_free(past) or not _ways.sees(_floor, at, beside) or not _ways.sees(_floor, beside, past):
			continue
		var cost: float = at.distance_to(beside) + beside.distance_to(_aim)
		if _passes == blocker._number:
			cost -= 1.0 if turn == _passes_on else 0.0
		for other: ResidentWalker in near:
			if other != blocker and other.motion == Motion.STANDING \
					and Vector2(other.position.x, other.position.z).distance_squared_to(beside) < BODY_SPACE_M * BODY_SPACE_M:
				cost = INF
		if cost < best_cost:
			best_cost = cost
			side = turn
			best = beside
	_passes = blocker._number if side != 0.0 else 0
	_passes_on = side
	if side == 0.0 and first < REACH_M and _closed_by != blocker._number:
		# No room on either side: there may be another way, which is looked for once.
		_closed_by = blocker._number
		_see_who_stands(near)
		# Whoever has been stopped only makes the last steps, and has no goal.
		_needs_way = _goal_footing != null
	return best


func _see_who_stands(near: Array[ResidentWalker]) -> void:
	_avoided.clear()
	for other: ResidentWalker in near:
		if other.motion == Motion.STANDING and other._next >= other._points.size():
			_avoided.append(Vector2(other.position.x, other.position.z))


## Seconds until this resident comes too near to somebody at the given velocity.
func _time_to_meet(at: Vector2, own: Vector2, near: Array[ResidentWalker]) -> float:
	var soonest: float = FORESIGHT_S
	for other: ResidentWalker in near:
		var there: Vector3 = other.position
		var apart: Vector2 = Vector2(there.x - at.x, there.z - at.y)
		var closing: Vector2 = own - other.velocity
		var toward: float = apart.dot(closing)
		if toward <= 0.0:
			continue
		var gap: float = apart.length_squared() - MEETING_SPACE_M * MEETING_SPACE_M
		var speed_squared: float = closing.length_squared()
		if gap <= 0.0:
			# In a crowd they are this close already. A step past the other one is still possible.
			var nearest_s: float = minf(toward / speed_squared, SQUEEZE_S)
			if apart.distance_squared_to(closing * nearest_s) < (BODY_SPACE_M + 0.01) * (BODY_SPACE_M + 0.01):
				return 0.0
			continue
		var reach: float = toward * toward - speed_squared * gap
		if reach > 0.0:
			soonest = minf(soonest, (toward - sqrt(reach)) / speed_squared)
	return soonest


## A point a little ahead on the way, to the right of the middle of the free ground there.
func _find_aim(at: Vector2) -> Vector2:
	if _aside_s > 0.0:
		return _aside
	var to: Vector2 = _points[_next]
	var way: Vector2 = to - _came_from
	var length: float = way.length()
	if length < 0.01:
		return to
	var direction: Vector2 = way / length
	var ahead: float = (at - _came_from).dot(direction) + LOOK_AHEAD_M
	if ahead >= length:
		return _first_seen(at, [to])
	var right: Vector2 = Vector2(-direction.y, direction.x)
	var point: Vector2 = _came_from + direction * maxf(ahead, 0.0)
	var room_right: float = _room_beside(point, right)
	var room_left: float = _room_beside(point, -right)
	var lane: float = (room_right - room_left) * 0.5 + minf(LANE_M, (room_right + room_left) * 0.5 * LANE_SHARE)
	return _first_seen(at, [point + right * lane, point])


## Beside the way there may be a corner in between. Then the nearest point of the way itself is
## the aim, and at last the corner that has just been passed.
func _first_seen(at: Vector2, aims: Array[Vector2]) -> Vector2:
	aims.append(Geometry2D.get_closest_point_to_segment(at, _came_from, _points[_next]))
	for aim: Vector2 in aims:
		if _ways.sees(_floor, at, aim):
			return aim
	return _came_from


func _room_beside(point: Vector2, direction: Vector2) -> float:
	var room: float = 0.0
	while room < WIDTH_SEEN_M and _is_free(point + direction * (room + 0.1)):
		room += 0.1
	return room


func _is_free(point: Vector2) -> bool:
	var column: float = (point.x + CrowdWays.HALF_X_M) * CrowdWays.CELLS_PER_M
	var row: float = (point.y + CrowdWays.HALF_Z_M) * CrowdWays.CELLS_PER_M
	if column < 0.0 or row < 0.0 or column >= CrowdWays.COLUMNS or row >= CrowdWays.ROWS:
		return false
	return _map[int(row) * CrowdWays.COLUMNS + int(column)] != CrowdWays.TAKEN


# --- Turns at stairs and ladders ----------------------------------------------------------


## From here on this person sees whether to wait: before the first place of the queue.
func _get_ask_from() -> float:
	var queue: PackedVector2Array = _ways.get_queue(_ways.links[_links[_next] >> 1], _links[_next] & 1 == 1)
	return maxf(GATE_M, queue[0].distance_to(_points[_next]) + 0.3)


## Where the water comes nobody takes a place in a queue: all press on to the foot of the ladder,
## and the nearest one is the next. The others leave that person room to go.
func _press_on(others: Array[ResidentWalker]) -> void:
	var way: float = _get_way_to_link()
	_waits_for = _NONE
	_claim = _NONE
	if way > GATE_M:
		return
	var is_next: bool = true
	for other: ResidentWalker in others:
		if other == self or other._link != _NONE or other._next_link != _next_link or other._next_goes_up != _next_goes_up:
			continue
		var theirs: float = other._get_way_to_link()
		if theirs < way or theirs == way and other._number < _number:
			is_next = false
			break
	if is_next and _may_enter(_next_link, _next_goes_up, way, others):
		_claim = _next_link
		_claim_up = _next_goes_up
		_claim_s = 0.0
	elif way < PRESS_ROOM_M + speed * speed * 0.5 / HURRIED_ACCELERATION:
		_waits_behind = true
		_blocked_s = 0.0


## Goes on a stair or ladder if it is free, or waits beside it.
func _ask_for_turn(at: Vector2, others: Array[ResidentWalker]) -> void:
	var number: int = _links[_next] >> 1
	var up: bool = _links[_next] & 1 == 1
	var link: CrowdWays.Link = _ways.links[number]
	if not _ways.is_open(link, up):
		_needs_way = true
		_points.clear()
		_links.clear()
		_find_way(others)
		return
	var distance: float = at.distance_to(_points[_next])
	if _may_enter(number, up, distance, others):
		if distance > GATE_M and _ticket == 0:
			return
		if _claim != number or distance < _claim_m - 0.3:
			_claim_s = 0.0
			_claim_m = distance
		_claim = number
		_claim_up = up
		_waits_for = _NONE
		_claim_s += LOOK_EVERY_S
		if _claim_s > CLAIM_S:
			_claim = _NONE
			_ticket = 0
			return
		if not _hurries or _blocked_s < SWAPS_TURNS_AFTER_S or not _swap_turns(number, distance, others):
			return
	_claim = _NONE
	if _ticket == 0:
		_last_ticket += 1
		_ticket = _last_ticket
	if _waits_for != number or not _ways.sees(_floor, at, _spot):
		_waits_for = number
		_spot = _find_spot(_ways.get_queue(link, up), others)
	_aim = _spot


## Changes places in the order of coming with somebody who waits nearer to the gate and so stands in
## the way. False if there is nobody.
func _swap_turns(number: int, distance: float, others: Array[ResidentWalker]) -> bool:
	for index: int in _within_reach:
		var other: ResidentWalker = others[index]
		var there: Vector2 = Vector2(other.position.x, other.position.z)
		if other._waits_for == number and there.distance_to(_points[_next]) < distance:
			var ticket: int = _ticket
			_ticket = other._ticket
			other._ticket = ticket
			_blocked_s = 0.0
			return true
	return false


## A place to wait where nobody else is, near to the gate and to this person, so that nobody
## walks past the foot of a ladder to wait on its other side. If there is none, a place nearby.
func _find_spot(queue: PackedVector2Array, others: Array[ResidentWalker]) -> Vector2:
	var at: Vector2 = Vector2(position.x, position.z)
	var best: Vector2 = CrowdWays.NOWHERE
	var best_cost: float = INF
	for spot: Vector2 in queue:
		var cost: float = at.distance_to(spot) + spot.distance_to(_points[_next]) * 0.5
		if cost >= best_cost or not _ways.sees(_floor, at, spot):
			continue
		var is_taken: bool = false
		for other: ResidentWalker in others:
			if other != self and other._floor == _floor and other._link == _NONE:
				var there: Vector2 = other._spot if other._waits_for != _NONE else Vector2(other.position.x, other.position.z)
				if there.distance_squared_to(spot) < PERSONAL_SPACE_M * PERSONAL_SPACE_M:
					is_taken = true
					break
		if not is_taken:
			best = spot
			best_cost = cost
	if best == CrowdWays.NOWHERE:
		best = _ways.get_place_aside(_floor, at)
	return best if best != CrowdWays.NOWHERE else queue[0]


func _may_enter(number: int, up: bool, distance: float, others: Array[ResidentWalker]) -> bool:
	var link: CrowdWays.Link = _ways.links[number]
	var one_at_a_time: bool = link.kind == CrowdWays.Kind.LADDER
	for other: ResidentWalker in others:
		if other == self:
			continue
		if other._link != _NONE and other._link != number and _shares_gate(link, up, other):
			return false
		if other._link == number:
			if other._goes_up != up:
				return false
			if one_at_a_time and not (_hurries and other._hurries):
				return false
			var progress: float = other._along if up else link.length - other._along
			if progress < _space_at(link, up, 0.0) - distance * 0.5:
				return false
		elif other._claim == number and (_claim != number or other._claim_s > _claim_s):
			return false
		elif other._waits_for == number and (_ticket == 0 or other._ticket < _ticket):
			return false
	return true


## Whether somebody on another stair or ladder is now where this link begins.
func _shares_gate(link: CrowdWays.Link, up: bool, other: ResidentWalker) -> bool:
	for crossing: Vector3 in link.crossings:
		if int(crossing.z) == other._link and (crossing.x < ENTERED_M if up else crossing.y > link.length - ENTERED_M):
			for back: Vector3 in _ways.links[other._link].crossings:
				if _ways.links[int(back.z)] == link and other._along > back.x - 0.3 and other._along < back.y + 0.3:
					return true
	return false


## The room that this person leaves to the one before on a link, at some progress from the entry.
func _space_at(link: CrowdWays.Link, up: bool, progress: float) -> float:
	var at: float = progress if up else link.length - progress
	return _climb_space() if link.kind != CrowdWays.Kind.RAMP and link.is_climb(at) else maxf(FILE_SPACE_M, _climb_space() * 0.5)


## Whether this person can turn round on a link: nobody comes from there.
func _may_turn(others: Array[ResidentWalker]) -> bool:
	for other: ResidentWalker in others:
		if other == self:
			continue
		if other._link == _link and other._goes_up == _goes_up and (other._along < _along) == _goes_up:
			return false
		if other._claim == _link and other._claim_up == _goes_up:
			return false
	return true


func _enter(at: Vector2) -> void:
	_link = _links[_next] >> 1
	_goes_up = _links[_next] & 1 == 1
	var link: CrowdWays.Link = _ways.links[_link]
	_along = 0.0 if _goes_up else link.length
	_shift = at - _points[_next]
	_next += 1
	_find_next_link()
	_claim = _NONE
	_waits_for = _NONE
	_ticket = 0
	_blocked_s = 0.0


func _leave_link() -> void:
	_link = _NONE
	_shift = Vector2.ZERO
	_wants_to_turn = false


## One step on the line of a stair or ladder.
func _advance_on_link(delta: float, others: Array[ResidentWalker]) -> void:
	var link: CrowdWays.Link = _ways.links[_link]
	var climbs: bool = link.is_climb(_along)
	var direction: float = 1.0 if _goes_up else -1.0
	var ahead: Vector3 = _ways.point_on(link, clampf(_along + direction * 0.25, 0.0, link.length))
	var wanted: float = heading
	if climbs:
		wanted = link.heading
	elif Vector2(ahead.x - position.x, ahead.z - position.z).length_squared() > 0.0001:
		wanted = atan2(position.x - ahead.x, position.z - ahead.z)
	var off_course: float = absf(angle_difference(heading, wanted))
	_turn_to(wanted, delta, 1.0)
	var target: float = _pace_on(link) if climbs or link.kind == CrowdWays.Kind.RAMP else _walk_pace()
	if off_course > 0.7:
		target = 0.0
	speed = move_toward(speed, target, (HURRIED_ACCELERATION if _hurries else ACCELERATION) * 1.5 * delta)
	var room: float = _room_ahead(link, others)
	var step: float = minf(speed * delta, room)
	if step < speed * delta:
		speed = step / delta
	var before: Vector3 = position
	var along_before: float = _along
	var shift_before: Vector2 = _shift
	_along = clampf(_along + direction * step, 0.0, link.length)
	_shift = _shift.move_toward(Vector2.ZERO, SHIFT_M_S * delta)
	var there: Vector3 = _ways.point_on(link, _along) + Vector3(_shift.x, 0.0, _shift.y)
	if _shift != shift_before and _bumps(there, others):
		# Somebody waits close beside the foot. One can still climb.
		_shift = shift_before
		there = _ways.point_on(link, _along) + Vector3(_shift.x, 0.0, _shift.y)
	if _bumps(there, others):
		_along = along_before
		speed = 0.0
		there = _ways.point_on(link, _along) + Vector3(_shift.x, 0.0, _shift.y)
	position = there
	velocity = Vector2(position.x - before.x, position.z - before.z) / delta if delta > 0.0 else Vector2.ZERO
	motion = Motion.CLIMBING if climbs and link.kind != CrowdWays.Kind.RAMP else Motion.WALKING if speed > 0.01 else Motion.STANDING
	_blocked_s = _blocked_s + delta if speed < BLOCKED_SPEED and off_course < 0.7 else 0.0
	var is_out: bool = _along >= link.length if _goes_up else _along <= 0.0
	if not is_out and _blocked_s > 0.7:
		# Somebody stands in the way. On free ground one can walk around them.
		var level: CrowdWays.Floor = link.floor_at(not _goes_up)
		is_out = absf(position.y - _ways.height_of(level)) < 0.12 and _ways.cell(level, Vector2(position.x, position.z)) != CrowdWays.TAKEN
	if is_out:
		_come_off(link)


## From the end of a link to the floor there.
func _come_off(link: CrowdWays.Link) -> void:
	_stand_on(link.floor_at(not _goes_up))
	var at: Vector2 = Vector2(position.x, position.z)
	var turned_back: bool = _wants_to_turn
	_leave_link()
	_rise = 0.0
	_blocked_s = 0.0
	_until_look_s = 0.0
	_came_from = at
	# The first point of the way that is left is the end of the link itself.
	if _next < _points.size() and _links[_next] == _NONE and _points[_next].distance_to(link.gate(_floor == link.low)) < 0.01:
		_next += 1
	if _goal_footing != null and (turned_back or _next >= _points.size() and not _has_arrived and _steps_in):
		_needs_way = true


## How far this person can go before coming too near to somebody on the same link, or to a place
## that another stair or ladder shares and where somebody is now.
func _room_ahead(link: CrowdWays.Link, others: Array[ResidentWalker]) -> float:
	var direction: float = 1.0 if _goes_up else -1.0
	var room: float = INF
	for other: ResidentWalker in others:
		if other._link == _NONE:
			continue
		if other._link == _link:
			var lead: float = (other._along - _along) * direction
			if lead > 0.0:
				room = minf(room, maxf(lead - _space_at(link, true, other._along), 0.0))
		elif not link.crossings.is_empty():
			for crossing: Vector3 in link.crossings:
				if int(crossing.z) != other._link:
					continue
				var before: float = (crossing.x - _along if _goes_up else _along - crossing.y)
				if before < -0.05 or not _is_in_crossing(other):
					continue
				room = minf(room, maxf(before, 0.0))
	return room


func _is_in_crossing(other: ResidentWalker) -> bool:
	for crossing: Vector3 in _ways.links[other._link].crossings:
		if int(crossing.z) == _link and other._along > crossing.x + 0.01 and other._along < crossing.y - 0.01:
			return true
	return false


# --- Steps --------------------------------------------------------------------------------


func _stand_on(level: CrowdWays.Floor) -> void:
	_floor = level
	if level != CrowdWays.Floor.NONE:
		_map = _ways.levels[level].map


func _stand() -> void:
	speed = 0.0
	velocity = Vector2.ZERO
	motion = Motion.STANDING
	if not _was_turned:
		turn_speed = 0.0
	_was_turned = false
	if _floor == CrowdWays.Floor.TIER_1:
		position.y = _ways.height_of(_floor) + _rise


## Whether this person stands where the way does not lead: beside the free ground, from where
## one sees nothing of it.
func _is_beside_ground() -> bool:
	var is_on_way_there: bool = _steps_out and _next == 0 or _steps_in and _next == _points.size() - 1
	return not is_on_way_there and not _is_free(Vector2(position.x, position.z))


func _is_on_last_steps(at: Vector2) -> bool:
	if _aside_s > 0.0:
		return false
	if _steps_out and _next == 0 or _steps_in and _next == _points.size() - 1:
		return true
	return _next == _points.size() - 1 and at.distance_to(_points[_next]) < _last_steps_m()


## After stop() nobody stands on the short way to the place aside, so all of it is straight.
func _last_steps_m() -> float:
	return LAST_STEPS_M if _goal_footing != null else STEPS_ASIDE_M


func _advance_on_floor(delta: float, others: Array[ResidentWalker]) -> void:
	var at: Vector2 = Vector2(position.x, position.z)
	var is_last: bool = _is_on_last_steps(at)
	if is_last:
		_aim = _points[_next]
	var way: Vector2 = _aim - at
	var distance: float = way.length()
	var is_exact: bool = is_last or _aside_s <= 0.0 and (_waits_for != _NONE or _claim != _NONE or _steps_in and _next == _points.size() - 2)
	var target: float = _walk_pace()
	var acceleration: float = HURRIED_ACCELERATION if _hurries else ACCELERATION
	var step: Vector2
	var presses_on: bool = _hurries and _claim != _NONE and _aside_s <= 0.0
	if is_exact and distance < (PRESS_ROOM_M + 0.1 if presses_on else _last_steps_m()):
		# Straight to the place, however the person is turned.
		if distance > 0.2:
			_turn_to(atan2(-way.x, -way.y), delta, 1.0)
		elif _waits_for != _NONE:
			_turn_to(atan2(at.x - _points[_next].x, at.y - _points[_next].y), delta, 0.7)
		else:
			turn_speed = 0.0
		if not presses_on:
			target = clampf(sqrt(2.0 * ACCELERATION * 0.5 * distance) + 0.1, 0.2, target)
		speed = move_toward(speed, target, acceleration * delta)
		step = at.move_toward(_aim, speed * delta)
		if not (_steps_out and _next == 0 or _steps_in and _next == _points.size() - 1):
			step = _limit(at, step)
		if distance < EXACT_M:
			speed = 0.0
			step = at
	else:
		var wanted: float = atan2(-way.x, -way.y) + _detour
		var off_course: float = absf(angle_difference(heading, wanted))
		_turn_to(wanted, delta, 1.0)
		speed = move_toward(speed, target * _pace * clampf(1.35 - off_course * 0.6, 0.0 if _hurries else 0.35, 1.0), acceleration * delta)
		step = _limit(at, at + Vector2(-sin(heading), -cos(heading)) * speed * delta)
		if delta > 0.0:
			speed = at.distance_to(step) / delta
	var height: float = _ways.height_of(_floor) + _rise
	if _bumps(Vector3(step.x, height, step.y), others):
		# In an alarm people push past each other. Otherwise they stop, and one steps aside.
		step = _slide(at, step, others) if _hurries else at
		if _bumps(Vector3(step.x, height, step.y), others):
			step = at
		speed = at.distance_to(step) / delta if delta > 0.0 else 0.0
	if _hurries and speed < BLOCKED_SPEED and _blocked_s > GIVES_ROOM_AFTER_S:
		step = _give_room(at, delta, others)
	velocity = (step - at) / delta if delta > 0.0 else Vector2.ZERO
	position = Vector3(step.x, height, step.y)
	motion = Motion.WALKING if speed > 0.01 else Motion.STANDING
	_arrive(step, delta, others)


## Goes on to the next point of the way, on a link, or is at the goal.
func _arrive(at: Vector2, delta: float, others: Array[ResidentWalker]) -> void:
	if _aside_s > 0.0:
		_aside_s -= delta
		if _aside_s <= 0.0 or at.distance_squared_to(_aside) < 0.04:
			_aside_s = 0.0
			_come_back()
		return
	var to: Vector2 = _points[_next]
	var distance: float = at.distance_to(to)
	if _links[_next] != _NONE:
		if _claim == _links[_next] >> 1 and distance < ENTERED_M and _has_room_to_enter(others):
			_enter(at)
		elif _waits_for == _NONE:
			_count_blocked(delta, others)
		return
	if _next == _points.size() - 1:
		if distance < EXACT_M:
			_next += 1
			_end_way()
		else:
			# Whoever is still at the place may be about to leave it.
			_count_blocked(delta * (0.3 if distance < 1.0 else 1.0), others)
		return
	if _steps_out and _next == 0:
		if distance < EXACT_M:
			_steps_out = false
			_rise = 0.0
			_go_on(at)
		else:
			_count_blocked(delta, others)
		return
	var stretch: Vector2 = to - _came_from
	var left: float = stretch.length() - (at - _came_from).dot(stretch.normalized())
	var is_before_seat: bool = _steps_in and _next == _points.size() - 2
	if distance < (0.05 if is_before_seat else 0.12) or not is_before_seat and (distance < PASSED_M or left < 0.0 and distance < 1.0) and _ways.sees(_floor, at, _points[_next + 1]):
		_go_on(at)
	else:
		_count_blocked(delta, others)


func _go_on(at: Vector2) -> void:
	_came_from = at if _steps_in and _next == _points.size() - 2 else _points[_next]
	_next += 1
	_blocked_s = 0.0
	_aim = _points[_next]
	_until_look_s = minf(_until_look_s, 0.02)


func _end_way() -> void:
	speed = 0.0
	motion = Motion.STANDING
	_rise = 0.0
	if _goal_footing != null and not _has_arrived and Vector2(_goal.x, _goal.z).distance_to(Vector2(position.x, position.z)) < 0.05:
		_has_arrived = true
		if _floor != CrowdWays.Floor.TIER_1:
			_rise = _goal.y - _ways.levels[_floor].y
			position.y = _goal.y


func _has_room_to_enter(others: Array[ResidentWalker]) -> bool:
	return _may_enter(_claim, _claim_up, 0.0, others)


func _count_blocked(delta: float, others: Array[ResidentWalker]) -> void:
	# To and fro in front of somebody is no way forward either.
	var left: float = _left[_next] + Vector2(position.x, position.z).distance_to(_points[_next])
	if left < _least_left - 0.1:
		_least_left = left
		_stalled_s = 0.0
	else:
		_stalled_s += delta
	if speed >= BLOCKED_SPEED and _stalled_s < PATIENCE_S:
		_blocked_s = maxf(_blocked_s - delta, 0.0)
		return
	_blocked_s += delta
	if _blocked_s < PATIENCE_S * (1.0 if _gives_way(others) else 3.0):
		return
	_blocked_s = 0.0
	_stalled_s = 0.0
	var near: Array[ResidentWalker] = []
	for index: int in _within_reach:
		near.append(others[index])
	_see_who_stands(near)
	_step_aside(others)


## Of two people who block each other one steps aside first, otherwise both do it again and again.
func _gives_way(others: Array[ResidentWalker]) -> bool:
	for index: int in _within_reach:
		var other: ResidentWalker = others[index]
		if other._next < other._points.size() and other._number > _number:
			return false
	return true


## Leaves a blocked way: to a free place nearby, and from there on a new way.
func _step_aside(others: Array[ResidentWalker]) -> void:
	var at: Vector2 = Vector2(position.x, position.z)
	for turn: int in 16:
		_tries += 1
		var angle: float = _tries * 2.4
		var place: Vector2 = at + Vector2(cos(angle), sin(angle)) * (0.6 + 0.6 * fposmod(_tries * 0.618, 1.0))
		if not _is_free(place) or not _ways.sees(_floor, at, place):
			continue
		var has_room: bool = true
		for index: int in _within_reach:
			var other: Vector3 = others[index].position
			has_room = has_room and Vector2(other.x, other.z).distance_squared_to(place) > PERSONAL_SPACE_M * PERSONAL_SPACE_M
		if has_room:
			_aside = place
			_aside_s = 2.0
			_aim = place
			_claim = _NONE
			return


func _come_back() -> void:
	if _goal_footing != null and not _has_arrived and _points.size() > 0:
		_needs_way = true
		_until_look_s = 0.0


## A small step away from the nearest person, if that one is very near. Nobody gives room by going to
## the foot of a stair or ladder.
func _give_room(at: Vector2, delta: float, others: Array[ResidentWalker]) -> Vector2:
	var nearest: float = ROOM_GIVEN_M
	var away: Vector2 = Vector2.ZERO
	for index: int in _within_reach:
		var apart: Vector2 = at - Vector2(others[index].position.x, others[index].position.z)
		if apart.length() < nearest:
			nearest = apart.length()
			away = apart.normalized()
	var step: Vector2 = _limit(at, at + away * GIVES_ROOM_M_S * delta)
	if _ways.cell(_floor, step) != CrowdWays.FREE or _bumps(Vector3(step.x, position.y, step.y), others):
		return at
	return step


## The nearest allowed step: people slide along a rail instead of walking through it.
func _limit(from: Vector2, to: Vector2) -> Vector2:
	if _is_free(to) or not _is_free(from):
		return to
	var along: Vector2 = Vector2(from.x, to.y)
	if _is_free(along):
		return along
	var across: Vector2 = Vector2(to.x, from.y)
	return across if _is_free(across) else from


## The part of a step that goes past the person who is in its way, and not toward them.
func _slide(from: Vector2, to: Vector2, others: Array[ResidentWalker]) -> Vector2:
	var step: Vector2 = to - from
	for index: int in _within_reach:
		var toward: Vector2 = Vector2(others[index].position.x, others[index].position.z) - from
		if toward.length_squared() < (BODY_SPACE_M + 0.05) * (BODY_SPACE_M + 0.05):
			toward = toward.normalized()
			step -= toward * maxf(step.dot(toward), 0.0)
	return from + step if _is_free(from + step) else from


func _bumps(step: Vector3, others: Array[ResidentWalker]) -> bool:
	for index: int in _within_reach:
		var other: Vector3 = others[index].position
		var after: float = step.distance_squared_to(other)
		if after < BODY_SPACE_M * BODY_SPACE_M and after < position.distance_squared_to(other):
			return true
	return false


func _turn_to(wanted: float, delta: float, share: float) -> void:
	var fastest: float = HURRIED_TURN_RATE if _hurries else TURN_RATE
	turn_speed = clampf(angle_difference(heading, wanted) * TURN_EASE, -fastest, fastest) * share
	heading = wrapf(heading + turn_speed * delta, -PI, PI)
