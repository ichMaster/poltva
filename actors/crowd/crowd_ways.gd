class_name CrowdWays
extends RefCounted
## Where the residents can walk in the main hall, and the way from any place to any other. It is
## built once, from the layout of the hall and the solids of its scene, and shared by everybody:
## five floors with a map of the free ground, the stairs and ladders between them, and a graph of
## corners for the ways round things. Nobody is kept in it, so it asks the physics nothing and
## costs nothing while nobody sets out.
##
## Points on a floor are Vector2(x, z) of the middle of a person. The functions that are static
## are for other modules; ResidentWalker uses the rest.

enum Floor { NONE = -1, BED, QUAY, TIER_1, TIER_2, TIER_3 }
## A ladder is upright or nearly so, a stair leads steeply from tier to tier, a ramp is the
## stair to the canal bed, on which one walks.
enum Kind { LADDER, STAIR, RAMP }

const BALANCE: Balance = preload("res://data/balance.tres")
const GROUND: GDScript = preload("res://level/hall_ground.gd")
const BLOCK: GDScript = preload("res://level/blocks/block.gd")
const RUNGS: GDScript = preload("res://level/blocks/rungs.gd")
## What stands in the hall is written only in its scene. It is loaded when the ways are built:
## a scene that is loaded together with this script would load itself in a circle.
const HALL_SCENE: String = "res://level/zones/zone_3_hall.tscn"

const NOWHERE: Vector2 = Vector2.INF
const NO_LINK: int = -1

## The map of a floor: one byte for each square of 10 cm.
const CELLS_PER_M: float = 10.0
const HALF_X_M: float = 9.0
const HALF_Z_M: float = 22.5
const COLUMNS: int = 180
const ROWS: int = 450
const TAKEN: int = 0
const FREE: int = 1
## People pass here on their way to a stair or ladder, so nobody stays.
const KEEP_CLEAR: int = 2

## Lower things are stepped over, and higher ones do not touch a head.
const STEP_OVER_M: float = 0.15
const HEAD_M: float = 1.8
## Room for the middle of a person on a tier: beside the rail over the canal, and before the homes.
const TIER_INNER_M: float = 1.9
const TIER_OUTER_M: float = 3.5
const TIER_END_M: float = 20.7
const BRIDGE_HALF_M: float = 0.45
## On the lifted lowest tier the tallest heads are as high as the lamps under the middle one.
const LAMP_SPACE_M: float = 0.4
## The deck beside the homes, at the ends of the hall and in the middle of the left side: up to
## the opening of a stair, or up to the outer edge where there is none.
const BESIDE_STAIR_M: float = 4.1
const BESIDE_EDGE_M: float = 6.2
## Where somebody turns round the end of the rail at an opening, seen from its stair.
const HEAD_TURN: Vector2 = Vector2(4.3, 20.62)
const HEAD_GATE: Vector2 = Vector2(4.0, 20.25)
const GATE_X_M: float = 4.0

## A way may begin and end with a straight step of this length beside the free ground: to a seat
## on the porch of a home, on a bench or in the boat.
const STEP_BESIDE_M: float = 0.6
## Nobody stays nearer than this to the way over a stair or ladder.
const LINK_ROOM_M: float = 0.7
## The way to the foot of a canal stair is narrow, between the steps and what stands beside them.
const STAIR_MOUTH_M: float = 2.2
## Two stairs or ladders whose ways come nearer than this are not used at the same place at once.
const CROSSING_M: float = 0.62
## People who wait for a stair stand at least this far apart.
const QUEUE_SPACE_M: float = 0.72
const LONGEST_QUEUE: int = 14
## Of the corners around a place, so many visible ones are enough to find a way.
const CORNERS_FROM_PLACE: int = 6

## A resident climbs over an edge this much above the last rung. So the ladders from the quay
## are of use for the first seconds in which the lowest tier rises.
const PULL_UP_M: float = 0.45
## In an alarm a second in water that stands one metre above the feet counts as much as so many
## seconds more on a dry floor.
const DEPTH_COUNTS: float = 10.0
## A ladder that is about to close is only chosen if there is time to spare: this share of the time
## it takes to come there, and at most so much.
const UNSURE_SHARE: float = 0.15
const UNSURE_S: float = 0.6

## A ladder is thinner than a person: this much room around it is enough to pass.
const LADDER_ROOM_M: float = 0.2
## Where less than this is free from wall to wall two people cannot pass each other. A way through
## such a gap counts as so much longer.
const NARROW_M: float = 1.0
const NARROW_COUNTS: float = 2.5

const _START: int = 100000
const _GOAL: int = 100001


## A stair or ladder: a line that people follow one behind the other, from a place on the lower
## floor to one on the upper floor.
class Link:
	var kind: Kind = Kind.LADDER
	var low: Floor = Floor.NONE
	var high: Floor = Floor.NONE
	## The line from the lower to the upper end, for the lowest tier at rest.
	var points: PackedVector3Array = []
	## The way from the lower end to each point, in metres.
	var along: PackedFloat32Array = []
	var length: float = 0.0
	## Between these two points people climb: they face the rungs, up as well as down.
	var climb_from: int = 0
	var climb_to: int = 0
	## From this point to the next one the line rises.
	var foot: int = 0
	## Where a climber looks, as rotation around y.
	var heading: float = 0.0
	## Where this line comes near to that of another one: from, to, and the number of the other.
	var crossings: Array[Vector3] = []
	## Where people wait at the lower and at the upper end.
	var queues: Array[PackedVector2Array] = [PackedVector2Array(), PackedVector2Array()]

	func gate(up: bool) -> Vector2:
		var point: Vector3 = points[0] if up else points[points.size() - 1]
		return Vector2(point.x, point.z)

	func floor_at(up: bool) -> Floor:
		return low if up else high

	func is_climb(at: float) -> bool:
		return at >= along[climb_from] and at <= along[climb_to] and climb_to > climb_from


## A place on the free ground together with what is needed to find a way from it.
class Footing:
	var level: Floor = Floor.NONE
	## The nearest point of the free ground.
	var at: Vector2 = NOWHERE
	## The corners that are seen from it, and how far they are.
	var corners: PackedInt32Array = []
	var distances: PackedFloat32Array = []


## A way: points on the floors, and for each of them the link that is taken from there, as twice
## its number, plus one if it leads up. NO_LINK if the way goes on over the floor.
class Way:
	var points: PackedVector2Array = []
	var links: PackedInt32Array = []


## What the time on a floor costs in an alarm: the seconds themselves, and more the deeper one
## stands in the water at that time.
class Flood:
	var rise_m_s: float = 0.0
	## The seconds until the water comes to each floor, below zero if it is there, INF if it
	## stays dry.
	var comes_s: PackedFloat32Array = []

	func cost(level: Floor, from_s: float, to_s: float) -> float:
		var wet_s: float = maxf(to_s - comes_s[level], 0.0)
		if wet_s <= 0.0:
			return to_s - from_s
		var before_s: float = maxf(from_s - comes_s[level], 0.0)
		return to_s - from_s + DEPTH_COUNTS * rise_m_s * 0.5 * (wet_s * wet_s - before_s * before_s)


## What stands on one floor, and the graph of its corners.
class Level:
	var y: float = 0.0
	var map: PackedByteArray = []
	## What is solid there, seen from above, without room for a body.
	var solids: Array[Rect2] = []
	## The corners of everything that was opened or closed, in squares of the map.
	var edges: Array[Vector2i] = []
	var corners: PackedVector2Array = []
	## Lines along z that people cross only in one direction: x, the ends in z, and the direction.
	var one_way: Array[Vector4] = []
	var graph: AStar2D = AStar2D.new()
	## The lines between corners that see each other, as pairs of their numbers.
	var lines: PackedInt32Array = []
	## The ends of links on this floor as twice the number of the link, plus one for the upper end;
	## for each its corner, and the way to it from every corner.
	var gates: PackedInt32Array = []
	var gate_corners: PackedInt32Array = []
	var to_gate: Array[PackedFloat32Array] = []


static var _shared: CrowdWays

var levels: Array[Level] = []
var links: Array[Link] = []

var _tiers: Dictionary = HallLayout.section("tiers")
var _body_m: float = BALANCE.body_radius_m
var _goals: Dictionary[Vector3, Footing] = {}
var _tier_body: WeakRef


## The one that everybody uses. The first call builds it, which takes about a tenth of a second.
static func shared() -> CrowdWays:
	if _shared == null:
		_shared = CrowdWays.new()
	return _shared


## Whether somebody can stand here in a water state: free and dry ground that can be reached, and
## not in the way of a stair, a ladder or a bridge. A place of the lowest tier may be given with or without
## its lift. In a surge that tier is shut: only whoever is on it already can go there.
static func is_free_place(position: Vector3, state: WaterSystem.State) -> bool:
	var ways: CrowdWays = shared()
	var level: Floor = ways.floor_of(position)
	if level == Floor.NONE or not ways.is_dry_in(level, state):
		return false
	var at: Vector2 = Vector2(position.x, position.z)
	if ways.cell(level, at) != FREE:
		return false
	return ways.is_connected_place(ways.footing(position))


## Whether a way can end here in a water state. Besides free places these are places up to
## STEP_BESIDE_M beside the free ground with nothing solid in between, such as a seat.
static func is_goal(position: Vector3, state: WaterSystem.State) -> bool:
	var ways: CrowdWays = shared()
	var level: Floor = ways.floor_of(position)
	return level != Floor.NONE and ways.is_dry_in(level, state) and ways.is_connected_place(ways.footing(position))


## Dry places to go to in an alarm, at least 0.8 m apart and off the lanes in which others pass.
## The middle and the top tier come first and have room for everybody; neighbours in the list are
## far from each other, so that not all go to the same stair. The places on the lowest tier are
## at the end: in a surge only those who are there already can reach them. Their height is that
## of the lifted tier.
static func get_shelters(state: WaterSystem.State) -> PackedVector3Array:
	var ways: CrowdWays = shared()
	var result: PackedVector3Array = []
	for level: Floor in [Floor.TIER_2, Floor.TIER_3, Floor.TIER_1] as Array[Floor]:
		var y: float = ways.levels[level].y
		if level == Floor.TIER_1 and state == WaterSystem.State.SURGE:
			y += BALANCE.lowest_tier_lift_m
		# Every fifth place in turn, so that two neighbours in the list are 8 m apart.
		for offset: int in 5:
			for index: int in range(offset, 20, 5):
				for side: float in [-1.0, 1.0]:
					var place: Vector3 = Vector3(side * TIER_INNER_M, y, -15.2 + index * 1.6) + Vector3(side * 0.05, 0.0, 0.0)
					if is_free_place(place, state) and ways._is_off_the_bridges(place.z):
						result.append(place)
	return result


func _init() -> void:
	for level: int in Floor.size() - 1:
		levels.append(Level.new())
		levels[level].map.resize(COLUMNS * ROWS)
	var hall: Dictionary = HallLayout.section("hall")
	levels[Floor.BED].y = hall["canal_bed_y"]
	levels[Floor.QUAY].y = hall["quay_y"]
	for tier: int in 3:
		levels[Floor.TIER_1 + tier].y = _tiers["deck_y"][tier]
	_open_bed(hall)
	_open_quays(hall)
	for tier: int in 3:
		_open_tier(tier)
	_read_scene()
	_add_links()
	for link: Link in links:
		_keep_clear(link)
	for tier: int in 3:
		# Whoever stands on a bridge or before its end closes it.
		for z: float in _tiers["bridge_z"]:
			for step: int in 7:
				_keep_clear_around((Floor.TIER_1 + tier) as Floor, Vector2((step / 3.0 - 1.0) * TIER_INNER_M, z), 0.9)
	for line: Vector4 in levels[Floor.QUAY].one_way:
		_keep_clear_around(Floor.QUAY, Vector2(line.x, clampf((line.y + line.z) * 0.5, -HALF_Z_M + 0.6, HALF_Z_M - 0.6)), 1.0)
	for step: int in 11:
		_keep_clear_around(Floor.QUAY, Vector2((step / 5.0 - 1.0) * float(hall["canal_half_width"]), HallLayout.section("end_bridge")["z"]), 0.9)
	for link: Link in links:
		if link.kind == Kind.RAMP:
			_keep_clear_around(link.low, link.gate(true), STAIR_MOUTH_M)
	_find_crossings()
	for level: int in levels.size():
		_build_graph(level as Floor)
	for link: Link in links:
		link.queues = [_find_queue(link.low, link.gate(true)), _find_queue(link.high, link.gate(false))]


# --- Questions ----------------------------------------------------------------------------


## The floor on which these feet stand. The lowest tier may be lifted.
func floor_of(position: Vector3) -> Floor:
	for level: int in levels.size():
		var above: float = position.y - levels[level].y
		var lift: float = BALANCE.lowest_tier_lift_m if level == Floor.TIER_1 else 0.0
		if above > -0.35 and above < lift + 0.35:
			return level as Floor
	return Floor.NONE


## How far the lowest tier is lifted now.
func get_lift() -> float:
	var body: Node3D = _tier_body.get_ref() as Node3D if _tier_body != null else null
	if body == null or not body.is_inside_tree():
		var tree: SceneTree = Engine.get_main_loop() as SceneTree
		body = tree.get_first_node_in_group(LowestTier.BODY_GROUP) as Node3D if tree != null else null
		if body == null:
			return 0.0
		_tier_body = weakref(body)
	return body.global_position.y


func height_of(level: Floor) -> float:
	return levels[level].y + (get_lift() if level == Floor.TIER_1 else 0.0)


func cell(level: Floor, at: Vector2) -> int:
	var column: float = (at.x + HALF_X_M) * CELLS_PER_M
	var row: float = (at.y + HALF_Z_M) * CELLS_PER_M
	if column < 0.0 or row < 0.0 or column >= COLUMNS or row >= ROWS:
		return TAKEN
	return levels[level].map[int(row) * COLUMNS + int(column)]


## Whether the floor lies above the water of a state once that has arrived.
func is_dry_in(level: Floor, state: WaterSystem.State) -> bool:
	return WaterSystem.level_of(state) < levels[level].y + (BALANCE.lowest_tier_lift_m if level == Floor.TIER_1 else 0.0)


## Whether the floor is dry now and stays so.
func is_dry(level: Floor) -> bool:
	return is_dry_in(level, WaterSystem.get_state()) and WaterSystem.get_height() < height_of(level)


## Whether a stair or ladder can be used now in one direction. Nobody goes down into water. When
## the lowest tier rises the ladders from the quay no longer reach it, and the lids over its
## stairs let people only out; both open again when it is down. Once she has told the truth that
## tier is lost, and nobody goes below the middle one any more.
func is_open(link: Link, up: bool) -> bool:
	if not up and link.low < Floor.TIER_2 and QuestState.get_choice() == QuestState.TRUTH:
		return false
	var shut: bool = WaterSystem.get_state() == WaterSystem.State.SURGE or get_lift() > 0.001
	if up:
		return link.high != Floor.TIER_1 or not shut or get_time_to_close() > 0.0
	if shut and (link.low == Floor.TIER_1 or link.high == Floor.TIER_1):
		return false
	return is_dry(link.low)


## Whether the stairs and ladders that can be used now lead from one floor to another.
func can_come(from: Floor, to: Floor) -> bool:
	var reached: int = 1 << from
	var before: int = 0
	while before != reached and reached & (1 << to) == 0:
		before = reached
		for link: Link in links:
			if reached & (1 << link.low) != 0 and reached & (1 << link.high) == 0 and is_open(link, true):
				reached |= 1 << link.high
			elif reached & (1 << link.high) != 0 and reached & (1 << link.low) == 0 and is_open(link, false):
				reached |= 1 << link.low
	return reached & (1 << to) != 0


## How long the edge of the rising lowest tier can still be reached from the ladders on the quay.
func get_time_to_close() -> float:
	if WaterSystem.get_state() != WaterSystem.State.SURGE or not WaterSystem.is_moving():
		return 0.0
	return maxf(LowestTier.time_for_lift(PULL_UP_M) - LowestTier.time_for_lift(get_lift()), 0.0)


func _is_off_the_bridges(z: float) -> bool:
	for bridge: float in _tiers["bridge_z"]:
		if absf(z - bridge) < BRIDGE_HALF_M + 1.0:
			return false
	return true


# --- Places on the lines of the links -----------------------------------------------------


## The point of a link so many metres from its lower end, with the present lift.
func point_on(link: Link, at: float) -> Vector3:
	var index: int = 1
	while index < link.points.size() - 1 and at > link.along[index]:
		index += 1
	var from: float = link.along[index - 1]
	var share: float = clampf((at - from) / (link.along[index] - from), 0.0, 1.0)
	var point: Vector3 = link.points[index - 1].lerp(link.points[index], share)
	if link.high == Floor.TIER_1:
		# The ladder ends below the lifted edge; the last part of the climb is that much longer.
		var climbed: float = clampf((at - link.along[link.foot]) / (link.along[link.foot + 1] - link.along[link.foot]), 0.0, 1.0)
		point.y += get_lift() * climbed
	elif link.low == Floor.TIER_1:
		# The deck has come up along the stair, so the climb begins higher.
		var foot: Vector3 = link.points[link.foot]
		var lift: float = get_lift()
		if at <= link.along[link.foot]:
			point.y += lift
		elif point.y < foot.y + lift:
			var head: Vector3 = link.points[link.foot + 1]
			var first: Vector3 = foot.lerp(head, lift / (head.y - foot.y))
			var way: float = (point.y - foot.y) / lift
			point = Vector3(lerpf(foot.x, first.x, way), foot.y + lift, lerpf(foot.z, first.z, way))
	return point


## Where people wait for a link at one of its ends, the best place first. On the tiers that is
## along the rail over the canal, elsewhere close to a wall, so that others can pass.
func get_queue(link: Link, up: bool) -> PackedVector2Array:
	return link.queues[0 if up else 1]


func _find_queue(level: Floor, gate: Vector2) -> PackedVector2Array:
	var found: Array[Vector3] = []
	if level >= Floor.TIER_1:
		for step: int in range(-60, 61):
			var place: Vector2 = Vector2(signf(gate.x) * (TIER_INNER_M + 0.05), gate.y + step * 0.2)
			if cell(level, place) == FREE:
				found.append(Vector3(place.x, place.y, absf(step * 0.2)))
	else:
		for z: int in range(-32, 33):
			for x: int in range(-16, 17):
				var place: Vector2 = gate + Vector2(x, z) * 0.25
				var distance: float = place.distance_to(gate)
				if distance > 1.0 and cell(level, place) == FREE and _is_beside_wall(level, place):
					# Whoever cannot see the ladder waits farther away than those who can.
					found.append(Vector3(place.x, place.y, distance + (0.0 if sees(level, place, gate) else 6.0)))
	found.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.z < b.z)
	var result: PackedVector2Array = []
	for candidate: Vector3 in found:
		var at: Vector2 = Vector2(candidate.x, candidate.y)
		var has_room: bool = true
		for other: Vector2 in result:
			has_room = has_room and other.distance_squared_to(at) > QUEUE_SPACE_M * QUEUE_SPACE_M
		if has_room and is_connected_place(footing_at(level, at)):
			result.append(at)
			if result.size() == LONGEST_QUEUE:
				break
	if result.is_empty():
		result.append(gate)
	return result


func _is_beside_wall(level: Floor, at: Vector2) -> bool:
	return cell(level, at + Vector2(0.2, 0.0)) == TAKEN or cell(level, at - Vector2(0.2, 0.0)) == TAKEN \
			or cell(level, at + Vector2(0.0, 0.2)) == TAKEN or cell(level, at - Vector2(0.0, 0.2)) == TAKEN


## The nearest place where somebody who stops is in nobody's way. From the middle of a bridge it is
## some steps away.
func get_place_aside(level: Floor, at: Vector2) -> Vector2:
	var place: Vector2 = _nearest_cell(level, at, 1.6, FREE)
	return place if place != NOWHERE else _nearest_cell(level, at, 4.8, FREE, 3)


## The same when people stand around. The place is at least "apart_m" from them, and the straight
## way there "passes_m".
func get_place_beside(level: Floor, at: Vector2, standing: PackedVector2Array, apart_m: float, passes_m: float) -> Vector2:
	var is_good: Callable = func(place: Vector2) -> bool:
			return not _is_near_any(at, place, standing, apart_m, passes_m) and sees(level, at, place)
	var place: Vector2 = _nearest_cell(level, at, 1.6, FREE, 1, is_good)
	return place if place != NOWHERE else _nearest_cell(level, at, 4.8, FREE, 3, is_good)


# --- Ways ---------------------------------------------------------------------------------


## The footing of a place, or of the free ground beside it. Remembered, because the residents go
## to the same places again and again.
func footing(position: Vector3) -> Footing:
	var key: Vector3 = position.snappedf(0.01)
	if _goals.has(key):
		return _goals[key]
	var result: Footing = footing_at(floor_of(position), Vector2(position.x, position.z))
	if _goals.size() > 500:
		_goals.clear()
	_goals[key] = result
	return result


func footing_at(level: Floor, place: Vector2) -> Footing:
	var result: Footing = Footing.new()
	result.level = level
	if level == Floor.NONE:
		return result
	result.at = place if cell(level, place) != TAKEN else _nearest_cell(level, place, STEP_BESIDE_M, KEEP_CLEAR)
	if result.at == NOWHERE:
		return result
	var corners: PackedVector2Array = levels[level].corners
	var order: Array[Vector2] = []
	for index: int in corners.size():
		order.append(Vector2(corners[index].distance_squared_to(result.at), index))
	order.sort()
	for entry: Vector2 in order:
		var index: int = int(entry.y)
		if sees(level, result.at, corners[index]):
			result.corners.append(index)
			result.distances.append(sqrt(entry.x))
			if result.corners.size() == CORNERS_FROM_PLACE:
				break
	return result


## Whether the rest of the floor can be reached from a place. There are gaps behind the stalls
## in which one could stand, but which nobody can enter.
func is_connected_place(place: Footing) -> bool:
	if place.corners.is_empty():
		return false
	return levels[place.level].to_gate[0][place.corners[0]] < INF


## The way from a place, or from a link, to a goal, or null if there is none.
##   start    the place, or null for somebody on a link
##   entries  for somebody on a link: seconds to its lower and its upper end, or INF
##   queues   for each link the seconds, in order, after which others come to it
##   spaces   for each link the seconds between two people who enter it
##   paces    metres per second on a floor, on a ramp, a stair and a ladder
##   keeps_to the ladder to which this person is on the way in an alarm, or NO_LINK
func find_way(start: Footing, link_number: int, entries: Vector2, goal: Footing, hurries: bool,
		queues: Array[PackedFloat32Array], spaces: PackedFloat32Array, paces: Vector4, keeps_to: int = NO_LINK) -> Way:
	var count: int = links.size() * 2
	var times: PackedFloat32Array = []
	times.resize(count)
	times.fill(INF)
	var costs: PackedFloat32Array = times.duplicate()
	var before: PackedInt32Array = []
	before.resize(count)
	before.fill(-1)
	var done: PackedByteArray = []
	done.resize(count)
	var goal_costs: PackedFloat32Array = _gate_distances(goal)
	var best_end: int = -1
	var best: float = INF
	var flood: Flood = _foresee_flood(hurries)
	if start != null:
		if start.level == goal.level:
			best = flood.cost(start.level, 0.0, _floor_distance(start, goal) / paces.x)
		var distances: PackedFloat32Array = _gate_distances(start)
		var level: Level = levels[start.level]
		for index: int in level.gates.size():
			times[level.gates[index]] = distances[index] / paces.x
			costs[level.gates[index]] = flood.cost(start.level, 0.0, distances[index] / paces.x)
	else:
		for end: int in 2:
			times[link_number * 2 + end] = entries[end]
			costs[link_number * 2 + end] = entries[end]
	var closes_s: float = get_time_to_close()
	var open: PackedByteArray = []
	for index: int in count:
		open.append(int(is_open(links[index >> 1], index & 1 == 0)))
	while true:
		# The nearest end of a link that has not been looked at.
		var here: int = -1
		for index: int in count:
			if done[index] == 0 and costs[index] < best and (here < 0 or costs[index] < costs[here]):
				here = index
		if here < 0:
			break
		done[here] = 1
		var link: Link = links[here >> 1]
		var is_low: bool = here & 1 == 0
		var level_here: Floor = link.low if is_low else link.high
		var level: Level = levels[level_here]
		var gate: int = level.gates.find(here)
		if level_here == goal.level:
			var cost: float = costs[here] + flood.cost(level_here, times[here], times[here] + goal_costs[gate] / paces.x)
			if cost < best:
				best = cost
				best_end = here
		var row: PackedFloat32Array = level.to_gate[gate]
		for index: int in level.gates.size():
			var there: int = level.gates[index]
			if done[there] == 1:
				continue
			var comes_s: float = times[here] + row[level.gate_corners[index]] / paces.x
			var cost: float = costs[here] + flood.cost(level_here, times[here], comes_s)
			if cost < costs[there]:
				costs[there] = cost
				times[there] = comes_s
				before[there] = here
		var other: int = here ^ 1
		if open[here] == 1 and done[other] == 0:
			var enters_s: float = get_turn(times[here], queues[here >> 1], spaces[here >> 1])
			var leaves_s: float = enters_s + _time_on(link, paces)
			if is_low and link.high == Floor.TIER_1 and closes_s > 0.0:
				# The later one comes there, the less sure is the time. But whoever has decided for
				# this ladder does not turn round as long as it can be reached at all.
				var spare_s: float = 0.0 if here >> 1 == keeps_to else minf(times[here] * UNSURE_SHARE, UNSURE_S)
				if enters_s + spare_s + get_time_to_edge(link, paces.w) > closes_s:
					continue
			# On the lower half of a stair one still stands in the water.
			var halfway_s: float = (enters_s + leaves_s) * 0.5
			var cost: float = costs[here] + flood.cost(level_here, times[here], halfway_s) + leaves_s - halfway_s
			if cost < costs[other]:
				costs[other] = cost
				times[other] = leaves_s
				before[other] = here
	if best == INF:
		return null
	return _join(start, goal, best_end, before)


## Puts the way together from the ends of links found by find_way().
func _join(start: Footing, goal: Footing, last_end: int, before: PackedInt32Array) -> Way:
	var ends: PackedInt32Array = []
	var end: int = last_end
	while end >= 0:
		ends.append(end)
		end = before[end]
	ends.reverse()
	var way: Way = Way.new()
	var here: Footing = start
	for index: int in ends.size():
		end = ends[index]
		var link: Link = links[end >> 1]
		var is_low: bool = end & 1 == 0
		var gate: Footing = _gate_footing(end)
		if here != null and here.at != gate.at:
			_append_walk(way, here, gate)
		elif way.points.is_empty() or way.links[-1] != NO_LINK:
			way.points.append(gate.at)
			way.links.append(NO_LINK)
		here = gate
		if index + 1 < ends.size() and ends[index + 1] == end ^ 1:
			way.links[-1] = (end >> 1) * 2 + int(is_low)
			here = null
		assert(link != null)
	if here == null:
		here = _gate_footing(last_end)
	_append_walk(way, here, goal)
	return way


func _append_walk(way: Way, from: Footing, to: Footing) -> void:
	for point: Vector2 in find_walk(from, to):
		way.points.append(point)
		way.links.append(NO_LINK)


## The points of the shortest way over one floor, without its beginning.
func find_walk(from: Footing, to: Footing) -> PackedVector2Array:
	if from.at.distance_squared_to(to.at) < 0.0001 or _can_walk_straight(from.level, from.at, to.at):
		return [to.at]
	var graph: AStar2D = levels[from.level].graph
	graph.add_point(_START, from.at)
	graph.add_point(_GOAL, to.at)
	for corner: int in from.corners:
		if _is_right_way(from.level, from.at, graph.get_point_position(corner)):
			graph.connect_points(_START, corner, false)
	for corner: int in to.corners:
		if _is_right_way(from.level, graph.get_point_position(corner), to.at):
			graph.connect_points(corner, _GOAL, false)
	var result: PackedVector2Array = graph.get_point_path(_START, _GOAL)
	graph.remove_point(_START)
	graph.remove_point(_GOAL)
	result.remove_at(0)
	# The corners of a footing are only the nearest ones, so the first could be left out.
	while result.size() > 1 and _can_walk_straight(from.level, from.at, result[1]):
		result.remove_at(0)
	# A goal that is itself a corner would be there twice.
	if result.size() > 1 and result[-2].distance_squared_to(result[-1]) < 0.0001:
		result.remove_at(result.size() - 2)
	return result


## Like find_walk(), but nowhere nearer than "room" to people who stand still. Empty if there is
## no such way. It looks at every line of the graph, so it is only for somebody who is blocked.
func find_walk_round(from: Footing, to: Footing, people: PackedVector2Array, room: float) -> PackedVector2Array:
	if _can_walk_straight(from.level, from.at, to.at) and _keeps_away(from.at, to.at, people, room):
		return [to.at]
	var level: Level = levels[from.level]
	var graph: AStar2D = level.graph
	var cut: Array[Vector2i] = []
	for index: int in level.lines.size() >> 1:
		var a: int = level.lines[index * 2]
		var b: int = level.lines[index * 2 + 1]
		if not _keeps_away(level.corners[a], level.corners[b], people, room):
			for pair: Vector2i in [Vector2i(a, b), Vector2i(b, a)] as Array[Vector2i]:
				if graph.are_points_connected(pair.x, pair.y, false):
					graph.disconnect_points(pair.x, pair.y, false)
					cut.append(pair)
	graph.add_point(_START, from.at)
	graph.add_point(_GOAL, to.at)
	for corner: int in from.corners:
		var at: Vector2 = level.corners[corner]
		if _is_right_way(from.level, from.at, at) and _keeps_away(from.at, at, people, room):
			graph.connect_points(_START, corner, false)
	for corner: int in to.corners:
		var at: Vector2 = level.corners[corner]
		if _is_right_way(from.level, at, to.at) and _keeps_away(to.at, at, people, room):
			graph.connect_points(corner, _GOAL, false)
	var result: PackedVector2Array = graph.get_point_path(_START, _GOAL)
	graph.remove_point(_START)
	graph.remove_point(_GOAL)
	for pair: Vector2i in cut:
		graph.connect_points(pair.x, pair.y, false)
	if not result.is_empty():
		result.remove_at(0)
	if result.size() > 1 and result[-2].distance_squared_to(result[-1]) < 0.0001:
		result.remove_at(result.size() - 2)
	return result


## Whether a line keeps away from people. Whoever is already nearer at its beginning may go away.
func _keeps_away(from: Vector2, to: Vector2, people: PackedVector2Array, room: float) -> bool:
	for person: Vector2 in people:
		var nearest: float = Geometry2D.get_closest_point_to_segment(person, from, to).distance_to(person)
		if nearest < room and nearest < from.distance_to(person) - 0.02:
			return false
	return true


func _can_walk_straight(level: Floor, from: Vector2, to: Vector2) -> bool:
	return _is_right_way(level, from, to) and sees(level, from, to)


## Whether no line that is crossed in one direction only is crossed in the wrong one.
func _is_right_way(level: Floor, from: Vector2, to: Vector2) -> bool:
	for line: Vector4 in levels[level].one_way:
		if (from.x - line.x) * (to.x - line.x) < 0.0 and (to.x - from.x) * line.w < 0.0:
			var z: float = lerpf(from.y, to.y, (line.x - from.x) / (to.x - from.x))
			if z > line.y and z < line.z:
				return false
	return true


## When somebody who comes to a link after so many seconds can enter it: those who come before
## go first, one after the other.
func get_turn(comes_s: float, queue: PackedFloat32Array, space_s: float) -> float:
	var free_s: float = -INF
	for other_s: float in queue:
		if other_s > comes_s:
			break
		free_s = maxf(free_s, other_s) + space_s
	return maxf(comes_s, free_s)


## From the foot of a ladder to its upper edge.
func get_time_to_edge(link: Link, pace: float) -> float:
	return link.along[link.foot + 1] / pace


func _time_on(link: Link, paces: Vector4) -> float:
	var climb: float = link.along[link.climb_to] - link.along[link.climb_from]
	var pace: float = paces.w if link.kind == Kind.LADDER else paces.z if link.kind == Kind.STAIR else paces.y
	return climb / pace + (link.length - climb) / (paces.y if link.kind == Kind.RAMP else paces.x)


## When the rising water comes to the floors, for somebody who flees from it.
func _foresee_flood(hurries: bool) -> Flood:
	var flood: Flood = Flood.new()
	flood.comes_s.resize(levels.size())
	flood.comes_s.fill(INF)
	if not hurries or not WaterSystem.is_moving():
		return flood
	var state: WaterSystem.State = WaterSystem.get_state()
	flood.rise_m_s = (WaterSystem.level_of(state) - WaterSystem.get_height()) / WaterSystem.get_time_left()
	if flood.rise_m_s <= 0.0:
		return flood
	for level: int in levels.size():
		if not is_dry_in(level as Floor, state):
			flood.comes_s[level] = (levels[level].y - WaterSystem.get_height()) / flood.rise_m_s
	return flood


## From a place to every end of a link on its floor, in metres.
func _gate_distances(place: Footing) -> PackedFloat32Array:
	var level: Level = levels[place.level]
	var result: PackedFloat32Array = []
	for row: PackedFloat32Array in level.to_gate:
		var best: float = INF
		for index: int in place.corners.size():
			best = minf(best, place.distances[index] + row[place.corners[index]])
		result.append(best)
	return result


func _floor_distance(from: Footing, to: Footing) -> float:
	if not is_connected_place(from) or not is_connected_place(to):
		return INF
	var points: PackedVector2Array = find_walk(from, to)
	var result: float = 0.0
	var here: Vector2 = from.at
	for point: Vector2 in points:
		result += here.distance_to(point)
		here = point
	return result if not points.is_empty() else INF


func _gate_footing(end: int) -> Footing:
	var link: Link = links[end >> 1]
	var result: Footing = Footing.new()
	result.level = link.low if end & 1 == 0 else link.high
	var level: Level = levels[result.level]
	var corner: int = level.gate_corners[level.gates.find(end)]
	result.at = level.corners[corner]
	result.corners = [corner]
	result.distances = [0.0]
	return result


## Whether the ground between two points is free all the way.
func sees(level: Floor, from: Vector2, to: Vector2) -> bool:
	var map: PackedByteArray = levels[level].map
	var steps: int = maxi(ceili(from.distance_to(to) * CELLS_PER_M), 1)
	var x: float = (from.x + HALF_X_M) * CELLS_PER_M
	var z: float = (from.y + HALF_Z_M) * CELLS_PER_M
	var dx: float = (to.x - from.x) * CELLS_PER_M / steps
	var dz: float = (to.y - from.y) * CELLS_PER_M / steps
	for step: int in steps + 1:
		if map[int(z) * COLUMNS + int(x)] == TAKEN:
			return false
		x += dx
		z += dz
	return true


## The middle of the nearest square whose value is between 1 and "most", or NOWHERE. With a stride
## it looks only at every second or third square. If "is_good" is given, only squares count for
## which it returns true.
func _nearest_cell(level: Floor, at: Vector2, within: float, most: int, stride: int = 1,
		is_good: Callable = Callable()) -> Vector2:
	var best: Vector2 = NOWHERE
	var nearest: float = within * within
	var reach: int = ceili(within * CELLS_PER_M)
	var middle: Vector2 = ((at + Vector2(HALF_X_M, HALF_Z_M)) * CELLS_PER_M).floor()
	for z: int in range(-reach, reach + 1, stride):
		for x: int in range(-reach, reach + 1, stride):
			var place: Vector2 = (middle + Vector2(x + 0.5, z + 0.5)) / CELLS_PER_M - Vector2(HALF_X_M, HALF_Z_M)
			var distance: float = place.distance_squared_to(at)
			if distance >= nearest:
				continue
			var value: int = cell(level, place)
			if value != TAKEN and value <= most and not _has_solid_between(level, at, place) \
					and (not is_good.is_valid() or is_good.call(place)):
				best = place
				nearest = distance
	return best


## Whether a place or the straight way there is too near to one of the points. Whoever is near one
## of them already may go away from it.
func _is_near_any(from: Vector2, to: Vector2, points: PackedVector2Array, apart_m: float, passes_m: float) -> bool:
	for point: Vector2 in points:
		if point.distance_squared_to(to) < apart_m * apart_m:
			return true
		var nearest: Vector2 = Geometry2D.get_closest_point_to_segment(point, from, to)
		if nearest != from and point.distance_squared_to(nearest) < passes_m * passes_m:
			return true
	return false


func _has_solid_between(level: Floor, from: Vector2, to: Vector2) -> bool:
	for solid: Rect2 in levels[level].solids:
		if solid.has_point(from) or not solid.intersects(Rect2(from, to - from).abs().grow(0.001)):
			continue
		for step: int in range(1, 8):
			if solid.has_point(from.lerp(to, step / 8.0)):
				return true
	return false


# --- Building: the ground -----------------------------------------------------------------


func _open_bed(hall: Dictionary) -> void:
	var half: float = hall["canal_half_width"]
	_open(Floor.BED, Vector2(-half, -HALF_Z_M), Vector2(half, HALF_Z_M), _body_m)
	var bridge: Dictionary = HallLayout.section("end_bridge")
	var bridge_half: Vector2 = Vector2(half, float(bridge["width"]) * 0.5)
	# The planks of the bridge and of the jetties are too low to walk under.
	_close(Floor.BED, Vector2(0.0, bridge["z"]) - bridge_half, Vector2(0.0, bridge["z"]) + bridge_half)
	var ferry: Dictionary = HallLayout.section("ferry")
	for berth: Array in ferry["berths"]:
		var side: float = signf(berth[0])
		var z: float = berth[1]
		var jetty: float = float(ferry["jetty_width"]) * 0.5
		_close(Floor.BED, Vector2(side * float(ferry["jetty_end_x"]), z - jetty), Vector2(side * half, z + jetty))
		# In a drought the boat lies on the bed below one of its two berths.
		var boat: Vector2 = Vector2(ferry["boat_half_width"], float(ferry["boat_length"]) * 0.5)
		_close(Floor.BED, Vector2(berth[0], z) - boat, Vector2(berth[0], z) + boat)
	var wheel: Dictionary = HallLayout.section("water_wheel")
	var axle: Vector3 = HallLayout.vector(wheel["position"])
	var frame: Vector2 = GROUND.get(&"WHEEL_FRAME_X")
	_close(Floor.BED, Vector2(axle.x + frame.x, axle.z - float(wheel["radius"])), Vector2(axle.x + frame.y, axle.z + float(wheel["radius"])))
	var stairs: Dictionary = HallLayout.section("canal_stairs")
	for place: Array in stairs["places"]:
		var foot_z: float = _canal_stair_foot(stairs, place)
		_close(Floor.BED, Vector2(float(place[0]) * half, place[1]), Vector2(float(place[0]) * (half - float(stairs["width"])), foot_z))


func _open_quays(hall: Dictionary) -> void:
	var edge: float = hall["canal_half_width"]
	var half: float = float(hall["width"]) * 0.5
	for side: float in [-1.0, 1.0]:
		_open(Floor.QUAY, Vector2(side * edge, -HALF_Z_M), Vector2(side * half, HALF_Z_M), _body_m)
		for index: int in GROUND.get(&"PILASTERS") as int:
			var z: float = HALF_Z_M * ((index + 0.5) * 2.0 / float(GROUND.get(&"PILASTERS")) - 1.0)
			var reach: float = GROUND.get(&"PILASTER_HALF_M")
			_close(Floor.QUAY, Vector2(side * (half - float(GROUND.get(&"PILASTER_DEPTH_M"))), z - reach), Vector2(side * half, z + reach))
	var bridge: Dictionary = HallLayout.section("end_bridge")
	var room: float = float(bridge["width"]) * 0.5 - float(GROUND.get(&"BRIDGE_RAIL_M")) - _rail_m()
	# It joins the free ground of both quays, which ends before the edge.
	_open(Floor.QUAY, Vector2(-edge - _body_m, float(bridge["z"]) - room), Vector2(edge + _body_m, float(bridge["z"]) + room), 0.0, Vector2(0.0, _body_m))
	var ferry: Dictionary = HallLayout.section("ferry")
	for berth: Array in ferry["berths"]:
		var side: float = signf(berth[0])
		_open(Floor.QUAY, Vector2(side * float(ferry["jetty_end_x"]), float(berth[1]) - float(ferry["jetty_width"]) * 0.5),
				Vector2(side * (edge + _body_m * 2.0), float(berth[1]) + float(ferry["jetty_width"]) * 0.5), 0.0, Vector2(_body_m, _body_m))
	var ladders: Dictionary = HallLayout.section("quay_ladders")
	for place: Array in ladders["places"]:
		_close(Floor.QUAY, Vector2(float(place[0]) * float(ladders["edge_x"]), float(place[1]) - 0.3), Vector2(float(place[0]) * float(ladders["foot_x"]), float(place[1]) + 0.3))
	var long: Dictionary = HallLayout.section("long_ladders")
	for place: Array in long["places"]:
		var x: float = place[0]
		var z: float = place[1]
		var reach: Vector2 = Vector2(float(long["width"]) * 0.5, 0.03)
		if signf(z) == signf(bridge["z"]):
			# It stands before the end of the bridge. Whoever comes from the bridge passes it on
			# the side of the hall, and whoever goes there on the side of the end wall, where
			# the climbers stand. In both gaps there is room for one person only.
			_open(Floor.QUAY, Vector2(x - 0.4, z - 0.42), Vector2(x + 0.4, z - 0.32))
			levels[Floor.QUAY].one_way = [Vector4(x, z - 1.0, z, signf(x)), Vector4(x, z, HALF_Z_M, -signf(x))]
		_close(Floor.QUAY, Vector2(x, z) - reach, Vector2(x, z) + reach, LADDER_ROOM_M)
		if signf(z) == signf(bridge["z"]):
			# Between the corner of the ladder and the end of the rail.
			_open(Floor.QUAY, Vector2(x + 0.3, z - 0.32), Vector2(x + 0.6, z - 0.22))


func _open_tier(tier: int) -> void:
	var level: Floor = (Floor.TIER_1 + tier) as Floor
	var outer: float = TIER_OUTER_M
	if tier == 0:
		outer = minf(outer, absf(HallLayout.section("lamps")["under_tier_2"][0][0]) - LAMP_SPACE_M)
	for side: float in [-1.0, 1.0]:
		_open(level, Vector2(side * TIER_INNER_M, -TIER_END_M), Vector2(side * outer, TIER_END_M))
		for end: float in [-1.0, 1.0]:
			_open_beside_homes(level, tier, side, end * (float(GROUND.get(&"HOMES_END_Z")) + _body_m), end * TIER_END_M, outer)
	for z: float in _tiers["bridge_z"]:
		_open(level, Vector2(-TIER_INNER_M, z - BRIDGE_HALF_M), Vector2(TIER_INNER_M, z + BRIDGE_HALF_M))
	var middle: Vector2 = Vector2(_homes_end(tier, -1.0) + _body_m, _homes_end(tier, 1.0) - _body_m)
	_open(level, Vector2(-BESIDE_STAIR_M, middle.x), Vector2(-outer, middle.y))
	_solid_homes(level, tier)
	if tier == 1:
		var landing: Dictionary = HallLayout.section("landings")
		for end: float in [-1.0, 1.0]:
			_open(level, Vector2(float(landing["x"][0]) + _rail_m() * 2.0 + _body_m, end * TIER_END_M),
					Vector2(float(landing["x"][1]) - _rail_m() * 2.0 - _body_m, end * (float(landing["z"][1]) - _body_m)))
	if tier == 0:
		var from: Vector3 = GROUND.get(&"WINCH_FROM")
		var to: Vector3 = GROUND.get(&"WINCH_TO")
		for side: float in [-1.0, 1.0]:
			for end: float in [-1.0, 1.0]:
				_close(level, Vector2(side * from.x, end * from.z), Vector2(side * to.x, end * to.z))
		for lamp: Array in HallLayout.section("lamps")["under_tier_2"]:
			_close(level, Vector2(lamp[0], lamp[2]), Vector2(lamp[0], lamp[2]), LAMP_SPACE_M)


## The end of the deck beside the homes, as far as no stair takes it.
func _open_beside_homes(level: Floor, tier: int, side: float, from_z: float, to_z: float, outer: float) -> void:
	var reach: float = BESIDE_EDGE_M
	for stair: Dictionary in HallLayout.data()["stairs"]:
		var from_tier: int = int(stair["from_tier"]) - 1
		if (from_tier == tier or from_tier + 1 == tier) and signf(stair["x"]) == side and signf(stair["foot_z"]) == signf(to_z) \
				and absf(stair["foot_z"]) > 10.0:
			reach = BESIDE_STAIR_M
	_open(level, Vector2(side * outer, from_z), Vector2(side * reach, to_z))


func _solid_homes(level: Floor, tier: int) -> void:
	var front: float = _tiers["homes_x"][0]
	var back: float = _tiers["outer_x"]
	var end_z: float = GROUND.get(&"HOMES_END_Z")
	levels[level].solids.append(Rect2(front, -end_z, back - front, 2.0 * end_z))
	var low: float = _homes_end(tier, -1.0)
	var high: float = _homes_end(tier, 1.0)
	levels[level].solids.append(Rect2(-back, -end_z, back - front, low + end_z))
	levels[level].solids.append(Rect2(-back, high, back - front, end_z - high))


## Where the homes of the left side stop before the middle of the hall, as in hall_ground.gd.
func _homes_end(tier: int, end: float) -> float:
	var middle: float = GROUND.get(&"HOMES_MIDDLE_Z")
	var result: float = middle
	for stair: Dictionary in HallLayout.data()["stairs"]:
		var foot: float = float(stair["foot_z"]) * end
		if int(stair["from_tier"]) == tier + 1 and float(stair["x"]) < 0.0 and foot > 0.0 and foot < middle:
			result = maxf(result, foot + float(GROUND.get(&"HOMES_FROM_STAIR_M")))
	return result * end


func _rail_m() -> float:
	return float(GROUND.get(&"RAIL_THICKNESS_M")) * 0.5


## Opens the ground between two corners, less some room on all sides.
func _open(level: Floor, from: Vector2, to: Vector2, room: float = 0.0, rooms: Vector2 = Vector2.ZERO) -> void:
	var area: Rect2 = Rect2(from, to - from).abs()
	var margin: Vector2 = Vector2(room, room) + rooms
	area = area.grow_individual(-margin.x, -margin.y, -margin.x, -margin.y)
	var low: Vector2 = ((area.position + Vector2(HALF_X_M, HALF_Z_M)) * CELLS_PER_M - Vector2(0.01, 0.01)).ceil()
	var high: Vector2 = ((area.end + Vector2(HALF_X_M, HALF_Z_M)) * CELLS_PER_M + Vector2(0.01, 0.01)).floor()
	_fill(level, low, high, FREE)


## Takes the ground of a solid thing, with the room that a body needs around it.
func _close(level: Floor, from: Vector2, to: Vector2, room: float = _body_m) -> void:
	var solid: Rect2 = Rect2(from, to - from).abs()
	levels[level].solids.append(solid)
	var area: Rect2 = solid.grow(room)
	var low: Vector2 = ((area.position + Vector2(HALF_X_M, HALF_Z_M)) * CELLS_PER_M + Vector2(0.01, 0.01)).floor()
	var high: Vector2 = ((area.end + Vector2(HALF_X_M, HALF_Z_M)) * CELLS_PER_M - Vector2(0.01, 0.01)).ceil()
	_fill(level, low, high, TAKEN)


func _fill(level: Floor, low: Vector2, high: Vector2, value: int) -> void:
	for corner: Vector2 in [low, high, Vector2(low.x, high.y), Vector2(high.x, low.y)] as Array[Vector2]:
		levels[level].edges.append(Vector2i(corner))
	var map: PackedByteArray = levels[level].map
	for row: int in range(maxi(int(low.y), 0), mini(int(high.y), ROWS)):
		for index: int in range(row * COLUMNS + maxi(int(low.x), 0), row * COLUMNS + mini(int(high.x), COLUMNS)):
			map[index] = value
	levels[level].map = map


## Reads what stands in the hall and the rungs in the walls of the canal from its scene.
func _read_scene() -> void:
	var scene: SceneState = (load(HALL_SCENE) as PackedScene).get_state()
	for node: int in scene.get_node_count():
		var values: Dictionary[StringName, Variant] = {}
		for index: int in scene.get_node_property_count(node):
			values[scene.get_node_property_name(node, index)] = scene.get_node_property_value(node, index)
		var place: Transform3D = values.get(&"transform", Transform3D.IDENTITY)
		var script: Script = values.get(&"script") as Script
		if script == BLOCK:
			var size: Vector3 = values[&"size"]
			var box: AABB = place * AABB(-size * 0.5, size)
			for level: int in levels.size():
				var y: float = levels[level].y
				if box.position.y < y + HEAD_M and box.end.y > y + STEP_OVER_M:
					_close(level as Floor, Vector2(box.position.x, box.position.z), Vector2(box.end.x, box.end.z))
		elif script == RUNGS:
			_add_rungs(Kind.LADDER, Floor.BED, Floor.QUAY, place.origin, -place.basis.z, values[&"height"], values.get(&"lean", 0.0))


# --- Building: stairs and ladders ---------------------------------------------------------


func _add_links() -> void:
	var quay: Level = levels[Floor.QUAY]
	var ladders: Dictionary = HallLayout.section("quay_ladders")
	for place: Array in ladders["places"]:
		var side: float = place[0]
		var z: float = place[1]
		var rise: float = levels[Floor.TIER_1].y - quay.y
		var link: Link = _add_rungs(Kind.LADDER, Floor.QUAY, Floor.TIER_1, Vector3(side * float(ladders["foot_x"]), quay.y, z),
				Vector3(-side, 0.0, 0.0), rise, float(ladders["foot_x"]) - float(ladders["edge_x"]))
		var y: float = levels[Floor.TIER_1].y
		if absf(z) < 10.0:
			_lengthen(link, [Vector3(side * GATE_X_M, y, z)])
		elif _has_stair(Floor.TIER_1, side, signf(z)):
			# Past the foot of the stair to the middle tier, between it and the homes.
			var foot_z: float = _stair_foot_z(Floor.TIER_1, side, signf(z))
			_lengthen(link, [Vector3(side * 5.75, y, foot_z), Vector3(side * (GATE_X_M - 0.1), y, foot_z)])
	var long: Dictionary = HallLayout.section("long_ladders")
	for place: Array in long["places"]:
		_add_rungs(Kind.LADDER, Floor.QUAY, Floor.TIER_2, Vector3(place[0], quay.y, place[1]), Vector3(0.0, 0.0, -signf(place[1])),
				float(long["top_y"]) - quay.y, 0.0)
	for stair: Dictionary in HallLayout.data()["stairs"]:
		_add_stair(stair)
	var stairs: Dictionary = HallLayout.section("canal_stairs")
	for place: Array in stairs["places"]:
		_add_canal_stair(stairs, place)


func _has_stair(level: Floor, side: float, end: float) -> bool:
	return not is_inf(_stair_foot_z(level, side, end))


## Where somebody stands at the foot of the stair at an end of the hall, or INF.
func _stair_foot_z(level: Floor, side: float, end: float) -> float:
	for stair: Dictionary in HallLayout.data()["stairs"]:
		if int(stair["from_tier"]) - 1 + Floor.TIER_1 == level and signf(stair["x"]) == side \
				and signf(stair["foot_z"]) == end and absf(stair["foot_z"]) > 10.0:
			return float(stair["foot_z"]) - end * Rungs.STAND_OFF_M
	return INF


## The line of somebody on rungs, the same as that of the player: from the place before their foot
## up to the height of the edge, and over it to the place where one climbs out.
func _add_rungs(kind: Kind, low: Floor, high: Floor, foot: Vector3, toward: Vector3, height: float, lean: float) -> Link:
	var link: Link = Link.new()
	link.kind = kind
	link.low = low
	link.high = high
	var top: Vector3 = foot + Vector3.UP * height + toward * lean
	var off: Vector3 = toward * Rungs.STAND_OFF_M
	link.points = [foot - off, top - off, top + toward * Rungs.LANDING_M]
	link.climb_to = 2
	link.heading = atan2(-toward.x, -toward.z)
	links.append(link)
	_measure(link)
	return link


func _add_stair(stair: Dictionary) -> void:
	var low: Floor = (Floor.TIER_1 + int(stair["from_tier"]) - 1) as Floor
	var high: Floor = (low + 1) as Floor
	var foot_z: float = stair["foot_z"]
	var head_z: float = stair["head_z"]
	var x: float = stair["x"]
	var toward: float = signf(head_z - foot_z)
	# At the ends of the hall the rungs are steeper than the visible stair, see hall_ground.gd.
	var limit: float = float(_tiers["end_z"]) + float(GROUND.get(&"END_RAIL_M")) - _rail_m() \
			- float(GROUND.get(&"BODY_ROOM_M")) - Rungs.LANDING_M
	head_z = clampf(head_z, -limit, limit)
	var link: Link = _add_rungs(Kind.STAIR, low, high, Vector3(x, levels[low].y, foot_z), Vector3(0.0, 0.0, toward),
			levels[high].y - levels[low].y, absf(head_z - foot_z))
	var foot: Vector3 = link.points[0]
	link.points.insert(0, Vector3(signf(x) * GATE_X_M, foot.y, foot.z))
	link.climb_from = 1
	link.foot = 1
	link.climb_to = 3
	var y: float = levels[high].y
	if absf(foot_z) < 10.0:
		_lengthen(link, [Vector3(signf(x) * GATE_X_M, y, link.points[3].z)])
	else:
		_lengthen(link, [Vector3(signf(x) * HEAD_TURN.x, y, toward * HEAD_TURN.y), Vector3(signf(x) * HEAD_GATE.x, y, toward * HEAD_GATE.y)])


## Down along the wall of the canal, over the slope through the middles of the steps.
func _add_canal_stair(stairs: Dictionary, place: Array) -> void:
	var side: float = place[0]
	var down: float = place[2]
	var quay_y: float = levels[Floor.QUAY].y
	var bed_y: float = levels[Floor.BED].y
	var half: float = HallLayout.section("hall")["canal_half_width"]
	var rise: float = (quay_y - bed_y) / (float(stairs["steps"]) + 1.0)
	var x: float = side * (half - float(stairs["width"]) * 0.5)
	var top_z: float = float(place[1]) + down * float(stairs["landing"])
	var beside_z: float = float(place[1]) + down * float(stairs["landing"]) * 0.5
	var foot_z: float = _canal_stair_foot(stairs, place)
	var link: Link = Link.new()
	link.kind = Kind.RAMP
	link.low = Floor.BED
	link.high = Floor.QUAY
	link.points = [
		Vector3(x, bed_y, foot_z + down * (_body_m + 0.1)), Vector3(x, bed_y, foot_z), Vector3(x, quay_y - rise * 1.5, top_z),
		Vector3(x, quay_y - rise, beside_z), Vector3(side * (half + _body_m + 0.1), quay_y, beside_z),
	]
	links.append(link)
	_measure(link)


func _canal_stair_foot(stairs: Dictionary, place: Array) -> float:
	var length: float = (float(stairs["steps"]) - 0.5) * float(stairs["tread"])
	return float(place[1]) + float(place[2]) * (float(stairs["landing"]) + length)


## Adds points at the upper end.
func _lengthen(link: Link, points: Array[Vector3]) -> void:
	link.points.append_array(points)
	_measure(link)


func _measure(link: Link) -> void:
	link.along = [0.0]
	for index: int in range(1, link.points.size()):
		link.along.append(link.along[index - 1] + link.points[index].distance_to(link.points[index - 1]))
	link.length = link.along[-1]


## Marks the ground around the line of a link, where it lies on one of its two floors.
func _keep_clear(link: Link) -> void:
	for step: int in ceili(link.length / 0.3) + 1:
		var point: Vector3 = point_at_rest(link, step * 0.3)
		for level: Floor in [link.low, link.high] as Array[Floor]:
			if absf(point.y - levels[level].y) < 0.2:
				_keep_clear_around(level, Vector2(point.x, point.z), LINK_ROOM_M)


func _keep_clear_around(level: Floor, at: Vector2, room_m: float) -> void:
	var map: PackedByteArray = levels[level].map
	var room: float = room_m * CELLS_PER_M
	var middle: Vector2 = (at + Vector2(HALF_X_M, HALF_Z_M)) * CELLS_PER_M
	for row: int in range(maxi(floori(middle.y - room), 0), mini(ceili(middle.y + room), ROWS)):
		for column: int in range(maxi(floori(middle.x - room), 0), mini(ceili(middle.x + room), COLUMNS)):
			if map[row * COLUMNS + column] == FREE and middle.distance_squared_to(Vector2(column + 0.5, row + 0.5)) < room * room:
				map[row * COLUMNS + column] = KEEP_CLEAR
	levels[level].map = map


func point_at_rest(link: Link, at: float) -> Vector3:
	var index: int = 1
	while index < link.points.size() - 1 and at > link.along[index]:
		index += 1
	var from: float = link.along[index - 1]
	return link.points[index - 1].lerp(link.points[index], clampf((at - from) / (link.along[index] - from), 0.0, 1.0))


func _find_crossings() -> void:
	const STEP_M: float = 0.1
	for first: int in links.size():
		for second: int in links.size():
			if first == second or not _box_of(links[first]).intersects(_box_of(links[second])):
				continue
			var from: float = INF
			var to: float = -INF
			for step: int in ceili(links[first].length / STEP_M) + 1:
				var point: Vector3 = point_at_rest(links[first], step * STEP_M)
				for other: int in ceili(links[second].length / STEP_M) + 1:
					if point.distance_squared_to(point_at_rest(links[second], other * STEP_M)) < CROSSING_M * CROSSING_M:
						from = minf(from, step * STEP_M)
						to = maxf(to, step * STEP_M)
						break
			if to >= from:
				links[first].crossings.append(Vector3(from, to, second))


func _box_of(link: Link) -> AABB:
	var box: AABB = AABB(link.points[0], Vector3.ZERO)
	for point: Vector3 in link.points:
		box = box.expand(point)
	return box.grow(CROSSING_M * 0.5)


# --- Building: the graph of corners -------------------------------------------------------


## The corners of everything solid, with the room of a body. The shortest way between two places
## goes from corner to corner.
func _build_graph(number: Floor) -> void:
	var level: Level = levels[number]
	for index: int in links.size():
		for end: int in 2:
			if links[index].floor_at(end == 0) == number:
				level.gates.append(index * 2 + end)
				level.gate_corners.append(level.corners.size())
				level.corners.append(links[index].gate(end == 0))
	var seen: Dictionary[Vector2i, bool] = {}
	for corner: Vector2i in level.edges:
		for beside: Vector2i in [Vector2i(-1, -1), Vector2i(-1, 0), Vector2i(0, -1), Vector2i.ZERO] as Array[Vector2i]:
			var square: Vector2i = corner + beside
			if not seen.has(square):
				seen[square] = true
				if _is_corner(number, square):
					level.corners.append((Vector2(square) + Vector2(0.5, 0.5)) / CELLS_PER_M - Vector2(HALF_X_M, HALF_Z_M))
	var neighbours: Array[PackedInt32Array] = []
	for index: int in level.corners.size():
		neighbours.append(PackedInt32Array())
		level.graph.add_point(index, level.corners[index], NARROW_COUNTS if _is_narrow(number, level.corners[index]) else 1.0)
		for other: int in index:
			if sees(number, level.corners[index], level.corners[other]):
				if _is_right_way(number, level.corners[index], level.corners[other]):
					level.graph.connect_points(index, other, false)
				if _is_right_way(number, level.corners[other], level.corners[index]):
					level.graph.connect_points(other, index, false)
				neighbours[index].append(other)
				neighbours[other].append(index)
				level.lines.append(index)
				level.lines.append(other)
	for corner: int in level.gate_corners:
		level.to_gate.append(_distances_from(level.corners, neighbours, corner))


func _is_narrow(level: Floor, at: Vector2) -> bool:
	for along: Vector2 in [Vector2.RIGHT, Vector2.DOWN] as Array[Vector2]:
		var width: float = 0.0
		for side: float in [-1.0, 1.0]:
			var room: float = 0.1
			while room < NARROW_M and cell(level, at + along * side * room) != TAKEN:
				room += 0.1
			width += room
		if width < NARROW_M:
			return true
	return false


## A free square on whose diagonal the ground is taken while it is free beside both.
func _is_corner(level: Floor, middle: Vector2i) -> bool:
	if _value(level, middle) == TAKEN:
		return false
	for x: int in [-1, 1]:
		for z: int in [-1, 1]:
			if _value(level, middle + Vector2i(x, z)) == TAKEN and _value(level, middle + Vector2i(x, 0)) != TAKEN \
					and _value(level, middle + Vector2i(0, z)) != TAKEN:
				return true
	return false


func _value(level: Floor, square: Vector2i) -> int:
	if square.x < 0 or square.y < 0 or square.x >= COLUMNS or square.y >= ROWS:
		return TAKEN
	return levels[level].map[square.y * COLUMNS + square.x]


func _distances_from(corners: PackedVector2Array, neighbours: Array[PackedInt32Array], from: int) -> PackedFloat32Array:
	var result: PackedFloat32Array = []
	result.resize(corners.size())
	result.fill(INF)
	result[from] = 0.0
	var next: Dictionary[int, bool] = {from: true}
	while not next.is_empty():
		var here: int = -1
		for index: int in next:
			if here < 0 or result[index] < result[here]:
				here = index
		next.erase(here)
		for index: int in neighbours[here]:
			var distance: float = result[here] + corners[here].distance_to(corners[index])
			if distance < result[index]:
				result[index] = distance
				next[index] = true
	return result
