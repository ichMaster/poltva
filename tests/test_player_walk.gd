extends PlayerTest
## The player on dry ground: keys, speeds, crouching, looking, steps, ramps, moving ground.


func before_each() -> void:
	WaterSystem.set_state_immediately(WaterSystem.State.DROUGHT)


func test_each_key_moves_her_its_way() -> void:
	add_block(Vector3.ZERO, Vector3(40.0, 0.5, 40.0))
	await start_at(Vector3.ZERO)
	var ways: Dictionary[Key, Vector3] = {
		KEY_W: Vector3.FORWARD, KEY_S: Vector3.BACK, KEY_A: Vector3.LEFT, KEY_D: Vector3.RIGHT,
	}
	for yaw: float in [0.0, 0.7]:
		for key: Key in ways:
			player.place_at(Vector3.ZERO, yaw)
			press(key)
			await ticks(60)
			release(key)
			var way: Vector3 = ways[key].rotated(Vector3.UP, yaw)
			assert_gt(feet().dot(way), 1.8, "%s at yaw %.1f" % [OS.get_keycode_string(key), yaw])
			assert_lt((feet() - feet().dot(way) * way).length(), 0.01, "straight")
			await ticks(20)


func test_speeds_are_those_of_the_balance() -> void:
	add_block(Vector3.ZERO, Vector3(80.0, 0.5, 80.0))
	await start_at(Vector3(0.0, 0.0, 30.0))
	press(KEY_W)
	await ticks(30)
	assert_almost_eq(await measure_speed(), BALANCE.walk_speed_m_s, 0.01, "walk")
	press(KEY_D)
	await ticks(30)
	assert_almost_eq(await measure_speed(), BALANCE.walk_speed_m_s, 0.01, "two keys are not faster")
	release(KEY_D)
	press(KEY_SHIFT)
	await ticks(30)
	assert_almost_eq(await measure_speed(), BALANCE.run_speed_m_s, 0.01, "run")
	assert_gt(BALANCE.run_speed_m_s, BALANCE.walk_speed_m_s * 1.5, "running is another gait and not a fast walk")
	assert_lt(BALANCE.crouch_speed_m_s, BALANCE.walk_speed_m_s * 0.75)
	press(KEY_C)
	await ticks(30)
	assert_almost_eq(await measure_speed(), BALANCE.crouch_speed_m_s, 0.01, "crouch, also with Shift")


func test_starts_and_stops_smoothly() -> void:
	add_block(Vector3.ZERO, Vector3(40.0, 0.5, 40.0))
	await start_at(Vector3.ZERO)
	press(KEY_W)
	await ticks(2)
	assert_between(player.velocity.length(), 0.1, BALANCE.walk_speed_m_s * 0.5)
	assert_true(await until(func() -> bool: return player.velocity.length() > BALANCE.walk_speed_m_s - 0.01, 0.25))
	release(KEY_W)
	await ticks(2)
	assert_gt(player.velocity.length(), BALANCE.walk_speed_m_s * 0.5)
	assert_true(await until(func() -> bool: return player.velocity.is_zero_approx(), 0.25))


func test_crouches_while_the_key_is_held_and_stays_after_a_tap() -> void:
	add_block(Vector3.ZERO, Vector3(10.0, 0.5, 10.0))
	await start_at(Vector3.ZERO)
	var standing_eyes: float = player.get_eyes().y
	assert_between(standing_eyes, 1.5, BALANCE.stand_height_m)
	press(KEY_C)
	await ticks(40)
	assert_true(player.is_crouching())
	assert_almost_eq(_body_height(), BALANCE.crouch_height_m, 0.001)
	assert_between(player.get_eyes().y, 0.7, BALANCE.crouch_height_m)
	release(KEY_C)
	await ticks(30)
	assert_false(player.is_crouching(), "held and released")
	assert_almost_eq(_body_height(), BALANCE.stand_height_m, 0.001)
	assert_almost_eq(player.get_eyes().y, standing_eyes, 0.001)
	await tap(KEY_C)
	await ticks(60)
	assert_true(player.is_crouching(), "one tap")
	await tap(KEY_C)
	await ticks(10)
	assert_false(player.is_crouching(), "a second tap")


func _body_height() -> float:
	return ((player.get_node("Body") as CollisionShape3D).shape as CapsuleShape3D).height


func test_does_not_stand_up_without_room() -> void:
	add_block(Vector3.ZERO, Vector3(10.0, 0.5, 10.0))
	add_block(Vector3(0.0, 1.5, 0.0), Vector3(2.0, 0.3, 2.0))
	await start_at(Vector3(0.0, 0.0, 3.0))
	press(KEY_C)
	press(KEY_W)
	assert_true(await until(func() -> bool: return feet().z < 0.0, 5.0), "under the ceiling")
	release(KEY_C)
	await ticks(20)
	assert_true(player.is_crouching(), "no room to stand")
	assert_true(await until(func() -> bool: return feet().z < -1.0, 5.0))
	assert_true(player.is_crouching(), "half under it")
	assert_true(await until(func() -> bool: return not player.is_crouching(), 1.0), "stands up behind it")
	assert_lt(feet().z, -1.25)


func test_crawls_through_the_gap_in_the_brickwork() -> void:
	add_block(Vector3.ZERO, Vector3(10.0, 0.5, 10.0))
	for side: float in [-1.0, 1.0]:
		add_block(Vector3(side * 1.45, 3.0, 0.0), Vector3(2.0, 3.0, 0.25))
	add_block(Vector3(0.0, 3.0, 0.0), Vector3(0.9, 1.9, 0.25))
	# Not quite in the middle of the gap, as somebody comes who plays.
	await start_at(Vector3(0.12, 0.0, 2.0))
	press(KEY_W)
	await ticks(120)
	assert_gt(feet().z, 0.2, "standing she does not fit")
	press(KEY_C)
	assert_true(await until(func() -> bool: return feet().z < -1.0, 4.0), "crouched she does")


func test_looks_with_the_mouse_up_to_a_limit() -> void:
	add_block(Vector3.ZERO, Vector3(10.0, 0.5, 10.0))
	await start_at(Vector3.ZERO)
	var camera: Camera3D = player.get_node("Camera")
	move_mouse(Vector2(100.0, 0.0))
	assert_lt(player.rotation.y, -0.05, "to the right")
	var turned: float = player.rotation.y
	move_mouse(Vector2(-100.0, 0.0))
	assert_almost_eq(player.rotation.y, 0.0, 0.001, "and back by the same amount")
	move_mouse(Vector2(0.0, -100.0))
	assert_almost_eq(camera.rotation.x, -turned, 0.001, "up")
	move_mouse(Vector2(0.0, -10000.0))
	assert_between(rad_to_deg(camera.rotation.x), 80.0, 89.9, "never over the top")
	move_mouse(Vector2(0.0, 20000.0))
	assert_between(rad_to_deg(camera.rotation.x), -89.9, -80.0, "nor under her feet")
	assert_almost_eq(player.rotation.y, 0.0, 0.001)
	player.turn_to(1.0, 4.0)
	assert_between(rad_to_deg(camera.rotation.x), 80.0, 89.9, "turn_to keeps the limit")


## Notes the keys that nobody before it has kept to itself, as the pause menu gets them.
class Listener:
	extends Node

	var keys: Array[Key] = []

	func _unhandled_input(event: InputEvent) -> void:
		if event is InputEventKey and event.is_pressed():
			keys.append((event as InputEventKey).physical_keycode)


## It belongs to the pause menu, which comes after her in the tree and before her with its keys, or
## the other way round.
func test_escape_is_not_hers() -> void:
	add_block(Vector3.ZERO, Vector3(10.0, 0.5, 10.0))
	var before: Listener = add_child_autofree(Listener.new())
	await start_at(Vector3.ZERO)
	var after: Listener = add_child_autofree(Listener.new())
	await tap(KEY_ESCAPE)
	assert_eq([before.keys, after.keys], [[KEY_ESCAPE] as Array[Key], [KEY_ESCAPE] as Array[Key]])
	move_mouse(Vector2(100.0, 0.0))
	assert_lt(player.rotation.y, -0.05, "she still looks round")
	var turned: float = player.rotation.y
	click()
	await ticks(2)
	assert_almost_eq(player.rotation.y, turned, 0.0001)
	assert_true((player.get_node("Camera/Weapons") as PlayerWeapons).is_drawn(), "and a click is hers at once")


func test_walks_up_and_down_steps_and_the_view_stays_smooth() -> void:
	var step: float = BALANCE.step_height_m
	add_block(Vector3.ZERO, Vector3(4.0, 0.5, 20.0))
	for index: int in 3:
		add_block(Vector3(0.0, step * (index + 1), -2.0 - index), Vector3(4.0, step, 1.0))
	await start_at(Vector3(0.0, 0.0, 0.0))
	press(KEY_W)
	var eyes: float = player.get_eyes().y
	var highest: float = 0.0
	var greatest_jump: float = 0.0
	while feet().z > -7.0:
		await ticks(1)
		assert_true(player.is_on_ground(), "at z %.2f" % feet().z)
		highest = maxf(highest, feet().y)
		greatest_jump = maxf(greatest_jump, absf(player.get_eyes().y - eyes))
		eyes = player.get_eyes().y
		if not player.is_on_ground() or feet().z > 0.5:
			break
		if feet().z < -4.6 and feet().y > 0.01:
			# The way down from the third step is higher than a step.
			break
	assert_almost_eq(highest, step * 3.0, 0.001, "up all three")
	assert_lt(greatest_jump, step * 0.25, "the eyes in one tick")
	release(KEY_W)
	await ticks(60)
	player.place_at(Vector3(0.0, step * 3.0, -4.0), PI)
	await ticks(3)
	press(KEY_W)
	for tick: int in 150:
		await ticks(1)
		if not player.is_on_ground():
			fail_test("off the ground on the way down at %s" % feet())
			break
	assert_almost_eq(feet().y, 0.0, 0.001, "down all three")
	assert_gt(feet().z, 0.0)


func test_is_stopped_by_what_is_higher_than_a_step() -> void:
	add_block(Vector3.ZERO, Vector3(10.0, 0.5, 10.0))
	add_block(Vector3(0.0, BALANCE.step_height_m + 0.05, -3.0), Vector3(10.0, 0.4, 2.0))
	await start_at(Vector3.ZERO)
	press(KEY_W)
	press(KEY_SHIFT)
	await ticks(120)
	assert_almost_eq(feet().y, 0.0, 0.001)
	assert_gt(feet().z, -2.0)


func test_walks_and_runs_over_ramps_without_leaving_the_ground() -> void:
	var rise: float = 3.0
	var length: float = rise / tan(deg_to_rad(40.0))
	add_block(Vector3(0.0, 0.0, 3.0), Vector3(4.0, 0.5, 6.0))
	add_block(Vector3(0.0, rise, -length * 0.5), Vector3(4.0, rise, length), Block.Form.RAMP)
	add_block(Vector3(0.0, rise, -length - 3.0), Vector3(4.0, 0.5, 6.0))
	await start_at(Vector3(0.0, 0.0, 2.0))
	for key: Key in [KEY_W, KEY_S]:
		press(key)
		press(KEY_SHIFT)
		for tick: int in 130:
			await ticks(1)
			if not player.is_on_ground():
				fail_test("off the ground at %s" % feet())
				break
		release(key)
		release(KEY_SHIFT)
		await ticks(30)
		if key == KEY_W:
			assert_almost_eq(feet().y, rise, 0.001, "at the top")
			assert_lt(feet().z, -length)
	assert_almost_eq(feet().y, 0.0, 0.001, "at the bottom")


func test_does_not_climb_a_steep_slope() -> void:
	add_block(Vector3(0.0, 0.0, 3.0), Vector3(4.0, 0.5, 6.0))
	add_block(Vector3(0.0, 3.0, -0.75), Vector3(4.0, 3.0, 1.5), Block.Form.RAMP)
	await start_at(Vector3(0.0, 0.0, 2.0))
	press(KEY_W)
	await ticks(180)
	assert_lt(feet().y, 0.05)


func test_passes_seams_and_cracks_between_blocks() -> void:
	for x: int in 6:
		for z: int in 12:
			add_block(Vector3(x - 2.5, 0.0, -float(z)), Vector3(0.99, 0.5, 0.99))
			if x == 5:
				add_block(Vector3(3.5, 2.5, -float(z)), Vector3(1.0, 2.5, 1.0))
	await start_at(Vector3(0.0, 0.0, 0.0))
	press(KEY_W)
	await ticks(30)
	assert_almost_eq(await measure_speed(120), BALANCE.walk_speed_m_s, 0.01, "along a crack")
	assert_almost_eq(feet().y, 0.0, 0.001)
	# At an angle along a wall of many blocks.
	player.place_at(Vector3(2.0, 0.0, 0.0), deg_to_rad(-45.0))
	await ticks(60)
	var expected: float = BALANCE.walk_speed_m_s * sqrt(0.5)
	assert_gt(await measure_speed(120), expected * 0.8, "along the wall")
	assert_almost_eq(feet().x, 2.7, 0.02)


func test_a_step_below_a_low_beam_stops_her() -> void:
	add_block(Vector3.ZERO, Vector3(4.0, 0.5, 10.0))
	add_block(Vector3(0.0, 0.3, -3.0), Vector3(4.0, 0.3, 4.0))
	add_block(Vector3(0.0, 2.2, -3.0), Vector3(4.0, 0.3, 4.0))
	await start_at(Vector3.ZERO)
	press(KEY_W)
	await ticks(120)
	assert_almost_eq(feet().y, 0.0, 0.001, "1.6 m between step and beam")
	press(KEY_C)
	await ticks(120)
	assert_almost_eq(feet().y, 0.3, 0.001, "crouched she gets below it")


func test_falls_from_an_edge_and_lands() -> void:
	add_block(Vector3(0.0, 4.0, 0.0), Vector3(4.0, 0.5, 4.0))
	add_block(Vector3(0.0, -1.0, 0.0), Vector3(20.0, 0.5, 20.0))
	await start_at(Vector3(0.0, 4.0, 0.0))
	press(KEY_W)
	assert_true(await until(func() -> bool: return not player.is_on_ground(), 3.0))
	assert_true(await until(func() -> bool: return player.is_on_ground(), 1.5))
	assert_almost_eq(feet().y, -1.0, 0.001)


func test_gets_out_of_a_narrow_crack() -> void:
	# The crack is a little narrower than she is, so her sides rest on both edges.
	add_block(Vector3(-2.29, 0.0, 0.0), Vector3(4.0, 3.0, 10.0))
	add_block(Vector3(2.29, 0.0, 0.0), Vector3(4.0, 3.0, 10.0))
	await start_at(Vector3(0.0, 0.0, 0.0))
	await ticks(60)
	assert_between(feet().y, -1.0, -0.4, "stuck between the edges")
	press(KEY_D)
	await ticks(90)
	assert_gt(feet().x, 0.3)
	assert_almost_eq(feet().y, 0.0, 0.001)


func test_moving_ground_carries_her() -> void:
	add_block(Vector3(0.0, -4.0, 0.0), Vector3(40.0, 0.5, 40.0))
	var boat: Block = add_block(Vector3(0.0, 0.1, 0.0), Vector3(3.0, 0.3, 3.0))
	boat.collision_layer = 1 << 1
	await start_at(Vector3(0.5, 0.1, 0.0))
	for tick: int in 120:
		boat.position += Vector3(1.3, 0.05, -0.4) * TICK_S
		await ticks(1)
	await ticks(3)
	var middle: Vector3 = boat.position + Vector3.UP * 0.15
	assert_almost_eq(feet() - middle, Vector3(0.5, 0.0, 0.0), Vector3.ONE * 0.005, "stands where she stood")
	press(KEY_W)
	await ticks(30)
	var walked: float = middle.z - feet().z
	assert_between(walked, 0.7, 1.2, "and walks about on it")


func test_a_body_that_the_physics_moves_carries_her() -> void:
	var lift: AnimatableBody3D = AnimatableBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(3.0, 0.2, 3.0)
	lift.add_child(shape)
	lift.collision_layer = 1 << 1
	add_child_autofree(lift)
	await start_at(Vector3(0.0, 0.1, 0.0))
	for tick: int in 200:
		lift.position += Vector3(0.0, 0.7 / 200.0, 0.0)
		await ticks(1)
		if not player.is_on_ground():
			fail_test("off the lift")
			break
	await ticks(3)
	assert_almost_eq(feet().y, 0.8, 0.001)


func test_equal_input_gives_an_equal_way() -> void:
	add_block(Vector3.ZERO, Vector3(20.0, 0.5, 20.0))
	add_block(Vector3(0.6, 2.0, -2.0), Vector3(1.0, 2.0, 1.0))
	add_block(Vector3(0.0, 0.3, -4.0), Vector3(4.0, 0.3, 1.0))
	await start_at(Vector3.ZERO)
	var ends: Array[Vector3] = []
	for run: int in 2:
		player.place_at(Vector3.ZERO)
		await ticks(5)
		press(KEY_W)
		await ticks(90)
		press(KEY_SHIFT)
		await ticks(60)
		release(KEY_SHIFT)
		release(KEY_W)
		await ticks(30)
		ends.append(feet())
	assert_lt(ends[0].z, -3.0)
	assert_eq(ends[0], ends[1])
