class_name PlayerSteps
extends Node3D
## The sounds of the player's feet and of the water around her, and the noise they make for
## others. Every step comes from the way that she really covers by herself: whoever keeps
## still, is pushed or is carried makes none.
##
## What she stands on says itself what it sounds like, by one of the node groups in
## STEP_SOUNDS. This scene is a child of the player and works right after her in every tick.

## One step, stroke or landing. "sound" is its name in audio/effects/, such as &"step_wood",
## and "source" the one that NoiseBus was given. Also sent while the bell drowns the noise.
signal stepped(sound: StringName, source: StringName)

enum Medium { AIR, GROUND, WATER, RUNGS }

const BALANCE: Balance = preload("res://data/balance.tres")

const STEP: StringName = &"player_step"
const RUN: StringName = &"player_run"
const WATER: StringName = &"player_water"

## The groups of the ground, and of rungs, with their sounds. A ground in none of them sounds
## like stone, and rungs in none of them like the iron they are drawn with.
const STEP_SOUNDS: Dictionary[StringName, StringName] = {
	&"surface_stone": &"step_stone",
	&"surface_wood": &"step_wood",
	&"surface_metal": &"step_metal",
	&"surface_soft": &"step_soft",
}
const GROUND_SOUND: StringName = &"step_stone"
const RUNGS_SOUND: StringName = &"step_metal"

## Halfway between walking and running she runs.
const RUNS_FROM_M_S: float = (BALANCE.walk_speed_m_s + BALANCE.run_speed_m_s) * 0.5
## Whoever moves slower than this only shuffles, for example along a wall that is in the way.
const SHUFFLE_M_S: float = 0.4
## After a pause this share of a step counts as done, so that the first one comes soon.
const FIRST_STEP_SHARE: float = 0.6
const PAUSE_S: float = 0.3
## Water that is not deeper is only a wet floor.
const WET_FLOOR_M: float = 0.02
## Farther than this from where she was after the last tick, somebody has put her there.
const PUT_THERE_M: float = 0.01

## How loud she hears herself. It follows the distances at which others hear her. The players
## in the scene do not weaken with the distance to her ears: so close, that would only raise all
## steps to the same highest loudness.
const LOUDNESS_DB: Dictionary[StringName, float] = {STEP: -7.0, RUN: -1.0, WATER: 0.0}
const CROUCHED_LOUDNESS_DB: Dictionary[StringName, float] = {STEP: -14.0, WATER: -9.0}

## Where her feet were after the last tick, and what she stood on. Nowhere at first.
var _place: Vector3 = Vector3.INF
var _ground: CollisionObject3D
var _ground_frame: Transform3D

## The share of the next step that is done. A step comes at 1.
var _stride: float = FIRST_STEP_SHARE
var _pause_s: float = 0.0
var _is_falling: bool = false
var _fell_from_y: float = 0.0
## She fell from a dry place, and the water has not made its noise yet.
var _can_splash: bool = false
## The rungs she is on, once they are needed.
var _rungs: Rungs
var _foot: int = 0

@onready var _player: Player = get_parent()
## They take turns, so that a step does not cut off the one before it.
@onready var _feet: Array[AudioStreamPlayer3D] = [$LeftFoot, $RightFoot]


func _physics_process(delta: float) -> void:
	var place: Vector3 = _player.global_position
	var before: Vector3 = place - _player.velocity * delta
	if not before.distance_to(_place) < PUT_THERE_M:
		_begin_anew()
	var way: Vector3 = place - before - _carried_from(before)
	_place = place
	_ground = _player.get_ground() as CollisionObject3D
	if _ground != null:
		_ground_frame = BodyProbe.frame_of(_ground.get_rid())
	if _player.get_motion() != Player.Motion.CLIMB:
		_rungs = null
	_watch_fall(before)
	_go(way, delta)


## Somebody has put her there, so what was before does not count.
func _begin_anew() -> void:
	_ground = null
	_is_falling = false
	_stride = FIRST_STEP_SHARE


## How far the ground from the last tick has carried her since then. She goes along with it
## before she takes her own way, as in Player._ride_ground().
func _carried_from(before: Vector3) -> Vector3:
	if not is_instance_valid(_ground) or not _ground.is_inside_tree():
		return Vector3.ZERO
	var frame: Transform3D = BodyProbe.frame_of(_ground.get_rid())
	if frame == _ground_frame:
		return Vector3.ZERO
	return frame * (_ground_frame.affine_inverse() * before) - before


func _is_in_water() -> bool:
	return _player.get_depth() > BALANCE.wade_from_m


func _medium() -> Medium:
	if _is_in_water():
		return Medium.WATER
	if _player.get_motion() == Player.Motion.CLIMB:
		return Medium.RUNGS
	return Medium.GROUND if _player.is_on_ground() else Medium.AIR


# Falling


func _watch_fall(before: Vector3) -> void:
	var falls: bool = _player.get_motion() == Player.Motion.WALK and not _player.is_on_ground()
	if falls and not _is_falling:
		_is_falling = true
		_fell_from_y = before.y
		_can_splash = WaterSystem.get_height_at(before) - before.y <= BALANCE.wade_from_m
	if not _is_falling:
		return
	if _is_in_water():
		if _can_splash:
			_can_splash = false
			_make_noise(&"step_water", WATER)
			_stride = 0.0
	elif _player.is_on_ground() and _fell_from_y - _player.global_position.y >= BALANCE.loud_drop_m:
		_play(_ground_sound(), LOUDNESS_DB[RUN])
		_make_noise(&"land", RUN)
		_stride = 0.0
	_is_falling = falls


# Steps


func _go(way: Vector3, delta: float) -> void:
	var medium: Medium = _medium()
	var climbs: bool = _player.get_motion() == Player.Motion.CLIMB
	var metres: float = absf(way.y) if climbs else Vector2(way.x, way.z).length()
	if medium == Medium.AIR or metres < SHUFFLE_M_S * delta or not _wants_to_move():
		_pause_s += delta
		if _pause_s >= PAUSE_S:
			_stride = maxf(_stride, FIRST_STEP_SHARE)
		return
	_pause_s = 0.0
	var runs: bool = medium == Medium.GROUND and metres > RUNS_FROM_M_S * delta
	var length: float = BALANCE.step_length_m
	if climbs:
		length = BALANCE.rung_step_length_m
	elif runs:
		length = BALANCE.run_step_length_m
	_stride += metres / length
	if _stride < 1.0:
		return
	_stride -= 1.0
	match medium:
		Medium.WATER:
			_make_noise(
				&"swim" if _player.get_motion() == Player.Motion.SWIM else &"step_water", WATER, _player.is_crouching())
		Medium.RUNGS:
			_make_noise(_rungs_sound(), STEP)
		_:
			_make_noise(_ground_sound(), RUN if runs else STEP, not runs and _player.is_crouching())


## Water and walls can push her while she keeps still.
func _wants_to_move() -> bool:
	return _player.takes_keys() and Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back") != Vector2.ZERO


func _ground_sound() -> StringName:
	if _player.get_depth() > WET_FLOOR_M:
		return &"step_water"
	return _sound_of(_ground, GROUND_SOUND)


func _rungs_sound() -> StringName:
	if not is_instance_valid(_rungs):
		_rungs = _find_rungs()
	return _sound_of(_rungs, RUNGS_SOUND)


func _sound_of(thing: Node, otherwise: StringName) -> StringName:
	if thing != null:
		for group: StringName in STEP_SOUNDS:
			if thing.is_in_group(group):
				return STEP_SOUNDS[group]
	return otherwise


## The rungs on whose way her feet are.
func _find_rungs() -> Rungs:
	var nearest: Rungs = null
	var least: float = INF
	for node: Node in get_tree().get_nodes_in_group(Rungs.GROUP):
		var rungs: Rungs = node as Rungs
		var up: float = clampf(rungs.to_local(_place).y, 0.0, rungs.height)
		var distance: float = rungs.climber_at(up).distance_squared_to(_place)
		if distance < least:
			least = distance
			nearest = rungs
	return nearest


# Sounds


func _make_noise(sound: StringName, source: StringName, is_crouched: bool = false) -> void:
	_play(sound, CROUCHED_LOUDNESS_DB[source] if is_crouched else LOUDNESS_DB[source])
	var radius: float = BALANCE.step_noise_radius_m
	if is_crouched:
		radius = BALANCE.crouch_wade_noise_radius_m if source == WATER else BALANCE.crouch_noise_radius_m
	elif source == RUN:
		radius = BALANCE.run_noise_radius_m
	elif source == WATER:
		radius = BALANCE.wade_noise_radius_m
	NoiseBus.emit_noise(_place, radius, source)
	stepped.emit(sound, source)


func _play(sound: StringName, loudness_db: float) -> void:
	var stream: AudioStream = Sounds.of(sound)
	if stream == null:
		return
	_foot = 1 - _foot
	_feet[_foot].stream = stream
	_feet[_foot].volume_db = loudness_db
	_feet[_foot].play()
