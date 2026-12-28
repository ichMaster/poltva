extends GutTest
## Sych, who sells maps in the dark corner beside the mouth of the tunnel: how he calls her, what he
## sells and says, and where he is in each state of the water. Alone in a small place, and in the
## level with its ways.

const CALL: StringName = &"sych_call_01"
const CALL_AGAIN: StringName = &"sych_call_02"
const SELLS: StringName = &"sych_sells_maps"
const HIDES: StringName = &"sych_hides_the_tunnels"


class TestAlone:
	extends PlayerTest

	const SYCH: PackedScene = preload("res://actors/characters/sych.tscn")
	const TEOFILA: PackedScene = preload("res://actors/characters/teofila.tscn")
	const OF_OTHERS: StringName = &"teofila_bell_01"
	const FAR_M: float = 20.0
	## Near enough for the first call, and too far for a conversation.
	const NEAR_M: float = 7.0

	var sych: Sych
	var purse: PlayerPurse
	## All lines that began, in order, and those that are over.
	var _heard: Array[StringName] = []
	var _ended: Array[StringName] = []

	func before_each() -> void:
		add_block(Vector3.ZERO, Vector3(80.0, 0.5, 80.0))
		_heard.clear()
		_ended.clear()
		VoicePlayer.line_began.connect(_on_line_began)
		VoicePlayer.line_ended.connect(_on_line_ended)
		sych = SYCH.instantiate()
		# He looks to where she comes from, which is +z.
		sych.rotation.y = PI
		add_child_autofree(sych)
		await start_at(Vector3(0.0, 0.0, FAR_M))
		purse = player.get_node("Purse")

	func after_each() -> void:
		VoicePlayer.line_began.disconnect(_on_line_began)
		VoicePlayer.line_ended.disconnect(_on_line_ended)
		VoicePlayer.break_off()
		VoicePlayer.break_off_rumour()
		super()
		QuestState.start_level(Transform3D.IDENTITY)

	func _on_line_began(id: StringName) -> void:
		_heard.append(id)

	func _on_line_ended(id: StringName) -> void:
		_ended.append(id)

	## He neither speaks nor waits for his turn until this line is over, and calls her right after it.
	func _assert_calls_after(line: StringName) -> void:
		var spoke_too_soon: bool = false
		while not line in _ended:
			spoke_too_soon = spoke_too_soon or sych.is_talking()
			await ticks(1)
		assert_false(spoke_too_soon, "over %s" % line)
		assert_true(await _until_heard(CALL, 0.5), "after %s" % line)

	func _go_to(distance: float) -> void:
		player.place_at(Vector3(0.0, 0.0, distance))
		await ticks(3)

	func _until_silent() -> bool:
		return await until(func() -> bool: return not VoicePlayer.is_talking() and not sych.is_talking(), 60.0)

	func _until_heard(id: StringName, seconds: float) -> bool:
		return await until(func() -> bool: return id in _heard, seconds)

	func _prompt() -> String:
		var label: Label = player.get_node("Screen/Reach")
		return label.text if label.visible else ""

	func _look_at(thing: Interactable) -> void:
		var way: Vector3 = thing.to_global(thing.middle) - player.get_eyes()
		player.turn_to(atan2(-way.x, -way.z), atan2(way.y, Vector2(way.x, way.z).length()))
		await ticks(3)

	func _come_to_him() -> void:
		await _go_to(1.4)
		await _look_at(sych.get_node("Interactable") as Interactable)

	## Before the crate, which stands beside him.
	func _come_to_the_crate() -> void:
		var offer: MapOffer = sych.get_node("MapOffer")
		player.place_at(offer.to_global(Vector3(0.0, 0.0, -1.0)) * Vector3(1.0, 0.0, 1.0))
		await ticks(3)
		await _look_at(offer)

	## The lines of these talks, one after another.
	func _lines_of(talks: Array[StringName]) -> Array[StringName]:
		var lines: Array[StringName] = []
		for id: StringName in talks:
			lines.append_array(Talks.find(id).lines)
		return lines

	# The calls

	func test_he_calls_her_when_she_comes_near() -> void:
		await _go_to(BALANCE.sych_calls_at_m + 1.0)
		await ticks(120)
		assert_eq(_heard, [] as Array[StringName], "too far")
		await _go_to(NEAR_M)
		assert_gt(NEAR_M, BALANCE.talk_ends_at_m, "a conversation would end here")
		assert_eq(_heard, [CALL] as Array[StringName])
		var sound: AudioStreamPlayer3D = VoicePlayer.find_child("StorySound", true, false)
		assert_lt(sound.global_position.distance_to(sych.global_position + Vector3.UP), 0.5, "from his place")
		assert_eq(sych.get_clip(), &"huddle_talk")
		await _go_to(FAR_M)
		await ticks(20)
		assert_true(VoicePlayer.is_talking(), "he ends his call when she goes on")
		assert_true(await _until_silent())
		assert_eq(sych.get_clip(), &"huddle")
		assert_eq(QuestState.get_facts(), [] as Array[StringName])

	func test_he_calls_once_more_and_then_lets_her_go() -> void:
		await _go_to(NEAR_M)
		assert_true(await _until_silent())
		await ticks(roundi((BALANCE.sych_calls_again_after_s - 0.5) * 60.0))
		assert_eq(_heard.size(), 1, "not at once")
		assert_true(await _until_heard(CALL_AGAIN, 1.0))
		assert_true(await _until_silent())
		await ticks(60 * 60)
		await _go_to(FAR_M)
		await _go_to(NEAR_M)
		await ticks(60 * 20)
		assert_eq(_heard, [CALL, CALL_AGAIN] as Array[StringName])

	func test_the_second_call_waits_until_she_can_hear_it() -> void:
		await _go_to(NEAR_M)
		await _go_to(FAR_M)
		await ticks(60 * 30)
		assert_eq(_heard, [CALL] as Array[StringName])
		await _go_to(BALANCE.sych_calls_again_at_m - 0.5)
		assert_true(await _until_heard(CALL_AGAIN, 1.0))

	func test_he_does_not_call_whoever_stands_before_him() -> void:
		await _go_to(NEAR_M)
		await _go_to(2.0)
		assert_true(await _until_silent())
		await ticks(60 * 20)
		assert_eq(_heard, [CALL] as Array[StringName])

	func test_nobody_is_called_after_a_talk() -> void:
		await _go_to(NEAR_M)
		assert_true(await _until_silent())
		await _come_to_him()
		assert_eq(_prompt(), "E – Поговорити")
		await tap(KEY_E)
		assert_true(await _until_heard(&"myroslava_map_02", 60.0))
		assert_true(await _until_silent())
		await ticks(3)
		assert_true(QuestState.knows(SELLS))
		await _go_to(NEAR_M)
		await ticks(60 * 20)
		assert_eq(_heard, ([CALL] as Array[StringName]) + _lines_of([&"sych_offer"]))

	func test_the_calls_of_a_saved_game_are_not_repeated() -> void:
		QuestState.hear(CALL)
		await _go_to(NEAR_M)
		await ticks(roundi((BALANCE.sych_calls_again_after_s - 0.5) * 60.0))
		assert_eq(_heard, [] as Array[StringName], "the first one was in the game before")
		assert_true(await _until_heard(CALL_AGAIN, 1.0))
		assert_eq(_heard, [CALL_AGAIN] as Array[StringName])

	func test_he_never_speaks_over_anybody() -> void:
		var teofila: Character = TEOFILA.instantiate()
		teofila.position = Vector3(3.0, 0.0, NEAR_M)
		add_child_autofree(teofila)
		await ticks(2)
		VoicePlayer.play(OF_OTHERS, teofila)
		await _go_to(NEAR_M)
		await _assert_calls_after(OF_OTHERS)

	func test_he_waits_for_the_end_of_a_conversation_and_not_only_of_a_line() -> void:
		var teofila: Character = TEOFILA.instantiate()
		teofila.position = Vector3(1.5, 0.0, NEAR_M)
		add_child_autofree(teofila)
		await ticks(2)
		player.place_at(Vector3(0.0, 0.0, NEAR_M))
		teofila.begin_talk(player)
		await _assert_calls_after(Talks.find(&"teofila_bell").lines[-1])

	func test_he_waits_for_the_end_of_a_rumour() -> void:
		var rumour: StringName = Lines.get_ids().filter(func(id: StringName) -> bool: return Lines.find(id).is_rumour)[0]
		assert_true(VoicePlayer.play_rumour(rumour, player))
		await _go_to(NEAR_M)
		await _assert_calls_after(rumour)

	func test_he_waits_for_the_end_of_the_bell() -> void:
		QuestState.ring_bell()
		await _go_to(NEAR_M)
		await ticks(roundi(BALANCE.bell_mask_s * 60.0) - 20)
		assert_eq(_heard, [] as Array[StringName])
		assert_eq(sych.get_clip(), &"huddle", "he keeps his seat")
		assert_true(await _until_heard(CALL, 2.0))

	func test_he_calls_nobody_with_a_weapon() -> void:
		await tap(KEY_Q)
		assert_true(await until(func() -> bool: return Target.find_player(get_tree()).holds_weapon, 3.0))
		await _go_to(NEAR_M)
		await ticks(60 * 5)
		assert_eq(_heard, [] as Array[StringName])
		await tap(KEY_Q)
		assert_true(await _until_heard(CALL, 3.0))
		await tap(KEY_Q)
		assert_true(await until(func() -> bool: return not VoicePlayer.is_talking(), 1.5), "and falls silent before one")

	# His trade

	func test_she_can_buy_a_map_at_once_in_a_new_game() -> void:
		QuestState.hear(CALL)
		QuestState.hear(CALL_AGAIN)
		await _come_to_the_crate()
		assert_eq(_prompt(), "E – Мапа – 3 сірники")
		await tap(KEY_E)
		assert_true(purse.has_map())
		assert_eq(purse.get_matches(), 2)
		assert_eq((purse.get_node("Screen/Note") as Label).text, "Сірники: 2\nM – скласти", "it unfolds by itself")
		assert_true((player.get_node("Map") as PlayerMap).is_unfolded())
		await tap(KEY_M)
		assert_true(QuestState.knows(PlayerPurse.ON_THE_MAP))
		assert_true(await _until_heard(&"sych_sold_01", 1.0))
		# She asks about the tunnels by herself.
		assert_true(await _until_heard(&"sych_tunnels_02", 60.0))
		assert_true(await _until_silent())
		await ticks(3)
		assert_eq(_heard, ([&"sych_sold_01"] as Array[StringName]) + _lines_of([&"sych_tunnels"]))
		assert_true(QuestState.knows(SELLS), "he need not offer it any more")
		assert_true(QuestState.knows(HIDES))
		assert_eq(_prompt(), "Мапа на цю воду вже є")
		await _come_to_him()
		await tap(KEY_E)
		await ticks(5)
		assert_true(_heard[-1] in _lines_of([&"sych_short_1", &"sych_short_2"]), "%s" % _heard[-1])

	## At once, and not only when he has said something about the sale.
	func test_a_map_from_him_shows_her_the_tunnels() -> void:
		QuestState.hear(CALL)
		QuestState.hear(CALL_AGAIN)
		await _come_to_the_crate()
		assert_false(QuestState.knows(PlayerPurse.ON_THE_MAP))
		await tap(KEY_E)
		assert_true(purse.has_map())
		assert_true(QuestState.knows(PlayerPurse.ON_THE_MAP))

	func test_the_second_map_is_only_a_map() -> void:
		QuestState.hear(CALL)
		QuestState.hear(CALL_AGAIN)
		purse.add_matches(BALANCE.map_price_matches)
		await _come_to_the_crate()
		await tap(KEY_E)
		assert_true(await _until_heard(&"sych_tunnels_02", 60.0))
		assert_true(await _until_silent())
		await tap(KEY_M)
		WaterSystem.set_state_immediately(WaterSystem.State.DROUGHT)
		await ticks(3)
		_heard.clear()
		await tap(KEY_E)
		assert_eq(purse.get_map_state(), WaterSystem.State.DROUGHT)
		assert_true(await _until_heard(&"sych_sold_02", 1.0))
		assert_true(await _until_silent())
		await ticks(120)
		assert_eq(_heard, [&"sych_sold_02"] as Array[StringName])

	## Whoever goes away in the middle can ask him later.
	func test_the_talk_about_the_tunnels_can_be_had_later() -> void:
		QuestState.hear(CALL)
		QuestState.hear(CALL_AGAIN)
		await _come_to_the_crate()
		await tap(KEY_E)
		assert_true(await _until_heard(&"myroslava_tunnels_01", 20.0))
		await tap(KEY_M)
		await _go_to(NEAR_M)
		assert_true(await _until_silent())
		assert_false(QuestState.knows(HIDES))
		_heard.clear()
		await _come_to_him()
		await tap(KEY_E)
		assert_true(await _until_heard(&"sych_tunnels_02", 60.0))
		assert_eq(_heard, _lines_of([&"sych_tunnels"]))

	func test_too_few_matches() -> void:
		QuestState.hear(CALL)
		QuestState.hear(CALL_AGAIN)
		purse.pay(purse.get_matches() - BALANCE.map_price_matches + 1)
		await _come_to_the_crate()
		assert_eq(_prompt(), "Мапа – 3 сірники (є лише 2)")
		for time: int in 4:
			await tap(KEY_E)
		assert_true(await _until_silent())
		assert_eq(_heard, [&"sych_poor_01"] as Array[StringName], "once, however often she presses")
		assert_false(purse.has_map())
		assert_eq(purse.get_matches(), 2)
		assert_false(QuestState.knows(PlayerPurse.ON_THE_MAP))

	func test_nothing_with_a_weapon_in_the_hands() -> void:
		await _come_to_the_crate()
		assert_true(await _until_silent())
		await tap(KEY_Q)
		assert_true(await until(func() -> bool: return _prompt() == "Сховайте зброю, щоб купити мапу", 3.0))
		_heard.clear()
		await tap(KEY_E)
		await ticks(30)
		assert_false(purse.has_map())
		assert_eq(purse.get_matches(), BALANCE.matches_at_start)
		await _come_to_him()
		assert_eq(_prompt(), Character.PROMPT_WITH_WEAPON)
		await tap(KEY_E)
		await ticks(30)
		assert_eq(_heard, [] as Array[StringName])


## The people of the station without the level, as they are when the game creates them.
class TestInALoadedGame:
	extends GutTest

	const CHARACTERS: PackedScene = preload("res://actors/characters/characters.tscn")
	const STATES: Array[WaterSystem.State] = [
		WaterSystem.State.WORKING, WaterSystem.State.DROUGHT, WaterSystem.State.SURGE,
	]

	func after_each() -> void:
		WaterSystem.set_state_immediately(WaterSystem.State.WORKING)

	## A saved game sets the water before it creates the level.
	func test_the_crate_stands_in_the_corner_whatever_the_water_is_at_first() -> void:
		var places: Array[Vector3] = []
		for state: WaterSystem.State in STATES:
			WaterSystem.set_state_immediately(state)
			var people: Node = CHARACTERS.instantiate()
			add_child(people)
			await wait_physics_frames(3)
			places.append((people.get_node("Sych/MapOffer") as Node3D).global_position)
			people.free()
		assert_almost_eq(places[1], places[0], Vector3.ONE * 0.01, "in a drought")
		assert_almost_eq(places[2], places[0], Vector3.ONE * 0.01, "in a surge")


class TestInTheLevel:
	extends CharactersLevelTest

	const TRUTH: StringName = QuestState.TRUTH
	const SILENCE: StringName = QuestState.SILENCE
	## Before him and before his crate, and beside him on the middle tier.
	const BEFORE_HIM: Vector3 = Vector3(-6.0, QUAY_Y, 20.7)
	const BEFORE_CRATE: Vector3 = Vector3(-5.3, QUAY_Y, 21.0)
	const ABOVE: Vector3 = Vector3(-4.7, MIDDLE_TIER_Y, 20.65)

	var sych: Sych
	var offer: MapOffer

	func before_each() -> void:
		super()
		sych = _find("Sych") as Sych
		offer = sych.get_node("MapOffer")

	func after_each() -> void:
		super()
		QuestState.start_level(Transform3D.IDENTITY)

	func _lines_of(talk: StringName) -> Array[StringName]:
		return Talks.find(talk).lines

	func _buy() -> WalkStep:
		return WalkStep.use(offer)

	## From the gate of the guard she hears him before she is in the hall, as soon as she has said to
	## herself what she thinks of the guard. She buys the map with what she has, and goes on.
	func test_on_the_way_from_the_guard_into_the_hall() -> void:
		player.place_at(Vector3(0.0, QUAY_Y, 28.6))
		await wait_physics_frames(2)
		assert_eq(_heard, [] as Array[StringName])
		var result: WalkResult = await walker.walk([WalkStep.to(Vector3(0.0, QUAY_Y, 23.0)),
				WalkStep.wait_until(QuestState.has_heard.bind(&"sych_call_01"), 5.0).named("hear his call")] as Array[WalkStep])
		assert_true(result.is_ok(), result.describe())
		assert_eq(_heard, [&"sych_call_01"] as Array[StringName])
		var route: Array[WalkStep] = [
			WalkStep.to(END_BRIDGE), WalkStep.to(BEFORE_CRATE), _silence(), _buy(),
			WalkStep.wait_until(QuestState.knows.bind(&"sych_hides_the_tunnels"), 60.0).named("hear about the tunnels"), put_the_map_away(),
			WalkStep.to(BEFORE_HIM), _talk_to("Sych"), _silence(), WalkStep.to(BEFORE_CRATE)]
		route.append_array(end_bridge_to_bell_room().slice(0, 3))
		result = await walker.walk(route)
		assert_true(result.is_ok(), result.describe())
		var purse: PlayerPurse = player.get_node("Purse")
		assert_true(purse.has_map())
		assert_eq(purse.get_matches(), BALANCE.matches_at_start - BALANCE.map_price_matches)
		assert_does_not_have(_heard, &"sych_call_02")
		assert_does_not_have(_heard, &"sych_offer_01")
		assert_has(_heard, &"sych_tunnels_02")

	## Whoever goes on hears the second call on the way through the hall, and nothing more.
	func test_he_lets_her_go() -> void:
		player.place_at(Vector3(0.0, QUAY_Y, 23.0))
		var result: WalkResult = await walker.walk([
			WalkStep.to(END_BRIDGE), WalkStep.wait(12.0), WalkStep.to(Vector3(4.8, QUAY_Y, 20.0)), WalkStep.wait(20.0)] as Array[WalkStep])
		assert_true(result.is_ok(), result.describe())
		assert_eq(_heard, [&"sych_call_01", &"sych_call_02"] as Array[StringName])

	func test_he_is_dark_until_she_points_her_lamp_at_him() -> void:
		var head: Vector3 = sych.global_position + Vector3.UP
		var nearest: float = INF
		for node: Node in level.find_children("*", "OmniLight3D", true, false):
			var light: OmniLight3D = node as OmniLight3D
			if light.is_visible_in_tree():
				nearest = minf(nearest, light.global_position.distance_to(head) / light.omni_range)
		assert_gt(nearest, 0.9, "share of the range of a lamp that lies between it and him")
		assert_eq(sych.find_children("*", "Light3D", true, false).size(), 0)

	func test_he_keeps_his_seats() -> void:
		var seats: Array[Vector3] = []
		for title: String in ["SeatOfSych", "Sych/SeatAbove"]:
			seats.append((level.get_node("Characters/" + title) as Node3D).global_position)
		for state: WaterSystem.State in [DROUGHT, WORKING, SURGE] as Array[WaterSystem.State]:
			WaterSystem.set_state_immediately(state)
			await wait_physics_frames(3)
			var figure: Figure = sych.get_figure()
			var hips: Vector3 = figure.global_transform * Vector3(0.0, 0.0, Figure.SEAT_BEHIND_M)
			var seat: Vector3 = seats[1 if state == SURGE else 0]
			assert_lt(_level_distance(hips, seat), 0.05, "on the seat, %s" % Lines.name_of(state))
			assert_almost_eq(seat.y, sych.global_position.y, 0.01)
			assert_true(sych.get_clip() in Sych.SITTING.values(), "%s" % sych.get_clip())

	## He takes his maps along and brings them back.
	func test_he_sells_nothing_in_a_surge() -> void:
		var maps: Node3D = offer.get_node("Maps")
		var place: Vector3 = offer.global_position
		for state: WaterSystem.State in [WORKING, SURGE, DROUGHT] as Array[WaterSystem.State]:
			WaterSystem.set_state_immediately(state)
			await wait_physics_frames(3)
			assert_eq(offer.enabled, state != SURGE, "sells, %s" % Lines.name_of(state))
			assert_eq(maps.is_visible_in_tree(), state != SURGE, "maps, %s" % Lines.name_of(state))
			assert_true(offer.global_position.is_equal_approx(place), "the crate stays, %s" % Lines.name_of(state))

	func test_he_is_reached_from_the_gallery_in_a_surge() -> void:
		WaterSystem.set_state_immediately(SURGE)
		player.place_at(Vector3(-2.7, MIDDLE_TIER_Y, 11.0))
		await wait_physics_frames(2)
		var route: Array[WalkStep] = [
			WalkStep.to(Vector3(-2.9, MIDDLE_TIER_Y, 19.9)), WalkStep.to(ABOVE), _talk_to("Sych"), _silence(),
			WalkStep.to(Vector3(-2.9, MIDDLE_TIER_Y, 19.9)), WalkStep.to(Vector3(-2.7, MIDDLE_TIER_Y, 11.0))]
		var result: WalkResult = await walker.walk(route)
		assert_true(result.is_ok(), result.describe())
		assert_eq(_heard, _lines_of(&"sych_surge"), "and he calls nobody here")

	func test_after_the_choice_he_tells_how_it_ended() -> void:
		var choice: StringName = TRUTH
		await _choose_and_hear(choice, &"sych_truth")

	func test_after_the_silence_he_says_what_he_says_in_any_surge() -> void:
		# Rescue would take her to Hnat before she has asked, for she stands still while the choice is spoken of.
		# It would end the calls of Ostap too.
		(level.get_node("Rescue") as Rescue).process_mode = Node.PROCESS_MODE_DISABLED
		(level.get_node("OstapCalls") as Node).process_mode = Node.PROCESS_MODE_DISABLED
		await _choose_and_hear(SILENCE, &"sych_surge")

	func _choose_and_hear(choice: StringName, talk: StringName) -> void:
		QuestState.begin_stage(QuestState.LAST_STAGE)
		WaterSystem.request_state(SURGE)
		await wait_physics_frames(6)
		assert_true(QuestState.choose(choice))
		QuestState.report_failure(&"drowned")
		await wait_physics_frames(2)
		player.place_at(Vector3(-2.9, MIDDLE_TIER_Y, 19.9))
		_heard.clear()
		var result: WalkResult = await walker.walk([
			_silence(), WalkStep.to(ABOVE), _talk_to("Sych"), WalkStep.wait(0.3)] as Array[WalkStep])
		assert_true(result.is_ok(), result.describe())
		assert_eq(_heard, _lines_of(talk))
