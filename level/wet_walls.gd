class_name WetWalls
extends Node
## Tells the surface shaders where the water stands and what it has left wet. When it falls,
## everything it has covered stays dark and glossy and dries within `drying_s`, first at the
## top, where the water has left first.
##
## This is only for the eye: a copy of the height from WaterSystem's signals goes to the global
## shader parameter `left_wet` (shaders/surface_common.gdshaderinc), and nothing reads it back.

const PARAMETER: StringName = &"left_wet"
## A longer step is no movement: the water has been put there at once, for a loaded game or a
## tool, and is taken to have stood there for long.
const LONGEST_STEP_M: float = 0.1

## A place is dry again so long after the water has left it.
@export_range(5.0, 300.0, 1.0, "suffix:s") var drying_s: float = 80.0
## When rising water turns round, the walls right above it need so long to look wet again.
@export_range(0.0, 10.0, 0.1, "suffix:s") var soaking_s: float = 1.5

var _height: float = 0.0
var _falls: bool = false
## The water has fallen from this height, and all between it and the water is wet or drying.
var _top: float = 0.0
## Seconds since the water has left the top, and the places right above it. In between the time
## grows evenly with the height, because the water moves at a steady speed.
var _dry_at_top_s: float = 0.0
var _dry_at_water_s: float = 0.0
var _shown: Vector4 = Vector4.INF


func _ready() -> void:
	WaterSystem.water_level_changed.connect(_on_water_level_changed)
	_stand_at(WaterSystem.get_height())


func _physics_process(delta: float) -> void:
	follow(delta)


## Lets so much time pass for the walls. Called every physics tick; tests call it directly.
func follow(delta: float) -> void:
	if _top <= _height:
		_falls = false
		return
	_dry_at_top_s += delta
	if _falls:
		_dry_at_water_s = move_toward(_dry_at_water_s, 0.0, delta * drying_s / maxf(soaking_s, 0.001))
	else:
		_dry_at_water_s += delta
	_falls = false
	if _dry_at_water_s >= drying_s:
		_stand_at(_height)
	else:
		_show()


## How wet the water has left this height, as the shaders see it on average: from 1 to 0.
func get_wetness(height: float) -> float:
	if height < _height or height > _top or _top <= _height:
		return 0.0
	return clampf(1.0 - _dry_s_at(height) / drying_s, 0.0, 1.0)


func _dry_s_at(height: float) -> float:
	return lerpf(_dry_at_water_s, _dry_at_top_s, (height - _height) / (_top - _height))


## The water goes on for some ticks after the level has left the tree, before it is freed.
func _on_water_level_changed(height: float) -> void:
	if not is_inside_tree():
		return
	if absf(height - _height) > LONGEST_STEP_M:
		_stand_at(height)
		return
	if height < _height:
		if _top <= _height:
			_top = _height
			_dry_at_top_s = 0.0
			_dry_at_water_s = 0.0
		_falls = true
	elif height < _top:
		_dry_at_water_s = _dry_s_at(height)
	else:
		_top = height
	_height = height
	_show()


func _stand_at(height: float) -> void:
	_height = height
	_top = height
	_falls = false
	_show()


## Writes the wetness as a line over the height, for the shaders: 1 is wet, 0 and less is dry.
func _show() -> void:
	var line: Vector4 = Vector4(_height, _height, 0.0, 0.0)
	if _top > _height:
		var at_water: float = 1.0 - _dry_at_water_s / drying_s
		var at_top: float = 1.0 - _dry_at_top_s / drying_s
		var rise: float = (at_top - at_water) / (_top - _height)
		line = Vector4(_height, _top, at_water - rise * _height, rise)
	if line != _shown:
		_shown = line
		RenderingServer.global_shader_parameter_set(PARAMETER, line)
