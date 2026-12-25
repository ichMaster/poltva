class_name WallBrush
extends RefCounted
## Paints lines and letters on a flat wall: thin strips with uneven edges, like the marks on
## the wall of the hall that tools/blender/props/marks.py makes. The strips form one mesh with
## the colours in its vertices, for the material "paint".

## The strokes of the letters in a box 1 high and about 0.6 wide. Each stroke is a line of
## points, x to the right and y up.
const GLYPHS: Dictionary[String, Array] = {
	"2": [[Vector2(0.04, 0.78), Vector2(0.2, 1), Vector2(0.45, 0.95), Vector2(0.5, 0.7), Vector2(0.3, 0.38), Vector2(0.02, 0), Vector2(0.56, 0.02)]],
	"9": [[Vector2(0.48, 0.66), Vector2(0.2, 0.54), Vector2(0.08, 0.8), Vector2(0.3, 1), Vector2(0.5, 0.8), Vector2(0.46, 0.35), Vector2(0.2, 0)]],
	".": [[Vector2(0.1, 0), Vector2(0.17, 0.06)]],
	"I": [[Vector2(0.12, 0), Vector2(0.12, 1)]],
	"V": [[Vector2(0, 1), Vector2(0.26, 0), Vector2(0.52, 1)]],
	"Г": [[Vector2(0.06, 0), Vector2(0.06, 1), Vector2(0.48, 0.98)]],
	"Д": [[Vector2(0, -0.14), Vector2(0.02, 0.06), Vector2(0.58, 0.06), Vector2(0.6, -0.14)], [Vector2(0.12, 0.08), Vector2(0.24, 1), Vector2(0.48, 1), Vector2(0.48, 0.08)]],
	"Н": [[Vector2(0.04, 0), Vector2(0.04, 1)], [Vector2(0.5, 1), Vector2(0.5, 0)], [Vector2(0.05, 0.5), Vector2(0.49, 0.52)]],
	"О": [[Vector2(0.28, 1), Vector2(0.05, 0.78), Vector2(0.03, 0.3), Vector2(0.28, 0), Vector2(0.54, 0.28), Vector2(0.53, 0.75), Vector2(0.28, 1)]],
	"С": [[Vector2(0.5, 0.86), Vector2(0.28, 1), Vector2(0.05, 0.75), Vector2(0.04, 0.28), Vector2(0.26, 0), Vector2(0.5, 0.12)]],
	"Ь": [[Vector2(0.05, 1), Vector2(0.05, 0), Vector2(0.42, 0.06), Vector2(0.46, 0.4), Vector2(0.06, 0.52)]],
	"І": [[Vector2(0.12, 0), Vector2(0.12, 1)]],
}
## From one letter to the next, in heights of the letter.
const ADVANCE: float = 0.74
const NARROW: Dictionary[String, float] = {".": 0.3, "I": 0.36, "І": 0.36, "Г": 0.6, "Ь": 0.66}
## How much the colour changes along a stroke.
const TINT: float = 0.1
## Strokes that cross each other lie on layers of their own.
const LAYER_M: float = 0.0004
const LAYERS: int = 8

## Where the strokes come: they are given in metres on the wall, x to the right for somebody who
## faces it and y up, and z of the frame leads out of the wall.
var frame: Transform3D

var _random: RandomNumberGenerator = RandomNumberGenerator.new()
var _tool: SurfaceTool = SurfaceTool.new()
var _layer: int = 0


func _init(on_frame: Transform3D, random_seed: int) -> void:
	frame = on_frame
	_random.seed = random_seed
	_tool.begin(Mesh.PRIMITIVE_TRIANGLES)


## A brush stroke along the points. "rough" is how uneven its edges are, as a share of the width.
func stroke(points: PackedVector2Array, width: float, color: Color, step: float = 0.03, rough: float = 0.18) -> void:
	var dense: PackedVector2Array = []
	for index: int in points.size() - 1:
		var pieces: int = maxi(1, roundi(points[index].distance_to(points[index + 1]) / step))
		for piece: int in pieces:
			dense.append(points[index].lerp(points[index + 1], float(piece) / pieces))
	dense.append(points[-1])
	var height: float = LAYER_M * (_layer % LAYERS)
	_layer += 1
	var left: PackedVector2Array = []
	var right: PackedVector2Array = []
	var colors: PackedColorArray = []
	for index: int in dense.size():
		var along: Vector2 = dense[mini(index + 1, dense.size() - 1)] - dense[maxi(index - 1, 0)]
		var aside: Vector2 = along.normalized().orthogonal() * width * 0.5
		# The brush is put down and lifted at the ends.
		if index == 0 or index == dense.size() - 1:
			aside *= 0.7
		left.append(dense[index] + aside * (1.0 + _random.randf_range(-rough, rough)))
		right.append(dense[index] - aside * (1.0 + _random.randf_range(-rough, rough)))
		colors.append((color * (1.0 + _random.randf_range(-TINT, TINT))).srgb_to_linear())
	for index: int in dense.size() - 1:
		_add_triangle([left[index], left[index + 1], right[index]], [colors[index], colors[index + 1], colors[index]], height)
		_add_triangle([right[index], left[index + 1], right[index + 1]], [colors[index], colors[index + 1], colors[index + 1]], height)


## Letters from the point at their lower left to the right.
func write(words: String, from: Vector2, height: float, color: Color, width: float) -> void:
	var at: Vector2 = from
	for letter: String in words:
		var tilt: float = _random.randf_range(-0.05, 0.05)
		var up: float = _random.randf_range(-0.04, 0.04) * height
		for line: Array in GLYPHS.get(letter, []) as Array:
			var points: PackedVector2Array = []
			for point: Vector2 in line:
				points.append(at + Vector2((point.x + tilt * point.y) * height, up + point.y * height))
			stroke(points, width, color)
		at.x += NARROW.get(letter, ADVANCE) * height


## The length of a word, in heights of its letters.
static func length_of(words: String) -> float:
	var sum: float = 0.0
	for letter: String in words:
		sum += NARROW.get(letter, ADVANCE)
	return sum


## All strokes so far as a mesh, and nothing can be added any more.
func finish() -> ArrayMesh:
	return _tool.commit()


func _add_triangle(points: PackedVector2Array, colors: PackedColorArray, height: float) -> void:
	# In a sharp corner a piece of the strip folds over. It still has to face out of the wall.
	var turn: float = (points[1] - points[0]).cross(points[2] - points[0])
	var order: PackedInt32Array = [0, 1, 2] if turn < 0.0 else [0, 2, 1]
	for index: int in order:
		_tool.set_color(colors[index])
		_tool.set_normal(frame.basis.z)
		_tool.add_vertex(frame * Vector3(points[index].x, points[index].y, height))
