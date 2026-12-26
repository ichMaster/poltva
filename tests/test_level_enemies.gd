extends LevelWalkTest
## Criteria 2.2 and 2.5 of phase 2 at the real places of the level: where the enemies are, what
## they do there in every state of the water, and that nobody waits for the player at the places
## to which she returns after a failure.

const TICK_S: float = WalkClock.STEP_S
const SOLID_LAYERS: int = 3
const DEEP: int = LevelNavigation.DEEP
const WALK: int = LevelNavigation.WALK
## The least distance between two places that are not the same.
const APART_M: float = 1.0
## Where the player turns up during the long patrol: the places of LevelWalkTest.PASSAGE and these.
const SLUICE_PLACES: Array[Vector3] = [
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


func test_there_are_four_feelers_and_three_guards_with_places_of_their_own() -> void:
	assert_eq(feelers().size(), 4)
	assert_eq(guards().size(), 3)
	assert_eq(enemies().size(), 7)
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


func test_the_places_of_feelers_are_in_pools_that_the_drought_leaves() -> void:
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


## The level begins at the working level, when the bed is under water.
func test_the_guards_of_the_bed_wait_above_the_water_and_come_down_with_the_drought() -> void:
	var on_bed: Dictionary[MasonGuard, Array] = {}
	await set_water(DROUGHT)
	for guard: MasonGuard in guards():
		if guard.global_position.y < 0.0:
			on_bed[guard] = guard.route
	assert_eq(on_bed.size(), 2)
	await set_water(WORKING)
	# Where she neither drowns nor disturbs them.
	player.place_at(START)
	for guard: MasonGuard in on_bed:
		assert_almost_eq(guard.global_position, guard.high_ground.global_position, Vector3.ONE * 0.1, guard.name)
	WaterSystem.request_state(DROUGHT)
	await check_way_down(BALANCE.water_transition_s + 80.0)


## When the water has come to rest they set out at once, and by then the way has to be the one of
## the drought. The one of the surge leads over the edge of the platform and on over the surface.
func test_the_guards_of_the_bed_come_down_from_a_surge_on_foot_too() -> void:
	player.place_at(START)
	await set_water(SURGE)
	WaterSystem.request_state(DROUGHT)
	# Only the last second of the fall matters here.
	WaterSystem.advance(BALANCE.water_transition_s - 1.0)
	await check_way_down(80.0)


## The two climb down the rungs and come to every place of their rounds. Ends as soon as they have.
func check_way_down(limit_s: float) -> void:
	var watches: Array[Watch] = []
	var to_see: Dictionary[Marker3D, String] = {}
	for guard: MasonGuard in guards_of_the_bed():
		assert_almost_eq(guard.global_position, guard.high_ground.global_position, Vector3.ONE * 0.1, guard.name)
		watches.append(Watch.new(guard))
		for place: Node in level.get_node("Enemies/Places/" + guard.name).get_children():
			if place.name.begins_with("Route"):
				to_see[place as Marker3D] = "%s of %s" % [place.name, guard.name]
	assert_eq(to_see.size(), 7)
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


## They stand right before the pool, which is 1.1 m deep in the drought. The shortest way up leads
## through it, and there the rising water catches them.
func test_guards_whom_a_surge_catches_in_the_pool_swim_for_a_moment_and_get_out() -> void:
	player.place_at(START)
	await set_water(DROUGHT)
	var places: Array[Vector3] = [Vector3(0.0, BED_Y, -79.5), Vector3(1.0, BED_Y, -81.5)]
	var swum_s: Dictionary[MasonGuard, float] = {}
	for guard: MasonGuard in guards_of_the_bed():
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
		assert_almost_eq(guard.global_position.y, PLATFORM_Y, 0.1, "%s is on the platform" % guard.name)
		assert_lt(swum_s[guard], 3.0, "%s swims for a moment only" % guard.name)


# What each of them does


## A noise that only this one hears, a second one after the time to notice her, and the bell. She
## is in the hall, because the bell calls her while she is in the tunnel.
func test_every_feeler_searches_attacks_hides_from_the_bell_and_comes_back() -> void:
	await set_water(DROUGHT)
	player.place_at(END_BRIDGE)
	while NoiseBus.is_masked():
		await ticks(1)
	var seen: Dictionary[Feeler, Array] = {}
	for feeler: Feeler in feelers():
		seen[feeler] = []
		feeler.state_changed.connect(func(state: Enemy.State) -> void: seen[feeler].append(state))
	for times: int in 2:
		for feeler: Feeler in seen:
			NoiseBus.emit_noise(feeler.global_position, 0.5, &"player_step")
		await ticks(roundi((BALANCE.enemy_notice_s + 0.2) / TICK_S))
	QuestState.ring_bell()
	await ticks(roundi((BALANCE.bell_mask_s - 0.2) / TICK_S))
	for feeler: Feeler in seen:
		assert_eq(feeler.get_state(), Enemy.State.RETREAT, "%s hides as long as the bell rings" % feeler.name)
		assert_lt(plan_distance(feeler.global_position, feeler.refuge.global_position), 0.1, "%s is in its refuge" % feeler.name)
	await ticks(30)
	assert_eq(seen.size(), 4)
	for feeler: Feeler in seen:
		assert_eq(
			seen[feeler], [Enemy.State.SEARCH, Enemy.State.ATTACK, Enemy.State.RETREAT, Enemy.State.IDLE], feeler.name)


## She stands still in the dark, 2 m before one of them, so that no other one sees her.
func test_every_guard_searches_attacks_and_goes_back_to_his_rounds() -> void:
	(player.get_node("Condition") as PlayerCondition).free()
	await set_water(DROUGHT)
	var seen: Dictionary[MasonGuard, Array] = {}
	for guard: MasonGuard in guards():
		seen[guard] = []
		guard.state_changed.connect(func(state: Enemy.State) -> void: seen[guard].append(state))
	assert_eq(seen.size(), 3)
	for guard: MasonGuard in seen:
		player.place_at(guard.global_position + guard.get_gaze() * 2.0)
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


func test_steps_are_heard_at_the_first_pool_from_4_metres() -> void:
	await set_water(DROUGHT)
	await check_hearing(
		"FeelerPoolA", Vector3(-0.4, -1.5, -37.9), BALANCE.step_noise_radius_m, &"player_step",
		Vector3(0.1, BED_Y, -30.0), [WalkStep.to(Vector3(0.1, BED_Y, -35.4))])


func test_crouched_steps_are_heard_beside_the_first_pool_from_one_and_a_half() -> void:
	await set_water(DROUGHT)
	await check_hearing(
		"FeelerPoolA", Vector3(0.1, -1.5, -39.0), BALANCE.crouch_noise_radius_m, &"player_step",
		Vector3(1.1, BED_Y, -43.6), [WalkStep.crouch_to(Vector3(1.1, BED_Y, -39.2))])


func test_running_is_heard_at_the_second_pool_from_10_metres() -> void:
	await set_water(DROUGHT)
	await check_hearing(
		"FeelerPoolB", Vector3(0.5, -1.5, -57.8), BALANCE.run_noise_radius_m, &"player_run",
		Vector3(0.0, BED_Y, -43.6), [WalkStep.run_to(Vector3(0.0, BED_Y, -50.5))])


func test_wading_is_heard_in_the_sluice_hall_from_14_metres() -> void:
	await set_water(WORKING)
	await check_hearing(
		"FeelerSluiceNearDryWay", Vector3(0.0, -1.5, -85.0), BALANCE.wade_noise_radius_m, &"player_water",
		Vector3(0.0, BED_Y, -66.5), [WalkStep.to(Vector3(0.0, BED_Y, -73.0)).at_any_height()])


## One feeler, held at one place, and nobody else. She comes nearer with real keys. The first
## noise within the radius is the one that it hears, and every one before was farther away.
func check_hearing(
	feeler_name: String, place: Vector3, radius: float, source: StringName, from: Vector3, route: Array[WalkStep]
) -> void:
	var feeler: Feeler = level.get_node("Enemies/" + feeler_name)
	for enemy: Enemy in enemies():
		if enemy != feeler:
			enemy.free()
	var marker: Marker3D = Marker3D.new()
	level.add_child(marker)
	marker.global_position = place
	feeler.route = [marker] as Array[Marker3D]
	feeler.global_position = Vector3(place.x, feeler.global_position.y, place.z)
	while NoiseBus.is_masked():
		await ticks(1)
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
	assert_lt(distances[first], radius, "it hears this one from inside of the radius")
	assert_gt(distances[first - 1], radius, "and not the one before, from outside")
	assert_lt(distances[first - 1] - distances[first], 1.3, "one step lies between them")


# The long patrol


## All six changes of the water, a bell in every state, and a player who turns up everywhere,
## with her lamp on or making noise. Her hits do not count, so that the patrol goes on.
## Whom she meets depends on chance, so here is only what holds whatever happens.
func test_in_five_minutes_of_patrol_nobody_gets_where_he_must_not_be() -> void:
	(player.get_node("Condition") as PlayerCondition).free()
	var lamp: PlayerLamp = player.get_node("Camera/Lamp")
	await set_water(DROUGHT)
	var states: Array[WaterSystem.State] = [SURGE, WORKING, DROUGHT, WORKING, SURGE, DROUGHT]
	var places: Array[Vector3] = PASSAGE + SLUICE_PLACES
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 11
	var watches: Array[Watch] = []
	for enemy: Enemy in enemies():
		watches.append(Watch.new(enemy))
	var first_s: float = 60.0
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
			look_at_enemy(watch)
	for watch: Watch in watches:
		gut.p(watch.describe())
		var who: String = watch.enemy.name
		assert_true(watch.wrong_places.is_empty(), "%s stays where he may be, but was at %s" % [who, watch.wrong_places])
		assert_gt(watch.way_m, 60.0, "%s was on the move" % who)
		if watch.enemy is Feeler:
			assert_gt(watch.shallowest_m, BALANCE.feeler_depth_m - 0.02, "%s never leaves the water" % who)
		else:
			assert_eq(watch.swims_at, "", "%s swims only while the water rises" % who)
			assert_eq(watch.in_solid, "", "%s is never inside of something" % who)
			assert_lt(watch.longest_above_ground_s, 4.0, "%s is above the ground only on rungs" % who)
			assert_lt(watch.longest_fall_m, POOL_EDGE_M, "%s never falls from the platform" % who)
			assert_lt(watch.longest_stand_s, 8.0, "%s goes on along his route" % who)


## One of the places at which nobody is. She never stands inside of an enemy in the game: neither
## of them can walk through the other.
func choose_free_place(places: Array[Vector3], random: RandomNumberGenerator) -> Vector3:
	var place: Vector3 = places[random.randi() % places.size()]
	while enemies().any(func(enemy: Enemy) -> bool: return enemy.global_position.distance_to(place) < APART_M):
		place = places[random.randi() % places.size()]
	return place


## What was seen of one enemy so far.
class Watch:
	var enemy: Enemy
	var before: Vector3
	var is_first: bool = true
	var way_m: float = 0.0
	var wrong_places: PackedStringArray = []
	## The least depth of the water at the place of a feeler, and the greatest one above the feet.
	var shallowest_m: float = INF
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
			return "%s: %.0f m, water %.2f to %.2f m" % [enemy.name, way_m, shallowest_m, deepest_m]
		return "%s: %.0f m, water up to %.2f m, above the ground %.1f s, fell %.1f m, stood %.1f s" % [
			enemy.name, way_m, deepest_m, longest_above_ground_s, longest_fall_m, longest_stand_s]


func look_at_enemy(watch: Watch) -> void:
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
		watch.shallowest_m = minf(watch.shallowest_m, depth_at(place))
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
	guard.global_position = Vector3(0.1, BED_Y, -46.0)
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
	# When the dam has cracked, all three run up the stairs, one behind the other, and she sees it.
	await set_water(DROUGHT)
	QuestState.begin_stage(5)
	QuestState.choose(QuestState.TRUTH)
	for index: int in 3:
		guards()[index].global_position = Vector3(4.1, PLATFORM_Y, -80.0 - index)
	var last: MasonGuard = guards()[2]
	var way_m: float = 0.0
	while not last.is_gone() and way_m < 100.0:
		for tick: int in 15:
			player.place_at(last.global_position + last.global_basis.z)
			await get_tree().physics_frame
		way_m += BALANCE.guard_run_m_s * 15.0 * TICK_S
		count_lamps(walls, most)
	assert_between(way_m, 40.0, 70.0, "they ran along the whole walkway")
	assert_eq(most, {} as Dictionary[String, int], "meshes with more than 8 while they flee")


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
		stages.append(checkpoint.stage)
		for state: WaterSystem.State in [DROUGHT, WORKING, SURGE] as Array[WaterSystem.State]:
			if checkpoint.is_open_in(state):
				await check_return_place(checkpoint, state)
	assert_eq(stages, [2, 3, 4, 5] as Array[int])


func check_return_place(checkpoint: Checkpoint, state: WaterSystem.State) -> void:
	var title: String = "stage %d, %s" % [checkpoint.stage, WaterSystem.State.keys()[state]]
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
			assert_gt(distance, BALANCE.crank_noise_radius_m, "%s, %s does not hear her crank" % [title, enemy.name])
		else:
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
	player.place_at(Vector3(1.15, BED_Y, -39.0))
	await ticks(40)
	var feeler: Feeler = level.get_node("Enemies/FeelerPoolA")
	for times: int in 60:
		NoiseBus.emit_noise(player.global_position, 4.0, &"player_step")
		await ticks(6)
		if feeler.get_strike() == Enemy.Strike.WINDUP:
			break
	assert_eq(feeler.get_strike(), Enemy.Strike.WINDUP, "it is about to strike")
	QuestState.begin_stage(5)
	QuestState.choose(QuestState.TRUTH)
	var everybody: Array[Enemy] = enemies()
	assert_eq(everybody.size(), 7)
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
		(everybody[times % 7].get_node("Target") as Target).hit(player.global_position)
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


## Those who have to go up to the platform when the water rises.
func guards_of_the_bed() -> Array[MasonGuard]:
	return [level.get_node("Enemies/GuardPassage"), level.get_node("Enemies/GuardChannel")]


## Whether his feet are as deep below the surface as those of a swimmer, also on rungs.
func swims(guard: MasonGuard) -> bool:
	return WaterSystem.get_height() - guard.global_position.y > SWIMS_FROM_M


## Where it begins, goes and hides.
func places_of(enemy: Enemy) -> Array[Vector3]:
	var places: Array[Vector3] = [enemy.global_position, enemy.refuge.global_position]
	for place: Marker3D in enemy.route:
		places.append(place.global_position)
	return places


func set_water(state: WaterSystem.State) -> void:
	WaterSystem.set_state_immediately(state)
	await ticks(5)


func ticks(count: int) -> void:
	for tick: int in count:
		await get_tree().physics_frame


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
