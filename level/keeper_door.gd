class_name KeeperDoor
extends Node3D
## The door between the hut of the sluice keeper and the gangway. Its leaf is lifted in guides by a
## counterweight, as the gates of the sluice are, and it is bolted on the -x side of this node, where he
## lives. Nobody else can open it, from neither side: the bolt does not give way to her. He draws it when he
## has told her that the dam will break, and sends her out to look at it. From then on the way over the
## gangway is open, also after a failure and in a loaded game. In the last stage it is open in any case,
## because she begins it on the gangway, and the old sluice is behind this door.
##
## The origin is the middle of the threshold.

## The leaf is up.
signal opened

const BALANCE: Balance = preload("res://data/balance.tres")
const OPEN_SOUND: StringName = &"door_open"
## With this he sends her out. She learns it with his last word.
const OPENS_WITH: StringName = &"dam_will_break"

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
@onready var _texts: Array[Interactable] = [$StuckInside, $BoltedInside]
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
	QuestState.fact_learned.connect(func(fact: StringName) -> void:
		if fact == OPENS_WITH:
			_open_later())
	QuestState.stage_changed.connect(func(stage: int) -> void:
		if stage == QuestState.LAST_STAGE:
			_open_later())
	QuestState.checkpoint_restored.connect(func(stage: int, _place: Transform3D) -> void:
		if QuestState.knows(OPENS_WITH) or stage == QuestState.LAST_STAGE:
			_open_at_once())


## Both ropes reach from their pulley to what hangs on them. A model of one metre is made as long.
func _process(_delta: float) -> void:
	_rope_of_leaf.scale.y = _rope_of_leaf.position.y - _leaf.position.y - _to_eye_m.x
	_rope_of_weight.scale.y = _rope_of_weight.position.y - _weight.position.y - _to_eye_m.y


## Not at once: Ostap gets up and goes to the bolt first.
func _open_later() -> void:
	# The level has been taken out of the tree, but not freed.
	if not is_inside_tree():
		return
	var wait: Tween = create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	wait.tween_interval(BALANCE.keeper_door_waits_s)
	wait.tween_callback(open)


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
	for text: Interactable in _texts:
		text.enabled = false


func _finish() -> void:
	_is_open = true
	_process(0.0)
	set_process(false)
	opened.emit()


## In a loaded game, or after a failure in the last stage, nobody waits for the leaf.
func _open_at_once() -> void:
	if _is_opening:
		return
	_begin()
	_bolt.position.z += bolt_m
	_leaf.position.y += lift_m
	_weight.position.y -= lift_m
	_leaf.reset_physics_interpolation()
	_weight.reset_physics_interpolation()
	_finish()
