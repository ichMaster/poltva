extends PlaythroughTest
## Whoever plays the story of phase 4 in an unusual way comes to its end as well: she talks to
## nobody in the station but Hnat, and to him only when a resident sends her there, she goes back to
## the platform and the stairs after the silence, she lets the time for the choice run out, she drowns after it.


## The drought waits for the offer of Hnat. She has seen nothing but the quays, so it comes at the
## latest time after it. After the silence she goes back to the platform and up the stairs. She cannot ring the bell
## any more, and the walkway behind the stairs is blocked, so that she has to go all the way back to the long tunnel.
func test_whoever_talks_only_to_hnat_and_late_sees_the_end_all_the_same() -> void:
	await come_to_the_guard_and_answer()
	var passed_at_s: float = QuestState.get_played_s()
	await go(end_bridge_to_canal_stair())
	await go([
		WalkStep.wait_until(QuestState.has_heard.bind(Summons.LINE), BALANCE.summons_first_s + 60.0).named("wait until somebody sends her to Hnat"),
		# The call comes a little earlier, because she has walked meanwhile.
		WalkStep.wait(BALANCE.drought_latest_s - BALANCE.summons_first_s + 30.0)])
	assert_gt(QuestState.get_played_s() - passed_at_s, BALANCE.drought_latest_s)
	assert_eq(QuestState.get_stage(), 2, "no drought without his offer")
	await go(find_way(END_BRIDGE))
	await talk_to_hnat()
	var heard_at_s: float = QuestState.get_played_s()
	await go(find_way(END_BRIDGE) + end_bridge_to_canal_stair() + ([stage_begins(3, BALANCE.drought_latest_s)] as Array[WalkStep]))
	assert_between(QuestState.get_played_s() - heard_at_s, BALANCE.drought_latest_s - 15.0, BALANCE.drought_latest_s + 1.0)
	assert_false(QuestState.knows(&"bell_rings_by_itself") or QuestState.knows(&"bell_was_seen_ringing"))
	await go([WalkStep.wait_until(stands_still).named("wait until the water has fallen")])
	await go(canal_stair_to_wheel() + wheel_to_brickwork())
	await go_through_the_passage_to_ostap()
	await hear_everything_from_ostap()
	await run_to_the_wheel()
	var rings_before: int = play_log.rings
	await open_the_old_sluice()
	var said_before: int = play_log.lines.size()
	await go_back_to_the_landing()
	var said: Array[StringName] = play_log.lines.slice(said_before)
	gut.p("heard on the way to him: %s" % [said])
	assert_has(said, OstapCalls.CALLS[1], "he calls again and again")
	assert_has(said, &"myroslava_aside_deep_01", "and she is afraid of the water between them")
	assert_true((level.get_node("SluiceHall/Props/BellPull") as BellPull).is_torn())
	await go([WalkStep.to(AT_HANDLE).at_any_height()])
	await (sneaker as StoryWalker).press_e_at(handle())
	assert_eq(QuestState.get_choice(), SILENCE, "the cable is torn")
	assert_eq(play_log.rings, rings_before, "the bell stays silent")
	await go([
		WalkStep.to(Vector3(5.2, PLATFORM_Y, -84.0)).at_any_height(), WalkStep.to(Vector3(4.1, PLATFORM_Y, -77.6)).at_any_height(),
		WalkStep.to(SluiceWays.LANDING)])
	var to_the_door: WalkResult = await walker.walk([WalkStep.to(Vector3(2.7, MIDDLE_TIER_Y, -61.0))])
	assert_false(to_the_door.is_ok(), "the vault has come down before the walkway")
	await go([WalkStep.to(SluiceWays.LANDING)])
	await leave_the_landing_by_the_tunnel()
	await swim_to_hnat()
	await watch_the_end()
	assert_whole_story(SILENCE)
	assert_eq(play_log.failures, [] as Array[int])


## In the passage the water reaches the ceiling, and nobody can stay above it there. Before the
## choice nobody can drown: the time for it is over earlier. After it the sluice hall is under water, so
## she goes on from the landing of its stairs.
func test_whoever_comes_too_late_goes_on_from_the_gangway_and_whoever_drowns_from_the_landing() -> void:
	await play_until_the_dam_cracks()
	await go([WalkStep.wait_until(func() -> bool: return play_log.failures.size() == 1, BALANCE.choice_time_s + 5.0).named("let the time run out")])
	assert_eq(QuestState.get_choice(), &"")
	assert_true(QuestState.can_choose(), "she can choose again")
	await go([WalkStep.wait_until(func() -> bool: return play_log.lines.count(&"ostap_crack_01") == 2, 3.0).named("hear again what it is about")])
	await go([WalkStep.wait(1.0)])
	await run_to_the_platform()
	await ring_the_bell()
	assert_eq(QuestState.get_choice(), TRUTH)
	await go([
		WalkStep.run_to(Vector3(4.1, PLATFORM_Y, -78.6)), WalkStep.climb_down(rungs(SLUICE_RUNGS)),
		WalkStep.to(Vector3(0.1, BED_Y, -75.5)).at_any_height(), WalkStep.to(Vector3(0.1, BED_Y, -71.0)).at_any_height(),
		WalkStep.wait_until(func() -> bool: return play_log.failures.size() == 2, 60.0).named("drown")])
	assert_eq(QuestState.get_choice(), TRUTH, "the choice stays")
	assert_gt(player.global_position.y, WaterSystem.get_height_at(player.global_position), "on the landing over the full hall")
	await go_on_from_the_landing()
	await listen_to_hnat()
	await watch_the_end()
	gut.p(play_log.describe())
	assert_eq(play_log.causes, [&"too_late", &"drowned"] as Array[StringName])
	assert_eq(play_log.failures, [5, 5] as Array[int])
	assert_eq(play_log.told_stages, [2, 3, 4, 5, 5] as Array[int], "the dam cracks again, but not after the choice")
	assert_eq(play_log.ended_with, [TRUTH] as Array[StringName])
	assert_eq(credits, 1)
