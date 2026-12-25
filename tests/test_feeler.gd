extends PlayerTest
## The hearing half of criterion 2.2, and 2.4 and 2.5 for feelers: what a feeler hears, what the
## bell does, that two hits kill it, and that it never leaves the water, whatever the water does.
##
## The place is a passage like zone 5: a floor at -1.45, and in it a pool that is 1.1 m deep in the
## drought, with a dry ledge beside it. In plan the pool is x -1 to 1 and z -3.5 to 3.5.

const FEELER: PackedScene = preload("res://actors/feeler.tscn")
const DROUGHT: WaterSystem.State = WaterSystem.State.DROUGHT
const WORKING: WaterSystem.State = WaterSystem.State.WORKING
const SURGE: WaterSystem.State = WaterSystem.State.SURGE

const FLOOR_M: float = -1.45
const POOL_BOTTOM_M: float = -2.6
const CEILING_M: float = 1.6
## The feet of somebody in the middle of the ledge.
const ON_LEDGE: Vector3 = Vector3(1.45, FLOOR_M, 0.0)
const SOUNDS: Array[StringName] = [
	&"feeler_idle", &"feeler_alert", &"feeler_strike", &"feeler_hurt", &"feeler_die",
]


func before_all() -> void:
	super()
	NavigationServer3D.map_set_use_async_iterations(get_tree().root.world_3d.navigation_map, false)


func before_each() -> void:
	await until(func() -> bool: return not NoiseBus.is_masked(), 10.0)
	await ticks(2)


# Hearing


func test_it_hears_every_noise_up_to_its_radius() -> void:
	add_open_water()
	var radii: Dictionary[StringName, float] = {
		&"player_step": BALANCE.step_noise_radius_m,
		&"player_crank": BALANCE.crank_noise_radius_m,
		&"player_run": BALANCE.run_noise_radius_m,
		&"player_water": BALANCE.wade_noise_radius_m,
	}
	assert_eq(radii.values(), [4.0, 8.0, 10.0, 14.0])
	# The noise is higher than the feelers, because the distance counts in all directions.
	var way: Vector3 = Vector3(3.0, 1.0, 1.0).normalized()
	for source: StringName in radii:
		var near: Feeler = await start_feeler(Vector3.ZERO)
		var far: Feeler = await start_feeler(Vector3(0.0, 0.0, 6.0))
		var place: Vector3 = near.global_position + way * (radii[source] - 0.5)
		far.global_position = place + way * (radii[source] + 0.5)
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
	add_deep_water([Rect2(-0.7, -2.6, 1.4, 5.2)], -1.5)
	var feeler: Feeler = await start_feeler(Vector3(0.0, 0.0, 2.0))
	NoiseBus.emit_noise(Vector3(1.4, FLOOR_M, -5.0), 10.0, &"player_run")
	assert_true(await until(func() -> bool: return feeler.global_position.z < -2.5, 5.0))
	assert_almost_eq(feeler.global_position.x, 0.7, 0.1)


func test_nobody_who_keeps_still_after_the_first_noise_is_struck() -> void:
	add_passage()
	WaterSystem.set_state_immediately(DROUGHT)
	add_deep_water([Rect2(-0.7, -2.6, 1.4, 5.2)], -1.5)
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
	add_deep_water([Rect2(-0.7, -2.6, 1.4, 5.2)], -1.5)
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
	add_deep_water([Rect2(-0.7, -2.6, 1.4, 5.2)], -1.5)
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
	add_deep_water([Rect2(-0.7, -2.6, 1.4, 5.2)], -1.5)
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
	add_deep_water([Rect2(-0.7, -2.6, 1.4, 5.2)], -1.5)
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
	while NoiseBus.is_masked():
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
	add_deep_water([Rect2(-0.7, -2.6, 1.4, 5.2)], -1.5)
	var feeler: Feeler = await start_feeler(Vector3(0.0, 0.0, 2.0))
	var victim: Target = add_target(ON_LEDGE)
	watch_signals(victim)
	await make_attack(feeler, ON_LEDGE)
	assert_true(await until(func() -> bool: return get_signal_emit_count(victim, "was_hit") > 0, 4.0))


func test_the_blow_does_not_reach_over_a_wall() -> void:
	add_passage()
	add_block(Vector3(1.05, FLOOR_M + 1.0, 0.0), Vector3(0.1, 1.0, 7.0))
	WaterSystem.set_state_immediately(DROUGHT)
	add_deep_water([Rect2(-0.7, -2.6, 1.4, 5.2)], -1.5)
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
	add_deep_water([Rect2(-0.7, -2.6, 1.4, 5.2)], -1.5)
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
	add_deep_water([Rect2(-0.7, -2.6, 1.4, 5.2)], -1.5)
	var feeler: Feeler = await start_feeler(Vector3(0.0, 0.0, 0.0))
	watch_signals(feeler)
	await make_attack(feeler, ON_LEDGE)
	var runner: Target = add_target(ON_LEDGE + Vector3(-0.5, 0.0, 7.0))
	watch_signals(runner)
	runner.velocity = Vector3(0.0, 0.0, -BALANCE.run_speed_m_s)
	while runner.position.z > -4.0:
		runner.position += runner.velocity * TICK_S
		await ticks(1)
	assert_signal_emitted_with_parameters(feeler, "strike_fell", [true])
	assert_signal_emit_count(runner, "was_hit", 1)


func test_a_step_back_in_time_saves_from_the_blow() -> void:
	add_passage()
	WaterSystem.set_state_immediately(DROUGHT)
	add_deep_water([Rect2(-0.7, -2.6, 1.4, 5.2)], -1.5)
	var feeler: Feeler = await start_feeler(Vector3(0.0, 0.0, 2.6))
	watch_signals(feeler)
	# At the end of the pool, where the dry floor begins.
	var victim: Target = add_target(Vector3(0.0, FLOOR_M, 3.7))
	watch_signals(victim)
	await make_attack(feeler, victim.position)
	assert_true(await until(func() -> bool: return feeler.get_strike() == Enemy.Strike.WINDUP, 3.0))
	while feeler.get_strike() == Enemy.Strike.WINDUP:
		victim.position.z += BALANCE.walk_speed_m_s * TICK_S
		await ticks(1)
	assert_signal_emitted_with_parameters(feeler, "strike_fell", [false])
	assert_signal_not_emitted(victim, "was_hit")


# Hits


func test_the_first_hit_drives_it_away_and_the_second_kills_it() -> void:
	add_passage()
	WaterSystem.set_state_immediately(DROUGHT)
	add_deep_water([Rect2(-0.7, -2.6, 1.4, 5.2)], -1.5)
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
	add_deep_water([Rect2(-0.7, -2.6, 1.4, 5.2)], -1.5)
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
		while WaterSystem.is_moving():
			await ticks(20)
			assert_almost_eq(feeler.global_position.y, WaterSystem.get_height() - Feeler.HANGS_M, 0.01)


## The mesh covers everything all the time, so only its own sense of depth keeps it in the water.
func test_it_never_leaves_the_water_in_five_minutes() -> void:
	add_passage()
	var mesh: NavigationRegion3D = add_deep_water([Rect2(-0.8, -11.7, 2.5, 23.4)], 0.0)
	var feeler: Feeler = await start_feeler(Vector3(0.0, 0.0, 0.0))
	for place: Vector3 in [Vector3(0.0, 0.0, -9.0), Vector3(0.0, 0.0, 9.0), Vector3(1.4, 0.0, 2.0)] as Array[Vector3]:
		feeler.route.append(add_marker(place))
	var player: Target = add_target(ON_LEDGE)
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 5
	var states: Array[WaterSystem.State] = [DROUGHT, WORKING, SURGE]
	var shallowest: float = INF
	var highest: float = -INF
	var farthest_step: float = 0.0
	var seen: Dictionary[Enemy.State, bool] = {}
	var way: float = 0.0
	var dry_way: float = 0.0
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
		shallowest = minf(shallowest, water - ground_below(feeler))
		highest = maxf(highest, feeler.global_position.y - water)
		var step: float = plan_distance(feeler, before)
		farthest_step = maxf(farthest_step, step)
		way += step
		if WaterSystem.get_state() == DROUGHT and not WaterSystem.is_moving():
			dry_way += step
		before = feeler.global_position
		seen[feeler.get_state()] = true
	assert_not_null(mesh)
	assert_gt(shallowest, BALANCE.feeler_depth_m - 0.02, "The least depth of water it was in")
	assert_lt(highest, -0.1, "Its middle against the surface")
	assert_lt(farthest_step, BALANCE.feeler_chase_m_s * TICK_S + 0.001, "It swims and is not put anywhere")
	assert_eq(seen.size(), 4, "It was idle, searched, attacked and fled")
	assert_gt(way, 100.0)
	assert_gt(dry_way, 5.0, "It moves in its pool too")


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
	while WaterSystem.is_moving():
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
	while WaterSystem.is_moving():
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
	add_deep_water([Rect2(-0.7, -2.6, 1.4, 5.2)], -1.5)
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
	add_deep_water([Rect2(-0.7, -2.6, 1.4, 5.2)], -1.5)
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
	assert_same(voice.stream, Sounds.of(&"feeler_strike"))
	(feeler.get_node("Target") as Target).hit(ON_LEDGE)
	assert_same(voice.stream, Sounds.of(&"feeler_hurt"))
	(feeler.get_node("Target") as Target).hit(ON_LEDGE)
	assert_same(voice.stream, Sounds.of(&"feeler_die"))
	for player: AudioStreamPlayer3D in [voice, idle] as Array[AudioStreamPlayer3D]:
		assert_eq(player.bus, &"World")
		assert_eq(player.max_distance, 15.0)
	Sounds._streams = streams


# Helpers


## A floor with the pool in it, 24 m long, with a wall on both sides.
func add_passage() -> void:
	add_block(Vector3(0.0, POOL_BOTTOM_M, 0.0), Vector3(2.0, 0.3, 7.0))
	add_block(Vector3(1.5, FLOOR_M, 0.0), Vector3(1.0, 1.45, 7.0))
	add_block(Vector3(0.5, FLOOR_M, 7.75), Vector3(3.0, 1.45, 8.5))
	add_block(Vector3(0.5, FLOOR_M, -7.75), Vector3(3.0, 1.45, 8.5))
	add_block(Vector3(-1.15, 3.0, 0.0), Vector3(0.3, 6.0, 24.0))
	add_block(Vector3(2.15, 3.0, 0.0), Vector3(0.3, 6.0, 24.0))


func add_ceiling(from_z: float, to_z: float) -> void:
	add_block(
		Vector3(0.5, CEILING_M + 0.3, (from_z + to_z) * 0.5), Vector3(3.6, 0.3, to_z - from_z)
	)


## Deep everywhere, for 40 m around.
func add_open_water() -> void:
	add_block(Vector3(0.0, -6.0, 0.0), Vector3(80.0, 0.5, 80.0))
	add_deep_water([Rect2(-38.0, -38.0, 76.0, 76.0)], 0.0)


## A mesh as LevelNavigation has it for the feelers. The rectangles are x and z.
func add_deep_water(parts: Array[Rect2], height: float) -> NavigationRegion3D:
	var mesh: NavigationMesh = NavigationMesh.new()
	var vertices: PackedVector3Array = []
	for part: Rect2 in parts:
		for corner: Vector2 in [
			part.position, Vector2(part.end.x, part.position.y), part.end, Vector2(part.position.x, part.end.y),
		] as Array[Vector2]:
			vertices.append(Vector3(corner.x, height, corner.y))
	mesh.vertices = vertices
	for index: int in parts.size():
		mesh.add_polygon(PackedInt32Array([index * 4, index * 4 + 1, index * 4 + 2, index * 4 + 3]))
	var region: NavigationRegion3D = NavigationRegion3D.new()
	region.navigation_mesh = mesh
	region.navigation_layers = LevelNavigation.DEEP
	NavigationServer3D.region_set_use_async_iterations(region.get_rid(), false)
	add_child_autofree(region)
	return region


## In plan. Its height it finds itself.
func start_feeler(place: Vector3, refuge: Vector3 = Enemy.NOWHERE) -> Feeler:
	await ticks(2)
	var feeler: Feeler = FEELER.instantiate()
	feeler.position = Vector3(place.x, WaterSystem.get_height(), place.z)
	if refuge != Enemy.NOWHERE:
		feeler.refuge = add_marker(Vector3(refuge.x, WaterSystem.get_height(), refuge.z))
	add_child_autofree(feeler)
	await ticks(3)
	return feeler


func add_marker(place: Vector3) -> Marker3D:
	var marker: Marker3D = Marker3D.new()
	marker.position = place
	add_child_autofree(marker)
	return marker


func add_target(feet_at: Vector3) -> Target:
	var target: Target = Target.new()
	target.is_player = true
	target.position = feet_at
	add_child_autofree(target)
	return target


## Steps at this place until the feeler is sure.
func make_attack(feeler: Feeler, place: Vector3) -> void:
	for index: int in 100:
		if feeler.get_state() == Enemy.State.ATTACK:
			return
		NoiseBus.emit_noise(place, 14.0, &"player_run")
		await ticks(1)
	fail_test("It does not attack")


## How long it stays in this state, in seconds, half a minute at most.
func time_in(feeler: Feeler, state: Enemy.State) -> float:
	for tick: int in 1800:
		if feeler.get_state() != state:
			return tick * TICK_S
		await ticks(1)
	return INF


func kill(feeler: Feeler) -> void:
	for index: int in BALANCE.feeler_hits_to_die:
		(feeler.get_node("Target") as Target).hit(ON_LEDGE)


func plan_distance(feeler: Feeler, place: Vector3) -> float:
	return Vector2(feeler.global_position.x - place.x, feeler.global_position.z - place.z).length()


func ground_below(feeler: Feeler) -> float:
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		feeler.global_position, feeler.global_position + Vector3.DOWN * 20.0, 1
	)
	ray.hit_from_inside = true
	var hit: Dictionary = feeler.get_world_3d().direct_space_state.intersect_ray(ray)
	return INF if hit.is_empty() else (hit["position"] as Vector3).y
