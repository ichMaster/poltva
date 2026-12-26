class_name KeeperDoor
extends Node3D
## The door between the room of the sluice keeper and the gangway. Its leaf is lifted in guides by a
## counterweight, as the gates of the sluice are, and it is bolted on the -x side of this node, where the
## room is. From the gangway it cannot be opened. Whoever is in the room draws the bolt, and Ostap does it
## himself as soon as he has told about the dam: from then on the way over the gangway is open for good,
## also in a loaded game. So nobody has to go back through the tunnels in the last stage.
##
## The origin is the middle of the threshold.

## The leaf is up.
signal opened

const BALANCE: Balance = preload("res://data/balance.tres")
const OPEN_SOUND: StringName = &"door_open"
## What she knows once Ostap has told her about the dam.
const TOLD: StringName = &"dam_will_break"

## How far the leaf goes up, and how far the counterweight comes down meanwhile.
@export var lift_m: float = 1.92
## How far the bolt is drawn, and in what time.
@export var bolt_m: float = 0.16
@export var unlock_s: float = 0.25

var _is_opening: bool = false
var _is_open: bool = false

@onready var _leaf: Block = $Leaf
@onready var _weight: Node3D = $Weight
@onready var _bolt: Node3D = $Leaf/Bolt
@onready var _inside: Interactable = $OpenFromInside
@onready var _outside: Interactable = $BoltedInside
@onready var _sound: AudioStreamPlayer3D = $Sound
@onready var _rope_of_leaf: Node3D = $RopeOfLeaf
@onready var _rope_of_weight: Node3D = $RopeOfWeight
## From the eye of the leaf, and of the weight, to their middle.
@onready var _to_eye_m: Vector2 = Vector2(
	_rope_of_leaf.position.y - _rope_of_leaf.scale.y - _leaf.position.y,
	_rope_of_weight.position.y - _rope_of_weight.scale.y - _weight.position.y)


func _ready() -> void:
	Sounds.load_early([OPEN_SOUND])
	for moving: Node3D in [$Leaf/Look, _bolt, _weight] as Array[Node3D]:
		for mesh: MeshInstance3D in moving.find_children("*", "MeshInstance3D", true, false):
			MaterialLibrary.let_move(mesh)
	set_process(false)
	_inside.used.connect(func(_user: Node3D) -> void: open())
	QuestState.fact_learned.connect(func(fact: StringName) -> void:
		if fact == TOLD:
			open())
	QuestState.stage_changed.connect(func(_stage: int) -> void: _look_at_story())
	QuestState.checkpoint_restored.connect(func(_stage: int, _place: Transform3D) -> void: _look_at_story())


## Both ropes reach from their pulley to what hangs on them. A model of one metre is made as long.
func _process(_delta: float) -> void:
	_rope_of_leaf.scale.y = _rope_of_leaf.position.y - _leaf.position.y - _to_eye_m.x
	_rope_of_weight.scale.y = _rope_of_weight.position.y - _weight.position.y - _to_eye_m.y


func open() -> void:
	if _is_opening:
		return
	_begin()
	_sound.stream = Sounds.of(OPEN_SOUND)
	if _sound.stream != null:
		_sound.play()
	var draw: Tween = create_tween().set_trans(Tween.TRANS_SINE)
	draw.tween_property(_bolt, "position:z", _bolt.position.z + bolt_m, unlock_s)
	var lift: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS).set_parallel()
	lift.set_trans(Tween.TRANS_SINE)
	lift.tween_property(_leaf, "position:y", _leaf.position.y + lift_m, BALANCE.door_open_s)
	lift.tween_property(_weight, "position:y", _weight.position.y - lift_m, BALANCE.door_open_s)
	lift.chain().tween_callback(_finish)


## True once the leaf is up.
func is_open() -> bool:
	return _is_open


func _begin() -> void:
	_is_opening = true
	set_process(true)
	_inside.enabled = false
	_outside.enabled = false


func _finish() -> void:
	_is_open = true
	_process(0.0)
	set_process(false)
	opened.emit()


## In a loaded game, or after a failure in the last stage, nobody waits for the leaf.
func _look_at_story() -> void:
	if _is_opening or not (QuestState.knows(TOLD) or QuestState.get_stage() == QuestState.LAST_STAGE):
		return
	_begin()
	_bolt.position.z += bolt_m
	_leaf.position.y += lift_m
	_weight.position.y -= lift_m
	_leaf.reset_physics_interpolation()
	_weight.reset_physics_interpolation()
	_finish()
