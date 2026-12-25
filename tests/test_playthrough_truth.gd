extends PlaythroughTest
## Criteria 4.1 and 4.2 of phase 4 with the first ending: she plays from the first second to the
## credits, tells the truth, and cannot close the gates any more.


func test_the_story_with_the_truth() -> void:
	await play_until_the_dam_cracks()
	await run_to_the_platform()
	var rings_before: int = play_log.rings
	await ring_the_bell()
	assert_eq(QuestState.get_choice(), TRUTH)
	await try_in_vain(AT_WHEEL, wheel())
	assert_eq(QuestState.get_choice(), TRUTH, "the wheels are jammed")
	await go_back_to_the_hall()
	await see_the_tier_break_away()
	await ask_how_it_ended("Hnat", Vector3(2.5, MIDDLE_TIER_Y, -18.6))
	await meet_ostap_in_the_hall()
	await watch_the_end()
	assert_whole_story(TRUTH)
	assert_eq(play_log.failures, [] as Array[int])
	assert_eq(play_log.rings - rings_before, BALANCE.truth_rings)
	assert_false((level.get_node("SluiceHall/Props/Gangway") as Gangway).is_broken(), "Ostap could leave")
	assert_false(play_log.held_a_weapon)
