extends CharactersLevelTest
## The end of the silence in the whole level, with the real player at her keys: from the hole in the end wall
## into the water, to Hnat and out by his hand; from the upper door down the long ladder, or not at all; over
## the lowest tier; after a loaded game; and that nothing can happen to her on the way.

const SILENCE: StringName = QuestState.SILENCE
## In the corridor before the hall, where she hears nothing of it yet.
const IN_THE_TUNNEL: Vector3 = Vector3(-7.4, 3.1, -26.0)
const HOLE: Vector3 = Vector3(-7.4, 3.1, -23.2)
## Where the brickwork has been, and a step farther.
const IN_THE_OPENING: Vector3 = Vector3(-7.4, 3.1, -22.75)
## As near as she can stand to the thin brickwork while it is whole.
const BEFORE_THE_BRICKWORK: Vector3 = Vector3(-7.4, 3.1, -23.1)
## The free water along the end wall.
const ALONG_THE_WALL_Z: float = -20.7
const PLACE_BEFORE_TEOFILA: Vector3 = Vector3(3.6, MIDDLE_TIER_Y, 26.2)
const TAKES: StringName = &"hnat_rescue_01"
const TALK: Array[StringName] = [&"hnat_rescue_02", &"hnat_rescue_04", &"hnat_rescue_03"]
const OF_HNAT: Array[StringName] = [
	&"hnat_calls_01", &"hnat_calls_02", &"hnat_calls_03", TAKES, &"hnat_rescue_02", &"hnat_rescue_04", &"hnat_rescue_03"]

var rescue: Rescue
var hnat: Hnat
## Everything that anybody has said since the choice, also rumours and what she thinks.
var _said: Array[StringName] = []
var _took: Array[Rescue.How] = []


func before_each() -> void:
	super()
	_find_nodes()
	_clock.speed_up()
	await _clock.settle(get_tree())
	VoicePlayer.line_began.connect(_on_any_line)


func after_each() -> void:
	VoicePlayer.line_began.disconnect(_on_any_line)
	super()
	VoicePlayer.break_off_rumour()
	QuestState.start_level(Transform3D.IDENTITY)


func _find_nodes() -> void:
	rescue = level.get_node("Rescue")
	hnat = level.get_node("Characters/Hnat")
	_said.clear()
	_took.clear()
	rescue.took_her.connect(func(how: Rescue.How, _to: Transform3D) -> void: _took.append(how))


func _on_any_line(id: StringName) -> void:
	_said.append(id)


## She has turned the wheel, has said that the sluice is open, and comes into the hall. The water stands at its
## highest already.
func _after_the_silence(at: Vector3) -> void:
	player.place_at(IN_THE_TUNNEL)
	await wait_physics_frames(3)
	QuestState.begin_stage(QuestState.LAST_STAGE)
	WaterSystem.set_state_immediately(SURGE)
	assert_true(QuestState.choose(SILENCE))
	(level.find_child("ThinBrickwork", true, false) as ThinBrickwork)._skip()
	assert_lt(await _wait_for(QuestState.has_heard.bind(&"myroslava_silence_01"), 15.0), INF)
	assert_lt(await _wait_for(func() -> bool: return not VoicePlayer.is_talking(), 10.0), INF)
	# How he calls for help is in test_ostap_calls.gd.
	for line: StringName in OstapCalls.LINES:
		QuestState.hear(line)
	(level.get_node("OstapCalls") as OstapCalls).fall_silent()
	_said.clear()
	player.place_at(at, PI)
	await wait_physics_frames(5)


func _wait_for(condition: Callable, seconds: float) -> float:
	for tick: int in roundi(seconds * 60.0):
		if condition.call():
			return tick / 60.0
		await get_tree().physics_frame
	return INF


func _is_taken() -> bool:
	return not _took.is_empty()


## Until he has her: from the hole along the end wall. She is stopped on the last step, because he takes her.
func _swim_to_him() -> void:
	var result: WalkResult = await walker.walk([
		WalkStep.to(Vector3(-7.4, 1.3, ALONG_THE_WALL_Z)).at_any_height(),
		WalkStep.to(Vector3(0.0, 1.3, ALONG_THE_WALL_Z)).at_any_height(),
		WalkStep.to(rescue.get_place_in_water()).at_any_height().near(BALANCE.rescue_reach_m)])
	assert_true(result.is_ok(), result.describe())
	gut.p("%.1f s from the hole to him" % result.seconds)


## She stands before him, keys do nothing, he and the mark are before her eyes, he asks, and the level ends.
func _assert_he_asks_and_it_ends(how: Rescue.How) -> void:
	assert_eq(_took, [how] as Array[Rescue.How])
	Input.action_press("move_forward")
	var asks_after_s: float = await _wait_for(func() -> bool: return TALK[0] in _said, 10.0)
	assert_lt(asks_after_s, 6.0, "he asks soon")
	var place: Transform3D = (rescue.get_node("BesideHim") as Marker3D).global_transform
	assert_almost_eq(player.global_position, place.origin, Vector3.ONE * 0.02, "she stands before him")
	assert_almost_eq(_ground_below(player.global_position), player.global_position.y, 0.06, "on the deck")
	assert_eq(_touched(player.global_position, BODY_M - 0.02), PackedStringArray(), "and in nothing solid")
	assert_false(player.takes_keys())
	assert_between(_level_distance(player.global_position, hnat.global_position), 0.8, 1.6, "he is close, but not in her")
	await wait_physics_frames(roundi((Rescue.PULL_S - Rescue.STANDS_S) * 60.0))
	assert_eq(hnat.get_clip(), &"shine_talk")
	_assert_in_view(hnat.global_position + Vector3.UP * 1.6, "his face")
	_assert_in_view(hnat.mark.global_position, "the mark")
	var ends_after_s: float = await _wait_for(QuestState.is_ended, 30.0)
	Input.action_release("move_forward")
	assert_lt(ends_after_s, INF, "the level ends")
	assert_almost_eq(player.global_position, place.origin, Vector3.ONE * 0.02, "the keys do nothing")
	assert_eq(_said.slice(-TALK.size()), TALK)
	assert_eq(_said.filter(func(id: StringName) -> bool: return id not in OF_HNAT and not Lines.find(id).is_whisper), [] as Array[StringName], "nobody else speaks")


func _assert_in_view(place: Vector3, title: String) -> void:
	var camera: Camera3D = player.get_node("Camera")
	var on_screen: Vector2 = camera.unproject_position(place) / camera.get_viewport().get_visible_rect().size
	assert_false(camera.is_position_behind(place), title)
	assert_true(Rect2(0.05, 0.05, 0.9, 0.9).has_point(on_screen), "%s at %.2v" % [title, on_screen])


# The way through the tunnel


## Before the thin brickwork she sees nothing of him yet, so he does not see her either.
func test_he_is_silent_while_the_brickwork_stands() -> void:
	await _after_the_silence(BEFORE_THE_BRICKWORK)
	await _wait_for(func() -> bool: return false, 5.0)
	assert_eq(rescue.get_part(), Rescue.Part.WAITING)
	assert_eq(_said.filter(func(id: StringName) -> bool: return id in OF_HNAT), [] as Array[StringName])
	assert_false((player.get_node("Condition") as PlayerCondition).is_spared)
	player.place_at(IN_THE_OPENING, PI)
	await wait_physics_frames(5)
	assert_eq(rescue.get_part(), Rescue.Part.CALLING, "in the opening she sees his light")


func test_from_the_hole_to_him_and_out_by_his_hand() -> void:
	await _after_the_silence(HOLE)
	assert_true(hnat.is_shining(), "he holds the lantern up")
	assert_true(hnat.get_beam().is_visible_in_tree())
	await _swim_to_him()
	assert_eq(_said.slice(0, 1), [&"hnat_calls_01"] as Array[StringName])
	assert_true(_is_taken())
	var seen_s: float = await _wait_for(func() -> bool: return player.global_position.y > 3.0, 4.0)
	assert_between(seen_s, 1.0, 3.0, "how long he pulls")
	assert_eq(hnat.get_clip(), &"pull_out")
	assert_true(await _wait_for(func() -> bool: return TALK[0] in _said, 8.0) < INF)
	await _assert_he_asks_and_it_ends(Rescue.How.BY_THE_HAND)
	assert_eq(_said.count(TAKES), 1)


## Whoever just swims toward the light comes there too: over the wheel, which nobody sees below the water, and
## under the decks.
func test_straight_to_the_light_nothing_holds_her() -> void:
	await _after_the_silence(HOLE)
	var result: WalkResult = await walker.walk([
		WalkStep.to(Vector3(-7.4, 1.3, -21.4)).at_any_height(),
		WalkStep.to(hnat.global_position).at_any_height().near(0.7).within(15.0)])
	assert_true(result.is_ok(), result.describe())
	assert_true(_is_taken())


## From the opening she sees his lantern, and below the deck, where it is hidden, the marks in its light.
func test_nothing_stands_before_the_lantern_and_the_marks() -> void:
	await _after_the_silence(IN_THE_OPENING)
	# Whoever comes from the wheel is here later than that, see test_playthrough_silence.gd.
	await _wait_for(func() -> bool: return false, BALANCE.surge_bright_s + BALANCE.surge_failing_s)
	assert_almost_eq(_lantern_of_hnat().omni_range, hnat.raised_range_m, 0.01, "it shines as far as it can")
	assert_eq(_lamps_lost_to_lanterns(), PackedStringArray(), "and takes the place of no other lamp")
	_assert_free(Vector3(-7.4, 4.68, -22.5), hnat.get_beam().global_position, "the lantern from the opening")
	for x: float in [2.5, 3.5, 4.5]:
		_assert_free(Vector3(x, 2.65, -19.6), hnat.mark.global_position + Vector3(-0.05, -0.1, 0.0), "the marks from x = %.1f" % x)


func _lantern_of_hnat() -> OmniLight3D:
	return _lanterns().filter(func(lamp: OmniLight3D) -> bool: return hnat.is_ancestor_of(lamp))[0]


func _assert_free(from: Vector3, to: Vector3, title: String) -> void:
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, SOLID)
	assert_eq(player.get_world_3d().direct_space_state.intersect_ray(ray), {}, title)


## The cone goes with her, softly, and goes out when he has her. The light on the marks is there all the time,
## and does not fall on his own coat.
func test_the_cone_of_light_follows_her() -> void:
	await _after_the_silence(HOLE)
	for place: Vector3 in [Vector3(-7.4, 1.3, -20.8), Vector3(-2.0, 1.3, ALONG_THE_WALL_Z), Vector3(0.0, 1.3, -12.0)] as Array[Vector3]:
		player.place_at(place)
		var before: Vector3 = hnat.get_aim()
		await wait_physics_frames(2)
		assert_gt(hnat.get_aim().distance_to(player.get_eyes()), before.distance_to(player.get_eyes()) * 0.5, "it does not jump")
		await wait_physics_frames(180)
		assert_lt(hnat.get_aim().distance_to(player.get_eyes()), 0.3, "it is on her at %.1v" % place)
	var on_marks: SpotLight3D = hnat.get_node("OnMarks")
	for has_her: bool in [false, true]:
		assert_true(on_marks.is_visible_in_tree())
		assert_gt((-on_marks.global_basis.z).dot(on_marks.global_position.direction_to(hnat.mark.global_position)), 0.999)
		assert_gt(_level_distance(on_marks.global_position, hnat.global_position), 0.45, "it begins beside him")
		if not has_her:
			assert_gt(hnat.get_beam().light_energy, 10.0)
			player.place_at(rescue.get_place_in_water() + Vector3.DOWN * 1.2)
			await _wait_for(func() -> bool: return TALK[0] in _said, 10.0)
			await wait_physics_frames(roundi(hnat.settles_s * 60.0))
	assert_almost_eq(hnat.get_beam().light_energy, 0.0, 0.01, "nothing blinds her")


func test_nothing_can_happen_to_her() -> void:
	await _after_the_silence(HOLE)
	player.place_at(Vector3(-7.4, 1.3, -20.8))
	await wait_physics_frames(5)
	var her: Target = player.get_target_body()
	watch_signals(player)
	assert_null(Target.find_player(get_tree()), "nobody notices her")
	for blow: int in 5:
		her.hit(Vector3(0.0, 1.0, 0.0))
	await wait_physics_frames(30)
	assert_signal_not_emitted(player, "player_failed")
	# Under a deck, longer than any air lasts.
	var condition: PlayerCondition = player.get_node("Condition")
	player.set_physics_process(false)
	player.global_position = Vector3(-4.0, -1.0, -10.0)
	await _wait_for(func() -> bool: return false, BALANCE.air_s + 5.0)
	player.set_physics_process(true)
	assert_signal_not_emitted(player, "player_failed")
	assert_true(condition.is_spared)


func test_whoever_stays_in_the_water_comes_to_him_through_the_dark() -> void:
	await _after_the_silence(HOLE)
	player.place_at(Vector3(-6.0, 1.3, -12.0))
	var taken_s: float = await _wait_for(_is_taken, BALANCE.rescue_latest_s + 5.0)
	assert_almost_eq(taken_s, BALANCE.rescue_latest_s + Rescue.DARKENS_S, 0.5)
	await _assert_he_asks_and_it_ends(Rescue.How.IN_THE_DARK)
	assert_does_not_have(_said, TAKES)


## Out of the water she can climb onto the lifted lowest tier, and walk to him there.
func test_over_the_lowest_tier_she_comes_to_him_on_foot() -> void:
	await _after_the_silence(HOLE)
	var deck_y: float = (rescue.get_node("BesideHim") as Marker3D).global_position.y
	player.place_at(Vector3(2.8, deck_y, -10.0))
	await wait_physics_frames(10)
	assert_eq(player.get_motion(), Player.Motion.WALK)
	var result: WalkResult = await walker.walk([
		WalkStep.to(Vector3(2.8, deck_y, -19.4)),
		WalkStep.to((rescue.get_node("BesideHim") as Marker3D).global_position).near(BALANCE.rescue_reach_m)])
	assert_true(result.is_ok(), result.describe())
	await wait_physics_frames(3)
	await _assert_he_asks_and_it_ends(Rescue.How.ON_FOOT)
	assert_does_not_have(_said, TAKES)


# The way by the stairs


## By the upper door. In a surge no stairs lead from the middle tier to him.
func test_whoever_stays_up_on_the_tiers_comes_to_him_soon() -> void:
	await _after_the_silence(Vector3(2.7, MIDDLE_TIER_Y, -21.4))
	var taken_s: float = await _wait_for(_is_taken, BALANCE.rescue_from_above_s + 8.0)
	assert_between(taken_s, BALANCE.rescue_from_above_s, BALANCE.rescue_from_above_s + 6.0)
	assert_eq(_said.slice(0, 2), [&"hnat_calls_01", &"hnat_calls_02"] as Array[StringName], "he calls up to her")
	await _assert_he_asks_and_it_ends(Rescue.How.IN_THE_DARK)


## Over the bridge, down the long ladder beside the end wall, and through the water: longer than she may
## stand about up there, but every step brings her nearer.
func test_whoever_follows_the_call_from_the_upper_door_is_not_cut_off() -> void:
	await _after_the_silence(Vector3(2.7, MIDDLE_TIER_Y, -21.4))
	var result: WalkResult = await walker.walk([
		WalkStep.to(Vector3(2.7, MIDDLE_TIER_Y, -11.0)), WalkStep.to(Vector3(-2.7, MIDDLE_TIER_Y, -11.0)),
		WalkStep.to(Vector3(-2.7, MIDDLE_TIER_Y, -19.5)), WalkStep.climb_down(rungs(FAR_LONG_LADDER)),
		WalkStep.to(Vector3(0.0, 1.3, ALONG_THE_WALL_Z)).at_any_height(),
		WalkStep.to(rescue.get_place_in_water()).at_any_height().near(BALANCE.rescue_reach_m)])
	assert_true(result.is_ok(), result.describe())
	gut.p("%.1f s from the upper door to him" % result.seconds)
	assert_gt(result.seconds, BALANCE.rescue_from_above_s)
	await _assert_he_asks_and_it_ends(Rescue.How.BY_THE_HAND)


## Up there she can still speak with the others, who say what they say in any surge.
func test_up_on_the_tiers_she_can_speak_with_teofila() -> void:
	await _after_the_silence(Vector3(2.7, MIDDLE_TIER_Y, -21.4))
	player.place_at(PLACE_BEFORE_TEOFILA)
	await _wait_for(func() -> bool: return not VoicePlayer.is_talking(), 8.0)
	var result: WalkResult = await walker.walk([_talk_to("Teofila")])
	assert_true(result.is_ok(), result.describe())
	await wait_physics_frames(30)
	assert_has(_said, &"teofila_surge_01")
	await _wait_for(_is_taken, 60.0)
	assert_eq(_took, [Rescue.How.IN_THE_DARK] as Array[Rescue.How], "and then she comes to him")


# Loaded games, and back to the checkpoint


## The file puts her at the beginning of the long tunnel. A file that has her in the hall already, up or down,
## leads to him in the same way.
func test_a_loaded_game_leads_to_him(at: Array = use_parameters([[], [Vector3(-7.0, 1.3, -15.0)], [Vector3(2.7, MIDDLE_TIER_Y, -15.0)]])) -> void:
	var save: SaveGame = SaveGame.new()
	save.stage = QuestState.LAST_STAGE
	save.water = SURGE
	save.choice = SILENCE
	save.facts_known = [QuestState.CHOICE_FACTS[SILENCE]]
	save.things_taken = [SaveGame.name_of(level.find_child("ThinBrickwork", true, false) as ThinBrickwork)]
	QuestState._to_load = save
	player.free()
	level.free()
	level = add_child_autofree(LEVEL.instantiate())
	player = add_child_autofree(PLAYER.instantiate())
	walker = add_child_autofree(ScriptedWalker.new(player))
	await wait_physics_frames(5)
	_find_nodes()
	assert_eq(QuestState.get_choice(), SILENCE)
	assert_true(hnat.is_shining(), "he is there")
	if at.is_empty():
		assert_eq(rescue.get_part(), Rescue.Part.WAITING, "she is in the tunnel")
		await _wait_for(func() -> bool: return false, BALANCE.rescue_latest_s + 5.0)
		assert_eq(rescue.get_part(), Rescue.Part.WAITING, "for as long as she likes")
		assert_eq(_said, OstapCalls.LINES, "meanwhile Ostap calls")
		_said.clear()
		player.place_at(HOLE, PI)
		await _swim_to_him()
		await _assert_he_asks_and_it_ends(Rescue.How.BY_THE_HAND)
	else:
		player.place_at(at[0] as Vector3)
		await _wait_for(_is_taken, BALANCE.rescue_latest_s + 5.0)
		await _assert_he_asks_and_it_ends(Rescue.How.IN_THE_DARK)


## From the pause menu, before he has her and while he speaks.
func test_back_at_the_checkpoint_she_has_her_keys_again(talks: bool = use_parameters([false, true])) -> void:
	await _after_the_silence(HOLE)
	player.place_at(Vector3(-7.4, 1.3, -20.8))
	await wait_physics_frames(10)
	if talks:
		player.place_at(rescue.get_place_in_water() + Vector3.DOWN * 1.2)
		await _wait_for(func() -> bool: return TALK[0] in _said, 10.0)
		assert_false(player.takes_keys())
	QuestState.report_failure(&"restart")
	await wait_physics_frames(3)
	assert_true(player.takes_keys())
	assert_not_null(Target.find_player(get_tree()), "she can be noticed again")
	assert_false((player.get_node("Condition") as PlayerCondition).is_spared)
	assert_eq(rescue.get_part(), Rescue.Part.WAITING)
	assert_false(VoicePlayer.is_talking(), "he is silent")
	assert_true(hnat.is_shining())
	assert_eq(hnat.get_clip(), &"shine_wave")
	player.place_at(HOLE, PI)
	_took.clear()
	_said.clear()
	await _swim_to_him()
	await _assert_he_asks_and_it_ends(Rescue.How.BY_THE_HAND)


# The final shots


func test_in_the_final_shots_he_is_on_the_quay_with_the_lantern_at_his_belt() -> void:
	var light: OmniLight3D = _lantern_of_hnat()
	var at_belt: Vector3 = light.position
	await _after_the_silence(HOLE)
	assert_ne(light.position, at_belt)
	player.place_at(rescue.get_place_in_water() + Vector3.DOWN * 1.2)
	await _wait_for(QuestState.is_ended, 40.0)
	assert_true(QuestState.is_ended())
	WaterSystem.set_state_immediately(WORKING)
	await wait_physics_frames(3)
	assert_almost_eq(hnat.global_position, Vector3(-3.75, QUAY_Y, -19.0), Vector3.ONE * 0.01)
	assert_false(hnat.is_shining())
	assert_false(hnat.get_beam().visible)
	assert_false((hnat.get_node("OnMarks") as SpotLight3D).visible)
	assert_eq(light.position, at_belt)
	assert_false(hnat.get_clip() in [&"shine_wave", &"shine_talk", &"shine_call", &"pull_out"], "as on any other day")


## With the keys for checking the water can stand at the working level before the end. Then it does not change again.
func test_he_is_back_on_the_quay_also_if_the_water_has_gone_before() -> void:
	await _after_the_silence(HOLE)
	WaterSystem.set_state_immediately(WORKING)
	await wait_physics_frames(2)
	assert_true(hnat.is_shining())
	QuestState.end_level()
	await wait_physics_frames(3)
	assert_almost_eq(hnat.global_position, Vector3(-3.75, QUAY_Y, -19.0), Vector3.ONE * 0.01)
	assert_false(hnat.is_shining())


## The chinks of the door at the upper walkway glow like the lamp of the hall behind it, not like his lantern, which
## is nearer.
func test_the_door_of_the_walkway_does_not_take_his_lantern_for_its_lamp() -> void:
	await _after_the_silence(HOLE)
	var door: OneWayDoor = level.find_children("*", "OneWayDoor", true, false)[0]
	var lamp: OmniLight3D = door._find_lamp()
	assert_ne(lamp, _lantern_of_hnat())
	assert_true(lamp.get_parent() is StationLamp, "a lamp of the hall: %s" % lamp.get_path())
	assert_lt(lamp.global_position.distance_to(door.global_position), 8.0)
