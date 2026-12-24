extends Node3D
## The main hall: models built by the scripts in tools/blender, with Godot materials.
## The boat rises and falls with the water as far as the bed and its mooring allow, and the
## current turns the water wheel.

const BALANCE: Balance = preload("res://data/balance.tres")

## How far the boat's water line stays above the canal bed when the boat lies on it.
@export var boat_draught_m: float = 0.15
## The mooring rope stops the boat below the lowest deck; in the surge the water covers it.
@export var boat_highest_m: float = 1.2
## How fast the wheel turns at the drought, working and surge levels, radians per second.
## A surge that covers all of the wheel stops it while the lamps fail. It turns again as soon
## as it stands out of the falling water.
@export var wheel_speeds: Vector3 = Vector3(0.04, 0.3, 0.8)
## How slowly the heavy wheel takes on a new speed.
@export var wheel_inertia_s: float = 1.5

var _boat: MeshInstance3D
var _wheel: MeshInstance3D
var _wheel_speed: float = 0.0
var _wheel_top_y: float
var _surge_stands_s: float = 0.0


func _ready() -> void:
	MaterialLibrary.apply(self)
	_boat = find_child("Boat", true, false) as MeshInstance3D
	_wheel = find_child("WaterWheel", true, false) as MeshInstance3D
	MaterialLibrary.let_move(_boat)
	MaterialLibrary.let_move(_wheel)
	_wheel_top_y = _wheel.global_position.y + HallLayout.section("water_wheel")["radius"]
	# A shadow that moves makes the engine draw the shadow map of every lamp around it again.
	_wheel.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	WaterSystem.water_level_changed.connect(_on_water_level_changed)
	_on_water_level_changed(WaterSystem.get_height())


func _process(delta: float) -> void:
	turn_wheel(delta)


## Turns the wheel. Its lower side goes with the current, toward +z. Called every frame;
## tests call it directly.
func turn_wheel(delta: float) -> void:
	var height: float = WaterSystem.get_height()
	if height >= BALANCE.water_level_surge_m:
		_surge_stands_s += delta
	elif height < _wheel_top_y:
		_surge_stands_s = 0.0
	var speed: float = 0.0
	if height < BALANCE.water_level_working_m:
		speed = remap(height, BALANCE.water_level_drought_m, BALANCE.water_level_working_m, wheel_speeds.x, wheel_speeds.y)
	else:
		speed = remap(height, BALANCE.water_level_working_m, BALANCE.water_level_surge_m, wheel_speeds.y, wheel_speeds.z)
	var failed: float = (_surge_stands_s - BALANCE.surge_bright_s) / BALANCE.surge_failing_s
	speed *= 1.0 - clampf(failed, 0.0, 1.0)
	_wheel_speed = lerpf(speed, _wheel_speed, exp(-delta / wheel_inertia_s))
	_wheel.rotate_x(-_wheel_speed * delta)


func _on_water_level_changed(height: float) -> void:
	if not WaterSystem.is_moving():
		# The water has arrived, or was put there at once. LightGrid starts anew here as well.
		_surge_stands_s = 0.0
	var bed_y: float = HallLayout.section("hall")["canal_bed_y"]
	_boat.position.y = clampf(height, bed_y + boat_draught_m, boat_highest_m)
