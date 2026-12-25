extends CanvasLayer
## Plays the lines of data/lines.json with their subtitles, and asks the player for an answer.
##
## A line of a conversation waits until the one before it has ended. A rumour is told only while
## nobody else speaks. A conversation breaks it off, and the bell makes it pause.
##
## The time of a line is counted in physics steps and not taken from the sound, so everything
## goes the same way without a sound card and in a test that runs faster than the clock.
##
## The texts and the two players are in voice_player.tscn, because the project starts this
## script and not a scene. How far they are heard is in data/balance.tres. Which echo a voice
## gets is chosen here; the echoes themselves are effects of the buses in
## default_bus_layout.tres.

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
	## Can be freed at any time.
	var speaker: Node3D
	## The mouth of the speaker, or where it was last.
	var place: Vector3
	var left_s: float = 0.0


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

## The two high halls. Everywhere else is narrow and has the small echo.
const HIGH_ZONES: Array[int] = [3, 6]
const HIGH_ECHO: StringName = &"EchoHall"
const SMALL_ECHO: StringName = &"EchoSmall"

## A subtitle with more letters, the name included, has two rows.
const ROW_LETTERS: int = 45
const TALK_LETTER_SIZE: int = 32
const RUMOUR_LETTER_SIZE: int = 27
const RUMOUR_TINT: Color = Color(1.0, 1.0, 1.0, 0.82)

## Whether lines have subtitles. The answers are shown in any case.
var subtitles_on: bool = true:
	set(value):
		subtitles_on = value
		_update_subtitle()

var _waiting: Array[Turn] = []
var _story: Turn
var _rumour: Turn
var _bell_left_s: float = 0.0
var _options: PackedStringArray = []

var _story_sound: AudioStreamPlayer3D
var _rumour_sound: AudioStreamPlayer3D
var _subtitle: Control
var _name: Label
var _first_row: Label
var _second_row: Label
var _answers: Control
var _answer_rows: Array[Label] = []


func _ready() -> void:
	layer = SCREEN_LAYER
	var parts: Node = PARTS.instantiate()
	add_child(parts)
	_story_sound = parts.get_node("StorySound")
	_rumour_sound = parts.get_node("RumourSound")
	_story_sound.max_distance = BALANCE.voice_heard_m
	_rumour_sound.max_distance = BALANCE.rumour_heard_m
	_subtitle = parts.get_node("Subtitle")
	_name = parts.get_node("Subtitle/Rows/First/Name")
	_first_row = parts.get_node("Subtitle/Rows/First/Text")
	_second_row = parts.get_node("Subtitle/Rows/Second")
	_answers = parts.get_node("Answers")
	_answer_rows.assign(parts.get_node("Answers/Rows").get_children())
	QuestState.bell_rang.connect(_on_bell_rang)


func _physics_process(delta: float) -> void:
	if _bell_left_s > 0.0:
		_bell_left_s -= delta
		if _bell_left_s <= 0.0:
			_rumour_sound.stream_paused = false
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
	if _story != null:
		_follow(_story, _story_sound)
	if _rumour != null:
		_follow(_rumour, _rumour_sound)
	_update_subtitle()


## Before all other nodes that read keys, so a number does nothing else while it is an answer.
func _input(event: InputEvent) -> void:
	if not is_asking():
		return
	for option: int in ANSWER_ACTIONS.size():
		# An exact match: a number with Shift is a debug key and no answer.
		if event.is_action_pressed(ANSWER_ACTIONS[option], false, true):
			get_viewport().set_input_as_handled()
			choose(option)
			return


## A line of a conversation. It comes from the speaker, and waits until the one before it has
## ended. A rumour that sounds is broken off.
func play(id: StringName, speaker: Node3D) -> void:
	# It waits already when the rumour ends, so nobody can begin another rumour in answer.
	_waiting.append(_prepare(id, speaker))
	_end_rumour()


## A resident says something. False if somebody else is speaking, while an answer is awaited,
## while the bell rings, or if there is no such line.
func play_rumour(id: StringName, speaker: Node3D) -> bool:
	if is_busy() or is_asking() or _bell_left_s > 0.0:
		return false
	var turn: Turn = _prepare(id, speaker)
	if turn.line == null:
		return false
	_rumour = turn
	_say(turn, _rumour_sound, RUMOUR_LETTER_SIZE, RUMOUR_TINT)
	line_began.emit(id)
	return true


## Whether a line of a conversation sounds or waits.
func is_talking() -> bool:
	return _story != null or not _waiting.is_empty()


## Whether anybody speaks at all.
func is_busy() -> bool:
	return is_talking() or _rumour != null


## Ends the conversation at once: she has gone away, or a weapon is drawn.
func break_off() -> void:
	_waiting.clear()
	ask(PackedStringArray())
	_end_story()


## Ends the rumour at once.
func break_off_rumour() -> void:
	_end_rumour()


## Shows up to three short answers to choose from with the keys 1, 2 and 3 (the actions
## answer_1 to answer_3). "answered" tells which one it was. break_off() takes them away.
func ask(options: PackedStringArray) -> void:
	_options = options.slice(0, ANSWER_ACTIONS.size())
	for index: int in _answer_rows.size():
		_answer_rows[index].visible = index < _options.size()
		if index < _options.size():
			_answer_rows[index].text = "%d – %s" % [index + 1, _options[index]]
	_answers.visible = is_asking()


func is_asking() -> bool:
	return not _options.is_empty()


## What the key does. Tests may call it.
func choose(option: int) -> void:
	if option >= 0 and option < _options.size():
		ask(PackedStringArray())
		answered.emit(option)


## The text in one or two rows of about the same length. "before" is the number of letters
## that stand in front of it in the first row. The second row does not begin with a dash, and
## the first one does not end with a word of one letter, such as "і" or "з".
static func rows_of(text: String, before: int) -> PackedStringArray:
	var end: int = text.length()
	if before + end <= ROW_LETTERS:
		return PackedStringArray([text])
	var longest: int = before + end
	for at: int in range(2, text.length() - 1):
		if text[at] == " " and text[at + 1] != "—" and text[at - 2] != " ":
			var longer: int = maxi(before + at, text.length() - at - 1)
			if longer < longest:
				longest = longer
				end = at
	if end == text.length():
		return PackedStringArray([text])
	return PackedStringArray([text.left(end), text.substr(end + 1)])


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
	if turn.line != null:
		_say(turn, _story_sound, TALK_LETTER_SIZE, Color.WHITE)
	line_began.emit(turn.id)
	# An answer to the signal may have broken it off.
	if turn.line == null and _story == turn:
		_end_story()


func _end_story() -> void:
	if _story == null:
		return
	var id: StringName = _story.id
	_story = null
	_story_sound.stop()
	_update_subtitle()
	line_ended.emit(id)


func _end_rumour() -> void:
	if _rumour == null:
		return
	var id: StringName = _rumour.id
	_rumour = null
	_rumour_sound.stop()
	_update_subtitle()
	line_ended.emit(id)


func _on_bell_rang(duration: float) -> void:
	_bell_left_s = maxf(_bell_left_s, duration)
	_rumour_sound.stream_paused = true
	_update_subtitle()


## Lets the line sound, writes its subtitle, and sets how long both take.
func _say(turn: Turn, sound: AudioStreamPlayer3D, letter_size: int, tint: Color) -> void:
	var is_there: bool = is_instance_valid(turn.speaker) and turn.speaker.is_inside_tree()
	# Her own voice is at her ears, where the smallest step would throw it from side to side.
	var is_own: bool = is_there and turn.speaker.is_in_group(PLAYER_GROUP)
	_follow(turn, sound)
	sound.panning_strength = 0.0 if is_own else 1.0
	sound.bus = HIGH_ECHO if Zone.number_at(get_tree(), turn.place) in HIGH_ZONES else SMALL_ECHO
	sound.stream = load(turn.line.audio) as AudioStream if ResourceLoader.exists(turn.line.audio) else null
	if sound.stream != null:
		turn.left_s = maxf(sound.stream.get_length() + PAUSE_S, SHORTEST_S)
		sound.play()
	else:
		turn.left_s = 1.0 + turn.line.text.length() / LETTERS_PER_S
	_write_subtitle(turn.line, letter_size, tint)
	_update_subtitle()


## Moves the sound along with the speaker. Without one it stays where it was.
func _follow(turn: Turn, sound: AudioStreamPlayer3D) -> void:
	if is_instance_valid(turn.speaker) and turn.speaker.is_inside_tree():
		turn.place = _mouth_of(turn.speaker)
	sound.global_position = turn.place


func _mouth_of(speaker: Node3D) -> Vector3:
	var mouth: Node3D = speaker.get_node_or_null(MOUTH) as Node3D
	return mouth.global_position if mouth != null else speaker.global_position + Vector3.UP * MOUTH_HEIGHT_M


func _ears() -> Vector3:
	var camera: Camera3D = get_viewport().get_camera_3d()
	return camera.global_position if camera != null else Vector3.ZERO


func _write_subtitle(line: Lines.Line, letter_size: int, tint: Color) -> void:
	_name.text = Lines.name_for(line.speaker) + ":"
	var rows: PackedStringArray = rows_of(line.text, _name.text.length() + 1)
	_first_row.text = rows[0]
	_second_row.visible = rows.size() > 1
	_second_row.text = rows[1] if rows.size() > 1 else ""
	for label: Label in [_name, _first_row, _second_row]:
		label.add_theme_font_size_override(&"font_size", letter_size)
	_subtitle.modulate = tint


## A subtitle shows what can be heard: not a rumour that waits for the bell, and nobody who has
## gone too far away.
func _update_subtitle() -> void:
	if _subtitle == null:
		return
	if _story != null:
		_subtitle.visible = subtitles_on and _story.line != null and _is_near(_story_sound)
	else:
		_subtitle.visible = (subtitles_on and _rumour != null and _bell_left_s <= 0.0
				and _is_near(_rumour_sound))


func _is_near(sound: AudioStreamPlayer3D) -> bool:
	var camera: Camera3D = get_viewport().get_camera_3d()
	return camera == null or camera.global_position.distance_to(sound.global_position) < sound.max_distance
