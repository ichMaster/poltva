class_name DeepArea
extends RefCounted
## The places where a feeler can swim, on a grid of cells as in SwimArea, but limited to its
## zones and with a height for every cell: the surface, or below a ceiling that the water
## reaches. Beside such a ceiling the height rises to the surface as a slope.

const BALANCE: Balance = preload("res://data/balance.tres")
const NOT_FREE: float = -INF
const BESIDE: Array[Vector2i] = [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]

## The corner of the first cell.
var _origin: Vector3
var _cell_m: float
var _columns: int
var _rows: int
var _heights: PackedFloat32Array = []


## `bounds` is the space of the level, with its x and z on the grid of the cells.
func _init(source: NavigationSource, bounds: AABB, water_y: float, cell: float) -> void:
	var box: AABB = _get_box(source.feeler_zones, bounds, cell)
	var surface: SwimArea = _search(source, box, water_y, cell, BALANCE.feeler_depth_m)
	_origin = surface.origin
	_cell_m = cell
	_columns = surface.columns
	_rows = surface.rows
	_heights.resize(_columns * _rows)
	_heights.fill(NOT_FREE)
	_take_over(surface)
	for down: int in _find_dives(source, surface, water_y):
		_take_over(_search(source, box, water_y - down * cell, cell, BALANCE.stand_height_m))
	_lower_beside_ceilings(surface, water_y)


## Two triangles for every run of cells of one height in a row.
func get_faces() -> PackedVector3Array:
	var faces: PackedVector3Array = []
	for row: int in _rows:
		var column: int = 0
		while column < _columns:
			var first: int = column
			var height: float = _heights[row * _columns + first]
			while column < _columns and _heights[row * _columns + column] == height:
				column += 1
			if height != NOT_FREE:
				faces.append_array(SwimArea.faces_of(
					Vector3(_origin.x, height, _origin.z), _cell_m, row, first, column
				))
	return faces


## The lowest height of the cells around a corner of the baked mesh, which lies on a corner of
## the grid or, where the engine has straightened an edge, not far from the cells.
func get_height_near(place: Vector3) -> float:
	var corner: Vector2i = Vector2i(
		roundi((place.x - _origin.x) / _cell_m), roundi((place.z - _origin.z) / _cell_m)
	)
	var reach: int = 1
	while true:
		var lowest: float = INF
		for row: int in range(maxi(corner.y - reach, 0), mini(corner.y + reach, _rows)):
			for column: int in range(maxi(corner.x - reach, 0), mini(corner.x + reach, _columns)):
				var height: float = _heights[row * _columns + column]
				if height != NOT_FREE:
					lowest = minf(lowest, height)
		if lowest != INF or reach > maxi(_columns, _rows):
			return lowest
		reach += 1
	return INF


## The space of the zones in plan, on the grid of the whole level.
static func _get_box(zones: Array[AABB], bounds: AABB, cell: float) -> AABB:
	var outline: AABB = zones[0]
	for zone: AABB in zones:
		outline = outline.merge(zone)
	var from: Vector3 = ((outline.position - bounds.position) / cell).floor() * cell + bounds.position
	var to: Vector3 = ((outline.end - bounds.position) / cell).ceil() * cell + bounds.position
	return AABB(
		Vector3(from.x, bounds.position.y, from.z), Vector3(to.x - from.x, bounds.size.y, to.z - from.z)
	)


static func _search(source: NavigationSource, box: AABB, y: float, cell: float, depth: float) -> SwimArea:
	return SwimArea.new(
		source, box, y, cell, NavigationBaker.FEELER_RADIUS_M, depth, NavigationBaker.FEELER_AIR_M,
		source.feeler_zones
	)


func _take_over(area: SwimArea) -> void:
	for row: int in _rows:
		for column: int in _columns:
			if area.is_free(column, row) and _heights[row * _columns + column] == NOT_FREE:
				_heights[row * _columns + column] = area.origin.y


## How many cells below the surface a feeler gets through under the ceilings that the water
## reaches, the highest place first.
func _find_dives(source: NavigationSource, surface: SwimArea, water_y: float) -> PackedInt32Array:
	var deepest: int = roundi(NavigationBaker.FEELER_DIVE_M / _cell_m)
	var space: PhysicsDirectSpaceState3D = source.level.get_world_3d().direct_space_state
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
	ray.collision_mask = NavigationSource.GROUND_LAYERS
	ray.exclude = source.left_out
	var from_y: float = water_y - NavigationBaker.FEELER_DIVE_M
	var found: PackedInt32Array = []
	for row: int in _rows:
		for column: int in _columns:
			if surface.is_free(column, row) or not surface.is_within(column, row):
				continue
			ray.to = surface.middle_of(column, row) + Vector3.UP * NavigationBaker.FEELER_AIR_M
			ray.from = Vector3(ray.to.x, from_y, ray.to.z)
			var hit: Dictionary = space.intersect_ray(ray)
			if hit.is_empty():
				continue
			var way_down: float = ray.to.y - (hit["position"] as Vector3).y
			var cells: int = ceili((way_down - SwimArea.HAIR_M) / _cell_m)
			if cells < 1 or cells > deepest or found.has(cells):
				continue
			# A search takes time, so not where the floor is too near.
			ray.to.y = water_y - cells * _cell_m - BALANCE.stand_height_m
			if space.intersect_ray(ray).is_empty():
				found.append(cells)
	found.sort()
	return found


func _lower_beside_ceilings(surface: SwimArea, water_y: float) -> void:
	var rise: float = NavigationBaker.FEELER_RISE * _cell_m
	var to_visit: Array[Vector2i] = []
	for row: int in _rows:
		for column: int in _columns:
			var height: float = _heights[row * _columns + column]
			if height != NOT_FREE and height < water_y:
				to_visit.append(Vector2i(column, row))
	var lowered: Dictionary[Vector2i, bool] = {}
	while not to_visit.is_empty():
		var cell: Vector2i = to_visit.pop_back()
		var highest: float = _heights[cell.y * _columns + cell.x] + rise
		for step: Vector2i in BESIDE:
			var other: Vector2i = cell + step
			if other.x < 0 or other.y < 0 or other.x >= _columns or other.y >= _rows:
				continue
			# NOT_FREE is lower than everything, so such a cell stays as it is.
			if _heights[other.y * _columns + other.x] > highest + 0.001:
				_heights[other.y * _columns + other.x] = highest
				lowered[other] = true
				to_visit.append(other)
	# Something may stand below the surface that the feeler would have touched only down here.
	for cell: Vector2i in lowered:
		var height: float = _heights[cell.y * _columns + cell.x]
		if not surface.has_room(
			cell.x, cell.y, height - BALANCE.feeler_depth_m, height + NavigationBaker.FEELER_AIR_M - SwimArea.HAIR_M
		):
			_heights[cell.y * _columns + cell.x] = NOT_FREE
