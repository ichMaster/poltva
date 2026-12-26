class_name LeftBehind
extends Node3D
## What floats on the still water of the sluice hall after the silence: Ostap's rain hat, the basket in
## which Teofila brought him the food, and his stool. Bubbles come up beside the hat in a ring, and then
## no more. Ending shows it for one shot. Everything floats at the height that WaterSystem tells.

const PARTS: PackedScene = preload("res://models/left_behind.glb")
const HAT: String = "RainHat"
const BASKET: String = "Basket"
const SEED: int = 5
const BUBBLES: int = 22
## The ring of bubbles: how wide it is, and the size of the largest.
const RING_M: float = 0.42
const BUBBLE_M: float = 0.024
## They come up in this time, and each lasts so long, at most.
const COME_UP_S: float = 2.6
const LASTS_S: float = 2.2

## How far a thing goes up and down, how far it tilts, and how fast it turns and drifts.
@export var bobs_m: float = 0.011
@export var tilts_deg: float = 2.6
@export var turns_deg_s: float = 1.7
@export var drifts_m_s: Vector3 = Vector3(0.016, 0.0, 0.028)
## The bubbles begin so long after the picture has opened.
@export var bubbles_after_s: float = 1.6

var _passed_s: float = 0.0
## Place, begin and end of each bubble.
var _bubbles_at: PackedVector3Array = []
var _begin_s: PackedFloat32Array = []
var _end_s: PackedFloat32Array = []

@onready var _things: Array[Node3D] = [$Hat, $Basket, $Stool]
@onready var _bubbles: MultiMeshInstance3D = $Bubbles
@onready var _places: Array[Transform3D] = [$Hat.transform, $Basket.transform, $Stool.transform]


func _ready() -> void:
	var parts: Dictionary[String, MeshInstance3D] = SluiceParts.take(PARTS, [HAT, BASKET], true)
	$Hat.add_child(parts[HAT])
	$Basket/Floating.add_child(parts[BASKET])
	_scatter_bubbles()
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
	var water_y: float = WaterSystem.get_height_at(_things[0].global_position)
	for index: int in _things.size():
		var phase: float = _passed_s * (0.9 + 0.13 * index) + index * 2.2
		var tilt: Vector3 = Vector3(sin(phase * 0.8 + 1.0), 0.0, cos(phase)) * deg_to_rad(tilts_deg)
		var turned: float = deg_to_rad(turns_deg_s) * _passed_s * (1.0 - 0.7 * index)
		_things[index].basis = Basis.from_euler(tilt) * Basis(Vector3.UP, turned) * _places[index].basis
		_things[index].position = _places[index].origin + drifts_m_s * _passed_s
		_things[index].global_position.y = water_y + _places[index].origin.y + bobs_m * sin(phase)
	_bubbles.global_position.y = water_y
	for index: int in BUBBLES:
		var since_s: float = _passed_s - bubbles_after_s - _begin_s[index]
		var size: float = 0.0
		if since_s > 0.0 and _passed_s - bubbles_after_s < _end_s[index]:
			size = smoothstep(0.0, 0.18, since_s)
		_bubbles.multimesh.set_instance_transform(index,
				Transform3D(Basis.from_scale(Vector3.ONE * maxf(size * _bubbles_at[index].y, 0.0001)), _bubbles_at[index] * Vector3(1.0, 0.0, 1.0)))
	_bubbles.visible = _passed_s < bubbles_after_s + COME_UP_S + LASTS_S


## Unevenly around the ring. The height of a place says how large the bubble is there.
func _scatter_bubbles() -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = SEED
	_bubbles.multimesh.instance_count = BUBBLES
	for index: int in BUBBLES:
		var turn: float = TAU * (index + random.randf_range(-0.45, 0.45)) / BUBBLES
		var away_m: float = RING_M * random.randf_range(0.82, 1.12)
		_bubbles_at.append(Vector3(cos(turn) * away_m, BUBBLE_M * random.randf_range(0.35, 1.0), sin(turn) * away_m))
		_begin_s.append(random.randf_range(0.0, COME_UP_S))
		_end_s.append(_begin_s[index] + random.randf_range(0.5, 1.0) * LASTS_S)
