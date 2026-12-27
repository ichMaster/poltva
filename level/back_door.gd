class_name BackDoor
extends Node3D
## The door between the room of the first keepers and the porch of Ostap. Its leaf is lifted into the wall
## over it, and it is bolted on the -x side of this node, where the porch is. So the way through the
## tunnels stays as long as it is until she has found him, and he alone goes the short way back: down to
## the sluice, whose bolt he knocks out while she turns the wheel. Whoever comes to it from the porch can
## draw the bolt too.
##
## It is bolted again after a failure and in a loaded game: nobody needs it to get on, and Ostap opens it
## anew. The origin is the middle of the threshold.

## The leaf is up.
signal opened

const BALANCE: Balance = preload("res://data/balance.tres")
const OPEN_SOUND: StringName = &"door_open"

## How far the leaf goes up.
@export var lift_m: float = 1.94
## How far the bolt is drawn, and in what time.
@export var bolt_m: float = 0.16
@export var unlock_s: float = 0.25

var _is_opening: bool = false
var _is_open: bool = false
var _moves: Array[Tween] = []

@onready var _leaf: Block = $Leaf
@onready var _bolt: Node3D = $Leaf/Bolt
@onready var _inside: Interactable = $OpenFromInside
@onready var _outside: Interactable = $BoltedInside
@onready var _sound: AudioStreamPlayer3D = $Sound
@onready var _leaf_down_y: float = _leaf.position.y
@onready var _bolted_z: float = _bolt.position.z


func _ready() -> void:
	Sounds.load_early([OPEN_SOUND])
	for moving: Node3D in [$Leaf/Look, _bolt] as Array[Node3D]:
		for mesh: MeshInstance3D in moving.find_children("*", "MeshInstance3D", true, false):
			MaterialLibrary.let_move(mesh)
	_inside.used.connect(func(_user: Node3D) -> void: open())
	QuestState.checkpoint_restored.connect(func(_stage: int, _place: Transform3D) -> void: _bolt_again())


func open() -> void:
	if _is_opening:
		return
	_is_opening = true
	_inside.enabled = false
	_outside.enabled = false
	Sounds.play_at(_sound, OPEN_SOUND)
	var draw: Tween = create_tween().set_trans(Tween.TRANS_SINE)
	draw.tween_property(_bolt, "position:z", _bolted_z + bolt_m, unlock_s)
	var lift: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_trans(Tween.TRANS_SINE)
	lift.tween_property(_leaf, "position:y", _leaf_down_y + lift_m, BALANCE.door_open_s)
	lift.tween_callback(_finish)
	_moves = [draw, lift]


## True once the leaf is up.
func is_open() -> bool:
	return _is_open


func _finish() -> void:
	_is_open = true
	opened.emit()


func _bolt_again() -> void:
	for move: Tween in _moves:
		move.kill()
	_moves.clear()
	_is_opening = false
	_is_open = false
	_inside.enabled = true
	_outside.enabled = true
	_bolt.position.z = _bolted_z
	_leaf.position.y = _leaf_down_y
	_leaf.reset_physics_interpolation()
