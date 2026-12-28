extends PlaythroughTest
## Criteria 4.1 and 4.2 of phase 4 with the first ending: she plays from the first second to the
## credits, rings the bell, and cannot open the old sluice any more. The red wheel of the gates
## jams all the time. Hnat meets her behind the door of the upper walkway, and with his last word the level ends.


func test_the_story_with_the_truth() -> void:
	await play_until_the_dam_cracks()
	await run_to_the_platform()
	var rings_before: int = play_log.rings
	var gangway: Gangway = level.get_node("SluiceHall/Props/Gangway")
	var ostap: Ostap = level.get_node("Characters/Ostap")
	var came_to_hall: Array[Vector3] = []
	var watch: Callable = func() -> void:
		if not ostap.is_gone() and Zone.number_at(get_tree(), ostap.global_position) in [3, 7]:
			came_to_hall.append(ostap.global_position)
	get_tree().physics_frame.connect(watch)
	await ring_the_bell()
	assert_eq(QuestState.get_choice(), TRUTH)
	await try_in_vain(before(red_wheel()), red_wheel())
	assert_eq(QuestState.get_choice(), TRUTH, "the red wheel is jammed")
	assert_eq(old_wheel().prompt, GateControl.JAMMED_TEXT, "and so is the one in the tower")
	assert_eq(old_sluice().get_lift(), 0.0)
	await go_back_to_the_hall()
	assert_true((level.find_children("*", "LowestTier", true, false)[0] as LowestTier).is_lost(), "the lowest tier is gone")
	await listen_to_hnat()
	get_tree().physics_frame.disconnect(watch)
	await watch_the_end()
	assert_whole_story(TRUTH)
	assert_eq(play_log.failures, [] as Array[int])
	assert_eq(play_log.rings - rings_before, BALANCE.truth_rings)
	assert_true(gangway.is_broken(), "the hole that tears further open takes it")
	assert_true(ostap.is_gone(), "nobody knows where Ostap is")
	assert_eq(came_to_hall, [] as Array[Vector3], "and she has not met him")
	assert_false(play_log.held_a_weapon)
