extends PlayerTest
## What is seen of a feeler. The whiskers are the danger zone: they must neither promise more nor
## less than the blow of feeler.gd reaches, and they must come down when the blow falls. Also that
## script, shader and model agree on their numbers.
##
## The body gets one frame after every tick, because a busy test has few frames of its own.

const FEELER: PackedScene = preload("res://actors/feeler.tscn")
const DROUGHT: WaterSystem.State = WaterSystem.State.DROUGHT
const NOISE: StringName = &"player_run"
## Where the water stands in the drought.
const WATER_M: float = -1.5

var feeler: Feeler
var body: FeelerBody


func before_each() -> void:
	await until(func() -> bool: return not NoiseBus.is_masked(), 10.0)
	WaterSystem.set_state_immediately(DROUGHT)
	await ticks(2)


func after_each() -> void:
	if get_tree().physics_frame.is_connected(_give_frame):
		get_tree().physics_frame.disconnect(_give_frame)
	super()


# The reach


func test_calm_whiskers_show_how_far_it_strikes_on_all_sides() -> void:
	add_block(Vector3(0.0, -6.0, 0.0), Vector3(40.0, 0.5, 40.0))
	await start_feeler(Vector3.ZERO)
	var nearest: float = INF
	var farthest: float = 0.0
	for tick: int in 600:
		await ticks(1)
		if tick > 120:
			for tip: Vector3 in body.get_tips():
				nearest = minf(nearest, reach_of(tip))
				farthest = maxf(farthest, reach_of(tip))
	assert_between(farthest, BALANCE.feeler_reach_m - 0.05, BALANCE.feeler_reach_m + 0.001)
	assert_gt(nearest, BALANCE.feeler_reach_m * 0.9, "None of them looks shorter than the blow")
	var angles: Array[float] = []
	for tip: Vector3 in body.get_tips():
		angles.append(rad_to_deg(ahead_angle_to(tip)))
	assert_lt(angles.min(), -100.0)
	assert_gt(angles.max(), 100.0)


## The ring goes with it, or whoever stands before it would think that she is out of its reach.
func test_calm_whiskers_show_it_also_while_it_swims() -> void:
	add_block(Vector3(0.0, -6.0, 0.0), Vector3(40.0, 0.5, 40.0))
	await start_feeler(Vector3.ZERO)
	var nearest: float = INF
	for tick: int in 300:
		feeler.global_position.z -= BALANCE.feeler_swim_m_s * TICK_S
		await ticks(1)
		if tick > 120:
			for tip: Vector3 in body.get_tips():
				nearest = minf(nearest, reach_of(tip))
	assert_gt(nearest, BALANCE.feeler_reach_m * 0.9)


## Otherwise they would lie across its head after every turn.
func test_calm_whiskers_go_along_when_it_turns() -> void:
	add_block(Vector3(0.0, -6.0, 0.0), Vector3(40.0, 0.5, 40.0))
	await start_feeler(Vector3.ZERO)
	await ticks(60)
	for tick: int in 60:
		feeler.rotation.y += PI * TICK_S
		await ticks(1)
		var tips: PackedVector3Array = body.get_tips()
		# The two in the middle point nearly straight ahead and may do so on either side.
		for index: int in [0, 1, 2]:
			assert_gt(ahead_angle_to(tips[index]), 0.0, "On the left, %d in tick %d" % [index, tick])
			assert_lt(ahead_angle_to(tips[7 - index]), 0.0, "On the right, %d in tick %d" % [7 - index, tick])


## Whatever it does and wherever it swims.
func test_no_whisker_is_ever_longer_than_the_blow() -> void:
	add_block(Vector3(0.0, -6.0, 0.0), Vector3(40.0, 0.5, 40.0))
	await start_feeler(Vector3.ZERO)
	var farthest: float = 0.0
	for tick: int in 900:
		feeler.global_position.x = 3.0 * sin(tick * 0.012)
		feeler.rotation.y = tick * 0.03
		if tick == 200 or tick == 600:
			feeler._enter(Enemy.State.SEARCH)
		elif tick == 300:
			feeler._enter(Enemy.State.ATTACK)
		elif tick == 420:
			(feeler.get_node("Target") as Target).hit(Vector3.ZERO)
		await ticks(1)
		for tip: Vector3 in body.get_tips():
			farthest = maxf(farthest, reach_of(tip))
	assert_between(farthest, BALANCE.feeler_reach_m - 0.05, BALANCE.feeler_reach_m + 0.001)


## The leap begins enemy_windup_s after the whiskers have begun to rise, and the blow falls when it
## is over. Until shortly before the leap they stand upright, and when the blow falls all of them lie
## on the ground, at full reach, toward her.
func test_the_whiskers_come_down_when_the_blow_falls_and_as_far_as_it_reaches() -> void:
	add_block(Vector3(0.0, -6.0, 0.0), Vector3(40.0, 0.5, 40.0))
	await start_feeler(Vector3.ZERO)
	var victim: Target = add_target(Vector3(0.9, WATER_M, -0.9))
	await make_attack(victim.global_position)
	assert_true(await until(func() -> bool: return feeler.get_strike() == Enemy.Strike.WINDUP, 2.0))
	var heights: Array[float] = []
	while feeler.get_strike() == Enemy.Strike.WINDUP and heights.size() < 120:
		heights.append(body.get_whiskers_height())
		await ticks(1)
	assert_eq(feeler.get_strike(), Enemy.Strike.LEAP)
	assert_true(await until(func() -> bool: return feeler.get_strike() != Enemy.Strike.LEAP, 1.0))
	await ticks(1)
	var windup: int = roundi(BALANCE.enemy_windup_s / TICK_S)
	assert_between(heights.size(), windup - 1, windup + 2)
	assert_gt(heights[windup / 2], 1.2, "Upright half of the time before")
	assert_gt(heights[windup - 12], 1.2, "and a fifth of a second before")
	assert_lt(body.get_whiskers_height(), 0.05, "Down when it falls")
	for tip: Vector3 in body.get_tips():
		assert_almost_eq(reach_of(tip), BALANCE.feeler_reach_m, 0.03)
		assert_lt(absf(rad_to_deg(ahead_angle_to(tip))), 25.0, "In front of it")
	var ahead: Vector3 = -feeler.global_basis.z
	assert_gt(ahead.dot((victim.global_position - feeler.global_position).slide(Vector3.UP).normalized()), 0.98)


## The bell or a wound ends the blow. Then nothing may lash down.
func test_a_blow_that_is_broken_off_does_not_fall() -> void:
	add_block(Vector3(0.0, -6.0, 0.0), Vector3(40.0, 0.5, 40.0))
	await start_feeler(Vector3.ZERO)
	add_target(Vector3(0.9, WATER_M, 0.0))
	await make_attack(Vector3(0.9, WATER_M, 0.0))
	assert_true(await until(func() -> bool: return feeler.get_strike() == Enemy.Strike.WINDUP, 2.0))
	await ticks(20)
	feeler.retreat()
	var in_front: int = 0
	for tick: int in 60:
		await ticks(1)
		in_front = 0
		for tip: Vector3 in body.get_tips():
			if absf(ahead_angle_to(tip)) < 0.4 and tip.y < WATER_M + 0.1:
				in_front += 1
		assert_lt(in_front, 3, "tick %d" % tick)


# What tells the states apart


func test_alert_whiskers_rise_and_point_to_the_noise() -> void:
	add_block(Vector3(0.0, -6.0, 0.0), Vector3(40.0, 0.5, 40.0))
	await start_feeler(Vector3.ZERO)
	await ticks(60)
	assert_lt(body.get_whiskers_height(), 0.2, "Calm")
	var noise: Vector3 = feeler.global_position + Vector3(3.0, 0.0, 1.0)
	NoiseBus.emit_noise(noise, 10.0, NOISE)
	await ticks(60)
	assert_eq(feeler.get_state(), Enemy.State.SEARCH)
	assert_gt(body.get_whiskers_height(), 0.6, "Alert")
	var middle: Vector3 = Vector3.ZERO
	for tip: Vector3 in body.get_tips():
		middle += (tip - feeler.global_position).slide(Vector3.UP)
	assert_gt(middle.normalized().dot((noise - feeler.global_position).slide(Vector3.UP).normalized()), 0.95)


func test_a_wounded_one_drags_two_whiskers() -> void:
	add_block(Vector3(0.0, -6.0, 0.0), Vector3(40.0, 0.5, 40.0))
	await start_feeler(Vector3.ZERO)
	(feeler.get_node("Target") as Target).hit(Vector3.ZERO)
	await ticks(roundi((BALANCE.feeler_flee_s + 1.0) / TICK_S))
	assert_eq(feeler.get_state(), Enemy.State.IDLE)
	feeler._last_known = feeler.global_position + Vector3(0.0, 0.0, -3.0)
	feeler._enter(Enemy.State.SEARCH)
	await ticks(60)
	var limp: int = 0
	for tip: Vector3 in body.get_tips():
		if tip.y < WATER_M + 0.2:
			limp += 1
	assert_eq(limp, 2)


func test_the_dead_one_turns_over_and_its_whiskers_go_slack() -> void:
	add_block(Vector3(0.0, -2.6, 0.0), Vector3(20.0, 0.5, 20.0))
	await start_feeler(Vector3.ZERO)
	for index: int in BALANCE.feeler_hits_to_die:
		(feeler.get_node("Target") as Target).hit(Vector3.ZERO)
	await ticks(180)
	assert_almost_eq(condition_of(body).y, 1.0, 0.001, "Belly up")
	assert_lt(body.get_whiskers_height(), 0.06)
	await ticks(roundi((Feeler.DRIFTS_S + 2.0) / TICK_S) - 180)
	var above: int = 0
	for tip: Vector3 in body.get_tips():
		if tip.y > feeler.global_position.y + 0.2 and tip.y < WATER_M:
			above += 1
	assert_eq(above, FeelerBody.WHISKERS, "They trail above it while it sinks")
	await ticks(roundi(9.0 / TICK_S))
	for tip: Vector3 in body.get_tips():
		assert_almost_eq(tip.y, -2.6, 0.06, "On the ground")
	assert_almost_eq(condition_of(body).w, 1.0, 0.001, "It lies flat")


## In a surge the passage is full up to the ceiling, and no whisker looks for the surface.
func test_under_water_the_whiskers_float_around_it() -> void:
	add_block(Vector3(0.0, -2.6, 0.0), Vector3(20.0, 0.5, 20.0))
	# The top of the ceiling is lower than the place from which it feels for the ground above water.
	add_block(Vector3(0.0, 1.9, 0.0), Vector3(20.0, 0.1, 20.0))
	await start_feeler(Vector3.ZERO)
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	await ticks(240)
	assert_lt(feeler.global_position.y, 1.6)
	for tip: Vector3 in body.get_tips():
		assert_almost_eq(tip.y, feeler.global_position.y + 0.05, 0.1)


## Far away nothing of it moves. Whoever comes back sees it as it is now, and no whiskers that
## come up from where the water was before.
func test_after_a_time_out_of_view_all_is_in_its_place_at_once() -> void:
	add_block(Vector3(0.0, -2.6, 0.0), Vector3(20.0, 0.5, 20.0))
	await start_feeler(Vector3.ZERO)
	await ticks(30)
	var camera: Camera3D = Camera3D.new()
	camera.position = Vector3(0.0, 1.5, 100.0)
	add_child_autofree(camera)
	camera.make_current()
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	feeler.rotation.y = 2.5
	await ticks(120)
	for tip: Vector3 in body.get_tips():
		assert_lt(tip.y, WATER_M + 0.3, "Nobody sees it")
	camera.position.z = 3.0
	await ticks(3)
	for tip: Vector3 in body.get_tips():
		assert_almost_eq(tip.y, WaterSystem.get_height(), 0.15)
	var tips: PackedVector3Array = body.get_tips()
	assert_gt(ahead_angle_to(tips[1]), 0.0, "They have turned with it")
	assert_lt(ahead_angle_to(tips[6]), 0.0, "They have turned with it")


## It writhes for a moment. Whoever looks away and back must see what it does now.
func test_an_old_hit_is_not_seen_later() -> void:
	add_block(Vector3(0.0, -2.6, 0.0), Vector3(20.0, 0.5, 20.0))
	await start_feeler(Vector3.ZERO)
	var camera: Camera3D = Camera3D.new()
	camera.position = Vector3(0.0, 1.5, 3.0)
	add_child_autofree(camera)
	camera.make_current()
	await ticks(5)
	assert_eq(_seen_pain(), 0.0)
	(feeler.get_node("Target") as Target).was_hit.emit(Vector3(0.0, 0.0, 3.0))
	await ticks(5)
	assert_gt(_seen_pain(), 0.8, "right after the hit")
	camera.position.z = 100.0
	await ticks(ceili(FeelerBody.HURTS_S / TICK_S))
	camera.position.z = 3.0
	await ticks(3)
	assert_almost_eq(_seen_pain(), FeelerBody.BRUISED, 0.001, "long over; only the blood under the skin stays")


func _seen_pain() -> float:
	var skin: ShaderMaterial = (body.get_node("Model/Animal") as MeshInstance3D).material_override
	return (skin.get_shader_parameter(&"condition") as Vector4).z


# Walls and edges


func test_whiskers_and_head_do_not_go_through_a_wall() -> void:
	add_block(Vector3(0.0, -2.6, 0.0), Vector3(20.0, 0.5, 20.0))
	# Its surface is at x = -0.35.
	add_block(Vector3(-0.5, 2.0, 0.0), Vector3(0.3, 5.0, 20.0))
	await start_feeler(Vector3.ZERO)
	for yaw: float in [0.0, 1.0, PI * 0.5, 2.4]:
		feeler.rotation.y = yaw
		await ticks(150)
		for tip: Vector3 in body.get_tips():
			assert_gt(tip.x, -0.36, "A tip, turned by %.1f" % yaw)
		assert_gt(spine_of(body)[0].x, -0.33, "The snout, turned by %.1f" % yaw)


## The ledge beside a pool is 5 cm higher than its water.
func test_whiskers_and_head_lie_on_the_edge_of_the_pool() -> void:
	add_block(Vector3(0.0, -2.6, 0.0), Vector3(20.0, 0.5, 20.0))
	add_block(Vector3(5.3, WATER_M + 0.05, 0.0), Vector3(10.0, 1.4, 20.0))
	await start_feeler(Vector3.ZERO)
	feeler.rotation.y = -PI * 0.5
	await ticks(150)
	var on_ledge: int = 0
	for tip: Vector3 in body.get_tips():
		if tip.x > 0.32:
			on_ledge += 1
			assert_gt(tip.y, WATER_M + 0.05)
	assert_gt(on_ledge, 3)
	assert_gt(spine_of(body)[0].y, WATER_M + 0.1, "The snout is above the stone")


## Whoever stands behind the edge must see that the whiskers reach her, also if they do so by a
## few centimetres only. A wall at the same place stops them.
func test_whiskers_go_over_a_far_edge_but_not_into_a_far_wall() -> void:
	add_block(Vector3(0.0, -2.6, 0.0), Vector3(20.0, 0.5, 20.0))
	var edge: Block = add_block(Vector3(6.3, WATER_M + 0.05, 0.0), Vector3(10.0, 1.4, 20.0))
	await start_feeler(Vector3.ZERO)
	feeler.rotation.y = -PI * 0.5
	assert_gt(await farthest_x(), 1.34)
	edge.free()
	add_block(Vector3(6.3, 2.0, 0.0), Vector3(10.0, 5.0, 20.0))
	assert_lt(await farthest_x(), 1.3)


# Script, shaders and model


## The shader reads what the script writes, and the engine says nothing about a name or a length
## that does not fit.
func test_the_script_fills_everything_that_the_shaders_wait_for() -> void:
	add_block(Vector3(0.0, -2.6, 0.0), Vector3(20.0, 0.5, 20.0))
	await start_feeler(Vector3.ZERO)
	await ticks(200)
	for path: String in ["Model/Animal", "Model/Rings"]:
		var material: ShaderMaterial = (body.get_node(path) as MeshInstance3D).material_override
		var is_driven: bool = false
		var count: int = 0
		for line: String in material.shader.code.split("\n"):
			if line.begins_with("group_uniforms"):
				is_driven = line.contains("driven_by_the_script")
			elif is_driven and line.begins_with("uniform"):
				var name: String = line.get_slice(" ", 2).get_slice("[", 0).trim_suffix(";")
				assert_not_null(material.get_shader_parameter(name), "%s of %s" % [name, path])
				count += 1
		assert_gt(count, 2)
	var skin: String = (load("res://shaders/feeler.gdshader") as Shader).code
	assert_string_contains(skin, "const int SPINE = %d;" % FeelerBody.SPINE)
	assert_string_contains(skin, "const int WHISKERS = %d;" % FeelerBody.WHISKERS)
	assert_string_contains(skin, "const float SPINE_STEP = %s;" % FeelerBody.SPINE_STEP_M)
	var ring: String = (load("res://shaders/feeler_ring.gdshader") as Shader).code
	assert_string_contains(ring, "const int RINGS = %d;" % FeelerBody.RINGS)
	assert_eq(spine_of(body).size(), FeelerBody.SPINE)
	assert_eq((parameter(body, &"whiskers") as PackedVector3Array).size(), FeelerBody.WHISKERS * 3)


func test_the_model_has_the_whiskers_and_the_length_that_the_script_moves() -> void:
	var model: Node3D = autofree((load("res://models/feeler.glb") as PackedScene).instantiate())
	var mesh: ArrayMesh = (model.get_node("Animal") as MeshInstance3D).mesh
	assert_eq(mesh.get_surface_count(), 1, "One draw call")
	assert_lt(mesh.surface_get_array_index_len(0) / 3, 25000)
	var arrays: Array = mesh.surface_get_arrays(0)
	var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
	var places: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV2]
	var roots: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV]
	var found: Dictionary[int, Vector2] = {}
	var length: float = 0.0
	for index: int in points.size():
		var number: int = roundi(places[index].x)
		if number == 0:
			length = maxf(length, points[index].z)
		found[number] = Vector2(roots[index].x, FeelerBody.SPINE_STEP_M - places[index].y)
	assert_eq(found.size(), FeelerBody.WHISKERS + 1)
	for index: int in FeelerBody.WHISKERS:
		# The script begins the whisker near to where the model does.
		var root: Vector2 = Vector2(FeelerBody.ROOTS_ASIDE_M[index], FeelerBody.ROOTS_AHEAD_M[index])
		assert_lt(root.distance_to(found[index + 1]), 0.03, "%s and %s" % [root, found[index + 1]])
	assert_almost_eq(length, (FeelerBody.SPINE - 1) * FeelerBody.SPINE_STEP_M, 0.02)


func test_two_feelers_do_not_share_what_moves_them() -> void:
	add_block(Vector3(0.0, -2.6, 0.0), Vector3(20.0, 0.5, 20.0))
	await start_feeler(Vector3.ZERO)
	var other: Feeler = FEELER.instantiate()
	other.position = Vector3(4.0, WATER_M, 0.0)
	add_child_autofree(other)
	await ticks(3)
	var other_body: FeelerBody = other.get_node("Body")
	other_body._process(TICK_S)
	body._process(TICK_S)
	assert_gt(spine_of(body)[0].distance_to(spine_of(other_body)[0]), 3.0)


# Helpers


func start_feeler(place: Vector3) -> void:
	await ticks(2)
	feeler = FEELER.instantiate()
	feeler.position = Vector3(place.x, WaterSystem.get_height(), place.z)
	add_child_autofree(feeler)
	body = feeler.get_node("Body")
	body.set_process(false)
	await ticks(3)
	get_tree().physics_frame.connect(_give_frame)


func _give_frame() -> void:
	if is_instance_valid(body) and body.is_inside_tree():
		body._process(TICK_S)


func add_target(feet_at: Vector3) -> Target:
	var target: Target = Target.new()
	target.is_player = true
	target.position = feet_at
	add_child_autofree(target)
	return target


## It stays where it is, because there is no navigation here.
func make_attack(place: Vector3) -> void:
	for index: int in 100:
		if feeler.get_state() == Enemy.State.ATTACK:
			return
		NoiseBus.emit_noise(place, 14.0, NOISE)
		await ticks(1)
	fail_test("It does not attack")


## How far a place is from the middle of the feeler in plan, as feeler.gd measures it.
func reach_of(place: Vector3) -> float:
	return Vector2(place.x - feeler.global_position.x, place.z - feeler.global_position.z).length()


## Where the farthest tip comes to while it feels about for six seconds.
func farthest_x() -> float:
	await ticks(150)
	var farthest: float = -INF
	for tick: int in 360:
		await ticks(1)
		for tip: Vector3 in body.get_tips():
			farthest = maxf(farthest, tip.x)
	return farthest


## 0 is straight ahead.
func ahead_angle_to(place: Vector3) -> float:
	return (-feeler.global_basis.z).signed_angle_to((place - feeler.global_position).slide(Vector3.UP), Vector3.UP)


func parameter(of: FeelerBody, name: StringName) -> Variant:
	return ((of.get_node("Model/Animal") as MeshInstance3D).material_override as ShaderMaterial).get_shader_parameter(name)


func spine_of(of: FeelerBody) -> PackedVector3Array:
	return parameter(of, &"spine")


func condition_of(of: FeelerBody) -> Vector4:
	return parameter(of, &"condition")
