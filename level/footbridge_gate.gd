class_name FootbridgeGate
extends Node3D
## The gate in the wall of the guard footbridge: a leaf of iron bars that slides sideways into
## the wall. It is shut until the player knows the fact that the guard teaches her after the
## right answer, and then it stays open. The origin is the middle of the threshold.
##
## The leaf is moving ground and takes no part in the navigation: for the baked meshes the gate
## is open.

const BALANCE: Balance = preload("res://data/balance.tres")
const FACT: StringName = &"water_mark_answered"
## The physics layer of the player.
const PLAYER_LAYER: int = 1 << 2

## How far the leaf slides along +x: its whole width, so that nothing of it stays in the way.
@export var slide_m: float = 1.46

@export_group("Looks")
## The size of the opening. The leaf reaches a little into the wall on both sides and above.
@export var opening: Vector2 = Vector2(1.4, 2.0)
@export var overlap_m: float = 0.02
## Upright bars between the two stiles, and their thickness.
@export var bars: int = 8
@export var bar_m: float = 0.026
## Height of the flat bands and width of the stiles.
@export var band_m: float = 0.055
## The leaf stands on two wheels that run on a rail in the threshold.
@export var wheel_radius_m: float = 0.05
@export var wheel_from_middle_m: float = 0.5
@export var rail_top_m: float = 0.014
## Half the width of the slot in the wall that takes in the leaf.
@export var slot_m: float = 0.05

## 0 when the gate is shut, 1 when it is open.
var _open_share: float = 0.0
var _has_begun: bool = false

@onready var _leaf: AnimatableBody3D = $Leaf
@onready var _shape: CollisionShape3D = $Leaf/Shape
@onready var _rolling: AudioStreamPlayer3D = $Leaf/Rolling
@onready var _stop: AudioStreamPlayer3D = $Leaf/Stop
@onready var _wheels: Array[MeshInstance3D] = [$Leaf/WheelLeft, $Leaf/WheelRight]


func _ready() -> void:
	_show_leaf()
	($Rails as MeshInstance3D).mesh = _make_rails()
	QuestState.checkpoint_restored.connect(_on_checkpoint_restored)


## QuestState has no signal for facts that are forgotten at the start of the level, so the gate
## asks. That is one look into a short list per tick.
func _physics_process(delta: float) -> void:
	if not QuestState.knows(FACT):
		if _open_share > 0.0 and _is_opening_free():
			_rolling.stop()
			_put_leaf(0.0)
	elif not _has_begun:
		_open_at_once()
	elif _open_share < 1.0:
		_slide(delta)
	_has_begun = true


## True once the leaf is out of the way.
func is_open() -> bool:
	return _open_share >= 1.0


func _slide(delta: float) -> void:
	if _open_share == 0.0:
		Sounds.play_at(_rolling, &"bars_slide")
	_put_leaf(minf(_open_share + delta / BALANCE.door_open_s, 1.0))
	if is_open():
		_rolling.stop()
		Sounds.play_at(_stop, &"bars_stop")


## Without a sound: she knows the answer from before.
func _open_at_once() -> void:
	if QuestState.knows(FACT) and not is_open():
		_rolling.stop()
		_put_leaf(1.0)


func _on_checkpoint_restored(_stage: int, _place: Transform3D) -> void:
	_open_at_once()


func _put_leaf(share: float) -> void:
	_open_share = share
	_leaf.position.x = slide_m * smoothstep(0.0, 1.0, share)
	for wheel: MeshInstance3D in _wheels:
		wheel.rotation.z = -_leaf.position.x / wheel_radius_m


## Whether the player is out of the way of a leaf that shuts at once.
func _is_opening_free() -> bool:
	var place: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	# The leaf hangs at the origin of the gate when it is shut.
	place.shape = _shape.shape
	place.transform = global_transform * _shape.transform
	place.collision_mask = PLAYER_LAYER
	return get_world_3d().direct_space_state.intersect_shape(place, 1).is_empty()


# Looks


func _show_leaf() -> void:
	var bars_view: MeshInstance3D = $Leaf/Bars
	bars_view.mesh = _make_leaf()
	var wheel_mesh: ArrayMesh = _make_wheel()
	for index: int in _wheels.size():
		_wheels[index].mesh = wheel_mesh
		_wheels[index].position = Vector3(wheel_from_middle_m * (index * 2 - 1), rail_top_m + wheel_radius_m, 0.0)
	for view: MeshInstance3D in [bars_view] + _wheels:
		# The pattern of the iron goes along with the leaf.
		view.set_surface_override_material(0, preload("res://materials/iron.tres"))
		MaterialLibrary.let_move(view)


## Round bars between two stiles, held by pairs of riveted bands, with the lock and the forks of
## the wheels. Nothing is thicker than the slot in the wall.
func _make_leaf() -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()
	var half: float = opening.x * 0.5 + overlap_m
	var top: float = opening.y + overlap_m
	var foot: float = rail_top_m + wheel_radius_m * 1.3
	for side: float in [-1.0, 1.0]:
		_add_box(tool, Vector3(side * (half - band_m * 0.5), (foot + top) * 0.5, 0.0), Vector3(band_m, top - foot, 0.018))
	var heights: Array[float] = [foot + band_m * 0.5, opening.y * 0.5, opening.y - band_m]
	for y: float in heights:
		for side: float in [-1.0, 1.0]:
			_add_box(tool, Vector3(0.0, y, side * (bar_m * 0.5 + 0.003)), Vector3(half * 2.0, band_m, 0.006))
	for index: int in bars:
		var x: float = lerpf(-half, half, float(index + 1) / (bars + 1))
		_add_rod(tool, Vector3(x, foot + 0.008, 0.0), Vector3(x, top, 0.0), bar_m * 0.5, 8)
		for y: float in heights:
			for side: float in [-1.0, 1.0]:
				_add_rivet(tool, Vector3(x, y, side * (bar_m * 0.5 + 0.006)))
	_add_lock(tool, -opening.x * 0.5 + 0.14, opening.y * 0.5)
	for side: float in [-1.0, 1.0]:
		for face: float in [-1.0, 1.0]:
			var fork: Vector3 = Vector3(side * wheel_from_middle_m, rail_top_m + wheel_radius_m, face * 0.017)
			_add_box(tool, fork + Vector3.UP * 0.03, Vector3(0.034, 0.1, 0.005))
			_add_rivet(tool, fork + Vector3.BACK * face * 0.002)
	return tool.commit()


## A flat iron case with a plate around the keyhole and a ring to pull at, on both faces.
func _add_lock(tool: SurfaceTool, x: float, y: float) -> void:
	_add_box(tool, Vector3(x, y, 0.0), Vector3(0.17, 0.23, 0.056))
	for face: float in [-1.0, 1.0]:
		_add_box(tool, Vector3(x, y, face * 0.029), Vector3(0.185, 0.245, 0.004))
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			_add_rivet(tool, Vector3(x + corner.x * 0.08, y + corner.y * 0.108, face * 0.031))
		_add_rod(tool, Vector3(x + 0.03, y - 0.03, face * 0.03), Vector3(x + 0.03, y - 0.03, face * 0.036), 0.017, 10)
		_add_box(tool, Vector3(x + 0.03, y - 0.055, face * 0.033), Vector3(0.012, 0.04, 0.006))
		var handle: TorusMesh = TorusMesh.new()
		handle.inner_radius = 0.026
		handle.outer_radius = 0.036
		handle.rings = 14
		handle.ring_segments = 6
		tool.append_from(handle, 0, Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(x - 0.035, y + 0.005, face * 0.036)))


## A wheel with two flanges beside the rail. It turns around its own z axis.
func _make_wheel() -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()
	_add_rod(tool, Vector3(0.0, 0.0, -0.012), Vector3(0.0, 0.0, 0.012), wheel_radius_m, 18)
	for face: float in [-1.0, 1.0]:
		_add_rod(tool, Vector3(0.0, 0.0, face * 0.008), Vector3(0.0, 0.0, face * 0.013), wheel_radius_m + 0.008, 18)
		for spoke: int in 3:
			var turn: Basis = Basis(Vector3.BACK, spoke * TAU / 3.0)
			_add_rivet(tool, turn * Vector3(0.0, wheel_radius_m * 0.6, face * 0.013))
	return tool.commit()


## What stays in the wall: the rail in the threshold, the angle irons under the lintel between
## which the leaf runs, the edges of the slot, and the stop with the box for the bolt.
func _make_rails() -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()
	var half: float = opening.x * 0.5
	var into_the_wall: float = 0.3
	_add_box(tool, Vector3(into_the_wall * 0.5, 0.002, 0.0), Vector3(opening.x + into_the_wall, 0.008, 0.07))
	_add_box(tool, Vector3(into_the_wall * 0.5, rail_top_m * 0.5, 0.0), Vector3(opening.x + into_the_wall, rail_top_m, 0.014))
	for x: float in [-0.55, -0.18, 0.18, 0.55]:
		for side: float in [-1.0, 1.0]:
			_add_rivet(tool, Vector3(x, 0.006, side * 0.022), Vector3.UP)
	for side: float in [-1.0, 1.0]:
		var z: float = side * slot_m
		_add_box(tool, Vector3(0.0, opening.y - 0.025, z), Vector3(opening.x, 0.05, 0.007))
		_add_box(tool, Vector3(0.0, opening.y - 0.003, z + side * 0.022), Vector3(opening.x, 0.006, 0.044))
		for x: float in [-half, half]:
			var inwards: float = -signf(x)
			_add_box(tool, Vector3(x + inwards * 0.003, opening.y * 0.5, z + side * 0.024), Vector3(0.006, opening.y, 0.048))
		_add_box(tool, Vector3(-half + 0.022, opening.y * 0.5, z), Vector3(0.044, opening.y, 0.007))
		for y: float in [0.2, 0.75, 1.3, 1.8]:
			for x: float in [-half + 0.006, half - 0.006]:
				_add_rivet(tool, Vector3(x, y, z + side * 0.032), Vector3(-signf(x), 0.0, 0.0))
	return tool.commit()


func _add_box(tool: SurfaceTool, middle: Vector3, size: Vector3) -> void:
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	tool.append_from(box, 0, Transform3D(Basis.IDENTITY, middle))


func _add_rod(tool: SurfaceTool, from: Vector3, to: Vector3, radius: float, sides: int) -> void:
	var rod: CylinderMesh = CylinderMesh.new()
	rod.top_radius = radius
	rod.bottom_radius = radius
	rod.height = from.distance_to(to)
	rod.radial_segments = sides
	rod.rings = 0
	tool.append_from(rod, 0, Transform3D(Basis(Quaternion(Vector3.UP, from.direction_to(to))), (from + to) * 0.5))


## The round head of a rivet on a face. Without a direction it looks to the side of the wall on
## which it sits.
func _add_rivet(tool: SurfaceTool, place: Vector3, toward: Vector3 = Vector3.ZERO) -> void:
	var head: SphereMesh = SphereMesh.new()
	head.radius = 0.009
	head.height = 0.007
	head.is_hemisphere = true
	head.radial_segments = 7
	head.rings = 2
	var out: Vector3 = toward if toward != Vector3.ZERO else Vector3(0.0, 0.0, signf(place.z))
	tool.append_from(head, 0, Transform3D(Basis(Quaternion(Vector3.UP, out)), place))
