class_name GateControl
extends Node3D
## A hand wheel that asks WaterSystem for one water state and works the leaf of one gate.
## The leaf is up while its state is the current one, whoever asked for it. The user stands
## on the +z side and looks along -z.
##
## Once the dam has cracked, in stage 5, no wheel changes the water any more. The pressure lifts
## the leaves of all gates, and each wheel lets all of them drop: that is the choice
## QuestState.SILENCE. After the other choice the leaves stay up and the wheels are jammed.

const CLOSE_TEXT: String = "Закрити засуви"
const JAMMED_TEXT: String = "Засуви заклинило"
const CLOSED_TEXT: String = "Засуви закрито"
const SHUT_SOUND: StringName = &"gates_shut"
const JAM_SOUND: StringName = &"gates_jam"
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
## The leaf hits the bed so long after the choice SILENCE, and falls for so long. The three
## controls have the moments of the hits in the sound gates_shut.
@export var shuts_at_s: float = 0.72
@export var shuts_in_s: float = 0.5
@export var shutting_wheel_speed: float = 11.0
## A jammed wheel gives way by this angle at a use until it stops, as in the sound gates_jam, and
## comes back.
@export var jerk_deg: float = 9.0
@export var jerk_stops_s: float = 0.49
@export var jerk_back_s: float = 0.35

var _leaf_down_y: float
## 0 when the leaf is down, 1 when it is up.
var _lift: float = 0.0
var _idle_turn_left_s: float = 0.0
## The leaf has been let go: how high it was then, and how long ago that is.
var _is_shutting: bool = false
var _shut_from: float = 0.0
var _since_shut_s: float = 0.0
## Seconds since a use of the jammed wheel, or INF.
var _since_jerk_s: float = INF
## The angle by which the jerk has turned the wheel now.
var _jerked_rad: float = 0.0

@onready var _wheel: Node3D = $Wheel
@onready var _interactable: Interactable = $Interactable
@onready var _sound: AudioStreamPlayer3D = $Sound


func _ready() -> void:
	Sounds.load_early([SHUT_SOUND, JAM_SOUND])
	_interactable.used.connect(_on_used)
	_add_plate($PlatePlace as Node3D, 1.0)
	var on_leaf: Marker3D = Marker3D.new()
	on_leaf.position = Vector3(0.0, leaf.size.y * 0.5 - 0.65, leaf.size.z * 0.5)
	leaf.add_child(on_leaf)
	_add_plate(on_leaf, 2.0)
	_leaf_down_y = leaf.position.y
	WaterSystem.water_state_changed.connect(_on_water_state_changed)
	QuestState.stage_changed.connect(func(_stage: int) -> void: _show_offer())
	QuestState.choice_made.connect(_on_choice_made)
	QuestState.choice_missed.connect(_show_offer)
	QuestState.checkpoint_restored.connect(func(_stage: int, _place: Transform3D) -> void: _settle())
	_settle()


func _physics_process(delta: float) -> void:
	move_parts(delta)


## Moves the leaf and the wheel. Called every physics tick; tests call it directly.
func move_parts(delta: float) -> void:
	if _is_shutting:
		_shut(delta)
		return
	var rises: bool = _lift < _wanted_lift()
	var sinks: bool = _lift > _wanted_lift()
	if rises or sinks:
		_put_leaf(move_toward(_lift, _wanted_lift(), delta / BALANCE.gate_move_s))
	var works: bool = rises
	if not _has_dam_cracked():
		works = WaterSystem.is_moving() and WaterSystem.get_state() == state
	if works or _idle_turn_left_s > 0.0:
		_wheel.rotate_z(wheel_speed * delta)
	elif sinks:
		_wheel.rotate_z(-wheel_speed * delta)
	_idle_turn_left_s = maxf(_idle_turn_left_s - delta, 0.0)
	_jerk(delta)


## The leaf drops by its weight, and the wheel spins with it.
func _shut(delta: float) -> void:
	_since_shut_s += delta
	var share: float = clampf((_since_shut_s - shuts_at_s + shuts_in_s) / shuts_in_s, 0.0, 1.0)
	if share > 0.0:
		_put_leaf(_shut_from * (1.0 - share * share))
		_wheel.rotate_z(-shutting_wheel_speed * delta)
	_is_shutting = share < 1.0


func _jerk(delta: float) -> void:
	if _since_jerk_s > jerk_stops_s + jerk_back_s:
		return
	_since_jerk_s += delta
	var share: float = minf(_since_jerk_s / jerk_stops_s, 1.0)
	if _since_jerk_s > jerk_stops_s:
		share = 1.0 - smoothstep(0.0, 1.0, (_since_jerk_s - jerk_stops_s) / jerk_back_s)
	var angle: float = deg_to_rad(jerk_deg) * share
	_wheel.rotate_z(angle - _jerked_rad)
	_jerked_rad = angle


func _has_dam_cracked() -> bool:
	return QuestState.get_stage() == QuestState.LAST_STAGE


func _wanted_lift() -> float:
	if _has_dam_cracked():
		return 0.0 if QuestState.get_choice() == QuestState.SILENCE else 1.0
	return 1.0 if WaterSystem.get_state() == state else 0.0


## As the water and the choice have it, without a movement.
func _settle() -> void:
	_is_shutting = false
	_put_leaf(_wanted_lift())
	_show_offer()


func _show_offer() -> void:
	var choice: StringName = QuestState.get_choice()
	_interactable.only_tells = choice == QuestState.SILENCE
	# Between the end of the time for the choice and the way back to the checkpoint.
	_interactable.enabled = not _has_dam_cracked() or QuestState.can_choose() or not choice.is_empty()
	if not _has_dam_cracked():
		_interactable.prompt = prompt
	elif choice == QuestState.TRUTH:
		_interactable.prompt = JAMMED_TEXT
	elif choice == QuestState.SILENCE:
		_interactable.prompt = CLOSED_TEXT
	else:
		_interactable.prompt = CLOSE_TEXT


func _put_leaf(lift: float) -> void:
	_lift = lift
	leaf.position.y = _leaf_down_y + leaf_lift_m * lift


func _on_used(_user: Node3D) -> void:
	if not _has_dam_cracked():
		_idle_turn_left_s = idle_turn_s
		WaterSystem.request_state(state)
	elif QuestState.choose(QuestState.SILENCE):
		Sounds.play_at(_sound, SHUT_SOUND)
	elif QuestState.get_choice() == QuestState.TRUTH:
		_since_jerk_s = 0.0
		Sounds.play_at(_sound, JAM_SOUND)


func _on_choice_made(choice: StringName) -> void:
	if choice == QuestState.SILENCE:
		_is_shutting = true
		_shut_from = _lift
		_since_shut_s = 0.0
	_show_offer()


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
