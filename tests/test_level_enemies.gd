extends LevelWalkTest
## Criteria 2.2 and 2.5 of phase 2 at the real places of the level: where the enemies are, what
## they do there in every state of the water, and that nobody waits for the player at the places
## to which she returns after a failure.

const TICK_S: float = WalkClock.STEP_S
const SOLID_LAYERS: int = 3
const DEEP: int = LevelNavigation.DEEP
const WALK: int = LevelNavigation.WALK
const FEELERS: int = 11
const GUARDS: int = 3
## The least distance between two places that are not the same.
const APART_M: float = 1.0
## Where she stands when a feeler comes out of its drain and rears up before her: in the ford the first
## one, and those of the settling chamber.
const BEFORE_DRAINS: Dictionary[StringName, Vector3] = {
	&"FeelerInDrain": Vector3(0.8, FORD_Y, -50.4),
	&"FeelerSettlingNear": Vector3(-22.2, -2.0, -86.2),
	&"FeelerSettlingMiddle": Vector3(-25.4, -2.0, -92.2),
	&"FeelerSettlingFar": Vector3(-22.6, -2.0, -97.6)}
## Where the player turns up during the long patrol: the places of LevelWalkTest.PASSAGE and these.
const SLUICE_PLACES: Array[Vector3] = [
	Vector3(-12.0, QUAY_Y, -77.9), Vector3(-17.0, QUAY_Y, -82.8), Vector3(-17.0, QUAY_Y, -86.0),
	Vector3(-24.0, QUAY_Y, -80.0), Vector3(-24.2, -2.0, -86.0), Vector3(-25.6, -1.0, -89.4),
	Vector3(-24.2, -2.0, -92.2), Vector3(-24.0, -2.0, -98.4), Vector3(-18.0, PLATFORM_Y, -98.8),
	Vector3(-16.7, PLATFORM_Y, -92.0), Vector3(-9.5, 5.3, -87.0),
	Vector3(0.0, BED_Y, -79.0), Vector3(-2.5, BED_Y, -85.0), Vector3(1.0, BED_Y, -90.0),
	Vector3(-6.0, QUAY_Y, -82.0), Vector3(-7.0, QUAY_Y, -88.0), Vector3(-5.0, QUAY_Y, -96.0),
	Vector3(6.0, PLATFORM_Y, -86.0), Vector3(5.0, PLATFORM_Y, -96.0), Vector3(8.0, PLATFORM_Y, -91.0)]
## The only ground outside of zones 5 and 6 on which a guard may be: the stairs from the platform
## up to the walkway and the landing behind them, as far as the edge of zone 7. There is no other
## threshold on his ways, because the floors of zones 5 and 6 meet at z = -76.5.
const STAIRS_TO_WALKWAY: Array[AABB] = [
	AABB(Vector3(3.3, 3.0, -76.5), Vector3(1.6, 2.6, 4.3)),
	AABB(Vector3(1.7, 5.6, -72.2), Vector3(3.2, 0.0, 7.7))]
## A guard swims from this depth on. A swimmer is exactly swim_from_m deep, give or take the last
## digit, so what counts is 1 cm less.
const SWIMS_FROM_M: float = 1.2 - 0.01
## The edge of a pool is 1.15 m high, the one of the platform 4.45 m.
const POOL_EDGE_M: float = 1.2

## She looks around at a place of return, and then waits there for a round of the slowest guard.
const LOOKS_AROUND_S: float = 20.0
const WAITS_S: float = 40.0

var clock: WalkClock = WalkClock.new()


func has_enemies() -> bool:
	return true


func before_each() -> void:
	super()
	clock.speed_up()


func after_each() -> void:
	clock.restore()
	QuestState.start_level(Transform3D.IDENTITY)
	super()


# Places


func test_there_are_eleven_feelers_and_three_guards_with_places_of_their_own() -> void:
	assert_eq(feelers().size(), FEELERS)
	assert_eq(guards().size(), GUARDS)
	assert_eq(enemies().size(), FEELERS + GUARDS)
	assert_lte(FEELERS, BALANCE.feelers_in_level)
	# While the bed is under water a guard has no other place than his high ground.
	await set_water(DROUGHT)
	var shelters: Array[Vector3] = []
	for enemy: Enemy in enemies():
		assert_not_null(enemy.refuge, "%s has a refuge" % enemy.name)
		shelters.append(enemy.refuge.global_position)
		var length: float = 0.0
		for place: Marker3D in enemy.route:
			length = maxf(length, plan_distance(place.global_position, enemy.route[0].global_position))
		assert_gt(length, 2.0, "%s goes somewhere" % enemy.name)
	for guard: MasonGuard in guards():
		assert_not_null(guard.high_ground, "%s has a high ground" % guard.name)
		shelters.append(guard.high_ground.global_position)
	for index: int in shelters.size():
		for other: int in index:
			assert_gt(shelters[index].distance_to(shelters[other]), APART_M, "nobody shares his shelter")


func test_the_places_of_feelers_are_in_water_that_the_drought_leaves() -> void:
	await set_water(DROUGHT)
	var navigation: LevelNavigation = level.get_node("LevelNavigation")
	for feeler: Feeler in feelers():
		var refuge: Vector3 = feeler.refuge.global_position
		for place: Vector3 in places_of(feeler):
			assert_gt(depth_at(place), BALANCE.feeler_depth_m, "%s at %.2v" % [feeler.name, place])
			assert_true(navigation.can_reach(refuge, place, DEEP), "%s reaches %.2v" % [feeler.name, place])
			var on_mesh: Vector3 = navigation.find_path(refuge, place, DEEP)[-1]
			assert_lt(plan_distance(on_mesh, place), 0.1, "%s gets to %.2v" % [feeler.name, place])


func test_the_places_of_guards_are_on_floors_that_they_can_reach() -> void:
	var beginnings: Dictionary[MasonGuard, Vector3] = {}
	var navigation: LevelNavigation = level.get_node("LevelNavigation")
	await set_water(DROUGHT)
	for guard: MasonGuard in guards():
		beginnings[guard] = guard.global_position
		for place: Marker3D in guard.route:
			var feet: Vector3 = place.global_position
			assert_almost_eq(ground_below(feet + Vector3.UP * 0.3), feet.y, 0.05, "%s stands on the ground at %.2v" % [guard.name, feet])
			assert_eq(depth_at(feet), 0.0, "%s is dry at %.2v" % [guard.name, feet])
			assert_true(navigation.can_reach(beginnings[guard], feet, WALK), "%s walks to %.2v" % [guard.name, feet])
		for shelter: Marker3D in [guard.high_ground, guard.refuge] as Array[Marker3D]:
			var feet: Vector3 = shelter.global_position
			assert_almost_eq(ground_below(feet + Vector3.UP * 0.3), feet.y, 0.05, "%s stands on the ground at %.2v" % [guard.name, feet])
			assert_gt(feet.y, WaterSystem.level_of(SURGE), "%s is dry at %.2v in a surge" % [guard.name, feet])
			assert_true(
				navigation.can_reach(beginnings[guard], feet, WALK | LevelNavigation.CLIMB),
				"%s walks and climbs to %.2v" % [guard.name, feet])


## The level begins at the working level, when the bed is under water. The floor of the machine
## chamber lies higher than that, so the guard there goes his rounds all the time.
func test_the_guard_of_the_bed_waits_above_the_water_and_comes_down_with_the_drought() -> void:
	var on_bed: Array[MasonGuard] = []
	await set_water(DROUGHT)
	for guard: MasonGuard in guards():
		if guard.global_position.y < 0.0:
			on_bed.append(guard)
	assert_eq(on_bed, [level.get_node("Enemies/GuardChannel")] as Array[MasonGuard])
	await set_water(WORKING)
	# Where she neither drowns nor disturbs them.
	player.place_at(START)
	var of_machines: MasonGuard = level.get_node("Enemies/GuardPassage")
	assert_almost_eq(of_machines.global_position.y, QUAY_Y, 0.1, "he stays on his floor")
	WaterSystem.request_state(DROUGHT)
	await check_way_down(on_bed, 4, BALANCE.water_transition_s + 80.0)


## When the water has come to rest they set out at once, and by then the way has to be the one of
## the drought. The one of the surge leads over the edge of the platform and on over the surface.
func test_the_guards_of_the_low_floors_come_down_from_a_surge_on_foot_too() -> void:
	player.place_at(START)
	await set_water(SURGE)
	WaterSystem.request_state(DROUGHT)
	# Only the last second of the fall matters here.
	WaterSystem.advance(BALANCE.water_transition_s - 1.0)
	await check_way_down(guards_of_the_low_floors(), 8, 80.0)


## They climb down the rungs and come to every place of their rounds, so many in all. Ends as soon as
## they have.
func check_way_down(who: Array[MasonGuard], places: int, limit_s: float) -> void:
	var watches: Array[Watch] = []
	var to_see: Dictionary[Marker3D, String] = {}
	for guard: MasonGuard in who:
		assert_almost_eq(guard.global_position, guard.high_ground.global_position, Vector3.ONE * 0.1, guard.name)
		watches.append(Watch.new(guard))
		for place: Node in level.get_node("Enemies/Places/" + guard.name).get_children():
			if place.name.begins_with("Route"):
				to_see[place as Marker3D] = "%s of %s" % [place.name, guard.name]
	assert_eq(to_see.size(), places)
	for tick: int in roundi(limit_s / TICK_S):
		await get_tree().physics_frame
		for watch: Watch in watches:
			look_at_enemy(watch)
			for place: Marker3D in watch.enemy.route:
				if watch.enemy.global_position.distance_to(place.global_position) < 0.2:
					to_see.erase(place)
		if to_see.is_empty():
			break
	assert_eq(to_see.values(), [], "they come to all of these places")
	for watch: Watch in watches:
		gut.p(watch.describe())
		assert_lt(watch.longest_fall_m, 0.2, "%s does not fall" % watch.enemy.name)
		assert_eq(watch.in_solid, "", "%s is never inside of something" % watch.enemy.name)
		assert_eq(watch.swims_at, "", "%s does not swim" % watch.enemy.name)


## One stands right before the pool, which is 1.1 m deep in the drought, and climbs up to the platform. The
## other one is behind the wall across the hall, runs along the bank to the machine chamber and climbs onto its
## ledge: he hunts no farther than the bank reaches.
func test_guards_whom_a_surge_catches_far_from_a_ledge_swim_for_a_moment_and_get_out() -> void:
	player.place_at(START)
	await set_water(DROUGHT)
	var places: Array[Vector3] = [Vector3(-6.0, QUAY_Y, -91.0), Vector3(1.0, BED_Y, -81.5)]
	var swum_s: Dictionary[MasonGuard, float] = {}
	for guard: MasonGuard in guards_of_the_low_floors():
		var marker: Marker3D = Marker3D.new()
		level.add_child(marker)
		marker.global_position = places[swum_s.size()]
		guard.route = [marker] as Array[Marker3D]
		guard.global_position = marker.global_position
		swum_s[guard] = 0.0
	# In this time they find the way that they remember when the water rises.
	await ticks(60)
	WaterSystem.request_state(SURGE)
	for tick: int in roundi(10.0 / TICK_S):
		await get_tree().physics_frame
		for guard: MasonGuard in swum_s:
			swum_s[guard] += TICK_S if swims(guard) else 0.0
	for guard: MasonGuard in swum_s:
		gut.p("%s swam %.1f s" % [guard.name, swum_s[guard]])
		assert_almost_eq(guard.global_position.y, PLATFORM_Y, 0.1, "%s is above the surge" % guard.name)
		assert_lt(swum_s[guard], 3.0, "%s swims for a moment only" % guard.name)


# What each of them does


## One after the other, because not all of them may hunt at the same time: a noise that only this one
## hears, a second one after the time to notice her, and the bell. She is in the hall, because the
## bell calls her while she is in the tunnel.
func test_every_feeler_searches_attacks_hides_from_the_bell_and_comes_back() -> void:
	(player.get_node("Condition") as PlayerCondition).free()
	await set_water(DROUGHT)
	await let_all_show_themselves()
	player.place_at(END_BRIDGE)
	for feeler: Feeler in feelers():
		# The bell of the level goes on ringing. When it comes in between, the same once more.
		if not await is_heard_and_driven_off_by_one_bell(feeler):
			assert_true(await is_heard_and_driven_off_by_one_bell(feeler), feeler.name)


## False if the bell has rung more than once meanwhile.
func is_heard_and_driven_off_by_one_bell(feeler: Feeler) -> bool:
	assert_true(await is_quiet_around(feeler), "%s has nothing to do" % feeler.name)
	var seen: Array[Enemy.State] = []
	var rings: Array[float] = []
	var see: Callable = func(state: Enemy.State) -> void: seen.append(state)
	var hear: Callable = func(duration: float) -> void: rings.append(duration)
	feeler.state_changed.connect(see)
	QuestState.bell_rang.connect(hear)
	for times: int in 2:
		NoiseBus.emit_noise(feeler.global_position, 0.5, &"player_step")
		await ticks(roundi((BALANCE.enemy_notice_s + 0.2) / TICK_S))
	QuestState.ring_bell()
	await ticks(roundi((BALANCE.bell_mask_s - 0.2) / TICK_S))
	var state: Enemy.State = feeler.get_state()
	var to_refuge_m: float = plan_distance(feeler.global_position, feeler.refuge.global_position)
	await ticks(30)
	feeler.state_changed.disconnect(see)
	QuestState.bell_rang.disconnect(hear)
	if rings.size() > 1:
		return false
	assert_eq(state, Enemy.State.RETREAT, "%s hides as long as the bell rings" % feeler.name)
	assert_lt(to_refuge_m, 0.1, "%s is in its refuge" % feeler.name)
	assert_eq(
		seen, [Enemy.State.SEARCH, Enemy.State.ATTACK, Enemy.State.RETREAT, Enemy.State.IDLE] as Array[Enemy.State], feeler.name)
	return true


## Waits until no bell rings and this one is idle. False if that takes more than a minute.
func is_quiet_around(feeler: Feeler) -> bool:
	for tick: int in roundi(60.0 / TICK_S):
		if not NoiseBus.is_masked() and feeler.get_state() == Enemy.State.IDLE:
			return true
		await ticks(1)
	return false


## The first one that she sees comes out of its drain when she wades through the ford. The others in
## zone 5 stay below the surface until then.
func test_the_first_feeler_waits_in_its_drain_for_her_in_the_ford() -> void:
	(player.get_node("Condition") as PlayerCondition).free()
	await set_water(DROUGHT)
	var first: FeelerInDrain = level.get_node("Enemies/FeelerInDrain")
	var others: Array[Feeler] = []
	for feeler: Feeler in feelers():
		if feeler.waits_for == first:
			others.append(feeler)
			assert_eq(feeler.zone, 5, feeler.name)
	assert_eq(others.size(), 4)
	for z: float in [-35.0, -40.0, -43.5]:
		player.place_at(Vector3(1.05, BED_Y, z))
		await ticks(60)
		assert_true(first.is_hidden(), "nothing is seen of it from z %.1f" % z)
	assert_true(others.all(func(feeler: Feeler) -> bool: return feeler.is_lurking()))
	var from: Vector3 = first.mouth.global_position
	assert_false(is_solid(from - first.mouth.global_basis.z * 0.3), "before its mouth there is water")
	assert_gt(depth_at(from - first.mouth.global_basis.z * FeelerInDrain.WAITS_AT_M), BALANCE.feeler_depth_m)
	await let_show_itself(first)
	assert_false(others.any(func(feeler: Feeler) -> bool: return feeler.is_lurking()), "now all of them are seen")


## The three of the settling chamber wait in the same way, each for the part of the water before its
## drain. Nobody gets from the drain behind the machine chamber to the rungs without waking all of them.
func test_the_feelers_of_the_settling_chamber_wait_in_their_drains() -> void:
	(player.get_node("Condition") as PlayerCondition).free()
	await set_water(DROUGHT)
	var in_drains: Array[FeelerInDrain] = feelers_in_drains()
	assert_eq(in_drains.size(), BEFORE_DRAINS.size())
	player.place_at(Vector3(-24.2, -1.1, -83.5))
	await ticks(60)
	assert_true(in_drains.all(func(feeler: FeelerInDrain) -> bool: return feeler.is_hidden()), "nothing is seen from the shore")
	for feeler: FeelerInDrain in in_drains:
		var out: Vector3 = -feeler.mouth.global_basis.z
		assert_false(is_solid(feeler.mouth.global_position + out * 0.3), "%s: before its mouth there is water" % feeler.name)
		assert_gt(depth_at(feeler.mouth.global_position + out * FeelerInDrain.WAITS_AT_M), BALANCE.feeler_depth_m, feeler.name)
		if feeler.zone == 6:
			var box: AABB = feeler.wakes_in.get_box()
			assert_true(is_solid(Vector3(box.position.x - 0.1, -1.0, box.get_center().z)), "%s: the box begins at the wall" % feeler.name)
			assert_true(is_solid(Vector3(box.end.x + 0.1, -1.0, box.get_center().z)), "%s: and ends at the other one" % feeler.name)
			await let_show_itself(feeler)


## She stands still in the dark, 2 m before one of them, so that no other one sees her.
func test_every_guard_searches_attacks_and_goes_back_to_his_rounds() -> void:
	(player.get_node("Condition") as PlayerCondition).free()
	await set_water(DROUGHT)
	var seen: Dictionary[MasonGuard, Array] = {}
	for guard: MasonGuard in guards():
		seen[guard] = []
		guard.state_changed.connect(func(state: Enemy.State) -> void: seen[guard].append(state))
	assert_eq(seen.size(), GUARDS)
	for guard: MasonGuard in seen:
		player.place_at(await find_place_before(guard))
		await ticks(roundi((BALANCE.enemy_notice_s + 0.5) / TICK_S))
		assert_eq(guard.get_state(), Enemy.State.ATTACK, "%s attacks her" % guard.name)
	player.place_at(START)
	await ticks(roundi((BALANCE.enemy_lose_s + BALANCE.enemy_search_s + 1.0) / TICK_S))
	for guard: MasonGuard in seen:
		assert_eq(
			seen[guard], [Enemy.State.SEARCH, Enemy.State.ATTACK, Enemy.State.SEARCH, Enemy.State.IDLE], guard.name)
	var before: Dictionary[MasonGuard, Vector3] = {}
	for guard: MasonGuard in seen:
		before[guard] = guard.global_position
	await ticks(roundi(6.0 / TICK_S))
	for guard: MasonGuard in seen:
		assert_gt(guard.global_position.distance_to(before[guard]), 0.5, "%s goes his rounds again" % guard.name)


# Hearing


func test_steps_are_heard_at_the_first_pool_from_5_metres() -> void:
	await set_water(DROUGHT)
	await check_hearing(
		"FeelerPoolA", Vector3(-0.4, -1.5, -37.9), BALANCE.step_noise_radius_m, &"player_step",
		Vector3(0.1, BED_Y, -30.0), [WalkStep.to(Vector3(0.1, BED_Y, -35.4))])


func test_crouched_steps_are_heard_beside_the_first_pool_from_one_and_a_half() -> void:
	await set_water(DROUGHT)
	await check_hearing(
		"FeelerPoolA", Vector3(0.1, -1.5, -39.0), BALANCE.crouch_noise_radius_m, &"player_step",
		Vector3(1.1, BED_Y, -42.9), [WalkStep.crouch_to(Vector3(1.1, BED_Y, -39.2))])


func test_running_is_heard_at_the_second_pool_from_12_and_a_half() -> void:
	await set_water(DROUGHT)
	await check_hearing(
		"FeelerPoolB", Vector3(0.5, -1.5, -60.0), BALANCE.run_noise_radius_m, &"player_run",
		Vector3(0.0, BED_Y, -76.0), [WalkStep.run_to(Vector3(0.0, BED_Y, -67.0))])


func test_wading_is_heard_in_the_sluice_hall_from_17_and_a_half() -> void:
	await set_water(WORKING)
	await check_hearing(
		"FeelerSluiceNearDryWay", Vector3(0.0, -1.5, -85.0), BALANCE.wade_noise_radius_m, &"player_water",
		Vector3(0.0, BED_Y, -65.5), [WalkStep.to(Vector3(0.0, BED_Y, -73.0)).at_any_height()])


## One feeler, held at one place, and nobody else. She comes nearer with real keys. The first
## noise that is near enough is the one that it hears, and every one before was farther away. That
## the others have not shown themselves yet is of no matter here.
func check_hearing(
	feeler_name: String, place: Vector3, radius: float, source: StringName, from: Vector3, route: Array[WalkStep]
) -> void:
	var feeler: Feeler = level.get_node("Enemies/" + feeler_name)
	feeler.waits_for = null
	var hears_m: float = radius * (BALANCE.feeler_hears_share if radius > BALANCE.crouch_noise_radius_m else 1.0)
	for enemy: Enemy in enemies():
		if enemy != feeler:
			enemy.free()
	var marker: Marker3D = Marker3D.new()
	level.add_child(marker)
	marker.global_position = place
	feeler.route = [marker] as Array[Marker3D]
	feeler.global_position = Vector3(place.x, feeler.global_position.y, place.z)
	assert_true(await is_quiet_around(feeler), "%s has nothing to do" % feeler.name)
	player.place_at(from)
	await ticks(30)
	var distances: Array[float] = []
	var places: Array[Vector3] = []
	var heard: Array[Vector3] = []
	var listen: Callable = func(at: Vector3, how_far: float, what: StringName) -> void:
		if heard.is_empty() and what == source and is_equal_approx(how_far, radius):
			distances.append(feeler.global_position.distance_to(at))
			places.append(at)
	NoiseBus.noise_emitted.connect(listen)
	feeler.state_changed.connect(func(_state: Enemy.State) -> void: heard.append(feeler.get_last_known()))
	var result: WalkResult = await walker.walk(route)
	NoiseBus.noise_emitted.disconnect(listen)
	assert_true(result.is_ok(), result.describe())
	gut.p("%s, noises at %s m" % [source, distances.map(func(metres: float) -> String: return "%.2f" % metres)])
	assert_gt(distances.size(), 1)
	assert_false(heard.is_empty(), "it hears her")
	if heard.is_empty():
		return
	var first: int = places.find(heard[0])
	assert_gt(first, 0, "it does not hear the first noise")
	assert_lt(distances[first], hears_m, "it hears this one from near enough")
	assert_gt(distances[first - 1], hears_m, "and not the one before, from farther away")
	assert_lt(distances[first - 1] - distances[first], 1.3, "one step lies between them")


# The long patrol


## All six changes of the water, a bell in every state, and a player who turns up everywhere,
## with her lamp on or making noise. Her hits do not count, so that the patrol goes on.
## Whom she meets depends on chance, so here is only what holds whatever happens.
func test_in_a_long_patrol_nobody_gets_where_he_must_not_be() -> void:
	(player.get_node("Condition") as PlayerCondition).free()
	var lamp: PlayerLamp = player.get_node("Camera/Lamp")
	await set_water(DROUGHT)
	await let_all_show_themselves()
	var closed: Array[AABB] = FeelerBounds.find(get_tree(), FeelerBounds.Kind.KEEPS_OUT)
	assert_eq(closed.size(), 3, "the hall, the water behind the gates and the hideout")
	var states: Array[WaterSystem.State] = [SURGE, WORKING, DROUGHT, WORKING, SURGE, DROUGHT]
	var places: Array[Vector3] = PASSAGE + SLUICE_PLACES
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 11
	var watches: Array[Watch] = []
	for enemy: Enemy in enemies():
		watches.append(Watch.new(enemy))
	# Feelers come out of the water only in this first part, the drought. There are many rooms in
	# zone 6 without a pool, so it takes four minutes until she has been beside each water a few times.
	var first_s: float = 240.0
	var each_s: float = BALANCE.water_transition_s + 8.0
	var noises: int = 0
	for tick: int in roundi((first_s + each_s * states.size() + 20.0) / TICK_S):
		var now_s: float = tick * TICK_S
		var change: int = floori((now_s - first_s) / each_s)
		if change >= 0 and change < states.size() and WaterSystem.get_state() != states[change]:
			WaterSystem.request_state(states[change])
		if tick % 480 == 0:
			player.place_at(choose_free_place(places, random))
			lamp.set_charge_s(BALANCE.lamp_charge_s)
			lamp.set_switched_on(random.randf() < 0.5)
			noises = random.randi() % 8
		if tick % 45 == 0 and noises > 0:
			noises -= 1
			NoiseBus.emit_noise(player.global_position, random.randf_range(4.0, 14.0), &"player_run")
		if tick % 2700 == 2000:
			QuestState.ring_bell()
		await get_tree().physics_frame
		for watch: Watch in watches:
			look_at_enemy(watch, closed)
	var times_out: int = 0
	for watch: Watch in watches:
		gut.p(watch.describe())
		var who: String = watch.enemy.name
		assert_true(watch.wrong_places.is_empty(), "%s stays where he may be, but was at %s" % [who, watch.wrong_places])
		assert_gt(watch.way_m, 60.0, "%s was on the move" % who)
		if watch.enemy is Feeler:
			assert_gt(watch.shallowest_m, BALANCE.feeler_depth_m - 0.02, "%s swims only where it is deep" % who)
			assert_lt(
				watch.farthest_out_m, BALANCE.feeler_crawl_m + BALANCE.feeler_leap_m + 0.1, "%s does not go far from its water" % who)
			assert_lt(watch.highest_out_m, BALANCE.feeler_crawl_up_m + 0.01, "%s stays on low ground" % who)
			assert_false(watch.was_out_in_higher_water, "%s comes out only in a drought" % who)
			times_out += watch.times_out
		else:
			assert_eq(watch.swims_at, "", "%s swims only while the water rises" % who)
			assert_eq(watch.in_solid, "", "%s is never inside of something" % who)
			assert_lt(watch.longest_above_ground_s, 4.0, "%s is above the ground only on rungs" % who)
			assert_lt(watch.longest_fall_m, POOL_EDGE_M, "%s never falls from the platform" % who)
			assert_lt(watch.longest_stand_s, 8.0, "%s goes on along his route" % who)
	assert_gt(times_out, 3, "feelers have come out of the water")


## One of the places at which nobody is. She never stands inside of an enemy in the game: neither
## of them can walk through the other.
func choose_free_place(places: Array[Vector3], random: RandomNumberGenerator) -> Vector3:
	var free: Array[Vector3] = places.filter(func(place: Vector3) -> bool:
		return enemies().all(func(enemy: Enemy) -> bool: return enemy.global_position.distance_to(place) >= APART_M))
	assert_false(free.is_empty(), "there are more places than enemies")
	return free[random.randi() % free.size()] if not free.is_empty() else START


## What was seen of one enemy so far.
class Watch:
	var enemy: Enemy
	var before: Vector3
	var is_first: bool = true
	var way_m: float = 0.0
	var wrong_places: PackedStringArray = []
	## The least depth of the water in which a feeler swam. What it did outside: how far it was from
	## where it left the water, and how high above the water the ground was on which it lay.
	var shallowest_m: float = INF
	var times_out: int = 0
	var left_at: Vector3
	var farthest_out_m: float = 0.0
	var highest_out_m: float = -INF
	var was_out_in_higher_water: bool = false
	## The greatest depth of the water above the feet.
	var deepest_m: float = 0.0
	var in_solid: String = ""
	## Where a guard swims although the water does not rise.
	var swims_at: String = ""
	var fall_m: float = 0.0
	var longest_fall_m: float = 0.0
	var is_above_ground: bool = false
	var above_ground_s: float = 0.0
	var longest_above_ground_s: float = 0.0
	## Without moving, while nobody disturbs him and the water does not keep him up.
	var stand_s: float = 0.0
	var longest_stand_s: float = 0.0

	func _init(of: Enemy) -> void:
		enemy = of
		before = of.global_position

	func describe() -> String:
		if enemy is Feeler:
			return "%s: %.0f m, water from %.2f m on, %d times out, as far as %.1f m" % [
				enemy.name, way_m, shallowest_m, times_out, farthest_out_m]
		return "%s: %.0f m, water up to %.2f m, above the ground %.1f s, fell %.1f m, stood %.1f s" % [
			enemy.name, way_m, deepest_m, longest_above_ground_s, longest_fall_m, longest_stand_s]


func look_at_enemy(watch: Watch, closed_to_feelers: Array[AABB] = []) -> void:
	var enemy: Enemy = watch.enemy
	var place: Vector3 = enemy.global_position
	var moved_m: float = place.distance_to(watch.before)
	var sunk_m: float = watch.before.y - place.y
	watch.before = place
	watch.way_m += moved_m
	var has_moved: bool = moved_m > 0.0 or watch.is_first
	watch.is_first = false
	if has_moved and watch.wrong_places.size() < 5 and not is_where_he_may_be(place, enemy):
		watch.wrong_places.append("%.2v" % place)
	watch.deepest_m = maxf(watch.deepest_m, WaterSystem.get_height() - place.y)
	var guard: MasonGuard = enemy as MasonGuard
	if guard == null:
		look_at_feeler(watch, place, closed_to_feelers)
		return
	if has_moved and watch.in_solid == "" and (is_solid(place + Vector3.UP * 0.6) or is_solid(place + Vector3.UP * 1.5)):
		watch.in_solid = "%.2v" % place
	var rises: bool = WaterSystem.is_moving() and WaterSystem.level_of(WaterSystem.get_state()) > WaterSystem.get_height()
	if swims(guard) and not rises and watch.swims_at == "":
		watch.swims_at = "%.2v" % place
	# Nobody climbs down as fast as this.
	watch.fall_m = watch.fall_m + sunk_m if sunk_m > BALANCE.climb_speed_m_s * 2.0 * TICK_S else 0.0
	watch.longest_fall_m = maxf(watch.longest_fall_m, watch.fall_m)
	if has_moved:
		watch.is_above_ground = absf(place.y - ground_below(place + Vector3.UP * 0.5)) > 0.1
	watch.above_ground_s = watch.above_ground_s + TICK_S if watch.is_above_ground and not swims(guard) else 0.0
	watch.longest_above_ground_s = maxf(watch.longest_above_ground_s, watch.above_ground_s)
	var may_stand: bool = guard.get_state() != Enemy.State.IDLE or place.distance_to(guard.high_ground.global_position) < 0.5
	watch.stand_s = 0.0 if moved_m > 0.001 or may_stand else watch.stand_s + TICK_S
	watch.longest_stand_s = maxf(watch.longest_stand_s, watch.stand_s)


func look_at_feeler(watch: Watch, place: Vector3, closed: Array[AABB]) -> void:
	var feeler: Feeler = watch.enemy as Feeler
	if FeelerBounds.holds(closed, place) and watch.wrong_places.size() < 5:
		watch.wrong_places.append("%.2v, which is closed to it" % place)
	if not feeler.is_ashore():
		watch.left_at = Vector3.INF
		# A leap goes over the edge, and the ground there is under it for a moment.
		if feeler.get_strike() != Enemy.Strike.LEAP:
			watch.shallowest_m = minf(watch.shallowest_m, depth_at(place))
		return
	if watch.left_at == Vector3.INF:
		watch.left_at = place
		watch.times_out += 1
	watch.farthest_out_m = maxf(watch.farthest_out_m, plan_distance(place, watch.left_at))
	watch.highest_out_m = maxf(watch.highest_out_m, ground_below(place + Vector3.UP * 0.1) - WaterSystem.get_height())
	if WaterSystem.get_state() != DROUGHT and not WaterSystem.is_moving():
		watch.was_out_in_higher_water = true


## She is noticed on the platform and leaves over the upper walkway, where she could neither hide
## nor step aside. He may come up the stairs, but no farther.
func test_a_guard_who_hunts_does_not_follow_her_into_zone_7() -> void:
	(player.get_node("Condition") as PlayerCondition).free()
	await set_water(DROUGHT)
	var guard: MasonGuard = level.get_node("Enemies/GuardPlatform")
	var lamp: PlayerLamp = player.get_node("Camera/Lamp")
	lamp.set_charge_s(BALANCE.lamp_charge_s)
	lamp.set_switched_on(true)
	player.place_at(Vector3(4.6, PLATFORM_Y, -86.0))
	var outside: PackedStringArray = []
	var is_on_stairs: Array[bool] = [false]
	var look: Callable = func() -> void:
		if not is_where_he_may_be(guard.global_position, guard) and outside.is_empty():
			outside.append("%.1v" % guard.global_position)
		is_on_stairs[0] = is_on_stairs[0] or Zone.number_at(get_tree(), guard.global_position) == 0
	get_tree().physics_frame.connect(look)
	var route: Array[WalkStep] = [
		WalkStep.wait_until(func() -> bool: return guard.get_state() == Enemy.State.ATTACK, 60.0),
		WalkStep.to(Vector3(4.1, PLATFORM_Y, -77.2)),
		WalkStep.to(Vector3(4.1, MIDDLE_TIER_Y, -71.0)),
		WalkStep.to(Vector3(2.7, MIDDLE_TIER_Y, -67.5)),
		WalkStep.to(Vector3(2.7, MIDDLE_TIER_Y, -40.0)),
		WalkStep.wait(BALANCE.enemy_lose_s + BALANCE.enemy_search_s + 5.0)]
	var result: WalkResult = await walker.walk(route)
	get_tree().physics_frame.disconnect(look)
	assert_true(result.is_ok(), result.describe())
	assert_eq(outside, PackedStringArray(), "he does not come into zone 7")
	assert_true(is_on_stairs[0], "he comes up the stairs")
	assert_eq(guard.get_state(), Enemy.State.IDLE, "he goes his rounds again")


## The other end of zone 5: the rungs lead to a corridor that belongs to no zone.
func test_a_guard_who_hunts_does_not_follow_her_over_the_rungs_to_the_hall() -> void:
	(player.get_node("Condition") as PlayerCondition).free()
	await set_water(DROUGHT)
	var guard: MasonGuard = level.get_node("Enemies/GuardPassage")
	guard.global_position = Vector3(1.05, BED_Y, -42.0)
	guard.rotation.y = PI
	var lamp: PlayerLamp = player.get_node("Camera/Lamp")
	lamp.set_charge_s(BALANCE.lamp_charge_s)
	lamp.set_switched_on(true)
	player.place_at(Vector3(0.1, BED_Y, -33.0))
	var outside: PackedStringArray = []
	var nearest_m: Array[float] = [INF]
	var look: Callable = func() -> void:
		nearest_m[0] = minf(nearest_m[0], plan_distance(guard.global_position, PASSAGE_RUNGS))
		if not is_where_he_may_be(guard.global_position, guard) and outside.is_empty():
			outside.append("%.1v" % guard.global_position)
	get_tree().physics_frame.connect(look)
	var route: Array[WalkStep] = [
		WalkStep.wait_until(func() -> bool: return guard.get_state() == Enemy.State.ATTACK, 5.0)]
	route.append_array(passage_to_hall_end(-33.0))
	route.append(WalkStep.to(Vector3(-4.0, 3.1, -28.0)))
	route.append(WalkStep.wait(BALANCE.enemy_lose_s))
	var result: WalkResult = await walker.walk(route)
	get_tree().physics_frame.disconnect(look)
	assert_true(result.is_ok(), result.describe())
	assert_lt(nearest_m[0], 3.0, "he runs after her to the rungs")
	assert_eq(outside, PackedStringArray(), "and stays below")


# Their lanterns


## The renderer lights a mesh with at most 8 omni lights, by boxes, and leaves out the rest. The
## guards carry lanterns, so the numbers change while they go their rounds. The water has a
## shader that finds its lamps itself.
func test_no_wall_behind_the_brickwork_gets_more_lamps_than_the_renderer_can_show() -> void:
	var walls: Array[MeshInstance3D] = []
	for zone: Zone in get_tree().get_nodes_in_group(Zone.GROUP):
		if zone.number >= 5:
			for node: Node in zone.find_children("*", "MeshInstance3D", true, false):
				if (node as MeshInstance3D).mesh != null and (node as MeshInstance3D).is_visible_in_tree():
					walls.append(node)
	assert_gt(walls.size(), 100)
	var most: Dictionary[String, int] = {}
	for state: WaterSystem.State in [DROUGHT, WORKING, SURGE] as Array[WaterSystem.State]:
		await set_water(state)
		for second: int in 45:
			await ticks(60)
			count_lamps(walls, most)
	assert_eq(most, {} as Dictionary[String, int], "meshes with more than 8")
	# When the dam has cracked, all three run up the stairs, one behind the other, and she sees it. She has rung the
	# bell as early as she can, and Ostap goes out with his lantern as well.
	await set_water(DROUGHT)
	QuestState.begin_stage(5)
	for index: int in 3:
		guards()[index].global_position = Vector3(4.1, PLATFORM_Y, -80.0 - index)
	var last: MasonGuard = guards()[2]
	var way_m: float = 0.0
	while not last.is_gone() and way_m < 100.0:
		for tick: int in 15:
			player.place_at(last.global_position + last.global_basis.z)
			await get_tree().physics_frame
		way_m += BALANCE.guard_run_m_s * 15.0 * TICK_S
		if QuestState.get_choice().is_empty() and way_m >= BALANCE.guard_run_m_s * RINGS_EARLIEST_S:
			QuestState.choose(QuestState.TRUTH)
		# The water takes the walls of the hut.
		walls.assign(walls.filter(func(wall: Variant) -> bool: return is_instance_valid(wall)))
		count_lamps(walls, most)
	assert_between(way_m, 40.0, 70.0, "they ran along the whole walkway")
	assert_eq(most, {} as Dictionary[String, int], "meshes with more than 8 while they flee")


## So long after the crack somebody who runs from the gangway can have her hand at the handle.
const RINGS_EARLIEST_S: float = 4.0


## Notes the walls that more than 8 lamps reach now, and how many it are at most.
func count_lamps(walls: Array[MeshInstance3D], most: Dictionary[String, int]) -> void:
	var lamps: Array[AABB] = []
	for node: Node in level.find_children("*", "OmniLight3D", true, false):
		var light: OmniLight3D = node as OmniLight3D
		if light.is_visible_in_tree():
			lamps.append(AABB(light.global_position, Vector3.ZERO).grow(light.omni_range))
	for wall: MeshInstance3D in walls:
		var box: AABB = wall.global_transform * wall.get_aabb()
		var count: int = 0
		for lamp: AABB in lamps:
			count += int(lamp.intersects(box))
		if count > 8:
			most[String(wall.get_parent().name)] = maxi(most.get(String(wall.get_parent().name), 0), count)


# After a hit and after a failure


func test_a_wounded_guard_goes_to_his_refuge_and_stays_there() -> void:
	await set_water(DROUGHT)
	await ticks(600)
	for guard: MasonGuard in guards():
		(guard.get_node("Target") as Target).hit(guard.global_position)
	await ticks(roundi(30.0 / TICK_S))
	QuestState.checkpoint_restored.emit(4, Transform3D(Basis.IDENTITY, Vector3(0.0, BED_Y, -28.0)))
	await ticks(60)
	for guard: MasonGuard in guards():
		assert_eq(guard.get_state(), Enemy.State.RETREAT)
		assert_almost_eq(guard.global_position, guard.refuge.global_position, Vector3.ONE * 0.1, guard.name)


## The places from level/checkpoints.tscn, in every state in which each of them counts. A failure
## finds everybody somewhere on their ways and brings them back to where they began. Then she
## looks around with her lamp on, and after that waits in the dark while they go their rounds.
## Nobody notices her.
func test_after_a_failure_everybody_is_back_and_she_has_time_to_look_around() -> void:
	var stages: Array[int] = []
	for node: Node in level.get_node("Checkpoints").get_children():
		var checkpoint: Checkpoint = node as Checkpoint
		if not checkpoint.after_choice.is_empty():
			# The guards have fled then. The feelers are in the test of the flooded hall.
			continue
		stages.append(checkpoint.stage)
		for state: WaterSystem.State in [DROUGHT, WORKING, SURGE] as Array[WaterSystem.State]:
			if checkpoint.is_open_in(state):
				await check_return_place(checkpoint, state)
	assert_eq(stages, [2, 3, 4, 4, 4, 5] as Array[int], "the two on the way through stage 4 too")


func check_return_place(checkpoint: Checkpoint, state: WaterSystem.State) -> void:
	var title: String = "stage %d, step %d, %s" % [checkpoint.stage, checkpoint.step, WaterSystem.State.keys()[state]]
	await set_water(state)
	QuestState.set_checkpoint(checkpoint.stage, checkpoint.get_place())
	for step: int in 16:
		NoiseBus.emit_noise(Vector3(0.0, BED_Y, -60.0 - step), 14.0, &"player_run")
		await ticks(60)
	var lamp: PlayerLamp = player.get_node("Camera/Lamp")
	lamp.set_switched_on(true)
	lamp.set_charge_s(BALANCE.lamp_charge_s)
	QuestState.report_failure(&"hits")
	await ticks(1)
	assert_lt(plan_distance(player.global_position, checkpoint.get_place().origin), 0.1, title)
	var beginnings: Dictionary[StringName, Vector3] = read_beginnings()
	for enemy: Enemy in enemies():
		var guard: MasonGuard = enemy as MasonGuard
		var beginning: Vector3 = beginnings[enemy.name]
		if guard != null and beginning.y < WaterSystem.get_height():
			beginning = guard.high_ground.global_position
		# A feeler goes up and down with the water.
		assert_lt(plan_distance(enemy.global_position, beginning), 0.1, "%s, %s is back" % [title, enemy.name])
		assert_eq(enemy.get_state(), Enemy.State.IDLE, "%s, %s" % [title, enemy.name])
		var distance: float = enemy.global_position.distance_to(player.global_position)
		if guard == null:
			assert_false(
				(enemy as Feeler).would_hear(player.global_position, BALANCE.crank_noise_radius_m),
				"%s, %s does not hear her crank" % [title, enemy.name])
		elif checkpoint.stage != QuestState.LAST_STAGE:
			# In the last stage the guards run away and look for nobody, see test_level_guards_flee.gd.
			assert_gt(distance, BALANCE.guard_sees_walking_m, "%s, %s does not see her walk" % [title, enemy.name])
	await look_around(title + ", with the lamp on", LOOKS_AROUND_S)
	lamp.set_switched_on(false)
	await look_around(title + ", in the dark", WAITS_S)


## Where each enemy stands in its scene.
func read_beginnings() -> Dictionary[StringName, Vector3]:
	var scene: Node3D = (load("res://actors/enemies.tscn") as PackedScene).instantiate()
	var places: Dictionary[StringName, Vector3] = {}
	for node: Node in scene.get_children():
		if node is Enemy:
			places[node.name] = (node as Enemy).position
	scene.free()
	return places


## After the choice the sluice hall fills far above the rest of the level. She is on the
## platform and swims over it at last, and they hear her all the time. On her way to Ostap those of
## the settling chamber have come out of their drains.
func test_in_the_flooded_sluice_hall_feelers_keep_to_its_water_and_attack_one_at_a_time() -> void:
	(player.get_node("Condition") as PlayerCondition).free()
	level.get_node("Story").free()
	await set_water(DROUGHT)
	await let_all_show_themselves()
	QuestState.begin_stage(5)
	await ticks(roundi(0.5 * BALANCE.choice_time_s / TICK_S))
	assert_true(QuestState.choose(QuestState.TRUTH))
	var hall: Array[AABB] = WaterSystem.get_sluice_rooms()
	var closed: Array[AABB] = FeelerBounds.find(get_tree(), FeelerBounds.Kind.KEEPS_OUT)
	var at_surface: Dictionary[StringName, bool] = {}
	var wrong: Dictionary[String, bool] = {}
	for part: int in roundi((BALANCE.sluice_flood_full_s + 20.0) / (6.0 * TICK_S)):
		var water_y: float = WaterSystem.get_sluice_height()
		player.place_at(Vector3(4.1, maxf(PLATFORM_Y, water_y - 1.0), -86.5))
		if part % 5 == 0:
			NoiseBus.emit_noise(player.global_position, BALANCE.wade_noise_radius_m, &"player_water")
		await ticks(6)
		var attackers: int = 0
		for feeler: Feeler in feelers():
			var place: Vector3 = feeler.global_position
			var is_in_hall: bool = hall.any(func(room: AABB) -> bool: return room.has_point(place))
			if is_in_hall != (feeler.zone == 6) or FeelerBounds.holds(closed, place):
				wrong["%s is at %.1v" % [feeler.name, place]] = true
			if place.y > WaterSystem.get_height_at(place) + 0.02 and feeler.get_strike() != Enemy.Strike.LEAP:
				wrong["%s is above the water" % feeler.name] = true
			if feeler.is_ashore():
				wrong["%s has left the water" % feeler.name] = true
			if feeler.zone == 6:
				attackers += int(feeler.get_state() == Enemy.State.ATTACK)
				if water_y >= BALANCE.sluice_flood_full_m and water_y - place.y < 1.0:
					at_surface[feeler.name] = true
		if attackers > 1:
			wrong["%d attack at the same time" % attackers] = true
	assert_eq(WaterSystem.get_sluice_height(), BALANCE.sluice_flood_full_m)
	assert_eq(wrong.keys(), [])
	assert_eq(at_surface.size(), feelers().filter(func(feeler: Feeler) -> bool: return feeler.zone == 6).size(),
		"all of them have come up with the water")
	# To the landing of the stairs she comes back after a failure, and to the tunnel after the silence.
	var hits: Array[Vector3] = []
	(player.get_node("Target") as Target).was_hit.connect(func(from: Vector3) -> void: hits.append(from))
	for checkpoint: String in ["StairLanding", "TunnelBeginning"] as Array[String]:
		player.place_at((level.get_node("Checkpoints/%s/Place" % checkpoint) as Marker3D).global_position)
		for part: int in 40:
			NoiseBus.emit_noise(player.global_position, BALANCE.step_noise_radius_m, &"player_step")
			await ticks(roundi(0.5 / TICK_S))
		assert_eq(hits, [] as Array[Vector3], "no feeler reaches her at %s" % checkpoint)


## A loaded game sets the water first and then makes the level. The save says nothing of the feelers,
## so those that live in drains wait there again.
func test_in_a_loaded_game_all_feelers_are_in_their_water() -> void:
	# It goes on looking for the lamps of the level that is gone.
	player.get_node("Camera/Lamp").set_physics_process(false)
	for state: WaterSystem.State in [DROUGHT, WORKING, SURGE] as Array[WaterSystem.State]:
		level.free()
		WaterSystem.set_state_immediately(state)
		level = add_child_autofree(LEVEL.instantiate())
		player.place_at(START)
		await ticks(60)
		assert_eq(feelers().size(), FEELERS)
		for feeler: FeelerInDrain in feelers_in_drains():
			assert_true(feeler.is_hidden(), "nobody has seen %s, state %d" % [feeler.name, state])
		for feeler: Feeler in feelers():
			var title: String = "%s, state %d" % [feeler.name, state]
			assert_eq(feeler.get_state(), Enemy.State.IDLE, title)
			assert_false(feeler.is_ashore(), title)
			assert_eq(feeler.is_lurking(), feeler.waits_for != null and state == DROUGHT, title)
			if not feeler.is_hidden():
				assert_gte(depth_at(feeler.global_position), BALANCE.feeler_depth_m, title)


func look_around(title: String, seconds: float) -> void:
	var nearest: float = INF
	var noticed: PackedStringArray = []
	var everybody: Array[Enemy] = enemies()
	for tick: int in roundi(seconds / TICK_S):
		await get_tree().physics_frame
		player.turn_to(tick * 0.01)
		for enemy: Enemy in everybody:
			nearest = minf(nearest, enemy.global_position.distance_to(player.global_position))
			# The bell drives the feelers into their refuges, which is no sign that they noticed her.
			if enemy.get_state() in [Enemy.State.SEARCH, Enemy.State.ATTACK] and noticed.is_empty():
				noticed.append("%s after %.1f s at %.1v" % [enemy.name, tick * TICK_S, enemy.global_position])
	gut.p("%s: nobody nearer than %.1f m" % [title, nearest])
	assert_eq(noticed, PackedStringArray(), title)


# When the level has ended


## A feeler hunts her, and the guards run, when the final shot begins. The bell, a noise, a blow
## and the water of the final shot wake nobody up any more.
func test_after_the_end_nobody_attacks_and_nobody_makes_a_sound() -> void:
	# It would show its shots and open the credits.
	level.get_node("Ending").free()
	await set_water(DROUGHT)
	QuestState.set_checkpoint(4, Transform3D(Basis.IDENTITY, START))
	# As if she had met the first one already: until then the others are deaf.
	for feeler: Feeler in feelers():
		feeler.waits_for = null
	player.place_at(Vector3(1.15, BED_Y, -39.0))
	await ticks(40)
	var is_about_to_strike: Callable = func(feeler: Feeler) -> bool: return feeler.get_strike() == Enemy.Strike.WINDUP
	for times: int in 60:
		NoiseBus.emit_noise(player.global_position, 4.0, &"player_step")
		await ticks(6)
		if feelers().any(is_about_to_strike):
			break
	assert_true(feelers().any(is_about_to_strike), "one is about to strike")
	QuestState.begin_stage(5)
	QuestState.choose(QuestState.TRUTH)
	var everybody: Array[Enemy] = enemies()
	assert_eq(everybody.size(), FEELERS + GUARDS)
	assert_gt(count_sounds(), 0)
	var struck: Array[bool] = []
	for enemy: Enemy in everybody:
		enemy.strike_fell.connect(func(_has_struck: bool) -> void: struck.append(true))
	QuestState.end_level()
	assert_eq(count_sounds(), 0, "it is quiet at once")
	WaterSystem.set_state_immediately(WORKING)
	var places: Array[Vector3] = []
	for enemy: Enemy in everybody:
		places.append(enemy.global_position)
	for times: int in 100:
		NoiseBus.emit_noise(player.global_position, 14.0, &"player_run")
		(everybody[times % everybody.size()].get_node("Target") as Target).hit(player.global_position)
		if times == 50:
			QuestState.ring_bell()
		await ticks(6)
		if count_sounds() > 0:
			break
	assert_eq(count_sounds(), 0, "and stays so")
	assert_eq(struck, [] as Array[bool], "nobody strikes")
	for index: int in everybody.size():
		assert_eq(everybody[index].global_position, places[index], "%s keeps still" % everybody[index].name)


func count_sounds() -> int:
	var count: int = 0
	for node: Node in level.get_node("Enemies").find_children("*", "AudioStreamPlayer3D", true, false):
		count += int((node as AudioStreamPlayer3D).playing)
	return count


# Helpers


func enemies() -> Array[Enemy]:
	var found: Array[Enemy] = []
	for node: Node in get_tree().get_nodes_in_group(Enemy.GROUP):
		found.append(node as Enemy)
	return found


func feelers() -> Array[Feeler]:
	var found: Array[Feeler] = []
	for enemy: Enemy in enemies():
		if enemy is Feeler:
			found.append(enemy as Feeler)
	return found


func guards() -> Array[MasonGuard]:
	var found: Array[MasonGuard] = []
	for enemy: Enemy in enemies():
		if enemy is MasonGuard:
			found.append(enemy as MasonGuard)
	return found


func feelers_in_drains() -> Array[FeelerInDrain]:
	var found: Array[FeelerInDrain] = []
	for enemy: Enemy in enemies():
		if enemy is FeelerInDrain:
			found.append(enemy as FeelerInDrain)
	return found


## Those whose floors a surge takes, the machine chamber and the bed.
func guards_of_the_low_floors() -> Array[MasonGuard]:
	return [level.get_node("Enemies/GuardPassage"), level.get_node("Enemies/GuardChannel")]


## Whether his feet are as deep below the surface as those of a swimmer, also on rungs.
func swims(guard: MasonGuard) -> bool:
	return WaterSystem.get_height() - guard.global_position.y > SWIMS_FROM_M


## Where it begins, goes and hides. The one in the drain begins before the mouth.
func places_of(enemy: Enemy) -> Array[Vector3]:
	var places: Array[Vector3] = [enemy.global_position, enemy.refuge.global_position]
	if enemy is Feeler:
		# Those that lie in wait are deeper than the mesh.
		places[0].y = WaterSystem.get_height() - Feeler.HANGS_M
	var in_drain: FeelerInDrain = enemy as FeelerInDrain
	if in_drain != null:
		places[0] = in_drain.mouth.global_position - in_drain.mouth.global_basis.z * FeelerInDrain.WAITS_AT_M
	for place: Marker3D in enemy.route:
		places.append(place.global_position)
	return places


func set_water(state: WaterSystem.State) -> void:
	WaterSystem.set_state_immediately(state)
	await ticks(5)


func ticks(count: int) -> void:
	for tick: int in count:
		await get_tree().physics_frame


## She stands before the drain without a sound until the feeler has reared up before her and swims on.
## It waits as long as the bell of the level rings.
func let_show_itself(feeler: FeelerInDrain) -> void:
	player.place_at(BEFORE_DRAINS[feeler.name])
	for tick: int in 300 + roundi(BALANCE.bell_mask_s / TICK_S):
		await ticks(1)
		if feeler.is_rearing_up():
			break
	assert_true(feeler.is_rearing_up(), "%s rears up before her" % feeler.name)
	player.place_at(START)
	await ticks(roundi(BALANCE.feeler_ambush_s / TICK_S) + 5)
	assert_false(feeler.is_rearing_up())


func let_all_show_themselves() -> void:
	for feeler: FeelerInDrain in feelers_in_drains():
		await let_show_itself(feeler)


## A place 2 m before a guard, as soon as he comes to where nothing stands between him and it. In
## the machine chamber he often stands right before a wall.
func find_place_before(guard: MasonGuard) -> Vector3:
	for tick: int in roundi(60.0 / TICK_S):
		var place: Vector3 = guard.global_position + guard.get_gaze() * 2.0
		if absf(ground_below(place + Vector3.UP) - guard.global_position.y) < 0.1 and is_free_for_her(guard, place):
			return place
		await ticks(1)
	fail_test("%s never has free ground before him" % guard.name)
	return START


## Whether she has room at a place, and nothing is between it and the eyes of the guard.
func is_free_for_her(guard: MasonGuard, place: Vector3) -> bool:
	for height: float in [0.5, 1.0, 1.6]:
		for aside: Vector3 in [Vector3.ZERO, Vector3(0.4, 0.0, 0.0), Vector3(-0.4, 0.0, 0.0), Vector3(0.0, 0.0, 0.4), Vector3(0.0, 0.0, -0.4)] as Array[Vector3]:
			if is_solid(place + aside + Vector3.UP * height):
				return false
	return level.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(guard.get_eyes(), place + Vector3.UP, SOLID_LAYERS)).is_empty()


## In zones 5 and 6, and a guard who hunts also on the stairs that lead up from there.
func is_where_he_may_be(place: Vector3, enemy: Enemy) -> bool:
	if Zone.number_at(get_tree(), place) in [5, 6]:
		return true
	return enemy is MasonGuard and STAIRS_TO_WALKWAY.any(
		func(stairs: AABB) -> bool: return stairs.grow(0.05).has_point(place))


## The water over the ground at a place, or 0 where it is dry.
func depth_at(place: Vector3) -> float:
	return maxf(WaterSystem.get_height() - ground_below(place + Vector3.UP * 0.1), 0.0)


func ground_below(place: Vector3) -> float:
	var hit: Dictionary = level.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(place, place + Vector3.DOWN * 20.0, SOLID_LAYERS))
	return -INF if hit.is_empty() else (hit["position"] as Vector3).y


func is_solid(place: Vector3) -> bool:
	var query: PhysicsPointQueryParameters3D = PhysicsPointQueryParameters3D.new()
	query.position = place
	query.collision_mask = SOLID_LAYERS
	return not level.get_world_3d().direct_space_state.intersect_point(query, 1).is_empty()


func plan_distance(one: Vector3, other: Vector3) -> float:
	return Vector2(one.x - other.x, one.z - other.z).length()
