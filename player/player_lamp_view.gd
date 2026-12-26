class_name PlayerLampView
extends Node3D
## The lamp as she sees it in her left hand, and her right hand on its crank. PlayerLamp says how
## strongly it shines and whether she turns the crank; this node only shows it. The light itself is
## not here: it stays where it is, whatever the hand does.
##
## Like the weapons it is drawn smaller around her eyes: see WeaponView.

## Added to the place at rest: metres, and degrees around x, y and z.
const AWAY: Array[Vector3] = [Vector3(-0.10, -0.52, 0.10), Vector3(-36.0, 8.0, 12.0)]
## Nearer to the middle and turned, so that the right hand reaches the crank.
const CRANKING: Array[Vector3] = [Vector3(0.150, 0.010, 0.030), Vector3(8.0, 16.0, 3.0)]
## Where the right hand comes from, in the space of the lamp.
const BESIDE: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0.34, -0.42, 0.10))
## The lamp on her belt, seen from her eyes. Its light still falls on what she holds.
const ON_BELT: Vector3 = Vector3(-0.18, -0.42, -0.30)
const LONGEST_FRAME_S: float = 0.1
const MATERIALS: Array[ShaderMaterial] = [
	preload("res://materials/hands_thing.tres"), preload("res://materials/hands_skin.tres"),
	preload("res://materials/hands_lamp_halo.tres"),
]

## How long the lamp takes into her hand and out of it, and the other hand to the crank.
@export var move_s: float = 0.26
## The same to her belt, when she needs the hand for the gun.
@export var belt_s: float = 0.13
## Turns of the crank in a second, as in its sound.
@export var turns_per_s: float = 2.0
## She pushes the crank down faster than she pulls it up. This part of the speed changes.
@export_range(0.0, 1.0) var uneven: float = 0.16
## The crank shakes the lamp by so much.
@export var shakes_m: float = 0.0035
## How the lamp moves with her steps, her breath and her turns. It hangs a little behind the gun.
@export var bob_m: float = 0.011
@export var breath_m: float = 0.0026
@export var breath_s: float = 4.6
@export var turn_lag: float = 0.16
@export var most_turn_lag_m: float = 0.05
@export var turn_lag_s: float = 0.14
@export var lag_deg_per_m: float = 110.0

var _player: Player
var _source: PlayerLamp
var _weapons: PlayerWeapons
var _map: PlayerMap
var _held: float = 0.0
var _cranking: float = 0.0
var _speed: float = 0.0
var _angle: float = 0.0
var _steps: float = 0.0
var _bob: float = 0.0
var _breath: float = 1.3
var _lag: Vector2 = Vector2.ZERO
var _look_before: Vector2 = Vector2.ZERO

@onready var _lamp: Node3D = $Lamp
@onready var _crank: Node3D = $Lamp/Crank
@onready var _knob: Marker3D = $Lamp/Crank/Knob
@onready var _glass: Marker3D = $Lamp/Glass
@onready var _left_hand: PlayerHand = $Lamp/LeftHand
@onready var _right_hand: PlayerHand = $Lamp/RightHand
@onready var _halo: Node3D = $Lamp/Glass/Halo
@onready var _rest: Transform3D = _lamp.transform


func _ready() -> void:
	_lamp.visible = false


func _process(delta: float) -> void:
	var passed_s: float = clampf(delta, 0.0, LONGEST_FRAME_S)
	# Before the other hand comes with a harpoon it has to be gone.
	var takes_s: float = belt_s if _weapons.needs_both_hands() else move_s
	_held = move_toward(_held, 1.0 if is_held() else 0.0, passed_s / takes_s)
	_lamp.visible = _held > 0.0
	_follow_turns(passed_s)
	if _lamp.visible:
		_move(passed_s)
		_turn_crank(passed_s)
	_shine()


## Whose hands these are, and of which lamp.
func follow(player: Player, lamp: PlayerLamp) -> void:
	_player = player
	_source = lamp
	_weapons = player.get_node("Camera/Weapons")
	_map = player.get_node("Map")


## Whether the lamp is in her hand or on the way into it. While she climbs, swims, loads the gun or
## holds the map it hangs on her belt.
func is_held() -> bool:
	return (
		(_source.is_switched_on() or _source.is_cranking()) and _player.get_motion() == Player.Motion.WALK
		and not _player.is_stepping_over_edge() and not _weapons.needs_both_hands() and not _map.is_unfolded()
	)


func _move(delta: float) -> void:
	_cranking = move_toward(_cranking, 1.0 if _source.is_cranking() else 0.0, delta / move_s)
	var place: Vector3 = _bob_with_steps(delta) + Vector3(_lag.x, _lag.y, 0.0)
	var turn: Vector3 = Vector3(_lag.y, -_lag.x, _lag.x) * lag_deg_per_m
	if Settings.head_bob:
		_breath = fposmod(_breath + delta / breath_s * TAU, TAU * 5.0)
		place += Vector3(sin(_breath * 0.6) * 0.5, sin(_breath), 0.0) * breath_m
		turn += Vector3(sin(_breath - 0.6), sin(_breath * 0.4), sin(_breath * 0.6)) * 0.6
	var away: float = 1.0 - smoothstep(0.0, 1.0, _held)
	var cranked: float = smoothstep(0.0, 1.0, _cranking)
	place += AWAY[0] * away + CRANKING[0] * cranked
	turn += AWAY[1] * away + CRANKING[1] * cranked
	# Her hand pushes against the lamp once in every turn.
	place += Vector3(0.0, cos(_angle), sin(_angle)) * shakes_m * cranked * minf(_speed / turns_per_s, 1.0)
	_lamp.transform = Transform3D(_rest.basis * Basis.from_euler(turn * (PI / 180.0)), _rest.origin + place)
	_left_hand.hold(&"lamp")


func _bob_with_steps(delta: float) -> Vector3:
	var speed: float = Vector2(_player.velocity.x, _player.velocity.z).length()
	var walks: bool = _player.is_on_ground() and speed > 0.2 and Settings.head_bob
	_steps = fposmod(_steps + speed * delta / Player.BALANCE.step_length_m * PI, TAU)
	_bob = move_toward(_bob, minf(speed / Player.BALANCE.walk_speed_m_s, 1.5) if walks else 0.0, delta * 5.0)
	return Vector3(sin(_steps - 0.5), -absf(cos(_steps - 0.5)), 0.0) * bob_m * _bob


func _follow_turns(delta: float) -> void:
	var look: Vector2 = Vector2(_player.global_rotation.y, (get_parent() as Node3D).global_rotation.x)
	var turned: Vector2 = Vector2(wrapf(look.x - _look_before.x, -PI, PI), look.y - _look_before.y)
	_look_before = look
	_lag = ((_lag + Vector2(turned.x, -turned.y) * turn_lag) * exp(-delta / turn_lag_s)).limit_length(most_turn_lag_m)


func _turn_crank(delta: float) -> void:
	# The crank turns as soon as her hand is there, and runs on for a moment.
	var wanted: float = turns_per_s if _source.is_cranking() and _cranking > 0.7 else 0.0
	_speed = move_toward(_speed, wanted, delta * turns_per_s * 8.0)
	_angle = fposmod(_angle + _speed * (1.0 + uneven * sin(_angle)) * TAU * delta, TAU)
	# Over the top and away from her.
	_crank.rotation.x = -_angle
	_right_hand.visible = _cranking > 0.0
	if _right_hand.visible:
		var at: Transform3D = Transform3D(Basis.IDENTITY, _crank.transform * _knob.position)
		_right_hand.change(&"free", BESIDE, &"crank", at, smoothstep(0.0, 1.0, minf(_cranking * 1.4, 1.0)))


## Everything that she holds is lit by the lamp too: see shaders/hands_common.gdshaderinc.
func _shine() -> void:
	var brightness: float = _source.get_brightness()
	var seen_from_eyes: Vector3 = ON_BELT
	if _lamp.visible:
		seen_from_eyes = ON_BELT.lerp(_lamp.transform * _glass.position, _held)
	_halo.visible = brightness > 0.0
	for material: ShaderMaterial in MATERIALS:
		material.set_shader_parameter(&"own_lamp", brightness)
		material.set_shader_parameter(&"own_lamp_place", seen_from_eyes)
