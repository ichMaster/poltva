extends GutTest
## Criterion 6.5, the part of the scenes, and what happens to the speech when the player changes the language.
##
## A line that sounds goes on in its language, with its subtitle, and the next one is in the new language. Names,
## answers and hints change at once. A line without an English text or recording breaks nothing.
##
## The scenes that wait for words were made for the Ukrainian recordings. Here they go with voices that are longer by
## LongerVoices.LONGER: every line is said to its end, none begins before the one before it is over, and each scene
## comes to its end. What test_lines.gd says about the length of the recordings keeps the real ones shorter.

const BALANCE: Balance = preload("res://data/balance.tres")
const INTRO: PackedScene = preload("res://level/intro/intro.tscn")
const ENDING: PackedScene = preload("res://level/ending/ending.tscn")
const RESCUE: PackedScene = preload("res://level/ending/rescue.tscn")
const STORY: PackedScene = preload("res://level/story/story.tscn")
const PARTS: Array[PackedScene] = [
	preload("res://level/zones/zone_5_passage.tscn"), preload("res://level/zones/zone_6_sluice.tscn"),
	preload("res://level/checkpoints.tscn"), preload("res://actors/characters/characters.tscn"),
]
const TICK_S: float = WalkClock.STEP_S
## Two ticks: one for the order of the nodes, one for rounding.
const EXACT_S: float = 0.04
## Longer than any of the scenes may take.
const PATIENCE_S: float = 200.0

## Not in the data; only this test knows them. Each has another recording of the game for each language.
const FIRST: StringName = &"test_first"
const SECOND: StringName = &"test_second"
const RECORDINGS: Dictionary[StringName, Array] = {
	FIRST: [&"guard_mark_01", &"guard_who_01"], SECOND: [&"guard_mark_02", &"guard_who_02"]}
const TEXTS: Dictionary[StringName, Array] = {
	FIRST: ["Стій! Це Сухий Брід.", "Stop! This is Dry Ford."], SECOND: ["Кажи колір!", "Tell me the colour!"]}

const WORDS_OF_INTRO: Array[StringName] = [
	&"myroslava_intro_01", &"myroslava_intro_02", &"myroslava_intro_03", &"myroslava_intro_04",
	&"myroslava_intro_05", &"myroslava_intro_06", &"myroslava_intro_07", &"myroslava_intro_08",
	&"myroslava_intro_09", &"myroslava_intro_11", &"myroslava_intro_12",
]
const WORDS_OF_ENDING: Dictionary[StringName, Array] = {
	QuestState.TRUTH: [
		&"myroslava_epilogue_truth_01", &"myroslava_epilogue_truth_02", &"myroslava_end_truth_01", &"myroslava_end_truth_02"],
	QuestState.SILENCE: [
		&"myroslava_epilogue_silence_01", &"myroslava_epilogue_silence_02", &"myroslava_epilogue_silence_05",
		&"myroslava_epilogue_silence_03", &"myroslava_epilogue_silence_06", &"myroslava_epilogue_silence_07",
		&"myroslava_epilogue_silence_08", &"myroslava_epilogue_silence_04", &"myroslava_end_silence_01",
		&"myroslava_end_silence_02"],
}
const WORDS_OF_HNAT: Dictionary[StringName, Array] = {
	QuestState.TRUTH: [&"hnat_meets_01", &"hnat_meets_02", &"hnat_meets_03", &"hnat_meets_04", &"hnat_meets_05"],
	QuestState.SILENCE: [&"hnat_rescue_01", &"hnat_rescue_02", &"hnat_rescue_04", &"hnat_rescue_03"],
}
const AFTER_THE_CRACK: Array[StringName] = [
	&"ostap_crack_01", &"ostap_run_01", &"myroslava_crack_01", &"myroslava_hurry_01", &"myroslava_hurry_02"]
const AFTER_THE_BELL: Array[StringName] = [&"ostap_truth_01", &"myroslava_truth_01"]
const CHOICES: Array[StringName] = [QuestState.TRUTH, QuestState.SILENCE]

var _clock: WalkClock = WalkClock.new()
var _voices: LongerVoices = LongerVoices.new()
var _speaker: Node3D
var _now_s: float = 0.0
var _said: Array[StringName] = []
var _began_s: Dictionary[StringName, float] = {}
var _ended_s: Dictionary[StringName, float] = {}


func before_all() -> void:
	Lines.find(&"")


func before_each() -> void:
	for id: StringName in RECORDINGS:
		var line: Lines.Line = Lines.Line.new()
		line.id = id
		line.speaker = &"guard"
		for index: int in Settings.LANGUAGES.size():
			line.texts[Settings.LANGUAGES[index]] = TEXTS[id][index]
			line.audios[Settings.LANGUAGES[index]] = Lines.find(RECORDINGS[id][index] as StringName).audios["uk"]
		Lines._lines[id] = line
	_speaker = add_child_autofree(Node3D.new())
	_now_s = 0.0
	_said.clear()
	_began_s.clear()
	_ended_s.clear()
	VoicePlayer.line_began.connect(_on_line_began)
	VoicePlayer.line_ended.connect(_on_line_ended)
	get_tree().physics_frame.connect(_on_physics_frame)
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	QuestState.start_level(Transform3D.IDENTITY)
	_clock.speed_up()


func after_each() -> void:
	_clock.restore()
	get_tree().physics_frame.disconnect(_on_physics_frame)
	VoicePlayer.line_began.disconnect(_on_line_began)
	VoicePlayer.line_ended.disconnect(_on_line_ended)
	VoicePlayer.break_off()
	VoicePlayer.break_off_rumour()
	VoicePlayer.offer_skip(false)
	# The end of a bell that still rings.
	VoicePlayer._physics_process(60.0)
	_voices.end()
	Settings.reset()
	for id: StringName in RECORDINGS:
		Lines._lines.erase(id)
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	QuestState.prepare_new_game()
	QuestState.start_level(Transform3D.IDENTITY)


func _on_physics_frame() -> void:
	_now_s += TICK_S


func _on_line_began(id: StringName) -> void:
	_said.append(id)
	_began_s[id] = _now_s


func _on_line_ended(id: StringName) -> void:
	_ended_s[id] = _now_s


# Another language while somebody speaks


func test_a_line_goes_on_in_its_language_and_the_next_one_is_in_the_new_one(from: String = use_parameters(["uk", "en"])) -> void:
	var to: String = "en" if from == "uk" else "uk"
	_speak(from)
	VoicePlayer.play(FIRST, _speaker)
	VoicePlayer.play(SECOND, _speaker)
	await _wait(1.0)
	assert_eq(_shown(), "%s %s" % [_guard_in(from), _text_in(FIRST, from)])
	var at_s: float = _sound().get_playback_position()
	_speak(to)
	assert_eq(_shown(), "%s %s" % [_guard_in(to), _text_in(FIRST, from)], "the name changes at once, and the words stay")
	assert_eq(_sound().stream.resource_path, _recording_in(FIRST, from), "the voice goes on")
	assert_gte(_sound().get_playback_position(), at_s, "and does not begin anew")
	assert_true(await _until(func() -> bool: return SECOND in _said, 20.0))
	assert_almost_eq(_ended_s[FIRST] - _began_s[FIRST], _length_in(FIRST, from), EXACT_S, "to its end")
	assert_eq(_sound().stream.resource_path, _recording_in(SECOND, to))
	assert_eq(_shown(), "%s %s" % [_guard_in(to), _text_in(SECOND, to)])
	assert_true(await _until(func() -> bool: return not VoicePlayer.is_talking(), 20.0))
	assert_almost_eq(_ended_s[SECOND] - _began_s[SECOND], _length_in(SECOND, to), EXACT_S)


## The parts of a long text that is being said are those of the language in which it began.
func test_a_long_line_goes_on_with_its_next_part() -> void:
	const LONG: String = "Перше речення тут стоїть саме. Друге речення теж тут. Третє речення останнє з них."
	Lines.find(FIRST).texts = {"uk": LONG, "en": "Short."}
	Settings.text_scale = 1.5
	_speak("uk")
	VoicePlayer.play(FIRST, _speaker)
	await _wait(0.1)
	var parts: Array[String] = []
	while VoicePlayer.is_talking():
		if parts.size() == 1:
			_speak("en")
		var part: String = _shown().get_slice(": ", 1)
		if VoicePlayer.is_talking() and not part in parts:
			parts.append(part)
		await get_tree().physics_frame
	assert_gt(parts.size(), 1)
	assert_eq(" ".join(parts), LONG)


## Its letters stay as wide as they were, so its rows get no more of them than before.
func test_a_line_keeps_the_rows_of_its_language() -> void:
	const TWO_ROWS: String = ("Люди носили цеглу вночі, без ліхтарів і мовчки, "
			+ "а вранці старі двері шлюзової вже стояли замуровані.")
	const BEFORE: int = 7
	Lines.find(FIRST).texts = {"uk": TWO_ROWS, "en": "Short."}
	var parts: PackedStringArray = VoicePlayer.parts_of(TWO_ROWS, BEFORE, 1.0, "uk")
	assert_ne(parts, VoicePlayer.parts_of(TWO_ROWS, BEFORE, 1.0, "en"), "the languages differ in this text")
	_speak("uk")
	VoicePlayer.play(FIRST, _speaker)
	await _wait(0.1)
	_speak("en")
	assert_eq(VoicePlayer._story.name.length() + 1, BEFORE)
	assert_eq(VoicePlayer._story.parts, parts)


func test_a_rumour_goes_on_in_its_language_too() -> void:
	VoicePlayer.play_rumour(FIRST, _speaker)
	await _wait(0.5)
	_speak("en")
	assert_eq(_shown(), "Guard: Стій! Це Сухий Брід.")
	assert_true(await _until(func() -> bool: return _ended_s.has(FIRST), 20.0))
	assert_almost_eq(_ended_s[FIRST] - _began_s[FIRST], _length_in(FIRST, "uk"), EXACT_S)
	VoicePlayer.play_rumour(SECOND, _speaker)
	assert_eq(_shown(), "Guard: Tell me the colour!")


func test_the_hint_and_the_answers_change_at_once() -> void:
	VoicePlayer.offer_skip(true)
	VoicePlayer._since_talk_s = INF
	VoicePlayer.play(FIRST, _speaker, 0.0, true)
	await _wait(0.5)
	assert_eq((_part("SkipHint") as Label).text, "E – далі")
	_speak("en")
	assert_true((_part("SkipHint") as Label).visible)
	assert_eq((_part("SkipHint") as Label).text, "E – next")
	VoicePlayer.break_off()

	_speak("uk")
	var talk: CharacterTalk = CharacterTalk.new()
	_speaker.add_child(talk)
	var her: Node3D = _add_her(Vector3.BACK)
	talk.begin(Talks.find(&"guard_question"), her)
	assert_true(await _until(VoicePlayer.is_asking, 30.0))
	assert_eq(_answers(), ["1 – Біла", "2 – Помаранчева", "3 – Синя"])
	_speak("en")
	assert_true(VoicePlayer.is_asking(), "the question stays")
	assert_eq(_answers(), ["1 – White", "2 – Orange", "3 – Blue"])
	_speak("uk")
	assert_eq(_answers(), ["1 – Біла", "2 – Помаранчева", "3 – Синя"])
	watch_signals(talk)
	VoicePlayer.choose(1)
	assert_signal_emitted_with_parameters(talk, "answer_given", [Talks.find(&"guard_question").answers[1]])
	assert_false(VoicePlayer.is_asking())
	_speak("en")
	assert_false(VoicePlayer.is_asking(), "an answer that was given does not come back")
	talk.break_off()


# What is not there yet


func test_without_an_english_recording_the_text_stands_there_as_long_as_it_takes_to_read() -> void:
	Lines.find(FIRST).audios["en"] = "res://audio/voice/en/nobody_has_recorded_this.ogg"
	_speak("en")
	VoicePlayer.play(FIRST, _speaker)
	VoicePlayer.play(SECOND, _speaker)
	await _wait(0.1)
	assert_eq(_shown(), "Guard: Stop! This is Dry Ford.")
	assert_false(_sound().playing)
	assert_true(await _until(func() -> bool: return SECOND in _said, 20.0))
	assert_almost_eq(_ended_s[FIRST] - _began_s[FIRST],
			1.0 + _text_in(FIRST, "en").length() / VoicePlayer.LETTERS_PER_S, EXACT_S)
	assert_true(_sound().playing)


func test_without_an_english_text_the_talk_goes_on() -> void:
	Lines.find(FIRST).texts["en"] = ""
	Lines.find(FIRST).audios["en"] = "res://audio/voice/en/nobody_has_recorded_this.ogg"
	_speak("en")
	VoicePlayer.play(FIRST, _speaker)
	VoicePlayer.play(SECOND, _speaker)
	assert_true(await _until(func() -> bool: return SECOND in _said, 5.0))
	assert_eq(_shown(), "Guard: Tell me the colour!")


# The scenes with longer voices


## Without LongerVoices this file would try nothing.
func test_the_longer_voices_are_longer() -> void:
	_voices.begin(WORDS_OF_INTRO)
	assert_eq(Settings.language, "en")
	for id: StringName in WORDS_OF_INTRO:
		var usual_s: float = (load(Lines.find(id).audios["uk"]) as AudioStream).get_length()
		assert_true(ResourceLoader.exists(Lines.find(id).audio), id)
		assert_almost_eq((load(Lines.find(id).audio) as AudioStream).get_length(), usual_s * LongerVoices.LONGER, 0.01, id)
		assert_ne(Lines.find(id).text, "", id)
	_voices.end()
	assert_eq(Lines.find(WORDS_OF_INTRO[0]).audios["en"], "res://audio/voice/en/myroslava_intro_01.ogg")


func test_the_introduction_waits_for_the_words() -> void:
	_voices.begin(WORDS_OF_INTRO)
	(add_child_autofree(Camera3D.new()) as Camera3D).make_current()
	QuestState.prepare_new_game(true)
	QuestState.start_level(Transform3D.IDENTITY)
	var intro: Intro = add_child_autofree(INTRO.instantiate())
	var dark_ticks: int = 0
	while QuestState.is_in_intro() and _now_s < PATIENCE_S:
		if VoicePlayer.is_talking() and intro._darkness > 0.99:
			dark_ticks += 1
		await get_tree().physics_frame
	assert_false(QuestState.is_in_intro(), "it comes to its end")
	assert_lt(dark_ticks, 60, "she speaks while something is seen")
	_assert_said_to_the_end(WORDS_OF_INTRO)
	gut.p("the introduction takes %.1f s" % _now_s)


func test_the_final_shots_wait_for_the_words(choice: StringName = use_parameters(CHOICES)) -> void:
	var words: Array[StringName] = _names(WORDS_OF_ENDING[choice])
	_voices.begin(words)
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	var ending: Ending = add_child_autofree(ENDING.instantiate())
	var opened: Array[int] = [0]
	ending.open_credits = func(_tree: SceneTree) -> void: opened[0] += 1
	QuestState.begin_stage(QuestState.LAST_STAGE)
	assert_true(QuestState.choose(choice))
	QuestState.end_level()
	var dark_ticks: int = 0
	while opened[0] == 0 and _now_s < PATIENCE_S:
		if VoicePlayer.is_talking() and ending._darkness > 0.99:
			dark_ticks += 1
		await get_tree().physics_frame
	assert_eq(opened[0], 1, "the credits follow")
	assert_lt(dark_ticks, 60, "she speaks while something is seen")
	_assert_said_to_the_end(words)
	gut.p("the final shots after %s take %.1f s" % [choice, _now_s])


## The dam gives her a fixed time. Ostap shouts, calls after her who runs past him, and then she speaks to herself:
## all of it fits into that time, also with both reminders.
func test_everything_that_is_said_after_the_crack_fits_into_the_time_for_the_choice() -> void:
	_voices.begin(AFTER_THE_CRACK)
	var her: Node3D = _add_story()
	her.global_position = LastWays.ON_GANGWAY
	QuestState.begin_stage(QuestState.LAST_STAGE)
	var cracked_s: float = _now_s
	await _wait(1.0)
	# As fast as she runs: she is far behind his hut before he has shouted to the end.
	for place: Vector3 in [Vector3(-6.6, 3.0, -94.85), LastWays.BESIDE_OSTAP, Vector3(-11.0, 3.0, -94.85), LastWays.AT_WHEEL] as Array[Vector3]:
		her.global_position = place
		await _wait(1.5)
	await _wait(BALANCE.choice_time_s - (_now_s - cracked_s) - 0.5)
	_assert_said_to_the_end(AFTER_THE_CRACK)
	assert_almost_eq(_began_s[&"ostap_run_01"], _ended_s[&"ostap_crack_01"], EXACT_S, "he calls right after his shout")
	assert_true(QuestState.get_choice().is_empty(), "and she still has time")
	gut.p("the last word %.1f s after the crack, of %.1f s" % [_ended_s[AFTER_THE_CRACK[-1]] - cracked_s, BALANCE.choice_time_s])


## After the bell she has to be through with her words before Hnat meets her behind the door, because he is the only
## one who speaks there.
func test_what_is_said_after_the_bell_is_over_before_she_can_be_at_the_door() -> void:
	_voices.begin(AFTER_THE_BELL)
	var her: Node3D = _add_story()
	her.global_position = LastWays.ON_GANGWAY
	QuestState.begin_stage(QuestState.LAST_STAGE)
	await _wait(1.0)
	VoicePlayer.break_off()
	assert_true(QuestState.choose(QuestState.TRUTH))
	var chosen_s: float = _now_s
	assert_true(await _until(func() -> bool: return _ended_s.has(AFTER_THE_BELL[-1]), 60.0))
	var after: Array[StringName] = _said.filter(func(id: StringName) -> bool: return id in AFTER_THE_BELL)
	assert_eq(after, AFTER_THE_BELL)
	assert_gte(_began_s[AFTER_THE_BELL[1]], _ended_s[AFTER_THE_BELL[0]])
	gut.p("her words are over %.1f s after the bell" % (_ended_s[AFTER_THE_BELL[-1]] - chosen_s))


## After the bell he meets her behind the door of the hall, and after the silence he pulls her out of the water.
func test_hnat_says_everything_before_the_level_ends(choice: StringName = use_parameters(CHOICES)) -> void:
	var words: Array[StringName] = _names(WORDS_OF_HNAT[choice])
	_voices.begin(words)
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	var hall: Zone = Zone.new()
	hall.number = Rescue.HALL
	hall._floor_bounds = AABB(Vector3(-9.0, -2.0, -22.5), Vector3(18.0, 2.0, 45.0))
	add_child_autofree(hall)
	var rescue: Rescue = add_child_autofree(RESCUE.instantiate())
	var her: Target = Target.new()
	her.is_player = true
	add_child_autofree(her)
	her.global_position = Vector3(2.7, 5.6, -22.4)
	her.is_on_ground = true
	if choice == QuestState.SILENCE:
		var surface: Vector3 = rescue.get_place_in_water()
		her.global_position = surface + Vector3(0.1 - BALANCE.rescue_reach_m, -1.2, 0.0)
		her.depth_m = 1.2
		her.is_on_ground = false
	QuestState.begin_stage(QuestState.LAST_STAGE)
	assert_true(QuestState.choose(choice))
	assert_true(await _until(QuestState.is_ended, PATIENCE_S), "the level ends")
	_assert_said_to_the_end(words)
	gut.p("Hnat has said everything after %.1f s" % _now_s)


# What the tests share


func _assert_said_to_the_end(words: Array[StringName]) -> void:
	assert_eq(_said, words, "each once and in this order")
	for index: int in words.size():
		var id: StringName = words[index]
		assert_true(_ended_s.has(id), "%s is over" % id)
		if not _ended_s.has(id) or not _began_s.has(id):
			continue
		assert_almost_eq(_ended_s[id] - _began_s[id], _voices.get_length(id), EXACT_S, "%s is not cut off" % id)
		if index > 0 and _ended_s.has(words[index - 1]):
			assert_gte(_began_s[id], _ended_s[words[index - 1]], "%s waits for the line before" % id)


func _names(ids: Array) -> Array[StringName]:
	return Array(ids, TYPE_STRING_NAME, &"", null)


## Story with the characters and the places that it needs in the sluice hall, and somebody who stands for the player.
func _add_story() -> Node3D:
	for part: PackedScene in PARTS:
		add_child_autofree(part.instantiate())
	add_child_autofree(STORY.instantiate())
	return _add_her(LastWays.ON_GANGWAY)


func _add_her(place: Vector3) -> Node3D:
	var her: Node3D = add_child_autofree(Node3D.new())
	her.add_to_group(&"player")
	var target: Target = Target.new()
	target.is_player = true
	target.is_on_ground = true
	her.add_child(target)
	her.global_position = place
	return her


func _speak(language: String) -> void:
	Settings.language = language
	Settings.save()


func _guard_in(language: String) -> String:
	return "Вартовий:" if language == "uk" else "Guard:"


func _text_in(id: StringName, language: String) -> String:
	return TEXTS[id][Settings.LANGUAGES.find(language)]


func _recording_in(id: StringName, language: String) -> String:
	return "res://audio/voice/%s.ogg" % RECORDINGS[id][Settings.LANGUAGES.find(language)]


func _length_in(id: StringName, language: String) -> float:
	return (load(_recording_in(id, language)) as AudioStream).get_length() + VoicePlayer.PAUSE_S


func _part(path: String) -> Node:
	return VoicePlayer.get_node("Parts/" + path)


func _sound() -> AudioStreamPlayer3D:
	return _part("StorySound") as AudioStreamPlayer3D


func _answers() -> Array:
	return _part("Answers/Rows").get_children().map(func(row: Label) -> String: return row.text)


## The subtitle as one text.
func _shown() -> String:
	var second: Label = _part("Subtitle/Rows/Second")
	var text: String = "%s %s" % [(_part("Subtitle/Rows/First/Name") as Label).text, (_part("Subtitle/Rows/First/Text") as Label).text]
	return text + " " + second.text if second.visible else text


func _wait(seconds: float) -> void:
	for tick: int in roundi(seconds / TICK_S):
		await get_tree().physics_frame


## False if the condition does not come true within the time.
func _until(condition: Callable, seconds: float) -> bool:
	for tick: int in roundi(seconds / TICK_S):
		if condition.call():
			return true
		await get_tree().physics_frame
	return condition.call()
