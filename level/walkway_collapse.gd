class_name WalkwayCollapse
extends Node3D
## The way from the sluice hall over the upper walkway to the hall does not outlast the old sluice. When she has
## opened it, the shaking of the huge leaf brings down the vault over the end of the landing between the stairs
## and the walkway. Earth, bricks, blocks and timber fill the way there from wall to wall and up into the hole
## out of which they have come. From then on only the long tunnel leads back to the hall.
##
## She stands at the wheel then, in the other bank, and hears it: after the last sound of the leaf and before the
## dam tears open. Nobody is ever buried. If somebody is there all the same, the vault holds until the way is
## free. After a failure and in a loaded game it lies there without a movement or a sound.
##
## Everything is in the coordinates of the level. The blocks are solid and not seen. What is seen comes from
## models/walkway_collapse.glb, in which a broken vault takes the place of the whole one. The baked data of the
## navigation does not know of the fall, so LevelNavigation listens to closed_changed; level/dry_ford.tscn joins them.

## The way through this space has been closed, or opened again for a new try.
signal closed_changed(space: AABB, is_closed: bool)

const BALANCE: Balance = preload("res://data/balance.tres")
const FALL_SOUND: StringName = &"walkway_collapse"
## The load falls so far. It lands with the third blow of the sound.
const FALL_M: float = 2.9
const GRAVITY_M_S2: float = 9.8
## Nobody may be so near to it when it falls.
const APART_M: float = 0.5

## The vault of the building as it is before.
@export var whole_vault: Node3D

var _is_down: bool = false
var _passed_s: float = 0.0

@onready var _solids: Node3D = $Solids
@onready var _model: Node3D = $Model
@onready var _heap: Node3D = $Model/WalkwayCollapse/Heap
@onready var _dust: CPUParticles3D = $Dust
@onready var _sound: AudioStreamPlayer3D = $Sound


func _ready() -> void:
	Sounds.load_early([FALL_SOUND])
	QuestState.choice_made.connect(_on_choice_made)
	QuestState.checkpoint_restored.connect(func(_stage: int, _place: Transform3D) -> void: _settle())
	_settle()


## Whether the way is closed.
func is_down() -> bool:
	return _is_down


## The space that it fills.
func get_space() -> AABB:
	var space: AABB
	for solid: Block in _solids.get_children():
		var box: AABB = AABB(solid.global_position - solid.size * 0.5, solid.size)
		space = space.merge(box) if space.has_volume() else box
	return space


## Runs from the choice until everything lies still.
func _physics_process(delta: float) -> void:
	_passed_s += delta
	if _is_down:
		_heap.position.y = maxf(FALL_M - 0.5 * GRAVITY_M_S2 * _passed_s * _passed_s, 0.0)
		set_physics_process(_heap.position.y > 0.0)
	elif _passed_s >= BALANCE.walkway_falls_after_silence_s and not _is_anybody_there():
		_come_down()


## It is solid from the first moment, so nobody runs into it while it falls.
func _come_down() -> void:
	_close(true)
	_passed_s = 0.0
	_heap.position.y = FALL_M
	_dust.restart()
	Sounds.play_at(_sound, FALL_SOUND)


func _close(is_closed: bool) -> void:
	_is_down = is_closed
	_solids.process_mode = Node.PROCESS_MODE_INHERIT if is_closed else Node.PROCESS_MODE_DISABLED
	_model.visible = is_closed
	whole_vault.visible = not is_closed
	closed_changed.emit(get_space(), is_closed)


## She, or a guard who flees over the walkway.
func _is_anybody_there() -> bool:
	var space: AABB = get_space().grow(APART_M)
	var them: Array[Node] = get_tree().get_nodes_in_group(Enemy.GROUP)
	them.append(Target.find_player(get_tree()))
	return them.any(func(one: Node3D) -> bool: return one != null and space.has_point(one.global_position))


func _on_choice_made(choice: StringName) -> void:
	if choice == QuestState.SILENCE:
		_passed_s = 0.0
		set_physics_process(true)


## As the choice has left it, without a movement or a sound.
func _settle() -> void:
	set_physics_process(false)
	_sound.stop()
	_dust.emitting = false
	_heap.position.y = 0.0
	_close(QuestState.get_choice() == QuestState.SILENCE)
