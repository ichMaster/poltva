class_name PlayerTest
extends GutTest
## What the tests of the player share: small places made of blocks, real key and mouse events,
## and time that runs faster while every physics tick stays 1/60 s.

const PLAYER: PackedScene = preload("res://player/player.tscn")
const BALANCE: Balance = preload("res://data/balance.tres")
const TICK_S: float = 1.0 / 60.0
const SPEED_UP: int = 30
## Between two pictures of a test that looks at them.
const TICKS_PER_PICTURE: int = 8

var player: Player
var _held: Array[Key] = []
## What pictures_often() has changed, or 0.
var _usual_ticks_per_picture: int = 0


func before_all() -> void:
	Engine.time_scale *= SPEED_UP
	Engine.physics_ticks_per_second *= SPEED_UP
	Engine.max_physics_steps_per_frame *= SPEED_UP


func after_all() -> void:
	Engine.time_scale /= SPEED_UP
	Engine.physics_ticks_per_second /= SPEED_UP
	Engine.max_physics_steps_per_frame /= SPEED_UP


func after_each() -> void:
	for key: Key in _held.duplicate():
		release(key)
	if _usual_ticks_per_picture > 0:
		Engine.max_physics_steps_per_frame = _usual_ticks_per_picture
		_usual_ticks_per_picture = 0
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)


## The position is the middle of the top, which is easier to think of than the middle.
func add_block(top: Vector3, size: Vector3, form: Block.Form = Block.Form.BOX) -> Block:
	var block: Block = Block.new()
	block.size = size
	block.form = form
	block.position = top + Vector3.DOWN * size.y * 0.5
	add_child_autofree(block)
	return block


func add_rungs(foot: Vector3, height: float, lean: float = 0.0, yaw: float = 0.0) -> Rungs:
	var rungs: Rungs = Rungs.new()
	rungs.height = height
	rungs.lean = lean
	rungs.position = foot
	rungs.rotation.y = yaw
	add_child_autofree(rungs)
	return rungs


## Puts the player there and lets her find the ground.
func start_at(feet: Vector3, yaw: float = 0.0) -> void:
	player = PLAYER.instantiate()
	add_child_autofree(player)
	player.place_at(feet, yaw)
	await ticks(3)


## For a test that looks at what changes from picture to picture. Otherwise seconds of the game can
## pass between two of them on a busy computer.
func pictures_often() -> void:
	_usual_ticks_per_picture = Engine.max_physics_steps_per_frame
	Engine.max_physics_steps_per_frame = TICKS_PER_PICTURE


func ticks(count: int) -> void:
	for index: int in count:
		await get_tree().physics_frame


## Waits until the condition holds. False if that takes longer than the given game time.
func until(condition: Callable, seconds: float) -> bool:
	for index: int in ceili(seconds / TICK_S):
		if condition.call():
			return true
		await get_tree().physics_frame
	return condition.call()


func press(key: Key) -> void:
	_held.append(key)
	_send_key(key, true)


func release(key: Key) -> void:
	_held.erase(key)
	_send_key(key, false)


func tap(key: Key) -> void:
	press(key)
	await ticks(4)
	release(key)
	await ticks(2)


func move_mouse(pixels: Vector2) -> void:
	var event: InputEventMouseMotion = InputEventMouseMotion.new()
	event.relative = pixels
	event.screen_relative = pixels
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func click() -> void:
	for pressed: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		Input.parse_input_event(event)
	Input.flush_buffered_events()


func feet() -> Vector3:
	return player.global_position


## Level speed over some ticks, metres per second.
func measure_speed(count: int = 60) -> float:
	var start: Vector3 = feet()
	await ticks(count)
	var way: Vector3 = feet() - start
	return Vector2(way.x, way.z).length() / (count * TICK_S)


## Only the place of the key counts. The letter on it is one of another layout.
func _send_key(key: Key, pressed: bool) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = key
	event.keycode = KEY_UNKNOWN
	event.unicode = "ф".unicode_at(0)
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()
