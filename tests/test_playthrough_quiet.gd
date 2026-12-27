extends PlaythroughTest
## Criterion 4.4 of phase 4: with all enemies in the level she comes from the first second to the
## credits without a weapon in her hands. She sneaks past them, and nobody dies.

const HARMFUL: Array[StringName] = [&"shoot", &"strike", &"holster"]
## The owner wants the search for Ostap to take some minutes.
const SEARCH_AT_LEAST_S: float = 120.0


func has_enemies() -> bool:
	return true


func test_the_story_without_an_attack() -> void:
	# The guards leave the level in the end, so they are counted at its beginning.
	var enemies: Array[Enemy] = sneaker.find_enemies()
	assert_eq(enemies.size(), 14, "eleven feelers and three guards")
	await come_to_the_guard_and_answer()
	await talk_to_hnat()
	await see_the_bell_ring_and_talk_to_teofila()
	await look_round_the_tiers()
	await wait_for_the_drought()
	await go_to_the_brickwork()
	await go(gap_to_island())
	await go(island_to_second_ledge())
	await go(second_ledge_to_corner())
	await go(corner_to_ostap())
	await hear_everything_from_ostap()
	# From the crack on the guards only flee, and she has no time to wait for them. She has enough to
	# walk.
	sneaker.never_stops = true
	await walk_to_the_handle_and_ring()
	await go_back_to_the_hall()
	await see_the_tier_break_away()
	await ask_how_it_ended("Hnat", Vector3(2.5, MIDDLE_TIER_Y, -18.6))
	await watch_the_end()
	gut.p("attacks %s\nalarms %s\nhits %d, failures %s, stopped for %.0f s" % [
		sneaker.attacks, sneaker.alarms, play_log.hits, play_log.failures, sneaker.stopped_s])
	assert_whole_story(TRUTH)
	assert_gt(play_log.get_search_s(), SEARCH_AT_LEAST_S, "she walks through tunnels and rooms for some minutes")
	assert_eq(play_log.failures, [] as Array[int])
	assert_eq(sneaker.attacks, PackedStringArray(), "nobody attacks")
	assert_eq(play_log.hits, 0)
	for action: StringName in HARMFUL:
		assert_does_not_have((sneaker as StoryWalker).pressed, action)
	assert_false(play_log.held_a_weapon)
	for enemy: Enemy in enemies:
		assert_false(enemy.is_dead(), "%s lives" % enemy.name)
