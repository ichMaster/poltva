extends LevelWalkTest
## The search for Ostap in the whole level: the way from the passage over the platform and the gangway to the left
## bank and through the tunnels beside the sluice hall to his hut, the short way over the gangway that he opens when
## he has told her about the dam, and from the gangway, where she sees it break, to both places of the last choice,
## the handle of the bell and the wheel of the sluice, and to the stairs.

## The time for the choice, of which so much has to be left when she has rung or has opened the sluice.
const TO_SPARE_S: float = 10.0
## The time for the choice is at least so many times what the way takes at a walk, with the turning of the wheel.
## Whoever has gone wrong once still comes in time.
const TIME_SHARE: float = 1.7
## She looks at the dam and hears what Ostap shouts for so long before she turns away.
const STANDS_S: float = 4.0
const GANGWAY_Z: float = -94.85

var door: KeeperDoor


func before_each() -> void:
	super()
	# The people of the story would speak in the middle of a walk.
	level.get_node("Story").free()
	door = level.find_child("KeeperDoor", true, false) as KeeperDoor


func after_each() -> void:
	QuestState.start_level(Transform3D.IDENTITY)
	super()


## As in a drought, the only water in which she comes here for the first time.
func test_the_search_leads_from_the_passage_to_ostap() -> void:
	var route: Array[WalkStep] = sluice_to_settling() + through_settling() + settling_to_ostap()
	var result: WalkResult = await walk(DROUGHT, Vector3(0.1, BED_Y, -75.5), route)
	gut.p(result.describe())
	assert_true(result.is_ok(), result.describe())
	assert_eq(result.under_water_s, 0.0)
	assert_does_not_have(result.motions, Player.Motion.SWIM, "she wades")
	assert_between(_length_m(Vector3(0.1, BED_Y, -75.5), route), 135.0, 175.0, "metres")
	assert_false(door.is_open())


## The bolt is on the side of the room, and does not give way to her either.
func test_the_short_way_is_shut_from_both_sides_until_he_has_told_her_everything() -> void:
	QuestState.begin_stage(4)
	var outside: Interactable = door.get_node("BoltedInside")
	var inside: Interactable = door.get_node("StuckInside")
	var result: WalkResult = await walk(DROUGHT, Vector3(5.0, PLATFORM_Y, GANGWAY_Z), [
		WalkStep.to(Vector3(-6.6, PLATFORM_Y, GANGWAY_Z)), WalkStep.to(BEFORE_OSTAP)] as Array[WalkStep])
	assert_false(result.is_ok(), "the leaf stops her")
	assert_eq(result.failed_step, 1)
	for fact: StringName in [&"ostap_is_alive", &"ostap_rings_the_bell", &"ostap_made_the_drought"] as Array[StringName]:
		QuestState.learn(fact)
	result = await walk(DROUGHT, BEFORE_OSTAP, [
		WalkStep.to(Vector3(-8.3, PLATFORM_Y, GANGWAY_Z)), WalkStep.to(Vector3(-6.6, PLATFORM_Y, GANGWAY_Z))] as Array[WalkStep])
	assert_false(result.is_ok(), "nor does she get out")
	assert_eq(result.failed_step, 1)
	assert_false(door.is_open(), "he has not told her about the dam")
	for text: Interactable in [outside, inside] as Array[Interactable]:
		assert_true(text.only_tells and text.enabled)
		text.use(player)
	await wait_physics_frames(3)
	assert_false(door._is_opening)
	var way: Vector3 = inside.global_position - player.get_eyes()
	player.turn_to(atan2(-way.x, -way.z), atan2(way.y, Vector2(way.x, way.z).length()))
	await wait_physics_frames(3)
	var label: Label = player.get_node("Screen/Reach")
	assert_true(label.visible)
	assert_eq(label.text, "Засув. Не піддається", "without a key")


## With his last word. She does not have to wait for the crack.
func test_it_opens_when_he_has_told_her_that_the_dam_will_break() -> void:
	QuestState.begin_stage(4)
	QuestState.learn(Story.DAM_WILL_BREAK)
	await wait_physics_frames(2)
	var sound: AudioStreamPlayer3D = door.get_node("Sound")
	assert_false(sound.playing, "he goes to the bolt first")
	await wait_seconds(BALANCE.keeper_door_waits_s)
	assert_true(sound.playing)
	assert_false(door.is_open(), "it takes its time")
	var result: WalkResult = await walk(DROUGHT, BEFORE_OSTAP, [
		WalkStep.wait_until(door.is_open, 5.0).named("wait until the door is open"),
		WalkStep.to(Vector3(5.0, PLATFORM_Y, GANGWAY_Z)), WalkStep.to(BEFORE_OSTAP)] as Array[WalkStep])
	assert_true(result.is_ok(), result.describe())
	assert_eq(QuestState.get_stage(), 4)
	for text: String in ["BoltedInside", "StuckInside"]:
		assert_false((door.get_node(text) as Interactable).enabled, "%s says nothing more" % text)


## After a failure, and in a loaded game, which brings everything back in the same way. What he has told her counts,
## and not the stage.
func test_it_is_open_at_once_if_she_knows_it_already(is_loaded: bool = use_parameters([true, false])) -> void:
	if is_loaded:
		var save: SaveGame = SaveGame.new()
		save.stage = 4
		save.water = DROUGHT
		save.facts_known = [Story.DAM_WILL_BREAK] as Array[StringName]
		QuestState._to_load = save
		QuestState.start_level(player.global_transform)
	else:
		QuestState.begin_stage(4)
		QuestState.report_failure(&"hits")
		assert_false(door.is_open(), "he has not told her yet")
		QuestState.learn(Story.DAM_WILL_BREAK)
		QuestState.report_failure(&"hits")
	assert_eq(QuestState.get_stage(), 4)
	assert_true(door.is_open())
	await wait_seconds(BALANCE.keeper_door_waits_s + 0.2)
	assert_false((door.get_node("Sound") as AudioStreamPlayer3D).playing, "without a sound")


## The time runs from the crack of the dam, which she sees from the gangway. After a failure she stands there.
func test_from_the_gangway_to_both_places_of_the_choice_in_time(gait: WalkStep.Gait = use_parameters([
		WalkStep.Gait.WALK, WalkStep.Gait.RUN])) -> void:
	const CHECKPOINT: Vector3 = Vector3(-4.0, PLATFORM_Y, GANGWAY_Z)
	const OVER_THERE: Vector3 = Vector3(3.6, PLATFORM_Y, GANGWAY_Z)
	var how: String = "running" if gait == WalkStep.Gait.RUN else "walking"
	QuestState.learn(Story.DAM_WILL_BREAK)
	QuestState.begin_stage(QuestState.LAST_STAGE)
	var to_platform: Array[WalkStep] = [WalkStep.to(OVER_THERE, gait), WalkStep.to(Vector3(5.6, PLATFORM_Y, -91.0), gait)]
	var routes: Dictionary[String, Array] = {
		"the wheel of the sluice": LastWays.gangway_to_wheel(gait),
		"the wheel, first over the gangway and back": ([WalkStep.to(OVER_THERE, gait)] as Array[WalkStep]) + LastWays.gangway_to_wheel(gait),
		"the handle of the bell": to_platform + ([WalkStep.to(Vector3(5.0, PLATFORM_Y, -84.0), gait)] as Array[WalkStep]),
		"the first step of the stairs": to_platform + ([WalkStep.to(Vector3(4.1, PLATFORM_Y, -77.2), gait)] as Array[WalkStep]),
	}
	for place: String in routes:
		# The time begins anew for each of them, and she stands where a failure leads back to.
		QuestState.report_failure(&"restart")
		await wait_physics_frames(2)
		assert_almost_eq(player.global_position, CHECKPOINT, Vector3.ONE * 0.05)
		var result: WalkResult = await walker.walk(routes[place] as Array[WalkStep])
		var seconds: float = result.seconds + (BALANCE.old_wheel_turn_s if place.contains("wheel") else 0.0)
		gut.p("%s, %s: %.1f s, with the turning %.1f s, %.2f times in the time for the choice" % [
			place, how, result.seconds, seconds, BALANCE.choice_time_s / seconds])
		assert_true(result.is_ok(), result.describe())
		assert_lt(STANDS_S + seconds, BALANCE.choice_time_s - TO_SPARE_S, place)
		if not place.contains("back"):
			assert_gte(BALANCE.choice_time_s, STANDS_S + TIME_SHARE * seconds, place)
		if place.contains("wheel"):
			assert_almost_eq(player.global_position.y, 6.2, 0.1, "on the balcony")


## From beside him, if the dam has cracked although she has not gone out.
func test_from_ostap_to_the_wheel_in_time() -> void:
	var result: WalkResult = await walk(DROUGHT, BEFORE_OSTAP, LastWays.to_wheel())
	gut.p("the wheel of the sluice: %.1f s" % result.seconds)
	assert_true(result.is_ok(), result.describe())
	assert_gte(BALANCE.choice_time_s, TIME_SHARE * (result.seconds + BALANCE.old_wheel_turn_s), "with the turning")


func _length_m(from: Vector3, route: Array[WalkStep]) -> float:
	var length: float = 0.0
	var last: Vector3 = from
	for step: WalkStep in route:
		length += last.distance_to(step.target)
		last = step.target
	return length
