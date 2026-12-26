extends PlayerTest
## The player in water: wading, swimming on the surface, ceilings below it, climbing out.

const BED_Y: float = -3.0
const WATER: PackedScene = preload("res://level/water_surface.tscn")
## Eyes above the water at which a swimmer is on the surface, neither under it nor flying.
const LEAST_EYES_M: float = 0.05
const MOST_EYES_M: float = 0.3


## A basin with its bed far below every level but the drought.
func _add_basin(bed_y: float = BED_Y) -> void:
	add_block(Vector3(0.0, bed_y, 0.0), Vector3(40.0, 0.5, 40.0))


func _eyes_above_water() -> float:
	return player.get_eyes().y - WaterSystem.get_height()


func _next_pictures(count: int) -> void:
	for picture: int in count:
		await get_tree().process_frame


func _is_swimming() -> bool:
	return player.get_motion() == Player.Motion.SWIM


func test_wades_the_slower_the_deeper_the_water_is() -> void:
	var speeds: Array[float] = []
	var depths: Array[float] = [0.2, 0.5, 0.8, 1.15]
	for index: int in depths.size():
		add_block(Vector3(10.0 * index, -depths[index], 0.0), Vector3(8.0, 0.5, 40.0))
	await start_at(Vector3(0.0, 0.0, 15.0))
	for key: Key in [KEY_W, KEY_SHIFT]:
		press(key)
	for index: int in depths.size():
		player.place_at(Vector3(10.0 * index, -depths[index], 15.0))
		await ticks(60)
		speeds.append(await measure_speed())
		assert_almost_eq(player.get_depth(), depths[index], 0.001)
		assert_eq(player.get_motion(), Player.Motion.WALK)
		assert_false(player.is_under_water())
	assert_almost_eq(speeds[0], BALANCE.run_speed_m_s, 0.01, "shallow water does not slow her")
	assert_lt(speeds[1], speeds[0] - 0.3)
	assert_lt(speeds[2], speeds[1] - 0.3)
	assert_between(speeds[3], BALANCE.wade_speed_m_s, BALANCE.wade_speed_m_s + 0.3, "almost up to swimming")


func test_swims_on_the_surface() -> void:
	_add_basin()
	await start_at(Vector3(0.0, -1.2, 10.0))
	await ticks(60)
	assert_true(_is_swimming())
	assert_between(_eyes_above_water(), LEAST_EYES_M, MOST_EYES_M)
	press(KEY_W)
	press(KEY_SHIFT)
	await ticks(60)
	assert_almost_eq(await measure_speed(), BALANCE.swim_speed_m_s, 0.01)
	assert_almost_eq(player.get_depth(), BALANCE.swim_from_m, 0.01)


func test_never_dives_whichever_way_she_looks() -> void:
	_add_basin()
	await start_at(Vector3(0.0, -1.2, 10.0))
	for pitch: float in [-1.5, 1.5]:
		player.turn_to(0.0, pitch)
		press(KEY_W)
		press(KEY_C)
		for tick: int in 180:
			await ticks(1)
			if tick > 20 and (_eyes_above_water() < LEAST_EYES_M or _eyes_above_water() > MOST_EYES_M):
				fail_test("eyes %.2f m above the water" % _eyes_above_water())
				break
		release(KEY_W)
		release(KEY_C)
	assert_lt(feet().z, 3.0)


func test_a_fall_into_the_water_ends_at_the_surface() -> void:
	_add_basin(-8.0)
	add_block(Vector3(0.0, 4.0, 10.0), Vector3(4.0, 0.3, 4.0))
	await start_at(Vector3(0.0, 4.0, 9.0))
	press(KEY_W)
	assert_true(await until(_is_swimming, 5.0))
	var lowest: float = INF
	for tick: int in 90:
		await ticks(1)
		lowest = minf(lowest, _eyes_above_water())
	assert_gt(lowest, 0.0, "her eyes stay above it")


func test_rises_and_falls_with_the_water() -> void:
	_add_basin(-1.45)
	WaterSystem.set_state_immediately(WaterSystem.State.DROUGHT)
	await start_at(Vector3.ZERO + Vector3.DOWN * 1.45)
	assert_almost_eq(player.get_depth(), 0.0, 0.001)
	WaterSystem.request_state(WaterSystem.State.SURGE)
	while WaterSystem.is_moving():
		await ticks(10)
		var depth: float = WaterSystem.get_height() + 1.45
		if player.is_under_water() or _is_swimming() != (depth > BALANCE.swim_from_m + 0.02):
			if absf(depth - BALANCE.swim_from_m) > 0.03:
				fail_test("rising, at a depth of %.2f" % depth)
				break
	await ticks(30)
	assert_almost_eq(player.get_depth(), BALANCE.swim_from_m, 0.01)
	WaterSystem.request_state(WaterSystem.State.DROUGHT)
	while WaterSystem.is_moving():
		await ticks(10)
		if player.is_under_water():
			fail_test("falling, under water at %.2f" % WaterSystem.get_height())
			break
	await ticks(30)
	assert_eq(player.get_motion(), Player.Motion.WALK)
	assert_almost_eq(feet().y, -1.45, 0.001, "stands on the bed again")


func test_is_on_the_surface_at_once_when_the_water_is_put_there() -> void:
	_add_basin(-1.45)
	WaterSystem.set_state_immediately(WaterSystem.State.DROUGHT)
	await start_at(Vector3.DOWN * 1.45)
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	await ticks(2)
	assert_almost_eq(player.get_depth(), BALANCE.swim_from_m, 0.01)
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	await ticks(2)
	assert_almost_eq(player.get_depth(), BALANCE.swim_from_m, 0.01)
	player.place_at(Vector3(3.0, -1.45, 0.0))
	await ticks(2)
	assert_almost_eq(player.get_depth(), BALANCE.swim_from_m, 0.01, "also when she is put into it")


func test_walks_out_of_the_water_over_steps() -> void:
	_add_basin()
	for index: int in 9:
		add_block(Vector3(0.0, -1.45 + 0.194 * (index + 1), -0.28 * index), Vector3(2.0, 0.194, 0.28))
	add_block(Vector3(0.0, 0.3, -4.38), Vector3(2.0, 0.5, 4.0))
	await start_at(Vector3(0.0, -1.2, 3.0))
	press(KEY_W)
	assert_true(await until(func() -> bool: return feet().z < -4.0, 8.0))
	assert_almost_eq(feet().y, 0.3, 0.001)
	assert_true(player.is_on_ground())
	release(KEY_W)
	press(KEY_S)
	assert_true(await until(func() -> bool: return feet().z > 2.0, 8.0))
	assert_true(_is_swimming(), "and back into it")


## A passage 3 m high whose ceiling is below the surface of a surge, with a beam below it.
func _add_passage(with_beam: bool) -> void:
	add_block(Vector3(0.0, -1.45, 0.0), Vector3(40.0, 0.5, 40.0))
	add_block(Vector3(0.0, 5.0, 0.0), Vector3(3.0, 3.4, 12.0))
	for side: float in [-1.0, 1.0]:
		add_block(Vector3(side * 2.0, 5.0, 0.0), Vector3(1.0, 6.45, 12.0))
	if with_beam:
		add_block(Vector3(0.0, 1.6, -2.0), Vector3(3.0, 0.4, 0.3))


func test_is_pressed_under_a_ceiling_and_swims_along_it() -> void:
	for with_beam: bool in [false, true]:
		_add_passage(with_beam)
		WaterSystem.set_state_immediately(WaterSystem.State.DROUGHT)
		await start_at(Vector3(0.0, -1.45, 0.0))
		WaterSystem.request_state(WaterSystem.State.SURGE)
		await until(func() -> bool: return not WaterSystem.is_moving(), 41.0)
		await ticks(10)
		assert_true(_is_swimming())
		assert_true(player.is_under_water())
		assert_between(player.get_eyes().y, 1.0, 1.6, "right under the ceiling")
		press(KEY_W)
		await ticks(30)
		assert_almost_eq(await measure_speed(20), BALANCE.swim_speed_m_s, 0.02)
		assert_true(await until(func() -> bool: return feet().z < -7.0, 8.0), "out of the passage")
		assert_true(await until(func() -> bool: return not player.is_under_water(), 3.0), "and up")
		await ticks(60)
		assert_almost_eq(player.get_depth(), BALANCE.swim_from_m, 0.01)
		release(KEY_W)
		press(KEY_S)
		await ticks(300)
		assert_lt(feet().z, -6.0, "she does not dive back into it")
		assert_false(player.is_under_water())
		release(KEY_S)
		player.free()
		for block: Node in find_children("*", "Block", false, false):
			block.free()


## The water itself draws what she sees under it, as one picture before her own camera.
func test_she_sees_the_murk_under_water_and_is_rid_of_it_above() -> void:
	_add_passage(false)
	WaterSystem.set_state_immediately(WaterSystem.State.DROUGHT)
	await start_at(Vector3(0.0, -1.45, 0.0))
	var camera: Camera3D = player.get_node("Camera")
	var water: Node3D = add_child_autofree(WATER.instantiate())
	var below: MeshInstance3D = water.get_node("Below")
	pictures_often()
	# The water draws it in its first pictures too, so that the shader is ready.
	await _next_pictures(4)
	assert_false(below.is_visible_in_tree(), "dry")
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	assert_true(await until(player.is_under_water, 2.0))
	press(KEY_W)
	for pitch: float in [-1.2, 0.0, 1.2]:
		player.turn_to(0.0, pitch)
		await _next_pictures(2)
		assert_true(_is_swimming() and player.is_under_water())
		assert_same(get_viewport().get_camera_3d(), camera)
		assert_true(below.is_visible_in_tree(), "she looks at %.1f" % pitch)
		assert_ne(below.layers & camera.cull_mask, 0, "her camera shows it")
		var bounds: AABB = (below.global_transform * below.get_aabb()).grow(below.extra_cull_margin)
		assert_true(bounds.has_point(camera.global_position), "and never leaves it out")
		var height: float = (below.material_override as ShaderMaterial).get_shader_parameter(&"water_height")
		assert_eq(height, WaterSystem.get_height())
		assert_lt(camera.global_position.y, height, "her eyes are under it")
	player.turn_to(0.0, 0.0)
	assert_true(await until(func() -> bool: return feet().z < -7.0 and not player.is_under_water(), 12.0), "out of the passage")
	await ticks(60)
	for pitch: float in [-1.2, 0.0, 1.2]:
		player.turn_to(0.0, pitch)
		await _next_pictures(2)
		assert_true(_is_swimming() and not player.is_under_water())
		assert_false(below.is_visible_in_tree(), "on the surface she looks at %.1f" % pitch)


func test_the_water_can_rise_over_her_in_a_low_gap() -> void:
	add_block(Vector3(0.0, -1.45, 0.0), Vector3(20.0, 0.5, 20.0))
	add_block(Vector3(0.0, 4.0, 0.0), Vector3(20.0, 4.35, 2.0))
	WaterSystem.set_state_immediately(WaterSystem.State.DROUGHT)
	await start_at(Vector3(0.0, -1.45, 2.0))
	press(KEY_C)
	press(KEY_W)
	assert_true(await until(func() -> bool: return feet().z < 0.0, 4.0))
	release(KEY_W)
	release(KEY_C)
	WaterSystem.request_state(WaterSystem.State.SURGE)
	assert_true(await until(player.is_under_water, 41.0), "the water rises over her")
	await ticks(300)
	assert_true(player.is_crouching(), "still in the gap")
	assert_true(player.is_under_water())
	press(KEY_W)
	assert_true(await until(func() -> bool: return feet().z < -1.5, 4.0), "gets out of it")
	assert_true(await until(func() -> bool: return not player.is_under_water(), 4.0), "and up")


func test_does_not_crouch_her_eyes_under_water() -> void:
	add_block(Vector3(0.0, -0.4, 0.0), Vector3(10.0, 0.5, 40.0))
	add_block(Vector3(10.0, -1.0, 0.0), Vector3(10.0, 0.5, 40.0))
	await start_at(Vector3(0.0, -0.4, 0.0))
	press(KEY_C)
	await ticks(30)
	assert_true(player.is_crouching(), "in shallow water")
	player.place_at(Vector3(10.0, -1.0, 0.0))
	await ticks(30)
	assert_false(player.is_crouching(), "in deep water")
	assert_false(player.is_under_water())


func test_climbs_out_over_low_edges_only() -> void:
	_add_basin()
	var edges: Dictionary[float, bool] = {
		-0.5: true, 0.0: true, 0.3: true, BALANCE.climb_out_m: true,
		BALANCE.climb_out_m + 0.05: false, 0.6: false, 1.0: false,
	}
	var x: float = -9.0
	for edge: float in edges:
		add_block(Vector3(x, edge, -2.0), Vector3(3.0, 2.0, 2.0))
		if player == null or not is_instance_valid(player):
			await start_at(Vector3(x, -1.2, 1.0))
		# Not quite straight.
		player.place_at(Vector3(x, -1.2, 0.0), 0.3)
		await ticks(10)
		press(KEY_W)
		if edges[edge]:
			assert_true(
				await until(func() -> bool: return player.is_on_ground() and feet().y > -0.6, 3.0), "edge at %.2f" % edge
			)
			assert_almost_eq(feet().y, edge, 0.002)
		else:
			for tick: int in 180:
				await ticks(1)
				if feet().y > -1.1 or not _is_swimming():
					fail_test("edge at %.2f: feet at %.2f" % [edge, feet().y])
					break
			assert_almost_eq(player.get_depth(), BALANCE.swim_from_m, 0.01, "edge at %.2f" % edge)
		release(KEY_W)
		x += 3.0


func test_climbs_into_a_boat_that_moves() -> void:
	_add_basin()
	# The sizes of the ferry: a floor low above the water between two higher sides.
	var boat: Node3D = add_child_autofree(Node3D.new())
	for part: Array in [
		[Vector3(0.0, -0.06, 0.0), Vector3(1.2, 0.27, 4.3)],
		[Vector3(-0.56, 0.05, 0.0), Vector3(0.08, 0.5, 4.3)],
		[Vector3(0.56, 0.05, 0.0), Vector3(0.08, 0.5, 4.3)],
	]:
		var block: Block = Block.new()
		block.position = part[0]
		block.size = part[1]
		block.collision_layer = 1 << 1
		boat.add_child(block)
	await start_at(Vector3(2.0, -1.2, 0.5), PI * 0.5)
	press(KEY_W)
	for tick: int in 240:
		boat.position += Vector3(0.0, 0.0, 0.3) * TICK_S
		await ticks(1)
		if player.is_on_ground():
			release(KEY_W)
	assert_almost_eq(feet().y, 0.075, 0.002, "on the floor of the boat")
	assert_between(feet().x - boat.position.x, -0.5, 0.5)
	assert_almost_eq(player.velocity.z, 0.3, 0.02, "and goes along")


func test_a_passing_boat_pushes_her_aside() -> void:
	_add_basin()
	var boat: Block = add_block(Vector3(-3.0, 0.3, 0.0), Vector3(1.2, 0.6, 4.3))
	boat.collision_layer = 1 << 1
	await start_at(Vector3(0.0, -1.2, 0.3))
	for tick: int in 180:
		boat.position.x += 1.3 * TICK_S
		await ticks(1)
		if player.is_under_water() or feet().x < boat.position.x + 0.8:
			fail_test("at %s, boat at %.2f" % [feet(), boat.position.x])
			break
	assert_true(_is_swimming())
	press(KEY_W)
	await ticks(60)
	assert_almost_eq(await measure_speed(20), BALANCE.swim_speed_m_s, 0.05, "and she can swim on")


func test_the_lifted_tier_stays_out_of_reach() -> void:
	_add_basin(0.3)
	add_block(Vector3(0.0, 2.4 + BALANCE.lowest_tier_lift_m, -3.0), Vector3(8.0, 0.15, 4.0))
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	await start_at(Vector3(0.0, 1.3, 1.0))
	press(KEY_W)
	for tick: int in 300:
		await ticks(1)
		if not _is_swimming() or absf(player.get_depth() - BALANCE.swim_from_m) > 0.01:
			fail_test("feet at %s" % feet())
			break
	assert_true(_is_swimming(), "she passes below it, in the air above the water")


func test_falling_water_does_not_leave_her_hanging_on_an_edge() -> void:
	_add_basin(-1.45)
	add_block(Vector3(0.3, 1.0, 0.0), Vector3(0.1, 2.45, 10.0))
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	await start_at(Vector3(0.05, 1.3, 0.0))
	WaterSystem.request_state(WaterSystem.State.DROUGHT)
	await until(func() -> bool: return not WaterSystem.is_moving(), 41.0)
	await ticks(60)
	assert_true(player.is_on_ground())
	var on_the_wall: bool = absf(feet().y - 1.0) < 0.01
	assert_true(on_the_wall or absf(feet().y + 1.45) < 0.01, "stands on the bed or on the wall, at %s" % feet())
