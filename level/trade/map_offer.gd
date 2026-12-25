class_name MapOffer
extends Interactable
## The board with the maps of Yurchyk. It stands beside him, and he says his lines himself:
## "sold" and "refused" tell him what has happened.
##
## The origin is on the floor below the middle, and the buyer stands on the side -z, where a
## figure with the same rotation looks. The board is solid, so the navigation is baked again when
## it has been put somewhere else.

## Somebody has bought a map. The player keeps it, see PlayerPurse.
signal sold(user: Node3D)

const BALANCE: Balance = preload("res://data/balance.tres")

const WOOD: Color = Color(0.23, 0.17, 0.12)
const PAPER: Color = Color(0.8, 0.72, 0.55)
const PENCIL: Color = Color(0.2, 0.17, 0.15)
const RED: Color = Color(0.68, 0.14, 0.09)
const BLUE: Color = Color(0.15, 0.34, 0.56)
## The board leans toward the buyer, who is at +z in the mesh. The scene turns it round.
const TILT_DEG: float = 24.0
const BOARD_Y: float = 0.9
## Where the maps lie on the board, and how they are turned: x, z, degrees.
const MAPS: Array[Vector3] = [
	Vector3(-0.2, -0.06, 8.0), Vector3(0.07, -0.09, -5.0), Vector3(0.24, 0.07, 14.0), Vector3(-0.07, 0.1, -11.0),
]

## One mesh with the colours in its corners, so that it is drawn at once.
static var _mesh: ArrayMesh

@onready var _view: MeshInstance3D = $View


func _ready() -> void:
	super()
	price = BALANCE.map_price_matches
	if _mesh == null:
		_mesh = _build_mesh()
	_view.mesh = _mesh
	used.connect(sold.emit)


static func _build_mesh() -> ArrayMesh:
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = PackedVector3Array()
	arrays[Mesh.ARRAY_NORMAL] = PackedVector3Array()
	arrays[Mesh.ARRAY_COLOR] = PackedColorArray()
	arrays[Mesh.ARRAY_INDEX] = PackedInt32Array()
	for x: float in [-0.3, 0.3]:
		_add_box(arrays, Transform3D(Basis.IDENTITY, Vector3(x, 0.42, 0.14)), Vector3(0.045, 0.84, 0.045), WOOD)
		_add_box(arrays, Transform3D(Basis.IDENTITY, Vector3(x, 0.5, -0.14)), Vector3(0.045, 1.0, 0.045), WOOD)
	for z: float in [-0.14, 0.14]:
		_add_box(arrays, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.3, z)), Vector3(0.6, 0.04, 0.03), WOOD)
	var top: Transform3D = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(TILT_DEG)), Vector3(0.0, BOARD_Y, 0.0))
	_add_box(arrays, top, Vector3(0.74, 0.025, 0.46), WOOD)
	# A ledge, so that nothing slides down.
	_add_box(arrays, top * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.02, 0.225)), Vector3(0.74, 0.03, 0.02), WOOD)
	for index: int in MAPS.size():
		var place: Vector3 = Vector3(MAPS[index].x, 0.015 + 0.004 * index, MAPS[index].y)
		_add_map(arrays, top * Transform3D(Basis(Vector3.UP, deg_to_rad(MAPS[index].z)), place))
	var mesh: ArrayMesh = ArrayMesh.new()
	mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return mesh


## A sheet with the canal, the hall and a way on it.
static func _add_map(arrays: Array, at: Transform3D) -> void:
	_add_box(arrays, at, Vector3(0.235, 0.003, 0.155), PAPER)
	var marks: Array[Array] = [
		[Vector2(0.0, 0.005), Vector2(0.2, 0.008), BLUE],
		[Vector2(-0.01, -0.03), Vector2(0.075, 0.003), PENCIL], [Vector2(-0.01, 0.035), Vector2(0.075, 0.003), PENCIL],
		[Vector2(-0.047, 0.002), Vector2(0.003, 0.066), PENCIL], [Vector2(0.027, 0.002), Vector2(0.003, 0.066), PENCIL],
		[Vector2(-0.075, 0.018), Vector2(0.045, 0.004), RED], [Vector2(0.06, 0.022), Vector2(0.06, 0.004), RED],
		[Vector2(-0.07, -0.058), Vector2(0.06, 0.007), PENCIL], [Vector2(0.075, -0.058), Vector2(0.05, 0.006), BLUE],
	]
	for mark: Array in marks:
		var middle: Vector2 = mark[0]
		var extent: Vector2 = mark[1]
		_add_box(arrays, at * Transform3D(Basis.IDENTITY, Vector3(middle.x, 0.002, middle.y)),
			Vector3(extent.x, 0.002, extent.y), mark[2] as Color)


static func _add_box(arrays: Array, at: Transform3D, extent: Vector3, color: Color) -> void:
	var box: BoxMesh = BoxMesh.new()
	box.size = extent
	var part: Array = box.get_mesh_arrays()
	var vertices: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var normals: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL]
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
	var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
	var first: int = vertices.size()
	for vertex: Vector3 in part[Mesh.ARRAY_VERTEX] as PackedVector3Array:
		vertices.append(at * vertex)
		colors.append(color)
	for normal: Vector3 in part[Mesh.ARRAY_NORMAL] as PackedVector3Array:
		normals.append(at.basis * normal)
	for index: int in part[Mesh.ARRAY_INDEX] as PackedInt32Array:
		indices.append(first + index)
	arrays[Mesh.ARRAY_VERTEX] = vertices
	arrays[Mesh.ARRAY_NORMAL] = normals
	arrays[Mesh.ARRAY_COLOR] = colors
	arrays[Mesh.ARRAY_INDEX] = indices
