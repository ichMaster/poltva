class_name FeelerSwarm
extends Node3D
## Very many feelers in one water: twenty or thirty of them slide over and under each other, their
## backs and whiskers break the surface, and all of them answer to a noise as one mass. They are only
## seen and heard. Those that hunt are Feeler, and no part of this.
##
## Put the node on the ground in the middle of the water, turned as the water lies, and give it the
## size and the number. They keep inside of the size, float at the surface in every state of the
## water, and lie on the ground where it is shallower than they are thick.
##
## Whoever steps, wades or cranks near them draws them to the place, and a shot or a harpoon that
## strikes drives them away from it for a moment. While the bell rings they dive and are silent.
## Whoever stands in their water touches them: they thrash about, which is a noise like wading, and
## the hunting ones hear it.
##
## All of them are one draw call. shaders/feeler_swarm.gdshader works out where they are, from the
## time and two circles for each of them, and this script does the same only for the rings on the water.

## The same numbers as in the shader.
const MOST: int = 32
const SPEED_M_S: float = 0.5
const HANGS_M: float = 0.2
const GATHERED: float = 0.42

const BALANCE: Balance = preload("res://data/balance.tres")
const SKIN: ShaderMaterial = preload("res://materials/feeler_swarm.tres")
const RING: ShaderMaterial = preload("res://materials/feeler_ring.tres")
## What it reports when somebody stands among them, and how often.
const NOISE: StringName = &"feeler_swarm"
const TOUCHES_EVERY_S: float = 0.5
## Noises that frighten them. All others draw them.
const FRIGHTENING: Array[StringName] = [&"player_shot", &"harpoon_strike"]
const FEARS_S: float = 2.5
const LISTENS_S: float = 7.0
## How fast they gather, draw back and grow calm again, per second.
const GATHERS_RATE: float = 0.9
const FLEES_RATE: float = 4.0
const CALMS_RATE: float = 0.35
## How fast the place moves to which they gather.
const FOLLOWS_M_S: float = 2.5
## How much faster they move when they are roused.
const HASTE: float = 1.6
## The bell drives them so deep, at this speed.
const DIVES_M: float = 0.75
const DIVES_M_S: float = 0.9
## The bell is quieter than they are only for whoever listens closely: their sound goes down to this.
const QUIET_DB: float = -40.0
const LOUDER_DB: float = 5.0
const FADES_DB_S: float = 45.0
## The highest place of a body and of a risen whisker over the water.
const HIGHEST_M: float = 1.2
const RINGS: int = 12
const RING_EVERY_S: float = 0.22
const RING_M: float = 0.7
## Farther from the camera than this nothing is drawn or moved.
const SEEN_FROM_M: float = 40.0

## How many there are.
@export_range(1, 32) var count: int = 24
## The size of their water, along x and z of this node.
@export var size: Vector2 = Vector2(5.0, 4.0)
## The ceiling over the ground of their water, for a place that a surge fills up to it.
@export var ceiling_m: float = 100.0
## How much deeper they swim than those whose backs break the surface.
@export var deeper_m: float = 0.0
## For a picture into which nobody comes: they are silent, hear nothing, and nobody touches them.
@export var is_only_seen: bool = false

## See the shader.
var _loops: PackedVector4Array = []
var _turns: PackedVector4Array = []
var _clock: float = 0.0
var _heard: Vector2 = Vector2.ZERO
## 1 is all in one heap at the noise, -1 as far from it as they get.
var _gathered: float = 0.0
var _risen: float = 0.0
var _dived_m: float = 0.0
var _fears_left_s: float = 0.0
var _listens_left_s: float = 0.0
var _rings_left_s: float = 0.0
var _until_touch_s: float = 0.0
var _until_ring_s: float = 0.0
var _next_ring: int = 0
var _rings: PackedVector4Array = []
var _skin: ShaderMaterial = SKIN.duplicate() as ShaderMaterial
var _ring: ShaderMaterial = RING.duplicate() as ShaderMaterial
var _random: RandomNumberGenerator = RandomNumberGenerator.new()

@onready var _bodies: MultiMeshInstance3D = $Bodies
@onready var _ring_view: MeshInstance3D = $Rings
@onready var _sound: AudioStreamPlayer3D = $Sound


func _ready() -> void:
	_random.seed = hash(String(name))
	_scatter()
	var model: Node = (load("res://models/feeler_swarm.glb") as PackedScene).instantiate()
	var many: MultiMesh = MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = (model.get_node("Animal") as MeshInstance3D).mesh
	many.instance_count = count
	for index: int in count:
		many.set_instance_transform(index, Transform3D.IDENTITY)
	_bodies.multimesh = many
	_bodies.material_override = _skin
	_ring_view.mesh = (model.get_node("Rings") as MeshInstance3D).mesh
	_ring_view.material_override = _ring
	_ring_view.global_basis = Basis.IDENTITY
	model.free()
	_rings.resize(RINGS)
	_skin.set_shader_parameter(&"loops", _loops)
	_skin.set_shader_parameter(&"turns", _turns)
	_skin.set_shader_parameter(&"half", size * 0.5)
	for view: GeometryInstance3D in [_bodies, _ring_view] as Array[GeometryInstance3D]:
		view.visibility_range_end = SEEN_FROM_M + size.length()
	_draw()
	if is_only_seen:
		set_physics_process(false)
		return
	_sound.stream = Sounds.of(&"swarm")
	if _sound.stream != null:
		_sound.play(_random.randf() * _sound.stream.get_length())
	NoiseBus.noise_emitted.connect(_on_noise_emitted)
	QuestState.bell_rang.connect(_on_bell_rang)
	QuestState.checkpoint_restored.connect(func(_stage: int, _place: Transform3D) -> void: _calm_down())
	QuestState.level_ended.connect(_on_level_ended)


func _physics_process(delta: float) -> void:
	_until_touch_s -= delta
	if _until_touch_s > 0.0:
		return
	_until_touch_s = TOUCHES_EVERY_S
	var player: Target = Target.find_player(get_tree())
	if player != null and is_among_them(player.global_position):
		NoiseBus.emit_noise(player.global_position, BALANCE.wade_noise_radius_m, NOISE)
		_draw_to(player.global_position)


func _process(delta: float) -> void:
	_fears_left_s = maxf(_fears_left_s - delta, 0.0)
	_listens_left_s = maxf(_listens_left_s - delta, 0.0)
	_rings_left_s = maxf(_rings_left_s - delta, 0.0)
	var is_silent: bool = _rings_left_s > 0.0
	if _fears_left_s > 0.0:
		_gathered = move_toward(_gathered, -1.0, FLEES_RATE * delta)
	elif _listens_left_s > 0.0 and not is_silent:
		_gathered = move_toward(_gathered, 1.0, GATHERS_RATE * delta)
	else:
		_gathered = move_toward(_gathered, 0.0, CALMS_RATE * delta)
	var is_roused: bool = _listens_left_s > 0.0 and not is_silent
	_risen = move_toward(_risen, 1.0 if is_roused else 0.0, (2.0 if is_roused else 0.5) * delta)
	_dived_m = move_toward(_dived_m, DIVES_M if is_silent else 0.0, DIVES_M_S * delta)
	# A loop begins anew after some hours, long before the numbers get too large for the shader.
	_clock = fposmod(_clock + delta * (1.0 + HASTE * maxf(absf(_gathered), _risen)), 3600.0)
	_sound.volume_db = move_toward(_sound.volume_db, QUIET_DB if is_silent else LOUDER_DB * _risen, FADES_DB_S * delta)
	if _is_near_view():
		_make_rings(delta)
		_draw()


## Whether somebody whose feet are at this place stands in their water.
func is_among_them(place: Vector3) -> bool:
	var here: Vector3 = to_local(place)
	return absf(here.x) <= size.x * 0.5 and absf(here.z) <= size.y * 0.5 and here.y < get_water_m() and here.y > -0.5


## How high the water stands over their ground, up to the ceiling. 0 if there is none.
func get_water_m() -> float:
	return clampf(WaterSystem.get_height_at(global_position) - global_position.y, 0.0, ceiling_m)


## From 1, all in one heap at the last noise, to -1, as far from it as they get.
func get_gathered() -> float:
	return _gathered


## Whether the bell has driven them down.
func is_silent() -> bool:
	return _rings_left_s > 0.0


## Where the head of one of them is now, global. The same as in the shader, without the waves.
func get_head(index: int) -> Vector3:
	var loop: Vector4 = _loops[index]
	var turn: Vector4 = _turns[index]
	var around: float = loop.w + _clock * SPEED_M_S / loop.z
	var place: Vector2 = Vector2(loop.x, loop.y) + absf(loop.z) * Vector2(cos(around), sin(around)) \
			+ turn.x * Vector2(cos(turn.z + turn.y * _clock), sin(turn.z * 1.7 + turn.y * 1.3 * _clock))
	var zeal: float = 0.6 + 0.4 * fposmod(index * 0.618, 1.0)
	place = place.lerp(_heard + place * GATHERED, maxf(_gathered, 0.0) * zeal)
	var off: Vector2 = place - _heard
	place += off / maxf(off.length(), 0.05) * maxf(-_gathered, 0.0) * (0.8 + 2.4 * fposmod(index * 0.755, 1.0)) \
			* exp(-off.length_squared() * 0.12)
	var share: Vector2 = place / (size * 0.5)
	share *= share
	place /= Vector2(pow(1.0 + share.x * share.x, 0.25), pow(1.0 + share.y * share.y, 0.25))
	return to_global(Vector3(place.x, maxf(get_water_m() - HANGS_M - deeper_m - _dived_m, 0.1), place.y))


## Gives each of them its two circles. The small ones lie all over the water, and half of them go
## round the other way.
func _scatter() -> void:
	var half: Vector2 = size * 0.5
	var largest: float = minf(minf(half.x, half.y) * 0.8, 1.3)
	_loops.resize(MOST)
	_turns.resize(MOST)
	for index: int in MOST:
		var radius: float = largest * _random.randf_range(0.5, 1.0)
		var free: Vector2 = (half - Vector2.ONE * radius * 0.7).max(Vector2.ZERO)
		_loops[index] = Vector4(
			_random.randf_range(-free.x, free.x), _random.randf_range(-free.y, free.y),
			radius if index % 2 == 0 else -radius, _random.randf() * TAU)
		_turns[index] = Vector4(
			0.4 * radius, _random.randf_range(0.08, 0.16), _random.randf() * TAU, 0.16 * _random.randf())


func _draw_to(place: Vector3) -> void:
	var here: Vector3 = to_local(place)
	var half: Vector2 = size * 0.5
	var there: Vector2 = Vector2(here.x, here.z).clamp(-half, half)
	if absf(_gathered) < 0.05:
		_heard = there
	else:
		_heard = _heard.move_toward(there, FOLLOWS_M_S * TOUCHES_EVERY_S)
	_listens_left_s = LISTENS_S


func _calm_down() -> void:
	_listens_left_s = 0.0
	_fears_left_s = 0.0


func _is_near_view() -> bool:
	var camera: Camera3D = get_viewport().get_camera_3d()
	return camera == null or camera.global_position.distance_to(global_position) < SEEN_FROM_M + size.length()


## Rings run from the heads, more often when they are roused, and none while they are in the deep.
func _make_rings(delta: float) -> void:
	_until_ring_s -= delta * (1.0 + HASTE * _risen)
	if _until_ring_s > 0.0 or _dived_m > 0.3 or get_water_m() < HANGS_M:
		return
	_until_ring_s = RING_EVERY_S
	var head: Vector3 = get_head(_random.randi_range(0, count - 1))
	_rings[_next_ring] = Vector4(head.x, head.z, _clock, RING_M * _random.randf_range(0.6, 1.0))
	_next_ring = (_next_ring + 1) % RINGS
	_ring.set_shader_parameter(&"rings", _rings)


func _draw() -> void:
	var water_m: float = get_water_m()
	_skin.set_shader_parameter(&"heard", Vector4(_heard.x, _heard.y, _gathered, _risen))
	_skin.set_shader_parameter(&"clock", _clock)
	_skin.set_shader_parameter(&"water", Vector2(water_m, deeper_m + _dived_m))
	_ring.set_shader_parameter(&"now", _clock)
	_ring.set_shader_parameter(&"water_height", global_position.y + water_m)
	# The shader moves the vertices, so the engine cannot know where they are.
	var box: AABB = AABB(Vector3(-size.x * 0.5, 0.0, -size.y * 0.5), Vector3(size.x, water_m + HIGHEST_M, size.y))
	if not _bodies.custom_aabb.is_equal_approx(box):
		_bodies.custom_aabb = box
		_ring_view.custom_aabb = box.grow(RING_M + size.length() * 0.3)


func _on_noise_emitted(place: Vector3, radius: float, source: StringName) -> void:
	if source == NOISE:
		return
	var here: Vector3 = to_local(place)
	var half: Vector2 = size * 0.5
	var nearest: Vector3 = Vector3(clampf(here.x, -half.x, half.x), get_water_m(), clampf(here.z, -half.y, half.y))
	if here.distance_to(nearest) > radius:
		return
	_draw_to(place)
	if source in FRIGHTENING:
		_heard = Vector2(nearest.x, nearest.z)
		_fears_left_s = FEARS_S


func _on_bell_rang(duration: float) -> void:
	_rings_left_s = duration
	_calm_down()


func _on_level_ended(_choice: StringName) -> void:
	set_physics_process(false)
	_sound.stop()
