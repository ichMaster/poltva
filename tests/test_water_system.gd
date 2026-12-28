extends GutTest
## Criterion 0.4: water levels and the length of a transition. And the water that the stages of
## the story ask for. Uses its own WaterSystem and moves it by physics ticks, so that 40 seconds
## pass at once. A failure and a loaded game put the WaterSystem of the game back, so the tests
## about them use that one.

const WaterSystemScript: GDScript = preload("res://autoload/water_system.gd")
const BALANCE: Balance = preload("res://data/balance.tres")
const TICK_S: float = 1.0 / 60.0

var _water: Node
var _file: String = ScratchFiles.path_of("water_system.json")


func before_each() -> void:
	_water = WaterSystemScript.new()
	_water.set_physics_process(false)
	add_child_autofree(_water)


func after_each() -> void:
	SaveGame.delete(_file)
	QuestState.save_file = ""
	QuestState.prepare_new_game()
	QuestState.start_level(Transform3D.IDENTITY)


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


## Other modules compare the height with the levels, so the last digit counts. A plain
## lerpf misses it after about every sixth surge that turns into a drought.
func test_a_redirected_transition_ends_exactly_at_the_level() -> void:
	for target: WaterSystem.State in [WaterSystem.State.DROUGHT, WaterSystem.State.SURGE]:
		var away: WaterSystem.State = (
			WaterSystem.State.SURGE if target == WaterSystem.State.DROUGHT else WaterSystem.State.DROUGHT
		)
		var missed: PackedFloat64Array = []
		for ticks: int in range(1, 2400, 37):
			_water.set_state_immediately(WaterSystem.State.WORKING)
			_water.request_state(away)
			_water.advance(ticks * TICK_S)
			_water.request_state(target)
			_water.advance(20.0)
			_water.advance(20.0)
			if _water.is_moving() or _water.get_height() != _water.level_of(target):
				missed.append(_water.get_height() - _water.level_of(target))
		assert_eq(missed, PackedFloat64Array(), "on the way to state %d" % target)


func test_the_time_left_counts_down_to_the_end_of_the_transition() -> void:
	assert_eq(_water.get_time_left(), 0.0, "at rest")
	_water.request_state(WaterSystem.State.SURGE)
	assert_almost_eq(_water.get_time_left(), 40.0, 0.001)
	_water.advance(12.5)
	assert_almost_eq(_water.get_time_left(), 27.5, 0.001)
	_water.request_state(WaterSystem.State.WORKING)
	assert_almost_eq(_water.get_time_left(), 40.0, 0.001, "a new request takes the full time")
	assert_almost_eq(_run_until_still(), 40.0, 0.05)
	assert_eq(_water.get_time_left(), 0.0)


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


# The stages of the story


func test_stage_3_brings_the_drought_and_stage_5_the_surge() -> void:
	var expected: Dictionary[int, Array] = {
		2: [WaterSystem.State.WORKING, 0.0], 3: [WaterSystem.State.DROUGHT, 40.0],
		4: [WaterSystem.State.DROUGHT, 0.0], 5: [WaterSystem.State.SURGE, 40.0],
	}
	for stage: int in expected:
		QuestState.begin_stage(stage)
		assert_eq(_water.get_state(), expected[stage][0], "stage %d" % stage)
		assert_almost_eq(_run_until_still(), float(expected[stage][1]), 0.05, "stage %d, seconds" % stage)
		assert_eq(_water.get_height(), _water.level_of(expected[stage][0]))


## She may have moved the water at the gates just before.
func test_a_stage_redirects_water_that_moves() -> void:
	QuestState.begin_stage(4)
	_run_until_still()
	_water.request_state(WaterSystem.State.WORKING)
	_water.advance(10.0)
	var before: float = _water.get_height()
	QuestState.begin_stage(5)
	assert_eq(_water.get_height(), before, "it does not jump")
	assert_eq(_water.get_state(), WaterSystem.State.SURGE)
	assert_almost_eq(_run_until_still(), 40.0, 0.05)
	assert_eq(_water.get_height(), 2.5)


func test_a_stage_leaves_water_alone_that_is_there_already() -> void:
	_water.set_state_immediately(WaterSystem.State.SURGE)
	watch_signals(_water)
	QuestState.begin_stage(5)
	assert_signal_not_emitted(_water, "water_state_changed")
	assert_false(_water.is_moving())


## The dam cracks again: the water is low at once and rises from there in the whole time. Everybody
## who listens hears of both.
func test_the_surge_of_stage_5_begins_anew_after_a_failure() -> void:
	QuestState.begin_stage(5)
	for wait_s: float in [0.0, 15.0, 60.0]:
		WaterSystem.advance(wait_s)
		watch_signals(WaterSystem)
		QuestState.report_failure(&"too_late")
		assert_signal_emitted_with_parameters(WaterSystem, "water_state_changed", [WaterSystem.State.DROUGHT], -2)
		assert_signal_emitted_with_parameters(WaterSystem, "water_state_changed", [WaterSystem.State.SURGE], -1)
		assert_eq(WaterSystem.get_height(), -1.5, "after %.0f s" % wait_s)
		assert_eq(WaterSystem.get_time_left(), 40.0)
	WaterSystem.advance(20.0)
	assert_almost_eq(WaterSystem.get_height(), 0.5, 0.001, "half of the way")


## In the drought of stage 3 the water does not fall a second time, neither after a failure nor in
## a loaded game: it is low when the level is there.
func test_the_drought_stands_after_a_failure_and_in_a_loaded_game() -> void:
	QuestState.save_file = _file
	QuestState.begin_stage(3)
	WaterSystem.advance(10.0)
	assert_true(WaterSystem.is_moving())
	QuestState.report_failure(&"hits")
	assert_eq(WaterSystem.get_height(), -1.5)
	assert_false(WaterSystem.is_moving())

	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	assert_true(QuestState.prepare_saved_game())
	assert_eq(WaterSystem.get_height(), -1.5, "the level is built in this water")
	watch_signals(WaterSystem)
	QuestState.start_level(Transform3D.IDENTITY)
	assert_eq(QuestState.get_stage(), 3)
	assert_eq(WaterSystem.get_height(), -1.5)
	assert_false(WaterSystem.is_moving())
	assert_signal_not_emitted(WaterSystem, "water_state_changed")


## The app can be left for the menu while the water moves.
func test_a_new_game_begins_with_still_water() -> void:
	QuestState.begin_stage(5)
	WaterSystem.advance(10.0)
	QuestState.prepare_new_game()
	assert_eq(WaterSystem.get_state(), WaterSystem.State.WORKING)
	assert_eq(WaterSystem.get_height(), 0.0)
	assert_false(WaterSystem.is_moving())


# The flood after the choice. How the sluice hall fills is in test_sluice_flood.gd.


func test_after_the_truth_the_surge_goes_on_to_the_middle_tier() -> void:
	for after_s: float in [8.0, 39.0, 45.0] as Array[float]:
		_choose(QuestState.TRUTH, after_s)
		assert_true(_water.is_moving(), "also if the surge stood already")
		assert_eq(_water.get_goal(), BALANCE.sluice_flood_full_m)
		assert_almost_eq(_water.get_time_left(), BALANCE.sluice_flood_full_s, 0.05)
		var fastest_m_s: float = 0.0
		var ticks: int = 0
		while _water.is_moving() and ticks < 6000:
			var before_m: float = _water.get_height()
			_water.advance(TICK_S)
			ticks += 1
			fastest_m_s = maxf(fastest_m_s, (_water.get_height() - before_m) / TICK_S)
			assert_true(_water.get_height() >= before_m, "it never falls")
		assert_almost_eq(ticks * TICK_S, BALANCE.sluice_flood_full_s, 0.05, "chosen after %.0f s" % after_s)
		assert_lt(fastest_m_s, BALANCE.sluice_flood_m_s + 0.001, "it does not jump")
		assert_eq(_water.get_height(), BALANCE.sluice_flood_full_m)
		assert_eq(_water.get_sluice_height(), BALANCE.sluice_flood_full_m, "one height in the whole level")
		assert_eq(_water.get_state(), WaterSystem.State.SURGE)
		assert_eq(_water.get_time_left(), 0.0)


## Before the passage is full the flood is no higher than a surge, however early she has chosen. Then it catches up.
func test_the_flood_begins_when_the_passage_is_full() -> void:
	const MOUTH_TOP_M: float = 1.6
	_water.set_sluice([] as Array[AABB], MOUTH_TOP_M)
	_choose(QuestState.TRUTH, 4.0)
	var ticks: int = 0
	var surge_m_s: float = (BALANCE.water_level_surge_m - BALANCE.water_level_drought_m) / BALANCE.water_transition_s
	while _water.is_moving() and ticks < 6000:
		var before_m: float = _water.get_height()
		_water.advance(TICK_S)
		ticks += 1
		var fastest_m_s: float = surge_m_s if before_m < MOUTH_TOP_M else BALANCE.sluice_flood_m_s
		assert_lt((_water.get_height() - before_m) / TICK_S, fastest_m_s + 0.001, "at %.2f m" % before_m)
	assert_almost_eq(ticks * TICK_S, BALANCE.sluice_flood_full_s, 0.05)
	_water.set_sluice([] as Array[AABB], -INF)


func test_after_the_silence_the_surge_ends_at_its_level() -> void:
	_choose(QuestState.SILENCE, 8.0)
	assert_eq(_water.get_goal(), BALANCE.water_level_surge_m)
	assert_almost_eq(_run_until_still(), BALANCE.water_transition_s - 8.0, 0.05)
	assert_eq(_water.get_height(), BALANCE.water_level_surge_m)


## While she is on the walkway: it rises without a jump, and at its end those who listen hear of it as of water that
## was put there at once.
func test_the_flood_can_rush() -> void:
	_choose(QuestState.TRUTH, 8.0)
	_water.advance(BALANCE.flood_over_deck_from_s)
	var from_m: float = _water.get_height()
	watch_signals(_water)
	var moved: Array[bool] = []
	_water.water_state_changed.connect(func(_state: WaterSystem.State) -> void: moved.append(_water.is_moving()))
	for time: int in 3:
		_water.let_flood_rush()
	var takes_s: float = (BALANCE.sluice_flood_full_m - from_m) / BALANCE.flood_rush_m_s
	assert_almost_eq(_water.get_time_left(), takes_s, 0.001)
	_water.advance(TICK_S)
	assert_almost_eq(_water.get_height() - from_m, BALANCE.flood_rush_m_s * TICK_S, 0.0001)
	assert_signal_not_emitted(_water, "water_state_changed")
	assert_almost_eq(_run_until_still(), takes_s, 0.05)
	assert_eq(_water.get_height(), BALANCE.sluice_flood_full_m)
	assert_eq(moved, [false] as Array[bool], "told once, when it stands")
	_water.let_flood_rush()
	_water.advance(1.0)
	assert_eq(moved, [false] as Array[bool], "standing water does not rush")


## The surge stood already when she rang the bell, and she has run to the walkway at once. Ostap has to get out of his hut
## before the water is over its floor. Then it rises without another stop.
func test_the_rush_leaves_the_keeper_time_to_get_out() -> void:
	_choose(QuestState.TRUTH, 45.0)
	_water.advance(4.0)
	_water.let_flood_rush()
	var left_s: float = _water.get_time_left()
	var since_choice_s: float = 4.0
	var over_deck_at_s: float = INF
	var fast_ticks: int = 0
	while _water.is_moving() and since_choice_s < 30.0:
		var before_m: float = _water.get_height()
		_water.advance(TICK_S)
		since_choice_s += TICK_S
		if (_water.get_height() - before_m) / TICK_S > BALANCE.flood_rush_m_s - 0.01:
			fast_ticks += 1
		elif _water.is_moving():
			assert_eq(fast_ticks, 0, "no stop at %.2f m" % before_m)
		if is_inf(over_deck_at_s) and _water.get_height() > BALANCE.sluice_flood_deck_m:
			over_deck_at_s = since_choice_s
	assert_almost_eq(over_deck_at_s, BALANCE.flood_over_deck_from_s, 0.05)
	assert_eq(_water.get_height(), BALANCE.sluice_flood_full_m)
	assert_almost_eq(since_choice_s - 4.0, left_s, 0.5, "it has said so")


func test_no_other_water_rushes() -> void:
	for choice: StringName in [&"", QuestState.SILENCE] as Array[StringName]:
		_choose(choice, 8.0)
		var from_m: float = _water.get_height()
		_water.let_flood_rush()
		_water.advance(1.0)
		assert_almost_eq(_water.get_height() - from_m, 0.1, 0.001, "choice \"%s\"" % choice)


## For the final shots.
func test_it_falls_from_any_height_to_the_working_level() -> void:
	_choose(QuestState.TRUTH, 45.0)
	_run_until_still()
	watch_signals(_water)
	for height_m: float in [4.0, 2.2] as Array[float]:
		_water.let_fall_from(height_m)
		assert_signal_emitted_with_parameters(_water, "water_state_changed", [WaterSystem.State.WORKING])
		assert_almost_eq(_water.get_height(), height_m, 0.001)
		assert_true(_water.is_moving())
		_water.advance(1.0)
		assert_almost_eq(height_m - _water.get_height(), BALANCE.sluice_flood_full_m / BALANCE.water_transition_s, 0.001, "metres in a second")
	_run_until_still()
	assert_eq(_water.get_height(), BALANCE.water_level_working_m)


## The dam cracks at the level of the drought, and she chooses so long after it.
func _choose(choice: StringName, after_s: float) -> void:
	QuestState.start_level(Transform3D.IDENTITY)
	_water.set_state_immediately(WaterSystem.State.DROUGHT)
	QuestState.begin_stage(QuestState.LAST_STAGE)
	for tick: int in roundi(after_s / TICK_S):
		_water.advance(TICK_S)
	if not choice.is_empty():
		assert_true(QuestState.choose(choice))


func _run_until_still() -> float:
	var ticks: int = 0
	while _water.is_moving() and ticks < 6000:
		_water.advance(TICK_S)
		ticks += 1
	return ticks * TICK_S
