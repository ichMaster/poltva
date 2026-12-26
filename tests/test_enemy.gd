extends GutTest
## Criterion 2.4 for what all kinds of enemies share: the four states and their times, the blow,
## the way over the navigation mesh, and the return to the checkpoint. The enemy here is a
## simple kind that notices only what the test tells it.

const BALANCE: Balance = preload("res://data/balance.tres")
const TICK_S: float = 1.0 / 60.0
## A sense tick, and one physics tick for each end of the time that is measured.
const SENSE_TICK_S: float = 0.1 + 2.0 * TICK_S

const IDLE: Enemy.State = Enemy.State.IDLE
const SEARCH: Enemy.State = Enemy.State.SEARCH
const ATTACK: Enemy.State = Enemy.State.ATTACK
const RETREAT: Enemy.State = Enemy.State.RETREAT

## Where the test puts what the enemy notices: straight ahead, on the mesh.
const NOISE: Vector3 = Vector3(0.0, 0.0, -3.0)

var _clock: WalkClock = WalkClock.new()
var _states: Array[Enemy.State] = []


## Notices "contact" in every sense tick, and strikes at anybody within a metre.
class Walker:
	extends Enemy
	var contact: Vector3 = NOWHERE
	var urgent: Vector3 = NOWHERE
	var speed: float = 2.0
	var has_recovered: bool = false
	var hits_to_die: int = 99
	var forbidden_from_x: float = INF
	var apart_m: float = 0.0
	var senses: int = 0

	func _sense() -> void:
		senses += 1
		if contact != NOWHERE:
			notice(contact)

	func _speed_in(_of_state: State) -> float:
		return speed

	func _can_strike(_at: Target, place: Vector3) -> bool:
		return place.distance_to(global_position) < 1.0

	func _suffer(_from: Vector3, hits_so_far: int) -> void:
		if hits_so_far >= hits_to_die:
			die()
		else:
			retreat()

	func _has_recovered() -> bool:
		return has_recovered

	func _urgent_goal() -> Vector3:
		return urgent

	func _may_go(place: Vector3) -> bool:
		return place.x < forbidden_from_x and not _crowds_another(place, _path_goal, apart_m)


func before_all() -> void:
	NavigationServer3D.map_set_use_async_iterations(get_tree().root.world_3d.navigation_map, false)
	_clock.speed_up()


func after_all() -> void:
	_clock.restore()


func before_each() -> void:
	_states.clear()
	# The mesh of the test before this one leaves the map in the next frame.
	await ticks(2)


# The states


func test_one_contact_leads_to_a_search_of_twelve_seconds() -> void:
	add_floor([Rect2(-5.0, -5.0, 10.0, 10.0)])
	var enemy: Walker = await start_enemy()
	assert_eq(enemy.get_state(), IDLE)
	enemy.notice(NOISE)
	assert_eq(enemy.get_state(), SEARCH)
	assert_eq(enemy.get_last_known(), NOISE)
	assert_almost_eq(await time_in(enemy, SEARCH), BALANCE.enemy_search_s, 2.0 * TICK_S)
	assert_eq(_states, [SEARCH, IDLE] as Array[Enemy.State])


func test_it_attacks_only_if_the_contact_lasts() -> void:
	var enemy: Walker = await start_enemy()
	enemy.contact = NOISE
	await until(func() -> bool: return enemy.get_state() == SEARCH, 0.2)
	assert_almost_eq(await time_in(enemy, SEARCH), BALANCE.enemy_notice_s, SENSE_TICK_S)
	assert_eq(enemy.get_state(), ATTACK)


func test_two_contacts_in_a_row_are_not_an_attack() -> void:
	var enemy: Walker = await start_enemy()
	enemy.notice(NOISE)
	await ticks(roundi(BALANCE.enemy_notice_s * 60.0) - 5)
	enemy.notice(NOISE)
	assert_eq(enemy.get_state(), SEARCH)
	await ticks(10)
	enemy.notice(NOISE)
	assert_eq(enemy.get_state(), ATTACK)


func test_an_attack_ends_five_seconds_after_the_contact() -> void:
	var enemy: Walker = await start_enemy()
	enemy.contact = NOISE
	await until(func() -> bool: return enemy.get_state() == ATTACK, 2.0)
	await ticks(400)
	assert_eq(enemy.get_state(), ATTACK, "It lasts as long as the contact")
	enemy.contact = Enemy.NOWHERE
	assert_almost_eq(await time_in(enemy, ATTACK), BALANCE.enemy_lose_s, SENSE_TICK_S)
	assert_eq(enemy.get_state(), SEARCH)
	assert_almost_eq(await time_in(enemy, SEARCH), BALANCE.enemy_search_s, 2.0 * TICK_S)
	assert_eq(_states, [SEARCH, ATTACK, SEARCH, IDLE] as Array[Enemy.State])


func test_a_contact_during_the_later_search_leads_back_to_the_attack() -> void:
	var enemy: Walker = await start_enemy()
	enemy.contact = NOISE
	await until(func() -> bool: return enemy.get_state() == ATTACK, 2.0)
	enemy.contact = Enemy.NOWHERE
	await time_in(enemy, ATTACK)
	await ticks(120)
	enemy.notice(NOISE)
	assert_eq(enemy.get_state(), ATTACK)


func test_it_retreats_from_every_state_and_comes_back() -> void:
	for state: Enemy.State in [IDLE, SEARCH, ATTACK] as Array[Enemy.State]:
		var enemy: Walker = await start_enemy()
		enemy.contact = Enemy.NOWHERE if state == IDLE else NOISE
		assert_true(await until(func() -> bool: return enemy.get_state() == state, 2.0))
		enemy.retreat()
		assert_eq(enemy.get_state(), RETREAT)
		enemy.contact = NOISE
		await ticks(1200)
		assert_eq(enemy.get_state(), RETREAT, "It notices nothing and stays away")
		enemy.contact = Enemy.NOWHERE
		enemy.has_recovered = true
		await ticks(2)
		assert_eq(enemy.get_state(), IDLE)
		enemy.free()


func test_the_senses_work_ten_times_a_second() -> void:
	var enemy: Walker = await start_enemy()
	enemy.senses = 0
	await ticks(1200)
	assert_almost_eq(enemy.senses, roundi(20.0 * BALANCE.enemy_sense_hz), 1)


func test_it_searches_around_the_last_place_it_noticed() -> void:
	add_floor([Rect2(-9.0, -9.0, 18.0, 18.0)])
	var enemy: Walker = await start_enemy()
	enemy.notice(Vector3(0.0, 0.0, -4.0))
	await ticks(20)
	var newer: Vector3 = Vector3(5.0, 0.0, 0.0)
	enemy.notice(newer)
	assert_true(await until(func() -> bool: return plan(enemy).distance_to(newer) < 0.05, 5.0))
	var farthest: float = 0.0
	var way: float = 0.0
	for tick: int in 1800:
		if enemy.get_state() != SEARCH:
			break
		var before: Vector3 = enemy.global_position
		await ticks(1)
		way += enemy.global_position.distance_to(before)
		farthest = maxf(farthest, plan(enemy).distance_to(newer))
	assert_eq(enemy.get_state(), IDLE)
	assert_between(farthest, 0.3, BALANCE.enemy_search_around_m + 0.1)
	assert_gt(way, 2.0, "It looks at more than one place")


# The blow


func test_the_blow_falls_after_the_wind_up_and_then_there_is_a_pause() -> void:
	var enemy: Walker = await start_enemy()
	var player: Target = add_player(Vector3(0.0, 0.0, -0.8))
	watch_signals(player)
	enemy.contact = player.position
	await until(func() -> bool: return enemy.get_strike() == Enemy.Strike.WINDUP, 3.0)
	assert_eq(enemy.get_state(), ATTACK)
	assert_signal_not_emitted(player, "was_hit")
	var windup: int = await count_ticks(
		func() -> bool: return enemy.get_strike() == Enemy.Strike.WINDUP
	)
	assert_almost_eq(windup * TICK_S, BALANCE.enemy_windup_s, 2.0 * TICK_S)
	assert_signal_emit_count(player, "was_hit", 1)
	assert_signal_emitted_with_parameters(player, "was_hit", [enemy.global_position])
	var pause: int = await count_ticks(
		func() -> bool: return enemy.get_strike() == Enemy.Strike.RECOVER
	)
	assert_almost_eq(pause * TICK_S, BALANCE.enemy_recover_s, 2.0 * TICK_S)
	await until(func() -> bool: return enemy.get_strike() == Enemy.Strike.RECOVER, 3.0)
	assert_signal_emit_count(player, "was_hit", 2)


func test_the_blow_misses_who_has_left_in_time() -> void:
	var enemy: Walker = await start_enemy()
	watch_signals(enemy)
	var player: Target = add_player(Vector3(0.0, 0.0, -0.8))
	watch_signals(player)
	enemy.contact = player.position
	await until(func() -> bool: return enemy.get_strike() == Enemy.Strike.WINDUP, 3.0)
	await ticks(roundi(BALANCE.enemy_windup_s * 60.0) - 5)
	player.position.z = -1.6
	await until(func() -> bool: return enemy.get_strike() == Enemy.Strike.RECOVER, 1.0)
	assert_signal_emitted_with_parameters(enemy, "strike_fell", [false])
	assert_signal_not_emitted(player, "was_hit")


## A blow at where she is now would always fall behind somebody who runs.
func test_the_blow_meets_whoever_runs_past() -> void:
	var enemy: Walker = await start_enemy()
	watch_signals(enemy)
	var player: Target = add_player(Vector3(0.5, 0.0, 6.0))
	watch_signals(player)
	enemy.contact = Vector3(0.5, 0.0, -0.5)
	await until(func() -> bool: return enemy.get_state() == ATTACK, 3.0)
	await run_along(player, Vector3(0.0, 0.0, -BALANCE.run_speed_m_s), 180)
	assert_signal_emitted_with_parameters(enemy, "strike_fell", [true])
	assert_signal_emit_count(player, "was_hit", 1)


## She sees the arm go up and turns back.
func test_the_blow_misses_whoever_runs_past_and_changes_the_way() -> void:
	var enemy: Walker = await start_enemy()
	watch_signals(enemy)
	var player: Target = add_player(Vector3(0.5, 0.0, 6.0))
	watch_signals(player)
	enemy.contact = Vector3(0.5, 0.0, -0.5)
	await until(func() -> bool: return enemy.get_state() == ATTACK, 3.0)
	var speed: Vector3 = Vector3(0.0, 0.0, -BALANCE.run_speed_m_s)
	while enemy.get_strike() != Enemy.Strike.WINDUP and player.position.z > -6.0:
		await run_along(player, speed, 1)
	await run_along(player, speed, 15)
	await run_along(player, -speed, 60)
	assert_signal_emitted_with_parameters(enemy, "strike_fell", [false])
	assert_signal_not_emitted(player, "was_hit")


## Both run to one place, and the one that is nearer to it does not wait for the other.
func test_two_with_one_goal_do_not_stand_in_each_other() -> void:
	add_floor([Rect2(-9.0, -9.0, 18.0, 18.0)])
	var goal: Vector3 = Vector3(0.0, 0.0, -6.0)
	var enemies: Array[Walker] = [await start_enemy(Vector3(-1.0, 0.0, 2.0)), await start_enemy(Vector3(1.0, 0.0, 2.0))]
	for enemy: Walker in enemies:
		enemy.apart_m = 1.0
		enemy.contact = goal
	var nearest: float = INF
	for tick: int in 420:
		await ticks(1)
		nearest = minf(nearest, enemies[0].global_position.distance_to(enemies[1].global_position))
	assert_between(nearest, 0.9, 1.1)
	assert_lt(minf(plan(enemies[0]).distance_to(goal), plan(enemies[1]).distance_to(goal)), 0.1, "one is there")


func test_it_strikes_only_in_the_attack() -> void:
	var enemy: Walker = await start_enemy()
	watch_signals(enemy)
	add_player(Vector3(0.0, 0.0, -0.8))
	enemy.notice(Vector3(0.0, 0.0, -0.8))
	await time_in(enemy, SEARCH)
	await ticks(60)
	assert_signal_not_emitted(enemy, "strike_began")


func test_it_does_not_strike_a_player_who_cannot_be_hit() -> void:
	var enemy: Walker = await start_enemy()
	watch_signals(enemy)
	var player: Target = add_player(Vector3(0.0, 0.0, -0.8))
	player.is_active = false
	enemy.contact = player.position
	await ticks(200)
	assert_eq(enemy.get_state(), ATTACK)
	assert_signal_not_emitted(enemy, "strike_began")


func test_a_blow_that_meets_keeps_the_contact() -> void:
	var enemy: Walker = await start_enemy()
	var player: Target = add_player(Vector3(0.0, 0.0, -0.8))
	enemy.contact = player.position
	await until(func() -> bool: return enemy.get_strike() == Enemy.Strike.WINDUP, 3.0)
	enemy.contact = Enemy.NOWHERE
	await ticks(roundi(BALANCE.enemy_lose_s * 60.0) + 60)
	assert_eq(enemy.get_state(), ATTACK)


# After a failure


func test_after_a_failure_it_stands_where_it_began() -> void:
	add_floor([Rect2(-9.0, -9.0, 18.0, 18.0)])
	var enemy: Walker = await start_enemy(Vector3(2.0, 0.0, 2.0))
	enemy.contact = NOISE
	await ticks(200)
	assert_eq(enemy.get_state(), ATTACK)
	assert_gt(enemy.global_position.distance_to(Vector3(2.0, 0.0, 2.0)), 2.0)
	enemy.contact = Enemy.NOWHERE
	QuestState.checkpoint_restored.emit(1, Transform3D.IDENTITY)
	assert_eq(enemy.get_state(), IDLE)
	assert_almost_eq(enemy.global_position, Vector3(2.0, 0.0, 2.0), Vector3.ONE * 0.001)
	assert_eq(enemy.get_last_known(), Enemy.NOWHERE)
	await ticks(60)
	assert_eq(enemy.get_state(), IDLE)


## The player falls at the blow itself, and everybody goes back before it is over.
func test_the_last_blow_leaves_nothing_of_the_attack() -> void:
	var enemy: Walker = await start_enemy()
	var player: Target = add_player(Vector3(0.0, 0.0, -0.8))
	player.was_hit.connect(func(_from: Vector3) -> void:
		player.is_active = false
		QuestState.checkpoint_restored.emit(1, Transform3D.IDENTITY)
	)
	enemy.contact = player.position
	await until(func() -> bool: return enemy.get_strike() == Enemy.Strike.WINDUP, 3.0)
	enemy.contact = Enemy.NOWHERE
	assert_true(await until(func() -> bool: return not player.is_active, 1.0))
	assert_eq(enemy.get_state(), IDLE)
	assert_eq(enemy.get_strike(), Enemy.Strike.NONE)


func test_the_dead_stay_dead_and_the_wounded_stay_away() -> void:
	var dead: Walker = await start_enemy()
	dead.hits_to_die = 1
	(dead.get_node("Target") as Target).hit(NOISE)
	assert_true(dead.is_dead())
	assert_false((dead.get_node("Target") as Target).is_active)
	dead.notice(NOISE)
	dead.retreat()
	assert_eq(dead.get_state(), IDLE)
	var wounded: Walker = await start_enemy()
	(wounded.get_node("Target") as Target).hit(NOISE)
	QuestState.checkpoint_restored.emit(1, Transform3D.IDENTITY)
	assert_true(dead.is_dead())
	assert_eq(wounded.get_state(), RETREAT)


# The way


## A mesh in the form of an L. The straight way would leave it.
func test_it_goes_around_a_corner_without_leaving_the_mesh() -> void:
	var parts: Array[Rect2] = [
		Rect2(0.0, 1.0, 1.0, 5.0), Rect2(0.0, 0.0, 1.0, 1.0), Rect2(1.0, 0.0, 5.0, 1.0),
	]
	add_floor(parts)
	var enemy: Walker = await start_enemy(Vector3(0.5, 0.0, 5.5))
	enemy.urgent = Vector3(5.5, 0.0, 0.5)
	var outside: int = 0
	var count: int = 0
	while plan(enemy).distance_to(enemy.urgent) > 0.03 and count < 600:
		await ticks(1)
		count += 1
		if not parts.any(func(part: Rect2) -> bool: return part.grow(0.03).has_point(flat(enemy))):
			outside += 1
	assert_eq(outside, 0)
	# From the start to the inner corner and from there to the goal.
	var way: float = 2.0 * Vector2(0.5, 4.5).length()
	assert_almost_eq(count * TICK_S, way / enemy.speed, 0.1)


func test_it_follows_a_goal_that_moves() -> void:
	add_floor([Rect2(-9.0, -9.0, 18.0, 18.0)])
	var enemy: Walker = await start_enemy()
	enemy.speed = 3.0
	enemy.urgent = Vector3(-6.0, 0.0, 0.0)
	for step: int in 300:
		enemy.urgent += Vector3(1.5, 0.0, 0.5) * TICK_S
		await ticks(1)
	assert_lt(plan(enemy).distance_to(enemy.urgent), Enemy.GOAL_MOVED_M + 0.1)


## The other part of the mesh is not joined to this one.
func test_without_a_way_it_goes_as_near_as_it_can() -> void:
	add_floor([Rect2(-1.0, -1.0, 4.0, 2.0)])
	add_floor([Rect2(5.0, -1.0, 4.0, 2.0)])
	var enemy: Walker = await start_enemy()
	enemy.urgent = Vector3(6.0, 0.0, 0.0)
	await ticks(300)
	assert_almost_eq(enemy.global_position, Vector3(3.0, 0.0, 0.0), Vector3.ONE * 0.05)


func test_it_stops_where_its_kind_may_not_go() -> void:
	add_floor([Rect2(-5.0, -5.0, 10.0, 10.0)])
	var enemy: Walker = await start_enemy()
	enemy.forbidden_from_x = 2.0
	enemy.urgent = Vector3(4.0, 0.0, 0.0)
	await ticks(300)
	assert_between(enemy.global_position.x, 1.95, 2.0)


func test_without_a_mesh_it_stands_and_finds_its_way_once_there_is_one() -> void:
	var enemy: Walker = Walker.new()
	prepare(enemy, Vector3(1.0, 0.0, 1.0))
	enemy.urgent = Vector3(4.0, 0.0, 1.0)
	enemy.contact = NOISE
	add_child_autofree(enemy)
	await ticks(60)
	assert_eq(enemy.global_position, Vector3(1.0, 0.0, 1.0))
	add_floor([Rect2(-5.0, -5.0, 10.0, 10.0)])
	await ticks(60 * 4)
	assert_almost_eq(enemy.global_position, Vector3(4.0, 0.0, 1.0), Vector3.ONE * 0.05)


func test_an_enemy_that_is_there_before_the_first_frame_of_the_map() -> void:
	# A world of its own has a map that nobody has looked at yet.
	var world: SubViewport = SubViewport.new()
	world.own_world_3d = true
	var enemy: Walker = Walker.new()
	prepare(enemy, Vector3.ZERO)
	enemy.contact = NOISE
	world.add_child(enemy)
	add_child_autofree(world)
	enemy._physics_process(TICK_S)
	assert_eq(enemy.global_position, Vector3.ZERO)
	await ticks(100)
	assert_eq(enemy.global_position, Vector3.ZERO)
	assert_eq(enemy.get_state(), ATTACK)


func test_a_long_ramp_is_walked() -> void:
	var region: NavigationRegion3D = add_mesh(PackedVector3Array([
		Vector3(0.0, 0.0, -1.0), Vector3(8.0, 4.0, -1.0), Vector3(8.0, 4.0, 1.0), Vector3(0.0, 0.0, 1.0),
	]), [PackedInt32Array([0, 1, 2, 3])])
	assert_not_null(region)
	var enemy: Walker = await start_enemy(Vector3(0.1, 0.05, 0.0))
	enemy.speed = 3.0
	enemy.urgent = Vector3(7.9, 3.95, 0.0)
	await ticks(120)
	assert_almost_eq(enemy.global_position.x, 6.1, 0.1)
	assert_almost_eq(enemy.global_position.y, enemy.global_position.x * 0.5, 0.1)


func test_it_goes_along_its_route_and_pauses_at_each_place() -> void:
	add_floor([Rect2(-5.0, -5.0, 10.0, 10.0)])
	var enemy: Walker = await start_enemy()
	enemy.pause_s = 1.0
	var places: Array[Vector3] = [Vector3(3.0, 0.0, 0.0), Vector3(3.0, 0.0, -3.0), Vector3(-2.0, 0.0, 1.0)]
	for place: Vector3 in places:
		enemy.route.append(add_marker(place))
	for place: Vector3 in places + ([places[0]] as Array[Vector3]):
		assert_true(await until(func() -> bool: return plan(enemy).distance_to(place) < 0.03, 5.0))
		assert_almost_eq(
			(await count_ticks(func() -> bool: return plan(enemy).distance_to(place) < 0.03)) * TICK_S,
			enemy.pause_s, 0.1
		)


func test_with_one_place_it_stands_there_and_looks_ahead() -> void:
	add_floor([Rect2(-5.0, -5.0, 10.0, 10.0)])
	var enemy: Walker = await start_enemy()
	var post: Marker3D = add_marker(Vector3(2.0, 0.0, 0.0))
	post.rotation.y = 1.0
	enemy.route.append(post)
	await ticks(180)
	assert_almost_eq(plan(enemy), post.position, Vector3.ONE * 0.03)
	assert_almost_eq(enemy.rotation.y, 1.0, 0.01)


## Every speed leaves another rest of a step, down to numbers that vanish when they are squared.
func test_no_step_takes_forever() -> void:
	add_floor([Rect2(-50.0, -50.0, 100.0, 100.0)])
	var enemy: Walker = await start_enemy(Vector3(31.7, 0.0, -17.3))
	for index: int in 40:
		enemy.speed = 0.37 + index * 0.171
		enemy.urgent = Vector3(sin(index * 2.3) * 40.0, 0.0, cos(index * 1.7) * 40.0)
		var before: Vector3 = plan(enemy)
		await ticks(20)
		# It may turn a corner of the mesh, or arrive.
		assert_between(plan(enemy).distance_to(before), 0.05, enemy.speed * 20.0 * TICK_S + 0.01)


# What they cost


func test_the_monitor_shows_the_time_of_all_enemies() -> void:
	assert_false(Performance.has_custom_monitor(Enemies.MONITOR))
	var enemies: Enemies = Enemies.new()
	add_child(enemies)
	assert_true(Performance.has_custom_monitor(Enemies.MONITOR))
	var before: int = int(Performance.get_custom_monitor(Enemies.MONITOR))
	Enemy.add_used_usec(Time.get_ticks_usec() - 5000)
	var after: int = int(Performance.get_custom_monitor(Enemies.MONITOR))
	assert_between(after - before, 5000, 50000)
	await ticks(2)
	assert_eq(int(Performance.get_custom_monitor(Enemies.MONITOR)), after, "nobody is there")
	enemies.free()
	assert_false(Performance.has_custom_monitor(Enemies.MONITOR))


func test_the_time_of_an_enemy_is_measured() -> void:
	await start_enemy()
	var before: int = Enemy.get_used_usec()
	await ticks(10)
	assert_gt(Enemy.get_used_usec(), before)


# Helpers


func start_enemy(place: Vector3 = Vector3.ZERO) -> Walker:
	var enemy: Walker = Walker.new()
	prepare(enemy, place)
	enemy.state_changed.connect(func(state: Enemy.State) -> void: _states.append(state))
	add_child_autofree(enemy)
	await ticks(3)
	return enemy


func prepare(enemy: Walker, place: Vector3) -> void:
	var target: Target = Target.new()
	target.name = "Target"
	enemy.add_child(target)
	enemy.position = place


func add_player(place: Vector3) -> Target:
	var player: Target = Target.new()
	player.is_player = true
	player.position = place
	add_child_autofree(player)
	return player


func add_marker(place: Vector3) -> Marker3D:
	var marker: Marker3D = Marker3D.new()
	marker.position = place
	add_child_autofree(marker)
	return marker


## A mesh of rectangles in plan, x and z. Two of them are joined if they share a whole edge.
func add_floor(parts: Array[Rect2], height: float = 0.0) -> void:
	var vertices: PackedVector3Array = []
	var polygons: Array[PackedInt32Array] = []
	for part: Rect2 in parts:
		var corners: PackedInt32Array = []
		for corner: Vector2 in [
			part.position, Vector2(part.end.x, part.position.y), part.end, Vector2(part.position.x, part.end.y),
		] as Array[Vector2]:
			corners.append(vertices.size())
			vertices.append(Vector3(corner.x, height, corner.y))
		polygons.append(corners)
	add_mesh(vertices, polygons)


func add_mesh(vertices: PackedVector3Array, polygons: Array[PackedInt32Array]) -> NavigationRegion3D:
	var mesh: NavigationMesh = NavigationMesh.new()
	mesh.vertices = vertices
	for polygon: PackedInt32Array in polygons:
		mesh.add_polygon(polygon)
	var region: NavigationRegion3D = NavigationRegion3D.new()
	region.navigation_mesh = mesh
	NavigationServer3D.region_set_use_async_iterations(region.get_rid(), false)
	add_child_autofree(region)
	return region


func plan(enemy: Enemy) -> Vector3:
	return enemy.global_position * Vector3(1.0, 0.0, 1.0)


func flat(enemy: Enemy) -> Vector2:
	return Vector2(enemy.global_position.x, enemy.global_position.z)


## Moves the player like somebody who runs, and shows the speed to others.
func run_along(player: Target, speed: Vector3, count: int) -> void:
	player.velocity = speed
	for index: int in count:
		player.position += speed * TICK_S
		await ticks(1)


func ticks(count: int) -> void:
	for index: int in count:
		await get_tree().physics_frame


## Waits until the condition holds. False if that takes longer than the given game time.
func until(condition: Callable, seconds: float) -> bool:
	for index: int in ceili(seconds / TICK_S):
		if condition.call():
			return true
		await get_tree().physics_frame
	return condition.call()


## How long the condition still holds, in ticks.
func count_ticks(condition: Callable) -> int:
	var count: int = 0
	while condition.call() and count < 3000:
		await get_tree().physics_frame
		count += 1
	return count


func time_in(enemy: Enemy, state: Enemy.State) -> float:
	return (await count_ticks(func() -> bool: return enemy.get_state() == state)) * TICK_S
