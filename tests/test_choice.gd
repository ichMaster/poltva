extends LevelWalkTest
## Criterion 4.2 of phase 4 at the things themselves: the handle of the bell cable, the wheel of the old
## sluice, the red wheel of the gates and the gangway behind them, in the whole level and with the real
## player. Whoever does the one cannot do the other any more, and nothing that the choice breaks traps
## her.

const TRUTH: StringName = QuestState.TRUTH
const SILENCE: StringName = QuestState.SILENCE
const RING: String = "E – Ударити в дзвін"
const OPEN: String = "E – Відкрити шлюз"
const OPENED: String = "Шлюз відкрито"
const REST: String = "Вентиль. Приржавів"
const JAMMED: String = "Заклинило"
## Where one stands before the handle.
const AT_HANDLE: Vector3 = Vector3(5.1, PLATFORM_Y, -84.0)
const GANGWAY_Z: float = -94.85
const AT_GANGWAY: Vector3 = Vector3(5.0, PLATFORM_Y, GANGWAY_Z)
const IN_HIS_ROOM: Vector3 = Vector3(-8.7, PLATFORM_Y, -94.85)
## The bed behind the gates.
const DEEP_BED_Y: float = -2.6
## The gangway is gone so long after the hole in the dam has begun to tear further open: its middle
## and the cable.
const GANGWAY_FALLS_S: float = 3.0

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
	await _stand_at(_red_wheel())
	assert_eq(_prompt(), JAMMED)
	await _stand_at(_old_wheel())
	assert_eq(_prompt(), REST, "without a key")
	QuestState.begin_stage(5)
	await wait_physics_frames(2)
	assert_eq(_prompt(), OPEN, "without looking away")
	await _stand_at(_red_wheel())
	assert_eq(_prompt(), JAMMED, "this one stays jammed")
	await _stand(AT_HANDLE, _handle())
	assert_eq(_prompt(), RING)


func test_the_old_wheel_does_not_give_way_before_the_crack() -> void:
	await _stand_at(_old_wheel())
	await _hold_e(BALANCE.old_wheel_turn_s + 0.5)
	assert_eq(_sluice().get_lift(), 0.0)
	assert_same(_wheel_sound().stream, Sounds.of(OldSluice.RUST_SOUND), "it only grates")
	assert_eq(QuestState.get_choice(), &"")


func test_who_rings_the_bell_cannot_open_the_old_sluice() -> void:
	QuestState.begin_stage(5)
	await _stand(AT_HANDLE, _handle())
	await _press_e()
	assert_eq(QuestState.get_choice(), TRUTH)
	_assert_sounds(_pull(), &"cable_pull")
	assert_eq(_prompt(), "Дзвін уже бив")
	await _stand_at(_old_wheel())
	assert_eq(_prompt(), JAMMED)
	await _hold_e(BALANCE.old_wheel_turn_s + 0.5)
	assert_eq(_sluice().get_lift(), 0.0)
	await _stand_at(_red_wheel())
	await _press_e()
	_assert_sounds(_red_wheel(), &"gates_jam")
	assert_eq(QuestState.get_choice(), TRUTH)
	assert_eq(WaterSystem.get_state(), SURGE)
	await walker.walk([WalkStep.wait((BALANCE.bell_mask_s + BALANCE.truth_ring_pause_s) * BALANCE.truth_rings)])
	assert_eq(_rings, BALANCE.truth_rings, "it rings by itself after one pull")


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
	assert_eq(drawn_m.size(), BALANCE.truth_rings, "rings")
	assert_lt(BALANCE.bell_mask_s + BALANCE.truth_ring_pause_s, BALANCE.hut_goes_after_truth_s, "the last one begins on a whole cable")
	for ring: int in drawn_m.size():
		assert_almost_eq(drawn_m[ring], 0.3, 0.01, "metres down at ring %d" % (ring + 1))
		assert_almost_eq(back_after_s[ring], 1.05, 0.05, "seconds until it is up again after ring %d" % (ring + 1))
	assert_almost_eq(handle.global_position.y, hangs_y, 0.001)


func test_who_opens_the_old_sluice_cannot_ring_the_bell() -> void:
	QuestState.begin_stage(5)
	await _stand_at(_old_wheel())
	await _hold_e(BALANCE.old_wheel_turn_s + 0.5)
	assert_eq(QuestState.get_choice(), SILENCE)
	assert_eq(_sluice().get_lift(), 1.0)
	assert_eq(_prompt(), OPENED)
	await _stand(AT_HANDLE, _handle())
	assert_false(_prompt().begins_with("E"), "the cable may still hang: '%s'" % _prompt())
	await _press_e()
	await walker.walk([WalkStep.wait(BALANCE.dam_tears_after_silence_s + GANGWAY_FALLS_S)])
	assert_true(_pull().is_torn())
	_look_at(_handle())
	await wait_physics_frames(2)
	assert_eq(_prompt(), "Трос обірвано", "at the handle on the floor")
	await _press_e()
	assert_eq(_rings, 0)
	assert_eq(QuestState.get_choice(), SILENCE)
	assert_eq(WaterSystem.get_state(), SURGE, "the surge comes all the same")


## The leaf comes up with every jerk. What she has turned stays turned when she lets go or looks away,
## and nothing is chosen before the last jerk is done.
func test_who_lets_go_of_the_old_wheel_goes_on_where_it_stands() -> void:
	QuestState.begin_stage(5)
	await _stand_at(_old_wheel())
	await _hold_e(BALANCE.old_wheel_turn_s / OldSluice.JERKS + 0.1)
	assert_false(_sluice().is_turning())
	var after_one: float = _sluice().get_lift()
	assert_between(after_one, 0.3, 0.6)
	await walker.walk([WalkStep.wait(1.0)])
	assert_eq(_sluice().get_lift(), after_one, "it stays")
	Input.action_press(&"interact")
	await wait_physics_frames(20)
	assert_true(_sluice().is_turning())
	player.turn_to(PI)
	await wait_physics_frames(4)
	assert_false(_sluice().is_turning(), "whoever looks away lets go")
	Input.action_release(&"interact")
	assert_eq(QuestState.get_choice(), &"")
	await _stand_at(_old_wheel())
	await _hold_e(BALANCE.old_wheel_turn_s)
	assert_eq(_sluice().get_lift(), 1.0, "she does not begin anew")
	assert_eq(QuestState.get_choice(), SILENCE)


## With the wrench in her hand, as she strikes at any wall.
func test_the_red_wheel_clanks_under_the_wrench() -> void:
	await _stand_at(_red_wheel())
	assert_false(_sound_of(_red_wheel()).playing)
	var blow: InputEventAction = InputEventAction.new()
	blow.action = &"strike"
	blow.pressed = true
	Input.parse_input_event(blow)
	Input.flush_buffered_events()
	await walker.walk([WalkStep.wait(BALANCE.wrench_swing_s)])
	_assert_sounds(_red_wheel(), &"gates_jam")


func test_after_the_time_neither_can_be_done_until_the_dam_cracks_again() -> void:
	QuestState.begin_stage(5)
	# The player herself would go back to the checkpoint, and the clock would start anew.
	player.free()
	walker.free()
	var things: Array[Interactable] = [_handle(), _thing(_old_wheel())]
	var offered: Array[String] = []
	var look: Callable = func() -> void:
		for thing: Interactable in things:
			thing.use(level)
			if thing.enabled and not thing.only_tells and not thing.is_stuck:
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
		assert_true(thing.enabled and not thing.only_tells and not thing.is_stuck)
		assert_eq("E – " + tr(thing.prompt), RING if thing == _handle() else OPEN)


## The time goes on while she is on her way to the wheel, but not while she turns it.
func test_the_time_waits_while_she_turns_the_old_wheel() -> void:
	QuestState.begin_stage(5)
	await _stand_at(_old_wheel())
	await walker.walk([WalkStep.wait(BALANCE.choice_time_s - 1.0)])
	assert_true(QuestState.can_choose(), "there is a second left")
	await _hold_e(BALANCE.old_wheel_turn_s + 0.3)
	assert_eq(QuestState.get_choice(), SILENCE)


# The gangway


func test_the_gangway_can_be_walked_in_every_state() -> void:
	(level.find_child("KeeperDoor", true, false) as KeeperDoor).open()
	for state: WaterSystem.State in [DROUGHT, WORKING, SURGE]:
		var result: WalkResult = await walk(state, AT_GANGWAY, _over_gangway(true))
		assert_true(result.is_ok(), result.describe())
		assert_almost_eq(result.lowest.y, PLATFORM_Y, 0.05)
		result = await walker.walk(_over_gangway(false))
		assert_true(result.is_ok(), result.describe())
		assert_almost_eq(result.lowest.y, PLATFORM_Y, 0.05)


## From his room to the platform within seconds, the way that Ostap takes as well.
func test_the_gangway_leads_from_the_room_of_the_keeper_to_the_platform() -> void:
	var door: KeeperDoor = level.find_child("KeeperDoor", true, false) as KeeperDoor
	QuestState.learn(Story.DAM_WILL_BREAK)
	var result: WalkResult = await walk(DROUGHT, IN_HIS_ROOM, [WalkStep.wait_until(door.is_open, 5.0)] as Array[WalkStep])
	assert_true(result.is_ok(), result.describe())
	result = await walker.walk(_over_gangway(false))
	assert_true(result.is_ok(), result.describe())
	assert_lt(result.seconds, 8.0)


## The hole tears further open right after the bell and takes it. The cable hangs over the channel alone for as long as
## the bell rings, and goes with the hut.
func test_the_gangway_goes_right_after_the_truth_and_the_cable_with_the_hut() -> void:
	QuestState.begin_stage(5)
	assert_eq(_solid_places(), 13)
	QuestState.choose(TRUTH)
	await walker.walk([WalkStep.wait(BALANCE.dam_tears_after_truth_s + GANGWAY_FALLS_S)])
	assert_true(_dam().is_torn_open())
	assert_true(_gangway().is_broken())
	assert_eq(_solid_places(), 0)
	_assert_sounds(_gangway(), &"gangway_break")
	assert_false(_hut().is_broken(), "Ostap has the time to get out")
	assert_false(_pull().is_torn())
	_assert_cable_whole()
	await walker.walk([WalkStep.wait(BALANCE.hut_goes_after_truth_s - BALANCE.dam_tears_after_truth_s - GANGWAY_FALLS_S - 0.5)])
	assert_false(_hut().is_broken())
	assert_false(_pull().is_torn())
	_assert_cable_whole()
	await walker.walk([WalkStep.wait(0.5 + GANGWAY_FALLS_S)])
	assert_true(_hut().is_broken())
	assert_true(_pull().is_torn())
	await _assert_broken()


## She turns around with the pull and runs for the hut and the old sluice. The way is gone before she is over it.
func test_after_the_truth_nobody_runs_back_over_the_gangway(water: WaterSystem.State = use_parameters([DROUGHT, SURGE])) -> void:
	QuestState.begin_stage(5)
	WaterSystem.set_state_immediately(water)
	player.place_at(Vector3(4.6, PLATFORM_Y, -85.5))
	await wait_physics_frames(2)
	QuestState.choose(TRUTH)
	var farthest_x: Array[float] = [INF]
	var look: Callable = func() -> void:
		if player.get_motion() == Player.Motion.WALK:
			farthest_x[0] = minf(farthest_x[0], player.global_position.x)
	get_tree().physics_frame.connect(look)
	var result: WalkResult = await walker.walk([
		WalkStep.run_to(Vector3(4.2, PLATFORM_Y, GANGWAY_Z)), WalkStep.run_to(Vector3(-4.0, PLATFORM_Y, GANGWAY_Z))])
	get_tree().physics_frame.disconnect(look)
	gut.p("%s, on her feet as far as x %.1f" % [result.describe(), farthest_x[0]])
	assert_false(result.is_ok(), "she does not get over it")
	assert_gt(farthest_x[0], 0.0, "not even to its middle")
	result = await walker.walk(_out_from_behind_the_gates())
	assert_true(result.is_ok(), "and gets out: " + result.describe())
	assert_eq((player.get_node("Condition") as PlayerCondition).get_hits(), 0, "unhurt")


## She still stands at the wheel of the sluice then.
func test_the_gangway_breaks_away_after_the_silence() -> void:
	QuestState.begin_stage(5)
	await _stand_at(_old_wheel())
	assert_eq(_solid_places(), 13, "from bank to bank")
	QuestState.choose(SILENCE)
	var tears_at_s: float = BALANCE.dam_tears_after_silence_s
	await walker.walk([WalkStep.wait(tears_at_s - 0.3)])
	assert_eq(_solid_places(), 13, "it stands until the hole tears further open")
	assert_false(_sound_of(_gangway()).playing, "and is silent until then")
	_assert_cable_whole()
	var began_at_s: float = INF
	var torn_at_s: float = INF
	var gone_at_s: float = INF
	for tick: int in roundi(GANGWAY_FALLS_S * 60.0):
		await get_tree().physics_frame
		var now_s: float = tears_at_s - 0.3 + tick / 60.0
		if is_inf(began_at_s) and _solid_places() < 13:
			began_at_s = now_s
		if is_inf(torn_at_s) and _pull().is_torn():
			torn_at_s = now_s
		if is_inf(gone_at_s) and _solid_places() == 0:
			gone_at_s = now_s
	_assert_sounds(_gangway(), &"gangway_break")
	assert_eq(Captions.loudness_of(_sound_of(_gangway()), _gangway().global_position.distance_to(player.get_eyes())), -INF,
			"the walls keep it from her")
	gut.p("it falls after %.2f s, the cable tears after %.2f s, it is gone after %.2f s" % [began_at_s, torn_at_s, gone_at_s])
	assert_between(began_at_s, tears_at_s, tears_at_s + 1.2, "with the new hole")
	assert_between(torn_at_s, began_at_s, gone_at_s + 0.5)
	assert_eq(_solid_places(), 0)
	for piece: Node3D in _pieces():
		assert_gt(absf(piece.position.x), 1.0, "the middle is gone")
	await walker.walk([WalkStep.wait(2.0)])
	assert_eq(_pieces().size(), 0)
	await _assert_broken()


## With the choice in the last moment the surge stands already.
func test_the_gangway_breaks_in_a_standing_surge_too() -> void:
	QuestState.begin_stage(5)
	WaterSystem.set_state_immediately(SURGE)
	QuestState.choose(SILENCE)
	await walker.walk([WalkStep.wait(BALANCE.dam_tears_after_silence_s + GANGWAY_FALLS_S)])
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
	assert_true(_gangway().is_broken())
	assert_true(_pull().is_torn())
	assert_true(_dam().is_torn_open())
	assert_eq(_dam().get_strength(), 1.0, "the jet is strong again")
	assert_false(_gangway().is_physics_processing())
	assert_false(_pull().is_physics_processing())
	assert_eq(_solid_places(), 0)
	assert_false(_sound_of(_gangway()).playing)
	await _assert_broken()
	assert_eq(tr(_handle().prompt), "Трос обірвано")
	assert_true(_handle().only_tells)
	assert_eq(_sluice().get_lift(), 1.0 if is_silence else 0.0)
	assert_eq(tr(_thing(_old_wheel()).prompt), OPENED if is_silence else JAMMED)
	assert_eq(_thing(_old_wheel()).only_tells, is_silence)
	assert_eq(_thing(_old_wheel()).is_stuck, not is_silence)


# No trap


## She has run onto the gangway when it falls. Right after the crack the water behind the gates is
## hardly deep enough to swim in, at the end it stands just below the platform. From there on
## test_level_sluice_flood.gd goes with her. Every pair is where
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


## She may hold the rungs already: falling past them she takes hold.
func _out_from_behind_the_gates() -> Array[WalkStep]:
	return [WalkStep.climb_up(rungs(Vector3(3.0, DEEP_BED_Y, GANGWAY_Z))), WalkStep.to(AT_GANGWAY)]


func _over_gangway(to_his_room: bool) -> Array[WalkStep]:
	var route: Array[WalkStep] = [
		WalkStep.to(Vector3(3.6, PLATFORM_Y, GANGWAY_Z)), WalkStep.to(Vector3(-6.8, PLATFORM_Y, GANGWAY_Z)),
		WalkStep.to(IN_HIS_ROOM)]
	if not to_his_room:
		route = [route[1], route[0], WalkStep.to(AT_GANGWAY)]
	return route


# What there is


func _gangway() -> Gangway:
	return level.get_node("SluiceHall/Props/Gangway")


func _hut() -> KeeperHut:
	return level.get_node("SluiceHall/Props/KeeperHut")


func _pull() -> BellPull:
	return level.get_node("SluiceHall/Props/BellPull")


func _handle() -> Interactable:
	return _pull().get_node("Interactable")


func _dam() -> Dam:
	return level.get_node("SluiceHall/Props/Dam")


func _red_wheel() -> Node3D:
	return level.find_children("*", "GateControl", true, false)[0]


func _sluice() -> OldSluice:
	return level.find_children("*", "OldSluice", true, false)[0]


func _old_wheel() -> Node3D:
	return _sluice().get_node("Wheel")


func _wheel_sound() -> AudioStreamPlayer3D:
	return _sound_of(_old_wheel())


func _thing(wheel: Node3D) -> Interactable:
	return wheel.get_node("Interactable")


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
## piece of it: all meshes that belong to no piece of the way, but for the broken wood at its end. The zone and its parts are not drawn while she
## is where walls hide them, so everything is shown for this look, as from a place outside of all rooms.
func _cables_over_channel() -> Array[AABB]:
	(level.get_node("HiddenParts") as HiddenParts).look_from(Vector3.UP * 100.0)
	var result: Array[AABB] = []
	var zone: Node = _gangway()
	while not zone is Zone:
		zone = zone.get_parent()
	var is_drawn: bool = (zone as Zone).visible
	(zone as Zone).show()
	for view: MeshInstance3D in _gangway().find_children("*", "MeshInstance3D", false, false):
		if view.is_visible_in_tree() and view.name != &"TornDeck":
			result.append(view.global_transform * view.get_aabb())
	(zone as Zone).visible = is_drawn
	return result


func _hit(from: Vector3, to: Vector3) -> Dictionary:
	return level.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 3))


# What she does


func _count_ring(_duration: float) -> void:
	_rings += 1


## Before a wheel, where its user stands.
func _stand_at(wheel: Node3D) -> void:
	await _stand(wheel.to_global(Vector3(0.0, 0.0, 1.0)), _thing(wheel))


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


func _hold_e(seconds: float) -> void:
	Input.action_press(&"interact")
	await get_tree().physics_frame
	var clock: WalkClock = WalkClock.new()
	clock.speed_up()
	await wait_physics_frames(roundi(seconds * 60.0))
	clock.restore()
	Input.action_release(&"interact")
	await wait_physics_frames(3)
