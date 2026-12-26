class_name FeelerTraces
extends Node3D
## The water that feelers carry out of the water: a wet trail on the bed behind each that crawls,
## and drops that fly when one breaks out, leaps or falls back in. One node for all feelers of the
## level, its siblings. It changes nothing that they do.
##
## Both are drawn by one mesh each, whose shader works out where the vertices are. The script writes
## only where a piece of the trail lies and where a splash begins. While there is nothing to see, it
## draws nothing. The boxes of the meshes are no larger than what is seen, because the renderer lights
## a mesh with at most 8 lamps, those that reach its box.

## The same numbers as in the shaders.
const PIECES: int = 64
const SPLASHES: int = 4
const DROPS: int = 44
## How long a piece of the trail is.
const PIECE_M: float = 0.3
## So much of the way from the water on it still drips, and then the trail becomes thinner.
const DRIPS_M: float = 14.0
const LEAST_WET: float = 0.35
## A splash: how fast its fastest drops are and how wide it is.
const BREAKS_OUT: Vector2 = Vector2(3.6, 0.3)
const LEAPS: Vector2 = Vector2(2.6, 0.22)
const FALLS_IN: Vector2 = Vector2(2.2, 0.28)
## How far the meshes reach beyond the places that the script writes down.
const TRAIL_SPREADS_M: float = 0.4
const SPRAY_SPREADS_M: float = 1.6

const TRAIL: ShaderMaterial = preload("res://materials/feeler_trail.tres")
const SPRAY: ShaderMaterial = preload("res://materials/feeler_spray.tres")


## The trail of one feeler.
class Crawler:
	var feeler: Feeler
	## Where its last piece ended, or INF in the water, and which way it looked there.
	var last: Vector3 = Vector3.INF
	var last_way: Vector2
	## How far it has crawled since it left the water.
	var gone_m: float = 0.0


var _crawlers: Array[Crawler] = []
var _begins: PackedVector4Array = []
var _ends: PackedVector4Array = []
var _ways: PackedVector4Array = []
var _next_piece: int = 0
var _splashes: PackedVector4Array = []
var _throws: PackedVector4Array = []
var _next_splash: int = 0
var _time_s: float = 0.0
## Until then there is something to see.
var _trail_until_s: float = 0.0
var _spray_until_s: float = 0.0

@onready var _trail: MeshInstance3D = $Trail
@onready var _spray: MeshInstance3D = $Spray


func _ready() -> void:
	_begins.resize(PIECES)
	_ends.resize(PIECES)
	_ways.resize(PIECES)
	_splashes.resize(SPLASHES)
	_throws.resize(SPLASHES)
	_trail.mesh = _make_mesh(PIECES, 1)
	_spray.mesh = _make_mesh(SPLASHES, DROPS)
	_trail.visible = false
	_spray.visible = false
	for node: Node in get_parent().get_children():
		var feeler: Feeler = node as Feeler
		if feeler == null:
			continue
		var crawler: Crawler = Crawler.new()
		crawler.feeler = feeler
		_crawlers.append(crawler)
		feeler.came_out.connect(_on_came_out.bind(feeler))
		feeler.leapt.connect(_on_leapt.bind(feeler))
		feeler.strike_fell.connect(func(_has_struck: bool) -> void: _on_landed(feeler))
		feeler.got_in.connect(_on_landed.bind(feeler))
	QuestState.checkpoint_restored.connect(func(_stage: int, _place: Transform3D) -> void: clear())


func _physics_process(delta: float) -> void:
	_time_s += delta
	for crawler: Crawler in _crawlers:
		if is_instance_valid(crawler.feeler):
			_follow(crawler)
	_trail.visible = _time_s < _trail_until_s
	_spray.visible = _time_s < _spray_until_s
	if _trail.visible:
		TRAIL.set_shader_parameter(&"now", _time_s)
	if _spray.visible:
		SPRAY.set_shader_parameter(&"now", _time_s)


## How many pieces of a trail can be seen.
func count_pieces() -> int:
	var lasts_s: float = _lasts_s(TRAIL)
	var count: int = 0
	for index: int in PIECES:
		count += int(_ends[index].w > 0.0 and _time_s - _begins[index].w < lasts_s)
	return count


## Whether drops are in the air.
func is_spraying() -> bool:
	return _time_s < _spray_until_s


func clear() -> void:
	_ends.fill(Vector4.ZERO)
	_throws.fill(Vector4.ZERO)
	_trail_until_s = 0.0
	_spray_until_s = 0.0
	for crawler: Crawler in _crawlers:
		crawler.last = Vector3.INF
		crawler.gone_m = 0.0


func _follow(crawler: Crawler) -> void:
	var feeler: Feeler = crawler.feeler
	if not feeler.is_ashore() or feeler.is_dead():
		crawler.last = Vector3.INF
		crawler.gone_m = 0.0
		return
	if feeler.get_lift() > 0.0:
		return
	var place: Vector3 = feeler.global_position + Vector3.DOWN * Feeler.LIES_M
	var way: Vector2 = Vector2(-feeler.global_basis.z.x, -feeler.global_basis.z.z)
	if crawler.last != Vector3.INF:
		var piece_m: float = crawler.last.distance_to(place)
		if piece_m < PIECE_M:
			return
		crawler.gone_m += piece_m
		# After a leap there is a gap. The mark begins where it came down.
		if piece_m < PIECE_M * 2.0:
			_add_piece(crawler, place, way)
	crawler.last = place
	crawler.last_way = way


func _add_piece(crawler: Crawler, place: Vector3, way: Vector2) -> void:
	var wetness: float = maxf(1.0 - crawler.gone_m / DRIPS_M, LEAST_WET)
	_begins[_next_piece] = Vector4(crawler.last.x, crawler.last.y, crawler.last.z, _time_s)
	_ends[_next_piece] = Vector4(place.x, place.y, place.z, wetness)
	_ways[_next_piece] = Vector4(crawler.last_way.x, crawler.last_way.y, way.x, way.y)
	_next_piece = (_next_piece + 1) % PIECES
	var lasts_s: float = _lasts_s(TRAIL)
	_trail_until_s = _time_s + lasts_s
	var box: AABB = AABB(place, Vector3.ZERO)
	for index: int in PIECES:
		if _ends[index].w > 0.0 and _time_s - _begins[index].w < lasts_s:
			box = box.expand(Vector3(_begins[index].x, _begins[index].y, _begins[index].z))
	_trail.custom_aabb = box.grow(TRAIL_SPREADS_M)
	TRAIL.set_shader_parameter(&"begins", _begins)
	TRAIL.set_shader_parameter(&"ends", _ends)
	TRAIL.set_shader_parameter(&"ways", _ways)


func _add_splash(feeler: Feeler, size: Vector2, ahead: float) -> void:
	var way: Vector3 = -feeler.global_basis.z * ahead
	_splashes[_next_splash] = Vector4(
		feeler.global_position.x, WaterSystem.get_height_at(feeler.global_position), feeler.global_position.z, _time_s)
	_throws[_next_splash] = Vector4(way.x, way.z, size.x, size.y)
	_next_splash = (_next_splash + 1) % SPLASHES
	var lasts_s: float = _lasts_s(SPRAY)
	_spray_until_s = _time_s + lasts_s
	var box: AABB = AABB(feeler.global_position, Vector3.ZERO)
	for index: int in SPLASHES:
		if _throws[index].z > 0.0 and _time_s - _splashes[index].w < lasts_s:
			box = box.expand(Vector3(_splashes[index].x, _splashes[index].y, _splashes[index].z))
	_spray.custom_aabb = box.grow(SPRAY_SPREADS_M)
	SPRAY.set_shader_parameter(&"splashes", _splashes)
	SPRAY.set_shader_parameter(&"throws", _throws)


func _on_came_out(feeler: Feeler) -> void:
	_add_splash(feeler, BREAKS_OUT, 0.0 if feeler.is_rearing_up() else 1.0)


func _on_leapt(feeler: Feeler) -> void:
	if not feeler.is_ashore():
		_add_splash(feeler, LEAPS, 1.0)


func _on_landed(feeler: Feeler) -> void:
	if not feeler.is_ashore():
		_add_splash(feeler, FALLS_IN, 0.4)


## How long a mark can be seen. Both materials say so themselves.
static func _lasts_s(material: ShaderMaterial) -> float:
	return material.get_shader_parameter(&"lasts_s")


## So many flat pieces, each with its number in UV2: that of its group and its own.
static func _make_mesh(groups: int, each: int) -> ArrayMesh:
	var vertices: PackedVector3Array = []
	var corners: PackedVector2Array = []
	var numbers: PackedVector2Array = []
	var indices: PackedInt32Array = []
	for group: int in groups:
		for piece: int in each:
			var first: int = vertices.size()
			for corner: Vector2 in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN] as Array[Vector2]:
				vertices.append(Vector3.ZERO)
				corners.append(corner)
				numbers.append(Vector2(group, group * each + piece))
			indices.append_array([first, first + 1, first + 2, first, first + 2, first + 3])
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_TEX_UV] = corners
	arrays[Mesh.ARRAY_TEX_UV2] = numbers
	arrays[Mesh.ARRAY_INDEX] = indices
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh
