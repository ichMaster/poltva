extends PlayerTest
## The player on rungs, ladders and steep stairs.

## Rungs from a floor at the foot to a floor at the top, in an upright wall.
const HEIGHT: float = 3.0


func _add_wall(foot: Vector3 = Vector3.ZERO, height: float = HEIGHT) -> Rungs:
	add_block(foot + Vector3(0.0, 0.0, 5.0), Vector3(10.0, 0.5, 10.0))
	add_block(foot + Vector3(0.0, height, -5.0), Vector3(10.0, height + 0.5, 10.0))
	return add_rungs(foot, height)


## A steep stair from a floor through the opening in the deck above.
func _add_stair() -> Rungs:
	add_block(Vector3.ZERO, Vector3(12.0, 0.15, 12.0))
	# Around x ±0.455 and z 0.2 to -1.0.
	add_block(Vector3(0.0, 3.2, 3.1), Vector3(12.0, 0.15, 5.8))
	add_block(Vector3(0.0, 3.2, -3.5), Vector3(12.0, 0.15, 5.0))
	for side: float in [-1.0, 1.0]:
		add_block(Vector3(side * 3.2275, 3.2, -0.4), Vector3(5.545, 0.15, 1.2))
	return add_rungs(Vector3.ZERO, 3.2, 1.02)


func _is_climbing() -> bool:
	return player.get_motion() == Player.Motion.CLIMB


func _is_standing_at(y: float) -> Callable:
	return func() -> bool: return player.is_on_ground() and absf(feet().y - y) < 0.01


func before_each() -> void:
	WaterSystem.set_state_immediately(WaterSystem.State.DROUGHT)


func test_climbs_up_and_steps_onto_the_landing() -> void:
	var rungs: Rungs = _add_wall()
	await start_at(Vector3(0.1, 0.0, 2.0))
	press(KEY_W)
	assert_true(await until(_is_climbing, 2.0), "takes hold")
	assert_lt(feet().y, 0.1)
	await ticks(10)
	assert_almost_eq(feet(), rungs.climber_at(feet().y), Vector3.ONE * 0.001)
	var start: float = feet().y
	await ticks(60)
	assert_almost_eq(feet().y - start, BALANCE.climb_speed_m_s, 0.01, "speed")
	assert_true(await until(_is_standing_at(HEIGHT), 3.0))
	assert_almost_eq(feet(), rungs.get_landing(), Vector3.ONE * 0.1)
	await ticks(60)
	assert_true(player.is_on_ground(), "and walks on")
	assert_lt(feet().z, -1.5)


func test_climbs_down_with_the_other_key() -> void:
	_add_wall()
	await start_at(Vector3(0.0, 0.0, 1.0))
	press(KEY_W)
	await until(func() -> bool: return feet().y > 1.5, 3.0)
	release(KEY_W)
	await ticks(30)
	var hangs_at: float = feet().y
	await ticks(30)
	assert_true(_is_climbing())
	assert_eq(feet().y, hangs_at, "stays without a key")
	press(KEY_S)
	assert_true(await until(_is_standing_at(0.0), 3.0))
	await ticks(60)
	assert_true(player.is_on_ground(), "and walks away")
	assert_gt(feet().z, 0.8)


func test_goes_down_from_above_as_long_as_the_key_is_held() -> void:
	_add_wall()
	await start_at(Vector3(0.0, HEIGHT, -1.5), PI)
	press(KEY_W)
	assert_true(await until(_is_climbing, 2.0), "takes hold behind the edge")
	assert_gt(feet().y, HEIGHT - 0.5)
	assert_true(await until(_is_standing_at(0.0), 4.0), "down to the floor")
	await ticks(60)
	assert_true(player.is_on_ground())
	assert_gt(feet().z, 1.0, "and walks on")


func test_a_released_key_ends_the_way_down() -> void:
	_add_wall()
	await start_at(Vector3(0.0, HEIGHT, -1.0), PI)
	press(KEY_W)
	await until(func() -> bool: return _is_climbing() and feet().y < 2.0, 3.0)
	assert_true(_is_climbing())
	release(KEY_W)
	await ticks(20)
	var hangs_at: float = feet().y
	press(KEY_W)
	await ticks(20)
	assert_gt(feet().y, hangs_at + 0.3, "now the key takes her up")
	assert_true(await until(_is_standing_at(HEIGHT), 3.0))


func test_stepping_back_over_the_edge() -> void:
	_add_wall()
	await start_at(Vector3(0.0, HEIGHT, -1.0))
	press(KEY_S)
	assert_true(await until(_is_climbing, 2.0))
	assert_true(await until(_is_standing_at(0.0), 4.0))


func test_does_not_take_hold_when_she_only_passes() -> void:
	_add_wall()
	await start_at(Vector3(-2.0, 0.0, 0.5))
	press(KEY_D)
	await ticks(120)
	assert_gt(feet().x, 1.5, "along the wall")
	assert_almost_eq(feet().y, 0.0, 0.001)
	release(KEY_D)
	player.place_at(Vector3(0.0, 0.0, 1.0), PI)
	press(KEY_S)
	await ticks(90)
	assert_almost_eq(feet().y, 0.0, 0.001, "backwards")
	assert_false(_is_climbing())


func test_e_lets_go_and_she_does_not_take_hold_at_once() -> void:
	_add_wall()
	await start_at(Vector3(0.0, 0.0, 1.0))
	press(KEY_W)
	await until(func() -> bool: return feet().y > 2.0, 3.0)
	press(KEY_E)
	assert_true(await until(_is_standing_at(0.0), 2.0), "falls")
	await ticks(60)
	assert_false(_is_climbing(), "W is still held")
	release(KEY_E)
	release(KEY_W)
	await ticks(5)
	press(KEY_W)
	assert_true(await until(_is_climbing, 1.0), "takes hold again after a pause")


func test_closed_rungs_lead_nowhere() -> void:
	var rungs: Rungs = _add_wall()
	for shut: bool in [false, true]:
		# By the water state, and by the floor at the top that has moved away.
		rungs.closed_in = 0 if shut else 1 << WaterSystem.State.DROUGHT
		rungs.set_shut(shut)
		await start_at(Vector3(0.0, 0.0, 1.0))
		press(KEY_W)
		await _never_climbs(120, "takes hold from below")
		assert_almost_eq(feet().y, 0.0, 0.001)
		release(KEY_W)
		player.place_at(Vector3(0.0, HEIGHT, -1.0), PI)
		press(KEY_W)
		await _never_climbs(90, "takes hold from above")
		assert_almost_eq(feet().y, 0.0, 0.001, "falls past them")
		release(KEY_W)
		player.queue_free()
		await ticks(2)


func test_rungs_that_shut_while_she_climbs() -> void:
	var rungs: Rungs = _add_wall()
	await start_at(Vector3(0.0, 0.0, 1.0))
	press(KEY_W)
	assert_true(await until(_is_climbing, 1.0))
	rungs.set_shut(true)
	await ticks(200)
	assert_almost_eq(feet(), rungs.climber_at(HEIGHT), Vector3.ONE * 0.001, "waits at the top")
	release(KEY_W)
	press(KEY_S)
	assert_true(await until(_is_standing_at(0.0), 4.0), "and gets down again")


func _never_climbs(count: int, text: String) -> void:
	for tick: int in count:
		await ticks(1)
		if _is_climbing():
			fail_test(text)
			return


func test_climbs_a_leaning_stair_through_the_deck() -> void:
	var stair: Rungs = _add_stair()
	await start_at(Vector3(0.0, 0.0, 3.0))
	press(KEY_W)
	assert_true(await until(_is_climbing, 3.0))
	assert_true(await until(_is_standing_at(3.2), 4.0), "on the deck")
	await ticks(30)
	assert_true(player.is_on_ground())
	assert_lt(feet().z, stair.get_landing().z)


func test_goes_down_a_leaning_stair_from_every_side() -> void:
	_add_stair()
	var sides: Dictionary[Vector3, float] = {
		Vector3(0.0, 3.2, -2.5): PI, Vector3(0.0, 3.2, 1.8): 0.0,
		Vector3(-1.8, 3.2, -0.5): -PI * 0.5, Vector3(1.8, 3.2, -0.5): PI * 0.5,
	}
	await start_at(Vector3(0.0, 3.2, -2.5))
	for start: Vector3 in sides:
		player.place_at(start, sides[start])
		press(KEY_W)
		assert_true(await until(_is_climbing, 3.0), "takes hold, from %s" % start)
		assert_gt(feet().y, 1.5, "without a deep fall, from %s" % start)
		assert_true(await until(_is_standing_at(0.0), 4.0), "down, from %s" % start)
		await ticks(20)
		assert_false(_is_climbing())
		release(KEY_W)
		await ticks(5)


func test_uses_a_stair_from_a_tier_that_has_risen_above_its_foot() -> void:
	_add_stair()
	var tier: Block = add_block(Vector3(0.0, 0.7, 0.0), Vector3(6.0, 0.15, 6.0))
	await start_at(Vector3(0.0, 0.7, 2.0))
	press(KEY_W)
	assert_true(await until(_is_climbing, 3.0), "takes hold above the foot")
	assert_gt(feet().y, 0.65)
	assert_true(await until(_is_standing_at(3.2), 4.0))
	release(KEY_W)
	player.place_at(Vector3(0.0, 3.2, -2.5), PI)
	press(KEY_W)
	await until(_is_climbing, 3.0)
	assert_true(await until(_is_standing_at(0.7), 4.0), "stops on the tier, at %s" % feet())
	assert_not_null(tier)


func test_a_swimmer_takes_hold_anywhere_along_the_height() -> void:
	_add_wall(Vector3(0.0, -1.45, 0.0), 4.45)
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	await start_at(Vector3(0.0, 1.3, 3.0))
	press(KEY_W)
	assert_true(await until(_is_climbing, 4.0))
	assert_almost_eq(player.get_depth(), BALANCE.swim_from_m, 0.05)
	assert_true(await until(_is_standing_at(3.0), 4.0), "onto the floor above the surge")


func test_going_down_into_deep_water_ends_in_swimming() -> void:
	_add_wall(Vector3(0.0, -1.45, 0.0), 4.45)
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	await start_at(Vector3(0.0, 3.0, -1.0), PI)
	press(KEY_W)
	assert_true(await until(func() -> bool: return player.get_motion() == Player.Motion.SWIM, 4.0))
	for tick: int in 60:
		await ticks(1)
		if player.is_under_water():
			fail_test("under water")
			break
	assert_almost_eq(player.get_depth(), BALANCE.swim_from_m, 0.01)
	assert_gt(feet().z, 1.0, "and swims away")


func test_falling_past_rungs_into_the_water_with_the_key_held() -> void:
	_add_wall(Vector3(0.0, -1.45, 0.0), 4.45)
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	await start_at(Vector3(0.0, 3.0, -2.0))
	press(KEY_W)
	await ticks(5)
	# In the air a little before the rungs, as when she comes off the wheel.
	player.place_at(Vector3(0.0, 2.7, 0.75))
	assert_true(await until(func() -> bool: return player.get_motion() == Player.Motion.SWIM, 2.0), "falls in")
	assert_true(await until(_is_climbing, 1.0), "takes hold again although W was never released")
	assert_true(await until(_is_standing_at(3.0), 4.0), "and climbs out")


func test_a_swimmer_does_not_take_rungs_through_a_floor_above_her() -> void:
	# As under the lowest tier in a surge: the stair begins on the deck over the water.
	add_block(Vector3(0.0, -2.0, 0.0), Vector3(12.0, 0.5, 12.0))
	add_block(Vector3(0.0, 3.1, 0.0), Vector3(12.0, 0.15, 12.0))
	add_rungs(Vector3(0.0, 2.4, 0.0), 3.2, 1.02)
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	await start_at(Vector3(0.0, 1.3, 2.0))
	press(KEY_W)
	for tick: int in 180:
		await ticks(1)
		if _is_climbing():
			fail_test("climbs through the deck at %.2v" % feet())
			break
	assert_eq(player.get_motion(), Player.Motion.SWIM)


func test_takes_rungs_out_of_a_flooded_passage() -> void:
	# As at the hall end of zone 5: a shaft in the ceiling right at the wall with the rungs.
	add_block(Vector3(0.0, -1.45, 0.0), Vector3(20.0, 0.5, 20.0))
	add_block(Vector3(0.0, 3.1, -3.0), Vector3(20.0, 5.0, 6.0))
	add_block(Vector3(0.0, 3.1, 4.5), Vector3(20.0, 1.5, 7.0))
	for side: float in [-1.0, 1.0]:
		add_block(Vector3(side * 5.5, 3.1, 0.5), Vector3(10.0, 1.5, 1.0))
	add_rungs(Vector3(0.0, -1.45, 0.0), 4.55)
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	await start_at(Vector3(0.0, 0.1, 4.0))
	await ticks(30)
	assert_true(player.is_under_water())
	press(KEY_W)
	assert_true(await until(_is_climbing, 5.0))
	assert_true(await until(_is_standing_at(3.1), 5.0))
	assert_false(player.is_under_water())


func test_water_that_rises_takes_her_off_the_rungs() -> void:
	_add_wall(Vector3(0.0, -1.45, 0.0), 4.45)
	await start_at(Vector3(0.0, -1.45, 1.0))
	press(KEY_W)
	await until(func() -> bool: return feet().y > -1.0, 3.0)
	release(KEY_W)
	WaterSystem.request_state(WaterSystem.State.SURGE)
	while WaterSystem.is_moving():
		await ticks(10)
		if player.is_under_water():
			fail_test("under water at %.2f" % WaterSystem.get_height())
			break
	assert_eq(player.get_motion(), Player.Motion.SWIM)
