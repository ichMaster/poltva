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
## A set in this group is a ladder of wood, and so is one that leans. All the others are iron.
## The group also gives the steps on it their sound.
const WOOD_GROUP: StringName = &"surface_wood"
const RUNG_KINDS: int = 4
## From here on a rung is thinner than a pixel.
const SEEN_FROM_M: float = 30.0
const LADDER_RUNG_KINDS: int = 2
const STREAK_KINDS: int = 2
## The rungs of the model are this wide.
const MODEL_WIDTH_M: float = 0.5
## How far the middle of a rung is from the wall.
const RUNG_Z_M: float = 0.1
## The poles of a ladder reach so far above the edge.
const POLE_END_M: float = 0.12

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
var _view: MeshInstance3D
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
	var is_ladder: bool = lean > 0.0 or is_in_group(WOOD_GROUP)
	_view = MeshInstance3D.new()
	_view.mesh = _ladder_mesh() if is_ladder else _iron_mesh()
	_view.visibility_range_end = SEEN_FROM_M
	add_child(_view, false, Node.INTERNAL_MODE_BACK)
	# The way the grain of the wood runs is known only in the ladder's own directions.
	SmallThing.dress(_view, is_ladder)


## All the rungs of a set are one mesh, so that they are drawn at once. The model holds the pieces.
func _iron_mesh() -> ArrayMesh:
	var set_mesh: SetMesh = SetMesh.new()
	# Two sets side by side do not show the same rungs in the same order.
	var first: int = absi(hash(Vector3i(global_position * 10.0)))
	for index: int in _rung_count():
		var at: Transform3D = _rung_at(index)
		# In front of the wall the origin of a rung and its streaks is on the wall.
		at.origin.z -= RUNG_Z_M
		@warning_ignore("integer_division")
		var kind: int = (first + index * 3 + index / RUNG_KINDS) % RUNG_KINDS + 1
		set_mesh.add(StringName("Rung_%d" % kind), at)
		set_mesh.add(StringName("RustStreaks_%d" % ((first + index) % STREAK_KINDS + 1)), at)
	return set_mesh.build()


func _ladder_mesh() -> ArrayMesh:
	var set_mesh: SetMesh = SetMesh.new()
	for index: int in _rung_count():
		set_mesh.add(StringName("LadderRung_%d" % (index % LADDER_RUNG_KINDS + 1)), _rung_at(index))
	var foot: Vector3 = Vector3(0.0, 0.0, RUNG_Z_M)
	var way: Vector3 = Vector3(0.0, height, -lean)
	way += way.normalized() * POLE_END_M
	for side: float in [-0.5, 0.5]:
		var pole: Basis = Basis(Vector3.RIGHT, -atan2(lean, height)) * Basis.from_scale(Vector3(1.0, way.length(), 1.0))
		set_mesh.add(&"LadderPole", Transform3D(pole, foot + Vector3(side * width, 0.0, 0.0)))
	return set_mesh.build()


func _rung_count() -> int:
	return int(height / STEP_M) + 1


## The middle of a rung and its width compared with the model.
func _rung_at(index: int) -> Transform3D:
	var up: float = minf(0.15 + index * STEP_M, height)
	return Transform3D(Basis.from_scale(Vector3(width / MODEL_WIDTH_M, 1.0, 1.0)), Vector3(0.0, up, RUNG_Z_M - lean * up / height))


## Joins objects of the model into one mesh with a surface for every material.
class SetMesh:
	var _tools: Dictionary[Material, SurfaceTool] = {}

	func add(thing: StringName, at: Transform3D) -> void:
		var mesh: Mesh = SmallThing.mesh_of(thing)
		for surface: int in mesh.get_surface_count():
			var material: Material = mesh.surface_get_material(surface)
			if not _tools.has(material):
				_tools[material] = SurfaceTool.new()
				_tools[material].begin(Mesh.PRIMITIVE_TRIANGLES)
				_tools[material].set_material(material)
			_tools[material].append_from(mesh, surface, at)

	func build() -> ArrayMesh:
		var mesh: ArrayMesh = ArrayMesh.new()
		for tool: SurfaceTool in _tools.values():
			tool.commit(mesh)
		return mesh
