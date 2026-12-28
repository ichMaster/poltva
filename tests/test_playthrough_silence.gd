extends PlaythroughTest
## Criteria 4.1 and 4.2 of phase 4 with the second ending: she plays from the first second to the
## credits. From the gangway she goes back into the tunnels, opens the sluice alone, hears Ostap call for help,
## runs away by the long tunnel and through the thin brickwork, and Hnat pulls her out of the water.
## test_playthrough_odd_ways.gd has the way back to Ostap and by the stairs.

## What Myroslava says about the inscription on the sluice.
const READS: Array[StringName] = [
	&"myroslava_aside_sluice_01", &"myroslava_aside_sluice_02", &"myroslava_aside_sluice_03",
	&"myroslava_aside_sluice_04", &"myroslava_aside_sluice_05"]


func test_the_story_with_the_silence() -> void:
	await play_until_the_dam_cracks()
	await run_to_the_wheel()
	var rings_before: int = play_log.rings
	var ostap: Ostap = level.get_node("Characters/Ostap")
	assert_false(ostap.is_on_the_way(), "Ostap stays in his hut")
	var said_before: int = play_log.lines.size()
	await open_the_old_sluice()
	assert_eq(QuestState.get_choice(), SILENCE)
	var chose_at_s: float = QuestState.get_played_s()
	assert_false(ostap.is_gone())
	await try_in_vain(LastWays.AT_WHEEL, old_wheel())
	assert_false(play_log.held_a_weapon, "she takes the wrench only for the brickwork")
	await go([WalkStep.wait_until(QuestState.has_heard.bind(&"myroslava_silence_01"), 10.0).named("hear what she says to him")])
	assert_true(ostap.is_gone())
	assert_true((level.get_node("SluiceHall/Props/KeeperHut") as KeeperHut).is_broken())
	assert_eq(play_log.lines[-1], &"myroslava_silence_01")
	assert_eq(play_log.lines.slice(said_before).filter(func(line: StringName) -> bool: return Lines.find(line).speaker == &"ostap"), [] as Array[StringName], "nothing is heard of him yet")
	await leave_by_the_tunnel()
	assert_has(play_log.lines, OstapCalls.CALLS[0], "he calls for help behind her")
	assert_has(play_log.lines, OstapCalls.HER_ANSWER)
	assert_has(play_log.lines, OstapCalls.CALLS[1], "and once more, although she runs as fast as she can")
	gut.p("heard in the tunnel: %s" % [play_log.lines.slice(said_before)])
	gut.p("in the hall %.1f s after the wheel, the water at %.2f m" % [QuestState.get_played_s() - chose_at_s, WaterSystem.get_height()])
	assert_eq(WaterSystem.get_time_left(), 0.0, "Hnat stands on the lifted tier, so the water has to be there before her")
	var grid: LightGrid = level.get_node("LightGrid")
	assert_gte(grid._standing_s, BALANCE.surge_bright_s + grid.stutter_s, "and the lamp that would mislead her is out")
	await swim_to_hnat()
	await watch_the_end()
	assert_whole_story(SILENCE)
	assert_eq(play_log.failures, [] as Array[int])
	assert_eq(play_log.rings, rings_before, "the bell stays silent")
	assert_true((level.get_node("SluiceHall/Props/Gangway") as Gangway).is_broken(), "nobody else goes by it")
	assert_true(thin_brickwork().is_open())
	assert_false(door().is_open(), "she was never at the door to the hall")
	assert_false(player.get_target_body().holds_weapon, "and has put it away")


## With her lamp on in the settling chamber, as anybody would have it there. She reads the inscription on the
## sluice before she has met Ostap, and all that she thinks of it comes one after another.
func search_for_ostap() -> void:
	var said: Dictionary[StringName, Vector3] = {}
	var note: Callable = func(line: StringName) -> void:
		if line in READS:
			said[line] = player.global_position
	VoicePlayer.line_began.connect(note)
	await go(sluice_to_settling())
	await (sneaker as StoryWalker).press(&"lamp")
	await go(through_settling())
	await (sneaker as StoryWalker).press(&"lamp")
	await go(settling_to_ostap())
	VoicePlayer.line_began.disconnect(note)
	for line: StringName in said:
		gut.p("%s at %.1v" % [line, said[line]])
	assert_eq(said.keys(), READS)
	assert_eq(play_log.met_ostap_at_s, INF)
