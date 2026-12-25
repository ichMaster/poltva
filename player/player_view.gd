class_name PlayerView
extends Camera3D
## The eyes of the player. The body moves in jumps where it takes a step or takes hold of
## rungs; the eyes follow it smoothly.

const STEEPEST_LOOK_DEGREES: float = 85.0

## How fast the eyes go down and up when she crouches, stands up or begins to swim.
@export var eye_speed_m_s: float = 4.0
## The time in which a jump of the body falls to about a third.
@export var smoothing_s: float = 0.1
## The eyes never stay further behind the body than this.
@export var greatest_lag_m: float = 0.5

var _height: float = 0.0
var _lag: Vector3 = Vector3.ZERO
var _eyes_before: Vector3
var _eyes: Vector3


## Pictures can come more often than physics ticks, so the camera moves between two ticks.
func _process(_delta: float) -> void:
	global_position = _eyes_before.lerp(_eyes, Engine.get_physics_interpolation_fraction())


func get_eyes() -> Vector3:
	return _eyes


## Called at the end of every physics tick.
func follow(feet: Vector3, height: float, delta: float) -> void:
	_height = move_toward(_height, height, eye_speed_m_s * delta)
	_lag = (_lag * exp(-delta / smoothing_s)).limit_length(greatest_lag_m)
	_eyes_before = _eyes
	_eyes = feet + Vector3.UP * _height + _lag
	global_position = _eyes


func jump_to(feet: Vector3, height: float) -> void:
	_height = height
	_lag = Vector3.ZERO
	_eyes = feet + Vector3.UP * height
	_eyes_before = _eyes
	global_position = _eyes


## The body has jumped by this in a tick. The eyes catch up over the next ones.
func soften(jump: Vector3) -> void:
	_lag -= jump


func set_pitch(pitch: float) -> void:
	var steepest: float = deg_to_rad(STEEPEST_LOOK_DEGREES)
	rotation = Vector3(clampf(pitch, -steepest, steepest), 0.0, 0.0)
