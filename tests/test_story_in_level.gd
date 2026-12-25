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


## Answer 5 of the owner. In stage 4 she lifts the water at the gates and leaves by the upper
## walkway, whose door cannot be opened from the hall. The drought opens the passage again, and
## she comes to the gates a second time.
func test_whoever_leaves_the_sluice_in_her_own_surge_gets_back_to_it() -> void:
	WaterSystem.set_state_immediately(DROUGHT)
	QuestState.begin_stage(4)
	player.place_at(Vector3(5.0, PLATFORM_Y, -86.0))
	var wheel: Interactable = level.find_child("ControlSurge", true, false).get_node("Interactable") as Interactable
	await _go_on([
		WalkStep.to(Vector3(4.6, PLATFORM_Y, -93.0)), WalkStep.use(wheel), WalkStep.wait_until(_stands_still)])
	assert_eq(WaterSystem.get_state(), SURGE)

	var to_hall: Array[WalkStep] = [WalkStep.to(Vector3(5.2, PLATFORM_Y, -84.0))]
	to_hall.append_array(platform_to_hall())
	# At the door, which is still shut, she waits for a while.
	to_hall.insert(to_hall.size() - 3, WalkStep.wait(10.0))
	await _go_on(to_hall.slice(0, -3))
	assert_eq(WaterSystem.get_state(), SURGE, "on the walkway nothing changes")
	assert_false((level.find_child("DoorToHall", true, false) as OneWayDoor).is_open())
	await _go_on(to_hall.slice(-3))
	assert_eq(WaterSystem.get_state(), DROUGHT, "in the hall the water falls")
	assert_true(WaterSystem.is_moving())

	var back: Array[WalkStep] = [
		WalkStep.to(Vector3(2.7, MIDDLE_TIER_Y, -11.0)), WalkStep.to(Vector3(-2.7, MIDDLE_TIER_Y, -11.0)),
		WalkStep.to(Vector3(-2.7, MIDDLE_TIER_Y, -19.5)), WalkStep.wait_until(_stands_still),
		WalkStep.climb_down(rungs(FAR_LONG_LADDER)), WalkStep.to(Vector3(-4.2, QUAY_Y, -21.4)),
		WalkStep.to(Vector3(-4.2, QUAY_Y, -20.3)), WalkStep.to(Vector3(-1.9, BED_Y, -20.3)),
		WalkStep.to(Vector3(0.0, BED_Y, -24.7))]
	back.append_array(through_the_gap())
	back.append_array(passage_to_sluice(-27.6))
	back.append(WalkStep.to(Vector3(4.6, PLATFORM_Y, -90.0)))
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


func _stands_still() -> bool:
	return not WaterSystem.is_moving()


func _on_stage_changed(stage: int) -> void:
	_stages.append(stage)


func _on_line_began(id: StringName) -> void:
	_heard.append(id)
