class_name ProbeCamera
extends Camera3D
## Free flight through the level and the five viewpoints of the hall, for judging them by eye.
## From a viewpoint the camera stays inside the hall. From the start of another zone it flies
## through walls, up to the ends of the level.
## Keys are read by their place on the keyboard, so a Ukrainian layout works as well.

signal quit_requested

@export var speed_m_s: float = 4.0
@export var fast_speed_m_s: float = 12.0
@export var mouse_degrees_per_pixel: float = 0.08
@export var steepest_look_degrees: float = 89.0
## Keeps the near plane out of the walls.
@export var wall_margin_m: float = 0.25
## The space that all zones take.
@export var level_bounds: AABB = AABB(Vector3(-10.25, -1.2, -101.25), Vector3(20.5, 15.2, 197.5))
## How far above the floor the camera stands at the start of a zone.
@export var eye_height_m: float = 1.6
@export var status_interval_s: float = 0.25

var _controls_enabled: bool = true
var _in_hall: bool = true
var _looking: bool = false
var _status_age_s: float = 0.0

@onready var _interface: CanvasLayer = $Interface
@onready var _status: Label = %Status


func _ready() -> void:
	quit_requested.connect(get_tree().quit)
	make_current()
	go_to_viewpoint(0)
	_show_status()


func _process(delta: float) -> void:
	if _controls_enabled:
		_fly(delta)
	_status_age_s += delta
	if _interface.visible and _status_age_s >= status_interval_s:
		_show_status()


func _unhandled_input(event: InputEvent) -> void:
	if not _controls_enabled:
		return
	if event is InputEventMouseMotion and _looking:
		_look((event as InputEventMouseMotion).screen_relative)
	elif event is InputEventMouseButton and event.is_pressed():
		if (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			_set_looking(true)
	elif event is InputEventKey and event.is_pressed() and not event.is_echo():
		_press(event as InputEventKey)


func go_to_viewpoint(index: int) -> void:
	_in_hall = true
	var viewpoint: Dictionary = HallLayout.viewpoints()[index]
	look_at_from_position(
		HallLayout.vector(viewpoint["position"]), HallLayout.vector(viewpoint["target"])
	)


func go_to_zone(zone: Zone) -> void:
	_in_hall = zone.number == 3
	global_transform = DebugKeys.start_of(zone).translated(Vector3.UP * eye_height_m)


## Tools that move the camera themselves call this through the group "probe_camera".
func set_controls_enabled(enabled: bool) -> void:
	_controls_enabled = enabled
	if not enabled:
		_set_looking(false)


func is_looking() -> bool:
	return _looking


## The nearest point that is inside the hall: between the walls, above the quays or the
## canal bed, and under the vault, whose section is half an ellipse.
func clamp_to_hall(point: Vector3) -> Vector3:
	var hall: Dictionary = HallLayout.section("hall")
	var half_width: float = float(hall["width"]) / 2.0 - wall_margin_m
	var half_length: float = float(hall["length"]) / 2.0 - wall_margin_m
	var spring_y: float = hall["vault_spring_y"]
	var rise: float = float(hall["vault_apex_y"]) - spring_y - wall_margin_m
	var canal_half_width: float = float(hall["canal_half_width"]) - wall_margin_m
	var quay_floor_y: float = float(hall["quay_y"]) + wall_margin_m
	var canal_floor_y: float = float(hall["canal_bed_y"]) + wall_margin_m

	var inside: Vector3 = point
	inside.x = clampf(point.x, -half_width, half_width)
	inside.z = clampf(point.z, -half_length, half_length)
	if inside.y > spring_y:
		var in_vault: Vector2 = Vector2(inside.x / half_width, (inside.y - spring_y) / rise)
		in_vault = in_vault.limit_length(1.0)
		inside.x = in_vault.x * half_width
		inside.y = spring_y + in_vault.y * rise
	var into_quay: float = absf(inside.x) - canal_half_width
	if into_quay > 0.0 and inside.y < quay_floor_y:
		if into_quay < quay_floor_y - inside.y:
			inside.x = signf(inside.x) * canal_half_width
		else:
			inside.y = quay_floor_y
	inside.y = maxf(inside.y, canal_floor_y)
	return inside


func _fly(delta: float) -> void:
	var sideways: float = _axis(KEY_A, KEY_D)
	var forward: float = _axis(KEY_S, KEY_W)
	var upward: float = _axis(KEY_Q, KEY_E)
	var direction: Vector3 = basis.x * sideways - basis.z * forward + Vector3.UP * upward
	if direction.is_zero_approx():
		return
	var speed: float = fast_speed_m_s if Input.is_physical_key_pressed(KEY_SHIFT) else speed_m_s
	var place: Vector3 = position + direction.normalized() * speed * delta
	position = clamp_to_hall(place) if _in_hall else place.clamp(level_bounds.position, level_bounds.end)


func _axis(negative: Key, positive: Key) -> float:
	return (
		float(Input.is_physical_key_pressed(positive))
		- float(Input.is_physical_key_pressed(negative))
	)


func _look(pixels: Vector2) -> void:
	var turn: Vector2 = pixels * deg_to_rad(mouse_degrees_per_pixel)
	var steepest: float = deg_to_rad(steepest_look_degrees)
	rotation = Vector3(clampf(rotation.x - turn.y, -steepest, steepest), rotation.y - turn.x, 0.0)


func _press(event: InputEventKey) -> void:
	var key: Key = event.physical_keycode
	var zone: Zone = DebugKeys.find_zone(get_tree(), event)
	var viewpoint: int = key - KEY_1
	if zone != null:
		go_to_zone(zone)
	elif viewpoint >= 0 and viewpoint < HallLayout.viewpoints().size():
		go_to_viewpoint(viewpoint)
	elif DebugKeys.change_water(event):
		_show_status()
	elif key == KEY_H:
		_interface.visible = not _interface.visible
		_show_status()
	elif key == KEY_ESCAPE:
		if _looking:
			_set_looking(false)
		else:
			quit_requested.emit()


func _set_looking(looking: bool) -> void:
	_looking = looking
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED if looking else Input.MOUSE_MODE_VISIBLE


func _show_status() -> void:
	_status_age_s = 0.0
	_status.text = "%d кадрів/с\n%s" % [
		roundi(Engine.get_frames_per_second()), DebugKeys.describe_water()
	]
