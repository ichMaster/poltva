extends PlayerTest
## The named characters and the guard in a small place: conversations begun with E, turns,
## facts, breaking off, talks that lead on, the prompt, the drawn weapon, Ostap's way out after
## the choice, and the guard's question with all its answers. Where they stand in the level is in test_characters_in_level.gd.

const FOLDER: String = "res://actors/characters/%s.tscn"
const SCENES: Dictionary[StringName, String] = {
	&"teofila": "teofila", &"hnat": "hnat", &"yurchyk": "yurchyk", &"ostap": "ostap", &"guard": "footbridge_guard",
	&"sych": "sych",
}
const STATES: Array[WaterSystem.State] = [
	WaterSystem.State.DROUGHT, WaterSystem.State.WORKING, WaterSystem.State.SURGE]
const ANSWERED: StringName = &"water_mark_answered"
const WITH_WEAPON: String = "Сховайте зброю, щоб поговорити"
## The answers in the order of the talks, and which of them is right.
const RIGHT: int = 1
const WRONG: int = 0
const RIGHT_AGAIN: int = 2
const WRONG_AGAIN: int = 1
## A mouth is not farther beside the middle of the body than this.
const MOUTH_WITHIN_M: float = 0.5

## All lines that began, in order.
var _heard: Array[StringName] = []


func before_each() -> void:
	add_block(Vector3.ZERO, Vector3(60.0, 0.5, 60.0))
	_heard.clear()
	VoicePlayer.line_began.connect(_on_line_began)


func after_each() -> void:
	VoicePlayer.line_began.disconnect(_on_line_began)
	VoicePlayer.break_off()
	WaterSystem.set_physics_process(true)
	super()
	QuestState.start_level(Transform3D.IDENTITY)


func _on_line_began(id: StringName) -> void:
	_heard.append(id)


## A character who stands at the origin and looks to where the player comes from, which is +z.
func _add(who: StringName, place: Vector3 = Vector3.ZERO) -> Character:
	var character: Character = (load(FOLDER % SCENES[who]) as PackedScene).instantiate()
	character.position = place
	character.rotation.y = PI
	add_child_autofree(character)
	return character


## The character, and the player right before him, looking at him.
func _meet(who: StringName, distance: float = 1.4) -> Character:
	var character: Character = _add(who)
	await start_at(Vector3(0.0, 0.0, distance))
	return character


func _prompt() -> String:
	var label: Label = player.get_node("Screen/Reach")
	return label.text if label.visible else ""


func _until_silent(seconds: float = 60.0) -> bool:
	return await until(func() -> bool: return not VoicePlayer.is_talking(), seconds)


func _until_heard(id: StringName, seconds: float = 60.0) -> bool:
	return await until(func() -> bool: return id in _heard, seconds)


func _until_asked() -> bool:
	return await until(VoicePlayer.is_asking, 40.0)


## Tells every fact that a character could ask for, except some.
func _learn_all_but(facts: Array[StringName] = []) -> void:
	for talk: Talks.Talk in Talks.get_all():
		for fact: StringName in talk.unless + talk.requires:
			if not fact in facts and not fact in QuestState.CHOICE_FACTS.values():
				QuestState.learn(fact)


# A conversation


func test_e_begins_the_first_talk_and_its_end_teaches_the_facts() -> void:
	var teofila: Character = await _meet(&"teofila")
	assert_eq(_prompt(), "E – Поговорити")
	var talk: Talks.Talk = Talks.find(&"teofila_bell")
	var clips: Dictionary[StringName, StringName] = {}
	var facts_at: Dictionary[StringName, int] = {}
	VoicePlayer.line_began.connect(func(id: StringName) -> void: facts_at[id] = QuestState.get_facts().size())
	await tap(KEY_E)
	for line: StringName in talk.lines:
		assert_true(await _until_heard(line), "%s begins" % line)
		await ticks(20)
		clips[line] = teofila.get_clip()
		assert_eq(_prompt(), "", "no prompt during %s" % line)
	assert_true(await _until_silent())
	await ticks(3)
	assert_eq(_heard, talk.lines, "each line once and in order")
	for line: StringName in talk.lines:
		assert_eq(facts_at[line], 0, "nothing is learned before the end")
		var is_hers: bool = Lines.find(line).speaker == &"myroslava"
		assert_eq(clips[line], &"idle" if is_hers else &"talk", "the clip during %s" % line)
	assert_eq(QuestState.get_facts(), talk.teaches)
	assert_eq(_prompt(), "E – Поговорити", "she can ask again")
	await tap(KEY_E)
	await ticks(3)
	assert_eq(_heard[-1], Talks.find(&"teofila_ledger").lines[0], "and another talk follows")


## Her own voice is not to be heard more from one side than from the other.
func test_every_line_comes_from_the_mouth_of_its_speaker() -> void:
	var teofila: Character = await _meet(&"teofila", 1.8)
	var sound: AudioStreamPlayer3D = VoicePlayer.find_child("StorySound", true, false)
	var talk: Talks.Talk = Talks.find(&"teofila_bell")
	var speakers: Dictionary[StringName, bool] = {}
	await tap(KEY_E)
	for line: StringName in talk.lines:
		assert_true(await _until_heard(line), "%s begins" % line)
		await ticks(3)
		var is_hers: bool = Lines.find(line).speaker == &"myroslava"
		speakers[Lines.find(line).speaker] = true
		var speaker: Node3D = player if is_hers else teofila
		var from: Vector3 = sound.global_position - speaker.global_position
		assert_lt(Vector2(from.x, from.z).length(), MOUTH_WITHIN_M, "%s comes from its speaker" % line)
		assert_between(from.y, 1.2, 1.8, "%s comes from the height of a mouth" % line)
		if is_hers:
			assert_eq(sound.panning_strength, 0.0, line)
		else:
			assert_gt(sound.panning_strength, 0.0, line)
	assert_eq(speakers.size(), 2, "both have said something")


func test_facts_come_in_the_order_of_the_file() -> void:
	await _meet(&"teofila")
	QuestState.learn(&"bell_rings_by_itself")
	await tap(KEY_E)
	assert_true(await _until_heard(&"teofila_ledger_04"))
	assert_true(await _until_silent())
	await ticks(3)
	assert_eq(QuestState.get_facts(), [&"bell_rings_by_itself", &"water_is_counted", &"keeper_taken_by_water"] as Array[StringName])


## A press in the first moment of a line, in which it may still be the one that has begun the conversation, does not
## skip it, and never begins it again. How lines are skipped: test_skip_talk.gd.
func test_e_right_after_a_line_has_begun_does_nothing() -> void:
	await _meet(&"teofila")
	await tap(KEY_E)
	assert_true(await _until_heard(&"teofila_bell_02"))
	for time: int in 3:
		await tap(KEY_E)
	assert_true(await _until_silent())
	assert_eq(_heard, Talks.find(&"teofila_bell").lines)


func test_the_same_short_talks_take_turns() -> void:
	await _meet(&"teofila")
	_learn_all_but([&"ostap_is_alive"])
	for time: int in 4:
		await tap(KEY_E)
		await ticks(3)
		# Somebody else ends it, so that the test does not wait for the whole line.
		VoicePlayer.break_off()
		await ticks(3)
	assert_eq(_heard, [&"teofila_short_01", &"teofila_short_02", &"teofila_short_03", &"teofila_short_01"] as Array[StringName])


func test_the_bell_does_not_stop_a_conversation() -> void:
	var teofila: Character = await _meet(&"teofila")
	await tap(KEY_E)
	assert_true(await _until_heard(&"myroslava_bell_02"))
	QuestState.ring_bell()
	var began: int = _heard.size()
	await ticks(int(BALANCE.bell_mask_s * 0.95 / TICK_S))
	assert_true(teofila.is_talking())
	assert_gt(_heard.size(), began, "the next line has begun while the bell still rings")


func test_the_prompt_is_away_for_everybody_while_somebody_talks() -> void:
	var teofila: Character = await _meet(&"teofila")
	var yurchyk: Character = _add(&"yurchyk", Vector3(1.2, 0.0, 1.0))
	await ticks(3)
	assert_true(yurchyk.can_talk())
	await tap(KEY_E)
	player.turn_to(-PI * 0.4)
	await ticks(3)
	assert_eq(_prompt(), "", "she looks at Yurchyk now")
	await tap(KEY_E)
	assert_false(yurchyk.is_talking())
	assert_true(teofila.is_talking())
	VoicePlayer.break_off()
	await ticks(4)
	assert_eq(_prompt(), "E – Поговорити")


func test_the_character_turns_to_her_and_back() -> void:
	var hnat: Character = await _meet(&"hnat")
	player.place_at(Vector3(1.4, 0.0, 0.0), PI * 0.5)
	await ticks(3)
	await tap(KEY_E)
	assert_true(hnat.is_talking())
	await ticks(150)
	assert_almost_eq(_looks_at(hnat).dot(Vector3.RIGHT), 1.0, 0.02, "he looks at her")
	assert_eq(hnat.get_clip(), &"talk" if hnat.is_talking() else &"idle")
	VoicePlayer.break_off()
	# The rest can turn him aside for a while, so it is a question of when.
	assert_true(await until(func() -> bool: return _looks_at(hnat).dot(Vector3.BACK) > 0.99, 60.0), "he turns back")


func _face_of(character: Character) -> Vector4:
	return (character.find_children("*", "Figure", true, false)[0] as Figure).get_face()


func test_the_mouth_moves_with_the_voice_and_the_eyes_follow_her() -> void:
	pictures_often()
	var teofila: Character = await _meet(&"teofila")
	await until(func() -> bool: return _face_of(teofila).w == 1.0, 2.0)
	assert_eq(_face_of(teofila).w, 1.0, "the eyes follow whoever stands before her")
	assert_eq(_face_of(teofila).z, 0.0, "silent")
	await tap(KEY_E)
	assert_true(await until(func() -> bool: return _face_of(teofila).z == 1.0, 5.0), "the mouth moves")
	assert_true(VoicePlayer.is_talking())
	VoicePlayer.break_off()
	assert_true(await until(func() -> bool: return _face_of(teofila).z == 0.0, 0.5), "and rests in silence")


func test_somebody_beside_a_character_is_looked_at() -> void:
	pictures_often()
	# Two metres away and aside: the feet stay, only the head turns.
	var hnat: Character = _add(&"hnat")
	await start_at(Vector3(1.6, 0.0, 1.2))
	assert_true(await until(func() -> bool: return absf(_face_of(hnat).x) > 0.5, 3.0), "the head turns to her")
	var side: float = signf(_face_of(hnat).x)
	player.place_at(Vector3(-1.6, 0.0, 1.2), 0.0)
	assert_true(await until(func() -> bool: return _face_of(hnat).x * side < -0.5, 3.0), "and follows to the other side")
	player.place_at(Vector3(0.0, 0.0, 7.0), 0.0)
	assert_true(await until(func() -> bool: return absf(_face_of(hnat).x) < 0.05, 3.0), "nobody is near")


func _looks_at(character: Character) -> Vector3:
	return -character.get_figure().global_basis.z.normalized()


# Breaking off


## Begins the talk and waits for its second line.
func _in_the_middle_of_a_talk() -> Character:
	var teofila: Character = await _meet(&"teofila")
	await tap(KEY_E)
	assert_true(await _until_heard(&"teofila_bell_02"))
	return teofila


func _assert_broken_off(teofila: Character, why: String) -> void:
	assert_false(teofila.is_talking(), why)
	assert_false(VoicePlayer.is_talking(), "%s: silence" % why)
	assert_eq(QuestState.get_facts(), [] as Array[StringName], "%s: nothing learned" % why)


func test_the_talk_ends_when_she_walks_away() -> void:
	var teofila: Character = await _in_the_middle_of_a_talk()
	press(KEY_S)
	assert_true(await until(func() -> bool: return not teofila.is_talking(), 5.0))
	release(KEY_S)
	assert_almost_eq(feet().z, BALANCE.talk_ends_at_m, 0.15, "at the distance of the balance")
	_assert_broken_off(teofila, "too far")
	player.place_at(Vector3(0.0, 0.0, 1.4))
	await ticks(3)
	_heard.clear()
	await tap(KEY_E)
	await ticks(3)
	assert_eq(_heard, [&"myroslava_bell_01"] as Array[StringName], "it begins anew")


func test_the_talk_goes_on_while_she_walks_around_near() -> void:
	var teofila: Character = await _in_the_middle_of_a_talk()
	for key: Key in [KEY_S, KEY_A, KEY_W, KEY_D] as Array[Key]:
		press(key)
		await ticks(40)
		release(key)
	assert_true(teofila.is_talking())


## The prompt tells her what to do, without a key, because E does nothing.
func test_a_drawn_weapon_ends_the_talk_and_the_prompt_says_why() -> void:
	var teofila: Character = await _in_the_middle_of_a_talk()
	await _draw_weapon()
	await ticks(3)
	_assert_broken_off(teofila, "a weapon")
	assert_eq(_prompt(), WITH_WEAPON)
	player.place_at(Vector3(-1.4, 0.0, 0.0), -PI * 0.5)
	await ticks(150)
	assert_almost_eq(_looks_at(teofila).dot(Vector3.LEFT), 1.0, 0.02, "she keeps her eyes on the weapon")
	assert_eq(teofila.get_clip(), &"idle")
	_heard.clear()
	await tap(KEY_E)
	await ticks(5)
	assert_eq(_heard, [] as Array[StringName], "E does nothing")
	assert_eq(_prompt(), WITH_WEAPON)
	await tap(KEY_Q)
	assert_true(await until(func() -> bool: return _prompt() == "E – Поговорити", 3.0), "the weapon is away")
	await tap(KEY_E)
	assert_true(teofila.is_talking())


func _draw_weapon() -> void:
	await tap(KEY_Q)
	assert_true(await until(func() -> bool: return player.get_target_body().holds_weapon, 2.0))


## The prompt has no key, so E is free for the rag.
func test_beside_a_character_the_wet_gun_can_be_wiped() -> void:
	await _meet(&"teofila")
	var purse: PlayerPurse = player.get_node("Purse")
	var weapons: PlayerWeapons = player.get_node("Camera/Weapons")
	purse.add_rags(1)
	weapons.set_damp(true)
	await _draw_weapon()
	await ticks(3)
	assert_eq(_prompt(), WITH_WEAPON)
	await tap(KEY_E)
	assert_false(weapons.is_damp())
	assert_eq(purse.get_rags(), 0)


func test_no_map_is_given_to_a_weapon() -> void:
	await _come_to_the_board(BALANCE.map_price_matches)
	var purse: PlayerPurse = player.get_node("Purse")
	await _draw_weapon()
	await ticks(3)
	assert_eq(_prompt(), "Сховайте зброю, щоб узяти мапу", "nobody buys one here")
	await tap(KEY_E)
	assert_false(purse.has_map())
	await tap(KEY_Q)
	assert_true(await until(func() -> bool: return _prompt() == "E – Узяти мапу", 3.0), "the weapon is away")
	await tap(KEY_E)
	assert_true(purse.has_map(PlayerPurse.FREE_MAP))
	assert_eq(purse.get_matches(), BALANCE.map_price_matches)


func test_with_a_weapon_there_is_no_prompt_while_somebody_talks() -> void:
	var teofila: Character = await _meet(&"teofila")
	await _draw_weapon()
	VoicePlayer.play(&"yurchyk_maps_01", player)
	await ticks(3)
	assert_eq(_prompt(), "")
	VoicePlayer.break_off()
	await ticks(3)
	assert_eq(_prompt(), WITH_WEAPON)
	assert_false(teofila.can_talk())


func test_a_failure_ends_the_talk_also_in_its_last_tick() -> void:
	var teofila: Character = await _in_the_middle_of_a_talk()
	QuestState.report_failure(&"hits")
	await ticks(3)
	_assert_broken_off(teofila, "a failure")
	player.place_at(Vector3(0.0, 0.0, 1.4))
	await ticks(3)
	await tap(KEY_E)
	assert_true(await _until_heard(&"teofila_bell_03"))
	var fail: Callable = func(id: StringName) -> void:
		if id == &"teofila_bell_03":
			QuestState.report_failure(&"hits")
	VoicePlayer.line_ended.connect(fail)
	assert_true(await _until_silent())
	await ticks(3)
	VoicePlayer.line_ended.disconnect(fail)
	_assert_broken_off(teofila, "a failure at the end of the last line")


## What a line teaches is hers as soon as the line is over, and not before.
func test_a_fact_of_a_line_stays_when_the_talk_is_broken_off_afterwards() -> void:
	var ostap: Character = await _meet(&"ostap")
	var known_at: Dictionary[StringName, bool] = {}
	var on_began: Callable = func(id: StringName) -> void: known_at[id] = QuestState.knows(&"ostap_is_known")
	VoicePlayer.line_began.connect(on_began)
	await tap(KEY_E)
	assert_true(await _until_heard(&"myroslava_ostap_05"))
	VoicePlayer.line_began.disconnect(on_began)
	assert_eq(known_at, {
		&"ostap_first_01": false, &"myroslava_ostap_04": false, &"ostap_first_02": false, &"myroslava_ostap_05": true,
	} as Dictionary[StringName, bool])
	player.place_at(Vector3(0.0, 0.0, 9.0))
	await ticks(3)
	assert_false(ostap.is_talking())
	assert_eq(QuestState.get_facts(), [&"ostap_is_known"] as Array[StringName], "and nothing of the end")


func test_a_line_that_is_broken_off_teaches_nothing() -> void:
	await _meet(&"ostap")
	for step: String in ["she goes", "she fails", "somebody ends it"]:
		await tap(KEY_E)
		_heard.clear()
		assert_true(await _until_heard(&"ostap_first_02"))
		await ticks(20)
		match step:
			"she goes":
				player.place_at(Vector3(0.0, 0.0, 9.0))
			"she fails":
				QuestState.report_failure(&"hits")
			"somebody ends it":
				VoicePlayer.break_off()
		await ticks(3)
		assert_false(VoicePlayer.is_talking(), step)
		assert_eq(QuestState.get_facts(), [] as Array[StringName], step)
		player.place_at(Vector3(0.0, 0.0, 1.4))
		await ticks(3)


## He answers her at once, and by then the subtitle has his name.
func test_the_subtitle_names_ostap_as_soon_as_she_does() -> void:
	await _meet(&"ostap")
	QuestState.learn(&"someone_eats_behind_the_wall")
	QuestState.learn(&"keeper_taken_by_water")
	var names: Array[String] = []
	var on_began: Callable = func(id: StringName) -> void:
		names.append("%s %s" % [id, (VoicePlayer.get_node("Parts/Subtitle/Rows/First/Name") as Label).text])
	VoicePlayer.line_began.connect(on_began)
	await tap(KEY_E)
	assert_true(await _until_heard(&"ostap_guessed_01"))
	VoicePlayer.line_began.disconnect(on_began)
	assert_eq(names, ["myroslava_ostap_01 Мирослава:", "ostap_guessed_01 Остап:"] as Array[String])


## In the level Hnat climbs a ladder, here he only walks. The prompt would come up in every tick
## in which the Interactable is enabled.
func test_nobody_can_be_spoken_to_on_the_way() -> void:
	var up: Marker3D = Marker3D.new()
	up.position = Vector3(12.0, 0.0, 0.0)
	add_child_autofree(up)
	var hnat: Character = (load(FOLDER % SCENES[&"hnat"]) as PackedScene).instantiate()
	hnat.way = [up]
	add_child_autofree(hnat)
	await start_at(Vector3(6.0, 0.0, 2.0))
	var reach: Interactable = hnat.get_node("Interactable")
	assert_true(reach.enabled, "before he goes")
	WaterSystem.request_state(WaterSystem.State.SURGE)
	assert_true(await until(hnat.is_on_the_way, 5.0), "he goes")
	var ticks_on_the_way: int = 0
	while hnat.is_on_the_way() and ticks_on_the_way < 1200:
		assert_false(reach.enabled, "on the way, tick %d" % ticks_on_the_way)
		assert_false(hnat.can_talk(), "on the way, tick %d" % ticks_on_the_way)
		ticks_on_the_way += 1
		await ticks(1)
	assert_between(ticks_on_the_way, 60, 1199)
	assert_almost_eq(hnat.global_position, up.position, Vector3.ONE * 0.05)
	await ticks(1)
	assert_true(reach.enabled, "once he is there")


func test_a_character_that_leaves_the_level_falls_silent() -> void:
	var teofila: Character = await _in_the_middle_of_a_talk()
	teofila.free()
	assert_false(VoicePlayer.is_talking())
	await ticks(3)


## GUT lets the test fail if anything reports an error.
func test_a_character_outside_the_tree_leaves_the_water_alone() -> void:
	var hnat: Character = await _meet(&"hnat")
	remove_child(hnat)
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	WaterSystem.request_state(WaterSystem.State.DROUGHT)
	add_child(hnat)
	await ticks(3)
	assert_eq(_prompt(), "E – Поговорити", "back in the level")


# Talks that lead on


## Ostap, who knows her already. His talk about the bell leads to the one about the dam.
func _meet_ostap() -> Character:
	var ostap: Character = await _meet(&"ostap")
	QuestState.learn(&"ostap_is_alive")
	return ostap


func test_a_talk_goes_on_with_the_one_to_which_it_leads() -> void:
	var ostap: Character = await _meet_ostap()
	var first: Talks.Talk = Talks.find(&"ostap_bell")
	var second: Talks.Talk = Talks.find(first.leads_to)
	assert_not_null(second)
	# Only two of them: the second one leads on as well.
	QuestState.learn(&"dam_will_break")
	watch_signals(ostap.get_node("Talk"))
	await tap(KEY_E)
	assert_true(await _until_heard(first.lines[-1]))
	assert_true(await _until_silent())
	await ticks(2)
	assert_eq(_heard, first.lines)
	for fact: StringName in first.teaches:
		assert_true(QuestState.knows(fact), "%s is hers before the next talk" % fact)
	var breath: int = 0
	while not second.lines[0] in _heard and breath < 200:
		assert_true(ostap.is_talking(), "the conversation is not over")
		assert_eq(_prompt(), "", "so there is no prompt")
		breath += 1
		await ticks(1)
	assert_between(breath * TICK_S, 0.4, 1.2, "a short breath, and no E")
	assert_true(await _until_heard(second.lines[-1], 120.0))
	assert_true(await _until_silent())
	await ticks(3)
	assert_eq(_heard, first.lines + second.lines, "both talks, each line once")
	for fact: StringName in second.get_facts():
		assert_true(QuestState.knows(fact), fact)
	assert_signal_emit_count(ostap.get_node("Talk") as CharacterTalk, "ended", 1)
	assert_eq(_prompt(), "E – Поговорити")


## Without a fact that the second one asks for, or with one that it must not have.
func test_a_talk_does_not_lead_to_one_that_is_not_true() -> void:
	var ostap: Character = await _meet(&"ostap")
	for fact: StringName in [&"", &"dam_will_break"] as Array[StringName]:
		QuestState.start_level(Transform3D.IDENTITY)
		if fact != &"":
			QuestState.learn(&"ostap_is_alive")
			QuestState.learn(fact)
		_begin_short_talk(ostap)
		assert_true(await _until_silent())
		await ticks(3)
		assert_false(ostap.is_talking(), "it is over at once")
		assert_eq(_prompt(), "E – Поговорити")
		await ticks(120)
	assert_eq(_heard, [&"ostap_short_01", &"ostap_short_01"] as Array[StringName])


## One line that teaches the name of the bell ringer and leads to the talk about the dam.
func _begin_short_talk(ostap: Character) -> void:
	var talk: Talks.Talk = Talks.Talk.new()
	talk.lines = [&"ostap_short_01"]
	talk.teaches = [&"ostap_rings_the_bell", &"ostap_made_the_drought"]
	talk.leads_to = &"ostap_dam"
	(ostap.get_node("Talk") as CharacterTalk).begin(talk, player)


## To the pause between the two talks.
func _come_to_the_breath(ostap: Character) -> void:
	QuestState.start_level(Transform3D.IDENTITY)
	QuestState.learn(&"ostap_is_alive")
	player.place_at(Vector3(0.0, 0.0, 1.4))
	await ticks(2)
	_heard.clear()
	_begin_short_talk(ostap)
	assert_true(await until(func() -> bool: return QuestState.knows(&"ostap_rings_the_bell"), 20.0))
	assert_true(ostap.is_talking())
	assert_false(VoicePlayer.is_talking(), "it is quiet")


func test_what_breaks_a_talk_off_does_so_in_the_breath_too() -> void:
	var ostap: Character = await _meet(&"ostap")
	for step: String in ["she goes", "she fails", "she learns it elsewhere", "she draws a weapon"]:
		await _come_to_the_breath(ostap)
		match step:
			"she goes":
				player.place_at(Vector3(0.0, 0.0, 9.0))
			"she fails":
				QuestState.report_failure(&"hits")
			"she learns it elsewhere":
				QuestState.learn(&"dam_will_break")
			"she draws a weapon":
				press(KEY_Q)
		await ticks(90)
		release(KEY_Q)
		assert_false(ostap.is_talking(), step)
		assert_eq(_heard, [&"ostap_short_01"] as Array[StringName], step)
		assert_true(QuestState.knows(&"ostap_rings_the_bell"), "%s: what she has heard is hers" % step)


## For example Story. Its line comes first and stays whole, also if the talk is broken off.
func test_whoever_speaks_in_the_breath_comes_first() -> void:
	var ostap: Character = await _meet(&"ostap")
	await _come_to_the_breath(ostap)
	VoicePlayer.play(&"yurchyk_maps_01", player)
	assert_true(await _until_heard(&"ostap_dam_01", 30.0))
	assert_eq(_heard.slice(0, 2), [&"ostap_short_01", &"yurchyk_maps_01"] as Array[StringName])
	VoicePlayer.break_off()
	await ticks(3)
	await _come_to_the_breath(ostap)
	VoicePlayer.play(&"yurchyk_maps_01", player)
	await ticks(3)
	player.place_at(Vector3(0.0, 0.0, 9.0))
	await ticks(3)
	assert_false(ostap.is_talking())
	assert_true(VoicePlayer.is_talking(), "the other line goes on")


# After the choice


func _choose(choice: StringName) -> void:
	QuestState.begin_stage(QuestState.LAST_STAGE)
	assert_true(QuestState.choose(choice))


func test_nobody_talks_once_the_final_shot_has_begun() -> void:
	var teofila: Character = await _meet(&"teofila")
	_choose(QuestState.SILENCE)
	await tap(KEY_E)
	assert_true(teofila.is_talking())
	QuestState.end_level()
	await ticks(3)
	assert_false(teofila.is_talking())
	assert_false(VoicePlayer.is_talking())
	assert_eq(_prompt(), "")
	assert_false(teofila.can_talk())
	_heard.clear()
	await tap(KEY_E)
	await ticks(10)
	assert_eq(_heard, [] as Array[StringName])


## The way out in a small place, toward +z: a deck as narrow as the porch behind his hut with rails on both
## sides, up to z 12. Behind it the way turns round the end of a wall and goes on behind that, to x 9.
const DECK_HALF_M: float = 0.45
const DECK_END_Z: float = 12.0
const WALL_Z: float = 13.2
const BEHIND_WALL_Z: float = 14.2
const LAST_PART: Vector2 = Vector2(4.0, 9.0)
## From here she sees everything behind the wall.
const LOOKS_BEHIND_WALL: Vector3 = Vector3(-1.5, 0.0, 14.6)


func _marker(place: Vector3) -> Marker3D:
	var marker: Marker3D = Marker3D.new()
	marker.position = place
	add_child_autofree(marker)
	return marker


## Ostap at the beginning of the deck, in every water, and the player somewhere.
func _add_ostap_on_the_deck(her_feet: Vector3, her_yaw: float) -> Ostap:
	for side: float in [-1.0, 1.0]:
		add_block(Vector3(side * (DECK_HALF_M + 0.03), 1.1, DECK_END_Z * 0.5), Vector3(0.06, 1.1, DECK_END_Z))
	add_block(Vector3(6.5, 3.0, WALL_Z), Vector3(11.0, 3.0, 0.3))
	await start_at(her_feet, her_yaw)
	# This deck is no higher than the water, which would catch him.
	WaterSystem.set_physics_process(false)
	var ostap: Ostap = (load(FOLDER % SCENES[&"ostap"]) as PackedScene).instantiate()
	ostap.up_in = 7
	ostap.way = [_marker(Vector3.ZERO)]
	ostap.position = Vector3(-3.0, 0.0, 0.0)
	ostap.way_out = [
		_marker(Vector3(0.0, 0.0, DECK_END_Z)), _marker(Vector3(0.0, 0.0, BEHIND_WALL_Z)),
		_marker(Vector3(LAST_PART.x, 0.0, BEHIND_WALL_Z)), _marker(Vector3(LAST_PART.y, 0.0, BEHIND_WALL_Z))]
	ostap.way_out_rooms_m = [0.28, 0.4, 0.4, 0.4]
	ostap.out_of_hut = ostap.way_out[0]
	ostap.out_of_hall = ostap.way_out[2]
	add_child_autofree(ostap)
	await ticks(2)
	return ostap


func _assert_ostap_is_gone(ostap: Ostap) -> void:
	assert_true(ostap.is_gone())
	assert_false(ostap.is_visible_in_tree())
	assert_false(ostap.is_in_group(Character.GROUP))
	assert_false((ostap.get_node("Interactable") as Interactable).enabled)
	assert_false((ostap.get_node("Target") as Target).is_active)


## The bell drowns out what he says at first. Story lets him say it when the ring is over. She stays where she is,
## and he goes behind the wall and is gone.
func test_ostap_leaves_with_what_he_says_and_is_gone_behind_the_wall() -> void:
	var ostap: Ostap = await _add_ostap_on_the_deck(Vector3(1.4, 0.0, 0.0), PI * 0.5)
	assert_eq(_prompt(), "E – Поговорити")
	_choose(QuestState.TRUTH)
	await ticks(360)
	assert_almost_eq(ostap.global_position, Vector3.ZERO, Vector3.ONE * 0.01, "he waits")
	assert_eq(_prompt(), "", "but talks to her no more")
	assert_false((ostap.get_node("Figure/Lantern") as Node3D).is_visible_in_tree())
	VoicePlayer.play(&"ostap_truth_01", ostap)
	await ticks(3)
	assert_true(ostap.is_on_the_way(), "he goes while he speaks")
	var lit: int = 0
	var talks: int = 0
	var stood: int = 0
	var was_at: Vector3 = ostap.global_position
	for tick: int in 60 * 30:
		await ticks(1)
		if ostap.is_gone():
			break
		talks += int(ostap.can_talk())
		stood += int(ostap.global_position == was_at)
		lit += int((ostap.get_node("Figure/Lantern") as Node3D).is_visible_in_tree())
		was_at = ostap.global_position
	assert_eq(talks, 0, "nobody can talk to him on the way")
	assert_gt(lit, 60, "with his lantern")
	assert_eq(stood, 0, "he does not stop")
	assert_true(&"ostap_truth_01" in _heard and not VoicePlayer.is_talking(), "the line has come to its end")
	assert_gt(was_at.x, LAST_PART.x - 1.0, "behind the wall")
	_assert_ostap_is_gone(ostap)


## She is too far away to hear him, so Story leaves the line out.
func test_ostap_leaves_also_without_a_word() -> void:
	var ostap: Ostap = await _add_ostap_on_the_deck(Vector3(0.0, 0.0, 29.0), 0.0)
	_choose(QuestState.TRUTH)
	await ticks(int(BALANCE.ostap_leaves_after_s / TICK_S) - 5)
	assert_almost_eq(ostap.global_position, Vector3.ZERO, Vector3.ONE * 0.01)
	await ticks(10)
	assert_gt(ostap.global_position.z, 0.0)
	assert_eq(_heard, [] as Array[StringName])


## Behind the wall he goes to and fro as long as she sees him, and does not stand still. When she turns away from
## him he is gone, but not at once.
func test_ostap_does_not_vanish_as_long_as_she_sees_him() -> void:
	const LOOKS_ALONG: float = -PI * 0.5
	var ostap: Ostap = await _add_ostap_on_the_deck(LOOKS_BEHIND_WALL, LOOKS_ALONG)
	await _set_out(ostap)
	assert_true(await until(func() -> bool: return ostap.global_position.x > LAST_PART.y - 0.1, 20.0), "he comes to the end")
	var least: float = INF
	var turns: int = 0
	var was_x: float = ostap.global_position.x
	var way: float = 1.0
	for tick: int in 60 * 20:
		await ticks(1)
		var x: float = ostap.global_position.x
		assert_ne(x, was_x, "he goes on")
		if signf(x - was_x) != way:
			way = signf(x - was_x)
			turns += 1
		was_x = x
		least = minf(least, x)
	assert_gt(turns, 3, "to and fro")
	assert_gt(least, LAST_PART.x - 0.1, "only at the end of the way")
	assert_false(ostap.is_gone())
	player.turn_to(-LOOKS_ALONG)
	await ticks(roundi(Ostap.UNSEEN_S / TICK_S) - 5)
	assert_false(ostap.is_gone())
	await ticks(10)
	_assert_ostap_is_gone(ostap)


## The end of the way is where she stands and waits for him.
func test_ostap_turns_back_before_whoever_stands_at_the_end_of_his_way() -> void:
	var ostap: Ostap = await _add_ostap_on_the_deck(Vector3(LAST_PART.y, 0.0, BEHIND_WALL_Z), PI * 0.5)
	await _set_out(ostap)
	assert_true(await until(func() -> bool: return ostap.global_position.x > LAST_PART.y - 1.2, 20.0), "he comes to her")
	var nearest: float = INF
	var stood: int = 0
	var longest: int = 0
	var was_x: float = ostap.global_position.x
	for tick: int in 60 * 20:
		await ticks(1)
		nearest = minf(nearest, feet().distance_to(ostap.global_position))
		stood = stood + 1 if ostap.global_position.x == was_x else 0
		longest = maxi(longest, stood)
		was_x = ostap.global_position.x
	assert_false(ostap.is_gone())
	assert_gt(nearest, 0.6, "he does not walk into her")
	assert_lt(longest * TICK_S, Ostap.TURNS_BACK_AFTER_S + 0.1, "and does not stand there for good")


## The water comes to rest before he sets out, while he is on his way, and when he is gone. Everybody else is put in
## place by that, but he goes on foot, and does not come back.
func test_ostap_is_put_nowhere_when_the_water_comes_to_rest() -> void:
	var ostap: Ostap = await _add_ostap_on_the_deck(LOOKS_BEHIND_WALL, 0.0)
	_choose(QuestState.TRUTH)
	await ticks(60)
	_let_the_water_rest(WaterSystem.State.SURGE)
	await ticks(1)
	assert_false(ostap.is_gone())
	assert_almost_eq(ostap.global_position, Vector3.ZERO, Vector3.ONE * 0.01, "he waits for the bell")
	VoicePlayer.play(&"ostap_truth_01", ostap)
	assert_true(await until(func() -> bool: return ostap.global_position.z > 1.5, 5.0))
	var was_at: Vector3 = ostap.global_position
	_let_the_water_rest(WaterSystem.State.WORKING)
	assert_eq(ostap.global_position, was_at)
	await ticks(30)
	assert_false(ostap.is_gone())
	assert_between(ostap.global_position.distance_to(was_at), 0.8, 1.2, "he goes on from there")
	assert_true(await until(ostap.is_gone, 30.0))
	_let_the_water_rest(WaterSystem.State.SURGE)
	await ticks(30)
	_assert_ostap_is_gone(ostap)


func _let_the_water_rest(state: WaterSystem.State) -> void:
	watch_signals(WaterSystem)
	WaterSystem.set_state_immediately(state)
	assert_signal_emitted(WaterSystem, "water_state_changed")
	assert_false(WaterSystem.is_moving())


## The water takes the hut while she stands in his way.
func test_ostap_is_gone_with_the_hut_if_he_is_still_in_it() -> void:
	var ostap: Ostap = await _add_ostap_on_the_deck(LOOKS_BEHIND_WALL, 0.0)
	await _set_out(ostap)
	ostap._on_hut_washed_away()
	_assert_ostap_is_gone(ostap)


func _set_out(ostap: Ostap) -> void:
	_choose(QuestState.TRUTH)
	VoicePlayer.play(&"ostap_truth_01", ostap)
	assert_true(await until(func() -> bool: return ostap.global_position.z > 1.5, 5.0))


## How near they come while both go on along the deck, until the condition holds.
func _nearest_until(ostap: Ostap, condition: Callable) -> float:
	var nearest: float = INF
	for tick: int in 60 * 12:
		if condition.call():
			return nearest
		await ticks(1)
		nearest = minf(nearest, feet().distance_to(ostap.global_position))
	fail_test("still at z %.1f, and he at z %.1f" % [feet().z, ostap.global_position.z])
	return nearest


func test_she_can_overtake_ostap_on_a_narrow_way() -> void:
	var ostap: Ostap = await _add_ostap_on_the_deck(Vector3(0.0, 0.0, -3.0), PI)
	await _set_out(ostap)
	player.place_at(Vector3(0.0, 0.0, 0.4), PI)
	press(KEY_W)
	press(KEY_SHIFT)
	var nearest: float = await _nearest_until(ostap, func() -> bool: return feet().z > ostap.global_position.z + 1.0)
	assert_lt(feet().z, DECK_END_Z, "on the deck and not behind it")
	assert_gt(nearest, 0.3, "not through him")


func test_ostap_and_she_can_pass_each_other_on_a_narrow_way() -> void:
	var ostap: Ostap = await _add_ostap_on_the_deck(Vector3(0.0, 0.0, -3.0), 0.0)
	await _set_out(ostap)
	player.place_at(Vector3(0.0, 0.0, 9.0), 0.0)
	press(KEY_W)
	var nearest: float = await _nearest_until(ostap, func() -> bool: return feet().z < ostap.global_position.z - 1.0)
	assert_gt(feet().z, 0.0, "on the deck")
	assert_gt(nearest, 0.3, "not through him")


## She stands still in the middle of the deck. He gives her time to make room and squeezes past.
func test_ostap_gets_past_whoever_stands_on_a_narrow_way() -> void:
	var ostap: Ostap = await _add_ostap_on_the_deck(Vector3(0.0, 0.0, -3.0), 0.0)
	await _set_out(ostap)
	player.place_at(Vector3(0.1, 0.0, 6.0), 0.0)
	var stood: int = 0
	for tick: int in 60 * 12:
		var before: float = ostap.global_position.z
		await ticks(1)
		if is_equal_approx(before, ostap.global_position.z):
			stood += 1
			assert_gt(feet().distance_to(ostap.global_position), 0.6, "he waits at a distance")
		if ostap.global_position.z > 7.0:
			break
	assert_gt(ostap.global_position.z, 7.0, "he has passed")
	assert_between(stood * TICK_S, 1.0, 4.0, "after he has waited")
	assert_almost_eq(feet().z, 6.0, 0.3, "and has not pushed her along")


# The bell


## Sych keeps his seat too.
func test_everybody_but_ostap_looks_at_the_water_while_the_bell_rings() -> void:
	await start_at(Vector3(0.0, 0.0, 25.0))
	for who: StringName in SCENES:
		var minds_it: bool = who not in [&"ostap", &"sych"]
		for side: float in [-3.0, 3.0]:
			var character: Character = _add(who, Vector3(side, 0.0, 0.0))
			await ticks(3)
			var before: Vector3 = _looks_at(character)
			QuestState.ring_bell()
			await ticks(100)
			var is_at_water: bool = _looks_at(character).dot(Vector3(-signf(side), 0.0, 0.0)) > 0.99
			assert_eq(is_at_water, minds_it, "%s at x %.0f looks at the water" % [who, side])
			var clip: StringName = &"idle" if who == &"teofila" else &"look"
			assert_eq(character.get_clip() == clip and is_at_water, minds_it, "%s: %s" % [who, character.get_clip()])
			await ticks(int(BALANCE.bell_mask_s / TICK_S) - 110)
			is_at_water = _looks_at(character).dot(Vector3(-signf(side), 0.0, 0.0)) > 0.99
			assert_eq(character.get_clip() == clip and is_at_water, minds_it, "%s, just before the end" % who)
			await ticks(15)
			if minds_it:
				# The rest can turn them aside for a while.
				assert_true(await until(func() -> bool: return _looks_at(character).dot(before) > 0.4, 60.0), "%s turns back" % who)
			character.free()


func test_whoever_talks_does_not_look_at_the_water() -> void:
	var teofila: Character = await _meet(&"teofila")
	teofila.position.x = 0.5
	await tap(KEY_E)
	assert_true(await _until_heard(&"teofila_bell_02"))
	QuestState.ring_bell()
	await ticks(100)
	assert_true(teofila.is_talking())
	assert_ne(teofila.get_clip(), &"look")
	assert_gt(_looks_at(teofila).dot((feet() - teofila.position).normalized()), 0.99, "she looks at her")
	VoicePlayer.break_off()
	await ticks(100)
	assert_almost_eq(_looks_at(teofila).dot(Vector3.LEFT), 1.0, 0.01, "the bell still rings")


func test_a_drawn_weapon_goes_before_the_bell() -> void:
	var hnat: Character = await _meet(&"hnat")
	hnat.position.x = 0.5
	QuestState.ring_bell()
	await ticks(60)
	assert_eq(hnat.get_clip(), &"look")
	await _draw_weapon()
	await ticks(60)
	assert_gt(_looks_at(hnat).dot((feet() - hnat.position).normalized()), 0.99, "he keeps his eyes on the weapon")
	assert_eq(hnat.get_clip(), &"idle")


# Conditions


## While the water moves, its state names where it is going.
func test_nobody_speaks_of_a_drought_before_it_is_there() -> void:
	await start_at(Vector3(0.0, 0.0, 20.0))
	for who: StringName in SCENES:
		var character: Character = _add(who)
		# To whoever knows the name, Hnat speaks of nothing else.
		var unknown: Array[StringName] = []
		if who == &"hnat":
			unknown.append(&"ostap_rings_the_bell")
		_learn_all_but(unknown)
		for state: WaterSystem.State in STATES:
			WaterSystem.set_state_immediately(WaterSystem.State.DROUGHT if state == WaterSystem.State.WORKING else WaterSystem.State.WORKING)
			WaterSystem.request_state(state)
			var title: String = "%s, on the way to %s" % [who, Lines.name_of(state)]
			assert_true(WaterSystem.is_moving())
			var moving: StringName = character.choose_talk().water
			WaterSystem.set_state_immediately(state)
			var still: StringName = character.choose_talk().water
			assert_eq(moving, &"surge" if state == WaterSystem.State.SURGE else &"any", title)
			assert_eq(still, &"any" if state == WaterSystem.State.WORKING else Lines.name_of(state), title + ", there")
		character.free()
		QuestState.start_level(Transform3D.IDENTITY)


## Goes through every water state with every set of the facts that a character asks for, begins
## what E would begin, and reads the conditions from the file itself.
func test_every_talk_can_be_reached_and_none_against_its_conditions() -> void:
	await start_at(Vector3(0.0, 0.0, 20.0))
	var entries: Dictionary[StringName, Dictionary] = {}
	for entry: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(Talks.FILE)):
		entries[StringName(entry["id"] as String)] = entry
	var reached: Dictionary[StringName, bool] = {}
	var wrong: PackedStringArray = []
	for who: StringName in SCENES:
		var character: Character = _add(who)
		# He would speak by himself between the cases.
		character.set_physics_process(false)
		var asked: Array[String] = _facts_asked_for(who, entries)
		for state: WaterSystem.State in STATES:
			WaterSystem.set_state_immediately(state)
			for subset: int in 1 << asked.size():
				QuestState.start_level(Transform3D.IDENTITY)
				var known: Array[String] = []
				for index: int in asked.size():
					if subset & (1 << index):
						known.append(asked[index])
						QuestState.learn(StringName(asked[index]))
				for turn: int in 3:
					var talk: Talks.Talk = character.choose_talk()
					character.begin_talk(player)
					VoicePlayer.break_off()
					(character.get_node("Talk") as CharacterTalk).break_off()
					reached[talk.id] = true
					if not _is_allowed(entries[talk.id], Lines.name_of(state), known):
						wrong.append("%s in %s knowing %s" % [talk.id, Lines.name_of(state), known])
		character.free()
	for id: StringName in reached.keys():
		for answer: Dictionary in entries[id].get("answers", []):
			reached[StringName(answer["then"] as String)] = true
	assert_eq(wrong, PackedStringArray(), "talks against their conditions")
	for id: StringName in entries:
		assert_true(reached.has(id), "%s can be reached" % id)


func _facts_asked_for(who: StringName, entries: Dictionary[StringName, Dictionary]) -> Array[String]:
	var facts: Array[String] = []
	for entry: Dictionary in entries.values():
		if entry["with"] == String(who):
			for fact: String in (entry["requires"] as Array) + (entry["unless"] as Array):
				if not fact in facts:
					facts.append(fact)
	return facts


func _is_allowed(entry: Dictionary, water: StringName, known: Array[String]) -> bool:
	return (entry["water"] in ["any", String(water)] and not entry.get("only_after", false)
			and (entry["requires"] as Array).all(func(fact: String) -> bool: return fact in known)
			and not (entry["unless"] as Array).any(func(fact: String) -> bool: return fact in known))


# The guard


## The guard looks to +z. The marks are on a wall 12 m before him.
func _come_to_the_guard() -> Character:
	var marks: Node3D = Node3D.new()
	marks.position = Vector3(2.0, 1.6, 12.0)
	marks.add_to_group(&"water_marks")
	add_child_autofree(marks)
	var guard: Character = _add(&"guard")
	await start_at(Vector3(0.0, 0.0, 6.0))
	return guard


func _answer(option: int) -> void:
	assert_true(await _until_asked(), "he waits for an answer")
	VoicePlayer.choose(option)
	await ticks(2)
	assert_true(await _until_silent())
	await ticks(3)


func _go_to(z: float) -> void:
	var is_there: Callable = func() -> bool: return absf(feet().z - z) < 0.1
	var key: Key = KEY_W if z < feet().z else KEY_S
	press(key)
	assert_true(await until(is_there, 12.0), "she comes to %.1f" % z)
	release(key)
	await ticks(20)


func test_the_guard_speaks_first_once_she_is_near() -> void:
	await _come_to_the_guard()
	await ticks(60)
	assert_eq(_heard, [] as Array[StringName], "not from afar")
	press(KEY_W)
	assert_true(await _until_heard(&"guard_mark_01", 5.0))
	release(KEY_W)
	assert_almost_eq(feet().z, 3.0, 0.25)
	assert_true(await _until_asked())
	assert_eq(_heard, Talks.find(&"guard_question").lines)
	assert_eq(_prompt(), "", "no prompt while he waits for the answer")


## He gives her the mission first, and the gate opens with his "Проходь."
func test_after_the_right_answer_he_gives_her_the_mission_and_lets_her_pass() -> void:
	await _come_to_the_guard()
	await _go_to(2.0)
	assert_true(await _until_asked())
	assert_eq(Talks.find(&"guard_question").answers[RIGHT].text, "Помаранчева")
	VoicePlayer.choose(RIGHT)
	assert_true(await _until_heard(&"guard_story_06", 120.0))
	assert_false(QuestState.knows(ANSWERED), "not before he has said it")
	assert_true(await _until_silent())
	await ticks(3)
	assert_true(QuestState.knows(ANSWERED))
	var mission: Array[StringName] = [&"myroslava_mark_02", &"guard_right_01"]
	for talk: StringName in [&"guard_who", &"guard_mission", &"guard_way"] as Array[StringName]:
		mission.append_array(Talks.find(talk).lines)
	assert_eq(_heard.slice(3), mission)
	await _go_to(8.0)
	await _go_to(2.0)
	await ticks(60)
	assert_eq(_heard.size(), 3 + mission.size(), "he asks no more")
	await tap(KEY_E)
	assert_true(await _until_heard(&"guard_reminds_01", 2.0), "and says again whom to ask")


## Whoever leaves in the middle has not lost it, and does not have to name the colour again.
func test_he_gives_her_the_mission_again_when_she_comes_back() -> void:
	var guard: Character = await _come_to_the_guard()
	await _go_to(2.0)
	assert_true(await _until_asked())
	VoicePlayer.choose(RIGHT)
	assert_true(await _until_heard(&"guard_story_01", 60.0))
	player.place_at(Vector3(0.0, 0.0, 9.0))
	await ticks(3)
	assert_false(guard.is_talking())
	assert_false(QuestState.knows(ANSWERED), "the gate is still shut")
	_heard.clear()
	player.place_at(Vector3(0.0, 0.0, 2.0))
	assert_true(await _until_heard(&"guard_story_01", 10.0), "by himself")
	assert_false(&"guard_mark_01" in _heard)
	# What he has told her to the end he does not repeat.
	assert_true(await _until_heard(&"guard_story_04", 60.0))
	player.place_at(Vector3(0.0, 0.0, 9.0))
	await ticks(3)
	assert_false(guard.is_talking())
	assert_false(QuestState.knows(ANSWERED))
	_heard.clear()
	player.place_at(Vector3(0.0, 0.0, 2.0))
	assert_true(await _until_heard(&"guard_story_04", 10.0))
	assert_false(&"guard_story_01" in _heard)
	assert_true(await _until_heard(&"guard_story_06", 60.0))
	assert_true(await _until_silent())
	await ticks(3)
	assert_true(QuestState.knows(ANSWERED))


func test_walking_on_after_he_has_let_her_pass_loses_nothing() -> void:
	var guard: Character = await _come_to_the_guard()
	await _go_to(2.0)
	assert_true(await _until_asked())
	VoicePlayer.choose(RIGHT)
	assert_true(await _until_heard(&"guard_story_06", 120.0))
	assert_true(await _until_silent())
	await ticks(3)
	player.place_at(Vector3(0.0, 0.0, -6.0))
	await ticks(3)
	assert_false(guard.is_talking())
	assert_true(QuestState.knows(ANSWERED))
	_heard.clear()
	player.place_at(Vector3(0.0, 0.0, 2.0))
	await ticks(60)
	assert_eq(_heard, [] as Array[StringName], "he does not ask again")


func test_twice_wrong_and_then_right() -> void:
	watch_signals(QuestState)
	var guard: Character = await _come_to_the_guard()
	await _go_to(2.0)
	var place: Vector3 = feet()
	await _answer(WRONG)
	assert_eq(_heard.slice(3), [&"myroslava_mark_03", &"guard_wrong_01", &"myroslava_mark_05"] as Array[StringName])
	assert_eq(feet(), place, "she stays where she is")
	assert_signal_not_emitted(QuestState, "checkpoint_restored")
	assert_false(QuestState.knows(ANSWERED))

	# He does not ask again before she has been at the wall, not even if she comes back.
	_heard.clear()
	await _go_to(7.0)
	await _go_to(2.0)
	await ticks(60)
	assert_eq(_heard, [] as Array[StringName])
	await tap(KEY_E)
	assert_true(await _until_heard(&"guard_wrong_01", 2.0), "he only sends her to the wall")
	assert_true(await _until_silent())
	await ticks(3)
	assert_false(VoicePlayer.is_asking())

	_heard.clear()
	await _go_to(11.0)
	await _go_to(2.5)
	assert_true(await _until_heard(&"guard_mark_03", 2.0), "now he asks again, by himself")
	await _answer(WRONG_AGAIN)
	assert_eq(_heard[-2], &"guard_wrong_02")
	_heard.clear()
	await tap(KEY_E)
	await _until_silent()
	await ticks(3)
	assert_false(VoicePlayer.is_asking(), "she has to look again")
	await _go_to(11.0)
	await _go_to(2.5)
	await _answer(RIGHT_AGAIN)
	assert_true(await _until_heard(&"guard_story_06", 120.0), "after the mission")
	assert_true(await _until_silent())
	await ticks(3)
	assert_true(QuestState.knows(ANSWERED))
	assert_true(guard.global_position.is_equal_approx(Vector3.ZERO), "he has not moved")


func test_going_away_takes_the_answers_away() -> void:
	var guard: Character = await _come_to_the_guard()
	await _go_to(2.0)
	assert_true(await _until_asked())
	await _go_to(5.4)
	assert_false(VoicePlayer.is_asking())
	assert_false(guard.is_talking())
	_heard.clear()
	await _go_to(2.5)
	assert_true(await _until_heard(&"guard_mark_01", 2.0), "he stops her again")


const TO_A_WEAPON: Array[StringName] = [&"guard_weapon_01"]


## She comes with the gun out, before a shut gate.
func test_the_guard_tells_her_once_to_put_the_weapon_away_and_then_asks() -> void:
	var guard: Character = await _come_to_the_guard()
	await _draw_weapon()
	await ticks(60)
	assert_eq(_heard, [] as Array[StringName], "not from afar")
	await _go_to(2.0)
	assert_eq(_heard, TO_A_WEAPON)
	assert_true(guard.is_talking(), "the weapon does not end this line")
	assert_eq(guard.get_clip(), &"talk")
	assert_true(await _until_silent())
	await ticks(3)
	assert_eq(_prompt(), WITH_WEAPON)
	await tap(KEY_E)
	await ticks(300)
	assert_eq(_heard, TO_A_WEAPON, "once")
	await _go_to(2.8)
	await _go_to(1.5)
	assert_eq(_heard, TO_A_WEAPON, "also when she walks around near him")
	await tap(KEY_Q)
	assert_true(await _until_heard(&"guard_mark_01", 1.0), "as soon as it is away")
	assert_true(await _until_asked())


func test_he_says_it_again_when_she_has_been_away_or_draws_it_again() -> void:
	await _come_to_the_guard()
	await _draw_weapon()
	await _go_to(2.0)
	assert_true(await _until_silent())
	await _go_to(6.0)
	await _go_to(2.0)
	assert_eq(_heard, TO_A_WEAPON + TO_A_WEAPON)
	assert_true(await _until_silent())
	await tap(KEY_Q)
	assert_true(await _until_heard(&"guard_mark_01", 1.0))
	_heard.clear()
	await _draw_weapon()
	assert_true(await _until_heard(TO_A_WEAPON[0], 1.0), "the weapon has ended his question")
	assert_true(await _until_silent())
	_heard.clear()
	await tap(KEY_Q)
	assert_true(await _until_heard(&"guard_mark_01", 1.0), "and he asks anew")


## Putting it away while he still speaks: he ends his sentence and asks.
func test_he_asks_after_the_line_if_the_weapon_is_gone_by_then() -> void:
	await _come_to_the_guard()
	await _draw_weapon()
	press(KEY_W)
	assert_true(await _until_heard(TO_A_WEAPON[0], 5.0))
	release(KEY_W)
	await tap(KEY_Q)
	assert_true(await _until_heard(&"guard_mark_01", 5.0))
	assert_eq(_heard, TO_A_WEAPON + ([&"guard_mark_01"] as Array[StringName]))


func test_he_minds_no_weapon_once_he_has_been_answered_or_waits_for_her_to_look() -> void:
	await _come_to_the_guard()
	await _go_to(2.0)
	await _answer(WRONG)
	_heard.clear()
	await _draw_weapon()
	await _go_to(6.0)
	await _go_to(2.0)
	await ticks(60)
	assert_eq(_heard, [] as Array[StringName], "he would not ask without it either")
	QuestState.learn(ANSWERED)
	await _go_to(6.0)
	await _go_to(2.0)
	await ticks(60)
	assert_eq(_heard, [] as Array[StringName])


func test_a_weapon_takes_the_answers_away_and_he_waits_until_it_is_gone() -> void:
	await _come_to_the_guard()
	await _go_to(2.0)
	assert_true(await _until_asked())
	await tap(KEY_Q)
	assert_true(await until(func() -> bool: return not VoicePlayer.is_asking(), 2.0))
	await _go_to(6.0)
	_heard.clear()
	await _go_to(2.0)
	assert_true(await _until_silent())
	await ticks(60)
	assert_eq(_heard, TO_A_WEAPON, "he asks nobody with a weapon")
	await tap(KEY_Q)
	assert_true(await _until_heard(&"guard_mark_01", 3.0))


# Trade


## Yurchyk, and the player between him and his board, looking at the board.
func _come_to_the_board(matches: int) -> MapSeller:
	var yurchyk: MapSeller = await _meet(&"yurchyk") as MapSeller
	var purse: PlayerPurse = player.get_node("Purse")
	purse.add_matches(matches - purse.get_matches())
	await _look_at(yurchyk.get_node("MapOffer") as Interactable)
	return yurchyk


## Turns her to the middle of its box.
func _look_at(thing: Interactable) -> void:
	var way: Vector3 = thing.to_global(thing.middle) - player.get_eyes()
	player.turn_to(atan2(-way.x, -way.z), atan2(way.y, Vector2(way.x, way.z).length()))
	await ticks(3)


## The owner's wish of Dec 27, 2026: his maps cost nothing, and she can come without a single match.
func test_yurchyk_says_something_about_every_map() -> void:
	await _come_to_the_board(0)
	var purse: PlayerPurse = player.get_node("Purse")
	assert_eq(_prompt(), "E – Узяти мапу")
	await tap(KEY_E)
	assert_true(purse.has_map(PlayerPurse.FREE_MAP))
	assert_true(await _until_heard(&"yurchyk_sold_01", 1.0))
	await tap(KEY_M)
	# There is another map only for another water.
	for time: int in 3:
		await tap(KEY_E)
	assert_true(await _until_silent())
	await ticks(5)
	assert_eq(_heard, [&"yurchyk_sold_01"] as Array[StringName])
	WaterSystem.set_state_immediately(WaterSystem.State.DROUGHT)
	await ticks(3)
	await tap(KEY_E)
	assert_true(await _until_heard(&"yurchyk_sold_02", 1.0), "not always the same")
	assert_eq(_heard.size(), 2)
	assert_eq(purse.get_map_state(PlayerPurse.FREE_MAP), WaterSystem.State.DROUGHT)
	assert_eq(purse.get_matches(), 0)


## They are drawn only on the one that Sych sells.
func test_a_map_from_yurchyk_does_not_show_her_the_tunnels() -> void:
	await _come_to_the_board(0)
	await tap(KEY_E)
	assert_true((player.get_node("Purse") as PlayerPurse).has_map())
	assert_true(await _until_silent())
	assert_eq(QuestState.get_facts(), [] as Array[StringName])


## She has to have seen that they are missing on his map.
func test_yurchyk_is_asked_about_the_tunnels_once_her_maps_differ() -> void:
	await _meet(&"yurchyk")
	# He has told her everything else, and she has the map of Sych.
	for fact: StringName in [&"maps_get_old", &"yurchyk_told_of_the_passage", &"yurchyk_wants_higher", PlayerPurse.ON_THE_MAP]:
		QuestState.learn(fact)
	await tap(KEY_E)
	assert_true(await _until_silent())
	assert_eq(_heard, [&"yurchyk_short_01"] as Array[StringName])
	QuestState.learn(Asides.MAPS_DIFFER)
	await ticks(3)
	_heard.clear()
	await tap(KEY_E)
	assert_true(await _until_silent())
	assert_eq(_heard, Talks.find(&"yurchyk_tunnels").lines)


func test_yurchyk_ends_his_talk_before_he_says_it() -> void:
	var yurchyk: MapSeller = await _come_to_the_board(0)
	await _look_at(yurchyk.get_node("Interactable") as Interactable)
	assert_eq(_prompt(), "E – Поговорити")
	await tap(KEY_E)
	# The whisper is the last line.
	assert_true(await _until_heard(&"yurchyk_maps_05"))
	await _look_at(yurchyk.get_node("MapOffer") as Interactable)
	await tap(KEY_E)
	assert_true((player.get_node("Purse") as PlayerPurse).has_map())
	assert_true(await _until_heard(&"yurchyk_sold_01", 20.0))
	assert_true(QuestState.knows(&"maps_get_old"), "the talk came to its end")
	assert_eq(_heard.size(), Talks.find(&"yurchyk_maps").lines.size() + 1)


func test_the_talk_goes_on_while_she_looks_at_her_map() -> void:
	var yurchyk: MapSeller = await _come_to_the_board(0)
	await tap(KEY_E)
	assert_true(await _until_heard(&"yurchyk_sold_01", 2.0))
	assert_true(await _until_silent())
	# It has unfolded by itself, and she needs a hand to begin a talk.
	await tap(KEY_M)
	await _look_at(yurchyk.get_node("Interactable") as Interactable)
	await tap(KEY_E)
	assert_true(await _until_heard(&"yurchyk_maps_01", 2.0))
	await tap(KEY_M)
	assert_true((player.get_node("Map") as PlayerMap).is_unfolded())
	assert_true(await _until_silent())
	await ticks(3)
	assert_true(QuestState.knows(&"maps_get_old"))


# What they cost


func test_the_monitor_shows_the_time_of_all_characters() -> void:
	assert_false(Performance.has_custom_monitor(Characters.MONITOR))
	var characters: Characters = Characters.new()
	add_child(characters)
	assert_true(Performance.has_custom_monitor(Characters.MONITOR))
	var before: int = int(Performance.get_custom_monitor(Characters.MONITOR))
	Character.add_used_usec(Time.get_ticks_usec() - 5000)
	var after: int = int(Performance.get_custom_monitor(Characters.MONITOR))
	assert_between(after - before, 5000, 50000)
	await ticks(2)
	assert_eq(int(Performance.get_custom_monitor(Characters.MONITOR)), after, "nobody is there")
	characters.free()
	assert_false(Performance.has_custom_monitor(Characters.MONITOR))


## The tick, the drawing and the conversation each by itself. The kinds have no tick of their own
## beside the measured one.
func test_the_time_of_every_character_is_measured() -> void:
	await start_at(Vector3(0.0, 0.0, 6.0))
	for who: StringName in SCENES:
		var character: Character = _add(who)
		var talk: CharacterTalk = character.get_node("Talk")
		for part: String in ["tick", "drawing", "talk"]:
			character.set_physics_process(part == "tick")
			character.set_process(part == "drawing")
			talk.set_physics_process(part == "talk")
			await ticks(2)
			var before: int = Character.get_used_usec()
			# A single call can take less than a microsecond.
			var is_counted: Callable = func() -> bool: return Character.get_used_usec() > before
			assert_true(await until(is_counted, 60.0), "%s: %s" % [who, part])
		assert_eq((character.get_script() as Script).get_script_method_list().filter(func(method: Dictionary) -> bool:
				return method["name"] in ["_process", "_physics_process"]).size(), 2, "%s: only those of Character" % who)
		character.free()


# The body


func test_she_walks_round_a_character_and_not_through() -> void:
	var hnat: Character = await _meet(&"hnat", 3.0)
	press(KEY_W)
	await ticks(180)
	var distance: float = feet().distance_to(hnat.global_position)
	assert_gt(distance, 0.55, "she does not stand in him")
	release(KEY_W)
	player.place_at(Vector3(0.35, 0.0, 2.0))
	press(KEY_W)
	assert_true(await until(func() -> bool: return feet().z < -1.0, 4.0), "beside the middle she slides past")


func test_beyond_twenty_metres_only_a_silhouette() -> void:
	var hnat: Character = _add(&"hnat")
	var camera: Camera3D = Camera3D.new()
	add_child_autofree(camera)
	camera.make_current()
	for step: Array in [[19.0, Figure.Detail.NEAR], [21.0, Figure.Detail.SILHOUETTE], [19.0, Figure.Detail.NEAR]]:
		camera.position = Vector3(0.0, 0.0, step[0] as float)
		await wait_process_frames(2)
		assert_eq(hnat.get_figure().detail, step[1] as Figure.Detail, "at %.0f m" % (step[0] as float))
