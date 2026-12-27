extends PlaythroughTest
## Criterion 4.5 of phase 4 from outside: at the beginning of every stage and after the choice the
## app is closed and opened again. The file brings back everything that Architecture.md lists,
## and the story goes on from there to the end.
##
## So that no field is compared only with what it is at the beginning anyway, she looks around
## more than she has to: she finds things, buys a rag and a map, takes one from Yurchyk too, wets
## her gun, uses up some of the light and opens the door of the upper walkway.

const AFTER_TRUTH: String = "after the truth"
const AFTER_SILENCE: String = "after the silence"

## What there was when the game was saved, by the moment: "stage 2", or after which choice.
var _saved: Dictionary[String, Dictionary] = {}
var _file_of_5: String


func before_each() -> void:
	_saved.clear()
	super()
	QuestState.saving.connect(_note)
	_file_of_5 = QuestState.save_file + ".stage_5"


func after_each() -> void:
	QuestState.saving.disconnect(_note)
	SaveGame.delete(_file_of_5)
	super()


func test_the_story_goes_on_from_every_file() -> void:
	await (sneaker as StoryWalker).press(&"lamp")
	await fetch(thing_at("Matches/Tunnel"), Vector3(1.0, 3.1, 95.5))
	await fetch(thing_at("Pickups/Tunnel"), Vector3(-0.9, 0.35, 37.9))
	await (sneaker as StoryWalker).press(&"lamp")
	await come_to_the_guard_and_answer()
	_close_and_open("stage 2")

	await _look_around_in_the_station()
	await talk_to_hnat()
	await see_the_bell_ring_and_talk_to_teofila()
	await fetch(thing_at("Matches/BellRoom"), Vector3(0.9, MIDDLE_TIER_Y, 28.2))
	await go(find_way(Vector3(2.7, MIDDLE_TIER_Y, 25.5)))
	await look_round_the_tiers()
	await wait_for_the_drought()
	_close_and_open("stage 3")

	await _get_both_maps_of_the_drought()
	await go_to_the_brickwork()
	await _fetch_the_harpoon_in_the_bed()
	await go(through_the_gap())
	await go([WalkStep.wait(0.1)])
	_close_and_open("stage 4")

	await (sneaker as StoryWalker).press(&"crank", 120)
	await _go_round_by_the_walkway()
	await go_through_the_passage_to_ostap()
	# The last file is that of the second checkpoint on the way, behind the settling chamber.
	assert_eq(SaveGame.read_from(QuestState.save_file).step, 2)
	_close_and_open("stage 4")
	await go(settling_to_ostap())
	await hear_everything_from_ostap()
	DirAccess.copy_absolute(QuestState.save_file, _file_of_5)
	_close_and_open("stage 5")
	await run_to_the_platform()
	await ring_the_bell()
	_close_and_open(AFTER_TRUTH)
	await go_on_from_the_landing()
	await ask_how_it_ended("Hnat", Vector3(2.5, MIDDLE_TIER_Y, -18.6))
	await watch_the_end()
	assert_eq(play_log.ended_with, [TRUTH] as Array[StringName])
	assert_eq(credits, 1)
	_assert_every_field_has_changed()

	# And the other ending from the same file.
	DirAccess.copy_absolute(_file_of_5, QuestState.save_file)
	_close_and_open("stage 5")
	await run_to_the_wheel()
	await open_the_old_sluice()
	_close_and_open(AFTER_SILENCE)
	await leave_by_the_tunnel()
	await ask_how_it_ended("Hnat", Vector3(-2.8, MIDDLE_TIER_Y, -19.8))
	await watch_the_end()
	assert_eq(play_log.ended_with, [SILENCE] as Array[StringName])
	assert_eq(credits, 1)

	# And once more, by the stairs.
	DirAccess.copy_absolute(_file_of_5, QuestState.save_file)
	_close_and_open("stage 5")
	await run_to_the_wheel()
	await open_the_old_sluice()
	await leave_by_the_stairs()
	await go_on_from_the_landing()
	await ask_how_it_ended("Teofila", Vector3(2.7, MIDDLE_TIER_Y, -21.4))
	await watch_the_end()
	assert_eq(play_log.ended_with, [SILENCE] as Array[StringName])
	assert_eq(credits, 1)


# What she does besides the story


func _look_around_in_the_station() -> void:
	await go(end_bridge_to_canal_stair())
	# The water comes over the stair here, and she swims.
	await go([
		WalkStep.to(Vector3(2.58, 0.125, 3.75)), WalkStep.to(STAIR_FOOT).at_any_height(),
		WalkStep.to(Vector3(2.58, 0.125, 3.75)), WalkStep.to(STAIR_TOP)])
	await fetch(thing_at("Matches/QuayEnd"), Vector3(7.9, QUAY_Y, -19.9))
	await go(find_way(Vector3(4.9, QUAY_Y, 16.5)))
	var rag: RagOffer = level.find_children("*", "RagOffer", true, false)[0]
	await go([WalkStep.wait_until(func() -> bool: return rag.is_open, 60.0).named("wait for the seller"), WalkStep.use(rag)])
	await go(find_way(END_BRIDGE))


func _get_both_maps_of_the_drought() -> void:
	var under_the_bridge: Rungs = rungs(Vector3(1.2, BED_Y, 28.4))
	await go([
		WalkStep.to(Vector3(0.0, QUAY_Y, 28.4)), WalkStep.climb_down(under_the_bridge),
		WalkStep.to(Vector3(1.8, BED_Y, 27.6)), WalkStep.use(thing_at("Matches/Footbridge")),
		WalkStep.climb_up(under_the_bridge), WalkStep.to(Vector3(0.0, QUAY_Y, 23.0)), WalkStep.to(END_BRIDGE)])
	await fetch(level.get_node("Characters/Sych/MapOffer") as Interactable, Vector3(-5.3, QUAY_Y, 21.0))
	await go([put_the_map_away(), WalkStep.to(END_BRIDGE)])
	await go(end_bridge_to_bell_room().slice(0, 4))
	await fetch(level.get_node("Characters/Yurchyk/MapOffer") as Interactable, Vector3(2.7, MIDDLE_TIER_Y, 15.4))
	await go([put_the_map_away()])
	await go(find_way(Vector3(2.7, MIDDLE_TIER_Y, 20.4)))
	await go(bell_room_to_end_bridge().slice(1))


## The harpoon lies in the canal bed, a few steps back from the brickwork.
func _fetch_the_harpoon_in_the_bed() -> void:
	await go([WalkStep.to(Vector3(-1.9, BED_Y, -23.2)), WalkStep.to(Vector3(-1.9, BED_Y, -18.3))])
	await fetch(thing_at("Pickups/CanalBed"), Vector3(0.7, BED_Y, -15.6))
	await go([WalkStep.to(Vector3(0.0, BED_Y, -16.5))] as Array[WalkStep] + wheel_to_brickwork())


## Up to the platform, through the door and back to the brickwork.
func _go_round_by_the_walkway() -> void:
	await go(passage_to_sluice(-27.6))
	await go(platform_to_hall())
	await go([
		WalkStep.to(Vector3(2.7, MIDDLE_TIER_Y, -11.0)), WalkStep.to(Vector3(-2.7, MIDDLE_TIER_Y, -11.0)),
		WalkStep.to(Vector3(-2.7, MIDDLE_TIER_Y, -19.5)), WalkStep.climb_down(rungs(FAR_LONG_LADDER)),
		WalkStep.to(Vector3(-4.2, QUAY_Y, -21.4)), WalkStep.to(Vector3(-4.2, QUAY_Y, -20.3)),
		WalkStep.to(Vector3(-1.9, BED_Y, -20.3)), WalkStep.to(Vector3(0.0, BED_Y, -24.7))])


# The file


## As the app does it: the level goes, and the next one takes what the file holds.
func _close_and_open(when: String) -> void:
	if is_lost:
		return
	assert_has(_saved, when, "the game was saved")
	sneaker.free()
	play_log.free()
	game.free()
	VoicePlayer.break_off()
	VoicePlayer.break_off_rumour()
	assert_true(QuestState.prepare_saved_game(), "the file can be read")
	open_game()
	var now: Dictionary[String, Variant] = _look()
	if when == AFTER_TRUTH:
		# The surge stands in a game that is loaded after the choice, and has taken the tier already.
		assert_true((level.find_children("*", "LowestTier", true, false)[0] as LowestTier).is_lost())
		(_saved[when]["facts known"] as Array).append(LowestTier.LOST_FACT)
	for field: String in now:
		assert_eq(now[field], _saved[when][field], "%s, loaded: %s" % [when, field])
	for node: Node in level.get_node("Checkpoints").get_children():
		var checkpoint: Checkpoint = node
		if checkpoint.stage != QuestState.get_stage() or checkpoint.after_choice != String(QuestState.get_choice()):
			continue
		if checkpoint.step == int(_saved[when]["step"] as float):
			assert_almost_eq(player.global_position, checkpoint.get_place().origin, Vector3.ONE * 0.01, when)


## The modules have written their parts already. Within stages 2 and 3 the game is saved once more:
## after the offer of Hnat and after the whispers about the water. Here only the beginning counts.
func _note(save: SaveGame) -> void:
	var when: String = "stage %d" % QuestState.get_stage()
	if not QuestState.get_choice().is_empty():
		when = AFTER_TRUTH if QuestState.get_choice() == TRUTH else AFTER_SILENCE
	if not when in ["stage 2", "stage 3"] or not _saved.has(when):
		_saved[when] = _look()
		_saved[when]["step"] = save.step


## Every field of the file, as the modules of the level have it now.
func _look() -> Dictionary[String, Variant]:
	var weapons: PlayerWeapons = player.get_node("Camera/Weapons")
	var purse: PlayerPurse = player.get_node("Purse")
	var floors: SaveGame = SaveGame.new()
	(level.get_node("Story") as Story)._floors.write_to(floors)
	var taken: PackedStringArray = []
	for group: String in ["Pickups", "Matches"]:
		for thing: Node3D in level.get_node(group).get_children():
			if not thing.visible:
				taken.append("%s/%s" % [group, thing.name])
	return {
		"stage": QuestState.get_stage(),
		"water": WaterSystem.get_state(),
		"harpoons": weapons.get_harpoons(),
		"wrench": weapons.has_wrench(),
		# The file keeps thousandths of a second.
		"lamp charge": snappedf((player.get_node("Camera/Lamp") as PlayerLamp).get_charge_s(), 0.001),
		"damp gun": weapons.is_damp(),
		"matches": purse.get_matches(),
		"rags": purse.get_rags(),
		"map of Sych": purse.get_map_state(PlayerPurse.TRUE_MAP) if purse.has_map(PlayerPurse.TRUE_MAP) else -1,
		"map of Yurchyk": purse.get_map_state(PlayerPurse.FREE_MAP) if purse.has_map(PlayerPurse.FREE_MAP) else -1,
		"lines heard": Lines.get_ids().filter(QuestState.has_heard),
		"facts known": QuestState.get_facts(),
		"things taken": taken,
		"door is open": door().is_open(),
		"choice": QuestState.get_choice(),
		"since the offer": snappedf((level.get_node("Story") as Story)._since_offer_s, 0.001),
		"floors visited": floors.floors_visited,
		"since the last floor": floors.since_floors_s,
		"time played": snappedf(QuestState.get_played_s(), 0.001),
	}


## Nobody can lose the wrench in this level.
func _assert_every_field_has_changed() -> void:
	for field: String in _saved["stage 2"]:
		var values: Array = _saved.values().map(func(state: Dictionary) -> Variant: return state[field])
		gut.p("%s: %s" % [field, values if field not in ["lines heard", "facts known", "floors visited"] else values.map(func(names: Array) -> int: return names.size())])
		if field != "wrench":
			assert_false(values.all(func(value: Variant) -> bool: return value == values[0]), "%s changes in this game" % field)
