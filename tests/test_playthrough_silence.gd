extends PlaythroughTest
## Criteria 4.1 and 4.2 of phase 4 with the second ending: she plays from the first second to the
## credits, opens the old sluice without a word, and cannot ring the bell any more.


func test_the_story_with_the_silence() -> void:
	await play_until_the_dam_cracks()
	await run_to_the_platform()
	var rings_before: int = play_log.rings
	await open_the_old_sluice()
	assert_eq(QuestState.get_choice(), SILENCE)
	# At first the cable still hangs, and then its end lies on the floor.
	await try_in_vain(AT_HANDLE, handle())
	await go([WalkStep.wait_until((level.get_node("SluiceHall/Props/BellPull") as BellPull).is_torn, 10.0)])
	await try_in_vain(AT_HANDLE, handle())
	assert_eq(QuestState.get_choice(), SILENCE, "the cable is torn")
	await go_back_to_the_hall()
	await ask_how_it_ended("Teofila", Vector3(2.7, MIDDLE_TIER_Y, -21.4))
	await watch_the_end()
	assert_whole_story(SILENCE)
	assert_eq(play_log.failures, [] as Array[int])
	assert_eq(play_log.rings, rings_before, "the bell stays silent")
	assert_true((level.get_node("SluiceHall/Props/Gangway") as Gangway).is_broken(), "Ostap cannot leave")
	assert_false(play_log.held_a_weapon)
