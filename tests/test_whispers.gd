extends GutTest
## The beginning of the drought in stage 3, as she lives through it in the hall: the residents fall
## silent, go to the rails and look down at the water, and whisper around her that it leaves. Who
## speaks and when, what goes before it, what happens if she comes late, fails or loads a game, and that
## only the looking comes again.
##
## The hall, the bell room, the residents, the water and the VoicePlayer are those of the game. For the
## player stands a Target that is put from place to place. The clock runs fast.

const DIRECTOR: PackedScene = preload("res://actors/crowd/crowd_director.tscn")
const PARTS: Array[PackedScene] = [
	preload("res://level/zones/zone_3_hall.tscn"), preload("res://level/zones/zone_4_bell_room.tscn"),
]
const BALANCE: Balance = preload("res://data/balance.tres")
const DROUGHT: WaterSystem.State = WaterSystem.State.DROUGHT
const WORKING: WaterSystem.State = WaterSystem.State.WORKING
const STEPS_PER_S: int = 60
const CHECKPOINT: Vector3 = Vector3(0.0, 0.3, 21.4)
const GALLERY: Vector3 = Vector3(3.0, 5.6, 3.0)
const QUAY: Vector3 = Vector3(5.0, 0.3, -3.0)
const TOP_GALLERY: Vector3 = Vector3(-3.0, 8.8, -8.0)
const TUNNEL: Vector3 = Vector3(0.0, 3.1, 95.0)
const BELL_ROOM_DOOR: Vector3 = Vector3(2.7, 5.6, 22.6)
const DEEP_IN_BELL_ROOM: Vector3 = Vector3(-1.5, 5.6, 28.5)
## Where she stands, and the time of the crowd.
const VISITS: Array[Array] = [[GALLERY, 30.0], [QUAY, 200.0], [TOP_GALLERY, 350.0]]
const TALK: Array[StringName] = [&"guard_mark_01", &"myroslava_mark_01"]
const LONG_S: float = 75.0


class Whisper:
	var id: StringName
	var voice: StringName
	var began_s: float
	var ended_s: float = INF
	var speaker: Resident
	## From her to the speaker when it began.
	var way: Vector3


var _clock: WalkClock = WalkClock.new()
var _director: CrowdDirector
var _her: Target
var _steps: int = 0
var _said: Array[Whisper] = []
var _others: Array[StringName] = []


func before_each() -> void:
	_clock.speed_up()
	WaterSystem.set_state_immediately(WORKING)
	QuestState.start_level(Transform3D(Basis.IDENTITY, CHECKPOINT))
	QuestState.set_checkpoint(2, Transform3D(Basis.IDENTITY, CHECKPOINT))
	for part: PackedScene in PARTS:
		add_child_autofree(part.instantiate())
	# The solids can be asked for only after a step.
	await get_tree().physics_frame
	_director = DIRECTOR.instantiate()
	add_child_autofree(_director)
	_her = Target.new()
	_her.is_player = true
	add_child_autofree(_her)
	_said.clear()
	_others.clear()
	_steps = 0
	VoicePlayer.line_began.connect(_on_line_began)
	VoicePlayer.line_ended.connect(_on_line_ended)


func after_each() -> void:
	_clock.restore()
	VoicePlayer.line_began.disconnect(_on_line_began)
	VoicePlayer.line_ended.disconnect(_on_line_ended)
	VoicePlayer.break_off()
	VoicePlayer.break_off_rumour()
	# The end of a bell that still rings.
	VoicePlayer._physics_process(60.0)
	Settings.language = "uk"
	Settings.apply()
	WaterSystem.set_state_immediately(WORKING)
	QuestState.save_file = ""
	QuestState.start_level(Transform3D.IDENTITY)


# The data


func test_there_are_twelve_whispers_and_none_of_them_is_a_rumour() -> void:
	var whispers: Array[StringName] = _ids(Lines.get_whispers())
	assert_eq(whispers.size(), 12)
	for voice: int in [1, 2, 3, 4]:
		for number: int in [1, 2, 3]:
			assert_has(whispers, StringName("resident_%d_whisper_%02d" % [voice, number]))
	for id: StringName in _ids(Lines.get_rumours()):
		assert_does_not_have(whispers, id)
	for line: Lines.Line in Lines.get_whispers():
		assert_false(line.is_rumour, line.id)
	for id: StringName in Whispers.WHILE_IT_FALLS + ([Whispers.CALLED_OUT] as Array[StringName]):
		assert_has(whispers, id)


# The moment


func test_the_people_around_her_whisper_that_the_water_leaves(visit: Array = use_parameters(VISITS)) -> void:
	await _begin(visit[0] as Vector3, visit[1] as float)
	assert_true(await _until(QuestState.knows.bind(Whispers.TOLD), LONG_S))
	_print_log()
	var ids: Array = _said.map(func(whisper: Whisper) -> StringName: return whisper.id)
	assert_eq(_sorted(ids), _sorted(_ids(Lines.get_whispers())), "each of them, and each once")
	assert_between(_said[0].began_s, 2.0, 4.0, "the water has begun to fall")
	assert_between(_said[-1].began_s, 40.0, 54.0)
	assert_eq(_others, [] as Array[StringName], "nobody tells a rumour meanwhile")
	var numbers: Dictionary[StringName, int] = {}
	for index: int in _said.size():
		var whisper: Whisper = _said[index]
		assert_eq(whisper.speaker.voice, whisper.voice, whisper.id)
		assert_lte(whisper.way.length(), BALANCE.rumour_heard_m, "%s can be heard" % whisper.id)
		var number: int = whisper.id.right(2).to_int()
		assert_eq(number, numbers.get(whisper.voice, 0) + 1, "%s comes in its turn" % whisper.id)
		numbers[whisper.voice] = number
		if index > 0:
			var before: Whisper = _said[index - 1]
			assert_ne(whisper.voice, before.voice, "the voices alternate")
			assert_ne(whisper.speaker, before.speaker)
			assert_between(whisper.began_s - before.ended_s, -2.0, 4.0, "the pause before %s" % whisper.id)
		if index > 1:
			assert_gte(whisper.began_s, _said[index - 2].ended_s, "never three at once")
	var widest: float = 0.0
	var turns: float = 0.0
	for index: int in _said.size():
		for other: Whisper in _said:
			widest = maxf(widest, _said[index].way.angle_to(other.way))
		turns += _said[index].way.angle_to(_said[index - 1].way) if index > 0 else 0.0
	assert_gt(rad_to_deg(widest), 80.0, "from different sides")
	assert_gt(rad_to_deg(turns / (_said.size() - 1)), 30.0, "and not twice from the same one")
	assert_gte(_different(_said.map(func(whisper: Whisper) -> Resident: return whisper.speaker)), 6)
	assert_lt(_mean_pause(4, 8), _mean_pause(1, 3), "denser in the middle than at the beginning")
	assert_lt(_mean_pause(4, 8), _mean_pause(9, 11), "and than at the end")
	assert_false(_director.is_whispering())


## Half of them are true only while the water runs, and a little longer. If the English recordings together took more
## than about a twentieth longer than the Ukrainian ones, it would stand before the last of them is said.
func test_in_english_none_of_them_comes_too_late() -> void:
	Settings.language = "en"
	Settings.apply()
	await _begin(VISITS[0][0] as Vector3, VISITS[0][1] as float)
	assert_true(await _until(QuestState.knows.bind(Whispers.TOLD), LONG_S))
	var ids: Array = _said.map(func(whisper: Whisper) -> StringName: return whisper.id)
	assert_eq(_sorted(ids), _sorted(_ids(Lines.get_whispers())), "each of them, and each once")


func test_the_hall_falls_silent_one_after_the_other() -> void:
	await _begin(GALLERY, 30.0)
	var awake: int = _awake().size()
	assert_eq(_looking().size(), 0)
	await _run_for(1.0)
	var first: Array[Resident] = _looking()
	assert_between(first.size(), 1, awake - 4, "some of them have noticed it")
	var way_first_m: float = _mean_way_to_edge(first)
	var way_others_m: float = _mean_way_to_edge(_awake().filter(func(resident: Resident) -> bool: return not resident in first))
	assert_lt(way_first_m, way_others_m, "first those at the edges")
	await _run_for(5.0)
	assert_gte(_looking().size(), roundi(awake * 0.8))


func test_they_go_to_the_rails_in_twos_and_threes_and_come_back() -> void:
	await _begin(GALLERY, 30.0)
	await _run_for(14.0)
	var standing: Array[Resident] = _looking().filter(func(resident: Resident) -> bool:
			return resident.look == Resident.Look.STANDING and resident.rail.is_finite())
	assert_gte(standing.size(), 10, "at the rails")
	var together: int = 0
	for resident: Resident in standing:
		var feet: Vector3 = resident.get_position()
		assert_lt(absf(feet.x), 3.6, "resident %d stands at the edge" % resident.index)
		assert_gt(feet.y, 0.2, "and not in the canal")
		var beside: int = 0
		for other: Resident in standing:
			if other != resident and absf(other.get_position().y - feet.y) < 0.5 and other.get_position().x * feet.x > 0.0:
				var apart_m: float = other.get_position().distance_to(feet)
				assert_gt(apart_m, 0.5, "%d and %d do not stand in each other" % [resident.index, other.index])
				beside += int(apart_m < CrowdRail.TOGETHER_M)
		assert_lte(beside, 2, "resident %d belongs to no more than three" % resident.index)
		together += int(beside > 0)
	assert_gte(together, 6, "most of them stand together")
	# When two put their heads together they turn to each other.
	var leaned: Array[Resident] = []
	await _run_for(10.0, func() -> void:
			for resident: Resident in _looking():
				if resident.leans_to >= 0 and not resident in leaned:
					leaned.append(resident))
	assert_gte(leaned.size(), 6)
	assert_true(await _until(QuestState.knows.bind(Whispers.TOLD), LONG_S))
	await _run_for(Whispers.GIVES_UP_AFTER_S + CrowdDirector.LINGERS_S.y + 5.0)
	assert_lte(_looking().size(), 2, "back to their day, but for one who glances down")
	assert_gte(_awake().filter(func(resident: Resident) -> bool: return resident.mood == Resident.Mood.ROUTINE).size(), 15)


# What goes first


func test_a_conversation_goes_first_and_the_whispers_go_on_afterwards() -> void:
	await _begin(GALLERY, 30.0)
	assert_true(await _until(func() -> bool: return _said.size() == 3, 40.0))
	for id: StringName in TALK:
		VoicePlayer.play(id, _her)
	assert_lte(_said[2].ended_s, _now(), "it breaks off what is being whispered")
	assert_true(await _until(func() -> bool: return not VoicePlayer.is_talking(), 40.0))
	var over_s: float = _now()
	assert_eq(_said.size(), 3, "nobody whispers meanwhile")
	await _run_for(LONG_S)
	assert_gt(_said[3].began_s - over_s, 1.5, "after a silence")
	_assert_nothing_twice()
	assert_gte(_said.size(), 7)
	assert_true(QuestState.knows(Whispers.TOLD))


func test_an_answer_a_weapon_and_the_bell_go_first() -> void:
	await _begin(GALLERY, 30.0)
	assert_true(await _until(func() -> bool: return _said.size() == 1, 5.0))
	VoicePlayer.break_off_rumour()
	VoicePlayer.ask(["Так", "Ні"])
	await _run_for(6.0)
	assert_eq(_said.size(), 1, "while she is asked")
	VoicePlayer.break_off()
	QuestState.ring_bell()
	await _run_for(BALANCE.bell_mask_s)
	assert_eq(_said.size(), 1, "while the bell rings")
	assert_true(await _until(func() -> bool: return _said.size() == 2, 6.0))
	VoicePlayer.break_off_rumour()
	_her.holds_weapon = true
	await _run_for(8.0)
	assert_eq(_said.size(), 2, "while she holds a weapon")
	_her.holds_weapon = false
	assert_true(await _until(func() -> bool: return _said.size() >= 4, 25.0))
	_assert_nothing_twice()


## Nobody could understand the last lines.
func test_ostap_does_not_ring_while_they_whisper() -> void:
	var rings: Array[float] = []
	var count: Callable = func(_duration: float) -> void: rings.append(_now())
	QuestState.bell_rang.connect(count)
	await _begin(GALLERY, 30.0)
	assert_true(await _until(QuestState.knows.bind(Whispers.TOLD), LONG_S))
	assert_eq(rings.size(), 0)
	var told_s: float = _now()
	await _run_for(BALANCE.bell_interval_s + 1.0)
	QuestState.bell_rang.disconnect(count)
	assert_eq(rings.size(), 1, "then the rhythm of the drought begins")
	assert_gt(rings[0], told_s + BALANCE.bell_interval_s - 5.0)


# If she is somewhere else


## Then the water stands already, and nobody says any more that it runs.
func test_whoever_comes_into_the_hall_late_hears_what_is_still_true() -> void:
	await _begin(TUNNEL, 30.0)
	await _run_for(BALANCE.water_transition_s + BALANCE.whisper_holds_s + 20.0)
	assert_eq(_said.size(), 0, "nobody whispers without her")
	assert_false(QuestState.knows(Whispers.TOLD))
	assert_gte(_looking().size(), 10, "they are still at the rails")
	_put(GALLERY)
	var came_s: float = _now()
	await _run_for(LONG_S)
	assert_between(_said[0].began_s - came_s, 1.0, 5.0)
	var expected: Array = _ids(Lines.get_whispers()).filter(func(id: StringName) -> bool: return not id in Whispers.WHILE_IT_FALLS)
	assert_eq(_sorted(_said.map(func(whisper: Whisper) -> StringName: return whisper.id)), _sorted(expected))
	assert_true(QuestState.knows(Whispers.TOLD))


func test_from_the_door_of_the_bell_room_she_hears_it_and_deep_in_it_she_does_not() -> void:
	await _begin(DEEP_IN_BELL_ROOM, 30.0)
	await _run_for(15.0)
	assert_eq(_said.size(), 0)
	_put(BELL_ROOM_DOOR)
	assert_eq(Zone.number_at(get_tree(), _her.global_position) == Whispers.HALL, false, "she is not in the hall")
	await _run_for(20.0)
	assert_gte(_said.size(), 1)


# Failures and saved games


func test_a_failure_in_the_middle_repeats_nothing_and_leaves_what_is_still_true() -> void:
	await _begin(GALLERY, 30.0)
	assert_true(await _until(func() -> bool: return _said.size() == 5, 40.0))
	QuestState.report_failure(&"restart")
	assert_false(VoicePlayer.is_busy(), "the whisper is broken off")
	assert_false(WaterSystem.is_moving(), "the water stands")
	_put(CHECKPOINT)
	await _run_for(5.0)
	assert_gte(_looking().size(), 5, "they look at it")
	_put(GALLERY)
	await _run_for(LONG_S)
	_assert_nothing_twice()
	for whisper: Whisper in _said.slice(5):
		assert_does_not_have(Whispers.WHILE_IT_FALLS, whisper.id)
	assert_true(QuestState.knows(Whispers.TOLD))
	assert_gt(_said.size(), 5)


func test_it_is_saved_and_does_not_come_again() -> void:
	QuestState.save_file = ScratchFiles.path_of("whispers.json")
	await _begin(GALLERY, 30.0)
	assert_false(Whispers.TOLD in SaveGame.read_from(QuestState.save_file).facts_known)
	assert_true(await _until(QuestState.knows.bind(Whispers.TOLD), LONG_S))
	var save: SaveGame = SaveGame.read_from(QuestState.save_file)
	QuestState.delete_save()
	QuestState.save_file = ""
	assert_eq(save.stage, 3)
	assert_true(Whispers.TOLD in save.facts_known)
	assert_eq(save.lines_heard.filter(func(id: StringName) -> bool: return &"_whisper_" in id).size(), 12)
	var count: int = _said.size()
	QuestState.report_failure(&"restart")
	_put(GALLERY)
	await _run_for(20.0)
	assert_eq(_said.size(), count, "not after a failure")
	QuestState._to_load = save
	QuestState.start_level(Transform3D(Basis.IDENTITY, CHECKPOINT))
	_put(GALLERY)
	await _run_for(20.0)
	assert_eq(_said.size(), count, "nor in the loaded game")
	assert_lte(_looking().size(), 2, "and they do not stand at the rails")


## The file from the beginning of the stage: nothing has been said yet, and the water stands.
func test_a_game_that_was_left_before_the_end_tells_the_rest() -> void:
	var save: SaveGame = SaveGame.new()
	save.stage = 3
	save.water = DROUGHT
	WaterSystem.set_state_immediately(DROUGHT)
	QuestState._to_load = save
	QuestState.start_level(Transform3D(Basis.IDENTITY, CHECKPOINT))
	_put(GALLERY)
	await _run_for(LONG_S)
	assert_eq(_said.size(), 12 - Whispers.WHILE_IT_FALLS.size())
	assert_true(QuestState.knows(Whispers.TOLD))


# The next times


func test_when_the_water_falls_again_they_only_look(stage: int = use_parameters([3, 4])) -> void:
	QuestState.learn(Whispers.TOLD)
	_put(GALLERY)
	_director.set_time_s(30.0)
	QuestState.set_checkpoint(stage, Transform3D(Basis.IDENTITY, CHECKPOINT))
	await _run_for(1.0)
	WaterSystem.request_state(DROUGHT)
	await _run_for(12.0)
	assert_gte(_looking().size(), 10)
	assert_eq(_said.size(), 0)
	await _run_for(CrowdDirector.LOOKS_S.y + 5.0)
	assert_lte(_looking().size(), 2)
	assert_eq(_said.size(), 0)


func test_in_a_drought_somebody_stops_at_the_rail_now_and_then() -> void:
	WaterSystem.set_state_immediately(DROUGHT)
	_put(GALLERY)
	_director.set_time_s(30.0)
	var glanced: Array[int] = []
	var most: Array[int] = [0]
	await _run_for(150.0, func() -> void:
			var looking: Array[Resident] = _looking()
			most[0] = maxi(most[0], looking.size())
			for resident: Resident in looking:
				if not resident.index in glanced:
					glanced.append(resident.index))
	assert_between(glanced.size(), 3, 11)
	assert_eq(most[0], 1, "one at a time")
	WaterSystem.set_state_immediately(WORKING)
	glanced.clear()
	await _run_for(80.0)
	assert_eq(_looking().size(), 0)


func test_at_the_working_level_nobody_whispers() -> void:
	_put(GALLERY)
	QuestState.begin_stage(4)
	WaterSystem.set_state_immediately(WORKING)
	await _run_for(20.0)
	assert_eq(_said.size(), 0)
	assert_eq(_looking().size(), 0)


func test_without_a_player_nobody_whispers_and_a_voice_ends_with_the_level() -> void:
	_her.is_active = false
	QuestState.begin_stage(3)
	await _run_for(10.0)
	assert_eq(_said.size(), 0)
	_her.is_active = true
	_put(GALLERY)
	assert_true(await _until(func() -> bool: return _said.size() == 1, 10.0))
	assert_true(VoicePlayer.is_busy())
	_director.free()
	assert_false(VoicePlayer.is_busy())


# What the tests share


func _begin(place: Vector3, time_s: float) -> void:
	_put(place)
	_director.set_time_s(time_s)
	await _run_for(2.0)
	_steps = 0
	_others.clear()
	QuestState.begin_stage(3)


func _put(feet: Vector3) -> void:
	_her.global_position = feet
	_her.eyes = feet + Vector3.UP * 1.6


func _awake() -> Array[Resident]:
	return _director.get_residents().filter(func(resident: Resident) -> bool: return not resident.is_hidden)


func _looking() -> Array[Resident]:
	return _director.get_residents().filter(func(resident: Resident) -> bool: return resident.has_seen_water())


func _mean_way_to_edge(residents: Array[Resident]) -> float:
	var sum_m: float = 0.0
	for resident: Resident in residents:
		sum_m += CrowdRoom.way_to_edge_m(resident.get_position())
	return sum_m / maxf(residents.size(), 1.0)


## The mean time between two whispers, from the end of one to the beginning of the next.
func _mean_pause(first: int, last: int) -> float:
	var sum_s: float = 0.0
	for index: int in range(first, last + 1):
		sum_s += _said[index].began_s - _said[index - 1].ended_s
	return sum_s / (last - first + 1)


func _assert_nothing_twice() -> void:
	assert_eq(_different(_said.map(func(whisper: Whisper) -> StringName: return whisper.id)), _said.size(), "each once")


func _different(values: Array) -> int:
	var seen: Array = []
	for value: Variant in values:
		if not value in seen:
			seen.append(value)
	return seen.size()


func _sorted(ids: Array) -> Array:
	var names: Array = ids.map(func(id: StringName) -> String: return String(id))
	names.sort()
	return names


func _ids(lines: Array[Lines.Line]) -> Array[StringName]:
	var ids: Array[StringName] = []
	for line: Lines.Line in lines:
		ids.append(line.id)
	return ids


func _print_log() -> void:
	for whisper: Whisper in _said:
		gut.p("%6.2f s to %6.2f s  %s  resident %d, %.1f m away (%.1f, %.1f, %.1f)" % [
			whisper.began_s, whisper.ended_s, whisper.id, whisper.speaker.index, whisper.way.length(),
			whisper.way.x, whisper.way.y, whisper.way.z])


func _now() -> float:
	return _steps / float(STEPS_PER_S)


func _run_for(seconds: float, each_step: Callable = Callable()) -> void:
	for step: int in roundi(seconds * STEPS_PER_S):
		await get_tree().physics_frame
		_steps += 1
		if each_step.is_valid():
			each_step.call()


func _until(condition: Callable, seconds: float) -> bool:
	for step: int in roundi(seconds * STEPS_PER_S):
		if condition.call():
			return true
		await get_tree().physics_frame
		_steps += 1
	return condition.call()


func _on_line_began(id: StringName) -> void:
	var line: Lines.Line = Lines.find(id)
	if not line.is_whisper:
		_others.append(id)
		return
	var whisper: Whisper = Whisper.new()
	whisper.id = id
	whisper.voice = line.speaker
	whisper.began_s = _now()
	for resident: Resident in _director.get_residents():
		if resident.figure == VoicePlayer._whispers[-1].speaker:
			whisper.speaker = resident
			whisper.way = resident.get_position() - _her.global_position
	_said.append(whisper)


func _on_line_ended(id: StringName) -> void:
	for whisper: Whisper in _said:
		if whisper.id == id:
			whisper.ended_s = _now()
