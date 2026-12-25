extends PlaythroughTest
## Whoever plays the story of phase 4 in an unusual way comes to its end as well: she talks to
## nobody in the station, she lets the time for the choice run out, she drowns after it.
## That she raises the water herself is in test_playthrough_raised_water.gd, and that she gets back
## to the gates after leaving in her own surge in test_story_in_level.gd.


## The drought comes at the latest time, and the final shot does as well.
func test_whoever_talks_to_nobody_sees_the_end_all_the_same() -> void:
	await come_to_the_guard_and_answer()
	await go(end_bridge_to_canal_stair() + ([stage_begins(3, BALANCE.drought_latest_s + 1.0)] as Array[WalkStep]))
	assert_false(QuestState.knows(&"hnat_pays_for_the_answer") or QuestState.knows(&"bell_rings_by_itself"))
	await go([WalkStep.wait_until(stands_still).named("wait until the water has fallen")])
	await go(canal_stair_to_wheel() + wheel_to_brickwork())
	await go_through_the_passage_to_ostap()
	await hear_everything_from_ostap()
	await run_to_the_platform()
	await close_the_gates()
	await go_back_to_the_hall()
	await go(find_way(Vector3(2.7, MIDDLE_TIER_Y, -11.0)))
	await go([WalkStep.wait_until(QuestState.is_ended, BALANCE.ending_latest_s + 5.0).named("wait for the final shot")])
	assert_false(QuestState.knows(&"told_how_it_ended"))
	await watch_the_end()
	assert_whole_story(SILENCE)
	assert_almost_eq(play_log.get_length_s(2), BALANCE.drought_latest_s, 1.0)
	assert_eq(play_log.failures, [] as Array[int])


## In the passage the water reaches the ceiling, and nobody can stay above it there. Before the
## choice nobody can drown: the time for it is over earlier.
func test_whoever_comes_too_late_and_whoever_drowns_goes_on_from_the_platform() -> void:
	await play_until_the_dam_cracks()
	await go([WalkStep.wait_until(func() -> bool: return play_log.failures.size() == 1, BALANCE.choice_time_s + 5.0).named("let the time run out")])
	assert_eq(QuestState.get_choice(), &"")
	assert_true(QuestState.can_choose(), "she can choose again")
	await go([WalkStep.wait_until(func() -> bool: return play_log.lines.count(&"ostap_crack_01") == 2, 3.0).named("hear again what it is about")])
	await go([WalkStep.wait(1.0)])
	await ring_the_bell()
	assert_eq(QuestState.get_choice(), TRUTH)
	await go([
		WalkStep.run_to(Vector3(4.1, PLATFORM_Y, -78.6)), WalkStep.climb_down(rungs(SLUICE_RUNGS)),
		WalkStep.to(Vector3(0.1, BED_Y, -75.5)).at_any_height(), WalkStep.to(Vector3(0.1, BED_Y, -71.0)).at_any_height(),
		WalkStep.wait_until(func() -> bool: return play_log.failures.size() == 2, 60.0).named("drown")])
	assert_eq(QuestState.get_choice(), TRUTH, "the choice stays")
	await go_back_to_the_hall()
	await ask_how_it_ended("Teofila", Vector3(2.5, MIDDLE_TIER_Y, -15.0))
	await watch_the_end()
	gut.p(play_log.describe())
	assert_eq(play_log.causes, [&"too_late", &"drowned"] as Array[StringName])
	assert_eq(play_log.failures, [5, 5] as Array[int])
	assert_eq(play_log.told_stages, [2, 3, 4, 5, 5] as Array[int], "the dam cracks again, but not after the choice")
	assert_eq(play_log.ended_with, [TRUTH] as Array[StringName])
	assert_eq(credits, 1)
