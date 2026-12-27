extends LevelWalkTest
## The flood after the choice while it rises, in the whole level and with the real player: she stays in a
## room as long as the water lets her and longer, leaves then by the way that is open at that moment, and
## comes to the dry landing of the stairs before her air is used up. While the water stands at a height:
## test_level_sluice_flood.gd. The rooms and the ways are in sluice_ways.gd.

const LANDING: Vector3 = SluiceWays.LANDING
const EYES_WET_S: float = 1.0
## So long after the water has covered her eyes she only begins to leave.
const LATE_S: float = 10.0
## In these rooms, and only there, the water may close the way out before her. In the first two she waits
## for some seconds until she can go on, and from the bank by the dam it carries her over the wall.
const MAY_HOLD_HER: Array[StringName] = [&"machine", &"porch", &"bank by the dam"]
## Before, while and after the window between the machine chamber and the valves holds her.
const AT_WINDOW_M: Array[float] = [3.1, 3.2, 3.3, 3.4, 3.5, 3.6, 3.7, 3.8, 3.9, 4.0]
## About these heights the water closes the ways out of the machine chamber while there is still air below its
## ceiling.
const CLOSING_M: Array[float] = [4.4, 4.5, 4.6, 4.7, 4.8, 4.9, 5.0]
## Whoever is in the hut of Ostap when the water takes it leaves its place at these heights: at once, while the
## water stands about the planks of the gangway, over them, below the gallery, and at the end.
const AT_HUT_M: Array[float] = [2.55, 2.7, 2.9, 3.1, 3.5, 4.0, 4.5, 4.8, 5.0, INF]

var ways: SluiceWays
var failures: int = 0


## The people of the station never come to these rooms, and without them the tests take less time.
func before_each() -> void:
	super()
	level.get_node("Story").free()
	level.get_node("CrowdDirector").free()
	ways = SluiceWays.new(self)
	player.player_failed.connect(func(_cause: StringName) -> void: failures += 1)


func after_each() -> void:
	QuestState.start_level(Transform3D.IDENTITY)
	super()


## From every corner of the rooms that the water fills up to their ceilings.
func test_who_leaves_a_low_room_late_gets_out(room: StringName = use_parameters(
		[&"service", &"machine", &"store", &"drain", &"entry"])) -> void:
	for place: Vector3 in _places_in_a_surge(room):
		await _stay_and_leave(room, place, INF)


## The other rooms are high enough to float in. She leaves when the hall is full.
func test_who_leaves_another_room_late_gets_out(room: StringName = use_parameters(
		[&"walkway", &"walkway branch", &"before the leaf", &"settling landing", &"settling", &"keepers", &"pipe", &"lamps", &"valves", &"porch", &"end of the porch",
		&"near bank", &"near channel", &"channel before the gates", &"far bank", &"bank by the dam",
		&"channel behind the gates"])) -> void:
	await _stay_and_leave(room, _places_in_a_surge(room)[0], INF)


## The iron walkway is over her when the water has covered it.
func test_who_is_below_the_iron_walkway_gets_out(room: StringName = use_parameters(SluiceWays.UNDER_WALKWAY.keys())) -> void:
	var place: Vector3 = SluiceWays.UNDER_WALKWAY[room]
	place.y = BALANCE.water_level_surge_m - BALANCE.swim_from_m - SluiceWays.AFLOAT_M
	await _stay_and_leave(room, place, INF)


## While the water is about as high as the iron walkway, it closes the way below it and opens the one onto it.
func test_who_is_before_the_leaf_gets_out_while_the_water_passes_the_walkway(
		at_m: float = use_parameters([2.52, 2.57, 2.6, 2.66, 2.71, 2.8, 3.0, 3.5, 3.9])) -> void:
	var places: Array[Vector3] = _places_in_a_surge(&"before the leaf")
	for place: Vector3 in [places[0], places[-1]] as Array[Vector3]:
		var escape: SluiceWays.Escape = await _stay_and_leave(&"before the leaf", place, at_m)
		assert_lt(escape.under_water_s, EYES_WET_S, "with her eyes above the water, from %.1v" % place)


## The window to the valves does not let a swimmer in while the water stands between two heights. She floats
## before it with her eyes above the water, and it goes on rising and carries her in.
func test_who_comes_too_early_to_the_window_of_the_machine_chamber_gets_in(
		at_m: float = use_parameters(AT_WINDOW_M)) -> void:
	var escape: SluiceWays.Escape = await _stay_and_leave(&"machine", _place_in_machine_chamber(AT_WINDOW_M.find(at_m)), at_m)
	assert_lt(escape.under_water_s, EYES_WET_S, "in the open air all the time")


## The worst moment is the one in which the way out has just closed.
func test_who_leaves_the_machine_chamber_when_the_water_closes_it_gets_out(
		at_m: float = use_parameters(CLOSING_M)) -> void:
	await _stay_and_leave(&"machine", _place_in_machine_chamber(CLOSING_M.find(at_m)), at_m)


## The hut breaks under her, and she falls into the water. Everything around her there is solid no more.
func test_who_is_in_the_hut_when_the_water_takes_it_gets_out(at_m: float = use_parameters(AT_HUT_M)) -> void:
	var escape: SluiceWays.Escape = await _stay_and_leave(&"ostap", _place_in_hut(at_m), at_m)
	assert_lt(escape.under_water_s, EYES_WET_S, "in the open air")


func test_who_is_in_the_hut_after_the_truth_gets_out(at_m: float = use_parameters(AT_HUT_M)) -> void:
	var escape: SluiceWays.Escape = await _stay_and_leave(&"ostap", _place_in_hut(at_m), at_m, QuestState.TRUTH)
	assert_lt(escape.under_water_s, EYES_WET_S, "in the open air")


## The part of the gangway over the far bank stays, with its rails. When the water stands about its planks,
## whoever is on the bank by the dam swims through the place where the hut stood, and later over the wall.
func test_who_is_on_the_bank_by_the_dam_gets_out_at_any_height(
		at_m: float = use_parameters([2.55, 2.65, 2.9, 3.2, 3.5, 3.6])) -> void:
	var places: Array[Vector3] = _places_in_a_surge(&"bank by the dam")
	for place: Vector3 in [places[0], places[-1]] as Array[Vector3]:
		var escape: SluiceWays.Escape = await _stay_and_leave(&"bank by the dam", place, at_m)
		assert_eq(escape.under_water_s, 0.0, "with her eyes above the water all the time, from %.1v" % place)


# The ways


## One after another: in two corners, on the threshold of the porch, and in the middle.
func _place_in_hut(at_m: float) -> Vector3:
	var places: Array[Vector3] = [Vector3(-9.64, 3.45, -95.64), Vector3(-7.96, 3.45, -95.64), Vector3(-10.1, PLATFORM_Y, -94.85),
		Vector3(-8.7, PLATFORM_Y, -94.75)]
	return places[AT_HUT_M.find(at_m) % places.size()]


## One after another: the corners, the ledge and the floor below it.
func _place_in_machine_chamber(index: int) -> Vector3:
	var places: Array[Vector3] = _places_in_a_surge(&"machine")
	places.append_array([SluiceWays.LEDGES[&"machine"], SluiceWays.BELOW_LEDGES[&"machine"]])
	return places[index % places.size()]


## Where she can be in a room when she chooses.
func _places_in_a_surge(room: StringName) -> Array[Vector3]:
	QuestState.begin_stage(5)
	WaterSystem.set_state_immediately(SURGE)
	var places: Array[Vector3] = ways.places_in(room, BALANCE.water_level_surge_m, INF)
	assert_gt(places.size(), 1, "places in %s" % room)
	return places


## A new game in the last stage with the surge around her. She chooses, and the water rises. She stays until
## it stands at "at_m", until her eyes have been under it for LATE_S, or until the hall is full. The other
## times in the same level the water has taken the gangway and the hut before.
func _stay_and_leave(room: StringName, place: Vector3, at_m: float,
		choice: StringName = QuestState.SILENCE) -> SluiceWays.Escape:
	QuestState.start_level(Transform3D.IDENTITY)
	QuestState.begin_stage(5)
	WaterSystem.set_state_immediately(SURGE)
	player.place_at(place)
	var failed_before: int = failures
	QuestState.choose(choice)
	var wet_s: Array[float] = [0.0]
	var stay: WalkStep = WalkStep.wait_until(func() -> bool:
		wet_s[0] = wet_s[0] + WalkClock.STEP_S if player.is_under_water() else 0.0
		return wet_s[0] >= LATE_S or WaterSystem.get_sluice_height() >= minf(at_m, BALANCE.sluice_flood_full_m),
		BALANCE.sluice_flood_full_s + 10.0).named("stay in the rising water")
	var stayed: WalkResult = await walker.walk([stay])
	var title: String = "%s %.2v, left after %.1f s at %.2f m with her eyes under water for %.1f s" % [
		room, place, stayed.seconds, WaterSystem.get_sluice_height(), wet_s[0]]
	assert_true(stayed.is_ok(), "%s: %s" % [title, stayed.describe()])
	var escape: SluiceWays.Escape = await ways.leave(room)
	gut.p("%s: %s" % [title, escape.describe()])
	assert_true(escape.is_out, "%s: %s" % [title, escape.describe()])
	assert_eq(failures, failed_before, title + ": she does not drown")
	assert_gt(player.global_position.y, WaterSystem.get_height_at(LANDING), title + ": in the dry")
	for held_in: StringName in escape.held_in:
		assert_has(MAY_HOLD_HER, held_in, "%s: %s" % [title, escape.describe()])
	return escape
