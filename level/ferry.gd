class_name Ferry
extends Node3D
## The boat in the canal. It follows the water down to the bed, and its hull is solid and
## carries whoever stands in it. At the working level, while the water stands still, it crosses
## between its two berths: E on board, or E at the jetty that it is not at.
## The mesh is in models/hall_props.glb; the places and sizes are in level/hall_layout.json.

const BALANCE: Balance = preload("res://data/balance.tres")
const BOAT: String = "Boat"
const MOORING_ROPES: Array[String] = ["MooringRopes_1", "MooringRopes_2"]

## The hull seen from above, from end to end: x is the place along the boat in shares of half
## its length, y the half width in shares of the greatest one. It must stay convex.
const OUTLINE: Array[Vector2] = [
	Vector2(-1.0, 0.47), Vector2(-0.8, 0.76), Vector2(-0.45, 1.0),
	Vector2(0.45, 1.0), Vector2(0.8, 0.76), Vector2(1.0, 0.47),
]
const HULL_BOTTOM_Y: float = -0.16
const WALL_M: float = 0.06
## Inside, the hull rises to the gunwale as a slope that can be walked, so that one gets out
## over the thin wall and the gap to the jetty without a step.
const INNER_SLOPE_DEGREES: float = 38.0

## How far the boat's water line stays above the canal bed when the boat lies on it.
@export var boat_draught_m: float = 0.15

var _boat: MeshInstance3D
var _ropes: Array[MeshInstance3D] = []
## The middle of the boat at each berth, x and z.
var _berths: Array[Vector2] = []
var _lowest_y: float
## The berth that the boat lies at or crosses to, 0 or 1.
var _berth: int = 0
## The time of the crossing as a share: 0 at the first berth, 1 at the second.
var _progress: float = 0.0

@onready var _hull: AnimatableBody3D = $Hull
@onready var _on_board: Area3D = $Hull/OnBoard
@onready var _cross: Interactable = $Hull/Cross
@onready var _calls: Array[Interactable] = [$CallToFirstBerth, $CallToSecondBerth]


func _ready() -> void:
	set_physics_process(false)


## Takes the boat and its ropes out of the models of the hall. The hall calls this once the
## models have their materials.
func begin(hall: Node3D) -> void:
	_boat = hall.find_child(BOAT, true, false) as MeshInstance3D
	assert(_boat != null, "Ferry: hall_props.glb has no mesh \"%s\"" % BOAT)
	MaterialLibrary.let_move(_boat)
	for rope_name: String in MOORING_ROPES:
		var rope: MeshInstance3D = hall.find_child(rope_name, true, false) as MeshInstance3D
		assert(rope != null, "Ferry: hall_props.glb has no mesh \"%s\"" % rope_name)
		MaterialLibrary.let_move(rope)
		_ropes.append(rope)
	_lowest_y = float(HallLayout.section("hall")["canal_bed_y"]) + boat_draught_m
	_find_berths()
	_build_hull()
	_cross.used.connect(func(_user: Node3D) -> void: _go_to(1 - _berth))
	for index: int in _calls.size():
		_calls[index].used.connect(func(_user: Node3D) -> void: _go_to(index))
	_on_board.body_entered.connect(func(_body: Node3D) -> void: _update_offers())
	_on_board.body_exited.connect(func(_body: Node3D) -> void: _update_offers())
	WaterSystem.water_state_changed.connect(_on_water_state_changed)
	WaterSystem.water_level_changed.connect(_on_water_level_changed)
	_place_boat()
	_update_offers()


func is_crossing() -> bool:
	return _progress != float(_berth)


func _physics_process(delta: float) -> void:
	_progress = move_toward(_progress, float(_berth), delta / BALANCE.ferry_crossing_s)
	_place_boat()
	if not is_crossing():
		_arrive()


## Where the boat is after a share of the way from the first berth to the second, x and z.
## This is the only place that knows the form of the way.
func _way_at(share: float) -> Vector2:
	return _berths[0].lerp(_berths[1], share)


## Reads the berths and puts the call over the jetty of each one.
func _find_berths() -> void:
	var sizes: Dictionary = HallLayout.section("ferry")
	var wall_x: float = HallLayout.section("hall")["canal_half_width"]
	for berth: Array in sizes["berths"]:
		var place: Vector2 = Vector2(float(berth[0]), float(berth[1]))
		var on_jetty: Interactable = _calls[_berths.size()]
		on_jetty.position.x = signf(place.x) * (wall_x + float(sizes["jetty_end_x"])) * 0.5
		on_jetty.position.z = place.y
		_berths.append(place)


func _go_to(berth: int) -> void:
	_berth = berth
	set_physics_process(true)
	_update_offers()


func _arrive() -> void:
	set_physics_process(false)
	_update_offers()


func _place_boat() -> void:
	var point: Vector2 = _way_at(smoothstep(0.0, 1.0, _progress))
	var place: Vector3 = Vector3(point.x, maxf(WaterSystem.get_height(), _lowest_y), point.y)
	_boat.global_position = place
	_hull.global_position = place
	for index: int in _ropes.size():
		_ropes[index].visible = _progress == float(index)
		_ropes[index].global_position.y = place.y


## The water goes on for some ticks after the level has left the tree, before it is freed.
func _on_water_state_changed(_state: WaterSystem.State) -> void:
	if not is_inside_tree():
		return
	if not WaterSystem.is_moving() and is_crossing():
		# The water was put there at once, so the boat takes its last place at once too.
		_progress = float(_berth)
		_arrive()
	_update_offers()


func _on_water_level_changed(_height: float) -> void:
	if not is_inside_tree():
		return
	_place_boat()
	if not WaterSystem.is_moving():
		_update_offers()


func _update_offers() -> void:
	var can_start: bool = (WaterSystem.get_state() == WaterSystem.State.WORKING
			and not WaterSystem.is_moving() and not is_crossing())
	_cross.enabled = can_start and _on_board.has_overlapping_bodies()
	for index: int in _calls.size():
		_calls[index].enabled = can_start and _berth != index


## Builds the solid hull around the origin, the water line in the middle of the boat.
func _build_hull() -> void:
	var sizes: Dictionary = HallLayout.section("ferry")
	var half_length: float = float(sizes["boat_length"]) * 0.5
	var half_width: float = sizes["boat_half_width"]
	var floor_y: float = sizes["floor_above_water"]
	var top_y: float = sizes["gunwale_above_water"]
	var slope_m: float = (top_y - floor_y) / tan(deg_to_rad(INNER_SLOPE_DEGREES))
	var slab: PackedVector3Array = PackedVector3Array()
	for station: Vector2 in OUTLINE:
		for side: float in [-1.0, 1.0]:
			for y: float in [HULL_BOTTOM_Y, floor_y]:
				slab.append(Vector3(side * station.y * half_width, y, station.x * half_length))
	_add_shape(slab)
	for index: int in range(1, OUTLINE.size()):
		for side: float in [-1.0, 1.0]:
			var wall: PackedVector3Array = PackedVector3Array()
			for station: Vector2 in [OUTLINE[index - 1], OUTLINE[index]]:
				var outside: float = station.y * half_width
				var z: float = station.x * half_length
				wall.append(Vector3(side * outside, floor_y, z))
				wall.append(Vector3(side * outside, top_y, z))
				wall.append(Vector3(side * (outside - WALL_M), top_y, z))
				wall.append(Vector3(side * (outside - WALL_M - slope_m), floor_y, z))
			_add_shape(wall)
	for end: Vector2 in [OUTLINE[0], OUTLINE[-1]]:
		var wall: PackedVector3Array = PackedVector3Array()
		for z: float in [end.x * half_length, end.x * (half_length - WALL_M)]:
			for side: float in [-1.0, 1.0]:
				for y: float in [floor_y, top_y]:
					wall.append(Vector3(side * end.y * half_width, y, z))
		_add_shape(wall)
	var room: BoxShape3D = BoxShape3D.new()
	# Whoever has the middle of the body over the hull is on board.
	room.size = Vector3(2.0 * (half_width - BALANCE.body_radius_m), 1.0, 2.0 * (half_length - BALANCE.body_radius_m))
	var room_shape: CollisionShape3D = CollisionShape3D.new()
	room_shape.shape = room
	room_shape.position.y = floor_y + 0.6
	_on_board.add_child(room_shape)


func _add_shape(points: PackedVector3Array) -> void:
	var convex: ConvexPolygonShape3D = ConvexPolygonShape3D.new()
	convex.points = points
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.shape = convex
	_hull.add_child(shape)
