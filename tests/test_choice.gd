extends LevelWalkTest
## Criterion 4.2 of phase 4 at the things themselves: the handle of the bell cable, the three hand
## wheels and the gangway behind the gates, in the whole level and with the real player. Whoever
## does the one cannot do the other any more, and nothing that the choice breaks traps her.

const TRUTH: StringName = QuestState.TRUTH
const SILENCE: StringName = QuestState.SILENCE
const CONTROLS: Array[String] = ["ControlDrought", "ControlWorking", "ControlSurge"]
const LEAVES: Array[String] = ["LeafDrought", "LeafWorking", "LeafSurge"]
const RING: String = "E – Ударити в дзвін"
const CLOSE: String = "E – Закрити засуви"
## Where one stands before the handle and before the wheel in the middle.
const AT_HANDLE: Vector3 = Vector3(5.1, PLATFORM_Y, -84.0)
const AT_WHEEL: Vector3 = Vector3(4.6, PLATFORM_Y, -91.5)
const GANGWAY_Z: float = -94.85
const AT_GANGWAY: Vector3 = Vector3(5.0, PLATFORM_Y, GANGWAY_Z)
const ON_LOFT: Vector3 = Vector3(-8.2, PLATFORM_Y, -94.3)
const RUNGS_FAR: Vector3 = Vector3(3.0, BED_Y, -88.0)
const LOFT_RUNGS: Vector3 = Vector3(-7.3, QUAY_Y, -93.7)
## The bed behind the gates.
const DEEP_BED_Y: float = -2.6
## By then everything that the choice moves has come to rest, and before that Ostap already speaks
## of the gangway as gone: its middle and the cable.
const SETTLED_S: float = 7.0
const MIDDLE_GONE_S: float = 6.0
const STORY: PackedScene = preload("res://level/story/story.tscn")

var _rings: int = 0


func before_each() -> void:
	WaterSystem.set_state_immediately(DROUGHT)
	super()
	_rings = 0
	QuestState.bell_rang.connect(_count_ring)


func after_each() -> void:
	QuestState.bell_rang.disconnect(_count_ring)
	QuestState.start_level(Transform3D.IDENTITY)
	super()


# The handle and the wheels


func test_before_the_crack_the_handle_only_swings() -> void:
	await _stand(AT_HANDLE, _handle())
	assert_eq(_prompt(), "E – Трос дзвона")
	var hanging: Node3D = _pull().get_node("Hanging")
	var before: Transform3D = hanging.transform
	var farthest: float = 0.0
	await _press_e()
	for tick: int in 60:
		await get_tree().physics_frame
		farthest = maxf(farthest, absf(hanging.rotation.z))
	assert_gt(rad_to_deg(farthest), 1.0, "it swings")
	assert_eq(_rings, 0, "without a ring")
	assert_false(_sound_of(_pull()).playing, "and without the sound of one")
	assert_eq(QuestState.get_choice(), &"")
	assert_eq(WaterSystem.get_state(), DROUGHT)
	await walker.walk([WalkStep.wait(5.0)])
	assert_true(hanging.transform.is_equal_approx(before), "and hangs still again")


## She looks at the thing already when the dam cracks.
func test_the_prompts_change_the_moment_the_dam_cracks() -> void:
	for control: String in CONTROLS:
		await _stand_at(control)
		assert_eq(_prompt(), "E – " + (_control(control) as GateControl).prompt)
	QuestState.begin_stage(5)
	await wait_physics_frames(2)
	assert_eq(_prompt(), CLOSE, "without looking away")
	for control: String in CONTROLS:
		await _stand_at(control)
		assert_eq(_prompt(), CLOSE)
	await _stand(AT_HANDLE, _handle())
	assert_eq(_prompt(), RING)


func test_who_rings_the_bell_cannot_close_the_gates() -> void:
	QuestState.begin_stage(5)
	await _stand(AT_HANDLE, _handle())
	await _press_e()
	assert_eq(QuestState.get_choice(), TRUTH)
	_assert_sounds(_pull(), &"cable_pull")
	assert_eq(_prompt(), "Дзвін уже бив")
	await walker.walk([WalkStep.wait((BALANCE.bell_mask_s + BALANCE.truth_ring_pause_s) * BALANCE.truth_rings)])
	assert_eq(_rings, BALANCE.truth_rings, "it rings by itself after one pull")
	for control: String in CONTROLS:
		await _stand_at(control)
		assert_eq(_prompt(), "E – Засуви заклинило")
		var wheel: Node3D = _control(control).get_node("Wheel")
		var before: Basis = wheel.basis
		await _press_e()
		_assert_sounds(_control(control), &"gates_jam")
		var most: float = 0.0
		for tick: int in 60:
			await get_tree().physics_frame
			most = maxf(most, before.y.angle_to(wheel.basis.y))
		assert_between(rad_to_deg(most), 3.0, 20.0, "it only jerks")
		assert_true(wheel.basis.is_equal_approx(before), "and is where it was")
	assert_eq(QuestState.get_choice(), TRUTH)
	assert_eq(WaterSystem.get_state(), SURGE)
	await _assert_leaves_up([true, true, true])
	await _stand(AT_HANDLE, _handle())
	await _press_e()
	assert_eq(_rings, BALANCE.truth_rings, "no ring more")


## The handle hangs on the cable of the bell, so every ring draws it down and lets it up again,
## also those that come by themselves after her pull.
func test_the_handle_goes_down_and_up_with_every_ring() -> void:
	QuestState.begin_stage(5)
	await _stand(AT_HANDLE, _handle())
	var handle: Node3D = _pull().get_node("Hanging/Handle")
	var hangs_y: float = handle.global_position.y
	# For each ring how far the handle was drawn down, and when it hung in its place again.
	var drawn_m: Array[float] = []
	var back_after_s: Array[float] = []
	var rang_for_s: Array[float] = [0.0]
	var begin: Callable = func(_duration: float) -> void:
		drawn_m.append(0.0)
		back_after_s.append(INF)
		rang_for_s[0] = 0.0
	var look: Callable = func() -> void:
		if drawn_m.is_empty():
			return
		rang_for_s[0] += 1.0 / 60.0
		var down_m: float = hangs_y - handle.global_position.y
		drawn_m[-1] = maxf(drawn_m[-1], down_m)
		if is_inf(back_after_s[-1]) and drawn_m[-1] > 0.1 and absf(down_m) < 0.001:
			back_after_s[-1] = rang_for_s[0]
	QuestState.bell_rang.connect(begin)
	get_tree().physics_frame.connect(look)
	await _press_e()
	await walker.walk([WalkStep.wait((BALANCE.bell_mask_s + BALANCE.truth_ring_pause_s) * BALANCE.truth_rings)])
	get_tree().physics_frame.disconnect(look)
	QuestState.bell_rang.disconnect(begin)
	assert_eq(drawn_m.size(), 3, "rings")
	for ring: int in drawn_m.size():
		assert_almost_eq(drawn_m[ring], 0.3, 0.01, "metres down at ring %d" % (ring + 1))
		assert_almost_eq(back_after_s[ring], 1.05, 0.05, "seconds until it is up again after ring %d" % (ring + 1))
	assert_almost_eq(handle.global_position.y, hangs_y, 0.001)


func test_who_closes_the_gates_cannot_ring_the_bell(control: String = use_parameters(CONTROLS)) -> void:
	QuestState.begin_stage(5)
	await _stand_at(control)
	await _press_e()
	assert_eq(QuestState.get_choice(), SILENCE)
	_assert_sounds(_control(control), &"gates_shut")
	assert_eq(_prompt(), "Засуви закрито")
	await _press_e()
	await _stand(AT_HANDLE, _handle())
	assert_false(_prompt().begins_with("E"), "the cable may still hang: '%s'" % _prompt())
	await _press_e()
	await walker.walk([WalkStep.wait(SETTLED_S)])
	assert_true(_pull().is_torn())
	_look_at(_handle())
	await wait_physics_frames(2)
	assert_eq(_prompt(), "Трос обірвано", "at the handle on the floor")
	await _press_e()
	assert_eq(_rings, 0)
	assert_eq(QuestState.get_choice(), SILENCE)
	assert_eq(WaterSystem.get_state(), SURGE, "the surge comes all the same")
	await _assert_leaves_up([false, false, false])


## The water of stage 5 comes with the stage. No wheel sends it elsewhere, whenever it is used.
func test_no_wheel_moves_the_water_in_stage_5() -> void:
	QuestState.begin_stage(5)
	for control: String in CONTROLS:
		# Also without a look at it, as if two presses came in one tick.
		_thing(control).used.emit(player)
		assert_eq(WaterSystem.get_state(), SURGE)
	assert_eq(QuestState.get_choice(), SILENCE)
	QuestState.start_level(Transform3D.IDENTITY)
	WaterSystem.set_state_immediately(DROUGHT)
	QuestState.begin_stage(5)
	QuestState.choose(TRUTH)
	for control: String in CONTROLS:
		_thing(control).used.emit(player)
		assert_eq(WaterSystem.get_state(), SURGE)


func test_after_the_time_neither_can_be_done_until_the_dam_cracks_again() -> void:
	QuestState.begin_stage(5)
	# The player herself would go back to the checkpoint, and the clock would start anew.
	player.free()
	walker.free()
	var things: Array[Interactable] = [_handle(), _thing(CONTROLS[0]), _thing(CONTROLS[1]), _thing(CONTROLS[2])]
	var offered: Array[String] = []
	var look: Callable = func() -> void:
		for thing: Interactable in things:
			thing.use(level)
			if thing.enabled and not thing.only_tells:
				offered.append(thing.prompt)
	QuestState.choice_missed.connect(look)
	var clock: WalkClock = WalkClock.new()
	clock.speed_up()
	await QuestState.choice_missed
	clock.restore()
	QuestState.choice_missed.disconnect(look)
	assert_eq(offered, [] as Array[String], "nothing to use when the time is over")
	assert_eq(QuestState.get_choice(), &"")
	QuestState.report_failure(&"too_late")
	assert_true(QuestState.can_choose())
	for thing: Interactable in things:
		assert_true(thing.enabled and not thing.only_tells)
		assert_eq("E – " + thing.prompt, RING if thing == _handle() else CLOSE)
	await _assert_leaves_up([true, true, true])


# The leaves


func test_the_pressure_lifts_all_leaves_and_the_choice_drops_them() -> void:
	await _assert_leaves_up([true, false, false])
	QuestState.begin_stage(5)
	await walker.walk([WalkStep.wait(BALANCE.gate_move_s + 0.2)])
	await _assert_leaves_up([true, true, true])
	QuestState.choose(SILENCE)
	var last: Array[float] = _leaf_heights()
	var down_at_s: Array[float] = [INF, INF, INF]
	for tick: int in 180:
		await get_tree().physics_frame
		var now: Array[float] = _leaf_heights()
		for index: int in 3:
			assert_true(now[index] <= last[index] + 0.001, "never up again")
			if is_inf(down_at_s[index]) and now[index] < _leaf(index).size.y * 0.5 + BED_Y + 0.01:
				down_at_s[index] = tick / 60.0
		last = now
	gut.p("the leaves are down after %s s" % [down_at_s])
	# The hits in the sound gates_shut.
	for index: int in 3:
		assert_almost_eq(down_at_s[index], [0.72, 1.27, 1.88][index], 0.06)
	await _assert_leaves_up([false, false, false])


## Straight after the crack two of them have hardly begun to rise.
func test_leaves_on_their_way_up_drop_as_well() -> void:
	QuestState.begin_stage(5)
	await walker.walk([WalkStep.wait(1.0)])
	QuestState.choose(SILENCE)
	await walker.walk([WalkStep.wait(2.5)])
	await _assert_leaves_up([false, false, false])


# The gangway


func test_the_gangway_can_be_walked_in_every_state() -> void:
	for state: WaterSystem.State in [DROUGHT, WORKING, SURGE]:
		var result: WalkResult = await walk(state, AT_GANGWAY, _over_gangway(true))
		assert_true(result.is_ok(), result.describe())
		assert_almost_eq(result.lowest.y, PLATFORM_Y, 0.05)
		result = await walker.walk(_over_gangway(false))
		assert_true(result.is_ok(), result.describe())
		assert_almost_eq(result.lowest.y, PLATFORM_Y, 0.05)


## From the hideout to the platform within seconds, the way that Ostap takes as well.
func test_the_loft_and_the_gangway_lead_from_the_hideout_to_the_platform() -> void:
	var route: Array[WalkStep] = [WalkStep.climb_up(rungs(LOFT_RUNGS)), WalkStep.to(ON_LOFT)]
	route.append_array(_over_gangway(false))
	var result: WalkResult = await walk(DROUGHT, Vector3(-6.0, QUAY_Y, -91.8), route)
	assert_true(result.is_ok(), result.describe())
	assert_lt(result.seconds, 15.0)
	route = _over_gangway(true)
	route.append(WalkStep.climb_down(rungs(LOFT_RUNGS)))
	result = await walker.walk(route)
	assert_true(result.is_ok(), result.describe())
	assert_almost_eq(result.position.y, QUAY_Y, 0.05)


func test_the_gangway_stands_after_the_truth() -> void:
	QuestState.begin_stage(5)
	QuestState.choose(TRUTH)
	await walker.walk([WalkStep.wait_until(func() -> bool: return not WaterSystem.is_moving()).named("wait for the surge")])
	player.place_at(AT_GANGWAY)
	var result: WalkResult = await walker.walk(_over_gangway(true))
	assert_true(result.is_ok(), result.describe())
	assert_false(_pull().is_torn())
	assert_false(_gangway().is_broken())
	assert_false(_sound_of(_gangway()).playing)
	_assert_cable_whole()


## She still stands at the wheel then. By the time Ostap speaks of it the middle is gone.
func test_the_gangway_breaks_away_after_the_silence() -> void:
	QuestState.begin_stage(5)
	player.place_at(AT_WHEEL)
	await wait_physics_frames(2)
	assert_eq(_solid_places(), 13, "from bank to bank")
	QuestState.choose(SILENCE)
	await walker.walk([WalkStep.wait(2.0)])
	assert_eq(_solid_places(), 13, "it stands until the leaves are down")
	assert_false(_sound_of(_gangway()).playing, "and is silent until then")
	_assert_cable_whole()
	var sounds_at_s: float = INF
	var began_at_s: float = INF
	var torn_at_s: float = INF
	var gone_at_s: float = INF
	for tick: int in roundi((MIDDLE_GONE_S - 2.0) * 60.0):
		await get_tree().physics_frame
		var now_s: float = 2.0 + tick / 60.0
		if is_inf(sounds_at_s) and _sound_of(_gangway()).playing:
			sounds_at_s = now_s
			_assert_sounds(_gangway(), &"gangway_break")
		if is_inf(began_at_s) and _solid_places() < 13:
			began_at_s = now_s
		if is_inf(torn_at_s) and _pull().is_torn():
			torn_at_s = now_s
		if is_inf(gone_at_s) and _solid_places() == 0:
			gone_at_s = now_s
	gut.p("it falls after %.2f s, the cable tears after %.2f s, it is gone after %.2f s" % [began_at_s, torn_at_s, gone_at_s])
	assert_between(began_at_s, 2.5, 3.7, "about 3 s after the choice")
	assert_between(began_at_s - sounds_at_s, 0.0, 1.0, "the wood is heard before the first piece falls")
	assert_between(torn_at_s, began_at_s, MIDDLE_GONE_S)
	assert_eq(_solid_places(), 0)
	var story: Story = autofree(STORY.instantiate())
	assert_between(story.gangway_falls_s, gone_at_s, gone_at_s + 1.5, "then Ostap speaks of it")
	for piece: Node3D in _pieces():
		assert_gt(absf(piece.position.x), 1.0, "the middle is gone")
	await walker.walk([WalkStep.wait(SETTLED_S - MIDDLE_GONE_S)])
	assert_eq(_pieces().size(), 0)
	await _assert_broken()


## With the choice in the last moment the surge stands already.
func test_the_gangway_breaks_in_a_standing_surge_too() -> void:
	QuestState.begin_stage(5)
	WaterSystem.set_state_immediately(SURGE)
	QuestState.choose(SILENCE)
	await walker.walk([WalkStep.wait(SETTLED_S)])
	await _assert_broken()


# Loaded games and failures


## QuestState reads the file. Here the game that it would find there goes on.
func test_a_loaded_game_has_everything_as_the_choice_left_it(choice: StringName = use_parameters([TRUTH, SILENCE])) -> void:
	var save: SaveGame = SaveGame.new()
	save.stage = 5
	save.water = SURGE
	save.choice = choice
	QuestState._to_load = save
	QuestState.start_level(player.global_transform)
	assert_eq(QuestState.get_choice(), choice)
	await _assert_as_after(choice)


func test_after_a_failure_everything_is_as_the_choice_left_it(choice: StringName = use_parameters([TRUTH, SILENCE])) -> void:
	QuestState.begin_stage(5)
	QuestState.choose(choice)
	# In the middle of the fall.
	await walker.walk([WalkStep.wait(3.6)])
	QuestState.report_failure(&"drowned")
	await _assert_as_after(choice)


func _assert_as_after(choice: StringName) -> void:
	# One step for the physics, and nothing may move after it.
	await wait_physics_frames(2)
	var is_silence: bool = choice == SILENCE
	assert_eq(_gangway().is_broken(), is_silence)
	assert_eq(_pull().is_torn(), is_silence)
	assert_false(_gangway().is_physics_processing())
	assert_false(_pull().is_physics_processing())
	assert_eq(_solid_places(), 0 if is_silence else 13)
	assert_false(_sound_of(_gangway()).playing)
	var up: bool = not is_silence
	await _assert_leaves_up([up, up, up])
	if is_silence:
		await _assert_broken()
	else:
		_assert_cable_whole()
	assert_eq(_handle().prompt, "Трос обірвано" if is_silence else "Дзвін уже бив")
	assert_true(_handle().only_tells)
	for control: String in CONTROLS:
		assert_eq(_thing(control).prompt, "Засуви закрито" if is_silence else "Засуви заклинило")
		assert_eq(_thing(control).only_tells, is_silence)


# No trap


## She has run onto the gangway when it falls. Right after the crack the water behind the gates is
## hardly deep enough to swim in, at the end it stands just below the platform. Every pair is where
## she stands and how long after the crack she chooses. Close to the platform she takes hold of the
## rungs as soon as the planks are gone from above them.
func test_who_falls_with_the_gangway_gets_out(fall: Array = use_parameters([
		[-2.0, 0.5], [2.4, 0.5], [0.5, 18.0], [-2.0, 36.0]])) -> void:
	var x: float = fall[0]
	var choice_after_s: float = fall[1]
	QuestState.begin_stage(5)
	await walker.walk([WalkStep.wait(choice_after_s)])
	player.place_at(Vector3(x, PLATFORM_Y, GANGWAY_Z))
	QuestState.choose(SILENCE)
	var result: WalkResult = await walker.walk([WalkStep.wait(5.0)])
	var title: String = "x %.1f, %.1f s after the crack: " % [x, choice_after_s]
	if x > 2.0:
		assert_eq(player.get_motion(), Player.Motion.CLIMB, title + "she holds the rungs")
	else:
		assert_lt(result.lowest.y, PLATFORM_Y - 1.0, title + "she falls")
	result = await walker.walk(_out_from_behind_the_gates())
	gut.p(title + result.describe())
	assert_true(result.is_ok(), title + result.describe())
	assert_lt(result.under_water_s, 1.0, title + "her eyes stay above the water")
	assert_eq((player.get_node("Condition") as PlayerCondition).get_hits(), 0, title + "the fall does not hurt")


func test_every_place_has_a_way_out_after_the_silence() -> void:
	QuestState.begin_stage(5)
	QuestState.choose(SILENCE)
	QuestState.report_failure(&"hits")
	assert_eq(WaterSystem.get_state(), SURGE)
	var around: Array[WalkStep] = [
		WalkStep.to(Vector3(-1.5, 0.0, -88.0)).at_any_height(),
		WalkStep.climb_up(rungs(RUNGS_FAR)), WalkStep.to(AT_HANDLE)]
	# From the far bank and the channel by the rungs of the platform.
	for from: Vector3 in [Vector3(-8.0, AFLOAT_Y, -80.0), Vector3(-5.0, AFLOAT_Y, -97.0), Vector3(0.0, AFLOAT_Y, -91.5)]:
		var route: Array[WalkStep] = []
		if from.z < -92.0:
			route.append(WalkStep.to(Vector3(-5.0, 0.0, -90.0)).at_any_height())
		await _get_out("from %.1v" % from, from, route + around)
	# From the loft down its rungs, or over the end of what is left of the gangway.
	await _get_out("down from the loft", ON_LOFT, [
		WalkStep.climb_down(rungs(LOFT_RUNGS)),
		WalkStep.to(Vector3(-5.0, 0.0, -90.0)).at_any_height()] as Array[WalkStep] + around)
	await _get_out("over the torn end", ON_LOFT, [
		WalkStep.to(Vector3(-6.8, PLATFORM_Y, GANGWAY_Z)),
		WalkStep.to(Vector3(-2.0, 0.0, GANGWAY_Z)).at_any_height()] as Array[WalkStep] + _out_from_behind_the_gates())
	# Over the edge of the platform, where the gangway was.
	await _get_out("from behind the gates", Vector3(0.0, AFLOAT_Y, -96.5), _out_from_behind_the_gates())
	# And from the platform on to the hall.
	var result: WalkResult = await walker.walk(platform_to_hall())
	assert_true(result.is_ok(), result.describe())
	assert_eq(result.zones[-1], 3)


func _get_out(title: String, from: Vector3, route: Array[WalkStep]) -> void:
	player.place_at(from)
	var result: WalkResult = await walker.walk(route)
	gut.p("%s: %s" % [title, result.describe()])
	assert_true(result.is_ok(), "%s: %s" % [title, result.describe()])
	assert_gt(result.position.y, PLATFORM_Y - 0.05, title + ": on the platform")
	assert_lt(result.under_water_s, 1.0, title)


## She may hold the rungs already: falling past them she takes hold.
func _out_from_behind_the_gates() -> Array[WalkStep]:
	return [WalkStep.climb_up(rungs(Vector3(3.0, DEEP_BED_Y, GANGWAY_Z))), WalkStep.to(AT_GANGWAY)]


func _over_gangway(to_loft: bool) -> Array[WalkStep]:
	var route: Array[WalkStep] = [
		WalkStep.to(Vector3(3.6, PLATFORM_Y, GANGWAY_Z)), WalkStep.to(Vector3(-6.8, PLATFORM_Y, GANGWAY_Z)),
		WalkStep.to(ON_LOFT)]
	if not to_loft:
		route = [route[1], route[0], WalkStep.to(AT_GANGWAY)]
	return route


# What there is


func _gangway() -> Gangway:
	return level.get_node("SluiceHall/Props/Gangway")


func _pull() -> BellPull:
	return level.get_node("SluiceHall/Props/BellPull")


func _handle() -> Interactable:
	return _pull().get_node("Interactable")


func _control(control: String) -> GateControl:
	return level.get_node("SluiceHall/Props/Controls/" + control)


func _thing(control: String) -> Interactable:
	return _control(control).get_node("Interactable")


func _leaf(index: int) -> Block:
	return level.get_node("SluiceHall/Props/Gates/" + LEAVES[index])


func _leaf_heights() -> Array[float]:
	return [_leaf(0).global_position.y, _leaf(1).global_position.y, _leaf(2).global_position.y]


## A ray between the bars of the grate ends at a leaf that is down.
func _assert_leaves_up(expected: Array[bool]) -> void:
	await wait_physics_frames(2)
	var up: Array[bool] = []
	for index: int in 3:
		var x: float = _leaf(index).global_position.x
		up.append(_hit(Vector3(x, -0.7, -92.0), Vector3(x, -0.7, -94.0)).is_empty())
	assert_eq(up, expected, "drought, working, surge")


func _sound_of(thing: Node3D) -> AudioStreamPlayer3D:
	return thing.get_node("Sound")


## This thing is heard, with the sound of this name.
func _assert_sounds(thing: Node3D, sound: StringName) -> void:
	var speaker: AudioStreamPlayer3D = _sound_of(thing)
	assert_not_null(Sounds.of(sound), "there is a file for %s" % sound)
	assert_same(speaker.stream, Sounds.of(sound), "%s at %s" % [sound, thing.name])
	assert_true(speaker.playing, "%s is heard at %s" % [sound, thing.name])


func _pieces() -> Array[Node]:
	return _gangway().find_children("Channel*", "StaticBody3D", false, false)


## At how many of 13 places from bank to bank something solid is under one's feet.
func _solid_places() -> int:
	var count: int = 0
	for index: int in 13:
		var place: Vector3 = Vector3(-2.88 + index * 0.48, PLATFORM_Y + 0.2, GANGWAY_Z)
		count += int(not _hit(place, place + Vector3.DOWN * 0.4).is_empty())
	return count


## Nothing solid is left over the channel, the cable hangs in two ends, and what lies over the far
## bank still stands.
func _assert_broken() -> void:
	await wait_physics_frames(2)
	assert_true(_gangway().is_broken())
	var space: BoxShape3D = BoxShape3D.new()
	space.size = Vector3(5.8, 3.0, 1.3)
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = space
	query.collision_mask = 3
	query.transform.origin = Vector3(0.0, 3.8, GANGWAY_Z)
	assert_eq(level.get_world_3d().direct_space_state.intersect_shape(query), [] as Array[Dictionary],
		"no body is left in the air")
	assert_false(_hit(Vector3(-5.0, 3.5, GANGWAY_Z), Vector3(-5.0, 2.7, GANGWAY_Z)).is_empty(), "over the far bank")
	assert_false((_pull().get_node("Run") as Node3D).visible)
	assert_true((_pull().get_node("TornEnds") as Node3D).visible)
	var cables: Array[AABB] = _cables_over_channel()
	assert_eq(cables.size(), 1, "only the torn end at the gangway")
	if cables.size() == 1:
		assert_almost_eq(cables[0].get_center().x, -3.0, 0.1, "it hangs from the part over the far bank")
		assert_almost_eq(cables[0].end.y, PLATFORM_Y + 0.9, 0.05, "from the height of the cable")
		assert_almost_eq(cables[0].size.y, 1.3, 0.05, "down over the edge")


## From the far bank to the platform in one piece, at the height of the rail.
func _assert_cable_whole() -> void:
	var cables: Array[AABB] = _cables_over_channel()
	assert_eq(cables.size(), 1, "only the whole cable")
	if cables.size() == 1:
		assert_almost_eq(cables[0].position.x, -3.0, 0.05)
		assert_almost_eq(cables[0].end.x, 3.0, 0.05)
		assert_lt(cables[0].size.y, 0.1, "it hangs down nowhere")


## What is seen of the cable at the gangway beside the part over the far bank, which keeps its own
## piece of it: all meshes that belong to no piece of the way. The zone is not drawn while she is
## where walls hide it, so it is shown for this look.
func _cables_over_channel() -> Array[AABB]:
	var result: Array[AABB] = []
	var zone: Node = _gangway()
	while not zone is Zone:
		zone = zone.get_parent()
	var is_drawn: bool = (zone as Zone).visible
	(zone as Zone).show()
	for view: MeshInstance3D in _gangway().find_children("*", "MeshInstance3D", false, false):
		if view.is_visible_in_tree():
			result.append(view.global_transform * view.get_aabb())
	(zone as Zone).visible = is_drawn
	return result


func _hit(from: Vector3, to: Vector3) -> Dictionary:
	return level.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 3))


# What she does


func _count_ring(_duration: float) -> void:
	_rings += 1


func _stand_at(control: String) -> void:
	await _stand(_control(control).to_global(Vector3(0.0, 0.0, 1.0)), _thing(control))


func _stand(feet: Vector3, thing: Interactable) -> void:
	player.place_at(feet)
	await wait_physics_frames(2)
	_look_at(thing)
	await wait_physics_frames(2)


func _look_at(thing: Interactable) -> void:
	var way: Vector3 = thing.global_position - player.get_eyes()
	player.turn_to(atan2(-way.x, -way.z), atan2(way.y, Vector2(way.x, way.z).length()))


func _prompt() -> String:
	var label: Label = player.get_node("Screen/Reach")
	return label.text if label.visible else ""


## The key E, as from the keyboard.
func _press_e() -> void:
	for pressed: bool in [true, false]:
		var event: InputEventKey = InputEventKey.new()
		event.physical_keycode = KEY_E
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await wait_physics_frames(3)
