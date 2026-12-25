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
	var seen: Dictionary[Marker3D, bool] = {}
	for tick: int in roundi((BALANCE.water_transition_s + 80.0) / TICK_S):
		await get_tree().physics_frame
		for guard: MasonGuard in on_bed:
			for place: Marker3D in on_bed[guard]:
				if guard.global_position.distance_to(place.global_position) < 0.2:
					seen[place] = true
	for guard: MasonGuard in on_bed:
		for place: Marker3D in on_bed[guard]:
			assert_true(seen.has(place), "%s has been at %s" % [guard.name, place.name])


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
			player.place_at(places[random.randi() % places.size()])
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
		assert_true(watch.wrong_zones.is_empty(), "%s stays in zones 5 and 6, but was at %s" % [who, watch.wrong_zones])
		assert_eq(watch.states.size(), 4 if watch.enemy is Feeler else 3, "%s has done everything there is to do" % who)
		assert_gt(watch.way_m, 60.0, "%s was on the move" % who)
		if watch.enemy is Feeler:
			assert_gt(watch.shallowest_m, BALANCE.feeler_depth_m - 0.02, "%s never leaves the water" % who)
		else:
			assert_lt(watch.deepest_m, BALANCE.swim_from_m, "%s never swims" % who)
			assert_eq(watch.in_solid, "", "%s is never inside of something" % who)
			assert_lt(watch.longest_above_ground_s, 4.0, "%s is above the ground only on rungs" % who)
			assert_lt(watch.longest_stand_s, 8.0, "%s goes on along his route" % who)


## What was seen of one enemy so far.
class Watch:
	var enemy: Enemy
	var before: Vector3
	var way_m: float = 0.0
	var states: Dictionary[Enemy.State, bool] = {}
	var wrong_zones: PackedStringArray = []
	## The depth of the water at its place: the least and the greatest.
	var shallowest_m: float = INF
	var deepest_m: float = 0.0
	var in_solid: String = ""
	var above_ground_s: float = 0.0
	var longest_above_ground_s: float = 0.0
	## Without moving, while nobody disturbs him and the water does not keep him up.
	var stand_s: float = 0.0
	var longest_stand_s: float = 0.0

	func _init(of: Enemy) -> void:
		enemy = of
		before = of.global_position

	func describe() -> String:
		return "%s: %.0f m, water %.2f to %.2f m, above the ground %.1f s, stood %.1f s" % [
			enemy.name, way_m, shallowest_m, deepest_m, longest_above_ground_s, longest_stand_s]


func look_at_enemy(watch: Watch) -> void:
	var enemy: Enemy = watch.enemy
	var place: Vector3 = enemy.global_position
	var moved_m: float = place.distance_to(watch.before)
	watch.before = place
	watch.way_m += moved_m
	watch.states[enemy.get_state()] = true
	if not is_in_their_zones(place) and watch.wrong_zones.size() < 5:
		watch.wrong_zones.append("%.2v" % place)
	var depth: float = depth_at(place)
	watch.shallowest_m = minf(watch.shallowest_m, depth)
	watch.deepest_m = maxf(watch.deepest_m, WaterSystem.get_height() - place.y)
	var guard: MasonGuard = enemy as MasonGuard
	if guard == null:
		return
	if watch.in_solid == "" and (is_solid(place + Vector3.UP * 0.6) or is_solid(place + Vector3.UP * 1.5)):
		watch.in_solid = "%.2v" % place
	var ground: float = ground_below(place + Vector3.UP * 0.5)
	watch.above_ground_s = watch.above_ground_s + TICK_S if absf(place.y - ground) > 0.1 else 0.0
	watch.longest_above_ground_s = maxf(watch.longest_above_ground_s, watch.above_ground_s)
	var may_stand: bool = guard.get_state() != Enemy.State.IDLE or place.distance_to(guard.high_ground.global_position) < 0.5
	watch.stand_s = 0.0 if moved_m > 0.001 or may_stand else watch.stand_s + TICK_S
	watch.longest_stand_s = maxf(watch.longest_stand_s, watch.stand_s)


## She is noticed on the platform and leaves over the upper walkway, where she could neither hide
## nor step aside. He may come up the stairs, which belong to no zone, but no farther.
func test_a_guard_who_hunts_does_not_follow_her_into_zone_7() -> void:
	(player.get_node("Condition") as PlayerCondition).free()
	await set_water(DROUGHT)
	var guard: MasonGuard = level.get_node("Enemies/GuardPlatform")
	var lamp: PlayerLamp = player.get_node("Camera/Lamp")
	lamp.set_charge_s(BALANCE.lamp_charge_s)
	lamp.set_switched_on(true)
	player.place_at(Vector3(4.6, PLATFORM_Y, -86.0))
	var outside: PackedStringArray = []
	var look: Callable = func() -> void:
		if Zone.number_at(get_tree(), guard.global_position) not in [0, 6] and outside.is_empty():
			outside.append("%.1v" % guard.global_position)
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
	assert_eq(guard.get_state(), Enemy.State.IDLE, "he goes his rounds again")


# Their lanterns


## The renderer lights a mesh with at most 8 omni lights, by boxes, and leaves out the rest. The
## guards carry lanterns, so the numbers change while they go their rounds. The water has a
## shader that finds its lamps itself.
func test_no_wall_behind_the_brickwork_gets_more_lamps_than_the_renderer_can_show() -> void:
	var walls: Array[MeshInstance3D] = []
	for node: Node in level.find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = node as MeshInstance3D
		if mesh.get_parent() is Block and mesh.global_position.z < -25.0:
			walls.append(mesh)
	assert_gt(walls.size(), 100)
	var most: Dictionary[String, int] = {}
	for state: WaterSystem.State in [DROUGHT, WORKING, SURGE] as Array[WaterSystem.State]:
		await set_water(state)
		for second: int in 45:
			await ticks(60)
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
	assert_eq(most, {} as Dictionary[String, int], "blocks with more than 8")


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
	assert_eq(stages, [2, 4, 5] as Array[int])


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
	for tick: int in roundi(seconds / TICK_S):
		await get_tree().physics_frame
		player.turn_to(tick * 0.01)
		for enemy: Enemy in enemies():
			nearest = minf(nearest, enemy.global_position.distance_to(player.global_position))
			# The bell drives the feelers into their refuges, which is no sign that they noticed her.
			if enemy.get_state() in [Enemy.State.SEARCH, Enemy.State.ATTACK] and noticed.is_empty():
				noticed.append("%s after %.1f s at %.1v" % [enemy.name, tick * TICK_S, enemy.global_position])
	gut.p("%s: nobody nearer than %.1f m" % [title, nearest])
	assert_eq(noticed, PackedStringArray(), title)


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


func is_in_their_zones(place: Vector3) -> bool:
	return Zone.number_at(get_tree(), place) in [5, 6]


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
