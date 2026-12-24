extends GutTest
## Criterion 0.4: water levels and the length of a transition. Uses its own WaterSystem
## and moves it by physics ticks, so that 40 seconds pass at once.

const WaterSystemScript: GDScript = preload("res://autoload/water_system.gd")
const TICK_S: float = 1.0 / 60.0

var _water: Node


func before_each() -> void:
	_water = WaterSystemScript.new()
	_water.set_physics_process(false)
	add_child_autofree(_water)


func test_starts_in_the_working_state() -> void:
	assert_eq(_water.get_state(), WaterSystem.State.WORKING)
	assert_almost_eq(_water.get_height(), 0.0, 0.01)


func test_every_transition_reaches_its_level_in_40_seconds() -> void:
	var route: Array[Array] = [
		[WaterSystem.State.DROUGHT, -1.5], [WaterSystem.State.WORKING, 0.0],
		[WaterSystem.State.SURGE, 2.5], [WaterSystem.State.DROUGHT, -1.5],
		[WaterSystem.State.SURGE, 2.5], [WaterSystem.State.WORKING, 0.0],
	]
	for step: Array in route:
		_water.request_state(step[0])
		assert_almost_eq(_run_until_still(), 40.0, 0.5, "transition time")
		assert_almost_eq(_water.get_height(), float(step[1]), 0.01, "level")


func test_state_signal_fires_once_at_the_start_with_the_target() -> void:
	watch_signals(_water)
	_water.request_state(WaterSystem.State.SURGE)
	assert_signal_emitted_with_parameters(_water, "water_state_changed", [WaterSystem.State.SURGE])
	assert_almost_eq(_water.get_height(), 0.0, 0.01, "the water has not moved yet")
	_run_until_still()
	assert_signal_emit_count(_water, "water_state_changed", 1)


func test_level_signal_fires_every_tick_and_only_while_moving() -> void:
	watch_signals(_water)
	_water.request_state(WaterSystem.State.DROUGHT)
	for tick: int in 10:
		_water.advance(TICK_S)
	assert_signal_emit_count(_water, "water_level_changed", 10)
	_run_until_still()
	var count: int = get_signal_emit_count(_water, "water_level_changed")
	_water.advance(TICK_S)
	assert_signal_emit_count(_water, "water_level_changed", count)


func test_the_level_never_jumps_when_redirected() -> void:
	_water.request_state(WaterSystem.State.SURGE)
	for tick: int in 1200:
		_water.advance(TICK_S)
	var before: float = _water.get_height()
	_water.request_state(WaterSystem.State.DROUGHT)
	_water.advance(TICK_S)
	assert_almost_eq(_water.get_height(), before, 0.01)
	_run_until_still()
	assert_almost_eq(_water.get_height(), -1.5, 0.01)


func test_requesting_the_current_state_does_nothing() -> void:
	watch_signals(_water)
	_water.request_state(WaterSystem.State.WORKING)
	assert_signal_not_emitted(_water, "water_state_changed")
	assert_false(_water.is_moving())


func test_ending_a_transition_at_once_is_a_change() -> void:
	_water.request_state(WaterSystem.State.SURGE)
	_water.advance(TICK_S)
	watch_signals(_water)
	_water.set_state_immediately(WaterSystem.State.SURGE)
	assert_signal_emitted_with_parameters(_water, "water_state_changed", [WaterSystem.State.SURGE])
	assert_false(_water.is_moving())
	assert_almost_eq(_water.get_height(), 2.5, 0.001)
	_water.set_state_immediately(WaterSystem.State.SURGE)
	assert_signal_emit_count(_water, "water_state_changed", 1, "nothing left to change")


func test_engine_physics_moves_the_water() -> void:
	_water.set_physics_process(true)
	_water.request_state(WaterSystem.State.SURGE)
	await wait_physics_frames(120)
	assert_almost_eq(_water.get_height(), 0.125, 0.005, "2 of 40 seconds on the way to 2.5 m")


func _run_until_still() -> float:
	var ticks: int = 0
	while _water.is_moving() and ticks < 6000:
		_water.advance(TICK_S)
		ticks += 1
	return ticks * TICK_S
