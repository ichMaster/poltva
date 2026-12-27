extends PlaythroughTest
## The end of the silence alone, from a game that was saved after it: she comes back at the beginning of the
## long tunnel, and the ending finds her where she comes out, whether the thin brickwork still stands or
## she has broken it long before.


func test_the_end_from_a_game_that_was_saved_after_the_silence(is_broken: bool = use_parameters([false, true])) -> void:
	_open_after_the_silence(is_broken)
	assert_eq(QuestState.get_choice(), SILENCE)
	assert_almost_eq(player.global_position, LastWays.JUNCTION + Vector3(0.0, 0.0, -7.5), Vector3.ONE * 0.05)
	assert_eq(thin_brickwork().is_open(), is_broken)
	assert_true((level.get_node("Characters/Ostap") as Ostap).is_gone())
	await leave_by_the_tunnel()
	assert_true(thin_brickwork().is_open())
	await ask_how_it_ended("Hnat", Vector3(-2.8, MIDDLE_TIER_Y, -19.8))
	await watch_the_end()
	assert_eq(play_log.ended_with, [SILENCE] as Array[StringName])
	assert_eq(play_log.failures, [] as Array[int])
	assert_eq(credits, 1)


## As the app does it with a file that was written by the game.
func _open_after_the_silence(is_broken: bool) -> void:
	var save: SaveGame = SaveGame.new()
	save.stage = QuestState.LAST_STAGE
	save.water = SURGE
	save.choice = SILENCE
	save.facts_known = [&"water_mark_answered", Story.DAM_WILL_BREAK, QuestState.CHOICE_FACTS[SILENCE]]
	if is_broken:
		save.things_taken = [SaveGame.name_of(thin_brickwork())]
	assert_true(save.write_to(QuestState.save_file))
	sneaker.free()
	play_log.free()
	game.free()
	assert_true(QuestState.prepare_saved_game())
	open_game()
	credits = 0
