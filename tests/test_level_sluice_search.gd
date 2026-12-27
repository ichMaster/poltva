extends LevelWalkTest
## The search for Ostap in the whole level: the way from the passage through the tunnels beside the
## sluice hall to his hut, the short way over the gangway that he opens when the dam cracks, and from the
## gallery from which she sees it to both places of the last choice, the handle of the bell and the wheel of
## the sluice, and to the stairs.

## The time for the choice, of which so much has to be left when she has rung or has opened the sluice.
const TO_SPARE_S: float = 10.0
## The walk to the wheel and the turning take no more than this share of the time for the choice.
const WHEEL_SHARE: float = 0.6
## She looks at the dam for so long before she turns away.
const STANDS_S: float = 2.0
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
	assert_between(_length_m(Vector3(0.1, BED_Y, -75.5), route), 90.0, 130.0, "metres")
	assert_false(door.is_open())


## The bolt is on the side of the room, and does not give way to her either.
func test_the_short_way_is_shut_from_both_sides_until_the_dam_cracks() -> void:
	QuestState.begin_stage(4)
	var outside: Interactable = door.get_node("BoltedInside")
	var inside: Interactable = door.get_node("StuckInside")
	var result: WalkResult = await walk(DROUGHT, Vector3(5.0, PLATFORM_Y, GANGWAY_Z), [
		WalkStep.to(Vector3(-6.6, PLATFORM_Y, GANGWAY_Z)), WalkStep.to(BEFORE_OSTAP)] as Array[WalkStep])
	assert_false(result.is_ok(), "the leaf stops her")
	assert_eq(result.failed_step, 1)
	QuestState.learn(Story.DAM_WILL_BREAK)
	result = await walk(DROUGHT, BEFORE_OSTAP, [
		WalkStep.to(Vector3(-8.3, PLATFORM_Y, GANGWAY_Z)), WalkStep.to(Vector3(-6.6, PLATFORM_Y, GANGWAY_Z))] as Array[WalkStep])
	assert_false(result.is_ok(), "nor does she get out")
	assert_eq(result.failed_step, 1)
	assert_false(door.is_open(), "he has told her about the dam, and it holds still")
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


func test_it_opens_when_the_dam_cracks() -> void:
	QuestState.begin_stage(4)
	QuestState.learn(Story.DAM_WILL_BREAK)
	QuestState.begin_stage(5)
	await wait_physics_frames(2)
	var sound: AudioStreamPlayer3D = door.get_node("Sound")
	assert_false(sound.playing, "she sees the dam break first")
	await wait_seconds(BALANCE.keeper_door_waits_s)
	assert_true(sound.playing)
	assert_false(door.is_open(), "it takes its time")
	var result: WalkResult = await walk(DROUGHT, BEFORE_OSTAP, [
		WalkStep.wait_until(door.is_open, 5.0).named("wait until the door is open"),
		WalkStep.to(Vector3(5.0, PLATFORM_Y, GANGWAY_Z)), WalkStep.to(BEFORE_OSTAP)] as Array[WalkStep])
	assert_true(result.is_ok(), result.describe())
	for text: String in ["BoltedInside", "StuckInside"]:
		assert_false((door.get_node(text) as Interactable).enabled, "%s says nothing more" % text)


## In a loaded game too: it brings everything back as a failure does.
func test_it_is_open_at_once_after_a_failure_in_the_last_stage() -> void:
	QuestState.checkpoint_restored.emit(4, player.global_transform)
	assert_false(door.is_open(), "not in the stage before")
	QuestState.checkpoint_restored.emit(QuestState.LAST_STAGE, player.global_transform)
	assert_true(door.is_open())
	assert_false((door.get_node("Sound") as AudioStreamPlayer3D).playing, "without a sound")


## The time runs from the crack of the dam, which she sees from the gallery. The door opens before her.
func test_from_the_gallery_to_both_places_of_the_choice_in_time(gait: WalkStep.Gait = use_parameters([
		WalkStep.Gait.WALK, WalkStep.Gait.RUN])) -> void:
	var how: String = "running" if gait == WalkStep.Gait.RUN else "walking"
	QuestState.begin_stage(QuestState.LAST_STAGE)
	var stands: Array[WalkStep] = [WalkStep.wait(STANDS_S)]
	var over_gangway: Array[WalkStep] = LastWays.gallery_to_ostap(gait) + ([
		WalkStep.to(Vector3(-8.0, PLATFORM_Y, GANGWAY_Z), gait), WalkStep.to(Vector3(3.6, PLATFORM_Y, GANGWAY_Z), gait),
		WalkStep.to(Vector3(5.6, PLATFORM_Y, -91.0), gait)] as Array[WalkStep])
	var routes: Dictionary[String, Array] = {
		"the wheel of the sluice": stands + LastWays.gallery_to_wheel(gait),
		"the handle of the bell": stands + over_gangway + ([WalkStep.to(Vector3(5.0, PLATFORM_Y, -84.0), gait)] as Array[WalkStep]),
		"the first step of the stairs": stands + over_gangway + ([WalkStep.to(Vector3(4.1, PLATFORM_Y, -77.2), gait)] as Array[WalkStep]),
	}
	for place: String in routes:
		# The time begins anew for each of them, and she stands where a failure leads back to.
		QuestState.report_failure(&"restart")
		await wait_physics_frames(2)
		assert_almost_eq(player.global_position, LastWays.FAR_GALLERY, Vector3.ONE * 0.05)
		var result: WalkResult = await walker.walk(routes[place] as Array[WalkStep])
		var seconds: float = result.seconds + (BALANCE.old_wheel_turn_s if place.contains("wheel") else 0.0)
		gut.p("%s, %s: %.1f s, with %.1f s of looking and with the turning %.1f s" % [
			place, how, result.seconds - STANDS_S, STANDS_S, seconds])
		assert_true(result.is_ok(), result.describe())
		assert_lt(seconds, BALANCE.choice_time_s - TO_SPARE_S, place)
		if place.contains("wheel"):
			assert_almost_eq(player.global_position.y, 6.2, 0.1, "on the balcony")
			assert_lt(seconds, WHEEL_SHARE * BALANCE.choice_time_s, place)


## From beside him, if the dam has cracked although she has not gone up.
func test_from_ostap_to_the_wheel_in_time() -> void:
	var result: WalkResult = await walk(DROUGHT, BEFORE_OSTAP, LastWays.to_wheel())
	gut.p("the wheel of the sluice: %.1f s" % result.seconds)
	assert_true(result.is_ok(), result.describe())
	assert_lt(result.seconds + BALANCE.old_wheel_turn_s, WHEEL_SHARE * BALANCE.choice_time_s, "with the turning")


func _length_m(from: Vector3, route: Array[WalkStep]) -> float:
	var length: float = 0.0
	var last: Vector3 = from
	for step: WalkStep in route:
		length += last.distance_to(step.target)
		last = step.target
	return length
