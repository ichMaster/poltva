class_name WaterMarks
extends Node3D
## The painted water marks of the entrance tunnel, which hold the answer to the question of the
## guard. They are in the shaft at the side of the tunnel, a few steps before the footbridge,
## because only there the wall goes down to the level of a drought. Each hangs at the height
## of its water state and has a colour of its own; the answers are in data/talks.json. The mark
## of today is fresh, says so, and the water stands at it.
##
## The scene is drawn in the coordinates of the level. The marks can be seen but not touched:
## the solid parts of the shaft are blocks of zone 1. Its lining of bricks, the tin plate and the
## white line of the highest water along the other wall belong to the model of the tunnel,
## tools/blender/zone_1.py.

const PAINT: ShaderMaterial = preload("res://materials/paint.tres")

const COLORS: Dictionary[WaterSystem.State, Color] = {
	WaterSystem.State.DROUGHT: Color(0.24, 0.48, 1.0),
	WaterSystem.State.WORKING: Color(1.0, 0.42, 0.04),
	WaterSystem.State.SURGE: Color(0.96, 0.95, 0.92),
}
## The guard asks for the mark of this state: the level begins with it.
const TODAY: WaterSystem.State = WaterSystem.State.WORKING
const LABELS: Dictionary[WaterSystem.State, String] = {
	WaterSystem.State.DROUGHT: "2.VIII",
	WaterSystem.State.WORKING: "СЬОГОДНІ",
	# The date of the highest water on the wall of marks in the hall.
	WaterSystem.State.SURGE: "9.IV",
}
const SALT: Color = Color(0.4, 0.38, 0.34)

## The shaft: the space between its walls, open toward the tunnel.
const SHAFT: AABB = AABB(Vector3(2.0, -1.75, 38.4), Vector3(0.58, 4.65, 1.2))
## The paint lies this far before the solid wall, on the bricks of the model.
const PAINT_M: float = 0.007
## The front of the tin plate for the mark of today, TodayPlate in zone 1.
const PLATE_X: float = 2.535
const PLATE_BOTTOM_M: float = 0.04


func _ready() -> void:
	_add(_paint_old_marks(), PAINT)
	_add(_paint_mark_of_today(), _fresh_paint())


func _add(mesh: ArrayMesh, material: Material) -> void:
	var view: MeshInstance3D = MeshInstance3D.new()
	view.mesh = mesh
	view.material_override = material
	view.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(view)


## Paint that is still wet and has not worn off anywhere.
func _fresh_paint() -> ShaderMaterial:
	var material: ShaderMaterial = PAINT.duplicate()
	material.set_shader_parameter(&"color", Color.WHITE)
	material.set_shader_parameter(&"wear", 0.0)
	material.set_shader_parameter(&"mottle", 0.1)
	material.set_shader_parameter(&"roughness_low", 0.25)
	material.set_shader_parameter(&"roughness_high", 0.45)
	return material


## The frame of the back of the shaft for the brush: x = 0 is its middle.
func _back_of_the_shaft(x: float) -> Transform3D:
	return Transform3D(Basis(Vector3.BACK, Vector3.UP, Vector3.LEFT), Vector3(x, 0.0, SHAFT.get_center().z))


## The scale, the marks of the highest and the lowest water, and the salt that the water has left.
func _paint_old_marks() -> ArrayMesh:
	var brush: WallBrush = WallBrush.new(_back_of_the_shaft(SHAFT.end.x - PAINT_M), 4)
	var highest: float = WaterSystem.level_of(WaterSystem.State.SURGE)
	var lowest: float = WaterSystem.level_of(WaterSystem.State.DROUGHT)
	for edge: Array in [[highest - 0.12, 0.04], [1.31, 0.025], [0.56, 0.05], [-0.8, 0.03]]:
		_leave_salt(brush, edge[0] as float, edge[1] as float)
	var white: Color = COLORS[WaterSystem.State.SURGE]
	brush.stroke([Vector2(-0.5, lowest - 0.12), Vector2(-0.496, 0.6), Vector2(-0.5, highest)], 0.022, white, 0.08)
	var tenth: int = ceili(lowest * 10.0)
	while tenth * 0.1 < highest - 0.05:
		var length: float = 0.13 if tenth % 5 == 0 else 0.07
		brush.stroke([Vector2(-0.5, tenth * 0.1), Vector2(-0.5 + length, tenth * 0.1)], 0.014, white)
		tenth += 1
	for state: WaterSystem.State in [WaterSystem.State.SURGE, WaterSystem.State.DROUGHT]:
		var y: float = WaterSystem.level_of(state)
		brush.stroke([Vector2(-0.56, y - 0.004), Vector2(0.1, y + 0.004), Vector2(0.56, y)], 0.075, COLORS[state], 0.04, 0.12)
		brush.write(LABELS[state], Vector2(-0.22, y + 0.09), 0.2, COLORS[state], 0.032)
	return brush.finish()


## An uneven pale edge, as water leaves it when it has stood somewhere for a while.
func _leave_salt(brush: WallBrush, y: float, width: float) -> void:
	var points: PackedVector2Array = []
	for index: int in 13:
		points.append(Vector2(lerpf(-0.59, 0.59, index / 12.0), y + 0.012 * sin(index * 1.7 + y * 9.0)))
	brush.stroke(points, width, SALT, 0.03, 0.6)


## A line across the shaft at the height of the water, still running down the wall, and the
## word on the tin plate above it.
func _paint_mark_of_today() -> ArrayMesh:
	var y: float = WaterSystem.level_of(TODAY)
	var color: Color = COLORS[TODAY]
	var brush: WallBrush = WallBrush.new(_back_of_the_shaft(SHAFT.end.x - PAINT_M - 0.002), 7)
	brush.stroke([Vector2(-0.58, y), Vector2(0.0, y + 0.004), Vector2(0.58, y)], 0.09, color, 0.04, 0.1)
	for run: Vector2 in [Vector2(-0.43, 0.13), Vector2(-0.21, 0.3), Vector2(-0.06, 0.1), Vector2(0.17, 0.22), Vector2(0.38, 0.4), Vector2(0.5, 0.12)]:
		brush.stroke([Vector2(run.x, y), Vector2(run.x + 0.004, y - run.y)], 0.016, color, 0.04, 0.25)
	brush.frame = _back_of_the_shaft(PLATE_X - 0.002)
	var height: float = 0.13
	var words: String = LABELS[TODAY]
	var left: float = -WallBrush.length_of(words) * height * 0.5 + 0.01
	brush.write(words, Vector2(left, y + PLATE_BOTTOM_M + 0.14), height, color, 0.026)
	brush.stroke([Vector2(-0.45, y + PLATE_BOTTOM_M + 0.05), Vector2(0.45, y + PLATE_BOTTOM_M + 0.055)], 0.06, color, 0.04, 0.1)
	return brush.finish()
