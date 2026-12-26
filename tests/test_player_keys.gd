extends PlayerTest
## Criterion 4.7 in the game itself: every action follows the key or mouse button that the settings
## give it, and the one it had before does nothing any more. The keys are real events, and what
## counts is what happens to her and around her, not what the input map says.

const OTHER_KEY: Key = KEY_G
const OTHER_BUTTON: MouseButton = MOUSE_BUTTON_XBUTTON1
## Enough for her to come to her speed.
const START_TICKS: int = 30
## Two places with something right in front of her.
const BY_THE_THING: Vector3 = Vector3(20.0, 0.0, 0.0)
const BY_THE_TARGET: Vector3 = Vector3(-20.0, 0.0, 0.0)
const COLOURS: PackedStringArray = ["Біла", "Помаранчева", "Синя"]

## The keys of the project, as specification/UX.md names them.
var _usual: Dictionary[StringName, InputEvent] = {
	&"move_forward": _key(KEY_W), &"move_back": _key(KEY_S),
	&"move_left": _key(KEY_A), &"move_right": _key(KEY_D),
	&"run": _key(KEY_SHIFT), &"crouch": _key(KEY_C), &"interact": _key(KEY_E),
	&"lamp": _key(KEY_F), &"crank": _key(KEY_R),
	&"shoot": _button(MOUSE_BUTTON_LEFT), &"strike": _button(MOUSE_BUTTON_RIGHT),
	&"holster": _key(KEY_Q), &"map": _key(KEY_M),
	&"answer_1": _key(KEY_1), &"answer_2": _key(KEY_2), &"answer_3": _key(KEY_3),
}
## Each of these presses the key that it is given and tells whether the action has happened.
var _uses: Dictionary[StringName, Callable] = {
	&"move_forward": _goes.bind(Vector3.FORWARD), &"move_back": _goes.bind(Vector3.BACK),
	&"move_left": _goes.bind(Vector3.LEFT), &"move_right": _goes.bind(Vector3.RIGHT),
	&"run": _runs, &"crouch": _crouches, &"interact": _uses_the_thing,
	&"lamp": _switches_the_lamp, &"crank": _cranks,
	&"shoot": _shoots, &"strike": _strikes,
	&"holster": _takes_the_gun_out, &"map": _unfolds_the_map,
	&"answer_1": _answers.bind(0), &"answer_2": _answers.bind(1), &"answer_3": _answers.bind(2),
}
var _held_buttons: Array[MouseButton] = []

var _lamp: PlayerLamp
var _weapons: PlayerWeapons
var _map: PlayerMap
var _thing: Interactable
var _target: Target


func after_each() -> void:
	for button: MouseButton in _held_buttons.duplicate():
		_send(_button(button), false)
	super()
	VoicePlayer.break_off()
	Settings.reset()


func _begin() -> void:
	add_block(Vector3.ZERO, Vector3(80.0, 0.5, 80.0))
	_thing = Interactable.new()
	_thing.position = BY_THE_THING + Vector3(0.0, 1.5, -1.2)
	add_child_autofree(_thing)
	watch_signals(_thing)
	_target = Target.new()
	_target.position = BY_THE_TARGET + Vector3(0.0, 0.0, -1.0)
	add_child_autofree(_target)
	watch_signals(_target)
	await start_at(Vector3.ZERO)
	_lamp = player.get_node("Camera/Lamp")
	_weapons = player.get_node("Camera/Weapons")
	_map = player.get_node("Map")
	(player.get_node("Purse") as PlayerPurse).set_map(WaterSystem.State.WORKING)


# Keys and mouse buttons


static func _key(key: Key) -> InputEvent:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = key
	return event


static func _button(button: MouseButton) -> InputEvent:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = button
	return event


## Presses or releases it.
func _send(input: InputEvent, pressed: bool) -> void:
	if input is InputEventKey:
		var key: Key = (input as InputEventKey).physical_keycode
		if pressed:
			press(key)
		else:
			release(key)
		return
	var event: InputEventMouseButton = input.duplicate()
	event.pressed = pressed
	if pressed:
		_held_buttons.append(event.button_index)
	else:
		_held_buttons.erase(event.button_index)
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _tap(input: InputEvent) -> void:
	_send(input, true)
	await ticks(4)
	_send(input, false)
	await ticks(2)


# What the actions do


func _goes(input: InputEvent, direction: Vector3) -> bool:
	player.place_at(Vector3.ZERO)
	_send(input, true)
	await ticks(START_TICKS)
	_send(input, false)
	if feet().length() < 0.01:
		return false
	assert_almost_eq(feet().normalized(), direction, Vector3.ONE * 0.01, "the direction")
	return true


func _runs(input: InputEvent) -> bool:
	player.place_at(Vector3.ZERO)
	press(KEY_W)
	_send(input, true)
	await ticks(START_TICKS)
	var speed: float = await measure_speed(20)
	_send(input, false)
	release(KEY_W)
	return absf(speed - BALANCE.run_speed_m_s) < 0.05


func _runs_after_one_press(input: InputEvent) -> bool:
	player.place_at(Vector3.ZERO)
	press(KEY_W)
	await _tap(input)
	await ticks(START_TICKS)
	var speed: float = await measure_speed(20)
	release(KEY_W)
	return absf(speed - BALANCE.run_speed_m_s) < 0.05


func _crouches(input: InputEvent) -> bool:
	player.place_at(Vector3.ZERO)
	await _tap(input)
	return player.is_crouching()


func _uses_the_thing(input: InputEvent) -> bool:
	player.place_at(BY_THE_THING)
	await ticks(3)
	var before: int = get_signal_emit_count(_thing, "used")
	await _tap(input)
	return get_signal_emit_count(_thing, "used") == before + 1


func _switches_the_lamp(input: InputEvent) -> bool:
	_lamp.set_switched_on(false)
	await _tap(input)
	return _lamp.is_switched_on()


func _cranks(input: InputEvent) -> bool:
	_lamp.set_charge_s(10.0)
	_send(input, true)
	await ticks(3)
	var is_cranking: bool = _lamp.is_cranking()
	_send(input, false)
	await ticks(2)
	return is_cranking


## With the gun ready in her hands.
func _shoots(input: InputEvent) -> bool:
	if not _weapons.is_gun_out():
		await tap(KEY_Q)
	_weapons.set_harpoons(1)
	await ticks(30)
	assert_true(_weapons.is_gun_out() and _weapons.is_loaded(), "she can shoot")
	await _tap(input)
	return _weapons.get_harpoons() == 0


func _strikes(input: InputEvent) -> bool:
	player.place_at(BY_THE_TARGET)
	await ticks(3)
	var before: int = get_signal_emit_count(_target, "was_hit")
	await _tap(input)
	# Until the wrench is away again.
	await ticks(60)
	return get_signal_emit_count(_target, "was_hit") == before + 1


func _takes_the_gun_out(input: InputEvent) -> bool:
	_weapons.put_away()
	await ticks(2)
	await _tap(input)
	return _weapons.is_gun_out()


func _unfolds_the_map(input: InputEvent) -> bool:
	_map.fold()
	await _tap(input)
	return _map.is_unfolded()


func _answers(input: InputEvent, option: int) -> bool:
	var chosen: Array[int] = []
	var note: Callable = func(answer: int) -> void: chosen.append(answer)
	VoicePlayer.ask(COLOURS)
	VoicePlayer.answered.connect(note)
	await _tap(input)
	VoicePlayer.answered.disconnect(note)
	VoicePlayer.break_off()
	return option in chosen


# Every action


## The usual key comes first: if it did nothing here, its silence afterwards would prove nothing.
func _assert_follows_its_key(action: StringName, use: Callable) -> void:
	assert_true(await use.call(_usual[action]), "%s with its usual key" % action)
	for other: InputEvent in [_key(OTHER_KEY), _button(OTHER_BUTTON)]:
		Settings.set_key(action, other)
		assert_true(await use.call(other), "%s with %s" % [action, Settings.name_of(other)])
		assert_false(await use.call(_usual[action]), "%s with the key it had before" % action)


## The keys that change a setting have nothing to do with her: see test_quick_settings.gd.
func test_every_action_follows_its_key(action: StringName = use_parameters(Settings.PLAY_ACTIONS)) -> void:
	assert_has(_uses, action, "nobody has written here what this action does")
	if _uses.has(action):
		await _begin()
		await _assert_follows_its_key(action, _uses[action])


func test_one_press_to_run_follows_its_key() -> void:
	await _begin()
	Settings.run_press = Settings.Press.TOGGLE
	await _assert_follows_its_key(&"run", _runs_after_one_press)


## The mouse button goes to the thing, and the key for things to the gun.
func test_two_actions_that_swap_their_keys() -> void:
	await _begin()
	Settings.set_key(&"shoot", _key(KEY_E))
	assert_true(await _shoots(_key(KEY_E)))
	assert_false(await _shoots(_button(MOUSE_BUTTON_LEFT)))
	assert_true(await _uses_the_thing(_button(MOUSE_BUTTON_LEFT)))
	assert_false(await _uses_the_thing(_key(KEY_E)))


# Where the keys for walking do more than that


func _walk_with_the_arrows() -> void:
	Settings.set_key(&"move_forward", _key(KEY_UP))
	Settings.set_key(&"move_back", _key(KEY_DOWN))
	Settings.set_key(&"move_left", _key(KEY_LEFT))
	Settings.set_key(&"move_right", _key(KEY_RIGHT))


## Enemies hear her by her steps, whatever keys she walks with.
func test_steps_are_heard_with_other_keys_too() -> void:
	await _begin()
	var steps: PlayerSteps = player.get_node("Steps")
	watch_signals(steps)
	_walk_with_the_arrows()
	for key: Key in [KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT]:
		var before: int = get_signal_emit_count(steps, "stepped")
		press(key)
		await ticks(90)
		release(key)
		await ticks(START_TICKS)
		assert_gt(get_signal_emit_count(steps, "stepped"), before + 1, Settings.name_of(_key(key)))


func test_rungs_are_climbed_with_other_keys_too() -> void:
	add_block(Vector3(0.0, 3.0, -2.0), Vector3(3.0, 3.0, 2.0))
	add_rungs(Vector3(0.0, 0.0, -1.0), 3.0)
	await _begin()
	_walk_with_the_arrows()
	press(KEY_UP)
	assert_true(await until(func() -> bool: return feet().y > 1.5, 3.0), "up")
	release(KEY_UP)
	await ticks(5)
	assert_eq(player.get_motion(), Player.Motion.CLIMB)
	var hangs_at: float = feet().y
	for key: Key in [KEY_W, KEY_S]:
		press(key)
		await ticks(20)
		release(key)
		assert_eq(feet().y, hangs_at, "not with the key it had before")
	press(KEY_DOWN)
	await ticks(20)
	release(KEY_DOWN)
	assert_lt(feet().y, hangs_at - 0.3, "down")
	# From above the key that took her over the edge takes her down as long as it is held.
	player.place_at(Vector3(0.0, 3.0, -1.5), PI)
	press(KEY_UP)
	assert_true(await until(func() -> bool: return player.is_on_ground() and feet().y < 0.01, 5.0), "to the floor")
