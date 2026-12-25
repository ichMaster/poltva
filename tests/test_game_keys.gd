extends PlayerTest
## Criterion 1.8 in the scene that the app starts: the keys of specification/UX.md, sent as
## real events, move the player there, and the debug keys change the water.


func test_the_keys_work_in_the_game() -> void:
	var game: Node3D = add_child_autofree((load("res://level/game.tscn") as PackedScene).instantiate())
	player = game.get_node("Player")
	await ticks(5)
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
