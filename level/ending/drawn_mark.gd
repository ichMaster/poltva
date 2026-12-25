class_name DrawnMark
extends MeshInstance3D
## Strokes of paint on a wall that come one after another before the eyes of the player: the mesh
## of a WallBrush, of which only the beginning is shown. The brush keeps its strokes in the order
## in which they were painted, so a longer beginning looks like a hand that goes on.

## The brush makes two triangles for each short piece of a stroke.
const PIECE_CORNERS: int = 6

var _points: PackedVector3Array
var _normals: PackedVector3Array
var _colors: PackedColorArray
var _shown: int = 0


## Takes the finished strokes and shows nothing of them yet.
func take(strokes: ArrayMesh) -> void:
	var arrays: Array = strokes.surface_get_arrays(0)
	_points = arrays[Mesh.ARRAY_VERTEX]
	_normals = arrays[Mesh.ARRAY_NORMAL]
	_colors = arrays[Mesh.ARRAY_COLOR]
	_shown = 0
	mesh = ArrayMesh.new()


## Shows the strokes up to this share of their pieces, from 0 to 1.
func show_share(share: float) -> void:
	var corners: int = roundi(clampf(share, 0.0, 1.0) * _points.size() / PIECE_CORNERS) * PIECE_CORNERS
	if corners == _shown:
		return
	_shown = corners
	var strokes: ArrayMesh = mesh as ArrayMesh
	strokes.clear_surfaces()
	if corners == 0:
		return
	var arrays: Array = []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = _points.slice(0, corners)
	arrays[Mesh.ARRAY_NORMAL] = _normals.slice(0, corners)
	arrays[Mesh.ARRAY_COLOR] = _colors.slice(0, corners)
	strokes.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
