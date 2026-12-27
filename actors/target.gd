class_name Target
extends Area3D
## Somebody who can be noticed and hit. The player carries one, and so does every enemy. Its
## owner keeps the values up to date and listens to "was_hit". Others find it in the groups,
## read the values and call only hit(). So nobody needs a reference to another module.
##
## The origin is between the feet of the owner, or at the middle of a body in the water.

## A blow or a harpoon has struck. "from" is where it came from.
signal was_hit(from: Vector3)

const PLAYER_GROUP: StringName = &"player_target"
const ENEMY_GROUP: StringName = &"enemy_targets"
const PHYSICS_LAYER: int = 1 << 5

@export var is_player: bool = false
## Whom she does not fight: before such a one she keeps her weapons lowered.
@export var is_friend: bool = false
@export var radius_m: float = 0.3
@export var height_m: float = 1.7:
	set(value):
		if is_equal_approx(height_m, value):
			return
		height_m = value
		_fit_shape()

## Nobody notices or hits the owner while this is false.
var is_active: bool = true
## Metres per second.
var velocity: Vector3 = Vector3.ZERO
var is_crouching: bool = false
## Whether the owner stands or walks on something, and does not climb, fall or swim. Only the player
## keeps it up to date.
var is_on_ground: bool = false
var lamp_is_on: bool = false
## Whether the owner is where a lamp has been shot out and no other one gives as much light.
var is_in_dark: bool = false
## Whether a weapon is in the hands.
var holds_weapon: bool = false
## The water above the feet, or 0.
var depth_m: float = 0.0
## Where the owner sees from, global.
var eyes: Vector3 = Vector3.ZERO

var _shape: CollisionShape3D


func _enter_tree() -> void:
	add_to_group(PLAYER_GROUP if is_player else ENEMY_GROUP)


func _ready() -> void:
	collision_layer = PHYSICS_LAYER
	collision_mask = 0
	monitoring = false
	_shape = CollisionShape3D.new()
	_shape.shape = CapsuleShape3D.new()
	add_child(_shape, false, Node.INTERNAL_MODE_BACK)
	_fit_shape()


func hit(from: Vector3) -> void:
	if is_active:
		was_hit.emit(from)


func get_middle() -> Vector3:
	return global_position + Vector3.UP * height_m * 0.5


## The player, if there is one that can be noticed.
static func find_player(tree: SceneTree) -> Target:
	var found: Target = tree.get_first_node_in_group(PLAYER_GROUP) as Target
	return found if found != null and found.is_active else null


func _fit_shape() -> void:
	if _shape == null:
		return
	var capsule: CapsuleShape3D = _shape.shape
	capsule.radius = radius_m
	capsule.height = maxf(height_m, radius_m * 2.0)
	_shape.position.y = height_m * 0.5
