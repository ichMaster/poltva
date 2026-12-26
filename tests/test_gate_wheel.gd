extends GutTest
## The red wheel of the sluice hall and the three gates on its shaft: jammed from the first second to
## the last, whoever tries it and however. It asks for no water, but it says so, jerks and clanks, and
## while the water presses on the gates they shake and let it shoot through.

const ZONE: PackedScene = preload("res://level/zones/zone_6_sluice.tscn")
const BALANCE: Balance = preload("res://data/balance.tres")
const GROUND: int = 1
const EYES_M: float = 1.58
const TICK_S: float = 1.0 / 60.0
const BED_Y: float = -1.45
const DROUGHT: WaterSystem.State = WaterSystem.State.DROUGHT

var _zone: Zone
var _wheel: GateControl


func before_each() -> void:
	WaterSystem.set_physics_process(false)
	WaterSystem.set_state_immediately(DROUGHT)
	_zone = add_child_autofree(ZONE.instantiate())
	_wheel = _zone.find_children("*", "GateControl", true, false)[0]
	await wait_physics_frames(2)


func after_each() -> void:
	QuestState.start_level(Transform3D.IDENTITY)
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	WaterSystem.set_physics_process(true)


func test_there_is_one_wheel_and_it_is_within_reach() -> void:
	assert_eq(_zone.find_children("*", "GateControl", true, false).size(), 1)
	var feet: Vector3 = _wheel.global_position + _wheel.global_basis.z * 0.9
	var eyes: Vector3 = feet + Vector3.UP * EYES_M
	var at: Vector3 = (_wheel.get_node("Wheel") as Node3D).global_position
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		eyes, eyes + eyes.direction_to(at) * BALANCE.reach_m, GROUND | Interactable.PHYSICS_LAYER)
	ray.collide_with_areas = true
	assert_eq(get_tree().root.world_3d.direct_space_state.intersect_ray(ray).get("collider"), _thing(),
		"nothing stands between the eyes and the wheel")


## In every stage, and after both choices.
func test_it_says_without_a_key_that_it_is_jammed() -> void:
	for stage: int in range(1, QuestState.LAST_STAGE + 1):
		QuestState.start_level(Transform3D.IDENTITY)
		if stage > 1:
			QuestState.begin_stage(stage)
		_assert_says_it("stage %d" % stage)
	for choice: StringName in [QuestState.TRUTH, QuestState.SILENCE]:
		QuestState.start_level(Transform3D.IDENTITY)
		QuestState.begin_stage(QuestState.LAST_STAGE)
		assert_true(QuestState.choose(choice))
		_assert_says_it(choice)


func test_a_try_makes_it_jerk_and_clank_and_changes_nothing() -> void:
	watch_signals(WaterSystem)
	for stage: int in [4, QuestState.LAST_STAGE]:
		QuestState.begin_stage(stage)
		var water: WaterSystem.State = WaterSystem.get_state()
		var count: int = get_signal_emit_count(WaterSystem, "water_state_changed")
		_thing().use(_zone)
		_assert_jerks("stage %d" % stage)
		assert_eq(WaterSystem.get_state(), water)
		assert_signal_emit_count(WaterSystem, "water_state_changed", count, "no water is asked for")
		assert_eq(QuestState.get_choice(), &"", "and nothing is chosen")


## PlayerWeapons tells the block that it strikes. That she reaches the wheel with the wrench is in
## test_choice.gd.
func test_a_blow_does_the_same() -> void:
	for part: String in ["WheelSolid", "Stand"]:
		(_wheel.get_node(part) as Block).struck.emit()
		_assert_jerks(part)


## They are down, but not quite: through the gap below them runs the water of the drought.
func test_the_leaves_stand_still_with_a_gap_below_them() -> void:
	assert_eq(_wheel.leaves.size(), 3)
	var before: Array[float] = _heights()
	for state: WaterSystem.State in WaterSystem.State.values():
		WaterSystem.request_state(state)
		_run(BALANCE.water_transition_s + 0.5)
		assert_eq(_heights(), before, "in %s" % WaterSystem.State.keys()[state])
	for leaf: Block in _wheel.leaves:
		assert_between(leaf.bounds().position.y - BED_Y, 0.05, 0.3, "nobody gets through there")
	assert_eq(_wheel.get_pressure(), 0.0)
	assert_false(_wheel.is_physics_processing(), "nothing is worked out while nothing moves")
	assert_false(_leaks().visible)


func test_after_the_crack_they_shake_and_water_shoots_through_until_it_stands() -> void:
	var before: Array[float] = _heights()
	QuestState.begin_stage(QuestState.LAST_STAGE)
	_run(0.5)
	assert_eq(_wheel.get_pressure(), 0.0, "the first water has to come from the dam")
	var highest: float = 0.0
	var moved: Array[float] = [0.0, 0.0, 0.0]
	var last: float = 1.0
	while WaterSystem.is_moving():
		_run(0.05)
		var pressure: float = _wheel.get_pressure()
		highest = maxf(highest, pressure)
		if WaterSystem.get_time_left() < BALANCE.water_transition_s - 5.0:
			assert_lte(pressure, last, "it only goes down")
			last = pressure
		assert_eq(_leaks().visible, pressure > GateLeaks.LEAST)
		if _leaks().visible:
			assert_almost_eq(_leaks().global_position.y, WaterSystem.get_height(), 0.001, "it falls onto the surface")
		for index: int in 3:
			moved[index] = maxf(moved[index], absf(_heights()[index] - before[index]))
	assert_gt(highest, 0.9)
	for index: int in 3:
		assert_between(moved[index], _wheel.shakes_m * 0.5, _wheel.shakes_m * 1.01, "leaf %d shakes a little" % index)
	_run(0.1)
	assert_eq(_wheel.get_pressure(), 0.0, "as high before them as behind them")
	assert_false(_leaks().visible)
	for index: int in 3:
		assert_almost_eq(_heights()[index], before[index], 0.0001)


func test_a_failure_sets_it_back_and_the_crack_begins_it_anew() -> void:
	QuestState.begin_stage(QuestState.LAST_STAGE)
	_run(10.0)
	assert_gt(_wheel.get_pressure(), 0.5)
	var seen: Array[float] = []
	var look: Callable = func(_stage: int, _place: Transform3D) -> void: seen.append(_wheel.get_pressure())
	QuestState.checkpoint_restored.connect(look)
	QuestState.report_failure(&"too_late")
	QuestState.checkpoint_restored.disconnect(look)
	assert_eq(seen, [0.0] as Array[float])
	_run(4.0)
	assert_gt(_wheel.get_pressure(), 0.5)


func _assert_says_it(when: String) -> void:
	assert_true(_thing().enabled, when)
	assert_true(_thing().is_needless([]), when + ": without the key")
	assert_eq(_thing().prompt_without_need, GateControl.JAMMED_TEXT, when)


## It gives way and comes back, and is heard.
func _assert_jerks(when: String) -> void:
	var turning: Node3D = _wheel.get_node("Wheel")
	var before: Vector3 = turning.basis.y
	var sound: AudioStreamPlayer3D = _wheel.get_node("Sound")
	assert_same(sound.stream, Sounds.of(GateControl.JAM_SOUND), when)
	assert_true(sound.playing, when)
	var most: float = 0.0
	for tick: int in 60:
		_wheel.move_parts(TICK_S)
		most = maxf(most, before.angle_to(turning.basis.y))
	assert_between(rad_to_deg(most), 3.0, 20.0, when + ": it only jerks")
	assert_almost_eq(before.angle_to(turning.basis.y), 0.0, 0.001, when + ": and is where it was")
	sound.stop()


func _thing() -> Interactable:
	return _wheel.get_node("Interactable")


func _leaks() -> GateLeaks:
	return _wheel.get_node("Leaks")


func _heights() -> Array[float]:
	var result: Array[float] = []
	for leaf: Block in _wheel.leaves:
		result.append(leaf.global_position.y)
	return result


func _run(seconds: float) -> void:
	for tick: int in roundi(seconds / TICK_S):
		WaterSystem.advance(TICK_S)
		if _wheel.is_physics_processing():
			_wheel.move_parts(TICK_S)
