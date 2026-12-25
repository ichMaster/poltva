class_name RagOffer
extends Interactable
## What a resident sells from hand to hand: an oiled rag, which dries the harpoon gun once
## without a stove. It is put at the feet of the seller, and its box is around the body.
##
## Whoever moves the seller opens and closes the offer. After a purchase, or when somebody has
## too few matches, the seller says something, each time the next line. The line is broken off
## when the offer is closed in front of a drawn weapon, after a failure, and when the seller leaves
## the tree.

## One of the seller's lines begins to sound. is_speaking() is true from now on until it is over.
signal spoke

const BALANCE: Balance = preload("res://data/balance.tres")
const SOLD: Array[StringName] = [&"resident_2_sold_01", &"resident_2_sold_02"]
const POOR: Array[StringName] = [&"resident_2_poor_01", &"resident_2_poor_02"]

## The seller is at work. A closed offer shows no text and cannot be used.
@export var is_open: bool = false:
	set(value):
		is_open = value
		enabled = value
		# Also if something else has closed the offer before the weapon came out.
		if not value and _line != &"" and is_inside_tree() and _is_weapon_drawn():
			_fall_silent()

var _next_sold: int = 0
var _next_poor: int = 0
## The line that waits or sounds, or empty.
var _line: StringName = &""
var _sounds: bool = false


func _ready() -> void:
	super()
	price = BALANCE.rag_price_matches
	enabled = is_open
	used.connect(_on_used)
	refused.connect(_on_refused)
	VoicePlayer.line_began.connect(_on_line_began)
	VoicePlayer.line_ended.connect(_on_line_ended)
	QuestState.checkpoint_restored.connect(
		func(_stage: int, _place: Transform3D) -> void: _fall_silent())


## The VoicePlayer outlives the level, and would go on with the line.
func _exit_tree() -> void:
	_fall_silent()


## Whether one of the seller's own lines sounds now.
func is_speaking() -> bool:
	return _sounds


func _on_used(_user: Node3D) -> void:
	if _say(SOLD[_next_sold]):
		_next_sold = (_next_sold + 1) % SOLD.size()


func _on_refused(_user: Node3D) -> void:
	if _say(POOR[_next_poor]):
		_next_poor = (_next_poor + 1) % POOR.size()


## Says nothing while a conversation goes on or waits for an answer. Otherwise the lines would
## wait in a row for whoever presses E again and again.
func _say(line: StringName) -> bool:
	if VoicePlayer.is_talking() or VoicePlayer.is_asking():
		return false
	_line = line
	VoicePlayer.play(line, self)
	return true


## Breaks off the seller's own line and nobody else's: nobody begins a conversation before it is
## over, so nothing waits behind it.
func _fall_silent() -> void:
	if _line == &"":
		return
	_forget_line()
	VoicePlayer.break_off()


func _forget_line() -> void:
	_line = &""
	_sounds = false


## If another line begins, the seller's was broken off before it began, and nobody has told so.
func _on_line_began(id: StringName) -> void:
	if id != _line:
		_forget_line()
		return
	_sounds = true
	spoke.emit()


func _on_line_ended(id: StringName) -> void:
	if id == _line:
		_forget_line()


func _is_weapon_drawn() -> bool:
	var player: Target = Target.find_player(get_tree())
	return player != null and player.holds_weapon
