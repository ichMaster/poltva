class_name StirredWater
extends MeshInstance3D
## Rings on dark water, one after another along a way: something swims there and is not seen. It
## belongs to the introduction, which tells of a threat in the river and does not show it.

const LOOK: ShaderMaterial = preload("res://materials/stirred_water.tres")
## So many rings have room in the shader.
const RINGS: int = 12
## How far a ring goes in metres, at the beginning of the way and at its end.
const GOES_M: Vector2 = Vector2(0.8, 1.3)

## The way over the water as x and z. It is quiet before the first ring and after the last one.
@export var way: PackedVector2Array = PackedVector2Array()
@export var begins_s: float = 0.6
@export var takes_s: float = 4.6

var _material: ShaderMaterial = LOOK.duplicate() as ShaderMaterial
var _rings: PackedVector4Array = PackedVector4Array()
var _curve: Curve2D = Curve2D.new()
var _has_sounded: bool = false

## At the last ring, where it dives.
@onready var _splash: AudioStreamPlayer3D = $Splash


func _ready() -> void:
	mesh = _make_squares()
	material_override = _material
	for place: Vector2 in way:
		_curve.add_point(place)
	_rings.resize(RINGS)
	hide()


## All rings are known from the beginning; the shader lets each one grow at its time.
func begin() -> void:
	for index: int in RINGS:
		var share: float = index / float(RINGS - 1)
		var place: Vector2 = _curve.sample_baked(_curve.get_baked_length() * share)
		_rings[index] = Vector4(place.x, place.y, begins_s + takes_s * share, lerpf(GOES_M.x, GOES_M.y, share))
	_material.set_shader_parameter(&"rings", _rings)
	_splash.position = Vector3(_rings[-1].x, 0.0, _rings[-1].y)
	_has_sounded = false
	go_on(0.0)
	show()


func go_on(time_s: float) -> void:
	_material.set_shader_parameter(&"now", time_s)
	_material.set_shader_parameter(&"water_height", WaterSystem.get_height())
	if not _has_sounded and time_s >= begins_s + takes_s:
		_has_sounded = true
		_splash.play()


func get_rings() -> PackedVector4Array:
	return _rings


## A square from -1 to 1 for each ring, with its number in UV2.
func _make_squares() -> ArrayMesh:
	var tool: SurfaceTool = SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for index: int in RINGS:
		for corner: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			tool.set_uv(corner)
			tool.set_uv2(Vector2(index, 0.0))
			tool.set_normal(Vector3.UP)
			tool.add_vertex(Vector3(corner.x * 2.0 - 1.0, 0.0, corner.y * 2.0 - 1.0))
	return tool.commit()
