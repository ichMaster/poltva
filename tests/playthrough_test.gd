class_name PlaythroughTest
extends SneakingTest
## What the automated playthroughs of phase 4 share: the scene of the game as the app opens it,
## with a saved game of its own, the StoryWalker at the keys, the ways of the story in their
## order, and a log of what happened when.
##
## Nothing here helps the story along: no debug key, nothing taught, no stage begun, no water set
## and nobody put anywhere. The tests read the state of the game only to know when to go on.

const GAME: PackedScene = preload("res://level/game.tscn")
const TRUTH: StringName = QuestState.TRUTH
const SILENCE: StringName = QuestState.SILENCE
## The table of the stages in specification/Design.md, "Story and walkthrough".
const WATERS: Dictionary[int, WaterSystem.State] = {1: WORKING, 2: WORKING, 3: DROUGHT, 4: DROUGHT, 5: SURGE}
const RIGHT_ANSWER: String = "Помаранчева"
const BEFORE_GUARD: Vector3 = Vector3(0.0, QUAY_Y, 31.8)
const AT_MARKS: Vector3 = Vector3(1.0, 0.4, 39.0)
## In the sluice hall, before the handle.
const AT_HANDLE: Vector3 = Vector3(5.1, PLATFORM_Y, -84.0)
## The gangway leads from the hut of Ostap to the platform.
const GANGWAY_Z: float = -94.85
const GANGWAY_END: Vector3 = Vector3(5.0, PLATFORM_Y, GANGWAY_Z)
const TALK_LIMIT_S: float = 150.0
## What Hnat says after the truth.
const MEETS: Array[StringName] = [&"hnat_meets_01", &"hnat_meets_02", &"hnat_meets_03", &"hnat_meets_04", &"hnat_meets_05"]
## The feet of the stairs and the ladder by which she goes from the bell room over all tiers.
const TOP_STAIR: Vector3 = Vector3(-4.875, MIDDLE_TIER_Y, 19.4)
const LOWEST_STAIR: Vector3 = Vector3(4.875, LOWEST_TIER_Y, 19.4)
const QUAY_LADDER: Vector3 = Vector3(7.42, QUAY_Y, 19.6)

var game: Node
var play_log: PlayLog
var credits: int = 0
## She could not go on.
var is_lost: bool = false
var _play_clock: WalkClock = WalkClock.new()


## Writes down in every step of the physics what goes on, until the final shot begins.
class PlayLog:
	extends Node

	var player: Player
	var stages: Array[int] = []
	## The stages that QuestState has told of.
	var told_stages: Array[int] = []
	## The states of the water in each stage, one after another.
	var waters: Dictionary[int, Array] = {}
	## Of each stage: how long she moved, how long a conversation went on, and the rest.
	var way_s: Dictionary[int, float] = {}
	var talk_s: Dictionary[int, float] = {}
	var wait_s: Dictionary[int, float] = {}
	var began_at_s: Dictionary[int, float] = {}
	## The stages to whose beginning she went back.
	var failures: Array[int] = []
	var causes: Array[StringName] = []
	var choices: Array[StringName] = []
	## All lines that somebody has begun to say to her or for her.
	var lines: Array[StringName] = []
	var rings: int = 0
	## He pulls the cable himself, so there should be none.
	var rings_beside_ostap: int = 0
	var hits: int = 0
	var ended_with: Array[StringName] = []
	var ended_at_s: float = 0.0
	var held_a_weapon: bool = false
	## When she came into the sluice hall, and when Ostap talked to her for the first time. INF: not yet.
	var in_sluice_at_s: float = INF
	var met_ostap_at_s: float = INF
	## How many of the lines had begun before she came into the sluice hall.
	var lines_before_sluice: int = 0

	var _ostap: Character

	func _init(of: Player, ostap: Character) -> void:
		player = of
		_ostap = ostap
		# After everybody else.
		process_physics_priority = 2000

	func _ready() -> void:
		QuestState.stage_changed.connect(func(stage: int) -> void: told_stages.append(stage))
		QuestState.checkpoint_restored.connect(func(stage: int, _place: Transform3D) -> void: failures.append(stage))
		QuestState.choice_made.connect(func(choice: StringName) -> void: choices.append(choice))
		QuestState.bell_rang.connect(_on_bell_rang)
		VoicePlayer.line_began.connect(func(line: StringName) -> void: lines.append(line))
		QuestState.level_ended.connect(_on_level_ended)
		player.player_failed.connect(func(cause: StringName) -> void: causes.append(cause))
		player.get_target_body().was_hit.connect(func(_from: Vector3) -> void: hits += 1)

	func _on_bell_rang(_duration: float) -> void:
		rings += 1
		if (QuestState.get_choice().is_empty()
				and _ostap.global_position.distance_to(player.global_position) <= BALANCE.talk_ends_at_m):
			rings_beside_ostap += 1

	func _on_level_ended(choice: StringName) -> void:
		ended_with.append(choice)
		ended_at_s = QuestState.get_played_s()

	func _physics_process(delta: float) -> void:
		if not ended_with.is_empty() or not is_instance_valid(player):
			return
		held_a_weapon = held_a_weapon or player.get_target_body().holds_weapon
		if in_sluice_at_s == INF and Zone.number_at(get_tree(), player.global_position) == 6:
			in_sluice_at_s = QuestState.get_played_s()
			lines_before_sluice = lines.size()
		if met_ostap_at_s == INF and _ostap.is_talking():
			met_ostap_at_s = QuestState.get_played_s()
		var stage: int = QuestState.get_stage()
		if stages.is_empty() or stages[-1] != stage:
			stages.append(stage)
			began_at_s[stage] = QuestState.get_played_s()
			waters[stage] = []
			way_s[stage] = 0.0
			talk_s[stage] = 0.0
			wait_s[stage] = 0.0
		if waters[stage].is_empty() or waters[stage][-1] != WaterSystem.get_state():
			waters[stage].append(WaterSystem.get_state())
		if player.velocity.length() > 0.1:
			way_s[stage] += delta
		elif get_tree().get_nodes_in_group(Character.GROUP).any(
				func(node: Node) -> bool: return (node as Character).is_talking()):
			talk_s[stage] += delta
		else:
			wait_s[stage] += delta

	## How long a stage has lasted.
	func get_length_s(stage: int) -> float:
		var next: int = stages.find(stage) + 1
		return (began_at_s[stages[next]] if next < stages.size() else ended_at_s) - began_at_s[stage]

	func describe() -> String:
		var text: String = "stage   begins   lasts     way   talks  waiting  water\n"
		for stage: int in stages:
			text += "%5d %8.1f %7.1f %7.1f %7.1f %8.1f  %s\n" % [
				stage, began_at_s[stage], get_length_s(stage), way_s[stage], talk_s[stage], wait_s[stage],
				waters[stage].map(func(state: WaterSystem.State) -> StringName: return Lines.name_of(state))]
		text += "from the entrance of the sluice hall to the first word of Ostap: %.1f s\n" % get_search_s()
		return text

	## How long she has looked for Ostap in the sluice hall.
	func get_search_s() -> float:
		return met_ostap_at_s - in_sluice_at_s


func before_each() -> void:
	is_lost = false
	credits = 0
	_play_clock.speed_up()
	QuestState.save_file = ScratchFiles.path_of("playthrough.json")
	QuestState.delete_save()
	QuestState.prepare_new_game()
	open_game()


func after_each() -> void:
	_play_clock.restore()
	VoicePlayer.break_off()
	VoicePlayer.break_off_rumour()
	QuestState.delete_save()
	QuestState.save_file = ""
	super()
	QuestState.start_level(Transform3D.IDENTITY)


func has_enemies() -> bool:
	return false


## Loads the level as the app does, after QuestState has been prepared.
func open_game() -> void:
	game = GAME.instantiate()
	level = game.get_node("DryFord")
	player = game.get_node("Player")
	if has_enemies():
		passage_guard = level.get_node("Enemies/GuardPassage")
		channel_guard = level.get_node("Enemies/GuardChannel")
		platform_guard = level.get_node("Enemies/GuardPlatform")
	else:
		level.get_node("Enemies").free()
	add_child_autofree(game)
	(level.find_child("Ending", true, false) as Ending).open_credits = func(_tree: SceneTree) -> void: credits += 1
	sneaker = StoryWalker.new(player)
	walker = sneaker
	add_child_autofree(sneaker)
	play_log = PlayLog.new(player, level.get_node("Characters/Ostap") as Character)
	add_child_autofree(play_log)


# The story, stage by stage. Every part begins where the one before it ends.


func come_to_the_guard_and_answer() -> void:
	await go([
		WalkStep.to(AT_MARKS), WalkStep.to(BEFORE_GUARD),
		WalkStep.wait_until(VoicePlayer.is_asking).named("wait for the question")])
	assert_true(await (sneaker as StoryWalker).answer(RIGHT_ANSWER), "the right answer can be read")
	await go([
		silence(), WalkStep.wait_until(is_gate_open, 120.0).named("wait for the gate"), WalkStep.to(END_BRIDGE)])
	assert_eq(QuestState.get_stage(), 2)


func talk_to_hnat() -> void:
	await go([
		WalkStep.to(Vector3(-4.3, QUAY_Y, 21.7)), WalkStep.to(Vector3(-4.1, QUAY_Y, 20.2)),
		WalkStep.to(Vector3(-3.7, QUAY_Y, 12.0)),
		WalkStep.to(Vector3(-3.7, QUAY_Y, -10.0)), WalkStep.to(Vector3(-4.6, QUAY_Y, -17.6)),
		talk_to("Hnat"), silence()])
	assert_true(QuestState.knows(&"hnat_pays_for_the_answer"))


func see_the_bell_ring_and_talk_to_teofila() -> void:
	await go([
		WalkStep.to(Vector3(-4.2, QUAY_Y, -20.6)), WalkStep.climb_up(rungs(FAR_LONG_LADDER)),
		WalkStep.to(Vector3(-2.7, MIDDLE_TIER_Y, -19.5)), WalkStep.to(Vector3(-2.7, MIDDLE_TIER_Y, 11.0)),
		WalkStep.to(Vector3(2.7, MIDDLE_TIER_Y, 11.0)), WalkStep.to(Vector3(2.7, MIDDLE_TIER_Y, 20.4)),
		WalkStep.to(Vector3(2.7, MIDDLE_TIER_Y, 25.5)),
		WalkStep.wait_until(QuestState.knows.bind(&"bell_was_seen_ringing"), 10.0).named("wait for the bell"),
		# What the two say about it can be understood when the ring is over.
		WalkStep.wait_until(QuestState.has_heard.bind(&"teofila_alone_01"), 20.0).named("wait for Teofila to speak"),
		silence(), WalkStep.to(Vector3(3.6, MIDDLE_TIER_Y, 26.2)), talk_to("Teofila"), silence()])
	assert_true(QuestState.knows(&"bell_rings_by_itself"))
	assert_eq(QuestState.get_stage(), 2)


## From the bell room to the floors that she has not seen yet, the top tier and the lowest one, and
## down to the quay. The drought waits for them. She walks from end to end of the first bridge and
## back, as somebody does who looks round.
func look_round_the_tiers() -> void:
	await go([
		WalkStep.to(Vector3(2.7, MIDDLE_TIER_Y, 25.5)), WalkStep.to(Vector3(2.7, MIDDLE_TIER_Y, 20.4)),
		WalkStep.to(Vector3(2.7, MIDDLE_TIER_Y, 11.0)), WalkStep.to(Vector3(-2.7, MIDDLE_TIER_Y, 11.0)),
		WalkStep.to(Vector3(-2.7, MIDDLE_TIER_Y, 18.4)), WalkStep.climb_up(rungs(TOP_STAIR)),
		WalkStep.to(Vector3(-3.0, TOP_TIER_Y, 20.6)), WalkStep.to(Vector3(-2.7, TOP_TIER_Y, 18.0)),
		WalkStep.to(Vector3(-2.7, TOP_TIER_Y, 11.0)), WalkStep.to(Vector3(2.7, TOP_TIER_Y, 11.0)),
		WalkStep.to(Vector3(-2.7, TOP_TIER_Y, 11.0)), WalkStep.to(Vector3(-2.7, TOP_TIER_Y, 18.0)),
		WalkStep.to(Vector3(-3.0, TOP_TIER_Y, 20.6)), WalkStep.climb_down(rungs(TOP_STAIR)),
		WalkStep.to(Vector3(-2.7, MIDDLE_TIER_Y, 18.0)), WalkStep.to(Vector3(-2.7, MIDDLE_TIER_Y, 11.0)),
		WalkStep.to(Vector3(2.7, MIDDLE_TIER_Y, 11.0)), WalkStep.to(Vector3(2.7, MIDDLE_TIER_Y, 18.0)),
		WalkStep.to(Vector3(3.0, MIDDLE_TIER_Y, 20.6)), WalkStep.climb_down(rungs(LOWEST_STAIR))])
	assert_eq(QuestState.get_stage(), 2, "one floor is still missing")
	await go([
		WalkStep.to(Vector3(2.7, LOWEST_TIER_Y, 18.0)), WalkStep.to(Vector3(2.7, LOWEST_TIER_Y, 11.0)),
		WalkStep.to(Vector3(-2.7, LOWEST_TIER_Y, 11.0)), WalkStep.to(Vector3(2.7, LOWEST_TIER_Y, 11.0)),
		WalkStep.to(Vector3(2.7, LOWEST_TIER_Y, 18.0)), WalkStep.climb_down(rungs(QUAY_LADDER)),
		WalkStep.to(Vector3(8.15, QUAY_Y, 21.4)), WalkStep.to(END_BRIDGE)])
	assert_eq(QuestState.get_stage(), 2)


## She has seen everything that it waits for, so it does not take until the latest time.
func wait_for_the_drought() -> void:
	await go([stage_begins(3, BALANCE.drought_after_floors_s + 1.0), silence()])


## From the bridge at the arrival end of the hall.
func go_to_the_brickwork() -> void:
	var route: Array[WalkStep] = end_bridge_to_canal_stair()
	route.append(WalkStep.wait_until(stands_still).named("wait until the water has fallen"))
	route.append_array(canal_stair_to_wheel())
	route.append_array(wheel_to_brickwork())
	await go(route)


func go_through_the_passage_to_ostap() -> void:
	var route: Array[WalkStep] = through_the_gap()
	route.append_array(passage_to_sluice(-27.6).slice(0, -1))
	await go(route)
	await search_for_ostap()
	assert_eq(QuestState.get_stage(), 4)


## From the end of the passage by the shortest way through the tunnels, the settling chamber and the
## rooms behind it.
func search_for_ostap() -> void:
	await go(sluice_to_settling() + through_settling() + settling_to_ostap())


## Everything from the first second to the crack of the dam, by the shortest way that sees it all.
func play_until_the_dam_cracks() -> void:
	await come_to_the_guard_and_answer()
	await talk_to_hnat()
	await see_the_bell_ring_and_talk_to_teofila()
	await look_round_the_tiers()
	await wait_for_the_drought()
	await go_to_the_brickwork()
	await go_through_the_passage_to_ostap()
	await hear_everything_from_ostap()


## He opens his door with the last word, and she goes out to look at the dam. It cracks before her eyes.
func hear_everything_from_ostap() -> void:
	await go([
		silence(), talk_to("Ostap"), silence(), talk_to("Ostap"),
		WalkStep.wait_until(QuestState.knows.bind(&"dam_will_break"), TALK_LIMIT_S).named("listen to the end")])
	assert_false(keeper_door().is_open(), "his door stays shut until he has told her everything")
	assert_eq(QuestState.get_stage(), 4)
	await go([WalkStep.wait_until(keeper_door().is_open, BALANCE.keeper_door_waits_s + BALANCE.door_open_s + 1.0)
			.named("wait until he has opened his door")] as Array[WalkStep]
			+ LastWays.to_gangway() + ([stage_begins(5, BALANCE.dam_cracks_out_there_s + 1.0)] as Array[WalkStep]))


## The same at a walk. The feelers in the pool hear steps on the gangway only when she runs.
func walk_to_the_handle_and_ring() -> void:
	await go([
		WalkStep.to(GANGWAY_END), WalkStep.to(BEFORE_GATES), WalkStep.to(AT_HANDLE), WalkStep.use(handle())])


## From the place on the gangway where the dam has cracked before her eyes, straight on.
func run_to_the_platform() -> void:
	await go([WalkStep.run_to(GANGWAY_END), WalkStep.run_to(BEFORE_GATES)])


## From the gangway back past Ostap, up to the gallery, through the outlet and the room of the tank, and up to
## the wheel of the sluice.
func run_to_the_wheel() -> void:
	await go(LastWays.gangway_to_wheel(WalkStep.Gait.RUN))
	assert_true(QuestState.has_heard(Story.RUN_LINE), "he has called after her")


func ring_the_bell() -> void:
	await go([WalkStep.run_to(AT_HANDLE), WalkStep.use(handle())])


## She has to keep E pressed until the leaf is up.
func open_the_old_sluice() -> void:
	var is_open: Callable = func() -> bool: return old_sluice().get_lift() >= 1.0
	await go([
		WalkStep.run_to(before(old_wheel())),
		WalkStep.hold(old_wheel(), is_open, BALANCE.old_wheel_turn_s + 2.0).named("open the old sluice")])


## After the truth.
func go_back_to_the_hall() -> void:
	await go([WalkStep.to(Vector3(5.2, PLATFORM_Y, -84.0))] as Array[WalkStep] + platform_to_hall().slice(0, 2))
	await go_on_from_the_landing()


## After the silence: by the long tunnel and through the thin brickwork into the hall, where the surge stands.
func leave_by_the_tunnel() -> void:
	await go(LastWays.to_corridor(WalkStep.Gait.RUN))
	if not thin_brickwork().is_open():
		await go([
			WalkStep.run_to(CORRIDOR_BEND), WalkStep.run_to(CORRIDOR_END),
			WalkStep.wait_until(QuestState.has_heard.bind(&"myroslava_aside_bricked_02"), 15.0)
				.named("wait until she has seen what kind of wall it is")])
	await go(corridor_to_hall().slice(1))


## After the silence somebody goes back to look for Ostap: to the room where he was, through the channel, because the
## gangway is broken, onto the platform and up the stairs. The vault before the walkway has come down there.
func go_back_to_the_landing() -> void:
	await go(LastWays.back_to_ostap(WalkStep.Gait.RUN))
	if is_lost:
		return
	var escape: SluiceWays.Escape = await SluiceWays.new(self).leave(&"ostap")
	assert_true(escape.is_out, escape.describe())
	is_lost = not escape.is_out


## From there no way leads on but back through the water, up to the gallery and through the long tunnel.
func leave_the_landing_by_the_tunnel() -> void:
	await go(SluiceWays.new(self).landing_to_junction(WaterSystem.get_sluice_height(), false))
	await leave_by_the_tunnel()


## After the truth by the upper walkway. While she is on it the water rushes up, and right behind the door Hnat meets
## her. The door may be open already in a loaded game.
func go_on_from_the_landing() -> void:
	var way: Array[WalkStep] = platform_to_hall()
	await go(way.slice(2, 4))
	assert_false(WaterSystem.is_moving(), "the water stands before she is at the door")
	assert_eq(WaterSystem.get_height(), BALANCE.sluice_flood_full_m)
	if not door().is_open():
		await go(way.slice(4, 6))
	await go([
		WalkStep.to(Vector3(2.7, MIDDLE_TIER_Y, -22.0)).near(0.45),
		WalkStep.wait_until(func() -> bool: return MEETS[0] in play_log.lines, 3.0).named("meet Hnat")])
	assert_false(player.takes_keys())


## He says that the bell has saved the people, that nobody knows where Ostap is, and where the water has gone.
## Nothing else is said, and with that the level ends.
func listen_to_hnat() -> void:
	await go([WalkStep.wait_until(QuestState.is_ended, 50.0).named("listen to Hnat")])
	assert_eq(play_log.lines.slice(-MEETS.size()), MEETS)
	for line: StringName in play_log.lines:
		assert_false(line.begins_with("hnat_calls") or line.begins_with("hnat_rescue"), "nobody calls her: %s" % line)


## After the silence: along the end wall to the lantern of Hnat. He pulls her out of the water, says that not
## everybody got away and where the water has gone, and asks what has happened. Nothing else is said, and with that the level ends.
func swim_to_hnat() -> void:
	var rescue: Rescue = level.get_node("Rescue")
	await go([
		WalkStep.to(Vector3(0.0, 1.3, -20.7)).at_any_height(),
		WalkStep.to(rescue.get_place_in_water()).at_any_height().near(BALANCE.rescue_reach_m),
		WalkStep.wait_until(func() -> bool: return play_log.lines[-1] == &"hnat_rescue_01", 0.5).named("take his hand")])
	await go([WalkStep.wait_until(QuestState.is_ended, 35.0).named("listen to Hnat")])
	assert_eq(play_log.lines.slice(-4), [&"hnat_rescue_01", &"hnat_rescue_02", &"hnat_rescue_04", &"hnat_rescue_03"] as Array[StringName])
	assert_has(play_log.lines, &"hnat_calls_01")


func watch_the_end() -> void:
	await go([
		WalkStep.wait_until(QuestState.is_ended, 60.0).named("wait for the final shot"),
		WalkStep.wait_until(func() -> bool: return credits > 0, 100.0).named("watch the final shot")])


# What every playthrough has to show


## Criterion 4.1, and that the level has ended with this choice.
func assert_whole_story(choice: StringName) -> void:
	gut.p(play_log.describe())
	assert_eq(play_log.stages, [1, 2, 3, 4, 5] as Array[int], "in this order")
	assert_eq(play_log.told_stages, [2, 3, 4, 5] as Array[int], "and each of them once")
	for stage: int in play_log.stages:
		assert_eq(play_log.waters[stage], [WATERS[stage]], "the water in stage %d, from its beginning to its end" % stage)
	assert_eq(play_log.choices, [choice] as Array[StringName])
	assert_eq(play_log.ended_with, [choice] as Array[StringName])
	assert_eq(play_log.rings_beside_ostap, 0)
	assert_nobody_has_told_of_the_sluice()
	assert_eq(credits, 1, "the credits follow")
	assert_false(QuestState.has_save(), "a game that is over cannot be gone on with")


## The owner's wish of Dec 26, 2026: nobody says that there is a sluice hall before she has found it
## herself.
func assert_nobody_has_told_of_the_sluice() -> void:
	assert_gt(play_log.lines_before_sluice, 0, "she has heard people talk before")
	for id: StringName in play_log.lines.slice(0, play_log.lines_before_sluice):
		assert_false(Lines.find(id).text.to_lower().contains("шлюз"), "%s names the sluice" % id)


# The parts of the ways


## After the first step that she cannot do she stays where she is, so that only this one is reported.
func go(route: Array[WalkStep]) -> void:
	if is_lost:
		return
	var result: WalkResult = await sneaker.walk(route)
	assert_true(result.is_ok(), result.describe())
	is_lost = not result.is_ok()


func talk_to(character_name: String) -> WalkStep:
	return WalkStep.use(level.get_node("Characters/%s/Interactable" % character_name) as Interactable)


func silence() -> WalkStep:
	return WalkStep.wait_until(func() -> bool: return not VoicePlayer.is_talking(), TALK_LIMIT_S).named("wait for the end of the talk")


func stage_begins(stage: int, limit_s: float) -> WalkStep:
	return WalkStep.wait_until(func() -> bool: return QuestState.get_stage() == stage, limit_s).named("wait for stage %d" % stage)


## Goes up to a thing that can do nothing any more, and presses E at it again and again.
func try_in_vain(from: Vector3, thing: Interactable) -> void:
	await go([WalkStep.to(from)])
	if not is_lost:
		await (sneaker as StoryWalker).press_e_at(thing)


## The way to a place on the same floor, as the baked navigation knows it.
func find_way(to: Vector3) -> Array[WalkStep]:
	var navigation: LevelNavigation = get_tree().get_first_node_in_group(LevelNavigation.GROUP)
	var route: Array[WalkStep] = []
	for point: Vector3 in navigation.find_path(player.global_position, to, LevelNavigation.WALK):
		route.append(WalkStep.to(point))
	route.append(WalkStep.to(to))
	return route


## Goes there and presses E at a thing.
func fetch(thing: Interactable, from: Vector3) -> void:
	await go(find_way(from) + ([WalkStep.use(thing)] as Array[WalkStep]))


func thing_at(path: String) -> Interactable:
	return level.get_node(path + "/Interactable") as Interactable


## The handle of the bell cable, the red wheel of the gates and the wheel of the old sluice.
func handle() -> Interactable:
	return level.get_node("SluiceHall/Props/BellPull/Interactable") as Interactable


func red_wheel() -> Interactable:
	return level.find_children("*", "GateControl", true, false)[0].get_node("Interactable") as Interactable


func old_sluice() -> OldSluice:
	return level.find_children("*", "OldSluice", true, false)[0] as OldSluice


func old_wheel() -> Interactable:
	return old_sluice().get_node("Wheel/Interactable") as Interactable


## Where one stands to use a wheel: the user is on the side of its +Z.
func before(wheel: Interactable) -> Vector3:
	var stand: Node3D = wheel.get_parent()
	return stand.global_position + stand.global_basis.z


## The door of the room of Ostap.
func keeper_door() -> KeeperDoor:
	return level.find_child("KeeperDoor", true, false) as KeeperDoor


func door() -> OneWayDoor:
	return level.find_child("DoorToHall", true, false) as OneWayDoor


func is_gate_open() -> bool:
	return (level.find_children("*", "FootbridgeGate", true, false)[0] as FootbridgeGate).is_open()


func stands_still() -> bool:
	return not WaterSystem.is_moving()
