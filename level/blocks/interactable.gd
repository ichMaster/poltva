@tool
class_name Interactable
extends Area3D
## Something the player can use with E. The player finds it by looking at it and calls only
## use(). What happens then is up to the owner of the node, who connects to "used".

signal used(user: Node3D)
## E was pressed with fewer matches than the thing costs. Nothing else has happened.
signal refused(user: Node3D)

const GROUP: StringName = &"interactables"
const PHYSICS_LAYER: int = 1 << 3

@export var size: Vector3 = Vector3(0.5, 0.5, 0.5):
	set(value):
		size = value
		_rebuild()
## The middle of the box. For a thing whose origin is elsewhere, for example at somebody's feet.
@export var middle: Vector3 = Vector3.ZERO:
	set(value):
		middle = value
		_rebuild()
## The key in texts/ of the short text beside the thing. Empty: it shows no text.
@export var prompt: String = ""
## The text only tells something, and E does nothing here. It is shown without the key.
@export var only_tells: bool = false
## The key in texts/ of the text that stands there, without E, for as long as the player has no need for what the
## thing gives. Empty: it always shows the prompt.
@export var prompt_without_need: String = ""
## It is stuck: its text stands without the key, because E achieves nothing here. A try still
## reaches the owner, who lets it jerk.
@export var is_stuck: bool = false
## What the one who uses it gets, for example &"harpoon" from a harpoon that lies around, or
## &"dry_gun" from a stove. Empty: nothing.
@export var gives: StringName = &""
## How many of them.
@export var amount: int = 1
## What it costs, in matches. The text shows it. The player pays when she uses the thing, and
## cannot use it with too few.
@export var price: int = 0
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


## Called by the player instead of use() when she cannot pay.
func refuse(user: Node3D) -> void:
	if enabled and not only_tells:
		refused.emit(user)


## Whether the player has no use for it now. "needless" is what she has no need for, as in "gives".
func is_needless(needless: Array[StringName]) -> bool:
	return is_stuck or (gives in needless and prompt_without_need != "")


## Shows the text of this key in texts/, for something that is stuck without E.
func say(text_key: String, stuck: bool = false) -> void:
	prompt = text_key
	prompt_without_need = text_key if stuck else ""
	is_stuck = stuck


func _rebuild() -> void:
	if not is_node_ready():
		return
	if _shape == null:
		_shape = CollisionShape3D.new()
		add_child(_shape, false, Node.INTERNAL_MODE_BACK)
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	_shape.shape = box
	_shape.position = middle
