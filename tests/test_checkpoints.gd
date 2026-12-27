extends LevelWalkTest
## The checkpoints in the real level: each one is reached on the route or by an event of the
## story, and after a failure she stands there again in the water state of the checkpoint, with
## her eyes above the water, nobody beside her and the way on before her.

const STATES: Array[WaterSystem.State] = [DROUGHT, WORKING, SURGE]
const TICKS_PER_S: int = 60
const GANGWAY_Z: float = -94.85
## Far from all checkpoints: the middle of the hall.
const ELSEWHERE: Vector3 = Vector3(5.0, MIDDLE_TIER_Y, 0.0)
const ENEMIES: PackedScene = preload("res://actors/enemies.tscn")
## On the route after each checkpoint: what she has to see from its place.
const NEXT_ON_THE_WAY: Dictionary[int, Vector3] = {
	2: Vector3(0.0, QUAY_Y + 0.5, 21.4), 3: Vector3(0.65, BED_Y + 0.5, -3.0),
	4: Vector3(0.1, BED_Y + 0.5, -33.0),
	# The dam, which cracks again. The one way is on her left, and the other on her right.
	5: Vector3(-1.0, 3.9, -100.3),
}
## The same from the places of the last stage after each choice: the walkway to the hall, and the tunnel.
const AFTER_CHOICE: Dictionary[StringName, Vector3] = {
	QuestState.TRUTH: Vector3(2.7, 6.1, -66.0), QuestState.SILENCE: Vector3(-23.9, 6.7, -76.0),
}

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


func test_every_stage_after_the_first_has_a_checkpoint() -> void:
	var stages: Array[int] = []
	var of_the_story: Array[int] = []
	for checkpoint: Checkpoint in _checkpoints():
		stages.append(checkpoint.stage)
		if checkpoint.begins_by_story:
			of_the_story.append(checkpoint.stage)
	assert_eq(stages, [2, 3, 4, 5] as Array[int])
	assert_eq(of_the_story, [3, 5] as Array[int])


## The way through the level with a failure after each checkpoint. She goes on from where she
## was put, so nothing holds her there.
func test_the_route_leads_through_every_checkpoint_and_a_failure_leads_back() -> void:
	WaterSystem.set_state_immediately(DROUGHT)
	await _go_on(tunnel_to_end_bridge())
	assert_eq(_reached, [2] as Array[int])
	assert_between(_reached_at[-1].z, 27.65, 28.85, "right behind the gate")
	await _fail_and_come_back(2, DROUGHT)

	QuestState.begin_stage(3)
	assert_eq(_reached, [2, 3] as Array[int])
	await _fail_and_come_back(3, DROUGHT)

	var to_passage: Array[WalkStep] = [WalkStep.to(END_BRIDGE)]
	to_passage.append_array(end_bridge_to_canal_stair())
	to_passage.append_array(canal_stair_to_wheel())
	to_passage.append_array(wheel_to_brickwork())
	await _go_on(to_passage)
	assert_eq(_reached, [2, 3] as Array[int], "not yet before the brickwork")
	var to_pool: Array[WalkStep] = through_the_gap()
	to_pool.append_array([WalkStep.to(PASSAGE[1]), WalkStep.to(PASSAGE[2]), WalkStep.to(PASSAGE[3])] as Array[WalkStep])
	await _go_on(to_pool)
	assert_eq(_reached, [2, 3, 4] as Array[int])
	assert_between(_reached_at[-1].z, -28.0, -26.75, "right behind the gap")
	await _fail_and_come_back(4, DROUGHT)

	await _go_on(passage_to_sluice(-28.0))
	assert_eq(_reached, [2, 3, 4] as Array[int], "the platform alone begins nothing")
	QuestState.begin_stage(5)
	await _fail_and_come_back(5, DROUGHT)
	# She has to be in the hall before the time for the choice is over.
	await _go_on(LastWays.gallery_to_ostap(WalkStep.Gait.RUN)
			+ ([WalkStep.run_to(Vector3(5.0, PLATFORM_Y, GANGWAY_Z)), WalkStep.run_to(Vector3(5.6, PLATFORM_Y, -91.0))] as Array[WalkStep])
			+ platform_to_hall())
	assert_eq(_reached, [2, 3, 4, 5] as Array[int], "each of them once")


## The sluice hall is under water after either choice, so the last stage has another place from then on,
## and each choice has its own: above the water, on the ground, with the way out before her. It begins
## nothing.
func test_after_the_choice_she_comes_back_above_the_flooded_hall(
		choice: StringName = use_parameters([QuestState.TRUTH, QuestState.SILENCE])) -> void:
	assert_eq(_all_checkpoints().filter(func(one: Checkpoint) -> bool: return not one.after_choice.is_empty()).size(), 2)
	var places: Array[Checkpoint] = _all_checkpoints().filter(
			func(one: Checkpoint) -> bool: return one.after_choice == String(choice))
	assert_eq(places.size(), 1)
	var place: Transform3D = places[0].get_place()
	assert_eq(places[0].stage, QuestState.LAST_STAGE)
	player.place_at(place.origin)
	await _seconds(0.2)
	assert_eq(_reached, [] as Array[int])
	QuestState.begin_stage(QuestState.LAST_STAGE)
	assert_true(QuestState.choose(choice))
	player.place_at(ELSEWHERE)
	QuestState.report_failure(&"hits")
	await _seconds(3.0)
	assert_eq(_reached, [QuestState.LAST_STAGE] as Array[int], "only by the crack")
	assert_eq(WaterSystem.get_state(), SURGE)
	assert_almost_eq(player.global_position, place.origin, Vector3.ONE * 0.05)
	assert_almost_eq(-player.global_basis.z, -place.basis.z, Vector3.ONE * 0.01)
	assert_true(player.is_on_ground())
	assert_gt(place.origin.y, WaterSystem.get_sluice_height(), "her feet are dry")
	_assert_sees(AFTER_CHOICE[choice], "the way out")


func test_the_places_of_the_story_begin_nothing_by_themselves() -> void:
	for state: WaterSystem.State in STATES:
		WaterSystem.set_state_immediately(state)
		for stage: int in [3, 5]:
			player.place_at(_checkpoint(stage).get_place().origin)
			await _seconds(0.2)
	assert_eq(_reached, [] as Array[int])


func test_she_comes_back_in_every_state_in_which_a_checkpoint_counts() -> void:
	for checkpoint: Checkpoint in _checkpoints():
		for state: WaterSystem.State in STATES:
			var title: String = "stage %d, %s" % [checkpoint.stage, WaterSystem.State.keys()[state]]
			QuestState.start_level(Transform3D(Basis.IDENTITY, START))
			WaterSystem.set_state_immediately(state)
			player.place_at(ELSEWHERE)
			await _seconds(0.1)
			player.place_at(checkpoint.get_place().origin)
			if checkpoint.begins_by_story:
				QuestState.begin_stage(checkpoint.stage)
			await _seconds(0.1)
			assert_eq(QuestState.get_stage(), checkpoint.stage if checkpoint.is_open_in(state) else 1, title)
			if not checkpoint.is_open_in(state):
				continue
			# Stages 3 and 5 begin in a drought, whatever the water was.
			var kept: WaterSystem.State = DROUGHT if checkpoint.begins_by_story else state
			for later: WaterSystem.State in STATES:
				player.place_at(ELSEWHERE)
				WaterSystem.set_state_immediately(later)
				await _seconds(0.1)
				await _fail_and_come_back(checkpoint.stage, kept, title)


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


# What she finds there


## The enemies go back to where they began too. None of them is near her in the first seconds,
## and nobody strikes her.
func test_no_enemy_waits_for_her_at_a_place() -> void:
	add_child_autofree(ENEMIES.instantiate())
	await wait_physics_frames(2)
	for checkpoint: Checkpoint in _checkpoints():
		var stage: int = checkpoint.stage
		WaterSystem.set_state_immediately(WORKING if stage == 2 else DROUGHT)
		QuestState.start_level(Transform3D(Basis.IDENTITY, START))
		QuestState.begin_stage(stage)
		QuestState.report_failure(&"restart")
		var nearest: float = INF
		_clock.speed_up()
		for tick: int in 4 * TICKS_PER_S:
			await get_tree().physics_frame
			for enemy: Node in get_tree().get_nodes_in_group(Enemy.GROUP):
				nearest = minf(nearest, (enemy as Node3D).global_position.distance_to(player.global_position))
		_clock.restore()
		gut.p("stage %d: no enemy nearer than %.1f m" % [stage, nearest])
		# When the dam has cracked, the guards run past her to the way out and do nothing to her.
		assert_gt(nearest, 3.0 if stage < QuestState.LAST_STAGE else BALANCE.guard_apart_m, "stage %d" % stage)
		assert_eq((player.get_node("Condition") as PlayerCondition).get_hits(), 0, "stage %d" % stage)


func test_from_each_place_she_sees_where_the_way_goes_on() -> void:
	WaterSystem.set_state_immediately(DROUGHT)
	for stage: int in NEXT_ON_THE_WAY:
		await _stand_at(stage)
		_assert_sees(NEXT_ON_THE_WAY[stage], "stage %d" % stage)


## She stands on the gallery and looks at the dam, as when it cracked. Neither way is before her more than the
## other one, and at a run she is at each of the two things long before the time is over.
func test_from_the_place_of_stage_5_both_ways_are_near() -> void:
	const AT_THE_HANDLE: Vector3 = Vector3(4.7, PLATFORM_Y, -83.6)
	QuestState.begin_stage(5)
	await _stand_at(5)
	var ahead: Vector3 = -player.global_basis.z
	assert_gt(ahead.angle_to(LastWays.TO_WHEEL[LastWays.UP_TO_GALLERY] - player.global_position), deg_to_rad(45.0), "the way to the wheel is on her left")
	assert_gt(ahead.angle_to(LastWays.TO_WHEEL[LastWays.UP_TO_GALLERY - 2] - player.global_position), deg_to_rad(45.0), "the stair to the porch is on her right")
	var over_gangway: Array[WalkStep] = LastWays.gallery_to_ostap(WalkStep.Gait.RUN) + ([
		WalkStep.run_to(Vector3(5.0, PLATFORM_Y, GANGWAY_Z)), WalkStep.run_to(Vector3(5.4, PLATFORM_Y, -91.0)),
		WalkStep.run_to(AT_THE_HANDLE)] as Array[WalkStep])
	var ways: Dictionary[String, Array] = {
		"the handle": over_gangway,
		"the wheel of the sluice": LastWays.gallery_to_wheel(WalkStep.Gait.RUN),
	}
	for goal: String in ways:
		await _stand_at(5)
		var result: WalkResult = await walker.walk(ways[goal])
		assert_true(result.is_ok(), result.describe())
		gut.p("at %s after %.1f s" % [goal, result.seconds])
		assert_lt(result.seconds, 0.4 * BALANCE.choice_time_s, "at %s" % goal)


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
	WaterSystem.request_state(SURGE)
	player.place_at(_checkpoint(4).get_place().origin)
	await _seconds(1.0)
	await _fail_and_come_back(2, DROUGHT, "failed in the one of stage 4")
	assert_eq(_reached, [2] as Array[int])


# What the tests share


## Walks on from where she is, in the water as it is.
func _go_on(route: Array[WalkStep]) -> void:
	var result: WalkResult = await walker.walk(route)
	assert_true(result.is_ok(), result.describe())


## Fails, and looks at her for a while where she comes back to. The water stands and she keeps
## still, so what holds after these seconds holds for good. Only in stage 5 the surge begins
## right away, and she stands above it.
func _fail_and_come_back(stage: int, state: WaterSystem.State, title: String = "") -> void:
	var place: Transform3D = _checkpoint(stage).get_place()
	var name_of_test: String = "%s, back at stage %d" % [title, stage]
	QuestState.report_failure(&"hits")
	assert_eq(QuestState.get_stage(), stage, name_of_test)
	assert_eq(WaterSystem.get_height(), WaterSystem.level_of(state), name_of_test)
	assert_eq(WaterSystem.get_state(), SURGE if stage == 5 else state, name_of_test)
	assert_eq(WaterSystem.is_moving(), stage == 5, name_of_test)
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


func _stand_at(stage: int) -> void:
	var place: Transform3D = _checkpoint(stage).get_place()
	player.place_at(place.origin, place.basis.get_euler().y)
	await wait_physics_frames(2)


## Whether a point is in the picture and nothing solid is before it.
func _assert_sees(point: Vector3, title: String) -> void:
	var camera: Camera3D = player.get_node("Camera") as Camera3D
	var in_view: Vector2 = camera.unproject_position(point) / camera.get_viewport().get_visible_rect().size
	assert_true(not camera.is_position_behind(point) and Rect2(0.05, 0.05, 0.9, 0.9).has_point(in_view),
			"%s is in the picture, at %.2v" % [title, in_view])
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			player.get_eyes(), point, BodyProbe.GROUND_LAYERS)
	var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(ray)
	if not hit.is_empty() and (hit["position"] as Vector3).distance_to(point) > 0.4:
		fail_test("%s is hidden behind %s" % [title, (hit["collider"] as Node).get_path()])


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


func _all_checkpoints() -> Array[Checkpoint]:
	var result: Array[Checkpoint] = []
	for node: Node in level.find_children("*", "Area3D", true, false):
		if node is Checkpoint:
			result.append(node as Checkpoint)
	return result


## Those that begin a stage, in their order. test_checkpoints_on_the_way.gd has the others.
func _checkpoints() -> Array[Checkpoint]:
	var result: Array[Checkpoint] = _all_checkpoints().filter(
		func(one: Checkpoint) -> bool: return one.after_choice.is_empty() and one.step == 0)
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
