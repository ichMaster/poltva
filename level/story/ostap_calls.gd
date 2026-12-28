class_name OstapCalls
extends Node3D
## After the silence Ostap calls for help. The water has taken his hut with him in it, and he shouts to her
## several times out of the flood, more and more weakly, until nothing is heard of him any more. She answers
## the first call. Whoever goes to him comes to the water, and there she says that she is afraid (see Asides,
## the moment "deep"). When he has fallen silent she says that nobody can be alive there.
##
## This node stands in the water where his hut was and is the place from which his voice comes. He begins when
## she has said her word at the wheel of the old sluice. He is heard in the sluice hall, in the rooms beside it,
## on the walkway and in the long tunnel up to its end. In the hall Hnat calls her, and with his first call this
## is over, whatever has been said: the level joins Rescue.saw_her to fall_silent().
##
## If she fails in the meantime he does not begin again. A saved game always begins before all this, at her choice.

const BALANCE: Balance = preload("res://data/balance.tres")
## She says it when the leaf of the sluice is up.
const AFTER_LINE: StringName = &"myroslava_silence_01"
const CALLS: Array[StringName] = [&"ostap_calls_01", &"ostap_calls_02", &"ostap_calls_03", &"ostap_calls_04"]
const HER_ANSWER: StringName = &"myroslava_calls_01"
const GIVES_UP_LINE: StringName = &"myroslava_calls_02"
## In this order.
const LINES: Array[StringName] = [
	&"ostap_calls_01", &"myroslava_calls_01", &"ostap_calls_02", &"ostap_calls_03", &"ostap_calls_04",
	&"myroslava_calls_02"]

## His first call falls into her words, she answers at once, and so does he: so short is the pause before these
## three. Whoever runs away hears him call more than once in this way.
@export var at_once_s: float = 0.2
## The walls carry his voice. It comes from his side, but never from farther away than this.
@export var sounds_from_m: float = 14.0
## Each call is so much weaker than the one before it. Close to him all sound as loud as a voice can, and only
## the recordings tell it.
@export var weaker_db: float = 2.0

## The next one of LINES. Behind the last one it is over.
var _next: int = 0
## The one that VoicePlayer has now, or empty.
var _sounds: StringName = &""
## How long nobody has spoken.
var _quiet_s: float = 0.0

@onready var _mouth: Marker3D = $Mouth


func _ready() -> void:
	QuestState.checkpoint_restored.connect(func(_stage: int, _place: Transform3D) -> void: _begin_anew())
	VoicePlayer.line_ended.connect(_on_line_ended)


## The VoicePlayer outlives the level, and would go on with the line.
func _exit_tree() -> void:
	_break_off()


func _physics_process(delta: float) -> void:
	if is_over() or QuestState.get_choice() != QuestState.SILENCE or QuestState.is_ended():
		return
	# She is not found while the picture is dark after a failure.
	var her: Target = Target.find_player(get_tree())
	if her == null:
		return
	_mouth.global_position = _place_of_voice(her)
	if not QuestState.has_heard(AFTER_LINE) or VoicePlayer.is_busy() or VoicePlayer.is_asking():
		_quiet_s = 0.0
		return
	_quiet_s += delta
	if _quiet_s >= _pause_before(LINES[_next]) and (LINES[_next] in CALLS or _can_speak(her)):
		_say(LINES[_next], her)


func is_over() -> bool:
	return _next >= LINES.size()


## Nobody hears him any more, and she says nothing about it either.
func fall_silent() -> void:
	if not is_over() and QuestState.get_choice() == QuestState.SILENCE:
		_next = LINES.size()
	_break_off()


## After a failure: he has called already and is not heard any more.
func _begin_anew() -> void:
	_break_off()
	_quiet_s = 0.0
	_next = 0
	if QuestState.has_heard(GIVES_UP_LINE):
		_next = LINES.size()
	elif CALLS.any(QuestState.has_heard):
		_next = LINES.find(GIVES_UP_LINE)


func _pause_before(line: StringName) -> float:
	match line:
		CALLS[0], HER_ANSWER, CALLS[1]:
			return at_once_s
		GIVES_UP_LINE:
			return BALANCE.ostap_given_up_after_s
	return BALANCE.ostap_calls_pause_s


func _say(line: StringName, her: Target) -> void:
	_next += 1
	_quiet_s = 0.0
	_sounds = line
	if line in CALLS:
		VoicePlayer.play(line, self, BALANCE.ostap_calls_louder_db - weaker_db * CALLS.find(line))
	else:
		VoicePlayer.play(line, her.get_parent() as Node3D)


func _break_off() -> void:
	if not _sounds.is_empty():
		_sounds = &""
		VoicePlayer.break_off()


func _on_line_ended(line: StringName) -> void:
	if line == _sounds:
		_sounds = &""


## Not with the mouth under water.
func _can_speak(her: Target) -> bool:
	return her.eyes.y >= WaterSystem.get_height_at(her.eyes)


## On the surface of the water, or on the way there, as near to her as his voice is heard.
func _place_of_voice(her: Target) -> Vector3:
	var place: Vector3 = global_position
	place.y = WaterSystem.get_height_at(place)
	return her.eyes + (place - her.eyes).limit_length(sounds_from_m)
