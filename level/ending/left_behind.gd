class_name LeftBehind
extends Node3D
## What is left after the silence where the hut of Ostap stood: the ends of its rafters on the wall, boards on
## the black water, and among them his rain hat. There is no other sign of him. Ending shows it for one shot.
## Everything floats at the height that WaterSystem tells.
##
## Each node in Floating is the place of one thing: the hat, or the board of KeeperHutRemains with its name. Its
## height is that over the level of the water, whose waves would go over the thing otherwise. Board4 lies out of
## sight at the far end: from near, the splinters of its broken end look like the fingers of a hand.
##
## The hat is old felt, dark and dull from the water, so the light Glow makes the water around it bright, and one
## sees the hat before that. It also shows the boards and the wall. It stands for the lantern at the dam, which
## still burns just above the water but does not reach so far, and comes from there. See SPOT_GROUPS in
## water_surface.gd.

const PARTS: PackedScene = preload("res://models/left_behind.glb")
const HAT: String = "RainHat"
const RAFTERS: String = "Rafters"

## How far a thing goes up and down, how far it tilts, and how fast it turns and drifts. A long board tilts less
## than the hat.
@export var bobs_m: float = 0.011
@export var hat_tilts_deg: float = 2.6
@export var boards_tilt_deg: float = 0.9
@export var turns_deg_s: float = 1.3
@export var drifts_m_s: Vector3 = Vector3(0.012, 0.0, 0.016)

var _passed_s: float = 0.0
## What floats, and where it lies when the shot begins.
var _things: Array[Node3D] = []
var _places: Array[Transform3D] = []

@onready var _floating: Node3D = $Floating
@onready var _remains: KeeperHutRemains = $Remains


func _ready() -> void:
	# The model has them at their place in the level.
	add_child(SluiceParts.take(PARTS, [RAFTERS], false)[RAFTERS])
	$Floating/Hat.add_child(SluiceParts.take(PARTS, [HAT], true)[HAT])
	for board: MeshInstance3D in _remains.get_boards():
		board.reparent(_floating.get_node(String(board.name)), false)
		board.transform = Transform3D.IDENTITY
	_things.assign(_floating.get_children())
	for thing: Node3D in _things:
		_places.append(thing.transform)
	visibility_changed.connect(_on_visibility_changed)
	_on_visibility_changed()


func _process(delta: float) -> void:
	_passed_s += delta
	_float()


func _on_visibility_changed() -> void:
	_passed_s = 0.0
	set_process(is_visible_in_tree())
	if is_visible_in_tree():
		_float()


func _float() -> void:
	for index: int in _things.size():
		var thing: Node3D = _things[index]
		var tilts_deg: float = hat_tilts_deg if thing.name == &"Hat" else boards_tilt_deg
		# None of them moves like another.
		var phase: float = _passed_s * (0.9 - 0.05 * index) + index * 2.2
		var tilt: Vector3 = Vector3(sin(phase * 0.8 + 1.0), 0.0, cos(phase)) * deg_to_rad(tilts_deg)
		var turned: float = deg_to_rad(turns_deg_s) * _passed_s * (1.0 if index % 2 == 0 else -0.6)
		thing.basis = Basis.from_euler(tilt) * Basis(Vector3.UP, turned) * _places[index].basis
		thing.position = _places[index].origin + drifts_m_s * _passed_s
		thing.global_position.y = WaterSystem.get_height_at(thing.global_position) + _places[index].origin.y + bobs_m * sin(phase)
