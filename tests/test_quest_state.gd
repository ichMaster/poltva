extends GutTest
## The course of the story: the stages in their order, each with its water, the choice and its 40
## seconds, what a failure puts back, the end, and what goes on in a loaded game (criterion 4.5).
## Also the rings of the bell, criterion 2.3. Uses the QuestState and the WaterSystem of the game,
## and time passes in real physics ticks.

const BALANCE: Balance = preload("res://data/balance.tres")
const DROUGHT: WaterSystem.State = WaterSystem.State.DROUGHT
const WORKING: WaterSystem.State = WaterSystem.State.WORKING
const SURGE: WaterSystem.State = WaterSystem.State.SURGE
const TICKS_PER_S: int = 60
const START: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0.0, 3.1, 95.0))
const GATE: Transform3D = Transform3D(Basis.IDENTITY, Vector3(0.0, 0.3, 27.6))
const LAST: int = QuestState.LAST_STAGE
const TRUTH: StringName = QuestState.TRUTH
const SILENCE: StringName = QuestState.SILENCE

var _clock: WalkClock = WalkClock.new()
var _counter: Counter
## The ticks in which the bell rang, and how long each ring masks.
var _rings: Array[int] = []
var _durations: Array[float] = []
## What QuestState has told, in order: the signal and its numbers and names, with the water of
## that moment.
var _told: Array[String] = []
var _file: String = ScratchFiles.path_of("quest_state.json")


func before_all() -> void:
	_clock.speed_up()
	QuestState.checkpoint_reached.connect(func(stage: int) -> void: _tell("reached %d" % stage))
	QuestState.stage_changed.connect(func(stage: int) -> void: _tell("stage %d" % stage))
	QuestState.checkpoint_restored.connect(func(stage: int, _place: Transform3D) -> void: _tell("restored %d" % stage))
	QuestState.choice_made.connect(func(choice: StringName) -> void: _tell("chosen %s" % choice))
	QuestState.choice_missed.connect(func() -> void: _tell("missed"))
	QuestState.level_ended.connect(func(choice: StringName) -> void: _tell("ended %s" % choice))
	QuestState.loaded.connect(func(_save: SaveGame) -> void: _tell("loaded"))


func after_all() -> void:
	_clock.restore()


func _tell(what: String) -> void:
	_told.append("%s, %s" % [what, Lines.name_of(WaterSystem.get_state())])


func before_each() -> void:
	QuestState.prepare_new_game()
	QuestState.start_level(START)
	_counter = add_child_autofree(Counter.new())
	_rings.clear()
	_durations.clear()
	_told.clear()
	QuestState.bell_rang.connect(_on_bell_rang)


func after_each() -> void:
	QuestState.bell_rang.disconnect(_on_bell_rang)
	SaveGame.delete(_file)
	QuestState.save_file = ""
	QuestState.prepare_new_game()
	QuestState.start_level(Transform3D.IDENTITY)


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


## The checkpoints on the way through a stage begin nothing. They count one after the other and only
## in their stage, and the next stage forgets them.
func test_a_checkpoint_on_the_way_counts_only_in_its_stage() -> void:
	const FIRST: Transform3D = Transform3D(Basis.IDENTITY, Vector3(-11.0, 0.3, -78.0))
	const SECOND: Transform3D = Transform3D(Basis.IDENTITY, Vector3(-19.0, 3.0, -99.0))
	QuestState.reach_checkpoint_on_the_way(4, 1, FIRST)
	assert_eq(_failure(), [1, START], "the stage has not begun")
	WaterSystem.set_state_immediately(DROUGHT)
	QuestState.reach_checkpoint(4, GATE)
	_told.clear()
	QuestState.reach_checkpoint_on_the_way(4, 1, FIRST)
	assert_eq(_told, ["reached 4, drought"] as Array[String], "no stage begins")
	assert_eq(_failure(), [4, FIRST])
	QuestState.reach_checkpoint_on_the_way(4, 2, SECOND)
	assert_eq(_failure(), [4, SECOND])
	_told.clear()
	QuestState.reach_checkpoint_on_the_way(4, 2, FIRST)
	QuestState.reach_checkpoint_on_the_way(4, 1, FIRST)
	QuestState.reach_checkpoint(4, GATE)
	assert_eq(_told, [] as Array[String], "not the same one again and none before it")
	assert_eq(_failure(), [4, SECOND])
	QuestState.reach_checkpoint(5, GATE)
	QuestState.reach_checkpoint_on_the_way(4, 3, FIRST)
	assert_eq(_failure(), [5, GATE])


## A loaded game goes on at the checkpoint on the way, with the water of the stage. If the level has no
## such place any more, it goes on at the beginning of the stage.
func test_a_loaded_game_goes_on_at_a_checkpoint_on_the_way(is_there: bool = use_parameters([true, false])) -> void:
	const ON_THE_WAY: Transform3D = Transform3D(Basis.IDENTITY, Vector3(-19.0, 3.0, -99.0))
	_go_to_stage(4)
	QuestState.save_file = _file
	QuestState.reach_checkpoint_on_the_way(4, 2, ON_THE_WAY)
	assert_eq(SaveGame.read_from(_file).step, 2)
	assert_true(QuestState.prepare_saved_game())
	_give_places()
	if is_there:
		QuestState.set_place_on_the_way(4, 1, GATE)
		QuestState.set_place_on_the_way(4, 2, ON_THE_WAY)
	watch_signals(QuestState)
	QuestState.start_level(START)
	var place: Transform3D = ON_THE_WAY if is_there else _place(4)
	assert_signal_emitted_with_parameters(QuestState, "checkpoint_restored", [4, place])
	assert_eq(WaterSystem.get_state(), DROUGHT)
	QuestState.save_file = ""
	_told.clear()
	QuestState.reach_checkpoint_on_the_way(4, 1, GATE)
	assert_eq(_told.size(), 0 if is_there else 1, "the one before it counts only if it has not been passed")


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


# The stages


## Criterion 4.1 as far as QuestState decides about it: the five stages in order with the water of
## the walkthrough. The checkpoint comes before the stage, and both before the water moves on.
func test_the_five_stages_follow_one_another_with_their_water() -> void:
	assert_eq(QuestState.get_stage(), 1)
	assert_eq(WaterSystem.get_state(), WORKING)
	_give_places()
	QuestState.reach_checkpoint(2, _place(2))
	assert_false(WaterSystem.is_moving())
	QuestState.begin_stage(3)
	assert_true(WaterSystem.is_moving(), "the water falls")
	await _seconds(BALANCE.water_transition_s + 0.1)
	assert_eq(WaterSystem.get_height(), WaterSystem.level_of(DROUGHT))
	QuestState.reach_checkpoint(4, _place(4))
	assert_false(WaterSystem.is_moving())
	QuestState.begin_stage(5)
	assert_true(WaterSystem.is_moving(), "the water rises")
	assert_eq(_told, [
		"reached 2, working", "stage 2, working", "reached 3, working", "stage 3, drought",
		"reached 4, drought", "stage 4, drought", "reached 5, drought", "stage 5, surge"] as Array[String])


func test_a_stage_begins_once_and_there_is_none_after_the_last() -> void:
	for stage: int in [3, 3, 2, 1, 0, -1, 6]:
		QuestState.begin_stage(stage)
	assert_eq(_told, ["reached 3, working", "stage 3, drought"] as Array[String])
	QuestState.begin_stage(LAST)
	QuestState.begin_stage(LAST)
	QuestState.begin_stage(LAST + 1)
	assert_eq(QuestState.get_stage(), LAST)
	assert_eq(_told.size(), 4)


## Whoever hears of a checkpoint can begin the next stage at once. Each is told once.
func test_a_stage_that_begins_in_answer_to_another_is_told_once() -> void:
	var go_on: Callable = func(stage: int) -> void: QuestState.begin_stage(stage + 1)
	QuestState.checkpoint_reached.connect(go_on)
	QuestState.begin_stage(2)
	QuestState.checkpoint_reached.disconnect(go_on)
	assert_eq(QuestState.get_stage(), LAST)
	for stage: int in range(2, LAST + 1):
		assert_eq(_told.filter(func(entry: String) -> bool: return entry.begins_with("reached %d" % stage)).size(), 1)
	assert_eq(_told.filter(func(entry: String) -> bool: return entry.begins_with("stage")), ["stage 5, surge"])
	assert_true(QuestState.can_choose())


func test_a_stage_without_a_place_leads_back_to_the_one_before() -> void:
	QuestState.reach_checkpoint(2, GATE)
	QuestState.begin_stage(3)
	assert_eq(_failure(), [3, GATE])
	QuestState.set_place(5, _place(5))
	QuestState.begin_stage(5)
	assert_eq(_failure(), [5, _place(5)])


## In every stage, in the middle of the movement of the water and after it: everything goes back
## to the place of the stage and to the water with which it began.
func test_a_failure_leads_back_to_the_beginning_of_each_stage() -> void:
	var water: Dictionary[int, WaterSystem.State] = {1: WORKING, 2: WORKING, 3: DROUGHT, 4: DROUGHT, 5: DROUGHT}
	for stage: int in water:
		for later: WaterSystem.State in [DROUGHT, WORKING, SURGE]:
			for wait_s: float in [0.0, 10.0]:
				_go_to_stage(stage)
				WaterSystem.request_state(later)
				await _seconds(wait_s)
				_told.clear()
				assert_eq(_failure(), [stage, _place(stage)])
				var expected: Array[String] = ["restored %d, %s" % [stage, Lines.name_of(water[stage])]]
				if stage == LAST:
					expected.append("stage 5, surge")
				assert_eq(_told, expected, "stage %d, water %d, after %.0f s" % [stage, later, wait_s])
				var height: float = WaterSystem.level_of(water[stage])
				assert_eq(WaterSystem.get_height(), height, "it has just begun")
				assert_eq(WaterSystem.is_moving(), stage == LAST, "only the dam cracks again")


## Whoever hears of a failure can begin the next stage, or report another failure. The dam still
## cracks once, and everybody goes back once.
func test_what_is_done_in_answer_to_a_failure_is_told_once() -> void:
	_go_to_stage(4)
	_told.clear()
	var crack: Callable = func(_stage: int, _place: Transform3D) -> void: QuestState.begin_stage(LAST)
	QuestState.checkpoint_restored.connect(crack, CONNECT_ONE_SHOT)
	QuestState.report_failure(&"hits")
	assert_eq(_told, ["restored 4, drought", "reached 5, drought", "stage 5, surge"] as Array[String])

	var fail_again: Callable = func(_height: float) -> void: QuestState.report_failure(&"drowned")
	_told.clear()
	WaterSystem.water_level_changed.connect(fail_again, CONNECT_ONE_SHOT)
	QuestState.report_failure(&"hits")
	assert_eq(_told, ["restored 5, drought", "stage 5, surge"] as Array[String])


# The choice


func test_nothing_can_be_chosen_before_the_dam_cracks() -> void:
	for stage: int in range(1, LAST):
		_go_to_stage(stage)
		assert_false(QuestState.can_choose())
		assert_false(QuestState.choose(TRUTH))
		assert_false(QuestState.choose(SILENCE))
		QuestState.end_level()
	assert_eq(QuestState.get_choice(), &"")
	assert_false(QuestState.is_ended())
	assert_eq(QuestState.get_facts(), [] as Array[StringName])


## Criterion 4.2, the first half of it that belongs here: one choice makes the other impossible.
func test_the_first_choice_counts_and_the_other_is_refused() -> void:
	for pair: Array in [[TRUTH, SILENCE, &"bell_was_rung"], [SILENCE, TRUTH, &"gates_were_closed"]]:
		_go_to_stage(LAST)
		assert_false(QuestState.choose(&""), "nothing is no choice")
		assert_false(QuestState.choose(&"lie"))
		assert_true(QuestState.can_choose())
		_told.clear()
		assert_true(QuestState.choose(pair[0] as StringName))
		assert_false(QuestState.choose(pair[1] as StringName))
		assert_false(QuestState.choose(pair[0] as StringName), "once is enough")
		await _seconds(BALANCE.choice_time_s + 5.0)
		assert_false(QuestState.choose(pair[1] as StringName))
		assert_eq(QuestState.get_choice(), pair[0])
		assert_eq(QuestState.get_facts(), [pair[2]] as Array[StringName])
		assert_eq(_told, ["chosen %s, surge" % pair[0]] as Array[String], "she is not too late after it")


func test_the_time_for_the_choice_runs_out_once() -> void:
	_go_to_stage(LAST)
	assert_eq(QuestState.get_choice_left_s(), BALANCE.choice_time_s)
	_told.clear()
	await _seconds(BALANCE.choice_time_s - 0.1)
	assert_true(QuestState.can_choose())
	assert_almost_eq(QuestState.get_choice_left_s(), 0.1, 0.02)
	await _seconds(0.2)
	assert_eq(_told, ["missed, surge"] as Array[String])
	assert_eq(QuestState.get_choice_left_s(), 0.0)
	assert_false(QuestState.choose(TRUTH), "too late")
	await _seconds(BALANCE.choice_time_s + 1.0)
	assert_eq(_told.size(), 1)


## Whoever was too late, or failed in between, hears the dam crack again and has the whole time.
func test_the_time_begins_anew_after_a_failure() -> void:
	for wait_s: float in [10.0, BALANCE.choice_time_s + 1.0]:
		_go_to_stage(LAST)
		await _seconds(wait_s)
		_told.clear()
		QuestState.report_failure(&"too_late")
		assert_eq(_told, ["restored 5, drought", "stage 5, surge"] as Array[String])
		assert_eq(QuestState.get_choice_left_s(), BALANCE.choice_time_s)
		await _seconds(BALANCE.choice_time_s - 0.1)
		assert_true(QuestState.choose(SILENCE))


## The signals come from inside QuestState. Whoever chooses in answer to one of them gets the
## same result as anybody else, and the rest of what was going on does not spoil it.
func test_a_choice_in_answer_to_a_signal() -> void:
	var results: Array[bool] = []
	var choose_silence: Callable = func(_what: Variant) -> void: results.append(QuestState.choose(SILENCE))

	QuestState.stage_changed.connect(choose_silence, CONNECT_ONE_SHOT)
	QuestState.save_file = _file
	QuestState.begin_stage(LAST)
	assert_eq(results, [true] as Array[bool], "as soon as the dam cracks")
	assert_eq(QuestState.get_choice(), SILENCE)
	assert_eq(QuestState.get_choice_left_s(), 0.0)
	assert_eq(WaterSystem.get_state(), SURGE)
	assert_eq(SaveGame.read_from(_file).choice, SILENCE, "the save of the stage comes after it")
	QuestState.save_file = ""

	for told_about: Signal in [QuestState.fact_learned, QuestState.choice_made]:
		_go_to_stage(LAST)
		results.clear()
		told_about.connect(choose_silence, CONNECT_ONE_SHOT)
		assert_true(QuestState.choose(TRUTH))
		assert_eq(results, [false] as Array[bool], "she is already doing the other thing")
		assert_eq(QuestState.get_choice(), TRUTH)
		assert_false(QuestState.knows(&"gates_were_closed"))


func test_no_choice_while_everything_is_put_back() -> void:
	var results: Array[bool] = []
	var choose_truth: Callable = func(_a: Variant = null, _b: Variant = null) -> void: results.append(QuestState.choose(TRUTH))
	for told_about: Signal in [WaterSystem.water_state_changed, QuestState.checkpoint_restored]:
		_go_to_stage(LAST)
		await _seconds(1.0)
		results.clear()
		told_about.connect(choose_truth, CONNECT_ONE_SHOT)
		QuestState.report_failure(&"hits")
		assert_eq(results, [false] as Array[bool], str(told_about))
		assert_eq(QuestState.get_choice(), &"")
		assert_true(QuestState.can_choose(), "the dam has cracked anew")
	_go_to_stage(LAST)
	results.clear()
	QuestState.choice_missed.connect(choose_truth, CONNECT_ONE_SHOT)
	await _seconds(BALANCE.choice_time_s + 0.1)
	assert_eq(results, [false] as Array[bool], "too late is too late")


## A failure after it does not take it back: the surge stands, and the dam does not crack again.
func test_the_choice_stays_after_a_failure() -> void:
	for choice: StringName in [TRUTH, SILENCE]:
		_go_to_stage(LAST)
		await _seconds(5.0)
		QuestState.choose(choice)
		await _seconds(1.0)
		_told.clear()
		_rings.clear()
		assert_eq(_failure(), [LAST, _place(LAST)])
		assert_eq(_told, ["restored 5, surge"] as Array[String])
		assert_eq(WaterSystem.get_height(), WaterSystem.get_goal())
		assert_eq(WaterSystem.get_goal(), {TRUTH: BALANCE.sluice_flood_full_m, SILENCE: WaterSystem.level_of(SURGE)}[choice])
		assert_eq(QuestState.get_choice(), choice)
		assert_false(QuestState.can_choose())
		await _seconds(BALANCE.choice_time_s + 1.0)
		assert_eq(_told.size(), 1, "nobody is too late")
		assert_eq(_rings, [] as Array[int], "the bell does not go on")


## Each choice has a way out of its own, so a failure after it leads to a place of its own. The file names
## the choice and no place: one that was written before each choice had its place goes on there too.
func test_each_choice_has_its_own_place(choice: StringName = use_parameters([TRUTH, SILENCE])) -> void:
	var places: Dictionary[StringName, Transform3D] = {
		TRUTH: Transform3D(Basis.IDENTITY, Vector3(4.0, 5.6, -71.0)),
		SILENCE: Transform3D(Basis.IDENTITY, Vector3(-24.0, 6.2, -86.0)),
	}
	_go_to_stage(LAST)
	for each: StringName in places:
		QuestState.set_place_after_choice(each, places[each])
	assert_eq(_failure(), [LAST, _place(LAST)], "before the choice")
	QuestState.save_file = _file
	assert_true(QuestState.choose(choice))
	assert_eq(_failure(), [LAST, places[choice]])
	var fields: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(_file))
	fields.erase("step")
	fields.erase("since_offer_s")
	var old: FileAccess = FileAccess.open(_file, FileAccess.WRITE)
	old.store_string(JSON.stringify(fields))
	old.close()
	for has_places: bool in [true, false]:
		assert_true(QuestState.prepare_saved_game())
		_give_places()
		for each: StringName in places:
			if has_places:
				QuestState.set_place_after_choice(each, places[each])
		watch_signals(QuestState)
		QuestState.start_level(START)
		assert_eq(QuestState.get_choice(), choice)
		assert_signal_emitted_with_parameters(QuestState, "checkpoint_restored",
				[LAST, places[choice] if has_places else _place(LAST)])
	QuestState.save_file = ""


## The debug keys can put her into an earlier stage. The choice is not there any more.
func test_nobody_is_too_late_in_an_earlier_stage() -> void:
	_go_to_stage(LAST)
	await _seconds(5.0)
	QuestState.set_checkpoint(1, START)
	_told.clear()
	await _seconds(BALANCE.choice_time_s)
	assert_eq(_told, [] as Array[String])
	QuestState.begin_stage(LAST)
	assert_eq(QuestState.get_choice_left_s(), BALANCE.choice_time_s)


# The rings of the truth


## Each ring drowns out everything for its time, and then it is quiet, so that Ostap can be
## understood before the next one.
func test_the_truth_rings_again_with_a_pause_after_each_ring() -> void:
	_go_to_stage(LAST)
	QuestState.ring_bell()
	_rings.clear()
	QuestState.choose(TRUTH)
	var begin: int = _counter.ticks
	var quiet: Array[int] = []
	for tick: int in roundi(BALANCE.bell_interval_s * 2.0 * TICKS_PER_S):
		await get_tree().physics_frame
		if _rings.size() > quiet.size():
			quiet.append(0)
		if not quiet.is_empty() and not NoiseBus.is_masked():
			quiet[-1] += 1
	assert_eq(_rings.size(), BALANCE.truth_rings)
	for index: int in _rings.size():
		var expected: float = (BALANCE.bell_mask_s + BALANCE.truth_ring_pause_s) * index * TICKS_PER_S
		assert_almost_eq(float(_rings[index] - begin), expected, 2.0, "ring %d, in ticks" % (index + 1))
		if index < _rings.size() - 1:
			assert_almost_eq(float(quiet[index]), BALANCE.truth_ring_pause_s * TICKS_PER_S, 2.0,
					"quiet after ring %d, in ticks" % (index + 1))


func test_the_bell_is_silent_in_the_last_stage_without_the_truth() -> void:
	_go_to_stage(LAST)
	await _seconds(BALANCE.choice_time_s - 1.0)
	QuestState.choose(SILENCE)
	await _seconds(BALANCE.bell_interval_s * 2.0)
	assert_eq(_rings, [] as Array[int])


## Ostap goes on ringing when she raises the water at the gates.
func test_ostap_rings_in_stages_3_and_4_in_any_water() -> void:
	for stage: int in [3, 4]:
		_go_to_stage(stage)
		WaterSystem.set_state_immediately(WORKING)
		_rings.clear()
		await _seconds(BALANCE.bell_interval_s + 0.1)
		assert_eq(_rings.size(), 1, "stage %d" % stage)


# The end


func test_the_level_ends_once_and_only_after_a_choice() -> void:
	_go_to_stage(LAST)
	QuestState.end_level()
	assert_false(QuestState.is_ended())
	QuestState.choose(TRUTH)
	_told.clear()
	QuestState.end_level()
	QuestState.end_level()
	assert_true(QuestState.is_ended())
	assert_eq(_told, ["ended truth, surge"] as Array[String])


## The final shot has its own water. A blow from the moment before must not bring back the surge.
func test_nothing_leads_back_from_the_final_shot() -> void:
	_go_to_stage(LAST)
	QuestState.choose(SILENCE)
	QuestState.end_level()
	WaterSystem.set_state_immediately(WORKING)
	_told.clear()
	QuestState.report_failure(&"hits")
	assert_eq(_told, [] as Array[String])
	assert_eq(WaterSystem.get_state(), WORKING)


# The saved game


## Each stage and the choice write the file, and what stands in it is the beginning of the stage.
func test_every_checkpoint_saves_the_game() -> void:
	QuestState.save_file = _file
	QuestState.start_level(START)
	var water: Dictionary[int, WaterSystem.State] = {1: WORKING, 2: WORKING, 3: DROUGHT, 4: DROUGHT, 5: DROUGHT}
	for stage: int in water:
		QuestState.learn(StringName("fact_%d" % stage))
		QuestState.hear(StringName("line_%d" % stage))
		await _seconds(1.0)
		QuestState.begin_stage(stage)
		var save: SaveGame = SaveGame.read_from(_file)
		assert_eq([save.stage, save.water, save.choice], [stage, water[stage], &""])
		if stage > 1:
			assert_has(save.facts_known, StringName("fact_%d" % stage))
			assert_has(save.lines_heard, StringName("line_%d" % stage))
			assert_almost_eq(save.played_s, float(stage), 0.1)
	QuestState.choose(TRUTH)
	var after: SaveGame = SaveGame.read_from(_file)
	assert_eq([after.stage, after.water, after.choice], [5, SURGE, TRUTH])
	assert_has(after.facts_known, &"bell_was_rung")


## Leaving the game in each stage and going on: everything is as at the beginning of the stage,
## and the modules get back what they have written.
func test_a_loaded_game_goes_on_in_every_stage() -> void:
	var water: Dictionary[int, WaterSystem.State] = {1: WORKING, 2: WORKING, 3: DROUGHT, 4: DROUGHT, 5: DROUGHT}
	var pack: Callable = func(save: SaveGame) -> void: save.harpoons = save.stage + 10
	QuestState.saving.connect(pack)
	for stage: int in water:
		_write_game(stage, &"")
		var unpacked: Array[int] = []
		var unpack: Callable = func(save: SaveGame) -> void: unpacked.append(save.harpoons)
		QuestState.loaded.connect(unpack)
		var place: Array = await _go_on_with_the_file()
		QuestState.loaded.disconnect(unpack)
		var expected: Array[String] = ["loaded, %s" % Lines.name_of(water[stage]),
				"restored %d, %s" % [stage, Lines.name_of(water[stage])]]
		if stage == LAST:
			expected.append("stage 5, surge")
		assert_eq(_told, expected, "stage %d" % stage)
		assert_eq(place, [stage, _place(stage)])
		assert_eq(unpacked, [stage + 10] as Array[int])
		assert_eq(QuestState.get_stage(), stage)
		assert_eq(WaterSystem.get_height(), WaterSystem.level_of(water[stage]))
		assert_eq(QuestState.get_facts(), [&"water_mark_answered"] as Array[StringName])
		assert_true(QuestState.has_heard(&"guard_question_01"))
		assert_false(QuestState.has_heard(&"told_later"))
		assert_almost_eq(QuestState.get_played_s(), 3.0, 0.1)
		assert_eq(QuestState.can_choose(), stage == LAST)
		assert_eq(QuestState.get_choice_left_s(), BALANCE.choice_time_s if stage == LAST else 0.0)
		assert_eq(_failure(), [stage, _place(stage)], "a failure leads back to the same place")
	QuestState.saving.disconnect(pack)


func test_a_loaded_game_keeps_the_choice() -> void:
	for choice: StringName in [TRUTH, SILENCE]:
		_write_game(LAST, choice)
		await _go_on_with_the_file()
		assert_eq(_told, ["loaded, surge", "restored 5, surge"] as Array[String])
		assert_eq(QuestState.get_choice(), choice)
		assert_false(QuestState.choose(TRUTH))
		assert_false(QuestState.choose(SILENCE))
		assert_true(QuestState.knows(QuestState.CHOICE_FACTS[choice]))
		_rings.clear()
		await _seconds(BALANCE.choice_time_s + 1.0)
		assert_eq(_told.size(), 2, "nobody is too late")
		assert_eq(_rings, [] as Array[int])
		QuestState.end_level()
		assert_true(QuestState.is_ended())


## Behind the brickwork she would drown again and again.
func test_a_file_with_the_wrong_water_does_not_drown_her() -> void:
	for stage: int in [3, 4, 5]:
		var save: SaveGame = SaveGame.new()
		save.stage = stage
		save.water = SURGE
		save.write_to(_file)
		await _go_on_with_the_file()
		assert_eq(_told[1], "restored %d, drought" % stage)


## The parts of the level ask for the stage, the choice, the facts and the water as soon as they
## are there. That is after "prepare" and before the player starts the level.
func test_nothing_of_the_game_before_is_left_when_the_next_level_is_loaded() -> void:
	_go_to_stage(LAST)
	QuestState.hear(&"ostap_crack_01")
	QuestState.choose(TRUTH)
	QuestState.end_level()
	await _seconds(1.0)
	QuestState.prepare_new_game()
	for started: bool in [false, true]:
		if started:
			QuestState.start_level(START)
		assert_eq(QuestState.get_stage(), 1)
		assert_eq(QuestState.get_choice(), &"")
		assert_eq(QuestState.get_choice_left_s(), 0.0)
		assert_false(QuestState.is_ended())
		assert_eq(QuestState.get_facts(), [] as Array[StringName])
		assert_false(QuestState.has_heard(&"ostap_crack_01"))
		assert_eq(QuestState.get_played_s(), 0.0)
		assert_eq(WaterSystem.get_height(), WaterSystem.level_of(WORKING))
	_rings.clear()
	await _seconds((BALANCE.bell_mask_s + BALANCE.truth_ring_pause_s) * BALANCE.truth_rings)
	assert_eq(_rings, [] as Array[int], "the rings of the truth do not go on")
	QuestState.begin_stage(4)
	assert_eq(_failure(), [4, START], "the places belong to the level before")


func test_starting_twice_is_like_starting_once() -> void:
	_write_game(4, &"")
	QuestState.save_file = _file
	assert_true(QuestState.prepare_saved_game())
	_give_places()
	QuestState.start_level(START)
	assert_eq(QuestState.get_stage(), 4)
	QuestState.save_file = ""
	QuestState.start_level(GATE)
	assert_eq(QuestState.get_stage(), 1, "the saved game goes on only once")
	assert_eq(QuestState.get_facts(), [] as Array[StringName])
	assert_eq(QuestState.get_played_s(), 0.0)
	WaterSystem.set_state_immediately(WORKING)
	QuestState.start_level(GATE)
	assert_eq(_failure(), [1, GATE])


func test_a_new_game_instead_of_the_prepared_one() -> void:
	_write_game(4, &"")
	QuestState.save_file = _file
	assert_true(QuestState.prepare_saved_game())
	QuestState.prepare_new_game()
	QuestState.start_level(START)
	assert_eq(QuestState.get_stage(), 1)
	assert_eq(SaveGame.read_from(_file).stage, 1, "the new game takes the place of the saved one")


## The places as the checkpoints of a level tell them.
func _give_places() -> void:
	for stage: int in range(2, LAST + 1):
		QuestState.set_place(stage, _place(stage))


func _place(stage: int) -> Transform3D:
	return START if stage == 1 else Transform3D(Basis.IDENTITY, Vector3(stage, 0.3, -10.0 * stage))


## A new game that has come to the beginning of a stage, one after the other.
func _go_to_stage(last: int) -> void:
	QuestState.prepare_new_game()
	_give_places()
	QuestState.start_level(START)
	for stage: int in range(2, last + 1):
		QuestState.begin_stage(stage)
		if stage == 3:
			WaterSystem.set_state_immediately(DROUGHT)


## Plays 3 s of a game up to a stage and leaves it some time later, without another save.
func _write_game(stage: int, choice: StringName) -> void:
	QuestState.prepare_new_game()
	_give_places()
	QuestState.start_level(START)
	QuestState.learn(&"water_mark_answered")
	QuestState.hear(&"guard_question_01")
	QuestState._physics_process(3.0)
	QuestState.save_file = _file
	if stage == 1:
		QuestState.save_game()
	QuestState.begin_stage(stage)
	if not choice.is_empty():
		assert_true(QuestState.choose(choice))
	QuestState.save_file = ""
	QuestState.learn(&"learned_later")
	QuestState.hear(&"told_later")
	WaterSystem.set_state_immediately(WORKING)


## As the app does it: the level is loaded some time after the choice in the menu. Returns the
## stage and the place where the player is put.
func _go_on_with_the_file() -> Array:
	var restored: Array = []
	var note: Callable = func(stage: int, place: Transform3D) -> void: restored.append_array([stage, place])
	QuestState.save_file = _file
	assert_true(QuestState.prepare_saved_game())
	QuestState.save_file = ""
	await _seconds(1.0)
	_told.clear()
	_give_places()
	QuestState.checkpoint_restored.connect(note)
	QuestState.start_level(START)
	QuestState.checkpoint_restored.disconnect(note)
	return restored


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


func test_only_a_new_game_that_was_prepared_with_it_opens_with_the_introduction() -> void:
	watch_signals(QuestState)
	QuestState.prepare_new_game()
	QuestState.start_level(START)
	assert_false(QuestState.begin_intro(), "a test or a tool has opened the level")
	assert_signal_not_emitted(QuestState, "intro_began")
	QuestState.prepare_new_game(true)
	QuestState.start_level(START)
	assert_false(QuestState.is_in_intro(), "not before its scene asks")
	assert_true(QuestState.begin_intro())
	assert_true(QuestState.is_in_intro())
	assert_signal_emit_count(QuestState, "intro_began", 1)
	assert_signal_not_emitted(QuestState, "intro_ended")
	QuestState.end_intro()
	QuestState.end_intro()
	assert_false(QuestState.is_in_intro())
	assert_signal_emit_count(QuestState, "intro_ended", 1)
	assert_false(QuestState.begin_intro(), "once")


## She leaves the level in the middle of it and opens the menu, and then goes on with the saved game.
func test_an_introduction_that_was_left_does_not_go_on_in_the_next_level() -> void:
	QuestState.prepare_new_game(true)
	QuestState.prepare_new_game()
	assert_false(QuestState.begin_intro(), "it never began")
	QuestState.prepare_new_game(true)
	QuestState.start_level(START)
	QuestState.begin_intro()
	QuestState.start_level(START)
	assert_false(QuestState.is_in_intro())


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
