extends LevelWalkTest
## Criterion 1.5 of phase 1: one check for every entry in the columns "Open" and "Closed" of
## the table in specification/Design.md, section "Water states". The player tries to get
## through. A way that is closed is also walked in a state in which it is open, by the same
## steps, so that no way counts as closed only because the steps are wrong.

const QUAY_LADDERS: Array[Vector3] = [Vector3(7.42, 0.3, 19.6), Vector3(7.42, 0.3, -19.6), Vector3(-7.42, 0.3, -0.8)]
## The feet of the stairs from the lowest tier to the middle one, and of one to the top tier.
const STAIRS: Array[Vector3] = [Vector3(4.875, 2.4, 19.4), Vector3(-4.875, 2.4, -19.4), Vector3(-4.875, 2.4, 1.22)]
const TOP_STAIR: Vector3 = Vector3(4.875, 5.6, -19.4)
## Before the brickwork, on the bed.
const BEFORE_GAP: Vector3 = Vector3(0.0, BED_Y, -24.7)


# Drought


func test_drought_open_canal_bed() -> void:
	var route: Array[WalkStep] = canal_stair_to_wheel()
	route.append_array(wheel_to_brickwork())
	var result: WalkResult = await walk(DROUGHT, STAIR_TOP, route)
	assert_true(result.is_ok(), result.describe())
	assert_eq(result.motions, [Player.Motion.WALK] as Array[Player.Motion], "on foot all the way")
	assert_almost_eq(result.position.y, BED_Y, 0.05)


func test_drought_open_entrance_to_zone_5() -> void:
	var result: WalkResult = await walk(DROUGHT, BEFORE_GAP, through_the_gap())
	assert_true(result.is_ok(), result.describe())
	assert_eq(result.zones, [5] as Array[int])


func test_drought_closed_boat() -> void:
	WaterSystem.set_state_immediately(DROUGHT)
	var hull: Node3D = ferry().get_node("Hull")
	var berth: Vector3 = hull.global_position
	var on_board: Vector3 = berth + Vector3.UP * 0.075
	var result: WalkResult = await walk(DROUGHT, Vector3(-3.6, QUAY_Y, -2.0), [
		WalkStep.to(on_board).named("step down into the boat"), _press_e("Hull/Cross")])
	assert_eq(result.failed_step, 1, result.describe())
	assert_string_contains(result.problem, "E did nothing")
	result = await walk(DROUGHT, Vector3(3.6, QUAY_Y, 5.6), [
		WalkStep.to(Vector3(1.75, QUAY_Y, 5.6)), _press_e("CallToSecondBerth")])
	assert_eq(result.failed_step, 1, result.describe())
	assert_string_contains(result.problem, "E did nothing")
	await walk(DROUGHT, on_board, [WalkStep.wait(BALANCE.ferry_crossing_s)])
	assert_eq(hull.global_position, berth, "the boat still lies on the bed")


# Working


func test_working_open_market() -> void:
	var market: Vector3 = (level.find_child("Market", true, false) as Marker3D).global_position
	var result: WalkResult = await walk(WORKING, END_BRIDGE, [
		WalkStep.to(Vector3(3.8, QUAY_Y, 21.4)), WalkStep.to(Vector3(5.0, QUAY_Y, 18.2)),
		WalkStep.to(Vector3(market.x, QUAY_Y, 18.0)), WalkStep.to(market)])
	assert_true(result.is_ok(), result.describe())
	assert_gt(result.lowest.y, WaterSystem.get_height(), "with dry feet")


func test_working_open_boat() -> void:
	var boat: Ferry = ferry()
	var has_landed: Callable = func() -> bool: return not boat.is_crossing()
	var result: WalkResult = await walk(WORKING, Vector3(-3.6, QUAY_Y, -2.0), [
		WalkStep.to(Vector3(-0.7, 0.075, -2.0)),
		_press_e("Hull/Cross"),
		WalkStep.ride_until(has_landed, 15.0).named("ride to the other quay"),
		WalkStep.to(Vector3(3.6, QUAY_Y, 5.6)),
		WalkStep.to(Vector3(0.7, 0.075, 5.6)),
		_press_e("Hull/Cross"),
		WalkStep.ride_until(has_landed, 15.0).named("ride back"),
		WalkStep.to(Vector3(-3.6, QUAY_Y, -2.0))])
	assert_true(result.is_ok(), result.describe())
	for ride: int in [2, 6]:
		assert_almost_eq(result.step_seconds[ride], BALANCE.ferry_crossing_s, 0.2, "ride of step %d" % ride)
	assert_eq(result.motions, [Player.Motion.WALK] as Array[Player.Motion], "with dry feet")


func test_working_open_all_tiers() -> void:
	var result: WalkResult = await walk(WORKING, Vector3(8.3, QUAY_Y, 21.4), [
		WalkStep.climb_up(rungs(QUAY_LADDERS[0])),
		WalkStep.climb_up(rungs(STAIRS[0])),
		WalkStep.to(Vector3(3.0, MIDDLE_TIER_Y, 20.68)),
		WalkStep.to(Vector3(2.7, MIDDLE_TIER_Y, 18.0)),
		WalkStep.to(Vector3(2.7, MIDDLE_TIER_Y, -18.0)),
		WalkStep.climb_up(rungs(TOP_STAIR)),
		WalkStep.to(Vector3(3.0, TOP_TIER_Y, -20.68)),
		WalkStep.to(Vector3(2.7, TOP_TIER_Y, 0.0))])
	assert_true(result.is_ok(), result.describe())
	assert_almost_eq(result.position.y, TOP_TIER_Y, 0.05)


func test_working_closed_entrance_to_zone_5() -> void:
	var result: WalkResult = await walk(WORKING, Vector3(0.0, -BALANCE.swim_from_m, -24.7), [
		WalkStep.crouch_to(Vector3(0.0, BED_Y, -28.0)).at_any_height()])
	assert_false(result.is_ok(), result.describe())
	assert_gt(result.position.z, -26.5, "she stays before the brickwork")


func test_working_closed_canal_bed() -> void:
	# The way of the drought. With C held she tries to get down to the bed.
	var route: Array[WalkStep] = canal_stair_to_wheel()
	route.append_array(wheel_to_brickwork())
	route.append(WalkStep.crouch_to(Vector3(0.0, BED_Y, -23.4)))
	for step: WalkStep in route:
		step.at_any_height()
	var result: WalkResult = await walk(WORKING, STAIR_TOP, route)
	assert_true(result.is_ok(), result.describe())
	assert_eq(result.motion, Player.Motion.SWIM)
	assert_gt(result.lowest.y, BED_Y + 0.2, "her feet never reach the bed")


# Surge


func test_surge_open_upper_walkway() -> void:
	var result: WalkResult = await walk(SURGE, Vector3(6.0, PLATFORM_Y, -80.0), platform_to_hall())
	assert_true(result.is_ok(), result.describe())
	assert_eq(result.zones, [6, 7, 3] as Array[int])
	assert_gt(result.lowest.y, BALANCE.water_level_surge_m, "above the water all the way")


func test_surge_upper_walkway_is_the_only_way_back_from_zone_6() -> void:
	var back: Array[WalkStep] = [
		WalkStep.climb_down(rungs(SLUICE_RUNGS)),
		WalkStep.to(Vector3(0.0, BED_Y, -78.0)).at_any_height(),
		WalkStep.to(Vector3(0.1, BED_Y, -70.0)).at_any_height()]
	var result: WalkResult = await walk(DROUGHT, Vector3(4.1, PLATFORM_Y, -77.6), back)
	assert_true(result.is_ok(), "in a drought: " + result.describe())
	result = await walk(SURGE, Vector3(4.1, PLATFORM_Y, -77.6), back)
	assert_eq(result.failed_step, 2, result.describe())
	assert_eq(result.zones, [6] as Array[int], "she stays in the sluice hall")


func test_surge_closed_market() -> void:
	var market: Vector3 = (level.find_child("Market", true, false) as Marker3D).global_position
	var result: WalkResult = await walk(SURGE, Vector3(market.x, AFLOAT_Y, 18.0), [WalkStep.to(market)])
	assert_false(result.is_ok(), "nobody stands there: " + result.describe())
	assert_eq(player.get_motion(), Player.Motion.SWIM, "she swims over it")
	assert_gt(WaterSystem.get_height() - market.y, BALANCE.stand_height_m, "the water stands above her head")


func test_surge_closed_footbridge() -> void:
	var to_hall: Array[WalkStep] = [
		WalkStep.to(Vector3(0.0, QUAY_Y, 33.0)).at_any_height(),
		WalkStep.to(Vector3(0.0, QUAY_Y, 26.0)).at_any_height()]
	var from_hall: Array[WalkStep] = [
		WalkStep.to(Vector3(0.0, QUAY_Y, 27.8)).at_any_height(),
		WalkStep.to(Vector3(0.0, QUAY_Y, 33.0)).at_any_height()]
	for state: WaterSystem.State in [DROUGHT, WORKING]:
		var open: WalkResult = await walk(state, Vector3(0.0, QUAY_Y, 36.0), to_hall)
		assert_true(open.is_ok(), open.describe())
		open = await walk(state, END_BRIDGE, from_hall)
		assert_true(open.is_ok(), open.describe())
	var result: WalkResult = await walk(SURGE, Vector3(0.0, AFLOAT_Y, 36.0), to_hall)
	assert_eq(result.failed_step, 1, result.describe())
	assert_gt(result.position.z, 29.0, "she stays before the gate")
	result = await walk(SURGE, Vector3(0.0, AFLOAT_Y, 24.0), from_hall)
	assert_eq(result.failed_step, 1, result.describe())
	assert_lt(result.position.z, 29.0, "she stays behind the gate")


func test_surge_closed_lowest_tier_by_its_ladders() -> void:
	for foot: Vector3 in QUAY_LADDERS:
		var start: Vector3 = foot + Vector3(signf(foot.x) * 0.9, 0.0, 0.0)
		var up: Array[WalkStep] = [WalkStep.climb_up(rungs(foot))]
		var result: WalkResult = await walk(WORKING, start, up)
		assert_true(result.is_ok(), "working: " + result.describe())
		result = await walk(SURGE, Vector3(start.x, AFLOAT_Y, start.z), up)
		assert_false(result.is_ok(), "surge: " + result.describe())
		assert_lt(result.highest.y, LOWEST_TIER_Y + 0.1, "she does not get higher than the ladder")


## The water state is the working one from the first moment, but the tier hangs above the ends of
## its ladders until the water has left it.
func test_ladders_of_the_lowest_tier_while_a_surge_falls() -> void:
	var tier: LowestTier = level.find_children("*", "LowestTier", true, false)[0] as LowestTier
	WaterSystem.set_state_immediately(SURGE)
	WaterSystem.request_state(WORKING)
	var tries: int = 0
	while tier.get_lift() > 0.0 and tries < 20:
		for foot: Vector3 in QUAY_LADDERS:
			if tier.get_lift() == 0.0:
				break
			tries += 1
			player.place_at(Vector3(foot.x + signf(foot.x) * 0.9, maxf(WaterSystem.get_height() - BALANCE.swim_from_m, QUAY_Y), foot.z))
			var result: WalkResult = await walker.walk([WalkStep.climb_up(rungs(foot)).within(2.0)])
			assert_true(not result.is_ok() or tier.get_lift() == 0.0, "lifted %.2f m: %s" % [tier.get_lift(), result.describe()])
			assert_lt(result.highest.y, LOWEST_TIER_Y, "she does not get into the boards")
	assert_between(tries, 5, 19, "tries until the tier was down")
	for foot: Vector3 in QUAY_LADDERS:
		player.place_at(foot + Vector3(signf(foot.x) * 0.9, 0.0, 0.0))
		var result: WalkResult = await walker.walk([WalkStep.climb_up(rungs(foot))])
		assert_true(result.is_ok(), "the tier is down again: " + result.describe())


## Closed does not mean a trap: whoever is on the tier when it rises leaves through the lids.
func test_whoever_is_on_the_lifted_lowest_tier_gets_out() -> void:
	for foot: Vector3 in STAIRS:
		var stair: Rungs = rungs(foot)
		WaterSystem.set_state_immediately(WORKING)
		player.place_at(stair.climber_at(0.0) - stair.get_forward() * 0.6)
		WaterSystem.request_state(SURGE)
		var stay: WalkStep = WalkStep.wait_until(func() -> bool: return not WaterSystem.is_moving())
		var result: WalkResult = await walker.walk([stay, WalkStep.climb_up(stair)])
		assert_true(result.is_ok(), result.describe())
		assert_almost_eq(result.position.y, MIDDLE_TIER_Y, 0.05)
		assert_eq(result.under_water_s, 0.0)


## The falling water sets a swimmer down on a stall or a crate, and then the tier comes down on
## her. She has to crouch by herself: the keys that walk move nobody who stands in the boards.
func test_the_tier_comes_down_over_a_player_on_a_stall() -> void:
	for place: Vector2 in [Vector2(-4.53, 7.2), Vector2(-4.93, 5.6), Vector2(4.53, -16.0), Vector2(-4.53, 13.6)]:
		WaterSystem.set_state_immediately(SURGE)
		player.place_at(Vector3(place.x, AFLOAT_Y, place.y))
		WaterSystem.request_state(WORKING)
		var stay: WalkStep = WalkStep.wait_until(func() -> bool: return not WaterSystem.is_moving())
		var result: WalkResult = await walker.walk([stay])
		assert_true(result.is_ok(), result.describe())
		assert_gt(result.position.y, QUAY_Y + 0.5, "she stands on something at %.1v" % place)
		var over_her: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
				result.position + Vector3.UP * 0.1, player.get_eyes(), BodyProbe.GROUND_LAYERS)
		assert_eq(player.get_world_3d().direct_space_state.intersect_ray(over_her), {}, "her eyes are below the boards")
		var way: float = 0.0
		for index: int in 8:
			var aside: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, TAU * index / 8.0)
			var tried: WalkResult = await walker.walk([WalkStep.to(result.position + aside).at_any_height().within(2.0)])
			way = maxf(way, Vector2(tried.position.x, tried.position.z).distance_to(place))
		assert_gt(way, 0.7, "she can walk away from %.1v" % place)


func test_surge_closed_lowest_tier_from_the_middle_tier() -> void:
	for foot: Vector3 in STAIRS:
		var stair: Rungs = rungs(foot)
		var down: Array[WalkStep] = [WalkStep.climb_down(stair)]
		var result: WalkResult = await walk(WORKING, stair.get_landing(), down)
		assert_true(result.is_ok(), "working: " + result.describe())
		result = await walk(SURGE, stair.get_landing(), down)
		assert_false(result.is_ok(), "surge: " + result.describe())
		assert_almost_eq(result.lowest.y, MIDDLE_TIER_Y, 0.05, "she stays on the middle tier")


func test_surge_closed_lowest_tier_from_the_water() -> void:
	var lifted_y: float = LOWEST_TIER_Y + BALANCE.lowest_tier_lift_m
	for side: float in [-1.0, 1.0]:
		var onto_deck: Array[WalkStep] = [WalkStep.to(Vector3(side * 2.7, lifted_y, 6.0))]
		var result: WalkResult = await walk(SURGE, Vector3(0.0, AFLOAT_Y, 8.0), onto_deck)
		assert_false(result.is_ok(), result.describe())
		assert_lt(result.highest.y, LOWEST_TIER_Y, "she stays in the water")


## The feet of the stairs hang below the lifted deck, within reach of a swimmer.
func test_surge_closed_lowest_tier_by_the_stairs_from_below() -> void:
	for foot: Vector3 in STAIRS:
		var stair: Rungs = rungs(foot)
		var start: Vector3 = stair.climber_at(0.0) - stair.get_forward() * 0.4
		start.y = AFLOAT_Y
		var result: WalkResult = await walk(SURGE, start, [WalkStep.climb_up(stair)])
		assert_false(result.is_ok(), result.describe())
		assert_lt(result.highest.y, LOWEST_TIER_Y, "she does not get through the deck of the lowest tier")


func test_surge_closed_zone_5() -> void:
	var gap: Array[WalkStep] = [WalkStep.crouch_to(Vector3(0.0, BED_Y, -28.0)).at_any_height()]
	var result: WalkResult = await walk(DROUGHT, BEFORE_GAP, gap)
	assert_true(result.is_ok(), "in a drought: " + result.describe())
	result = await walk(SURGE, Vector3(0.0, AFLOAT_Y, -24.0), gap)
	assert_false(result.is_ok(), result.describe())
	assert_gt(result.position.z, -26.5, "she stays before the brickwork")
	# The way out of zone 5 ends in the end wall of the hall, out of a swimmer's reach.
	result = await walk(SURGE, Vector3(-7.4, AFLOAT_Y, -20.5), [WalkStep.to(Vector3(-7.4, 3.1, -25.0))])
	assert_false(result.is_ok(), result.describe())
	assert_gt(result.position.z, -22.5, "she stays in the hall")


# The boat in a surge: the text below the table


func test_surge_a_swimmer_climbs_into_the_boat_and_it_carries_nobody() -> void:
	WaterSystem.set_state_immediately(SURGE)
	var hull: Node3D = ferry().get_node("Hull")
	var berth: Vector3 = hull.global_position
	var on_board: Vector3 = berth + Vector3.UP * 0.075
	# Not from the side of the quay: the lifted deck of the lowest tier hangs too low there.
	for from: Vector2 in [Vector2(2.2, 0.0), Vector2(0.0, 4.0), Vector2(0.0, -4.0)]:
		var result: WalkResult = await walk(SURGE, Vector3(berth.x + from.x, AFLOAT_Y, berth.z + from.y), [
			WalkStep.wait(0.5), WalkStep.to(on_board)])
		assert_true(result.is_ok(), result.describe())
		assert_has(result.motions, Player.Motion.SWIM, "she comes swimming")
		assert_true(player.is_on_ground(), "she stands in the boat")
		assert_gt(result.position.y, WaterSystem.get_height(), "with dry feet")
	var ride: WalkResult = await walk(SURGE, on_board, [_press_e("Hull/Cross")])
	assert_string_contains(ride.problem, "E did nothing")
	ride = await walk(SURGE, on_board, [WalkStep.wait(BALANCE.ferry_crossing_s),
		WalkStep.to(on_board + Vector3(2.0, 0.0, 0.0)).at_any_height(), WalkStep.wait(2.0)])
	assert_eq(hull.global_position, berth, "the boat has not moved")
	assert_true(ride.is_ok(), ride.describe())
	assert_eq(ride.motion, Player.Motion.SWIM, "she can leave it again")


## Criterion 1.6 with the key and in every state.
func test_the_door_of_the_walkway_does_not_open_from_the_hall() -> void:
	var door: OneWayDoor = level.find_child("DoorToHall", true, false) as OneWayDoor
	for state: WaterSystem.State in [DROUGHT, WORKING, SURGE]:
		var result: WalkResult = await walk(state, Vector3(2.7, MIDDLE_TIER_Y, -20.5), [
			WalkStep.to(Vector3(2.7, MIDDLE_TIER_Y, -21.75))])
		assert_true(result.is_ok(), result.describe())
		# E does nothing here, so this step fails, and the way through is tried on its own.
		result = await walker.walk([WalkStep.use(door.get_node("Leaf/OpenFromInside") as Interactable)])
		assert_false(result.is_ok(), result.describe())
		assert_eq(player.get_target(), door.get_node("Leaf/ShutFromOutside") as Interactable, "she looks at boards")
		assert_eq((player.get_node("Screen/Reach") as Label).text, "Зачинено зсередини")
		result = await walker.walk([WalkStep.wait(BALANCE.door_open_s + 0.5), WalkStep.to(Vector3(2.7, MIDDLE_TIER_Y, -26.0))])
		assert_false(result.is_ok(), result.describe())
		assert_false(door.is_open())
		assert_gt(result.position.z, -22.1, "she stays in the hall")


func test_the_door_of_the_walkway_stays_open() -> void:
	var door: OneWayDoor = level.find_child("DoorToHall", true, false) as OneWayDoor
	var result: WalkResult = await walk(DROUGHT, Vector3(2.7, MIDDLE_TIER_Y, -26.0), [
		WalkStep.to(Vector3(2.7, MIDDLE_TIER_Y, -23.7)),
		WalkStep.use(door.get_node("Leaf/OpenFromInside") as Interactable),
		WalkStep.wait(60.0),
		WalkStep.to(Vector3(2.7, MIDDLE_TIER_Y, -20.5)),
		WalkStep.to(Vector3(2.7, MIDDLE_TIER_Y, -26.0))])
	assert_true(result.is_ok(), result.describe())


func _press_e(thing: String) -> WalkStep:
	return WalkStep.use(ferry().get_node(thing) as Interactable)
