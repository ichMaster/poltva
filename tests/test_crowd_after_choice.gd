extends GutTest
## The residents after the choice of stage 5. With the truth the lowest tier is lost: everybody is
## up before it breaks away, and nobody ever goes below the middle tier again, whatever the water
## does. With the silence the life from before the drought comes back.
##
## The schedule, the ways, the hall, the water and the story are the real ones.

const DIRECTOR: PackedScene = preload("res://actors/crowd/crowd_director.tscn")
const HALL: PackedScene = preload("res://level/zones/zone_3_hall.tscn")
const CHARACTERS: PackedScene = preload("res://actors/characters/characters.tscn")
const BALANCE: Balance = preload("res://data/balance.tres")
const DROUGHT: WaterSystem.State = WaterSystem.State.DROUGHT
const WORKING: WaterSystem.State = WaterSystem.State.WORKING
const SURGE: WaterSystem.State = WaterSystem.State.SURGE
const RESIDENTS: int = 30
const TICK_S: float = 1.0 / 60.0
## A little below the deck of the middle tier. Whoever is lower stands on the lowest tier or its
## stairs, on a quay, on a ladder or in the water.
const MIDDLE_TIER_Y: float = 5.5
## Higher than the quays and lower than the lowest tier.
const BELOW_Y: float = 2.0
## So many people are below at the busy moments, or more.
const MANY: int = 6
const AT_PLACE_M: float = 0.35
## Her way after the bell: from the stairs of the sluice hall along the upper walkway to its door, and a place
## behind it among the people.
const AT_THE_STAIRS: Vector3 = Vector3(2.7, 5.6, -67.5)
const AT_THE_DOOR: Vector3 = Vector3(2.7, 5.6, -24.0)
const ON_THE_GALLERY: Vector3 = Vector3(2.7, 5.6, 0.0)
const WALKS_M_S: float = 1.5

var _clock: WalkClock = WalkClock.new()
var _director: CrowdDirector


func before_each() -> void:
	_clock.speed_up()
	WaterSystem.set_state_immediately(WORKING)
	QuestState.start_level(Transform3D.IDENTITY)
	add_child_autofree(HALL.instantiate())
	# The solids can be asked for only after a step.
	await _run_for(0.1)


func after_each() -> void:
	_clock.restore()
	VoicePlayer.break_off_rumour()
	QuestState.start_level(Transform3D.IDENTITY)
	WaterSystem.set_state_immediately(WORKING)


# --- Helpers ---------------------------------------------------------------------------------


func _add_crowd() -> void:
	_director = DIRECTOR.instantiate()
	add_child_autofree(_director)


func _run_for(seconds: float, each_step: Callable = Callable()) -> void:
	for step: int in roundi(seconds / TICK_S):
		await get_tree().physics_frame
		if each_step.is_valid():
			each_step.call()


## Runs until the condition holds. False if that takes longer than the given time.
func _run_until(condition: Callable, seconds: float) -> bool:
	for step: int in roundi(seconds / TICK_S):
		if condition.call():
			return true
		await get_tree().physics_frame
	return condition.call()


## How many residents are lower than this. Somebody asleep behind a curtain counts as well.
func _count_lower_than(y: float) -> int:
	return _director.get_residents().filter(func(resident: Resident) -> bool:
			return resident.figure.global_position.y < y).size()


## The dam cracks at this moment of the cycle, with everybody where a drought wants them.
func _crack_the_dam(moment_s: float) -> void:
	WaterSystem.set_state_immediately(DROUGHT)
	_director.set_time_s(moment_s)
	await _run_for(0.2)
	QuestState.begin_stage(5)
	assert_eq(WaterSystem.get_state(), SURGE)


## The moment of the cycle when most people are below in a state of the water.
func _find_fullest_moment(state: WaterSystem.State) -> float:
	var schedule: CrowdSchedule = CrowdSchedule.new()
	var most: int = 0
	var moment_s: float = 0.0
	for part: int in 48:
		var time_s: float = BALANCE.crowd_cycle_s * part / 48.0
		var below: int = 0
		for index: int in RESIDENTS:
			below += int(schedule.place_at(index, time_s, state).tier == 0)
		if below > most:
			most = below
			moment_s = time_s
	return moment_s


## Everybody is where they live now, and does there what they do, without having walked.
func _check_everybody_is_in_place(when: String) -> void:
	for resident: Resident in _director.get_residents():
		assert_eq(resident.mood, Resident.Mood.ROUTINE, "%s: resident %d" % [when, resident.index])
		assert_true(resident.is_there, "%s: resident %d is there" % [when, resident.index])
		if not resident.is_hidden:
			assert_lt(resident.figure.global_position.distance_to(resident.place.position), AT_PLACE_M,
					"%s: resident %d" % [when, resident.index])


# --- The truth -------------------------------------------------------------------------------


## Of 48 moments of the cycle that were tried, two at which people meet at a narrow place, before the
## fish shelves and before a ladder, and the one at which the last one is up latest after a drought.
## The bell rings twice, at once or while the water comes to the height of a surge, where the tier breaks and
## over which it goes on rising. It keeps nobody below, and whoever is up looks at the water as long as it rings.
func test_everybody_is_up_before_the_tier_breaks(
		choice: Array = use_parameters([[143.0, 1.0], [333.0, 39.5], [423.0, 39.5]])) -> void:
	add_child_autofree(CHARACTERS.instantiate())
	_add_crowd()
	await _crack_the_dam(choice[0])
	assert_gte(_count_lower_than(BELOW_Y), MANY, "people are below")
	# Lambdas share only what is in an array.
	var last_s: Array[float] = [0.0, 0.0]
	var watch_step: Callable = func() -> void:
			last_s[1] += TICK_S
			if _count_lower_than(MIDDLE_TIER_Y) > 0:
				last_s[0] = last_s[1]
	await _run_for(choice[1], watch_step)
	assert_true(QuestState.choose(QuestState.TRUTH))
	assert_true(await _run_until(func() -> bool:
			watch_step.call()
			return WaterSystem.get_height() >= BALANCE.water_level_surge_m, BALANCE.water_transition_s))
	var breaks_at_s: float = last_s[1] + BALANCE.tier_breaks_after_s
	await _run_for(BALANCE.tier_breaks_after_s, watch_step)
	assert_true(WaterSystem.is_moving(), "the flood goes on over it")
	gut.p("the last one is up %.1f s after the crack, and the tier breaks at %.1f s" % [last_s[0], breaks_at_s])
	assert_eq(_count_lower_than(MIDDLE_TIER_Y), 0, "people below the middle tier when the lowest one breaks away")
	var rings_until_s: float = choice[1] + BALANCE.truth_rings * BALANCE.bell_mask_s \
			+ (BALANCE.truth_rings - 1) * BALANCE.truth_ring_pause_s
	if rings_until_s > last_s[1]:
		await _run_for(rings_until_s - 1.0 - last_s[1], watch_step)
		var looking: int = 0
		for resident: Resident in _director.get_residents():
			if resident.is_hidden or resident.behind_curtain > 0.0 or resident.walker.is_on_stairs():
				continue
			var to_water: Vector3 = CrowdRoom.way_to_water(resident.figure.global_position)
			looking += int(to_water.dot(-resident.figure.global_basis.z.normalized()) > 0.9)
		assert_gt(looking, RESIDENTS / 2, "people who look at the water at the last ring")
	await _run_for(10.0, watch_step)
	assert_lt(last_s[0], breaks_at_s, "nobody goes down again")


## Several minutes in which the water falls to the bed and rises again, while everybody works,
## eats, trades and sleeps. Without the choice many would be on the quays and the lowest tier.
func test_nobody_goes_below_the_middle_tier_any_more() -> void:
	_add_crowd()
	# In the next minutes most people would go to the quays.
	await _crack_the_dam(100.0)
	assert_true(QuestState.choose(QuestState.TRUTH))
	await _run_for(BALANCE.sluice_flood_full_s + 1.0)
	assert_false(WaterSystem.is_moving())
	var residents: Array[Resident] = _director.get_residents()
	var steps_below: Array[int] = [0]
	var lived_at: Dictionary[StringName, bool] = {}
	var arrivals: Array[Dictionary] = []
	for resident: Resident in residents:
		arrivals.append({})
	var watch_step: Callable = func() -> void:
			steps_below[0] += _count_lower_than(MIDDLE_TIER_Y)
			for resident: Resident in residents:
				if resident.is_there:
					arrivals[resident.index][resident.place.id] = true
					lived_at[resident.place.id] = true
	for state: WaterSystem.State in [SURGE, DROUGHT, WORKING]:
		WaterSystem.request_state(state)
		await _run_for(BALANCE.water_transition_s + 45.0, watch_step)
		assert_almost_eq(WaterSystem.get_height(), WaterSystem.get_goal(), 0.001)
		assert_eq(steps_below[0], 0, "steps with somebody below the middle tier, up to state %d" % state)
	var movers: int = arrivals.filter(func(places: Dictionary) -> bool: return places.size() > 1).size()
	gut.p("%d places used, %d people went from one to another" % [lived_at.size(), movers])
	assert_gt(movers, RESIDENTS / 2, "life goes on")
	# The water of the debug keys, which comes up again. Nobody is below, so nobody has to flee.
	WaterSystem.request_state(SURGE)
	await _run_for(3.0, watch_step)
	assert_eq(steps_below[0], 0)
	assert_true(residents.all(func(resident: Resident) -> bool: return resident.mood == Resident.Mood.ROUTINE))


## In the dark before the final shot the water jumps to the working level.
func test_the_final_shot_shows_people_on_the_upper_tiers_only() -> void:
	_add_crowd()
	var fullest_s: float = _find_fullest_moment(WORKING)
	await _crack_the_dam(fullest_s)
	QuestState.choose(QuestState.TRUTH)
	WaterSystem.set_state_immediately(SURGE)
	WaterSystem.set_state_immediately(WORKING)
	_director.set_time_s(fullest_s)
	assert_eq(_count_lower_than(MIDDLE_TIER_Y), 0)
	_check_everybody_is_in_place("at the working level")
	var on_middle_tier: int = _director.get_residents().filter(func(resident: Resident) -> bool:
			return not resident.is_hidden and resident.place.tier == 2).size()
	assert_gte(on_middle_tier, 10, "people who are seen on the middle tier")
	await _run_for(20.0)
	assert_eq(_count_lower_than(MIDDLE_TIER_Y), 0)


## With the debug keys the choice can come while the water is low and people are below. They leave
## at once and run, and a surge that comes meanwhile is an alarm like any other.
func test_whoever_is_still_below_leaves_at_once(rises: bool = use_parameters([false, true])) -> void:
	_add_crowd()
	await _crack_the_dam(_find_fullest_moment(WORKING))
	WaterSystem.set_state_immediately(WORKING)
	assert_gte(_count_lower_than(BELOW_Y), MANY)
	var were_below: Array[Resident] = _director.get_residents().filter(func(resident: Resident) -> bool:
			return resident.figure.global_position.y < MIDDLE_TIER_Y)
	assert_true(QuestState.choose(QuestState.TRUTH))
	await _run_for(1.0)
	for resident: Resident in were_below:
		assert_eq(resident.mood, Resident.Mood.FLEEING, "resident %d" % resident.index)
	if rises:
		WaterSystem.request_state(SURGE)
		await _run_for(1.5)
		assert_true(_director.get_residents().all(func(resident: Resident) -> bool:
				return resident.mood >= Resident.Mood.FLEEING), "the alarm is for everybody")
	assert_true(await _run_until(func() -> bool: return _count_lower_than(MIDDLE_TIER_Y) == 0, BALANCE.water_transition_s),
			"everybody is up")
	# For how many steps on end each of them moves on without moving the legs, and the most.
	var glides_for: Dictionary[Resident, int] = {}
	var longest: Array[int] = [0]
	await _run_for(BALANCE.sluice_flood_full_s if rises else 20.0, func() -> void:
			for resident: Resident in were_below:
				var glides: bool = resident.walker.speed > 1.0 and resident.figure.get_clip() == &"idle"
				glides_for[resident] = glides_for.get(resident, 0) + 1 if glides else 0
				longest[0] = maxi(longest[0], glides_for[resident]))
	assert_lte(longest[0], CrowdDirector.SILHOUETTE_EVERY, "steps on end in which somebody glides")
	assert_eq(_count_lower_than(MIDDLE_TIER_Y), 0, "and stays there")
	assert_true(_director.get_residents().all(func(resident: Resident) -> bool: return resident.mood == Resident.Mood.ROUTINE))


## After the bell only Hnat says how it has ended. As soon as she is in the hall Rescue lets nobody else notice
## her, and before that, on the walkway and at its door, everybody is too far away to tell her a rumour.
func test_nobody_tells_her_a_rumour_before_she_is_in_the_hall() -> void:
	_add_crowd()
	var player: Target = Target.new()
	player.is_player = true
	add_child_autofree(player)
	player.global_position = AT_THE_STAIRS
	await _crack_the_dam(100.0)
	assert_true(QuestState.choose(QuestState.TRUTH))
	var told: Array[StringName] = []
	var remember: Callable = func(id: StringName) -> void: told.append(id)
	VoicePlayer.line_began.connect(remember)
	await _run_for(BALANCE.water_transition_s + 2.0 * BALANCE.rumour_longest_pause_s, func() -> void:
			player.global_position = player.global_position.move_toward(AT_THE_DOOR, WALKS_M_S * TICK_S)
			player.eyes = player.global_position + Vector3.UP * 1.6)
	assert_eq(player.global_position, AT_THE_DOOR)
	assert_eq(told, [] as Array[StringName], "on the walkway and at the door")
	# Without Rescue somebody in the hall would speak to her, so the silence before it is no accident.
	player.global_position = ON_THE_GALLERY
	player.eyes = player.global_position + Vector3.UP * 1.6
	assert_true(await _run_until(func() -> bool: return not told.is_empty(), 60.0), "in the hall they do speak")
	VoicePlayer.line_began.disconnect(remember)


# --- A loaded game and a failure -------------------------------------------------------------


## The level is loaded anew at the working level, and the saved game goes on in it. After that she
## fails. Both times everybody is where they belong before the next step.
func test_everybody_is_up_at_once_in_a_loaded_game_and_after_a_failure() -> void:
	_add_crowd()
	_director.set_time_s(_find_fullest_moment(WORKING))
	assert_gte(_count_lower_than(BELOW_Y), MANY)
	_load_game(QuestState.TRUTH)
	assert_eq(QuestState.get_choice(), QuestState.TRUTH)
	assert_eq(WaterSystem.get_state(), SURGE)
	assert_eq(_count_lower_than(MIDDLE_TIER_Y), 0, "in the loaded game")
	_check_everybody_is_in_place("in the loaded game")
	await _run_for(5.0)
	assert_eq(_count_lower_than(MIDDLE_TIER_Y), 0)
	QuestState.report_failure(&"drowned")
	assert_eq(_count_lower_than(MIDDLE_TIER_Y), 0, "after the failure")
	_check_everybody_is_in_place("after the failure")


## The crowd may come into the tree after the saved game has gone on.
func test_a_crowd_that_comes_later_knows_the_choice() -> void:
	_load_game(QuestState.TRUTH)
	WaterSystem.set_state_immediately(WORKING)
	_add_crowd()
	_director.set_time_s(_find_fullest_moment(WORKING))
	assert_eq(_count_lower_than(MIDDLE_TIER_Y), 0)
	_check_everybody_is_in_place("at the beginning")


## What QuestState does with the file of a game that was saved after the choice.
func _load_game(choice: StringName) -> void:
	var save: SaveGame = SaveGame.new()
	save.stage = 5
	save.water = SURGE
	save.choice = choice
	save.facts_known = [QuestState.CHOICE_FACTS[choice]]
	QuestState._to_load = save
	QuestState.start_level(Transform3D.IDENTITY)


## She has done nothing in time, and the dam cracks once more: everybody is back below, and flees as
## before.
func test_the_alarm_comes_again_after_a_missed_choice() -> void:
	_add_crowd()
	await _crack_the_dam(_find_fullest_moment(DROUGHT))
	await _run_for(BALANCE.choice_time_s - 1.0)
	assert_lt(_count_lower_than(BELOW_Y), MANY)
	_director.set_time_s(_find_fullest_moment(DROUGHT))
	QuestState.report_failure(&"too_late")
	assert_gte(_count_lower_than(BELOW_Y), MANY, "people are below again")
	assert_true(_director.get_residents().all(func(resident: Resident) -> bool:
			return resident.mood == Resident.Mood.FLEEING))


# --- The silence -----------------------------------------------------------------------------


## A surge as any other, and then the life from before the drought: on the quays and the lowest
## tier as well. In the final shot, where the water jumps, everybody is there at once.
func test_after_the_silence_the_old_life_comes_back(jumps: bool = use_parameters([false, true])) -> void:
	_add_crowd()
	var fullest_s: float = _find_fullest_moment(WORKING)
	await _crack_the_dam(fullest_s)
	assert_true(QuestState.choose(QuestState.SILENCE))
	await _run_for(BALANCE.water_transition_s + 5.0)
	assert_eq(_count_lower_than(MIDDLE_TIER_Y), 0, "in the surge everybody is up")
	if jumps:
		WaterSystem.set_state_immediately(WORKING)
		_check_everybody_is_in_place("in the final shot")
	else:
		WaterSystem.request_state(WORKING)
		await _run_for(BALANCE.water_transition_s)
		assert_true(await _run_until(func() -> bool: return _count_lower_than(BELOW_Y) >= MANY, BALANCE.crowd_cycle_s * 0.5),
				"people go down again")
	assert_gte(_count_lower_than(BELOW_Y), MANY, "people on the quays")
	assert_gt(_count_lower_than(MIDDLE_TIER_Y), _count_lower_than(BELOW_Y), "and on the lowest tier")


## While Hnat calls her out of the water nobody notices her, so nobody tells her anything. If they noticed her the
## people on the gallery would.
func test_after_the_silence_nobody_talks_into_the_calls_of_hnat() -> void:
	_add_crowd()
	var player: Target = Target.new()
	player.is_player = true
	add_child_autofree(player)
	player.global_position = Vector3(2.7, 5.6, -60.0)
	await _crack_the_dam(100.0)
	assert_true(QuestState.choose(QuestState.SILENCE))
	await _run_for(BALANCE.water_transition_s + 5.0)
	var told: Array[StringName] = []
	var remember: Callable = func(id: StringName) -> void: told.append(id)
	VoicePlayer.line_began.connect(remember)
	var walked: Callable = func() -> void:
			player.global_position.z = minf(player.global_position.z + 1.5 * TICK_S, 10.0)
			player.eyes = player.global_position + Vector3.UP * 1.6
	player.global_position = Vector3(2.7, 5.6, -22.0)
	player.is_active = false
	await _run_for(20.0, walked)
	assert_eq(told, [] as Array[StringName], "nobody speaks to whom Hnat has found")
	player.global_position = Vector3(2.7, 5.6, -22.0)
	player.is_active = true
	assert_true(await _run_until(func() -> bool:
			walked.call()
			return not told.is_empty(), 20.0), "otherwise somebody would have")
	VoicePlayer.line_began.disconnect(remember)
	gut.p(told)
