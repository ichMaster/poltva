class_name NavigationPieces
extends RefCounted
## A baked mesh, taken apart into the pieces that hang together, with a navigation map of its
## own to find the nearest place on them. Call release() at the end.

const NOWHERE: Vector3 = Vector3.INF

var _vertices: PackedVector3Array
var _pieces: Array[Piece] = []
var _map: RID


class Piece:
	var polygons: Array[PackedInt32Array] = []
	var region: RID


func _init(mesh: NavigationMesh) -> void:
	_vertices = mesh.get_vertices()
	_map = NavigationServer3D.map_create()
	NavigationServer3D.map_set_cell_size(_map, mesh.cell_size)
	NavigationServer3D.map_set_cell_height(_map, mesh.cell_height)
	NavigationServer3D.map_set_use_edge_connections(_map, false)
	NavigationServer3D.map_set_use_async_iterations(_map, false)
	NavigationServer3D.map_set_active(_map, true)
	_split(mesh)
	for piece: Piece in _pieces:
		piece.region = NavigationServer3D.region_create()
		NavigationServer3D.region_set_use_async_iterations(piece.region, false)
		NavigationServer3D.region_set_navigation_mesh(piece.region, _to_mesh([piece], mesh))
		NavigationServer3D.region_set_map(piece.region, _map)
	NavigationServer3D.map_force_update(_map)


func release() -> void:
	for piece: Piece in _pieces:
		NavigationServer3D.free_rid(piece.region)
	NavigationServer3D.free_rid(_map)


func count() -> int:
	return _pieces.size()


## The nearest place on the mesh, or NOWHERE if it is farther away than this.
func find(place: Vector3, across_m: float, up_m: float) -> Vector3:
	if _pieces.is_empty():
		return NOWHERE
	var nearest: Vector3 = NavigationServer3D.map_get_closest_point(_map, place)
	var way: Vector3 = nearest - place
	if Vector2(way.x, way.z).length() > across_m or absf(way.y) > up_m:
		return NOWHERE
	return nearest


## The index of the piece that a place found before lies on.
func piece_at(place: Vector3) -> int:
	var region: RID = NavigationServer3D.map_get_closest_point_owner(_map, place)
	for index: int in _pieces.size():
		if _pieces[index].region == region:
			return index
	return -1


## Square metres, in plan.
func get_area(index: int) -> float:
	var area: float = 0.0
	for polygon: PackedInt32Array in _pieces[index].polygons:
		for corner: int in range(2, polygon.size()):
			var one: Vector3 = _vertices[polygon[corner - 1]] - _vertices[polygon[0]]
			var other: Vector3 = _vertices[polygon[corner]] - _vertices[polygon[0]]
			area += absf(one.x * other.z - one.z * other.x) * 0.5
	return area


func get_place(index: int) -> Vector3:
	return _vertices[_pieces[index].polygons[0][0]]


## The middle of every polygon of a piece.
func get_middles(index: int) -> PackedVector3Array:
	var middles: PackedVector3Array = []
	for polygon: PackedInt32Array in _pieces[index].polygons:
		var middle: Vector3 = Vector3.ZERO
		for corner: int in polygon:
			middle += _vertices[corner] / polygon.size()
		middles.append(middle)
	return middles


## One mesh of the pieces that are wanted, with the settings of `like`.
func join(wanted: Array[bool], like: NavigationMesh) -> NavigationMesh:
	var chosen: Array[Piece] = []
	for index: int in _pieces.size():
		if wanted[index]:
			chosen.append(_pieces[index])
	return _to_mesh(chosen, like)


func _split(mesh: NavigationMesh) -> void:
	# Two polygons hang together if they share an edge, as in the navigation map.
	var count_of_polygons: int = mesh.get_polygon_count()
	var parents: PackedInt32Array = range(count_of_polygons)
	var edges: Dictionary[Vector2i, int] = {}
	for index: int in count_of_polygons:
		var polygon: PackedInt32Array = mesh.get_polygon(index)
		for corner: int in polygon.size():
			var one: int = polygon[corner]
			var other: int = polygon[(corner + 1) % polygon.size()]
			var edge: Vector2i = Vector2i(mini(one, other), maxi(one, other))
			if edges.has(edge):
				parents[_root(parents, index)] = _root(parents, edges[edge])
			else:
				edges[edge] = index
	var piece_of_root: Dictionary[int, Piece] = {}
	for index: int in count_of_polygons:
		var root: int = _root(parents, index)
		if not piece_of_root.has(root):
			piece_of_root[root] = Piece.new()
			_pieces.append(piece_of_root[root])
		piece_of_root[root].polygons.append(mesh.get_polygon(index))


static func _root(parents: PackedInt32Array, index: int) -> int:
	while parents[index] != index:
		parents[index] = parents[parents[index]]
		index = parents[index]
	return index


func _to_mesh(pieces: Array[Piece], like: NavigationMesh) -> NavigationMesh:
	var mesh: NavigationMesh = NavigationMesh.new()
	mesh.cell_size = like.cell_size
	mesh.cell_height = like.cell_height
	mesh.agent_radius = like.agent_radius
	mesh.agent_height = like.agent_height
	mesh.agent_max_climb = like.agent_max_climb
	var vertices: PackedVector3Array = []
	var new_index: Dictionary[int, int] = {}
	for piece: Piece in pieces:
		for polygon: PackedInt32Array in piece.polygons:
			var moved: PackedInt32Array = []
			for corner: int in polygon:
				if not new_index.has(corner):
					new_index[corner] = vertices.size()
					vertices.append(_vertices[corner])
				moved.append(new_index[corner])
			mesh.add_polygon(moved)
	mesh.vertices = vertices
	return mesh
