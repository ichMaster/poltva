extends PlayerTest
## Criterion 4.7 where it concerns the player: the mouse, the ways to press the keys for running
## and crouching, the head bob, and texts that name a key. The keys and the mouse are real events.
## Criterion 6.3: the names of the keys follow the language, also in a text that is seen already.

## Enough for her to come to her speed.
const START_TICKS: int = 30

var camera: PlayerView


func after_each() -> void:
	get_tree().paused = false
	Settings.mouse_sensitivity = 1.0
	Settings.invert_y = false
	Settings.run_press = Settings.Press.HOLD
	Settings.crouch_press = Settings.Press.TOGGLE
	Settings.head_bob = true
	Settings.language = Settings.FIRST_LANGUAGE
	Settings.reset()
	super()


func _begin(feet_at: Vector3 = Vector3.ZERO) -> void:
	add_block(Vector3.ZERO, Vector3(80.0, 0.5, 80.0))
	await start_at(feet_at)
	camera = player.get_node("Camera")


## Gives an action another key, as the settings menu does.
func _give_key(action: StringName, key: Key) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = key
	Settings.set_key(action, event)


# The mouse


func test_the_sensitivity_of_the_mouse() -> void:
	await _begin()
	var turns: Array[Vector2] = []
	for sensitivity: float in [1.0, 0.5, 3.0]:
		Settings.mouse_sensitivity = sensitivity
		player.turn_to(0.0)
		move_mouse(Vector2(100.0, -50.0))
		turns.append(Vector2(player.rotation.y, camera.rotation.x))
	assert_lt(turns[0].x, -0.05, "to the right")
	assert_gt(turns[0].y, 0.03, "up")
	assert_almost_eq(turns[1], turns[0] * 0.5, Vector2.ONE * 0.0001)
	assert_almost_eq(turns[2], turns[0] * 3.0, Vector2.ONE * 0.0001)


func test_the_mouse_upside_down() -> void:
	await _begin()
	Settings.invert_y = true
	move_mouse(Vector2(100.0, -50.0))
	assert_lt(camera.rotation.x, -0.03, "forward looks down")
	assert_lt(player.rotation.y, -0.05, "to the right is still to the right")
	move_mouse(Vector2(0.0, 10000.0))
	assert_between(rad_to_deg(camera.rotation.x), 80.0, 89.9, "with the same limit")


# Running


func test_running_as_long_as_the_key_is_held() -> void:
	await _begin()
	press(KEY_W)
	press(KEY_SHIFT)
	await ticks(START_TICKS)
	assert_almost_eq(await measure_speed(), BALANCE.run_speed_m_s, 0.05)
	release(KEY_SHIFT)
	await ticks(START_TICKS)
	assert_almost_eq(await measure_speed(), BALANCE.walk_speed_m_s, 0.05)


func test_one_press_to_run_until_the_next_one() -> void:
	await _begin()
	Settings.run_press = Settings.Press.TOGGLE
	press(KEY_W)
	await ticks(START_TICKS)
	for speed: float in [BALANCE.run_speed_m_s, BALANCE.walk_speed_m_s, BALANCE.run_speed_m_s]:
		await tap(KEY_SHIFT)
		await ticks(START_TICKS)
		assert_almost_eq(await measure_speed(), speed, 0.05)


func test_one_press_to_run_ends_when_she_stops_or_crouches() -> void:
	await _begin()
	Settings.run_press = Settings.Press.TOGGLE
	press(KEY_W)
	await tap(KEY_SHIFT)
	# From one direction to another there is a moment without a key.
	release(KEY_W)
	await ticks(2)
	press(KEY_D)
	await ticks(START_TICKS)
	assert_almost_eq(await measure_speed(), BALANCE.run_speed_m_s, 0.05, "she only turns")
	release(KEY_D)
	await ticks(START_TICKS)
	press(KEY_W)
	await ticks(START_TICKS)
	assert_almost_eq(await measure_speed(), BALANCE.walk_speed_m_s, 0.05, "she had stopped")
	await tap(KEY_SHIFT)
	await tap(KEY_C)
	await ticks(START_TICKS)
	assert_almost_eq(await measure_speed(), BALANCE.crouch_speed_m_s, 0.05)
	await tap(KEY_C)
	await ticks(START_TICKS)
	assert_almost_eq(await measure_speed(), BALANCE.walk_speed_m_s, 0.05, "she had crouched")


## Otherwise she would run off later without a reason that the player sees, and be heard.
func test_a_press_to_run_counts_only_with_a_direction() -> void:
	await _begin()
	Settings.run_press = Settings.Press.TOGGLE
	await tap(KEY_SHIFT)
	await ticks(5)
	press(KEY_W)
	await ticks(START_TICKS)
	assert_almost_eq(await measure_speed(), BALANCE.walk_speed_m_s, 0.05)
	release(KEY_W)
	await ticks(START_TICKS)
	# The key goes down a moment before the direction, as it often does.
	press(KEY_SHIFT)
	await ticks(10)
	press(KEY_W)
	await ticks(5)
	release(KEY_SHIFT)
	await ticks(START_TICKS)
	assert_almost_eq(await measure_speed(), BALANCE.run_speed_m_s, 0.05)


# Crouching


func test_crouching_only_as_long_as_the_key_is_held() -> void:
	await _begin()
	await tap(KEY_C)
	assert_true(player.is_crouching(), "a short press stays")
	Settings.crouch_press = Settings.Press.HOLD
	Settings.changed.emit()
	await ticks(3)
	assert_false(player.is_crouching(), "not under the other rule")
	await tap(KEY_C)
	await ticks(3)
	assert_false(player.is_crouching(), "nor does a new one")
	press(KEY_C)
	await ticks(60)
	assert_true(player.is_crouching())
	release(KEY_C)
	await ticks(3)
	assert_false(player.is_crouching())


# Keys during a pause


func test_a_key_released_during_a_pause_is_up_afterwards() -> void:
	await _begin()
	press(KEY_W)
	press(KEY_C)
	await ticks(5)
	get_tree().paused = true
	await ticks(60)
	release(KEY_W)
	release(KEY_C)
	await ticks(5)
	get_tree().paused = false
	await ticks(START_TICKS)
	assert_almost_eq(await measure_speed(30), 0.0, 0.001, "she stands")
	assert_false(player.is_crouching(), "it was no short press")


func test_a_key_held_through_a_pause_goes_on() -> void:
	await _begin()
	press(KEY_W)
	press(KEY_C)
	await ticks(5)
	get_tree().paused = true
	await ticks(60)
	get_tree().paused = false
	await ticks(START_TICKS)
	assert_true(player.is_crouching())
	assert_almost_eq(await measure_speed(), BALANCE.crouch_speed_m_s, 0.05)
	release(KEY_C)
	await ticks(START_TICKS)
	assert_false(player.is_crouching(), "it was held long enough")


## Whoever has given E or F to a key that also chooses in the menu.
func test_a_press_during_a_pause_uses_nothing() -> void:
	await _begin()
	var thing: Interactable = Interactable.new()
	thing.position = Vector3(0.0, 1.5, -1.2)
	add_child_autofree(thing)
	watch_signals(thing)
	var lamp: PlayerLamp = player.get_node("Camera/Lamp")
	await ticks(3)
	get_tree().paused = true
	for key: Key in [KEY_E, KEY_F]:
		press(key)
	await ticks(5)
	get_tree().paused = false
	await ticks(5)
	assert_signal_not_emitted(thing, "used")
	assert_false(lamp.is_switched_on())
	for key: Key in [KEY_E, KEY_F]:
		release(key)
	await ticks(3)
	await tap(KEY_E)
	assert_signal_emit_count(thing, "used", 1, "a new press counts")
	await tap(KEY_F)
	assert_true(lamp.is_switched_on())


## Otherwise she would begin to run, or stop, without a press that was meant for her.
func test_the_key_to_run_held_through_a_pause_is_no_new_press() -> void:
	await _begin()
	Settings.run_press = Settings.Press.TOGGLE
	press(KEY_W)
	await ticks(START_TICKS)
	get_tree().paused = true
	press(KEY_SHIFT)
	await ticks(5)
	get_tree().paused = false
	await ticks(START_TICKS)
	assert_almost_eq(await measure_speed(), BALANCE.walk_speed_m_s, 0.05, "it went down during the pause")
	release(KEY_SHIFT)
	await ticks(5)
	press(KEY_SHIFT)
	await ticks(START_TICKS)
	assert_almost_eq(await measure_speed(), BALANCE.run_speed_m_s, 0.05, "a new press counts")
	get_tree().paused = true
	await ticks(5)
	get_tree().paused = false
	await ticks(START_TICKS)
	assert_almost_eq(await measure_speed(), BALANCE.run_speed_m_s, 0.05, "it was down before the pause")
	release(KEY_SHIFT)
	await ticks(START_TICKS)
	assert_almost_eq(await measure_speed(), BALANCE.run_speed_m_s, 0.05, "and she runs until the next press")


# The head bob


## The greatest way of the picture from her eyes over this time: to the side, and up or down. She
## goes along z, where the picture is between two ticks.
func _measure_bob(count: int = 120) -> Vector2:
	var most: Vector2 = Vector2.ZERO
	for index: int in count:
		await ticks(1)
		var off: Vector3 = camera.global_position - player.get_eyes()
		most = most.max(Vector2(absf(off.x), absf(off.y)))
	return most


func test_the_picture_moves_a_few_centimetres_with_her_steps() -> void:
	await _begin(Vector3(0.0, 0.0, 30.0))
	assert_eq(await _measure_bob(30), Vector2.ZERO, "not while she stands")
	player.turn_to(0.0, 0.2)
	var ahead: Vector3 = -camera.global_basis.z
	press(KEY_W)
	await ticks(START_TICKS)
	var walking: Vector2 = await _measure_bob()
	assert_between(walking.y, 0.015, 0.04)
	assert_between(walking.x, 0.005, 0.02)
	press(KEY_SHIFT)
	await ticks(START_TICKS)
	var running: Vector2 = await _measure_bob()
	assert_between(running.y, walking.y + 0.002, 0.05)
	release(KEY_SHIFT)
	press(KEY_C)
	await ticks(START_TICKS)
	var crouched: Vector2 = await _measure_bob()
	assert_between(crouched.y, 0.005, walking.y - 0.002)
	assert_almost_eq(-camera.global_basis.z, ahead, Vector3.ONE * 0.0001, "she aims at the same place")
	release(KEY_C)
	release(KEY_W)
	await ticks(60)
	assert_eq(await _measure_bob(30), Vector2.ZERO, "and is quiet again")


func test_the_bob_is_smooth_from_the_first_step_to_the_last() -> void:
	await _begin(Vector3(0.0, 0.0, 30.0))
	var before: float = 0.0
	var greatest_jump: float = 0.0
	# On a busy Mac several ticks would come before one picture, and the jump would be theirs.
	var most_steps: int = Engine.max_physics_steps_per_frame
	Engine.max_physics_steps_per_frame = 1
	# What the last picture shows, in ticks: up to one tick more or less than one can lie between two pictures.
	var shown: Array[float] = [0.0]
	var note: Callable = func() -> void:
		shown[0] = Engine.get_physics_frames() + Engine.get_physics_interpolation_fraction()
	get_tree().process_frame.connect(note)
	await ticks(2)
	var shown_before: float = shown[0]
	# Her eyes stay at one height, so the difference is the bob alone.
	for change: Callable in [press.bind(KEY_W), press.bind(KEY_SHIFT), release.bind(KEY_SHIFT), release.bind(KEY_W)]:
		change.call()
		for index: int in 60:
			await ticks(1)
			var off: float = camera.global_position.y - player.get_eyes().y
			greatest_jump = maxf(greatest_jump, absf(off - before) / maxf(shown[0] - shown_before, 1.0))
			before = off
			shown_before = shown[0]
	get_tree().process_frame.disconnect(note)
	Engine.max_physics_steps_per_frame = most_steps
	assert_between(greatest_jump, 0.0005, 0.4 * camera.bob_down_m * camera.most_bob, "metres in one tick")


func test_no_bob_while_she_swims_and_climbs() -> void:
	await _begin()
	add_rungs(Vector3(0.0, 0.0, -1.0), 30.0)
	press(KEY_W)
	assert_true(await until(func() -> bool: return player.get_motion() == Player.Motion.CLIMB, 3.0))
	await ticks(60)
	assert_eq((await _measure_bob()).x, 0.0, "on rungs")
	release(KEY_W)
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	player.place_at(Vector3(20.0, 0.0, 20.0))
	assert_true(await until(func() -> bool: return player.get_motion() == Player.Motion.SWIM, 3.0))
	press(KEY_W)
	await ticks(120)
	var swimming: Vector2 = await _measure_bob()
	assert_eq(player.get_motion(), Player.Motion.SWIM)
	assert_almost_eq(swimming, Vector2.ZERO, Vector2.ONE * 0.0001)


func test_without_the_head_bob_nothing_moves_the_picture() -> void:
	pictures_often()
	await _begin(Vector3(0.0, 0.0, 30.0))
	press(KEY_W)
	await ticks(60)
	Settings.head_bob = false
	await ticks(2)
	assert_eq(await _measure_bob(), Vector2.ZERO)
	release(KEY_W)
	await ticks(START_TICKS)
	# A blow is only marked at the edge of the picture.
	player.get_target_body().hit(player.global_position + player.global_basis.x)
	await ticks(1)
	var cover: ShaderMaterial = (player.get_node("Condition/Picture/Cover") as ColorRect).material
	var mark: Vector2 = cover.get_shader_parameter(&"blow")
	assert_gt(mark.x, 0.5, "the mark is on her right")
	for index: int in 5:
		await get_tree().process_frame
		assert_eq(camera.rotation.z, 0.0)
		assert_eq(Vector2(camera.h_offset, camera.v_offset), Vector2.ZERO)


func test_without_the_head_bob_the_gun_keeps_still_too() -> void:
	pictures_often()
	await _begin(Vector3(0.0, 0.0, 30.0))
	var gun: Node3D = player.get_node("Camera/Weapons/View/Gun")
	await tap(KEY_Q)
	press(KEY_W)
	await ticks(120)
	assert_gt(await _measure_gun(gun), 0.002)
	Settings.head_bob = false
	await ticks(60)
	assert_almost_eq(await _measure_gun(gun), 0.0, 0.0001)


## Between the lowest and the highest place of the gun in her hands.
func _measure_gun(gun: Node3D) -> float:
	var lowest: float = INF
	var highest: float = -INF
	for index: int in 60:
		await get_tree().process_frame
		lowest = minf(lowest, gun.position.y)
		highest = maxf(highest, gun.position.y)
	return highest - lowest


# Texts that name a key


func test_a_prompt_names_the_key_of_the_settings() -> void:
	await _begin()
	var thing: Interactable = Interactable.new()
	thing.position = Vector3(0.0, 1.5, -1.2)
	thing.prompt = "Відчинити"
	add_child_autofree(thing)
	watch_signals(thing)
	await ticks(3)
	var label: Label = player.get_node("Screen/Reach")
	assert_eq(label.text, "E – Відчинити")
	_give_key(&"interact", KEY_T)
	await ticks(3)
	assert_eq(label.text, "T – Відчинити")
	await tap(KEY_E)
	assert_signal_not_emitted(thing, "used")
	await tap(KEY_T)
	assert_signal_emit_count(thing, "used", 1)
	thing.price = 1
	(player.get_node("Purse") as PlayerPurse).add_matches(1)
	await ticks(3)
	assert_eq(label.text, "T – Відчинити – 1 сірник")


## The words beside the names are tested where they belong.
func test_the_names_of_the_keys_follow_the_language() -> void:
	await _begin()
	var thing: Interactable = Interactable.new()
	thing.position = Vector3(0.0, 1.5, -1.2)
	thing.prompt = "…"
	add_child_autofree(thing)
	var hint: Label = player.get_node("Camera/Lamp/Hints/Hint")
	var label: Label = player.get_node("Screen/Reach")
	_give_key(&"interact", KEY_SPACE)
	var button: InputEventMouseButton = InputEventMouseButton.new()
	button.button_index = MOUSE_BUTTON_MIDDLE
	Settings.set_key(&"lamp", button)
	assert_true(await until(func() -> bool: return hint.visible, 10.0), "she stands in the dark")
	var names: Dictionary[String, Array] = {
		"en": ["Space – …", "middle mouse button – "], "uk": ["Пробіл – …", "середня кнопка миші – "],
	}
	assert_eq(label.text, names["uk"][0])
	assert_string_starts_with(hint.text, names["uk"][1] as String)
	for language: String in names:
		Settings.language = language
		Settings.apply()
		await ticks(3)
		assert_eq(label.text, names[language][0])
		assert_string_starts_with(hint.text, names[language][1] as String)


## Also if the key changes while the hint is seen.
func test_the_hints_of_the_lamp_name_the_keys_of_the_settings() -> void:
	await _begin()
	var lamp: PlayerLamp = player.get_node("Camera/Lamp")
	var hint: Label = lamp.get_node("Hints/Hint")
	_give_key(&"lamp", KEY_L)
	assert_true(await until(func() -> bool: return hint.visible, 10.0), "she stands in the dark")
	assert_eq(hint.text, "L – лампа")
	_give_key(&"lamp", KEY_G)
	assert_eq(hint.text, "G – лампа")
	lamp.set_charge_s(BALANCE.lamp_dims_below_s * 0.5)
	await tap(KEY_G)
	assert_true(hint.visible)
	assert_eq(hint.text, "R – крутити ручку (тримати)")
	_give_key(&"crank", KEY_X)
	assert_eq(hint.text, "X – крутити ручку (тримати)")
	press(KEY_X)
	assert_true(await until(func() -> bool: return not hint.visible, lamp.crank_known_after_s + 0.5), "she knows it now")
	assert_true(lamp.is_cranking())


func test_the_notes_of_the_purse_name_the_keys_of_the_settings() -> void:
	await _begin()
	var purse: PlayerPurse = player.get_node("Purse")
	var map: PlayerMap = player.get_node("Map")
	var weapons: PlayerWeapons = player.get_node("Camera/Weapons")
	var note: Label = purse.get_node("Screen/Note")
	purse.add_matches(BALANCE.map_price_matches - purse.get_matches())
	var offer: Interactable = (load("res://level/trade/map_crate.tscn") as PackedScene).instantiate()
	offer.position = Vector3(0.0, 0.0, -1.3)
	offer.rotation.y = PI
	add_child_autofree(offer)
	player.turn_to(0.0, -0.55)
	_give_key(&"map", KEY_N)
	await ticks(3)
	await tap(KEY_E)
	assert_true(map.is_unfolded(), "by itself")
	assert_eq(note.text, "Сірники: 0\nN – скласти")
	_give_key(&"map", KEY_TAB)
	assert_eq(note.text, "Сірники: 0\nTab – скласти")
	await tap(KEY_TAB)
	assert_false(map.is_unfolded())
	assert_eq(note.text, "Сірники: 0\nTab – мапа")
	purse.add_rags(1)
	weapons.set_damp(true)
	_give_key(&"interact", KEY_T)
	await tap(KEY_Q)
	await ticks(30)
	assert_eq(note.text, "T – протерти рушницю")
	player.turn_to(PI)
	await ticks(3)
	await tap(KEY_T)
	assert_false(weapons.is_damp())
	assert_eq(note.text, "Ганчірки: 0")
