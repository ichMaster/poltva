extends CharactersLevelTest
## Ostap at the end of stage 4 and in the last one, in the whole level with its story: he sends her out onto the
## gangway and draws the bolt of his door, and the dam cracks before her eyes. He shouts from his hut, stays in it,
## and calls after her if she runs past him to the old sluice. If she opens that the water takes the hut with him in
## it, and she does not learn it. If she rings the bell he has left by then, see test_characters_after_choice.gd.

const TRUTH: StringName = QuestState.TRUTH
const SILENCE: StringName = QuestState.SILENCE
## There he stands when he has sent her out.
const AT_HOME: Vector3 = Vector3(-8.7, PLATFORM_Y, -93.45)
const HOME_M: float = 0.02
const AT_BOLT: Vector3 = Vector3(-8.0, PLATFORM_Y, -94.35)
## The checkpoint of the last stage.
const AT_GANGWAY_END: Vector3 = Vector3(-4.0, PLATFORM_Y, -94.85)
const AT_HANDLE: Vector3 = Vector3(5.1, PLATFORM_Y, -84.0)
const TICK_S: float = 1.0 / 60.0
const EXACT_S: float = 0.05

## What was said since the crack, and when: seconds since _now_s was set to zero.
var _said: Dictionary[StringName, float] = {}
var _ended: Dictionary[StringName, float] = {}
var _now_s: float = 0.0


func before_each() -> void:
	super()
	_said.clear()
	_ended.clear()
	VoicePlayer.line_began.connect(_note_beginning)
	VoicePlayer.line_ended.connect(_note_end)


func after_each() -> void:
	VoicePlayer.line_began.disconnect(_note_beginning)
	VoicePlayer.line_ended.disconnect(_note_end)
	super()
	QuestState.start_level(Transform3D.IDENTITY)


func _physics_process(delta: float) -> void:
	_now_s += delta


func _note_beginning(line: StringName) -> void:
	if not Lines.find(line).is_rumour:
		_said[line] = _now_s


func _note_end(line: StringName) -> void:
	_ended[line] = _now_s


func _ostap() -> Ostap:
	return _find("Ostap") as Ostap


func _hut() -> KeeperHut:
	return level.get_node("SluiceHall/Props/KeeperHut") as KeeperHut


func _door() -> KeeperDoor:
	return level.find_child("KeeperDoor", true, false) as KeeperDoor


func _ticks(seconds: float) -> void:
	await wait_physics_frames(roundi(seconds / TICK_S))


## He has told her about the dam a moment ago, and it cracks.
func _crack() -> void:
	QuestState.learn(Story.DAM_WILL_BREAK)
	_clock.speed_up()
	await _ticks(BALANCE.keeper_door_waits_s + BALANCE.door_open_s + 1.0)
	_clock.restore()
	QuestState.begin_stage(QuestState.LAST_STAGE)
	_now_s = 0.0
	_said.clear()
	await wait_physics_frames(1)


## She stands there and turns to a point.
func _stand_and_look(feet: Vector3, at: Vector3) -> void:
	player.place_at(feet)
	await wait_physics_frames(2)
	var way: Vector3 = at - player.get_eyes()
	player.turn_to(atan2(-way.x, -way.z), atan2(way.y, Vector2(way.x, way.z).length()))


func _dam() -> Vector3:
	return (level.get_node("Story/Dam") as Node3D).global_position


func _assert_at_home(title: String) -> void:
	assert_almost_eq(_ostap().global_position, AT_HOME, Vector3.ONE * HOME_M, "in his hut %s" % title)
	assert_false(_ostap().is_gone(), title)


func _assert_gone(title: String) -> void:
	var ostap: Ostap = _ostap()
	assert_true(ostap.is_gone(), title)
	assert_false(ostap.is_visible_in_tree(), title)
	assert_false(ostap in _all(), title)
	assert_false(ostap.can_talk(), title)
	assert_false((ostap.get_node("Interactable") as Interactable).enabled, title)
	assert_false((ostap.get_node("Target") as Target).is_active, title)


# He opens his door


## The whole talk with him, from the first word about the bell. He sits until the last one, and she is out on the
## gangway a few seconds after it.
func test_he_draws_the_bolt_with_his_last_word() -> void:
	const AT_THE_SEAT: Vector3 = Vector3(-8.6, PLATFORM_Y, -93.6)
	QuestState.begin_stage(4)
	for fact: StringName in [&"ostap_is_known", &"ostap_is_alive", &"keeper_taken_by_water"] as Array[StringName]:
		QuestState.learn(fact)
	WaterSystem.set_state_immediately(DROUGHT)
	await _stand_and_look(BEFORE_OSTAP, AT_THE_SEAT + Vector3.UP)
	_clock.speed_up()
	_ostap().begin_talk(player)
	while not QuestState.knows(Story.DAM_WILL_BREAK) and _now_s < 300.0:
		assert_eq(_ostap().global_position, AT_THE_SEAT)
		assert_false(_door()._is_opening)
		await get_tree().physics_frame
	_clock.restore()
	assert_true(QuestState.has_heard(&"ostap_dam_04"), "to the last word")
	_now_s = 0.0
	var bolt: Node3D = _door().get_node("Leaf/Bolt")
	var bolted_z: float = bolt.position.z
	while bolt.position.z == bolted_z and _now_s < 10.0:
		await get_tree().physics_frame
	assert_almost_eq(_now_s, BALANCE.keeper_door_waits_s, EXACT_S)
	assert_almost_eq(_ostap().global_position, AT_BOLT, Vector3.ONE * 0.02, "he stands before it")
	assert_eq(_ostap().get_clip(), &"reach_out", "with his hand at it")
	await _ticks(BALANCE.door_open_s + 0.1)
	assert_true(_door().is_open())
	await _ticks(1.0)
	_assert_at_home("when the door is open")
	assert_false(_ostap().is_on_the_way())
	# He leaves the middle of the room to her.
	var result: WalkResult = await walker.walk(LastWays.to_gangway(WalkStep.Gait.RUN))
	assert_true(result.is_ok(), result.describe())
	assert_eq(QuestState.get_stage(), 4)


## She stands before the bolt herself. He does not walk into her, and the door opens all the same.
func test_the_door_opens_also_when_she_stands_before_the_bolt() -> void:
	QuestState.begin_stage(4)
	WaterSystem.set_state_immediately(DROUGHT)
	player.place_at(AT_BOLT)
	await _ticks(0.3)
	QuestState.learn(Story.DAM_WILL_BREAK)
	var nearest_m: float = INF
	_now_s = 0.0
	while _now_s < BALANCE.keeper_door_waits_s + BALANCE.door_open_s + 0.2:
		nearest_m = minf(nearest_m, _level_distance(_ostap().global_position, player.global_position))
		await get_tree().physics_frame
	assert_gt(nearest_m, 0.55, "metres between them")
	assert_true(_door().is_open())
	player.place_at(LastWays.BESIDE_OSTAP)
	await _ticks(4.0)
	_assert_at_home("at last")


## From one door to the other she has the way for herself, at a run too, and does not get his prompt before her eyes.
func test_he_does_not_stand_in_her_way() -> void:
	const IN_PORCH: Vector3 = Vector3(-11.0, PLATFORM_Y, -94.85)
	await _crack()
	assert_gt(absf(_ostap().global_position.z - IN_PORCH.z), BALANCE.body_radius_m * 2.0 + 0.3, "metres to the line from door to door")
	var label: Label = player.get_node("Screen/Reach")
	for ways: Array in [[AT_GANGWAY_END, IN_PORCH], [IN_PORCH, AT_GANGWAY_END]] as Array[Array]:
		player.place_at(ways[0])
		await _stand_and_look(ways[0] as Vector3, (ways[1] as Vector3) + Vector3.UP * 1.6)
		var prompts: Dictionary[String, bool] = {}
		var note: Callable = func() -> void:
			if label.is_visible_in_tree():
				prompts[label.text] = true
		get_tree().physics_frame.connect(note)
		var result: WalkResult = await walker.walk([WalkStep.run_to(ways[1] as Vector3)] as Array[WalkStep])
		get_tree().physics_frame.disconnect(note)
		assert_true(result.is_ok(), result.describe())
		assert_lt(result.seconds, 7.0 / BALANCE.run_speed_m_s + 0.8, "nothing holds her up")
		assert_eq(prompts, {} as Dictionary[String, bool])


# The dam cracks


## Her own camera looks toward it. A look along the gangway or down at the porch does not count.
func test_the_dam_cracks_when_she_looks_at_it(place: Vector3 = use_parameters([LastWays.ON_GANGWAY, LastWays.FAR_GALLERY])) -> void:
	var aside: Vector3 = Vector3(5.0, PLATFORM_Y + 1.6, -94.85) if place == LastWays.ON_GANGWAY else Vector3(-11.0, PLATFORM_Y, -80.0)
	QuestState.begin_stage(4)
	QuestState.learn(&"ostap_is_alive")
	QuestState.learn(Story.DAM_WILL_BREAK)
	await _stand_and_look(place, aside)
	await _ticks(BALANCE.dam_cracks_seen_s + 0.5)
	assert_eq(QuestState.get_stage(), 4)
	await _stand_and_look(place, _dam())
	await _ticks(BALANCE.dam_cracks_seen_s - 0.1)
	assert_eq(QuestState.get_stage(), 4)
	_now_s = 0.0
	await _ticks(0.3)
	assert_eq(QuestState.get_stage(), QuestState.LAST_STAGE)
	assert_true((level.get_node("SluiceHall/Props/Dam/CrackSound") as AudioStreamPlayer3D).playing)
	_clock.speed_up()
	await _ticks(12.0)
	_clock.restore()
	assert_eq(_said.keys(), [&"ostap_crack_01", &"myroslava_crack_01"] as Array[StringName])
	assert_true(_door().is_open(), "he has opened it")
	_assert_at_home("while he shouts")


## The stones and the water that come out of the hole do not reach her there.
func test_nothing_hits_her_on_the_gangway() -> void:
	await _crack()
	var hits: Array[Vector3] = []
	player.get_target_body().was_hit.connect(func(from: Vector3) -> void: hits.append(from))
	for place: Vector3 in [AT_GANGWAY_END, LastWays.ON_GANGWAY, Vector3(0.0, PLATFORM_Y, -94.85)] as Array[Vector3]:
		QuestState.report_failure(&"restart")
		await _stand_and_look(place, _dam())
		await _ticks(6.0)
		assert_almost_eq(player.global_position, place, Vector3.ONE * 0.03, "at %.1v" % place)
		assert_true(player.is_on_ground())
	assert_eq(hits, [] as Array[Vector3])


## At the rail of the landing she stands as near to the dam as one comes up there.
func test_the_dam_cracks_when_she_leans_on_the_rail_of_the_landing() -> void:
	QuestState.begin_stage(4)
	QuestState.learn(&"ostap_is_alive")
	await _stand_and_look(Vector3(-9.5, LastWays.FAR_GALLERY.y, -92.9), Vector3(-9.5, 6.9, -101.0))
	Input.action_press(&"move_forward")
	await _ticks(1.0)
	Input.action_release(&"move_forward")
	assert_lt(player.global_position.z, -93.0, "she is at the rail")
	assert_almost_eq(player.global_position.y, LastWays.FAR_GALLERY.y, 0.05)
	await _stand_and_look(player.global_position, _dam())
	QuestState.learn(Story.DAM_WILL_BREAK)
	await _ticks(BALANCE.dam_cracks_seen_s + 0.2)
	assert_eq(QuestState.get_stage(), QuestState.LAST_STAGE)


## Nothing hides the hole from her, and he is near enough to be understood, also when she is at the wheel already.
func test_what_she_sees_and_hears(place: Vector3 = use_parameters([LastWays.ON_GANGWAY, LastWays.FAR_GALLERY])) -> void:
	await _stand_and_look(place, _dam())
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(player.get_eyes(), _dam(), SOLID)
	var hit: Dictionary = player.get_world_3d().direct_space_state.intersect_ray(ray)
	assert_true(hit.is_empty() or level.get_node("SluiceHall/Props/Dam").is_ancestor_of(hit["collider"] as Node),
			"%s is in the way" % hit.get("collider"))
	gut.p("she sees the dam at %.2v" % hit.get("position", _dam()))
	assert_true(player.get_viewport().get_camera_3d().is_position_in_frustum(_dam()))
	for ears: Vector3 in [place, LastWays.AT_WHEEL] as Array[Vector3]:
		assert_lt(ears.distance_to(AT_HOME), BALANCE.voice_heard_m, "at %.1v" % ears)


## He does not leave it, wherever she goes, and as long as she has not chosen. He turns to her while she is there.
func test_he_stays_in_his_hut_until_she_has_chosen() -> void:
	await _crack()
	_clock.speed_up()
	for place: Vector3 in [LastWays.ON_GANGWAY, LastWays.BESIDE_OSTAP, LastWays.FAR_GALLERY, Vector3(-13.3, PLATFORM_Y, -97.2),
			AT_HANDLE, LastWays.AT_WHEEL] as Array[Vector3]:
		player.place_at(place)
		await _ticks(6.0)
		_assert_at_home("while she is at %.1v" % place)
		var to_her: Vector3 = (place - _ostap().global_position) * Vector3(1.0, 0.0, 1.0)
		var looks: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, _ostap()._heading)
		assert_lt(rad_to_deg(looks.angle_to(to_her)), 10.0, "he turns to her at %.1v" % place)
	_clock.restore()


## She has seen the dam break and runs back past him to the sluice. He calls after her as soon as he has shouted to
## the end, and she is not farther than the porch by then or still hears him.
func test_he_calls_after_her_who_runs_to_the_sluice() -> void:
	await _crack()
	player.place_at(AT_GANGWAY_END)
	var result: WalkResult = await walker.walk(LastWays.gangway_to_wheel(WalkStep.Gait.RUN))
	assert_true(result.is_ok(), result.describe())
	assert_eq(_said.keys().slice(0, 2), [&"ostap_crack_01", &"ostap_run_01"] as Array[StringName])
	assert_almost_eq(_said[&"ostap_run_01"], _ended[&"ostap_crack_01"], EXACT_S, "right after it")
	gut.p("he calls %.1f s after the crack, for %.1f s" % [_said[&"ostap_run_01"], _ended[&"ostap_run_01"] - _said[&"ostap_run_01"]])


# The silence


## She turns the wheel alone. He is in the hut until its first timber breaks, and is gone. She does not hear him, nor
## the wood, and thinks that she has saved everybody.
func test_the_water_takes_him_with_the_hut() -> void:
	await _crack()
	player.place_at(LastWays.AT_WHEEL)
	_clock.speed_up()
	await _ticks(12.0)
	var sluice: OldSluice = level.find_children("*", "OldSluice", true, false)[0] as OldSluice
	while QuestState.get_choice().is_empty():
		sluice.turn(TICK_S)
		await get_tree().physics_frame
	_now_s = 0.0
	_said.clear()
	_ended.clear()
	# When the hut breaks: the time, and whether he was seen right before it.
	var breaks: Array[float] = []
	_hut().washed_away.connect(func() -> void: breaks.append(_now_s))
	while breaks.is_empty() and _now_s < 10.0:
		assert_false(_ostap().is_gone(), "he is in it after %.2f s" % _now_s)
		assert_true(_is_hidden_from_her(_ostap().global_position))
		await get_tree().physics_frame
	assert_eq(breaks.size(), 1)
	assert_almost_eq(breaks[0], BALANCE.dam_tears_after_silence_s, EXACT_S)
	_assert_gone("with the hut")
	await _ticks(8.0)
	_clock.restore()
	assert_eq(_said.keys(), [&"myroslava_silence_01", &"ostap_calls_01"] as Array[StringName], "then he calls out of the water")
	assert_almost_eq(_said[&"myroslava_silence_01"], breaks[0] + (level.get_node("Story") as Story).crack_is_loud_s, EXACT_S)
	for path: String in ["SluiceHall/Props/KeeperHut/Sound", "SluiceHall/Props/Gangway/Sound"]:
		var sound: AudioStreamPlayer3D = level.get_node(path)
		assert_eq(Captions.loudness_of(sound, sound.global_position.distance_to(player.get_eyes())), -INF, path)
	_assert_gone("later")


## From the eyes of the player to his middle and to his head.
func _is_hidden_from_her(feet: Vector3) -> bool:
	for height_m: float in [0.9, 1.6] as Array[float]:
		var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			player.get_eyes(), feet + Vector3.UP * height_m, SOLID)
		if player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			return false
	return true


## Before the water has reached the hut, and after it.
func test_a_failure_after_the_silence_leaves_him_gone(after_s: float = use_parameters([1.0, 8.0])) -> void:
	await _crack()
	player.place_at(LastWays.AT_WHEEL)
	await _ticks(0.2)
	QuestState.choose(SILENCE)
	await _ticks(after_s)
	assert_eq(_ostap().is_gone(), after_s > BALANCE.dam_tears_after_silence_s)
	QuestState.report_failure(&"drowned")
	await wait_physics_frames(2)
	_assert_gone("after a failure %.0f s later" % after_s)
	assert_true(_hut().is_broken())
	_clock.speed_up()
	await _ticks(10.0)
	_clock.restore()
	assert_has(_said, &"myroslava_silence_01", "she says it all the same")
	assert_has(_said, &"ostap_calls_01", "and hears him")
	_assert_gone("and he stays gone")


# The truth


## The bell rings, he says his word and goes. When the water takes the hut and the gangway he is behind the wall that
## it was built onto. She learns nothing of him after that.
func test_after_the_truth_he_leaves_the_hut_before_it_goes() -> void:
	const BEHIND_WALL_X: float = -10.5
	player.place_at(AT_HANDLE)
	_clock.speed_up()
	await _crack()
	await _ticks(5.0)
	QuestState.choose(TRUTH)
	_now_s = 0.0
	_said.clear()
	var was_at: Array[Vector3] = []
	_hut().washed_away.connect(func() -> void: was_at.append(_ostap().global_position))
	while _now_s < BALANCE.dam_tears_after_truth_s + 2.0:
		await get_tree().physics_frame
	assert_almost_eq(_said[&"ostap_truth_01"], BALANCE.bell_mask_s + (level.get_node("Story") as Story).after_ring_s, 0.1)
	assert_eq(was_at.size(), 1)
	assert_lt(was_at[0].x, BEHIND_WALL_X, "at %.1v" % was_at[0])
	await _ticks(30.0)
	_clock.restore()
	assert_does_not_have(_said, &"myroslava_silence_01")
	assert_does_not_have(_said, &"ostap_calls_01")
	_assert_gone("and he stays gone")


## She stands before him in the hut, and makes room only for a moment each time before he would squeeze past. When the
## water comes he is gone with the hut, and does not stand in the air.
func test_after_the_truth_he_goes_with_the_hut_if_she_does_not_let_him_out() -> void:
	const IN_HIS_WAY: Vector3 = Vector3(-8.87, PLATFORM_Y, -94.0)
	await _crack()
	_clock.speed_up()
	await _ticks(5.0)
	QuestState.choose(TRUTH)
	var breaks: Array[bool] = [false]
	_hut().washed_away.connect(func() -> void: breaks[0] = true)
	_now_s = 0.0
	while not breaks[0] and _now_s < 60.0:
		assert_false(_ostap().is_gone())
		var makes_room: bool = fmod(_now_s, CharacterWay.PATIENCE_S - 0.5) < TICK_S
		player.place_at(LastWays.BESIDE_OSTAP + Vector3.RIGHT if makes_room else IN_HIS_WAY)
		await get_tree().physics_frame
	assert_true(breaks[0])
	assert_lt(_level_distance(_ostap().global_position, AT_HOME), 0.6, "he has not come far")
	_assert_gone("with the hut")
	_clock.restore()


# Before the choice


## The stage begins anew: she is on the gangway before his open door, looks at the dam, and he shouts once more.
func test_a_failure_before_the_choice_begins_the_time_anew() -> void:
	await _crack()
	_clock.speed_up()
	player.place_at(LastWays.AT_WHEEL)
	await _ticks(BALANCE.choice_time_s - 2.0)
	assert_true(QuestState.can_choose())
	_said.clear()
	assert_true(await wait_for_signal(QuestState.checkpoint_restored, 10.0))
	await wait_physics_frames(2)
	assert_almost_eq(player.global_position, AT_GANGWAY_END, Vector3.ONE * 0.05)
	assert_gt(QuestState.get_choice_left_s(), BALANCE.choice_time_s - 1.0)
	assert_true(_door().is_open())
	assert_false(_hut().is_broken())
	await _ticks(3.0)
	_clock.restore()
	assert_eq(_said.keys(), [&"ostap_crack_01"] as Array[StringName])
	_assert_at_home("after a failure")
	var ahead: Vector3 = -player.global_basis.z
	assert_lt(rad_to_deg(ahead.angle_to((_dam() - player.global_position) * Vector3(1.0, 0.0, 1.0))), 5.0, "she looks at the dam")
