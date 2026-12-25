class_name PlayerView
extends Camera3D
## The eyes of the player. The body moves in jumps where it takes a step or takes hold of
## rungs; the eyes follow it smoothly.
##
## The picture goes a little up and down with her steps, a blow tilts it, and it shakes when the
## dam cracks. All that only moves and tilts the picture. The middle of it stays where she looks,
## so it never changes what she aims at, and get_eyes() knows nothing of it. Whoever switches the
## head bob off in the settings gets none of it but a weak rest of the shaking.

const STEEPEST_LOOK_DEGREES: float = 85.0
## How fast the picture shakes to the side, up and down, ahead and back, and how fast it tilts:
## radians per second, between 7 and 11 times to and fro. No two are alike, so that it never
## looks like a swing.
const SHAKING: Vector3 = Vector3(59.0, 71.0, 53.0)
const SHAKING_TILT: float = 45.0

## How fast the eyes go down and up when she crouches, stands up or begins to swim.
@export var eye_speed_m_s: float = 4.0
## The time in which a jump of the body falls to about a third.
@export var smoothing_s: float = 0.1
## The eyes never stay further behind the body than this.
@export var greatest_lag_m: float = 0.5

@export_group("Steps")
## How far the picture sinks with a step while she walks, and how far it goes to each side.
## Crouched it is less and running more, up to the limit below.
@export var bob_down_m: float = 0.024
@export var bob_side_m: float = 0.012
@export var most_bob: float = 1.4
## How long it takes to its full size, and to nothing.
@export var bob_fade_s: float = 0.25

@export_group("Blow")
## A blow tilts the picture and pushes it aside for this long, at most this far.
@export var jolt_s: float = 0.35
@export var jolt_tilt_degrees: float = 4.0
@export var jolt_push_m: float = 0.06

@export_group("Shaking")
@export var shake_s: float = 1.5
@export var shake_m: float = 0.05
@export var shake_tilt_degrees: float = 1.8
## What is left of the shaking without the head bob.
@export_range(0.0, 1.0) var calm_shake: float = 0.2

var _height: float = 0.0
var _lag: Vector3 = Vector3.ZERO
var _eyes: Vector3

## The share of the next step that is done, up to 2 for both feet. The picture is lowest when a
## foot comes down, as it is in PlayerSteps.
var _stride: float = PlayerSteps.FIRST_STEP_SHARE
var _bob: float = 0.0
## Falls from 1 to 0 after a blow.
var _jolt: float = 0.0
var _jolt_side: float = 0.0
var _shake: float = 0.0
var _shake_left_s: float = 0.0

## Where the picture is after the last tick and after the one before it: its place, its tilt, and
## how far a blow pushes it.
var _place_before: Vector3
var _place: Vector3
var _tilt_before: float = 0.0
var _tilt: float = 0.0
var _push_before: Vector2 = Vector2.ZERO
var _push: Vector2 = Vector2.ZERO


## Pictures can come more often than physics ticks, so the camera moves between two ticks.
func _process(_delta: float) -> void:
	var share: float = Engine.get_physics_interpolation_fraction()
	rotation.z = lerpf(_tilt_before, _tilt, share)
	global_position = _place_before.lerp(_place, share)
	var push: Vector2 = _push_before.lerp(_push, share)
	h_offset = push.x
	v_offset = push.y


func get_eyes() -> Vector3:
	return _eyes


## Called at the end of every physics tick. "walked_m" is the way that she has walked in it.
func follow(feet: Vector3, height: float, walked_m: float, delta: float) -> void:
	_height = move_toward(_height, height, eye_speed_m_s * delta)
	_lag = (_lag * exp(-delta / smoothing_s)).limit_length(greatest_lag_m)
	_eyes = feet + Vector3.UP * _height + _lag
	_place_before = _place
	_tilt_before = _tilt
	_push_before = _push
	_place = _eyes + _step(walked_m, delta)
	_tilt = 0.0
	_go_on_with_jolt(delta)
	_go_on_shaking(delta)
	global_position = _place


func jump_to(feet: Vector3, height: float) -> void:
	_height = height
	_lag = Vector3.ZERO
	_bob = 0.0
	_jolt = 0.0
	_shake_left_s = 0.0
	_eyes = feet + Vector3.UP * height
	_place = _eyes
	_place_before = _eyes
	_tilt = 0.0
	_tilt_before = 0.0
	_push = Vector2.ZERO
	_push_before = Vector2.ZERO
	global_position = _eyes


## The body has jumped by this in a tick. The eyes catch up over the next ones.
func soften(jump: Vector3) -> void:
	_lag -= jump


func set_pitch(pitch: float) -> void:
	var steepest: float = deg_to_rad(STEEPEST_LOOK_DEGREES)
	rotation = Vector3(clampf(pitch, -steepest, steepest), 0.0, rotation.z)


## A blow has struck her. "side" is the way it pushes her: -1 to the left, 1 to the right.
func jolt(side: float) -> void:
	if Settings.head_bob:
		_jolt = 1.0
		_jolt_side = side


## Everything around her shakes and settles again. 1 is as strong as it gets.
func shake(strength: float) -> void:
	_shake = strength if Settings.head_bob else strength * calm_shake
	_shake_left_s = shake_s


## Where the steps move the picture to, from the eyes.
func _step(walked_m: float, delta: float) -> Vector3:
	var speed: float = walked_m / delta
	var wanted: float = minf(speed / PlayerSteps.BALANCE.walk_speed_m_s, most_bob)
	if not Settings.head_bob:
		wanted = 0.0
		_bob = 0.0
	_bob = move_toward(_bob, wanted, delta / bob_fade_s)
	if _bob <= 0.0:
		_stride = PlayerSteps.FIRST_STEP_SHARE
		return Vector3.ZERO
	var runs: bool = speed > PlayerSteps.RUNS_FROM_M_S
	var balance: Balance = PlayerSteps.BALANCE
	_stride = fposmod(_stride + walked_m / (balance.run_step_length_m if runs else balance.step_length_m), 2.0)
	var down: float = bob_down_m * (0.5 + 0.5 * cos(_stride * TAU))
	var aside: float = bob_side_m * sin(_stride * PI)
	return (Vector3.DOWN * down + (get_parent() as Node3D).global_basis.x * aside) * _bob


func _go_on_with_jolt(delta: float) -> void:
	_jolt = move_toward(_jolt, 0.0, delta / jolt_s)
	var strength: float = _jolt * _jolt
	_tilt -= _jolt_side * strength * deg_to_rad(jolt_tilt_degrees)
	_push = Vector2(_jolt_side, -1.0) * strength * jolt_push_m


func _go_on_shaking(delta: float) -> void:
	if _shake_left_s <= 0.0:
		return
	_shake_left_s = maxf(_shake_left_s - delta, 0.0)
	var strength: float = _shake * smoothstep(0.0, 1.0, _shake_left_s / shake_s)
	var passed_s: float = shake_s - _shake_left_s
	_tilt += sin(passed_s * SHAKING_TILT) * strength * deg_to_rad(shake_tilt_degrees)
	_place += Vector3(sin(passed_s * SHAKING.x), sin(passed_s * SHAKING.y), sin(passed_s * SHAKING.z)) * strength * shake_m
