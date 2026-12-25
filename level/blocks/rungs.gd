@tool
class_name Rungs
extends Area3D
## Rungs in a wall, a ladder or a steep stair that the player climbs. The origin is the
## middle of the foot, where the lowest rung meets the wall. The climber looks along -z of
## this node, and stands on the floor at the foot on its +z side.

const GROUP: StringName = &"rungs"
const PHYSICS_LAYER: int = 1 << 4
## Distance between two rungs, and between the wall and the middle of the climber.
const STEP_M: float = 0.3
const STAND_OFF_M: float = 0.42
## How far from the edge the climber stands after climbing out at the top.
const LANDING_M: float = 0.45

## From the floor at the foot to the floor at the top.
@export var height: float = 3.0:
	set(value):
		height = value
		_rebuild()
@export var width: float = 0.5:
	set(value):
		width = value
		_rebuild()
## How far the top lies ahead of the foot. Zero for rungs in an upright wall.
@export var lean: float = 0.0:
	set(value):
		lean = value
		_rebuild()
## False where a model already shows the ladder.
@export var shown: bool = true:
	set(value):
		shown = value
		_rebuild()
## Water states in which the top reaches no floor.
@export_flags("Drought:1", "Working:2", "Surge:4") var closed_in: int = 0

## The floor at the top has moved away, see set_shut().
var _shut: bool = false
var _shape: CollisionShape3D
var _view: Node3D
var _link: RouteLink


func _ready() -> void:
	add_to_group(GROUP)
	collision_layer = PHYSICS_LAYER
	collision_mask = 0
	monitoring = false
	_rebuild()


func is_open_in(state: WaterSystem.State) -> bool:
	return closed_in & (1 << state) == 0


## Whoever moves the floor at the top away says so here. A water state alone does not tell:
## it changes long before the floor is back.
func set_shut(shut: bool) -> void:
	_shut = shut


## Whether the top reaches a floor now.
func is_open() -> bool:
	return not _shut and is_open_in(WaterSystem.get_state())


## Where the feet of a climber are who has climbed "up" metres above the foot, global.
func climber_at(up: float) -> Vector3:
	var share: float = up / height
	return to_global(Vector3(0.0, up, STAND_OFF_M - lean * share))


## Where somebody stands who has climbed out at the top, global.
func get_landing() -> Vector3:
	return to_global(Vector3(0.0, height, -lean - LANDING_M))


## The direction that a climber looks to, global and level.
func get_forward() -> Vector3:
	return -global_basis.z.slide(Vector3.UP).normalized()


func _rebuild() -> void:
	if not is_node_ready():
		return
	if _shape == null:
		_shape = CollisionShape3D.new()
		add_child(_shape, false, Node.INTERNAL_MODE_BACK)
		_link = RouteLink.new()
		_link.kind = RouteLink.Kind.CLIMB
		add_child(_link, false, Node.INTERNAL_MODE_BACK)
	var box: BoxShape3D = BoxShape3D.new()
	# From just below the foot to above the edge, so that it is also reached from the top.
	box.size = Vector3(width, height + 0.4, 0.5)
	_shape.shape = box
	var tilt: float = atan2(lean, height)
	_shape.transform = Transform3D(Basis(Vector3.RIGHT, -tilt), Vector3(0.0, height * 0.5 + 0.1, 0.25 - lean * 0.5))
	_link.position = Vector3(0.0, 0.0, STAND_OFF_M)
	_link.target = Vector3(0.0, height, -lean - LANDING_M - STAND_OFF_M)
	_link.closed_in = closed_in
	_show_rungs()


func _show_rungs() -> void:
	if _view != null:
		_view.queue_free()
		_view = null
	if not shown:
		return
	_view = Node3D.new()
	add_child(_view, false, Node.INTERNAL_MODE_BACK)
	var bar: BoxMesh = BoxMesh.new()
	bar.size = Vector3(width, 0.035, 0.035)
	for index: int in int(height / STEP_M) + 1:
		var rung: MeshInstance3D = MeshInstance3D.new()
		rung.mesh = bar
		rung.material_override = Block.material_of(Block.Kind.METAL)
		var up: float = minf(0.15 + index * STEP_M, height)
		rung.position = Vector3(0.0, up, 0.1 - lean * up / height)
		_view.add_child(rung)
