class_name HangingLoad
extends Node3D
## Stones in a net, or sacks of sand in a sling, that the Masons have hung from a vault. The load turns
## a little on its rope and creaks, and a small lantern hangs on the rope, so that it is noticed in
## the dark. A harpoon that strikes the rope or the load brings it down. It kills a feeler and drives
## a guard away who is under it, hurts the player if she is, and is heard by every feeler near.
##
## What lies there afterwards is lower than a step, so it shuts no way. A failure hangs up again what
## has come down since the last checkpoint: see LevelChange.
##
## The origin is at the brickwork, right above the place where the load comes down.

enum Kind { NET, SACKS }
enum Motion { HANGS, FALLS, LIES }

const GROUP: StringName = &"hanging_loads"
const NOISE: StringName = &"load_fall"
const BALANCE: Balance = preload("res://data/balance.tres")
## The objects are described in tools/blender/hanging_loads.py.
const MODEL: PackedScene = preload("res://models/hanging_loads.glb")
const LOADS: Dictionary[Kind, StringName] = {Kind.NET: &"NetLoad", Kind.SACKS: &"SackLoad"}
const HEAPS: Dictionary[Kind, StringName] = {Kind.NET: &"NetHeap", Kind.SACKS: &"SackHeap"}
## From the knot down to the lowest point of a load, and its width.
const HEIGHT_M: float = 0.74
const WIDTH_M: float = 0.8
## The ring at the brickwork, on which the rope hangs.
const RING_M: float = 0.085
## The space around the rope in which a harpoon tears it.
const ROPE_WIDTH_M: float = 0.3
## The light of the lantern, from the knot.
const LIGHT_AT: Vector3 = Vector3(0.18, 0.12, 0.1)
## The most targets that a load can come down on at once.
const MOST_BELOW: int = 8

@export var kind: Kind = Kind.NET
@export_range(0.1, 7.0, 0.01, "suffix:m") var rope_m: float = 1.0
## Smaller than 1 for a low vault.
@export_range(0.5, 1.0, 0.01) var load_size: float = 1.0
## The height of the ground on which it comes to lie, in the level.
@export_range(-3.0, 9.0, 0.01, "suffix:m") var falls_to_y: float = 0.0

@export_group("Swing")
@export var swings_deg: float = 1.6
@export var swing_s: float = 3.1
## Between two creaks, at least and at most.
@export var creak_pause_s: Vector2 = Vector2(3.0, 7.0)

@export_group("Fall")
## Whoever is nearer than this to the middle of the falling load is struck.
@export var strikes_within_m: float = 0.6
## How strongly water slows it, like water_drag in the balance.
@export var water_drag: float = 4.0

static var _meshes: Dictionary[StringName, Mesh] = {}

var _change: LevelChange
var _motion: Motion = Motion.HANGS
var _speed_m_s: float = 0.0
var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _swing_phase: float = 0.0
var _until_creak_s: float = 0.0
## Whether it has met water or the ground.
var _was_heard: bool = false
var _struck: Array[Target] = []

@onready var _swing: Node3D = $Swing
@onready var _load: Node3D = $Swing/Load
@onready var _glass: MeshInstance3D = $Swing/Load/Glass
@onready var _lamp: OmniLight3D = $Lamp
@onready var _rope_end: MeshInstance3D = $RopeEnd
@onready var _heap: Node3D = $Heap
@onready var _heap_shape: CollisionShape3D = $Heap/Ground/Shape
@onready var _body_area: Shootable = $Swing/Load/BodyArea
@onready var _rope_area: Shootable = $Swing/Load/RopeArea
@onready var _creak: AudioStreamPlayer3D = $Swing/Load/Creak
@onready var _crash: AudioStreamPlayer3D = $Crash
@onready var _drops: CPUParticles3D = $Drops
@onready var _dust: CPUParticles3D = $Dust


func _ready() -> void:
	_give_meshes()
	_swing.position.y = -RING_M
	_body_area.size = Vector3(WIDTH_M, HEIGHT_M, WIDTH_M) * load_size
	_body_area.position.y = -HEIGHT_M * 0.5 * load_size
	_rope_area.size = Vector3(ROPE_WIDTH_M, rope_m, ROPE_WIDTH_M)
	_rope_area.position.y = rope_m * 0.5
	_lamp.position = _swing.position + Vector3.DOWN * rope_m + LIGHT_AT
	_body_area.was_struck.connect(_on_struck)
	_rope_area.was_struck.connect(_on_struck)
	# Not all of them swing alike.
	_swing_phase = fposmod(global_position.x * 1.7 + global_position.z * 0.9, TAU)
	_until_creak_s = creak_pause_s.x
	_change = LevelChange.new(self, _show_as)
	_show_as(false)


func _physics_process(delta: float) -> void:
	match _motion:
		Motion.HANGS:
			_hang(delta)
		Motion.FALLS:
			_fall(delta)


func get_motion() -> Motion:
	return _motion


## Where the lowest point of the load is, or was before it came to lie.
func get_bottom() -> Vector3:
	return _load.global_position + Vector3.DOWN * HEIGHT_M * load_size


## What a harpoon has to meet.
func get_middle() -> Vector3:
	return _body_area.global_position


# Hanging


func _hang(delta: float) -> void:
	_swing_phase = fposmod(_swing_phase + delta / swing_s * TAU, TAU * 3.0)
	_swing.rotation_degrees = Vector3(sin(_swing_phase), 6.0 * sin(_swing_phase / 3.0), 0.6 * cos(_swing_phase)) * swings_deg
	var is_under_water: bool = _load.global_position.y < WaterSystem.get_height()
	_burn(not is_under_water)
	_until_creak_s -= delta
	if _until_creak_s <= 0.0:
		_until_creak_s = randf_range(creak_pause_s.x, creak_pause_s.y)
		if not is_under_water:
			Sounds.play_at(_creak, &"rope_creak")


func _on_struck(_from: Vector3) -> void:
	if _motion != Motion.HANGS:
		return
	_change.is_done = true
	_motion = Motion.FALLS
	_speed_m_s = 0.0
	_was_heard = false
	_struck.clear()
	_set_shootable(false)
	_burn(false)
	_rope_end.show()
	_creak.stop()


## The lantern on the rope. Its light stands still, so that the engine does not look for the walls
## around it again in every frame.
func _burn(does: bool) -> void:
	_glass.visible = does
	_lamp.visible = does


## Shows it as after a checkpoint or in a loaded game: on its rope, or on the ground.
func _show_as(is_down: bool) -> void:
	_motion = Motion.LIES if is_down else Motion.HANGS
	_load.position = Vector3.DOWN * rope_m
	_load.visible = not is_down
	_burn(not is_down)
	_rope_end.visible = is_down
	_set_shootable(not is_down)
	_show_heap(is_down)


func _set_shootable(is_on: bool) -> void:
	_body_area.enabled = is_on
	_rope_area.enabled = is_on


func _show_heap(is_there: bool) -> void:
	_heap.global_position = Vector3(global_position.x, falls_to_y, global_position.z)
	_heap.visible = is_there
	_heap_shape.set_deferred(&"disabled", not is_there)


# Falling


func _fall(delta: float) -> void:
	var bottom: Vector3 = get_bottom()
	var water_y: float = WaterSystem.get_height()
	_speed_m_s += _gravity * delta
	if bottom.y < water_y:
		_speed_m_s *= exp(-water_drag * delta)
	var step_m: float = clampf(_speed_m_s * delta, 0.0, maxf(bottom.y - falls_to_y, 0.0))
	_load.global_position.y -= step_m
	_strike_below(bottom.y, step_m)
	if bottom.y >= water_y and bottom.y - step_m < water_y:
		_be_heard(Vector3(bottom.x, water_y, bottom.z), &"load_splash", _drops)
	if bottom.y - step_m <= falls_to_y + 0.001:
		_land()


func _land() -> void:
	_be_heard(Vector3(global_position.x, falls_to_y, global_position.z), &"load_falls", _dust)
	_motion = Motion.LIES
	_load.hide()
	_show_heap(true)


## The first thing that it meets, water or ground, makes the noise.
func _be_heard(place: Vector3, sound: StringName, cloud: CPUParticles3D) -> void:
	if _was_heard:
		return
	_was_heard = true
	_crash.global_position = place
	Sounds.play_at(_crash, sound)
	cloud.global_position = place
	cloud.restart()
	NoiseBus.emit_noise(place, BALANCE.load_noise_radius_m, NOISE)


## Everybody whom the load has met on the way of this tick. Each is struck by it only once: an
## enemy as hard as several hits, the player like one.
func _strike_below(bottom_y: float, step_m: float) -> void:
	var way: CylinderShape3D = CylinderShape3D.new()
	way.radius = strikes_within_m
	way.height = HEIGHT_M * load_size + step_m
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = way
	query.transform.origin = Vector3(_load.global_position.x, bottom_y - step_m + way.height * 0.5, _load.global_position.z)
	query.collision_mask = Target.PHYSICS_LAYER
	query.collide_with_areas = true
	query.collide_with_bodies = false
	for hit: Dictionary in get_world_3d().direct_space_state.intersect_shape(query, MOST_BELOW):
		var target: Target = hit["collider"] as Target
		if target == null or target in _struck:
			continue
		_struck.append(target)
		for number: int in 1 if target.is_player else BALANCE.load_hits:
			target.hit(global_position)


# The model


func _give_meshes() -> void:
	if _meshes.is_empty():
		var model: Node = MODEL.instantiate()
		for node: Node in model.find_children("*", "MeshInstance3D", true, false):
			_meshes[node.name] = (node as MeshInstance3D).mesh
		model.free()
	_dress($Hook as MeshInstance3D, &"LoadHook")
	_dress(_rope_end, &"LoadRopeEnd")
	_dress($Swing/Load/Body as MeshInstance3D, LOADS[kind])
	_dress($Swing/Load/Rope as MeshInstance3D, &"LoadRope")
	_dress($Swing/Load/Lantern as MeshInstance3D, &"LoadLantern")
	_dress(_glass, &"LoadLight")
	_dress($Heap/Model as MeshInstance3D, HEAPS[kind])
	for node: Node in _load.find_children("*", "MeshInstance3D", true, false):
		MaterialLibrary.let_move(node as MeshInstance3D)
	($Swing/Load/Body as MeshInstance3D).scale = Vector3.ONE * load_size
	($Heap/Model as MeshInstance3D).scale = Vector3.ONE * load_size
	($Swing/Load/Rope as MeshInstance3D).scale.y = rope_m


static func _dress(instance: MeshInstance3D, thing: StringName) -> void:
	instance.mesh = _meshes[thing]
	MaterialLibrary.apply(instance)
