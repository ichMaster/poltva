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
## The screen for which the texts are set.
const SCREEN: Vector2i = Vector2i(1920, 1080)
const MOUTH_M: float = 1.55
## The longest rumour, 6.4 s, and three lines of a conversation.
const RUMOUR: StringName = &"resident_1_ladders_01"
const TALK: Array[StringName] = [&"guard_mark_01", &"myroslava_mark_01", &"guard_mark_02"]
const WHISPERS: Array[StringName] = [&"resident_1_whisper_01", &"resident_3_whisper_01", &"resident_4_whisper_01"]
const MANTRA: StringName = &"myroslava_aside_mantra_01"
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
	&"ostap": "Остап", &"guard": "Вартовий", &"sych": "Сич", &"resident_1": "Мешканка", &"resident_2": "Мешканець",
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
	Settings.reset()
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


## Her mantra keeps nobody waiting: whoever begins ends it, and it dies away.
func test_everything_breaks_the_mantra_off(
		what: String = use_parameters(["talk", "rumour", "whisper", "question", "bell", "end"])) -> void:
	assert_true(VoicePlayer.play_mantra(MANTRA, _speaker))
	assert_false(VoicePlayer.play_mantra(MANTRA, _speaker), "once is enough")
	await _ticks(60)
	assert_false(VoicePlayer.is_busy())
	assert_false(VoicePlayer.is_talking())
	assert_true(_mantra_sound().playing)
	var volume: float = _mantra_sound().volume_linear
	match what:
		"talk":
			VoicePlayer.play(TALK[0], _speaker)
		"rumour":
			assert_true(VoicePlayer.play_rumour(RUMOUR, _speaker))
		"whisper":
			assert_gt(VoicePlayer.play_whisper(WHISPERS[0], _speaker), 0.0)
		"question":
			VoicePlayer.ask(COLOURS)
		"bell":
			QuestState.ring_bell()
		"end":
			VoicePlayer.break_off_rumour()
	assert_eq(_told().slice(0, 2), [["began", MANTRA], ["ended", MANTRA]], "at once")
	await _ticks(6)
	assert_true(_mantra_sound().playing, "the voice does not stop with a jerk")
	assert_between(_mantra_sound().volume_linear, volume * 0.2, volume * 0.8)
	await _ticks(10)
	assert_false(_mantra_sound().playing)
	VoicePlayer.break_off()
	VoicePlayer.break_off_rumour()
	VoicePlayer._physics_process(60.0)
	assert_true(VoicePlayer.play_mantra(MANTRA, _speaker))
	assert_almost_eq(_mantra_sound().volume_linear, volume, 0.001, "as loud as before")


func test_the_mantra_waits_like_a_rumour() -> void:
	VoicePlayer.play(TALK[0], _speaker)
	assert_false(VoicePlayer.play_mantra(MANTRA, _speaker), "somebody speaks")
	VoicePlayer.break_off()
	VoicePlayer.ask(COLOURS)
	assert_false(VoicePlayer.play_mantra(MANTRA, _speaker), "somebody waits for an answer")
	VoicePlayer.break_off()
	QuestState.ring_bell()
	assert_false(VoicePlayer.play_mantra(MANTRA, _speaker), "the bell rings")


## She hears it at her own ears. The recording is about as loud as one of her remarks, so 6 dB less make it
## as quiet as the quietest of them.
func test_the_mantra_is_quieter_than_a_remark_and_has_the_same_subtitle() -> void:
	_speaker.add_to_group(&"player")
	assert_true(VoicePlayer.play_rumour(&"myroslava_aside_idle_01", _speaker))
	await _ticks(2)
	var size: int = _letter_size("Subtitle/Rows/First/Text")
	var tint: Color = _subtitle().modulate
	VoicePlayer.break_off_rumour()
	assert_true(VoicePlayer.play_mantra(MANTRA, _speaker))
	await _ticks(2)
	assert_eq(_mantra_sound().attenuation_model, AudioStreamPlayer3D.ATTENUATION_DISABLED)
	assert_almost_eq(_mantra_sound().volume_db, _rumour_sound().max_db - 6.0, 0.1)
	assert_eq(_mantra_sound().panning_strength, 0.0)
	assert_eq(_letter_size("Subtitle/Rows/First/Text"), size)
	assert_eq(_subtitle().modulate, tint)
	assert_true(_subtitle().visible)
	assert_eq((_part("Subtitle/Rows/First/Text") as Label).text, "Тихо, Полтво,")
	assert_eq((_part("Subtitle/Rows/Second") as Label).text, "тихо, не буди нам лиха.")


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


## Two residents at most, never the same one twice, and only while nobody else says anything.
func test_two_whispers_may_sound_at_once() -> void:
	var others: Array[Node3D] = []
	for number: int in 3:
		others.append(add_child_autofree(Node3D.new()) as Node3D)
	var length_s: float = VoicePlayer.play_whisper(WHISPERS[0], others[0])
	assert_almost_eq(length_s, (load(Lines.find(WHISPERS[0]).audio) as AudioStream).get_length(), 0.5)
	assert_true(VoicePlayer.is_busy())
	assert_false(VoicePlayer.is_talking(), "it is no conversation")
	assert_true(QuestState.has_heard(WHISPERS[0]))
	assert_eq(VoicePlayer.play_whisper(WHISPERS[1], others[0]), 0.0, "the same person")
	assert_gt(VoicePlayer.play_whisper(WHISPERS[1], others[1]), 0.0)
	assert_eq(VoicePlayer.play_whisper(WHISPERS[2], others[2]), 0.0, "a third one")
	assert_false(VoicePlayer.play_rumour(RUMOUR, others[2]), "nor a rumour")
	assert_eq(_told(), [["began", WHISPERS[0]], ["began", WHISPERS[1]]])
	var sounds: Array[Node] = _part("WhisperSounds").get_children()
	assert_ne((sounds[0] as AudioStreamPlayer3D).stream, (sounds[1] as AudioStreamPlayer3D).stream)
	assert_true(await _until(func() -> bool: return _count("ended") == 2, 15.0))
	assert_false(VoicePlayer.is_busy())
	assert_gt(VoicePlayer.play_whisper(WHISPERS[2], others[2]), 0.0)


func test_the_subtitle_belongs_to_the_whisper_that_began_last() -> void:
	var other: Node3D = add_child_autofree(Node3D.new())
	VoicePlayer.play_whisper(WHISPERS[0], _speaker)
	await _ticks(1)
	assert_string_contains(_shown(), Lines.find(WHISPERS[0]).text.left(12))
	assert_eq(_subtitle().modulate, VoicePlayer.RUMOUR_TINT, "in the style of a rumour")
	await _ticks(60)
	VoicePlayer.play_whisper(WHISPERS[1], other)
	await _ticks(1)
	assert_string_contains(_shown(), Lines.find(WHISPERS[1]).text.left(12))


func test_a_whisper_is_refused_while_somebody_else_speaks_and_during_the_bell() -> void:
	VoicePlayer.play(TALK[0], _speaker)
	assert_eq(VoicePlayer.play_whisper(WHISPERS[0], _speaker), 0.0, "a conversation")
	VoicePlayer.break_off()
	VoicePlayer.ask(COLOURS)
	assert_eq(VoicePlayer.play_whisper(WHISPERS[0], _speaker), 0.0, "an answer is awaited")
	VoicePlayer.break_off()
	VoicePlayer.play_rumour(RUMOUR, _speaker)
	assert_eq(VoicePlayer.play_whisper(WHISPERS[0], _speaker), 0.0, "a rumour")
	VoicePlayer.break_off_rumour()
	QuestState.bell_rang.emit(BELL_S)
	assert_eq(VoicePlayer.play_whisper(WHISPERS[0], _speaker), 0.0, "the bell")


func test_a_conversation_breaks_off_all_whispers_and_the_bell_makes_them_pause() -> void:
	var other: Node3D = add_child_autofree(Node3D.new())
	VoicePlayer.play_whisper(WHISPERS[0], _speaker)
	VoicePlayer.play_whisper(WHISPERS[1], other)
	await _ticks(2)
	QuestState.bell_rang.emit(BELL_S)
	assert_false(_subtitle().visible, "nobody can understand it")
	for sound: AudioStreamPlayer3D in _part("WhisperSounds").get_children():
		assert_true(sound.stream_paused)
	await _ticks(roundi(BELL_S / TICK_S) + 1)
	for sound: AudioStreamPlayer3D in _part("WhisperSounds").get_children():
		assert_false(sound.stream_paused)
	assert_true(_subtitle().visible)
	assert_eq(_count("ended"), 0)
	VoicePlayer.play(TALK[0], _speaker)
	assert_eq(_count("ended"), 2)
	assert_true(VoicePlayer.is_talking())


func test_a_whisper_that_is_called_out_is_heard_farther_away() -> void:
	VoicePlayer.play_whisper(WHISPERS[0], _speaker)
	var other: Node3D = add_child_autofree(Node3D.new())
	VoicePlayer.play_whisper(WHISPERS[1], other, 5.0)
	var sounds: Array[Node] = _part("WhisperSounds").get_children()
	assert_eq((sounds[0] as AudioStreamPlayer3D).max_distance, BALANCE.rumour_heard_m)
	assert_eq((sounds[1] as AudioStreamPlayer3D).max_distance, BALANCE.voice_heard_m)
	assert_eq((sounds[1] as AudioStreamPlayer3D).volume_db - (sounds[0] as AudioStreamPlayer3D).volume_db, 5.0)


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
	for path: String in ["StorySound", "RumourSound", "MantraSound"]:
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
	assert_eq(_send_of(&"Voice"), &"Ears", "muffled under water like everything")
	for bus: StringName in ZoneEcho.BUSES:
		assert_eq(_send_of(bus), &"Voice")
		assert_true(AudioServer.is_bus_effect_enabled(AudioServer.get_bus_index(bus), ZoneEcho.REVERB_EFFECT))


## The place of the speaker decides, also that of a resident on a tier, and not that of the player.
func test_the_echo_of_each_zone() -> void:
	add_child_autofree(LEVEL.instantiate())
	var places: Dictionary[Vector3, StringName] = {
		Vector3(0.0, 0.9, 50.0): &"EchoTunnel",
		Vector3(0.0, 0.3, 33.0): &"EchoSmall",
		Vector3(6.0, 0.3, 5.0): &"EchoHall",
		Vector3(6.0, 5.6, 5.0): &"EchoHall",
		Vector3(-6.0, 8.8, -15.0): &"EchoHall",
		Vector3(2.7, 5.6, 26.5): &"EchoBellRoom",
		Vector3(0.0, -1.45, -50.0): &"EchoPassage",
		Vector3(6.0, 3.0, -90.0): &"EchoSluice",
		Vector3(2.7, 5.6, -40.0): &"EchoWalkway",
	}
	var camera: Camera3D = add_child_autofree(Camera3D.new())
	camera.position = Vector3(6.0, 1.9, 5.0)
	camera.make_current()
	for place: Vector3 in places:
		_speaker.position = place
		VoicePlayer.play(TALK[1], _speaker)
		await _ticks(2)
		assert_eq(_story_sound().bus, places[place], "a conversation at %s" % place)
		VoicePlayer.break_off()
		assert_true(VoicePlayer.play_rumour(RUMOUR, _speaker))
		assert_eq(_rumour_sound().bus, places[place], "a rumour at %s" % place)
		VoicePlayer.break_off_rumour()


## Over the pictures of the introduction and of the end she is heard close by, wherever the camera
## stands. Between them the same camera in the same place has the echo of its zone.
func test_what_is_told_over_pictures_has_no_echo() -> void:
	add_child_autofree(LEVEL.instantiate())
	var camera: Camera3D = add_child_autofree(Camera3D.new())
	camera.make_current()
	QuestState.prepare_new_game(true)
	QuestState.start_level(Transform3D.IDENTITY)
	assert_true(QuestState.begin_intro())
	await _assert_told_from(camera, true, "in the introduction")
	QuestState.end_intro()
	await _assert_told_from(camera, false, "after the introduction")
	QuestState.begin_stage(QuestState.LAST_STAGE)
	assert_true(QuestState.choose(QuestState.SILENCE))
	await _assert_told_from(camera, false, "after the choice")
	QuestState.end_level()
	assert_true(QuestState.is_ended())
	await _assert_told_from(camera, true, "at the end")
	assert_eq(AudioServer.get_bus_effect_count(AudioServer.get_bus_index(&"Voice")), 0, "nothing echoes there")
	QuestState.prepare_new_game()
	QuestState.start_level(Transform3D.IDENTITY)


func _assert_told_from(camera: Camera3D, is_dry: bool, when: String) -> void:
	var echoes: Dictionary[Vector3, StringName] = {
		Vector3(0.0, 4.7, -9.4): &"EchoHall", Vector3(0.0, 2.5, 50.0): &"EchoTunnel", Vector3(6.0, 4.6, -90.0): &"EchoSluice",
	}
	for place: Vector3 in echoes:
		camera.position = place
		VoicePlayer.break_off()
		VoicePlayer.play(TALK[1], camera)
		await _ticks(2)
		assert_eq(_story_sound().bus, &"Voice" if is_dry else echoes[place], "%s at %s" % [when, place])
	VoicePlayer.break_off()


# Subtitles


func test_a_subtitle_shows_who_speaks_and_only_while_somebody_does() -> void:
	assert_false(_subtitle().visible)
	VoicePlayer.play(TALK[0], _speaker)
	await _ticks(2)
	assert_true(_subtitle().visible)
	assert_eq(_shown(), "Вартовий: " + Lines.find(TALK[0]).text)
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
	for text_scale: float in Settings.TEXT_SCALES:
		var in_parts: int = 0
		for id: StringName in Lines.get_ids():
			var line: Lines.Line = Lines.find(id)
			var before: int = _longest_name(line).length() + 2
			var parts: PackedStringArray = VoicePlayer.parts_of(line.text, before, text_scale)
			assert_eq(" ".join(parts), line.text, "%s says everything" % id)
			in_parts += int(parts.size() > 1)
			for part: String in parts:
				assert_false(part.begins_with("—"), id)
				var rows: PackedStringArray = VoicePlayer.rows_of(part, before, text_scale)
				assert_between(rows.size(), 1, 2, id)
				assert_eq(" ".join(rows), part, id)
				assert_lte(before + rows[0].length(), int(50 / text_scale), "first row of %s at %s" % [id, text_scale])
				if rows.size() == 2:
					assert_gt(before + part.length(), int(45 / text_scale), "%s needs two rows" % id)
					assert_lte(rows[1].length(), int(50 / text_scale), "second row of %s at %s" % [id, text_scale])
					assert_false(rows[1].begins_with("—"), id)
		if text_scale == 1.0:
			assert_eq(in_parts, 0, "at the usual size every line stands there whole")


func test_a_text_is_divided_after_a_sentence_and_only_if_it_must_be() -> void:
	var text: String = "Посуха — добра пора мурувати. Прошу не заважати моїм людям."
	assert_eq(VoicePlayer.parts_of(text, 14), PackedStringArray([text]))
	assert_eq(VoicePlayer.parts_of(text, 14, 1.5),
			PackedStringArray(["Посуха — добра пора мурувати.", "Прошу не заважати моїм людям."]))
	var endless: String = "Слово".repeat(40)
	assert_eq(VoicePlayer.parts_of(endless, 14), PackedStringArray([endless]), "there is nowhere to divide it")


## At the size of the screen for which the texts are set, with the widest line and three answers,
## and all other texts of the player there at the same time.
func test_no_text_covers_another() -> void:
	var player: Player = add_child_autofree(PLAYER.instantiate())
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	player.process_mode = Node.PROCESS_MODE_DISABLED
	var window: Window = get_window()
	var usual_size: Vector2i = window.size
	window.size = SCREEN
	var others: Dictionary[String, String] = {
		"Camera/Lamp/Hints/Hint": "R – крутити ручку (тримати)",
		"Camera/Weapons/Screen/Count": "12",
		"Screen/Reach": "E – Поговорити",
		"Purse/Screen/Note": "E – протерти гарпунник",
	}
	for path: String in others:
		(player.get_node(path) as Label).text = others[path]
		(player.get_node(path) as Label).visible = true
	for text_scale: float in Settings.TEXT_SCALES:
		Settings.text_scale = text_scale
		Settings.save()
		VoicePlayer.play(_widest_line(text_scale), player)
		VoicePlayer.ask(COLOURS)
		await wait_process_frames(3)
		var screen: Rect2 = get_viewport().get_visible_rect()
		var subtitle: Rect2 = _subtitle().get_global_rect()
		var answers: Rect2 = (_part("Answers") as Control).get_global_rect()
		assert_true(_subtitle().visible and (_part("Answers") as Control).visible)
		assert_true((_part("Subtitle/Rows/Second") as Label).visible, "two rows")
		assert_true(screen.encloses(subtitle) and screen.encloses(answers), "%s and %s on %s" % [subtitle, answers, screen])
		assert_almost_eq(subtitle.get_center().x, screen.get_center().x, 1.0)
		assert_eq(screen.size, Vector2(SCREEN))
		# Larger letters may take a little more of the picture.
		var highest: float = 0.75 if text_scale == 1.0 else 0.7
		assert_gt(subtitle.position.y, screen.size.y * highest, "at the bottom at %s" % text_scale)
		assert_lt(answers.end.y, subtitle.position.y, "the answers are above the subtitle")
		for path: String in others:
			var other: Rect2 = _written_rect(player.get_node(path) as Label)
			assert_false(other.intersects(subtitle), "%s %s and the subtitle %s at %s" % [path, other, subtitle, text_scale])
			assert_false(other.intersects(answers), "%s %s and the answers %s at %s" % [path, other, answers, text_scale])
		VoicePlayer.break_off()
	window.size = usual_size


func test_subtitles_can_be_switched_off() -> void:
	VoicePlayer.play(TALK[0], _speaker)
	await _ticks(2)
	Settings.subtitles_on = false
	Settings.save()
	assert_false(_subtitle().visible, "at once")
	VoicePlayer.ask(COLOURS)
	await _ticks(2)
	assert_false(_subtitle().visible)
	assert_true(_story_sound().playing)
	assert_true((_part("Answers") as Control).visible, "without them she could not answer")
	Settings.subtitles_on = true
	Settings.save()
	assert_true(_subtitle().visible)


func test_rumours_have_no_subtitles_either_when_they_are_off() -> void:
	assert_true(VoicePlayer.play_rumour(RUMOUR, _speaker))
	await _ticks(2)
	assert_true(_subtitle().visible)
	Settings.subtitles_on = false
	Settings.save()
	assert_false(_subtitle().visible, "at once")
	VoicePlayer.break_off_rumour()
	assert_true(VoicePlayer.play_rumour(RUMOUR, _speaker))
	await _ticks(2)
	assert_false(_subtitle().visible, "nor does the next one")
	assert_true(_rumour_sound().playing, "it can still be heard")
	Settings.subtitles_on = true
	Settings.save()
	assert_true(_subtitle().visible)


func test_the_text_size_changes_all_texts_at_once() -> void:
	var labels: Array[String] = ["Subtitle/Rows/First/Name", "Subtitle/Rows/First/Text", "Subtitle/Rows/Second"]
	VoicePlayer.play(TALK[0], _speaker)
	VoicePlayer.ask(COLOURS)
	await _ticks(2)
	var usual: int = _letter_size(labels[0])
	var usual_answer: int = _letter_size("Answers/Rows/First")
	var previous_answer: int = usual_answer
	for text_scale: float in [1.25, 1.5]:
		Settings.text_scale = text_scale
		Settings.save()
		for path: String in labels:
			assert_eq(_letter_size(path), roundi(usual * text_scale), "%s at %s" % [path, text_scale])
		for path: String in ["Answers/Rows/First", "Answers/Rows/Second", "Answers/Rows/Third"]:
			assert_gt(_letter_size(path), previous_answer, "%s at %s" % [path, text_scale])
		previous_answer = _letter_size("Answers/Rows/First")
	VoicePlayer.break_off()
	VoicePlayer.play_rumour(RUMOUR, _speaker)
	await _ticks(2)
	assert_gt(_letter_size(labels[0]), usual, "a rumour in the largest size")
	assert_lt(_letter_size(labels[0]), roundi(usual * 1.5), "is still smaller than a conversation")
	Settings.reset()
	assert_lt(_letter_size(labels[0]), usual)
	assert_eq(_letter_size("Answers/Rows/First"), usual_answer)


## Each part stands as long as it takes to say its letters, and the line takes as long as ever.
func test_a_line_that_does_not_fit_is_shown_in_parts() -> void:
	Settings.text_scale = 1.5
	Settings.save()
	var line: Lines.Line = Lines.find(RUMOUR)
	var parts: PackedStringArray = VoicePlayer.parts_of(line.text, Lines.NAMES[line.speaker].length() + 2, 1.5)
	assert_gt(parts.size(), 1)
	assert_true(VoicePlayer.play_rumour(RUMOUR, _speaker))
	var ticks: Dictionary[String, int] = {}
	while VoicePlayer.is_busy():
		if _subtitle().visible:
			ticks[_shown()] = ticks.get(_shown(), 0) + 1
		await get_tree().physics_frame
	var expected: Array = Array(parts).map(func(part: String) -> String: return "Мешканка: " + part)
	assert_eq(ticks.keys(), expected, "one after the other, each with the name")
	var length_s: float = (load(line.audio) as AudioStream).get_length()
	for part: String in parts:
		assert_almost_eq(ticks["Мешканка: " + part] * TICK_S, length_s * part.length() / line.text.length(), 0.3, part)


func test_a_line_that_is_being_said_is_divided_anew() -> void:
	VoicePlayer.play_rumour(RUMOUR, _speaker)
	await _ticks(300)
	var text: String = Lines.find(RUMOUR).text
	assert_eq(_shown(), "Мешканка: " + text)
	Settings.text_scale = 1.5
	Settings.save()
	assert_ne(_shown(), "Мешканка: " + text)
	assert_true(text.ends_with(_shown().trim_prefix("Мешканка: ")), "the part that is being said: %s" % _shown())
	Settings.reset()
	assert_eq(_shown(), "Мешканка: " + text)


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


func test_answers_have_the_keys_that_the_player_has_set() -> void:
	watch_signals(VoicePlayer)
	VoicePlayer.ask(COLOURS)
	var other: InputEventKey = InputEventKey.new()
	other.physical_keycode = KEY_UP
	Settings.set_key(&"answer_1", other)
	other.physical_keycode = KEY_SHIFT
	Settings.set_key(&"answer_2", other)
	var button: InputEventMouseButton = InputEventMouseButton.new()
	button.button_index = MOUSE_BUTTON_LEFT
	Settings.set_key(&"answer_3", button)
	var rows: Array[Node] = _part("Answers/Rows").get_children()
	assert_eq(rows.map(func(row: Label) -> String: return row.text),
			["↑ – Біла", "Shift – Помаранчева", "ліва кнопка миші – Синя"], "at once")
	_press(KEY_1)
	assert_true(VoicePlayer.is_asking(), "the old key is no answer")
	_press(KEY_UP)
	assert_signal_emitted_with_parameters(VoicePlayer, "answered", [0])
	VoicePlayer.ask(COLOURS)
	# The engine reports Shift as held with Shift itself.
	_press(KEY_SHIFT, true)
	assert_signal_emitted_with_parameters(VoicePlayer, "answered", [1])
	VoicePlayer.ask(COLOURS)
	button.pressed = true
	Input.parse_input_event(button)
	Input.flush_buffered_events()
	assert_signal_emitted_with_parameters(VoicePlayer, "answered", [2])
	button = button.duplicate()
	button.pressed = false
	Input.parse_input_event(button)
	Input.flush_buffered_events()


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


func _mantra_sound() -> AudioStreamPlayer3D:
	return _part("MantraSound") as AudioStreamPlayer3D


func _subtitle() -> Control:
	return _part("Subtitle") as Control


func _part(path: String) -> Node:
	return VoicePlayer.get_node("Parts/" + path)


## The subtitle as one text.
func _shown() -> String:
	var second: Label = _part("Subtitle/Rows/Second")
	var text: String = "%s %s" % [(_part("Subtitle/Rows/First/Name") as Label).text, (_part("Subtitle/Rows/First/Text") as Label).text]
	return text + " " + second.text if second.visible else text


func _letter_size(path: String) -> int:
	return (_part(path) as Label).get_theme_font_size(&"font_size")


func _longest_name(line: Lines.Line) -> String:
	var name: String = Lines.NAMES[line.speaker]
	return Lines.STRANGER if Lines.KNOWN_BY.has(line.speaker) and Lines.STRANGER.length() > name.length() else name


## The line whose first part, which is shown first, has the longest row.
func _widest_line(text_scale: float) -> StringName:
	var widest: StringName = &""
	var width: float = 0.0
	var font: Font = (_part("Subtitle/Rows/Second") as Label).get_theme_font(&"font")
	for id: StringName in Lines.get_ids():
		var before: int = Lines.name_for(Lines.find(id).speaker).length() + 2
		var rows: PackedStringArray = VoicePlayer.rows_of(
				VoicePlayer.parts_of(Lines.find(id).text, before, text_scale)[0], before, text_scale)
		if rows.size() == 2 and font.get_string_size(rows[1]).x > width:
			width = font.get_string_size(rows[1]).x
			widest = id
	return widest


## Where the letters are. The label itself may be larger.
func _written_rect(label: Label) -> Rect2:
	var rect: Rect2 = label.get_global_rect()
	var width: float = label.get_minimum_size().x
	var shares: Dictionary[HorizontalAlignment, float] = {HORIZONTAL_ALIGNMENT_CENTER: 0.5, HORIZONTAL_ALIGNMENT_RIGHT: 1.0}
	assert_has(shares, label.horizontal_alignment)
	rect.position.x += (rect.size.x - width) * shares.get(label.horizontal_alignment, 0.0)
	rect.size.x = width
	return rect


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
