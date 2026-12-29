class_name WatchedMapSheet
extends MapSheet
## A sheet that notes what it draws.

var ways: Array[StringName] = []
var crosses: Array[Vector2] = []
var words: Array[String] = []
## Every name as it is written: the text, its place, its height, its colour and the strokes of its letters.
var written: Array[Array] = []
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
	written.clear()
	lines.clear()
	colors.clear()
	signs.clear()
	waves.clear()
	earth.clear()


## All that is drawn with its colours, as one number. The random numbers that the lines take are in it as well.
func get_fingerprint() -> int:
	return hash([lines, colors, signs, waves, earth, crosses, written, _random.state])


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
	# The same random numbers as the ones with which it is drawn.
	var same: RandomNumberGenerator = RandomNumberGenerator.new()
	same.seed = _random.seed
	same.state = _random.state
	var strokes: Array[PackedVector2Array] = MapLetters.write(text, height, same)
	for index: int in strokes.size():
		strokes[index] = Transform2D(0.0, place) * strokes[index]
	written.append([text, place, height, color, strokes])
	super(text, place, height, color)


func _line(points: PackedVector2Array, color: Color, width: float) -> void:
	lines.append(points)
	colors.append(color)
	super(points, color, width)
