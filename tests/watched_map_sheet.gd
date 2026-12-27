class_name WatchedMapSheet
extends MapSheet
## A sheet that notes what it draws.

var ways: Array[StringName] = []
var crosses: Array[Vector2] = []
var words: Array[String] = []
## The lines of the paper, each with its colour. Those of names and signs are not among them.
var lines: Array[PackedVector2Array] = []
var colors: Array[Color] = []
## The signs that are drawn, each with its place and its colour.
var signs: Array[Array] = []
## The places through which the waves go.
var waves: PackedVector2Array = []
## The walls that have earth behind them.
var earth: Array[PackedVector2Array] = []


func forget() -> void:
	ways.clear()
	crosses.clear()
	words.clear()
	lines.clear()
	colors.clear()
	signs.clear()
	waves.clear()
	earth.clear()


## The places of all red lines.
func get_red_points() -> PackedVector2Array:
	var points: PackedVector2Array = []
	for index: int in lines.size():
		if colors[index] == RED:
			points.append_array(lines[index])
	return points


func _draw_way(way: StringName) -> void:
	ways.append(way)
	super(way)


func _draw_cross(middle: Vector2, half: float) -> void:
	crosses.append(middle)
	super(middle, half)


func _draw_wave(points: PackedVector2Array) -> void:
	waves.append_array(points)
	super(points)


func _draw_earth(points: PackedVector2Array, side: float) -> void:
	earth.append(points)
	super(points, side)


func _draw_sign(sign_name: StringName, middle: Vector2, size: float, color: Color, width: float = 2.3) -> void:
	signs.append([sign_name, middle, color])
	super(sign_name, middle, size, color, width)


func _write(text: String, place: Vector2, height: float, color: Color) -> void:
	words.append(text)
	super(text, place, height, color)


func _line(points: PackedVector2Array, color: Color, width: float) -> void:
	lines.append(points)
	colors.append(color)
	super(points, color, width)
