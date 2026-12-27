class_name Checkpoint
extends Area3D
## The beginning of a stage. Once the player comes in, a failure sends her back to here: to the
## child marker Place, where she looks along its -z. Reaching it restores her hits.
##
## A stage that begins with an event of the story, 3 or 5, has a checkpoint too, but only for
## its place: "begins_by_story". Coming in changes nothing there. So has the last stage after each choice,
## "after_choice", because its own place is under water then, and each choice has a way out of its own.
##
## A long stage has checkpoints on the way too, with a "step" from 1 on. They count only in their
## stage, one after the other, and begin nothing.
##
## QuestState keeps the state of the water together with the place and puts the water back to it
## after a failure. So a checkpoint counts only while the water stands still. If she is inside
## while the water moves, it counts when the water stops.

const PLAYER_LAYER: int = 1 << 2

@export_range(2, 5) var stage: int = 2
## 0: the beginning of the stage.
@export_range(0, 9) var step: int = 0
@export var begins_by_story: bool = false
## Empty: it does not belong to a choice.
@export_enum("truth", "silence") var after_choice: String = ""
## Water states in which it does not count, because nobody can stay alive at the place or gets
## there. If it counted in a flooded state, she would drown at the place again and again.
@export_flags("Drought:1", "Working:2", "Surge:4") var closed_in: int = 0

var _player_is_inside: bool = false

@onready var _place: Marker3D = $Place


func _ready() -> void:
	collision_layer = 0
	collision_mask = PLAYER_LAYER
	monitorable = false
	if not after_choice.is_empty():
		QuestState.set_place_after_choice(after_choice, get_place())
	elif step > 0:
		QuestState.set_place_on_the_way(stage, step, get_place())
	else:
		QuestState.set_place(stage, get_place())
	if begins_by_story or not after_choice.is_empty():
		monitoring = false
		return
	body_entered.connect(_on_body_entered)
	body_exited.connect(_on_body_exited)
	WaterSystem.water_level_changed.connect(_on_water_level_changed)


func is_open_in(state: WaterSystem.State) -> bool:
	return closed_in & (1 << state) == 0


## Where she comes back to, global.
func get_place() -> Transform3D:
	return _place.global_transform


func _count_if_it_can() -> void:
	if not _player_is_inside or WaterSystem.is_moving() or not is_open_in(WaterSystem.get_state()):
		return
	if step > 0:
		QuestState.reach_checkpoint_on_the_way(stage, step, get_place())
	else:
		QuestState.reach_checkpoint(stage, get_place())


func _on_body_entered(_player: Node3D) -> void:
	_player_is_inside = true
	_count_if_it_can()


func _on_body_exited(_player: Node3D) -> void:
	_player_is_inside = false


## Also sent once when the water has stopped.
func _on_water_level_changed(_height: float) -> void:
	_count_if_it_can()
