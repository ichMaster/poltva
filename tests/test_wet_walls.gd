extends GutTest
## What the water leaves on the walls: they are wet up to where it has stood and dry from the top.

const TICK_S: float = 1.0 / 60.0

var _walls: WetWalls


func before_each() -> void:
	WaterSystem.set_physics_process(false)
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	_walls = WetWalls.new()
	_walls.set_physics_process(false)
	add_child_autofree(_walls)


func after_all() -> void:
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	WaterSystem.set_physics_process(true)


func _wait(seconds: float) -> void:
	for tick: int in roundi(seconds / TICK_S):
		WaterSystem.advance(TICK_S)
		_walls.follow(TICK_S)


func test_walls_are_dry_at_first_and_after_a_loaded_game() -> void:
	assert_eq(_walls.get_wetness(1.0), 0.0)
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	_wait(0.1)
	assert_eq(_walls.get_wetness(1.0), 0.0, "the water did not fall")


func test_falling_water_leaves_wet_walls_that_dry_from_the_top() -> void:
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	WaterSystem.request_state(WaterSystem.State.WORKING)
	_wait(20.0)
	var height: float = WaterSystem.get_height()
	assert_between(height, 0.5, 2.0, "halfway")
	assert_gt(_walls.get_wetness(height + 0.02), 0.95, "right above the water")
	assert_between(_walls.get_wetness(2.4), 0.5, 0.9, "the water has left the top some time ago")
	assert_eq(_walls.get_wetness(2.6), 0.0, "above the highest water")
	_wait(20.5)
	assert_almost_eq(WaterSystem.get_height(), 0.0, 0.001)
	assert_gt(_walls.get_wetness(0.05), 0.95)
	assert_gt(_walls.get_wetness(1.0), _walls.get_wetness(2.0))
	_wait(_walls.drying_s * 0.6)
	assert_eq(_walls.get_wetness(2.4), 0.0, "the top is dry")
	assert_gt(_walls.get_wetness(0.05), 0.2, "the foot is not")
	_wait(_walls.drying_s * 0.5)
	assert_eq(_walls.get_wetness(0.05), 0.0, "all is dry")


func test_nothing_jumps_when_the_water_turns_round() -> void:
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	WaterSystem.request_state(WaterSystem.State.WORKING)
	_wait(25.0)
	WaterSystem.request_state(WaterSystem.State.SURGE)
	_check_that_nothing_jumps(8.0)
	WaterSystem.request_state(WaterSystem.State.WORKING)
	_check_that_nothing_jumps(8.0)
	assert_gt(_walls.get_wetness(2.3), 0.0, "the first fall is still to be seen")


func test_water_over_the_old_line_wets_up_to_the_new_one() -> void:
	WaterSystem.request_state(WaterSystem.State.DROUGHT)
	_wait(41.0)
	WaterSystem.request_state(WaterSystem.State.SURGE)
	_wait(41.0)
	assert_eq(_walls.get_wetness(2.4), 0.0, "under water")
	WaterSystem.request_state(WaterSystem.State.WORKING)
	_wait(10.0)
	assert_gt(_walls.get_wetness(2.4), 0.8)
	assert_eq(_walls.get_wetness(2.55), 0.0)


func _check_that_nothing_jumps(seconds: float) -> void:
	const HEIGHTS: Array[float] = [1.2, 1.6, 2.0, 2.4]
	var before: Array[float] = []
	for height: float in HEIGHTS:
		before.append(_walls.get_wetness(height))
	var greatest: float = 0.0
	for tick: int in roundi(seconds / TICK_S):
		WaterSystem.advance(TICK_S)
		_walls.follow(TICK_S)
		for index: int in HEIGHTS.size():
			var wetness: float = _walls.get_wetness(HEIGHTS[index])
			# A place that goes under water or comes out of it may change at once.
			if absf(HEIGHTS[index] - WaterSystem.get_height()) > 0.05:
				greatest = maxf(greatest, absf(wetness - before[index]))
			before[index] = wetness
	assert_lt(greatest, 0.03, "change in one tick")
