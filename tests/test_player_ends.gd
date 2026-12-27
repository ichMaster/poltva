extends PlayerTest
## What the end of the story does to the player: the time for the choice that runs out, the dam
## that cracks, and the final shot, in which she is not needed any more. Everything comes from
## QuestState, as in the game.

## High above the water of the surge that follows the crack. The dam is at z −100.7.
const NEAR: Vector3 = Vector3(0.0, 10.0, -92.0)
const FAR: Vector3 = Vector3(0.0, 10.0, 0.0)
const SHAKE_S: float = 1.5
const FADE_S: float = 1.0
## Below the ceiling of the pool, where the water of the surge holds her under.
const POOL: Vector3 = Vector3(60.0, -1.45, 0.0)

var camera: PlayerView
var condition: PlayerCondition
var lamp: PlayerLamp
var weapons: PlayerWeapons
var _noises: Array[StringName] = []


func before_each() -> void:
	for place: Vector3 in [NEAR, FAR]:
		add_block(place, Vector3(30.0, 0.5, 12.0))
	NoiseBus.noise_emitted.connect(_on_noise)


func after_each() -> void:
	get_tree().paused = false
	NoiseBus.noise_emitted.disconnect(_on_noise)
	Settings.head_bob = true
	super()
	QuestState._to_load = null
	QuestState.start_level(Transform3D.IDENTITY)


func _on_noise(_position: Vector3, _radius: float, source: StringName) -> void:
	_noises.append(source)


func _begin(place: Vector3 = NEAR) -> void:
	if is_instance_valid(player):
		remove_child(player)
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	QuestState.set_place(5, Transform3D(Basis.IDENTITY, place))
	await start_at(place)
	camera = player.get_node("Camera")
	condition = player.get_node("Condition")
	lamp = player.get_node("Camera/Lamp")
	weapons = player.get_node("Camera/Weapons")
	watch_signals(player)


func _wait(seconds: float) -> void:
	await ticks(roundi(seconds / TICK_S))


func _failures() -> int:
	return get_signal_emit_count(player, "player_failed")


func _has_failed() -> bool:
	return _failures() > 0


## The greatest way of the picture from her eyes over this time, while she stands.
func _measure_shaking(seconds: float) -> float:
	var most: float = 0.0
	for index: int in roundi(seconds / TICK_S):
		await ticks(1)
		most = maxf(most, camera.global_position.distance_to(player.get_eyes()))
	return most


# The time for the choice


func test_who_does_not_choose_in_time_fails_and_can_try_again() -> void:
	await _begin()
	QuestState.begin_stage(5)
	press(KEY_D)
	await ticks(60)
	release(KEY_D)
	await _wait(BALANCE.choice_time_s - 1.0 - 0.2)
	assert_true(player.takes_keys())
	assert_gt(feet().distance_to(NEAR), 1.0)
	await _wait(0.4)
	assert_false(player.takes_keys(), "the time is over")
	assert_false(player.get_target_body().is_active)
	assert_true(await until(_has_failed, FADE_S))
	assert_signal_emitted_with_parameters(player, "player_failed", [&"too_late"])
	assert_almost_eq(feet(), NEAR, Vector3.ONE * 0.001)
	assert_true(player.takes_keys())
	assert_true(QuestState.can_choose())
	await _wait(3.0)
	assert_eq(_failures(), 1)


## Whichever comes first, in the same moment or while the picture goes dark.
func test_two_failures_in_one_moment_count_once() -> void:
	for pause_s: float in [0.0, 0.3]:
		for causes: Array[StringName] in [[&"hits", &"too_late"], [&"too_late", &"hits"]] as Array[Array]:
			await _begin()
			QuestState.begin_stage(5)
			condition._hits = BALANCE.player_max_hits - 1
			for cause: StringName in causes:
				if cause == &"hits":
					player.get_target_body().hit(feet() + Vector3.RIGHT)
				else:
					QuestState.choice_missed.emit()
				await _wait(pause_s)
			assert_true(await until(_has_failed, FADE_S))
			await _wait(3.0)
			assert_eq(_failures(), 1, "%s" % [causes])
			assert_signal_emitted_with_parameters(player, "player_failed", [causes[0]])
			assert_true(player.takes_keys())
			QuestState.start_level(Transform3D.IDENTITY)


## The pause menu asks QuestState and not her, and the game still stands.
func test_back_to_the_checkpoint_from_the_pause_menu() -> void:
	await _begin(FAR)
	QuestState.set_checkpoint(2, Transform3D(Basis(Vector3.UP, 0.7), FAR))
	press(KEY_W)
	await ticks(60)
	player.get_target_body().hit(feet() + Vector3.RIGHT)
	get_tree().paused = true
	await ticks(5)
	release(KEY_W)
	QuestState.report_failure(&"restart")
	get_tree().paused = false
	await ticks(10)
	assert_almost_eq(feet(), FAR, Vector3.ONE * 0.001)
	assert_almost_eq(player.rotation.y, 0.7, 0.001)
	assert_eq(condition.get_hits(), 0)
	assert_true(player.takes_keys())
	assert_eq(_failures(), 0)


# The dam cracks


func test_the_view_shakes_when_the_dam_cracks_and_settles() -> void:
	await _begin()
	player.turn_to(0.4, 0.2)
	var ahead: Vector3 = -camera.global_basis.z
	assert_eq(await _measure_shaking(0.2), 0.0)
	QuestState.begin_stage(5)
	assert_gt(await _measure_shaking(0.4), 0.02)
	var later: float = await _measure_shaking(0.4)
	assert_gt(later, 0.01)
	assert_lt(await _measure_shaking(0.4), later, "it gets weaker")
	assert_almost_eq(-camera.global_basis.z, ahead, Vector3.ONE * 0.0001, "she looks at the same place")
	await _wait(SHAKE_S - 1.2 + 0.05)
	assert_eq(await _measure_shaking(1.0), 0.0, "and it is over")
	# The first signal comes before the picture, and many ticks may have passed since the last one.
	await get_tree().process_frame
	await get_tree().process_frame
	assert_eq(camera.rotation.z, 0.0)


func test_the_picture_tilts_while_it_shakes() -> void:
	pictures_often()
	await _begin()
	QuestState.begin_stage(5)
	var most: float = 0.0
	for index: int in 5:
		await get_tree().process_frame
		most = maxf(most, absf(camera.rotation.z))
	assert_between(rad_to_deg(most), 0.1, 3.0)


func test_it_shakes_less_far_away_and_without_the_head_bob() -> void:
	var most: Array[float] = []
	for place: Vector3 in [NEAR, FAR]:
		for bob: bool in [true, false]:
			await _begin(place)
			Settings.head_bob = bob
			QuestState.begin_stage(5)
			most.append(await _measure_shaking(SHAKE_S))
	gut.p("near, near without bob, far, far without bob: %s m" % [most])
	assert_lt(most[2], most[0] * 0.5, "a hundred metres away")
	assert_gt(most[2], most[0] * 0.1, "but it is felt there too")
	assert_between(most[1], 0.001, most[0] * 0.3)
	assert_between(most[3], 0.0002, most[2] * 0.3)


func test_she_walks_and_looks_while_it_shakes() -> void:
	await _begin(FAR)
	QuestState.begin_stage(5)
	press(KEY_W)
	await ticks(20)
	assert_almost_eq(await measure_speed(40), BALANCE.walk_speed_m_s, 0.05)
	move_mouse(Vector2(200.0, -50.0))
	assert_lt(player.rotation.y, -0.1)
	assert_gt(camera.rotation.x, 0.03)


## Whoever comes back before the choice hears it crack again. After the choice it is over.
func test_it_shakes_again_only_before_the_choice() -> void:
	await _begin()
	QuestState.begin_stage(5)
	await _wait(SHAKE_S + 0.1)
	QuestState.report_failure(&"hits")
	assert_gt(await _measure_shaking(0.5), 0.02)
	await _wait(SHAKE_S)
	assert_true(QuestState.choose(QuestState.SILENCE))
	assert_eq(await _measure_shaking(0.5), 0.0)
	QuestState.report_failure(&"hits")
	assert_eq(await _measure_shaking(0.5), 0.0)


func test_in_a_loaded_game_too() -> void:
	for choice: StringName in [&"", QuestState.TRUTH, QuestState.SILENCE]:
		var save: SaveGame = SaveGame.new()
		save.stage = 5
		save.water = WaterSystem.State.DROUGHT if choice.is_empty() else WaterSystem.State.SURGE
		save.choice = choice
		QuestState._to_load = save
		QuestState.set_place(5, Transform3D(Basis.IDENTITY, NEAR))
		if is_instance_valid(player):
			remove_child(player)
		player = PLAYER.instantiate()
		add_child_autofree(player)
		camera = player.get_node("Camera")
		await ticks(1)
		assert_eq(await _measure_shaking(0.5) > 0.02, choice.is_empty(), "with the choice \"%s\"" % choice)


# The final shot


## From here on the level can end. The bell does not ring, so noises would be heard.
func _choose() -> void:
	QuestState.begin_stage(5)
	assert_true(QuestState.choose(QuestState.SILENCE))


## Only the light of her lamp may stay until the picture has gone dark.
func _assert_nothing_is_left(when: String, but_the_light: bool = false) -> void:
	for node: Node in player.find_children("*", "CanvasItem", true, false):
		# The sheet of the map is drawn into a texture and not onto the screen.
		if node.get_viewport() == player.get_viewport():
			assert_false((node as CanvasItem).is_visible_in_tree(), "%s %s" % [node.name, when])
	for node: Node in player.find_children("*", "VisualInstance3D", true, false):
		if not (but_the_light and node is Light3D):
			assert_false((node as Node3D).is_visible_in_tree(), "%s %s" % [node.name, when])
	for node: Node in player.find_children("*", "AudioStreamPlayer", true, false):
		assert_false((node as AudioStreamPlayer).playing, "%s %s" % [node.name, when])
	for node: Node in player.find_children("*", "AudioStreamPlayer3D", true, false):
		assert_false((node as AudioStreamPlayer3D).playing, "%s %s" % [node.name, when])
	var target: Target = player.get_target_body()
	assert_null(Target.find_player(get_tree()), when)
	assert_eq([target.is_active, target.lamp_is_on, target.holds_weapon], [false, false, false], when)
	assert_false(player.takes_keys(), when)


## With everything on that can be seen or heard of her: the gun, which drips, the lamp, the crank,
## the number of harpoons, a note, a hint and a prompt, and the edge of the picture after a hit.
func test_nothing_of_hers_is_left_when_the_level_ends() -> void:
	await _begin(FAR)
	_choose()
	var purse: PlayerPurse = player.get_node("Purse")
	var thing: Interactable = Interactable.new()
	thing.position = FAR + Vector3(0.0, 1.5, -1.2)
	thing.prompt = "Відчинити"
	add_child_autofree(thing)
	watch_signals(thing)
	weapons.set_damp(true)
	purse.add_rags(1)
	lamp.set_charge_s(BALANCE.lamp_dims_below_s * 0.9)
	await tap(KEY_F)
	await tap(KEY_Q)
	press(KEY_R)
	await ticks(30)
	player.get_target_body().hit(feet() + Vector3.RIGHT)
	await ticks(5)
	for path: String in ["Camera/Weapons/Screen/Count", "Purse/Screen/Note", "Screen/Reach", "Condition/Picture/Cover"]:
		assert_true((player.get_node(path) as CanvasItem).is_visible_in_tree(), path)
	assert_true(player.get_target_body().holds_weapon)
	assert_true(lamp.is_lit())
	assert_true(lamp.is_cranking())
	QuestState.end_level()
	_assert_nothing_is_left("at once", true)
	_noises.clear()
	release(KEY_R)
	await _press_everything(thing)
	_assert_nothing_is_left("after every key")
	assert_eq(_noises, [] as Array[StringName])


## The keys that she holds when the level ends, and new ones.
func _press_everything(thing: Interactable) -> void:
	var place: Vector3 = feet()
	var look: Vector2 = Vector2(player.rotation.y, camera.rotation.x)
	var charge: float = lamp.get_charge_s()
	for key: Key in [KEY_W, KEY_SHIFT, KEY_E, KEY_F, KEY_R, KEY_Q, KEY_M, KEY_C]:
		press(key)
		click()
		move_mouse(Vector2(50.0, 30.0))
		await ticks(20)
		release(key)
	assert_almost_eq(feet(), place, Vector3.ONE * 0.001)
	assert_eq(Vector2(player.rotation.y, camera.rotation.x), look)
	assert_eq(lamp.get_charge_s(), charge)
	assert_signal_not_emitted(thing, "used")


func test_a_map_and_a_hint_go_too() -> void:
	await _begin(FAR)
	_choose()
	var map: PlayerMap = player.get_node("Map")
	(player.get_node("Purse") as PlayerPurse).set_map(WaterSystem.State.SURGE)
	var hint: Label = lamp.get_node("Hints/Hint")
	assert_true(await until(func() -> bool: return hint.is_visible_in_tree(), 10.0), "it is dark here")
	await tap(KEY_M)
	assert_true(map.is_unfolded())
	assert_true((map.get_node("Screen/Picture") as CanvasItem).is_visible_in_tree())
	QuestState.end_level()
	_assert_nothing_is_left("at once")
	await ticks(60)
	_assert_nothing_is_left("later")
	assert_false(map.is_unfolded())


func test_she_stops_in_the_middle_of_a_run_and_of_a_blow() -> void:
	await _begin(FAR)
	_choose()
	press(KEY_W)
	press(KEY_SHIFT)
	await ticks(60)
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT
	event.pressed = true
	Input.parse_input_event(event)
	event = event.duplicate()
	event.pressed = false
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	await ticks(3)
	assert_true(weapons.is_drawn())
	QuestState.end_level()
	_noises.clear()
	var place: Vector3 = feet()
	await ticks(60)
	assert_lt(feet().distance_to(place), 1.0, "she comes to rest")
	assert_eq(player.velocity, Vector3.ZERO)
	assert_eq(_noises, [] as Array[StringName])
	_assert_nothing_is_left("after a run")


func test_nobody_hurts_her_any_more_and_she_does_not_drown() -> void:
	await _begin(FAR)
	add_block(POOL, Vector3(10.0, 0.5, 10.0))
	add_block(POOL + Vector3.UP * 5.0, Vector3(10.0, 2.6, 10.0))
	QuestState.begin_stage(5)
	QuestState.choose(QuestState.SILENCE)
	WaterSystem.set_state_immediately(WaterSystem.State.DROUGHT)
	player.place_at(POOL)
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	assert_true(await until(player.is_under_water, 1.0))
	await ticks(3)
	var ears: int = AudioServer.get_bus_index(&"Ears")
	assert_true(AudioServer.is_bus_effect_enabled(ears, 0))
	QuestState.end_level()
	assert_false(AudioServer.is_bus_effect_enabled(ears, 0), "the final shot is heard with dry ears")
	for index: int in BALANCE.player_max_hits + 1:
		player.get_target_body().hit(feet() + Vector3.RIGHT)
		await _wait(BALANCE.hit_pause_s + 0.1)
	await _wait(BALANCE.air_s + 3.0)
	assert_true(player.is_under_water())
	assert_false(AudioServer.is_bus_effect_enabled(ears, 0))
	assert_eq(_failures(), 0)
	assert_eq(condition.get_hits(), 0)
	_assert_nothing_is_left("under water")


## Otherwise she would be sent back to the checkpoint in the middle of the final shot, and the
## water with her.
func test_a_failure_that_has_begun_is_forgotten() -> void:
	await _begin(FAR)
	_choose()
	condition._hits = BALANCE.player_max_hits - 1
	player.get_target_body().hit(feet() + Vector3.RIGHT)
	await _wait(0.4)
	assert_false(player.takes_keys())
	watch_signals(QuestState)
	QuestState.end_level()
	await _wait(3.0)
	assert_eq(_failures(), 0)
	assert_signal_not_emitted(QuestState, "checkpoint_restored")
	_assert_nothing_is_left("after a failure")
	QuestState.report_failure(&"restart")
	await ticks(3)
	_assert_nothing_is_left("whoever sends her back")
