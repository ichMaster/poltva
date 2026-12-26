extends PlayerTest
## The guard of the Masons: criteria 2.4 and 2.5 of phase 2 for him, what he sees, his blow,
## how he keeps out of the water, and what he does when the dam cracks. In small places made of blocks with the real player, and
## in the passage and the sluice hall of the real level.

const GUARD: PackedScene = preload("res://actors/mason_guard.tscn")
const LEVEL: PackedScene = preload("res://level/dry_ford.tscn")
const DROUGHT: WaterSystem.State = WaterSystem.State.DROUGHT
const WORKING: WaterSystem.State = WaterSystem.State.WORKING
const SURGE: WaterSystem.State = WaterSystem.State.SURGE
const GROUND: StringName = &"test_ground"
## Long enough for a check of the senses, short enough that nothing else has changed.
const GLANCE_TICKS: int = 12
const BED_Y: float = -1.45
const PLATFORM: Vector3 = Vector3(6.0, 3.0, -80.0)
## Up to here the water reaches the chest of a guard. From 1.2 m on he swims and is never deeper.
const CHEST_M: float = 1.15

var guard: MasonGuard
var _region: NavigationRegion3D
var _clock: WalkClock = WalkClock.new()
var _hits_on_her: int = 0


func before_each() -> void:
	NavigationServer3D.map_set_use_async_iterations(get_tree().root.get_world_3d().navigation_map, false)
	WaterSystem.set_state_immediately(DROUGHT)
	_hits_on_her = 0


func after_each() -> void:
	_clock.restore()
	QuestState.start_level(Transform3D.IDENTITY)
	super()


# Places


## A solid block that the navigation is baked from.
func _add_ground(top: Vector3, size: Vector3, form: Block.Form = Block.Form.BOX) -> Block:
	var block: Block = add_block(top, size, form)
	block.add_to_group(GROUND)
	return block


## A floor at y 0, 40 m by 60 m, that the guard looks along from its middle.
func _add_floor() -> void:
	_add_ground(Vector3.ZERO, Vector3(40.0, 0.5, 60.0))


## To be called when all blocks are there.
func _bake() -> void:
	var mesh: NavigationMesh = NavigationMesh.new()
	mesh.cell_size = 0.1
	mesh.cell_height = 0.1
	mesh.agent_radius = 0.3
	mesh.agent_max_climb = 0.3
	mesh.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	mesh.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_GROUPS_EXPLICIT
	mesh.geometry_source_group_name = GROUND
	_region = NavigationRegion3D.new()
	_region.navigation_mesh = mesh
	_region.navigation_layers = LevelNavigation.WALK
	add_child_autofree(_region)
	NavigationServer3D.region_set_use_async_iterations(_region.get_rid(), false)
	_region.bake_navigation_mesh(false)
	assert_gt(mesh.get_polygon_count(), 0, "there is a mesh")
	# The engine puts it two cells above these floors.
	_region.position.y = -0.2
	await ticks(3)


func _add_marker(place: Vector3, yaw: float = 0.0) -> Marker3D:
	var marker: Marker3D = Marker3D.new()
	marker.position = place
	marker.rotation.y = yaw
	add_child_autofree(marker)
	return marker


func _make_guard(places: Array[Vector3], refuge: Vector3 = Enemy.NOWHERE, high_ground: Vector3 = Enemy.NOWHERE) -> MasonGuard:
	var made: MasonGuard = GUARD.instantiate()
	for place: Vector3 in places:
		made.route.append(_add_marker(place))
	if refuge != Enemy.NOWHERE:
		made.refuge = _add_marker(refuge)
	if high_ground != Enemy.NOWHERE:
		made.high_ground = _add_marker(high_ground)
	if not places.is_empty():
		made.position = places[0]
	return made


## Puts a guard on his route. With one place he stands there and looks along -z.
func _add_guard(places: Array[Vector3], refuge: Vector3 = Enemy.NOWHERE, high_ground: Vector3 = Enemy.NOWHERE) -> void:
	guard = _make_guard(places, refuge, high_ground)
	guard.pause_s = 0.0
	add_child_autofree(guard)
	await ticks(2)


func _start_her(place: Vector3, yaw: float = 0.0) -> void:
	await start_at(place, yaw)
	player.get_target_body().was_hit.connect(func(_from: Vector3) -> void: _hits_on_her += 1)


## Her real lamp, without its key.
func _switch_lamp(is_on: bool = true) -> void:
	(player.get_node("Camera/Lamp") as PlayerLamp).set_switched_on(is_on)


func _is_in(state: Enemy.State) -> Callable:
	return func() -> bool: return guard.get_state() == state


func _level_distance(one: Vector3, other: Vector3) -> float:
	return Vector2(one.x - other.x, one.z - other.z).length()


## Seconds until the condition holds, or INF.
func _time_until(condition: Callable, limit_s: float) -> float:
	for index: int in ceili(limit_s / TICK_S):
		if condition.call():
			return index * TICK_S
		await get_tree().physics_frame
	return INF


## Whether he notices her at this place while she does something: walks or crouches to the
## side with the real keys, or keeps still.
func _is_seen(place: Vector3, keys: Array[Key], lamp: bool = false, in_dark: bool = false) -> bool:
	await _add_guard([Vector3.ZERO])
	# Out of his sight until she does what she shall do.
	await _start_her(place + Vector3.UP * 50.0)
	# She does not look for a broken lamp again, there is none here.
	(player.get_node("Camera/Lamp") as PlayerLamp).missing_check_interval_s = 1000.0
	await ticks(8)
	player.set_physics_process(false)
	var body: Target = player.get_target_body()
	_switch_lamp(lamp)
	player.place_at(place + Vector3.LEFT * (0.4 if KEY_D in keys else 0.0), 0.0)
	body.is_active = false
	player.set_physics_process(true)
	if KEY_C in keys:
		press(KEY_C)
		await ticks(30)
	if KEY_D in keys:
		press(KEY_D)
	await ticks(8)
	body.is_in_dark = in_dark
	body.is_active = true
	await ticks(GLANCE_TICKS)
	var seen: bool = guard.get_state() != Enemy.State.IDLE
	for key: Key in _held.duplicate():
		release(key)
	guard.free()
	player.free()
	return seen


# What he sees


func test_sees_her_as_far_as_her_behaviour_allows() -> void:
	_add_floor()
	await _bake()
	var walks: Array[Key] = [KEY_D]
	var runs: Array[Key] = [KEY_D, KEY_SHIFT]
	var sneaks: Array[Key] = [KEY_C, KEY_D]
	var stands: Array[Key] = []
	var crouches: Array[Key] = [KEY_C]
	for near: bool in [true, false]:
		var off: float = -0.5 if near else 0.5
		var side: String = "0.5 m inside" if near else "0.5 m outside"
		assert_eq(await _is_seen(Vector3.FORWARD * (BALANCE.guard_sees_walking_m + off), walks), near, "walking, " + side)
		assert_eq(await _is_seen(Vector3.FORWARD * (BALANCE.guard_sees_walking_m + off), runs), near, "running, " + side)
		assert_eq(await _is_seen(Vector3.FORWARD * (BALANCE.guard_sees_crouching_m + off), sneaks), near, "sneaking, " + side)
		assert_eq(await _is_seen(Vector3.FORWARD * (BALANCE.guard_sees_still_m + off), stands), near, "still, " + side)
		assert_eq(await _is_seen(Vector3.FORWARD * (BALANCE.guard_sees_still_m + off), crouches), near, "still and crouched, " + side)
		assert_eq(await _is_seen(Vector3.FORWARD * (BALANCE.guard_sees_lamp_m + off), stands, true), near, "with her lamp, " + side)


## Where a lamp has been shot out, whatever she does. Only her own lamp gives her away there as before.
func test_sees_her_in_the_dark_only_from_near() -> void:
	_add_floor()
	await _bake()
	var walks: Array[Key] = [KEY_D]
	var stands: Array[Key] = []
	assert_lt(BALANCE.guard_sees_in_dark_m, BALANCE.guard_sees_crouching_m)
	for near: bool in [true, false]:
		var place: Vector3 = Vector3.FORWARD * (BALANCE.guard_sees_in_dark_m + (-0.5 if near else 0.5))
		var side: String = "0.5 m inside" if near else "0.5 m outside"
		assert_eq(await _is_seen(place, stands, false, true), near, "still, " + side)
		assert_eq(await _is_seen(place, walks, false, true), near, "walking, " + side)
		place = Vector3.FORWARD * (BALANCE.guard_sees_lamp_m + (-0.5 if near else 0.5))
		assert_eq(await _is_seen(place, stands, true, true), near, "with her lamp, " + side)


func test_sees_only_what_is_before_him() -> void:
	_add_floor()
	await _bake()
	var half: float = deg_to_rad(BALANCE.guard_view_deg * 0.5)
	for side: float in [-1.0, 1.0]:
		for off: float in [-0.1, 0.1]:
			var place: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, side * (half + off)) * 2.0
			assert_eq(await _is_seen(place, []), off < 0.0, "at %.0f degrees" % rad_to_deg(side * (half + off)))
	assert_false(await _is_seen(Vector3(0.0, 0.0, 6.0), [], true), "her lamp behind his back")


func test_a_wall_hides_her() -> void:
	_add_floor()
	_add_ground(Vector3(0.0, 3.0, -3.0), Vector3(3.0, 3.0, 0.3))
	await _bake()
	assert_false(await _is_seen(Vector3(0.0, 0.0, -5.0), [KEY_D], true), "behind the wall")
	assert_true(await _is_seen(Vector3(3.5, 0.0, -5.0), [KEY_D], true), "beside it")


func test_a_crate_hides_her_only_while_she_crouches() -> void:
	_add_floor()
	_add_ground(Vector3(0.0, 1.1, -4.0), Vector3(1.0, 1.1, 1.0))
	await _bake()
	for distance: float in [0.4, 1.0]:
		var place: Vector3 = Vector3(0.0, 0.0, -4.5 - distance)
		assert_false(await _is_seen(place, [KEY_C], true), "crouched %.1f m behind the crate, even with her lamp" % distance)
		assert_true(await _is_seen(place, [], true), "standing %.1f m behind it" % distance)


func test_sees_down_from_a_floor_above_but_not_straight_down() -> void:
	_add_floor()
	_add_ground(Vector3(0.0, 3.0, 5.0), Vector3(4.0, 0.3, 10.2))
	await _bake()
	await _add_guard([Vector3(0.0, 3.0, 0.2)])
	await _start_her(Vector3(0.0, 0.0, -1.0))
	_switch_lamp()
	await ticks(GLANCE_TICKS)
	assert_eq(guard.get_state(), Enemy.State.IDLE, "nearly below him")
	player.place_at(Vector3(0.0, 0.0, -4.0))
	await ticks(GLANCE_TICKS)
	assert_eq(guard.get_state(), Enemy.State.SEARCH, "4 m away and 3 m lower")


func test_while_he_searches_nobody_passes_behind_him_in_the_open() -> void:
	_add_floor()
	await _bake()
	await _add_guard([Vector3.ZERO])
	await _start_her(Vector3(0.0, 0.0, -2.0))
	assert_true(await until(_is_in(Enemy.State.SEARCH), 0.5))
	# At his back at once. She walks across behind him.
	player.place_at(guard.global_position + Vector3(-3.0, 0.0, 4.0))
	press(KEY_D)
	assert_true(await until(_is_in(Enemy.State.ATTACK), 4.0), "he has looked round")


# States


func test_the_states_and_their_times() -> void:
	_add_floor()
	_add_ground(Vector3(12.0, 3.0, -8.0), Vector3(0.3, 3.0, 40.0))
	await _bake()
	await _add_guard([Vector3(0.0, 0.0, 10.0), Vector3.ZERO])
	guard.rotation.y = PI
	await _start_her(Vector3(15.0, 0.0, 0.0))
	assert_eq(guard.get_state(), Enemy.State.IDLE)
	var start: Vector3 = guard.global_position
	await ticks(180)
	assert_almost_eq(_level_distance(guard.global_position, start) / 3.0, BALANCE.guard_walk_m_s, 0.1, "speed on the route")
	assert_eq(guard.get_state(), Enemy.State.IDLE, "a wall lies between")

	player.place_at(guard.global_position + Vector3(0.0, 0.0, -7.0))
	press(KEY_D)
	assert_lt(await _time_until(_is_in(Enemy.State.SEARCH), 1.0), 0.3, "searches at the first notice")
	release(KEY_D)
	_switch_lamp()
	var until_attack: float = await _time_until(_is_in(Enemy.State.ATTACK), 3.0)
	assert_between(until_attack, BALANCE.enemy_notice_s - 0.05, BALANCE.enemy_notice_s + 0.15, "is sure a second later")
	player.place_at(Vector3(15.0, 0.0, -8.0))
	await ticks(7)
	var until_lost: float = await _time_until(_is_in(Enemy.State.SEARCH), 8.0) + 7.0 * TICK_S
	assert_between(until_lost, BALANCE.enemy_lose_s - 0.15, BALANCE.enemy_lose_s + 0.05, "the attack ends")
	var until_idle: float = await _time_until(_is_in(Enemy.State.IDLE), 15.0)
	assert_almost_eq(until_idle, BALANCE.enemy_search_s, 0.05, "the search ends")
	assert_true(
		await until(func() -> bool: return _level_distance(guard.global_position, Vector3.ZERO) < 0.3, 15.0),
		"back on his route")


func test_goes_to_where_he_last_saw_her() -> void:
	_add_floor()
	_add_ground(Vector3(4.0, 3.0, -8.0), Vector3(0.3, 3.0, 16.0))
	await _bake()
	await _add_guard([Vector3.ZERO])
	await _start_her(Vector3(2.0, 0.0, -10.0))
	_switch_lamp()
	assert_true(await until(_is_in(Enemy.State.ATTACK), 2.0))
	# Behind the wall, not far from him.
	player.place_at(Vector3(6.0, 0.0, -2.0))
	assert_true(
		await until(func() -> bool: return _level_distance(guard.global_position, Vector3(2.0, 0.0, -10.0)) < 0.5, 4.0),
		"he is at %.1v" % guard.global_position)
	assert_eq(guard.get_state(), Enemy.State.ATTACK)
	await ticks(60)
	assert_lt(_level_distance(guard.global_position, Vector3(2.0, 0.0, -10.0)), 0.5, "and stays there")


func test_retreats_after_one_hit_and_never_comes_back() -> void:
	_add_floor()
	await _bake()
	var refuge: Vector3 = Vector3(8.0, 0.0, 12.0)
	await _add_guard([Vector3.ZERO], refuge)
	await _start_her(Vector3(0.0, 0.0, -1.2))
	assert_true(await until(_is_in(Enemy.State.ATTACK), 3.0))
	guard.get_node("Target").call(&"hit", player.global_position)
	assert_eq(guard.get_state(), Enemy.State.RETREAT, "after one hit")
	var limit_s: float = Vector3.ZERO.distance_to(refuge) / BALANCE.guard_run_m_s + 1.0
	assert_true(
		await until(func() -> bool: return _level_distance(guard.global_position, refuge) < 0.1, limit_s),
		"he runs to his refuge and is at %.1v" % guard.global_position)
	# Before his eyes, for much longer than any of the times.
	player.place_at(refuge + guard.global_basis.z * -1.2)
	_switch_lamp()
	await ticks(roundi(120.0 / TICK_S))
	assert_eq(guard.get_state(), Enemy.State.RETREAT, "two minutes later")
	QuestState.checkpoint_restored.emit(1, Transform3D(Basis.IDENTITY, refuge + Vector3.RIGHT))
	await ticks(120)
	assert_eq(guard.get_state(), Enemy.State.RETREAT, "after a return to a checkpoint as well")
	assert_lt(_level_distance(guard.global_position, refuge), 0.1, "he stays in his refuge")
	assert_eq(_hits_on_her, 0)


func _push(button: MouseButton) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = button
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	await ticks(1)


func test_her_harpoon_and_her_wrench_wound_him() -> void:
	_add_floor()
	await _bake()
	for has_gun: bool in [true, false]:
		await _add_guard([Vector3.ZERO], Vector3(0.0, 0.0, -15.0))
		# Behind his back, and she looks at it.
		await _start_her(Vector3(0.0, 0.0, 8.0 if has_gun else 1.2))
		if has_gun:
			# The first click takes the gun out.
			await _push(MOUSE_BUTTON_LEFT)
			await ticks(ceili(BALANCE.gun_draw_s / TICK_S) + 5)
		assert_eq(guard.get_state(), Enemy.State.IDLE)
		await _push(MOUSE_BUTTON_LEFT if has_gun else MOUSE_BUTTON_RIGHT)
		assert_true(await until(_is_in(Enemy.State.RETREAT), 1.0), "by the harpoon" if has_gun else "by the wrench")
		guard.free()
		player.free()


func test_the_unhurt_go_back_to_where_they_began() -> void:
	_add_floor()
	await _bake()
	await _add_guard([Vector3(0.0, 0.0, 3.0)])
	await _start_her(Vector3(0.0, 0.0, -8.0))
	_switch_lamp()
	assert_true(await until(_is_in(Enemy.State.ATTACK), 3.0))
	await ticks(60)
	assert_gt(_level_distance(guard.global_position, Vector3(0.0, 0.0, 3.0)), 2.0)
	QuestState.checkpoint_restored.emit(1, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 20.0)))
	await ticks(30)
	assert_eq(guard.get_state(), Enemy.State.IDLE)
	assert_almost_eq(guard.global_position, Vector3(0.0, 0.0, 3.0), Vector3.ONE * 0.05)


# The blow


func test_the_blow_can_be_seen_coming_and_hits() -> void:
	_add_floor()
	await _bake()
	await _add_guard([Vector3.ZERO])
	await _start_her(Vector3(0.0, 0.0, -5.0))
	_switch_lamp()
	watch_signals(guard)
	assert_true(await until(func() -> bool: return get_signal_emit_count(guard, "strike_began") == 1, 5.0))
	var distance: float = _level_distance(guard.global_position, player.global_position)
	assert_between(distance, 1.0, BALANCE.guard_reach_m, "he has stopped at striking distance")
	var body: GuardBody = guard.get_node("Body")
	assert_eq(_hits_on_her, 0)
	await ticks(roundi(BALANCE.enemy_windup_s * 0.6 / TICK_S))
	assert_gt(body.get_hammer_grip().y, 1.75, "the hammer is above his head")
	assert_eq(_hits_on_her, 0, "not before the wind-up is over")
	await ticks(roundi(BALANCE.enemy_windup_s * 0.4 / TICK_S) + 2)
	assert_eq(_hits_on_her, 1)
	assert_signal_emitted_with_parameters(guard, "strike_fell", [true])
	await ticks(12)
	assert_lt(body.get_hammer_grip().y, 1.1, "and then it is down")
	await ticks(roundi((BALANCE.enemy_recover_s + BALANCE.enemy_windup_s) / TICK_S))
	assert_eq(_hits_on_her, 2, "the next blow comes after the pause")
	assert_almost_eq(_level_distance(guard.global_position, player.global_position), distance, 0.01, "he does not push her")


func test_the_blow_misses_when_she_steps_back() -> void:
	_add_floor()
	await _bake()
	await _add_guard([Vector3.ZERO])
	# She looks at him.
	await _start_her(Vector3(0.0, 0.0, -4.0), PI)
	_switch_lamp()
	watch_signals(guard)
	assert_true(await until(func() -> bool: return get_signal_emit_count(guard, "strike_began") == 1, 5.0))
	press(KEY_S)
	assert_true(await until(func() -> bool: return get_signal_emit_count(guard, "strike_fell") == 1, 1.0))
	assert_signal_emitted_with_parameters(guard, "strike_fell", [false])
	assert_eq(_hits_on_her, 0)


## She has been seen and runs past him within his reach, on her real legs.
func test_the_blow_meets_her_when_she_runs_past() -> void:
	_add_floor()
	await _bake()
	await _add_guard([Vector3.ZERO])
	await _start_her(Vector3(0.8, 0.0, -12.0), PI)
	_switch_lamp()
	watch_signals(guard)
	press(KEY_W)
	press(KEY_SHIFT)
	assert_true(await until(func() -> bool: return player.global_position.z > guard.global_position.z + 2.0, 6.0))
	assert_signal_emitted_with_parameters(guard, "strike_fell", [true])
	assert_eq(_hits_on_her, 1)


## Her way of the moment always leads out of his reach, but she stays within it.
func test_the_blow_meets_her_when_she_walks_round_him() -> void:
	_add_floor()
	await _bake()
	await _add_guard([Vector3.ZERO])
	await _start_her(Vector3(0.0, 0.0, -1.0))
	_switch_lamp()
	press(KEY_W)
	for tick: int in 480:
		var off: Vector3 = player.global_position - guard.global_position
		var inward: float = clampf((off.length() - 1.0) * 2.0, -0.5, 0.5)
		var way: Vector3 = off.cross(Vector3.UP).normalized() - off.normalized() * inward
		player.turn_to(atan2(-way.x, -way.z))
		await ticks(1)
	release(KEY_W)
	assert_gte(_hits_on_her, 1)


func test_does_not_strike_through_a_wall_or_onto_another_floor() -> void:
	_add_floor()
	_add_ground(Vector3(0.0, 3.0, -1.0), Vector3(40.0, 3.0, 0.3))
	_add_ground(Vector3(10.0, 1.4, 4.0), Vector3(3.0, 1.4, 3.0))
	await _bake()
	await _add_guard([Vector3(0.0, 0.0, -0.5)])
	watch_signals(guard)
	await _start_her(Vector3(0.0, 0.0, -1.5))
	for times: int in 30:
		# He knows that she is there and attacks.
		guard.notice(player.global_position)
		await ticks(6)
	assert_eq(guard.get_state(), Enemy.State.ATTACK)
	assert_signal_not_emitted(guard, "strike_began", "a wall lies between")
	player.place_at(Vector3(9.0, 1.4, 4.0))
	guard.global_position = Vector3(8.1, 0.0, 4.0)
	_switch_lamp()
	await ticks(120)
	assert_eq(guard.get_state(), Enemy.State.ATTACK)
	assert_signal_not_emitted(guard, "strike_began", "she stands 1.4 m higher")


func test_she_outruns_him() -> void:
	_add_floor()
	_add_ground(Vector3(0.0, 0.0, -80.0), Vector3(40.0, 0.5, 100.0))
	await _bake()
	await _add_guard([Vector3(0.0, 0.0, 20.0)])
	await _start_her(Vector3(0.0, 0.0, 17.0))
	assert_true(await until(_is_in(Enemy.State.SEARCH), 1.0) or guard.get_state() == Enemy.State.IDLE)
	press(KEY_W)
	press(KEY_SHIFT)
	assert_true(await until(_is_in(Enemy.State.ATTACK), 2.0))
	var before: float = guard.global_position.distance_to(player.global_position)
	await ticks(300)
	assert_eq(_hits_on_her, 0)
	assert_gt(guard.global_position.distance_to(player.global_position), before + 3.0, "5 s later she is farther away")
	assert_true(await until(_is_in(Enemy.State.SEARCH), 12.0), "and in the end he has lost her")


# When the dam cracks


func test_his_blow_does_not_land_when_the_dam_cracks() -> void:
	_add_floor()
	await _bake()
	await _add_guard([Vector3.ZERO])
	await _start_her(Vector3(0.0, 0.0, -4.0))
	_switch_lamp()
	watch_signals(guard)
	assert_true(await until(func() -> bool: return get_signal_emit_count(guard, "strike_began") == 1, 5.0))
	await ticks(roundi(BALANCE.enemy_windup_s / TICK_S) - 3)
	assert_eq(_hits_on_her, 0)
	QuestState.begin_stage(5)
	var body: GuardBody = guard.get_node("Body")
	for times: int in 60:
		# He would see her, and somebody calls him as well.
		guard.notice(player.global_position)
		await ticks(6)
	assert_eq(_hits_on_her, 0)
	assert_signal_emit_count(guard, "strike_began", 1)
	assert_signal_not_emitted(guard, "strike_fell")
	assert_eq(guard.get_state(), Enemy.State.IDLE)
	assert_lt(body.get_hammer_grip().y, 1.5, "his arm is down")


## He runs past a wall that hides him. She looks on from the other side of it.
func test_is_gone_when_she_has_not_seen_him_for_a_while() -> void:
	_add_floor()
	_add_ground(Vector3(0.0, 3.0, 0.0), Vector3(30.0, 3.0, 0.3))
	await _bake()
	guard = _make_guard([Vector3(-17.0, 0.0, 3.0)])
	guard.way_out = _add_marker(Vector3(60.0, 0.0, 3.0))
	add_child_autofree(guard)
	await _start_her(Vector3(-17.5, 0.0, -3.0), PI)
	QuestState.begin_stage(5)
	var body: Target = guard.get_node("Target")
	var steps: AudioStreamPlayer3D = guard.get_node("Steps")
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
	var is_hidden: Callable = func() -> bool:
		ray.from = player.get_eyes()
		ray.to = guard.get_eyes()
		return not get_tree().root.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
	assert_between(await _time_until(is_hidden, 5.0), 0.5, 3.0, "he runs behind the wall")
	assert_false(guard.is_gone(), "not while she sees him")
	var hidden_s: float = await _time_until(guard.is_gone, 10.0)
	assert_almost_eq(hidden_s, MasonGuard.GONE_FROM_STAIRS_S, 0.15)
	assert_false(guard.is_visible_in_tree())
	assert_false(body.is_active)
	assert_false(steps.playing)
	body.hit(player.global_position)
	assert_ne(guard.get_state(), Enemy.State.RETREAT, "no harpoon hits him")
	var place: Vector3 = guard.global_position
	guard.notice(player.global_position)
	await ticks(60)
	assert_eq(guard.global_position, place, "he does nothing any more")


func test_stays_as_long_as_she_sees_him() -> void:
	_add_floor()
	await _bake()
	guard = _make_guard([Vector3(-15.0, 0.0, 0.0)])
	guard.way_out = _add_marker(Vector3(15.0, 0.0, 0.0))
	add_child_autofree(guard)
	await _start_her(Vector3(0.0, 0.0, 10.0))
	QuestState.begin_stage(5)
	var seconds: float = await _time_until(guard.is_gone, 15.0)
	assert_almost_eq(seconds, (30.0 - MasonGuard.GONE_M) / BALANCE.guard_run_m_s, 0.3, "he runs all the way")
	assert_lt(_level_distance(guard.global_position, guard.way_out.global_position), MasonGuard.GONE_M)


## A walkway as wide as the one of zone 7, with walls. She walks in its middle.
func test_she_and_those_who_flee_pass_each_other_on_a_walkway() -> void:
	_add_ground(Vector3.ZERO, Vector3(2.0, 0.5, 60.0))
	add_block(Vector3(-1.15, 3.0, 0.0), Vector3(0.3, 3.0, 60.0))
	add_block(Vector3(1.0, 1.0, 0.0), Vector3(0.1, 1.0, 60.0))
	await _bake()
	for runs_after_them: bool in [true, false]:
		var fleeing: Array[MasonGuard] = []
		for number: int in 3:
			var made: MasonGuard = _make_guard([Vector3(0.0, 0.0, 10.0 - number * 1.5)])
			made.name = "Guard%d" % number
			made.way_out = _add_marker(Vector3(0.5, 0.0, -29.0))
			add_child_autofree(made)
			fleeing.append(made)
		await _start_her(Vector3(0.0, 0.0, 12.0 if runs_after_them else -10.0), 0.0 if runs_after_them else PI)
		QuestState.begin_stage(5)
		press(KEY_W)
		press(KEY_SHIFT)
		var start: float = player.global_position.z
		await ticks(roundi(8.0 / TICK_S))
		release(KEY_W)
		release(KEY_SHIFT)
		var way_m: float = absf(player.global_position.z - start)
		var title: String = "running after them" if runs_after_them else "running against them"
		assert_gt(way_m, BALANCE.run_speed_m_s * 8.0 - 3.0, title + ": they do not hold her up")
		for each: MasonGuard in fleeing:
			if runs_after_them:
				assert_gt(each.global_position.z, player.global_position.z, title + ": she is past %s" % each.name)
			else:
				assert_lt(each.global_position.z, player.global_position.z, title + ": %s is past her" % each.name)
			each.free()
		player.free()
		QuestState.start_level(Transform3D.IDENTITY)
	assert_eq(_hits_on_her, 0)


func test_the_dead_stay_dead_when_the_dam_cracks() -> void:
	_add_floor()
	await _bake()
	guard = _make_guard([Vector3.ZERO])
	guard.way_out = _add_marker(Vector3(0.0, 0.0, -15.0))
	add_child_autofree(guard)
	await _start_her(Vector3(0.0, 0.0, 10.0))
	guard.die()
	QuestState.begin_stage(5)
	await ticks(120)
	QuestState.report_failure(&"too_late")
	await ticks(120)
	assert_true(guard.is_dead())
	assert_false(guard.is_gone(), "his body lies there")
	assert_true(guard.visible)
	assert_almost_eq(guard.global_position, Vector3.ZERO, Vector3.ONE * 0.05, "and does not run")


## The wound does not keep him, and she can still wound one who runs.
func test_the_wounded_flee_as_well() -> void:
	_add_floor()
	await _bake()
	for was_wounded_before: bool in [true, false]:
		guard = _make_guard([Vector3.ZERO], Vector3(10.0, 0.0, 0.0))
		guard.way_out = _add_marker(Vector3(0.0, 0.0, -20.0))
		add_child_autofree(guard)
		await _start_her(Vector3(0.0, 0.0, 10.0))
		if was_wounded_before:
			guard.get_node("Target").call(&"hit", player.global_position)
			await ticks(30)
		QuestState.begin_stage(5)
		await ticks(30)
		if not was_wounded_before:
			guard.get_node("Target").call(&"hit", player.global_position)
		assert_eq(guard.get_state(), Enemy.State.RETREAT)
		assert_true(await until(guard.is_gone, 9.0), "he is at %.1v" % guard.global_position)
		assert_lt(guard.global_position.z, -18.0, "at the way out")
		guard.free()
		player.free()
		QuestState.start_level(Transform3D.IDENTITY)


# What is heard


func test_plays_the_right_sounds() -> void:
	var names: Array[StringName] = [&"guard_alert", &"guard_strike", &"guard_hurt", &"step_stone"]
	var streams: Dictionary[StringName, AudioStream] = {}
	var before: Dictionary[StringName, AudioStream] = Sounds._streams.duplicate()
	for sound: StringName in names:
		streams[sound] = AudioStreamWAV.new()
		Sounds._streams[sound] = streams[sound]
	_add_floor()
	await _bake()
	await _add_guard([Vector3(0.0, 0.0, 10.0), Vector3.ZERO])
	var voice: AudioStreamPlayer3D = guard.get_node("Voice")
	var steps: AudioStreamPlayer3D = guard.get_node("Steps")
	await ticks(60)
	assert_same(steps.stream, streams[&"step_stone"], "steps")
	assert_lte(steps.max_distance, 12.0)
	assert_gt(steps.max_distance, BALANCE.guard_sees_walking_m, "she hears him before he sees her")
	assert_null(voice.stream, "calm")
	await _start_her(guard.global_position + guard.global_basis.z * -5.0)
	_switch_lamp()
	assert_true(await until(_is_in(Enemy.State.SEARCH), 1.0))
	assert_same(voice.stream, streams[&"guard_alert"], "searching")
	voice.stream = null
	assert_true(await until(_is_in(Enemy.State.ATTACK), 2.0))
	assert_same(voice.stream, streams[&"guard_alert"], "attacking")
	assert_true(await until(func() -> bool: return _hits_on_her == 1, 5.0))
	assert_same((guard.get_node("Blow") as AudioStreamPlayer3D).stream, streams[&"guard_strike"], "the blow")
	guard.get_node("Target").call(&"hit", player.global_position)
	assert_same(voice.stream, streams[&"guard_hurt"], "hurt")
	for sound_player: AudioStreamPlayer3D in [voice, steps, guard.get_node("Blow")]:
		assert_eq(sound_player.bus, &"World")
		sound_player.stream = null
	Sounds._streams.assign(before)


# Water


## A channel with a pool as wide as the channel but for a ledge, as in the real level.
func _add_pool() -> void:
	_add_ground(Vector3(0.0, -1.45, 7.0), Vector3(6.0, 1.5, 14.0))
	_add_ground(Vector3(0.0, -1.45, -14.0), Vector3(6.0, 1.5, 14.0))
	_add_ground(Vector3(-2.55, -1.45, -3.5), Vector3(0.9, 1.5, 7.0))
	_add_ground(Vector3(0.45, -2.6, -3.5), Vector3(5.1, 0.35, 7.0))
	_add_ground(Vector3(0.45, -1.45, -6.0), Vector3(5.1, 1.15, 2.0), Block.Form.RAMP)
	var near_slope: Block = _add_ground(Vector3(0.45, -1.45, -1.0), Vector3(5.1, 1.15, 2.0), Block.Form.RAMP)
	near_slope.rotation.y = PI


## Such a place would let the search for deep water on his way go on for ever.
func test_a_way_with_a_place_that_is_no_number_is_refused() -> void:
	var way: GuardWay = GuardWay.new(get_tree().root.world_3d)
	var start: Vector3 = Vector3(0.0, -2.0, 0.0)
	for place: Vector3 in [Vector3(1.0, NAN, 0.0), Vector3(1.0, -2.0, INF)] as Array[Vector3]:
		assert_false(way.take(PackedVector3Array([start, place]), start, -1.0, false), str(place))
	assert_false(way.take(PackedVector3Array([start, Vector3(1.0, -2.0, 0.0)]), start, NAN, false))
	assert_push_error_count(3)
	assert_true(way.is_empty())
	assert_true(way.take(PackedVector3Array([start, Vector3(1.0, -2.0, 0.0)]), start, -1.9, false))


func test_goes_round_deep_water() -> void:
	_add_pool()
	# The surface for feelers above the pool must not look like ground to him.
	var surface: NavigationRegion3D = NavigationRegion3D.new()
	surface.navigation_layers = LevelNavigation.DEEP
	surface.navigation_mesh = NavigationMesh.new()
	surface.navigation_mesh.cell_size = 0.1
	surface.navigation_mesh.cell_height = 0.1
	surface.navigation_mesh.vertices = PackedVector3Array([
		Vector3(-1.8, -1.5, -6.0), Vector3(2.7, -1.5, -6.0), Vector3(2.7, -1.5, -1.0), Vector3(-1.8, -1.5, -1.0)])
	surface.navigation_mesh.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	add_child_autofree(surface)
	await _bake()
	await _add_guard([Vector3(1.0, BED_Y, 4.0), Vector3(1.0, BED_Y, -11.0)])
	var deepest: Array[float] = [0.0]
	var watch: Callable = func() -> bool:
		deepest[0] = maxf(deepest[0], WaterSystem.get_height() - guard.global_position.y)
		return _level_distance(guard.global_position, Vector3(1.0, BED_Y, -11.0)) < 0.3
	assert_true(await until(watch, 25.0), "he comes to the other side")
	get_tree().physics_frame.connect(watch)
	assert_lt(deepest[0], GuardWay.WADE_M, "along the ledge")
	# He has noticed something in the pool: he looks for it from its edge.
	guard.notice(Vector3(1.0, -2.6, -3.5))
	await ticks(roundi(BALANCE.enemy_search_s / TICK_S) - 60)
	assert_eq(guard.get_state(), Enemy.State.SEARCH)
	assert_lt(_level_distance(guard.global_position, Vector3(1.0, 0.0, -3.5)), 4.5, "he is near it")
	assert_lt(deepest[0], GuardWay.WADE_M + 0.1, "and does not go in")
	# She stands in the middle of the pool and shines at him.
	await _start_her(Vector3(1.0, -2.6, -3.5))
	_switch_lamp()
	assert_true(await until(func() -> bool: return _hits_on_her > 0, 15.0), "there is no other way to her: he wades")
	get_tree().physics_frame.disconnect(watch)


# In the real level


func _add_level() -> void:
	add_child_autofree(LEVEL.instantiate())
	for enemy: Node in get_tree().get_nodes_in_group(Enemy.GROUP):
		enemy.free()
	await ticks(4)


## Guards that begin at even distances along the route, so that each place of it is tried.
func _add_guards_along(route: Array[Vector3], count: int) -> Array[MasonGuard]:
	var length: float = 0.0
	for index: int in range(1, route.size()):
		length += route[index - 1].distance_to(route[index])
	var guards: Array[MasonGuard] = []
	for number: int in count:
		var made: MasonGuard = _make_guard(route, PLATFORM + Vector3.RIGHT, PLATFORM)
		made.name = "Guard%d" % number
		var left: float = length * number / (count - 1)
		for index: int in range(1, route.size()):
			var part: float = route[index - 1].distance_to(route[index])
			if left <= part or index == route.size() - 1:
				made.position = route[index - 1].move_toward(route[index], left)
				break
			left -= part
		add_child_autofree(made)
		guards.append(made)
	return guards


## The water rises from the drought and falls again. Before it reaches the chest of any guard
## he is above it, and when it has gone he walks his route again.
func _check_rise(zone: String, guards: Array[MasonGuard], state: WaterSystem.State) -> void:
	var began: PackedVector3Array = []
	for each: MasonGuard in guards:
		began.append(each.global_position)
	WaterSystem.request_state(state)
	var deepest: PackedFloat32Array = []
	var arrived_s: PackedFloat32Array = []
	deepest.resize(guards.size())
	arrived_s.resize(guards.size())
	for tick: int in ceili((BALANCE.water_transition_s + 5.0) / TICK_S):
		await get_tree().physics_frame
		for index: int in guards.size():
			deepest[index] = maxf(deepest[index], WaterSystem.get_height() - guards[index].global_position.y)
			if arrived_s[index] == 0.0 and guards[index].global_position.distance_to(PLATFORM) < 0.6:
				arrived_s[index] = tick * TICK_S
	for index: int in guards.size():
		var text: String = "%s, %s, from %.1v" % [zone, WaterSystem.State.keys()[state], began[index]]
		assert_gt(arrived_s[index], 0.0, text + ": he has arrived")
		assert_lt(deepest[index], CHEST_M, text + ": the water did not reach his chest")
		assert_lt(guards[index].global_position.distance_to(PLATFORM), 0.6, text + ": he stays there")
	gut.p("%s, %s: up after %.1f to %.1f s, water up to %.2f m" % [
		zone, WaterSystem.State.keys()[state], Array(arrived_s).min(), Array(arrived_s).max(), Array(deepest).max()])


func _check_return(zone: String, guards: Array[MasonGuard], route: Array[Vector3]) -> void:
	WaterSystem.request_state(DROUGHT)
	await ticks(roundi(BALANCE.water_transition_s / TICK_S) - 60)
	for each: MasonGuard in guards:
		assert_lt(each.global_position.distance_to(PLATFORM), 0.6, "%s: he waits until the water is down" % zone)
	var back: Dictionary[MasonGuard, bool] = {}
	var all_back: Callable = func() -> bool:
		for each: MasonGuard in guards:
			for place: Vector3 in route:
				if each.global_position.distance_to(place) < 0.4:
					back[each] = true
		return back.size() == guards.size()
	assert_true(await until(all_back, 60.0), "%s: %d of %d are back on the route" % [zone, back.size(), guards.size()])


func test_leaves_the_passage_before_the_water_is_deep_and_comes_back() -> void:
	await _add_level()
	_clock.speed_up()
	var route: Array[Vector3] = [
		Vector3(0.1, BED_Y, -75.0), Vector3(-1.05, BED_Y, -63.5), Vector3(-1.05, BED_Y, -55.5), Vector3(0.0, BED_Y, -50.0)]
	var guards: Array[MasonGuard] = _add_guards_along(route, 6)
	await ticks(30)
	await _check_rise("zone 5", guards, SURGE)
	await _check_return("zone 5", guards, route)
	await ticks(300)
	await _check_rise("zone 5", guards, WORKING)


func test_leaves_the_channel_of_the_sluice_hall_and_comes_back() -> void:
	await _add_level()
	_clock.speed_up()
	var route: Array[Vector3] = [Vector3(1.0, BED_Y, -79.0), Vector3(-2.55, BED_Y, -82.0), Vector3(-2.55, BED_Y, -90.5), Vector3(1.0, BED_Y, -90.5)]
	var guards: Array[MasonGuard] = _add_guards_along(route, 5)
	await ticks(30)
	await _check_rise("zone 6", guards, SURGE)
	await _check_return("zone 6", guards, route)
	await ticks(300)
	await _check_rise("zone 6", guards, WORKING)


func test_stands_on_the_high_ground_when_the_water_was_put_there_at_once() -> void:
	WaterSystem.set_state_immediately(WORKING)
	await _add_level()
	var route: Array[Vector3] = [Vector3(1.0, BED_Y, -79.0), Vector3(1.0, BED_Y, -81.0)]
	var guards: Array[MasonGuard] = _add_guards_along(route, 2)
	assert_almost_eq(guards[0].global_position, PLATFORM, Vector3.ONE * 0.1, "the level begins at the working level")
	await ticks(60)
	assert_almost_eq(guards[0].global_position, PLATFORM, Vector3.ONE * 0.1, "and he stays there")
	WaterSystem.set_state_immediately(DROUGHT)
	assert_almost_eq(guards[0].global_position, route[0], Vector3.ONE * 0.1, "in the drought he is where he begins")
	await ticks(60)
	assert_lt(guards[0].global_position.y, -1.4)
	WaterSystem.set_state_immediately(SURGE)
	assert_almost_eq(guards[0].global_position, PLATFORM, Vector3.ONE * 0.1)
	# As after a failure in the drought, once with a wounded guard.
	guards[1].get_node("Target").call(&"hit", Vector3.ZERO)
	await ticks(60)
	var place: Vector3 = guards[1].global_position
	WaterSystem.set_state_immediately(DROUGHT)
	QuestState.checkpoint_restored.emit(4, Transform3D(Basis.IDENTITY, Vector3(0.0, 30.0, 0.0)))
	await ticks(1)
	assert_almost_eq(guards[0].global_position, route[0], Vector3.ONE * 0.1, "back at the beginning")
	assert_almost_eq(guards[1].global_position, place, Vector3.ONE * 0.1, "the wounded one stays away")
	WaterSystem.set_state_immediately(WORKING)
	QuestState.checkpoint_restored.emit(1, Transform3D(Basis.IDENTITY, Vector3(0.0, 30.0, 0.0)))
	await ticks(10)
	assert_almost_eq(guards[0].global_position, PLATFORM, Vector3.ONE * 0.1, "not under water")


## She goes up the stairs to zone 7, and he stays below.
func test_does_not_follow_her_out_of_his_zones() -> void:
	WaterSystem.set_state_immediately(DROUGHT)
	_add_level()
	await ticks(2)
	guard = _make_guard([PLATFORM])
	guard.hunts_in = [5, 6]
	add_child_autofree(guard)
	await ticks(2)
	var walkway: Vector3 = (get_tree().get_nodes_in_group(Zone.GROUP).filter(
		func(node: Node) -> bool: return (node as Zone).number == 7)[0] as Zone).get_entry(DROUGHT)
	var zones: Dictionary[int, bool] = {}
	for tick: int in 900:
		if tick % 30 == 0:
			guard.notice(walkway)
		await ticks(1)
		zones[Zone.number_at(get_tree(), guard.global_position)] = true
	assert_eq(guard.get_state(), Enemy.State.ATTACK)
	assert_does_not_have(zones.keys(), 7)
	guard.hunts_in = [6, 7]
	for tick: int in 900:
		if tick % 30 == 0:
			guard.notice(walkway)
		await ticks(1)
		zones[Zone.number_at(get_tree(), guard.global_position)] = true
	assert_has(zones.keys(), 7, "he could get there")


func test_turns_back_on_the_rungs_when_the_water_rises_again() -> void:
	WaterSystem.set_state_immediately(WORKING)
	await _add_level()
	_clock.speed_up()
	var route: Array[Vector3] = [Vector3(1.0, BED_Y, -79.0), Vector3(1.0, BED_Y, -81.0)]
	guard = _add_guards_along(route, 2)[0]
	WaterSystem.request_state(DROUGHT)
	var is_halfway_down: Callable = func() -> bool: return guard.global_position.y < 0.8
	assert_true(await until(is_halfway_down, BALANCE.water_transition_s + 20.0), "he climbs down")
	assert_gt(guard.global_position.y, 0.5)
	WaterSystem.request_state(SURGE)
	var lowest: float = guard.global_position.y
	for tick: int in 420:
		await get_tree().physics_frame
		lowest = minf(lowest, guard.global_position.y)
	assert_gt(lowest, 0.4, "he goes up from where he is")
	assert_almost_eq(guard.global_position, PLATFORM, Vector3.ONE * 0.6)


func test_swims_out_if_the_water_has_caught_him() -> void:
	await _add_level()
	_clock.speed_up()
	# The far bank is dry at the working level, and the way from it leads through the channel.
	WaterSystem.set_state_immediately(WORKING)
	var bank: Vector3 = Vector3(-6.0, 0.3, -82.0)
	guard = _make_guard([bank], PLATFORM, PLATFORM)
	add_child_autofree(guard)
	await ticks(60)
	assert_almost_eq(guard.global_position, bank, Vector3.ONE * 0.1)
	WaterSystem.request_state(SURGE)
	var deepest: Array[float] = [0.0]
	var is_up: Callable = func() -> bool:
		var depth: float = WaterSystem.get_height() - guard.global_position.y
		deepest[0] = maxf(deepest[0], depth)
		return guard.global_position.distance_to(PLATFORM) < 0.6
	assert_true(await until(is_up, BALANCE.water_transition_s), "he is at %.1v" % guard.global_position)
	assert_almost_eq(deepest[0], BALANCE.swim_from_m, 0.05, "he swam over the channel with his head above the water")


## Waits until the condition holds or the time is over. Meanwhile no guard may go through a
## wall, a floor or a ceiling, or be somewhere else at once.
func _until_on_real_ways(guards: Array[MasonGuard], condition: Callable, limit_s: float) -> bool:
	var space: PhysicsDirectSpaceState3D = get_tree().root.get_world_3d().direct_space_state
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
	ray.collision_mask = Enemy.SOLID
	var middle: Vector3 = Vector3.UP * 0.9
	var last: PackedVector3Array = []
	for each: MasonGuard in guards:
		last.append(each.global_position)
	for tick: int in ceili(limit_s / TICK_S):
		if condition.call():
			return true
		await get_tree().physics_frame
		for index: int in guards.size():
			var now: Vector3 = guards[index].global_position
			ray.from = last[index] + middle
			ray.to = now + middle
			if last[index].distance_to(now) > 0.15 or not space.intersect_ray(ray).is_empty():
				fail_test("%s went from %.2v to %.2v" % [guards[index].name, last[index], now])
				return false
			last[index] = now
	return false


func test_stays_on_his_floor_when_the_mesh_has_left_it() -> void:
	await _add_level()
	_clock.speed_up()
	# In a surge the nearest mesh is the walkway above the passage. Without a high ground they
	# have nowhere to go, and half of them notice somebody up there.
	var guards: Array[MasonGuard] = []
	for z: float in [-75.0, -70.0, -54.0, -50.0, -34.0, -30.0]:
		var made: MasonGuard = _make_guard([Vector3(0.0, BED_Y, z), Vector3(0.0, BED_Y, z - 1.0)])
		add_child_autofree(made)
		guards.append(made)
	await ticks(10)
	WaterSystem.request_state(SURGE)
	var count: Array[int] = [0]
	var notice_above: Callable = func() -> bool:
		count[0] += 1
		for index: int in range(0, guards.size(), 2):
			if count[0] % 6 == 0:
				guards[index].notice(guards[index].global_position + Vector3(2.0, 5.0, 2.0))
		return false
	await _until_on_real_ways(guards, notice_above, BALANCE.water_transition_s + 10.0)
	for each: MasonGuard in guards:
		var head: Vector3 = each.global_position + Vector3.UP * 1.8
		assert_lt(head.y, 1.61, "%.1v is below the ceiling of the passage" % head)
		assert_lt(absf(head.x), 1.5, "%.1v is between its walls" % head)


func test_leaves_the_water_if_he_was_wounded_when_the_rise_began() -> void:
	await _add_level()
	_clock.speed_up()
	var route: Array[Vector3] = [Vector3(0.0, BED_Y, -75.0), Vector3(-1.05, BED_Y, -63.5), Vector3(-1.05, BED_Y, -55.5)]
	var guards: Array[MasonGuard] = _add_guards_along(route, 3)
	await ticks(30)
	for each: MasonGuard in guards:
		each.get_node("Target").call(&"hit", Vector3.ZERO)
	WaterSystem.request_state(SURGE)
	var are_up: Callable = func() -> bool:
		return guards.all(func(each: MasonGuard) -> bool: return each.global_position.distance_to(PLATFORM) < 0.6)
	assert_true(await _until_on_real_ways(guards, are_up, 20.0), "they are up")


func test_climbs_out_of_deep_water_onto_a_bank_and_onto_the_platform() -> void:
	WaterSystem.set_state_immediately(WORKING)
	await _add_level()
	_clock.speed_up()
	var bank: Vector3 = Vector3(-6.0, 0.3, -82.0)
	guard = _make_guard([PLATFORM], bank, PLATFORM)
	add_child_autofree(guard)
	await ticks(30)
	guard.get_node("Target").call(&"hit", Vector3.ZERO)
	var is_on_bank: Callable = func() -> bool: return guard.global_position.distance_to(bank) < 0.1
	assert_true(await _until_on_real_ways([guard], is_on_bank, 40.0), "over the channel to his refuge, he is at %.1v" % guard.global_position)
	# In the surge the bank is 2.2 m under water. The way he remembers leads to the rungs. For
	# the other one he has to look when the water is up already.
	WaterSystem.set_state_immediately(DROUGHT)
	WaterSystem.request_state(SURGE)
	await ticks(roundi((BALANCE.water_transition_s + 1.0) / TICK_S))
	guard.global_position = Vector3(1.0, 1.3, -80.0)
	guard._leaves = true
	guard._forget_place()
	await ticks(1)
	var is_up: Callable = func() -> bool: return guard.global_position.distance_to(PLATFORM) < 0.6
	assert_true(await _until_on_real_ways([guard], is_up, 20.0), "he is at %.1v" % guard.global_position)


func test_attacks_on_the_high_ground_but_stays_out_of_the_water() -> void:
	WaterSystem.set_state_immediately(WORKING)
	await _add_level()
	var route: Array[Vector3] = [Vector3(1.0, BED_Y, -79.0), Vector3(1.0, BED_Y, -81.0)]
	guard = _add_guards_along(route, 2)[0]
	guard.rotation.y = PI * 0.5
	# She floats in the channel, looks up to him and shines.
	await _start_her(Vector3(0.5, -1.2, -80.0))
	_switch_lamp()
	var lowest: float = INF
	for times: int in 40:
		guard.notice(player.global_position)
		await ticks(6)
		lowest = minf(lowest, guard.global_position.y)
	assert_gt(lowest, 2.9, "he stays on the platform")
	assert_eq(guard.get_state(), Enemy.State.ATTACK)
	assert_lt(guard.global_position.x, 4.0, "he stands at its edge")
	player.place_at(guard.global_position + Vector3(2.5, 0.0, 0.0))
	assert_true(await until(func() -> bool: return _hits_on_her > 0, 6.0), "up there he strikes")


func test_climbs_to_his_refuge() -> void:
	await _add_level()
	_clock.speed_up()
	var route: Array[Vector3] = [Vector3(-1.05, BED_Y, -63.5), Vector3(0.0, BED_Y, -75.0)]
	guard = _add_guards_along(route, 2)[0]
	await ticks(30)
	guard.get_node("Target").call(&"hit", Vector3.ZERO)
	var refuge: Vector3 = guard.refuge.global_position
	var is_there: Callable = func() -> bool: return guard.global_position.distance_to(refuge) < 0.2
	assert_true(await until(is_there, 15.0), "he is at %.1v" % guard.global_position)


func test_goes_round_her_when_she_stands_in_his_way() -> void:
	_add_ground(Vector3.ZERO, Vector3(3.0, 0.5, 40.0))
	await _bake()
	await _add_guard([Vector3(0.0, 0.0, 5.0)], Vector3(0.0, 0.0, -12.0))
	await _start_her(Vector3(0.0, 0.0, 0.0))
	guard.get_node("Target").call(&"hit", Vector3.ZERO)
	var nearest: Array[float] = [INF]
	var is_past: Callable = func() -> bool:
		nearest[0] = minf(nearest[0], _level_distance(guard.global_position, player.global_position))
		return guard.global_position.z < -11.5
	assert_true(await until(is_past, 7.0), "he is past her")
	assert_gt(nearest[0], 0.6, "and not through her")


func test_she_does_not_walk_through_him_but_round_him() -> void:
	_add_floor()
	await _bake()
	await _add_guard([Vector3.ZERO])
	# He has been wounded, stays where he is and does nothing to her.
	guard.get_node("Target").call(&"hit", Vector3.ZERO)
	await _start_her(Vector3(0.0, 0.0, 3.0))
	press(KEY_W)
	await ticks(150)
	var distance: float = _level_distance(player.global_position, guard.global_position)
	assert_between(distance, 0.55, 0.65, "she stands before him")
	assert_gt(player.global_position.z, 0.0)
	press(KEY_D)
	assert_true(await until(func() -> bool: return player.global_position.z < -2.0, 4.0), "and gets past him")
	release(KEY_W)
	release(KEY_D)


## Between him and a wall she squeezes past, but not through the middle of his body.
func test_beside_a_wall_she_squeezes_past_him() -> void:
	assert_gt(BALANCE.guard_apart_m, BALANCE.body_radius_m + (GUARD.instantiate().get_node("Target") as Target).radius_m)
	for wall_m: float in [0.4, 0.6, 0.75, 0.9]:
		_add_floor()
		var wall: Block = _add_ground(Vector3(0.05 + wall_m, 3.0, 0.0), Vector3(0.1, 3.0, 20.0))
		await _bake()
		await _add_guard([Vector3.ZERO])
		guard.get_node("Target").call(&"hit", Vector3.ZERO)
		await _start_her(Vector3(0.05, 0.0, 3.0))
		player.turn_to(-0.1)
		press(KEY_W)
		var nearest: float = INF
		for tick: int in 240:
			await ticks(1)
			nearest = minf(nearest, _level_distance(player.global_position, guard.global_position))
		release(KEY_W)
		assert_gt(nearest, 0.39, "a wall at %.2f m" % wall_m)
		if wall_m > 0.7:
			assert_lt(player.global_position.z, -0.5, "she gets past with a wall at %.2f m" % wall_m)
		wall.free()
		guard.free()
		player.free()


func test_a_wounded_guard_does_not_hold_up_another_one() -> void:
	_add_floor()
	await _bake()
	await _add_guard([Vector3.ZERO])
	guard.get_node("Target").call(&"hit", Vector3.ZERO)
	var hunter: MasonGuard = _make_guard([Vector3(0.0, 0.0, 6.0)])
	add_child_autofree(hunter)
	await ticks(2)
	for tick: int in 420:
		if tick % 30 == 0:
			hunter.notice(Vector3(0.0, 0.0, -6.0))
		await ticks(1)
	assert_lt(hunter.global_position.z, -5.0)


func test_two_that_look_for_her_do_not_stand_in_each_other() -> void:
	_add_floor()
	await _bake()
	var guards: Array[MasonGuard] = [_make_guard([Vector3(-1.0, 0.0, 6.0)]), _make_guard([Vector3(1.0, 0.0, 6.0)])]
	for each: MasonGuard in guards:
		add_child_autofree(each)
	await ticks(2)
	var nearest: float = INF
	for tick: int in 360:
		if tick % 30 == 0:
			for each: MasonGuard in guards:
				each.notice(Vector3(0.0, 0.0, -6.0))
		await ticks(1)
		nearest = minf(nearest, _level_distance(guards[0].global_position, guards[1].global_position))
	assert_gt(nearest, BALANCE.guard_apart_m - 0.05)
	var goal: Callable = func(each: MasonGuard) -> bool: return each.global_position.z < -5.0
	assert_true(guards.any(goal), "and one of them has come there")


## A bank 1.4 m wide with a pool beside it, whose surface has a mesh too, and she stands in his
## way so that the pool side is the shorter one.
func test_does_not_step_into_a_pool_when_he_goes_round_her() -> void:
	_add_ground(Vector3.ZERO, Vector3(1.4, 0.5, 40.0))
	await _bake()
	add_block(Vector3(3.7, -2.0, 0.0), Vector3(6.0, 0.5, 40.0))
	var surface: NavigationMesh = NavigationMesh.new()
	surface.vertices = PackedVector3Array([
		Vector3(0.7, 0.0, -20.0), Vector3(6.7, 0.0, -20.0), Vector3(6.7, 0.0, 20.0), Vector3(0.7, 0.0, 20.0),
	])
	surface.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	var deep: NavigationRegion3D = NavigationRegion3D.new()
	deep.navigation_mesh = surface
	deep.navigation_layers = LevelNavigation.DEEP
	add_child_autofree(deep)
	await _add_guard([Vector3(0.0, 0.0, 5.0)], Vector3(0.0, 0.0, -12.0))
	await _start_her(Vector3(0.1, 0.0, 0.0))
	guard.get_node("Target").call(&"hit", Vector3.ZERO)
	var lowest: float = 0.0
	for tick: int in 420:
		await ticks(1)
		lowest = minf(lowest, guard.global_position.y)
		assert_lt(guard.global_position.x, 0.75, "he keeps to the bank")
		if guard.global_position.x >= 0.75:
			break
	assert_gt(lowest, -0.1, "he never stepped down")


func test_comes_down_to_the_ground_while_he_stands_still() -> void:
	_add_floor()
	await _bake()
	await _add_guard([Vector3.ZERO])
	guard.global_position.y = 0.5
	await ticks(20)
	assert_almost_eq(guard.global_position.y, 0.0, 0.01)


## In the first tick of a level the rays do not find its ground yet.
func test_comes_down_to_ground_that_he_finds_later() -> void:
	guard = _make_guard([])
	guard.position = Vector3(0.0, 0.3, 0.0)
	add_child_autofree(guard)
	await ticks(10)
	assert_almost_eq(guard.global_position.y, 0.3, 0.001)
	_add_floor()
	await ticks(20)
	assert_almost_eq(guard.global_position.y, 0.0, 0.01)


func test_without_a_route_he_leaves_the_place_where_he_began() -> void:
	await _add_level()
	guard = _make_guard([], Enemy.NOWHERE, PLATFORM)
	guard.position = Vector3(1.0, BED_Y, -79.0)
	add_child_autofree(guard)
	await ticks(2)
	assert_almost_eq(guard.global_position.y, BED_Y, 0.05)
	WaterSystem.set_state_immediately(SURGE)
	await ticks(2)
	assert_almost_eq(guard.global_position, PLATFORM, Vector3.ONE * 0.05, "put onto the high ground")
	WaterSystem.set_state_immediately(DROUGHT)
	await ticks(2)
	assert_almost_eq(guard.global_position, Vector3(1.0, BED_Y, -79.0), Vector3.ONE * 0.05, "and back")
