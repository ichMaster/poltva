extends LevelWalkTest
## The three loads that hang from the vaults of the zones 5 and 6: where they hang, that they are
## noticed, that a harpoon brings them down, whom they strike, what is heard of them, and that they
## shut no way. A failure hangs up again what has come down since the last checkpoint, and a loaded
## game finds on the ground what lay there.

const SOLID: int = 1 | 2
const NAMES: Array[StringName] = [&"PassagePool", &"SluicePool", &"SluiceGates"]
## Under which of them a feeler swims in a drought.
const OVER_POOLS: Array[StringName] = [&"PassagePool", &"SluicePool"]
const TICK_S: float = WalkClock.STEP_S
## Longer than the longest fall.
const FALL_S: float = 4.0
const PLAYER_HEIGHT_M: float = 1.75

var _clock: WalkClock = WalkClock.new()
var _noises: Array[Dictionary] = []
var _file: String = ScratchFiles.path_of("hanging_loads.json")


func has_enemies() -> bool:
	return true


func before_each() -> void:
	super()
	WaterSystem.set_state_immediately(DROUGHT)
	player.place_at(START)
	_clock.speed_up()
	_noises.clear()
	NoiseBus.noise_emitted.connect(_on_noise)
	await _ticks(3)
	# A bell of the test before this one, which hides every noise.
	await _until(func() -> bool: return not NoiseBus.is_masked(), 10.0)


func after_each() -> void:
	NoiseBus.noise_emitted.disconnect(_on_noise)
	_clock.restore()
	super()
	SaveGame.delete(_file)
	QuestState.save_file = ""
	QuestState.prepare_new_game()
	QuestState.start_level(Transform3D.IDENTITY)


func _on_noise(place: Vector3, radius: float, source: StringName) -> void:
	_noises.append({"place": place, "radius": radius, "source": source})


func _load_noises() -> Array[Dictionary]:
	return _noises.filter(func(noise: Dictionary) -> bool: return noise["source"] == HangingLoad.NOISE)


func _ticks(count: int) -> void:
	for index: int in count:
		await get_tree().physics_frame


func _until(condition: Callable, seconds: float) -> bool:
	for index: int in ceili(seconds / TICK_S):
		if condition.call():
			return true
		await get_tree().physics_frame
	return condition.call()


func _load_named(load_name: StringName) -> HangingLoad:
	return level.get_node("HangingLoads/%s" % load_name)


func _all() -> Array[HangingLoad]:
	var result: Array[HangingLoad] = []
	result.assign(get_tree().get_nodes_in_group(HangingLoad.GROUP))
	return result


func _enemy(enemy_name: String) -> Enemy:
	return level.get_node("Enemies/%s" % enemy_name)


## They keep still where the test puts them, and can still be struck.
func _hold_enemies() -> void:
	for enemy: Node in get_tree().get_nodes_in_group(Enemy.GROUP):
		enemy.set_physics_process(false)


func _look_at(place: Vector3) -> void:
	var way: Vector3 = place - player.get_eyes()
	player.turn_to(atan2(-way.x, -way.z), atan2(way.y, Vector2(way.x, way.z).length()))


func _push(button: MouseButton) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = button
		event.pressed = pressed
		Input.parse_input_event(event)
	Input.flush_buffered_events()
	await _ticks(1)


func _is_free(from: Vector3, to: Vector3) -> bool:
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, SOLID)
	return level.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _hit_by_ray(from: Vector3, to: Vector3) -> Vector3:
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, SOLID)
	return level.get_world_3d().direct_space_state.intersect_ray(ray).get("position", Vector3.INF)


func _drop(what: HangingLoad) -> void:
	(what.get_node("Swing/Load/RopeArea") as Shootable).strike(what.global_position)
	assert_eq(what.get_motion(), HangingLoad.Motion.FALLS)
	assert_true(await _until(func() -> bool: return what.get_motion() == HangingLoad.Motion.LIES, FALL_S), "%s lies" % what.name)


## Whether something that falls there comes to rest on the heap.
func _is_heap_solid(what: HangingLoad) -> bool:
	var ground: StaticBody3D = what.get_node("Heap/Ground")
	var above: Vector3 = ground.global_position + Vector3.UP
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		above, above + Vector3.DOWN * 2.0, ground.collision_layer)
	return what.get_world_3d().direct_space_state.intersect_ray(ray).get("collider") == ground


func _assert_hangs(what: HangingLoad) -> void:
	assert_eq(what.get_motion(), HangingLoad.Motion.HANGS, what.name)
	assert_true((what.get_node("Swing/Load") as Node3D).visible, what.name)
	assert_true((what.get_node("Swing/Load/Glass") as Node3D).is_visible_in_tree(), "%s: its lantern burns" % what.name)
	assert_true((what.get_node("Lamp") as Light3D).visible, what.name)
	assert_false((what.get_node("Heap") as Node3D).visible, what.name)
	assert_false(_is_heap_solid(what), what.name)
	assert_false((what.get_node("RopeEnd") as Node3D).visible, what.name)
	assert_true((what.get_node("Swing/Load/RopeArea") as Shootable).enabled, what.name)


func _assert_lies(what: HangingLoad) -> void:
	assert_eq(what.get_motion(), HangingLoad.Motion.LIES, what.name)
	assert_false((what.get_node("Swing/Load") as Node3D).visible, what.name)
	assert_false((what.get_node("Lamp") as Light3D).visible, "%s: its lantern is out" % what.name)
	assert_true((what.get_node("Heap") as Node3D).visible, what.name)
	assert_true(_is_heap_solid(what), what.name)
	assert_true((what.get_node("RopeEnd") as Node3D).visible, what.name)
	assert_false((what.get_node("Swing/Load/RopeArea") as Shootable).enabled, what.name)
	var place: Vector3 = what.global_position
	assert_almost_eq((what.get_node("Heap") as Node3D).global_position, Vector3(place.x, what.falls_to_y, place.z), Vector3.ONE * 0.001, what.name)


# Where they hang


func test_they_hang_from_the_vault_over_pools_and_over_the_way_of_a_guard() -> void:
	var loads: Array[HangingLoad] = _all()
	assert_eq(loads.map(func(what: HangingLoad) -> StringName: return what.name), NAMES)
	assert_true(loads.any(func(what: HangingLoad) -> bool: return what.kind == HangingLoad.Kind.NET))
	assert_true(loads.any(func(what: HangingLoad) -> bool: return what.kind == HangingLoad.Kind.SACKS))
	for what: HangingLoad in loads:
		var top: Vector3 = what.global_position
		assert_true(Zone.number_at(get_tree(), Vector3(top.x, 0.0, top.z)) in [5, 6], what.name)
		assert_almost_eq(_hit_by_ray(top + Vector3.DOWN * 0.3, top + Vector3.UP), Vector3(top.x, top.y, top.z), Vector3.ONE * 0.11, "%s: the ring is at the vault" % what.name)
		assert_almost_eq(_hit_by_ray(what.get_bottom(), what.get_bottom() + Vector3.DOWN * 9.0).y, what.falls_to_y, 0.02, "%s: the ground" % what.name)
		# Nothing solid stands where it hangs and falls.
		var space: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
		var tube: BoxShape3D = BoxShape3D.new()
		tube.size = Vector3(0.9, top.y - what.falls_to_y - 0.2, 0.9)
		space.shape = tube
		space.transform.origin = Vector3(top.x, (top.y + what.falls_to_y) * 0.5, top.z)
		space.collision_mask = SOLID
		assert_eq(level.get_world_3d().direct_space_state.intersect_shape(space, 1).size(), 0, "%s: free to fall" % what.name)
	for load_name: StringName in OVER_POOLS:
		var what: HangingLoad = _load_named(load_name)
		assert_gt(WaterSystem.get_height() - what.falls_to_y, BALANCE.feeler_depth_m, "%s: deep enough for a feeler" % load_name)
	var over: Vector3 = _load_named(&"SluiceGates").global_position
	var guard: MasonGuard = _enemy("GuardChannel")
	assert_true(guard.route.any(func(place: Marker3D) -> bool:
		return Vector2(place.global_position.x - over.x, place.global_position.z - over.z).length() < 0.3), "he stands under it")


## The feelers go under the two that hang over pools by themselves.
func test_feelers_swim_under_them_by_themselves() -> void:
	var nearest: Dictionary[StringName, float] = {}
	for second: int in 90 * 4:
		await _ticks(15)
		for load_name: StringName in OVER_POOLS:
			for enemy: Node in get_tree().get_nodes_in_group(Enemy.GROUP):
				if enemy is Feeler:
					var way: Vector3 = (enemy as Feeler).global_position - _load_named(load_name).global_position
					nearest[load_name] = minf(nearest.get(load_name, INF), Vector2(way.x, way.z).length())
	gut.p("nearest: %s" % nearest)
	for load_name: StringName in OVER_POOLS:
		assert_lt(nearest[load_name], BALANCE.load_strikes_within_m + 0.3, load_name)


## A light on the rope, a slow swing and a creak. The models cast no shadow, because a moving one
## would have the shadows of the lamps around it drawn anew in every frame.
func test_they_are_noticed() -> void:
	for what: HangingLoad in _all():
		_assert_hangs(what)
		var swing: Node3D = what.get_node("Swing")
		var most_deg: float = 0.0
		var creaks: int = 0
		var creak: AudioStreamPlayer3D = what.get_node("Swing/Load/Creak")
		for tick: int in 9 * 60:
			await _ticks(1)
			most_deg = maxf(most_deg, absf(swing.rotation_degrees.x))
			creaks += int(creak.playing)
		assert_between(most_deg, 1.0, 4.0, "%s swings a little" % what.name)
		assert_gt(creaks, 0, "%s creaks" % what.name)
		assert_eq(what.find_children("*", "Light3D", true, false).size(), 1)
		assert_false((what.get_node("Lamp") as Light3D).shadow_enabled)
		for mesh: GeometryInstance3D in what.find_children("*", "GeometryInstance3D", true, false):
			assert_eq(mesh.cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "%s, %s" % [what.name, mesh.name])


## In a surge the first one hangs under water, and its lantern is out until the water has gone.
func test_the_lantern_is_out_under_water() -> void:
	var what: HangingLoad = _load_named(&"PassagePool")
	WaterSystem.set_state_immediately(SURGE)
	await _ticks(3)
	var is_flooded: bool = (what.get_node("Swing/Load") as Node3D).global_position.y < WaterSystem.get_height()
	assert_eq((what.get_node("Lamp") as Light3D).visible, not is_flooded)
	WaterSystem.set_state_immediately(DROUGHT)
	await _ticks(3)
	_assert_hangs(what)


## She sees it, and the feeler below it, before she has to go past the pool. And the first lamp that
## she can shoot out hangs in plain sight beyond.
func test_the_first_one_is_seen_from_the_usual_way_before_it_is_needed() -> void:
	var what: HangingLoad = _load_named(&"PassagePool")
	var pool_begins_z: float = -36.0
	var seen_from: int = 0
	for place: Vector3 in PASSAGE:
		if place.z < pool_begins_z:
			continue
		var eyes: Vector3 = place + Vector3.UP * (player.get_eyes().y - player.global_position.y)
		var way: Vector3 = what.get_middle() - eyes
		if _is_free(eyes, what.get_middle()) and way.length() < 12.0:
			seen_from += 1
			assert_lt(rad_to_deg(atan2(way.y, Vector2(way.x, way.z).length())), 30.0, "she need not look up")
	assert_gte(seen_from, 2, "places before the pool")
	var lamp: ZoneLamp = level.get_node("WalledUpPassage/Lights/Middle")
	assert_true(lamp.can_break())
	assert_true(_is_free(Vector3(1.05, BED_Y + 1.6, -43.5), lamp.get_flame()), "seen as soon as she is past the pool")


# Shooting


## With the gun, from where she stands on dry ground. Rope and load both do it.
func test_a_harpoon_brings_each_of_them_down() -> void:
	# A failure would bring them back to their places, and one of them is on the platform.
	for enemy: Node in get_tree().get_nodes_in_group(Enemy.GROUP):
		enemy.free()
	var stands: Dictionary[StringName, Vector3] = {
		&"PassagePool": Vector3(1.05, BED_Y, -36.4), &"SluicePool": Vector3(4.0, PLATFORM_Y, -82.0),
		&"SluiceGates": Vector3(1.0, BED_Y, -89.4),
	}
	var weapons: PlayerWeapons = player.get_node("Camera/Weapons")
	player.place_at(stands[&"PassagePool"])
	await _ticks(3)
	await _push(MOUSE_BUTTON_LEFT)
	for at_rope: bool in [true, false]:
		for load_name: StringName in stands:
			var what: HangingLoad = _load_named(load_name)
			player.place_at(stands[load_name])
			await _ticks(40)
			assert_true(weapons.is_gun_out())
			weapons.set_harpoons(1)
			var aim: Vector3 = (what.get_node("Swing/Load/RopeArea") as Node3D).global_position if at_rope else what.get_middle()
			if at_rope and what.rope_m > 1.0:
				aim = (what.get_node("Swing/Load") as Node3D).global_position + Vector3.UP * 0.6
			_look_at(aim)
			_noises.clear()
			await _push(MOUSE_BUTTON_LEFT)
			assert_true(await _until(func() -> bool: return what.get_motion() == HangingLoad.Motion.FALLS, 1.0), "%s falls" % load_name)
			assert_true(await _until(func() -> bool: return what.get_motion() == HangingLoad.Motion.LIES, FALL_S), "%s lies" % load_name)
			await _ticks(2)
			_assert_lies(what)
			var heard: Array[Dictionary] = _load_noises()
			assert_eq(heard.size(), 1, "%s: one noise" % load_name)
			assert_eq(heard[0]["radius"], BALANCE.load_noise_radius_m)
			var meets_y: float = maxf(WaterSystem.get_height(), what.falls_to_y) if load_name in OVER_POOLS else what.falls_to_y
			assert_almost_eq(heard[0]["place"], Vector3(what.global_position.x, meets_y, what.global_position.z), Vector3(0.15, 0.02, 0.15), "it swings a little")
			var crash: AudioStreamPlayer3D = what.get_node("Crash")
			assert_same(crash.stream, Sounds.of(&"load_splash" if load_name in OVER_POOLS else &"load_falls"))
		QuestState.checkpoint_restored.emit(1, player.global_transform)
		await _ticks(2)
		for what: HangingLoad in _all():
			_assert_hangs(what)


func test_the_wrench_does_not_reach_them() -> void:
	player.place_at(Vector3(0.95, BED_Y, -39.5))
	await _ticks(3)
	_look_at(_load_named(&"PassagePool").get_middle())
	_hold_enemies()
	await _push(MOUSE_BUTTON_RIGHT)
	await _ticks(60)
	_assert_hangs(_load_named(&"PassagePool"))


# Whom they strike


func test_it_kills_a_feeler_below_it() -> void:
	for load_name: StringName in OVER_POOLS:
		var feeler: Feeler = _enemy("FeelerPoolA" if load_name == &"PassagePool" else "FeelerSluiceNearDryWay")
		var what: HangingLoad = _load_named(load_name)
		feeler.set_physics_process(false)
		feeler.global_position = Vector3(what.global_position.x + 0.3, -1.75, what.global_position.z - 0.2)
		await _ticks(2)
		await _drop(what)
		assert_true(feeler.is_dead(), load_name)


func test_it_sends_off_a_guard_below_it() -> void:
	var guard: MasonGuard = _enemy("GuardChannel")
	var what: HangingLoad = _load_named(&"SluiceGates")
	guard.set_physics_process(false)
	guard.global_position = Vector3(what.global_position.x, BED_Y, what.global_position.z)
	await _ticks(2)
	await _drop(what)
	assert_eq(guard.get_state(), Enemy.State.RETREAT)
	guard.set_physics_process(true)
	assert_true(await _until(func() -> bool: return Vector2(guard.global_position.x - what.global_position.x, guard.global_position.z - what.global_position.z).length() > 3.0, 10.0), "he leaves over the heap")


## He goes his round, and the load falls when he stands under it.
func test_it_meets_a_guard_who_goes_his_round() -> void:
	var guard: MasonGuard = _enemy("GuardChannel")
	var what: HangingLoad = _load_named(&"SluiceGates")
	assert_true(await _until(func() -> bool:
		return Vector2(guard.global_position.x - what.global_position.x, guard.global_position.z - what.global_position.z).length() < 0.25, 90.0), "he comes")
	await _drop(what)
	assert_eq(guard.get_state(), Enemy.State.RETREAT)


func test_nobody_beside_it_is_struck() -> void:
	_hold_enemies()
	var guard: MasonGuard = _enemy("GuardChannel")
	var what: HangingLoad = _load_named(&"SluiceGates")
	guard.global_position = Vector3(what.global_position.x + 1.2, BED_Y, what.global_position.z)
	player.place_at(Vector3(what.global_position.x, BED_Y, what.global_position.z + 1.2))
	await _ticks(2)
	await _drop(what)
	assert_ne(guard.get_state(), Enemy.State.RETREAT)
	assert_eq((player.get_node("Condition") as PlayerCondition).get_hits(), 0)


## One hit of the three, whatever the load does to the others.
func test_it_hurts_her_once_if_she_stands_under_it() -> void:
	for enemy: Node in get_tree().get_nodes_in_group(Enemy.GROUP):
		enemy.free()
	var what: HangingLoad = _load_named(&"SluiceGates")
	player.place_at(Vector3(what.global_position.x, BED_Y, what.global_position.z))
	await _ticks(3)
	await _drop(what)
	assert_eq((player.get_node("Condition") as PlayerCondition).get_hits(), 1)
	await _ticks(30)
	assert_true(player.is_on_ground(), "and she stands on the heap")
	var result: WalkResult = await walker.walk([WalkStep.to(Vector3(0.4, BED_Y, what.global_position.z + 1.0))])
	assert_true(result.is_ok(), result.describe())


func test_the_feelers_around_hear_the_crash_and_go_there() -> void:
	# Far from the pool, where no feeler notices her.
	var what: HangingLoad = _load_named(&"SluiceGates")
	var feeler: Feeler = _enemy("FeelerSluiceNearDryWay")
	assert_eq(feeler.get_state(), Enemy.State.IDLE)
	assert_lt(feeler.global_position.distance_to(what.global_position), BALANCE.load_noise_radius_m)
	await _drop(what)
	assert_eq(feeler.get_state(), Enemy.State.SEARCH)
	assert_almost_eq(feeler._last_known, Vector3(what.global_position.x, what.falls_to_y, what.global_position.z), Vector3.ONE * 0.05)


# Her way


## All three are down, and she goes along the usual way, and over the heap on the dry way too. In
## the surge nothing lies at the surface.
func test_they_shut_no_way() -> void:
	for enemy: Node in get_tree().get_nodes_in_group(Enemy.GROUP):
		enemy.free()
	for what: HangingLoad in _all():
		await _drop(what)
		var heap: CylinderShape3D = (what.get_node("Heap/Ground/Shape") as CollisionShape3D).shape
		assert_lte(heap.height, BALANCE.step_height_m, "%s: no higher than a step" % what.name)
		assert_true((what.get_node("Heap/Ground") as Node).is_in_group(&"not_in_navigation"))
		for place: Vector3 in PASSAGE:
			assert_gt(Vector2(place.x - what.global_position.x, place.z - what.global_position.z).length(), 1.2, "%s lies beside her way" % what.name)
	var through: WalkResult = await walk(DROUGHT, Vector3(0.1, BED_Y, -29.0), passage_to_sluice(-29.5))
	assert_true(through.is_ok(), through.describe())
	var over: WalkResult = await walk(DROUGHT, Vector3(-1.7, BED_Y, -89.0), [
		WalkStep.to(Vector3(-1.7, BED_Y, -92.4)), WalkStep.to(Vector3(-1.7, BED_Y, -89.0))])
	assert_true(over.is_ok(), "over the heap: %s" % over.describe())


# After a failure, and in a loaded game


func test_a_failure_hangs_up_what_has_fallen_since_the_checkpoint() -> void:
	for enemy: Node in get_tree().get_nodes_in_group(Enemy.GROUP):
		enemy.free()
	await _drop(_load_named(&"PassagePool"))
	QuestState.checkpoint_reached.emit(3)
	await _drop(_load_named(&"SluiceGates"))
	_noises.clear()
	QuestState.checkpoint_restored.emit(3, player.global_transform)
	await _ticks(3)
	_assert_lies(_load_named(&"PassagePool"))
	_assert_hangs(_load_named(&"SluiceGates"))
	assert_eq(_load_noises().size(), 0, "without a sound")
	# While one is falling, too.
	var what: HangingLoad = _load_named(&"SluicePool")
	(what.get_node("Swing/Load/BodyArea") as Shootable).strike(Vector3.ZERO)
	await _ticks(20)
	QuestState.checkpoint_restored.emit(3, player.global_transform)
	await _ticks(3)
	_assert_hangs(what)
	await _drop(what)


func test_a_loaded_game_finds_on_the_ground_what_lay_there() -> void:
	for enemy: Node in get_tree().get_nodes_in_group(Enemy.GROUP):
		enemy.free()
	QuestState.save_file = _file
	await _drop(_load_named(&"SluicePool"))
	QuestState.begin_stage(4)
	await _drop(_load_named(&"PassagePool"))
	assert_eq(SaveGame.read_from(_file).things_taken, [&"HangingLoads/SluicePool"] as Array[StringName])
	walker.free()
	player.free()
	level.free()
	assert_true(QuestState.prepare_saved_game())
	_noises.clear()
	level = add_child_autofree(LEVEL.instantiate())
	player = add_child_autofree(PLAYER.instantiate())
	walker = add_child_autofree(ScriptedWalker.new(player))
	await _ticks(3)
	_assert_lies(_load_named(&"SluicePool"))
	_assert_hangs(_load_named(&"PassagePool"))
	_assert_hangs(_load_named(&"SluiceGates"))
	assert_eq(_load_noises().size(), 0)
	# And the next checkpoint writes the same again.
	QuestState.save_game()
	assert_eq(SaveGame.read_from(_file).things_taken, [&"HangingLoads/SluicePool"] as Array[StringName])
