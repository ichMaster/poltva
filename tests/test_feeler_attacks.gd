extends FeelerTest
## How feelers attack: the leap, how one clings to her in the water, how it comes out after her and
## goes back, what stops it, and how many of them hunt her at once.
##
## Nothing that watch_signals() watches may be freed before the end of a test. GUT keeps it as a key of
## a dictionary, and walks through that for ever if two freed ones had the same address.

const FORD_BOTTOM_M: float = -2.0
## Whoever wades here has 0.5 m of water around the legs.
const IN_FORD: Vector3 = Vector3(0.5, FORD_BOTTOM_M, 0.0)


# The leap


func test_a_hit_breaks_off_the_wind_up_and_the_leap(
	moment: Enemy.Strike = use_parameters([Enemy.Strike.WINDUP, Enemy.Strike.LEAP])
) -> void:
	add_passage()
	WaterSystem.set_state_immediately(DROUGHT)
	add_deep_water([POOL], -1.5)
	var feeler: Feeler = await start_feeler(Vector3(0.0, 0.0, 0.0), Vector3(0.0, 0.0, 2.4))
	var victim: Target = add_target(ON_LEDGE)
	watch_signals(feeler)
	watch_signals(victim)
	await make_attack(feeler, ON_LEDGE)
	assert_true(await until(func() -> bool: return feeler.get_strike() == moment, 3.0))
	await ticks(3)
	var before: Vector3 = feeler.global_position
	(feeler.get_node("Target") as Target).hit(ON_LEDGE)
	assert_eq(feeler.get_strike(), Enemy.Strike.NONE)
	assert_eq(feeler.get_state(), Enemy.State.RETREAT)
	await ticks(12)
	assert_gt(plan_distance(feeler, ON_LEDGE), Vector2(before.x - ON_LEDGE.x, before.z - ON_LEDGE.z).length(), "it is thrown back")
	await ticks(120)
	assert_signal_not_emitted(feeler, "strike_fell")
	assert_signal_not_emitted(victim, "was_hit")


## In the air over dry ground nothing may put it back into its pool at once, before her eyes.
func test_a_leap_that_is_broken_off_over_the_bed_ends_there(
	bell_rings: bool = use_parameters([true, false])
) -> void:
	begin_on_bed()
	var feeler: Feeler = await start_feeler(Vector3(0.0, 0.0, 3.0), Vector3(0.0, 0.0, -2.8))
	var victim: Target = add_target(Vector3(0.0, FLOOR_M, 5.0))
	watch_signals(feeler)
	await make_attack(feeler, victim.position)
	assert_true(
		await until(func() -> bool:
			return feeler.get_strike() == Enemy.Strike.LEAP and feeler.global_position.z > 3.9, 5.0),
		"it leaps over the edge"
	)
	assert_eq(feeler.get_way(), Feeler.Way.SWIMS, "it has not come out before")
	if bell_rings:
		QuestState.ring_bell()
	else:
		(feeler.get_node("Target") as Target).hit(feeler.global_position + Vector3.RIGHT)
	var before: Vector3 = feeler.global_position
	var longest_m: float = 0.0
	for tick: int in 300:
		await ticks(1)
		longest_m = maxf(longest_m, feeler.global_position.distance_to(before))
		before = feeler.global_position
	assert_lt(longest_m, 0.3, "it moves the whole way")
	assert_false(feeler.is_ashore(), "it is back in its water")
	assert_eq(feeler.get_lift(), 0.0)


func test_two_do_not_strike_in_the_same_second() -> void:
	add_passage()
	WaterSystem.set_state_immediately(DROUGHT)
	add_deep_water([POOL], -1.5)
	var struck_at: Array[int] = []
	for place: Vector3 in [Vector3(0.2, 0.0, -1.0), Vector3(0.2, 0.0, 1.0)] as Array[Vector3]:
		var feeler: Feeler = await start_feeler(place)
		feeler.strike_began.connect(func() -> void: struck_at.append(Engine.get_physics_frames()))
	add_target(ON_LEDGE)
	for tick: int in 900:
		if tick % 20 == 0:
			NoiseBus.emit_noise(ON_LEDGE, 10.0, &"player_run")
		await ticks(1)
	assert_gt(struck_at.size(), 4)
	var nearest_s: float = INF
	for index: int in range(1, struck_at.size()):
		nearest_s = minf(nearest_s, (struck_at[index] - struck_at[index - 1]) * TICK_S)
	assert_gt(nearest_s, 1.0, "between two blows")


# In the water


func test_after_a_blow_in_the_water_it_clings_to_her_and_bites() -> void:
	await begin_in_ford()
	var feeler: Feeler = await start_feeler(Vector3(0.5, 0.0, -2.0))
	var victim: Target = add_target(IN_FORD)
	var hit_at: Array[int] = []
	victim.was_hit.connect(func(_from: Vector3) -> void: hit_at.append(Engine.get_physics_frames()))
	await make_attack(feeler, IN_FORD)
	assert_true(await until(func() -> bool: return feeler.get_strike() == Enemy.Strike.HOLD, 3.0))
	assert_eq(hit_at.size(), 1, "the blow")
	assert_true(await until(func() -> bool: return hit_at.size() > 1, 3.0), "the bite")
	assert_almost_eq((hit_at[1] - hit_at[0]) * TICK_S, BALANCE.feeler_hold_s, 0.1)
	assert_eq(feeler.get_strike(), Enemy.Strike.RECOVER, "then it lets go")


## In a rising water the ceiling of the passage comes nearer, and it is not ground on which it lies.
func test_under_a_low_ceiling_it_strikes_and_stays_in_the_water() -> void:
	add_passage()
	add_block(Vector3(0.5, 0.45, 0.0), Vector3(3.6, 0.3, 24.0))
	WaterSystem.set_state_immediately(WORKING)
	add_deep_water([Rect2(-0.7, -11.7, 2.4, 23.4)], 0.0)
	var feeler: Feeler = await start_feeler(Vector3(0.0, 0.0, -1.0))
	var victim: Target = add_target(Vector3(0.5, FLOOR_M, 1.0))
	watch_signals(feeler)
	await make_attack(feeler, victim.position)
	var was_ashore: bool = false
	for tick: int in 300:
		if tick % 20 == 0:
			NoiseBus.emit_noise(victim.position, 10.0, &"player_water")
		await ticks(1)
		was_ashore = was_ashore or feeler.is_ashore()
	assert_signal_emitted(feeler, "strike_fell")
	assert_false(was_ashore)


## The wrench, the bell, a run through the water and a step up are the ways out of it.
func test_it_lets_go_in_time(
	way: String = use_parameters(["a hit", "the bell", "running", "an island"])
) -> void:
	await begin_in_ford()
	var feeler: Feeler = await start_feeler(Vector3(0.5, 0.0, -2.0), Vector3(0.5, 0.0, -8.0))
	var victim: Target = add_target(IN_FORD)
	watch_signals(victim)
	await make_attack(feeler, IN_FORD)
	assert_true(await until(func() -> bool: return feeler.get_strike() == Enemy.Strike.HOLD, 3.0), way)
	match way:
		"a hit":
			(feeler.get_node("Target") as Target).hit(IN_FORD)
		"the bell":
			QuestState.ring_bell()
		"an island":
			victim.position.y = WaterSystem.get_height() + BALANCE.feeler_reach_up_m + 0.1
	var held_ticks: int = 0
	while feeler.get_strike() == Enemy.Strike.HOLD and held_ticks < 200:
		if way == "running":
			# As fast as she runs where the water is so deep.
			victim.position.z += 3.6 * TICK_S
		await ticks(1)
		held_ticks += 1
	assert_lt(held_ticks * TICK_S, 1.0, "%s: it lets go" % way)
	victim.position = Vector3(0.5, 3.0, 9.0)
	await ticks(120)
	assert_signal_emit_count(victim, "was_hit", 1, "%s: no bite" % way)


func test_on_dry_ground_it_does_not_cling_to_her() -> void:
	add_passage()
	WaterSystem.set_state_immediately(DROUGHT)
	add_deep_water([POOL], -1.5)
	var feeler: Feeler = await start_feeler(Vector3(0.0, 0.0, 0.0))
	watch_signals(feeler)
	add_target(ON_LEDGE)
	await make_attack(feeler, ON_LEDGE)
	assert_true(await until(func() -> bool: return get_signal_emit_count(feeler, "strike_fell") > 0, 3.0))
	assert_eq(feeler.get_strike(), Enemy.Strike.RECOVER)


# Out of the water


func test_it_comes_out_after_her_and_goes_back_after_its_time() -> void:
	begin_on_bed()
	var feeler: Feeler = await start_feeler(Vector3(0.0, 0.0, 2.0))
	watch_signals(feeler)
	# Before it, but never within its reach.
	var victim: Target = add_target(Vector3(0.5, FLOOR_M, 7.0))
	await make_attack(feeler, victim.position)
	assert_true(await until(feeler.is_ashore, 5.0), "it comes out")
	assert_signal_emit_count(feeler, "came_out", 1)
	var out_s: float = 0.0
	var farthest_m: float = 0.0
	while feeler.is_ashore() and out_s < 20.0:
		victim.position = feeler.global_position + Vector3(0.0, 0.0, 3.2)
		victim.position = Vector3(0.5, FLOOR_M, minf(victim.position.z, 11.5))
		NoiseBus.emit_noise(victim.position, 10.0, &"player_run")
		await ticks(1)
		out_s += TICK_S
		farthest_m = maxf(farthest_m, feeler.global_position.z - 3.5)
		assert_lt(absf(feeler.global_position.y - (FLOOR_M + Feeler.LIES_M)), 0.5, "it lies on the bed")
	assert_gt(farthest_m, 3.0, "it follows her over the bed")
	assert_lte(farthest_m, BALANCE.feeler_crawl_m, "and not farther than it may")
	assert_between(out_s, 2.0, BALANCE.feeler_crawl_s + BALANCE.feeler_crawl_m / BALANCE.feeler_crawl_m_s + 1.0, "it is back in time")
	assert_signal_emit_count(feeler, "got_in", 1)
	assert_gt(victim.position.z - feeler.global_position.z, 3.0, "it turned back although she stands there")
	# Then it rests.
	for tick: int in roundi((BALANCE.feeler_rest_s - 0.5) / TICK_S):
		if tick % 10 == 0:
			NoiseBus.emit_noise(victim.position, 10.0, &"player_run")
		await ticks(1)
	assert_signal_emit_count(feeler, "came_out", 1, "it stays in the water for a while")


func test_she_runs_away_from_it_and_does_not_walk_away() -> void:
	assert_between(BALANCE.feeler_crawl_m_s, BALANCE.walk_speed_m_s + 0.5, BALANCE.run_speed_m_s - 1.0)


func test_ground_that_is_higher_and_closed_places_stop_it() -> void:
	begin_on_bed()
	for what: String in ["high ground", "a closed place"]:
		var stops: Node3D
		if what == "high ground":
			stops = add_block(Vector3(0.5, FLOOR_M + BALANCE.feeler_crawl_up_m + 0.1, 8.0), Vector3(3.0, 0.5, 5.0))
		else:
			stops = add_bounds(FeelerBounds.Kind.KEEPS_OUT, Vector3(0.5, FLOOR_M, 8.0), Vector3(3.0, 3.0, 5.0))
		var feeler: Feeler = await start_feeler(Vector3(0.0, 0.0, 2.0))
		var victim: Target = add_target(Vector3(0.5, stops.global_position.y + 0.25, 8.6))
		await make_attack(feeler, victim.position)
		var farthest: float = 0.0
		for tick: int in 600:
			if tick % 10 == 0:
				NoiseBus.emit_noise(victim.position, 10.0, &"player_run")
			await ticks(1)
			farthest = maxf(farthest, feeler.global_position.z)
		assert_between(farthest, 3.6, 5.6, "%s: it comes out, but not in there" % what)
		feeler.free()
		victim.free()
		stops.free()


func test_whoever_is_spared_is_neither_heard_nor_struck() -> void:
	add_passage()
	WaterSystem.set_state_immediately(DROUGHT)
	add_deep_water([POOL], -1.5)
	add_bounds(FeelerBounds.Kind.SPARES_HER, ON_LEDGE, Vector3(1.0, 3.0, 2.0))
	var feeler: Feeler = await start_feeler(Vector3(0.0, 0.0, 0.0))
	watch_signals(feeler)
	add_target(ON_LEDGE)
	NoiseBus.emit_noise(ON_LEDGE, 10.0, &"player_run")
	await ticks(10)
	assert_eq(feeler.get_state(), Enemy.State.IDLE)
	await make_attack(feeler, Vector3(1.45, FLOOR_M, 1.5))
	await ticks(120)
	assert_signal_not_emitted(feeler, "strike_began")


func test_rising_water_takes_it_back_from_the_bed() -> void:
	begin_on_bed()
	var feeler: Feeler = await start_feeler(Vector3(0.0, 0.0, 2.0))
	var victim: Target = add_target(Vector3(0.5, FLOOR_M, 9.0))
	await make_attack(feeler, victim.position)
	assert_true(await until(feeler.is_ashore, 5.0))
	await ticks(40)
	WaterSystem.request_state(WORKING)
	await ticks(2)
	assert_eq(feeler.get_way(), Feeler.Way.GOES_HOME)
	assert_true(await until(func() -> bool: return not feeler.is_ashore(), 5.0))
	await until(func() -> bool: return not WaterSystem.is_moving(), 45.0)
	assert_almost_eq(feeler.global_position.y, -Feeler.HANGS_M, 0.02)


func test_after_a_failure_it_is_back_in_its_water_from_everywhere() -> void:
	begin_on_bed()
	var feeler: Feeler = await start_feeler(Vector3(0.0, 0.0, 2.0))
	var began_at: Vector3 = feeler.global_position
	var victim: Target = add_target(Vector3(0.5, FLOOR_M, 9.0))
	await make_attack(feeler, victim.position)
	assert_true(await until(feeler.is_ashore, 5.0))
	QuestState.checkpoint_restored.emit(4, Transform3D.IDENTITY)
	assert_almost_eq(feeler.global_position, began_at, Vector3.ONE * 0.01, "from the bed")
	assert_false(feeler.is_ashore())
	victim.position = Vector3(1.45, FLOOR_M, 1.0)
	await make_attack(feeler, victim.position)
	assert_true(await until(func() -> bool: return feeler.get_strike() == Enemy.Strike.LEAP, 5.0))
	QuestState.checkpoint_restored.emit(4, Transform3D.IDENTITY)
	assert_almost_eq(feeler.global_position, began_at, Vector3.ONE * 0.01, "out of the leap")
	assert_eq(feeler.get_strike(), Enemy.Strike.NONE)
	assert_eq(feeler.get_state(), Enemy.State.IDLE)


# Several of them


func test_only_the_nearest_ones_hunt_her() -> void:
	add_open_water()
	for case: Array in [[5, BALANCE.feelers_hunt_in_passage], [6, BALANCE.feelers_hunt_in_sluice]]:
		var pack: Array[Feeler] = []
		for index: int in 5:
			var feeler: Feeler = await start_feeler(Vector3(index % 2 * 1.5, 0.0, 9.0 - index * 1.3))
			feeler.zone = case[0]
			pack.append(feeler)
		for step: int in 40:
			NoiseBus.emit_noise(Vector3.ZERO, 14.0, &"player_water")
			await ticks(6)
			assert_lte(pack.filter(hunts).size(), case[1] as int, "zone %d" % case[0])
		assert_eq(pack.filter(hunts), pack.slice(5 - (case[1] as int)), "the nearest ones, zone %d" % case[0])
		for feeler: Feeler in pack:
			feeler.free()


func test_when_one_is_hurt_the_others_keep_away_for_a_while() -> void:
	add_passage()
	WaterSystem.set_state_immediately(DROUGHT)
	add_deep_water([POOL], -1.5)
	var hurt: Feeler = await start_feeler(Vector3(0.0, 0.0, -2.0), Vector3(0.0, 0.0, -2.4))
	var other: Feeler = await start_feeler(Vector3(0.0, 0.0, 1.0), Vector3(0.0, 0.0, 2.4))
	watch_signals(other)
	var beside: Vector3 = Vector3(1.45, FLOOR_M, 1.0)
	add_target(beside)
	await make_attack(other, beside)
	assert_true(await until(func() -> bool: return other.get_strike() == Enemy.Strike.WINDUP, 3.0))
	(hurt.get_node("Target") as Target).hit(ON_LEDGE)
	assert_eq(other.get_strike(), Enemy.Strike.NONE, "it breaks off")
	var struck: int = get_signal_emit_count(other, "strike_began")
	for tick: int in roundi((BALANCE.feeler_careful_s - 0.1) / TICK_S):
		if tick % 20 == 0:
			NoiseBus.emit_noise(beside, 10.0, &"player_run")
		await ticks(1)
	assert_signal_emit_count(other, "strike_began", struck, "it does not strike")
	assert_almost_eq(other.global_position.z, 2.4, 0.3, "and keeps away")
	NoiseBus.emit_noise(beside, 10.0, &"player_run")
	await ticks(180)
	assert_gt(get_signal_emit_count(other, "strike_began"), struck, "then it does")


func test_in_a_surge_only_one_attacks() -> void:
	add_open_water()
	WaterSystem.set_state_immediately(SURGE)
	var pack: Array[Feeler] = []
	for index: int in 3:
		var feeler: Feeler = await start_feeler(Vector3(index * 2.0, 0.0, 6.0))
		feeler.zone = 6
		pack.append(feeler)
	var attacks: Callable = func(feeler: Feeler) -> bool: return feeler.get_state() == Enemy.State.ATTACK
	for step: int in 60:
		NoiseBus.emit_noise(Vector3(0.0, 2.5, 0.0), 14.0, &"player_water")
		await ticks(6)
		assert_lte(pack.filter(attacks).size(), 1)
	assert_eq(pack.filter(attacks).size(), 1)
	assert_eq(pack.filter(hunts).size(), 3, "the others look for her")


# Helpers


func hunts(feeler: Feeler) -> bool:
	return feeler.get_state() in [Enemy.State.SEARCH, Enemy.State.ATTACK]


## The passage in the drought with a mesh over its whole bed.
func begin_on_bed() -> void:
	add_passage()
	WaterSystem.set_state_immediately(DROUGHT)
	add_deep_water([Rect2(-0.7, -3.2, 1.4, 6.4)], -1.5)
	add_floor([Rect2(-0.7, -11.7, 2.4, 23.4)], FLOOR_M)


## Shallow water from wall to wall.
func begin_in_ford() -> void:
	add_block(Vector3(0.5, FORD_BOTTOM_M, 0.0), Vector3(3.0, 0.5, 24.0))
	WaterSystem.set_state_immediately(DROUGHT)
	add_deep_water([Rect2(-0.7, -11.7, 2.4, 23.4)], -1.5)
	await ticks(1)


func add_bounds(kind: FeelerBounds.Kind, place: Vector3, size: Vector3) -> FeelerBounds:
	var bounds: FeelerBounds = FeelerBounds.new()
	bounds.kind = kind
	bounds.size = size
	bounds.position = place
	add_child_autofree(bounds)
	return bounds
