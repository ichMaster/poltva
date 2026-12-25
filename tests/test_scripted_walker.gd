extends GutTest
## The scripted walker on a small course of blocks. What the stations of a route do to her is
## shown by a stand-in for the player that follows her contract in the simplest way, so that
## these tests judge the walker and not her movement.

const PLAYER: PackedScene = preload("res://player/player.tscn")
const BALANCE: Balance = preload("res://data/balance.tres")
## The top of the floor. High enough to stay out of the water of the working state.
const FLOOR_Y: float = 1.0

## As it is before the first walk. A walker that leaves the engine fast would otherwise be
## compared with what the test before it has left.
var _normal_speed: Array[float]


func before_all() -> void:
	_normal_speed = _engine_speed()


func after_each() -> void:
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)


func test_walks_around_a_corner_and_up_a_ramp() -> void:
	_floor()
	_block(Vector3(0.0, FLOOR_Y + 1.0, -8.0), Vector3(3.0, 2.0, 4.0), Block.Form.RAMP)
	_block(Vector3(0.0, FLOOR_Y + 1.0, -12.0), Vector3(3.0, 2.0, 4.0))
	var walker: ScriptedWalker = _walker(_player(Vector3(5.0, FLOOR_Y, 0.0)))
	var top: Vector3 = Vector3(0.0, FLOOR_Y + 2.0, -12.0)
	var result: WalkResult = await walker.walk([
		WalkStep.to(Vector3(0.0, FLOOR_Y, 0.0)), WalkStep.to(top)])
	assert_true(result.is_ok(), result.describe())
	assert_almost_eq(result.position, top, Vector3(0.3, 0.1, 0.3))
	assert_almost_eq(result.highest.y, top.y, 0.1)
	assert_almost_eq(result.lowest.y, FLOOR_Y, 0.1)
	var on_foot_s: float = (5.0 + 12.0) / BALANCE.walk_speed_m_s
	assert_almost_eq(result.seconds, on_foot_s, on_foot_s * 0.1, "simulated seconds")
	assert_almost_eq(result.step_seconds[0] + result.step_seconds[1], result.seconds, 0.001)
	_assert_all_let_go()


func test_runs_with_the_key_for_running() -> void:
	_floor()
	var walker: ScriptedWalker = _walker(_player(Vector3(0.0, FLOOR_Y, 10.0)))
	var result: WalkResult = await walker.walk([WalkStep.run_to(Vector3(0.0, FLOOR_Y, -12.0))])
	assert_true(result.is_ok(), result.describe())
	assert_almost_eq(result.seconds, 22.0 / BALANCE.run_speed_m_s, 0.5)


func test_reports_the_step_at_which_she_is_stuck() -> void:
	_floor()
	_block(Vector3(0.0, FLOOR_Y + 1.5, -5.0), Vector3(20.0, 3.0, 1.0))
	var walker: ScriptedWalker = _walker(_player(Vector3(0.0, FLOOR_Y, 0.0)))
	var behind: Vector3 = Vector3(0.0, FLOOR_Y, -10.0)
	var result: WalkResult = await walker.walk([
		WalkStep.wait(1.0), WalkStep.to(behind), WalkStep.to(Vector3(0.0, FLOOR_Y, 5.0))])
	assert_false(result.is_ok())
	assert_eq(result.failed_step, 1)
	assert_eq(result.step_seconds.size(), 2, "the steps after it are left out")
	assert_almost_eq(result.position, Vector3(0.0, FLOOR_Y, -4.2), Vector3.ONE * 0.05, "in front of the wall")
	assert_eq(result.target, behind)
	assert_eq(result.motion, Player.Motion.WALK)
	var expected_s: float = 1.0 + 4.2 / BALANCE.walk_speed_m_s + ScriptedWalker.STUCK_S
	assert_almost_eq(result.seconds, expected_s, 0.5)
	for part: String in ["step 1", "stuck", "5.80 m", "WALK"]:
		assert_string_contains(result.describe(), part)
	_assert_all_let_go()


func test_the_height_of_the_place_counts_for_the_arrival() -> void:
	_floor()
	var walker: ScriptedWalker = _walker(_player(Vector3.UP * FLOOR_Y))
	var above: Vector3 = Vector3(0.0, FLOOR_Y + 3.0, -4.0)
	var result: WalkResult = await walker.walk([WalkStep.to(above)])
	assert_string_contains(result.problem, "3.00 m too low")
	result = await walker.walk([WalkStep.to(Vector3(0.0, FLOOR_Y + 0.5, -4.0))])
	assert_true(result.is_ok(), result.describe())
	result = await walker.walk([WalkStep.to(above).at_any_height()])
	assert_true(result.is_ok(), result.describe())


func test_a_step_ends_at_its_time_limit() -> void:
	_floor()
	var walker: ScriptedWalker = _walker(_player(Vector3.UP * FLOOR_Y))
	var result: WalkResult = await walker.walk([WalkStep.to(Vector3(0.0, FLOOR_Y, -15.0)).within(2.0)])
	assert_string_contains(result.problem, "time limit")
	assert_almost_eq(result.seconds, 2.0, 0.05)
	assert_almost_eq(result.position.z, -2.0 * BALANCE.walk_speed_m_s, 0.3)


func test_waits_for_a_time_and_for_a_condition() -> void:
	_floor()
	var walker: ScriptedWalker = _walker(_player(Vector3.UP * FLOOR_Y))
	WaterSystem.request_state(WaterSystem.State.DROUGHT)
	var result: WalkResult = await walker.walk([
		WalkStep.wait(5.0),
		WalkStep.wait_until(func() -> bool: return not WaterSystem.is_moving())])
	assert_true(result.is_ok(), result.describe())
	assert_almost_eq(result.step_seconds[0], 5.0, 0.05)
	assert_almost_eq(result.seconds, BALANCE.water_transition_s, 0.1, "the water keeps the same time")
	result = await walker.walk([WalkStep.wait_until(func() -> bool: return false, 3.0)])
	assert_string_contains(result.problem, "condition")
	assert_almost_eq(result.seconds, 3.0, 0.05)


func test_rides_until_it_has_arrived() -> void:
	var raft: AnimatableBody3D = add_child_autofree(Raft.new())
	var walker: ScriptedWalker = _walker(_player(Vector3.UP * FLOOR_Y))
	var result: WalkResult = await walker.walk([
		WalkStep.wait(0.5), WalkStep.ride_until(func() -> bool: return raft.position.x >= 6.0, 10.0)])
	assert_true(result.is_ok(), result.describe())
	assert_almost_eq(result.position, Vector3(6.0, FLOOR_Y, 0.0), Vector3.ONE * 0.3, "carried along")


func test_uses_a_thing_by_looking_at_it_and_pressing_e() -> void:
	_floor()
	var player: StandIn = _stand_in(Vector3(0.0, FLOOR_Y, 0.0))
	var lever: Interactable = _lever(Vector3(1.0, FLOOR_Y + 0.6, -4.8))
	watch_signals(lever)
	var walker: ScriptedWalker = _walker(player)
	var result: WalkResult = await walker.walk([
		WalkStep.to(Vector3(0.0, FLOOR_Y, -4.0)), WalkStep.use(lever), WalkStep.wait(1.0)])
	assert_true(result.is_ok(), result.describe())
	assert_signal_emit_count(lever, "used", 1)
	_assert_all_let_go()


func test_reports_a_thing_that_does_not_react() -> void:
	_floor()
	var lever: Interactable = _lever(Vector3(0.0, FLOOR_Y + 1.0, -4.0))
	var walker: ScriptedWalker = _walker(_stand_in(Vector3(0.0, FLOOR_Y, 0.0)))
	var result: WalkResult = await walker.walk([WalkStep.use(lever)])
	assert_string_contains(result.problem, "E did nothing, 4.0")
	assert_almost_eq(result.seconds, ScriptedWalker.USE_S, 0.05)


func test_crouches_under_a_beam_and_stands_up_again() -> void:
	_floor()
	_block(Vector3(0.0, FLOOR_Y + 1.6, -4.0), Vector3(20.0, 1.0, 1.0))
	for key_switches: bool in [false, true]:
		var label: String = "C switches" if key_switches else "C is held"
		var player: StandIn = _stand_in(Vector3(0.0, FLOOR_Y, 0.0))
		player.crouch_key_switches = key_switches
		var walker: ScriptedWalker = _walker(player)
		var result: WalkResult = await walker.walk([WalkStep.to(Vector3(0.0, FLOOR_Y, -8.0))])
		assert_string_contains(result.problem, "stuck", label + ": too low to walk through")
		var under: Array[bool] = []
		result = await walker.walk([
			WalkStep.crouch_to(Vector3(0.0, FLOOR_Y, -4.0)),
			WalkStep.wait(2.0),
			WalkStep.wait_until(func() -> bool:
				under.append(player.is_crouching())
				return true),
			WalkStep.crouch_to(Vector3(0.0, FLOOR_Y, -5.5)),
			WalkStep.to(Vector3(0.0, FLOOR_Y, -10.0))])
		assert_true(result.is_ok(), "%s: %s" % [label, result.describe()])
		assert_eq(under, [true] as Array[bool], label + ": she stays down while she waits")
		assert_false(player.is_crouching(), label)
		player.free()


func test_says_so_when_she_does_not_crouch() -> void:
	_floor()
	var player: StandIn = _stand_in(Vector3(0.0, FLOOR_Y, 0.0))
	player.can_crouch = false
	var walker: ScriptedWalker = _walker(player)
	var result: WalkResult = await walker.walk([WalkStep.crouch_to(Vector3(0.0, FLOOR_Y, -4.0))])
	assert_string_contains(result.problem, "does not crouch")
	# A swimmer need not crouch, so there it is the wall that stops her.
	_block(Vector3(0.0, FLOOR_Y + 1.5, -5.0), Vector3(20.0, 3.0, 1.0))
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	result = await walker.walk([WalkStep.crouch_to(Vector3(0.0, FLOOR_Y, -8.0))])
	assert_eq(result.motion, Player.Motion.SWIM)
	assert_string_contains(result.problem, "stuck")


func test_climbs_rungs_up_and_down() -> void:
	_floor()
	# The rungs hang on a wall that faces +z. Its top is the upper floor.
	_block(Vector3(0.0, FLOOR_Y + 2.0, -7.0), Vector3(6.0, 4.0, 4.0))
	var rungs: Rungs = _rungs(Vector3(1.0, FLOOR_Y, -5.0), 4.0)
	var walker: ScriptedWalker = _walker(_stand_in(Vector3(-2.0, FLOOR_Y, -4.4)))
	var upstairs: Vector3 = Vector3(-1.0, FLOOR_Y + 4.0, -7.0)
	var result: WalkResult = await walker.walk([
		WalkStep.climb_up(rungs), WalkStep.to(upstairs), WalkStep.climb_down(rungs),
		WalkStep.to(Vector3(-2.0, FLOOR_Y, 0.0))])
	assert_true(result.is_ok(), result.describe())
	assert_almost_eq(result.highest.y, upstairs.y, 0.05)
	assert_eq(result.motions, [Player.Motion.WALK, Player.Motion.CLIMB, Player.Motion.WALK,
		Player.Motion.CLIMB, Player.Motion.WALK] as Array[Player.Motion])
	var climb_s: float = 4.0 / BALANCE.climb_speed_m_s
	assert_between(result.step_seconds[0], climb_s, climb_s + 4.0)
	assert_between(result.step_seconds[2], climb_s, climb_s + 4.0)
	_assert_all_let_go()


func test_climbs_down_into_the_water_and_out_of_it() -> void:
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	var water_y: float = BALANCE.water_level_surge_m
	_block(Vector3(0.0, water_y - 3.5, 0.0), Vector3(20.0, 1.0, 20.0))
	_block(Vector3(0.0, water_y - 1.0, -7.0), Vector3(6.0, 4.0, 4.0))
	var top_y: float = water_y + 1.0
	var rungs: Rungs = _rungs(Vector3(0.0, water_y - 3.0, -5.0), 4.0)
	var walker: ScriptedWalker = _walker(_stand_in(Vector3(1.0, top_y, -8.0)))
	var out_there: Vector3 = Vector3(0.0, water_y, 3.0)
	var result: WalkResult = await walker.walk([WalkStep.climb_down(rungs), WalkStep.to(out_there).at_any_height()])
	assert_true(result.is_ok(), result.describe())
	assert_eq(result.motion, Player.Motion.SWIM)
	assert_between(result.lowest.y, water_y - 2.0, water_y - 1.0, "she stops climbing where she can swim")
	result = await walker.walk([WalkStep.climb_up(rungs)])
	assert_true(result.is_ok(), result.describe())
	assert_eq(result.motion, Player.Motion.WALK)
	assert_almost_eq(result.position.y, top_y, 0.05)


func test_reports_rungs_that_lead_nowhere() -> void:
	_floor()
	_block(Vector3(0.0, FLOOR_Y + 2.0, -7.0), Vector3(6.0, 4.0, 4.0))
	# A lid over the head of the climber.
	_block(Vector3(0.0, FLOOR_Y + 4.1, -4.0), Vector3(6.0, 0.2, 2.0))
	var rungs: Rungs = _rungs(Vector3(0.0, FLOOR_Y, -5.0), 4.0)
	var walker: ScriptedWalker = _walker(_stand_in(Vector3(0.0, FLOOR_Y, 0.0)))
	var result: WalkResult = await walker.walk([WalkStep.climb_up(rungs)])
	assert_string_contains(result.problem, "below the top of the rungs")
	assert_eq(result.motion, Player.Motion.CLIMB)
	_assert_all_let_go()


func test_does_not_climb_by_accident() -> void:
	_floor()
	_block(Vector3(0.0, FLOOR_Y + 2.0, -7.0), Vector3(6.0, 4.0, 4.0))
	_rungs(Vector3(0.0, FLOOR_Y, -5.0), 4.0)
	var walker: ScriptedWalker = _walker(_stand_in(Vector3(0.0, FLOOR_Y, 0.0)))
	var result: WalkResult = await walker.walk([WalkStep.to(Vector3(0.0, FLOOR_Y, -8.0))])
	assert_string_contains(result.problem, "took hold of rungs")


func test_notes_the_zones_in_order() -> void:
	# Zone 4 lies above the end of zone 2. A ramp leads up to it, outside both.
	_zone(2, Vector3(0.0, 0.0, 0.0), Vector3(4.0, 1.0, 10.0))
	_zone(4, Vector3(0.0, 4.0, -3.0), Vector3(4.0, 1.0, 4.0))
	_block(Vector3(0.0, 0.0, 7.0), Vector3(12.0, 1.0, 4.0))
	_block(Vector3(4.0, 2.5, 0.0), Vector3(3.0, 4.0, 10.0), Block.Form.RAMP)
	_block(Vector3(3.0, 4.0, -6.5), Vector3(5.0, 1.0, 3.0))
	var walker: ScriptedWalker = _walker(_player(Vector3(0.0, 0.5, 4.0)))
	var result: WalkResult = await walker.walk([
		WalkStep.to(Vector3(0.0, 0.5, -4.0)).named("under zone 4"),
		WalkStep.to(Vector3(0.0, 0.5, 7.0)),
		WalkStep.to(Vector3(4.0, 0.5, 6.0)),
		WalkStep.to(Vector3(4.0, 4.5, -6.0)),
		WalkStep.to(Vector3(1.0, 4.5, -6.0)),
		WalkStep.to(Vector3(0.0, 4.5, -3.0)).named("in zone 4")])
	assert_true(result.is_ok(), result.describe())
	assert_eq(result.zones, [2, 4] as Array[int])


func test_measures_how_long_her_eyes_are_under_water() -> void:
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	_block(Vector3(0.0, -0.5, 0.0), Vector3(10.0, 1.0, 10.0))
	var player: StandIn = _stand_in(Vector3.ZERO)
	player.can_swim = false
	var walker: ScriptedWalker = _walker(player)
	var result: WalkResult = await walker.walk([WalkStep.wait(3.0)])
	assert_almost_eq(result.under_water_s, 3.0, 0.05, "her eyes are at %.2f m" % player.get_eyes().y)
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	result = await walker.walk([WalkStep.wait(3.0)])
	assert_almost_eq(result.under_water_s, 0.0, 0.001)


func test_time_runs_fast_in_the_same_small_steps() -> void:
	_floor()
	var player: StandIn = _stand_in(Vector3.UP * FLOOR_Y)
	var walker: ScriptedWalker = _walker(player)
	var started_ms: int = Time.get_ticks_msec()
	await walker.walk([WalkStep.wait(60.0)])
	var real_s: float = (Time.get_ticks_msec() - started_ms) / 1000.0
	gut.p("60 simulated seconds took %.2f s" % real_s)
	assert_lt(real_s, 30.0)
	assert_almost_eq(player.shortest_step_s, 1.0 / 60.0, 1e-9)
	assert_almost_eq(player.longest_step_s, 1.0 / 60.0, 1e-9)
	_assert_all_let_go()


func test_lets_go_when_it_is_freed_on_the_way() -> void:
	_floor()
	var walker: ScriptedWalker = ScriptedWalker.new(_player(Vector3.UP * FLOOR_Y))
	add_child(walker)
	walker.walk([WalkStep.run_to(Vector3(0.0, FLOOR_Y, -15.0))])
	await wait_physics_frames(5)
	assert_true(Input.is_action_pressed(&"move_forward"))
	assert_true(Input.is_action_pressed(&"run"))
	walker.free()
	_assert_all_let_go()


func _engine_speed() -> Array[float]:
	return [Engine.time_scale, Engine.physics_ticks_per_second, Engine.max_physics_steps_per_frame,
		OS.low_processor_usage_mode_sleep_usec]


func _assert_all_let_go() -> void:
	for key: StringName in ScriptedWalker.KEYS:
		assert_false(Input.is_action_pressed(key), "%s is released" % key)
	assert_eq(_engine_speed(), _normal_speed, "the engine runs at its normal speed again")


func _walker(player: Player) -> ScriptedWalker:
	return add_child_autofree(ScriptedWalker.new(player))


func _player(feet: Vector3) -> Player:
	var player: Player = PLAYER.instantiate()
	add_child_autofree(player)
	player.place_at(feet)
	return player


func _stand_in(feet: Vector3) -> StandIn:
	var player: CharacterBody3D = PLAYER.instantiate()
	player.set_script(StandIn)
	add_child_autofree(player)
	var stand_in: StandIn = player as StandIn
	stand_in.place_at(feet)
	return stand_in


func _block(middle: Vector3, size: Vector3, form: Block.Form = Block.Form.BOX) -> Block:
	var block: Block = Block.new()
	block.size = size
	block.form = form
	block.position = middle
	return add_child_autofree(block)


func _floor() -> void:
	_block(Vector3(0.0, FLOOR_Y - 0.5, 0.0), Vector3(40.0, 1.0, 40.0))


func _rungs(foot: Vector3, height: float) -> Rungs:
	var rungs: Rungs = Rungs.new()
	rungs.height = height
	rungs.position = foot
	return add_child_autofree(rungs)


func _lever(place: Vector3) -> Interactable:
	var lever: Interactable = Interactable.new()
	lever.position = place
	return add_child_autofree(lever)


func _zone(number: int, middle: Vector3, size: Vector3) -> void:
	var zone: Zone = Zone.new()
	zone.number = number
	var ground: Node3D = Node3D.new()
	ground.name = "Floor"
	zone.add_child(ground)
	var block: Block = Block.new()
	block.size = size
	block.position = middle
	ground.add_child(block)
	add_child_autofree(zone)


## A floor that moves 1 m/s toward +x until x = 6.
class Raft extends AnimatableBody3D:
	func _init() -> void:
		position = Vector3(0.0, FLOOR_Y - 0.5, 0.0)
		collision_layer = 2
		var shape: CollisionShape3D = CollisionShape3D.new()
		var box: BoxShape3D = BoxShape3D.new()
		box.size = Vector3(4.0, 1.0, 4.0)
		shape.shape = box
		add_child(shape)

	func _physics_process(delta: float) -> void:
		position.x = minf(position.x + delta, 6.0)


## Does what the contract of Player and Rungs says, without steps, smoothness or sound. The
## names of its own parts begin with "stand_in", so that they never meet one of Player.
class StandIn extends Player:
	const STAND_IN_TALL_M: float = 1.7
	const STAND_IN_LOW_M: float = 1.0

	var crouch_key_switches: bool = false
	var can_crouch: bool = true
	var can_swim: bool = true
	var shortest_step_s: float = INF
	var longest_step_s: float = 0.0
	var stand_in_motion: Motion = Motion.WALK
	var stand_in_is_low: bool = false
	var stand_in_rungs: Rungs
	var stand_in_goes_down: bool = false
	var stand_in_pitch: float = 0.0
	var stand_in_body: CapsuleShape3D = CapsuleShape3D.new()
	var stand_in_shape: CollisionShape3D = CollisionShape3D.new()

	func _ready() -> void:
		for shape: Node in find_children("*", "CollisionShape3D", true, false):
			(shape as CollisionShape3D).disabled = true
		stand_in_body.radius = 0.3
		stand_in_shape.shape = stand_in_body
		add_child(stand_in_shape)
		_stand_in_resize(STAND_IN_TALL_M)

	func _process(_delta: float) -> void:
		pass

	func _physics_process(delta: float) -> void:
		shortest_step_s = minf(shortest_step_s, delta)
		longest_step_s = maxf(longest_step_s, delta)
		_stand_in_crouch()
		_stand_in_use()
		if stand_in_motion == Motion.CLIMB:
			_stand_in_climb(delta)
		else:
			_stand_in_move(delta)

	func _stand_in_resize(height: float) -> void:
		stand_in_body.height = height
		stand_in_shape.position.y = height * 0.5

	func _stand_in_crouch() -> void:
		var wanted: bool = Input.is_action_pressed(&"crouch")
		if crouch_key_switches:
			wanted = stand_in_is_low != Input.is_action_just_pressed(&"crouch")
		if wanted == stand_in_is_low or not can_crouch:
			return
		if not wanted:
			_stand_in_resize(STAND_IN_TALL_M)
			if test_move(global_transform.translated(Vector3.UP * 0.05), Vector3.ZERO):
				_stand_in_resize(STAND_IN_LOW_M)
				return
		stand_in_is_low = wanted
		_stand_in_resize(STAND_IN_LOW_M if wanted else STAND_IN_TALL_M)

	func _stand_in_use() -> void:
		if not Input.is_action_just_pressed(&"interact"):
			return
		var view: Vector3 = Basis.from_euler(Vector3(stand_in_pitch, rotation.y, 0.0)) * Vector3.FORWARD
		var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			get_eyes(), get_eyes() + view * 2.0, 1 | Interactable.PHYSICS_LAYER)
		ray.collide_with_areas = true
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty() and hit["collider"] is Interactable:
			(hit["collider"] as Interactable).use(self)

	func _stand_in_move(delta: float) -> void:
		var wish: float = Input.get_axis(&"move_back", &"move_forward")
		var forward: Vector3 = -global_basis.z
		var depth: float = WaterSystem.get_height() - global_position.y
		stand_in_motion = Motion.SWIM if can_swim and depth > 1.2 else Motion.WALK
		var speed: float = 1.5 if stand_in_motion == Motion.SWIM else 1.2 if stand_in_is_low else 2.2
		velocity = forward * wish * speed + Vector3.UP * (velocity.y - 9.8 * delta)
		if stand_in_motion == Motion.SWIM:
			velocity.y = (depth - 1.3) * 3.0
		move_and_slide()
		if wish <= 0.0:
			return
		for node: Node in get_tree().get_nodes_in_group(Rungs.GROUP):
			var rungs: Rungs = node as Rungs
			var local: Vector3 = rungs.to_local(global_position)
			var toward: float = forward.dot(rungs.get_forward())
			if absf(local.x) > rungs.width * 0.5:
				continue
			var from_below: bool = toward > 0.7 and local.z > 0.0 and local.z < 0.6 and local.y < rungs.height - 0.5
			var from_above: bool = toward < -0.7 and local.z > -0.1 and local.z < 0.5 and absf(local.y - rungs.height) < 0.3
			if (from_below or from_above) and local.y > -0.3:
				stand_in_motion = Motion.CLIMB
				stand_in_rungs = rungs
				stand_in_goes_down = from_above

	func _stand_in_climb(delta: float) -> void:
		var way: float = Input.get_axis(&"move_back", &"move_forward")
		stand_in_goes_down = stand_in_goes_down and way > 0.0
		if stand_in_goes_down:
			way = -1.0
		var up: float = stand_in_rungs.to_local(global_position).y + way * 1.5 * delta
		velocity = Vector3.ZERO
		if way > 0.0 and test_move(global_transform, Vector3.UP * 0.05):
			return
		if up >= stand_in_rungs.height:
			stand_in_motion = Motion.WALK
			global_position = stand_in_rungs.get_landing()
		elif up <= 0.0 or (way < 0.0 and WaterSystem.get_height() - global_position.y > 1.3):
			stand_in_motion = Motion.WALK
		else:
			global_position = stand_in_rungs.climber_at(up)

	func turn_to(yaw: float, pitch: float = 0.0) -> void:
		rotation.y = yaw
		stand_in_pitch = pitch

	func get_motion() -> Motion:
		return stand_in_motion

	func is_crouching() -> bool:
		return stand_in_is_low

	func is_under_water() -> bool:
		return get_eyes().y < WaterSystem.get_height()

	func get_eyes() -> Vector3:
		return global_position + Vector3.UP * (0.9 if stand_in_is_low else 1.58)

	func place_at(feet: Vector3, yaw: float = 0.0) -> void:
		global_position = feet
		velocity = Vector3.ZERO
		stand_in_motion = Motion.WALK
		turn_to(yaw)
