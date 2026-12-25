extends GutTest
## Criterion 3.7: two story lines never overlap, a missing recording leaves the subtitle, and
## residents' lines pause for the bell and resume. Besides that, how voices come from their
## speakers, how subtitles and answers look, and which echo a voice gets. The VoicePlayer is
## the one of the game, with the lines of the game, and time passes in real physics steps.
## What is heard cannot be tested without a sound card.

const LEVEL: PackedScene = preload("res://level/dry_ford.tscn")
const PLAYER: PackedScene = preload("res://player/player.tscn")
const BALANCE: Balance = preload("res://data/balance.tres")
const TICK_S: float = 1.0 / 60.0
const MOUTH_M: float = 1.55
## The longest rumour, 6.4 s, and three lines of a conversation.
const RUMOUR: StringName = &"resident_1_ladders_01"
const TALK: Array[StringName] = [&"guard_mark_01", &"myroslava_mark_01", &"guard_mark_02"]
const COLOURS: PackedStringArray = ["Біла", "Помаранчева", "Синя"]
## Not in the data; only this test knows it.
const SILENT: StringName = &"test_without_recording"
const SILENT_TEXT: String = "Цього ще ніхто не записав."
## A bell of the test, in seconds, and how far the mixer goes on after a pause at most.
const BELL_S: float = 1.5
const MIXED_AHEAD_S: float = 0.05
## The name that stands before the subtitle of each speaker.
const NAMES: Dictionary[StringName, String] = {
	&"myroslava": "Мирослава", &"teofila": "Теофіла", &"hnat": "Гнат Цеголка", &"yurchyk": "Юрчик",
	&"ostap": "Остап", &"guard": "Вартовий", &"resident_1": "Мешканка", &"resident_2": "Мешканець",
	&"resident_3": "Старий мешканець", &"resident_4": "Молода мешканка",
}


## Sees the keys that nobody else has taken.
class KeyWitness:
	extends Node
	var seen: Array[Key] = []

	func _unhandled_key_input(event: InputEvent) -> void:
		if event.is_pressed():
			seen.append((event as InputEventKey).physical_keycode)


var _clock: WalkClock = WalkClock.new()
var _speaker: Node3D
## "began" or "ended", the line, and the physics tick.
var _events: Array[Array] = []


func before_all() -> void:
	Lines.find(RUMOUR)
	var silent: Lines.Line = Lines.Line.new()
	silent.id = SILENT
	silent.speaker = &"teofila"
	silent.text = SILENT_TEXT
	silent.audio = "res://audio/voice/%s.ogg" % SILENT
	Lines._lines[SILENT] = silent
	VoicePlayer.line_began.connect(_on_line_began)
	VoicePlayer.line_ended.connect(_on_line_ended)


func after_all() -> void:
	Lines._lines.erase(SILENT)
	VoicePlayer.line_began.disconnect(_on_line_began)
	VoicePlayer.line_ended.disconnect(_on_line_ended)


func before_each() -> void:
	_speaker = add_child_autofree(Node3D.new())
	_clock.speed_up()
	await _ticks(1)
	_events.clear()


func after_each() -> void:
	_clock.restore()
	VoicePlayer.break_off()
	VoicePlayer.break_off_rumour()
	VoicePlayer.subtitles_on = true
	# The end of a bell that still rings.
	VoicePlayer._physics_process(60.0)


# One after the other


func test_story_lines_wait_for_each_other() -> void:
	for id: StringName in TALK:
		VoicePlayer.play(id, _speaker)
	assert_true(VoicePlayer.is_talking())
	assert_true(await _until(func() -> bool: return not VoicePlayer.is_talking(), 20.0))
	assert_eq(_events.size(), 6)
	for index: int in TALK.size():
		var began: Array = _events[index * 2]
		var ended: Array = _events[index * 2 + 1]
		assert_eq(began.slice(0, 2), ["began", TALK[index]])
		assert_eq(ended.slice(0, 2), ["ended", TALK[index]], "nothing begins before it has ended")
		var length_s: float = (load(Lines.find(TALK[index]).audio) as AudioStream).get_length()
		assert_between((ended[2] - began[2]) * TICK_S, length_s, length_s + 0.5, "the whole recording of %s" % TALK[index])
		if index > 0:
			assert_between(began[2] - _events[index * 2 - 1][2], 0, 2, "without a gap")


func test_each_line_sounds_from_one_player_with_its_own_recording() -> void:
	VoicePlayer.play(TALK[0], _speaker)
	VoicePlayer.play(TALK[1], _speaker)
	await _ticks(2)
	assert_eq(_story_sound().stream.resource_path, Lines.find(TALK[0]).audio)
	assert_true(_story_sound().playing)
	await _until(func() -> bool: return _count("ended") == 1, 10.0)
	await _ticks(2)
	assert_eq(_story_sound().stream.resource_path, Lines.find(TALK[1]).audio)
	assert_true(_story_sound().playing)
	assert_false(_rumour_sound().playing)
	VoicePlayer.break_off()
	assert_false(_story_sound().playing)


func test_breaking_off_ends_the_line_and_forgets_those_that_wait() -> void:
	for id: StringName in TALK:
		VoicePlayer.play(id, _speaker)
	await _ticks(60)
	VoicePlayer.break_off()
	assert_false(VoicePlayer.is_busy())
	assert_false(_subtitle().visible)
	await _ticks(120)
	assert_eq(_told(), [["began", TALK[0]], ["ended", TALK[0]]], "the others have never begun")


func test_a_rumour_waits_for_nobody() -> void:
	VoicePlayer.play(TALK[0], _speaker)
	assert_false(VoicePlayer.play_rumour(RUMOUR, _speaker), "a story line waits")
	await _ticks(5)
	assert_false(VoicePlayer.play_rumour(RUMOUR, _speaker), "a story line sounds")
	VoicePlayer.break_off()
	VoicePlayer.ask(COLOURS)
	assert_false(VoicePlayer.play_rumour(RUMOUR, _speaker), "somebody waits for an answer")
	VoicePlayer.break_off()
	assert_true(VoicePlayer.play_rumour(RUMOUR, _speaker))
	assert_false(VoicePlayer.play_rumour(RUMOUR, _speaker), "a rumour sounds")
	assert_true(VoicePlayer.is_busy())
	assert_false(VoicePlayer.is_talking())
	VoicePlayer.break_off_rumour()
	QuestState.ring_bell()
	assert_false(VoicePlayer.play_rumour(RUMOUR, _speaker), "the bell rings")
	await _ticks(int(BALANCE.bell_mask_s / TICK_S) + 2)
	assert_true(VoicePlayer.play_rumour(RUMOUR, _speaker))


func test_a_story_line_breaks_off_a_rumour() -> void:
	assert_true(VoicePlayer.play_rumour(RUMOUR, _speaker))
	assert_true(_rumour_sound().playing)
	await _ticks(60)
	# Somebody who answers to the end of the rumour with the next one comes too late.
	var answers: Array[bool] = []
	var on_ended: Callable = func(_id: StringName) -> void: answers.append(VoicePlayer.play_rumour(RUMOUR, _speaker))
	VoicePlayer.line_ended.connect(on_ended, CONNECT_ONE_SHOT)
	VoicePlayer.play(TALK[0], _speaker)
	assert_eq(answers, [false])
	await _ticks(2)
	assert_eq(_told(), [["began", RUMOUR], ["ended", RUMOUR], ["began", TALK[0]]])
	assert_false(_rumour_sound().playing)
	assert_true(_story_sound().playing)


# Without a recording


func test_a_missing_recording_leaves_the_subtitle() -> void:
	VoicePlayer.play(SILENT, _speaker)
	VoicePlayer.play(TALK[1], _speaker)
	await _ticks(2)
	assert_true(_subtitle().visible)
	assert_eq(_shown(), "Теофіла: " + SILENT_TEXT)
	assert_false(_story_sound().playing)
	assert_true(await _until(func() -> bool: return _count("ended") == 1, 10.0))
	assert_between((_events[1][2] - _events[0][2]) * TICK_S, 2.0, 4.0, "time to read 26 letters")
	await _ticks(2)
	assert_eq(_shown(), "Мирослава: " + Lines.find(TALK[1]).text, "the talk goes on")
	assert_true(_story_sound().playing)


func test_a_longer_text_stands_longer() -> void:
	var line: Lines.Line = Lines.find(SILENT)
	line.text = SILENT_TEXT + " " + SILENT_TEXT
	VoicePlayer.play(SILENT, _speaker)
	await _until(func() -> bool: return _count("ended") == 1, 10.0)
	line.text = SILENT_TEXT
	assert_gt((_events[1][2] - _events[0][2]) * TICK_S, 4.0)


func test_a_rumour_without_a_recording_pauses_for_the_bell_too() -> void:
	assert_true(VoicePlayer.play_rumour(SILENT, _speaker))
	await _ticks(60)
	QuestState.ring_bell()
	await _ticks(int(BALANCE.bell_mask_s / TICK_S) - 5)
	assert_false(_subtitle().visible)
	await _ticks(10)
	assert_true(_subtitle().visible)
	assert_true(await _until(func() -> bool: return _count("ended") == 1, 10.0))


func test_an_unknown_line_is_one_error_and_takes_no_time() -> void:
	VoicePlayer.play(&"nobody_says_this", _speaker)
	VoicePlayer.play(TALK[1], _speaker)
	await _ticks(3)
	# GUT lets the test fail if there is a second one.
	assert_push_error("nobody_says_this")
	assert_eq(_told(), [["began", &"nobody_says_this"], ["ended", &"nobody_says_this"], ["began", TALK[1]]])
	assert_eq(_events[0][2], _events[1][2])
	assert_true(_subtitle().visible)
	VoicePlayer.break_off()
	assert_false(VoicePlayer.play_rumour(&"nobody_tells_this", _speaker))
	assert_push_error("nobody_tells_this")
	assert_false(VoicePlayer.is_busy())


# The bell


## Three seconds of a rumour, the bell, and then the rest of it.
func test_a_rumour_pauses_for_the_bell_and_goes_on_where_it_was() -> void:
	assert_true(VoicePlayer.play_rumour(RUMOUR, _speaker))
	await _ticks(180)
	assert_true(_subtitle().visible)
	var playback: AudioStreamPlayback = _rumour_sound().get_stream_playback()
	QuestState.ring_bell()
	assert_true(_rumour_sound().stream_paused, "silent at once")
	assert_false(_subtitle().visible)
	assert_true(VoicePlayer.is_busy(), "it is not over")
	await _ticks(int(BALANCE.bell_mask_s / TICK_S) - 5)
	assert_true(_rumour_sound().stream_paused, "as long as the bell rings")
	assert_false(_subtitle().visible)
	assert_eq(_count("ended"), 0)
	await _ticks(10)
	assert_false(_rumour_sound().stream_paused)
	assert_true(_subtitle().visible)
	assert_same(_rumour_sound().get_stream_playback(), playback, "the same sound, not a new one")
	assert_true(await _until(func() -> bool: return _count("ended") == 1, 10.0))
	assert_eq(_told(), [["began", RUMOUR], ["ended", RUMOUR]], "it has begun only once")
	var length_s: float = _rumour_sound().stream.get_length()
	assert_between((_events[1][2] - _events[0][2]) * TICK_S, length_s + BALANCE.bell_mask_s,
			length_s + BALANCE.bell_mask_s + 0.5, "nothing left out, nothing said twice")


func test_a_second_ring_during_the_first_makes_the_pause_longer() -> void:
	assert_true(VoicePlayer.play_rumour(RUMOUR, _speaker))
	QuestState.ring_bell()
	await _ticks(180)
	QuestState.ring_bell()
	await _ticks(int(BALANCE.bell_mask_s / TICK_S) - 5)
	assert_true(_rumour_sound().stream_paused)
	await _ticks(10)
	assert_false(_rumour_sound().stream_paused)


## By the clock of the engine's mixer, so at the normal pace. The mixer works in a thread of its own
## and in pieces: how many physics ticks go by meanwhile depends on what else the machine does.
func test_the_sound_itself_stands_still_during_the_bell() -> void:
	_clock.restore()
	assert_true(VoicePlayer.play_rumour(RUMOUR, _speaker))
	assert_true(await _until(func() -> bool: return _rumour_sound().get_playback_position() > 0.2, 5.0))
	QuestState.bell_rang.emit(BELL_S)
	var at_pause: float = _rumour_sound().get_playback_position()
	var paused_from: int = Time.get_ticks_usec()
	var last_paused: int = paused_from
	while _rumour_sound().stream_paused and last_paused - paused_from < 10_000_000:
		# It fades out in the next pieces and moves no farther then, for as long as the bell rings.
		assert_between(_rumour_sound().get_playback_position(), at_pause - 0.001, at_pause + MIXED_AHEAD_S, "it stands still")
		last_paused = Time.get_ticks_usec()
		await get_tree().physics_frame
	assert_gt((last_paused - paused_from) / 1e6, BELL_S * 0.5, "long enough to see it move if it did")
	var since_s: float = (Time.get_ticks_usec() - last_paused) / 1e6
	assert_between(_rumour_sound().get_playback_position(), at_pause - 0.001, at_pause + since_s + 2.0 * MIXED_AHEAD_S,
			"from there and not from the start")
	assert_true(await _until(func() -> bool: return _rumour_sound().get_playback_position() > at_pause + 0.3, 5.0))


func test_named_characters_go_on_through_the_bell() -> void:
	VoicePlayer.play(TALK[0], _speaker)
	await _ticks(60)
	QuestState.ring_bell()
	await _ticks(2)
	assert_true(_subtitle().visible)
	assert_true(_story_sound().playing)
	assert_false(_story_sound().stream_paused)
	assert_true(await _until(func() -> bool: return _count("ended") == 1, BALANCE.bell_mask_s))
	var length_s: float = _story_sound().stream.get_length()
	assert_between((_events[1][2] - _events[0][2]) * TICK_S, length_s, length_s + 0.5)


# Where a voice comes from


func test_a_voice_follows_its_speaker() -> void:
	_speaker.position = Vector3(2.0, 5.6, 1.0)
	VoicePlayer.play(TALK[0], _speaker)
	await _ticks(2)
	assert_almost_eq(_story_sound().global_position, Vector3(2.0, 5.6 + MOUTH_M, 1.0), Vector3.ONE * 0.001)
	_speaker.position = Vector3(4.0, 5.6, 1.0)
	await _ticks(2)
	assert_almost_eq(_story_sound().global_position, Vector3(4.0, 5.6 + MOUTH_M, 1.0), Vector3.ONE * 0.001)
	assert_eq(_story_sound().panning_strength, 1.0)


func test_a_mouth_is_used_if_there_is_one() -> void:
	var mouth: Node3D = Node3D.new()
	mouth.name = "Mouth"
	mouth.position = Vector3(0.0, 1.1, -0.2)
	_speaker.add_child(mouth)
	assert_true(VoicePlayer.play_rumour(RUMOUR, _speaker))
	await _ticks(2)
	assert_almost_eq(_rumour_sound().global_position, mouth.global_position, Vector3.ONE * 0.001)


func test_a_line_outlives_its_speaker() -> void:
	var gone_soon: Node3D = Node3D.new()
	add_child(gone_soon)
	gone_soon.position = Vector3(1.0, 0.0, 2.0)
	VoicePlayer.play(TALK[0], gone_soon)
	VoicePlayer.play(TALK[1], gone_soon)
	await _ticks(10)
	gone_soon.free()
	assert_true(await _until(func() -> bool: return not VoicePlayer.is_talking(), 10.0))
	assert_eq(_told(), [["began", TALK[0]], ["ended", TALK[0]], ["began", TALK[1]], ["ended", TALK[1]]])
	assert_almost_eq(_story_sound().global_position, Vector3(1.0, MOUTH_M, 2.0), Vector3.ONE * 0.001, "the last place")


## She speaks at her own ears. There every step would throw the voice to the other side.
func test_her_own_voice_has_no_direction() -> void:
	_speaker.add_to_group(&"player")
	VoicePlayer.play(TALK[1], _speaker)
	await _ticks(2)
	assert_eq(_story_sound().panning_strength, 0.0)


## By the rules of the engine: 6 dB less with each doubling of the distance beyond unit_size,
## never more than max_db, and an even fall to nothing at max_distance.
func test_how_far_voices_are_heard() -> void:
	for sound: AudioStreamPlayer3D in [_story_sound(), _rumour_sound()]:
		assert_eq(sound.attenuation_model, AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE)
		assert_gt(_loudness(sound, 5.0), _loudness(sound, 1.0) - 6.0, "at 5 m still more than half as loud as near")
		assert_lt(_loudness(sound, sound.max_distance * 0.8), _loudness(sound, 5.0) - 12.0)
	assert_eq(_story_sound().max_distance, BALANCE.voice_heard_m)
	assert_eq(_rumour_sound().max_distance, BALANCE.rumour_heard_m)


## The scene has no distance of its own, so that nobody changes the wrong one.
func test_only_the_balance_says_how_far_voices_are_heard() -> void:
	var parts: Node = autofree(VoicePlayer.PARTS.instantiate())
	for path: String in ["StorySound", "RumourSound"]:
		assert_eq((parts.get_node(path) as AudioStreamPlayer3D).max_distance, 0.0, path)


func test_a_subtitle_goes_when_nobody_can_hear_the_voice() -> void:
	var camera: Camera3D = add_child_autofree(Camera3D.new())
	camera.make_current()
	assert_true(VoicePlayer.play_rumour(RUMOUR, _speaker))
	_speaker.position = Vector3(0.0, 0.0, 12.0)
	await _ticks(2)
	assert_true(_subtitle().visible)
	_speaker.position = Vector3(0.0, 0.0, 16.0)
	await _ticks(2)
	assert_false(_subtitle().visible)
	VoicePlayer.play(TALK[0], _speaker)
	await _ticks(2)
	assert_true(_subtitle().visible, "a conversation is louder")


# The echo


func test_the_buses_of_the_voices() -> void:
	assert_eq(_send_of(&"Voice"), &"World", "muffled under water like everything")
	for bus: StringName in [&"EchoHall", &"EchoSmall"]:
		assert_eq(_send_of(bus), &"Voice")
		assert_true(AudioServer.is_bus_effect_enabled(AudioServer.get_bus_index(bus), 0))
	var hall: AudioEffectReverb = AudioServer.get_bus_effect(AudioServer.get_bus_index(&"EchoHall"), 0)
	var small: AudioEffectReverb = AudioServer.get_bus_effect(AudioServer.get_bus_index(&"EchoSmall"), 0)
	assert_gt(hall.room_size, small.room_size + 0.3, "longer")
	assert_gt(hall.wet, small.wet, "and louder")
	assert_eq(hall.dry, 1.0)
	assert_eq(small.dry, 1.0)
	assert_eq(AudioServer.get_bus_effect_count(AudioServer.get_bus_index(&"World")), 1, "other sounds have no echo")


## The place of the speaker decides, also that of a resident on a tier.
func test_the_echo_of_each_zone() -> void:
	add_child_autofree(LEVEL.instantiate())
	var places: Dictionary[Vector3, StringName] = {
		Vector3(0.0, 0.9, 50.0): &"EchoSmall",
		Vector3(0.0, 0.3, 33.0): &"EchoSmall",
		Vector3(6.0, 0.3, 5.0): &"EchoHall",
		Vector3(6.0, 5.6, 5.0): &"EchoHall",
		Vector3(-6.0, 8.8, -15.0): &"EchoHall",
		Vector3(2.7, 5.6, 26.5): &"EchoSmall",
		Vector3(0.0, -1.45, -50.0): &"EchoSmall",
		Vector3(6.0, 3.0, -90.0): &"EchoHall",
		Vector3(2.7, 5.6, -40.0): &"EchoSmall",
	}
	for place: Vector3 in places:
		_speaker.position = place
		VoicePlayer.play(TALK[1], _speaker)
		await _ticks(2)
		assert_eq(_story_sound().bus, places[place], "a conversation at %s" % place)
		VoicePlayer.break_off()
		assert_true(VoicePlayer.play_rumour(RUMOUR, _speaker))
		assert_eq(_rumour_sound().bus, places[place], "a rumour at %s" % place)
		VoicePlayer.break_off_rumour()


# Subtitles


func test_a_subtitle_shows_who_speaks_and_only_while_somebody_does() -> void:
	assert_false(_subtitle().visible)
	VoicePlayer.play(TALK[0], _speaker)
	await _ticks(2)
	assert_true(_subtitle().visible)
	assert_eq(_shown(), "Вартовий: Стій! Якого кольору сьогодні позначка води?")
	var name: Label = _part("Subtitle/Rows/First/Name")
	var text: Label = _part("Subtitle/Rows/First/Text")
	assert_ne(name.get_theme_color(&"font_color"), text.get_theme_color(&"font_color"))
	var talk_size: int = text.get_theme_font_size(&"font_size")
	await _until(func() -> bool: return _count("ended") == 1, 10.0)
	assert_false(_subtitle().visible)
	VoicePlayer.play_rumour(RUMOUR, _speaker)
	assert_lt(text.get_theme_font_size(&"font_size"), talk_size, "a rumour is written smaller")
	assert_lt(_subtitle().modulate.a, 1.0, "and dimmer")


## The name in the subtitle would tell her who he is before he does, also in a surge.
func test_ostap_is_a_stranger_until_she_knows_who_he_is() -> void:
	QuestState.start_level(Transform3D.IDENTITY)
	for id: StringName in [&"ostap_first_01", &"ostap_surge_02"] as Array[StringName]:
		VoicePlayer.play(id, _speaker)
		await _ticks(2)
		assert_eq(_shown(), "Незнайомець: " + Lines.find(id).text)
		VoicePlayer.break_off()
	QuestState.learn(&"ostap_is_known")
	for id: StringName in [&"ostap_first_01", &"ostap_surge_02"] as Array[StringName]:
		VoicePlayer.play(id, _speaker)
		await _ticks(2)
		assert_eq(_shown(), "Остап: " + Lines.find(id).text)
		VoicePlayer.break_off()
	QuestState.start_level(Transform3D.IDENTITY)


## A line of each of them, so the names of two speakers cannot be mixed up.
func test_every_speaker_is_called_by_name() -> void:
	QuestState.start_level(Transform3D.IDENTITY)
	QuestState.learn(&"ostap_is_known")
	var named: Dictionary[StringName, bool] = {}
	for id: StringName in Lines.get_ids():
		var speaker: StringName = Lines.find(id).speaker
		if id == SILENT or named.has(speaker):
			continue
		named[speaker] = true
		if Lines.find(id).is_rumour:
			assert_true(VoicePlayer.play_rumour(id, _speaker), id)
		else:
			VoicePlayer.play(id, _speaker)
		await _ticks(2)
		assert_eq((_part("Subtitle/Rows/First/Name") as Label).text, NAMES.get(speaker, "") + ":", id)
		VoicePlayer.break_off()
		VoicePlayer.break_off_rumour()
	assert_eq(named.size(), NAMES.size())
	QuestState.start_level(Transform3D.IDENTITY)


func test_every_line_fits_two_rows() -> void:
	for id: StringName in Lines.get_ids():
		var line: Lines.Line = Lines.find(id)
		var name: String = Lines.NAMES[line.speaker]
		if Lines.KNOWN_BY.has(line.speaker) and Lines.STRANGER.length() > name.length():
			name = Lines.STRANGER
		var before: int = name.length() + 2
		var rows: PackedStringArray = VoicePlayer.rows_of(line.text, before)
		assert_between(rows.size(), 1, 2, id)
		assert_eq(" ".join(rows), line.text, id)
		assert_lte(before + rows[0].length(), 50, "first row of %s" % id)
		if rows.size() == 2:
			assert_gt(before + line.text.length(), 45, "%s needs two rows" % id)
			assert_lte(rows[1].length(), 50, "second row of %s" % id)
			assert_false(rows[1].begins_with("—"), id)


## At the size of the screen for which the texts are set, with the longest line and three
## answers, and all other texts of the player there at the same time.
func test_no_text_covers_another() -> void:
	var player: Player = add_child_autofree(PLAYER.instantiate())
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	player.process_mode = Node.PROCESS_MODE_DISABLED
	var others: Dictionary[String, String] = {
		"Camera/Lamp/Hints/Hint": "R – крутити ручку (тримати)",
		"Camera/Weapons/Screen/Count": "12",
		"Screen/Reach": "E – Поговорити",
	}
	for path: String in others:
		(player.get_node(path) as Label).text = others[path]
		(player.get_node(path) as Label).visible = true
	var longest: Lines.Line = Lines.find(RUMOUR)
	for id: StringName in Lines.get_ids():
		if Lines.find(id).text.length() > longest.text.length():
			longest = Lines.find(id)
	VoicePlayer.play(longest.id, player)
	VoicePlayer.ask(COLOURS)
	await wait_process_frames(3)
	var screen: Rect2 = get_viewport().get_visible_rect()
	var subtitle: Rect2 = _subtitle().get_global_rect()
	var answers: Rect2 = (_part("Answers") as Control).get_global_rect()
	assert_true(_subtitle().visible and (_part("Answers") as Control).visible)
	assert_true(screen.encloses(subtitle) and screen.encloses(answers), "%s and %s on %s" % [subtitle, answers, screen])
	assert_almost_eq(subtitle.get_center().x, screen.get_center().x, 1.0)
	assert_gt(subtitle.position.y, screen.size.y * 0.75, "at the bottom")
	assert_lt(answers.end.y, subtitle.position.y, "the answers are above the subtitle")
	for path: String in others:
		var other: Rect2 = (player.get_node(path) as Label).get_global_rect()
		assert_false(other.intersects(subtitle), "%s %s and the subtitle %s" % [path, other, subtitle])
		assert_false(other.intersects(answers), "%s %s and the answers %s" % [path, other, answers])


func test_subtitles_can_be_switched_off() -> void:
	VoicePlayer.play(TALK[0], _speaker)
	await _ticks(2)
	VoicePlayer.subtitles_on = false
	assert_false(_subtitle().visible, "at once")
	VoicePlayer.ask(COLOURS)
	await _ticks(2)
	assert_false(_subtitle().visible)
	assert_true(_story_sound().playing)
	assert_true((_part("Answers") as Control).visible, "without them she could not answer")
	VoicePlayer.subtitles_on = true
	assert_true(_subtitle().visible)


# Answers


func test_the_keys_choose_an_answer_once() -> void:
	watch_signals(VoicePlayer)
	var keys: Array[Key] = [KEY_1, KEY_2, KEY_3]
	for index: int in keys.size():
		VoicePlayer.ask(COLOURS)
		assert_true(VoicePlayer.is_asking())
		assert_true((_part("Answers") as Control).visible)
		_press(keys[index])
		assert_signal_emitted_with_parameters(VoicePlayer, "answered", [index])
		assert_false(VoicePlayer.is_asking())
		assert_false((_part("Answers") as Control).visible)
		_press(keys[index])
		_press(keys[(index + 1) % 3])
		assert_signal_emit_count(VoicePlayer, "answered", index + 1, "the next keys choose nothing more")


func test_the_answers_are_written_with_their_keys() -> void:
	VoicePlayer.ask(COLOURS)
	var rows: Array[Node] = _part("Answers/Rows").get_children()
	assert_eq(rows.map(func(row: Label) -> String: return row.text), ["1 – Біла", "2 – Помаранчева", "3 – Синя"])
	VoicePlayer.ask(["Так", "Ні"])
	assert_eq(rows.map(func(row: Label) -> bool: return row.visible), [true, true, false])
	VoicePlayer.ask(["Так", "Ні", "Може", "Не знаю"])
	VoicePlayer.choose(3)
	assert_true(VoicePlayer.is_asking(), "there is no key for a fourth answer")


func test_a_debug_key_is_no_answer() -> void:
	var witness: KeyWitness = add_child_autofree(KeyWitness.new())
	watch_signals(VoicePlayer)
	VoicePlayer.ask(COLOURS)
	for key: Key in [KEY_1, KEY_2, KEY_3, KEY_7]:
		_press(key, true)
	assert_signal_not_emitted(VoicePlayer, "answered")
	assert_true(VoicePlayer.is_asking())
	assert_eq(witness.seen, [KEY_1, KEY_2, KEY_3, KEY_7] as Array[Key], "it goes on to the debug keys")


func test_a_number_does_nothing_else_while_it_is_an_answer() -> void:
	var witness: KeyWitness = add_child_autofree(KeyWitness.new())
	watch_signals(VoicePlayer)
	VoicePlayer.ask(["Так", "Ні"])
	_press(KEY_3)
	assert_true(VoicePlayer.is_asking(), "there is no third answer")
	assert_signal_not_emitted(VoicePlayer, "answered")
	_press(KEY_2)
	assert_eq(witness.seen, [] as Array[Key])
	_press(KEY_2)
	assert_eq(witness.seen, [KEY_2] as Array[Key], "afterwards the key is free again")


func test_breaking_off_takes_the_answers_away() -> void:
	watch_signals(VoicePlayer)
	VoicePlayer.ask(COLOURS)
	VoicePlayer.break_off()
	assert_false(VoicePlayer.is_asking())
	assert_false((_part("Answers") as Control).visible)
	_press(KEY_1)
	VoicePlayer.choose(0)
	assert_signal_not_emitted(VoicePlayer, "answered")


func test_a_question_can_follow_an_answer() -> void:
	var on_answered: Callable = func(_option: int) -> void: VoicePlayer.ask(["Так", "Ні"])
	VoicePlayer.answered.connect(on_answered, CONNECT_ONE_SHOT)
	VoicePlayer.ask(COLOURS)
	_press(KEY_1)
	assert_true(VoicePlayer.is_asking(), "one press answers one question")


func _story_sound() -> AudioStreamPlayer3D:
	return _part("StorySound") as AudioStreamPlayer3D


func _rumour_sound() -> AudioStreamPlayer3D:
	return _part("RumourSound") as AudioStreamPlayer3D


func _subtitle() -> Control:
	return _part("Subtitle") as Control


func _part(path: String) -> Node:
	return VoicePlayer.get_node("Parts/" + path)


## The subtitle as one text.
func _shown() -> String:
	var second: Label = _part("Subtitle/Rows/Second")
	var text: String = "%s %s" % [(_part("Subtitle/Rows/First/Name") as Label).text, (_part("Subtitle/Rows/First/Text") as Label).text]
	return text + " " + second.text if second.visible else text


func _loudness(sound: AudioStreamPlayer3D, distance_m: float) -> float:
	return (minf(sound.volume_db + linear_to_db(sound.unit_size / distance_m), sound.max_db)
			+ linear_to_db(1.0 - distance_m / sound.max_distance))


func _send_of(bus: StringName) -> StringName:
	return AudioServer.get_bus_send(AudioServer.get_bus_index(bus))


func _on_line_began(id: StringName) -> void:
	_events.append(["began", id, Engine.get_physics_frames()])


func _on_line_ended(id: StringName) -> void:
	_events.append(["ended", id, Engine.get_physics_frames()])


## What has begun and ended, without the ticks.
func _told() -> Array:
	return _events.map(func(event: Array) -> Array: return event.slice(0, 2))


func _count(what: String) -> int:
	return _events.filter(func(event: Array) -> bool: return event[0] == what).size()


func _press(key: Key, with_shift: bool = false) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.physical_keycode = key
		event.shift_pressed = with_shift
		event.pressed = pressed
		Input.parse_input_event(event)
	Input.flush_buffered_events()


func _ticks(count: int) -> void:
	for index: int in count:
		await get_tree().physics_frame


## Waits until the condition holds. False if that takes longer than the given game time.
func _until(condition: Callable, seconds: float) -> bool:
	for index: int in ceili(seconds / TICK_S):
		if condition.call():
			return true
		await get_tree().physics_frame
	return condition.call()
