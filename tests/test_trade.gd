extends GutTest
## Criterion 3.10 of phase 3: both goods are bought for matches, and nothing is bought without
## enough of them. The purse, the map and the rag with real keys in a small place, the matches in
## the whole level.


class TestPurchases:
	extends PlayerTest

	## Sych sells the maps from his crate, and from the board of Yurchyk she takes them for nothing.
	const MAP_CRATE: PackedScene = preload("res://level/trade/map_crate.tscn")
	const MAP_BOARD: PackedScene = preload("res://level/trade/map_offer.tscn")
	const SYCH: StringName = PlayerPurse.TRUE_MAP
	const YURCHYK: StringName = PlayerPurse.FREE_MAP
	const RAG_OFFER: PackedScene = preload("res://level/trade/rag_offer.tscn")
	## A line of a conversation that the seller has nothing to do with.
	const OF_OTHERS: StringName = &"hnat_offer_01"
	const DROUGHT: WaterSystem.State = WaterSystem.State.DROUGHT
	const WORKING: WaterSystem.State = WaterSystem.State.WORKING
	const SURGE: WaterSystem.State = WaterSystem.State.SURGE

	var purse: PlayerPurse
	var map: PlayerMap
	var weapons: PlayerWeapons
	## The lines that somebody began to say.
	var _said: Array[StringName] = []

	func before_each() -> void:
		add_block(Vector3.ZERO, Vector3(20.0, 0.5, 20.0))
		await start_at(Vector3.ZERO)
		purse = player.get_node("Purse")
		map = player.get_node("Map")
		weapons = player.get_node("Camera/Weapons")
		# The tests count from none. What she brings along has a test of its own.
		purse.pay(purse.get_matches())
		watch_signals(purse)
		_said.clear()
		VoicePlayer.line_began.connect(_on_line_began)

	func after_each() -> void:
		VoicePlayer.line_began.disconnect(_on_line_began)
		VoicePlayer.break_off()
		super()

	func _on_line_began(id: StringName) -> void:
		_said.append(id)

	## Puts it before the player, who looks at it.
	func _offer(scene: PackedScene) -> Interactable:
		var offer: Interactable = scene.instantiate()
		offer.position = Vector3(0.0, 0.0, -1.3)
		offer.rotation.y = PI
		if offer is RagOffer:
			(offer as RagOffer).is_open = true
		add_child_autofree(offer)
		watch_signals(offer)
		_look_at_offer()
		await ticks(3)
		return offer

	func _look_at_offer() -> void:
		player.turn_to(0.0, -0.55)

	func _prompt() -> String:
		var label: Label = player.get_node("Screen/Reach")
		return label.text if label.visible else ""

	func _note() -> String:
		var label: Label = player.get_node("Purse/Screen/Note")
		return label.text if label.visible else ""

	func _sheet() -> MapSheet:
		return map.get_node("Paper/Sheet") as MapSheet

	## In a new game, without having found any.
	func test_what_she_brings_along_is_enough_for_a_map() -> void:
		await start_at(Vector3(0.0, 0.0, 5.0))
		var purse_of_new_game: PlayerPurse = player.get_node("Purse")
		assert_eq(purse_of_new_game.get_matches(), BALANCE.matches_at_start)
		assert_eq(BALANCE.matches_at_start - BALANCE.map_price_matches, 2, "and leaves two")
		assert_lt(BALANCE.matches_at_start, BALANCE.map_price_matches * 2, "but not for two")

	## Two more than enough, exactly enough, one too few, none.
	func test_a_map_with_and_without_enough_matches(case: Array = use_parameters([
		[5, "E – Мапа – 3 сірники"], [3, "E – Мапа – 3 сірники"],
		[2, "Мапа – 3 сірники (є лише 2)"], [0, "Мапа – 3 сірники (немає жодного)"],
	])) -> void:
		var is_bought: bool = await _buy(MAP_CRATE, case[0] as int, case[1] as String, BALANCE.map_price_matches)
		assert_eq(is_bought, (case[0] as int) >= 3)
		assert_eq(purse.has_map(), is_bought)
		assert_eq(purse.get_rags(), 0)

	func test_a_rag_with_and_without_enough_matches(case: Array = use_parameters([
		[6, "E – Промаслена ганчірка – 4 сірники"], [4, "E – Промаслена ганчірка – 4 сірники"],
		[3, "Промаслена ганчірка – 4 сірники (є лише 3)"], [0, "Промаслена ганчірка – 4 сірники (немає жодного)"],
	])) -> void:
		var is_bought: bool = await _buy(RAG_OFFER, case[0] as int, case[1] as String, BALANCE.rag_price_matches)
		assert_eq(is_bought, (case[0] as int) >= 4)
		assert_eq(purse.get_rags(), 1 if is_bought else 0)
		assert_false(purse.has_map())

	## One press of E with this many matches. True if something was bought.
	func _buy(scene: PackedScene, count: int, prompt: String, price: int) -> bool:
		purse.add_matches(count)
		var offer: Interactable = await _offer(scene)
		assert_eq(offer.price, price)
		assert_eq(_prompt(), prompt)
		watch_signals(player)
		await tap(KEY_E)
		var is_bought: bool = count >= price
		assert_eq(purse.get_matches(), count - price if is_bought else count, "with %d matches" % count)
		assert_signal_emit_count(offer.used, 1 if is_bought else 0)
		assert_signal_emit_count(player.used, 1 if is_bought else 0)
		assert_signal_emit_count(offer.refused, 0 if is_bought else 1)
		if is_bought:
			assert_string_contains(_note(), "Сірники: %d" % (count - price))
		else:
			assert_signal_emitted_with_parameters(offer.refused, [player])
			assert_eq(_note(), "", "nothing has changed, so nothing is told")
		if offer is MapOffer:
			assert_signal_emit_count((offer as MapOffer).sold, 1 if is_bought else 0)
		return is_bought

	func test_a_long_press_buys_once() -> void:
		purse.add_matches(9)
		await _offer(RAG_OFFER)
		press(KEY_E)
		await ticks(60)
		release(KEY_E)
		assert_eq(purse.get_rags(), 1)
		assert_eq(purse.get_matches(), 5)

	func test_two_rags_in_a_row_and_a_third_that_she_cannot_pay() -> void:
		purse.add_matches(9)
		var offer: Interactable = await _offer(RAG_OFFER)
		for expected: Array in [[1, 5], [2, 1], [2, 1]] as Array[Array]:
			await tap(KEY_E)
			assert_eq([purse.get_rags(), purse.get_matches()], expected)
		assert_signal_emit_count(offer.used, 2)
		assert_signal_emit_count(offer.refused, 1)
		assert_eq(_prompt(), "Промаслена ганчірка – 4 сірники (є лише 1)")

	func test_no_second_map_for_the_same_water() -> void:
		purse.add_matches(8)
		var offer: MapOffer = await _offer(MAP_CRATE)
		await tap(KEY_E)
		await tap(KEY_M)
		assert_eq(_prompt(), "Мапа на цю воду вже є")
		await tap(KEY_E)
		assert_eq(purse.get_matches(), 5, "paid once")
		assert_signal_emit_count(offer.sold, 1)
		assert_signal_emit_count(offer.refused, 0)
		# From the first moment of a change the new state counts, and she keeps the old map.
		WaterSystem.request_state(DROUGHT)
		await ticks(3)
		assert_true(WaterSystem.is_moving())
		assert_eq(purse.get_map_state(), WORKING)
		assert_eq(_sheet().get_state(), WORKING)
		assert_eq(_prompt(), "E – Мапа – 3 сірники")
		await tap(KEY_E)
		assert_eq(purse.get_matches(), 2)
		assert_eq(purse.get_map_state(), DROUGHT)
		await _see_map()
		assert_eq(_sheet().get_state(), DROUGHT)
		await tap(KEY_M)
		assert_eq(_prompt(), "Мапа на цю воду вже є")
		WaterSystem.request_state(WORKING)
		await ticks(3)
		assert_eq(_prompt(), "Мапа – 3 сірники (є лише 2)", "the first map is gone")

	func test_a_map_for_each_state_of_the_water() -> void:
		for state: WaterSystem.State in [DROUGHT, WORKING, SURGE]:
			# On a floor above the water of the state.
			WaterSystem.set_state_immediately(state)
			var floor_y: float = WaterSystem.get_height() + 0.5
			add_block(Vector3(0.0, floor_y, 0.0), Vector3(6.0, 0.3, 6.0))
			player.place_at(Vector3(0.0, floor_y, 0.0))
			var offer: Interactable = await _offer(MAP_CRATE)
			offer.position.y = floor_y
			await ticks(3)
			purse.add_matches(BALANCE.map_price_matches)
			await tap(KEY_E)
			assert_eq(purse.get_map_state(), state)
			await _see_map()
			assert_eq(_sheet().get_state(), state)
			await tap(KEY_M)
			# Not freed before the end: GUT watches it, and goes round and round for good when a
			# second one that has been freed was at the same address.
			remove_child(offer)

	func test_a_closed_offer() -> void:
		purse.add_matches(8)
		var offer: RagOffer = await _offer(RAG_OFFER)
		offer.is_open = false
		await ticks(2)
		assert_eq(_prompt(), "")
		await tap(KEY_E)
		assert_signal_emit_count(offer.used, 0)
		assert_signal_emit_count(offer.refused, 0)
		assert_eq(purse.get_matches(), 8)
		offer.is_open = true
		await ticks(2)
		assert_ne(_prompt(), "")
		await tap(KEY_E)
		assert_eq(purse.get_rags(), 1)

	func test_a_new_offer_is_closed_until_somebody_opens_it() -> void:
		var offer: RagOffer = autofree(RAG_OFFER.instantiate())
		assert_false(offer.is_open)
		assert_false(offer.enabled)

	func test_the_seller_takes_turns_with_his_lines() -> void:
		await _offer(RAG_OFFER)
		for line: StringName in [&"resident_2_poor_01", &"resident_2_poor_02", &"resident_2_poor_01"]:
			await _press_e_and_hear(line)
		purse.add_matches(12)
		for line: StringName in [&"resident_2_sold_01", &"resident_2_sold_02", &"resident_2_sold_01"]:
			await _press_e_and_hear(line)
		assert_eq(purse.get_rags(), 3)

	func _press_e_and_hear(line: StringName) -> void:
		_said.clear()
		await tap(KEY_E)
		assert_eq(_said, [line] as Array[StringName])
		assert_true(await until(func() -> bool: return not VoicePlayer.is_talking(), 20.0))

	## Otherwise he would still be talking long after she has gone.
	func test_the_lines_of_the_seller_do_not_pile_up() -> void:
		await _offer(RAG_OFFER)
		for index: int in 4:
			await tap(KEY_E)
		assert_true(await until(func() -> bool: return not VoicePlayer.is_talking(), 20.0))
		assert_eq(_said, [&"resident_2_poor_01"] as Array[StringName])

	# What the seller says is broken off, but nothing that others say

	func _press_e_and_let_him_speak() -> RagOffer:
		var offer: RagOffer = await _offer(RAG_OFFER)
		await tap(KEY_E)
		assert_true(VoicePlayer.is_talking())
		return offer

	func test_it_is_known_when_the_seller_speaks() -> void:
		var offer: RagOffer = await _offer(RAG_OFFER)
		assert_false(offer.is_speaking())
		var spoke_while_speaking: Array[bool] = []
		offer.spoke.connect(func() -> void: spoke_while_speaking.append(offer.is_speaking()))
		await tap(KEY_E)
		assert_true(offer.is_speaking())
		assert_true(await until(func() -> bool: return not VoicePlayer.is_talking(), 20.0))
		assert_false(offer.is_speaking())
		_begin_talk_of_others()
		await ticks(3)
		assert_false(offer.is_speaking(), "somebody else speaks")
		assert_eq(spoke_while_speaking, [true] as Array[bool], "told once, and for no line of others")

	func test_the_seller_says_no_more_when_he_has_left_the_tree() -> void:
		var offer: RagOffer = await _press_e_and_let_him_speak()
		remove_child(offer)
		assert_false(VoicePlayer.is_talking())
		assert_false(offer.is_speaking())

	## In the tick in which E is pressed the line only waits.
	func test_the_seller_says_no_more_even_before_he_has_begun() -> void:
		var offer: RagOffer = await _offer(RAG_OFFER)
		offer.refuse(player)
		assert_true(VoicePlayer.is_talking())
		remove_child(offer)
		assert_false(VoicePlayer.is_talking())

	func test_the_seller_says_no_more_after_a_failure() -> void:
		var offer: RagOffer = await _press_e_and_let_him_speak()
		player.player_failed.emit(&"hits")
		assert_false(VoicePlayer.is_talking())
		assert_false(offer.is_speaking())

	func test_the_seller_falls_silent_before_a_weapon() -> void:
		var offer: RagOffer = await _press_e_and_let_him_speak()
		await tap(KEY_Q)
		assert_true(Target.find_player(get_tree()).holds_weapon)
		assert_true(offer.is_speaking(), "he has not seen it yet")
		offer.is_open = false
		assert_false(offer.is_speaking())
		assert_false(VoicePlayer.is_talking())

	## The bell has closed the offer before the weapon comes out. The crowd closes it in every tick.
	func test_the_seller_falls_silent_also_if_the_offer_was_closed_before() -> void:
		var offer: RagOffer = await _press_e_and_let_him_speak()
		offer.is_open = false
		await ticks(3)
		assert_true(offer.is_speaking())
		await tap(KEY_Q)
		assert_true(Target.find_player(get_tree()).holds_weapon)
		offer.is_open = false
		assert_false(offer.is_speaking())

	## His work is over, or the water has begun to rise.
	func test_the_seller_ends_his_line_when_the_offer_closes_without_a_weapon() -> void:
		var offer: RagOffer = await _press_e_and_let_him_speak()
		offer.is_open = false
		await ticks(3)
		assert_true(offer.is_speaking())

	## The line of the seller is over, and somebody else has begun to speak.
	func test_the_lines_of_others_go_on_whatever_happens_to_the_seller() -> void:
		var offer: RagOffer = await _press_e_and_let_him_speak()
		assert_true(await until(func() -> bool: return not VoicePlayer.is_talking(), 20.0))
		_begin_talk_of_others()
		await ticks(3)
		await tap(KEY_E)
		await tap(KEY_Q)
		offer.is_open = false
		assert_true(VoicePlayer.is_talking(), "the offer has closed before a weapon")
		player.player_failed.emit(&"hits")
		assert_true(VoicePlayer.is_talking(), "after a failure")
		remove_child(offer)
		assert_true(VoicePlayer.is_talking(), "the seller has gone")
		assert_eq(_said, [&"resident_2_poor_01", OF_OTHERS] as Array[StringName])

	## Somebody has broken off everything before the seller's line began. VoicePlayer tells
	## nobody about a line that has only waited.
	func test_a_line_that_never_began_is_forgotten() -> void:
		var offer: RagOffer = await _offer(RAG_OFFER)
		offer.refuse(player)
		VoicePlayer.break_off()
		_begin_talk_of_others()
		await ticks(3)
		remove_child(offer)
		assert_true(VoicePlayer.is_talking())

	func test_the_seller_does_not_speak_into_a_question() -> void:
		var offer: RagOffer = await _offer(RAG_OFFER)
		VoicePlayer.ask(["Так", "Ні"])
		await tap(KEY_E)
		assert_false(VoicePlayer.is_talking())
		remove_child(offer)
		assert_true(VoicePlayer.is_asking(), "the answers can still be chosen")

	func _begin_talk_of_others() -> void:
		VoicePlayer.play(OF_OTHERS, player)

	func test_the_numbers_of_the_matches_in_words() -> void:
		var words: Dictionary[int, String] = {
			0: "0 сірників", 1: "1 сірник", 2: "2 сірники", 4: "4 сірники", 5: "5 сірників", 10: "10 сірників",
			11: "11 сірників", 14: "14 сірників", 21: "21 сірник", 22: "22 сірники", 25: "25 сірників",
			111: "111 сірників", 112: "112 сірників",
		}
		for count: int in words:
			assert_eq(PlayerPurse.name_matches(count), words[count])

	func test_every_change_is_told_once_and_the_note_goes_away() -> void:
		purse.add_matches(2)
		assert_signal_emitted_with_parameters(purse.matches_changed, [2])
		assert_false(purse.pay(3))
		assert_signal_emit_count(purse.matches_changed, 1)
		assert_true(purse.pay(2))
		assert_signal_emit_count(purse.matches_changed, 2)
		var tube: Matches = (load("res://level/matches.tscn") as PackedScene).instantiate()
		tube.position = Vector3(0.0, 0.0, -1.0)
		add_child_autofree(tube)
		player.turn_to(0.0, -1.0)
		await ticks(3)
		assert_eq(_prompt(), "E – Узяти сірники")
		assert_eq(_note(), "")
		await tap(KEY_E)
		var note: String = "Сірники: %d" % BALANCE.matches_in_tube
		assert_eq(_note(), note)
		await ticks(90)
		assert_eq(_note(), note, "after a second and a half")
		await ticks(40)
		assert_eq(_note(), "", "after two seconds")
		assert_true(tube.is_taken())
		assert_eq(_prompt(), "")

	## Whatever number the scene holds, it does not count.
	func test_a_tube_holds_as_many_matches_as_the_balance_says() -> void:
		var tube: Matches = (load("res://level/matches.tscn") as PackedScene).instantiate()
		(tube.get_node("Interactable") as Interactable).amount = BALANCE.matches_in_tube + 5
		tube.position = Vector3(0.0, 0.0, -1.0)
		add_child_autofree(tube)
		player.turn_to(0.0, -1.0)
		await ticks(3)
		await tap(KEY_E)
		assert_eq(purse.get_matches(), BALANCE.matches_in_tube)

	func test_a_failure_takes_nothing_away() -> void:
		purse.add_matches(9)
		purse.add_rags(2)
		purse.set_map(DROUGHT)
		purse.set_map(SURGE, YURCHYK)
		player.player_failed.emit(&"hits")
		await ticks(3)
		assert_eq([purse.get_matches(), purse.get_rags(), purse.get_maps()], [9, 2, [SYCH, YURCHYK]])
		assert_eq([purse.get_map_state(SYCH), purse.get_map_state(YURCHYK)], [DROUGHT, SURGE])

	# The rag

	## She has been in the water with the gun, and stands on dry ground with it again.
	func _come_out_of_the_water_with_the_gun() -> void:
		if not weapons.is_gun_out():
			await tap(KEY_Q)
		WaterSystem.set_state_immediately(SURGE)
		assert_true(await until(func() -> bool: return player.get_motion() == Player.Motion.SWIM, 3.0))
		await ticks(10)
		WaterSystem.set_state_immediately(WORKING)
		assert_true(await until(weapons.is_gun_out, 5.0), "the gun is back in her hands")
		assert_true(weapons.is_damp())

	func test_a_rag_dries_the_gun_once() -> void:
		purse.add_rags(1)
		await _come_out_of_the_water_with_the_gun()
		assert_eq(_note(), "E – протерти рушницю", "the key is told")
		await tap(KEY_E)
		assert_false(weapons.is_damp())
		assert_eq(purse.get_rags(), 0)
		assert_eq(_note(), "Ганчірки: 0")
		await _come_out_of_the_water_with_the_gun()
		assert_ne(_note(), "E – протерти рушницю", "she has none any more")
		await tap(KEY_E)
		assert_true(weapons.is_damp(), "only once")
		purse.add_rags(2)
		await tap(KEY_E)
		assert_false(weapons.is_damp())
		assert_eq(purse.get_rags(), 1, "another one is left")

	func test_a_rag_is_not_wasted() -> void:
		purse.add_rags(1)
		await tap(KEY_E)
		assert_eq(purse.get_rags(), 1, "the gun is away and dry")
		await tap(KEY_Q)
		await ticks(30)
		await tap(KEY_E)
		assert_eq(purse.get_rags(), 1, "the gun is dry")
		weapons.set_damp(true)
		await tap(KEY_Q)
		await ticks(30)
		await tap(KEY_E)
		assert_eq(purse.get_rags(), 1, "the gun is away")
		assert_true(weapons.is_damp())
		# What she looks at comes first.
		await tap(KEY_Q)
		await ticks(30)
		purse.add_matches(4)
		await _offer(RAG_OFFER)
		await tap(KEY_E)
		assert_eq(purse.get_rags(), 2)
		assert_true(weapons.is_damp())
		player.turn_to(PI)
		await ticks(3)
		await tap(KEY_E)
		assert_eq(purse.get_rags(), 1)
		assert_false(weapons.is_damp())

	# The map

	## The owner's wish of Dec 27, 2026. The key that puts it away is told until she has done so.
	func test_a_map_that_she_buys_unfolds_by_itself() -> void:
		purse.add_matches(3)
		await _offer(MAP_CRATE)
		await tap(KEY_E)
		assert_true(map.is_unfolded(), "without a key")
		assert_eq(_sheet().get_state(), WORKING)
		assert_eq(_note(), "Сірники: 0\nM – скласти")
		await ticks(roundi((purse.hint_shown_s + 1.0) * Engine.physics_ticks_per_second))
		assert_true(map.is_unfolded())
		assert_eq(_note(), "Сірники: 0\nM – скласти", "as long as she holds it")
		await tap(KEY_M)
		assert_false(map.is_unfolded())
		assert_eq(_note(), "Сірники: 0\nM – мапа", "the same key takes it out again")
		await ticks(roundi((purse.hint_shown_s + 0.5) * Engine.physics_ticks_per_second))
		assert_eq(_note(), "")

	func test_a_second_map_unfolds_too_without_the_key() -> void:
		purse.set_map(DROUGHT)
		assert_false(map.is_unfolded(), "a map that nobody sold her stays away, as in a loaded game")
		purse.add_matches(3)
		await _offer(MAP_CRATE)
		await tap(KEY_E)
		assert_true(map.is_unfolded())
		assert_eq(_sheet().get_state(), WORKING)
		assert_eq(_note(), "Сірники: 0", "she knows the key")

	# The maps of Yurchyk, which cost nothing, and what she does with two. The owner's wish of Dec 27, 2026.

	## Takes a map from there with E. The offer is not freed before the end, see
	## test_a_map_for_each_state_of_the_water.
	func _get_map(scene: PackedScene, prompt: String) -> void:
		var offer: Interactable = await _offer(scene)
		assert_eq(_prompt(), prompt)
		await tap(KEY_E)
		assert_signal_emit_count(offer.used, 1)
		remove_child(offer)

	func _get_map_of_sych() -> void:
		purse.add_matches(BALANCE.map_price_matches)
		await _get_map(MAP_CRATE, "E – Мапа – 3 сірники")

	func _get_map_of_yurchyk() -> void:
		await _get_map(MAP_BOARD, "E – Узяти мапу")

	## The kind that she looks at, and whether the sheet is that of Sych, once the paper is up.
	func _see_map() -> Array:
		await _until_the_paper_is_up()
		return [map.get_kind(), _sheet().is_true_one()]

	## The paper moves with the pictures, and seconds of the game can pass between two of them.
	func _until_the_paper_is_up() -> void:
		for index: int in 1000:
			if map.get("_drawn") == map.get("_kind") and is_equal_approx(map.get("_shown") as float, 1.0):
				return
			await get_tree().process_frame
		fail_test("the paper stays down")

	func test_a_map_of_yurchyk_costs_nothing(count: int = use_parameters([0, 2, 5])) -> void:
		purse.add_matches(count)
		var offer: MapOffer = await _offer(MAP_BOARD)
		assert_eq(offer.price, 0)
		assert_eq(_prompt(), "E – Узяти мапу", "no number")
		await tap(KEY_E)
		assert_eq(purse.get_matches(), count)
		assert_signal_emit_count(offer.sold, 1)
		assert_eq(purse.get_maps(), [YURCHYK] as Array[StringName])
		assert_true(map.is_unfolded(), "without a key")
		assert_eq(await _see_map(), [YURCHYK, false])
		assert_eq(_sheet().get_state(), WORKING)
		assert_eq(_note(), "M – скласти", "her matches are the same, so nothing is told about them")
		assert_false(QuestState.knows(PlayerPurse.ON_THE_MAP), "the tunnels are not on it")
		await tap(KEY_M)
		assert_false(map.is_unfolded(), "with one map the key folds it")
		assert_eq(_note(), "M – мапа")

	func test_yurchyk_gives_a_new_one_only_for_another_water() -> void:
		await _get_map_of_yurchyk()
		await tap(KEY_M)
		var offer: MapOffer = await _offer(MAP_BOARD)
		assert_eq(_prompt(), "Мапа на цю воду вже є")
		await tap(KEY_E)
		assert_signal_emit_count(offer.sold, 0)
		WaterSystem.request_state(DROUGHT)
		await ticks(3)
		assert_eq(_prompt(), "E – Узяти мапу", "for nothing again")
		await tap(KEY_E)
		assert_signal_emit_count(offer.sold, 1)
		assert_eq(purse.get_map_state(YURCHYK), DROUGHT)
		assert_eq(await _see_map(), [YURCHYK, false])
		assert_eq(_sheet().get_state(), DROUGHT)
		assert_eq(purse.get_maps(), [YURCHYK] as Array[StringName], "instead of the old one")

	## Neither takes the other one away, and each keeps the water for which it was drawn.
	func test_she_keeps_one_of_each_kind(sych_is_first: bool = use_parameters([true, false])) -> void:
		if sych_is_first:
			await _get_map_of_sych()
		else:
			await _get_map_of_yurchyk()
		await tap(KEY_M)
		# For the same water, too.
		if sych_is_first:
			await _get_map_of_yurchyk()
		else:
			await _get_map_of_sych()
		assert_eq(purse.get_maps(), [SYCH, YURCHYK] as Array[StringName])
		assert_eq([purse.get_map_state(SYCH), purse.get_map_state(YURCHYK)], [WORKING, WORKING])
		assert_eq(purse.get_matches(), 0)
		var second: StringName = YURCHYK if sych_is_first else SYCH
		assert_eq(purse.get_newest_map(), second)
		assert_true(map.is_unfolded(), "the new one unfolds, whichever it is")
		assert_eq(await _see_map(), [second, not sych_is_first])
		player.set_held(true)
		await ticks(3)
		player.set_held(false)
		WaterSystem.request_state(DROUGHT)
		await ticks(3)
		if sych_is_first:
			await _get_map_of_yurchyk()
			assert_eq([purse.get_map_state(SYCH), purse.get_map_state(YURCHYK)], [WORKING, DROUGHT])
		else:
			await _get_map_of_sych()
			assert_eq([purse.get_map_state(SYCH), purse.get_map_state(YURCHYK)], [DROUGHT, WORKING])
		await _see_map()
		assert_eq(_sheet().get_state(), DROUGHT)

	func test_the_key_goes_through_both_maps() -> void:
		purse.set_map(DROUGHT, YURCHYK)
		purse.set_map(SURGE, SYCH)
		assert_eq(_note(), "")
		for round_number: int in 2:
			await tap(KEY_M)
			assert_eq(await _see_map(), [SYCH, true], "that of Sych comes first")
			assert_eq(_sheet().get_state(), SURGE)
			assert_eq(_note(), "M – мапа Юрчика")
			await tap(KEY_M)
			assert_true(map.is_unfolded())
			assert_eq(_note(), "M – скласти")
			assert_eq(await _see_map(), [YURCHYK, false])
			assert_eq(_sheet().get_state(), DROUGHT)
			await tap(KEY_M)
			assert_false(map.is_unfolded())
			assert_eq(map.get_kind(), &"")
			assert_eq(_note(), "", "she knows how to take them out")

	func test_the_key_is_told_as_long_as_she_looks_at_one_of_two() -> void:
		purse.set_map(DROUGHT, YURCHYK)
		purse.set_map(SURGE, SYCH)
		await tap(KEY_M)
		await ticks(roundi((purse.hint_shown_s + 1.0) * Engine.physics_ticks_per_second))
		assert_eq(_note(), "M – мапа Юрчика")
		await tap(KEY_Q)
		await ticks(30)
		assert_false(map.is_unfolded())
		assert_eq(_note(), "", "a weapon puts them away, and the note as well")

	func test_what_she_has_paid_stands_over_the_key() -> void:
		purse.set_map(WORKING, YURCHYK)
		await _get_map_of_sych()
		assert_eq(_note(), "Сірники: 0\nM – мапа Юрчика")
		await tap(KEY_M)
		assert_eq(await _see_map(), [YURCHYK, false])
		assert_eq(_note(), "Сірники: 0\nM – скласти")

	## The paper goes down with the one and comes up with the other.
	func test_the_other_map_comes_up_from_below() -> void:
		purse.set_map(DROUGHT, YURCHYK)
		purse.set_map(SURGE, SYCH)
		await tap(KEY_M)
		await _until_the_paper_is_up()
		press(KEY_M)
		release(KEY_M)
		assert_eq(map.get_kind(), YURCHYK)
		assert_true(_sheet().is_true_one(), "still up")
		while _sheet().is_true_one():
			await get_tree().process_frame
		# The signal comes before the paper moves again.
		assert_eq(map.get("_shown") as float, 0.0, "nobody sees how the sheet changes")
		assert_true((map.get_node("Screen/Picture") as CanvasItem).visible)
		await _until_the_paper_is_up()
		assert_true(map.is_unfolded())

	func test_m_unfolds_and_folds_the_map() -> void:
		# Without a window the screen would be a square.
		get_window().size = Vector2i(1280, 720)
		await tap(KEY_M)
		assert_false(map.is_unfolded(), "she has none")
		var picture: TextureRect = map.get_node("Screen/Picture")
		assert_false(picture.visible)
		purse.set_map(SURGE)
		await tap(KEY_M)
		assert_true(map.is_unfolded())
		assert_eq((map.get_node("Sound") as AudioStreamPlayer).stream, Sounds.of(&"map_unfold"))
		assert_true(picture.visible)
		var screen: Vector2 = picture.get_viewport_rect().size
		assert_true(await _within_unfold_time(func() -> bool:
			return absf(picture.get_global_rect().end.y - screen.y) < 1.0), "in the time that it takes to unfold")
		var seen: Rect2 = picture.get_global_rect()
		assert_almost_eq(seen.position.y, screen.y * (1.0 - map.share_of_height), 1.0)
		assert_almost_eq(seen.end.y, screen.y, 1.0)
		assert_almost_eq(seen.get_center().x, screen.x * 0.5, 1.0)
		await tap(KEY_M)
		assert_false(map.is_unfolded())
		assert_eq((map.get_node("Sound") as AudioStreamPlayer).stream, Sounds.of(&"map_fold"))
		assert_true(await _within_unfold_time(func() -> bool: return not picture.visible), "and to fold")

	## The paper moves with the pictures and not with the physics ticks, so their time is counted.
	func _within_unfold_time(condition: Callable) -> bool:
		var left_s: float = map.unfold_s
		while left_s > 0.0 and not condition.call():
			await get_tree().process_frame
			left_s -= get_process_delta_time()
		# The signal comes before the paper moves for the last time.
		await get_tree().process_frame
		return condition.call()

	func test_an_unfolded_map_does_not_follow_the_water_either() -> void:
		purse.set_map(WORKING)
		WaterSystem.set_state_immediately(DROUGHT)
		await tap(KEY_M)
		assert_true(map.is_unfolded())
		assert_eq(_sheet().get_state(), WORKING)

	func test_a_new_map_is_drawn_once_more() -> void:
		purse.set_map(WORKING)
		var paper: SubViewport = map.get_node("Paper")
		# What it is after the picture is drawn; without a window nothing is drawn.
		paper.render_target_update_mode = SubViewport.UPDATE_DISABLED
		purse.set_map(DROUGHT)
		assert_eq(paper.render_target_update_mode, SubViewport.UPDATE_ONCE)

	func test_the_game_goes_on_behind_the_map() -> void:
		purse.set_map(WORKING)
		await tap(KEY_M)
		press(KEY_W)
		await ticks(60)
		release(KEY_W)
		assert_lt(feet().z, -1.5, "she walks")
		assert_true(map.is_unfolded())
		assert_false(get_tree().paused)

	func test_a_weapon_puts_the_map_away() -> void:
		purse.set_map(WORKING)
		await tap(KEY_M)
		await tap(KEY_Q)
		await ticks(30)
		assert_true(weapons.is_gun_out())
		assert_false(map.is_unfolded())
		# And the other way round.
		await tap(KEY_M)
		await ticks(30)
		assert_true(map.is_unfolded())
		assert_false(weapons.is_gun_out())

	func test_no_prompt_lies_over_the_map_and_both_hands_hold_it() -> void:
		var reach: Label = player.get_node("%Reach")
		purse.set_map(WORKING)
		purse.add_matches(10)
		await _offer(RAG_OFFER)
		assert_true(reach.visible)
		await tap(KEY_M)
		await ticks(3)
		assert_false(reach.visible)
		await tap(KEY_E)
		assert_eq(purse.get_rags(), 0)
		await tap(KEY_M)
		await ticks(3)
		assert_true(reach.visible)

	func test_she_cannot_hold_the_map_while_she_swims() -> void:
		purse.set_map(WORKING)
		await tap(KEY_M)
		WaterSystem.set_state_immediately(SURGE)
		assert_true(await until(func() -> bool: return player.get_motion() == Player.Motion.SWIM, 3.0))
		await ticks(3)
		assert_false(map.is_unfolded())
		await tap(KEY_M)
		assert_false(map.is_unfolded())

	func test_she_cannot_hold_the_map_on_rungs() -> void:
		add_block(Vector3(0.0, 3.2, -2.0), Vector3(4.0, 3.2, 2.0))
		add_rungs(Vector3(0.0, 0.0, -1.0), 3.2)
		purse.set_map(WORKING)
		await tap(KEY_M)
		assert_true(map.is_unfolded())
		press(KEY_W)
		assert_true(await until(func() -> bool: return player.get_motion() == Player.Motion.CLIMB, 3.0))
		await ticks(3)
		release(KEY_W)
		assert_false(map.is_unfolded())
		await tap(KEY_M)
		assert_eq(player.get_motion(), Player.Motion.CLIMB)
		assert_false(map.is_unfolded())

	func test_a_failure_folds_the_map() -> void:
		purse.set_map(WORKING)
		await tap(KEY_M)
		player.set_held(true)
		await ticks(3)
		assert_false(map.is_unfolded())
		await tap(KEY_M)
		assert_false(map.is_unfolded())

	func test_every_letter_and_every_way_can_be_drawn() -> void:
		var words: PackedStringArray = MapSheet.get_words()
		for state: WaterSystem.State in [DROUGHT, WORKING, SURGE]:
			assert_has(words, tr(MapSheet.WATER_NAMES[state]))
		for letter: String in "".join(words).replace(" ", ""):
			assert_true(MapLetters.STROKES.has(letter), "the letter " + letter)
		var random: RandomNumberGenerator = RandomNumberGenerator.new()
		assert_eq(MapLetters.write("МІСТ", 20.0, random).size(), 5, "strokes of four letters")
		assert_true("Є ХІД" in words and "ЗАКИНУТІ" in words and "ПОЗНАЧКИ" in words, "all kinds of names")
		for way: StringName in MapWays.get_ways():
			var signs: int = _signs_of(way).size()
			assert_ne(MapPlaces.WAY_LINES.has(way), signs > 0, "%s has a line, or signs at its ladders or stairs" % way)
			if signs == 0 and (MapWays.OPEN_IN[way] as Array).size() < 3:
				assert_true(MapPlaces.CROSSES.has(way), "%s can be crossed out" % way)

	func _signs_of(way: StringName) -> Array[MapPlaces.Thing]:
		return MapPlaces.THINGS.filter(func(thing: MapPlaces.Thing) -> bool: return thing.way == way)

	## Which ways are open is held against the level in TestWays, and where everything stands in
	## tests/test_player_map.gd.
	func test_the_sheet_shows_the_ways_and_the_name_of_its_water() -> void:
		var sheet: WatchedMapSheet = WatchedMapSheet.new()
		sheet.size = _sheet().size
		add_child_autofree(sheet)
		for state: WaterSystem.State in [DROUGHT, WORKING, SURGE]:
			sheet.forget()
			sheet.show_map(state, true)
			await wait_process_frames(2)
			var title: String = WaterSystem.State.keys()[state]
			for way: StringName in MapWays.get_ways():
				var is_open: bool = MapWays.is_open(way, state)
				assert_eq(sheet.ways.has(way), is_open, "%s is drawn, %s" % [way, title])
				for cross: Array in MapPlaces.CROSSES.get(way, []):
					var place: Vector2 = MapPlaces.at(cross[0] as StringName, cross[1] as Vector2)
					assert_eq(sheet.crosses.has(place), not is_open, "%s is crossed out, %s" % [way, title])
				for thing: MapPlaces.Thing in _signs_of(way):
					if not state in thing.states:
						continue
					var place: Vector2 = MapSheet.get_sign_place(thing)
					assert_eq(sheet.crosses.has(place), not is_open, "%s is crossed out, %s" % [thing.id, title])
					assert_has(sheet.signs, [thing.sign_name, place, MapSheet.RED if is_open else MapSheet.PENCIL], "%s, %s" % [thing.id, title])
			for other: WaterSystem.State in MapSheet.WATER_NAMES:
				var water_name: String = tr(MapSheet.WATER_NAMES[other])
				assert_eq(sheet.words.has(water_name), other == state, "%s, %s" % [water_name, title])


## What the map says about each state of the water, against the navigation of the level.
class TestWays:
	extends LevelWalkTest

	const ON_FOOT: int = LevelNavigation.WALK | LevelNavigation.CLIMB

	func test_the_ways_on_the_map_are_those_of_the_level() -> void:
		var market: Vector3 = (level.find_child("Market", true, false) as Marker3D).global_position
		var ends: Dictionary[StringName, PackedVector3Array] = {
			&"footbridge": [Vector3(0.0, QUAY_Y, 36.0), END_BRIDGE],
			&"quays": [Vector3(-5.0, QUAY_Y, -16.0), END_BRIDGE, market],
			&"quay_ladders": [Vector3(8.3, QUAY_Y, 21.4), Vector3(2.7, LOWEST_TIER_Y, 15.0)],
			&"lowest_tier": [Vector3(2.7, LOWEST_TIER_Y, 15.0), Vector3(-2.7, LOWEST_TIER_Y, -15.0)],
			&"lower_stairs_up": [Vector3(2.7, LOWEST_TIER_Y, 15.0), Vector3(2.7, MIDDLE_TIER_Y, 15.0)],
			&"lower_stairs_down": [Vector3(2.7, MIDDLE_TIER_Y, 15.0), Vector3(2.7, LOWEST_TIER_Y, 15.0)],
			&"long_ladders": [Vector3(-4.2, QUAY_Y, 19.5), Vector3(-2.7, MIDDLE_TIER_Y, 19.0)],
			&"middle_tier": [Vector3(2.7, MIDDLE_TIER_Y, 19.0), Vector3(2.7, MIDDLE_TIER_Y, -19.0)],
			&"bell_room": [Vector3(2.7, MIDDLE_TIER_Y, 19.0), Vector3(2.7, MIDDLE_TIER_Y, 25.0)],
			&"upper_stairs": [Vector3(2.7, MIDDLE_TIER_Y, 15.0), Vector3(2.7, TOP_TIER_Y, 15.0)],
			&"top_tier": [Vector3(2.7, TOP_TIER_Y, 15.0), Vector3(-2.7, TOP_TIER_Y, -15.0)],
		}
		var navigation: LevelNavigation = get_tree().get_first_node_in_group(LevelNavigation.GROUP)
		for state: WaterSystem.State in [DROUGHT, WORKING, SURGE]:
			WaterSystem.set_state_immediately(state)
			# The boat notices it in its next step.
			await wait_physics_frames(2)
			for way: StringName in MapWays.get_ways():
				var is_open: bool
				if way == &"boat":
					# It can be called to the jetty where it is not.
					is_open = ferry().find_children("CallTo*", "Interactable").any(
						func(call: Node) -> bool: return (call as Interactable).enabled)
				else:
					var places: PackedVector3Array = ends[way]
					var layers: int = ON_FOOT
					if way == &"long_ladders" and state == SURGE:
						# They begin under water then, and she swims to them.
						places[0].y = WaterSystem.get_height()
						layers = LevelNavigation.EVERYTHING
					is_open = range(places.size() - 1).all(
						func(index: int) -> bool: return navigation.can_reach(places[index], places[index + 1], layers))
				assert_eq(MapWays.is_open(way, state), is_open, "%s, %s" % [way, WaterSystem.State.keys()[state]])


## The five tubes of the level.
class TestTubes:
	extends LevelWalkTest

	const COUNT: int = 5
	const TUNNEL: Vector3 = Vector3(0.9, 3.1, 95.4)
	const BED_RUNGS: Vector3 = Vector3(1.2, BED_Y, 28.4)
	const TOP_STAIR: Vector3 = Vector3(-4.875, MIDDLE_TIER_Y, 19.4)

	var tubes: Node3D
	var purse: PlayerPurse

	func before_each() -> void:
		super()
		purse = player.get_node("Purse")
		purse.pay(purse.get_matches())
		tubes = level.find_child("QuayEnd", true, false).get_parent()

	func _tube(tube_name: String) -> Matches:
		return tubes.get_node(tube_name) as Matches

	func _take(tube_name: String) -> WalkStep:
		return WalkStep.use(_tube(tube_name).get_node("Interactable") as Interactable)

	func test_five_tubes_in_the_first_four_zones() -> void:
		var all: Array[Node] = level.find_children("*", "Matches", true, false)
		assert_eq(all.size(), COUNT)
		await wait_physics_frames(2)
		var zones: Dictionary[int, int] = {}
		var space: PhysicsDirectSpaceState3D = level.get_world_3d().direct_space_state
		for node: Node in all:
			var tube: Matches = node as Matches
			var thing: Interactable = tube.get_node("Interactable")
			assert_eq(thing.gives, &"matches")
			assert_eq(thing.amount, BALANCE.matches_in_tube)
			assert_eq(thing.price, 0)
			var place: Vector3 = tube.global_position
			zones[Zone.number_at(get_tree(), place + Vector3.UP * 0.1)] = 1
			assert_gt(place.y, BALANCE.water_level_drought_m, "%s is dry in a drought" % tube.name)
			assert_eq(tube.find_children("*", "Light3D", true, false).size(), 0)
			var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
				place + Vector3.UP * 0.5, place + Vector3.DOWN * 0.5, BodyProbe.GROUND_LAYERS)
			var hit: Dictionary = space.intersect_ray(ray)
			assert_false(hit.is_empty(), "%s lies on something" % tube.name)
			assert_almost_eq((hit["position"] as Vector3).y, place.y, 0.02, "%s lies on the ground" % tube.name)
		zones.sort()
		assert_eq(zones.keys(), [1, 2, 3, 4], "in each of these zones")

	func test_all_five_on_one_walk_and_never_again() -> void:
		var route: Array[WalkStep] = [WalkStep.to(TUNNEL), _take("Tunnel")]
		route.append_array(tunnel_to_end_bridge().slice(0, 1))
		route.append(WalkStep.to(Vector3(0.0, QUAY_Y, 28.4)))
		route.append_array(_footbridge_there())
		route.append(_take("Footbridge"))
		route.append_array(_footbridge_back())
		route.append_array(_quay_end_there())
		route.append(_take("QuayEnd"))
		route.append_array(_quay_end_back())
		route.append(WalkStep.climb_up(rungs(LONG_LADDER)))
		route.append_array(_top_tier_there())
		route.append(_take("TopTier"))
		route.append_array(_top_tier_back())
		route.append_array(_bell_room_there())
		route.append(_take("BellRoom"))
		var result: WalkResult = await walk(DROUGHT, START, route)
		assert_true(result.is_ok(), result.describe())
		assert_eq(purse.get_matches(), COUNT * BALANCE.matches_in_tube)
		assert_gt(purse.get_matches(), BALANCE.map_price_matches + BALANCE.rag_price_matches, "enough for one of each")
		player.player_failed.emit(&"hits")
		await wait_physics_frames(2)
		assert_eq(purse.get_matches(), COUNT * BALANCE.matches_in_tube)
		for node: Node in tubes.get_children():
			assert_true((node as Matches).is_taken(), "%s stays taken" % node.name)
			assert_false((node as Node3D).visible)

	## The one below the footbridge is dry only in a drought, the one on the quay not in a surge.
	func test_each_tube_can_be_left_again_when_it_is_dry() -> void:
		await _there_and_back("Footbridge", DROUGHT, Vector3(0.0, QUAY_Y, 28.4), _footbridge_there(), _footbridge_back())
		for state: WaterSystem.State in [DROUGHT, WORKING]:
			await _there_and_back("QuayEnd", state, END_BRIDGE, _quay_end_there(), _quay_end_back())
		for state: WaterSystem.State in [DROUGHT, WORKING, SURGE]:
			await _there_and_back("Tunnel", state, Vector3(0.0, 3.1, 93.0), [WalkStep.to(TUNNEL)],
				[WalkStep.to(Vector3(0.0, 3.1, 93.0))])
			var tier: Vector3 = Vector3(-2.7, MIDDLE_TIER_Y, 18.0)
			await _there_and_back("TopTier", state, tier, _top_tier_there(), _top_tier_back())
			await _there_and_back("BellRoom", state, Vector3(2.7, MIDDLE_TIER_Y, 18.0),
				_bell_room_there().slice(-2), [WalkStep.to(Vector3(2.7, MIDDLE_TIER_Y, 25.5)),
					WalkStep.to(Vector3(2.7, MIDDLE_TIER_Y, 18.0))])

	func _there_and_back(
		tube_name: String, state: WaterSystem.State, from: Vector3, there: Array[WalkStep], back: Array[WalkStep]
	) -> void:
		var title: String = "%s, %s" % [tube_name, WaterSystem.State.keys()[state]]
		var tube: Matches = _tube(tube_name)
		(tube.get_node("Interactable") as Interactable).enabled = true
		tube.show()
		var before: int = purse.get_matches()
		var route: Array[WalkStep] = there.duplicate()
		route.append(_take(tube_name))
		route.append_array(back)
		var result: WalkResult = await walk(state, from, route)
		assert_true(result.is_ok(), "%s: %s" % [title, result.describe()])
		assert_eq(purse.get_matches(), before + BALANCE.matches_in_tube, title)
		assert_does_not_have(result.motions, Player.Motion.SWIM, title + ": with a dry gun")

	func _footbridge_there() -> Array[WalkStep]:
		return [WalkStep.climb_down(rungs(BED_RUNGS)), WalkStep.to(Vector3(1.8, BED_Y, 27.6))]

	func _footbridge_back() -> Array[WalkStep]:
		return [WalkStep.climb_up(rungs(BED_RUNGS)), WalkStep.to(Vector3(0.0, QUAY_Y, 23.0)), WalkStep.to(END_BRIDGE)]

	func _quay_end_there() -> Array[WalkStep]:
		return [
			WalkStep.to(Vector3(3.6, QUAY_Y, 21.4)), WalkStep.to(Vector3(8.15, QUAY_Y, 21.4)),
			WalkStep.to(Vector3(8.15, QUAY_Y, -18.0)), WalkStep.to(Vector3(8.0, QUAY_Y, -20.0))]

	func _quay_end_back() -> Array[WalkStep]:
		return [
			WalkStep.to(Vector3(8.15, QUAY_Y, -18.0)), WalkStep.to(Vector3(8.15, QUAY_Y, 21.4)),
			WalkStep.to(Vector3(3.6, QUAY_Y, 21.4)), WalkStep.to(END_BRIDGE)]

	## From the middle tier at the head of the long ladder.
	func _top_tier_there() -> Array[WalkStep]:
		return [
			WalkStep.to(Vector3(-2.7, MIDDLE_TIER_Y, 18.4)), WalkStep.climb_up(rungs(TOP_STAIR)),
			WalkStep.to(Vector3(-3.0, TOP_TIER_Y, 20.6)), WalkStep.to(Vector3(-2.7, TOP_TIER_Y, 18.0)),
			WalkStep.to(Vector3(-2.7, TOP_TIER_Y, 11.0)), WalkStep.to(Vector3(2.7, TOP_TIER_Y, 11.0)),
			WalkStep.to(Vector3(2.7, TOP_TIER_Y, 20.0)), WalkStep.to(Vector3(5.0, TOP_TIER_Y, 20.6))]

	func _top_tier_back() -> Array[WalkStep]:
		return [
			WalkStep.to(Vector3(2.7, TOP_TIER_Y, 20.2)), WalkStep.to(Vector3(2.7, TOP_TIER_Y, 11.0)),
			WalkStep.to(Vector3(-2.7, TOP_TIER_Y, 11.0)), WalkStep.to(Vector3(-2.7, TOP_TIER_Y, 18.0)),
			WalkStep.to(Vector3(-3.0, TOP_TIER_Y, 20.6)), WalkStep.climb_down(rungs(TOP_STAIR)),
			WalkStep.to(Vector3(-2.7, MIDDLE_TIER_Y, 18.0))]

	func _bell_room_there() -> Array[WalkStep]:
		return [
			WalkStep.to(Vector3(-2.7, MIDDLE_TIER_Y, 11.0)), WalkStep.to(Vector3(2.7, MIDDLE_TIER_Y, 11.0)),
			WalkStep.to(Vector3(2.7, MIDDLE_TIER_Y, 20.4)), WalkStep.to(Vector3(2.7, MIDDLE_TIER_Y, 24.6)),
			WalkStep.to(Vector3(0.9, MIDDLE_TIER_Y, 28.2))]
