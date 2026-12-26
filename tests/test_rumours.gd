extends GutTest
## Proves criterion 3.6: there are 20 rumours and two more for each choice, each can be heard, and
## none is told when its conditions are not met. Also who tells one, when, in which order, and what
## ends it early, and that how her choice has ended goes before everything else (part of criterion
## 4.3).
##
## The rumours, the water, the facts and the VoicePlayer are real. A director with a few people
## who stand still takes the place of the crowd.

const BALANCE: Balance = preload("res://data/balance.tres")
const WATERS: Array[WaterSystem.State] = [
	WaterSystem.State.DROUGHT, WaterSystem.State.WORKING, WaterSystem.State.SURGE]
const VOICES: Array[StringName] = [&"resident_1", &"resident_2", &"resident_3", &"resident_4"]
const CHARACTERS: Array[StringName] = [&"guard", &"sych", &"teofila", &"hnat", &"yurchyk", &"ostap"]
const TICK_S: float = 1.0 / 60.0
## Longer than any pause, so whoever is silent for so long is silent for a reason.
const LONG_S: float = BALANCE.rumour_longest_pause_s + 5.0
## Once the pause is over and nothing is in the way, somebody speaks within this time.
const SOON_S: float = 1.0


## Takes the place of the crowd: it does nothing but answer who is there.
class StandInDirector:
	extends CrowdDirector

	var people: Array[Resident] = []

	func _enter_tree() -> void:
		pass

	func _ready() -> void:
		pass

	func _exit_tree() -> void:
		pass

	func _process(_delta: float) -> void:
		pass

	func _physics_process(_delta: float) -> void:
		pass

	func get_residents() -> Array[Resident]:
		return people


var director: StandInDirector
var rumours: Rumours
var player: Target

var _clock: WalkClock = WalkClock.new()
## What was begun and ended, and in which physics tick.
var _begun: Array[StringName] = []
var _begun_at: Array[int] = []
var _ended: Array[StringName] = []
var _ended_at: Array[int] = []
## The rumours as they stand in the file.
var _entries: Array = []
## Held, so that a recording is read from the disk only once.
var _recordings: Array[Resource] = []


func before_all() -> void:
	_entries = JSON.parse_string(FileAccess.get_file_as_string(Lines.FILE))
	_entries = _entries.filter(func(entry: Dictionary) -> bool: return entry["kind"] == "rumour")
	for entry: Dictionary in _entries:
		_recordings.append(load("res://" + (entry["audio"] as String)))
	VoicePlayer.line_began.connect(_on_line_began)
	VoicePlayer.line_ended.connect(_on_line_ended)


func after_all() -> void:
	VoicePlayer.line_began.disconnect(_on_line_began)
	VoicePlayer.line_ended.disconnect(_on_line_ended)
	_recordings.clear()


func before_each() -> void:
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	QuestState.start_level(Transform3D.IDENTITY)
	_clear_records()
	player = Target.new()
	player.is_player = true
	add_child_autofree(player)
	_add_rumours()


func after_each() -> void:
	_clock.restore()
	VoicePlayer.break_off()
	VoicePlayer.break_off_rumour()
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	QuestState.start_level(Transform3D.IDENTITY)


# The rumours and their conditions


## The two of each choice come on top, from different people.
func test_there_are_exactly_28_and_each_voice_has_some() -> void:
	assert_eq(Lines.get_rumours().size(), 28)
	for voice: StringName in VOICES:
		var own: Array[Lines.Line] = Lines.get_rumours().filter(func(line: Lines.Line) -> bool:
				return line.speaker == voice and not _is_about_outcome(line))
		assert_eq(own.size(), 6, "%s has rumours" % voice)
	for choice: StringName in QuestState.CHOICE_FACTS:
		var news: Array[StringName] = _news_of(choice)
		assert_eq(news.size(), 2, "about the %s" % choice)
		assert_ne(Lines.find(news[0]).speaker, Lines.find(news[1]).speaker)


## The facts are those that the characters teach her when she talks to everybody in every water
## state, under the conditions of data/talks.json, and what she does in the end.
func test_each_can_be_heard_in_the_game() -> void:
	_add_one_of_each_voice()
	var heard: Array[StringName] = []
	for step: StringName in [&"", &"talks", QuestState.SILENCE, QuestState.TRUTH]:
		if step in QuestState.CHOICE_FACTS:
			_choose(step)
		if step != &"":
			_talk_to_everybody()
		for water: WaterSystem.State in WATERS:
			WaterSystem.set_state_immediately(water)
			for index: int in 20:
				var id: StringName = _hear_next()
				if id != &"" and not id in heard:
					heard.append(id)
	for line: Lines.Line in Lines.get_rumours():
		assert_true(line.id in heard, "%s was told" % line.id)


## Somebody with this voice alone, so it must be this person who tells all of them.
func test_each_voice_tells_all_of_its_rumours(voice: StringName = use_parameters(VOICES)) -> void:
	_add_person(voice, Vector3(0.0, 0.0, -2.0))
	var heard: Array[StringName] = []
	for choice: StringName in [&"", QuestState.TRUTH, QuestState.SILENCE]:
		if choice != &"":
			_choose(choice)
			# News of somebody else would keep this person waiting.
			for line: Lines.Line in Lines.get_rumours():
				if line.speaker != voice:
					QuestState.hear(line.id)
		_talk_to_everybody()
		for water: WaterSystem.State in WATERS:
			WaterSystem.set_state_immediately(water)
			for index: int in 20:
				var id: StringName = _hear_next()
				if id == &"":
					break
				assert_false(id in heard, "%s is told once, because those of the others are left" % id)
				heard.append(id)
	heard.sort()
	var own: Array[StringName] = []
	for line: Lines.Line in Lines.get_rumours():
		if line.speaker == voice:
			own.append(line.id)
	own.sort()
	assert_eq(heard, own)


## Three water states with all sets of the facts that count, before the choice and after each of the
## two. In each case two rounds are told: all that fit, and no other.
func test_none_is_told_whose_conditions_are_not_met() -> void:
	var facts: Array[StringName] = _facts_of_rumours()
	assert_eq(facts.size(), 8, "facts that count, besides those of the choice")
	var wrong: Array[String] = []
	var combinations: int = 0
	for choice: StringName in [&"", QuestState.TRUTH, QuestState.SILENCE]:
		for water: WaterSystem.State in WATERS:
			for bits: int in 1 << facts.size():
				var known: Array[StringName] = []
				for index: int in facts.size():
					if bits & (1 << index):
						known.append(facts[index])
				if choice != &"":
					known.append(QuestState.CHOICE_FACTS[choice])
				if choice == QuestState.TRUTH:
					known.append(LowestTier.LOST_FACT)
				var fitting: Array[StringName] = _fitting(water, known)
				var heard: Array[StringName] = _hear_two_rounds(water, known, fitting.size(), choice)
				var first: Array[StringName] = heard.slice(0, fitting.size())
				var second: Array[StringName] = heard.slice(fitting.size())
				first.sort()
				second.sort()
				if first != fitting or second != fitting:
					wrong.append("%s %s %s: %s" % [choice, Lines.name_of(water), known, heard])
				combinations += 1
	assert_eq(combinations, 2304)
	assert_eq(wrong, [] as Array[String], "told in the first and the second round")


func test_the_question_for_a_voice_is_answered_by_the_conditions() -> void:
	assert_eq(_ids(rumours.allowed_for(&"resident_1")), [&"resident_1_boat_01"] as Array[StringName])
	QuestState.learn(&"water_is_counted")
	WaterSystem.set_state_immediately(WaterSystem.State.DROUGHT)
	assert_eq(_ids(rumours.allowed_for(&"resident_1")),
			[&"resident_1_bricks_01", &"resident_1_surges_01"] as Array[StringName])
	assert_eq(_ids(rumours.allowed_for(&"myroslava")), [] as Array[StringName])


# The order


## A long time in the station, in which the water changes and she learns things, in an order
## that is the same in every run.
func test_a_new_one_goes_before_a_known_one_and_none_comes_twice_in_a_row() -> void:
	_add_one_of_each_voice()
	var facts: Array[StringName] = _facts_of_rumours()
	var chance: RandomNumberGenerator = RandomNumberGenerator.new()
	chance.seed = 5
	var heard: Array[StringName] = []
	var repeated: int = 0
	for index: int in 400:
		if index % 7 == 0:
			WaterSystem.set_state_immediately(WATERS[chance.randi_range(0, 2)])
		if index % 40 == 39 and not facts.is_empty():
			QuestState.learn(facts.pop_at(chance.randi_range(0, facts.size() - 1)))
		var fitting: Array[StringName] = _fitting(WaterSystem.get_state(), QuestState.get_facts())
		var fresh: Array[StringName] = fitting.filter(func(id: StringName) -> bool: return not id in heard)
		var id: StringName = _hear_next()
		if not id in fitting:
			fail_test("%s was told, and only %s fit" % [id, fitting])
			return
		if not fresh.is_empty():
			assert_true(id in fresh, "%s, while %s were not told yet" % [id, fresh])
			if fresh.any(_has_conditions):
				assert_true(_has_conditions(id), "%s, while others answer to what has happened" % id)
		elif not heard.is_empty():
			repeated += 1
			assert_ne(id, heard.back(), "never the same again")
		heard.append(id)
	assert_eq(facts.size(), 0, "everything was learned")
	assert_gt(repeated, 300, "most were told again")


## The boat goes first in every round, but not when it was the end of the one before.
func test_the_last_of_a_round_does_not_begin_the_next() -> void:
	_add_one_of_each_voice()
	var with_the_boat: Resident = director.people[0]
	with_the_boat.is_hidden = true
	for index: int in 5:
		assert_ne(_hear_next(), &"")
	for person: Resident in director.people:
		person.is_hidden = person != with_the_boat
	assert_eq(_hear_next(), &"resident_1_boat_01", "the only one that is left")
	assert_eq(_hear_next(), &"", "not twice in a row")
	director.people[1].is_hidden = false
	assert_eq(Lines.find(_hear_next()).speaker, &"resident_2")
	assert_eq(_hear_next(), &"resident_1_boat_01", "now it may come again")


func test_one_that_no_longer_fits_waits_for_its_water() -> void:
	_add_one_of_each_voice()
	var heard: Array[StringName] = [_hear_next()]
	var waiting: StringName = &"resident_1_boat_01" if heard[0] != &"resident_1_boat_01" else &"resident_3_knees_01"
	WaterSystem.set_state_immediately(WaterSystem.State.DROUGHT)
	for index: int in 30:
		heard.append(_hear_next())
	assert_false(waiting in heard, "%s is about the usual water" % waiting)
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	assert_eq(_hear_next(), waiting, "the only one that was not told yet")


## With one number everything is the same again, with another one it is not.
func test_the_seed_makes_a_run_repeatable() -> void:
	var runs: Array[Array] = []
	for random_seed: int in [7, 7, 8]:
		_add_rumours(random_seed)
		_add_one_of_each_voice()
		var run: Array = []
		for index: int in 12:
			run.append([_hear_next(), _pause_before_last_s])
		runs.append(run)
	assert_eq(runs[0], runs[1])
	assert_ne(runs[0], runs[2])


# How it has ended


## Before anything else that fits, though nothing at all was told yet, and one after another. The
## outcome of the other choice is never told.
func test_news_of_the_outcome_goes_first(choice: StringName = use_parameters([QuestState.TRUTH, QuestState.SILENCE])) -> void:
	_add_one_of_each_voice()
	assert_false(_is_about_outcome(Lines.find(_hear_next())), "nothing has happened yet")
	_choose(choice)
	_talk_to_everybody()
	var news: Array[StringName] = _news_of(choice)
	var first: Array[StringName] = [_hear_next(), _hear_next()]
	assert_ne(first[0], first[1])
	for id: StringName in first:
		assert_true(id in news, "%s is about the outcome" % id)
	var later: Array[StringName] = []
	for index: int in 40:
		later.append(_hear_next())
	assert_false(later[0] in news, "then the others have their turn")
	assert_gt(later.count(news[0]), 0, "it comes again in the next round")
	for id: StringName in later:
		assert_true(id in news or not _is_about_outcome(Lines.find(id)), "%s has not happened" % id)


## She can be back before the surge has taken the tier. Until then people speak of other things.
func test_there_is_no_news_of_the_truth_before_the_tier_is_lost() -> void:
	_add_one_of_each_voice()
	WaterSystem.set_state_immediately(WaterSystem.State.DROUGHT)
	QuestState.begin_stage(5)
	assert_true(QuestState.choose(QuestState.TRUTH))
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	for index: int in 20:
		var id: StringName = _hear_next()
		assert_ne(id, &"")
		assert_false(_is_about_outcome(Lines.find(id)), "%s has not happened" % id)
	QuestState.learn(LowestTier.LOST_FACT)
	assert_true(_hear_next() in _news_of(QuestState.TRUTH))


## Somebody who has no news keeps silent as long as she has not heard all of it, so that it is not
## put off by a pause. Whoever has news and comes near speaks at once.
func test_nobody_tells_anything_else_before_the_news() -> void:
	_choose(QuestState.TRUTH)
	_add_person(&"resident_4", Vector3(1.0, 0.0, 0.0))
	assert_eq(_hear_next(LONG_S), &"")
	for voice: StringName in [&"resident_1", &"resident_3"] as Array[StringName]:
		var with_news: Resident = _add_person(voice, Vector3(-3.0, 0.0, 0.0))
		var id: StringName = _hear_next()
		assert_true(id in _news_of(QuestState.TRUTH), "%s" % id)
		assert_eq(Lines.find(id).speaker, voice)
		with_news.is_hidden = true
	assert_eq(Lines.find(_hear_next()).speaker, &"resident_4", "she has heard all of it")


## The rules for every rumour hold for the news too: not while the bell rings, and a pause after it.
func test_news_keeps_the_pauses() -> void:
	_choose(QuestState.TRUTH)
	_add_one_of_each_voice()
	_clock.speed_up()
	await _wait(LONG_S)
	assert_eq(_begun.size(), 1)
	assert_true(await _until(func() -> bool: return _begun.size() == 2, LONG_S))
	assert_between((_begun_at[1] - _ended_at[0]) * TICK_S, BALANCE.rumour_shortest_pause_s - 2.0 * TICK_S,
			BALANCE.rumour_longest_pause_s + SOON_S)


## A saved game remembers what she has heard. The people who tell it are new ones.
func test_news_that_was_heard_before_the_game_was_loaded_waits_like_the_others() -> void:
	_choose(QuestState.SILENCE)
	_news_of(QuestState.SILENCE).map(QuestState.hear)
	_add_person(&"resident_1", Vector3(1.0, 0.0, 0.0))
	assert_eq(Lines.find(_hear_next()).speaker, &"resident_1")


# Who speaks


func test_it_is_somebody_near() -> void:
	var person: Resident = _add_person(&"resident_4", Vector3(BALANCE.rumour_radius_m + 0.1, 0.0, 0.0))
	assert_eq(_hear_next(LONG_S), &"", "too far away")
	person.figure.position = Vector3(0.0, BALANCE.rumour_radius_m + 0.1, 0.0)
	assert_eq(_hear_next(LONG_S), &"", "too far above")
	person.figure.position = Vector3(BALANCE.rumour_radius_m - 0.1, 0.0, 0.0)
	assert_eq(_hear_next(SOON_S), &"resident_4_bell_01", "near enough")


func test_it_is_somebody_who_can_speak() -> void:
	var person: Resident = _add_person(&"resident_4", Vector3(2.0, 0.0, 0.0))
	person.is_hidden = true
	assert_eq(_hear_next(LONG_S), &"", "behind the curtain")
	person.is_hidden = false
	for mood: Resident.Mood in [Resident.Mood.HUSHED, Resident.Mood.WATCHING, Resident.Mood.FLEEING, Resident.Mood.HELPING]:
		person.mood = mood
		assert_eq(_hear_next(LONG_S), &"", Resident.Mood.keys()[mood])
	person.mood = Resident.Mood.ROUTINE
	person.walker = ResidentWalker.new()
	person.walker.motion = ResidentWalker.Motion.CLIMBING
	assert_eq(_hear_next(LONG_S), &"", "on a ladder")
	person.walker.motion = ResidentWalker.Motion.STANDING
	assert_eq(_hear_next(SOON_S), &"resident_4_bell_01")


func test_nobody_speaks_without_a_player() -> void:
	_add_one_of_each_voice()
	player.is_active = false
	assert_eq(_hear_next(LONG_S), &"")


func test_the_nearest_of_those_whom_she_sees_speaks() -> void:
	var camera: Camera3D = Camera3D.new()
	camera.position = Vector3.UP * 1.6
	add_child_autofree(camera)
	camera.make_current()
	var behind: Resident = _add_person(&"resident_4", Vector3(0.0, 0.0, 1.0))
	var ahead: Resident = _add_person(&"resident_4", Vector3(0.0, 0.0, -3.0))
	var farther: Resident = _add_person(&"resident_4", Vector3(0.5, 0.0, -4.0))
	await wait_physics_frames(2)
	assert_eq(_who_speaks_first(), ahead)
	ahead.is_hidden = true
	assert_eq(_who_speaks_first(), farther)
	# In front of her, but behind a wall, is no better than behind her.
	ahead.is_hidden = false
	var wall: Block = Block.new()
	wall.size = Vector3(4.0, 3.0, 0.2)
	wall.position = Vector3(0.0, 1.5, -2.0)
	add_child_autofree(wall)
	await wait_physics_frames(2)
	assert_eq(_who_speaks_first(), behind)
	behind.is_hidden = true
	assert_eq(_who_speaks_first(), ahead, "a voice through the wall if nobody else is there")


# The time, with every physics tick of the engine


func test_the_pauses_are_as_long_as_the_balance_says_and_differ() -> void:
	_add_one_of_each_voice()
	var started: int = Engine.get_physics_frames()
	_clock.speed_up()
	assert_true(await _until(func() -> bool: return _ended.size() == 12, 12 * LONG_S * 1.5))
	var shortest: float = INF
	var longest: float = 0.0
	for index: int in 12:
		var from: int = started if index == 0 else _ended_at[index - 1]
		var pause_s: float = (_begun_at[index] - from) * TICK_S
		shortest = minf(shortest, pause_s)
		longest = maxf(longest, pause_s)
	gut.p("12 pauses between %.1f and %.1f s" % [shortest, longest])
	assert_gte(shortest, BALANCE.rumour_shortest_pause_s - 2.0 * TICK_S)
	assert_lte(longest, BALANCE.rumour_longest_pause_s + SOON_S)
	# With the seed of the scene the 12 pauses reach into the first and the last third.
	var range_s: float = BALANCE.rumour_longest_pause_s - BALANCE.rumour_shortest_pause_s
	assert_gt(longest, BALANCE.rumour_longest_pause_s - range_s / 3.0)
	assert_lt(shortest, BALANCE.rumour_shortest_pause_s + range_s / 3.0)


func test_whoever_speaks_is_marked_from_the_beginning_to_the_end() -> void:
	_add_one_of_each_voice()
	_clock.speed_up()
	assert_true(await _until(_is_told, LONG_S))
	var speaker: Resident = _find_speaker()
	assert_eq(speaker.voice, Lines.find(_begun[0]).speaker)
	while _ended.is_empty():
		assert_eq(_find_speaker(), speaker, "one, and always the same")
		await get_tree().physics_frame
	assert_null(_find_speaker())


## The people look at the water then. The line waits, and is told to its end.
func test_the_bell_only_interrupts_a_rumour() -> void:
	var person: Resident = _add_person(&"resident_4", Vector3(2.0, 0.0, 0.0))
	_clock.speed_up()
	assert_true(await _until(_is_told, LONG_S))
	await _wait(1.0)
	QuestState.ring_bell()
	person.mood = Resident.Mood.WATCHING
	await _wait(BALANCE.bell_mask_s - 0.1)
	assert_true(person.is_speaking, "still the same line")
	assert_eq(_ended.size(), 0)
	person.mood = Resident.Mood.ROUTINE
	assert_true(await _until(_is_over, LONG_S))
	assert_false(person.is_speaking)
	assert_gt((_ended_at[0] - _begun_at[0]) * TICK_S, BALANCE.bell_mask_s + 1.0)
	await _wait(LONG_S)
	assert_eq(_begun.size(), 1, "it was told, so it does not come again right after itself")


func test_nobody_begins_while_the_bell_rings() -> void:
	_add_one_of_each_voice()
	_clock.speed_up()
	for ring: int in ceili(LONG_S / BALANCE.bell_mask_s) + 1:
		QuestState.ring_bell()
		await _wait(BALANCE.bell_mask_s - 0.1)
	assert_eq(_begun.size(), 0)
	assert_true(await _until(_is_told, SOON_S), "right after it")


func test_nobody_begins_while_she_holds_a_weapon() -> void:
	_add_one_of_each_voice()
	player.holds_weapon = true
	_clock.speed_up()
	await _wait(LONG_S)
	assert_eq(_begun.size(), 0)
	player.holds_weapon = false
	assert_true(await _until(_is_told, SOON_S), "once it is away")


## This voice has one rumour now, so it comes again only if it counts as not told.
func test_a_line_is_broken_off_when_its_speaker_is_hushed_or_flees(
		mood: Resident.Mood = use_parameters([Resident.Mood.HUSHED, Resident.Mood.FLEEING, Resident.Mood.HELPING])) -> void:
	var person: Resident = _add_person(&"resident_4", Vector3(2.0, 0.0, 0.0))
	_clock.speed_up()
	assert_true(await _until(_is_told, LONG_S))
	await _wait(0.5)
	person.mood = mood
	await _wait(0.1)
	assert_false(person.is_speaking)
	assert_false(VoicePlayer.is_busy(), "the voice is silent")
	assert_eq(_ended.size(), 1)
	person.mood = Resident.Mood.ROUTINE
	await _wait(BALANCE.rumour_shortest_pause_s - 0.5)
	assert_eq(_begun.size(), 1, "not at once")
	assert_true(await _until(func() -> bool: return _begun.size() == 2, LONG_S))
	assert_eq(_begun[1], _begun[0])


## The director may be the one who silences the voice, as soon as it hushes somebody.
func test_a_line_that_the_director_breaks_off_counts_as_not_told() -> void:
	var person: Resident = _add_person(&"resident_4", Vector3(2.0, 0.0, 0.0))
	_clock.speed_up()
	assert_true(await _until(_is_told, LONG_S))
	VoicePlayer.break_off_rumour()
	person.mood = Resident.Mood.HUSHED
	assert_false(person.is_speaking)
	await _wait(1.0)
	person.mood = Resident.Mood.ROUTINE
	assert_true(await _until(func() -> bool: return _begun.size() == 2, LONG_S))
	assert_eq(_begun[1], _begun[0])


func test_a_conversation_goes_first() -> void:
	var person: Resident = _add_person(&"resident_4", Vector3(2.0, 0.0, 0.0))
	_clock.speed_up()
	assert_true(await _until(_is_told, LONG_S))
	await _wait(0.5)
	var talk: Array[StringName] = Talks.find(&"teofila_bell").lines
	for repeat: int in 4:
		for id: StringName in talk:
			VoicePlayer.play(id, person.figure)
	assert_false(person.is_speaking)
	assert_true(await _until(func() -> bool: return not VoicePlayer.is_talking(), 300.0))
	var is_over_at: int = Engine.get_physics_frames()
	assert_eq(_begun.count(&"resident_4_bell_01"), 1, "no rumour in between")
	assert_true(await _until(func() -> bool: return _begun.back() == &"resident_4_bell_01", LONG_S),
			"it was broken off, so it is told again")
	assert_gte((_begun_at.back() - is_over_at) * TICK_S, BALANCE.rumour_shortest_pause_s - 2.0 * TICK_S)


## Also if the pause was over before the conversation began.
func test_after_a_conversation_there_is_silence_first() -> void:
	var person: Resident = _add_person(&"resident_4", Vector3(2.0, 0.0, 0.0))
	player.holds_weapon = true
	_clock.speed_up()
	await _wait(LONG_S)
	VoicePlayer.play(&"teofila_bell_01", person.figure)
	player.holds_weapon = false
	assert_true(await _until(func() -> bool: return not VoicePlayer.is_talking(), 60.0))
	await _wait(BALANCE.rumour_shortest_pause_s - 0.1)
	assert_eq(_begun, [&"teofila_bell_01"] as Array[StringName])
	assert_true(await _until(func() -> bool: return _begun.size() == 2, SOON_S))


func test_nobody_begins_while_she_is_asked() -> void:
	_add_one_of_each_voice()
	VoicePlayer.ask(PackedStringArray(["Біла", "Синя"]))
	_clock.speed_up()
	await _wait(LONG_S)
	VoicePlayer.choose(0)
	await _wait(BALANCE.rumour_shortest_pause_s - 0.1)
	assert_eq(_begun.size(), 0)
	assert_true(await _until(_is_told, LONG_S))


func test_after_a_failure_there_is_silence_first() -> void:
	var person: Resident = _add_person(&"resident_4", Vector3(2.0, 0.0, 0.0))
	_clock.speed_up()
	assert_true(await _until(_is_told, LONG_S))
	await _wait(0.5)
	QuestState.report_failure(&"hits")
	assert_false(person.is_speaking)
	assert_false(VoicePlayer.is_busy())
	await _wait(BALANCE.rumour_shortest_pause_s - 0.1)
	assert_eq(_begun.size(), 1)
	assert_true(await _until(func() -> bool: return _begun.size() == 2, LONG_S))
	assert_eq(_begun[1], _begun[0], "it was broken off, so it is told again")


## A failure just before the end of a pause begins a new one.
func test_a_failure_in_a_pause_begins_a_new_one() -> void:
	_add_one_of_each_voice()
	player.holds_weapon = true
	_clock.speed_up()
	await _wait(LONG_S)
	QuestState.report_failure(&"hits")
	player.holds_weapon = false
	await _wait(BALANCE.rumour_shortest_pause_s - 0.1)
	assert_eq(_begun.size(), 0)
	assert_true(await _until(_is_told, LONG_S))


## What is being told goes on. What people say about a water state waits until the water is there.
func test_when_the_water_begins_to_change() -> void:
	var person: Resident = _add_person(&"resident_1", Vector3(2.0, 0.0, 0.0))
	_clock.speed_up()
	assert_true(await _until(_is_told, LONG_S))
	assert_eq(_begun[0], &"resident_1_boat_01")
	await _wait(0.5)
	WaterSystem.request_state(WaterSystem.State.DROUGHT)
	await _wait(1.0)
	assert_true(person.is_speaking, "the line is finished")
	assert_true(await _until(func() -> bool: return _begun.size() == 2, BALANCE.water_transition_s + LONG_S))
	assert_false(WaterSystem.is_moving())
	assert_eq(_begun[1], &"resident_1_bricks_01")
	WaterSystem.request_state(WaterSystem.State.WORKING)
	await _wait(BALANCE.water_transition_s + LONG_S)
	assert_eq(_begun.size(), 2, "the boat was told to its end, and those of the others are left")


func test_a_voice_does_not_outlive_the_level() -> void:
	_add_person(&"resident_4", Vector3(2.0, 0.0, 0.0))
	_clock.speed_up()
	assert_true(await _until(_is_told, LONG_S))
	director.free()
	assert_false(VoicePlayer.is_busy())


# Parts


func _add_rumours(random_seed: int = 1) -> void:
	if is_instance_valid(director):
		director.free()
	director = StandInDirector.new()
	rumours = Rumours.new()
	rumours.random_seed = random_seed
	director.add_child(rumours)
	add_child_autofree(director)


func _add_person(voice: StringName, place: Vector3) -> Resident:
	var person: Resident = Resident.new()
	person.index = director.people.size()
	person.voice = voice
	person.figure = Figure.new()
	director.add_child(person.figure)
	person.figure.position = place
	director.people.append(person)
	return person


func _add_one_of_each_voice() -> void:
	for index: int in VOICES.size():
		_add_person(VOICES[index], Vector3(2.0, 0.0, 0.0).rotated(Vector3.UP, index * TAU / VOICES.size()))


func _find_speaker() -> Resident:
	var speaking: Array[Resident] = director.people.filter(func(person: Resident) -> bool: return person.is_speaking)
	assert_lte(speaking.size(), 1, "one at a time")
	return null if speaking.is_empty() else speaking[0]


func _is_told() -> bool:
	return not _begun.is_empty()


func _is_over() -> bool:
	return not _ended.is_empty()


func _clear_records() -> void:
	_begun.clear()
	_begun_at.clear()
	_ended.clear()
	_ended_at.clear()


func _on_line_began(id: StringName) -> void:
	_begun.append(id)
	_begun_at.append(Engine.get_physics_frames())


func _on_line_ended(id: StringName) -> void:
	_ended.append(id)
	_ended_at.append(Engine.get_physics_frames())


## Game time in the steps of the engine.
func _wait(seconds: float) -> void:
	for index: int in roundi(seconds / TICK_S):
		await get_tree().physics_frame


func _until(condition: Callable, seconds: float) -> bool:
	for index: int in ceili(seconds / TICK_S):
		if condition.call():
			return true
		await get_tree().physics_frame
	return condition.call()


# Without waiting: the time of the pauses is counted by hand, and a line ends when it has begun


var _pause_before_last_s: float = 0.0


## Lets the time pass until somebody tells a rumour, and ends the line at once. Whoever ends it
## while its speaker is neither hushed nor gone ends it like its last word.
func _hear_next(limit_s: float = LONG_S) -> StringName:
	var count: int = _begun.size()
	_pause_before_last_s = 0.0
	while _begun.size() == count and _pause_before_last_s < limit_s:
		rumours.advance(0.1)
		_pause_before_last_s += 0.1
	if _begun.size() == count:
		return &""
	var speaker: Resident = _find_speaker()
	if speaker == null or speaker.voice != Lines.find(_begun.back()).speaker:
		fail_test("%s is told by the wrong person" % _begun.back())
	VoicePlayer.break_off_rumour()
	rumours.advance(0.0)
	return _begun.back()


## Who speaks first to somebody who has not heard any rumour yet. Goes on speaking.
func _who_speaks_first() -> Resident:
	rumours.free()
	rumours = Rumours.new()
	director.add_child(rumours)
	var count: int = _begun.size()
	for index: int in ceili(LONG_S / 0.1):
		if _begun.size() > count:
			break
		rumours.advance(0.1)
	return _find_speaker()


func _hear_two_rounds(water: WaterSystem.State, known: Array[StringName], size: int, choice: StringName = &"") -> Array[StringName]:
	QuestState.start_level(Transform3D.IDENTITY)
	if choice != &"":
		_choose(choice)
	WaterSystem.set_state_immediately(water)
	known.map(QuestState.learn)
	_add_rumours()
	_add_one_of_each_voice()
	var heard: Array[StringName] = []
	for index: int in 2 * size:
		heard.append(_hear_next())
	return heard


## What fits by the file itself, sorted.
func _fitting(water: WaterSystem.State, known: Array[StringName]) -> Array[StringName]:
	var found: Array[StringName] = []
	for entry: Dictionary in _entries:
		var requires: Array = entry["requires"]
		var unless: Array = entry.get("unless", [])
		if entry["water"] in ["any", ["drought", "working", "surge"][water]] \
				and requires.all(func(fact: String) -> bool: return StringName(fact) in known) \
				and not unless.any(func(fact: String) -> bool: return StringName(fact) in known):
			found.append(StringName(entry["id"] as String))
	found.sort()
	return found


## Without those of the choice, which she learns only by choosing, and what follows from it.
func _facts_of_rumours() -> Array[StringName]:
	var facts: Array[StringName] = []
	for line: Lines.Line in Lines.get_rumours():
		for fact: StringName in line.requires + line.unless:
			if not fact in facts and not fact in QuestState.CHOICE_FACTS.values() and fact != LowestTier.LOST_FACT:
				facts.append(fact)
	return facts


func _is_about_outcome(line: Lines.Line) -> bool:
	return line.requires.any(func(fact: StringName) -> bool: return fact in QuestState.CHOICE_FACTS.values())


## The dam has cracked, she has made her choice, and the surge stands. After the truth it has taken
## the lowest tier.
func _choose(choice: StringName) -> void:
	WaterSystem.set_state_immediately(WaterSystem.State.DROUGHT)
	QuestState.start_level(Transform3D.IDENTITY)
	QuestState.begin_stage(5)
	assert_true(QuestState.choose(choice))
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	if choice == QuestState.TRUTH:
		QuestState.learn(LowestTier.LOST_FACT)


## The rumours about the outcome of a choice.
func _news_of(choice: StringName) -> Array[StringName]:
	return _ids(Lines.get_rumours().filter(func(line: Lines.Line) -> bool: return QuestState.CHOICE_FACTS[choice] in line.requires))


func _has_conditions(id: StringName) -> bool:
	return Lines.find(id).water != Lines.ANY or not Lines.find(id).requires.is_empty()


func _ids(lines: Array[Lines.Line]) -> Array[StringName]:
	var ids: Array[StringName] = []
	for line: Lines.Line in lines:
		ids.append(line.id)
	# sort() does not put names in the order of their letters.
	ids.sort_custom(func(one: StringName, other: StringName) -> bool: return String(one) < String(other))
	return ids


## She buys a map and talks to everybody in every water state, until nobody has anything new to teach. For each
## the first talk that is allowed is the one that is held, and of the answers she gives all in turn.
func _talk_to_everybody() -> void:
	var before: WaterSystem.State = WaterSystem.get_state()
	var known: int = -1
	QuestState.learn(&"tunnels_are_on_the_map")
	while known < QuestState.get_facts().size():
		known = QuestState.get_facts().size()
		for water: WaterSystem.State in WATERS:
			WaterSystem.set_state_immediately(water)
			for who: StringName in CHARACTERS:
				var talk: Talks.Talk = Talks.allowed_with(who)[0]
				talk.get_facts().map(QuestState.learn)
				for answer: Talks.Answer in talk.answers:
					Talks.find(answer.then).get_facts().map(QuestState.learn)
	WaterSystem.set_state_immediately(before)
