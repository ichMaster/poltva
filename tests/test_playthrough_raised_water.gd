extends PlaythroughTest
## Whoever raises the water at the gates of stage 4 before she has heard Ostap out sees the great
## surge of stage 5 all the same: the water falls again before the dam cracks, and she can choose
## as long as it rises.

## Before the wheel for the surge.
const AT_SURGE_WHEEL: Vector3 = Vector3(4.6, PLATFORM_Y, -93.0)


func test_whoever_has_raised_the_water_herself_sees_the_surge_all_the_same() -> void:
	await come_to_the_guard_and_answer()
	await talk_to_hnat()
	await see_the_bell_ring_and_talk_to_teofila()
	await wait_for_the_drought()
	await go_to_the_brickwork()
	await go_through_the_passage_to_ostap()
	await go([silence(), talk_to("Ostap"), silence()])
	await run_to_the_platform()
	await go([
		WalkStep.to(AT_SURGE_WHEEL),
		WalkStep.use(level.find_child("ControlSurge", true, false).get_node("Interactable") as Interactable),
		WalkStep.wait(1.0), WalkStep.wait_until(stands_still, BALANCE.water_transition_s + 5.0).named("wait for the high water")])
	assert_eq(WaterSystem.get_state(), SURGE)
	# He has gone up to his loft before the water.
	await go([
		WalkStep.to(AT_GANGWAY), WalkStep.to(Vector3(-6.8, PLATFORM_Y, GANGWAY_Z)), WalkStep.to(ON_LOFT),
		talk_to("Ostap"),
		WalkStep.wait_until(QuestState.knows.bind(&"dam_will_break"), TALK_LIMIT_S).named("listen to the end"),
		stage_begins(5, 20.0)])
	var height_at_crack: float = WaterSystem.get_height()
	await go([WalkStep.wait(1.0)])
	assert_true(WaterSystem.is_moving())
	assert_gt(WaterSystem.get_height(), height_at_crack, "it rises")
	await go([WalkStep.to(Vector3(-6.8, PLATFORM_Y, GANGWAY_Z)), WalkStep.run_to(AT_GANGWAY)])
	await ring_the_bell()
	assert_eq(QuestState.get_choice(), TRUTH)
	await go_back_to_the_hall()
	await ask_how_it_ended("Teofila", Vector3(2.5, MIDDLE_TIER_Y, -15.0))
	await watch_the_end()
	gut.p(play_log.describe())
	assert_eq(play_log.stages, [1, 2, 3, 4, 5] as Array[int])
	assert_eq(play_log.waters[4], [DROUGHT, SURGE, DROUGHT])
	assert_eq(play_log.waters[5], [SURGE])
	assert_eq(play_log.ended_with, [TRUTH] as Array[StringName])
	assert_eq(play_log.failures, [] as Array[int])
	assert_eq(credits, 1)
