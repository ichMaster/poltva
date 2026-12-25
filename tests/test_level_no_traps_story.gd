extends LevelWalkTest
## The rule of test_level_no_traps.gd while the story goes on. In stages 3 and 4 Story calls the
## drought by itself as soon as she is in the hall, and she may be anywhere there. She stays at the
## place until the water stands. Then she has to get to where the story goes on: through the
## opening in the brickwork into the passage.

## A ladder from the quay to the lowest tier. The tier comes down onto it when a surge falls.
const QUAY_LADDER: Vector3 = Vector3(7.42, QUAY_Y, 19.6)
## Behind the rungs at the hall end of the passage, a corridor that belongs to no zone.
const CORRIDOR: Vector3 = Vector3(-3.0, 3.1, -28.0)
const IN_PASSAGE: Vector3 = Vector3(0.1, -1.2, -50.0)
## In the boat, from its middle at the water line.
const ON_BOARD: Vector3 = Vector3(0.0, 0.075, 0.0)


func before_each() -> void:
	WaterSystem.set_state_immediately(WORKING)
	super()


func after_each() -> void:
	VoicePlayer.break_off()
	super()
	QuestState.start_level(Transform3D.IDENTITY)


# In the hall


func test_in_the_canal_when_the_drought_begins() -> void:
	await _prepare(WORKING, Vector3(0.0, -BALANCE.swim_from_m, 21.4))
	await _stay_and_go_on("under the end bridge", 3, _bed_to_passage(21.4))
	await _prepare(WORKING, Vector3(0.0, -BALANCE.swim_from_m, -25.8))
	await _stay_and_go_on("before the brickwork", 3, _bed_to_passage(-25.8))


func test_in_the_hall_in_a_surge_of_her_own() -> void:
	await _prepare(SURGE, Vector3(0.0, AFLOAT_Y, 27.8))
	await _stay_and_go_on("behind the gate of the footbridge", 4, _end_bridge_to_passage())
	# The water sets her down on a stall, and the lowest tier comes down over her.
	await _prepare(SURGE, Vector3(-4.53, AFLOAT_Y, 7.2))
	await _stay_and_go_on("over a stall", 4, _with([
		WalkStep.crouch_to(Vector3(-3.6, QUAY_Y, 7.2)), WalkStep.to(Vector3(-4.2, QUAY_Y, 19.0)),
		WalkStep.to(Vector3(-4.2, QUAY_Y, 21.6))], _end_bridge_to_passage()))


# On the ladders


func test_on_a_ladder_from_the_quay() -> void:
	var to_bridge: Array[WalkStep] = _with([WalkStep.to(Vector3(8.3, QUAY_Y, 21.4))], _end_bridge_to_passage())
	await _prepare(WORKING, Vector3(8.3, QUAY_Y, 19.6))
	await _hang_on(QUAY_LADDER, 1.2)
	await _stay_and_go_on("below the lowest tier", 3, _with([WalkStep.climb_down(rungs(QUAY_LADDER))], to_bridge))
	# In a surge the tier is lifted off the ladder, and she swims between the two. Then it comes down.
	await _prepare(SURGE, Vector3(7.1, AFLOAT_Y, 19.6))
	await _stay_and_go_on("below the lifted tier", 4, to_bridge)


func test_on_the_long_ladder() -> void:
	await _prepare(SURGE, Vector3(-4.2, AFLOAT_Y, 21.4))
	await _hang_on(LONG_LADDER, 2.0)
	assert_gt(player.global_position.y, WaterSystem.level_of(SURGE))
	await _stay_and_go_on("above the surge", 4, _with([
		WalkStep.climb_down(rungs(LONG_LADDER))], _end_bridge_to_passage()))


# In the ferry


## The boat finishes its crossing while the water falls, and then lies on the bed.
func test_in_the_ferry_on_its_way() -> void:
	var boat: Ferry = ferry()
	var hull: Node3D = boat.get_node("Hull")
	var berth: Vector3 = hull.global_position
	await _prepare(WORKING, berth + ON_BOARD)
	var result: WalkResult = await walker.walk([
		WalkStep.wait(0.5), WalkStep.use(hull.get_node("Cross") as Interactable), WalkStep.wait(BALANCE.ferry_crossing_s * 0.5)])
	assert_true(result.is_ok(), result.describe())
	assert_true(boat.is_crossing())
	await _stay_and_go_on("in the middle of the canal", 3, _bed_to_passage(5.6))
	assert_false(boat.is_crossing())
	assert_gt(hull.global_position.distance_to(berth), 5.0, "the boat is at the other jetty")


func test_in_the_boat_in_a_surge() -> void:
	WaterSystem.set_state_immediately(SURGE)
	await _prepare(SURGE, (ferry().get_node("Hull") as Node3D).global_position + ON_BOARD)
	await _stay_and_go_on("at its jetty", 4, _bed_to_passage(-2.0))


# In the passage


## In the passage she is on the side of the gates, and the water that she has raised there stays.
## So nothing closes behind her: both ways out are as they were.
func test_in_the_passage_nobody_calls_the_drought() -> void:
	await _prepare(WORKING, IN_PASSAGE, IN_PASSAGE)
	_set_stage(4)
	await _swim_out([WalkStep.wait(5.0)], passage_to_sluice(IN_PASSAGE.z), WORKING)
	assert_almost_eq(player.global_position.y, PLATFORM_Y, 0.05, "she is on the platform")


## The drought comes when she has dropped out of the corridor into the hall.
func test_out_of_the_passage_by_the_corridor() -> void:
	for state: WaterSystem.State in [WORKING, SURGE] as Array[WaterSystem.State]:
		await _prepare(state, IN_PASSAGE, IN_PASSAGE)
		_set_stage(4)
		var up: Array[WalkStep] = passage_to_hall_end(IN_PASSAGE.z)
		if state == SURGE:
			# The passage is full of water now, and the corridor is where she is safe.
			player.place_at(CORRIDOR)
			up.clear()
		await _swim_out(up, [
			WalkStep.to(CORRIDOR), WalkStep.wait(5.0), WalkStep.to(Vector3(-7.4, CORRIDOR.y, -27.6)),
			WalkStep.to(Vector3(-7.4, CORRIDOR.y, -23.6))], state)
		await _swim_out([], [WalkStep.to(Vector3(-7.4, 0.0, -21.0)).at_any_height()], state)
		await _stay_and_go_on("below the corridor, %s" % WaterSystem.State.keys()[state], 4, _with([
			WalkStep.to(Vector3(-4.2, QUAY_Y, -20.3)), WalkStep.to(Vector3(-1.9, BED_Y, -20.3))], _bed_to_passage(-20.3)))


## She has raised the water at the gates and has run back through the opening before it closes. The
## place before the brickwork belongs to no zone, so for Story she is still in the passage.
func test_out_of_the_passage_before_rising_water() -> void:
	for state: WaterSystem.State in [WORKING, SURGE] as Array[WaterSystem.State]:
		await _prepare(DROUGHT, Vector3(0.0, BED_Y, -27.6), Vector3(0.0, BED_Y, -27.6))
		_set_stage(4)
		WaterSystem.request_state(state)
		var until_calm: WalkStep = WalkStep.wait_until(func() -> bool:
			return player.is_under_water() or not WaterSystem.is_moving())
		await _swim_out([WalkStep.crouch_to(Vector3(0.0, BED_Y, -25.4)), until_calm], [
			WalkStep.to(Vector3(-1.9, 0.0, -23.2)).at_any_height(),
			WalkStep.to(Vector3(-1.9, 0.0, -21.6)).at_any_height()], state)
		await _stay_and_go_on("before the wheel, %s" % WaterSystem.State.keys()[state], 4, [
			WalkStep.to(Vector3(-1.9, BED_Y, -23.2)), WalkStep.to(Vector3(0.0, BED_Y, -24.7)),
			WalkStep.crouch_to(Vector3(0.0, BED_Y, -25.8)), WalkStep.crouch_to(Vector3(0.0, BED_Y, -27.6))])


## Both parts of a way on which Story leaves the water alone.
func _swim_out(first: Array[WalkStep], rest: Array[WalkStep], state: WaterSystem.State) -> void:
	var title: String = String(WaterSystem.State.keys()[state])
	var result: WalkResult = await walker.walk(_with(first, rest))
	assert_true(result.is_ok(), "%s: %s" % [title, result.describe()])
	assert_lt(result.under_water_s, BALANCE.air_s, title + ": her air lasts")
	if Zone.number_at(get_tree(), player.global_position) != 3:
		assert_eq(WaterSystem.get_state(), state, title + ": the water is as she has left it")


# The ways


## Puts her there as if she had come from the hall, or from another place. In stage 2 Story does
## nothing with the water.
func _prepare(state: WaterSystem.State, place: Vector3, came_from: Vector3 = END_BRIDGE) -> void:
	_set_stage(2)
	WaterSystem.set_state_immediately(state)
	player.place_at(came_from)
	await wait_physics_frames(2)
	player.place_at(place)


## The stage without the event with which it begins, so that nobody but Story moves the water.
func _set_stage(stage: int) -> void:
	QuestState.set_checkpoint(stage, Transform3D(Basis.IDENTITY, END_BRIDGE))


## Climbs for so long and then holds on there.
func _hang_on(foot: Vector3, seconds: float) -> void:
	await walker.walk([WalkStep.climb_up(rungs(foot)).within(seconds)])
	assert_eq(player.get_motion(), Player.Motion.CLIMB, "she is on the ladder")


## She is there when the stage begins, or has just come there in it, and Story calls the drought.
func _stay_and_go_on(title: String, stage: int, route: Array[WalkStep]) -> void:
	_set_stage(stage)
	await wait_physics_frames(3)
	assert_eq(WaterSystem.get_state(), DROUGHT, title + ": Story calls the drought")
	assert_true(WaterSystem.is_moving(), title)
	var stay: WalkStep = WalkStep.wait_until(func() -> bool: return not WaterSystem.is_moving())
	var result: WalkResult = await walker.walk(_with([stay], route))
	gut.p("%s: %s" % [title, result.describe()])
	assert_true(result.is_ok(), "%s: %s" % [title, result.describe()])
	if not result.is_ok():
		return
	assert_lt(result.under_water_s, BALANCE.air_s, title + ": her air lasts")
	assert_eq(result.zones[-1], 5, title + ": she is in the passage")
	assert_eq(QuestState.get_stage(), 4, title)


func _end_bridge_to_passage() -> Array[WalkStep]:
	return _with([WalkStep.to(END_BRIDGE)], _with(end_bridge_to_canal_stair(), _with(
		canal_stair_to_wheel(), _with(wheel_to_brickwork(), through_the_gap()))))


## Along the bed of the canal from this place.
func _bed_to_passage(from_z: float) -> Array[WalkStep]:
	var result: Array[WalkStep] = []
	for place: Vector3 in [
		Vector3(0.65, BED_Y, 19.0), Vector3(0.65, BED_Y, 1.0), Vector3(0.65, BED_Y, -4.6), Vector3(0.0, BED_Y, -16.5),
		Vector3(-1.9, BED_Y, -18.3), Vector3(-1.9, BED_Y, -23.2), Vector3(0.0, BED_Y, -24.7)] as Array[Vector3]:
		if place.z < from_z - 0.5:
			result.append(WalkStep.to(place))
	return _with(result, through_the_gap())


func _with(first: Array[WalkStep], rest: Array[WalkStep]) -> Array[WalkStep]:
	var result: Array[WalkStep] = first.duplicate()
	result.append_array(rest)
	return result
