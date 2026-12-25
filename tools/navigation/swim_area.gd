class_name SwimArea
extends RefCounted
## The places on the surface of the water where somebody can swim, as a grid of cells. The
## middle of such a cell has deep water and enough air in the whole radius of a swimmer, and
## a floor somewhere below: outside the level there is none.

const BLOCKED: int = 0
const FREE: int = 1
## The area is searched in squares of this many cells, which are halved where they are not free.
const TILE_CELLS: int = 32
## Under a floor at exactly this depth one can still stand, above it one swims.
const HAIR_M: float = 0.01

## The corner of the first cell, on the surface.
var origin: Vector3
var cell_m: float
var columns: int
var rows: int

var _cells: PackedByteArray = []
var _space: PhysicsDirectSpaceState3D
var _radius_m: float
var _bottom_y: float
var _within: Array[AABB]
var _shapes: Dictionary[int, Shape3D] = {}
var _shape_query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
var _ray_query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()


## `bounds` is the space of the level, with its x and z on the grid of the cells. `within` are
## the outlines in plan that the area is limited to; without any it is not limited.
func _init(
	source: NavigationSource, bounds: AABB, water_y: float, cell: float, radius: float, depth: float,
	air: float, within: Array[AABB] = []
) -> void:
	origin = Vector3(bounds.position.x, water_y, bounds.position.z)
	cell_m = cell
	_radius_m = radius
	_bottom_y = bounds.position.y - 1.0
	_within = within
	columns = roundi(bounds.size.x / cell)
	rows = roundi(bounds.size.z / cell)
	_cells.resize(columns * rows)
	if water_y - depth <= bounds.position.y:
		return
	_space = source.level.get_world_3d().direct_space_state
	_shape_query.collision_mask = NavigationSource.GROUND_LAYERS
	_shape_query.exclude = source.left_out
	_ray_query.collision_mask = NavigationSource.GROUND_LAYERS
	_ray_query.exclude = source.left_out
	for row: int in range(0, rows, TILE_CELLS):
		for column: int in range(0, columns, TILE_CELLS):
			_search(column, row, TILE_CELLS, water_y - depth - HAIR_M, water_y + air - HAIR_M)


func is_free(column: int, row: int) -> bool:
	if column < 0 or row < 0 or column >= columns or row >= rows:
		return false
	return _cells[row * columns + column] == FREE


func middle_of(column: int, row: int) -> Vector3:
	return origin + Vector3(column + 0.5, 0.0, row + 0.5) * cell_m


## Two triangles for every run of free cells in a row.
func get_faces() -> PackedVector3Array:
	var faces: PackedVector3Array = []
	for row: int in rows:
		var column: int = 0
		while column < columns:
			var first: int = column
			while is_free(column, row):
				column += 1
			if column > first:
				faces.append_array(faces_of(origin, cell_m, row, first, column))
			column += 1
	return faces


## Two triangles for the cells of a row from the first one up to the one before the last.
static func faces_of(corner: Vector3, cell: float, row: int, first: int, last: int) -> PackedVector3Array:
	# Inside its cells, so that rounding never adds the cells beside them.
	var near: Vector3 = corner + Vector3(first + 0.2, 0.0, row + 0.2) * cell
	var far: Vector3 = corner + Vector3(last - 0.2, 0.0, row + 0.8) * cell
	var right: Vector3 = Vector3(far.x, near.y, near.z)
	var left: Vector3 = Vector3(near.x, near.y, far.z)
	return [near, right, far, near, far, left]


## The middle of every free cell beside one that is not free.
func get_edge() -> PackedVector3Array:
	var edge: PackedVector3Array = []
	for row: int in rows:
		for column: int in columns:
			if is_free(column, row) and not (
				is_free(column - 1, row) and is_free(column + 1, row)
				and is_free(column, row - 1) and is_free(column, row + 1)
			):
				edge.append(middle_of(column, row))
	return edge


## If a body of the radius fits into the space above a cell between these heights.
func has_room(column: int, row: int, from_y: float, to_y: float) -> bool:
	var body: CylinderShape3D = CylinderShape3D.new()
	body.radius = _radius_m
	body.height = to_y - from_y
	var middle: Vector3 = middle_of(column, row)
	return _is_empty(body, Vector3(middle.x, (from_y + to_y) * 0.5, middle.z))


## If the middle of any cell of the square lies in one of the outlines.
func is_within(column: int, row: int, size: int = 1) -> bool:
	if _within.is_empty():
		return true
	var first: Vector3 = middle_of(column, row)
	var last: Vector3 = middle_of(column + size - 1, row + size - 1)
	for outline: AABB in _within:
		if (
			last.x > outline.position.x - HAIR_M and first.x < outline.end.x + HAIR_M
			and last.z > outline.position.z - HAIR_M and first.z < outline.end.z + HAIR_M
		):
			return true
	return false


func _search(column: int, row: int, size: int, from_y: float, to_y: float) -> void:
	if column >= columns or row >= rows or not is_within(column, row, size):
		return
	if _is_square_empty(column, row, size, from_y, to_y):
		for free_row: int in range(row, mini(row + size, rows)):
			for free_column: int in range(column, mini(column + size, columns)):
				if is_within(free_column, free_row) and _has_floor(free_column, free_row, from_y):
					_cells[free_row * columns + free_column] = FREE
	elif size > 1:
		var half: int = size >> 1
		for part: Vector2i in [Vector2i.ZERO, Vector2i.RIGHT, Vector2i.DOWN, Vector2i.ONE]:
			_search(column + part.x * half, row + part.y * half, half, from_y, to_y)


## If nothing solid is within the radius of any cell of the square.
func _is_square_empty(column: int, row: int, size: int, from_y: float, to_y: float) -> bool:
	if not _shapes.has(size):
		if size == 1:
			var round_one: CylinderShape3D = CylinderShape3D.new()
			round_one.radius = _radius_m
			round_one.height = to_y - from_y
			_shapes[size] = round_one
		else:
			var square: BoxShape3D = BoxShape3D.new()
			var side: float = (size - 1) * cell_m + _radius_m * 2.0
			square.size = Vector3(side, to_y - from_y, side)
			_shapes[size] = square
	var middle: Vector3 = origin + Vector3(column + size * 0.5, 0.0, row + size * 0.5) * cell_m
	middle.y = (from_y + to_y) * 0.5
	return _is_empty(_shapes[size], middle)


func _is_empty(shape: Shape3D, middle: Vector3) -> bool:
	_shape_query.shape = shape
	_shape_query.transform = Transform3D(Basis.IDENTITY, middle)
	return _space.intersect_shape(_shape_query, 1).is_empty()


func _has_floor(column: int, row: int, from_y: float) -> bool:
	_ray_query.from = middle_of(column, row)
	_ray_query.from.y = from_y
	_ray_query.to = Vector3(_ray_query.from.x, _bottom_y, _ray_query.from.z)
	return not _space.intersect_ray(_ray_query).is_empty()
