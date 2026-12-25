class_name PlayerCondition
extends Node
## What the player has suffered: hits, the air under water, and what follows from them. The
## edge of the picture shows it, and she can be heard.
##
## A failure goes in three steps. She is held and the picture goes dark. Once it is black, the
## player emits player_failed. QuestState then puts everything back and emits
## checkpoint_restored: she begins anew, and the picture comes back.

const BALANCE: Balance = preload("res://data/balance.tres")
const WORLD_BUS: StringName = &"World"
## The low-pass filter among the effects of that bus.
const MUFFLE_EFFECT: int = 0

## How long the picture takes to go dark after a failure, and to come back.
@export var fade_s: float = 0.8
## How long the darkest edge would take to clear completely. It stops at what the hits leave.
@export var clearing_s: float = 5.0
## How long the side from which a blow came stays marked.
@export var blow_mark_s: float = 1.2
## A blow tilts the picture and pushes it aside for this long, at most this far.
@export var jolt_s: float = 0.35
@export var jolt_tilt_degrees: float = 4.0
@export var jolt_push_m: float = 0.06
## She gasps when she comes up after more than this.
@export var gasp_after_s: float = 3.0
## How long the strained breath takes to its full loudness, or to silence.
@export var breath_fade_s: float = 0.4

var _hits: int = 0
var _air_s: float = BALANCE.air_s
## How long her eyes have been under water without a break.
var _under_s: float = 0.0
## Hits do not count for so long.
var _pause_s: float = 0.0
## Why she can go no further, or empty.
var _cause: StringName = &""
var _is_reported: bool = false
var _is_muffled: bool = false

## How strongly the edge of the picture shows the hits, and how dark the picture is, 0 to 1.
var _hurt: float = 0.0
var _darkness: float = 0.0
var _blow_from: Vector3
## These two fall from 1 to 0 after a blow.
var _blow_mark: float = 0.0
var _jolt: float = 0.0
## Away from the blow at the moment of the blow: -1 to the left, 1 to the right.
var _jolt_side: float = 0.0
var _breath_loudness: float = 0.0

@onready var _player: Player = get_parent()
@onready var _camera: Camera3D = _player.get_node("Camera")
@onready var _cover: ColorRect = $Picture/Cover
@onready var _cover_material: ShaderMaterial = _cover.material
@onready var _hurt_sound: AudioStreamPlayer = $Hurt
@onready var _breath_sound: AudioStreamPlayer = $StrainedBreath
@onready var _gasp_sound: AudioStreamPlayer = $Gasp
## The cover is drawn once while it changes nothing. Otherwise the graphics driver would
## prepare it at the first hit, and that picture would come late.
@onready var _drawn_until_frame: int = Engine.get_process_frames() + 2


func _ready() -> void:
	set_process(false)
	_hurt_sound.stream = Sounds.of(&"hurt")
	_breath_sound.stream = Sounds.of(&"breath_strained")
	_gasp_sound.stream = Sounds.of(&"breath_gasp")
	# The target of the player is not known before she is ready herself.
	_player.ready.connect(_on_player_ready)


func _exit_tree() -> void:
	_set_muffled(false)


func _physics_process(delta: float) -> void:
	_pause_s = maxf(_pause_s - delta, 0.0)
	_set_muffled(_player.is_under_water())
	if _cause.is_empty():
		_breathe(delta)
	_go_on_with_picture(delta)
	_go_on_with_breath(delta)
	if not _cause.is_empty() and not _is_reported and _darkness >= 1.0:
		_is_reported = true
		# A copy, because restore() empties the cause while the signal still goes round.
		var cause: StringName = _cause
		_player.player_failed.emit(cause)


## Only while a blow shakes the picture. In every frame, because each move of the mouse puts
## the camera upright again. The direction in which she looks stays the same.
func _process(_delta: float) -> void:
	var strength: float = _jolt * _jolt
	_camera.rotation.z = -_jolt_side * strength * deg_to_rad(jolt_tilt_degrees)
	_camera.h_offset = _jolt_side * strength * jolt_push_m
	_camera.v_offset = -strength * jolt_push_m
	if _jolt <= 0.0:
		set_process(false)


## The hits that she has taken since the last checkpoint.
func get_hits() -> int:
	return _hits


## For how long she could stay under water now.
func get_air_s() -> float:
	return _air_s


## No hits, all the air, and she can move. If the picture is dark, it comes back.
func restore() -> void:
	_hits = 0
	_air_s = BALANCE.air_s
	_under_s = 0.0
	_pause_s = 0.0
	_hurt = 0.0
	_blow_mark = 0.0
	_jolt = 0.0
	if not _cause.is_empty():
		_cause = &""
		_is_reported = false
		_player.get_target_body().is_active = true
		_player.set_held(false)


func _on_player_ready() -> void:
	_player.get_target_body().was_hit.connect(_on_was_hit)
	QuestState.checkpoint_reached.connect(_on_checkpoint_reached)
	QuestState.checkpoint_restored.connect(_on_checkpoint_restored)


func _on_checkpoint_reached(_stage: int) -> void:
	_hits = 0


func _on_checkpoint_restored(_stage: int, _place: Transform3D) -> void:
	restore()


func _on_was_hit(from: Vector3) -> void:
	if _pause_s > 0.0 or not _cause.is_empty():
		return
	_hits += 1
	_pause_s = BALANCE.hit_pause_s
	_hurt = 1.0
	_blow_from = from
	_blow_mark = 1.0
	_jolt = 1.0
	_jolt_side = -_direction_on_screen(from).x
	set_process(true)
	_play(_hurt_sound)
	if _hits >= BALANCE.player_max_hits:
		_fail(&"hits")


func _breathe(delta: float) -> void:
	if _player.is_under_water():
		_under_s += delta
		_air_s = maxf(_air_s - delta, 0.0)
		if _air_s <= 0.0:
			_fail(&"drowned")
		return
	if _under_s > gasp_after_s:
		_play(_gasp_sound)
	_under_s = 0.0
	_air_s = minf(_air_s + BALANCE.air_s / BALANCE.air_recovery_s * delta, BALANCE.air_s)


func _fail(cause: StringName) -> void:
	_cause = cause
	_player.set_held(true)
	_player.get_target_body().is_active = false


# What she hears


func _set_muffled(is_muffled: bool) -> void:
	if is_muffled == _is_muffled:
		return
	_is_muffled = is_muffled
	AudioServer.set_bus_effect_enabled(AudioServer.get_bus_index(WORLD_BUS), MUFFLE_EFFECT, is_muffled)


## Under water she struggles from the time when half of the air is gone.
func _go_on_with_breath(delta: float) -> void:
	var wanted: float = 0.0
	if _cause.is_empty() and _player.is_under_water():
		wanted = maxf(1.0 - 2.0 * _air_s / BALANCE.air_s, 0.0)
	_breath_loudness = move_toward(_breath_loudness, wanted, delta / breath_fade_s)
	if _breath_loudness <= 0.0:
		if _breath_sound.playing:
			_breath_sound.stop()
		return
	_breath_sound.volume_linear = _breath_loudness
	if not _breath_sound.playing:
		_play(_breath_sound)


func _play(sound: AudioStreamPlayer) -> void:
	if sound.stream != null:
		sound.play()


# What she sees


func _go_on_with_picture(delta: float) -> void:
	_darkness = move_toward(_darkness, 0.0 if _cause.is_empty() else 1.0, delta / fade_s)
	var left_by_hits: float = float(_hits) / BALANCE.player_max_hits
	_hurt = move_toward(_hurt, left_by_hits, delta / clearing_s)
	_blow_mark = move_toward(_blow_mark, 0.0, delta / blow_mark_s)
	_jolt = move_toward(_jolt, 0.0, delta / jolt_s)
	var breathless: float = 1.0 - _air_s / BALANCE.air_s
	var strongest: float = maxf(maxf(_hurt, _blow_mark), maxf(breathless, _darkness))
	_cover.visible = strongest > 0.0 or Engine.get_process_frames() < _drawn_until_frame
	if not _cover.visible:
		return
	_cover_material.set_shader_parameter(&"hurt", _hurt)
	_cover_material.set_shader_parameter(&"blow", _direction_on_screen(_blow_from) * _blow_mark)
	_cover_material.set_shader_parameter(&"breathless", breathless)
	_cover_material.set_shader_parameter(&"darkness", _darkness)


## Where on the screen the way to a place leads, seen in plan: x to the right, y down, so what
## is ahead is above and what is behind is below. Zero for a place right above or below her.
func _direction_on_screen(place: Vector3) -> Vector2:
	var way: Vector3 = _player.global_basis.inverse() * (place - _player.global_position)
	return Vector2(way.x, way.z).normalized()
