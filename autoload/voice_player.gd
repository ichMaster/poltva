extends CanvasLayer
## Plays the lines of data/lines.json with their subtitles, and asks the player for an answer.
##
## A line of a conversation waits until the one before it has ended. A rumour is told only while
## nobody else speaks. A conversation breaks it off, and the bell makes it pause. For the whispers of
## the residents the same holds, but two of them may sound at once.
##
## A line of a conversation can be skipped if whoever plays it allows that. It counts as said then: it ends
## as if its time was over, and the next one begins. The player decides which press of the key does it, and
## tells whether the key is free for it. A small hint below the subtitle names the key at the beginning of
## each conversation.
##
## The time of a line is counted in physics steps and not taken from the sound, so everything
## goes the same way without a sound card and in a test that runs faster than the clock.
##
## A line that sounds goes on to its end in the language in which it has begun, and so does its
## subtitle, because the recording sets how long both take. The next one is in the new language. Names,
## answers and the hint change at once.
##
## The texts and the two players are in voice_player.tscn, because the project starts this
## script and not a scene. How far they are heard is in data/balance.tres. A voice gets the echo
## of the zone in which its speaker stands when the line begins; see ZoneEcho. Only what Myroslava
## tells over the pictures of the introduction and of the end has none.

## A line begins to sound, or its subtitle to show if there is no recording.
signal line_began(id: StringName)
## It is over, or it was broken off.
signal line_ended(id: StringName)
## The player has chosen an answer, counted from 0.
signal answered(option: int)


## A line that is being said, or that waits for its turn.
class Turn:
	var id: StringName
	## Null if there is no line with this id.
	var line: Lines.Line
	## The player that it sounds from. Null while it waits.
	var sound: AudioStreamPlayer3D
	## Can be freed at any time.
	var speaker: Node3D
	## The mouth of the speaker, or where it was last.
	var place: Vector3
	## How much louder it is than people usually speak, for a call over a distance.
	var louder_db: float = 0.0
	var can_be_skipped: bool = false
	## It has been skipped, or the one before it has.
	var is_skipped: bool = false
	var follows_skipped: bool = false
	var length_s: float = 0.0
	var left_s: float = 0.0
	## What it says, in the language in which it began. Empty while it waits.
	var text: String = ""
	var language: String = ""
	## Who speaks, as the subtitle says it, and the text in parts that fit the subtitle.
	var name: String = ""
	var parts: PackedStringArray = []

	## The part for this moment. Each stands for its share of the letters.
	func get_part() -> String:
		var letters: float = text.length() * (1.0 - left_s / length_s)
		for part: String in parts:
			letters -= part.length() + 1
			if letters < 0.0:
				return part
		return parts[-1]


const PARTS: PackedScene = preload("res://autoload/voice_player.tscn")
const BALANCE: Balance = preload("res://data/balance.tres")
const PLAYER_GROUP: StringName = &"player"
const ANSWER_ACTIONS: Array[StringName] = [&"answer_1", &"answer_2", &"answer_3"]
## Above the edge of the picture, which darkens after a hit, and below the debug keys.
const SCREEN_LAYER: int = 3

## A speaker without a child of this name speaks from so high above the feet.
const MOUTH: NodePath = ^"Mouth"
const MOUTH_HEIGHT_M: float = 1.55

## The recordings end with a short silence of their own. The next speaker waits this much more.
const PAUSE_S: float = 0.15
## A single word is said faster than it is read.
const SHORTEST_S: float = 1.0
## How long a subtitle without a recording stands.
const LETTERS_PER_S: float = 14.0
## A line that has begun by itself cannot be skipped sooner. A press at that moment was meant for what was
## there before it.
const SKIPPED_FROM_S: float = 0.3

## The bus of all voices, without an echo. Those of the zones lead to it.
const DRY_BUS: StringName = &"Voice"

## A subtitle with more letters, the name included, has two rows. This and all sizes below are
## for Settings.text_scale 1. Larger letters mean fewer of them in a row, so the subtitle always
## takes the same width and leaves the corners to other texts.
const ROW_LETTERS: int = 45
## If a row had more letters than this, the text is shown in parts, one after the other. Latin letters are narrower,
## so more of them make a row of the same width.
const MOST_ROW_LETTERS: Dictionary[String, int] = {"uk": 51, "en": 55}
const TALK_LETTER_SIZE: int = 32
const RUMOUR_LETTER_SIZE: int = 27
const ANSWER_LETTER_SIZE: int = 30
## Larger answers would reach up to the prompt below the middle of the screen.
const MOST_ANSWER_LETTER_SIZE: int = 40
## The answers end so far above the lower edge, over a subtitle with two rows.
const ANSWERS_ABOVE_EDGE: float = 248.0
## How that changes when the letters are twice as large: the subtitle grows upward, and rows of
## large letters stand closer together.
const ANSWERS_RISE: float = 52.0
const SUBTITLE_ROWS_CLOSER: float = 20.0
const ANSWER_ROWS_CLOSER: float = 18.0
const ANSWER_ROWS_GAP: float = 2.0
## How much worse a part of a text ends after a comma than after a sentence, and in the middle
## of a clause. In letters by which the parts may differ instead.
const COMMA_COST: int = 10
const CLAUSE_COST: int = 30
const RUMOUR_TINT: Color = Color(1.0, 1.0, 1.0, 0.82)

## What the key does while a line can be skipped, as a key of texts/. It stands below the subtitle and below the
## hint about the lamp.
const HINT: String = "HINT_NEXT"
const HINT_LETTER_SIZE: int = 23
## The hint stands for so long at the beginning of a conversation, and comes and goes softly.
const HINT_S: float = 3.5
const HINT_FADES_S: float = 0.4
## After such a silence, or other words, another conversation begins. The pauses between the talks of one
## conversation are shorter.
const NEW_TALK_AFTER_S: float = 2.0

var _waiting: Array[Turn] = []
var _story: Turn
var _rumour: Turn
## The whispers that sound now. The one that began last is at the end.
var _whispers: Array[Turn] = []
var _bell_left_s: float = 0.0
var _options: PackedStringArray = []
## The last line of a conversation that is over was skipped.
var _was_skipped: bool = false
## The key would skip a line now and do nothing else.
var _is_skip_offered: bool = false
var _hint_left_s: float = 0.0
## How long no line has sounded that can be skipped.
var _since_talk_s: float = INF
## What the subtitle says now.
var _written: Turn
var _written_part: String = ""

var _story_sound: AudioStreamPlayer3D
var _rumour_sound: AudioStreamPlayer3D
var _whisper_sounds: Array[AudioStreamPlayer3D] = []
var _subtitle: Control
var _name: Label
var _first_row: Label
var _second_row: Label
var _answers: Control
var _answer_rows: Array[Label] = []
var _hint: Label


func _ready() -> void:
	layer = SCREEN_LAYER
	var parts: Node = PARTS.instantiate()
	add_child(parts)
	_story_sound = parts.get_node("StorySound")
	_rumour_sound = parts.get_node("RumourSound")
	_whisper_sounds.assign(parts.get_node("WhisperSounds").get_children())
	_story_sound.max_distance = BALANCE.voice_heard_m
	_rumour_sound.max_distance = BALANCE.rumour_heard_m
	_subtitle = parts.get_node("Subtitle")
	_name = parts.get_node("Subtitle/Rows/First/Name")
	_first_row = parts.get_node("Subtitle/Rows/First/Text")
	_second_row = parts.get_node("Subtitle/Rows/Second")
	_answers = parts.get_node("Answers")
	_answer_rows.assign(parts.get_node("Answers/Rows").get_children())
	_hint = parts.get_node("SkipHint")
	QuestState.bell_rang.connect(_on_bell_rang)
	Settings.changed.connect(_on_settings_changed)
	_on_settings_changed()


func _physics_process(delta: float) -> void:
	if _bell_left_s > 0.0:
		_bell_left_s -= delta
		if _bell_left_s <= 0.0:
			_let_residents_pause(false)
	if _story != null:
		_story.left_s -= delta
		if _story.left_s <= 0.0:
			_end_story()
	if _story == null and not _waiting.is_empty():
		_begin_story()
	if _rumour != null and _bell_left_s <= 0.0:
		_rumour.left_s -= delta
		if _rumour.left_s <= 0.0:
			_end_rumour()
	if _bell_left_s <= 0.0:
		for whisper: Turn in _whispers.duplicate():
			whisper.left_s -= delta
			if whisper.left_s <= 0.0:
				_end_whisper(whisper)
	for turn: Turn in _sounding():
		_follow(turn)
	_update_subtitle()
	if is_skippable():
		_since_talk_s = 0.0
		_hint_left_s -= delta if _is_skip_offered else 0.0
	else:
		_since_talk_s += delta
	_update_hint()


## Before all other nodes that read keys, so a number does nothing else while it is an answer.
func _input(event: InputEvent) -> void:
	if not is_asking():
		return
	var key: InputEventKey = event as InputEventKey
	# A number with Shift is a debug key and no answer. Shift itself can be one.
	if key != null and key.shift_pressed and key.physical_keycode != KEY_SHIFT:
		return
	for option: int in ANSWER_ACTIONS.size():
		if event.is_action_pressed(ANSWER_ACTIONS[option]):
			get_viewport().set_input_as_handled()
			choose(option)
			return


## A line of a conversation. It comes from the speaker, and waits until the one before it has
## ended. What the residents say is broken off. With louder_db it is called out. With can_be_skipped the
## player can end it with a key.
func play(id: StringName, speaker: Node3D, louder_db: float = 0.0, can_be_skipped: bool = false) -> void:
	var turn: Turn = _prepare(id, speaker)
	turn.louder_db = louder_db
	turn.can_be_skipped = can_be_skipped
	# It waits already when the rumour ends, so nobody can begin another rumour in answer.
	_waiting.append(turn)
	break_off_rumour()


## A resident says something, or Myroslava to herself. False if somebody else is speaking, while an
## answer is awaited, while the bell rings, or if there is no such line.
func play_rumour(id: StringName, speaker: Node3D) -> bool:
	if is_busy() or is_asking() or _bell_left_s > 0.0:
		return false
	var turn: Turn = _prepare(id, speaker)
	if turn.line == null:
		return false
	_rumour = turn
	_say(turn, _rumour_sound)
	QuestState.hear(id)
	line_began.emit(id)
	return true


## A resident whispers. This is refused like a rumour, but the whisper of somebody else may still
## sound: at most two are heard at once, and the subtitle belongs to the one that began last. With
## louder_db it is called out and heard as far as a conversation. Returns the seconds that it
## takes, or 0 if it cannot be said now.
func play_whisper(id: StringName, speaker: Node3D, louder_db: float = 0.0) -> float:
	if is_talking() or is_asking() or _rumour != null or _bell_left_s > 0.0:
		return 0.0
	var free: Array[AudioStreamPlayer3D] = _whisper_sounds.duplicate()
	for whisper: Turn in _whispers:
		if whisper.speaker == speaker:
			return 0.0
		free.erase(whisper.sound)
	if free.is_empty():
		return 0.0
	var turn: Turn = _prepare(id, speaker)
	if turn.line == null:
		return 0.0
	free[0].volume_db = louder_db
	free[0].max_distance = BALANCE.voice_heard_m if louder_db > 0.0 else BALANCE.rumour_heard_m
	_whispers.append(turn)
	_say(turn, free[0])
	QuestState.hear(id)
	line_began.emit(id)
	return turn.length_s


## Whether a line of a conversation sounds or waits.
func is_talking() -> bool:
	return _story != null or not _waiting.is_empty()


## Whether anybody speaks at all.
func is_busy() -> bool:
	return is_talking() or _rumour != null or not _whispers.is_empty()


## Ends the conversation at once: she has gone away, or a weapon is drawn.
func break_off() -> void:
	_waiting.clear()
	ask(PackedStringArray())
	_end_story()


## Whether a line sounds that can be skipped, from its first moment on.
func is_skippable() -> bool:
	return _story != null and _story.line != null and _story.can_be_skipped


## Whether skip() would end the line that sounds now. If it has begun by itself, not in its first moment.
func can_skip() -> bool:
	return (is_skippable() and _story.left_s > 0.0
			and (_story.follows_skipped or _story.length_s - _story.left_s >= SKIPPED_FROM_S))


## Ends the line that sounds, if it can be skipped. That happens in the next physics tick and in the same way
## as when its time is over, so all that waits for its end goes on, and the next line begins.
func skip() -> void:
	if not can_skip():
		return
	_story.left_s = 0.0
	_story.is_skipped = true
	if not _waiting.is_empty():
		_waiting[0].follows_skipped = true


## Whether the last line of a conversation that is over was skipped. For whoever answers to line_ended.
func was_skipped() -> bool:
	return _was_skipped


## The player tells whether the key is free to skip a line, or would do something else. The hint is there only
## in the first case.
func offer_skip(is_offered: bool) -> void:
	_is_skip_offered = is_offered


## Ends at once what the residents say: the rumour or the whispers.
func break_off_rumour() -> void:
	_end_rumour()
	for whisper: Turn in _whispers.duplicate():
		_end_whisper(whisper)


## Shows up to three short answers to choose from with the keys 1, 2 and 3 (the actions
## answer_1 to answer_3). "answered" tells which one it was. break_off() takes them away.
func ask(options: PackedStringArray) -> void:
	_options = options.slice(0, ANSWER_ACTIONS.size())
	for index: int in _answer_rows.size():
		_answer_rows[index].visible = index < _options.size()
		if index < _options.size():
			_answer_rows[index].text = "%s – %s" % [Settings.key_name(ANSWER_ACTIONS[index]), _options[index]]
	_answers.visible = is_asking()


func is_asking() -> bool:
	return not _options.is_empty()


## What the key does. Tests may call it.
func choose(option: int) -> void:
	if option >= 0 and option < _options.size():
		ask(PackedStringArray())
		answered.emit(option)


## The text in one or two rows of about the same length. "before" is the number of letters
## that stand in front of it in the first row.
static func rows_of(text: String, before: int, text_scale: float = 1.0) -> PackedStringArray:
	var end: int = text.length()
	if before + end <= ROW_LETTERS / text_scale:
		return PackedStringArray([text])
	var longest: int = before + end
	for at: int in _breaks_of(text):
		var longer: int = maxi(before + at, text.length() - at - 1)
		if longer < longest:
			longest = longer
			end = at
	if end == text.length():
		return PackedStringArray([text])
	return PackedStringArray([text.left(end), text.substr(end + 1)])


## The text in as few parts as it needs so that each of them fits two rows. They are about the
## same length and end with a sentence or a clause where that is possible.
static func parts_of(text: String, before: int, text_scale: float = 1.0,
		language: String = Settings.language) -> PackedStringArray:
	var rows: PackedStringArray = rows_of(text, before, text_scale)
	var most: float = MOST_ROW_LETTERS[language] / text_scale
	if before + rows[0].length() <= most and rows[-1].length() <= most:
		return PackedStringArray([text])
	var end: int = -1
	var lowest: int = 0
	for at: int in _breaks_of(text):
		var cost: int = absi(at - (text.length() - at - 1))
		if not text[at - 1] in ".!?…":
			cost += COMMA_COST if text[at - 1] in ",;:—" else CLAUSE_COST
		if end < 0 or cost < lowest:
			lowest = cost
			end = at
	if end < 0:
		return PackedStringArray([text])
	return (parts_of(text.left(end), before, text_scale, language)
			+ parts_of(text.substr(end + 1), before, text_scale, language))


## The spaces at which a text can go on in another row. No row begins with a dash or ends with
## a word of one letter, such as "і" or "a", also after a quotation mark. A dash may stand at the end of a row.
static func _breaks_of(text: String) -> PackedInt32Array:
	var breaks: PackedInt32Array = []
	for at: int in range(2, text.length() - 1):
		if text[at] == " " and text[at + 1] != "—" and (not text[at - 2] in " “" or text[at - 1] == "—"):
			breaks.append(at)
	return breaks


func _prepare(id: StringName, speaker: Node3D) -> Turn:
	var turn: Turn = Turn.new()
	turn.id = id
	turn.line = Lines.find(id)
	turn.speaker = speaker
	if turn.line == null:
		push_error("There is no line \"%s\" in %s" % [id, Lines.FILE])
	# For a speaker who is gone before the line begins.
	turn.place = _mouth_of(speaker) if speaker != null and speaker.is_inside_tree() else _ears()
	return turn


func _begin_story() -> void:
	var turn: Turn = _waiting.pop_front()
	_story = turn
	if turn.can_be_skipped and _since_talk_s > NEW_TALK_AFTER_S:
		_hint_left_s = HINT_S
	if turn.line != null:
		_story_sound.volume_db = turn.louder_db
		_say(turn, _story_sound)
	QuestState.hear(turn.id)
	line_began.emit(turn.id)
	# An answer to the signal may have broken it off.
	if turn.line == null and _story == turn:
		_end_story()


func _end_story() -> void:
	if _story == null:
		return
	var id: StringName = _story.id
	_was_skipped = _story.is_skipped
	_story = null
	_story_sound.stop()
	_update_subtitle()
	_update_hint()
	line_ended.emit(id)


func _end_rumour() -> void:
	if _rumour == null:
		return
	var id: StringName = _rumour.id
	_rumour = null
	_rumour_sound.stop()
	_update_subtitle()
	line_ended.emit(id)


func _end_whisper(whisper: Turn) -> void:
	# An answer to the end of another one may have broken it off already.
	if not whisper in _whispers:
		return
	_whispers.erase(whisper)
	whisper.sound.stop()
	_update_subtitle()
	line_ended.emit(whisper.id)


## Every line that sounds now.
func _sounding() -> Array[Turn]:
	var turns: Array[Turn] = _whispers.duplicate()
	for turn: Turn in [_story, _rumour] as Array[Turn]:
		if turn != null and turn.sound != null:
			turns.append(turn)
	return turns


func _let_residents_pause(is_paused: bool) -> void:
	_rumour_sound.stream_paused = is_paused
	for sound: AudioStreamPlayer3D in _whisper_sounds:
		sound.stream_paused = is_paused


func _on_bell_rang(duration: float) -> void:
	_bell_left_s = maxf(_bell_left_s, duration)
	_let_residents_pause(true)
	_update_subtitle()


## Lets the line sound, writes its subtitle, and sets how long both take.
func _say(turn: Turn, sound: AudioStreamPlayer3D) -> void:
	var is_there: bool = is_instance_valid(turn.speaker) and turn.speaker.is_inside_tree()
	# Her own voice is at her ears, where the smallest step would throw it from side to side.
	var is_own: bool = is_there and turn.speaker.is_in_group(PLAYER_GROUP)
	turn.sound = sound
	turn.text = turn.line.text
	turn.language = Settings.language
	_follow(turn)
	sound.panning_strength = 0.0 if is_own else 1.0
	# The echo of the room where the speaker is, also of somebody whose voice comes from nearer, see OstapCalls.
	var room: Vector3 = turn.speaker.global_position + Vector3.UP * MOUTH_HEIGHT_M if is_there else turn.place
	sound.bus = DRY_BUS if _is_narration() else ZoneEcho.bus_at(get_tree(), room)
	sound.stream = load(turn.line.audio) as AudioStream if ResourceLoader.exists(turn.line.audio) else null
	if sound.stream != null:
		turn.left_s = maxf(sound.stream.get_length() + PAUSE_S, SHORTEST_S)
		sound.play()
	else:
		turn.left_s = 1.0 + turn.text.length() / LETTERS_PER_S
	turn.length_s = turn.left_s
	_divide(turn)
	_update_subtitle()


## She tells the introduction and the end over pictures and is not in the zone that they show.
## Nobody else speaks then.
func _is_narration() -> bool:
	return QuestState.is_in_intro() or QuestState.is_ended()


## Moves the sound along with the speaker. Without one it stays where it was.
func _follow(turn: Turn) -> void:
	if is_instance_valid(turn.speaker) and turn.speaker.is_inside_tree():
		turn.place = _mouth_of(turn.speaker)
	turn.sound.global_position = turn.place


func _mouth_of(speaker: Node3D) -> Vector3:
	var mouth: Node3D = speaker.get_node_or_null(MOUTH) as Node3D
	return mouth.global_position if mouth != null else speaker.global_position + Vector3.UP * MOUTH_HEIGHT_M


func _ears() -> Vector3:
	var camera: Camera3D = get_viewport().get_camera_3d()
	return camera.global_position if camera != null else Vector3.ZERO


func _divide(turn: Turn) -> void:
	turn.name = Lines.name_for(turn.line.speaker) + ":"
	turn.parts = parts_of(turn.text, turn.name.length() + 1, Settings.text_scale, turn.language)


func _write_subtitle(turn: Turn) -> void:
	var part: String = turn.get_part()
	if turn == _written and part == _written_part:
		return
	_written = turn
	_written_part = part
	_name.text = turn.name
	var rows: PackedStringArray = rows_of(part, turn.name.length() + 1, Settings.text_scale)
	_first_row.text = rows[0]
	_second_row.visible = rows.size() > 1
	_second_row.text = rows[1] if rows.size() > 1 else ""
	var letter_size: int = TALK_LETTER_SIZE if turn == _story else RUMOUR_LETTER_SIZE
	for label: Label in [_name, _first_row, _second_row]:
		label.add_theme_font_size_override(&"font_size", roundi(letter_size * Settings.text_scale))
	_subtitle.modulate = Color.WHITE if turn == _story else RUMOUR_TINT


## A subtitle shows what can be heard: not a resident who waits for the bell, and nobody who has
## gone too far away. Of two whispers it shows the one that began last.
func _update_subtitle() -> void:
	if _subtitle == null:
		return
	var turn: Turn = _story if _story != null else _rumour
	if turn == null and not _whispers.is_empty():
		turn = _whispers[-1]
	var is_waiting: bool = turn != _story and _bell_left_s > 0.0
	_subtitle.visible = (Settings.subtitles_on and turn != null and turn.sound != null
			and not is_waiting and _is_near(turn.sound))
	if _subtitle.visible:
		_write_subtitle(turn)


func _is_near(sound: AudioStreamPlayer3D) -> bool:
	var camera: Camera3D = get_viewport().get_camera_3d()
	return camera == null or camera.global_position.distance_to(sound.global_position) < sound.max_distance


func _update_hint() -> void:
	_hint.visible = _is_skip_offered and is_skippable() and _hint_left_s > 0.0
	_hint.modulate.a = clampf(minf(HINT_S - _hint_left_s, _hint_left_s) / HINT_FADES_S, 0.0, 1.0)


func _on_settings_changed() -> void:
	var larger: float = Settings.text_scale - 1.0
	(_first_row.get_parent().get_parent() as Control).add_theme_constant_override(
			&"separation", roundi(-SUBTITLE_ROWS_CLOSER * larger))
	(_answer_rows[0].get_parent() as Control).add_theme_constant_override(
			&"separation", roundi(ANSWER_ROWS_GAP - ANSWER_ROWS_CLOSER * larger))
	_answers.offset_top = -ANSWERS_ABOVE_EDGE - ANSWERS_RISE * larger
	_answers.offset_bottom = _answers.offset_top
	for row: Label in _answer_rows:
		row.add_theme_font_size_override(&"font_size", mini(
				roundi(ANSWER_LETTER_SIZE * Settings.text_scale), MOST_ANSWER_LETTER_SIZE))
	_hint.add_theme_font_size_override(&"font_size", roundi(HINT_LETTER_SIZE * Settings.text_scale))
	_hint.text = tr(HINT) % Settings.key_name(&"interact")
	ask(_options)
	for turn: Turn in _sounding():
		_divide(turn)
	_written = null
	_update_subtitle()
