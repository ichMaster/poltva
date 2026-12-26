extends FeelerTest
## The hearing half of criterion 2.2, and 2.4 and 2.5 for feelers: what a feeler hears, what the
## bell does, that two hits kill it, and that it keeps near its water, whatever the water does. How
## it attacks and comes out of the water is in test_feeler_attacks.gd.

const SOUNDS: Array[StringName] = [
	&"feeler_idle", &"feeler_alert", &"feeler_hiss", &"feeler_strike", &"feeler_hurt", &"feeler_die",
]
## The water goes from one state to the next in less than this many ticks.
const MOVES_TICKS: int = 4000


# Hearing


## It hears farther than people do, and crouched steps no farther than they.
func test_it_hears_every_noise_up_to_its_radius() -> void:
	add_open_water()
	var radii: Dictionary[StringName, float] = {
		&"player_step": BALANCE.step_noise_radius_m,
		&"player_crank": BALANCE.crank_noise_radius_m,
		&"player_run": BALANCE.run_noise_radius_m,
		&"player_water": BALANCE.wade_noise_radius_m,
		&"crouched_step": BALANCE.crouch_noise_radius_m,
	}
	assert_eq(radii.values(), [4.0, 8.0, 10.0, 14.0, 1.5])
	# The noise is higher than the feelers, because the distance counts in all directions.
	var way: Vector3 = Vector3(3.0, 1.0, 1.0).normalized()
	for source: StringName in radii:
		var near: Feeler = await start_feeler(Vector3.ZERO)
		var far: Feeler = await start_feeler(Vector3(0.0, 0.0, 6.0))
		var hears_m: float = radii[source] * (1.0 if source == &"crouched_step" else BALANCE.feeler_hears_share)
		var place: Vector3 = near.global_position + way * (hears_m - 0.5)
		far.global_position = place + way * (hears_m + 0.5)
		NoiseBus.emit_noise(place, radii[source], source)
		await ticks(7)
		assert_eq(near.get_state(), Enemy.State.SEARCH, "%s, half a metre inside" % source)
		assert_eq(near.get_last_known(), place)
		assert_eq(far.get_state(), Enemy.State.IDLE, "%s, half a metre outside" % source)
		near.free()
		far.free()


func test_it_goes_to_the_noise_and_no_farther_than_its_water() -> void:
	add_passage()
	WaterSystem.set_state_immediately(DROUGHT)
	add_deep_water([POOL], -1.5)
	var feeler: Feeler = await start_feeler(Vector3(0.0, 0.0, 2.0))
	NoiseBus.emit_noise(Vector3(1.4, FLOOR_M, -5.0), 10.0, &"player_run")
	assert_true(await until(func() -> bool: return feeler.global_position.z < -2.5, 5.0))
	assert_almost_eq(feeler.global_position.x, 0.7, 0.1)


func test_nobody_who_keeps_still_after_the_first_noise_is_struck() -> void:
	add_passage()
	WaterSystem.set_state_immediately(DROUGHT)
	add_deep_water([POOL], -1.5)
	var feeler: Feeler = await start_feeler(Vector3(0.0, 0.0, 2.0))
	watch_signals(feeler)
	var victim: Target = add_target(ON_LEDGE)
	watch_signals(victim)
	NoiseBus.emit_noise(ON_LEDGE, 4.0, &"player_step")
	await ticks(10)
	assert_eq(feeler.get_state(), Enemy.State.SEARCH)
	await ticks(roundi((BALANCE.enemy_search_s + 1.0) * 60.0))
	assert_eq(feeler.get_state(), Enemy.State.IDLE)
	assert_signal_not_emitted(feeler, "strike_began")
	assert_signal_not_emitted(victim, "was_hit")


func test_two_that_hear_the_same_noise_do_not_lie_in_each_other() -> void:
	add_passage()
	WaterSystem.set_state_immediately(DROUGHT)
	add_deep_water([POOL], -1.5)
	# Each has its refuge behind the other one, so they also have to pass each other.
	var first: Feeler = await start_feeler(Vector3(0.0, 0.0, -2.5), Vector3(0.0, 0.0, 2.5))
	var second: Feeler = await start_feeler(Vector3(0.0, 0.0, 2.5), Vector3(0.0, 0.0, -2.5))
	await make_attack(first, ON_LEDGE)
	var nearest: float = INF
	for tick: int in 600:
		if tick % 60 == 0:
			NoiseBus.emit_noise(ON_LEDGE, 10.0, &"player_run")
		await ticks(1)
		nearest = minf(nearest, plan_distance(first, second.global_position))
	assert_between(nearest, BALANCE.feeler_apart_m - 0.05, BALANCE.feeler_apart_m + 0.3)
	QuestState.ring_bell()
	await ticks(240)
	assert_almost_eq(first.global_position.z, 2.5, 0.05)
	assert_almost_eq(second.global_position.z, -2.5, 0.05)


## They have no route, so each goes back to where it began, past the other one.
func test_two_that_do_not_hunt_pass_each_other() -> void:
	add_passage()
	WaterSystem.set_state_immediately(DROUGHT)
	add_deep_water([POOL], -1.5)
	var first: Feeler = await start_feeler(Vector3(0.0, 0.0, -2.0))
	var second: Feeler = await start_feeler(Vector3(0.0, 0.0, 2.0))
	first.global_position.z = 1.0
	second.global_position.z = -1.0
	await ticks(480)
	assert_almost_eq(first.global_position.z, -2.0, 0.05)
	assert_almost_eq(second.global_position.z, 2.0, 0.05)


## Criterion 2.4 on the feeler itself. She steps beside the pool until it attacks, and then
## keeps still where it cannot reach her.
func test_the_states_and_their_times() -> void:
	add_passage()
	WaterSystem.set_state_immediately(DROUGHT)
	add_deep_water([POOL], -1.5)
	var feeler: Feeler = await start_feeler(Vector3(0.0, 0.0, 2.0))
	var states: Array[Enemy.State] = []
	feeler.state_changed.connect(func(state: Enemy.State) -> void: states.append(state))
	var victim: Target = add_target(Vector3(1.45, FLOOR_M, -6.5))
	await make_attack(feeler, victim.global_position)
	assert_almost_eq(await time_in(feeler, Enemy.State.ATTACK), 5.0, 0.2, "after the last noise")
	assert_almost_eq(await time_in(feeler, Enemy.State.SEARCH), 12.0, 0.2)
	(feeler.get_node("Target") as Target).hit(ON_LEDGE)
	await ticks(1)
	assert_eq(states, [
		Enemy.State.SEARCH, Enemy.State.ATTACK, Enemy.State.SEARCH, Enemy.State.IDLE,
		Enemy.State.RETREAT] as Array[Enemy.State])


# The bell


func test_the_bell_takes_the_trail_and_sends_it_away() -> void:
	add_passage()
	WaterSystem.set_state_immediately(DROUGHT)
	add_deep_water([POOL], -1.5)
	var feeler: Feeler = await start_feeler(Vector3(0.0, 0.0, -2.0), Vector3(0.0, 0.0, 2.4))
	add_target(Vector3(1.45, FLOOR_M, -2.0))
	await make_attack(feeler, Vector3(1.45, FLOOR_M, -2.0))
	# This one is still waiting for the next sense tick.
	NoiseBus.emit_noise(Vector3(1.45, FLOOR_M, -2.0), 10.0, &"player_run")
	QuestState.ring_bell()
	assert_eq(feeler.get_state(), Enemy.State.RETREAT)
	assert_eq(feeler.get_last_known(), Enemy.NOWHERE)
	assert_eq(feeler.get_strike(), Enemy.Strike.NONE)
	var count: int = 0
	for tick: int in 600:
		if not NoiseBus.is_masked():
			break
		NoiseBus.emit_noise(Vector3(1.45, FLOOR_M, 0.0), 14.0, &"player_water")
		if feeler.get_state() == Enemy.State.RETREAT:
			count += 1
		await ticks(1)
	assert_almost_eq(count * TICK_S, BALANCE.bell_mask_s, 3.0 * TICK_S)
	assert_almost_eq(feeler.global_position.z, 2.4, 0.1)
	await ticks(2)
	assert_eq(feeler.get_state(), Enemy.State.IDLE)
	NoiseBus.emit_noise(Vector3(1.45, FLOOR_M, 0.0), 4.0, &"player_step")
	await ticks(7)
	assert_eq(feeler.get_state(), Enemy.State.SEARCH)


# The blow


func test_the_blow_reaches_over_the_ledge() -> void:
	add_passage()
	WaterSystem.set_state_immediately(DROUGHT)
	add_deep_water([POOL], -1.5)
	var feeler: Feeler = await start_feeler(Vector3(0.0, 0.0, 2.0))
	var victim: Target = add_target(ON_LEDGE)
	watch_signals(victim)
	await make_attack(feeler, ON_LEDGE)
	assert_true(await until(func() -> bool: return get_signal_emit_count(victim, "was_hit") > 0, 4.0))


func test_the_blow_does_not_reach_over_a_wall() -> void:
	add_passage()
	add_block(Vector3(1.05, FLOOR_M + 1.0, 0.0), Vector3(0.1, 1.0, 7.0))
	WaterSystem.set_state_immediately(DROUGHT)
	add_deep_water([POOL], -1.5)
	var feeler: Feeler = await start_feeler(Vector3(0.0, 0.0, 1.0))
	watch_signals(feeler)
	add_target(ON_LEDGE)
	await make_attack(feeler, ON_LEDGE)
	await ticks(180)
	assert_lt(plan_distance(feeler, ON_LEDGE), BALANCE.feeler_reach_m)
	assert_signal_not_emitted(feeler, "strike_began")


func test_the_blow_does_not_reach_whoever_stands_high() -> void:
	add_passage()
	WaterSystem.set_state_immediately(DROUGHT)
	add_deep_water([POOL], -1.5)
	var feeler: Feeler = await start_feeler(Vector3(0.0, 0.0, 0.0))
	watch_signals(feeler)
	var victim: Target = add_target(Vector3(1.2, -1.5 + BALANCE.feeler_reach_up_m + 0.1, 0.0))
	await make_attack(feeler, ON_LEDGE)
	await ticks(60)
	assert_signal_not_emitted(feeler, "strike_began")
	victim.position.y -= 0.2
	NoiseBus.emit_noise(ON_LEDGE, 10.0, &"player_run")
	await ticks(10)
	assert_signal_emitted(feeler, "strike_began")


## Once it attacks, running along its water costs a hit.
func test_the_blow_meets_whoever_runs_past() -> void:
	add_passage()
	WaterSystem.set_state_immediately(DROUGHT)
	add_deep_water([POOL], -1.5)
	var feeler: Feeler = await start_feeler(Vector3(0.0, 0.0, 0.0))
	watch_signals(feeler)
	await make_attack(feeler, ON_LEDGE)
	var runner: Target = add_target(ON_LEDGE + Vector3(-0.5, 0.0, 7.0))
	watch_signals(runner)
	runner.velocity = Vector3(0.0, 0.0, -BALANCE.run_speed_m_s)
	for tick: int in ceili((runner.position.z + 4.0) / (BALANCE.run_speed_m_s * TICK_S)):
		runner.position += runner.velocity * TICK_S
		await ticks(1)
	assert_signal_emitted_with_parameters(feeler, "strike_fell", [true])
	assert_signal_emit_count(runner, "was_hit", 1)


func test_a_step_back_in_time_saves_from_the_blow() -> void:
	add_passage()
	WaterSystem.set_state_immediately(DROUGHT)
	add_deep_water([POOL], -1.5)
	var feeler: Feeler = await start_feeler(Vector3(0.0, 0.0, 2.6))
	watch_signals(feeler)
	# At the end of the pool, where the dry floor begins.
	var victim: Target = add_target(Vector3(0.0, FLOOR_M, 3.7))
	watch_signals(victim)
	await make_attack(feeler, victim.position)
	assert_true(await until(func() -> bool: return feeler.get_strike() == Enemy.Strike.WINDUP, 3.0))
	for tick: int in 180:
		if feeler.get_strike() not in [Enemy.Strike.WINDUP, Enemy.Strike.LEAP]:
			break
		victim.position.z += BALANCE.walk_speed_m_s * TICK_S
		await ticks(1)
	assert_signal_emitted_with_parameters(feeler, "strike_fell", [false])
	assert_signal_not_emitted(victim, "was_hit")


# Hits


func test_the_first_hit_drives_it_away_and_the_second_kills_it() -> void:
	add_passage()
	WaterSystem.set_state_immediately(DROUGHT)
	add_deep_water([POOL], -1.5)
	var feeler: Feeler = await start_feeler(Vector3(0.0, 0.0, -2.0), Vector3(0.0, 0.0, 2.4))
	var target: Target = feeler.get_node("Target")
	assert_eq(BALANCE.feeler_hits_to_die, 2)
	target.hit(ON_LEDGE)
	assert_false(feeler.is_dead())
	assert_eq(feeler.get_state(), Enemy.State.RETREAT)
	assert_true(await until(func() -> bool: return feeler.global_position.z > 2.3, 3.0))
	assert_true(await until(func() -> bool: return feeler.get_state() == Enemy.State.IDLE, 6.0))
	target.hit(ON_LEDGE)
	assert_true(feeler.is_dead())
	assert_false(target.is_active)


func test_the_dead_one_drifts_and_then_lies_on_the_ground() -> void:
	add_passage()
	WaterSystem.set_state_immediately(DROUGHT)
	var feeler: Feeler = await start_feeler(Vector3(0.0, 0.0, 0.0))
	kill(feeler)
	await ticks(300)
	assert_almost_eq(feeler.global_position.y, -1.5 - Feeler.HANGS_M, 0.01)
	NoiseBus.emit_noise(ON_LEDGE, 14.0, &"player_water")
	QuestState.ring_bell()
	QuestState.checkpoint_restored.emit(1, Transform3D.IDENTITY)
	await ticks(roundi((Feeler.DRIFTS_S + 10.0) * 60.0))
	assert_almost_eq(feeler.global_position.y, POOL_BOTTOM_M + Feeler.HANGS_M, 0.02)
	assert_true(feeler.is_dead())
	assert_eq(plan_distance(feeler, Vector3.ZERO), 0.0)


func test_after_a_failure_it_begins_anew_even_while_the_bell_rings() -> void:
	add_passage()
	WaterSystem.set_state_immediately(DROUGHT)
	add_deep_water([POOL], -1.5)
	var feeler: Feeler = await start_feeler(Vector3(0.0, 0.0, -2.0), Vector3(0.0, 0.0, 2.4))
	QuestState.ring_bell()
	await ticks(180)
	assert_gt(feeler.global_position.z, 2.0)
	QuestState.checkpoint_restored.emit(1, Transform3D.IDENTITY)
	assert_eq(feeler.get_state(), Enemy.State.IDLE)
	assert_almost_eq(feeler.global_position, Vector3(0.0, -1.7, -2.0), Vector3.ONE * 0.01)


# The water


func test_it_follows_the_water_up_and_down() -> void:
	add_open_water()
	var feeler: Feeler = await start_feeler(Vector3.ZERO)
	for state: WaterSystem.State in [SURGE, WORKING, DROUGHT] as Array[WaterSystem.State]:
		WaterSystem.request_state(state)
		for part: int in 200:
			if not WaterSystem.is_moving():
				break
			await ticks(20)
			assert_almost_eq(feeler.global_position.y, WaterSystem.get_height() - Feeler.HANGS_M, 0.01)


## The mesh covers everything all the time, so only its own sense of depth keeps it in the water, and
## only its limits bring it back when it has come out.
func test_in_five_minutes_it_comes_out_only_in_a_drought_and_not_far() -> void:
	add_passage()
	WaterSystem.set_state_immediately(DROUGHT)
	add_deep_water([Rect2(-0.8, -11.7, 2.5, 23.4)], 0.0)
	add_floor([Rect2(-0.8, -11.7, 2.5, 23.4)], FLOOR_M)
	var feeler: Feeler = await start_feeler(Vector3(0.0, 0.0, 0.0))
	for place: Vector3 in [Vector3(0.0, 0.0, -9.0), Vector3(0.0, 0.0, 9.0), Vector3(1.4, 0.0, 2.0)] as Array[Vector3]:
		feeler.route.append(add_marker(place))
	var player: Target = add_target(ON_LEDGE)
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 5
	feeler._random.seed = 5
	# The first minute is a drought, and later comes another one.
	var states: Array[WaterSystem.State] = [DROUGHT, WORKING, SURGE]
	var shallowest: float = INF
	var highest: float = -INF
	var farthest_step: float = 0.0
	var seen: Dictionary[Enemy.State, bool] = {}
	var way: float = 0.0
	var ashore_s: float = 0.0
	var longest_ashore_s: float = 0.0
	var in_water_s: float = 0.0
	var farthest_ashore_m: float = 0.0
	var is_out_of_season: bool = false
	var before: Vector3 = feeler.global_position
	for tick: int in 5 * 60 * 60:
		if tick % 3600 == 600:
			WaterSystem.request_state(states[(tick / 3600) % 3])
		if tick % 80 == 0:
			player.position = Vector3(random.randf_range(-0.8, 1.7), FLOOR_M, random.randf_range(-11.5, 11.5))
		if tick % 80 < 30 and tick % 900 > 400 and tick % 10 == 0:
			NoiseBus.emit_noise(player.position, random.randf_range(4.0, 14.0), &"player_run")
		if tick % 3500 == 3000:
			QuestState.ring_bell()
		await get_tree().physics_frame
		var water: float = WaterSystem.get_height()
		in_water_s += TICK_S
		if feeler.is_ashore():
			in_water_s = 0.0
			ashore_s += TICK_S
			longest_ashore_s = maxf(longest_ashore_s, ashore_s)
			farthest_ashore_m = maxf(farthest_ashore_m, absf(feeler.global_position.z) - 3.5)
			is_out_of_season = is_out_of_season or WaterSystem.level_of(WaterSystem.get_state()) > WaterSystem.level_of(DROUGHT) + 0.1 and water > FLOOR_M + 1.0
		elif feeler.get_strike() != Enemy.Strike.LEAP:
			ashore_s = 0.0
			shallowest = minf(shallowest, water - ground_below(feeler))
			# From the edge of the pool it slips in, which takes a moment.
			if in_water_s > 0.2:
				highest = maxf(highest, feeler.global_position.y - water)
		var step: float = plan_distance(feeler, before)
		farthest_step = maxf(farthest_step, step)
		way += step
		before = feeler.global_position
		seen[feeler.get_state()] = true
	gut.p("%.0f m, out of the water for %.1f s and %.1f m at most" % [way, longest_ashore_s, farthest_ashore_m])
	assert_gt(shallowest, BALANCE.feeler_depth_m - 0.02, "The least depth of water in which it swam")
	assert_lt(highest, -0.05, "Its middle against the surface")
	assert_lte(farthest_step, BALANCE.feeler_burst_m_s * TICK_S + 0.001, "It moves and is not put anywhere")
	assert_eq(seen.size(), 4, "It was idle, searched, attacked and fled")
	assert_gt(way, 100.0)
	assert_gt(longest_ashore_s, 1.0, "It comes out")
	assert_false(is_out_of_season, "but only in a drought")
	assert_lt(longest_ashore_s, BALANCE.feeler_crawl_s + BALANCE.feeler_crawl_m / BALANCE.feeler_crawl_m_s + 3.0, "It goes back in time")
	assert_lt(farthest_ashore_m, BALANCE.feeler_crawl_m + BALANCE.feeler_leap_m + 0.1, "It does not go far")


## From the far end of a basin of 25 m it is in its pool before the rest falls dry, and no noise
## calls it back.
func test_it_comes_home_in_time_when_the_water_falls() -> void:
	add_block(Vector3(0.0, FLOOR_M, 14.0), Vector3(4.0, 0.5, 21.0))
	add_block(Vector3(0.0, POOL_BOTTOM_M, 0.0), Vector3(4.0, 0.5, 7.0))
	add_deep_water([Rect2(-1.7, -3.2, 3.4, 27.4)], 0.0)
	var feeler: Feeler = await start_feeler(Vector3(0.0, 0.0, 24.0), Vector3(0.0, 0.0, 0.0))
	WaterSystem.request_state(DROUGHT)
	var home_after_s: float = INF
	var passed_s: float = 0.0
	var shallowest: float = INF
	for tick: int in MOVES_TICKS:
		if not WaterSystem.is_moving():
			break
		NoiseBus.emit_noise(Vector3(0.0, FLOOR_M, 8.0), 14.0, &"player_water")
		await ticks(1)
		passed_s += TICK_S
		shallowest = minf(shallowest, WaterSystem.get_height() - ground_below(feeler))
		if home_after_s == INF and feeler.global_position.z < 3.5:
			home_after_s = passed_s
	assert_lt(home_after_s, 24.0 / BALANCE.feeler_chase_m_s + 1.0)
	assert_gt(shallowest, BALANCE.feeler_depth_m)
	assert_between(feeler.global_position.z, -3.5, 3.5)
	assert_almost_eq(WaterSystem.get_height() - ground_below(feeler), 1.1, 0.01)


func test_water_that_is_gone_at_once_does_not_leave_it_dry() -> void:
	add_passage()
	add_deep_water([Rect2(-0.8, -11.7, 2.5, 23.4)], 0.0)
	var feeler: Feeler = await start_feeler(Vector3(0.0, 0.0, 9.0), Vector3(0.0, 0.0, 1.0))
	assert_almost_eq(feeler.global_position.z, 9.0, 0.01)
	WaterSystem.set_state_immediately(DROUGHT)
	assert_almost_eq(feeler.global_position, Vector3(0.0, -1.7, 1.0), Vector3.ONE * 0.01)


## Before the first tick of a level rays find no ground, and the water may be set already.
func test_it_stays_where_it_was_placed_when_the_level_begins() -> void:
	add_passage()
	var feeler: Feeler = FEELER.instantiate()
	feeler.position = Vector3(0.0, 0.0, 9.0)
	feeler.refuge = add_marker(Vector3.ZERO)
	add_child_autofree(feeler)
	WaterSystem.set_state_immediately(SURGE)
	WaterSystem.set_state_immediately(WORKING)
	await ticks(30)
	assert_almost_eq(feeler.global_position, Vector3(0.0, -Feeler.HANGS_M, 9.0), Vector3.ONE * 0.01)


func test_in_a_flooded_passage_it_stays_below_the_ceiling() -> void:
	add_passage()
	add_ceiling(-12.0, 12.0)
	var feeler: Feeler = await start_feeler(Vector3(0.0, 0.0, 0.0))
	WaterSystem.request_state(SURGE)
	var highest: float = -INF
	for tick: int in MOVES_TICKS:
		if not WaterSystem.is_moving():
			break
		await ticks(1)
		highest = maxf(highest, feeler.global_position.y)
	assert_almost_eq(highest, CEILING_M - Feeler.CLEARANCE_M, 0.01)
	WaterSystem.set_state_immediately(WORKING)
	assert_almost_eq(feeler.global_position.y, -Feeler.HANGS_M, 0.01)
	WaterSystem.set_state_immediately(SURGE)
	assert_almost_eq(feeler.global_position.y, CEILING_M - Feeler.CLEARANCE_M, 0.01)


## From a hall into a flooded passage: the wall over the opening ends below the surface.
func test_it_dives_into_a_flooded_passage_and_comes_up_behind_it() -> void:
	add_passage()
	add_ceiling(-3.0, 3.0)
	# The rest of the wall over the opening, up to high above the water.
	add_block(Vector3(0.0, 6.0, 2.8), Vector3(6.0, 4.4, 0.4))
	add_block(Vector3(0.0, 6.0, -2.8), Vector3(6.0, 4.4, 0.4))
	add_deep_water([Rect2(-0.7, -11.7, 1.4, 23.4)], 2.5)
	WaterSystem.set_state_immediately(SURGE)
	var feeler: Feeler = await start_feeler(Vector3(0.0, 0.0, 7.0), Vector3(0.0, 0.0, -7.0))
	assert_almost_eq(feeler.global_position.y, 2.5 - Feeler.HANGS_M, 0.01)
	QuestState.ring_bell()
	var count: int = 0
	while feeler.global_position.z > -6.9 and count < 600:
		await ticks(1)
		count += 1
		if absf(feeler.global_position.z) < 3.0:
			assert_lt(feeler.global_position.y, CEILING_M)
	assert_lt(count * TICK_S, 14.0 / BALANCE.feeler_chase_m_s + 0.3, "Nothing has stopped it")
	await ticks(60)
	assert_almost_eq(feeler.global_position.y, 2.5 - Feeler.HANGS_M, 0.01)


# What is seen and heard


## The body moves in frames, and a fast or a busy test has few of them. Here it gets one after
## every tick.
func test_the_whiskers_rise_before_the_blow() -> void:
	add_passage()
	WaterSystem.set_state_immediately(DROUGHT)
	add_deep_water([POOL], -1.5)
	var feeler: Feeler = await start_feeler(Vector3(0.0, 0.0, 0.0))
	var body: FeelerBody = feeler.get_node("Body")
	body.set_process(false)
	var give_frame: Callable = func() -> void: body._process(TICK_S)
	get_tree().physics_frame.connect(give_frame)
	await ticks(20)
	assert_lt(body.get_whiskers_height(), 0.4, "Idle")
	add_target(ON_LEDGE)
	await make_attack(feeler, ON_LEDGE)
	assert_true(await until(func() -> bool: return feeler.get_strike() == Enemy.Strike.WINDUP, 2.0))
	await ticks(roundi(BALANCE.enemy_windup_s * 60.0 * 0.4))
	assert_gt(body.get_whiskers_height(), 1.2, "Long before the blow falls")
	assert_true(await until(func() -> bool: return feeler.get_strike() == Enemy.Strike.RECOVER, 1.0))
	await ticks(20)
	assert_lt(body.get_whiskers_height(), 1.0, "The blow")
	get_tree().physics_frame.disconnect(give_frame)


func test_it_says_what_happens_to_it() -> void:
	var streams: Dictionary[StringName, AudioStream] = Sounds._streams.duplicate()
	for sound: StringName in SOUNDS:
		var stream: AudioStreamWAV = AudioStreamWAV.new()
		stream.data = PackedByteArray([0, 0, 0, 0])
		Sounds._streams[sound] = stream
	add_passage()
	WaterSystem.set_state_immediately(DROUGHT)
	add_deep_water([POOL], -1.5)
	var feeler: Feeler = await start_feeler(Vector3(0.0, 0.0, 0.0))
	var voice: AudioStreamPlayer3D = feeler.get_node("Voice")
	var idle: AudioStreamPlayer3D = feeler.get_node("IdleSound")
	assert_same(idle.stream, Sounds.of(&"feeler_idle"))
	assert_null(voice.stream)
	NoiseBus.emit_noise(ON_LEDGE, 4.0, &"player_step")
	await ticks(7)
	assert_same(voice.stream, Sounds.of(&"feeler_alert"))
	add_target(ON_LEDGE)
	await make_attack(feeler, ON_LEDGE)
	await until(func() -> bool: return feeler.get_strike() == Enemy.Strike.WINDUP, 2.0)
	assert_same(voice.stream, Sounds.of(&"feeler_hiss"), "it can be heard before it leaps")
	await until(func() -> bool: return feeler.get_strike() == Enemy.Strike.LEAP, 1.0)
	assert_same(voice.stream, Sounds.of(&"feeler_strike"))
	(feeler.get_node("Target") as Target).hit(ON_LEDGE)
	assert_same(voice.stream, Sounds.of(&"feeler_hurt"))
	(feeler.get_node("Target") as Target).hit(ON_LEDGE)
	assert_same(voice.stream, Sounds.of(&"feeler_die"))
	for player: AudioStreamPlayer3D in [voice, idle] as Array[AudioStreamPlayer3D]:
		assert_eq(player.bus, &"World")
		assert_eq(player.max_distance, 15.0)
	Sounds._streams = streams
