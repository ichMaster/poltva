extends CharactersLevelTest
## Where the named characters are in the level after the choice, how Ostap gets out of the sluice
## hall on foot, and that a failure, a loaded game and the final shot leave everybody where the
## choice has put them.

const TRUTH: StringName = QuestState.TRUTH
const SILENCE: StringName = QuestState.SILENCE
const CHOICES: Array[StringName] = [TRUTH, SILENCE]
## Where she stands when she rings the bell.
const AT_HANDLE: Vector3 = Vector3(4.6, PLATFORM_Y, -83.0)
## What each choice leaves behind: who, the zone, and the middle of the free way beside them.
const PLACES: Dictionary[StringName, Array] = {
	TRUTH: [
		["Teofila", 3, Vector3(2.5, MIDDLE_TIER_Y, -14.1)],
		["Hnat", 3, Vector3(2.5, MIDDLE_TIER_Y, -17.6)],
		["Yurchyk", 3, Vector3(2.8, MIDDLE_TIER_Y, 16.6)],
		["Ostap", 3, Vector3(2.38, MIDDLE_TIER_Y, -13.1)],
		["Sych", 3, Vector3(-5.85, MIDDLE_TIER_Y, 19.2)],
	],
	SILENCE: [
		# The basket stands between her and the way.
		["Teofila", 3, Vector3(2.7, MIDDLE_TIER_Y, -20.5)],
		["Hnat", 3, Vector3(-2.8, MIDDLE_TIER_Y, -19.8)],
		["Yurchyk", 3, Vector3(2.8, MIDDLE_TIER_Y, 16.6)],
		["Sych", 3, Vector3(-5.85, MIDDLE_TIER_Y, 19.2)],
	],
}


func after_each() -> void:
	super()
	QuestState.start_level(Transform3D.IDENTITY)


## The level and the player as the app makes them.
func _load_again() -> void:
	player.free()
	level.free()
	level = add_child_autofree(LEVEL.instantiate())
	player = add_child_autofree(PLAYER.instantiate())
	await wait_physics_frames(2)


## There is one choice in each level.
func _have_a_level_without_a_choice() -> void:
	if not QuestState.get_choice().is_empty():
		QuestState.prepare_new_game()
		await _load_again()


## The dam cracks, the water rises, and she decides so many seconds later.
func _choose(choice: StringName, after_s: float) -> void:
	QuestState.begin_stage(QuestState.LAST_STAGE)
	WaterSystem.request_state(SURGE)
	await wait_physics_frames(roundi(after_s * 60.0))
	assert_true(QuestState.choose(choice))


## As after a failure: everybody is there at once.
func _choose_and_fail(choice: StringName) -> void:
	await _choose(choice, 0.1)
	QuestState.report_failure(&"drowned")
	await wait_physics_frames(2)


func _place_of(character_name: String, choice: StringName) -> Vector3:
	var character: Character = _find(character_name)
	return (character.after_truth if choice == TRUTH else character.after_silence).global_position


func _assert_at_places(choice: StringName, title: String) -> void:
	assert_eq(_find("Teofila").global_position, _place_of("Teofila", choice), "Teofila, %s" % title)
	if choice == TRUTH:
		assert_eq(_find("Ostap").global_position, _place_of("Ostap", choice), "Ostap, %s" % title)
	_assert_ostap_is_gone(choice == SILENCE, title)
	var hnat: Character = _find("Hnat")
	var of_hnat: Vector3 = _place_of("Hnat", TRUTH) if choice == TRUTH else hnat.way[-1].global_position
	assert_eq(hnat.global_position, of_hnat, "Hnat, %s" % title)
	for character: Character in _all():
		assert_false(character.is_on_the_way(), "%s, %s" % [character.name, title])
	var basket: Node3D = level.get_node("Characters").find_child("Basket", true, false)
	assert_eq(basket.is_visible_in_tree(), choice == SILENCE, "the basket, %s" % title)


## Nothing is left of him in the level: no figure, no light, nobody to talk to.
func _assert_ostap_is_gone(is_gone: bool, title: String) -> void:
	var ostap: Ostap = _find("Ostap") as Ostap
	assert_eq(ostap.is_gone(), is_gone, "gone, %s" % title)
	assert_eq(ostap.is_visible_in_tree(), not is_gone, "seen, %s" % title)
	assert_eq(ostap in _all(), not is_gone, "among the characters, %s" % title)
	if is_gone:
		assert_false(ostap.can_talk(), title)
		assert_false((ostap.get_node("Interactable") as Interactable).enabled, title)


# Places


func test_the_places_are_dry_and_beside_the_way() -> void:
	var places: Array[CrowdSchedule.Place] = CrowdSchedule.new().get_places()
	for choice: StringName in CHOICES:
		await _have_a_level_without_a_choice()
		await _choose_and_fail(choice)
		_assert_at_places(choice, choice)
		for place: Array in PLACES[choice]:
			var character: Character = _find(place[0] as String)
			var name_of: String = "%s after %s" % [place[0], choice]
			var feet: Vector3 = character.global_position
			assert_gt(feet.y, WaterSystem.get_height_at(feet) + 0.1, "%s is dry" % name_of)
			assert_almost_eq(_ground_below(feet), feet.y, 0.05, "%s stands on the ground" % name_of)
			assert_eq(_touched(feet, BODY_M - 0.02), PackedStringArray(), "%s is in nothing solid" % name_of)
			assert_eq(Zone.number_at(get_tree(), feet), place[1] as int, "the zone of %s" % name_of)
			var free: Vector3 = place[2]
			assert_eq(_touched(free, FREE_M * 0.5), PackedStringArray(), "free beside %s" % name_of)
			assert_gt(_level_distance(free, feet), FREE_M * 0.5 + BODY_M, "%s leaves the way free" % name_of)
			for thing: CrowdSchedule.Place in places:
				if absf(thing.position.y - feet.y) < 1.5 and _level_distance(thing.position, feet) < FREE_M:
					fail_test("%s stands at the place %s" % [name_of, thing.id])
			for shelter: Vector3 in CrowdWays.get_shelters(SURGE):
				if shelter.distance_to(feet) < FREE_M:
					fail_test("%s stands where somebody waits for the water to fall, at %.1v" % [name_of, shelter])
		assert_eq(_lanterns().size(), 1 if choice == TRUTH else 2, "Hnat has lost his with his office, and Ostap's is under water")
		assert_eq(_lamps_lost_to_lanterns(), PackedStringArray(), "the light after %s" % choice)


## It stands on the floor beside her, and nobody stumbles over it.
func test_the_basket_leaves_the_way_from_the_door_free() -> void:
	await _choose_and_fail(SILENCE)
	var basket: Node3D = level.get_node("Characters").find_child("Basket", true, false)
	var box: AABB
	for node: Node in basket.find_children("*", "MeshInstance3D", true, false):
		var part: MeshInstance3D = node as MeshInstance3D
		var part_box: AABB = part.global_transform * part.get_aabb()
		box = part_box if not box.has_volume() else box.merge(part_box)
	assert_almost_eq(box.position.y, _ground_below(box.get_center()), 0.02, "on the floor")
	assert_lt(_level_distance(box.get_center(), _find("Teofila").global_position), 0.8, "beside her")
	assert_gt(box.position.x, 2.7 + FREE_M * 0.5, "beside the way")
	assert_between(box.size.y, 0.25, 0.7, "as big as a basket")
	assert_eq(basket.find_children("*", "CollisionObject3D", true, false).size(), 0)


# On foot


## From the door she passes everybody, and each of them tells how it ended.
func test_from_the_door_past_everybody_after_the_truth() -> void:
	await _choose_and_fail(TRUTH)
	var ways: Array[WalkStep] = [
		WalkStep.to(Vector3(2.7, MIDDLE_TIER_Y, -20.0)),
		WalkStep.to(Vector3(2.5, MIDDLE_TIER_Y, -18.6)), _silence(), _talk_to("Hnat"), _silence(),
		WalkStep.to(Vector3(2.5, MIDDLE_TIER_Y, -15.0)), _talk_to("Teofila"), _silence(),
		_talk_to("Ostap"), _silence(),
		WalkStep.to(Vector3(2.5, MIDDLE_TIER_Y, -9.0))]
	await _walk_past(ways, [&"hnat_truth", &"teofila_truth", &"ostap_truth"])


func test_from_the_door_past_teofila_after_the_silence() -> void:
	await _choose_and_fail(SILENCE)
	var ways: Array[WalkStep] = [
		WalkStep.to(Vector3(2.7, MIDDLE_TIER_Y, -21.4)), _silence(), _talk_to("Teofila"), _silence(),
		# Soon after she has been told how it ended the final shot begins.
		WalkStep.to(Vector3(2.7, MIDDLE_TIER_Y, -16.0))]
	await _walk_past(ways, [&"teofila_silence"])


## The door is open: she has come through it.
func _walk_past(route: Array[WalkStep], talks: Array[StringName]) -> void:
	player.place_at(Vector3(2.7, MIDDLE_TIER_Y, -22.0))
	_heard.clear()
	var result: WalkResult = await walker.walk(route)
	assert_true(result.is_ok(), result.describe())
	var lines: Array[StringName] = []
	for id: StringName in talks:
		lines.append_array(Talks.find(id).lines)
	assert_eq(_heard, lines)


## She stands at the gates. He lights his lantern, comes to the edge and follows her with his eyes until
## the lantern at his belt goes out under water. Then he is gone as soon as she does not look there.
## Nobody can talk to him any more.
func test_ostap_stays_behind_and_his_lantern_goes_out() -> void:
	player.place_at(Vector3(4.6, PLATFORM_Y, -91.0))
	_clock.speed_up()
	await _choose(SILENCE, 30.0)
	var ostap: Ostap = _find("Ostap") as Ostap
	assert_eq(_lantern_of(ostap), null, "he has none before")
	assert_false(ostap.can_talk(), "no talk any more")
	await wait_physics_frames(60 * 10)
	assert_almost_eq(ostap.global_position, _place_of("Ostap", SILENCE), Vector3.ONE * 0.01)
	assert_between(ostap.global_position.x, -6.5, -3.5, "on the part of the gangway that is left")
	assert_not_null(_lantern_of(ostap), "it is seen where he stands")
	for z: float in [-91.0, -84.0] as Array[float]:
		player.place_at(Vector3(4.6, PLATFORM_Y, z))
		await wait_physics_frames(90)
		var to_her: Vector3 = player.global_position - ostap.global_position
		to_her.y = 0.0
		assert_gt(-ostap.get_figure().global_basis.z.normalized().dot(to_her.normalized()), 0.99, "he looks at her at z %.0f" % z)
	_look_at(ostap)
	var out_at_m: float = 0.0
	for tick: int in 60 * 60:
		await get_tree().physics_frame
		_look_at(ostap)
		var deep_m: float = WaterSystem.get_height_at(ostap.global_position) - ostap.global_position.y
		if _lantern_of(ostap) == null:
			out_at_m = deep_m
			break
		assert_false(ostap.is_gone())
	gut.p("the lantern goes out when the water is %.2f m deep at him" % out_at_m)
	assert_between(out_at_m, 0.6, 1.1, "at his belt")
	await wait_physics_frames(30)
	assert_false(ostap.is_gone(), "not while she looks")
	for tick: int in 60 * 8:
		if ostap.is_talking():
			await get_tree().physics_frame
	assert_false(ostap.is_talking(), "the last words come to their end")
	player.turn_to(0.0)
	await wait_physics_frames(3)
	_clock.restore()
	_assert_ostap_is_gone(true, "when she looks away")


## His last words come over the water by themselves, although she is far away and holds a weapon: both talks
## in their order, each once, and to their end. She stands at the wheel or at the foot of the stairs.
func test_ostap_calls_his_last_words_across_the_water(place: Vector3 = use_parameters([
		Vector3(4.6, PLATFORM_Y, -86.4), Vector3(4.8, PLATFORM_Y, -78.0)])) -> void:
	await _have_a_level_without_a_choice()
	player.place_at(place)
	var heard: Array[StringName] = []
	var note: Callable = func(line: StringName) -> void: heard.append(line)
	VoicePlayer.line_began.connect(note)
	_clock.speed_up()
	await _choose(SILENCE, 20.0)
	heard.clear()
	player.get_target_body().holds_weapon = true
	var ostap: Ostap = _find("Ostap") as Ostap
	var words: Array[StringName] = [&"ostap_silence_01", &"myroslava_silence_01"]
	words.append_array(Talks.find(&"ostap_surge_1").lines + Talks.find(&"ostap_surge_2").lines)
	assert_eq(words.size(), 7)
	var burns_s: float = 0.0
	var told_s: float = 0.0
	var last_began_s: float = 0.0
	for tick: int in 60 * 70:
		await get_tree().physics_frame
		if _lantern_of(ostap) != null:
			burns_s = tick / 60.0
		if ostap.is_talking():
			told_s = tick / 60.0
			if heard.size() < words.size():
				last_began_s = told_s
			assert_gt(player.global_position.distance_to(ostap.global_position), BALANCE.talk_ends_at_m)
		if ostap.is_gone():
			break
	_clock.restore()
	VoicePlayer.line_began.disconnect(note)
	gut.p("his last word ends after %.2f s, the lantern goes out after %.2f s" % [told_s, burns_s])
	assert_eq(heard, words)
	var last_word: AudioStream = load(Lines.find(words[-1]).audio)
	assert_gt(told_s - last_began_s, last_word.get_length(), "the last one is said to its end")
	assert_almost_eq(told_s, burns_s, 3.0, "the water ends it")
	assert_true(ostap.is_gone())


## Up on the landing they do not see each other any more.
func test_he_does_not_call_after_her_when_she_is_gone() -> void:
	await _have_a_level_without_a_choice()
	player.place_at(Vector3(4.6, PLATFORM_Y, -91.0))
	_clock.speed_up()
	await _choose(SILENCE, 20.0)
	player.place_at(Vector3(4.1, 5.6, -71.0))
	var ostap: Ostap = _find("Ostap") as Ostap
	while not ostap.is_gone():
		assert_false(ostap.is_talking())
		await get_tree().physics_frame
	_clock.restore()


## Whoever goes on looking sees nothing but the dark: at the latest he is gone when the water closes
## over him.
func test_ostap_is_gone_at_the_latest_when_the_water_closes_over_him() -> void:
	player.place_at(Vector3(4.6, PLATFORM_Y, -91.0))
	_clock.speed_up()
	await _choose(SILENCE, 38.0)
	var ostap: Ostap = _find("Ostap") as Ostap
	var deepest_m: float = 0.0
	for tick: int in 60 * 70:
		await get_tree().physics_frame
		_look_at(ostap)
		if ostap.is_gone():
			break
		deepest_m = maxf(deepest_m, WaterSystem.get_height_at(ostap.global_position) - ostap.global_position.y)
	_clock.restore()
	_assert_ostap_is_gone(true, "the hall is full")
	assert_between(deepest_m, 1.2, 1.9)


func _look_at(ostap: Ostap) -> void:
	var way: Vector3 = ostap.global_position + Vector3.UP - player.get_eyes()
	player.turn_to(atan2(-way.x, -way.z), atan2(way.y, Vector2(way.x, way.z).length()))


## The light of his lantern, or null if it does not shine.
func _lantern_of(ostap: Ostap) -> OmniLight3D:
	for node: Node in ostap.find_children("*", "OmniLight3D", true, false):
		if (node as OmniLight3D).is_visible_in_tree():
			return node as OmniLight3D
	return null


# Ostap's way out


## What has gone wrong while he goes, and when he was there.
class Watch:
	var problems: PackedStringArray = []
	var arrived_s: float = INF
	var nearest_to_her: float = INF


## Follows him until he is there, but not longer than so many seconds after the choice.
func _follow_ostap(within_s: float) -> Watch:
	var ostap: Character = _find("Ostap")
	var watch: Watch = Watch.new()
	for tick: int in roundi(within_s * 60.0):
		await get_tree().physics_frame
		var feet: Vector3 = ostap.global_position
		watch.nearest_to_her = minf(watch.nearest_to_her, feet.distance_to(player.global_position))
		if feet.y < WaterSystem.get_height_at(feet) - 0.01:
			watch.problems.append("in the water at %.2v" % feet)
		if feet == _place_of("Ostap", TRUTH):
			watch.arrived_s = tick / 60.0
			return watch
		if tick % 4 != 0:
			continue
		if ostap.get_clip() != &"climb" and absf(_ground_below(feet) - feet.y) > 0.1 and not _is_beside_rungs(feet):
			watch.problems.append("not on the ground at %.2v" % feet)
		var touched: PackedStringArray = _touched(feet, 0.2)
		if not touched.is_empty():
			watch.problems.append("in %s at %.2v" % [touched, feet])
	watch.problems.append("still at %.2v" % ostap.global_position)
	return watch


## She decides at once, while he still stands in his room, and stays on the platform.
func test_ostap_finds_his_way_out_alone() -> void:
	player.place_at(AT_HANDLE)
	var door: OneWayDoor = level.find_child("DoorToHall", true, false) as OneWayDoor
	_clock.speed_up()
	await _choose(TRUTH, 3.0)
	assert_eq(Vector3i(_find("Ostap").global_position), Vector3i(-8, 3, -93), "he is in his room")
	assert_false(door.is_open())
	var watch: Watch = await _follow_ostap(90.0)
	_clock.restore()
	assert_eq(watch.problems, PackedStringArray())
	assert_true(door.is_open(), "he has opened the door")
	gut.p("he was there %.1f s after the choice" % watch.arrived_s)
	await wait_physics_frames(2)
	_assert_at_places(TRUTH, "after his way")


## She runs back to the hall at once, and he comes after her.
func test_ostap_comes_after_her_through_the_open_door() -> void:
	player.place_at(AT_HANDLE)
	_clock.speed_up()
	await _choose(TRUTH, 36.0)
	assert_false(_find("Ostap").is_on_the_way(), "he is in his room")
	var result: WalkResult = await walker.walk(platform_to_hall())
	assert_true(result.is_ok(), result.describe())
	_clock.speed_up()
	var watch: Watch = await _follow_ostap(90.0)
	_clock.restore()
	assert_eq(watch.problems, PackedStringArray())
	gut.p("she needed %.1f s, and he came %.1f s after her" % [result.seconds, watch.arrived_s])


## In the doorway, on the ramp and on the walkway she stands in the middle of his way.
func test_ostap_gets_past_her_wherever_she_stands() -> void:
	await _choose(TRUTH, 0.1)
	var ostap: Character = _find("Ostap")
	_clock.speed_up()
	for place: Vector3 in [
			Vector3(5.4, PLATFORM_Y, -88.0), Vector3(4.1, 4.25, -74.67), Vector3(2.7, MIDDLE_TIER_Y, -45.0),
			Vector3(2.7, MIDDLE_TIER_Y, -23.0)] as Array[Vector3]:
		player.place_at(place)
		if place.z == -23.0:
			(level.find_child("DoorToHall", true, false) as OneWayDoor).open()
		var nearest: float = INF
		for tick: int in 60 * 60:
			await get_tree().physics_frame
			nearest = minf(nearest, ostap.global_position.distance_to(player.global_position))
			if ostap.global_position.z > place.z + 1.0:
				break
		assert_gt(ostap.global_position.z, place.z + 0.99, "he has passed her at %.1v" % place)
		assert_gt(nearest, 0.35, "not through her at %.1v" % place)
	_clock.restore()


## She catches up with him on the upper walkway and is in the hall before him.
func test_she_can_overtake_ostap_on_the_walkway() -> void:
	await _choose(TRUTH, 0.1)
	var ostap: Character = _find("Ostap")
	_clock.speed_up()
	for tick: int in 60 * 60:
		if ostap.global_position.z > -62.0:
			break
		await get_tree().physics_frame
	(level.find_child("DoorToHall", true, false) as OneWayDoor).open()
	player.place_at(Vector3(2.7, MIDDLE_TIER_Y, -64.5))
	var result: WalkResult = await walker.walk([
		WalkStep.run_to(Vector3(2.7, MIDDLE_TIER_Y, -24.0)), WalkStep.run_to(Vector3(2.7, MIDDLE_TIER_Y, -20.0))] as Array[WalkStep])
	assert_true(result.is_ok(), result.describe())
	assert_lt(ostap.global_position.z, -26.0, "he is behind her")


# What stays


## She fails while he is on his way, or right after the choice.
func test_a_failure_after_the_choice_puts_everybody_to_the_end() -> void:
	const WAITS_S: Dictionary[StringName, float] = {TRUTH: 25.0, SILENCE: 0.5}
	for choice: StringName in CHOICES:
		await _have_a_level_without_a_choice()
		_clock.speed_up()
		await _choose(choice, 0.1)
		await wait_physics_frames(roundi(WAITS_S[choice] * 60.0))
		QuestState.report_failure(&"drowned")
		await wait_physics_frames(2)
		_clock.restore()
		_assert_at_places(choice, "%s, a failure after %.1f s" % [choice, WAITS_S[choice]])
	# Another ring and a new beginning of his line change nothing any more.
	VoicePlayer.play(&"ostap_truth_01", _find("Ostap"))
	await wait_physics_frames(60)
	_assert_at_places(SILENCE, "later")


func test_a_loaded_game_has_everybody_at_the_end() -> void:
	for choice: StringName in CHOICES:
		var save: SaveGame = SaveGame.new()
		save.stage = QuestState.LAST_STAGE
		save.water = SURGE
		save.choice = choice
		save.facts_known = [QuestState.CHOICE_FACTS[choice]]
		QuestState._to_load = save
		await _load_again()
		assert_eq(QuestState.get_choice(), choice)
		_assert_at_places(choice, "%s, loaded" % choice)


## The choice of the game before is still there while the level is being made.
func test_a_new_game_knows_nothing_of_the_last_choice() -> void:
	await _choose_and_fail(TRUTH)
	QuestState.prepare_new_game()
	await _load_again()
	assert_eq(QuestState.get_choice(), &"")
	assert_eq(_find("Teofila").global_position, Vector3(4.5, MIDDLE_TIER_Y, 27.0))
	assert_almost_eq(_find("Hnat").global_position.y, QUAY_Y, 0.01)
	assert_almost_eq(_find("Ostap").global_position, Vector3(-8.6, PLATFORM_Y, -93.6), Vector3.ONE * 0.01)


## The picture is dark while the water goes back at once.
func test_in_the_final_shot_they_stay_and_only_hnat_goes_down() -> void:
	for choice: StringName in CHOICES:
		await _have_a_level_without_a_choice()
		await _choose_and_fail(choice)
		QuestState.end_level()
		WaterSystem.set_state_immediately(WORKING)
		await wait_physics_frames(2)
		assert_eq(_find("Teofila").global_position, _place_of("Teofila", choice), "Teofila after %s" % choice)
		_assert_ostap_is_gone(choice == SILENCE, "%s, in the final shot" % choice)
		if choice == TRUTH:
			assert_eq(_find("Ostap").global_position, _place_of("Ostap", TRUTH), "Ostap")
			assert_eq(_find("Hnat").global_position, _place_of("Hnat", TRUTH))
		else:
			assert_almost_eq(_find("Hnat").global_position, Vector3(-3.75, QUAY_Y, -19.0), Vector3.ONE * 0.01, "on the quay again")
		for character: Character in _all():
			assert_false(character.can_talk(), "%s after %s" % [character.name, choice])
