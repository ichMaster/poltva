extends GutTest
## The old sluice in the tower: rusted in until the dam cracks, then groaning under the pressure, and opened
## in three jerks by whoever turns its wheel. That she does it with her own keys is in test_choice.gd.

const ZONE: PackedScene = preload("res://level/zones/zone_6_sluice.tscn")
const BALANCE: Balance = preload("res://data/balance.tres")
const DROUGHT: WaterSystem.State = WaterSystem.State.DROUGHT
const WORKING: WaterSystem.State = WaterSystem.State.WORKING
const SURGE: WaterSystem.State = WaterSystem.State.SURGE
const TICK_S: float = 1.0 / 60.0
const BODY_RADIUS_M: float = 0.3

var _zone: Zone


func before_each() -> void:
	WaterSystem.set_physics_process(false)
	WaterSystem.set_state_immediately(DROUGHT)
	_begin()


func after_each() -> void:
	QuestState.start_level(Transform3D.IDENTITY)
	WaterSystem.set_state_immediately(WORKING)
	WaterSystem.set_physics_process(true)


func test_the_texts_tell_what_it_is_in_every_stage() -> void:
	for stage: int in range(1, QuestState.LAST_STAGE):
		QuestState.start_level(Transform3D.IDENTITY)
		if stage > 1:
			QuestState.begin_stage(stage)
		assert_eq(_thing().prompt_without_need, OldSluice.REST_TEXT, "stage %d" % stage)
		assert_true(_thing().is_stuck, "without a key")
	QuestState.begin_stage(QuestState.LAST_STAGE)
	assert_eq(_thing().prompt, OldSluice.OPEN_TEXT)
	assert_false(_thing().is_stuck)
	assert_true(_thing().enabled and not _thing().only_tells)
	QuestState.choose(QuestState.TRUTH)
	assert_eq(_thing().prompt_without_need, GateControl.JAMMED_TEXT)
	QuestState.start_level(Transform3D.IDENTITY)
	QuestState.begin_stage(QuestState.LAST_STAGE)
	QuestState.choose(QuestState.SILENCE)
	assert_eq(_thing().prompt, OldSluice.OPENED_TEXT)
	assert_true(_thing().only_tells)


## In each jerk the iron holds at first. The third one ends with the choice, and not a moment earlier.
func test_three_jerks_lift_the_leaf_and_the_last_one_is_the_choice() -> void:
	QuestState.begin_stage(QuestState.LAST_STAGE)
	var leaf: Block = _sluice().get_node("Leaf/Solid")
	var down_y: float = leaf.global_position.y
	var lifts: Array[float] = []
	var ticks: int = 0
	var stands: int = 0
	while QuestState.get_choice().is_empty() and ticks < 1000:
		var before: float = _sluice().get_lift()
		_sluice().turn(TICK_S)
		ticks += 1
		assert_gte(_sluice().get_lift(), before)
		stands += int(_sluice().get_lift() == before)
		lifts.append(_sluice().get_lift())
	assert_almost_eq(ticks * TICK_S, BALANCE.old_wheel_turn_s, 0.1)
	assert_eq(QuestState.get_choice(), QuestState.SILENCE)
	assert_eq(lifts[-1], 1.0)
	assert_almost_eq(leaf.global_position.y - down_y, _sluice().leaf_lift_m, 0.001)
	assert_between(float(stands) / ticks, 0.3, 0.6, "for a part of the time it does not move")
	for jerk: int in OldSluice.JERKS:
		var reached: float = float(jerk + 1) / OldSluice.JERKS
		assert_almost_eq(lifts[roundi(reached * ticks) - 1], reached, 0.02, "after jerk %d" % (jerk + 1))


func test_it_draws_the_look_to_it_from_the_crack_to_the_choice() -> void:
	var rust: Node3D = _sluice().get_node("Rust")
	var turning: Node3D = _sluice().get_node("Wheel/Turning")
	_let_pass(1.0)
	assert_false(rust.visible)
	assert_false(_sluice().is_processing(), "nothing is worked out before the crack")
	var at_rest: float = turning.rotation.z
	QuestState.begin_stage(QuestState.LAST_STAGE)
	_let_pass(_sluice().first_groan_s + 0.1)
	assert_true(rust.is_visible_in_tree(), "rust trickles")
	assert_same(_player("LeafSound").stream, Sounds.of(OldSluice.GROAN_SOUND))
	assert_true(_player("LeafSound").playing, "the leaf groans")
	assert_true(_player("Wheel/RattleSound").playing, "the wheel rattles")
	var most: float = 0.0
	for tick: int in 60:
		_sluice()._process(TICK_S)
		most = maxf(most, absf(turning.rotation.z - at_rest))
	assert_between(rad_to_deg(most), 0.3, _sluice().trembles_deg * 1.01, "and trembles")
	_player("LeafSound").stop()
	_let_pass(_sluice().groans_every_s)
	assert_true(_player("LeafSound").playing, "again and again")
	QuestState.choose(QuestState.TRUTH)
	_let_pass(0.1)
	assert_false(rust.visible, "it is jammed for good")


## The rust that comes off the racks falls into the water, and what comes off the cross shaft beside the wheel ends on
## the floor of the balcony.
func test_the_rust_ends_where_something_is_below_it() -> void:
	await wait_physics_frames(2)
	var rust: MultiMeshInstance3D = _sluice().get_node("Rust")
	var ends_y: float = (rust.material_override as ShaderMaterial).get_shader_parameter(&"balcony_y")
	assert_almost_eq(ends_y, (_sluice().get_node("Wheel") as Node3D).global_position.y, 0.001, "the floor under the wheel")
	assert_true(rust.multimesh.use_colors, "the colour of a grain tells where it ends")
	for is_at_wheel: bool in [false, true]:
		for step: int in 27:
			@warning_ignore("integer_division")
			var share: Vector3 = Vector3(step % 3, step / 3 % 3, step / 9) * 0.5
			var place: Vector3 = _sluice().to_global(_sluice().rust_from(share, is_at_wheel))
			assert_true(rust.custom_aabb.has_point(rust.to_local(place)), "it is drawn at %.2v" % place)
			var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(place, Vector3(place.x, -2.5, place.z), 1)
			var below: Dictionary = _zone.get_world_3d().direct_space_state.intersect_ray(ray)
			var floor_y: float = (below["position"] as Vector3).y
			if is_at_wheel:
				assert_almost_eq(floor_y, ends_y, 0.001, "on the balcony from %.2v" % place)
			# The walkway is a grating, through which such small grains fall.
			elif below["collider"] != _zone.get_node("Props/WalkwayBranch"):
				assert_lt(floor_y, BALANCE.water_level_drought_m, "into the water from %.2v" % place)


## The leaf stands in the quiet water of the drought and of the working state. High water comes through its joints.
## The water goes out with it.
func test_the_water_runs_through_as_far_as_the_leaf_is_up_until_the_flood_covers_it() -> void:
	var water: Overflow = _sluice().get_node("Water")
	assert_false(water.is_running(), "dry in the drought")
	QuestState.begin_stage(QuestState.LAST_STAGE)
	while WaterSystem.get_height() < _sluice().global_position.y + _sluice().leaks_above_m - 0.05:
		_let_pass(0.25)
		assert_false(water.is_running(), "nothing at %.1f m" % WaterSystem.get_height())
	_let_pass(20.0)
	assert_between(water.get_amount(), 0.001, 0.2, "through the joints")
	var closed: float = water.get_amount()
	while QuestState.get_choice().is_empty() and QuestState.can_choose():
		_sluice().turn(TICK_S)
	assert_eq(QuestState.get_choice(), QuestState.SILENCE)
	assert_gt(water.get_amount(), closed * 4.0, "now it goes out there")
	assert_true(water.is_visible_in_tree())
	while WaterSystem.is_moving():
		_let_pass(0.25)
	assert_true(water.is_running(), "in the standing surge")
	_let_pass(BALANCE.sluice_flood_full_s)
	assert_false(water.is_running(), "the flood stands high over the opening, and its surface shows nothing")
	QuestState.report_failure(&"drowned")
	assert_eq(_sluice().get_lift(), 1.0, "after a failure")
	assert_false((_sluice().get_node("Water") as Overflow).is_running())
	_begin()
	assert_eq(_sluice().get_lift(), 1.0, "in a scene that begins then, as in a loaded game")
	assert_false((_sluice().get_node("Water") as Overflow).is_running())


## In the dark one hears the sluice before one sees it.
func test_a_trickle_is_heard_as_long_as_it_is_shut_and_no_high_water_stands_before_it() -> void:
	var trickle: AudioStreamPlayer3D = _sluice().get_node("Trickle")
	assert_true(trickle.playing, "in the drought")
	trickle.finished.emit()
	assert_true(trickle.playing, "again and again")
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	assert_false(trickle.playing, "in a surge one hears the water at the joints")
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	assert_true(trickle.playing, "the working water stands quietly before the leaf")
	QuestState.begin_stage(QuestState.LAST_STAGE)
	_turn_one_jerk()
	assert_false(trickle.playing, "the leaf is up")


func test_what_is_turned_is_lost_with_a_failure_and_stays_after_the_bell() -> void:
	QuestState.begin_stage(QuestState.LAST_STAGE)
	_turn_one_jerk()
	assert_almost_eq(_sluice().get_lift(), 1.0 / OldSluice.JERKS, 0.001)
	QuestState.report_failure(&"too_late")
	assert_eq(_sluice().get_lift(), 0.0)
	_turn_one_jerk()
	QuestState.choose(QuestState.TRUTH)
	assert_almost_eq(_sluice().get_lift(), 1.0 / OldSluice.JERKS, 0.001)
	_let_pass(1.0)
	assert_almost_eq(_sluice().get_lift(), 1.0 / OldSluice.JERKS, 0.001)


## Without her, for example with a debug key, the leaf comes up all the same.
func test_a_choice_that_is_made_elsewhere_opens_it() -> void:
	QuestState.begin_stage(QuestState.LAST_STAGE)
	QuestState.choose(QuestState.SILENCE)
	for tick: int in roundi(BALANCE.old_wheel_turn_s / TICK_S) + 6:
		_sluice()._physics_process(TICK_S)
	assert_eq(_sluice().get_lift(), 1.0)


## Behind the leaf is a drain, and nobody gets into it, not even when it is open.
func test_nobody_gets_through_the_opening() -> void:
	QuestState.begin_stage(QuestState.LAST_STAGE)
	for is_open: bool in [false, true]:
		if is_open:
			while _sluice().get_lift() < 1.0:
				_sluice().turn(TICK_S)
		await wait_physics_frames(2)
		var ball: SphereShape3D = SphereShape3D.new()
		ball.radius = BODY_RADIUS_M
		var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
		query.shape = ball
		query.collision_mask = 1
		query.motion = _sluice().global_basis * Vector3(-2.5, 0.0, 0.0)
		var ways: int = 0
		for y: float in [0.65, 1.2, 1.8, 2.4, 3.0, 3.6, 4.2]:
			for z: float in [-1.6, -0.8, 0.0, 0.8, 1.6]:
				query.transform.origin = _sluice().global_transform * Vector3(1.4, y - 0.3, z)
				ways += int(_zone.get_world_3d().direct_space_state.cast_motion(query)[0] == 1.0)
		assert_eq(ways, 0, "open" if is_open else "closed")


# Tools of this test


func _begin() -> void:
	if is_instance_valid(_zone):
		_zone.free()
	_zone = add_child_autofree(ZONE.instantiate())


func _sluice() -> OldSluice:
	return _zone.find_children("*", "OldSluice", true, false)[0]


func _thing() -> Interactable:
	return _sluice().get_node("Wheel/Interactable")


func _player(path: String) -> AudioStreamPlayer3D:
	return _sluice().get_node(path)


func _turn_one_jerk() -> void:
	for tick: int in 1000:
		_sluice().turn(TICK_S)
		if _sluice().get_lift() >= 1.0 / OldSluice.JERKS - 0.0001:
			return


func _let_pass(seconds: float) -> void:
	for tick: int in roundi(seconds / TICK_S):
		WaterSystem.advance(TICK_S)
		if _sluice().is_processing():
			_sluice()._process(TICK_S)
