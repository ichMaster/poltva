extends GutTest
## The ground and the ways of the residents agree with the solid body of the hall and with its
## rungs, and in every state of the water they lead only over floors that are dry and open.

const ZONE: PackedScene = preload("res://level/zones/zone_3_hall.tscn")
const BALANCE: Balance = preload("res://data/balance.tres")
const STATES: Array[WaterSystem.State] = [WaterSystem.State.DROUGHT, WaterSystem.State.WORKING, WaterSystem.State.SURGE]
## Ground and moving ground.
const SOLID: int = 3
## The body of a person who squeezes past a corner. The free ground keeps the whole body_radius_m
## from walls; the ladders at the end bridge are passed sideways.
const BODY_M: float = 0.18
const HEIGHT_M: float = 1.7
## Every third square of the ground in both directions, which is a grid of 0.3 m. Near stairs,
## ladders and gaps it is every square.
const EVERY: int = 3
## The steps in which a way past other people is looked for.
const STRIDE_M: float = 0.1
const PACES: Vector4 = Vector4(1.0, 0.75, 0.75, 0.6)

var _zone: Zone
var _space: PhysicsDirectSpaceState3D
var _ways: CrowdWays


func before_all() -> void:
	_zone = ZONE.instantiate()
	add_child(_zone)
	await wait_physics_frames(2)
	_space = _zone.get_world_3d().direct_space_state
	_ways = CrowdWays.shared()


func after_all() -> void:
	_zone.free()


func after_each() -> void:
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	await wait_physics_frames(2)


# --- Helpers ------------------------------------------------------------------------------


func _at(level: CrowdWays.Floor, x: float, z: float) -> Vector3:
	return Vector3(x, _ways.levels[level].y, z)


## Some free places of a floor, always the same ones.
func _places_on(level: CrowdWays.Floor, state: WaterSystem.State, count: int) -> PackedVector3Array:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 7 + level
	var result: PackedVector3Array = []
	for attempt: int in 5000:
		var place: Vector3 = _at(level, random.randf_range(-8.8, 8.8), random.randf_range(-22.0, 22.0))
		if CrowdWays.is_free_place(place, state):
			result.append(place)
			if result.size() == count:
				break
	return result


func _find_way(from: Vector3, to: Vector3, hurries: bool = false) -> CrowdWays.Way:
	var queues: Array[PackedFloat32Array] = []
	var spaces: PackedFloat32Array = []
	for link: CrowdWays.Link in _ways.links:
		queues.append(PackedFloat32Array())
		spaces.append(1.0)
	return _ways.find_way(_ways.footing(from), CrowdWays.NO_LINK, Vector2.ZERO, _ways.footing(to), hurries, queues, spaces, PACES)


func _links_of(way: CrowdWays.Way) -> PackedInt32Array:
	var result: PackedInt32Array = []
	for link: int in way.links:
		if link != CrowdWays.NO_LINK:
			result.append(link >> 1)
	return result


## Whether the way starts on one floor, ends on the other, and is free all the way between.
func _is_whole(way: CrowdWays.Way, from: Vector3, to: Vector3) -> bool:
	var level: CrowdWays.Floor = _ways.floor_of(from)
	var here: Vector2 = Vector2(from.x, from.z)
	for index: int in way.points.size():
		if not _ways.sees(level, here, way.points[index]):
			return false
		here = way.points[index]
		if way.links[index] != CrowdWays.NO_LINK:
			var link: CrowdWays.Link = _ways.links[way.links[index] >> 1]
			var goes_up: bool = way.links[index] & 1 == 1
			if link.floor_at(goes_up) != level or not link.gate(goes_up).is_equal_approx(here):
				return false
			level = link.floor_at(not goes_up)
			here = link.gate(not goes_up)
	return level == _ways.floor_of(to) and here.distance_to(Vector2(to.x, to.z)) < 0.01


# --- The ground ---------------------------------------------------------------------------


func test_free_ground_has_a_floor_and_room_for_a_body() -> void:
	var capsule: CapsuleShape3D = CapsuleShape3D.new()
	capsule.radius = BODY_M
	capsule.height = HEIGHT_M - CrowdWays.STEP_OVER_M
	var body: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	body.shape = capsule
	body.collision_mask = SOLID
	for level: int in _ways.levels.size():
		var checked: int = 0
		var no_floor: PackedVector2Array = []
		var no_room: PackedVector2Array = []
		for row: int in CrowdWays.ROWS:
			for column: int in CrowdWays.COLUMNS:
				var at: Vector2 = Vector2((column + 0.5) / CrowdWays.CELLS_PER_M - CrowdWays.HALF_X_M, (row + 0.5) / CrowdWays.CELLS_PER_M - CrowdWays.HALF_Z_M)
				var value: int = _ways.levels[level].map[row * CrowdWays.COLUMNS + column]
				var is_on_grid: bool = row % EVERY == 0 and column % EVERY == 0
				if value == CrowdWays.TAKEN or value == CrowdWays.FREE and not is_on_grid:
					continue
				checked += 1
				var feet: Vector3 = _at(level as CrowdWays.Floor, at.x, at.y)
				var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(feet + Vector3.UP, feet + Vector3.DOWN, SOLID)
				var hit: Dictionary = _space.intersect_ray(ray)
				if hit.is_empty() or absf((hit["position"] as Vector3).y - feet.y) > 0.16:
					no_floor.append(at)
				body.transform.origin = feet + Vector3.UP * (CrowdWays.STEP_OVER_M + 0.02 + capsule.height * 0.5)
				if not _space.intersect_shape(body, 1).is_empty():
					no_room.append(at)
		gut.p("floor %d: %d places" % [level, checked])
		assert_gt(checked, 150, "places looked at on floor %d" % level)
		assert_eq(no_floor, PackedVector2Array(), "places without a floor on floor %d" % level)
		assert_eq(no_room, PackedVector2Array(), "places without room on floor %d" % level)


func test_people_can_go_from_every_floor_to_the_whole_of_every_other() -> void:
	WaterSystem.set_state_immediately(WaterSystem.State.DROUGHT)
	var places: PackedVector3Array = []
	for level: int in _ways.levels.size():
		var some: PackedVector3Array = _places_on(level as CrowdWays.Floor, WaterSystem.State.DROUGHT, 12)
		assert_eq(some.size(), 12, "free places on floor %d" % level)
		places.append_array(some)
	var broken: int = 0
	var none: int = 0
	for from: Vector3 in places:
		for to: Vector3 in places:
			var way: CrowdWays.Way = _find_way(from, to)
			if way == null:
				none += 1
			elif not _is_whole(way, from, to):
				broken += 1
	assert_eq(none, 0, "pairs of places without a way")
	assert_eq(broken, 0, "ways with a gap or through something")


# --- Stairs and ladders -------------------------------------------------------------------


func test_people_climb_where_the_rungs_of_the_hall_are() -> void:
	var rungs: Array[Rungs] = []
	rungs.assign(_zone.find_children("*", "Rungs", true, false))
	var climbs: int = 0
	for link: CrowdWays.Link in _ways.links:
		if link.kind == CrowdWays.Kind.RAMP:
			continue
		climbs += 1
		var foot: Vector3 = link.points[link.climb_from]
		var found: Rungs = null
		for candidate: Rungs in rungs:
			if candidate.climber_at(0.0).distance_to(foot) < 0.05:
				found = candidate
		assert_not_null(found, "rungs at the foot %s" % foot)
		if found == null:
			continue
		for share: float in [0.0, 0.25, 0.5, 0.75, 1.0]:
			var climber: Vector3 = foot.lerp(link.points[link.climb_from + 1], share)
			assert_lt(climber.distance_to(found.climber_at(found.height * share)), 0.05, "the line of the climb at %s" % climber)
		assert_lt(link.points[link.climb_to].distance_to(found.get_landing()), 0.05, "where one climbs out above %s" % foot)
		assert_almost_eq(Vector3.FORWARD.rotated(Vector3.UP, link.heading).dot(found.get_forward()), 1.0, 0.001, "faces the rungs at %s" % foot)
	assert_eq(climbs, 13, "ladders and steep stairs")


func test_the_stairs_to_the_bed_are_walked_on_their_steps() -> void:
	var ramps: int = 0
	for link: CrowdWays.Link in _ways.links:
		if link.kind != CrowdWays.Kind.RAMP:
			continue
		ramps += 1
		var worst: float = 0.0
		for step: int in ceili(link.length / 0.1) + 1:
			var feet: Vector3 = _ways.point_at_rest(link, step * 0.1)
			var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(feet + Vector3.UP * 0.8, feet + Vector3.DOWN, SOLID)
			var hit: Dictionary = _space.intersect_ray(ray)
			worst = maxf(worst, absf((hit["position"] as Vector3).y - feet.y) if not hit.is_empty() else INF)
		assert_lt(worst, 0.2, "between the feet and the steps, m")
	assert_eq(ramps, 2)


func test_the_line_of_a_ladder_reaches_the_lifted_tier() -> void:
	var body: Node3D = _zone.get_tree().get_first_node_in_group(LowestTier.BODY_GROUP) as Node3D
	assert_not_null(body)
	body.position.y = 0.3
	assert_almost_eq(_ways.height_of(CrowdWays.Floor.TIER_1), _ways.levels[CrowdWays.Floor.TIER_1].y + 0.3, 0.001)
	for link: CrowdWays.Link in _ways.links:
		for up: bool in [true, false]:
			var end: Vector3 = _ways.point_on(link, 0.0 if up else link.length)
			assert_almost_eq(end.y, _ways.height_of(link.floor_at(up)), 0.001, "both ends of a line lie on the floors")
		var before: Vector3 = _ways.point_on(link, 0.0)
		var steepest: float = 0.0
		for step: int in range(1, floori(link.length / 0.02)):
			var here: Vector3 = _ways.point_on(link, step * 0.02)
			steepest = maxf(steepest, here.distance_to(before))
			before = here
		assert_lt(steepest, 0.03, "no jump on the line, m for a step of 0.02 m")
	body.position.y = 0.0


# --- The water ----------------------------------------------------------------------------


func test_only_dry_floors_have_places() -> void:
	var dry: Dictionary[WaterSystem.State, Array] = {
		WaterSystem.State.DROUGHT: [CrowdWays.Floor.BED, CrowdWays.Floor.QUAY, CrowdWays.Floor.TIER_1, CrowdWays.Floor.TIER_2, CrowdWays.Floor.TIER_3],
		WaterSystem.State.WORKING: [CrowdWays.Floor.QUAY, CrowdWays.Floor.TIER_1, CrowdWays.Floor.TIER_2, CrowdWays.Floor.TIER_3],
		WaterSystem.State.SURGE: [CrowdWays.Floor.TIER_1, CrowdWays.Floor.TIER_2, CrowdWays.Floor.TIER_3],
	}
	for state: WaterSystem.State in STATES:
		for level: int in _ways.levels.size():
			var is_dry: bool = dry[state].has(level)
			assert_eq(_places_on(level as CrowdWays.Floor, state, 5).size(), 5 if is_dry else 0, "state %d, floor %d" % [state, level])


func test_nobody_goes_down_to_the_water_or_through_a_shut_lid() -> void:
	var open: Dictionary[WaterSystem.State, Array] = {
		# From and to: everything above the water in a drought and at the working level.
		WaterSystem.State.DROUGHT: [[4, 0], [0, 4], [3, 2], [2, 1], [1, 0]],
		WaterSystem.State.WORKING: [[4, 1], [1, 4], [3, 2], [2, 1]],
		WaterSystem.State.SURGE: [[4, 3], [3, 4], [2, 3], [2, 4]],
	}
	var shut: Dictionary[WaterSystem.State, Array] = {
		WaterSystem.State.DROUGHT: [],
		WaterSystem.State.WORKING: [[1, 0], [4, 0]],
		WaterSystem.State.SURGE: [[3, 2], [4, 2], [2, 1], [3, 1], [4, 0]],
	}
	for state: WaterSystem.State in STATES:
		WaterSystem.set_state_immediately(state)
		await wait_physics_frames(2)
		for pair: Array in open[state]:
			assert_true(_ways.can_come(pair[0], pair[1]), "state %d, from floor %d to %d" % [state, pair[0], pair[1]])
		for pair: Array in shut[state]:
			assert_false(_ways.can_come(pair[0], pair[1]), "state %d, not from floor %d to %d" % [state, pair[0], pair[1]])


func test_the_ladders_of_the_quay_are_left_when_the_tier_has_risen_too_far() -> void:
	var from: Vector3 = _at(CrowdWays.Floor.QUAY, 7.2, -17.5)
	var to: Vector3 = _at(CrowdWays.Floor.TIER_2, 1.95, 0.0)
	assert_true(CrowdWays.is_free_place(from, WaterSystem.State.WORKING))
	WaterSystem.request_state(WaterSystem.State.SURGE)
	var near_ladder: PackedInt32Array = _links_of(_find_way(from, to, true))
	assert_eq(_ways.links[near_ladder[0]].high, CrowdWays.Floor.TIER_1, "at first by the ladder close by")
	# The hall itself lifts its lowest tier.
	var body: Node3D = _zone.get_tree().get_first_node_in_group(LowestTier.BODY_GROUP) as Node3D
	var closes_s: float = _ways.get_time_to_close()
	assert_between(closes_s, 5.0, BALANCE.lowest_tier_lift_s, "seconds until it is out of reach")
	var past_s: float = 0.0
	while _ways.get_time_to_close() > 0.0 and past_s < 20.0:
		await get_tree().physics_frame
		past_s += 1.0 / Engine.physics_ticks_per_second
	assert_almost_eq(past_s, closes_s, 0.2, "the time was foretold")
	assert_almost_eq(body.position.y, CrowdWays.PULL_UP_M, 0.02, "the edge above the ladder then")
	var later: PackedInt32Array = _links_of(_find_way(from, to, true))
	assert_eq(_ways.links[later[0]].high, CrowdWays.Floor.TIER_2, "then by a long ladder")


# --- Places -------------------------------------------------------------------------------


func test_people_can_sit_a_little_beside_the_walkway_but_not_behind_a_wall() -> void:
	var state: WaterSystem.State = WaterSystem.State.WORKING
	for x: float in [3.75, -3.8, 3.9]:
		var seat: Vector3 = _at(CrowdWays.Floor.TIER_2, x, 5.0)
		assert_false(CrowdWays.is_free_place(seat, state), "nobody walks through %s" % seat)
		assert_true(CrowdWays.is_goal(seat, state), "but one can go and sit there")
	assert_false(CrowdWays.is_goal(_at(CrowdWays.Floor.TIER_2, 4.6, 5.0), state), "too far beside")
	assert_false(CrowdWays.is_goal(_at(CrowdWays.Floor.TIER_2, 6.0, 5.0), state), "inside a home")
	assert_false(CrowdWays.is_goal(_at(CrowdWays.Floor.TIER_2, 0.0, 5.0), state), "over the canal")
	assert_false(CrowdWays.is_goal(_at(CrowdWays.Floor.QUAY, 12.0, 5.0), state), "behind the wall")
	assert_false(CrowdWays.is_goal(Vector3(2.0, 4.1, 5.0), state), "between two floors")


func test_there_is_dry_room_for_everybody_not_all_at_one_stair() -> void:
	var shelters: PackedVector3Array = CrowdWays.get_shelters(WaterSystem.State.SURGE)
	assert_gt(shelters.size(), 60, "shelters")
	var nearest: float = INF
	var wet: int = 0
	for index: int in shelters.size():
		wet += 0 if CrowdWays.is_free_place(shelters[index], WaterSystem.State.SURGE) else 1
		for other: int in index:
			nearest = minf(nearest, shelters[index].distance_to(shelters[other]))
	assert_eq(wet, 0, "shelters that are not free or not dry")
	assert_gt(nearest, 0.79, "between two of them, m")
	# Whoever comes from below in a surge can only go to the upper tiers.
	var parts: Dictionary[Vector2i, int] = {}
	for shelter: Vector3 in shelters.slice(0, 30):
		assert_gt(shelter.y, _ways.levels[CrowdWays.Floor.TIER_2].y - 0.01, "the first thirty can be reached from below")
		var part: Vector2i = Vector2i(int(signf(shelter.x)), int(signf(shelter.z)))
		parts[part] = parts.get(part, 0) + 1
	assert_eq(parts.size(), 4, "both sides and both ends of the hall")
	for part: Vector2i in parts:
		assert_between(parts[part], 5, 10, "of thirty in the part %s" % part)


func test_a_way_goes_round_somebody_who_stands_in_a_narrow_place() -> void:
	# Between the match stall and the wall there is no room beside a customer.
	var from: CrowdWays.Footing = _ways.footing(_at(CrowdWays.Floor.QUAY, -8.15, -1.5))
	var to: CrowdWays.Footing = _ways.footing(_at(CrowdWays.Floor.QUAY, -7.9, 6.1))
	var customer: Vector2 = Vector2(-7.9, 2.6)
	var usual: PackedVector2Array = _ways.find_walk(from, to)
	assert_lt(_distance_to(customer, from.at, usual), 0.5, "the usual way leads through the customer")
	var round_them: PackedVector2Array = _ways.find_walk_round(from, to, [customer], 0.54)
	assert_false(round_them.is_empty(), "there is another way")
	assert_gt(_distance_to(customer, from.at, round_them), 0.53, "which keeps away")
	assert_eq(_ways.find_walk(from, to), usual, "for the others nothing has changed")


func _distance_to(person: Vector2, from: Vector2, points: PackedVector2Array) -> float:
	var nearest: float = INF
	for point: Vector2 in points:
		nearest = minf(nearest, Geometry2D.get_closest_point_to_segment(person, from, point).distance_to(person))
		from = point
	return nearest


## The squares of a floor that can be reached from a place while people stand on it.
func _reach(level: CrowdWays.Floor, from: Vector2, people: PackedVector2Array) -> Dictionary[Vector2i, bool]:
	var start: Vector2i = Vector2i((from / STRIDE_M).round())
	var reached: Dictionary[Vector2i, bool] = {start: true}
	var next: Array[Vector2i] = [start]
	while not next.is_empty():
		var here: Vector2i = next.pop_back()
		for side: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN] as Array[Vector2i]:
			var there: Vector2i = here + side
			var at: Vector2 = Vector2(there) * STRIDE_M
			if reached.has(there) or _ways.cell(level, at) == CrowdWays.TAKEN:
				continue
			var is_free: bool = true
			for person: Vector2 in people:
				is_free = is_free and at.distance_squared_to(person) >= ResidentWalker.BODY_SPACE_M * ResidentWalker.BODY_SPACE_M
			if is_free:
				reached[there] = true
				next.append(there)
	return reached


func test_those_who_wait_leave_the_way_free() -> void:
	for link: CrowdWays.Link in _ways.links:
		for up: bool in [true, false]:
			var title: String = "link %d %s" % [_ways.links.find(link), "up" if up else "down"]
			var level: CrowdWays.Floor = link.floor_at(up)
			var queue: PackedVector2Array = _ways.get_queue(link, up)
			assert_gt(queue.size(), 9, "places before %s" % title)
			for place: Vector2 in queue:
				assert_eq(_ways.cell(level, place), CrowdWays.FREE, "%s at %s" % [title, place])
			# Whoever comes off the link gets to every other one although all the places are taken.
			var usual: Dictionary[Vector2i, bool] = _reach(level, link.gate(up), [])
			var reached: Dictionary[Vector2i, bool] = _reach(level, link.gate(up), queue)
			for end: int in _ways.levels[level].gates:
				var gate: Vector2i = Vector2i((_ways.links[end >> 1].gate(end & 1 == 0) / STRIDE_M).round())
				if usual.has(gate):
					assert_true(reached.has(gate), "from %s to link %d past those who wait" % [title, end >> 1])


## Once she has told the truth the lowest tier is lost. Whoever is still below can come up in every
## state of the water, but nobody can go down any more. The silence shuts nothing. This is the last
## test of the file, because the tier does not come back in the hall that all of them share.
func test_after_the_truth_no_way_leads_below_the_middle_tier() -> void:
	for choice: StringName in [QuestState.SILENCE, QuestState.TRUTH]:
		QuestState.start_level(Transform3D.IDENTITY)
		QuestState.begin_stage(5)
		assert_true(QuestState.choose(choice))
		for state: WaterSystem.State in STATES:
			WaterSystem.set_state_immediately(state)
			await wait_physics_frames(2)
			var leads_down: bool = choice == QuestState.SILENCE and state != WaterSystem.State.SURGE
			for level: CrowdWays.Floor in [CrowdWays.Floor.QUAY, CrowdWays.Floor.TIER_1] as Array[CrowdWays.Floor]:
				var title: String = "after the %s, state %d, floor %d" % [choice, state, level]
				assert_true(_ways.can_come(level, CrowdWays.Floor.TIER_2), title + ": up")
				assert_eq(_ways.can_come(CrowdWays.Floor.TIER_3, level), leads_down, title + ": down")
			assert_true(_ways.can_come(CrowdWays.Floor.TIER_3, CrowdWays.Floor.TIER_2))
			assert_true(_ways.can_come(CrowdWays.Floor.TIER_2, CrowdWays.Floor.TIER_3))
	QuestState.start_level(Transform3D.IDENTITY)
