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
## The size of the opening. The leaf reaches a little into the wall on every side.
@export var opening: Vector2 = Vector2(1.4, 2.0)
@export var overlap_m: float = 0.02
@export var bars: int = 9
@export var bar_m: float = 0.028
@export var band_m: float = 0.06
## The iron strips around the opening between which the leaf runs. They are only seen.
@export var strip_m: float = 0.03
@export var wall_m: float = 0.3

## 0 when the gate is shut, 1 when it is open.
var _open_share: float = 0.0
var _has_begun: bool = false

@onready var _leaf: AnimatableBody3D = $Leaf
@onready var _shape: CollisionShape3D = $Leaf/Shape
@onready var _rolling: AudioStreamPlayer3D = $Leaf/Rolling
@onready var _stop: AudioStreamPlayer3D = $Leaf/Stop


func _ready() -> void:
	var bars_view: MeshInstance3D = $Leaf/Bars
	bars_view.mesh = _make_bars()
	# The pattern of the iron goes along with the leaf.
	bars_view.set_surface_override_material(0, preload("res://materials/iron.tres"))
	MaterialLibrary.let_move(bars_view)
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
		Sounds.play_at(_rolling, &"crank")
	_put_leaf(minf(_open_share + delta / BALANCE.door_open_s, 1.0))
	if is_open():
		_rolling.stop()
		Sounds.play_at(_stop, &"wrench_wall")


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


## Whether the player is out of the way of a leaf that shuts at once.
func _is_opening_free() -> bool:
	var place: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	# The leaf hangs at the origin of the gate when it is shut.
	place.shape = _shape.shape
	place.transform = global_transform * _shape.transform
	place.collision_mask = PLAYER_LAYER
	return get_world_3d().direct_space_state.intersect_shape(place, 1).is_empty()


# Looks


## Upright bars, three bands across them and the lock.
func _make_bars() -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()
	var width: float = opening.x + 2.0 * overlap_m
	var height: float = opening.y + 2.0 * overlap_m
	for index: int in bars:
		var x: float = lerpf(-0.5, 0.5, float(index) / (bars - 1)) * (width - band_m)
		var is_edge: bool = index == 0 or index == bars - 1
		var thickness: float = band_m if is_edge else bar_m
		_add_box(tool, Vector3(x, opening.y * 0.5, 0.0), Vector3(thickness, height, bar_m))
	for y: float in [band_m * 0.5, opening.y * 0.5, opening.y - band_m * 0.5]:
		_add_box(tool, Vector3(0.0, y, 0.0), Vector3(width, band_m, bar_m * 1.4))
	_add_box(tool, Vector3(-opening.x * 0.5 + 0.13, opening.y * 0.5, 0.0), Vector3(0.16, 0.22, bar_m * 2.0))
	return tool.commit()


## Two strips on every side of the opening with the leaf between them, and a band around the
## opening on both faces of the wall.
func _make_rails() -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()
	for side: float in [-1.0, 1.0]:
		_add_frame(tool, side * 0.055, Vector2.ZERO, strip_m * 0.5)
		_add_frame(tool, side * wall_m * 0.5, Vector2(band_m, band_m), 0.01)
	return tool.commit()


## Both sides and the top of the opening. The frame goes strip_m into the opening and "beyond"
## over the wall.
func _add_frame(tool: SurfaceTool, z: float, beyond: Vector2, half_depth: float) -> void:
	var depth: float = half_depth * 2.0
	var across: float = strip_m + beyond.x
	for side: float in [-1.0, 1.0]:
		var x: float = side * (opening.x * 0.5 + (beyond.x - strip_m) * 0.5)
		_add_box(tool, Vector3(x, opening.y * 0.5, z), Vector3(across, opening.y, depth))
	var top: float = opening.y + (beyond.y - strip_m) * 0.5
	_add_box(tool, Vector3(0.0, top, z), Vector3(opening.x + 2.0 * beyond.x, strip_m + beyond.y, depth))


func _add_box(tool: SurfaceTool, middle: Vector3, size: Vector3) -> void:
	var box: BoxMesh = BoxMesh.new()
	box.size = size
	tool.append_from(box, 0, Transform3D(Basis.IDENTITY, middle))
