extends GutTest
## E skips what is said in a conversation: one line with each press, and line after line while the key is kept
## down. What is skipped counts as said. The real player, characters and VoicePlayer, first in a small place and
## then in the whole level: the guard, Hnat, Ostap, and the wheel of the old sluice, at which E has other work.


class TestInASmallPlace:
	extends PlayerTest

	const FOLDER: String = "res://actors/characters/%s.tscn"
	## Longer than the first moment of a line, in which nothing skips it.
	const A_WHILE_S: float = 0.6
	const RIGHT: int = 1
	const WRONG: int = 0
	const RUMOUR: StringName = &"resident_1_ladders_01"
	const WHISPER: StringName = &"resident_1_whisper_01"
	const MONOLOGUE: Array[StringName] = [&"hnat_offer_01", &"hnat_offer_02", &"hnat_offer_03"]

	## All lines that began or ended, in order, and the tick in which each began.
	var _heard: Array[StringName] = []
	var _over: Array[StringName] = []
	var _began: Dictionary[StringName, int] = {}
	var _tick: int = 0

	func before_each() -> void:
		add_block(Vector3.ZERO, Vector3(60.0, 0.5, 60.0))
		_heard.clear()
		_over.clear()
		_began.clear()
		# The hint does not take this for the conversation of the test before.
		VoicePlayer._since_talk_s = INF
		VoicePlayer.line_began.connect(_on_line_began)
		VoicePlayer.line_ended.connect(_on_line_ended)

	func after_each() -> void:
		VoicePlayer.line_began.disconnect(_on_line_began)
		VoicePlayer.line_ended.disconnect(_on_line_ended)
		VoicePlayer.break_off()
		VoicePlayer.break_off_rumour()
		super()
		Settings.reset()
		QuestState.start_level(Transform3D.IDENTITY)

	func _physics_process(_delta: float) -> void:
		_tick += 1

	func _on_line_began(id: StringName) -> void:
		_heard.append(id)
		_began[id] = _tick

	func _on_line_ended(id: StringName) -> void:
		_over.append(id)

	## The character at the origin, and the player right before.
	func _meet(scene: String, distance: float = 1.4) -> Character:
		var character: Character = (load(FOLDER % scene) as PackedScene).instantiate()
		character.rotation.y = PI
		add_child_autofree(character)
		await start_at(Vector3(0.0, 0.0, distance))
		return character

	func _seconds(seconds: float) -> void:
		await ticks(roundi(seconds / TICK_S))

	func _until_heard(id: StringName, seconds: float = 60.0) -> bool:
		return await until(func() -> bool: return id in _heard, seconds)

	func _until_over(character: Character, seconds: float) -> bool:
		return await until(func() -> bool: return not character.is_talking(), seconds)

	func _hint() -> Label:
		return VoicePlayer.get_node("Parts/SkipHint")

	func _prompt() -> String:
		var label: Label = player.get_node("Screen/Reach")
		return label.text if label.visible else ""

	func _lines_of(talks: Array[StringName]) -> Array[StringName]:
		var lines: Array[StringName] = []
		for talk: StringName in talks:
			lines.append_array(Talks.find(talk).lines)
		return lines

	# One press

	func test_a_press_ends_one_line_and_the_next_begins_at_once() -> void:
		await _meet("teofila")
		var lines: Array[StringName] = _lines_of([&"teofila_bell"])
		await tap(KEY_E)
		for index: int in range(1, 4):
			await _seconds(A_WHILE_S)
			var before: int = _tick
			await tap(KEY_E)
			assert_eq(_heard, lines.slice(0, index + 1), "one press, one line")
			assert_eq(_over, lines.slice(0, index))
			assert_between(_began[lines[index]] - before, 1, 4, "without a pause")
		assert_eq(QuestState.get_facts(), [] as Array[StringName], "she has not heard the end")

	func test_the_press_that_begins_the_talk_skips_nothing(pressed_again_after_s: float = use_parameters([-1.0, 0.02, 0.1])) -> void:
		await _meet("hnat")
		if pressed_again_after_s < 0.0:
			press(KEY_E)
			await _seconds(4.0)
			release(KEY_E)
		else:
			await tap(KEY_E)
			await _seconds(pressed_again_after_s)
			await tap(KEY_E)
			await _seconds(1.5)
		assert_eq(_heard, _lines_of([&"hnat_offer"]).slice(0, 1))
		assert_eq(_over, [] as Array[StringName])

	## The line has just changed by itself. The press was meant for the one before it.
	func test_a_press_as_a_line_ends_by_itself_does_not_end_the_next_one() -> void:
		await _meet("teofila")
		var lines: Array[StringName] = _lines_of([&"teofila_bell"])
		await tap(KEY_E)
		assert_true(await _until_heard(lines[1]))
		await tap(KEY_E)
		await _seconds(0.5)
		assert_eq(_heard, lines.slice(0, 2))

	# A key that is kept down

	func test_whoever_keeps_the_key_down_comes_to_the_end_in_a_second_or_two() -> void:
		var teofila: Character = await _meet("teofila")
		var talk: Talks.Talk = Talks.find(&"teofila_bell")
		await tap(KEY_E)
		await _seconds(A_WHILE_S)
		var before: int = _tick
		press(KEY_E)
		assert_true(await until(func() -> bool: return _over.size() == talk.lines.size(), 3.0))
		assert_between((_tick - before) * TICK_S, 1.0, 1.4, "seconds for %d lines" % talk.lines.size())
		await ticks(2)
		assert_eq(_heard, talk.lines)
		assert_eq(_over, talk.lines, "each has ended once")
		for index: int in range(2, talk.lines.size()):
			assert_between((_began[talk.lines[index]] - _began[talk.lines[index - 1]]) * TICK_S, 0.2, 0.45, talk.lines[index])
		assert_eq(QuestState.get_facts(), talk.teaches, "as if she had listened")
		# The same press does not begin the next talk, however long it lasts.
		await _seconds(2.0)
		assert_eq(_prompt(), "E – Поговорити")
		assert_false(teofila.is_talking())
		release(KEY_E)
		await ticks(3)
		await tap(KEY_E)
		assert_true(teofila.is_talking(), "a new one does")
		assert_eq(_heard[-1], _lines_of([&"teofila_ledger"])[0])

	## Nobody counts the lines while tapping.
	func test_a_press_too_many_does_not_begin_another_talk() -> void:
		var teofila: Character = await _meet("teofila")
		await tap(KEY_E)
		await _seconds(A_WHILE_S)
		var lines: Array[StringName] = _lines_of([&"teofila_bell"])
		for time: int in lines.size() + 2:
			await tap(KEY_E)
			await ticks(4)
		assert_eq(_heard, lines)
		assert_eq(_prompt(), "", "nobody can talk to her yet")
		await _seconds(0.6)
		assert_false(teofila.is_talking())
		assert_eq(_prompt(), "E – Поговорити")
		await tap(KEY_E)
		assert_true(teofila.is_talking(), "a moment later she can ask again")

	func test_with_another_key() -> void:
		var chosen: InputEventKey = InputEventKey.new()
		chosen.physical_keycode = KEY_G
		Settings.set_key(&"interact", chosen)
		await _meet("teofila")
		await tap(KEY_G)
		await _seconds(A_WHILE_S)
		assert_eq(_hint().text, "G – далі")
		await tap(KEY_E)
		assert_eq(_heard.size(), 1)
		await tap(KEY_G)
		assert_eq(_heard.size(), 2)

	# The guard

	func test_the_question_of_the_guard_waits_for_an_answer() -> void:
		var guard: Character = await _meet("footbridge_guard", 2.0)
		assert_true(await _until_heard(&"guard_mark_01", 3.0))
		await _seconds(A_WHILE_S)
		press(KEY_E)
		assert_true(await until(VoicePlayer.is_asking, 3.0))
		await _seconds(3.0)
		assert_true(VoicePlayer.is_asking(), "the key does not answer")
		for time: int in 3:
			release(KEY_E)
			await ticks(3)
			press(KEY_E)
			await ticks(3)
		assert_true(VoicePlayer.is_asking(), "nor does another press")
		assert_eq(_heard, _lines_of([&"guard_question"]))
		assert_false(_hint().visible)
		var before: int = _tick
		VoicePlayer.choose(RIGHT)
		await _seconds(1.0)
		assert_eq(_heard[-1], &"myroslava_mark_02", "a key that is still down skips nothing after the answer")
		release(KEY_E)
		await ticks(3)
		press(KEY_E)
		assert_true(await _until_over(guard, 10.0))
		var told: Array[StringName] = _lines_of([&"guard_question"])
		told.append_array([&"myroslava_mark_02"])
		told.append_array(_lines_of([&"guard_right", &"guard_who", &"guard_mission", &"guard_way"]))
		assert_eq(_heard, told, "all talks that follow, in one press")
		assert_lt((_tick - before) * TICK_S, 7.0)
		assert_eq(QuestState.get_facts(), [&"mark_was_named", &"guard_knows_who_she_is", &"mission_was_given",
				&"water_mark_answered"] as Array[StringName])

	## The press that has skipped up to the question ends there, however long it lasts.
	func test_a_key_kept_down_over_the_question_skips_nothing_after_the_answer() -> void:
		await _meet("footbridge_guard", 2.0)
		assert_true(await _until_heard(&"guard_mark_01", 3.0))
		await _seconds(A_WHILE_S)
		press(KEY_E)
		assert_true(await until(VoicePlayer.is_asking, 3.0))
		await _seconds(1.0)
		VoicePlayer.choose(RIGHT)
		await _seconds(1.0)
		assert_eq(_heard[-1], &"myroslava_mark_02")
		assert_true(VoicePlayer.is_talking(), "it still sounds")

	func test_a_wrong_answer_that_is_skipped_sends_her_back() -> void:
		var guard: Character = await _meet("footbridge_guard", 2.0)
		assert_true(await _until_heard(&"guard_mark_02", 60.0))
		assert_true(await until(VoicePlayer.is_asking, 10.0))
		VoicePlayer.choose(WRONG)
		await _seconds(A_WHILE_S)
		press(KEY_E)
		assert_true(await _until_over(guard, 3.0))
		assert_true(QuestState.knows(&"guard_sent_back"))
		await _seconds(2.0)
		assert_false(VoicePlayer.is_asking(), "he asks nothing before she has looked")

	## With a wet gun and a rag E has other work.
	func test_what_he_says_to_a_weapon_cannot_be_skipped() -> void:
		await _meet("footbridge_guard", 6.0)
		await tap(KEY_Q)
		await _seconds(1.5)
		press(KEY_W)
		assert_true(await _until_heard(&"guard_weapon_01", 5.0))
		release(KEY_W)
		await _assert_cannot_be_skipped(&"guard_weapon_01")

	# What cannot be skipped

	## Taps, and then keeps the key down. The line that sounds goes on.
	func _assert_cannot_be_skipped(line: StringName) -> void:
		assert_eq(_heard[-1], line)
		await _seconds(0.5)
		for time: int in 3:
			await tap(KEY_E)
		press(KEY_E)
		for tick: int in roundi(0.7 / TICK_S):
			assert_false(VoicePlayer.can_skip() or _hint().visible)
			await ticks(1)
		release(KEY_E)
		assert_eq(_heard[-1], line)
		assert_does_not_have(_over, line)

	func test_the_story_the_residents_and_a_call_cannot_be_skipped() -> void:
		await start_at(Vector3.ZERO)
		VoicePlayer.play(&"ostap_crack_01", player)
		await ticks(3)
		await _assert_cannot_be_skipped(&"ostap_crack_01")
		VoicePlayer.break_off()
		VoicePlayer.play_rumour(RUMOUR, player)
		await _assert_cannot_be_skipped(RUMOUR)
		VoicePlayer.break_off_rumour()
		VoicePlayer.play_whisper(WHISPER, player)
		await _assert_cannot_be_skipped(WHISPER)
		VoicePlayer.break_off_rumour()
		var talk: CharacterTalk = CharacterTalk.new()
		var caller: Node3D = add_child_autofree(Node3D.new())
		caller.add_child(talk)
		talk.call_out(&"sych_call_01", player)
		await ticks(3)
		await _assert_cannot_be_skipped(&"sych_call_01")
		assert_true(talk.is_going_on())

	# E has other work

	func test_a_thing_with_the_key_in_its_prompt_goes_first() -> void:
		var hnat: Character = await _meet("hnat")
		var thing: Interactable = Interactable.new()
		thing.prompt = "Узяти"
		thing.size = Vector3.ONE * 0.6
		thing.position = Vector3(1.2, 1.5, 1.4)
		add_child_autofree(thing)
		watch_signals(thing)
		await tap(KEY_E)
		await _seconds(A_WHILE_S)
		assert_true(_hint().visible)
		player.turn_to(-PI * 0.5)
		await ticks(3)
		assert_eq(_prompt(), "E – Узяти")
		assert_false(_hint().visible, "only one of them tells the key")
		press(KEY_E)
		await _seconds(1.0)
		assert_signal_emit_count(thing.used, 1)
		assert_eq(_heard.size(), 1, "the press belongs to the thing")
		# Not even when she looks away with the key down.
		player.turn_to(PI)
		await _seconds(1.0)
		assert_eq(_heard.size(), 1)
		release(KEY_E)
		await ticks(3)
		# A key that skips does not take what she happens to look at, and waits until she looks away.
		press(KEY_E)
		await ticks(3)
		assert_eq(_heard.size(), 2)
		player.turn_to(-PI * 0.5)
		await _seconds(1.0)
		assert_signal_emit_count(thing.used, 1)
		assert_eq(_heard.size(), 2)
		player.turn_to(0.0)
		assert_true(await _until_over(hnat, 3.0))
		assert_signal_emit_count(thing.used, 1)

	func test_a_text_without_a_key_does_not_hinder() -> void:
		await _meet("teofila")
		var thing: Interactable = Interactable.new()
		thing.prompt = "Замкнено"
		thing.only_tells = true
		thing.size = Vector3.ONE * 0.6
		thing.position = Vector3(1.2, 1.5, 1.4)
		add_child_autofree(thing)
		await tap(KEY_E)
		await _seconds(A_WHILE_S)
		player.turn_to(-PI * 0.5)
		await ticks(3)
		assert_eq(_prompt(), "Замкнено")
		assert_true(_hint().visible)
		await tap(KEY_E)
		assert_eq(_heard.size(), 2)

	func test_on_rungs_e_only_lets_go() -> void:
		await _meet("teofila")
		add_rungs(Vector3(0.9, 0.0, 0.6), 3.0)
		await tap(KEY_E)
		player.place_at(Vector3(0.9, 0.0, 1.2))
		press(KEY_W)
		assert_true(await until(func() -> bool: return player.get_motion() == Player.Motion.CLIMB, 2.0))
		await _seconds(A_WHILE_S)
		assert_eq(_heard.size(), 1)
		assert_false(_hint().visible)
		release(KEY_W)
		await tap(KEY_E)
		assert_eq(player.get_motion(), Player.Motion.WALK)
		assert_eq(_heard.size(), 1)

	func test_with_an_unfolded_map_too() -> void:
		await _meet("teofila")
		(player.get_node("Purse") as PlayerPurse).set_map(WaterSystem.State.WORKING)
		await tap(KEY_E)
		await tap(KEY_M)
		assert_true(player.reads_map())
		await _seconds(A_WHILE_S)
		await tap(KEY_E)
		assert_eq(_heard.size(), 2)
		assert_true(player.reads_map())

	# Broken off

	## She presses E and draws the weapon in the same moment.
	func test_a_line_that_is_broken_off_in_the_same_tick_is_not_over() -> void:
		var teofila: Character = await _meet("teofila")
		await tap(KEY_E)
		var last: StringName = _lines_of([&"teofila_bell"])[-1]
		assert_true(await _until_heard(last))
		await _seconds(A_WHILE_S)
		VoicePlayer.skip()
		player.place_at(Vector3(0.0, 0.0, BALANCE.talk_ends_at_m + 1.0))
		await ticks(5)
		assert_false(teofila.is_talking())
		assert_eq(QuestState.get_facts(), [] as Array[StringName])

	# The monologues of Hnat, which Rescue plays

	func test_a_monologue_can_be_skipped_while_she_is_held_and_led() -> void:
		await start_at(Vector3.ZERO)
		player.set_held(true)
		player.lead_to(Vector3(1.0, 0.0, 0.0))
		press(KEY_E)
		await _seconds(2.5)
		for line: StringName in MONOLOGUE:
			VoicePlayer.play(line, null, 0.0, true)
		await _seconds(2.0)
		assert_eq(_heard, MONOLOGUE.slice(0, 1), "the key was down before he began")
		assert_true(_hint().visible)
		release(KEY_E)
		await ticks(3)
		await tap(KEY_E)
		assert_eq(_heard, MONOLOGUE.slice(0, 2))
		press(KEY_E)
		assert_true(await until(func() -> bool: return not VoicePlayer.is_talking(), 1.5))
		assert_eq(_over, MONOLOGUE)
		player.let_go()
		player.set_held(false)
		await ticks(3)
		assert_almost_eq(feet(), Vector3(1.0, 0.0, 0.0), Vector3.ONE * 0.02)

	## What a key does that goes on being held when she is free again.
	func test_a_key_from_before_uses_nothing_when_she_is_free_again() -> void:
		await start_at(Vector3.ZERO)
		var thing: Interactable = Interactable.new()
		thing.prompt = "Узяти"
		thing.position = Vector3(0.0, 1.5, -1.2)
		add_child_autofree(thing)
		watch_signals(thing)
		player.set_held(true)
		press(KEY_E)
		await ticks(5)
		assert_eq(_prompt(), "", "nothing that she could use now")
		player.set_held(false)
		await ticks(5)
		assert_eq(_prompt(), "E – Узяти")
		assert_signal_not_emitted(thing.used)
		release(KEY_E)
		await ticks(2)
		await tap(KEY_E)
		assert_signal_emit_count(thing.used, 1)


class TestInTheLevel:
	extends CharactersLevelTest

	const TICK_S: float = 1.0 / 60.0
	const AT_THE_SEAT: Vector3 = Vector3(-8.6, PLATFORM_Y + 1.1, -93.6)

	var _tick: int = 0
	var _ended_at: Dictionary[StringName, int] = {}
	var _began_at: Dictionary[StringName, int] = {}

	func before_each() -> void:
		super()
		_tick = 0
		_ended_at.clear()
		_began_at.clear()
		VoicePlayer.line_began.connect(_note_beginning)
		VoicePlayer.line_ended.connect(_note_end)

	func after_each() -> void:
		Input.action_release(&"interact")
		VoicePlayer.line_began.disconnect(_note_beginning)
		VoicePlayer.line_ended.disconnect(_note_end)
		super()
		QuestState.start_level(Transform3D.IDENTITY)

	func has_passed_the_guard() -> bool:
		return false

	func _physics_process(_delta: float) -> void:
		_tick += 1

	func _note_beginning(id: StringName) -> void:
		_began_at[id] = _tick

	func _note_end(id: StringName) -> void:
		_ended_at[id] = _tick

	func _stand_and_look(feet: Vector3, at: Vector3) -> void:
		player.place_at(feet)
		await wait_physics_frames(2)
		var way: Vector3 = at - player.get_eyes()
		player.turn_to(atan2(-way.x, -way.z), atan2(way.y, Vector2(way.x, way.z).length()))
		await wait_physics_frames(3)

	func _tap() -> void:
		Input.action_press(&"interact")
		await wait_physics_frames(5)
		Input.action_release(&"interact")
		await wait_physics_frames(7)

	## Taps until the talk is over. Returns the seconds that it took.
	func _tap_through(character: Character) -> float:
		var before: int = _tick
		while character.is_talking() and _tick - before < 60.0 / TICK_S and not VoicePlayer.is_asking():
			await _tap()
		return (_tick - before) * TICK_S

	func _keep_down_until_over(character: Character) -> float:
		var before: int = _tick
		Input.action_press(&"interact")
		while character.is_talking() and _tick - before < 60.0 / TICK_S and not VoicePlayer.is_asking():
			await wait_physics_frames(1)
		Input.action_release(&"interact")
		await wait_physics_frames(2)
		return (_tick - before) * TICK_S

	func _lines_of(talks: Array[StringName]) -> Array[StringName]:
		var lines: Array[StringName] = []
		for talk: StringName in talks:
			lines.append_array(Talks.find(talk).lines)
		return lines

	## All that he has to say, from the bell to the dam. He gets up and draws the bolt as if she had listened.
	func test_ostap(is_kept_down: bool = use_parameters([false, true])) -> void:
		var known: Array[StringName] = [&"water_mark_answered", &"ostap_is_known", &"ostap_is_alive", &"keeper_taken_by_water"]
		QuestState.begin_stage(4)
		for fact: StringName in known:
			QuestState.learn(fact)
		WaterSystem.set_state_immediately(DROUGHT)
		await _stand_and_look(BEFORE_OSTAP, AT_THE_SEAT)
		var ostap: Character = _find("Ostap")
		await _tap()
		assert_true(ostap.is_talking())
		await wait_physics_frames(40)
		var took_s: float = await _keep_down_until_over(ostap) if is_kept_down else await _tap_through(ostap)
		gut.p("%.1f s for %d lines" % [took_s, _heard.size()])
		assert_eq(_heard, _lines_of([&"ostap_bell", &"ostap_water", &"ostap_dam"]))
		assert_lt(took_s, 7.0)
		var facts: Array[StringName] = known.duplicate()
		facts.append_array([&"ostap_rings_the_bell", &"bell_rings_by_itself", &"ostap_made_the_drought", &"dam_will_break"])
		var learned: Array[StringName] = QuestState.get_facts()
		for fact: StringName in facts:
			assert_has(learned, fact)
		var door: KeeperDoor = level.find_child("KeeperDoor", true, false) as KeeperDoor
		await wait_physics_frames(roundi((BALANCE.keeper_door_waits_s + BALANCE.door_open_s + 0.5) / TICK_S))
		assert_true(door.is_open(), "he has drawn the bolt")
		assert_false(ostap.is_talking(), "no press has begun another talk")

	func test_hnat() -> void:
		QuestState.learn(&"water_mark_answered")
		QuestState.begin_stage(2)
		WaterSystem.set_state_immediately(WORKING)
		var hnat: Character = _find("Hnat")
		await _stand_and_look(Vector3(-4.6, QUAY_Y, -17.6), hnat.global_position + Vector3.UP * 1.3)
		await _tap()
		assert_true(hnat.is_talking())
		await wait_physics_frames(40)
		var took_s: float = await _tap_through(hnat)
		gut.p("%.1f s for %d lines" % [took_s, _heard.size()])
		assert_lt(took_s, 3.0)
		assert_eq(_heard, _lines_of([&"hnat_offer"]))
		assert_true(QuestState.knows(&"hnat_pays_for_the_answer"))
		assert_eq(QuestState.get_stage(), 2)

	## He speaks first. The gate opens with his last word.
	func test_the_guard() -> void:
		QuestState.start_level(player.global_transform)
		WaterSystem.set_state_immediately(WORKING)
		var guard: Character = _find("FootbridgeGuard")
		await _stand_and_look(Vector3(0.0, QUAY_Y, 31.8), guard.global_position + Vector3.UP * 1.3)
		await wait_physics_frames(40)
		assert_eq(_heard, _lines_of([&"guard_question"]).slice(0, 1))
		await _tap_through(guard)
		assert_true(VoicePlayer.is_asking())
		await _tap()
		assert_true(VoicePlayer.is_asking())
		VoicePlayer.choose(1)
		await wait_physics_frames(40)
		var took_s: float = await _keep_down_until_over(guard)
		gut.p("%.1f s" % took_s)
		assert_lt(took_s, 6.0)
		assert_eq(_heard.slice(4), _lines_of([&"guard_right", &"guard_who", &"guard_mission", &"guard_way"]))
		assert_true(QuestState.knows(&"water_mark_answered"))

	## The dam has cracked and Ostap shouts. She keeps E down at the wheel: it turns, and he shouts to the end.
	func test_at_the_wheel_of_the_old_sluice_nothing_is_skipped() -> void:
		QuestState.learn(&"water_mark_answered")
		QuestState.learn(Story.DAM_WILL_BREAK)
		await wait_physics_frames(2)
		QuestState.begin_stage(QuestState.LAST_STAGE)
		var sluice: OldSluice = level.find_children("*", "OldSluice", true, false)[0] as OldSluice
		await _stand_and_look(LastWays.AT_WHEEL, (sluice.get_node("Wheel/Interactable") as Node3D).global_position)
		var hint: Label = VoicePlayer.get_node("Parts/SkipHint")
		while not _began_at.has(&"ostap_crack_01") and _tick < 1000:
			await wait_physics_frames(1)
		# With so much time that the wheel is not turned to its end before he is silent.
		var length_s: float = (load(Lines.find(&"ostap_crack_01").audio) as AudioStream).get_length()
		await wait_physics_frames(roundi((length_s - BALANCE.old_wheel_turn_s * 0.7) / TICK_S))
		Input.action_press(&"interact")
		await wait_physics_frames(3)
		assert_true(sluice.is_turning())
		while not _ended_at.has(&"ostap_crack_01") and _tick < 2000:
			assert_false(VoicePlayer.can_skip() or hint.visible)
			await wait_physics_frames(1)
		assert_between((_ended_at[&"ostap_crack_01"] - _began_at[&"ostap_crack_01"]) * TICK_S, length_s, length_s + 0.3)
		assert_true(sluice.is_turning())
		assert_gt(sluice.get_lift(), 0.3, "meanwhile the wheel has turned")
