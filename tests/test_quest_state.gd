extends GutTest
## Criterion 2.3, second half: Ostap rings at the set interval. And the first form of the
## checkpoints: what counts as reached, and what a failure puts back. Uses the QuestState and
## the WaterSystem of the game, and time passes in real physics ticks.

const BALANCE: Balance = preload("res://data/balance.tres")
const DROUGHT: WaterSystem.State = WaterSystem.State.DROUGHT
const WORKING: WaterSystem.State = WaterSystem.State.WORKING
const SURGE: WaterSystem.State = WaterSystem.State.SURGE
const TICKS_PER_S: int = 60
const START: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0.0, 3.1, 95.0))
const GATE: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.3, 27.6))

var _clock: WalkClock = WalkClock.new()
var _counter: Counter
## The ticks in which the bell rang, and how long each ring masks.
var _rings: Array[int] = []
var _durations: Array[float] = []


func before_all() -> void:
	_clock.speed_up()


func after_all() -> void:
	_clock.restore()


func before_each() -> void:
	WaterSystem.set_state_immediately(WORKING)
	QuestState.start_level(START)
	_counter = add_child_autofree(Counter.new())
	_rings.clear()
	_durations.clear()
	QuestState.bell_rang.connect(_on_bell_rang)


func after_each() -> void:
	QuestState.bell_rang.disconnect(_on_bell_rang)
	WaterSystem.set_state_immediately(WORKING)


# The bell


func test_the_bell_rings_at_the_set_interval_in_a_drought() -> void:
	WaterSystem.set_state_immediately(DROUGHT)
	await _seconds(BALANCE.bell_interval_s * 5.0 + 1.0)
	gut.p("rings after %s ticks" % [_rings])
	assert_eq(_rings.size(), 5)
	for index: int in _rings.size():
		# From the beginning, so that no error adds up.
		var expected: float = BALANCE.bell_interval_s * (index + 1) * TICKS_PER_S
		assert_almost_eq(float(_rings[index]), expected, 1.0, "ring %d, in ticks" % (index + 1))
		assert_eq(_durations[index], BALANCE.bell_mask_s)


func test_no_ring_in_the_other_states() -> void:
	for state: WaterSystem.State in [WORKING, SURGE]:
		WaterSystem.set_state_immediately(state)
		await _seconds(BALANCE.bell_interval_s * 2.0 + 1.0)
	assert_eq(_rings, [] as Array[int])


## A drought begins when the water begins to fall, so the first ring follows soon after it stands.
func test_the_rhythm_begins_with_the_falling_water() -> void:
	WaterSystem.request_state(DROUGHT)
	await _seconds(BALANCE.bell_interval_s + 0.1)
	assert_eq(_rings.size(), 1)
	assert_almost_eq(float(_rings[0]), BALANCE.bell_interval_s * TICKS_PER_S, 1.0)


func test_the_rhythm_begins_anew_with_every_drought() -> void:
	for pause: WaterSystem.State in [WORKING, SURGE]:
		WaterSystem.set_state_immediately(DROUGHT)
		await _seconds(BALANCE.bell_interval_s - 1.0)
		WaterSystem.request_state(pause)
		await _seconds(5.0)
		assert_eq(_rings.size(), 0, "the drought was over before the first ring")
		WaterSystem.request_state(DROUGHT)
		var begin: int = _counter.ticks
		await _seconds(BALANCE.bell_interval_s + 0.1)
		assert_eq(_rings.size(), 1)
		assert_almost_eq(float(_rings[0] - begin), BALANCE.bell_interval_s * TICKS_PER_S, 1.0)
		_rings.clear()
		WaterSystem.set_state_immediately(WORKING)


func test_a_ring_by_hand_works_in_any_state() -> void:
	for state: WaterSystem.State in [DROUGHT, WORKING, SURGE]:
		WaterSystem.set_state_immediately(state)
		QuestState.ring_bell()
		assert_eq(_durations, [BALANCE.bell_mask_s] as Array[float])
		_durations.clear()


func test_a_ring_by_hand_leaves_the_rhythm_alone() -> void:
	WaterSystem.set_state_immediately(DROUGHT)
	await _seconds(20.0)
	QuestState.ring_bell()
	await _seconds(BALANCE.bell_interval_s - 20.0 + 0.1)
	assert_eq(_rings.size(), 2)
	assert_almost_eq(float(_rings[1]), BALANCE.bell_interval_s * TICKS_PER_S, 1.0)


func test_the_level_begins_with_a_whole_interval() -> void:
	WaterSystem.set_state_immediately(DROUGHT)
	await _seconds(BALANCE.bell_interval_s - 1.0)
	QuestState.start_level(START)
	await _seconds(BALANCE.bell_interval_s - 1.0)
	assert_eq(_rings.size(), 0)
	await _seconds(1.1)
	assert_eq(_rings.size(), 1)


# Checkpoints


func test_the_level_begins_at_stage_1() -> void:
	QuestState.set_checkpoint(5, GATE)
	QuestState.start_level(START)
	assert_eq(QuestState.get_stage(), 1)
	assert_eq(_failure(), [1, START])


func test_a_checkpoint_counts_once_and_only_forwards() -> void:
	watch_signals(QuestState)
	QuestState.reach_checkpoint(4, GATE)
	assert_signal_emitted_with_parameters(QuestState, "checkpoint_reached", [4])
	assert_eq(QuestState.get_stage(), 4)
	QuestState.reach_checkpoint(4, START)
	QuestState.reach_checkpoint(2, START)
	assert_signal_emit_count(QuestState, "checkpoint_reached", 1, "not the same one again and none before it")
	assert_eq(_failure(), [4, GATE])


func test_a_checkpoint_set_by_hand_can_lead_back() -> void:
	QuestState.reach_checkpoint(5, GATE)
	watch_signals(QuestState)
	QuestState.set_checkpoint(2, START)
	assert_signal_not_emitted(QuestState, "checkpoint_reached")
	assert_eq(_failure(), [2, START])
	QuestState.reach_checkpoint(4, GATE)
	assert_eq(_failure(), [4, GATE], "the later ones can be reached again")


## Everybody finds the water as it was: listeners of checkpoint_restored can ask for it.
func test_a_failure_puts_the_water_back() -> void:
	for state: WaterSystem.State in [DROUGHT, WORKING, SURGE]:
		WaterSystem.set_state_immediately(state)
		QuestState.set_checkpoint(2, GATE)
		for later: WaterSystem.State in [DROUGHT, WORKING, SURGE]:
			for moving: bool in [false, true]:
				if moving:
					WaterSystem.request_state(later)
					await _seconds(5.0)
				else:
					WaterSystem.set_state_immediately(later)
				var seen: Array[float] = []
				var look: Callable = func(_stage: int, _place: Transform3D) -> void:
					seen.append(WaterSystem.get_height())
				QuestState.checkpoint_restored.connect(look)
				_failure()
				QuestState.checkpoint_restored.disconnect(look)
				assert_eq(seen, [WaterSystem.level_of(state)] as Array[float])
				assert_eq(WaterSystem.get_state(), state)
				assert_false(WaterSystem.is_moving())


## The water stops when it is put back. Whoever listens to that must not take the player, who
## is still where she failed, for somebody who has come to a new checkpoint.
func test_no_checkpoint_is_reached_in_the_middle_of_a_failure() -> void:
	WaterSystem.request_state(DROUGHT)
	var claim: Callable = func(_height: float) -> void: QuestState.reach_checkpoint(5, GATE)
	WaterSystem.water_level_changed.connect(claim)
	watch_signals(QuestState)
	var result: Array = _failure()
	WaterSystem.water_level_changed.disconnect(claim)
	assert_eq(result, [1, START])
	assert_signal_not_emitted(QuestState, "checkpoint_reached")
	QuestState.reach_checkpoint(5, GATE)
	assert_eq(QuestState.get_stage(), 5, "afterwards it counts")


# What she knows


func test_a_fact_is_told_once_and_stays_until_the_level_begins() -> void:
	watch_signals(QuestState)
	assert_false(QuestState.knows(&"bell_rings_by_itself"))
	QuestState.learn(&"bell_rings_by_itself")
	assert_signal_emitted_with_parameters(QuestState, "fact_learned", [&"bell_rings_by_itself"])
	QuestState.learn(&"bell_rings_by_itself")
	assert_signal_emit_count(QuestState, "fact_learned", 1, "she knows it already")
	assert_eq(QuestState.get_facts(), [&"bell_rings_by_itself"] as Array[StringName])
	QuestState.report_failure(&"hits")
	assert_true(QuestState.knows(&"bell_rings_by_itself"))
	QuestState.start_level(START)
	assert_false(QuestState.knows(&"bell_rings_by_itself"))


## Fails, and returns the stage and the place that everybody is sent back to.
func _failure() -> Array:
	var restored: Array = []
	var note: Callable = func(stage: int, place: Transform3D) -> void: restored.append_array([stage, place])
	QuestState.checkpoint_restored.connect(note)
	QuestState.report_failure(&"hits")
	QuestState.checkpoint_restored.disconnect(note)
	return restored


func _seconds(seconds: float) -> void:
	for index: int in roundi(seconds * TICKS_PER_S):
		await get_tree().physics_frame


func _on_bell_rang(duration: float) -> void:
	_rings.append(_counter.ticks)
	_durations.append(duration)


## Counts the physics ticks. It comes after the autoloads in each of them.
class Counter:
	extends Node

	var ticks: int = 0


	func _physics_process(_delta: float) -> void:
		ticks += 1
