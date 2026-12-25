class_name OneWayDoor
extends Node3D
## A sliding door that can be opened only from the -z side of this node. Once open, it stays
## open and lets everybody pass both ways, also in a loaded game. The level has one such door.
## The origin is the middle of the threshold.

## The leaf is out of the way.
signal opened

const BALANCE: Balance = preload("res://data/balance.tres")

## How far the leaf slides along +x: its whole width, so that nothing of it stays in the way.
@export var slide_m: float = 1.4

var slide_s: float = BALANCE.door_open_s

var _sliding: bool = false
var _open: bool = false

@onready var _leaf: Block = $Leaf
@onready var _way: RouteLink = $Way
@onready var _inside: Interactable = $Leaf/OpenFromInside
@onready var _outside: Interactable = $Leaf/ShutFromOutside


func _ready() -> void:
	_inside.used.connect(func(_user: Node3D) -> void: open())
	QuestState.saving.connect(_on_saving)
	QuestState.loaded.connect(_on_loaded)


func open() -> void:
	if _sliding or _open:
		return
	_begin_to_open()
	var slide: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	slide.set_trans(Tween.TRANS_SINE)
	slide.tween_property(_leaf, "position:x", _leaf.position.x + slide_m, slide_s)
	slide.tween_callback(_finish)


## True once the leaf is out of the way.
func is_open() -> bool:
	return _open


func _begin_to_open() -> void:
	_sliding = true
	_inside.enabled = false
	_outside.enabled = false


func _finish() -> void:
	_sliding = false
	_open = true
	_way.one_way = false
	opened.emit()


## A door that has begun to open cannot be stopped any more.
func _on_saving(save: SaveGame) -> void:
	save.door_is_open = _sliding or _open


func _on_loaded(save: SaveGame) -> void:
	if not save.door_is_open or _sliding or _open:
		return
	_begin_to_open()
	_leaf.position.x += slide_m
	_leaf.reset_physics_interpolation()
	_finish()
