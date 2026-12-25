class_name WeaponView
extends Node3D
## The gun and the wrench as she sees them in her right hand. PlayerWeapons says what happens,
## and this node only shows it: it moves the models and decides nothing.
##
## The models are drawn in their real size, and this node makes them smaller around her eyes.
## In the picture that changes nothing, but everything is so near to the eyes then that the
## models do not reach into a wall that she stands at.

## Places of the gun, added to its place at rest: metres, and degrees around x, y and z.
const AWAY: Array[Vector3] = [Vector3(0.05, -0.55, 0.12), Vector3(-50.0, 0.0, -10.0)]
const RELOADING: Array[Vector3] = [Vector3(-0.03, -0.13, 0.08), Vector3(16.0, 14.0, 22.0)]
const LOWERED: Array[Vector3] = [Vector3(0.02, -0.11, 0.0), Vector3(-24.0, 6.0, 0.0)]
## Behind the wrench during a blow.
const ASIDE: Array[Vector3] = [Vector3(0.12, -0.3, 0.05), Vector3(-30.0, -10.0, 0.0)]
const KICK: Array[Vector3] = [Vector3(0.0, 0.025, 0.13), Vector3(7.0, 0.0, 0.0)]

## The way of the wrench: part of the time, place, degrees. The blow falls at a third.
const SWING: Array[Array] = [
	[0.0, Vector3(0.45, -0.6, -0.5), Vector3(20.0, 0.0, -10.0)],
	[0.18, Vector3(0.36, -0.22, -0.55), Vector3(28.0, 0.0, -8.0)],
	[0.34, Vector3(0.1, -0.2, -0.6), Vector3(-48.0, 0.0, 22.0)],
	[0.5, Vector3(-0.02, -0.36, -0.56), Vector3(-78.0, 0.0, 40.0)],
	[1.0, Vector3(0.3, -0.85, -0.45), Vector3(-30.0, 0.0, 10.0)],
]
## She takes the wrench out but does not raise it.
const HELD_BACK: Array[Array] = [
	[0.0, Vector3(0.4, -0.85, -0.55), Vector3(-10.0, 0.0, -20.0)],
	[0.35, Vector3(0.28, -0.52, -0.6), Vector3(-30.0, 0.0, -20.0)],
	[0.6, Vector3(0.28, -0.55, -0.6), Vector3(-38.0, 0.0, -20.0)],
	[1.0, Vector3(0.4, -0.9, -0.55), Vector3(-50.0, 0.0, -20.0)],
]

const LONGEST_FRAME_S: float = 0.1

## How long a movement into one of the places takes.
@export var move_s: float = 0.22
## How long the gun stays low when she does not want to shoot.
@export var lowered_s: float = 0.45
## A kick falls to about a third in this time.
@export var kick_s: float = 0.09
## How far the gun moves with her steps. Like the head bob it can be switched off.
@export var bob_m: float = 0.008
## How much the gun lags behind when she turns.
@export var turn_lag: float = 0.12
@export var most_turn_lag_m: float = 0.04
@export var turn_lag_s: float = 0.1
@export var drop_gravity_m_s2: float = 6.0

var _player: Player
var _is_out: bool = false
var _is_reloading: bool = false
var _lowered_left_s: float = 0.0
## How far the gun is on its way into each place, from 0 to 1.
var _away: float = 1.0
var _reloading: float = 0.0
var _lowered: float = 0.0
var _aside: float = 0.0
var _kick: float = 0.0
## What all of them make together in this frame: metres, and degrees.
var _place: Vector3 = Vector3.ZERO
var _turn: Vector3 = Vector3.ZERO
var _steps: float = 0.0
var _bob: float = 0.0
var _turned_lag: Vector2 = Vector2.ZERO
var _look_before: Vector2 = Vector2.ZERO
var _swing: Array[Array] = []
var _swing_s: float = 0.0
var _swing_takes_s: float = 1.0

@onready var _gun: Node3D = $Gun
@onready var _harpoon: Node3D = $Gun/Harpoon
@onready var _muzzle: Marker3D = $Gun/Muzzle
@onready var _drops: CPUParticles3D = $Gun/Drops
@onready var _wrench: Node3D = $Wrench
@onready var _rest: Transform3D = _gun.transform


func _ready() -> void:
	_gun.visible = false
	_wrench.visible = false


## After a frame that took very long the engine can give any time here, even one below zero.
func _process(delta: float) -> void:
	var passed_s: float = clampf(delta, 0.0, LONGEST_FRAME_S)
	_move_wrench(passed_s)
	_move_gun(passed_s)


## Whose hands these are.
func follow(player: Player) -> void:
	_player = player


## Where the gun seems to end, for a harpoon of the real size.
func get_muzzle() -> Vector3:
	return (get_parent() as Node3D).global_transform * (global_transform.affine_inverse() * _muzzle.global_position)


func set_gun_out(is_out: bool) -> void:
	_is_out = is_out
	_lowered_left_s = 0.0


func set_reloading(is_reloading: bool) -> void:
	_is_reloading = is_reloading


func set_loaded(is_loaded: bool) -> void:
	_harpoon.visible = is_loaded


func set_dripping(drips: bool) -> void:
	_drops.emitting = drips


func kick() -> void:
	_kick = 1.0


## She does not want to shoot here.
func lower_for_a_moment() -> void:
	_lowered_left_s = lowered_s


func swing(takes_s: float, is_held_back: bool) -> void:
	_swing = HELD_BACK if is_held_back else SWING
	_swing_takes_s = takes_s
	_swing_s = 0.0


func end_swing() -> void:
	_swing = []


func _move_wrench(delta: float) -> void:
	_wrench.visible = not _swing.is_empty()
	if not _wrench.visible:
		return
	_swing_s += delta
	var share: float = clampf(_swing_s / _swing_takes_s, 0.0, 1.0)
	for index: int in range(1, _swing.size()):
		var to: Array = _swing[index]
		if share > (to[0] as float):
			continue
		var from: Array = _swing[index - 1]
		var way: float = smoothstep(from[0] as float, to[0] as float, share)
		_wrench.position = (from[1] as Vector3).lerp(to[1] as Vector3, way)
		_wrench.rotation_degrees = (from[2] as Vector3).lerp(to[2] as Vector3, way)
		return


func _move_gun(delta: float) -> void:
	_lowered_left_s -= delta
	var step: float = delta / move_s
	_away = move_toward(_away, 0.0 if _is_out else 1.0, step)
	_reloading = move_toward(_reloading, 1.0 if _is_reloading else 0.0, step)
	_lowered = move_toward(_lowered, 1.0 if _lowered_left_s > 0.0 else 0.0, step)
	_aside = move_toward(_aside, 0.0 if _swing.is_empty() else 1.0, step * 2.0)
	_kick *= exp(-delta / kick_s)
	_gun.visible = _is_out or _away < 1.0
	_follow_turns(delta)
	if not _gun.visible:
		return
	_place = _bob_with_steps(delta) + Vector3(_turned_lag.x, _turned_lag.y, 0.0)
	_turn = Vector3.ZERO
	_add(AWAY, _away)
	_add(RELOADING, _reloading)
	_add(LOWERED, _lowered)
	_add(ASIDE, _aside)
	_add(KICK, _kick)
	_gun.transform = Transform3D(_rest.basis * Basis.from_euler(_turn * (PI / 180.0)), _rest.origin + _place)
	# Drops fall in the space of the gun, so that they do not fly into her eyes as she walks.
	_drops.gravity = _drops.global_basis.orthonormalized().inverse() * Vector3.DOWN * drop_gravity_m_s2


## Moves and turns the gun by a part of the way into one of its places.
func _add(to: Array[Vector3], part: float) -> void:
	var weight: float = smoothstep(0.0, 1.0, part)
	_place += to[0] * weight
	_turn += to[1] * weight


func _bob_with_steps(delta: float) -> Vector3:
	var speed: float = Vector2(_player.velocity.x, _player.velocity.z).length()
	var walks: bool = _player.is_on_ground() and speed > 0.2 and Settings.head_bob
	_steps = fposmod(_steps + speed * delta / Player.BALANCE.step_length_m * PI, TAU)
	_bob = move_toward(_bob, minf(speed / Player.BALANCE.walk_speed_m_s, 1.5) if walks else 0.0, delta * 5.0)
	return Vector3(sin(_steps), -absf(cos(_steps)), 0.0) * bob_m * _bob


## The gun comes a little later than her look.
func _follow_turns(delta: float) -> void:
	var look: Vector2 = Vector2(_player.global_rotation.y, (get_parent() as Node3D).global_rotation.x)
	var turned: Vector2 = Vector2(wrapf(look.x - _look_before.x, -PI, PI), look.y - _look_before.y)
	_look_before = look
	_turned_lag += Vector2(turned.x, -turned.y) * turn_lag
	_turned_lag = (_turned_lag * exp(-delta / turn_lag_s)).limit_length(most_turn_lag_m)
