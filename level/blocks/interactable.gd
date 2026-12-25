@tool
class_name Interactable
extends Area3D
## Something the player can use with E. The player finds it by looking at it and calls only
## use(). What happens then is up to the owner of the node, who connects to "used".

signal used(user: Node3D)

const GROUP: StringName = &"interactables"
const PHYSICS_LAYER: int = 1 << 3

@export var size: Vector3 = Vector3(0.5, 0.5, 0.5):
	set(value):
		size = value
		_rebuild()
## The short text beside the thing, in Ukrainian. Empty: it shows no text.
@export var prompt: String = ""
## The text only tells something, and E does nothing here. It is shown without the key.
@export var only_tells: bool = false
## The text without the key for as long as the player has no need for what the thing gives.
## Empty: it always shows the prompt.
@export var prompt_without_need: String = ""
## What the one who uses it gets, for example &"harpoon" from a harpoon that lies around, or
## &"dry_gun" from a stove. Empty: nothing.
@export var gives: StringName = &""
## Without this the player neither sees the text nor can use the thing.
@export var enabled: bool = true

var _shape: CollisionShape3D


func _ready() -> void:
	add_to_group(GROUP)
	collision_layer = PHYSICS_LAYER
	collision_mask = 0
	monitoring = false
	_rebuild()


## Called by the player, and by tests.
func use(user: Node3D) -> void:
	if enabled and not only_tells:
		used.emit(user)


func _rebuild() -> void:
	if not is_node_ready():
		return
	if _shape == null:
		_shape = CollisionShape3D.new()
		add_child(_shape, false, Node.INTERNAL_MODE_BACK)
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	_shape.shape = box
