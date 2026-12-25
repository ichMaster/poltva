class_name StairLid
extends AnimatableBody3D
## A lid of planks over an opening of the middle tier, above a stair from the lowest tier.
## It is open and unseen until set_shut(true). Shut, it is a floor for those above; those who
## climb the stair from below pass it, because climbing does not collide.
## In a surge: get_tree().call_group(StairLid.GROUP, &"set_shut", true).

const GROUP: StringName = &"surge_lids"
const THICKNESS_M: float = 0.08

var _shape: CollisionShape3D = CollisionShape3D.new()


## Covers an opening of this size, along x and z. The origin is the middle of the upper side.
func setup(opening: Vector2) -> void:
	var size: Vector3 = Vector3(opening.x, THICKNESS_M, opening.y)
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	_shape.shape = box
	_shape.position.y = -THICKNESS_M * 0.5
	add_child(_shape)
	var planks: BoxMesh = BoxMesh.new()
	# A narrow gap all around keeps its sides apart from those of the deck.
	planks.size = size - Vector3(0.02, 0.0, 0.02)
	var view: MeshInstance3D = MeshInstance3D.new()
	view.mesh = planks
	view.material_override = Block.material_of(Block.Kind.WOOD)
	view.position = _shape.position
	add_child(view)


func _init() -> void:
	add_to_group(GROUP)
	sync_to_physics = false
	collision_layer = 1
	collision_mask = 0
	set_shut(false)


func set_shut(shut: bool) -> void:
	_shape.disabled = not shut
	visible = shut


func is_shut() -> bool:
	return not _shape.disabled
