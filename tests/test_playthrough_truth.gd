extends PlaythroughTest
## Criteria 4.1 and 4.2 of phase 4 with the first ending: she plays from the first second to the
## credits, tells the truth, and cannot open the old sluice any more. The red wheel of the gates
## jams all the time.


func test_the_story_with_the_truth() -> void:
	await play_until_the_dam_cracks()
	await run_to_the_platform()
	var rings_before: int = play_log.rings
	var gangway: Gangway = level.get_node("SluiceHall/Props/Gangway")
	var ostap: Character = level.get_node("Characters/Ostap")
	var ostap_was_at: Array[Vector3] = []
	(level.get_node("SluiceHall/Props/Dam") as Dam).tore_open.connect(
			func() -> void: ostap_was_at.append(ostap.global_position))
	await ring_the_bell()
	assert_eq(QuestState.get_choice(), TRUTH)
	await try_in_vain(before(red_wheel()), red_wheel())
	assert_eq(QuestState.get_choice(), TRUTH, "the red wheel is jammed")
	assert_eq(old_wheel().prompt, GateControl.JAMMED_TEXT, "and so is the one in the tower")
	assert_eq(old_sluice().get_lift(), 0.0)
	await go_back_to_the_hall()
	await see_the_tier_break_away()
	await ask_how_it_ended("Hnat", Vector3(2.5, MIDDLE_TIER_Y, -18.6))
	await meet_ostap_in_the_hall()
	await watch_the_end()
	assert_whole_story(TRUTH)
	assert_eq(play_log.failures, [] as Array[int])
	assert_eq(play_log.rings - rings_before, BALANCE.truth_rings)
	assert_true(gangway.is_broken(), "the hole that tears further open takes it")
	assert_eq(ostap_was_at.size(), 1)
	assert_gt(ostap_was_at[0].x, gangway.global_position.x + Gangway.CHANNEL_HALF_M, "Ostap was over it by then")
	assert_false(play_log.held_a_weapon)
