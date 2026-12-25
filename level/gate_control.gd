class_name GateControl
extends Node3D
## A hand wheel that asks WaterSystem for one water state and works the leaf of one gate.
## The leaf is up while its state is the current one, whoever asked for it. The user stands
## on the +z side and looks along -z.

const BALANCE: Balance = preload("res://data/balance.tres")
## The size of the plate, and how far below the drought and above the surge level it reaches.
const PLATE_SIZE: Vector2 = Vector2(0.34, 0.5)
const PLATE_MARGIN_M: float = 0.6
const BOARD_COLOR: Color = Color(0.05, 0.05, 0.05)
const WATER_COLOR: Color = Color(0.2, 0.5, 0.7)
const MARK_COLOR: Color = Color(0.9, 0.88, 0.75)

@export var state: WaterSystem.State = WaterSystem.State.WORKING
## What the control does, in Ukrainian.
@export var prompt: String = ""
## The leaf stands in the scene where it is when it is down.
@export var leaf: Block
@export var leaf_lift_m: float = 1.7
## Radians per second.
@export var wheel_speed: float = 1.6
## How long the wheel turns after a use that changes nothing.
@export var idle_turn_s: float = 0.8

var _leaf_down_y: float
## 0 when the leaf is down, 1 when it is up.
var _lift: float = 0.0
var _idle_turn_left_s: float = 0.0

@onready var _wheel: Node3D = $Wheel
@onready var _interactable: Interactable = $Interactable


func _ready() -> void:
	_interactable.prompt = prompt
	_interactable.used.connect(_on_used)
	_add_plate($PlatePlace as Node3D, 1.0)
	var on_leaf: Marker3D = Marker3D.new()
	on_leaf.position = Vector3(0.0, leaf.size.y * 0.5 - 0.65, leaf.size.z * 0.5)
	leaf.add_child(on_leaf)
	_add_plate(on_leaf, 2.0)
	_leaf_down_y = leaf.position.y
	WaterSystem.water_state_changed.connect(_on_water_state_changed)
	_put_leaf(_wanted_lift())


func _physics_process(delta: float) -> void:
	move_parts(delta)


## Moves the leaf and the wheel. Called every physics tick; tests call it directly.
func move_parts(delta: float) -> void:
	var sinks: bool = _lift > _wanted_lift()
	if _lift != _wanted_lift():
		_put_leaf(move_toward(_lift, _wanted_lift(), delta / BALANCE.gate_move_s))
	var works: bool = WaterSystem.is_moving() and WaterSystem.get_state() == state
	if works or _idle_turn_left_s > 0.0:
		_wheel.rotate_z(wheel_speed * delta)
	elif sinks:
		_wheel.rotate_z(-wheel_speed * delta)
	_idle_turn_left_s = maxf(_idle_turn_left_s - delta, 0.0)


func _wanted_lift() -> float:
	return 1.0 if WaterSystem.get_state() == state else 0.0


func _put_leaf(lift: float) -> void:
	_lift = lift
	leaf.position.y = _leaf_down_y + leaf_lift_m * lift


func _on_used(_user: Node3D) -> void:
	_idle_turn_left_s = idle_turn_s
	WaterSystem.request_state(state)


func _on_water_state_changed(_state: WaterSystem.State) -> void:
	# The water was put there at once, so the leaf is as well.
	if not WaterSystem.is_moving():
		_put_leaf(_wanted_lift())


## A gauge without text: marks at the three levels of the water, and water up to the level
## of this control.
func _add_plate(place: Node3D, enlarged: float) -> void:
	var plate: Node3D = Node3D.new()
	plate.name = "Plate"
	plate.scale = Vector3.ONE * enlarged
	place.add_child(plate)
	_add_box(plate, Vector3(PLATE_SIZE.x, PLATE_SIZE.y, 0.02), Vector3(0.0, 0.0, 0.01), BOARD_COLOR)
	var top: float = _on_plate(WaterSystem.level_of(state))
	var bottom: float = -PLATE_SIZE.y * 0.5
	var inner: float = PLATE_SIZE.x - 0.04
	_add_box(plate, Vector3(inner, top - bottom, 0.01), Vector3(0.0, (top + bottom) * 0.5, 0.025), WATER_COLOR)
	for level: WaterSystem.State in WaterSystem.State.values():
		var up: float = _on_plate(WaterSystem.level_of(level))
		var length: float = inner if level == state else inner * 0.3
		_add_box(plate, Vector3(length, 0.02, 0.01), Vector3((length - inner) * 0.5, up, 0.035), MARK_COLOR)


## The height on the plate that stands for a height of the water.
func _on_plate(height: float) -> float:
	var lowest: float = WaterSystem.level_of(WaterSystem.State.DROUGHT) - PLATE_MARGIN_M
	var highest: float = WaterSystem.level_of(WaterSystem.State.SURGE) + PLATE_MARGIN_M
	return (inverse_lerp(lowest, highest, height) - 0.5) * PLATE_SIZE.y


func _add_box(parent: Node3D, size: Vector3, place: Vector3, color: Color) -> void:
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	var material: StandardMaterial3D = StandardMaterial3D.new()
	material.albedo_color = color
	material.roughness = 1.0
	# A little light of its own, so that the plate can be read in a drought too.
	material.emission_enabled = true
	material.emission = color
	material.emission_energy_multiplier = 0.25
	var view: MeshInstance3D = MeshInstance3D.new()
	view.mesh = mesh
	view.material_override = material
	view.position = place
	parent.add_child(view)
