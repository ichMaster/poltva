class_name LeftBehind
extends Node3D
## What is left of Ostap after the silence: his rain hat, on the black water before the old sluice, near the
## place where he has drowned. Feelers move below it. Bubbles come up in a ring where he stood, and then no
## more. Ending shows it for one shot. Everything floats at the height that WaterSystem tells.
##
## The hat is as dark as on his head, so the light Glow stands for the lantern at the wheel, which is too far
## off, and shows the hat and the water around it. See SPOT_GROUPS in water_surface.gd.

const PARTS: PackedScene = preload("res://models/left_behind.glb")
const HAT: String = "RainHat"
const SEED: int = 5
const BUBBLES: int = 22
## The ring of bubbles: how wide it is, and the size of the largest.
const RING_M: float = 0.42
const BUBBLE_M: float = 0.024
## They come up in this time, and each lasts so long, at most.
const COME_UP_S: float = 2.6
const LASTS_S: float = 2.2

## How far the hat goes up and down, how far it tilts, and how fast it turns and drifts.
@export var bobs_m: float = 0.011
@export var tilts_deg: float = 2.6
@export var turns_deg_s: float = 1.7
@export var drifts_m_s: Vector3 = Vector3(0.004, 0.0, 0.018)
## The bubbles begin so long after the picture has opened.
@export var bubbles_after_s: float = 1.6

var _passed_s: float = 0.0
## Place, begin and end of each bubble.
var _bubbles_at: PackedVector3Array = []
var _begin_s: PackedFloat32Array = []
var _end_s: PackedFloat32Array = []

@onready var _hat: Node3D = $Hat
@onready var _hat_at: Transform3D = _hat.transform
@onready var _bubbles: MultiMeshInstance3D = $Bubbles
@onready var _swarm: FeelerSwarm = $Swarm


func _ready() -> void:
	_hat.add_child(SluiceParts.take(PARTS, [HAT], true)[HAT])
	_scatter_bubbles()
	visibility_changed.connect(_on_visibility_changed)
	_on_visibility_changed()


func _process(delta: float) -> void:
	_passed_s += delta
	_float()


func _on_visibility_changed() -> void:
	_passed_s = 0.0
	set_process(is_visible_in_tree())
	_swarm.process_mode = Node.PROCESS_MODE_INHERIT if is_visible_in_tree() else Node.PROCESS_MODE_DISABLED
	if is_visible_in_tree():
		_float()


func _float() -> void:
	var water_y: float = WaterSystem.get_height_at(_hat.global_position)
	var phase: float = _passed_s * 0.9
	var tilt: Vector3 = Vector3(sin(phase * 0.8 + 1.0), 0.0, cos(phase)) * deg_to_rad(tilts_deg)
	_hat.basis = Basis.from_euler(tilt) * Basis(Vector3.UP, deg_to_rad(turns_deg_s) * _passed_s) * _hat_at.basis
	_hat.position = _hat_at.origin + drifts_m_s * _passed_s
	_hat.global_position.y = water_y + _hat_at.origin.y + bobs_m * sin(phase)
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
