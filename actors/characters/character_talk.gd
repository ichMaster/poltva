class_name CharacterTalk
extends Node
## One conversation of a character with the player: its lines in their order, the answers she
## can choose from, and what she learns, at the end or with a line. It is broken off when she
## goes too far away, draws a weapon or fails. Then she knows only what came with the lines that
## were over.
##
## A talk can lead to another one. Then that one goes on by itself after a short breath, if it is
## true by then, under the same rules.
##
## Counts no time of its own but that breath: VoicePlayer says when a line is over.

## She has chosen an answer. Its line and the talk that follows go on right away.
signal answer_given(answer: Talks.Answer)
## The conversation is over, with its last line or broken off.
signal ended

const BALANCE: Balance = preload("res://data/balance.tres")
const MYROSLAVA: StringName = &"myroslava"
## Between the end of a talk and the one to which it leads. Shorter than the pause after which a
## resident could begin a rumour.
const BREATH_S: float = 0.8

var _talk: Talks.Talk
var _her: Node3D
## The lines that are not over yet, the one that sounds first.
var _left: Array[StringName] = []
var _sounds: StringName = &""
var _is_asking: bool = false
## The talk that goes on after the breath, and how much of the breath is left.
var _next: Talks.Talk
var _breath_left_s: float = 0.0
## What is said now is meant for somebody with a weapon in the hands.
var _bears_weapon: bool = false
## What is said now is meant for somebody farther away than a conversation reaches.
var _is_call: bool = false

@onready var _speaker: Node3D = get_parent()


func _ready() -> void:
	VoicePlayer.line_began.connect(_on_line_began)
	VoicePlayer.line_ended.connect(_on_line_ended)
	VoicePlayer.answered.connect(_on_answered)
	QuestState.checkpoint_restored.connect(
		func(_stage: int, _place: Transform3D) -> void: break_off())


func _physics_process(delta: float) -> void:
	var started: int = Time.get_ticks_usec()
	_go_on(delta)
	Character.add_used_usec(started)


func _go_on(delta: float) -> void:
	if _talk == null:
		return
	var target: Target = Target.find_player(get_tree())
	if target == null or (target.holds_weapon and not _bears_weapon) or (is_too_far(target) and not _is_call):
		break_off()
	elif _is_asking:
		if not VoicePlayer.is_asking():
			break_off()
	elif _next != null:
		_breathe(delta)
	elif _left.is_empty():
		_come_to_the_end()
	elif not VoicePlayer.is_talking():
		# Somebody else has ended it.
		break_off()


func _exit_tree() -> void:
	break_off()


## "her" is the player, from whom the lines of Myroslava come.
func begin(talk: Talks.Talk, her: Node3D) -> void:
	break_off()
	_her = her
	_talk = talk
	_play(talk.lines)


## Only this line, which teaches nothing. With "bears_weapon" a drawn weapon does not end it. The
## talk "then" goes on after it, if there is one and it is true by then.
func say(line: StringName, her: Node3D, bears_weapon: bool = false, then: StringName = &"") -> void:
	var talk: Talks.Talk = Talks.Talk.new()
	talk.lines = [line]
	talk.leads_to = then
	begin(talk, her)
	_bears_weapon = bears_weapon


## Only this line, as a call: it goes on however far away she is, but not once she holds a weapon.
func call_out(line: StringName, her: Node3D) -> void:
	say(line, her)
	_is_call = true


## Falls silent at once.
func break_off() -> void:
	if _talk == null:
		return
	# In the breath between two talks it is somebody else who speaks, if anybody does.
	var is_own_line: bool = _next == null
	_forget()
	if is_own_line:
		VoicePlayer.break_off()
	ended.emit()


## What has just begun is a call: it goes on however far away she is, and whatever she holds.
func make_call() -> void:
	_is_call = _talk != null
	_bears_weapon = _is_call


## Also while the answers are shown.
func is_going_on() -> bool:
	return _talk != null


## Whether the character says something now, and not Myroslava.
func is_speaking() -> bool:
	return _sounds != &"" and not _is_hers(_sounds)


func is_too_far(target: Target) -> bool:
	return target.global_position.distance_to(_speaker.global_position) > BALANCE.talk_ends_at_m


func _play(lines: Array[StringName]) -> void:
	_left.append_array(lines)
	for line: StringName in lines:
		VoicePlayer.play(line, _her if _is_hers(line) else _speaker)


func _is_hers(id: StringName) -> bool:
	var line: Lines.Line = Lines.find(id)
	return line != null and line.speaker == MYROSLAVA


func _come_to_the_end() -> void:
	var talk: Talks.Talk = _talk
	_learn_with(talk.lines[-1])
	for fact: StringName in talk.teaches:
		QuestState.learn(fact)
	if _talk != talk:
		# What she has learned has ended it.
		return
	if talk.answers.is_empty():
		_next = Talks.find(talk.leads_to)
		_breath_left_s = BREATH_S
		if _next == null or not Talks.is_true_now(_next):
			_end()
		return
	_is_asking = true
	var options: PackedStringArray = []
	for answer: Talks.Answer in talk.answers:
		options.append(answer.text)
	VoicePlayer.ask(options)


## Goes on with the talk to which the last one leads. If somebody else speaks, that comes first.
func _breathe(delta: float) -> void:
	if VoicePlayer.is_talking() or VoicePlayer.is_asking():
		return
	_breath_left_s -= delta
	if _breath_left_s > 0.0:
		return
	var next: Talks.Talk = _next
	_next = null
	if Talks.is_true_now(next):
		_talk = next
		_play(next.lines)
	else:
		_end()


func _end() -> void:
	_forget()
	ended.emit()


func _learn_with(line: StringName) -> void:
	for fact: StringName in _talk.teaches_with.get(line, []):
		QuestState.learn(fact)


func _forget() -> void:
	_talk = null
	_next = null
	_bears_weapon = false
	_is_call = false
	_left.clear()
	_sounds = &""
	_is_asking = false


func _on_line_began(id: StringName) -> void:
	if not _left.is_empty() and _left[0] == id:
		_sounds = id


## If other lines wait, this one has come to its end, and she learns at once what comes with it:
## the next subtitle can depend on it already. What follows from the last one waits for the next
## tick: if she fails in this one, the line has been broken off and is not over.
func _on_line_ended(id: StringName) -> void:
	if not _left.is_empty() and _left[0] == id:
		_left.pop_front()
		_sounds = &""
		if not _left.is_empty() and VoicePlayer.is_talking():
			_learn_with(id)


func _on_answered(option: int) -> void:
	if not _is_asking:
		return
	_is_asking = false
	var answer: Talks.Answer = _talk.answers[option]
	_talk = Talks.find(answer.then)
	_play([answer.line])
	_play(_talk.lines)
	answer_given.emit(answer)
