extends GutTest
## Where the water of the great surge comes from and where it goes. The jet of the dam is full after the
## crack and thin when the level stands. Through the overflow by the dam nothing runs until the water is
## above its lip, and then as much as comes, until the flood after the choice covers it. After the choice
## the hole tears further open, and the jet is strong again.

const ZONE: PackedScene = preload("res://level/zones/zone_6_sluice.tscn")
const BALANCE: Balance = preload("res://data/balance.tres")
const DROUGHT: WaterSystem.State = WaterSystem.State.DROUGHT
const WORKING: WaterSystem.State = WaterSystem.State.WORKING
const SURGE: WaterSystem.State = WaterSystem.State.SURGE
const TICK_S: float = 1.0 / 60.0
const CHOICES: Array[StringName] = [QuestState.TRUTH, QuestState.SILENCE]

var _zone: Zone


func before_each() -> void:
	WaterSystem.set_physics_process(false)
	WaterSystem.set_state_immediately(DROUGHT)
	_begin()


func after_each() -> void:
	QuestState.start_level(Transform3D.IDENTITY)
	WaterSystem.set_state_immediately(WORKING)
	WaterSystem.set_physics_process(true)


# The overflow


func test_it_is_dry_below_the_lip_and_costs_nothing_then() -> void:
	var lip_y: float = _overflow().global_position.y
	assert_between(BALANCE.water_level_surge_m - lip_y, 0.1, 0.4, "the lip is a little below the surge")
	for state: WaterSystem.State in [DROUGHT, WORKING]:
		WaterSystem.set_state_immediately(state)
		_assert_dry(WaterSystem.State.keys()[state])
	QuestState.begin_stage(QuestState.LAST_STAGE)
	var wrong: int = 0
	while WaterSystem.get_height() < lip_y:
		wrong += int(_overflow().is_running() or _overflow().visible or _overflow().is_processing())
		_let_pass(0.25)
	assert_eq(wrong, 0, "dry until the water is at the lip")


func test_more_runs_the_higher_the_water_stands_over_the_lip() -> void:
	QuestState.begin_stage(QuestState.LAST_STAGE)
	var last: float = 0.0
	while WaterSystem.is_moving():
		_let_pass(0.25)
		assert_gte(_overflow().get_amount(), last)
		last = _overflow().get_amount()
	_assert_runs("the surge stands")
	assert_almost_eq(last, 1.0, 0.001)
	var sheet: MeshInstance3D = _overflow().get_node("Sheet")
	assert_almost_eq(sheet.global_position.y, BALANCE.water_level_surge_m, 0.01, "at the height of the water")
	WaterSystem.set_state_immediately(WORKING)
	_assert_dry("the water has fallen")


## With the choice in the middle of the rising water. The flood that comes then covers the arch at last,
## and whoever fails or loads a game after it finds the hall full.
func test_it_runs_after_every_choice_until_the_flood_covers_it() -> void:
	for choice: StringName in CHOICES:
		QuestState.start_level(Transform3D.IDENTITY)
		WaterSystem.set_state_immediately(DROUGHT)
		QuestState.begin_stage(QuestState.LAST_STAGE)
		_let_pass(BALANCE.water_transition_s * 0.5)
		QuestState.choose(choice)
		assert_false(_overflow().is_running(), "the water is still below the lip")
		_let_pass(BALANCE.water_transition_s * 0.5 + 0.1)
		_assert_runs(choice)
		_let_pass(BALANCE.sluice_flood_full_s)
		_assert_dry("%s: the water stands high over the arch" % choice)
		QuestState.report_failure(&"drowned")
		_assert_dry("%s, after a failure" % choice)
		_begin()
		_assert_dry("%s, in a scene that begins then, as in a loaded game" % choice)


func test_a_failure_before_the_choice_begins_with_a_dry_arch() -> void:
	QuestState.begin_stage(QuestState.LAST_STAGE)
	_let_pass(BALANCE.water_transition_s - 0.5)
	assert_true(_overflow().is_running())
	QuestState.report_failure(&"too_late")
	_assert_dry("the surge begins anew")


func test_it_is_silent_in_the_final_shot() -> void:
	QuestState.begin_stage(QuestState.LAST_STAGE)
	QuestState.choose(QuestState.TRUTH)
	_let_pass(BALANCE.water_transition_s + 0.1)
	_assert_runs("before it")
	QuestState.end_level()
	assert_false(_sound(_overflow()).playing)


# The jet


func test_the_jet_is_full_after_the_crack_and_thin_when_the_level_stands() -> void:
	QuestState.begin_stage(QuestState.LAST_STAGE)
	_let_pass(Dam.CRACK_S)
	assert_gt(_dam().get_strength(), 0.95)
	var loud_db: float = _flood_sound().volume_db
	var drops: MultiMeshInstance3D = _dam().get_node("Foam/Drops")
	assert_gt(drops.multimesh.visible_instance_count, DamWater.DROPS / 2)
	var last: float = 1.0
	while WaterSystem.is_moving():
		_let_pass(0.5)
		assert_lte(_dam().get_strength(), last, "it only gets thinner")
		last = _dam().get_strength()
	_let_pass(0.1)
	assert_eq(_dam().get_strength(), 0.0)
	assert_true((_dam().get_node("Jet") as Node3D).visible, "a thin stream goes on")
	assert_almost_eq(_jet_height_m(), _dam().hole_height_m * BALANCE.dam_jet_left, 0.05)
	assert_lt(_flood_sound().volume_db, loud_db - 6.0, "and is less loud")
	assert_true(_flood_sound().playing)
	assert_false(drops.visible)


func test_after_the_choice_the_hole_tears_further_open_and_the_jet_is_strong_again() -> void:
	for choice: StringName in CHOICES:
		QuestState.start_level(Transform3D.IDENTITY)
		WaterSystem.set_state_immediately(DROUGHT)
		_begin()
		QuestState.begin_stage(QuestState.LAST_STAGE)
		_let_pass(BALANCE.choice_time_s - 2.0)
		var before: float = _dam().get_strength()
		assert_lt(before, 0.05, "the surge is almost there")
		var tears: Array[int] = [0]
		_dam().tore_open.connect(func() -> void: tears[0] += 1)
		QuestState.choose(choice)
		var after_s: float = BALANCE.dam_tears_after_truth_s if choice == QuestState.TRUTH else BALANCE.dam_tears_after_silence_s
		_let_pass(after_s - 0.1)
		assert_false(_dam().is_torn_open(), choice)
		_let_pass(0.2)
		assert_true(_dam().is_torn_open(), choice)
		assert_eq(tears[0], 1, "once")
		_let_pass(Dam.TEAR_S)
		assert_eq(_dam().get_strength(), 1.0, choice)
		assert_true((_zone.get_node("Props/Gangway") as Gangway).is_broken(), "it takes the gangway with it")
		_begin()
		assert_true(_dam().is_torn_open(), "at once in a scene that begins then")
		assert_eq(_dam().get_strength(), 1.0)


func test_a_failure_before_the_choice_gives_the_dam_all_of_its_pressure_back() -> void:
	QuestState.begin_stage(QuestState.LAST_STAGE)
	_let_pass(BALANCE.water_transition_s * 0.75)
	assert_lt(_dam().get_strength(), 0.3)
	QuestState.report_failure(&"too_late")
	_let_pass(Dam.CRACK_S)
	assert_gt(_dam().get_strength(), 0.95)


# Tools of this test


func _begin() -> void:
	if is_instance_valid(_zone):
		_zone.free()
	_zone = add_child_autofree(ZONE.instantiate())


func _overflow() -> Overflow:
	return _zone.get_node("Props/OverflowFar")


func _dam() -> Dam:
	return _zone.get_node("Props/Dam")


func _flood_sound() -> AudioStreamPlayer3D:
	return _dam().get_node("FloodSound")


func _sound(overflow: Overflow) -> AudioStreamPlayer3D:
	return overflow.get_node("Sound")


func _assert_dry(when: String) -> void:
	assert_false(_overflow().is_running(), when)
	assert_false(_overflow().visible, when)
	assert_false(_sound(_overflow()).playing, when)
	assert_false(_overflow().is_processing(), when)


func _assert_runs(when: String) -> void:
	assert_true(_overflow().is_running(), when)
	assert_true(_overflow().is_visible_in_tree(), when)
	assert_same(_sound(_overflow()).stream, Sounds.of(Overflow.RUN_SOUND))
	assert_true(_sound(_overflow()).playing, "%s: it is heard" % when)


## How thick the jet is where it leaves the hole, from its lowest to its highest point there, as the
## shader draws it when only the rest of it runs.
func _jet_height_m() -> float:
	var arrays: Array = (_dam().get_node("Jet") as MeshInstance3D).mesh.surface_get_arrays(0)
	var custom: PackedFloat32Array = arrays[Mesh.ARRAY_CUSTOM0]
	var lowest: float = INF
	var highest: float = -INF
	for index: int in custom.size() / 4:
		if is_zero_approx(custom[index * 4 + 3]):
			lowest = minf(lowest, custom[index * 4 + 1])
			highest = maxf(highest, custom[index * 4 + 1])
	return highest - lowest


func _let_pass(seconds: float) -> void:
	for tick: int in roundi(seconds / TICK_S):
		WaterSystem.advance(TICK_S)
		if _dam().is_physics_processing():
			_dam()._physics_process(TICK_S)
		if _dam().is_processing():
			_dam()._process(TICK_S)
