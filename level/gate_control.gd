class_name GateControl
extends Node3D
## The red hand wheel of the sluice hall and the three gates that hang on its one shaft. Ostap has
## shut off the water of the canal with it, and since then the pressure jams it: nobody turns it any
## more, and an iron bar and wire hold it. Whoever looks at it reads that without a key. A try with E or
## a blow with the wrench makes it jerk and clank, and that is all. The user stands on the +z side and
## looks along -z.
##
## The leaves stand in the scene where they are jammed: shut down to a gap through which the water of
## the drought runs. When the dam behind them has cracked they shake in their guides, and water shoots
## through at their edges until it stands as high before them as behind them. The flood after the choice
## presses on them once more, until it has gone over them.

## A key in texts/, as in Interactable.prompt.
const JAMMED_TEXT: String = "PROMPT_WHEEL_JAMMED"
const JAM_SOUND: StringName = &"gates_jam"
const SHAKE_SOUND: StringName = &"wheel_rattle"
const BALANCE: Balance = preload("res://data/balance.tres")
const PARTS: PackedScene = preload("res://models/sluice_works_gates.glb")
## The small gear wheel holds the rack on the back of the leaf, and the big one behind it holds the
## small one.
const PINION_RADIUS_M: float = 0.23
const PINION_TEETH: int = 18
const SPUR_TEETH: int = 30
## The models of the leaves, from bank to bank.
const LEAF_PARTS: Array[String] = ["LeafDrought", "LeafWorking", "LeafSurge"]

## The leaves from bank to bank, and the places of the gear wheels over them. The axle runs through the
## middle of each place, along x.
@export var leaves: Array[Block] = []
@export var gears: Array[Block] = []
@export_group("Wheel")
## It gives way by this angle at a try until it stops, as in the sound gates_jam, and comes back.
@export var jerk_deg: float = 9.0
@export var jerk_stops_s: float = 0.49
@export var jerk_back_s: float = 0.35
## So much of it reaches the leaves through the shaft.
@export var jerk_lifts_m: float = 0.012
@export_group("Under pressure")
## While all of the pressure is on the leaves they shake by so much, so often in a second, and the
## wheel trembles by this angle.
@export var shakes_m: float = 0.007
@export var shakes_per_s: float = 9.0
@export var trembles_deg: float = 0.8
## The first water of the dam needs so long to the gates, and so long until it presses with all it has.
@export var pressed_after_s: float = 1.6
@export var pressed_in_s: float = 1.8
## The flood after the choice stands less high behind them than the first water of the dam did.
@export_range(0.0, 1.0) var flood_presses: float = 0.2

var _since_jerk_s: float = INF
## Since the crack, or less than zero while nothing presses on the leaves.
var _pressed_s: float = -1.0
var _pressure: float = 0.0
## 1 while the sluice hall fills after the choice, and on the way there.
var _filling: float = 0.0
## Where the leaves stand in the scene.
var _rest_y: PackedFloat32Array = []
var _pinions: Array[MeshInstance3D] = []
var _spurs: Array[MeshInstance3D] = []

@onready var _wheel: Node3D = $Wheel
@onready var _interactable: Interactable = $Interactable
@onready var _sound: AudioStreamPlayer3D = $Sound
@onready var _shake_sound: AudioStreamPlayer3D = $ShakeSound
@onready var _leaks: GateLeaks = $Leaks


func _ready() -> void:
	Sounds.load_early([JAM_SOUND, SHAKE_SOUND])
	_interactable.say(JAMMED_TEXT, true)
	_interactable.used.connect(func(_user: Node3D) -> void: jerk())
	($WheelSolid as Block).struck.connect(jerk)
	($Stand as Block).struck.connect(jerk)
	_add_parts()
	_place_water()
	QuestState.stage_changed.connect(_on_stage_changed)
	QuestState.checkpoint_restored.connect(func(_stage: int, _place: Transform3D) -> void: _settle())
	_settle()


## The wheel gives way a little and stops dead.
func jerk() -> void:
	_since_jerk_s = 0.0
	Sounds.play_at(_sound, JAM_SOUND)
	set_physics_process(true)


## How hard the water presses on the leaves, from 0 to 1.
func get_pressure() -> float:
	return _pressure


func _physics_process(delta: float) -> void:
	move_parts(delta)


## Runs while something moves here. Called every physics tick; tests call it directly.
func move_parts(delta: float) -> void:
	_since_jerk_s += delta
	if _pressed_s >= 0.0:
		_pressed_s += delta
	_filling = move_toward(_filling, 1.0 if WaterSystem.is_sluice_filling() else 0.0, delta / pressed_in_s)
	_pressure = _pressure_now()
	var jerked: float = _jerked()
	var phase: float = _pressed_s * shakes_per_s
	for index: int in leaves.size():
		# Each of them shakes at a moment of its own.
		var shaken: float = sin(phase * TAU + index * 2.1) * sin(phase * 2.7 + index * 1.3)
		_put_leaf(index, jerk_lifts_m * jerked + shakes_m * _pressure * shaken)
	_wheel.rotation.z = deg_to_rad(jerk_deg * jerked + trembles_deg * _pressure * sin(phase * TAU + 0.8) * sin(phase * 1.9))
	_leaks.global_position.y = WaterSystem.get_height_at(global_position)
	_leaks.show_pressure(_pressure, delta)
	_sound_like(_pressure)
	if (_pressed_s < 0.0 or _is_over()) and is_zero_approx(jerked) and _since_jerk_s > jerk_stops_s:
		set_physics_process(false)


## After the choice the water comes to rest for good. Before it there is always more to come.
func _is_over() -> bool:
	return (not QuestState.get_choice().is_empty() and is_zero_approx(_pressure)
			and not WaterSystem.is_moving() and not WaterSystem.is_sluice_filling())


## It gives way evenly until it stops, and then comes back.
func _jerked() -> float:
	if _since_jerk_s <= jerk_stops_s:
		return _since_jerk_s / jerk_stops_s
	return 1.0 - smoothstep(0.0, 1.0, (_since_jerk_s - jerk_stops_s) / jerk_back_s)


## It comes with the first water, and goes down as the level before the gates rises.
func _pressure_now() -> float:
	if _pressed_s < 0.0:
		return 0.0
	var top_y: float = leaves[0].global_position.y + leaves[0].size.y * 0.5
	var above_water: float = inverse_lerp(top_y, BALANCE.water_level_surge_m, WaterSystem.get_height_at(global_position))
	var left: float = maxf(minf(WaterSystem.get_time_left() / BALANCE.water_transition_s, 1.0),
			_filling * flood_presses * clampf(above_water, 0.0, 1.0))
	return smoothstep(0.0, 1.0, (_pressed_s - pressed_after_s) / pressed_in_s) * sqrt(left)


func _on_stage_changed(stage: int) -> void:
	if stage == QuestState.LAST_STAGE and QuestState.get_choice().is_empty():
		_pressed_s = 0.0
		set_physics_process(true)


## Without a movement and without a sound.
func _settle() -> void:
	_since_jerk_s = INF
	_pressed_s = -1.0
	_filling = 0.0
	_sound.stop()
	_shake_sound.stop()
	move_parts(0.0)


## The leaf stands so much higher than in the scene, and its gear wheels as the rack has turned them.
func _put_leaf(index: int, higher_m: float) -> void:
	leaves[index].position.y = _rest_y[index] + higher_m
	var turned: float = higher_m / PINION_RADIUS_M
	_pinions[index].rotation.x = -turned
	_spurs[index].rotation.x = turned * PINION_TEETH / SPUR_TEETH


# The parts


## What is seen of the leaves, of their gear wheels and of the wheel itself.
func _add_parts() -> void:
	for index: int in leaves.size():
		_rest_y.append(leaves[index].position.y)
		var moving: Dictionary[String, MeshInstance3D] = SluiceParts.take(
			PARTS, [LEAF_PARTS[index], "Pinion", "Spur"], true)
		leaves[index].add_child(moving[LEAF_PARTS[index]])
		for part: String in ["Pinion", "Spur"]:
			gears[index].add_child(moving[part])
		_pinions.append(moving["Pinion"])
		_spurs.append(moving["Spur"])
	_wheel.add_child(SluiceParts.take(PARTS, ["HandWheel"], true)["HandWheel"])
	# The bar through the wheel and the wire around it stand still, like the stand.
	var still: Dictionary[String, MeshInstance3D] = SluiceParts.take(PARTS, ["Stand", "Wedge"], false)
	for part: String in still:
		add_child(still[part])


## The water shoots out at the upright edges of the leaves, on the side of the hall.
func _place_water() -> void:
	var middle: Block = leaves[leaves.size() / 2]
	_shake_sound.global_position = middle.global_position
	_leaks.global_transform = Transform3D(Basis.IDENTITY, middle.global_position + Vector3.BACK * middle.size.z * 0.5)
	var gaps: PackedFloat32Array = []
	for leaf: Block in leaves:
		var along: float = leaf.global_position.x - middle.global_position.x
		gaps.append(along - leaf.size.x * 0.5)
		gaps.append(along + leaf.size.x * 0.5)
	_leaks.build(gaps, (gaps[gaps.size() - 1] - gaps[0]) * 0.5)


## The rattling of the leaves in their guides, as loud as they shake.
func _sound_like(pressure: float) -> void:
	if pressure < GateLeaks.LEAST:
		return
	_shake_sound.volume_linear = pressure
	if not _shake_sound.playing and not QuestState.is_ended():
		Sounds.play_at(_shake_sound, SHAKE_SOUND)
