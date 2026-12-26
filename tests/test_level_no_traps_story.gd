extends LevelWalkTest
## The rule of test_level_no_traps.gd while the story goes on. With stage 3 the water of the canal
## leaves, and she may be anywhere in the hall. She stays at the place until the water stands. Then she
## has to get to where the story goes on: through the opening in the brickwork into the passage.

## A ladder from the quay to the lowest tier.
const QUAY_LADDER: Vector3 = Vector3(7.42, QUAY_Y, 19.6)
## Behind the rungs at the hall end of the passage, a corridor that belongs to no zone.
const CORRIDOR: Vector3 = Vector3(-3.0, 3.1, -28.0)
const IN_PASSAGE: Vector3 = Vector3(0.8, FORD_Y, -50.0)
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
	await _stay_and_go_on("under the end bridge", _bed_to_passage(21.4))
	await _prepare(WORKING, Vector3(0.0, -BALANCE.swim_from_m, -25.8))
	await _stay_and_go_on("before the brickwork", _bed_to_passage(-25.8))


# On the ladders


func test_on_a_ladder_from_the_quay() -> void:
	await _prepare(WORKING, Vector3(8.3, QUAY_Y, 19.6))
	await _hang_on(QUAY_LADDER, 1.2)
	await _stay_and_go_on("below the lowest tier", _with([
		WalkStep.climb_down(rungs(QUAY_LADDER)), WalkStep.to(Vector3(8.3, QUAY_Y, 21.4))], _end_bridge_to_passage()))


func test_on_the_long_ladder() -> void:
	await _prepare(WORKING, Vector3(-4.2, QUAY_Y, 21.4))
	await _hang_on(LONG_LADDER, 2.0)
	await _stay_and_go_on("above the quay", _with([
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
	await _stay_and_go_on("in the middle of the canal", _bed_to_passage(5.6))
	assert_false(boat.is_crossing())
	assert_gt(hull.global_position.distance_to(berth), 5.0, "the boat is at the other jetty")


func test_in_the_boat_at_its_jetty() -> void:
	await _prepare(WORKING, (ferry().get_node("Hull") as Node3D).global_position + ON_BOARD)
	await _stay_and_go_on("at its jetty", _bed_to_passage(-2.0))


# In the passage


## In stage 4 she drops out of the corridor into the hall, and gets back through the opening: the water
## stays as it is.
func test_out_of_the_passage_by_the_corridor() -> void:
	await _prepare(DROUGHT, IN_PASSAGE, IN_PASSAGE)
	QuestState.set_checkpoint(4, Transform3D(Basis.IDENTITY, END_BRIDGE))
	await _walk("out", passage_to_hall_end(IN_PASSAGE.z))
	await _walk("along the corridor", [
		WalkStep.to(CORRIDOR), WalkStep.wait(5.0), WalkStep.to(CORRIDOR_BEND), WalkStep.to(CORRIDOR_END)])
	await _walk("through the brickwork into the hall", corridor_to_hall())
	assert_eq(WaterSystem.get_state(), DROUGHT)
	assert_false(WaterSystem.is_moving())
	var result: WalkResult = await _walk("and back", _with([
		WalkStep.to(Vector3(-4.2, QUAY_Y, -20.3)), WalkStep.to(Vector3(-1.9, BED_Y, -20.3))], _bed_to_passage(-20.3)))
	assert_eq(result.zones[-1], 5, "she is in the passage")


func _walk(title: String, route: Array[WalkStep]) -> WalkResult:
	var result: WalkResult = await walker.walk(route)
	assert_true(result.is_ok(), "%s: %s" % [title, result.describe()])
	return result


# The ways


## Puts her there as if she had come from the hall, or from another place. In stage 2 the story does
## nothing with the water.
func _prepare(state: WaterSystem.State, place: Vector3, came_from: Vector3 = END_BRIDGE) -> void:
	QuestState.set_checkpoint(2, Transform3D(Basis.IDENTITY, END_BRIDGE))
	WaterSystem.set_state_immediately(state)
	player.place_at(came_from)
	await wait_physics_frames(2)
	player.place_at(place)


## Climbs for so long and then holds on there.
func _hang_on(foot: Vector3, seconds: float) -> void:
	await walker.walk([WalkStep.climb_up(rungs(foot)).within(seconds)])
	assert_eq(player.get_motion(), Player.Motion.CLIMB, "she is on the ladder")


## She is there when the drought begins.
func _stay_and_go_on(title: String, route: Array[WalkStep]) -> void:
	QuestState.begin_stage(3)
	await wait_physics_frames(3)
	assert_eq(WaterSystem.get_state(), DROUGHT, title)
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
