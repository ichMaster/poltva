class_name StairLid
extends AnimatableBody3D
## A lid of planks over an opening of the middle tier, above a stair from the lowest tier.
## Open, it stands upright against the rail behind the foot of the stair and stops nobody. Shut
## with set_shut(true), it is a floor for those above; those who climb the stair from below pass
## it, because climbing does not collide.
## In a surge: get_tree().call_group(StairLid.GROUP, &"set_shut", true).

const GROUP: StringName = &"surge_lids"
const THICKNESS_M: float = 0.08
const MODEL: StringName = &"Lid"
## The size of the lid in the model, along x and z. It is stretched a little to its opening.
const MODEL_SIZE_M: Vector2 = Vector2(0.91, 1.21)
const OPEN_DEG: float = 89.0
## How long the lid is seen to fall or rise. It is solid or open at once.
const SWING_S: float = 0.8

var _shape: CollisionShape3D = CollisionShape3D.new()
var _opening: Vector2 = Vector2.ZERO
## The edge with the hinges, with its +z toward the other edge.
var _hinge: Node3D = Node3D.new()
var _view: MeshInstance3D = MeshInstance3D.new()
var _swing: Tween


## Covers an opening of this size, along x and z. The origin is the middle of the upper side.
func setup(opening: Vector2) -> void:
	_opening = opening
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(opening.x, THICKNESS_M, opening.y)
	_shape.shape = box
	_shape.position.y = -THICKNESS_M * 0.5
	add_child(_shape)
	add_child(_hinge)
	_view.scale = Vector3(opening.x / MODEL_SIZE_M.x, 1.0, opening.y / MODEL_SIZE_M.y)
	_view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_hinge.add_child(_view)


func _init() -> void:
	add_to_group(GROUP)
	sync_to_physics = false
	collision_layer = 1
	collision_mask = 0
	set_shut(false)


func _ready() -> void:
	_view.mesh = SmallThing.mesh_of(MODEL)
	SmallThing.dress(_view, true)
	var side: float = _foot_side()
	_hinge.position.z = side * _opening.y * 0.5
	_hinge.rotation.y = PI if side > 0.0 else 0.0


func set_shut(shut: bool) -> void:
	_shape.disabled = not shut
	var turn: float = 0.0 if shut else deg_to_rad(-OPEN_DEG)
	if _swing != null:
		_swing.kill()
	# Nobody sees it move when the water was put there at once.
	if not is_inside_tree() or not WaterSystem.is_moving():
		_view.rotation.x = turn
		return
	_swing = create_tween()
	_swing.tween_property(_view, ^"rotation:x", turn, SWING_S).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)


func is_shut() -> bool:
	return not _shape.disabled


## On which side along z the foot of the stair below is, 1 or -1. There the opening has a rail.
func _foot_side() -> float:
	var nearest: float = INF
	var side: float = 1.0
	for stair: Dictionary in HallLayout.data()["stairs"]:
		var foot: float = stair["foot_z"]
		var head: float = stair["head_z"]
		var away: float = Vector2(float(stair["x"]) - position.x, (foot + head) * 0.5 - position.z).length()
		if int(stair["from_tier"]) == 1 and away < nearest:
			nearest = away
			side = signf(foot - head)
	return side
