class_name WeaponView
extends Node3D
## The gun and the wrench as she sees them, with the hands that hold them. PlayerWeapons says what
## happens, and this node only shows it: it moves the models and decides nothing.
##
## The models are drawn in their real size, and this node makes them smaller around her eyes.
## In the picture that changes nothing, but everything is so near to the eyes then that the
## models do not reach into a wall that she stands at.
##
## Her right hand holds the gun. The left one lies on the pump and loads, unless it holds the lamp:
## see PlayerLampView. While it loads, the lamp hangs on her belt.

## Places of the gun, added to its place at rest: metres, and degrees around x, y and z.
const AWAY: Array[Vector3] = [Vector3(0.05, -0.62, 0.12), Vector3(-50.0, 0.0, -10.0)]
const LOWERED: Array[Vector3] = [Vector3(0.02, -0.11, 0.0), Vector3(-24.0, 6.0, 0.0)]
## Out of the way of the wrench during a blow, and of the crank of the lamp.
const ASIDE: Array[Vector3] = [Vector3(0.14, -0.56, 0.10), Vector3(-34.0, -10.0, 0.0)]
const KICK: Array[Vector3] = [Vector3(0.0, 0.022, 0.12), Vector3(7.5, 0.6, -2.5)]
## The trigger falls, and wet air splutters out of the valve.
const JERK: Array[Vector3] = [Vector3(0.002, -0.006, 0.012), Vector3(-1.6, 0.5, 1.8)]

## The way of the wrench: seconds as in the sound, place, degrees. It is fastest at 0.21 and lands at
## the moment that Balance.wrench_windup_s says.
const SWING: Array[Array] = [
	[0.0, Vector3(0.46, -0.72, -0.40), Vector3(30.0, -10.0, -20.0)],
	[0.10, Vector3(0.36, -0.30, -0.42), Vector3(42.0, -14.0, -26.0)],
	[0.145, Vector3(0.33, -0.26, -0.43), Vector3(40.0, -12.0, -22.0)],
	[0.27, Vector3(0.12, -0.23, -0.58), Vector3(-52.0, 8.0, 24.0)],
	[0.36, Vector3(0.00, -0.34, -0.56), Vector3(-66.0, 16.0, 40.0)],
	[0.46, Vector3(0.02, -0.40, -0.54), Vector3(-64.0, 14.0, 38.0)],
	[0.80, Vector3(0.34, -0.95, -0.36), Vector3(-30.0, 0.0, 6.0)],
]
## She takes the wrench out but does not raise it.
const HELD_BACK: Array[Array] = [
	[0.0, Vector3(0.40, -0.90, -0.45), Vector3(-10.0, 0.0, -20.0)],
	[0.26, Vector3(0.28, -0.40, -0.50), Vector3(-34.0, 4.0, -12.0)],
	[0.50, Vector3(0.28, -0.42, -0.50), Vector3(-40.0, 4.0, -12.0)],
	[0.80, Vector3(0.40, -0.95, -0.45), Vector3(-50.0, 0.0, -20.0)],
]

## The moments of the sound "gun_reload", in seconds: see tools/sounds/README.md.
const HARPOON_SLIDES: Vector2 = Vector2(0.17, 0.52)
const PUMP_STROKES: Array[Vector2] = [Vector2(0.71, 0.98), Vector2(1.09, 1.36)]
const VALVE_CLOSES_S: float = 1.55
## How far the handle of the pump goes, and how long it takes to go back.
const PUMP_WAY_M: float = 0.092
const PUMP_BACK_S: float = 0.09
## Where the gun is while she loads: first upright, with its mouth as near as her arm needs it, then on its
## side, so that she sees the pump and the manometer.
const LOADING: Array[Array] = [
	[0.0, Vector3.ZERO, Vector3.ZERO],
	[0.14, Vector3(-0.173, -0.535, 0.234), Vector3(62.0, 10.0, 0.0)],
	[0.53, Vector3(-0.173, -0.550, 0.234), Vector3(62.0, 10.0, 0.0)],
	[0.69, Vector3(-0.08, -0.035, 0.03), Vector3(11.0, 11.0, 17.0)],
	[1.57, Vector3(-0.08, -0.035, 0.03), Vector3(11.0, 11.0, 17.0)],
	[1.87, Vector3.ZERO, Vector3.ZERO],
]
## The tip of the new harpoon in the space of the gun. It comes from the quiver on her belt.
const NEW_HARPOON: Array[Array] = [
	[0.03, Vector3(-0.46, -0.32, -0.01), Vector3(50.0, 10.0, 0.0)],
	[0.08, Vector3(-0.22, 0.17, -0.65), Vector3(20.0, 12.0, 0.0)],
	[0.11, Vector3(-0.06, 0.075, -1.07), Vector3(8.0, 5.0, 0.0)],
	[0.14, Vector3(0.0, 0.05, -1.245), Vector3.ZERO],
	[0.17, Vector3(0.0, 0.05, -1.245), Vector3.ZERO],
	[0.52, Vector3(0.0, 0.05, -0.78), Vector3.ZERO],
]
## Where her left hand is while it holds nothing that is seen, in the space of the gun.
const BELT: Transform3D = Transform3D(Basis.IDENTITY, Vector3(-0.42, -0.80, -0.15))
## What the left hand holds from which moment on. In between it is on its way.
const LEFT_HAND: Array[Array] = [
	[0.03, 0.48, &"harpoon"],
	[0.67, 1.41, &"pump"],
	[1.49, 1.61, &"valve"],
	[1.82, INF, &"pump"],
]

## The needle of the manometer, in degrees from straight up: without air and with all of it.
const NEEDLE_EMPTY_DEG: float = 128.0
const NEEDLE_FULL_DEG: float = -76.0
## The pressure that is left after a shot and that each stroke of the pump gives.
const PRESSURE_LEFT: float = 0.10
const PRESSURE_OF_STROKES: Array[float] = [0.55, 1.0]
const VALVE_OPEN_DEG: float = 82.0
const TRIGGER_DEG: float = 17.0

const LONGEST_FRAME_S: float = 0.1
const MATERIALS: Array[ShaderMaterial] = [
	preload("res://materials/hands_thing.tres"), preload("res://materials/hands_skin.tres"),
]

## How long a movement into one of the places takes.
@export var move_s: float = 0.22
## How long the gun stays low when she does not want to shoot.
@export var lowered_s: float = 0.45
## A kick falls to about a third in this time.
@export var kick_s: float = 0.09
@export var trigger_s: float = 0.14
## After a shot the gun stays up for so long, also if she turns the crank meanwhile.
@export var stays_up_s: float = 0.7
## How far the gun moves with her steps. Like the head bob it can be switched off.
@export var bob_m: float = 0.008
## Her breath moves the gun this far and turns it this much. It goes with the head bob.
@export var breath_m: float = 0.0022
@export var breath_deg: float = 0.45
@export var breath_s: float = 4.2
## How much the gun lags behind when she turns.
@export var turn_lag: float = 0.12
@export var most_turn_lag_m: float = 0.04
@export var turn_lag_s: float = 0.1
## So many degrees it turns behind her look for a metre of that.
@export var lag_deg_per_m: float = 70.0
@export var drop_gravity_m_s2: float = 6.0
## A wet gun is dry again after this at a stove or under a rag.
@export var dries_s: float = 2.0
@export var steams_s: float = 1.1

var _player: Player
var _lamp: PlayerLamp
var _is_out: bool = false
var _is_loaded: bool = false
## The time since she began to load, or below zero.
var _reload_s: float = -1.0
## Where the loading has put the gun, also while it comes back from there.
var _loading: Array[Vector3] = [Vector3.ZERO, Vector3.ZERO]
var _lowered_left_s: float = 0.0
var _stays_up_left_s: float = 0.0
## How far the gun is on its way into each place, from 0 to 1.
var _away: float = 1.0
var _reloading: float = 0.0
var _lowered: float = 0.0
var _aside: float = 0.0
var _kick: float = 0.0
var _jerk: float = 0.0
var _trigger: float = 0.0
## What all of them make together in this frame: metres, and degrees.
var _place: Vector3 = Vector3.ZERO
var _turn: Vector3 = Vector3.ZERO
var _steps: float = 0.0
var _bob: float = 0.0
var _breath: float = 0.0
var _turned_lag: Vector2 = Vector2.ZERO
var _look_before: Vector2 = Vector2.ZERO
var _swing: Array[Array] = []
var _swing_s: float = 0.0
var _swing_speed: float = 1.0
var _shock: float = 0.0
## The left hand on the pump, from 0 to 1, while she does not load.
var _support: float = 0.0
var _pressure: float = 1.0
var _shown_pressure: float = 1.0
var _valve: float = 0.0
var _is_wet: bool = false
var _wet: float = 0.0
var _steams_left_s: float = 0.0

@onready var _gun: Node3D = $Gun
@onready var _harpoon: Node3D = $Gun/Harpoon
@onready var _new_harpoon: Node3D = $Gun/NewHarpoon
@onready var _spares: Array[Node] = $Gun/Spares.get_children()
@onready var _pump: Node3D = $Gun/Pump
@onready var _tap: Node3D = $Gun/Valve
@onready var _trigger_part: Node3D = $Gun/Trigger
@onready var _needle: Node3D = $Gun/Dial/Needle
@onready var _muzzle: Marker3D = $Gun/Muzzle
@onready var _drops: CPUParticles3D = $Gun/Drops
@onready var _steam: CPUParticles3D = $Gun/Steam
@onready var _right_hand: PlayerHand = $Gun/RightHand
@onready var _left_hand: PlayerHand = $Gun/LeftHand
@onready var _wrench: Node3D = $Wrench
@onready var _wrench_hand: PlayerHand = $Wrench/Hand
@onready var _rest: Transform3D = _gun.transform
@onready var _pump_rest: Vector3 = _pump.position


func _ready() -> void:
	_gun.visible = false
	_new_harpoon.visible = false
	_wrench.visible = false
	_right_hand.hold(&"gun")


## After a frame that took very long the engine can give any time here, even one below zero.
func _process(delta: float) -> void:
	var passed_s: float = clampf(delta, 0.0, LONGEST_FRAME_S)
	_move_wrench(passed_s)
	_dry(passed_s)
	_move_gun(passed_s)
	if _gun.visible:
		_work_parts(passed_s)
		_move_left_hand(passed_s)


## Whose hands these are.
func follow(player: Player) -> void:
	_player = player
	_lamp = player.get_node("Camera/Lamp")


## Where the gun seems to end, for a harpoon of the real size.
func get_muzzle() -> Vector3:
	return (get_parent() as Node3D).global_transform * (global_transform.affine_inverse() * _muzzle.global_position)


## Whether her left hand is busy with the gun and cannot hold the lamp.
func needs_left_hand() -> bool:
	return _is_out and _reload_s >= 0.0 and _reload_s < LEFT_HAND[2][1]


func set_gun_out(is_out: bool) -> void:
	_is_out = is_out
	_lowered_left_s = 0.0


func set_reloading(is_reloading: bool) -> void:
	_reload_s = 0.0 if is_reloading else -1.0


## A gun that is loaded without her hands, as at the beginning, is ready at once.
func set_loaded(is_loaded: bool) -> void:
	_is_loaded = is_loaded
	_harpoon.visible = is_loaded
	_pressure = 1.0 if is_loaded else PRESSURE_LEFT


## The harpoons beside the one in the barrel. As many are seen on the gun as there are clips.
func set_spares(count: int) -> void:
	for index: int in _spares.size():
		_spares[index].visible = index < count


func set_dripping(drips: bool) -> void:
	_drops.emitting = drips


## Water stands on the gun and her hands, or it dries.
func set_wet(is_wet: bool) -> void:
	if _is_wet and not is_wet:
		_steams_left_s = steams_s
	_is_wet = is_wet
	if is_wet:
		_wet = 1.0


func kick() -> void:
	_kick = 1.0
	_trigger = 1.0
	_stays_up_left_s = stays_up_s


## The trigger falls, and nothing leaves the gun.
func misfire() -> void:
	_jerk = 1.0
	_trigger = 1.0
	_stays_up_left_s = stays_up_s


## The same with an empty gun, but there is no air in it that could move it.
func click() -> void:
	_trigger = 1.0
	_stays_up_left_s = stays_up_s


## She does not want to shoot here.
func lower_for_a_moment() -> void:
	_lowered_left_s = lowered_s


func swing(takes_s: float, is_held_back: bool) -> void:
	_swing = HELD_BACK if is_held_back else SWING
	_swing_speed = (_swing[-1][0] as float) / takes_s
	_swing_s = 0.0
	_shock = 0.0


## The wrench has met something hard or soft.
func land(is_hard: bool) -> void:
	_shock = 1.0 if is_hard else 0.45


func end_swing() -> void:
	_swing = []


# The wrench


func _move_wrench(delta: float) -> void:
	_wrench.visible = not _swing.is_empty()
	if not _wrench.visible:
		return
	_swing_s += delta * _swing_speed
	_shock *= exp(-delta / 0.07)
	var way: Array[Vector3] = ViewPath.at(_swing, _swing_s)
	# It springs back from what it has met.
	_wrench.position = way[0] + Vector3(0.02, 0.05, 0.05) * _shock
	_wrench.rotation_degrees = way[1] + Vector3(24.0, 0.0, -9.0) * _shock
	_wrench_hand.hold(&"wrench")


# The gun as a whole


func _move_gun(delta: float) -> void:
	_lowered_left_s -= delta
	_stays_up_left_s -= delta
	if _reload_s >= 0.0:
		_reload_s += delta
	var step: float = delta / move_s
	var is_aside: bool = not _swing.is_empty() or (_lamp.is_cranking() and _stays_up_left_s <= 0.0 and _reload_s < 0.0)
	_away = move_toward(_away, 0.0 if _is_out else 1.0, step)
	# The path of the loading begins and ends at rest, so this only counts when she breaks off.
	_reloading = move_toward(_reloading, 1.0, step * 4.0) if _reload_s >= 0.0 else move_toward(_reloading, 0.0, step)
	_lowered = move_toward(_lowered, 1.0 if _lowered_left_s > 0.0 else 0.0, step)
	_aside = move_toward(_aside, 1.0 if is_aside else 0.0, step * 2.0)
	_kick *= exp(-delta / kick_s)
	_jerk *= exp(-delta / kick_s)
	_gun.visible = (_is_out or _away < 1.0) and _aside < 1.0
	_follow_turns(delta)
	if not _gun.visible:
		return
	_place = _bob_with_steps(delta) + Vector3(_turned_lag.x, _turned_lag.y, 0.0)
	_turn = Vector3(_turned_lag.y, -_turned_lag.x, _turned_lag.x) * lag_deg_per_m
	_breathe(delta)
	_add(AWAY, _away)
	_add(LOWERED, _lowered)
	_add(ASIDE, _aside)
	# A shot throws the gun at once and lets it sink slowly.
	_place += KICK[0] * _kick + JERK[0] * _jerk
	_turn += KICK[1] * _kick + JERK[1] * _jerk
	if _reload_s >= 0.0:
		_loading = ViewPath.at(LOADING, _reload_s)
	_add(_loading, _reloading)
	_gun.transform = Transform3D(_rest.basis * Basis.from_euler(_turn * (PI / 180.0)), _rest.origin + _place)
	# Drops fall in the space of the gun, so that they do not fly into her eyes as she walks.
	var down: Vector3 = _drops.global_basis.orthonormalized().inverse() * Vector3.DOWN
	_drops.gravity = down * drop_gravity_m_s2
	_steam.gravity = down * -0.5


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


func _breathe(delta: float) -> void:
	if not Settings.head_bob:
		return
	_breath = fposmod(_breath + delta / breath_s * TAU, TAU * 5.0)
	_place += Vector3(sin(_breath * 0.6) * 0.5, sin(_breath), 0.0) * breath_m
	_turn += Vector3(sin(_breath - 0.7), sin(_breath * 0.4) * 0.8, sin(_breath * 0.6 + 1.0) * 0.6) * breath_deg


## The gun comes a little later than her look.
func _follow_turns(delta: float) -> void:
	var look: Vector2 = Vector2(_player.global_rotation.y, (get_parent() as Node3D).global_rotation.x)
	var turned: Vector2 = Vector2(wrapf(look.x - _look_before.x, -PI, PI), look.y - _look_before.y)
	_look_before = look
	_turned_lag += Vector2(turned.x, -turned.y) * turn_lag
	_turned_lag = (_turned_lag * exp(-delta / turn_lag_s)).limit_length(most_turn_lag_m)


# Its parts


func _work_parts(delta: float) -> void:
	_trigger = move_toward(_trigger, 0.0, delta / trigger_s)
	var pulled: float = smoothstep(0.0, 0.5, _trigger)
	_trigger_part.rotation_degrees.x = -TRIGGER_DEG * pulled
	_right_hand.change(&"gun", Transform3D.IDENTITY, &"gun_pulled", Transform3D.IDENTITY, pulled)
	_pump.position = _pump_rest + Vector3.BACK * _pump_way()
	_new_harpoon.visible = _reload_s > (NEW_HARPOON[0][0] as float) and not _is_loaded
	if _new_harpoon.visible:
		_new_harpoon.transform = ViewPath.transform_at(NEW_HARPOON, _reload_s)
	if _reload_s >= 0.0:
		_pressure = _pressure_at(_reload_s)
	# The shot throws the tap open, and she closes it at the end.
	var is_open: bool = not _is_loaded and (_reload_s < VALVE_CLOSES_S)
	_valve = move_toward(_valve, 1.0 if is_open else 0.0, delta / 0.07)
	_tap.rotation_degrees.x = -VALVE_OPEN_DEG * _valve
	# The needle is a little late, and it trembles.
	_shown_pressure = lerpf(_shown_pressure, _pressure, 1.0 - exp(-delta / 0.07))
	var trembles: float = (_kick * 0.10 + _jerk * 0.06) * sin(_kick * 40.0 + _jerk * 33.0) + sin(_breath * 13.0) * 0.004
	_needle.rotation_degrees.z = lerpf(NEEDLE_EMPTY_DEG, NEEDLE_FULL_DEG, _shown_pressure + trembles)


## How far the handle of the pump is pulled at this moment.
func _pump_way() -> float:
	for stroke: Vector2 in PUMP_STROKES:
		if _reload_s >= stroke.x and _reload_s < stroke.y + PUMP_BACK_S:
			var pull: float = smoothstep(stroke.x, stroke.y, _reload_s)
			return PUMP_WAY_M * (pull - smoothstep(stroke.y, stroke.y + PUMP_BACK_S, _reload_s))
	return 0.0


func _pressure_at(time: float) -> float:
	var pressure: float = PRESSURE_LEFT
	for index: int in PUMP_STROKES.size():
		var stroke: Vector2 = PUMP_STROKES[index]
		pressure = lerpf(pressure, PRESSURE_OF_STROKES[index], smoothstep(lerpf(stroke.x, stroke.y, 0.25), stroke.y, time))
	return pressure


func _dry(delta: float) -> void:
	_steams_left_s -= delta
	_steam.emitting = _steams_left_s > 0.0
	if not _is_wet:
		_wet = move_toward(_wet, 0.0, delta / dries_s)
	for material: ShaderMaterial in MATERIALS:
		material.set_shader_parameter(&"wet", _wet)


# Her left hand


func _move_left_hand(delta: float) -> void:
	if _reload_s < 0.0 or _reload_s > (LEFT_HAND[2][1] as float):
		var is_free: bool = not _lamp.is_in_hand() and _aside <= 0.0
		_support = move_toward(_support, 1.0 if is_free else 0.0, delta / move_s)
	if _reload_s < 0.0:
		_left_hand.visible = _support > 0.0
		_left_hand.change(&"free", BELT, &"pump", _pump_space(), smoothstep(0.0, 1.0, _support))
		return
	_left_hand.visible = true
	var before: StringName = &"pump" if _support > 0.5 else &"free"
	var left_s: float = 0.0
	for index: int in LEFT_HAND.size():
		var grip: StringName = LEFT_HAND[index][2]
		if index == LEFT_HAND.size() - 1 and _lamp.is_in_hand():
			grip = &"free"
		var from_s: float = LEFT_HAND[index][0]
		if _reload_s < from_s:
			_left_hand.change(before, _space_of(before), grip, _space_of(grip), smoothstep(left_s, from_s, _reload_s))
			return
		if _reload_s <= (LEFT_HAND[index][1] as float):
			_left_hand.hold(grip, _space_of(grip))
			return
		before = grip
		left_s = LEFT_HAND[index][1]


## Where the thing is that a grip is for.
func _space_of(grip: StringName) -> Transform3D:
	match grip:
		&"harpoon":
			# At the end the hand slips ahead, or it would meet the mouth of the gun.
			var slip: float = smoothstep(lerpf(HARPOON_SLIDES.x, HARPOON_SLIDES.y, 0.5), HARPOON_SLIDES.y, _reload_s) * 0.03
			return ViewPath.transform_at(NEW_HARPOON, _reload_s) * Transform3D(Basis.IDENTITY, Vector3.FORWARD * slip)
		&"pump":
			return _pump_space()
		&"free":
			return BELT
	return Transform3D.IDENTITY


func _pump_space() -> Transform3D:
	return Transform3D(Basis.IDENTITY, _pump.position - _pump_rest)
