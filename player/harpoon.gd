class_name Harpoon
extends Node3D
## A harpoon that has left the gun. It flies straight. In every physics tick a ray looks along
## the whole way of the tick, so it passes through nothing. It vanishes in a body and stays in a
## wall, also in one that moves, until the gun needs it for another shot.
##
## The origin is the tip, and the shaft is behind it along +z.

## For tests: what is heard now, by its name in Sounds.
signal sounded(sound: StringName)

const BALANCE: Balance = preload("res://data/balance.tres")
## From the tip to the end of the model.
const LENGTH_M: float = 0.66

## How deep the tip goes into a wall. It goes deeper if the end would be nearer to her eyes
## than the second number.
@export var into_wall_m: float = 0.06
@export var free_before_eyes_m: float = 0.25
## How far the end of a harpoon in a wall hangs down. Without it she would look along the shaft
## and see nothing but a dot.
@export var hangs_down_deg: float = 9.0
## It flies along the middle of the view but is seen to come from the gun. After this way
## both are the same.
@export var joins_aim_after_m: float = 6.0

var _is_flying: bool = false
var _from: Vector3
var _place: Vector3
var _direction: Vector3
var _speed_m_s: float = 0.0
var _way_m: float = 0.0
## The muzzle beside the line of the flight.
var _aside: Vector3
## What it sticks in, and where in it.
var _holder: Node3D
var _holder_frame: Transform3D
var _in_holder: Transform3D

@onready var _sound: AudioStreamPlayer3D = $Sound


func _ready() -> void:
	top_level = true
	visible = false
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	if _is_flying:
		_fly(delta)
	elif is_instance_valid(_holder) and _holder.is_inside_tree():
		if _holder.global_transform != _holder_frame:
			_holder_frame = _holder.global_transform
			global_transform = _holder_frame * _in_holder
	else:
		_vanish()


## Begins the flight at the eyes, along the view. "muzzle" is where the gun seems to be.
func launch(eyes: Vector3, direction: Vector3, muzzle: Vector3) -> void:
	_from = eyes
	_place = eyes
	_direction = direction
	_speed_m_s = BALANCE.harpoon_speed_m_s
	_way_m = 0.0
	_aside = (muzzle - eyes).slide(direction)
	_holder = null
	_is_flying = true
	var up: Vector3 = Vector3.UP if absf(direction.y) < 0.99 else Vector3.RIGHT
	global_transform = Transform3D(Basis.looking_at(direction, up), muzzle)
	visible = true
	set_physics_process(true)


func is_stuck() -> bool:
	return _holder != null


func _fly(delta: float) -> void:
	if _place.y < WaterSystem.get_height():
		_speed_m_s *= exp(-BALANCE.harpoon_water_drag * delta)
	var way: float = minf(_speed_m_s * delta, BALANCE.harpoon_range_m - _way_m)
	var end: Vector3 = _place + _direction * way
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var wall: Dictionary = WeaponProbe.find_wall(space, _place, end)
	if not wall.is_empty():
		end = wall["position"]
	var target: Target = WeaponProbe.find_on_way(space, _place, end)
	if target != null:
		global_position = end
		_vanish()
		target.hit(_from)
		_play(&"harpoon_body")
	elif not wall.is_empty():
		_stick_in(wall["collider"] as Node3D, end)
		_play(&"harpoon_wall")
	else:
		_place = end
		_way_m += way
		global_position = end + _aside * maxf(1.0 - _way_m / joins_aim_after_m, 0.0)
		if _way_m >= BALANCE.harpoon_range_m or _speed_m_s < BALANCE.harpoon_stops_at_m_s:
			_vanish()


func _stick_in(holder: Node3D, place: Vector3) -> void:
	_is_flying = false
	var too_near: float = LENGTH_M + free_before_eyes_m - _from.distance_to(place)
	global_position = place + _direction * clampf(too_near, into_wall_m, LENGTH_M - into_wall_m)
	rotate_object_local(Vector3.RIGHT, deg_to_rad(hangs_down_deg))
	_holder = holder
	_holder_frame = holder.global_transform
	_in_holder = _holder_frame.affine_inverse() * global_transform


func _vanish() -> void:
	_is_flying = false
	_holder = null
	visible = false
	set_physics_process(false)


func _play(sound: StringName) -> void:
	Sounds.play_at(_sound, sound)
	sounded.emit(sound)
