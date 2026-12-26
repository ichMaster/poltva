@tool
class_name Shootable
extends Area3D
## Something of the level that a harpoon can strike and that is no wall and nobody: the glass of a
## lamp, a rope, a net that hangs on it. The harpoon finds it on its way and calls only strike().
## What happens then is up to the owner of the node, who connects to "was_struck".

## "from" is where the harpoon came from.
signal was_struck(from: Vector3)

const PHYSICS_LAYER: int = 1 << 6

@export var size: Vector3 = Vector3(0.4, 0.4, 0.4):
	set(value):
		size = value
		if _shape != null:
			(_shape.shape as BoxShape3D).size = value
## The harpoon goes on after it has struck, for example through a pane of glass. Otherwise it ends
## here and falls down.
@export var lets_through: bool = true
## Without this a harpoon passes as if nothing were here.
@export var enabled: bool = true

var _shape: CollisionShape3D


func _ready() -> void:
	collision_layer = PHYSICS_LAYER
	collision_mask = 0
	monitoring = false
	_shape = CollisionShape3D.new()
	_shape.shape = BoxShape3D.new()
	(_shape.shape as BoxShape3D).size = size
	add_child(_shape, false, Node.INTERNAL_MODE_BACK)


## Called by the harpoon, and by tests.
func strike(from: Vector3) -> void:
	if enabled:
		was_struck.emit(from)
