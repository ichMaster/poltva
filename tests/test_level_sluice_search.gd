extends LevelWalkTest
## The search for Ostap in the whole level: the way from the passage through the tunnels beside the
## sluice hall to his room, the short way over the gangway that he opens, and from his room to both
## places of the last choice and to the stairs.

## The time for the choice, of which so much has to be left when she is there.
const TO_SPARE_S: float = 12.0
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


## The bolt is on the side of the room.
func test_the_short_way_is_shut_until_somebody_opens_it_from_the_room() -> void:
	var outside: Interactable = door.get_node("BoltedInside")
	var result: WalkResult = await walk(DROUGHT, Vector3(5.0, PLATFORM_Y, GANGWAY_Z), [
		WalkStep.to(Vector3(-6.6, PLATFORM_Y, GANGWAY_Z)), WalkStep.to(BEFORE_OSTAP)] as Array[WalkStep])
	assert_false(result.is_ok(), "the leaf stops her")
	assert_eq(result.failed_step, 1)
	assert_true(outside.only_tells and outside.enabled)
	result = await walk(DROUGHT, BEFORE_OSTAP, [
		WalkStep.to(Vector3(-8.3, PLATFORM_Y, GANGWAY_Z)),
		WalkStep.use(door.get_node("OpenFromInside") as Interactable),
		WalkStep.wait_until(door.is_open, 5.0).named("wait until the door is open"),
		WalkStep.to(Vector3(5.0, PLATFORM_Y, GANGWAY_Z)), WalkStep.to(BEFORE_OSTAP)] as Array[WalkStep])
	assert_true(result.is_ok(), result.describe())
	assert_false(outside.enabled, "and says nothing more")


func test_ostap_opens_it_when_he_has_told_about_the_dam() -> void:
	QuestState.learn(KeeperDoor.TOLD)
	var result: WalkResult = await walk(DROUGHT, BEFORE_OSTAP, [
		WalkStep.wait_until(door.is_open, 5.0).named("wait until the door is open"),
		WalkStep.to(Vector3(5.0, PLATFORM_Y, GANGWAY_Z))] as Array[WalkStep])
	assert_true(result.is_ok(), result.describe())


func test_it_is_open_at_once_after_a_failure_in_the_last_stage() -> void:
	QuestState.begin_stage(5)
	QuestState.report_failure(&"too_late")
	assert_true(door.is_open())


## The time runs from the crack of the dam. She walks and never runs.
func test_from_ostap_to_both_places_of_the_choice_in_time() -> void:
	QuestState.learn(KeeperDoor.TOLD)
	await walker.walk([WalkStep.wait_until(door.is_open, 5.0)] as Array[WalkStep])
	var to_platform: Array[WalkStep] = [
		WalkStep.to(Vector3(-8.0, PLATFORM_Y, GANGWAY_Z)), WalkStep.to(Vector3(3.6, PLATFORM_Y, GANGWAY_Z))]
	var places: Dictionary[String, Vector3] = {
		"the wheel of the old sluice": Vector3(5.3, PLATFORM_Y, -86.4),
		"the handle of the bell": Vector3(5.0, PLATFORM_Y, -84.0),
		"the first step of the stairs": Vector3(4.1, PLATFORM_Y, -77.2),
	}
	for place: String in places:
		var there: Array[WalkStep] = [WalkStep.to(Vector3(5.6, PLATFORM_Y, -91.0)), WalkStep.to(places[place])]
		var result: WalkResult = await walk(DROUGHT, BEFORE_OSTAP, to_platform + there)
		gut.p("%s: %.1f s" % [place, result.seconds])
		assert_true(result.is_ok(), result.describe())
		assert_lt(result.seconds, BALANCE.choice_time_s - TO_SPARE_S, place)


func _length_m(from: Vector3, route: Array[WalkStep]) -> float:
	var length: float = 0.0
	var last: Vector3 = from
	for step: WalkStep in route:
		length += last.distance_to(step.target)
		last = step.target
	return length
