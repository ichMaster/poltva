extends GutTest
## Criterion 4.1, the part of Story: when the stages begin that no checkpoint begins, when the
## bell rings, and what is said at an event. The zones, the checkpoints and the characters are
## those of the level. For the player stands a Target that is put from place to place, so time
## passes quickly. What needs her feet is in test_story_in_level.gd.

const BALANCE: Balance = preload("res://data/balance.tres")
const STORY: PackedScene = preload("res://level/story/story.tscn")
const CHARACTERS: PackedScene = preload("res://actors/characters/characters.tscn")
const PARTS: Array[PackedScene] = [
	preload("res://level/zones/zone_1_tunnel.tscn"), preload("res://level/zones/zone_2_footbridge.tscn"),
	preload("res://level/zones/zone_3_hall.tscn"), preload("res://level/zones/zone_4_bell_room.tscn"),
	preload("res://level/zones/zone_5_passage.tscn"), preload("res://level/zones/zone_6_sluice.tscn"),
	preload("res://level/zones/zone_7_walkway.tscn"), preload("res://level/checkpoints.tscn"),
	CHARACTERS,
]
const DROUGHT: WaterSystem.State = WaterSystem.State.DROUGHT
const WORKING: WaterSystem.State = WaterSystem.State.WORKING
const SURGE: WaterSystem.State = WaterSystem.State.SURGE
const TICKS_PER_S: int = 60
## Two ticks: one for the order of the nodes, one for rounding.
const EXACT_S: float = 0.04
## By then Ostap has shouted that the dam is gone, and she has said what is left to her: two recordings of 12.3 s.
const CRACK_TOLD_S: float = 15.0

const START: Vector3 = Vector3(0.0, 3.1, 95.0)
const FOOTBRIDGE: Vector3 = Vector3(0.0, 0.3, 34.5)
## The option of the guard's question that is right in the working state.
const RIGHT_MARK: int = 1
const BEFORE_THE_GUARD: Vector3 = Vector3(0.0, 0.3, 31.5)
const IN_THE_HALL: Vector3 = Vector3(5.0, 5.6, 0.0)
const BELL_ROOM: Vector3 = Vector3(2.7, 5.6, 25.5)
const BESIDE_HNAT: Vector3 = Vector3(-4.7, 0.3, -19.0)
const PASSAGE: Vector3 = Vector3(0.0, -1.45, -50.0)
const PLATFORM: Vector3 = Vector3(5.5, 3.0, -84.0)
const BESIDE_OSTAP: Vector3 = Vector3(-8.9, 3.0, -94.9)
## On the gangway, and at its end before Ostap's door, where a wall stands before the hole in the dam.
const ON_GANGWAY: Vector3 = LastWays.ON_GANGWAY
const AT_HIS_DOOR: Vector3 = Vector3(-6.6, 3.0, -94.85)
const IN_THE_PORCH: Vector3 = Vector3(-11.0, 3.0, -94.85)
## The gallery above the porch, from which one sees the dam too, and a place on the way to it that is not on it.
const FAR_GALLERY: Vector3 = LastWays.FAR_GALLERY
const ABOVE_THE_PORCH: Vector3 = Vector3(-13.3, 5.3, -92.8)
const EYES_M: float = 1.6
const WALKWAY: Vector3 = Vector3(2.7, 5.6, -40.0)
const LANDING: Vector3 = Vector3(4.1, 5.6, -71.0)
## Before the wheel of the sluice, and far in the tunnel that leads away from it.
const AT_WHEEL: Vector3 = Vector3(-23.9, 6.2, -91.4)
const IN_THE_TUNNEL: Vector3 = Vector3(-23.9, 6.2, -50.0)
## The ramp from the sluice hall up to the walkway. It belongs to neither of them.
const RAMP: Vector3 = Vector3(4.1, 4.3, -70.0)
## A place on each floor of the settlement: the first two on the right side, the next ones on the left.
const FLOORS: Dictionary[StringName, Vector3] = {
	&"quay": Vector3(4.5, 0.3, 1.0), &"tier_1": Vector3(2.7, 2.4, 5.0), &"tier_2": Vector3(-2.7, 5.6, 5.0),
	&"tier_3": Vector3(-2.7, 8.8, -5.0), &"bell_room": BELL_ROOM,
}
const PLACES: Dictionary[int, Vector3] = {
	1: START, 2: FOOTBRIDGE, 3: IN_THE_HALL, 4: BELL_ROOM, 5: PASSAGE, 6: PLATFORM, 7: WALKWAY,
}

## The lines of the events and who says them.
const LINES: Dictionary[StringName, StringName] = {
	&"myroslava_arrival_01": &"myroslava",
	&"myroslava_alone_01": &"myroslava", &"teofila_alone_01": &"teofila",
	&"myroslava_drought_01": &"myroslava", &"myroslava_bricks_01": &"myroslava",
	&"ostap_wait_01": &"ostap",
	&"ostap_crack_01": &"ostap", &"myroslava_crack_01": &"myroslava",
	&"myroslava_hurry_01": &"myroslava", &"myroslava_hurry_02": &"myroslava",
	&"ostap_truth_01": &"ostap", &"myroslava_truth_01": &"myroslava", &"ostap_came_01": &"ostap",
	&"ostap_run_01": &"ostap", &"myroslava_silence_01": &"myroslava",
}
const OFFER: StringName = &"hnat_pays_for_the_answer"
const FACTS_OF_THE_STATION: Array[StringName] = [
	&"bell_was_seen_ringing", &"bell_rings_by_itself", OFFER,
]

var _her: Node3D
var _clock: WalkClock = WalkClock.new()
var _ticks: int = 0
## What happened, with the seconds since the beginning of the test.
var _rings: Array[float] = []
var _heard: Array[StringName] = []
var _heard_at: Array[float] = []
var _speakers: Array[Node3D] = []
var _stages: Array[int] = []
var _stages_at: Array[float] = []
var _ends_at: Array[float] = []


func before_each() -> void:
	WaterSystem.set_state_immediately(WORKING)
	QuestState.start_level(Transform3D(Basis.IDENTITY, START))
	_ticks = 0
	for list: Array in [_rings, _heard, _heard_at, _speakers, _stages, _stages_at, _ends_at]:
		list.clear()
	QuestState.bell_rang.connect(_on_bell_rang)
	QuestState.stage_changed.connect(_on_stage_changed)
	QuestState.level_ended.connect(_on_level_ended)
	VoicePlayer.line_began.connect(_on_line_began)
	for part: PackedScene in PARTS:
		add_child_autofree(part.instantiate())
	add_child_autofree(STORY.instantiate())
	_join_the_hut()
	_her = add_child_autofree(Node3D.new())
	_her.add_to_group(&"player")
	var target: Target = Target.new()
	target.is_player = true
	target.is_on_ground = true
	_her.add_child(target)
	_her.global_position = START
	_clock.speed_up()


func after_each() -> void:
	_clock.restore()
	QuestState.bell_rang.disconnect(_on_bell_rang)
	QuestState.stage_changed.disconnect(_on_stage_changed)
	QuestState.level_ended.disconnect(_on_level_ended)
	VoicePlayer.line_began.disconnect(_on_line_began)
	VoicePlayer.break_off()
	WaterSystem.set_state_immediately(WORKING)
	QuestState.set_physics_process(true)
	QuestState.start_level(Transform3D.IDENTITY)


# Stage 1: entrance


func test_the_bell_calls_her_until_she_has_passed_the_guard() -> void:
	await _seconds(BALANCE.arrival_bell_first_s + 2.0 * BALANCE.arrival_bell_every_s + 1.0)
	_assert_times(_rings, [
		BALANCE.arrival_bell_first_s, BALANCE.arrival_bell_first_s + BALANCE.arrival_bell_every_s,
		BALANCE.arrival_bell_first_s + 2.0 * BALANCE.arrival_bell_every_s])
	assert_eq(_heard, [&"myroslava_arrival_01"] as Array[StringName], "once")
	assert_gt(_heard_at[0], _rings[0], "after the first ring")
	assert_lt(_heard_at[0], _rings[1])
	assert_eq(_speakers, [_her] as Array[Node3D], "it comes from her")

	_her.global_position = FOOTBRIDGE
	await _seconds(BALANCE.arrival_bell_every_s)
	assert_eq(_rings.size(), 4, "also on the footbridge")
	_enter(2)
	await _seconds(BALANCE.arrival_bell_every_s * 2.0)
	assert_eq(_rings.size(), 4, "she has passed him")


func test_no_bell_calls_her_who_is_there_already() -> void:
	_her.global_position = IN_THE_HALL
	await _seconds(BALANCE.arrival_bell_first_s + BALANCE.arrival_bell_every_s * 2.0)
	assert_eq(_rings, [] as Array[float])


## The way between the footbridge and the hall belongs to no zone. The bell calls her there as long as
## she has not been in the hall.
func test_a_threshold_counts_as_the_zone_from_which_she_came() -> void:
	const BETWEEN: Vector3 = Vector3(0.0, 0.3, 24.5)
	var one_round_s: float = BALANCE.arrival_bell_first_s + BALANCE.arrival_bell_every_s
	assert_eq(Zone.number_at(get_tree(), BETWEEN), 0)
	_her.global_position = IN_THE_HALL
	await _seconds(0.1)
	_her.global_position = BETWEEN
	await _seconds(one_round_s)
	assert_eq(_rings.size(), 0, "she comes from the hall")
	_her.global_position = FOOTBRIDGE
	await _seconds(0.1)
	_her.global_position = BETWEEN
	await _seconds(one_round_s)
	assert_eq(_rings.size(), 2, "and now from the footbridge")


## The bell drowns out every word, and the guard gives her the task. So it waits until she goes on
## or away.
func test_the_bell_is_silent_while_the_guard_talks_with_her() -> void:
	_her.global_position = BEFORE_THE_GUARD
	assert_true(await _until(VoicePlayer.is_asking, 30.0), "he asks")
	var before: int = _rings.size()
	await _seconds(BALANCE.arrival_bell_every_s * 2.0)
	assert_eq(_rings.size(), before)
	assert_true(VoicePlayer.is_asking())
	assert_does_not_have(_heard, &"myroslava_arrival_01")
	VoicePlayer.choose(RIGHT_MARK)
	assert_true(await _until(QuestState.knows.bind(&"mission_was_given"), 120.0), "he gives her the task")
	assert_eq(_rings.size(), before, "nor does it ring over the task")
	var over_s: float = _now()
	assert_true(await _until(func() -> bool: return _rings.size() > before, 60.0), "then it calls her on")
	assert_gt(_rings[-1] - over_s, BALANCE.arrival_bell_first_s - EXACT_S)
	_her.global_position = Vector3(0.0, 0.5, 45.0)
	await _seconds(BALANCE.arrival_bell_every_s + BALANCE.bell_mask_s + 1.0)
	assert_eq(_heard.count(&"myroslava_arrival_01"), 1, "after the next ring")


# Stage 2: station


func test_the_bell_rings_by_itself_before_her_eyes_once() -> void:
	_enter(2)
	_her.global_position = BELL_ROOM
	await _seconds(BALANCE.bell_alone_after_s - 0.5)
	_her.global_position = IN_THE_HALL
	await _seconds(2.0)
	_her.global_position = BELL_ROOM
	await _seconds(BALANCE.bell_alone_after_s - 0.5)
	assert_eq(_rings.size(), 0, "not without a break yet")
	assert_false(QuestState.knows(&"bell_was_seen_ringing"))
	await _seconds(0.6)
	assert_eq(_rings.size(), 1)
	assert_true(QuestState.knows(&"bell_was_seen_ringing"))
	await _seconds(BALANCE.bell_mask_s + 10.0)
	assert_eq(_heard, [&"myroslava_alone_01", &"teofila_alone_01"] as Array[StringName])
	assert_eq(_speakers, [_her, _character(&"teofila")] as Array[Node3D])

	_her.global_position = IN_THE_HALL
	await _seconds(1.0)
	_her.global_position = BELL_ROOM
	await _seconds(BALANCE.bell_alone_after_s + 5.0)
	QuestState.report_failure(&"restart")
	_her.global_position = BELL_ROOM
	await _seconds(BALANCE.bell_alone_after_s + BALANCE.bell_mask_s + 5.0)
	assert_eq(_rings.size(), 1, "never again")
	assert_eq(_heard.size(), 2)


func test_the_bell_waits_for_the_end_of_a_conversation() -> void:
	_enter(2)
	_her.global_position = BELL_ROOM
	var teofila: Character = _character(&"teofila")
	teofila.begin_talk(_her)
	assert_true(await _until(func() -> bool: return not teofila.is_talking(), 90.0))
	var ended_at: float = _now()
	assert_eq(_rings.size(), 0, "not while they talk")
	await _seconds(BALANCE.bell_alone_after_s + 0.5)
	_assert_times(_rings, [ended_at + BALANCE.bell_alone_after_s])


## What she would have said about the bell does not come after another conversation.
func test_a_conversation_right_after_the_ring_goes_before_her_words() -> void:
	_enter(2)
	_her.global_position = BELL_ROOM
	assert_true(await _until(func() -> bool: return _rings.size() == 1, 10.0))
	var teofila: Character = _character(&"teofila")
	teofila.begin_talk(_her)
	assert_true(await _until(func() -> bool: return not teofila.is_talking(), 90.0))
	await _seconds(BALANCE.bell_mask_s + 3.0)
	assert_does_not_have(_heard, &"myroslava_alone_01")


func test_without_teofila_only_she_speaks() -> void:
	_character(&"teofila").free()
	_enter(2)
	_her.global_position = BELL_ROOM
	await _seconds(BALANCE.bell_alone_after_s + BALANCE.bell_mask_s + 10.0)
	assert_eq(_heard, [&"myroslava_alone_01"] as Array[StringName])


## Nothing else begins it: neither what she has seen and heard of the bell, nor the floors, nor the
## time. Floors on which she has been before count, so after the offer only the shortest time is left.
func test_there_is_no_drought_without_the_offer_of_hnat() -> void:
	_enter(2)
	QuestState.learn(&"bell_was_seen_ringing")
	QuestState.learn(&"bell_rings_by_itself")
	await _visit(FLOORS.keys())
	_her.global_position = IN_THE_HALL
	await _seconds(BALANCE.drought_latest_s + 60.0)
	assert_eq(_stages, [2] as Array[int], "as long as she has not talked to him")
	QuestState.learn(OFFER)
	await _seconds(BALANCE.drought_earliest_s - 1.0)
	assert_eq(_stages, [2] as Array[int])
	assert_eq(WaterSystem.get_state(), WORKING)
	await _seconds(1.1)
	assert_eq(_stages, [2, 3] as Array[int])
	assert_eq(WaterSystem.get_state(), DROUGHT)
	assert_true(WaterSystem.is_moving(), "it falls before her eyes")


func test_the_drought_waits_for_each_of_the_floors() -> void:
	for missing: StringName in FLOORS:
		await _load(2, &"", FACTS_OF_THE_STATION)
		var others: Array[StringName] = FLOORS.keys()
		others.erase(missing)
		await _visit(others)
		await _seconds(BALANCE.drought_earliest_s + BALANCE.drought_after_floors_s + 30.0)
		assert_eq(_stages, [] as Array[int], "without %s" % missing)
		_her.global_position = FLOORS[missing]
		await _seconds(BALANCE.floor_counts_after_s + BALANCE.drought_after_floors_s - 1.0)
		assert_eq(_stages, [] as Array[int], "%s, but not at once" % missing)
		await _seconds(1.1)
		assert_eq(_stages, [3] as Array[int], missing)


## Whoever sees the last floor right after the offer has the shortest time all the same.
func test_the_drought_never_comes_right_after_the_offer() -> void:
	assert_gt(BALANCE.drought_earliest_s, BALANCE.drought_after_floors_s + BALANCE.floor_counts_after_s + 1.0)
	_enter(2)
	for fact: StringName in FACTS_OF_THE_STATION.slice(0, 2):
		QuestState.learn(fact)
	await _visit([&"quay", &"tier_1", &"tier_3", &"bell_room"])
	_her.global_position = FLOORS[&"tier_2"]
	QuestState.learn(OFFER)
	await _seconds(BALANCE.drought_earliest_s - 1.0)
	assert_eq(_stages, [2] as Array[int])
	await _seconds(1.1)
	assert_eq(_stages, [2, 3] as Array[int])


## Nothing tells her what the story waits for, so whoever does not find a floor is not stuck.
func test_at_the_latest_the_drought_comes_whatever_she_has_seen() -> void:
	_enter(2)
	QuestState.learn(OFFER)
	await _visit([&"quay", &"tier_1", &"tier_2"])
	var spent_s: float = _now()
	await _seconds(BALANCE.drought_latest_s - spent_s - 1.0)
	assert_eq(_stages, [2] as Array[int])
	await _seconds(1.1)
	assert_eq(_stages, [2, 3] as Array[int])


## So does whoever goes on with a file that knows nothing of floors: the time counts, and she has
## been on none.
func test_a_game_from_an_older_file_goes_on_until_the_latest_time() -> void:
	const SINCE_OFFER_S: float = 170.0
	await _load(2, &"", FACTS_OF_THE_STATION, [], SINCE_OFFER_S)
	_her.global_position = IN_THE_HALL
	await _seconds(BALANCE.drought_latest_s - SINCE_OFFER_S - 1.0)
	assert_eq(_stages, [] as Array[int])
	await _seconds(1.1)
	assert_eq(_stages, [3] as Array[int])


func test_whoever_only_falls_or_climbs_past_a_floor_has_not_been_there() -> void:
	await _load(2, &"", FACTS_OF_THE_STATION)
	await _visit([&"quay", &"tier_2", &"tier_3", &"bell_room"])
	var target: Target = Target.find_player(get_tree())
	target.is_on_ground = false
	await _visit([&"tier_1", &"tier_1", &"tier_1"])
	target.is_on_ground = true
	_her.global_position = IN_THE_HALL
	await _seconds(BALANCE.drought_earliest_s + BALANCE.drought_after_floors_s + 30.0)
	assert_eq(_stages, [] as Array[int])
	await _visit([&"tier_1"])
	await _seconds(BALANCE.drought_after_floors_s + 0.1)
	assert_eq(_stages, [3] as Array[int])


func test_the_time_before_the_drought_runs_in_every_zone() -> void:
	await _load(2, &"", FACTS_OF_THE_STATION.slice(0, 2))
	await _visit(FLOORS.keys())
	QuestState.learn(OFFER)
	for zone: int in [3, 4, 2, 1]:
		_her.global_position = PLACES[zone]
		await _seconds(BALANCE.drought_earliest_s / 4.0 - 0.5)
		assert_eq(_stages, [] as Array[int], "zone %d" % zone)
	_her.global_position = BELL_ROOM
	await _seconds(2.1)
	assert_eq(_stages, [3] as Array[int])


func test_the_time_stands_still_in_a_pause() -> void:
	await _load(2, &"", FACTS_OF_THE_STATION, [], BALANCE.drought_earliest_s, FLOORS.keys())
	_her.global_position = IN_THE_HALL
	await _seconds(BALANCE.drought_after_floors_s - 1.1)
	get_tree().paused = true
	await _seconds(5.0)
	get_tree().paused = false
	await _seconds(0.5)
	assert_eq(_stages, [] as Array[int])
	await _seconds(0.6)
	assert_eq(_stages, [3] as Array[int])


## She goes on talking to Hnat.
func test_the_drought_does_not_begin_in_the_middle_of_a_conversation() -> void:
	await _load(2, &"", FACTS_OF_THE_STATION, [], BALANCE.drought_earliest_s, FLOORS.keys())
	_her.global_position = BESIDE_HNAT
	var due_at: float = _now() + BALANCE.drought_after_floors_s
	await _seconds(BALANCE.drought_after_floors_s - 2.0)
	var hnat: Character = _character(&"hnat")
	hnat.begin_talk(_her)
	assert_true(await _until(func() -> bool: return not hnat.is_talking(), 90.0))
	var ended_at: float = _now()
	assert_gt(ended_at, due_at + 1.0, "it was time already")
	await _seconds(0.1)
	assert_eq(_stages, [3] as Array[int])
	assert_almost_eq(_stages_at[0], ended_at, EXACT_S)


## Nor does the latest time break into it.
func test_the_latest_time_waits_for_the_end_of_a_conversation_too() -> void:
	await _load(2, &"", FACTS_OF_THE_STATION, [], BALANCE.drought_latest_s - 2.0)
	_her.global_position = BESIDE_HNAT
	var hnat: Character = _character(&"hnat")
	hnat.begin_talk(_her)
	await _seconds(3.0)
	assert_true(hnat.is_talking())
	assert_eq(_stages, [] as Array[int])
	assert_true(await _until(func() -> bool: return not hnat.is_talking(), 90.0))
	await _seconds(0.1)
	assert_eq(_stages, [3] as Array[int])


## A failure on the way takes no time and no floor away from her, and gives her none.
func test_a_failure_does_not_set_back_the_way_to_the_drought() -> void:
	await _load(2, &"", FACTS_OF_THE_STATION)
	await _visit([&"quay", &"tier_1", &"tier_2", &"bell_room"])
	QuestState.report_failure(&"restart")
	await _visit([&"tier_3"])
	await _seconds(BALANCE.drought_after_floors_s - 1.0)
	QuestState.report_failure(&"restart")
	_her.global_position = IN_THE_HALL
	await _seconds(0.5)
	assert_eq(_stages, [] as Array[int])
	await _seconds(0.7)
	assert_eq(_stages, [3] as Array[int])


## The file is written when she has heard the offer, and once more when she stops the game or closes
## the window.
func test_a_loaded_game_goes_on_with_the_floors_and_the_time_that_is_left() -> void:
	QuestState.save_file = ScratchFiles.path_of("story.json")
	_enter(2)
	for fact: StringName in FACTS_OF_THE_STATION.slice(0, 2):
		QuestState.learn(fact)
	await _visit([&"bell_room", &"tier_2"])
	QuestState.learn(OFFER)
	await _seconds(0.1)
	var save: SaveGame = SaveGame.read_from(QuestState.save_file)
	assert_true(OFFER in save.facts_known, "she has not to hear it again")
	assert_almost_eq(save.since_offer_s, 0.0, EXACT_S)
	assert_eq(save.floors_visited, [&"bell_room", &"tier_2"] as Array[StringName], "also those from before the offer")
	await _seconds(60.0)
	get_tree().paused = true
	get_tree().paused = false
	save = SaveGame.read_from(QuestState.save_file)
	assert_almost_eq(save.since_offer_s, 60.0, 0.2)
	assert_eq(save.since_floors_s, 0.0)
	await _load(2, &"", save.facts_known, [], save.since_offer_s, save.floors_visited, save.since_floors_s)
	await _visit([&"quay", &"tier_1", &"tier_3"])
	await _seconds(BALANCE.drought_after_floors_s - 15.0)
	assert_eq(_stages, [] as Array[int])
	get_tree().root.propagate_notification(NOTIFICATION_WM_CLOSE_REQUEST)
	save = SaveGame.read_from(QuestState.save_file)
	QuestState.delete_save()
	QuestState.save_file = ""
	assert_eq(save.stage, 2)
	assert_almost_eq(save.since_floors_s, BALANCE.drought_after_floors_s - 15.0, 0.2)
	assert_eq(save.floors_visited.size(), FLOORS.size())
	await _load(2, &"", save.facts_known, [], save.since_offer_s, save.floors_visited, save.since_floors_s)
	_her.global_position = FOOTBRIDGE
	await _seconds(14.0)
	assert_eq(_stages, [] as Array[int])
	await _seconds(1.2)
	assert_eq(_stages, [3] as Array[int])


func test_no_other_pause_writes_the_game() -> void:
	QuestState.save_file = ScratchFiles.path_of("story.json")
	for stage: int in [1, 2, 3, 4]:
		if stage > 1:
			_enter(stage)
		if stage == 3:
			QuestState.learn(OFFER)
		await _seconds(0.1)
		QuestState.delete_save()
		get_tree().paused = true
		get_tree().paused = false
		assert_false(QuestState.has_save(), "stage %d" % stage)
	QuestState.save_file = ""


# Stages 3 and 4: drought and sluice


## The residents see it first, and she says her word when they are done: see test_whispers.gd.
func test_she_speaks_of_the_drought_when_the_people_have() -> void:
	_enter(3)
	_her.global_position = IN_THE_HALL
	await _seconds(20.0)
	assert_eq(_heard, [] as Array[StringName])
	QuestState.learn(Story.STATION_SAW_IT)
	var learned_at: float = _now()
	await _seconds(12.0)
	assert_eq(_heard, [&"myroslava_drought_01"] as Array[StringName])
	assert_between(_heard_at[0] - learned_at, 1.0, 2.0)
	QuestState.report_failure(&"restart")
	_her.global_position = IN_THE_HALL
	await _seconds(12.0)
	assert_eq(_heard.size(), 1, "once")


## She says that it runs away. That is not true any more.
func test_she_says_nothing_of_the_drought_when_the_water_has_stood_for_long() -> void:
	_enter(3)
	_her.global_position = IN_THE_HALL
	await _seconds(BALANCE.water_transition_s + 21.0)
	QuestState.learn(Story.STATION_SAW_IT)
	await _seconds(5.0)
	assert_eq(_heard, [] as Array[StringName])


func test_at_the_brickwork_she_speaks_once_and_not_before_the_water_has_uncovered_it() -> void:
	const AT_THE_OPENING: Vector3 = Vector3(0.0, -1.45, -24.7)
	_enter(3)
	_her.global_position = AT_THE_OPENING
	await _seconds(7.0)
	assert_eq(_heard.size(), 0, "the opening is still under water")
	assert_true(await _until(func() -> bool: return _heard.size() == 1, 30.0))
	assert_eq(_heard[0], &"myroslava_bricks_01")
	assert_lt(WaterSystem.get_height(), -0.35)
	_her.global_position = Vector3(0.0, -1.45, -16.5)
	await _seconds(5.0)
	_her.global_position = AT_THE_OPENING
	await _seconds(5.0)
	assert_eq(_heard.size(), 1, "once")
	QuestState.learn(Story.STATION_SAW_IT)
	await _seconds(5.0)
	assert_eq(_heard.size(), 1, "whoever has seen the opening has nothing more to say about the water")


func test_ostap_calls_after_her_who_leaves_him_too_early() -> void:
	_enter(4)
	WaterSystem.set_state_immediately(DROUGHT)
	_her.global_position = PLATFORM
	await _seconds(3.0)
	_her.global_position = BESIDE_OSTAP
	await _seconds(1.0)
	_her.global_position = PLATFORM
	await _seconds(3.0)
	assert_eq(_heard, [] as Array[StringName], "she has not met him yet")
	var ostap: Character = _character(&"ostap")
	_her.global_position = BESIDE_OSTAP
	await _seconds(0.1)
	ostap.begin_talk(_her)
	await _seconds(2.0)
	_heard.clear()
	_speakers.clear()
	_her.global_position = PLATFORM
	await _seconds(5.0)
	assert_eq(_heard, [&"ostap_wait_01"] as Array[StringName])
	assert_eq(_speakers, [ostap] as Array[Node3D])
	_her.global_position = BESIDE_OSTAP
	await _seconds(0.1)
	ostap.begin_talk(_her)
	await _seconds(2.0)
	_her.global_position = PLATFORM
	await _seconds(5.0)
	assert_eq(_heard.count(&"ostap_wait_01"), 1, "once")


func test_he_does_not_call_after_her_who_has_heard_everything() -> void:
	_enter(4)
	WaterSystem.set_state_immediately(DROUGHT)
	_her.global_position = BESIDE_OSTAP
	await _seconds(0.1)
	_character(&"ostap").begin_talk(_her)
	await _seconds(2.0)
	QuestState.learn(&"dam_will_break")
	_her.global_position = PLATFORM
	await _seconds(2.0)
	assert_does_not_have(_heard, &"ostap_wait_01")


## He sends her out onto the gangway, and tells her so again when she asks him. The dam waits for her.
func test_ostap_sends_her_out_and_the_dam_cracks_before_her_eyes() -> void:
	_enter(4)
	WaterSystem.set_state_immediately(DROUGHT)
	for place: Vector3 in [ON_GANGWAY, FAR_GALLERY] as Array[Vector3]:
		_her.global_position = place
		await _seconds(BALANCE.dam_cracks_out_there_s + 5.0)
	assert_eq(_stages, [4] as Array[int], "he has not told her yet")
	_her.global_position = BESIDE_OSTAP
	await _seconds(1.0)
	for fact: StringName in [&"ostap_is_known", &"ostap_is_alive", &"keeper_taken_by_water"]:
		QuestState.learn(fact)
	var ostap: Character = _character(&"ostap")
	# He goes on from the bell to the water and to the dam by himself, or when she asks him.
	for talk: int in 3:
		if not QuestState.knows(&"dam_will_break"):
			ostap.begin_talk(_her)
			assert_true(await _until(func() -> bool: return not ostap.is_talking(), 180.0))
	assert_true(QuestState.has_heard(&"ostap_bell_02"), "about the bell")
	assert_true(QuestState.has_heard(&"ostap_water_02"), "why he shut the water off")
	assert_true(QuestState.has_heard(&"ostap_dam_04"), "about the dam")
	for answer: StringName in [&"ostap_look", &"ostap_drought_1", &"ostap_drought_2", &"ostap_look"] as Array[StringName]:
		await _seconds(BALANCE.dam_cracks_after_s + 5.0)
		assert_eq(ostap.choose_talk().id, answer)
		ostap.begin_talk(_her)
		assert_true(await _until(func() -> bool: return not ostap.is_talking(), 20.0))
	assert_eq(_stages, [4] as Array[int], "not while she stays with him")
	_her.global_position = IN_THE_PORCH
	await _seconds(BALANCE.dam_cracks_out_there_s + 1.0)
	assert_eq(_stages, [4] as Array[int], "nor before she is out there")
	_her.global_position = ON_GANGWAY
	var came_at: float = _now()
	await _seconds(BALANCE.dam_cracks_out_there_s + 0.5)
	assert_eq(_stages, [4, 5] as Array[int])
	assert_almost_eq(_stages_at[1], came_at + BALANCE.dam_cracks_out_there_s, EXACT_S)
	assert_eq(WaterSystem.get_state(), SURGE)


## A moment is enough, but it has to be one look, and from a place from which she sees the hole.
func test_the_dam_cracks_as_soon_as_she_has_looked_toward_it(place: Vector3 = use_parameters([ON_GANGWAY, FAR_GALLERY])) -> void:
	_enter(4)
	WaterSystem.set_state_immediately(DROUGHT)
	QuestState.learn(&"dam_will_break")
	var camera: Camera3D = Camera3D.new()
	_her.add_child(camera)
	camera.position.y = EYES_M
	camera.make_current()
	var at_dam: Vector3 = _story().get_node("Dam").global_position
	# From everywhere else it is only a wall that she looks at.
	_look_from(ABOVE_THE_PORCH if place == FAR_GALLERY else AT_HIS_DOOR, camera, at_dam)
	await _seconds(BALANCE.dam_cracks_seen_s + 0.1)
	_look_from(place, camera, place + Vector3(0.0, EYES_M, 5.0))
	await _seconds(BALANCE.dam_cracks_seen_s + 0.1)
	assert_eq(_stages, [4] as Array[int], "she looks away from it")
	_look_from(place, camera, at_dam)
	await _seconds(BALANCE.dam_cracks_seen_s * 0.6)
	_look_from(place, camera, place + Vector3(-5.0, EYES_M, 0.0))
	await _seconds(0.1)
	_look_from(place, camera, Vector3(at_dam.x, place.y + EYES_M, at_dam.z))
	var looks_from: float = _now()
	await _seconds(BALANCE.dam_cracks_seen_s + 0.2)
	assert_eq(_stages, [4, 5] as Array[int])
	assert_almost_eq(_stages_at[1], looks_from + BALANCE.dam_cracks_seen_s, EXACT_S)


## She does not look at the dam and goes on over the gangway, or back to him. It breaks behind her, at the
## same time as if she had stayed.
func test_the_dam_cracks_after_her_who_has_been_on_the_gangway(goes_to: Vector3 = use_parameters([
		PLATFORM, BESIDE_OSTAP, IN_THE_PORCH])) -> void:
	_enter(4)
	WaterSystem.set_state_immediately(DROUGHT)
	QuestState.learn(&"dam_will_break")
	_her.global_position = AT_HIS_DOOR
	var came_at: float = _now()
	await _seconds(0.5)
	_her.global_position = goes_to
	await _seconds(BALANCE.dam_cracks_out_there_s)
	assert_eq(_stages, [4, 5] as Array[int])
	assert_almost_eq(_stages_at[1], came_at + BALANCE.dam_cracks_out_there_s, EXACT_S)


## On the gallery it counts only as long as she is there: the stair back to him begins beside it.
func test_the_dam_holds_when_she_leaves_the_gallery_at_once() -> void:
	_enter(4)
	WaterSystem.set_state_immediately(DROUGHT)
	QuestState.learn(&"dam_will_break")
	for time: int in 3:
		_her.global_position = FAR_GALLERY
		await _seconds(BALANCE.dam_cracks_out_there_s - 0.5)
		_her.global_position = ABOVE_THE_PORCH
		await _seconds(1.0)
	assert_eq(_stages, [4] as Array[int])
	_her.global_position = FAR_GALLERY
	await _seconds(BALANCE.dam_cracks_out_there_s + 0.1)
	assert_eq(_stages, [4, 5] as Array[int])


func test_the_dam_does_not_crack_while_somebody_talks(place: Vector3 = use_parameters([ON_GANGWAY, FAR_GALLERY])) -> void:
	_enter(4)
	WaterSystem.set_state_immediately(DROUGHT)
	QuestState.learn(&"dam_will_break")
	_her.global_position = place
	await _seconds(BALANCE.dam_cracks_out_there_s - 0.5)
	VoicePlayer.play(&"myroslava_bricks_01", _her)
	assert_true(await _until(func() -> bool: return not VoicePlayer.is_talking(), 20.0))
	assert_eq(_stages, [4] as Array[int])
	var ended_at: float = _now()
	await _seconds(BALANCE.dam_cracks_out_there_s + 0.5)
	assert_almost_eq(_stages_at[1], ended_at + BALANCE.dam_cracks_out_there_s, EXACT_S)


## He asks her whether she hears it hum. It does so before, more quietly, and is silent when it has broken.
func test_the_dam_hums_until_it_breaks() -> void:
	var hum: AudioStreamPlayer3D = _story().get_node("Dam/Hum")
	assert_not_null(hum.stream)
	assert_gt(Captions.loudness_of(hum, hum.global_position.distance_to(ON_GANGWAY)), -9.0, "she hears it on the gangway")
	assert_eq(Captions.loudness_of(hum, hum.global_position.distance_to(PASSAGE)), -INF, "and not in the passage")
	await _seconds(0.5)
	assert_false(hum.playing, "not before stage 4")
	_enter(4)
	WaterSystem.set_state_immediately(DROUGHT)
	_her.global_position = BESIDE_OSTAP
	await _seconds(0.5)
	assert_true(hum.playing)
	assert_almost_eq(hum.volume_db, -_story().hums_quieter_db, 0.01)
	QuestState.learn(&"dam_will_break")
	await _seconds(_story().hums_quieter_db / _story().hum_grows_db_s + 0.2)
	assert_eq(hum.volume_db, 0.0, "it has grown louder")
	QuestState.report_failure(&"hits")
	await _seconds(0.1)
	assert_true(hum.playing)
	assert_eq(hum.volume_db, 0.0)
	_enter(5)
	await _seconds(0.1)
	assert_false(hum.playing)
	await _load(5, QuestState.SILENCE)
	assert_false((_story().get_node("Dam/Hum") as AudioStreamPlayer3D).playing)


## She stays with him, or goes anywhere else in the sluice hall.
func test_the_dam_cracks_in_the_end_if_she_does_not_go_out() -> void:
	_enter(4)
	WaterSystem.set_state_immediately(DROUGHT)
	_her.global_position = BESIDE_OSTAP
	await _seconds(BALANCE.dam_cracks_latest_s * 0.3)
	QuestState.learn(&"dam_will_break")
	var told_at: float = _now()
	await _seconds(BALANCE.dam_cracks_latest_s - 1.0)
	assert_eq(_stages, [4] as Array[int])
	await _seconds(1.5)
	assert_eq(_stages, [4, 5] as Array[int])
	assert_almost_eq(_stages_at[1], told_at + BALANCE.dam_cracks_latest_s, EXACT_S)


## In the passage the surge would drown her. She failed on the way and knows it already, or has
## walked away right after his last word.
func test_the_dam_holds_until_she_is_in_the_sluice_hall() -> void:
	_enter(4)
	WaterSystem.set_state_immediately(DROUGHT)
	QuestState.learn(&"dam_will_break")
	for place: Vector3 in [PASSAGE, IN_THE_HALL, WALKWAY] as Array[Vector3]:
		_her.global_position = place
		await _seconds(BALANCE.dam_cracks_latest_s * 0.5)
		assert_eq(_stages, [4] as Array[int], "at %.1v" % place)
	_her.global_position = PLATFORM
	var came_at: float = _now()
	await _seconds(BALANCE.dam_cracks_after_s + 0.5)
	assert_eq(_stages, [4, 5] as Array[int])
	assert_almost_eq(_stages_at[1], came_at + BALANCE.dam_cracks_after_s, EXACT_S)


## The same if she has been on the gangway and was in the passage before the time was over.
func test_the_dam_holds_when_she_runs_from_the_gangway_into_the_passage() -> void:
	_enter(4)
	WaterSystem.set_state_immediately(DROUGHT)
	QuestState.learn(&"dam_will_break")
	_her.global_position = ON_GANGWAY
	await _seconds(1.0)
	_her.global_position = PASSAGE
	await _seconds(BALANCE.dam_cracks_out_there_s + 5.0)
	assert_eq(_stages, [4] as Array[int])
	_her.global_position = PLATFORM
	await _seconds(0.1)
	assert_eq(_stages, [4, 5] as Array[int], "she has been out there long enough")


## The ramp belongs to no zone. Whoever is on her way out must not begin the last stage there.
func test_the_dam_holds_while_she_is_on_the_ramp() -> void:
	_enter(4)
	WaterSystem.set_state_immediately(DROUGHT)
	QuestState.learn(&"dam_will_break")
	_her.global_position = PLATFORM
	await _seconds(BALANCE.dam_cracks_latest_s - 0.5)
	assert_eq(Zone.number_at(get_tree(), RAMP), 0)
	_her.global_position = RAMP
	await _seconds(BALANCE.dam_cracks_after_s + 5.0)
	assert_eq(_stages, [4] as Array[int])
	_her.global_position = PLATFORM
	await _seconds(0.1)
	assert_eq(_stages, [4, 5] as Array[int], "it has been quiet long enough")


## He pulls the cable himself, so the bell cannot ring while she sees what he does.
func test_the_bell_is_silent_while_ostap_is_with_her() -> void:
	_her.global_position = BESIDE_OSTAP
	_enter(4)
	WaterSystem.set_state_immediately(DROUGHT)
	var ostap: Character = _character(&"ostap")
	await _seconds(BALANCE.bell_interval_s * 1.5)
	assert_eq(_rings, [] as Array[float], "she stands beside him")
	ostap.begin_talk(_her)
	assert_true(await _until(func() -> bool: return not ostap.is_talking(), 120.0))
	assert_eq(_rings, [] as Array[float], "he talks to her")
	_her.global_position = PASSAGE
	var left_at: float = _now()
	await _seconds(BALANCE.bell_interval_s * 2.0 + 1.0)
	_assert_times(_rings, [left_at + BALANCE.bell_interval_s, left_at + BALANCE.bell_interval_s * 2.0])


# Stage 5: great surge


## He shouts from his hut. After that she speaks to herself, wherever she is and however far from him.
func test_what_is_said_while_she_does_not_choose(place: Vector3 = use_parameters([PLATFORM, FAR_GALLERY, IN_THE_TUNNEL])) -> void:
	_her.global_position = ON_GANGWAY
	_enter(5)
	var cracked_at: float = _now()
	await _seconds(10.0)
	_her.global_position = place
	await _seconds(BALANCE.choice_time_s - 10.5)
	var expected: Array[StringName] = [
		&"ostap_crack_01", &"myroslava_crack_01", &"myroslava_hurry_01", &"myroslava_hurry_02"]
	assert_eq(_heard, expected)
	assert_between(_heard_at[0] - cracked_at, 0.4, 0.7, "after the first noise of the dam")
	assert_almost_eq(_heard_at[2], cracked_at + BALANCE.hurry_first_s, 0.1)
	assert_almost_eq(_heard_at[3], cracked_at + BALANCE.hurry_second_s, 0.1)
	assert_eq(_speakers, [_character(&"ostap"), _her, _her, _her] as Array[Node3D])


## She runs past him on the way to the old sluice. His shout about the dam is not over then: he calls right
## after it, and what she has to say herself comes later.
func test_he_calls_after_her_when_she_runs_past_him_to_the_sluice() -> void:
	_her.global_position = ON_GANGWAY
	_enter(5)
	await _seconds(1.5)
	assert_eq(_heard, [&"ostap_crack_01"] as Array[StringName])
	await _go_past_him()
	assert_eq(_heard, [&"ostap_crack_01"] as Array[StringName], "he does not cut off his own shout")
	_her.global_position = FAR_GALLERY
	var shout_ends_at: float = -1.0
	assert_true(await _until(func() -> bool: return _heard.size() > 1, 10.0))
	shout_ends_at = _heard_at[1]
	assert_eq(_heard[1], &"ostap_run_01")
	assert_eq(_speakers[1], _character(&"ostap"))
	assert_true(await _until(func() -> bool: return _heard.size() > 2, 10.0))
	assert_gt(_heard_at[2], shout_ends_at + 1.0, "she waits until he is at the end")
	assert_eq(_heard[2], &"myroslava_crack_01")


## Also when she has stood on the gangway for a while, or has been on the platform first, and before a
## reminder that would come at the same moment. He calls once.
func test_he_calls_at_once_when_nobody_talks(comes_after_s: float = use_parameters([CRACK_TOLD_S, BALANCE.hurry_first_s - 0.02])) -> void:
	_her.global_position = PLATFORM
	_enter(5)
	await _seconds(comes_after_s - 0.5)
	assert_false(VoicePlayer.is_talking())
	_heard.clear()
	_heard_at.clear()
	_her.global_position = AT_HIS_DOOR
	await _seconds(0.5)
	_her.global_position = BESIDE_OSTAP
	var comes_at: float = _now()
	await _seconds(0.5)
	assert_eq(_heard, [&"ostap_run_01"] as Array[StringName])
	assert_almost_eq(_heard_at[0], comes_at, EXACT_S)
	await _seconds(7.0)
	for time: int in 2:
		await _go_past_him()
		_her.global_position = AT_HIS_DOOR
		await _seconds(0.5)
	assert_eq(_heard.count(&"ostap_run_01"), 1, "once")


## From the gallery or from the wheel she comes the other way round, and goes to the bell.
func test_he_does_not_call_when_she_comes_from_the_porch() -> void:
	for place: Vector3 in [FAR_GALLERY, AT_WHEEL] as Array[Vector3]:
		await _load(5)
		_her.global_position = place
		await _seconds(1.0)
		for step: Vector3 in [IN_THE_PORCH, BESIDE_OSTAP, IN_THE_PORCH, BESIDE_OSTAP, AT_HIS_DOOR, PLATFORM] as Array[Vector3]:
			_her.global_position = step
			await _seconds(0.5)
		await _seconds(12.0)
		assert_eq(_heard[0], &"ostap_crack_01")
		assert_does_not_have(_heard, &"ostap_run_01")


## The dam has cracked while she was with him. He calls only when she goes out to the porch.
func test_he_calls_after_her_who_leaves_the_hut_for_the_sluice(goes_to_sluice: bool = use_parameters([true, false])) -> void:
	_her.global_position = BESIDE_OSTAP
	_enter(5)
	await _seconds(CRACK_TOLD_S)
	assert_eq(_heard, [&"ostap_crack_01", &"myroslava_crack_01"] as Array[StringName])
	_her.global_position = IN_THE_PORCH if goes_to_sluice else AT_HIS_DOOR
	await _seconds(0.5)
	assert_eq(_heard.count(&"ostap_run_01"), 1 if goes_to_sluice else 0)


## After a failure he does it once more, and when she is too far away by the time he can call, he does not.
func test_he_calls_once_in_every_attempt_and_only_if_she_can_hear_him() -> void:
	_her.global_position = ON_GANGWAY
	_enter(5)
	await _seconds(CRACK_TOLD_S)
	await _go_past_him()
	assert_eq(_heard.count(&"ostap_run_01"), 1)
	QuestState.report_failure(&"too_late")
	_her.global_position = AT_HIS_DOOR
	await _seconds(CRACK_TOLD_S)
	await _go_past_him()
	assert_eq(_heard.count(&"ostap_run_01"), 2, "the time has begun anew")
	QuestState.report_failure(&"too_late")
	_heard.clear()
	_her.global_position = AT_HIS_DOOR
	await _seconds(1.0)
	await _go_past_him()
	_her.global_position = IN_THE_TUNNEL
	assert_eq(_heard, [&"ostap_crack_01"] as Array[StringName])
	await _seconds(10.0)
	assert_does_not_have(_heard, &"ostap_run_01")


func test_he_does_not_call_after_the_choice() -> void:
	_her.global_position = ON_GANGWAY
	_enter(5)
	await _seconds(12.0)
	QuestState.choose(QuestState.TRUTH)
	await _go_past_him()
	await _seconds(BALANCE.bell_mask_s * 2.0)
	assert_does_not_have(_heard, &"ostap_run_01")


## Whoever turns the wheel needs nobody to tell her where it is.
func test_she_does_not_remind_herself_while_she_turns_the_wheel() -> void:
	_her.global_position = AT_WHEEL
	_enter(5)
	await _seconds(BALANCE.hurry_first_s - 0.5)
	_heard.clear()
	QuestState.keep_choosing(true)
	assert_true(QuestState.is_choosing())
	await _seconds(2.0)
	assert_eq(_heard, [] as Array[StringName])
	QuestState.keep_choosing(false)
	await _seconds(0.1)
	assert_eq(_heard, [&"myroslava_hurry_01"] as Array[StringName], "she has let go of it")


## The dam cracks once more, and time begins anew. He shouts again, because nothing else says why she has
## failed.
func test_after_a_failure_he_says_it_once_more() -> void:
	_her.global_position = PLATFORM
	_enter(5)
	await _seconds(BALANCE.hurry_second_s + 0.5)
	assert_eq(_heard.size(), 4)
	assert_true(VoicePlayer.is_talking())
	QuestState.report_failure(&"too_late")
	assert_false(VoicePlayer.is_talking(), "what she was saying is over")
	_heard.clear()
	_heard_at.clear()
	var cracked_at: float = _now()
	await _seconds(BALANCE.choice_time_s - 0.5)
	assert_eq(_heard, [&"ostap_crack_01", &"myroslava_hurry_01", &"myroslava_hurry_02"] as Array[StringName])
	assert_between(_heard_at[0], cracked_at, cracked_at + 1.0)
	assert_almost_eq(_heard_at[1], cracked_at + BALANCE.hurry_first_s, 0.1)
	assert_almost_eq(_heard_at[2], cracked_at + BALANCE.hurry_second_s, 0.1)


func test_a_choice_drops_what_waits_to_be_said_about_the_crack() -> void:
	const AFTER_IT: Dictionary[StringName, Array] = {
		&"truth": [&"ostap_truth_01", &"myroslava_truth_01"],
		&"silence": [&"myroslava_silence_01"],
	}
	for choice: StringName in AFTER_IT:
		await _load(5)
		_heard.clear()
		assert_true(await _until(func() -> bool: return _heard.size() == 1, 1.0))
		_her.global_position = PLATFORM if choice == QuestState.TRUTH else AT_WHEEL
		assert_true(QuestState.choose(choice))
		await _seconds(BALANCE.choice_time_s)
		assert_eq(_heard, [&"ostap_crack_01"] + AFTER_IT[choice], "after %s" % choice)


## After the truth the bell rings several times, with a pause in between or without one. During a
## ring nobody could understand him, so he speaks in the first pause, or after the last ring. The
## test rings the bell itself, so that it does not depend on which of the two it is in the game.
func test_ostap_answers_the_bell_as_soon_as_it_is_silent() -> void:
	const RINGS: int = 3
	for pause_s: float in [0.0, 5.0]:
		await _load(5)
		await _seconds(BALANCE.hurry_first_s - 1.0)
		_heard.clear()
		_heard_at.clear()
		_rings.clear()
		QuestState.set_physics_process(false)
		assert_true(QuestState.choose(QuestState.TRUTH))
		for ring: int in RINGS:
			QuestState.ring_bell()
			await _seconds(BALANCE.bell_mask_s + pause_s)
		await _seconds(10.0)
		QuestState.set_physics_process(true)
		var title: String = "pause of %.0f s" % pause_s
		assert_eq(_heard, [&"ostap_truth_01", &"myroslava_truth_01"] as Array[StringName], title)
		var before_it: float = _rings[0] if pause_s > 0.0 else _rings[RINGS - 1]
		assert_between(_heard_at[0] - before_it - BALANCE.bell_mask_s, 0.2, 0.4, title)


## With the rings as they are in the game. Whoever is on the walkway already does not hear him,
## and does not send herself up the stairs.
func test_nobody_begins_to_speak_during_the_rings_of_the_truth() -> void:
	for is_near: bool in [true, false]:
		await _load(5)
		_heard.clear()
		_heard_at.clear()
		_rings.clear()
		_her.global_position = PLATFORM
		await _seconds(BALANCE.hurry_first_s - 1.0)
		_heard.clear()
		_heard_at.clear()
		assert_true(QuestState.choose(QuestState.TRUTH))
		if not is_near:
			_her.global_position = WALKWAY
		await _seconds(BALANCE.truth_rings * (BALANCE.bell_mask_s + BALANCE.truth_ring_pause_s) + 5.0)
		assert_eq(_rings.size(), BALANCE.truth_rings)
		assert_eq(_heard, ([&"ostap_truth_01", &"myroslava_truth_01"] if is_near else []) as Array[StringName])
		if is_near:
			assert_between(_heard_at[0] - _rings[0] - BALANCE.bell_mask_s, 0.2, 0.4, "right after the first ring")
		for index: int in _heard.size():
			for ring_at: float in _rings:
				assert_false(ring_at - 0.1 < _heard_at[index] and _heard_at[index] < ring_at + BALANCE.bell_mask_s,
						"%s at %.1f s, ring at %.1f s" % [_heard[index], _heard_at[index], ring_at])


## Whatever she is saying to herself then breaks off. She speaks when the leaf is up and the dam has torn open,
## and from him nothing is heard: she does not know what becomes of him.
func test_after_the_silence_only_she_speaks(after_s: float = use_parameters([
		BALANCE.hurry_first_s - 1.0, BALANCE.hurry_first_s + 1.0])) -> void:
	_her.global_position = AT_WHEEL
	_enter(5)
	await _seconds(after_s)
	assert_eq(VoicePlayer.is_talking(), after_s > BALANCE.hurry_first_s, "she reminds herself")
	_heard.clear()
	_heard_at.clear()
	_speakers.clear()
	QuestState.choose(QuestState.SILENCE)
	var opened_at: float = _now()
	assert_false(VoicePlayer.is_talking())
	await _seconds(BALANCE.dam_tears_after_silence_s + 0.1)
	assert_true((get_tree().get_first_node_in_group(KeeperHut.GROUP) as KeeperHut).is_broken())
	assert_null(_character(&"ostap"), "he is gone")
	assert_eq(_heard, [] as Array[StringName], "nobody could understand her yet")
	await _seconds(30.0)
	assert_eq(_heard, [&"myroslava_silence_01"] as Array[StringName])
	assert_eq(_speakers, [_her] as Array[Node3D])
	assert_almost_eq(_heard_at[0], opened_at + BALANCE.dam_tears_after_silence_s + _story().crack_is_loud_s, EXACT_S)


## In a loaded game she says it if she has not said it yet, and nothing if she has.
func test_a_loaded_game_after_the_silence() -> void:
	await _load(5, QuestState.SILENCE)
	_her.global_position = AT_WHEEL
	await _seconds(8.0)
	assert_eq(_heard, [&"myroslava_silence_01"] as Array[StringName])
	await _load(5, QuestState.SILENCE, [], [&"myroslava_silence_01"])
	_her.global_position = AT_WHEEL
	await _seconds(8.0)
	assert_eq(_heard, [] as Array[StringName])


## The gangway and the hut go after the truth too, but he is not there any more.
func test_after_the_truth_nobody_speaks_when_the_hut_goes() -> void:
	_her.global_position = PLATFORM
	_enter(5)
	await _seconds(8.0)
	QuestState.choose(QuestState.TRUTH)
	await _seconds(BALANCE.dam_tears_after_truth_s + 5.0)
	assert_true((get_tree().get_first_node_in_group(KeeperHut.GROUP) as KeeperHut).is_broken())
	assert_eq(_heard.slice(-2), [&"ostap_truth_01", &"myroslava_truth_01"] as Array[StringName])
	assert_not_null(_character(&"ostap"))


## What follows then is decided by Rescue, which is not here. Wherever she goes, whatever she learns.
func test_after_the_silence_the_story_does_not_end_the_level() -> void:
	await _choose_and_wait_for_the_surge(QuestState.SILENCE)
	_heard.clear()
	_her.global_position = IN_THE_HALL
	QuestState.learn(&"told_how_it_ended")
	await _seconds(BALANCE.ending_latest_s + 5.0)
	assert_eq(_ends_at, [] as Array[float])
	assert_eq(_heard, [] as Array[StringName])


func test_the_final_shot_follows_the_last_word_in_the_hall() -> void:
	await _choose_and_wait_for_the_surge(QuestState.TRUTH)
	_her.global_position = IN_THE_HALL
	QuestState.learn(&"ostap_told_the_end")
	await _seconds(10.0)
	assert_eq(_ends_at, [] as Array[float], "nobody has told her")
	QuestState.learn(&"told_how_it_ended")
	var told_at: float = _now()
	await _seconds(BALANCE.ending_after_talk_s - 1.0)
	VoicePlayer.play(&"myroslava_arrival_01", _her)
	assert_true(await _until(func() -> bool: return not VoicePlayer.is_talking() and _now() > told_at + 5.0, 30.0))
	var silent_at: float = _now()
	assert_eq(_ends_at, [] as Array[float], "not in the middle of a line")
	await _seconds(BALANCE.ending_after_talk_s + 1.0)
	_assert_times(_ends_at, [silent_at + BALANCE.ending_after_talk_s])
	await _seconds(BALANCE.ending_latest_s)
	assert_eq(_ends_at.size(), 1, "once")


func test_the_final_shot_comes_at_the_latest_time_in_any_case() -> void:
	await _choose_and_wait_for_the_surge(QuestState.TRUTH)
	_her.global_position = WALKWAY
	await _seconds(BALANCE.ending_latest_s)
	assert_eq(_ends_at, [] as Array[float], "she is not back yet")
	_her.global_position = IN_THE_HALL
	var came_at: float = _now()
	await _seconds(BALANCE.ending_latest_s + 1.0)
	_assert_times(_ends_at, [came_at + BALANCE.ending_latest_s])


## The one who tells her is a character of the level, and he has the last word.
func test_the_final_shot_follows_a_conversation_about_what_has_happened() -> void:
	await _choose_and_wait_for_the_surge(QuestState.TRUTH)
	QuestState.learn(&"ostap_told_the_end")
	assert_true(await _until(QuestState.knows.bind(LowestTier.LOST_FACT), 30.0), "he speaks of the tier")
	var yurchyk: Character = _character(&"yurchyk")
	_her.global_position = yurchyk.global_position + Vector3.RIGHT
	yurchyk.begin_talk(_her)
	assert_true(await _until(func() -> bool: return not yurchyk.is_talking(), 90.0))
	var ended_at: float = _now()
	await _seconds(BALANCE.ending_after_talk_s + 1.0)
	_assert_times(_ends_at, [ended_at + BALANCE.ending_after_talk_s])


## After the truth Ostap comes on foot. What it was worth to him is a talk of its own, so the end
## waits for him, whoever has told her before how it has ended.
func test_after_the_truth_the_end_waits_for_ostap(she_talks: bool = use_parameters([true, false])) -> void:
	await _choose_and_wait_for_the_surge(QuestState.TRUTH)
	_her.global_position = IN_THE_HALL
	QuestState.learn(&"told_how_it_ended")
	var ostap: Character = _character(&"ostap")
	assert_true(await _until(func() -> bool: return &"ostap_came_01" in _heard, 60.0), "he calls to her")
	assert_eq(_speakers[-1], ostap)
	assert_false(ostap.is_on_the_way())
	assert_eq(Zone.number_at(get_tree(), ostap.global_position), 3)
	assert_eq(_ends_at, [] as Array[float])
	assert_true(await _until(func() -> bool: return not VoicePlayer.is_talking(), 10.0))
	var called_at: float = _now()
	if she_talks:
		await _seconds(BALANCE.ending_waits_for_ostap_s - 5.0)
		_her.global_position = ostap.global_position + Vector3.RIGHT
		assert_eq(ostap.choose_talk().id, &"ostap_truth")
		ostap.begin_talk(_her)
		assert_true(await _until(func() -> bool: return not ostap.is_talking(), 90.0))
		assert_eq(_ends_at, [] as Array[float])
		called_at = _now()
	await _seconds(BALANCE.ending_waits_for_ostap_s + 1.0)
	_assert_times(_ends_at, [called_at + (BALANCE.ending_after_talk_s if she_talks else BALANCE.ending_waits_for_ostap_s)])


## The player is switched off at the end, so a conversation would break off in the middle of a word.
func test_the_latest_time_does_not_interrupt_a_conversation() -> void:
	await _choose_and_wait_for_the_surge(QuestState.TRUTH)
	var yurchyk: Character = _character(&"yurchyk")
	_her.global_position = yurchyk.global_position + Vector3.RIGHT
	await _seconds(BALANCE.ending_latest_s - 3.0)
	yurchyk.begin_talk(_her)
	await _seconds(6.0)
	assert_true(yurchyk.is_talking())
	assert_true(await _until(func() -> bool: return not yurchyk.is_talking(), 90.0))
	assert_true(QuestState.has_heard(&"yurchyk_truth_04"), "to the last word")
	var ended_at: float = _now()
	await _seconds(1.0)
	_assert_times(_ends_at, [ended_at])


func test_the_final_shot_waits_until_the_surge_stands() -> void:
	_her.global_position = PLATFORM
	_enter(5)
	await _seconds(1.0)
	QuestState.choose(QuestState.TRUTH)
	_her.global_position = IN_THE_HALL
	await _seconds(8.0)
	QuestState.learn(&"told_how_it_ended")
	QuestState.learn(&"ostap_told_the_end")
	assert_true(await _until(func() -> bool: return not WaterSystem.is_moving(), BALANCE.water_transition_s))
	var stands_at: float = _now()
	assert_eq(_ends_at, [] as Array[float])
	await _seconds(BALANCE.ending_after_talk_s + 1.0)
	_assert_times(_ends_at, [stands_at + BALANCE.ending_after_talk_s])
	assert_gt(BALANCE.ending_after_talk_s, BALANCE.tier_breaks_after_s, "she sees the tier break away")


## She drowns on the way back, and the choice stays.
func test_a_failure_after_the_choice_loses_nothing() -> void:
	await _choose_and_wait_for_the_surge(QuestState.TRUTH)
	_her.global_position = IN_THE_HALL
	await _seconds(BALANCE.ending_latest_s - 5.0)
	var said: int = _heard.size()
	QuestState.report_failure(&"drowned")
	_her.global_position = PLATFORM
	await _seconds(20.0)
	assert_eq(_heard.size(), said, "nothing is said again")
	assert_eq(_ends_at, [] as Array[float], "she has to come back once more")
	_her.global_position = IN_THE_HALL
	await _seconds(1.0)
	QuestState.learn(&"told_how_it_ended")
	QuestState.learn(&"ostap_told_the_end")
	var told_at: float = _now()
	await _seconds(BALANCE.ending_after_talk_s + 1.0)
	_assert_times(_ends_at, [told_at + BALANCE.ending_after_talk_s])


# A saved game


## Each stage goes on after loading: what must still come does come.
func test_a_loaded_game_goes_on_in_every_stage() -> void:
	await _load(1)
	await _seconds(BALANCE.arrival_bell_first_s + 0.5)
	assert_eq(_rings.size(), 1, "stage 1: the bell calls her")

	await _load(2)
	_her.global_position = BELL_ROOM
	await _seconds(BALANCE.bell_alone_after_s + 0.5)
	assert_eq(_rings.size(), 1, "stage 2: the bell rings by itself")
	QuestState.learn(OFFER)
	await _visit(FLOORS.keys())
	assert_true(await _until(
			func() -> bool: return QuestState.get_stage() == 3, BALANCE.drought_earliest_s + 10.0))

	await _load(3)
	assert_eq(WaterSystem.get_height(), WaterSystem.level_of(DROUGHT))
	QuestState.learn(Story.STATION_SAW_IT)
	await _seconds(5.0)
	assert_eq(_heard, [] as Array[StringName], "stage 3: the water stands, and nobody says that it runs away")
	_her.global_position = Vector3(0.0, -1.45, -24.7)
	await _seconds(5.0)
	assert_eq(_heard, [&"myroslava_bricks_01"] as Array[StringName], "she sees the opening")

	await _load(4, &"", [&"dam_will_break"])
	_her.global_position = ON_GANGWAY
	assert_true(await _until(func() -> bool: return QuestState.get_stage() == 5, 10.0), "stage 4: the dam cracks")

	await _load(5)
	_her.global_position = PLATFORM
	await _seconds(BALANCE.hurry_first_s + 1.0)
	assert_eq(_heard, [&"ostap_crack_01", &"myroslava_crack_01", &"myroslava_hurry_01"] as Array[StringName], "stage 5")

	await _load(5, QuestState.TRUTH)
	_her.global_position = IN_THE_HALL
	await _seconds(BALANCE.ending_latest_s + 1.0)
	assert_eq(_ends_at.size(), 1, "after the choice: the final shot")
	assert_does_not_have(_heard, &"ostap_crack_01")
	assert_does_not_have(_heard, &"myroslava_hurry_01")


func test_what_is_in_the_saved_game_does_not_happen_again() -> void:
	var lines: Array[StringName] = LINES.keys()
	await _load(2, &"", FACTS_OF_THE_STATION, lines, 0.0, FLOORS.keys())
	_her.global_position = BELL_ROOM
	await _seconds(BALANCE.drought_earliest_s - 1.1)
	assert_eq(_rings.size(), 0)
	assert_eq(_stages, [] as Array[int])
	await _seconds(1.1)
	assert_eq(_stages, [3] as Array[int])
	QuestState.learn(Story.STATION_SAW_IT)
	_her.global_position = Vector3(0.0, -1.45, -24.7)
	await _seconds(20.0)
	await _load(5, QuestState.TRUTH, FACTS_OF_THE_STATION, lines)
	_her.global_position = PLATFORM
	await _seconds(BALANCE.choice_time_s)
	assert_eq(_heard, [] as Array[StringName])


# Without


func test_without_a_player_nothing_happens() -> void:
	_her.free()
	for stage: int in [1, 2, 4, 5]:
		if stage > 1:
			_enter(stage)
		QuestState.learn(&"dam_will_break")
		for fact: StringName in FACTS_OF_THE_STATION:
			QuestState.learn(fact)
		await _seconds(35.0)
	assert_eq(_rings.size(), 0)
	assert_eq(_heard, [] as Array[StringName])
	assert_eq(_stages, [2, 4, 5] as Array[int], "only what the test began")


func test_every_line_of_the_story_is_in_the_data() -> void:
	for id: StringName in LINES:
		var line: Lines.Line = Lines.find(id)
		assert_not_null(line, id)
		if line != null:
			assert_eq(line.speaker, LINES[id], id)
	for list: Array[StringName] in [Story.ARRIVAL_LINES, Story.ALONE_LINES, Story.DROUGHT_LINES,
			Story.BRICKS_LINES, Story.WAIT_LINES, Story.CRACK_LINES, Story.TRUTH_LINES,
			Story.SILENCE_LINES, Story.OSTAP_CAME_LINES, [Story.RUN_LINE] as Array[StringName]]:
		for id: StringName in list:
			assert_has(LINES, id)


## It is an error in the data, but the story goes on.
func test_a_line_that_is_missing_does_not_stop_the_story() -> void:
	var taken: Dictionary[StringName, Lines.Line] = {}
	for id: StringName in LINES:
		if id != &"myroslava_crack_01":
			taken[id] = Lines._lines[id]
			Lines._lines.erase(id)
	await _seconds(BALANCE.arrival_bell_first_s + BALANCE.bell_mask_s + 1.0)
	_enter(2)
	_her.global_position = BELL_ROOM
	await _seconds(BALANCE.bell_alone_after_s + BALANCE.bell_mask_s + 1.0)
	_enter(5)
	_her.global_position = PLATFORM
	await _seconds(BALANCE.hurry_second_s + 1.0)
	QuestState.choose(QuestState.TRUTH)
	await _seconds(2.0)
	Lines._lines.merge(taken)
	assert_eq(_heard, [&"myroslava_crack_01"] as Array[StringName], "the one that is there is said")
	for id: StringName in taken:
		if not id in [&"ostap_wait_01", &"ostap_came_01", &"ostap_run_01", &"myroslava_silence_01",
				&"myroslava_drought_01", &"myroslava_bricks_01"]:
			assert_push_error("\"%s\"" % id)


func test_leaving_the_level_ends_its_line() -> void:
	_enter(3)
	QuestState.learn(Story.STATION_SAW_IT)
	assert_true(await _until(VoicePlayer.is_talking, 3.0))
	_story().free()
	assert_false(VoicePlayer.is_talking())


# What the tests share


## A stage begins as a checkpoint or an event would begin it.
func _enter(stage: int) -> void:
	QuestState.begin_stage(stage)


## She stands there and looks at a point.
func _look_from(place: Vector3, camera: Camera3D, at: Vector3) -> void:
	_her.global_position = place
	Target.find_player(get_tree()).eyes = place + Vector3.UP * EYES_M
	camera.look_at_from_position(place + Vector3.UP * EYES_M, at)


## From the gangway through his hut to the porch, faster than she could run.
func _go_past_him() -> void:
	for place: Vector3 in [AT_HIS_DOOR, BESIDE_OSTAP, IN_THE_PORCH] as Array[Vector3]:
		_her.global_position = place
		await _seconds(0.2)


## She stands on each of these floors until it counts.
func _visit(floors: Array[StringName]) -> void:
	for place: StringName in floors:
		_her.global_position = FLOORS[place]
		await _seconds(BALANCE.floor_counts_after_s + 0.1)


func _choose_and_wait_for_the_surge(choice: StringName) -> void:
	_her.global_position = PLATFORM
	_enter(5)
	await _seconds(1.0)
	assert_true(QuestState.choose(choice))
	assert_true(await _until(
			func() -> bool: return not WaterSystem.is_moving() and not VoicePlayer.is_talking(), 60.0))


## What the app does with a saved game, without the file. The level is a new one then, so
## whatever remembers something is a new one here too.
func _load(
	stage: int, choice: StringName = &"", facts: Array[StringName] = [], lines: Array[StringName] = [],
	since_offer_s: float = 0.0, floors: Array[StringName] = [], since_floors_s: float = 0.0,
) -> void:
	var save: SaveGame = SaveGame.new()
	save.stage = stage
	save.choice = choice
	save.water = SURGE if not choice.is_empty() else DROUGHT if stage > 2 else WORKING
	save.facts_known = facts
	save.lines_heard = lines
	save.since_offer_s = since_offer_s
	save.floors_visited = floors
	save.since_floors_s = since_floors_s
	for node: Node in get_children():
		if node is Story or node is Characters:
			node.free()
	VoicePlayer.break_off()
	add_child_autofree(CHARACTERS.instantiate())
	add_child_autofree(STORY.instantiate())
	_join_the_hut()
	QuestState._to_load = save
	QuestState.start_level(Transform3D(Basis.IDENTITY, START))
	for list: Array in [_rings, _heard, _heard_at, _speakers, _stages, _stages_at, _ends_at]:
		list.clear()
	_her.global_position = PLACES[{1: 1, 2: 2, 3: 3, 4: 5, 5: 6}[stage] as int]
	assert_eq(QuestState.get_stage(), stage)
	await _seconds(0.05)


## As level/dry_ford.tscn joins them.
func _join_the_hut() -> void:
	var hut: KeeperHut = get_tree().get_first_node_in_group(KeeperHut.GROUP) as KeeperHut
	hut.washed_away.connect(Callable(_character(&"ostap"), &"_on_hut_washed_away"))


func _story() -> Story:
	for node: Node in get_children():
		if node is Story:
			return node as Story
	return null


func _character(who: StringName) -> Character:
	for node: Node in get_tree().get_nodes_in_group(Character.GROUP):
		if (node as Character).who == who:
			return node as Character
	return null


func _now() -> float:
	return _ticks / float(TICKS_PER_S)


func _seconds(seconds: float) -> void:
	for tick: int in roundi(seconds * TICKS_PER_S):
		await get_tree().physics_frame
		_ticks += 1


## False if the condition does not come true within the time.
func _until(condition: Callable, seconds: float) -> bool:
	for tick: int in roundi(seconds * TICKS_PER_S):
		if condition.call():
			return true
		await get_tree().physics_frame
		_ticks += 1
	return condition.call()


func _assert_times(times: Array[float], expected: Array, text: String = "") -> void:
	assert_eq(times.size(), expected.size(), "%s: %s" % [text, times])
	for index: int in mini(times.size(), expected.size()):
		assert_almost_eq(times[index], expected[index] as float, EXACT_S, "%s: number %d" % [text, index + 1])


func _on_bell_rang(_duration: float) -> void:
	_rings.append(_now())


func _on_line_began(id: StringName) -> void:
	if Lines.find(id).is_rumour or not LINES.has(id):
		return
	_heard.append(id)
	_heard_at.append(_now())
	_speakers.append(VoicePlayer._story.speaker)


func _on_stage_changed(stage: int) -> void:
	_stages.append(stage)
	_stages_at.append(_now())


func _on_level_ended(_choice: StringName) -> void:
	_ends_at.append(_now())
