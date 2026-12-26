extends PlayerTest
## Criterion 1.8 in the scene that the app starts: the keys of specification/UX.md, sent as
## real events, move the player there, and the debug keys change the water. Esc stops all that.


var game: Node3D


func before_each() -> void:
	game = add_child_autofree((load("res://level/game.tscn") as PackedScene).instantiate())
	player = game.get_node("Player")
	await ticks(5)


func after_each() -> void:
	super()
	get_tree().paused = false
	MousePointer.set_caught(false)


func test_esc_stops_the_whole_game() -> void:
	var pause: PauseMenu = game.get_node("PauseMenu")
	# The player does this only in a real window.
	MousePointer.set_caught(true)
	press(KEY_ESCAPE)
	release(KEY_ESCAPE)
	assert_true(pause.is_open())
	assert_false(MousePointer.is_caught(), "the mouse is free for the menu")
	var start: Vector3 = feet()
	press(KEY_W)
	press(KEY_F1)
	release(KEY_F1)
	await ticks(60)
	assert_eq(feet(), start)
	assert_eq(WaterSystem.get_state(), WaterSystem.State.WORKING, "the debug keys wait too")
	for path: String in ["DryFord/CrowdDirector", "DryFord/Characters", "DryFord/Enemies", "DryFord/Bell", "DebugKeys"]:
		assert_false(game.get_node(path).can_process(), path)
	press(KEY_ESCAPE)
	release(KEY_ESCAPE)
	assert_false(pause.is_open())
	assert_true(MousePointer.is_caught(), "the mouse turns her head again")
	await _until_paused(false)
	await ticks(60)
	assert_gt(start.distance_to(feet()), 1.0, "she walks, because the key is still down")


## The boat and the lowest tier are bodies that the physics of the engine follows. It writes an
## error if a pause ends in the middle of its tick, and GUT counts that as a failure.
func test_the_pause_does_no_harm_to_what_moves_with_the_water() -> void:
	var pause: PauseMenu = game.get_node("PauseMenu")
	# Otherwise the water has arrived before the last pause, if the computer is busy.
	pictures_often()
	press(KEY_F1)
	release(KEY_F1)
	await ticks(60)
	for time: int in 20:
		for is_open: bool in [true, false]:
			press(KEY_ESCAPE)
			release(KEY_ESCAPE)
			assert_eq(pause.is_open(), is_open)
			await _until_paused(is_open)
			await get_tree().process_frame
		assert_true(WaterSystem.is_moving())


## The game goes on a moment after the menu has been shut, between two physics ticks. In a test
## many of them can pass from one picture to the next, or none at all.
func _until_paused(is_paused: bool) -> void:
	for picture: int in 1000:
		if get_tree().paused == is_paused:
			return
		await get_tree().process_frame
	fail_test("the pause does not begin or end")


func test_the_keys_work_in_the_game() -> void:
	var start: Vector3 = feet()
	press(KEY_W)
	await ticks(60)
	var walked: float = start.distance_to(feet())
	press(KEY_SHIFT)
	await ticks(60)
	var ran: float = start.distance_to(feet()) - walked
	assert_gt(walked, 1.5, "metres in the first second")
	assert_gt(ran, walked * 1.5, "metres in a second with Shift")
	release(KEY_SHIFT)
	release(KEY_W)
	move_mouse(Vector2(100.0, 0.0))
	assert_lt(player.rotation.y, -0.05, "looks to the right")
	press(KEY_C)
	await ticks(40)
	assert_true(player.is_crouching())
	release(KEY_C)
	var states: Dictionary[Key, WaterSystem.State] = {
		KEY_F1: WaterSystem.State.DROUGHT, KEY_F2: WaterSystem.State.WORKING, KEY_F3: WaterSystem.State.SURGE,
	}
	for key: Key in states:
		press(key)
		release(key)
		assert_eq(WaterSystem.get_state(), states[key])
		assert_true(WaterSystem.is_moving(), "a transition, not a jump")
