extends LevelWalkTest
## Criterion 1.4 of phase 1: from any point in zone 5 the player reaches a floor above the
## surge within the time that the water takes to rise. She walks, although she could run, and
## starts in the moment in which the water does.

const POOL_A: Vector3 = Vector3(-0.45, -2.6, -39.5)
const POOL_B: Vector3 = Vector3(0.45, -2.6, -59.5)
## As far from the rungs at one end as from those at the other.
const MIDDLE: Vector3 = Vector3(0.0, FORD_Y, -52.8)


func test_from_both_ends() -> void:
	await _escape("hall end", Vector3(1.0, BED_Y, -27.9), passage_to_hall_end(-28.5))
	await _escape("sluice end", Vector3(-1.0, BED_Y, -76.0), passage_to_sluice(-77.0))


func test_from_the_middle_to_either_end() -> void:
	await _escape("middle, to the hall", MIDDLE, passage_to_hall_end(MIDDLE.z))
	await _escape("middle, to the sluice", MIDDLE, passage_to_sluice(MIDDLE.z))


func test_from_the_bottom_of_each_pool() -> void:
	# First out of the pool over its slope, and then to the nearer end.
	var from_a: Array[WalkStep] = [WalkStep.to(Vector3(-0.45, BED_Y, -35.4)).at_any_height()]
	from_a.append_array(passage_to_hall_end(-35.0))
	await _escape("pool A", POOL_A, from_a)
	var from_b: Array[WalkStep] = [WalkStep.to(Vector3(0.45, BED_Y, -63.6)).at_any_height()]
	from_b.append_array(passage_to_sluice(-64.0))
	await _escape("pool B", POOL_B, from_b)


func test_from_behind_the_fish_cage_and_the_crates() -> void:
	# On the far side of what stands in the passage, seen from the nearer end.
	await _escape("behind the fish cage", Vector3(1.15, BED_Y, -30.75), passage_to_hall_end(-30.0))
	await _escape("behind the crates before pool A", Vector3(-1.15, BED_Y, -33.85), passage_to_hall_end(-33.0))
	await _escape("in the ford before the island", Vector3(-1.15, FORD_Y, -48.35), passage_to_hall_end(-48.0))
	await _escape("in the ford behind the island", Vector3(-1.15, FORD_Y, -50.25), passage_to_sluice(-50.6))
	await _escape("behind the pipes", Vector3(1.15, BED_Y, -65.65), passage_to_sluice(-65.6))
	await _escape("behind the crates at the sluice", Vector3(-1.1, BED_Y, -71.65), passage_to_sluice(-71.0))


## The places above are the hard ones. This one goes over the whole floor of the zone, a point
## in every metre: the way to the nearer rungs at the speed of wading, and up.
func test_from_every_metre_of_the_floor() -> void:
	WaterSystem.set_state_immediately(DROUGHT)
	await wait_physics_frames(2)
	var navigation: LevelNavigation = get_tree().get_first_node_in_group(LevelNavigation.GROUP)
	var slowest: float = 0.0
	var slowest_from: Vector3 = Vector3.ZERO
	var tried: int = 0
	for z: int in range(-76, -26):
		for x: float in [-1.0, 0.0, 1.0]:
			var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(x, 0.8, z), Vector3(x, -3.0, z), 1)
			var place: Vector3 = level.get_world_3d().direct_space_state.intersect_ray(ray)["position"]
			var soonest: float = INF
			for foot: Vector3 in [PASSAGE_RUNGS, SLUICE_RUNGS]:
				var ladder: Rungs = rungs(foot)
				var path: PackedVector3Array = navigation.find_path(place, ladder.climber_at(0.0), LevelNavigation.WALK)
				if not path.is_empty():
					var way_m: float = place.distance_to(path[0])
					for index: int in range(1, path.size()):
						way_m += path[index - 1].distance_to(path[index])
					soonest = minf(soonest, way_m / BALANCE.wade_speed_m_s + ladder.height / BALANCE.climb_speed_m_s)
			if soonest == INF:
				# The top of a crate or of a cage. She steps down from it.
				assert_gt(place.y, BED_Y + BALANCE.step_height_m, "no way from the floor at %.1v" % place)
				continue
			tried += 1
			if soonest > slowest:
				slowest = soonest
				slowest_from = place
	gut.p("%d places, the slowest %.1v takes %.1f s" % [tried, slowest_from, slowest])
	assert_gt(tried, 120, "of 150 places")
	assert_lt(slowest, BALANCE.water_transition_s)


func test_from_the_gap_in_the_brickwork() -> void:
	var into_gap: Array[WalkStep] = [WalkStep.crouch_to(Vector3(0.0, BED_Y, -26.6)).near(0.05)]
	var result: WalkResult = await walk(DROUGHT, Vector3(0.0, BED_Y, -25.4), into_gap)
	assert_true(result.is_ok(), result.describe())
	var out: Array[WalkStep] = [WalkStep.crouch_to(Vector3(0.0, BED_Y, -27.6)).at_any_height()]
	out.append_array(passage_to_hall_end(-28.5))
	await _escape("the gap", player.global_position, out)


func _escape(title: String, start: Vector3, route: Array[WalkStep]) -> void:
	WaterSystem.set_state_immediately(DROUGHT)
	if player.global_position != start:
		player.place_at(start)
	WaterSystem.request_state(SURGE)
	var result: WalkResult = await walker.walk(route)
	gut.p("%s: %s" % [title, result.describe()])
	assert_true(result.is_ok(), "%s: %s" % [title, result.describe()])
	assert_true(player.is_on_ground(), title + ": stands on a floor")
	assert_gt(result.position.y, BALANCE.water_level_surge_m, title + ": above the surge")
	assert_lt(result.seconds, BALANCE.water_transition_s, title + ": before the water stands")
	assert_eq(result.under_water_s, 0.0, title + ": her eyes stay above the water")
