class_name LevelChange
extends RefCounted
## Something in the level that she can change once: a lamp that she has shot out, a load that she has
## brought down. A failure takes back what has happened since the last checkpoint. A saved game
## holds the names of the nodes in SaveGame.things_taken, like those of the things she has taken.

var is_done: bool = false

var _was_done_at_checkpoint: bool = false
var _node: Node
## Shows the node as it is now, without a sound. Called with is_done after a checkpoint or a saved
## game has changed it.
var _show: Callable


## Whoever owns this keeps it as long as the node lives, from _ready() on.
func _init(node: Node, show: Callable) -> void:
	_node = node
	_show = show
	QuestState.checkpoint_reached.connect(_on_checkpoint_reached)
	QuestState.choice_made.connect(_on_choice_made)
	QuestState.checkpoint_restored.connect(_on_checkpoint_restored)
	QuestState.saving.connect(_on_saving)
	QuestState.loaded.connect(_on_loaded)


func _on_checkpoint_reached(_stage: int) -> void:
	_was_done_at_checkpoint = is_done


## From the choice on she comes back to another place, and the game is saved.
func _on_choice_made(_choice: StringName) -> void:
	_was_done_at_checkpoint = is_done


func _on_checkpoint_restored(_stage: int, _place: Transform3D) -> void:
	_change_to(_was_done_at_checkpoint)


func _on_saving(save: SaveGame) -> void:
	if is_done:
		save.things_taken.append(SaveGame.name_of(_node))


func _on_loaded(save: SaveGame) -> void:
	_was_done_at_checkpoint = SaveGame.name_of(_node) in save.things_taken
	_change_to(_was_done_at_checkpoint)


func _change_to(done: bool) -> void:
	if is_done != done:
		is_done = done
		_show.call(done)
