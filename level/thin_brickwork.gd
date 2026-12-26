class_name ThinBrickwork
extends Node3D
## The thin brickwork that closes the corridor behind zone 5 toward the hall. From the hall it is one
## more old opening that has been bricked up. From the corridor she knocks it out with the wrench, and
## then the way is open for good, also after a failure and in a loaded game: a drop into the hall.
##
## The origin is the middle of the sill in the face of the wall, and the hall lies on the side of +z.
## It breaks in the parts of its model, one per blow. The bricks of each part fall on their own: that
## is only seen, so they hurt nobody and nobody walks around them, and they come to rest close to the
## wall. PlayerWeapons shows the blows themselves; it counts the same time.
##
## The light of a lamp without a shadow goes through walls, and only the lamps near the camera have
## one. So the lamp of the corridor shines on nothing while the brickwork stands and nobody is behind
## it to see that. Through the open way it is seen from the hall, and then it lights the corridor alone.

## The first bricks fall into the hall. "place" is the hole that they leave.
signal fell(place: Vector3)
## Now one can go through.
signal opened

const BALANCE: Balance = preload("res://data/balance.tres")
## Whoever looks up when something falls listens to the nodes of this group.
const FALLS: StringName = &"falls"
const BREAK_SOUND: StringName = &"brickwork_break"
const LAND_SOUND: StringName = &"bricks_land"
const SINK_SOUND: StringName = &"bricks_sink"
const PARTS: Array[StringName] = [&"Blow1", &"Blow2", &"Blow3"]
## The render layer of what the lamp lights when it is seen from the hall. Nothing else is on it, and
## every mesh stays on its own layer as well.
const CORRIDOR_LAYER: int = 1 << 2

# How the bricks lie in the brickwork, as in tools/blender/thin_brickwork.py.
const BRICK: Vector3 = Vector3(0.26, 0.075, 0.12)
const HALF_WIDTH_M: float = 0.6
const HEIGHT_M: float = 2.0
const DEPTH_M: float = 0.13

# How they fall. None of this changes what the player can do.
const GRAVITY_M_S2: float = 9.8
## The speed at which they sink, and how fast the water brings them down to it.
const SINKS_M_S: float = 1.3
const WATER_SLOWS_PER_S: float = 6.0
## The speed that is left when one jumps up from the paving.
const JUMPS: float = 0.16
const STOPS_BELOW_M_S: float = 0.4
## The heap: how far it reaches to both sides and into the hall, how much of that most bricks need,
## and how many can lie on each other.
const HEAP_M: Vector2 = Vector2(1.35, 2.0)
const HEAP_SPREAD_M: Vector2 = Vector2(0.55, 0.6)
const HEAP_FROM_WALL_M: float = 0.28
const HEAP_LAYERS: int = 3
const HEAP_CELL_M: float = 0.2
const PLACES_TRIED: int = 5
## Of so many bricks one breaks in two when it lands.
const BREAKS_EVERY: int = 3

## Burns in the corridor.
@export var lamp: ZoneLamp
## The model of the zone, and which of its meshes are the corridor.
@export var zone_model: Node3D
@export var corridor_meshes: String = "WayOut*"
## The corridor, its landing and the upper part of the shaft, seen from this node. Whoever is in there
## sees the light of the lamp.
@export var behind: AABB = AABB(Vector3(-0.7, -1.9, -6.7), Vector3(8.4, 4.2, 6.5))


## One of the bricks that fall.
class Falling:
	## In the MultiMesh.
	var number: int
	var from: Vector3
	var to: Vector3
	var yaw: float
	var spin: Vector3
	## How long it needs to the paving through the air, and how long it has been falling.
	var needs_s: float
	var time_s: float = 0.0
	var y: float
	var speed: float = 0.0
	var is_wet: bool = false
	var length: float = 1.0


## By the part of the model to which they belong.
var _bricks: Array[Array] = []
## Those that are on the way.
var _falling: Array[Falling] = []
var _time_s: float = 0.0
var _blows: int = 0
var _is_breaking: bool = false
var _is_open: bool = false
var _floor_y: float = float(HallLayout.section("hall")["quay_y"])
## What the lamp shines on in the scene.
var _lit_layers: int = 0
## When the bricks of a blow are heard down there.
var _lands_at_s: PackedFloat32Array = []

@onready var _solid: Block = $Solid
@onready var _break_it: Interactable = $BreakIt
@onready var _view: MultiMeshInstance3D = $Bricks
@onready var _dust: CPUParticles3D = $Dust
@onready var _dust_below: CPUParticles3D = $DustBelow
@onready var _spray: CPUParticles3D = $Spray
@onready var _wall_sound: AudioStreamPlayer3D = $WallSound
@onready var _floor_sound: AudioStreamPlayer3D = $FloorSound


func _enter_tree() -> void:
	add_to_group(FALLS)


func _ready() -> void:
	Sounds.load_early([BREAK_SOUND, LAND_SOUND, SINK_SOUND])
	if lamp != null:
		_lit_layers = lamp.light_cull_mask
		light_corridor(false)
	var in_corridor: Array[Node] = $Model.find_children("*", "MeshInstance3D", true, false)
	in_corridor.append(_dust)
	if zone_model != null:
		in_corridor.append_array(zone_model.find_children(corridor_meshes, "MeshInstance3D", true, false))
	for node: Node in in_corridor:
		(node as VisualInstance3D).layers |= CORRIDOR_LAYER
	_break_it.amount = BALANCE.brickwork_blows
	_break_it.used.connect(_on_used)
	QuestState.saving.connect(_on_saving)
	QuestState.loaded.connect(_on_loaded)
	_lay_bricks()
	set_physics_process(false)


func _process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if lamp != null and camera != null:
		light_corridor(behind.has_point(to_local(camera.global_position)))


func _physics_process(delta: float) -> void:
	_time_s += delta
	while _is_breaking and _time_s >= BALANCE.get_brickwork_windup_s() + _blows * BALANCE.brickwork_blow_s:
		_take_blow()
	while not _lands_at_s.is_empty() and _time_s >= _lands_at_s[0]:
		_lands_at_s.remove_at(0)
		_land()
	for brick: Falling in _falling:
		_fall(brick, delta)
	_falling = _falling.filter(func(brick: Falling) -> bool: return not _rests(brick))
	if _falling.is_empty() and not _is_breaking and _lands_at_s.is_empty():
		set_physics_process(false)


## True once she can go through.
func is_open() -> bool:
	return _is_open


## What the lamp shines on, for somebody behind the brickwork or in the hall.
func light_corridor(is_seen_from_behind: bool) -> void:
	var from_hall: int = CORRIDOR_LAYER if _blows > 0 or _is_open else 0
	var layers: int = _lit_layers if is_seen_from_behind else from_hall
	# With every change the engine looks again for what the lamp shines on.
	if lamp.light_cull_mask != layers:
		lamp.light_cull_mask = layers


func _on_used(_user: Node3D) -> void:
	if _is_breaking or _is_open:
		return
	_is_breaking = true
	_break_it.enabled = false
	_time_s = 0.0
	set_physics_process(true)


## All parts are gone with the last blow, however many blows there are.
func _take_blow() -> void:
	var first: int = _parts_after(_blows)
	_blows += 1
	for part: int in range(first, _parts_after(_blows)):
		_part(PARTS[part]).hide()
		for brick: Falling in _bricks[part]:
			_falling.append(brick)
			_show_brick(brick)
	Sounds.play_at(_wall_sound, BREAK_SOUND)
	# From the middle of the hole.
	_lands_at_s.append(_time_s + sqrt(2.0 * (to_global(Vector3.ZERO).y + HEIGHT_M * 0.5 - _floor_y) / GRAVITY_M_S2))
	if _blows == 1:
		_dust.emitting = true
		fell.emit(to_global(Vector3.UP * HEIGHT_M * 0.5))
	if _blows >= BALANCE.brickwork_blows:
		_open()


func _parts_after(blows: int) -> int:
	return ceili(float(PARTS.size() * blows) / BALANCE.brickwork_blows)


func _open() -> void:
	_is_breaking = false
	_is_open = true
	_break_it.enabled = false
	_solid.process_mode = Node.PROCESS_MODE_DISABLED
	opened.emit()


## Everything is as it is long after the break, without a movement or a sound.
func _skip() -> void:
	for part: int in PARTS.size():
		_part(PARTS[part]).hide()
		for brick: Falling in _bricks[part]:
			brick.time_s = brick.needs_s
			brick.y = brick.to.y
			_show_brick(brick)
	_open()


func _part(name_of_part: StringName) -> MeshInstance3D:
	return $Model.find_child(name_of_part, true, false) as MeshInstance3D


# The bricks


## Every brick has its place in the wall, with the part that is around it, and its place in the heap.
func _lay_bricks() -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 1893
	var loose: AABB = _part(PARTS[0]).get_aabb()
	var lower: AABB = _part(PARTS[2]).get_aabb()
	var heap: Dictionary[Vector2i, int] = {}
	var count: int = 0
	for part: StringName in PARTS:
		_bricks.append([])
	for course: int in int(HEIGHT_M / BRICK.y):
		for column: int in 5:
			var x: float = -HALF_WIDTH_M + BRICK.x * (column + 0.5 + 0.5 * (course % 2))
			if x > HALF_WIDTH_M - BRICK.x * 0.3:
				continue
			var from: Vector3 = Vector3(x, BRICK.y * (course + 0.5), -DEPTH_M)
			var brick: Falling = Falling.new()
			brick.from = from
			brick.to = _place_in_heap(from.x, random, heap)
			brick.yaw = random.randf_range(-PI, PI) * 0.5
			brick.spin = Vector3(random.randf_range(0.6, 1.0), 0.0, random.randf_range(-0.4, 0.4)).normalized()
			brick.needs_s = sqrt(2.0 * (from.y - brick.to.y) / GRAVITY_M_S2)
			brick.y = from.y
			brick.length = random.randf_range(0.4, 0.7) if random.randi() % BREAKS_EVERY == 0 else 1.0
			var is_loose: bool = Rect2(loose.position.x, loose.position.y, loose.size.x, loose.size.y).has_point(Vector2(x, from.y))
			_bricks[0 if is_loose else (1 if from.y > lower.end.y - BRICK.y * 2.0 else 2)].append(brick)
			brick.number = count
			count += 1
	var shape: MeshInstance3D = _part(&"Brick")
	shape.hide()
	var many: MultiMesh = MultiMesh.new()
	many.transform_format = MultiMesh.TRANSFORM_3D
	many.mesh = shape.mesh
	many.instance_count = count
	for number: int in count:
		many.set_instance_transform(number, Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))
	_view.multimesh = many
	_view.material_override = shape.get_active_material(0)
	_view.custom_aabb = AABB(Vector3(-HEAP_M.x - 0.2, to_local(Vector3.ZERO).y, -0.4), Vector3(HEAP_M.x * 2.0 + 0.4, HEIGHT_M - to_local(Vector3.ZERO).y, HEAP_M.y + 0.8))


## Most of them lie close to the wall. Of a few places it takes the one with the least bricks.
func _place_in_heap(from_x: float, random: RandomNumberGenerator, heap: Dictionary[Vector2i, int]) -> Vector3:
	var best: Vector2 = Vector2.ZERO
	var fewest: int = HEAP_LAYERS + 1
	for attempt: int in PLACES_TRIED:
		var place: Vector2 = Vector2(
			clampf(from_x * 0.6 + random.randfn(0.0, HEAP_SPREAD_M.x), -HEAP_M.x, HEAP_M.x),
			minf(HEAP_FROM_WALL_M + absf(random.randfn(0.0, HEAP_SPREAD_M.y)), HEAP_M.y))
		var below: int = heap.get(Vector2i((place / HEAP_CELL_M).floor()), 0)
		if below < fewest:
			fewest = below
			best = place
	var cell: Vector2i = Vector2i((best / HEAP_CELL_M).floor())
	heap[cell] = heap.get(cell, 0) + 1
	var layer: int = mini(fewest, HEAP_LAYERS - 1)
	return Vector3(best.x, to_local(Vector3(0.0, _floor_y, 0.0)).y + BRICK.y * (layer + 0.42), best.y)


## It speeds up until it lands or meets the water, in which it sinks.
func _fall(brick: Falling, delta: float) -> void:
	brick.time_s += delta
	if to_global(Vector3.UP * brick.y).y > WaterSystem.get_height():
		brick.speed += GRAVITY_M_S2 * delta
	else:
		brick.is_wet = true
		brick.speed = lerpf(SINKS_M_S, brick.speed, exp(-WATER_SLOWS_PER_S * delta))
	brick.y -= brick.speed * delta
	if brick.y <= brick.to.y:
		brick.y = brick.to.y
		brick.speed *= -JUMPS
		if brick.is_wet or absf(brick.speed) < STOPS_BELOW_M_S:
			brick.speed = 0.0
			brick.time_s = maxf(brick.time_s, brick.needs_s)
	_show_brick(brick)


func _rests(brick: Falling) -> bool:
	return brick.speed == 0.0 and brick.time_s >= brick.needs_s and brick.y == brick.to.y


func _show_brick(brick: Falling) -> void:
	var share: float = minf(brick.time_s / brick.needs_s, 1.0)
	var turn: Basis = Basis(Vector3.UP, brick.yaw * share) * Basis(brick.spin, TAU * share)
	if share == 1.0:
		turn *= Basis.from_scale(Vector3(brick.length, 1.0, 1.0))
	# The blow drives it out of the wall before it falls.
	var place: Vector3 = brick.from.lerp(brick.to, 1.0 - pow(1.0 - share, 2.5))
	place.y = brick.y
	_view.multimesh.set_instance_transform(brick.number, Transform3D(turn, place))


## They reach the quay, or the water that stands on it. The dust and the spray come out for as long as
## bricks fall, so they are started only once.
func _land() -> void:
	var is_wet: bool = WaterSystem.get_height() > _floor_y
	Sounds.play_at(_floor_sound, SINK_SOUND if is_wet else LAND_SOUND)
	if is_wet:
		_spray.global_position.y = WaterSystem.get_height()
		_spray.emitting = true
	else:
		_dust_below.emitting = true


# The saved game


## What has begun to break cannot be stopped any more.
func _on_saving(save: SaveGame) -> void:
	if _is_breaking or _is_open:
		save.things_taken.append(SaveGame.name_of(self))


func _on_loaded(save: SaveGame) -> void:
	if SaveGame.name_of(self) in save.things_taken and not _is_breaking and not _is_open:
		_skip()
