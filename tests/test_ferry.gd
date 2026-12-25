extends HallStage
## The boat: where it lies at every water level, the crossing, who can start it and when, and
## the way over the gunwale. The jetties are blocks in the places of level/hall_layout.json.

const FERRY: PackedScene = preload("res://level/ferry.tscn")
const ZONE: PackedScene = preload("res://level/zones/zone_3_hall.tscn")
const JETTY_Y: float = 0.3

var _ferry: Ferry
var _boat: MeshInstance3D
var _berths: Array[Vector2] = []


func before_all() -> void:
	for berth: Array in HallLayout.section("ferry")["berths"]:
		_berths.append(Vector2(float(berth[0]), float(berth[1])))


func before_each() -> void:
	super()
	var box: AABB = AABB(Vector3(-0.6, -0.16, -2.15), Vector3(1.2, 0.46, 4.3))
	_boat = add_model(hall, "Boat", _at(0), box)
	add_model(hall, "MooringRopes_1", _at(0), box)
	add_model(hall, "MooringRopes_2", _at(1), box)
	_ferry = FERRY.instantiate()
	hall.add_child(_ferry)
	_ferry.begin(hall)


func _at(berth: int, height: float = 0.0) -> Vector3:
	return Vector3(_berths[berth].x, height, _berths[berth].y)


func _add_jetty(berth: int) -> void:
	var sizes: Dictionary = HallLayout.section("ferry")
	var end: float = sizes["jetty_end_x"]
	var wall: float = HallLayout.section("hall")["canal_half_width"]
	var side: float = _jetty_side(berth)
	var jetty: Block = Block.new()
	jetty.size = Vector3(wall - end, 0.2, float(sizes["jetty_width"]))
	jetty.position = Vector3(side * (wall + end) * 0.5, JETTY_Y - 0.1, _berths[berth].y)
	hall.add_child(jetty)


func _jetty_side(berth: int) -> float:
	return signf(_berths[berth].x)


func _jetty_middle(berth: int) -> Vector3:
	return Vector3(_jetty_side(berth) * 2.2, JETTY_Y, _berths[berth].y)


func _hull() -> AnimatableBody3D:
	return _ferry.get_node("Hull")


func _cross() -> Interactable:
	return _ferry.get_node("Hull/Cross")


func _call_to(berth: int) -> Interactable:
	return _ferry.get_node(["CallToFirstBerth", "CallToSecondBerth"][berth] as String)


func _ropes(berth: int) -> MeshInstance3D:
	return hall.get_node("MooringRopes_%d" % (berth + 1))


func _assert_lies_at(berth: int, height: float, text: String) -> void:
	var place: Vector3 = _at(berth, height)
	assert_almost_eq(_boat.global_position, place, Vector3.ONE * 0.001, "mesh, " + text)
	assert_almost_eq(_hull().global_position, place, Vector3.ONE * 0.001, "body, " + text)
	assert_true(_ropes(berth).visible, "tied up, " + text)
	assert_almost_eq(_ropes(berth).global_position.y, height, 0.001, "ropes, " + text)
	assert_false(_ropes(1 - berth).visible, "no ropes at the other berth, " + text)


## The highest solid thing of the boat at a place given in the coordinates of the boat.
func _solid_y(x: float, z: float) -> float:
	var from: Vector3 = _hull().to_global(Vector3(x, 1.5, z))
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 3.0, 1 << 1)
	var hit: Dictionary = hall.get_world_3d().direct_space_state.intersect_ray(query)
	return NAN if hit.is_empty() else (hit["position"] as Vector3).y - _hull().global_position.y


func test_it_lies_at_both_berths_at_every_water_level() -> void:
	var lowest: float = float(HallLayout.section("hall")["canal_bed_y"]) + _ferry.boat_draught_m
	for berth: int in 2:
		if berth == 1:
			_call_to(1).use(null)
			await run_for(BALANCE.ferry_crossing_s + 0.1)
		_assert_lies_at(berth, 0.0, "working")
		for state: WaterSystem.State in [WaterSystem.State.SURGE, WaterSystem.State.DROUGHT, WaterSystem.State.WORKING]:
			WaterSystem.request_state(state)
			var highest_error: float = 0.0
			while WaterSystem.is_moving():
				await get_tree().physics_frame
				var height: float = maxf(WaterSystem.get_height(), lowest)
				highest_error = maxf(highest_error, absf(_boat.global_position.y - height))
				highest_error = maxf(highest_error, absf(_hull().global_position.y - height))
			assert_lt(highest_error, 0.001, "follows the water")
			_assert_lies_at(berth, maxf(WaterSystem.level_of(state), lowest), "berth %d, state %d" % [berth, state])
		WaterSystem.set_state_immediately(WaterSystem.State.DROUGHT)
		_assert_lies_at(berth, lowest, "put on the bed at once")
		WaterSystem.set_state_immediately(WaterSystem.State.WORKING)


func test_the_hull_is_solid_up_to_the_gunwale_and_closed_at_the_ends() -> void:
	await run_for(0.1)
	var sizes: Dictionary = HallLayout.section("ferry")
	var half_width: float = sizes["boat_half_width"]
	var half_length: float = float(sizes["boat_length"]) * 0.5
	var gunwale: float = sizes["gunwale_above_water"]
	for z: float in [-1.8, -1.0, 0.0, 1.0, 1.8]:
		assert_almost_eq(_solid_y(0.0, z), float(sizes["floor_above_water"]), 0.001, "floor at z %.1f" % z)
	for side: float in [-1.0, 1.0]:
		for z: float in [-0.9, 0.0, 0.9]:
			assert_almost_eq(_solid_y(side * (half_width - 0.03), z), gunwale, 0.001, "side %d at z %.1f" % [int(side), z])
			assert_true(is_nan(_solid_y(side * (half_width + 0.01), z)), "nothing beside the boat")
		assert_almost_eq(_solid_y(0.0, side * (half_length - 0.03)), gunwale, 0.001, "end")
		assert_true(is_nan(_solid_y(0.0, side * (half_length + 0.01))), "nothing beyond the end")


## The boat comes and goes, so the baked navigation meshes must not take it for a floor.
func test_navigation_leaves_the_boat_out() -> void:
	var source: NavigationSource = NavigationSource.read(hall)
	assert_has(source.left_out, _hull().get_rid())
	assert_eq(source.faces.size(), 0, "nothing else is solid here")


func test_e_on_board_carries_the_passenger_to_the_other_jetty_and_back() -> void:
	var walker: Walker = add_walker(_at(0) + Vector3(0.1, 0.1, 0.4))
	await run_for(0.5)
	for target: int in [1, 0]:
		var from: Vector3 = _boat.global_position
		var on_board: Vector3 = walker.global_position - from
		assert_true(_cross().enabled, "somebody is on board")
		_cross().use(walker)
		var steps: int = 0
		var fastest: float = 0.0
		var sharpest: float = 0.0
		var speed: float = 0.0
		var furthest: float = 0.0
		var before: Vector3 = _boat.global_position
		while _ferry.is_crossing():
			await get_tree().physics_frame
			steps += 1
			var speed_now: float = before.distance_to(_boat.global_position) * STEPS_PER_S
			sharpest = maxf(sharpest, absf(speed_now - speed) * STEPS_PER_S)
			speed = speed_now
			fastest = maxf(fastest, speed)
			before = _boat.global_position
			furthest = maxf(furthest, (walker.global_position - before).distance_to(on_board))
		gut.p("%.2f s, up to %.2f m/s and %.2f m/s2, passenger up to %.3f m off" % [
				float(steps) / STEPS_PER_S, fastest, sharpest, furthest])
		assert_almost_eq(float(steps) / STEPS_PER_S, BALANCE.ferry_crossing_s, 0.1, "time of the crossing")
		assert_lt(sharpest, 1.2, "starts and stops smoothly, m/s2")
		await run_for(0.2)
		_assert_lies_at(target, 0.0, "arrived")
		assert_lt(furthest, 0.06, "the passenger stays in place on the way")
		assert_almost_eq(walker.global_position - _boat.global_position, on_board, Vector3.ONE * 0.02, "and at the end")
		assert_true(walker.is_on_floor())


func test_only_somebody_on_board_can_cross() -> void:
	_add_jetty(0)
	var walker: Walker = add_walker(_jetty_middle(0))
	await run_for(0.3)
	assert_false(_cross().enabled, "from the jetty")
	walker.global_position = _at(0, 0.1)
	await run_for(0.3)
	assert_true(_cross().enabled, "on board")
	walker.global_position = _jetty_middle(0)
	await run_for(0.3)
	assert_false(_cross().enabled, "ashore again")


func test_the_boat_is_called_from_the_jetty_that_it_is_not_at() -> void:
	assert_false(_call_to(0).enabled, "it lies here")
	assert_true(_call_to(1).enabled, "it lies at the other jetty")
	for target: int in [1, 0]:
		_call_to(target).use(null)
		await run_for(BALANCE.ferry_crossing_s * 0.5)
		assert_true(_ferry.is_crossing())
		for berth: int in 2:
			assert_false(_call_to(berth).enabled, "nothing to call on the way")
			assert_false(_ropes(berth).visible, "not tied up on the way")
		await run_for(BALANCE.ferry_crossing_s * 0.5 + 0.1)
		_assert_lies_at(target, 0.0, "called")
		assert_false(_call_to(target).enabled)
		assert_true(_call_to(1 - target).enabled)
	for berth: int in 2:
		var eyes: Vector3 = _jetty_middle(berth) + Vector3.UP * 1.6
		var space: AABB = AABB(_call_to(berth).size * -0.5, _call_to(berth).size)
		assert_true(space.has_point(_call_to(berth).to_local(eyes)), "found by whoever stands on the jetty")


func test_it_does_not_cross_while_the_water_moves_or_stands_elsewhere() -> void:
	var walker: Walker = add_walker(_at(0, 0.1))
	await run_for(0.3)
	assert_true(_cross().enabled)
	for state: WaterSystem.State in [WaterSystem.State.SURGE, WaterSystem.State.WORKING, WaterSystem.State.DROUGHT, WaterSystem.State.WORKING]:
		WaterSystem.request_state(state)
		_assert_nothing_is_offered("from the first moment")
		var offered: bool = false
		while WaterSystem.is_moving():
			offered = offered or _cross().enabled or _call_to(1).enabled
			await get_tree().physics_frame
		assert_false(offered, "while the water moves")
		if state == WaterSystem.State.WORKING:
			assert_true(_cross().enabled, "the water stands at the working level again")
			assert_true(_call_to(1).enabled)
		else:
			_assert_nothing_is_offered("state %d" % state)
			_cross().use(walker)
			_call_to(1).use(walker)
			assert_false(_ferry.is_crossing())


func _assert_nothing_is_offered(text: String) -> void:
	for interactable: Interactable in [_cross(), _call_to(0), _call_to(1)]:
		assert_false(interactable.enabled, "%s, %s" % [interactable.name, text])


func test_a_crossing_is_finished_while_the_water_rises() -> void:
	var walker: Walker = add_walker(_at(0, 0.1))
	await run_for(0.3)
	_cross().use(walker)
	await run_for(2.0)
	WaterSystem.request_state(WaterSystem.State.SURGE)
	await run_for(2.0)
	assert_true(_ferry.is_crossing())
	assert_gt(WaterSystem.get_height(), 0.1)
	assert_almost_eq(_boat.global_position.y, WaterSystem.get_height(), 0.005, "afloat on the way")
	await run_for(BALANCE.ferry_crossing_s - 3.9)
	assert_true(WaterSystem.is_moving())
	assert_false(_ferry.is_crossing())
	assert_almost_eq(Vector2(_boat.global_position.x, _boat.global_position.z), _berths[1], Vector2.ONE * 0.001, "arrived")
	_assert_nothing_is_offered("the water still moves")
	while WaterSystem.is_moving():
		await get_tree().physics_frame
	await run_for(0.2)
	_assert_lies_at(1, BALANCE.water_level_surge_m, "surge")
	assert_almost_eq(walker.global_position.y, BALANCE.water_level_surge_m + 0.075, 0.02, "risen with the boat")


func test_water_put_somewhere_at_once_ends_a_crossing() -> void:
	_call_to(1).use(null)
	await run_for(2.0)
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	_assert_lies_at(1, BALANCE.water_level_surge_m, "at once")
	assert_false(_ferry.is_physics_processing(), "no work while it lies at a berth")


## The walker has no help with steps: neither the gap nor the gunwale may hold it up.
func test_one_walks_from_the_jetty_into_the_boat_and_out_again() -> void:
	for berth: int in 2:
		if berth == 1:
			_call_to(1).use(null)
			await run_for(BALANCE.ferry_crossing_s + 0.1)
		_add_jetty(berth)
		for speed: float in [BALANCE.crouch_speed_m_s, BALANCE.walk_speed_m_s]:
			for along: float in [-0.4, 0.0, 0.4]:
				var start: Vector3 = _jetty_middle(berth) + Vector3(0.0, 0.0, along)
				var walker: Walker = add_walker(start)
				await run_for(0.2)
				var way: Vector3 = Vector3(_berths[berth].x - start.x, 0.0, 0.0)
				var text: String = "berth %d, %.1f m/s, %.1f m from the middle" % [berth, speed, along]
				walker.velocity = Vector3.ZERO
				walker.wish = way.normalized() * speed
				await run_for(way.length() / speed)
				walker.wish = Vector3.ZERO
				await run_for(0.3)
				assert_almost_eq(walker.global_position.x, _berths[berth].x, 0.12, "in the boat, " + text)
				assert_almost_eq(walker.global_position.y, 0.075, 0.03, "on its floor, " + text)
				assert_true(_cross().enabled, "on board, " + text)
				walker.wish = -way.normalized() * speed
				await run_for(way.length() / speed)
				walker.wish = Vector3.ZERO
				await run_for(0.3)
				assert_almost_eq(walker.global_position.y, JETTY_Y, 0.02, "back on the jetty, " + text)
				assert_almost_eq(walker.global_position.x, start.x, 0.2, "back on the jetty, " + text)
				assert_false(_cross().enabled, "nobody on board, " + text)
				walker.free()


func test_in_the_real_hall_one_gets_from_quay_to_quay() -> void:
	hall.free()
	hall = add_child_autofree(ZONE.instantiate())
	_ferry = hall.find_child("Ferry", true, false)
	var walker: Walker = add_walker(Vector3(-3.8, JETTY_Y + 0.05, _berths[0].y))
	await run_for(0.3)
	walker.wish = Vector3.RIGHT * BALANCE.walk_speed_m_s
	await run_for((_berths[0].x + 3.8) / BALANCE.walk_speed_m_s)
	walker.wish = Vector3.ZERO
	await run_for(0.3)
	assert_almost_eq(walker.global_position, _at(0, 0.075), Vector3(0.15, 0.03, 0.15), "in the boat")
	assert_true(_cross().enabled)
	_cross().use(walker)
	await run_for(BALANCE.ferry_crossing_s + 0.2)
	assert_almost_eq(walker.global_position, _at(1, 0.075), Vector3(0.15, 0.03, 0.15), "at the other jetty")
	walker.wish = Vector3.RIGHT * BALANCE.walk_speed_m_s
	await run_for((3.8 - _berths[1].x) / BALANCE.walk_speed_m_s)
	walker.wish = Vector3.ZERO
	await run_for(0.3)
	assert_almost_eq(walker.global_position, Vector3(3.8, JETTY_Y, _berths[1].y), Vector3(0.25, 0.03, 0.15), "on the other quay")
	assert_true(_call_to(0).enabled, "the boat stays there")
