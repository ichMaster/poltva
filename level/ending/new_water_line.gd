class_name NewWaterLine
extends Node3D
## The water line of this night on the wall with the marks of the children, painted like the old
## ones: a bold line across the wall and its date. After the truth it lies as high as the water has stood in the
## hall, far above the highest old one, and after the silence exactly on that, with the date of this night beside the
## old date.
##
## The old marks are in models/hall_props.glb, made by tools/blender/props/marks.py. The wall and
## the height of its highest mark are in level/hall_layout.json.

const BALANCE: Balance = preload("res://data/balance.tres")
const SOUND: StringName = &"chalk_line"
const PAINT: ShaderMaterial = preload("res://materials/paint.tres")
## The paint of the highest old mark, but fresh.
const RED: Color = Color(0.76, 0.24, 0.12)
const LINE_WIDTH_M: float = 0.085
## The line begins and ends this far from the edges of the wall of marks, like the old one.
const LINE_EDGE_M: float = 0.03
const LINE_STEP_M: float = 0.04
## The hand moves as the sound tells, in seconds of the sound: it sets off, moves evenly from the
## second moment to the third, and has come to the end of the line at the last one.
const SETS_OFF_S: float = 0.05
const EVEN_FROM_S: float = 0.2
const EVEN_UNTIL_S: float = 1.6
const ARRIVES_S: float = 1.88

const DAY: String = "29."
## The brush has no X among its letters.
const MONTH: Array[Array] = [
	[Vector2(0.0, 0.0), Vector2(0.5, 1.0)], [Vector2(0.02, 1.0), Vector2(0.54, 0.0)],
]
const DATE_HEIGHT_M: float = 0.26
const DATE_WIDTH_M: float = 0.036
## The date stands so far above its line. Its left edge, from the middle of the wall: at the right
## end of the line, like the old date, or to the left of that.
const DATE_ABOVE_M: float = 0.1
const DATE_FROM_M: Dictionary[StringName, float] = {QuestState.TRUTH: 1.18, QuestState.SILENCE: 0.36}

## How far the left and the right end of the line stand out of the wall. The old marks do by up to 1.6 cm. Far above
## them, where the line after the truth lies, the wall is uneven: it stands back on the left and comes forward on the
## right.
const OUT_OF_WALL_M: Dictionary[StringName, Vector2] = {
	QuestState.TRUTH: Vector2(-0.019, 0.019), QuestState.SILENCE: Vector2(0.019, 0.019)}

## Half the length of the line.
var _half_m: float = 0.0

@onready var _line: DrawnMark = $Line
@onready var _date: DrawnMark = $Date
## The sound of the stroke, at the hand that paints.
@onready var _sound: AudioStreamPlayer3D = $Sound


## Puts the strokes in their places on the wall. They are not seen yet.
func prepare(choice: StringName) -> void:
	var wall: Dictionary = HallLayout.section("marks_wall")
	_half_m = float(wall["width"]) * 0.5 - LINE_EDGE_M
	var out: Vector2 = OUT_OF_WALL_M[choice]
	position = Vector3(float(wall["x"]) - (out.x + out.y) * 0.5, get_height(choice), float(wall["z"]))
	# x leads to the right for somebody who faces the wall, and z out of it.
	var along: Vector3 = Vector3(out.x - out.y, 0.0, _half_m * 2.0).normalized()
	basis = Basis(along, Vector3.UP, along.cross(Vector3.UP))
	var paint: ShaderMaterial = _make_fresh_paint()
	_line.material_override = paint
	_date.material_override = paint
	_line.take(_paint_line())
	_date.take(_paint_date(DATE_FROM_M[choice]))
	draw_line_at(0.0)
	draw_date_up_to(0.0)


## Where the line lies after this choice.
static func get_height(choice: StringName) -> float:
	return BALANCE.sluice_flood_full_m if choice == QuestState.TRUTH else HallLayout.section("marks_wall")["highest_water_mark_y"]


func begin_sound() -> void:
	Sounds.play_at(_sound, SOUND)


## The line as far as the hand has come from left to right, so long after the sound has begun.
func draw_line_at(sound_s: float) -> void:
	var share: float = get_share_at(sound_s)
	_line.show_share(share)
	_sound.position.x = lerpf(-_half_m, _half_m, share)


## The share of the line at this moment of the sound, for a hand that gains and loses its speed
## evenly.
static func get_share_at(sound_s: float) -> float:
	var at_s: float = clampf(sound_s, SETS_OFF_S, ARRIVES_S)
	var first_s: float = (EVEN_FROM_S - SETS_OFF_S) * 0.5
	var last_s: float = (ARRIVES_S - EVEN_UNTIL_S) * 0.5
	# In seconds of the even speed.
	var whole: float = first_s + EVEN_UNTIL_S - EVEN_FROM_S + last_s
	if at_s < EVEN_FROM_S:
		return (at_s - SETS_OFF_S) ** 2 / (4.0 * first_s) / whole
	if at_s < EVEN_UNTIL_S:
		return (first_s + at_s - EVEN_FROM_S) / whole
	return 1.0 - (ARRIVES_S - at_s) ** 2 / (4.0 * last_s) / whole


func draw_date_up_to(share: float) -> void:
	_date.show_share(share)


func _paint_line() -> ArrayMesh:
	var brush: WallBrush = WallBrush.new(Transform3D.IDENTITY, 11)
	var points: PackedVector2Array = []
	for index: int in 41:
		points.append(Vector2(lerpf(-_half_m, _half_m, index / 40.0), 0.006 * sin(index * 0.8 + 1.0)))
	brush.stroke(points, LINE_WIDTH_M, RED, LINE_STEP_M, 0.1)
	return brush.finish()


func _paint_date(from_x: float) -> ArrayMesh:
	var brush: WallBrush = WallBrush.new(Transform3D.IDENTITY, 12)
	var at: Vector2 = Vector2(from_x, DATE_ABOVE_M)
	brush.write(DAY, at, DATE_HEIGHT_M, RED, DATE_WIDTH_M)
	at.x += WallBrush.length_of(DAY) * DATE_HEIGHT_M
	for line: Array in MONTH:
		var points: PackedVector2Array = []
		for point: Vector2 in line:
			points.append(at + point * DATE_HEIGHT_M)
		brush.stroke(points, DATE_WIDTH_M, RED)
	return brush.finish()


## Not worn off anywhere yet.
func _make_fresh_paint() -> ShaderMaterial:
	var paint: ShaderMaterial = PAINT.duplicate()
	paint.set_shader_parameter(&"color", Color.WHITE)
	paint.set_shader_parameter(&"wear", 0.0)
	paint.set_shader_parameter(&"mottle", 0.15)
	return paint
