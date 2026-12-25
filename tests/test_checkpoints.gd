extends LevelWalkTest
## The checkpoints in the real level: each one is reached on the route, and after a failure she
## stands there again in the water state of the checkpoint, with her eyes above the water.

const STATES: Array[WaterSystem.State] = [DROUGHT, WORKING, SURGE]
const TICKS_PER_S: int = 60
## Far from all checkpoints: the middle of the hall.
const ELSEWHERE: Vector3 = Vector3(5.0, MIDDLE_TIER_Y, 0.0)
const FAR_SLUICE_RUNGS: Vector3 = Vector3(3.0, BED_Y, -88.0)

## The stages in the order in which they were reached, and where her feet were then.
var _reached: Array[int] = []
var _reached_at: Array[Vector3] = []
var _clock: WalkClock = WalkClock.new()


func before_each() -> void:
	WaterSystem.set_state_immediately(WORKING)
	super()
	player.place_at(START)
	QuestState.start_level(player.global_transform)
	QuestState.learn(&"water_mark_answered")
	_reached.clear()
	_reached_at.clear()
	QuestState.checkpoint_reached.connect(_on_checkpoint_reached)


func after_each() -> void:
	QuestState.checkpoint_reached.disconnect(_on_checkpoint_reached)
	super()


func test_stages_2_4_and_5_have_a_checkpoint() -> void:
	var stages: Array[int] = []
	for checkpoint: Checkpoint in _checkpoints():
		stages.append(checkpoint.stage)
	assert_eq(stages, [2, 4, 5] as Array[int])


## The way through the level with a failure after each checkpoint. She goes on from where she
## was put, so nothing holds her there.
func test_the_route_leads_through_every_checkpoint_and_a_failure_leads_back() -> void:
	WaterSystem.set_state_immediately(DROUGHT)
	await _go_on(tunnel_to_end_bridge())
	assert_eq(_reached, [2] as Array[int])
	assert_between(_reached_at[-1].z, 27.65, 28.85, "right behind the gate")
	await _fail_and_come_back(2, DROUGHT)

	var to_passage: Array[WalkStep] = [WalkStep.to(END_BRIDGE)]
	to_passage.append_array(end_bridge_to_canal_stair())
	to_passage.append_array(canal_stair_to_wheel())
	to_passage.append_array(wheel_to_brickwork())
	await _go_on(to_passage)
	assert_eq(_reached, [2] as Array[int], "not yet before the brickwork")
	var to_pool: Array[WalkStep] = through_the_gap()
	to_pool.append_array([WalkStep.to(PASSAGE[1]), WalkStep.to(PASSAGE[3])] as Array[WalkStep])
	await _go_on(to_pool)
	assert_eq(_reached, [2, 4] as Array[int])
	assert_between(_reached_at[-1].z, -28.0, -26.75, "right behind the gap")
	await _fail_and_come_back(4, DROUGHT)

	await _go_on(passage_to_sluice(-28.0))
	assert_eq(_reached, [2, 4, 5] as Array[int])
	assert_almost_eq(_reached_at[-1].y, PLATFORM_Y, 0.5, "at the head of the rungs")
	await _fail_and_come_back(5, DROUGHT)
	await _go_on(platform_to_hall())
	assert_eq(_reached, [2, 4, 5] as Array[int], "each of them once")


func test_she_comes_back_in_every_state_in_which_a_checkpoint_counts() -> void:
	for checkpoint: Checkpoint in _checkpoints():
		for state: WaterSystem.State in STATES:
			var title: String = "stage %d, %s" % [checkpoint.stage, WaterSystem.State.keys()[state]]
			QuestState.start_level(Transform3D(Basis.IDENTITY, START))
			WaterSystem.set_state_immediately(state)
			player.place_at(ELSEWHERE)
			await _seconds(0.1)
			player.place_at(checkpoint.get_place().origin)
			await _seconds(0.1)
			assert_eq(QuestState.get_stage(), checkpoint.stage if checkpoint.is_open_in(state) else 1, title)
			if not checkpoint.is_open_in(state):
				continue
			for later: WaterSystem.State in STATES:
				player.place_at(ELSEWHERE)
				WaterSystem.set_state_immediately(later)
				await _seconds(0.1)
				await _fail_and_come_back(checkpoint.stage, state, title)


## This is why a checkpoint can be closed: here she would drown again and again.
func test_a_place_that_floods_up_to_the_ceiling_is_closed() -> void:
	var flooded: Array[Array] = []
	for checkpoint: Checkpoint in _checkpoints():
		for state: WaterSystem.State in STATES:
			WaterSystem.set_state_immediately(state)
			player.place_at(checkpoint.get_place().origin)
			await _seconds(2.0)
			if player.is_under_water():
				flooded.append([checkpoint.stage, state])
				assert_false(checkpoint.is_open_in(state), "stage %d" % checkpoint.stage)
	assert_eq(flooded, [[4, SURGE]] as Array[Array])


# Nobody passes by


## In the section through the middle of the first two there is no place for her, not even
## crouched, that lies outside of the checkpoint.
func test_nobody_passes_by_in_the_chamber_and_in_the_passage() -> void:
	await wait_physics_frames(2)
	for stage: int in [2, 4]:
		var checkpoint: Checkpoint = _checkpoint(stage)
		var bounds: AABB = _bounds(checkpoint)
		var free: Array[Vector3] = _free_places_around(Vector3(
				checkpoint.get_place().origin.x, checkpoint.get_place().origin.y + 0.7, bounds.get_center().z))
		gut.p("stage %d: %d places in the section" % [stage, free.size()])
		assert_gt(free.size(), 40)
		for place: Vector3 in free:
			if not bounds.has_point(place):
				fail_test("stage %d can be passed by at %.2v" % [stage, place])
				break


## The platform as a whole is the checkpoint, so it does not matter which way leads there.
func test_every_way_onto_the_platform_leads_into_the_checkpoint() -> void:
	var from_channel: Array[WalkStep] = [WalkStep.climb_up(rungs(SLUICE_RUNGS))]
	var from_gates: Array[WalkStep] = [WalkStep.climb_up(rungs(FAR_SLUICE_RUNGS))]
	var from_walkway: Array[WalkStep] = [WalkStep.to(Vector3(4.1, PLATFORM_Y, -77.6))]
	for state: WaterSystem.State in STATES:
		var y: float = maxf(BED_Y, WaterSystem.level_of(state) - BALANCE.swim_from_m)
		await _reach_platform(state, Vector3(1.5, y, -77.6), from_channel)
		await _reach_platform(state, Vector3(1.5, y, -89.5), from_gates)
		await _reach_platform(state, Vector3(4.1, MIDDLE_TIER_Y, -71.0), from_walkway)


# Moving water


func test_it_counts_when_the_water_has_stopped_and_not_before() -> void:
	WaterSystem.request_state(DROUGHT)
	player.place_at(Vector3(0.0, QUAY_Y, 32.0))
	await _go_on([WalkStep.to(_checkpoint(2).get_place().origin), WalkStep.wait_until(_has_nearly_stopped)])
	assert_eq(_reached, [] as Array[int], "the water still moves")
	await _go_on([WalkStep.wait(1.0)])
	assert_false(WaterSystem.is_moving())
	assert_eq(_reached, [2] as Array[int])
	await _fail_and_come_back(2, DROUGHT)


func test_whoever_has_left_before_the_water_stops_has_to_come_again() -> void:
	WaterSystem.request_state(DROUGHT)
	player.place_at(Vector3(0.0, QUAY_Y, 32.0))
	await _go_on([WalkStep.to(END_BRIDGE), WalkStep.wait_until(_stands_still)])
	assert_eq(_reached, [] as Array[int])
	await _go_on([WalkStep.to(Vector3(0.0, QUAY_Y, 27.5))])
	assert_eq(_reached, [2] as Array[int])


func test_before_pool_a_she_can_wait_for_the_water_to_fall() -> void:
	WaterSystem.request_state(DROUGHT)
	await _go_on([WalkStep.wait(25.0)])
	player.place_at(Vector3(0.0, BED_Y, -27.8))
	await _go_on([WalkStep.to(PASSAGE[1]), WalkStep.to(Vector3(1.05, BED_Y, -35.0)), WalkStep.wait_until(_stands_still)])
	assert_eq(_reached, [4] as Array[int])
	await _fail_and_come_back(4, DROUGHT)


## The worst case. The checkpoint counted in the drought; then a surge floods the passage, and
## she stays there until it is full.
func test_a_surge_over_the_reached_checkpoint_of_stage_4() -> void:
	WaterSystem.set_state_immediately(DROUGHT)
	player.place_at(_checkpoint(4).get_place().origin)
	await _seconds(0.1)
	assert_eq(_reached, [4] as Array[int])
	WaterSystem.request_state(SURGE)
	await _go_on([WalkStep.wait_until(_stands_still)])
	assert_true(player.is_under_water(), "the passage is full")
	await _fail_and_come_back(4, DROUGHT)


## Worse: she came while the water still fell, so it had not counted yet, and then the surge
## begins. It must not count when the water stops above her.
func test_a_surge_over_the_checkpoint_of_stage_4_that_has_not_counted() -> void:
	player.place_at(_checkpoint(2).get_place().origin)
	await _seconds(0.1)
	WaterSystem.request_state(DROUGHT)
	await _go_on([WalkStep.wait(25.0)])
	player.place_at(_checkpoint(4).get_place().origin)
	await _go_on([WalkStep.wait(1.0)])
	WaterSystem.request_state(SURGE)
	await _go_on([WalkStep.wait_until(_stands_still), WalkStep.wait(0.5)])
	assert_true(player.is_under_water(), "the passage is full")
	assert_eq(_reached, [2] as Array[int])
	await _fail_and_come_back(2, WORKING)


## A failure stops the water. A checkpoint in which she has just failed must not count by that.
func test_a_failure_inside_a_checkpoint_while_the_water_moves() -> void:
	WaterSystem.set_state_immediately(DROUGHT)
	player.place_at(_checkpoint(2).get_place().origin)
	await _seconds(0.1)
	for stage: int in [4, 5]:
		WaterSystem.request_state(SURGE)
		player.place_at(_checkpoint(stage).get_place().origin)
		await _seconds(1.0)
		await _fail_and_come_back(2, DROUGHT, "failed in the one of stage %d" % stage)
	assert_eq(_reached, [2] as Array[int])


# What the tests share


## Walks on from where she is, in the water as it is.
func _go_on(route: Array[WalkStep]) -> void:
	var result: WalkResult = await walker.walk(route)
	assert_true(result.is_ok(), result.describe())


## Fails, and looks at her for a while where she comes back to. The water stands and she keeps
## still, so what holds after these seconds holds for good.
func _fail_and_come_back(stage: int, state: WaterSystem.State, title: String = "") -> void:
	var place: Transform3D = _checkpoint(stage).get_place()
	var name_of_test: String = "%s, back at stage %d" % [title, stage]
	QuestState.report_failure(&"hits")
	assert_eq(QuestState.get_stage(), stage, name_of_test)
	assert_eq(WaterSystem.get_state(), state, name_of_test)
	assert_false(WaterSystem.is_moving(), name_of_test)
	assert_almost_eq(-player.global_basis.z, -place.basis.z, Vector3.ONE * 0.01, name_of_test + ": the view")
	var under_water: int = 0
	_clock.speed_up()
	for tick: int in 3 * TICKS_PER_S:
		await get_tree().physics_frame
		under_water += 1 if player.is_under_water() else 0
	_clock.restore()
	assert_eq(under_water, 0, name_of_test + ": ticks with her eyes under water")
	var aside: Vector3 = (player.global_position - place.origin) * Vector3(1.0, 0.0, 1.0)
	assert_lt(aside.length(), 0.05, name_of_test + ": she is at the place")
	if WaterSystem.get_height() - place.origin.y > BALANCE.swim_from_m:
		assert_eq(player.get_motion(), Player.Motion.SWIM, name_of_test)
	else:
		assert_true(player.is_on_ground(), name_of_test + ": on the ground")
		assert_almost_eq(player.global_position.y, place.origin.y, 0.05, name_of_test)


func _reach_platform(state: WaterSystem.State, from: Vector3, route: Array[WalkStep]) -> void:
	player.place_at(ELSEWHERE)
	await _seconds(0.1)
	QuestState.start_level(Transform3D(Basis.IDENTITY, START))
	_reached.clear()
	var result: WalkResult = await walk(state, from, route)
	assert_true(result.is_ok(), result.describe())
	assert_eq(_reached, [5] as Array[int], "%s from %.1v" % [WaterSystem.State.keys()[state], from])


## Every place that she can get to from this one without leaving the section across the way:
## the middles of a crouched body, on a grid.
func _free_places_around(start: Vector3) -> Array[Vector3]:
	const CELL_M: float = 0.2
	var body: CapsuleShape3D = CapsuleShape3D.new()
	body.radius = BALANCE.body_radius_m
	body.height = BALANCE.crouch_height_m
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = body
	query.collision_mask = BodyProbe.GROUND_LAYERS
	var space: PhysicsDirectSpaceState3D = level.get_world_3d().direct_space_state
	var result: Array[Vector3] = []
	var seen: Dictionary[Vector2i, bool] = {Vector2i.ZERO: true}
	var open: Array[Vector2i] = [Vector2i.ZERO]
	while not open.is_empty() and result.size() < 5000:
		var cell: Vector2i = open.pop_back()
		var place: Vector3 = start + Vector3(cell.x, cell.y, 0.0) * CELL_M
		query.transform = Transform3D(Basis.IDENTITY, place)
		if not space.intersect_shape(query, 1).is_empty():
			continue
		result.append(place)
		for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
			if not seen.has(cell + step):
				seen[cell + step] = true
				open.append(cell + step)
	return result


func _bounds(checkpoint: Checkpoint) -> AABB:
	var shape: CollisionShape3D = checkpoint.get_node("Shape")
	var size: Vector3 = (shape.shape as BoxShape3D).size
	return AABB(shape.global_position - size * 0.5, size)


## In the order of their stages.
func _checkpoints() -> Array[Checkpoint]:
	var result: Array[Checkpoint] = []
	for node: Node in level.find_children("*", "Area3D", true, false):
		if node is Checkpoint:
			result.append(node as Checkpoint)
	result.sort_custom(func(a: Checkpoint, b: Checkpoint) -> bool: return a.stage < b.stage)
	return result


func _checkpoint(stage: int) -> Checkpoint:
	for checkpoint: Checkpoint in _checkpoints():
		if checkpoint.stage == stage:
			return checkpoint
	fail_test("no checkpoint for stage %d" % stage)
	return null


func _stands_still() -> bool:
	return not WaterSystem.is_moving()


func _has_nearly_stopped() -> bool:
	return WaterSystem.get_time_left() < 0.5


func _seconds(seconds: float) -> void:
	_clock.speed_up()
	for tick: int in roundi(seconds * TICKS_PER_S):
		await get_tree().physics_frame
	_clock.restore()


func _on_checkpoint_reached(stage: int) -> void:
	_reached.append(stage)
	_reached_at.append(player.global_position)
