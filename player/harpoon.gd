class_name Harpoon
extends Node3D
## A harpoon that has left the gun. It flies straight. In every physics tick a ray looks along
## the whole way of the tick, so it passes through nothing. It vanishes in a body and stays in a
## wall, also in one that moves, until she pulls it out. One that water has stopped, or that has
## flown as far as it can, falls down and lies there until she picks it up.
##
## Where it strikes a wall or water it makes a noise. The shot was heard before that, so whoever
## hunts by the last noise goes to where the harpoon is and not to where she stands.
##
## The origin is the tip, and the shaft is behind it along +z.

## For tests: what is heard now, by its name in Sounds.
signal sounded(sound: StringName)

## FALLING is after the flight, on the way down.
enum Motion { NONE, FLYING, FALLING, STUCK }

const BALANCE: Balance = preload("res://data/balance.tres")
const NOISE: StringName = &"harpoon_strike"
## Whatever is of iron rings: see Block.SURFACES.
const IRON_GROUP: StringName = &"surface_metal"
## In "sounded" instead of the sound of the wall, when it has struck a lamp or a rope before it: that is
## no miss.
const AFTER_HIT: StringName = &"harpoon_after_hit"
## From the tip to the end of the model.
const LENGTH_M: float = 0.66
## Below this there is no level any more.
const LOST_BELOW_M: float = -30.0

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
## Half the thickness of the shaft, for one that lies on the ground.
@export var lies_above_m: float = 0.012
## Keys in texts/ for the Interactable.
@export var prompt_in_wall: String = "PROMPT_PULL_HARPOON"
@export var prompt_on_ground: String = "PROMPT_LIFT_HARPOON"

var _motion: Motion = Motion.NONE
var _from: Vector3
var _place: Vector3
var _direction: Vector3
var _speed_m_s: float = 0.0
var _way_m: float = 0.0
## The muzzle beside the line of the flight, and how far beside it the harpoon is seen now.
var _muzzle_aside: Vector3
var _aside: Vector3
## It has made its noise. There is one for each shot.
var _was_heard: bool = false
## It has struck a Shootable on this flight.
var _has_struck: bool = false
## What it sticks in, and where in it.
var _holder: Node3D
var _holder_frame: Transform3D
var _in_holder: Transform3D
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")

@onready var _sound: AudioStreamPlayer3D = $Sound
@onready var _interactable: Interactable = $Interactable


func _ready() -> void:
	top_level = true
	_interactable.used.connect(_on_used)
	vanish()


func _physics_process(delta: float) -> void:
	match _motion:
		Motion.FLYING:
			_fly(delta)
		Motion.FALLING:
			_fall(delta)
		Motion.STUCK:
			_follow_holder()


## Begins the flight at the eyes, along the view. "muzzle" is where the gun seems to be.
func launch(eyes: Vector3, direction: Vector3, muzzle: Vector3) -> void:
	vanish()
	_from = eyes
	_place = eyes
	_direction = direction
	_speed_m_s = BALANCE.harpoon_speed_m_s
	_way_m = 0.0
	_muzzle_aside = (muzzle - eyes).slide(direction)
	_aside = _muzzle_aside
	_was_heard = false
	_has_struck = false
	_motion = Motion.FLYING
	var up: Vector3 = Vector3.UP if absf(direction.y) < 0.99 else Vector3.RIGHT
	global_transform = Transform3D(Basis.looking_at(direction, up), muzzle)
	visible = true
	set_physics_process(true)


## Whether it is somewhere in the level: in the air, in a wall or on the ground.
func is_out() -> bool:
	return _motion != Motion.NONE


## Whether it is in a wall or on the ground, where she can take it.
func is_stuck() -> bool:
	return _motion == Motion.STUCK


func vanish() -> void:
	_motion = Motion.NONE
	_holder = null
	_interactable.enabled = false
	visible = false
	set_physics_process(false)


func _fly(delta: float) -> void:
	var was_above: bool = _place.y >= WaterSystem.get_height_at(_place)
	if not was_above:
		_speed_m_s *= exp(-BALANCE.harpoon_water_drag * delta)
	var way: float = minf(_speed_m_s * delta, BALANCE.harpoon_range_m - _way_m)
	var end: Vector3 = _place + _direction * way
	var space: PhysicsDirectSpaceState3D = get_world_3d().direct_space_state
	var wall: Dictionary = WeaponProbe.find_wall(space, _place, end)
	if not wall.is_empty():
		end = wall["position"]
	if was_above and end.y < WaterSystem.get_height_at(_place):
		_strike_water(end)
	for hit: Dictionary in WeaponProbe.find_shootables(space, _place, end):
		var thing: Shootable = hit["collider"]
		if not thing.lets_through:
			_place = hit["position"]
			_begin_to_fall()
			_has_struck = true
			thing.strike(_from)
			return
		_has_struck = true
		thing.strike(_from)
	var target: Target = WeaponProbe.find_on_way(space, _place, end)
	if target != null:
		global_position = end
		vanish()
		target.hit(_from)
		_play(&"harpoon_body")
	elif not wall.is_empty():
		_stick_in(wall["collider"] as Node3D, end)
	else:
		_place = end
		_way_m += way
		_aside = _muzzle_aside * maxf(1.0 - _way_m / joins_aim_after_m, 0.0)
		global_position = end + _aside
		if _way_m >= BALANCE.harpoon_range_m or _speed_m_s < BALANCE.harpoon_stops_at_m_s:
			_begin_to_fall()


func _strike_water(end: Vector3) -> void:
	var share: float = inverse_lerp(_place.y, end.y, WaterSystem.get_height_at(_place))
	global_position = _place.lerp(end, share)
	_play(&"harpoon_water")
	_make_noise(global_position, BALANCE.harpoon_strike_noise_radius_m)


func _stick_in(holder: Node3D, place: Vector3) -> void:
	var too_near: float = LENGTH_M + free_before_eyes_m - _from.distance_to(place)
	global_position = place + _direction * clampf(too_near, into_wall_m, LENGTH_M - into_wall_m)
	rotate_object_local(Vector3.RIGHT, deg_to_rad(hangs_down_deg))
	_stay_with(holder, prompt_in_wall)
	var is_iron: bool = holder.is_in_group(IRON_GROUP)
	_play(&"harpoon_iron" if is_iron else &"harpoon_wall")
	_make_noise(place, BALANCE.harpoon_iron_noise_radius_m if is_iron else BALANCE.harpoon_strike_noise_radius_m)


func _begin_to_fall() -> void:
	_motion = Motion.FALLING
	_speed_m_s = 0.0


## Straight down, and slowly in water. On its way it turns level.
func _fall(delta: float) -> void:
	_speed_m_s += _gravity * delta
	if _place.y < WaterSystem.get_height_at(_place):
		_speed_m_s *= exp(-BALANCE.harpoon_water_drag * delta)
	var end: Vector3 = _place + Vector3.DOWN * _speed_m_s * delta
	var ground: Dictionary = WeaponProbe.find_wall(get_world_3d().direct_space_state, _place, end)
	if not ground.is_empty():
		_lie_on(ground)
		return
	if _place.y >= WaterSystem.get_height_at(_place) and end.y < WaterSystem.get_height_at(_place):
		_strike_water(end)
	_place = end
	global_transform = Transform3D(
		global_basis.orthonormalized().slerp(_level_on(Vector3.UP), 1.0 - exp(-4.0 * delta)), _place + _aside
	)
	if _place.y < LOST_BELOW_M:
		vanish()


func _lie_on(ground: Dictionary) -> void:
	var up: Vector3 = ground["normal"]
	var place: Vector3 = ground["position"]
	global_transform = Transform3D(_level_on(up), place + up * lies_above_m)
	_stay_with(ground["collider"] as Node3D, prompt_on_ground)
	if not _was_heard:
		_play(&"harpoon_wall")
		_make_noise(place, BALANCE.harpoon_strike_noise_radius_m)


## How it lies on ground with this normal, in the direction of its flight.
func _level_on(up: Vector3) -> Basis:
	var ahead: Vector3 = _direction.slide(up)
	if ahead.length_squared() < 0.0001:
		ahead = Vector3.FORWARD.slide(up)
	return Basis.looking_at(ahead, up)


func _stay_with(holder: Node3D, prompt: String) -> void:
	_motion = Motion.STUCK
	_interactable.prompt = prompt
	_interactable.enabled = true
	_holder = holder
	_holder_frame = holder.global_transform
	_in_holder = _holder_frame.affine_inverse() * global_transform


func _follow_holder() -> void:
	if not is_instance_valid(_holder) or not _holder.is_inside_tree():
		vanish()
	elif not _holder.can_process():
		# What it was in is gone, such as the brickwork that she has broken.
		_interactable.enabled = false
		_holder = null
		_place = global_position
		_aside = Vector3.ZERO
		_begin_to_fall()
	elif _holder.global_transform != _holder_frame:
		_holder_frame = _holder.global_transform
		global_transform = _holder_frame * _in_holder


func _make_noise(place: Vector3, radius: float) -> void:
	if not _was_heard:
		_was_heard = true
		NoiseBus.emit_noise(place, radius, NOISE)


## The one who has used it counts it: see Interactable.gives.
func _on_used(_user: Node3D) -> void:
	_play(&"harpoon_out")
	vanish()


func _play(sound: StringName) -> void:
	Sounds.play_at(_sound, sound)
	sounded.emit(AFTER_HIT if _has_struck and sound == &"harpoon_wall" else sound)
