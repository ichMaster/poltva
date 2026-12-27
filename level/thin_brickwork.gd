class_name ThinBrickwork
extends Node3D
## The thin brickwork that closes the corridor behind zone 5 toward the hall. From the hall it is one
## more old opening that has been bricked up, behind a sailcloth. From the corridor one sees that the
## bricks are new and that there is only one layer of them, and one hears the people and the water of the
## hall through it (Ambience). Nothing says that it can be broken.
##
## Every blow of her wrench knocks out one part of the model, and the last one opens the way for good, also
## after a failure and in a loaded game: a drop into the hall. A brickwork that still closes the way is whole
## again in a loaded game: she always has the wrench, so that shuts nobody in.
##
## The origin is the middle of the sill in the face of the wall, and the hall lies on the side of +z. The
## bricks of each part fall on their own: that is only seen, so they hurt nobody and nobody walks around
## them, and they come to rest close to the wall. The first ones tear down the sailcloth.

## The first bricks fall into the hall. "place" is the hole that they leave.
signal fell(place: Vector3)
## Now one can go through.
signal opened

const BALANCE: Balance = preload("res://data/balance.tres")
## Whoever looks up when something falls listens to the nodes of this group.
const FALLS: StringName = &"falls"
## By this group Ambience finds the brickwork.
const GROUP: StringName = &"thin_brickwork"
const BREAK_SOUND: StringName = &"brickwork_break"
const LAND_SOUND: StringName = &"bricks_land"
const SINK_SOUND: StringName = &"bricks_sink"
const PARTS: Array[StringName] = [&"Blow1", &"Blow2", &"Blow3"]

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
## How far the sailcloth hangs down. When only so much of it is left above the ground, it lies there.
const CLOTH_M: float = 2.6
const CLOTH_LIES_M: float = 0.3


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
var _is_open: bool = false
var _floor_y: float = float(HallLayout.section("hall")["quay_y"])
var _cloth_falls: bool = false
var _cloth_m_s: float = 0.0
## When the bricks of a blow are heard down there.
var _lands_at_s: PackedFloat32Array = []

@onready var _solid: Block = $Solid
## Takes the place of Solid with the first blow. What stuck in the wall falls down then, see Harpoon, and
## PlayerWeapons keeps the gun lowered before it, because the hall is seen through the hole.
@onready var _remains: Block = $Remains
@onready var _view: MultiMeshInstance3D = $Bricks
## One for each blow, so that the dust of the one before stays in the air.
@onready var _dusts: Array[CPUParticles3D] = [$Dust]
@onready var _dust_below: CPUParticles3D = $DustBelow
@onready var _spray: CPUParticles3D = $Spray
@onready var _wall_sound: AudioStreamPlayer3D = $WallSound
@onready var _floor_sound: AudioStreamPlayer3D = $FloorSound


func _enter_tree() -> void:
	add_to_group(FALLS)
	add_to_group(GROUP)


func _ready() -> void:
	Sounds.load_early([BREAK_SOUND, LAND_SOUND, SINK_SOUND])
	_part(&"ClothFallen").hide()
	for blow: int in BALANCE.brickwork_blows - 1:
		_dusts.append(_dusts[0].duplicate() as CPUParticles3D)
		add_child(_dusts[-1])
	_solid.struck.connect(_take_blow)
	_remains.struck.connect(_take_blow)
	QuestState.saving.connect(_on_saving)
	QuestState.loaded.connect(_on_loaded)
	_lay_bricks()
	set_physics_process(false)


func _physics_process(delta: float) -> void:
	_time_s += delta
	while not _lands_at_s.is_empty() and _time_s >= _lands_at_s[0]:
		_lands_at_s.remove_at(0)
		_land()
	for brick: Falling in _falling:
		_fall(brick, delta)
	_falling = _falling.filter(func(brick: Falling) -> bool: return not _rests(brick))
	if _cloth_falls:
		_drop_cloth(delta)
	if _falling.is_empty() and not _cloth_falls and _lands_at_s.is_empty():
		set_physics_process(false)


## True once she can go through.
func is_open() -> bool:
	return _is_open


## How much of it is gone: 0 while it stands whole, 1 when the way is open.
func get_open_share() -> float:
	return minf(float(_blows) / BALANCE.brickwork_blows, 1.0) if not _is_open else 1.0


## A blow of her wrench has landed on it. All parts are gone with the last one, however many blows there are.
func _take_blow() -> void:
	if _is_open:
		return
	if _falling.is_empty() and _lands_at_s.is_empty():
		_time_s = 0.0
	var first: int = _parts_after(_blows)
	_blows += 1
	for part: int in range(first, _parts_after(_blows)):
		_part(PARTS[part]).hide()
		for brick: Falling in _bricks[part]:
			_falling.append(brick)
			_show_brick(brick)
	set_physics_process(true)
	Sounds.play_at(_wall_sound, BREAK_SOUND)
	# From the middle of the hole.
	_lands_at_s.append(_time_s + sqrt(2.0 * (to_global(Vector3.ZERO).y + HEIGHT_M * 0.5 - _floor_y) / GRAVITY_M_S2))
	_dusts[_blows % _dusts.size()].emitting = true
	if _blows == 1:
		_cloth_falls = true
		_solid.process_mode = Node.PROCESS_MODE_DISABLED
		_remains.process_mode = Node.PROCESS_MODE_INHERIT
		fell.emit(to_global(Vector3.UP * HEIGHT_M * 0.5))
	if _blows >= BALANCE.brickwork_blows:
		_open()


func _parts_after(blows: int) -> int:
	return ceili(float(PARTS.size() * blows) / BALANCE.brickwork_blows)


func _open() -> void:
	_is_open = true
	_solid.process_mode = Node.PROCESS_MODE_DISABLED
	_remains.process_mode = Node.PROCESS_MODE_DISABLED
	opened.emit()


## Everything is as it is long after the break, without a movement or a sound.
func _skip() -> void:
	for part: int in PARTS.size():
		_part(PARTS[part]).hide()
		for brick: Falling in _bricks[part]:
			brick.time_s = brick.needs_s
			brick.y = brick.to.y
			_show_brick(brick)
	_lay_cloth()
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


## The sailcloth falls from its pole. It folds up on the quay or on the water.
func _drop_cloth(delta: float) -> void:
	var cloth: MeshInstance3D = _part(&"Cloth")
	_cloth_m_s += GRAVITY_M_S2 * delta
	cloth.position.y -= _cloth_m_s * delta
	var left_m: float = cloth.global_position.y - maxf(_floor_y, WaterSystem.get_height())
	cloth.scale.y = clampf(left_m / CLOTH_M, 0.05, 1.0)
	if left_m <= CLOTH_LIES_M:
		_lay_cloth()


func _lay_cloth() -> void:
	_cloth_falls = false
	_part(&"Cloth").hide()
	_part(&"ClothFallen").show()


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


func _on_saving(save: SaveGame) -> void:
	if _is_open:
		save.things_taken.append(SaveGame.name_of(self))


func _on_loaded(save: SaveGame) -> void:
	if SaveGame.name_of(self) in save.things_taken and not _is_open:
		_skip()
