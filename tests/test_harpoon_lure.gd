extends LevelWalkTest
## A shot past a feeler sends it away from her. It swims in the first pool of zone 5 in a drought,
## and she stands on the dry floor at its end. It hears the shot beside her and a moment later the
## strike at the other end of the pool, and goes to what it has heard last. Without a strike it comes
## to her. Guards hear neither.

const TICK_S: float = WalkClock.STEP_S
const HERS: Vector3 = Vector3(0.6, BED_Y, -34.6)
## In the wall at the far end of the pool.
const PLACE: Vector3 = Vector3(-1.5, -0.6, -42.6)
## The feeler has so long for its way.
const GOES_S: float = 5.0

var _clock: WalkClock = WalkClock.new()
var _noises: Array[StringName] = []


func has_enemies() -> bool:
	return true


func before_each() -> void:
	super()
	WaterSystem.set_state_immediately(DROUGHT)
	_clock.speed_up()
	_noises.clear()
	NoiseBus.noise_emitted.connect(_on_noise)


func after_each() -> void:
	NoiseBus.noise_emitted.disconnect(_on_noise)
	_clock.restore()
	super()


func _on_noise(_place: Vector3, _radius: float, source: StringName) -> void:
	_noises.append(source)


func _ticks(count: int) -> void:
	for index: int in count:
		await get_tree().physics_frame


func _click() -> void:
	for pressed: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		Input.parse_input_event(event)
	Input.flush_buffered_events()


## Where the feeler is some time after the noise, along the pool. It begins in the middle.
func _goes_to(make_noise: Callable) -> float:
	var feeler: Feeler = level.get_node("Enemies/FeelerPoolA")
	# The first one, for which it lies in wait, has shown itself already.
	feeler.waits_for = null
	player.place_at(HERS)
	var way: Vector3 = PLACE - player.get_eyes()
	player.turn_to(atan2(-way.x, -way.z), atan2(way.y, Vector2(way.x, way.z).length()))
	_click()
	await _ticks(40)
	feeler.global_position = Vector3(-0.4, feeler.global_position.y, -39.5)
	feeler._state = Enemy.State.IDLE
	await _ticks(2)
	_noises.clear()
	make_noise.call()
	await _ticks(10)
	assert_eq(feeler.get_state(), Enemy.State.SEARCH, "it has heard something")
	await _ticks(roundi(GOES_S / TICK_S))
	return feeler.global_position.z


func test_a_feeler_goes_to_the_strike_and_not_to_her() -> void:
	var after_strike: float = await _goes_to(_click)
	assert_eq(_noises.slice(0, 2), [&"player_shot", &"harpoon_strike"] as Array[StringName])
	assert_lt(after_strike, -40.5, "to the far end of the pool")


## The same shot, if its harpoon struck nothing.
func test_the_shot_alone_brings_it_to_her() -> void:
	var after_shot: float = await _goes_to(func() -> void:
		NoiseBus.emit_noise(player.global_position, BALANCE.shot_noise_radius_m, PlayerWeapons.SHOT_NOISE))
	assert_gt(after_shot, -38.0, "to her end of the pool")


func test_no_guard_listens() -> void:
	for connection: Dictionary in NoiseBus.noise_emitted.get_connections():
		assert_false((connection["callable"] as Callable).get_object() is MasonGuard)
