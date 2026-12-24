class_name ProbeCamera
extends Camera3D
## Free flight through the hall and its five viewpoints, for judging the hall by eye.
## Keys are read by their place on the keyboard, so a Ukrainian layout works as well.

signal quit_requested

const WATER_KEYS: Dictionary[Key, WaterSystem.State] = {
	KEY_F1: WaterSystem.State.DROUGHT,
	KEY_F2: WaterSystem.State.WORKING,
	KEY_F3: WaterSystem.State.SURGE,
}
const WATER_NAMES: Dictionary[WaterSystem.State, String] = {
	WaterSystem.State.DROUGHT: "посуха",
	WaterSystem.State.WORKING: "робочий рівень",
	WaterSystem.State.SURGE: "приплив",
}

@export var speed_m_s: float = 4.0
@export var fast_speed_m_s: float = 12.0
@export var mouse_degrees_per_pixel: float = 0.08
@export var steepest_look_degrees: float = 89.0
## Keeps the near plane out of the walls.
@export var wall_margin_m: float = 0.25
@export var status_interval_s: float = 0.25

var _controls_enabled: bool = true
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
	var viewpoint: Dictionary = HallLayout.viewpoints()[index]
	look_at_from_position(
		HallLayout.vector(viewpoint["position"]), HallLayout.vector(viewpoint["target"])
	)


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
	position = clamp_to_hall(position + direction.normalized() * speed * delta)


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
	var viewpoint: int = key - KEY_1
	if viewpoint >= 0 and viewpoint < HallLayout.viewpoints().size():
		go_to_viewpoint(viewpoint)
	elif WATER_KEYS.has(key):
		if event.shift_pressed:
			WaterSystem.set_state_immediately(WATER_KEYS[key])
		else:
			WaterSystem.request_state(WATER_KEYS[key])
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
	var water: String = WATER_NAMES[WaterSystem.get_state()]
	if WaterSystem.is_moving():
		water = "перехід до стану «%s»" % water
	var height: String = ("%+.2f" % WaterSystem.get_height()).replace("-", "−").replace(".", ",")
	_status.text = "%d кадрів/с\nВода: %s м, %s" % [
		roundi(Engine.get_frames_per_second()), height, water
	]
