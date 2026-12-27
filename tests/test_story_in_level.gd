extends LevelWalkTest
## What Story does while the real player walks through the real level: nobody can lose the way
## or come to a place too early, and what she sees is where the story says it is.

var _stages: Array[int] = []
var _heard: Array[StringName] = []
## The line about the brickwork, if the data does not have it yet.
var _made_up: bool = false


func before_all() -> void:
	if Lines.find(&"myroslava_bricks_01") == null:
		var line: Lines.Line = Lines.Line.new()
		line.id = &"myroslava_bricks_01"
		line.speaker = &"myroslava"
		line.text = "Рядок події, якого ще немає."
		line.audio = "res://audio/voice/myroslava_bricks_01.ogg"
		Lines._lines[line.id] = line
		_made_up = true


func after_all() -> void:
	if _made_up:
		Lines._lines.erase(&"myroslava_bricks_01")


func before_each() -> void:
	WaterSystem.set_state_immediately(WORKING)
	super()
	_stages.clear()
	_heard.clear()
	QuestState.stage_changed.connect(_on_stage_changed)
	VoicePlayer.line_began.connect(_on_line_began)


func after_each() -> void:
	QuestState.stage_changed.disconnect(_on_stage_changed)
	VoicePlayer.line_began.disconnect(_on_line_began)
	VoicePlayer.break_off()
	super()
	QuestState.start_level(Transform3D.IDENTITY)


## Answer 5 of the owner. In stage 4 she leaves by the upper walkway, whose door cannot be opened from
## the hall. Nothing but the story moves the water, so the way through the passage stays open, and she
## comes to the gates a second time.
func test_whoever_leaves_the_sluice_by_the_walkway_gets_back_to_it() -> void:
	WaterSystem.set_state_immediately(DROUGHT)
	QuestState.begin_stage(4)
	player.place_at(Vector3(5.2, PLATFORM_Y, -84.0))
	await _go_on(platform_to_hall())
	assert_eq(WaterSystem.get_state(), DROUGHT)
	assert_false(WaterSystem.is_moving())

	var back: Array[WalkStep] = [
		WalkStep.to(Vector3(2.7, MIDDLE_TIER_Y, -11.0)), WalkStep.to(Vector3(-2.7, MIDDLE_TIER_Y, -11.0)),
		WalkStep.to(Vector3(-2.7, MIDDLE_TIER_Y, -19.5)),
		WalkStep.climb_down(rungs(FAR_LONG_LADDER)), WalkStep.to(Vector3(-4.2, QUAY_Y, -21.4)),
		WalkStep.to(Vector3(-4.2, QUAY_Y, -20.3)), WalkStep.to(Vector3(-1.9, BED_Y, -20.3)),
		WalkStep.to(Vector3(0.0, BED_Y, -24.7))]
	back.append_array(through_the_gap())
	back.append_array(passage_to_sluice(-27.6))
	# Round the wheel of the old sluice.
	back.append_array([WalkStep.to(Vector3(5.5, PLATFORM_Y, -82.0)), WalkStep.to(Vector3(5.4, PLATFORM_Y, -91.0))])
	await _go_on(back)
	assert_eq(QuestState.get_stage(), 4)
	assert_eq(WaterSystem.get_state(), DROUGHT)


## The water takes 40 s to fall, and the checkpoint behind the brickwork does not count before
## it stands. Whoever stands at the canal when it begins is through long before that.
func test_whoever_runs_ahead_of_the_falling_water_is_in_stage_4_at_the_sluice_all_the_same() -> void:
	player.place_at(Vector3(0.0, -1.2, -20.0))
	QuestState.begin_stage(3)
	var ahead: Array[WalkStep] = [
		WalkStep.wait_until(func() -> bool: return WaterSystem.get_height() < -0.45),
		WalkStep.to(Vector3(0.0, BED_Y, -24.7))]
	ahead.append_array(through_the_gap())
	for place: Vector3 in PASSAGE:
		ahead.append(WalkStep.run_to(place).at_any_height())
	await _go_on(ahead.slice(0, -1))
	assert_eq(_stages, [3] as Array[int], "the checkpoint has not counted")
	assert_true(WaterSystem.is_moving())
	await _go_on(ahead.slice(-1))
	await wait_physics_frames(2)
	assert_eq(_stages, [3, 4] as Array[int])
	QuestState.report_failure(&"hits")
	await wait_physics_frames(3)
	assert_almost_eq(player.global_position, Vector3(0.0, BED_Y, -28.0), Vector3.ONE * 0.1)
	assert_eq(WaterSystem.get_height(), WaterSystem.level_of(DROUGHT))
	assert_false(player.is_under_water())


func test_on_the_way_through_the_canal_bed_she_speaks_before_the_opening() -> void:
	WaterSystem.set_state_immediately(DROUGHT)
	QuestState.begin_stage(3)
	player.place_at(STAIR_TOP)
	await _go_on(canal_stair_to_wheel())
	assert_does_not_have(_heard, &"myroslava_bricks_01")
	await _go_on(wheel_to_brickwork())
	assert_has(_heard, &"myroslava_bricks_01")
	assert_eq(_stages, [3] as Array[int])
	var after: Array[WalkStep] = through_the_gap()
	after.append(WalkStep.to(PASSAGE[1]))
	await _go_on(after)
	assert_eq(_stages, [3, 4] as Array[int])
	assert_eq(_heard.count(&"myroslava_bricks_01"), 1)


## With her own feet: only a floor on which she walks counts, and the long ladder leads past the lowest
## tier. Hanging on it at the height of that tier or falling past it is not enough.
func test_only_the_floors_on_which_she_walks_count_as_visited() -> void:
	QuestState.begin_stage(2)
	player.place_at(END_BRIDGE)
	var long_ladder: Rungs = rungs(LONG_LADDER)
	await _go_on([
		WalkStep.to(Vector3(-4.3, QUAY_Y, 21.7)), WalkStep.to(Vector3(-4.1, QUAY_Y, 20.2)),
		WalkStep.to(Vector3(-4.3, QUAY_Y, 21.7)), WalkStep.to(END_BRIDGE)])
	assert_eq(_get_visited(), [&"quay"] as Array[StringName])
	for time: int in 4:
		await _go_on([WalkStep.climb_up(long_ladder), WalkStep.climb_down(long_ladder)])
	assert_does_not_have(_get_visited(), &"tier_1", "she has climbed past it eight times")

	var hangs: Callable = func() -> bool: return player.get_motion() == Player.Motion.CLIMB
	player.place_at(Vector3(-3.4, LOWEST_TIER_Y, 21.4))
	Input.action_press(&"move_forward")
	await wait_until(hangs, 5.0)
	Input.action_release(&"move_forward")
	assert_true(hangs.call(), "she has taken hold of it")
	await wait_physics_frames(roundi(BALANCE.floor_counts_after_s * 60.0) + 60)
	assert_true(hangs.call())
	assert_almost_eq(player.global_position.y, LOWEST_TIER_Y, 0.6)
	assert_does_not_have(_get_visited(), &"tier_1", "nor does it help to hang there")

	for time: int in 5:
		player.place_at(Vector3(-7.9, TOP_TIER_Y, 21.4))
		await wait_physics_frames(3)
		assert_false(player.is_on_ground(), "she falls")
		await _go_on([WalkStep.wait_until(player.is_on_ground, 5.0)])
		assert_almost_eq(player.global_position.y, QUAY_Y, 0.05, "she has fallen past all tiers")
	assert_does_not_have(_get_visited(), &"tier_1")
	assert_does_not_have(_get_visited(), &"tier_3")

	await _go_on([
		WalkStep.to(Vector3(-7.9, QUAY_Y, 19.0)), WalkStep.to(Vector3(-7.9, QUAY_Y, -0.8)),
		WalkStep.climb_up(rungs(Vector3(-7.42, QUAY_Y, -0.8))), WalkStep.wait(BALANCE.floor_counts_after_s)])
	assert_has(_get_visited(), &"tier_1", "on the left gallery")


## The bell that rings on arrival is heard on the way through the tunnel, more than once.
func test_the_bell_calls_her_on_the_way_to_the_guard() -> void:
	var rings: Array[float] = []
	var count_ring: Callable = func(_duration: float) -> void: rings.append(player.global_position.z)
	QuestState.bell_rang.connect(count_ring)
	player.place_at(START)
	await _go_on([WalkStep.to(Vector3(0.0, QUAY_Y, 36.0)), WalkStep.to(Vector3(0.0, QUAY_Y, 27.6))])
	QuestState.bell_rang.disconnect(count_ring)
	gut.p("it rang when she was at z %s" % [rings])
	assert_between(rings.size(), 2, 3)
	assert_gt(rings[0], 80.0, "near the beginning")
	assert_eq(QuestState.get_stage(), 2)


# What the tests share


func _go_on(route: Array[WalkStep]) -> void:
	var result: WalkResult = await walker.walk(route)
	assert_true(result.is_ok(), result.describe())


func _get_visited() -> Array[StringName]:
	var save: SaveGame = SaveGame.new()
	(level.get_node("Story") as Story)._floors.write_to(save)
	return save.floors_visited


func _stands_still() -> bool:
	return not WaterSystem.is_moving()


func _on_stage_changed(stage: int) -> void:
	_stages.append(stage)


func _on_line_began(id: StringName) -> void:
	_heard.append(id)
