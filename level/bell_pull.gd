class_name BellPull
extends Node3D
## The handle at the platform of the sluice hall that hangs on the cable of the bell, and the
## cable from there to the gangway. The origin is the handle.
##
## Only once the dam has cracked a pull rings the bell (QuestState.TRUTH). Before that it makes
## the handle swing and nothing else. Whenever the bell rings, whoever has pulled, the handle is
## drawn down and up again. When the water takes Ostap's hut the cable tears: the scene of the zone
## joins Gangway.cable_torn to tear().

## The prompts, as keys in texts/.
const NAME_TEXT: String = "PROMPT_BELL_CABLE"
const RING_TEXT: String = "PROMPT_BELL_RING"
const RUNG_TEXT: String = "PROMPT_BELL_RUNG"
const TORN_TEXT: String = "PROMPT_BELL_TORN"
const PULL_SOUND: StringName = &"cable_pull"
const PARTS: PackedScene = preload("res://models/sluice_works_pull.glb")
## The parts of the model, and the nodes below which they hang.
const PLACES: Dictionary[String, NodePath] = {
	"HandleCable": ^"Hanging", "Handle": ^"Hanging/Handle", "Run": ^"Run",
	"TornEnds": ^"TornEnds", "FloorHandle": ^"OnFloor/Handle", "FloorCable": ^"OnFloor/Handle",
}

@export_group("Look")
## A use before the crack swings the handle to and fro by this angle, and it calms down.
@export var swing_deg: float = 4.0
@export var swings_per_s: float = 0.7
@export var swing_lasts_s: float = 3.0
## How far and how long a ring draws the handle down, as long as the sound cable_pull.
@export var drawn_down_m: float = 0.3
@export var drawn_s: float = 1.05
## After the cable has torn, the handle falls to the floor in this time.
@export var falls_s: float = 0.5

var _is_torn: bool = false
var _swing_left_s: float = 0.0
var _drawn_left_s: float = 0.0
var _fall_left_s: float = 0.0

@onready var _interactable: Interactable = $Interactable
@onready var _solid: Array[Block] = [$Cable, $Handle]
## The parts that hang while the cable is whole, seen but not solid. The origin of Hanging is at
## the ceiling.
@onready var _whole: Array[Node3D] = [$Hanging, $Run]
@onready var _hanging: Node3D = $Hanging
@onready var _ceiling_y: float = _hanging.position.y
## What is seen of it afterwards.
@onready var _torn: Array[Node3D] = [$TornEnds, $OnFloor]
@onready var _on_floor: Node3D = $OnFloor
@onready var _floor_y: float = _on_floor.position.y
@onready var _sound: AudioStreamPlayer3D = $Sound


func _ready() -> void:
	Sounds.load_early([PULL_SOUND])
	var parts: Dictionary[String, MeshInstance3D] = SluiceParts.take(PARTS, PLACES.keys(), true)
	for part: String in PLACES:
		get_node(PLACES[part]).add_child(parts[part])
	_interactable.used.connect(_on_used)
	QuestState.bell_rang.connect(_on_bell_rang)
	QuestState.stage_changed.connect(func(_stage: int) -> void: _show_offer())
	QuestState.choice_made.connect(func(_choice: StringName) -> void: _show_offer())
	QuestState.choice_missed.connect(_show_offer)
	QuestState.checkpoint_restored.connect(func(_stage: int, _place: Transform3D) -> void: _settle())
	_settle()


## The cable tears, and the handle falls.
func tear() -> void:
	if _is_torn:
		return
	_show_torn(true)
	_fall_left_s = falls_s
	_on_floor.position.y = 0.0
	set_physics_process(true)


func is_torn() -> bool:
	return _is_torn


## Runs only while something moves.
func _physics_process(delta: float) -> void:
	_swing_left_s = maxf(_swing_left_s - delta, 0.0)
	_drawn_left_s = maxf(_drawn_left_s - delta, 0.0)
	_fall_left_s = maxf(_fall_left_s - delta, 0.0)
	_place_parts()
	set_physics_process(_swing_left_s + _drawn_left_s + _fall_left_s > 0.0)


func _place_parts() -> void:
	var passed_s: float = swing_lasts_s - _swing_left_s
	var calm: float = _swing_left_s / swing_lasts_s
	_hanging.rotation.z = deg_to_rad(swing_deg) * calm * sin(passed_s * swings_per_s * TAU)
	_hanging.position.y = _ceiling_y - drawn_down_m * sin(PI * _drawn_left_s / drawn_s)
	var fallen: float = 1.0 - _fall_left_s / falls_s
	_on_floor.position.y = _floor_y * fallen * fallen


## As the choice has left it, without a movement.
func _settle() -> void:
	_swing_left_s = 0.0
	_drawn_left_s = 0.0
	_fall_left_s = 0.0
	_show_torn(not QuestState.get_choice().is_empty())
	_place_parts()
	set_physics_process(false)


func _show_torn(is_torn_now: bool) -> void:
	_is_torn = is_torn_now
	for part: Node3D in _whole:
		part.visible = not _is_torn
	for part: Node3D in _torn:
		part.visible = _is_torn
	for block: Block in _solid:
		block.collision_layer = 0 if _is_torn else 1
	# Where one looks for it: at the handle, wherever that is.
	_interactable.position.y = _floor_y + _interactable.size.y * 0.5 if _is_torn else 0.0
	_show_offer()


func _show_offer() -> void:
	var has_cracked: bool = QuestState.get_stage() == QuestState.LAST_STAGE
	_interactable.only_tells = _is_torn or (has_cracked and not QuestState.can_choose())
	if _is_torn:
		_interactable.prompt = TORN_TEXT
	elif QuestState.can_choose():
		_interactable.prompt = RING_TEXT
	elif QuestState.get_choice() == QuestState.TRUTH:
		_interactable.prompt = RUNG_TEXT
	else:
		_interactable.prompt = NAME_TEXT


func _on_used(_user: Node3D) -> void:
	if QuestState.choose(QuestState.TRUTH):
		Sounds.play_at(_sound, PULL_SOUND)
		return
	_swing_left_s = swing_lasts_s
	set_physics_process(true)


func _on_bell_rang(_duration: float) -> void:
	if is_inside_tree() and not _is_torn:
		_drawn_left_s = drawn_s
		set_physics_process(true)
