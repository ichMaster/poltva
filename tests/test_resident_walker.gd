extends GutTest
## The residents walk through the real hall: apart from each other, through nothing solid, one
## after the other on ladders, and out of the water in an alarm. The tests make the steps
## themselves instead of waiting for real time; the water and the lowest tier move with them.

const ZONE: PackedScene = preload("res://level/zones/zone_3_hall.tscn")
const BALANCE: Balance = preload("res://data/balance.tres")
const STEP_S: float = 1.0 / 60.0
const PEOPLE: int = 30
## Nobody comes nearer to somebody than this, with the rounding of positions.
const NEAREST_M: float = 0.499
## Ground and moving ground.
const SOLID: int = 3
## On the way out of the rising water people may wade to the waist, but nobody swims.
const DEEPEST_WADE_M: float = 1.0
## At most so many people are on the quays and on the bed when an alarm comes.
const PEOPLE_BELOW: int = 14

var _zone: Zone
var _tier: LowestTier
var _tier_body: Node3D
var _ways: CrowdWays
var _walkers: Array[ResidentWalker] = []
var _random: RandomNumberGenerator
var _nearest_m: float


func before_all() -> void:
	_zone = ZONE.instantiate()
	add_child(_zone)
	await wait_physics_frames(2)
	_tier = _zone.find_children("*", "LowestTier", true, false)[0] as LowestTier
	_tier_body = get_tree().get_first_node_in_group(LowestTier.BODY_GROUP) as Node3D
	_ways = CrowdWays.shared()


func after_all() -> void:
	_zone.free()


func before_each() -> void:
	WaterSystem.set_physics_process(false)
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	_walkers.clear()
	_nearest_m = INF
	_random = RandomNumberGenerator.new()
	_random.seed = 1893


func after_each() -> void:
	_walkers.clear()
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	WaterSystem.set_physics_process(true)


# --- Helpers ------------------------------------------------------------------------------


func _on(level: CrowdWays.Floor, x: float, z: float) -> Vector3:
	return Vector3(x, _ways.height_of(level), z)


func _add(place: Vector3, cruise_speed: float = 1.0) -> ResidentWalker:
	var walker: ResidentWalker = ResidentWalker.new()
	walker.place_at(place)
	walker.cruise_speed = cruise_speed
	_walkers.append(walker)
	return walker


func _step() -> void:
	WaterSystem.advance(STEP_S)
	if _tier.is_physics_processing():
		_tier._physics_process(STEP_S)
	for walker: ResidentWalker in _walkers:
		walker.advance(STEP_S, _walkers)


func _run(seconds: float) -> void:
	for step: int in roundi(seconds / STEP_S):
		_step()
		_note_nearest()


func _note_nearest() -> void:
	for index: int in _walkers.size():
		for other: int in index:
			_nearest_m = minf(_nearest_m, _walkers[index].position.distance_to(_walkers[other].position))


## Runs until everybody has arrived. Gives the seconds, or INF if it takes longer than allowed.
func _run_until_arrived(most_s: float) -> float:
	for step: int in roundi(most_s / STEP_S):
		_step()
		_note_nearest()
		if _walkers.all(func(walker: ResidentWalker) -> bool: return walker.has_arrived()):
			return (step + 1) * STEP_S
	return INF


## A free place of one of these floors, away from everybody and from their goals.
func _free_place(floors: Array[CrowdWays.Floor], taken: PackedVector3Array) -> Vector3:
	while true:
		var level: CrowdWays.Floor = floors[_random.randi() % floors.size()]
		var place: Vector3 = _on(level, _random.randf_range(-8.8, 8.8), _random.randf_range(-22.0, 22.0))
		var is_free: bool = CrowdWays.is_free_place(place, WaterSystem.get_state())
		for other: Vector3 in taken:
			is_free = is_free and other.distance_to(place) > 0.8
		if is_free:
			return place
	return Vector3.INF


## Sends thirty people from place to place. Checks at every moment that they keep apart, and
## now and then that their bodies are in nothing solid.
func _let_people_live(state: WaterSystem.State, floors: Array[CrowdWays.Floor], seconds: float) -> void:
	WaterSystem.set_state_immediately(state)
	await wait_physics_frames(2)
	var goals: PackedVector3Array = []
	for index: int in PEOPLE:
		goals.append(_free_place(floors, goals))
		_add(goals[index], _random.randf_range(BALANCE.resident_slowest_m_s, BALANCE.resident_fastest_m_s))
	var capsule: CapsuleShape3D = CapsuleShape3D.new()
	capsule.radius = 0.18
	capsule.height = 1.5
	var body: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	body.shape = capsule
	body.collision_mask = SOLID
	var space: PhysicsDirectSpaceState3D = _zone.get_world_3d().direct_space_state
	var rests_s: PackedFloat32Array = []
	var walks_s: PackedFloat32Array = []
	var stands_s: PackedFloat32Array = []
	for index: int in PEOPLE:
		rests_s.append(_random.randf_range(0.0, 10.0))
		walks_s.append(0.0)
		stands_s.append(0.0)
	var trips: int = 0
	var refused: int = 0
	var longest_stand_s: float = 0.0
	var longest_walk_s: float = 0.0
	var inside: PackedVector3Array = []
	var fastest_jump: float = 0.0
	var spent_usec: int = 0
	for step: int in roundi(seconds / STEP_S):
		var before: PackedVector3Array = []
		for walker: ResidentWalker in _walkers:
			before.append(walker.position)
		var from: int = Time.get_ticks_usec()
		_step()
		spent_usec += Time.get_ticks_usec() - from
		_note_nearest()
		for index: int in PEOPLE:
			var walker: ResidentWalker = _walkers[index]
			fastest_jump = maxf(fastest_jump, walker.position.distance_to(before[index]) / STEP_S)
			if walker.has_arrived():
				rests_s[index] -= STEP_S
				if rests_s[index] <= 0.0:
					goals[index] = _free_place(floors, goals)
					rests_s[index] = _random.randf_range(2.0, 20.0)
					walks_s[index] = 0.0
					stands_s[index] = 0.0
					if walker.go_to(goals[index]):
						trips += 1
					else:
						refused += 1
				continue
			walks_s[index] += STEP_S
			stands_s[index] = stands_s[index] + STEP_S if walker.speed < 0.05 else 0.0
			longest_walk_s = maxf(longest_walk_s, walks_s[index])
			longest_stand_s = maxf(longest_stand_s, stands_s[index])
			if (step + index) % 12 == 0 and walker.motion == ResidentWalker.Motion.WALKING:
				body.transform.origin = walker.position + Vector3.UP * (CrowdWays.STEP_OVER_M + 0.12 + capsule.height * 0.5)
				if not space.intersect_shape(body, 1).is_empty():
					inside.append(walker.position)
	gut.p("%d trips, nearest %.3f m, longest stand %.0f s, longest trip %.0f s, %d us for a step of all" % [
			trips, _nearest_m, longest_stand_s, longest_walk_s, spent_usec / roundi(seconds / STEP_S)])
	assert_gt(trips, 60, "trips begun")
	assert_eq(refused, 0, "places without a way")
	assert_gt(_nearest_m, NEAREST_M, "the smallest distance between two people, m")
	assert_eq(inside, PackedVector3Array(), "steps in something solid")
	assert_lt(fastest_jump, 2.0, "nobody jumps, m/s")
	assert_lt(longest_stand_s, 90.0, "nobody waits for good, s")
	assert_lt(longest_walk_s, 300.0, "everybody arrives, s")


# --- Thirty people ------------------------------------------------------------------------


func test_thirty_walk_through_the_dry_hall() -> void:
	await _let_people_live(WaterSystem.State.DROUGHT, [CrowdWays.Floor.BED, CrowdWays.Floor.QUAY, CrowdWays.Floor.TIER_1, CrowdWays.Floor.TIER_2, CrowdWays.Floor.TIER_3], 240.0)


func test_thirty_walk_at_the_working_level() -> void:
	await _let_people_live(WaterSystem.State.WORKING, [CrowdWays.Floor.QUAY, CrowdWays.Floor.TIER_1, CrowdWays.Floor.TIER_2, CrowdWays.Floor.TIER_3], 240.0)


func test_thirty_walk_on_the_upper_tiers_in_a_surge() -> void:
	await _let_people_live(WaterSystem.State.SURGE, [CrowdWays.Floor.TIER_2, CrowdWays.Floor.TIER_3], 240.0)


# --- One person ---------------------------------------------------------------------------


func test_a_person_walks_at_the_own_pace_and_arrives_exactly() -> void:
	for pace: float in [BALANCE.resident_slowest_m_s, BALANCE.resident_fastest_m_s]:
		_walkers.clear()
		var goal: Vector3 = _on(CrowdWays.Floor.TIER_2, 2.0, 12.0)
		var walker: ResidentWalker = _add(_on(CrowdWays.Floor.TIER_2, 2.0, -12.0), pace)
		assert_true(walker.go_to(goal))
		assert_false(walker.has_arrived())
		var way: float = walker.get_way_left_m()
		assert_between(way, 24.0, 24.5, "the way that is left")
		# The person has to turn round first.
		_run(3.0)
		var left: float = walker.get_way_left_m()
		_run(5.0)
		assert_almost_eq(walker.speed, pace, 0.02, "the pace")
		assert_eq(walker.motion, ResidentWalker.Motion.WALKING)
		assert_almost_eq(left - walker.get_way_left_m(), pace * 5.0, 0.2, "the way becomes shorter")
		var took_s: float = 8.0 + _run_until_arrived(60.0)
		assert_between(took_s, way / pace, way / pace + 4.0, "seconds for the way")
		assert_lt(walker.position.distance_to(goal), 0.01, "stands at the place")
		assert_eq(walker.motion, ResidentWalker.Motion.STANDING)
		assert_eq(walker.get_way_left_m(), 0.0)


func test_a_person_who_hurries_is_quicker() -> void:
	var walker: ResidentWalker = _add(_on(CrowdWays.Floor.TIER_2, 2.0, -12.0), 0.7)
	walker.go_to(_on(CrowdWays.Floor.TIER_2, 2.0, 12.0), true)
	_run(4.0)
	assert_almost_eq(walker.speed, BALANCE.resident_hurry_m_s, 0.02)


func test_people_turn_on_the_spot() -> void:
	var walker: ResidentWalker = _add(_on(CrowdWays.Floor.TIER_2, 2.0, 0.0))
	var place: Vector3 = walker.position
	var fastest: float = 0.0
	for step: int in 180:
		walker.face(Vector3.RIGHT, STEP_S)
		walker.advance(STEP_S, _walkers)
		fastest = maxf(fastest, absf(walker.turn_speed))
	assert_lt(absf(angle_difference(walker.heading, -PI * 0.5)), 0.03, "looks along +x")
	assert_between(fastest, 0.5, 3.1, "turns without a jump, rad/s")
	_run(0.1)
	assert_eq(walker.turn_speed, 0.0, "and then stands still")
	assert_eq(walker.position, place)


func test_a_person_sets_out_from_the_edge_of_the_free_ground() -> void:
	# The doorstep of a home is on this edge. Beside it one sees nothing of the way.
	var door: Vector3 = _on(CrowdWays.Floor.TIER_3, -3.5, 2.69)
	var walker: ResidentWalker = _add(_on(CrowdWays.Floor.TIER_3, -2.5, 4.0))
	walker.go_to(_on(CrowdWays.Floor.TIER_3, -3.75, 2.9))
	assert_lt(_run_until_arrived(20.0), INF)
	walker.place_at(door, -PI * 0.5)
	assert_true(walker.go_to(_on(CrowdWays.Floor.TIER_3, -3.75, -5.34)))
	assert_between(walker.get_way_left_m(), 8.0, 9.0)
	assert_lt(_run_until_arrived(20.0), 16.0, "seconds to a bench 8 m away")


func test_no_way_means_no_step() -> void:
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	await wait_physics_frames(2)
	var walker: ResidentWalker = _add(_on(CrowdWays.Floor.TIER_2, 2.0, 0.0))
	var place: Vector3 = walker.position
	for goal: Vector3 in [
		_on(CrowdWays.Floor.QUAY, 6.0, 0.0), _on(CrowdWays.Floor.BED, 0.0, 0.0), _on(CrowdWays.Floor.TIER_1, 2.0, 4.0),
		Vector3(2.0, 4.1, 0.0), Vector3(40.0, 0.3, 0.0),
	] as Array[Vector3]:
		assert_false(walker.go_to(goal), "to %s" % goal)
		_run(0.5)
		assert_eq(walker.position, place)
		assert_eq(walker.get_way_left_m(), 0.0)
	assert_true(walker.go_to(_on(CrowdWays.Floor.TIER_3, 2.0, 0.0)), "but there is a way up")


func test_a_seat_beside_the_walkway_is_taken_and_left_by_a_straight_step() -> void:
	var seat: Vector3 = _on(CrowdWays.Floor.TIER_2, 3.85, 5.0)
	var walker: ResidentWalker = _add(_on(CrowdWays.Floor.TIER_2, 2.0, 0.0))
	assert_true(walker.go_to(seat))
	assert_lt(_run_until_arrived(20.0), INF)
	assert_lt(walker.position.distance_to(seat), 0.01, "feet at the seat")
	assert_true(walker.go_to(_on(CrowdWays.Floor.TIER_2, 2.0, 10.0)))
	var farthest_z: float = 0.0
	while walker.position.x > 3.5:
		_run(STEP_S)
		farthest_z = maxf(farthest_z, absf(walker.position.z - seat.z))
	assert_lt(farthest_z, 0.15, "steps straight out before walking on, m along the porch")
	assert_lt(_run_until_arrived(20.0), INF)


func test_the_position_has_the_lift_of_the_lowest_tier() -> void:
	var stands: ResidentWalker = _add(_on(CrowdWays.Floor.TIER_1, 1.95, 4.0))
	var walks: ResidentWalker = _add(_on(CrowdWays.Floor.TIER_1, -1.95, -12.0))
	assert_true(walks.go_to(_on(CrowdWays.Floor.TIER_1, -1.95, 15.0)))
	WaterSystem.request_state(WaterSystem.State.SURGE)
	var deck_y: float = _ways.levels[CrowdWays.Floor.TIER_1].y
	var worst: float = 0.0
	for step: int in roundi(20.0 / STEP_S):
		_step()
		for walker: ResidentWalker in _walkers:
			worst = maxf(worst, absf(walker.position.y - deck_y - _tier_body.position.y))
	assert_almost_eq(_tier_body.position.y, BALANCE.lowest_tier_lift_m, 0.001, "the tier has risen")
	assert_lt(worst, 0.001, "between the feet and the deck, m")


func test_somebody_who_stops_on_the_way_stands_out_of_the_way() -> void:
	# On a gallery at once.
	var walker: ResidentWalker = _add(_on(CrowdWays.Floor.TIER_2, 2.0, -8.0))
	walker.go_to(_on(CrowdWays.Floor.TIER_2, 2.0, 8.0))
	_run(3.0)
	var place: Vector3 = walker.position
	walker.stop()
	_run(1.0)
	assert_eq(walker.position, place)
	assert_false(walker.has_arrived(), "not where it was sent")
	# On a stair and on ladders at the next floor.
	for from: Vector3 in [_on(CrowdWays.Floor.TIER_1, 3.0, 17.0), _on(CrowdWays.Floor.QUAY, -3.6, -20.0)] as Array[Vector3]:
		walker.place_at(from)
		walker.go_to(_on(CrowdWays.Floor.TIER_2, 1.95, from.z * 0.8))
		var steps: int = 0
		while walker.position.y < from.y + 1.2 and steps < 3600:
			_step()
			steps += 1
		assert_eq(walker.motion, ResidentWalker.Motion.CLIMBING, "on the way up from %s" % from)
		walker.stop()
		_run(15.0)
		assert_eq(walker.motion, ResidentWalker.Motion.STANDING)
		assert_true(CrowdWays.is_free_place(walker.position, WaterSystem.State.WORKING), "stands in nobody's way at %s" % walker.position)


func test_people_turn_round_on_a_ladder_when_the_goal_changes() -> void:
	var from: Vector3 = _on(CrowdWays.Floor.QUAY, -3.6, -20.0)
	var walker: ResidentWalker = _add(from)
	walker.go_to(_on(CrowdWays.Floor.TIER_2, -1.95, -16.0))
	while walker.position.y < from.y + 1.2:
		_step()
	assert_true(walker.go_to(from))
	var highest: float = walker.position.y
	var steps: int = 0
	while not walker.has_arrived() and steps < 3600:
		_step()
		highest = maxf(highest, walker.position.y)
		steps += 1
	assert_true(walker.has_arrived(), "is back at the foot")
	assert_lt(highest, from.y + 1.6, "and did not climb to the top first")


# --- Ladders and stairs -------------------------------------------------------------------


func test_people_climb_before_the_rungs_and_face_them_up_and_down() -> void:
	var ladder: Rungs = null
	for rungs: Rungs in _zone.find_children("*", "Rungs", true, false):
		if rungs.climber_at(0.0).distance_to(Vector3(-3.4, 0.3, -21.54)) < 0.05:
			ladder = rungs
	assert_not_null(ladder, "the long ladder")
	var walker: ResidentWalker = _add(_on(CrowdWays.Floor.QUAY, -3.6, -20.0))
	for goal: Vector3 in [_on(CrowdWays.Floor.TIER_2, -1.95, -16.0), _on(CrowdWays.Floor.QUAY, -5.0, -18.0)] as Array[Vector3]:
		walker.go_to(goal)
		var climbs_s: float = 0.0
		var off_line: float = 0.0
		var off_course: float = 0.0
		for step: int in roundi(60.0 / STEP_S):
			_step()
			var up: float = walker.position.y - _ways.levels[CrowdWays.Floor.QUAY].y
			if up > 0.5 and up < ladder.height - 0.1:
				assert_eq(walker.motion, ResidentWalker.Motion.CLIMBING) if walker.motion != ResidentWalker.Motion.CLIMBING else null
				climbs_s += STEP_S
				off_line = maxf(off_line, walker.position.distance_to(ladder.climber_at(up)))
				off_course = maxf(off_course, absf(angle_difference(walker.heading, atan2(-ladder.get_forward().x, -ladder.get_forward().z))))
			if walker.has_arrived():
				break
		assert_true(walker.has_arrived(), "to %s" % goal)
		assert_lt(off_line, 0.03, "beside the line of a climber, m")
		assert_lt(off_course, 0.1, "turned away from the rungs, rad")
		assert_almost_eq((ladder.height - 0.6) / climbs_s, BALANCE.resident_climb_m_s, 0.03, "the pace on a ladder, m/s")


## Two people who want to go to where the other one is, on ways that have room for one.
func test_two_who_meet_pass_each_other() -> void:
	var pairs: Dictionary[String, Array] = {
		"a stair": [_on(CrowdWays.Floor.TIER_2, 2.6, 17.0), _on(CrowdWays.Floor.TIER_1, 2.6, 17.0)],
		"a quay ladder": [_on(CrowdWays.Floor.QUAY, 6.5, -17.5), _on(CrowdWays.Floor.TIER_1, 5.4, -20.2)],
		"a long ladder": [_on(CrowdWays.Floor.QUAY, -3.6, -19.5), _on(CrowdWays.Floor.TIER_2, -2.6, -17.0)],
		"a bridge": [_on(CrowdWays.Floor.TIER_3, -2.0, -9.0), _on(CrowdWays.Floor.TIER_3, 2.0, -9.0)],
		"the end bridge": [_on(CrowdWays.Floor.QUAY, -5.0, 21.4), _on(CrowdWays.Floor.QUAY, 5.0, 21.4)],
		"a gallery": [_on(CrowdWays.Floor.TIER_3, 2.6, -8.0), _on(CrowdWays.Floor.TIER_3, 2.6, 8.0)],
	}
	for title: String in pairs:
		_walkers.clear()
		_nearest_m = INF
		var one: ResidentWalker = _add(pairs[title][0], 1.0)
		var other: ResidentWalker = _add(pairs[title][1], 1.2)
		assert_true(one.go_to(pairs[title][1]), title)
		assert_true(other.go_to(pairs[title][0]), title)
		var took_s: float = _run_until_arrived(90.0)
		assert_lt(took_s, 60.0, "seconds until both have passed on %s" % title)
		assert_gt(_nearest_m, NEAREST_M, "between the two on %s, m" % title)


func test_a_ladder_takes_one_person_at_a_time_both_ways() -> void:
	# People look around at different moments, so the order in which they come is never the same.
	for run: int in 4:
		_walkers.clear()
		ResidentWalker.new()
		for index: int in 4:
			_add(_on(CrowdWays.Floor.QUAY, -4.0 - index * 0.8, -19.0)).go_to(_on(CrowdWays.Floor.TIER_2, -1.95, -16.0 + index))
			_add(_on(CrowdWays.Floor.TIER_2, -2.8, -18.5 + index)).go_to(_on(CrowdWays.Floor.QUAY, -5.0, -17.0 + index))
		var most: int = 0
		var ups: Dictionary[bool, bool] = {}
		var steps: int = 0
		while steps * STEP_S < 180.0 and not _walkers.all(func(walker: ResidentWalker) -> bool: return walker.has_arrived()):
			_step()
			_note_nearest()
			steps += 1
			var climbers: int = 0
			for walker: ResidentWalker in _walkers:
				if walker.motion == ResidentWalker.Motion.CLIMBING and absf(walker.position.x + 3.4) < 0.4 and walker.position.y > 0.4 and walker.position.y < 5.5:
					climbers += 1
					ups[walker._goes_up] = true
			most = maxi(most, climbers)
		assert_eq(most, 1, "people on the ladder at a time")
		assert_eq(ups.size(), 2, "people go both ways")
		assert_lt(steps * STEP_S, 150.0, "seconds until all eight have climbed")
	assert_gt(_nearest_m, NEAREST_M)


# --- Others in the way --------------------------------------------------------------------


func test_people_pass_somebody_who_stands_on_the_walkway() -> void:
	for x: float in [2.0, 2.4, 2.8]:
		_walkers.clear()
		_nearest_m = INF
		_add(_on(CrowdWays.Floor.TIER_2, x, 3.0))
		var walker: ResidentWalker = _add(_on(CrowdWays.Floor.TIER_2, 2.0, -3.0))
		walker.go_to(_on(CrowdWays.Floor.TIER_2, 2.0, 9.0))
		var usual_s: float = walker.get_way_left_m() / walker.cruise_speed
		_run_until_arrived(60.0)
		assert_true(walker.has_arrived(), "past somebody at x %.1f" % x)
		assert_lt(_walkers[1].position.distance_to(_on(CrowdWays.Floor.TIER_2, 2.0, 9.0)), 0.01)
		assert_between(_nearest_m, NEAREST_M, 1.6, "passes beside, m")
		assert_gt(usual_s, 11.0)


func test_somebody_who_stops_before_a_closed_passage_stands_still() -> void:
	# The steps aside after stop() lead to no goal, so no other way is looked for.
	_add(_on(CrowdWays.Floor.QUAY, -7.9, 2.6))
	for stops_after_s: float in [1.5, 2.5, 3.0, 3.5]:
		var walker: ResidentWalker = _add(_on(CrowdWays.Floor.QUAY, -8.15, -1.5), 1.2)
		walker.go_to(_on(CrowdWays.Floor.QUAY, -7.9, 6.1))
		_run(stops_after_s)
		walker.stop()
		for step: int in 240:
			_step()
			walker.get_way_left_m()
		assert_eq(walker.motion, ResidentWalker.Motion.STANDING, "stopped after %.1f s" % stops_after_s)
		assert_false(walker.has_arrived())
		_walkers.erase(walker)
	# On a bridge somebody would close the way, so the steps aside lead off it.
	var crosses: ResidentWalker = _add(_on(CrowdWays.Floor.TIER_3, -2.6, -4.0))
	crosses.go_to(_on(CrowdWays.Floor.TIER_3, 2.6, -4.0))
	while crosses.position.x < -0.2:
		_step()
	crosses.stop()
	_run(8.0)
	assert_eq(crosses.motion, ResidentWalker.Motion.STANDING)
	assert_true(CrowdWays.is_free_place(crosses.position, WaterSystem.State.WORKING), "stands at %s" % crosses.position)


## They stop on the last half metre of a stair, for the bell or a weapon, and somebody stands at the
## place aside, where the ground is no longer kept clear, or close to it: perhaps the person who came off the same stair before. There is no
## goal then for which another way could be found, and nobody walks round and round that person.
func test_somebody_who_stops_on_a_stair_with_a_taken_exit_soon_stands_beside_it() -> void:
	var stops: int = 0
	var longest_s: float = 0.0
	for link: CrowdWays.Link in _ways.links:
		if link.kind != CrowdWays.Kind.STAIR:
			continue
		for goes_up: bool in [true, false]:
			var gate: Vector2 = link.gate(not goes_up)
			var level: CrowdWays.Floor = link.floor_at(not goes_up)
			var aside: Vector2 = _ways.get_place_aside(level, gate)
			var toward: Vector2 = (aside - gate).normalized()
			for off_m: float in [0.7, 0.85, 1.0]:
				for beside_m: float in [0.0, 0.3, -0.3]:
					var title: String = "%s up %s, taken %.2f m off and %.1f beside" % [gate, goes_up, off_m, beside_m]
					var taken: Vector2 = gate + toward * off_m + toward.orthogonal() * beside_m
					var from: Vector2 = link.gate(goes_up)
					_walkers.clear()
					_add(_on(level, taken.x, taken.y))
					var walker: ResidentWalker = _add(_on(link.floor_at(goes_up), from.x, from.y))
					walker.go_to(_on(level, aside.x, aside.y))
					var steps: int = 0
					while steps < 1200 and (walker._link == -1 or (link.length - walker._along if goes_up else walker._along) > 0.5):
						_step()
						steps += 1
					assert_lt(steps, 1200, "comes to the end of the stair at %s" % title)
					walker.stop()
					steps = 0
					while steps * STEP_S < 20.0 and walker.get_way_left_m() > 0.0:
						_step()
						_note_nearest()
						steps += 1
					stops += 1
					longest_s = maxf(longest_s, steps * STEP_S)
					_run(1.0)
					assert_eq(walker.motion, ResidentWalker.Motion.STANDING, title)
					assert_true(CrowdWays.is_free_place(walker.position, WaterSystem.State.WORKING), "in nobody's way at %s" % title)
	gut.p("%d stops, the longest took %.1f s" % [stops, longest_s])
	assert_gt(stops, 50)
	assert_lt(longest_s, 4.0, "seconds until they stand")
	assert_gt(_nearest_m, NEAREST_M)


## The steps aside from the middle of a bridge are longer, and here others close it on both sides.
## There is no goal to which another way could lead.
func test_somebody_who_stops_on_a_closed_bridge_looks_for_no_other_way() -> void:
	var bridge_z: float = HallLayout.section("tiers")["bridge_z"][0]
	var walker: ResidentWalker = _add(_on(CrowdWays.Floor.TIER_3, -2.6, bridge_z))
	walker.go_to(_on(CrowdWays.Floor.TIER_3, 2.6, bridge_z))
	while walker.position.x < -0.2:
		_step()
	for side: float in [1.0, -1.0]:
		for beside_m: float in [-0.3, 0.3]:
			_add(_on(CrowdWays.Floor.TIER_3, 1.1 * side, bridge_z + beside_m))
	walker.stop()
	_run(3.0)
	for step: int in 60:
		_step()
		walker.get_way_left_m()
	assert_lt(absf(walker.position.x), 0.7, "is still between them")
	assert_gt(_nearest_m, NEAREST_M)


func test_people_go_round_a_stall_when_a_customer_closes_the_narrow_side() -> void:
	_add(_on(CrowdWays.Floor.QUAY, -7.9, 2.6))
	var walker: ResidentWalker = _add(_on(CrowdWays.Floor.QUAY, -8.15, -1.5))
	walker.go_to(_on(CrowdWays.Floor.QUAY, -7.9, 6.1))
	assert_lt(_run_until_arrived(60.0), 25.0, "seconds to a place 8 m away")
	assert_gt(_nearest_m, NEAREST_M)


# --- The alarm ----------------------------------------------------------------------------


## People on both quays, and in a drought every third one on the bed, flee from the rising water.
## Gives how deep the deepest one stood in it, and after how many seconds the last one left it.
func _flee(state: WaterSystem.State, count: int, run: int) -> Vector2:
	WaterSystem.set_state_immediately(state)
	_walkers.clear()
	_random.seed = run
	var places: PackedVector3Array = []
	for index: int in count:
		var is_on_bed: bool = state == WaterSystem.State.DROUGHT and index % 3 == 0
		places.append(_free_place([CrowdWays.Floor.BED if is_on_bed else CrowdWays.Floor.QUAY], places))
		_add(places[index], _random.randf_range(BALANCE.resident_slowest_m_s, BALANCE.resident_fastest_m_s))
	WaterSystem.request_state(WaterSystem.State.SURGE)
	var shelters: PackedVector3Array = CrowdWays.get_shelters(WaterSystem.State.SURGE)
	for index: int in count:
		assert_true(_walkers[index].go_to(shelters[index], true), "a way out from %s" % places[index])
	var deepest: float = 0.0
	var last_wet_s: float = 0.0
	var time_s: float = 0.0
	while WaterSystem.is_moving():
		_step()
		_note_nearest()
		time_s += STEP_S
		for walker: ResidentWalker in _walkers:
			var depth: float = WaterSystem.get_height() - walker.position.y
			if depth > 0.0:
				last_wet_s = time_s
				deepest = maxf(deepest, depth)
	assert_almost_eq(time_s, 40.0, 0.1, "the time of the rise")
	return Vector2(deepest, last_wet_s)


## People at these places flee to the middle tier, one after another by this time. Gives the seconds
## until the condition holds for all of them, or INF if that takes more than a minute.
func _flee_from(level: CrowdWays.Floor, places: Array[Vector2], after_s: float, is_through: Callable) -> float:
	WaterSystem.set_state_immediately(WaterSystem.State.DROUGHT if level == CrowdWays.Floor.QUAY else WaterSystem.State.SURGE)
	WaterSystem.request_state(WaterSystem.State.SURGE)
	_walkers.clear()
	var shelters: PackedVector3Array = CrowdWays.get_shelters(WaterSystem.State.SURGE)
	# Neighbours in the list are on different sides of the hall. All go to the right one.
	for place: Vector2 in places:
		_add(_on(level, place.x, place.y))
	for index: int in places.size():
		assert_true(_walkers[index].go_to(shelters[index * 2 + 1], true), "a way up from %s" % places[index])
		_run(after_s)
	for step: int in roundi(60.0 / STEP_S):
		_step()
		_note_nearest()
		if _walkers.all(is_through):
			return (step + 1) * STEP_S
	return INF


func _near(x: float, z: float, by_m: float) -> Vector2:
	return Vector2(x + _random.randf_range(-by_m, by_m), z + _random.randf_range(-by_m, by_m))


## Between the wall and the fish shelves on the right quay there is room for one. One person stands
## at the corner of the shelves and another so near beside them that neither can go on without
## giving room, and four more come from behind.
func test_in_an_alarm_two_do_not_hold_each_other_up_at_a_narrow_place() -> void:
	var longest_s: float = 0.0
	for start: int in 8:
		_random.seed = start
		var places: Array[Vector2] = [Vector2(3.81, 12.8), Vector2(3.41, 12.5), _near(4.4, 12.0, 0.2),
				_near(3.5, 11.6, 0.2), _near(4.3, 11.2, 0.2), _near(3.5, 10.8, 0.2)]
		longest_s = maxf(longest_s, _flee_from(CrowdWays.Floor.QUAY, places, 0.0,
				func(walker: ResidentWalker) -> bool: return walker.position.z > 14.0))
	gut.p("all six are through after %.1f s at most" % longest_s)
	assert_lt(longest_s, 10.0, "seconds until all six are through")
	assert_gt(_nearest_m, NEAREST_M)


## Whoever stands right before the ladder came last, and those who have the turn before them come
## from behind. Where exactly the first one was decides who holds up whom, so many starts are
## tried and the one in the middle counts.
func test_in_an_alarm_whoever_stands_before_a_ladder_does_not_close_it() -> void:
	var above_y: float = _ways.height_of(CrowdWays.Floor.TIER_2) - 0.5
	var times_s: Array[float] = []
	for start: int in 24:
		_random.seed = start
		var places: Array[Vector2] = [_near(3.75, 19.6, 0.05), Vector2(3.25, 19.25), Vector2(1.95, 18.98), Vector2(1.95, 19.78),
				Vector2(1.95, 18.18), Vector2(1.95, 20.58), Vector2(3.71, 19.05)]
		times_s.append(_flee_from(CrowdWays.Floor.TIER_1, places, 0.02,
				func(walker: ResidentWalker) -> bool: return walker.position.y > above_y))
	times_s.sort()
	gut.p("all seven are up after %.1f s, at most after %.1f s" % [times_s[12], times_s[-1]])
	assert_lt(times_s[12], 16.5, "seconds until all seven are up")
	assert_lt(times_s[-1], 60.0, "nobody stays below")
	assert_gt(_nearest_m, NEAREST_M)


func test_in_an_alarm_nobody_swims() -> void:
	for state: WaterSystem.State in [WaterSystem.State.WORKING, WaterSystem.State.DROUGHT]:
		for run: int in 4:
			var result: Vector2 = _flee(state, PEOPLE_BELOW, run)
			gut.p("state %d, run %d: at most %.2f m deep, the last one is out after %.1f s" % [state, run, result.x, result.y])
			assert_lt(result.x, DEEPEST_WADE_M, "water above the feet, m")
			assert_lt(result.y, 30.0, "the last one is out of the water, s")
	assert_gt(_nearest_m, NEAREST_M)


func test_in_an_alarm_even_thirty_get_out_in_time() -> void:
	for state: WaterSystem.State in [WaterSystem.State.WORKING, WaterSystem.State.DROUGHT]:
		for run: int in 2:
			var result: Vector2 = _flee(state, PEOPLE, run)
			gut.p("state %d, run %d: at most %.2f m deep, the last one is out after %.1f s" % [state, run, result.x, result.y])
			assert_lt(result.y, 39.0, "the last one is out of the water, s")
			for walker: ResidentWalker in _walkers:
				assert_gt(walker.position.y, WaterSystem.get_height()) if walker.position.y <= WaterSystem.get_height() else null
	assert_gt(_nearest_m, NEAREST_M)


func test_the_lowest_tier_is_a_shelter_for_those_who_are_on_it() -> void:
	var stays: ResidentWalker = _add(_on(CrowdWays.Floor.TIER_1, 1.95, 4.0))
	WaterSystem.request_state(WaterSystem.State.SURGE)
	assert_true(stays.go_to(Vector3(1.95, _ways.levels[CrowdWays.Floor.TIER_1].y + BALANCE.lowest_tier_lift_m, 12.0), true), "a place with its lift")
	while WaterSystem.is_moving():
		_step()
	assert_true(stays.has_arrived())
	assert_gt(stays.position.y, WaterSystem.get_height() + 0.5, "stands above the surge")


# --- Housekeeping -------------------------------------------------------------------------


func test_nobody_is_kept_when_the_crowd_is_gone() -> void:
	for index: int in 6:
		_add(_on(CrowdWays.Floor.TIER_2, 2.0, index * 1.0)).go_to(_on(CrowdWays.Floor.TIER_3, 2.0, index * 1.0))
	_run(5.0)
	var remembered: Array[WeakRef] = []
	for walker: ResidentWalker in _walkers:
		remembered.append(weakref(walker))
	_walkers.clear()
	for index: int in remembered.size():
		assert_null(remembered[index].get_ref(), "walker %d is freed" % index)
