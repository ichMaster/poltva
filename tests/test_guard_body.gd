extends PlayerTest
## How the three guards look: that they are different men and cheap to draw, that no foot slides at
## the speeds of the balance, that the postures can be told apart from afar, that the blow is seen
## when it lands, and that what hangs, falls or lies does so on the ground under it. The test moves
## a guard by hand and says what he shows, so nothing here depends on what guards decide.

const GUARD: PackedScene = preload("res://actors/mason_guard.tscn")
const MODEL: PackedScene = preload("res://models/mason_guard.glb")
const MOST_TRIANGLES: int = 12000
## The ball of a foot is a joint 22 mm above the sole. The foot stands when it is not higher than
## this, and above the second height no part of the boot is seen to be in the ground.
const STANDS_M: float = 0.030
const SOLE_M: float = 0.010
## A change of the posture in one tick that nobody sees as a jump: 12 m/s, as fast as a fist.
const JUMP_M: float = 0.2
const FEET: Array[StringName] = [&"toes_r", &"toes_l"]
const HANDS: Array[StringName] = [&"hand_r", &"hand_l"]

var _row: Node3D
var _guard: MasonGuard
var _body: GuardBody
var _skeleton: Skeleton3D
var _man: int = 0


func before_each() -> void:
	WaterSystem.set_state_immediately(WaterSystem.State.DROUGHT)
	_add_man(0)


## Puts one of the three men at the origin, facing -Z.
func _add_man(man: int) -> void:
	_man = man
	_row = Node3D.new()
	for index: int in man:
		_row.add_child(Node.new())
	_guard = GUARD.instantiate()
	_row.add_child(_guard)
	add_child_autofree(_row)
	_guard.set_physics_process(false)
	_body = _guard.get_node("Body")
	_skeleton = _body.get_node("Model/Skeleton/Skeleton3D")


func _show(pose: GuardBody.Pose, seconds: float, velocity: Vector3 = Vector3.ZERO, look_deg: float = 0.0) -> void:
	for tick: int in roundi(seconds / TICK_S):
		_show_tick(pose, velocity, look_deg)


func _show_tick(pose: GuardBody.Pose, velocity: Vector3, look_deg: float = 0.0) -> void:
	_guard.position += velocity * TICK_S
	_body.show_as(pose, deg_to_rad(look_deg), velocity.length() * TICK_S, TICK_S)


func _bone(bone_name: StringName) -> Transform3D:
	return _skeleton.global_transform * _skeleton.get_bone_global_pose(_skeleton.find_bone(bone_name))


func _light_y() -> float:
	return (_guard.get_node("Body/Trunk/LanternArm/Lantern/Light") as Node3D).global_position.y


## The lowest and the highest corner of the box of a mesh, in the world.
func _get_reach_y(mesh: MeshInstance3D) -> Vector2:
	var lowest: float = INF
	var highest: float = -INF
	for corner: int in 8:
		var y: float = (mesh.global_transform * mesh.mesh.get_aabb().get_endpoint(corner)).y
		lowest = minf(lowest, y)
		highest = maxf(highest, y)
	return Vector2(lowest, highest)


# The men


func test_neighbours_are_three_different_men() -> void:
	var row: Node3D = Node3D.new()
	var men: Dictionary[StringName, float] = {}
	for index: int in 3:
		var guard: MasonGuard = GUARD.instantiate()
		row.add_child(guard)
	add_child_autofree(row)
	for guard: MasonGuard in row.get_children():
		guard.set_physics_process(false)
		var body: GuardBody = guard.get_node("Body")
		body.show_as(GuardBody.Pose.CALM, 0.0, 0.0, TICK_S)
		var skeleton: Skeleton3D = body.get_node("Model/Skeleton/Skeleton3D")
		var meshes: Array[Node] = skeleton.find_children("*", "MeshInstance3D", false, false)
		assert_eq(meshes.size(), 1, "one man in every guard")
		assert_true((meshes[0] as MeshInstance3D).is_visible_in_tree())
		men[meshes[0].name] = (skeleton.global_transform * skeleton.get_bone_global_pose(skeleton.find_bone(&"head"))).origin.y
	assert_eq(men.size(), 3)
	var heights: Array[float] = men.values()
	heights.sort()
	assert_gt(heights[1] - heights[0], 0.03, "they are not equally tall")
	assert_gt(heights[2] - heights[1], 0.03)


func test_a_man_costs_one_draw_call_and_less_far_away() -> void:
	var model: Node = autofree(MODEL.instantiate())
	var meshes: Array[Node] = model.find_children("*", "MeshInstance3D", true, false)
	assert_eq(meshes.size(), 4, "three men and the hammer that falls")
	for node: Node in meshes:
		var mesh: Mesh = (node as MeshInstance3D).mesh
		assert_eq(mesh.get_surface_count(), 1, node.name)
		var surface: Dictionary = RenderingServer.mesh_get_surface(mesh.get_rid(), 0)
		var triangles: int = (surface["index_count"] as int) / 3
		assert_lte(triangles, MOST_TRIANGLES, node.name)
		var simpler: Array = surface.get("lods", [])
		assert_gt(simpler.size(), 2, "%s has simpler forms for far away" % node.name)


# The legs


## A foot that stands stays where it is, for all three heights. The way that both feet slide while
## they are down is a small share of the way that he goes.
func test_feet_do_not_slide() -> void:
	var speeds: Dictionary[GuardBody.Pose, float] = {
		GuardBody.Pose.CALM: BALANCE.guard_walk_m_s, GuardBody.Pose.SEARCHING: BALANCE.guard_search_m_s,
		GuardBody.Pose.ATTACKING: BALANCE.guard_run_m_s, GuardBody.Pose.WOUNDED: BALANCE.guard_run_m_s,
		GuardBody.Pose.HURRYING: BALANCE.guard_run_m_s,
	}
	for man: int in GuardBody.MEN.size():
		_add_man(man)
		for pose: GuardBody.Pose in speeds:
			var velocity: Vector3 = Vector3.FORWARD * speeds[pose]
			_show(pose, 1.0, velocity)
			var slid: float = 0.0
			var stood: int = 0
			var before: Array[Vector3] = [_bone(FEET[0]).origin, _bone(FEET[1]).origin]
			for tick: int in 180:
				_show_tick(pose, velocity)
				for side: int in 2:
					var at: Vector3 = _bone(FEET[side]).origin
					if at.y < STANDS_M and before[side].y < STANDS_M:
						slid += Vector2(at.x - before[side].x, at.z - before[side].z).length()
						stood += 1
					before[side] = at
			var called: String = "%s %s" % [GuardBody.MEN[man], GuardBody.Pose.find_key(pose)]
			assert_gt(stood, 60, "his feet touch the ground: " + called)
			assert_lt(slid / (speeds[pose] * 3.0), 0.08, "he does not slide: " + called)


func test_steps_are_heard_when_feet_come_down() -> void:
	watch_signals(_body)
	_show(GuardBody.Pose.CALM, 2.0)
	assert_signal_emit_count(_body, "stepped", 0, "he stands")
	_show(GuardBody.Pose.CALM, 5.0, Vector3.FORWARD * BALANCE.guard_walk_m_s)
	var steps: int = roundi(5.0 * BALANCE.guard_walk_m_s / GuardBody.STRIDES_M[&"calm_walk"] * 2.0)
	assert_between(get_signal_emit_count(_body, "stepped"), steps - 1, steps + 1)


## Behind walls or a few pixels high he takes a new posture only now and then. His steps go on.
func test_a_man_far_from_the_camera_moves_his_body_less_often() -> void:
	var camera: Camera3D = add_child_autofree(Camera3D.new())
	camera.make_current()
	var walk: Vector3 = Vector3.FORWARD * BALANCE.guard_walk_m_s
	var changes: Dictionary[bool, int] = {}
	var steps: Dictionary[bool, int] = {}
	for is_far: bool in [false, true]:
		camera.position = Vector3(0.0, 1.6, (GuardBody.FAR_M + 5.0) if is_far else 5.0)
		_show(GuardBody.Pose.CALM, 1.0, walk)
		changes[is_far] = 0
		watch_signals(_body)
		var before: int = get_signal_emit_count(_body, "stepped")
		var last: Quaternion = _skeleton.get_bone_pose_rotation(_skeleton.find_bone(&"thigh_l"))
		for tick: int in 120:
			_show_tick(GuardBody.Pose.CALM, walk)
			var now: Quaternion = _skeleton.get_bone_pose_rotation(_skeleton.find_bone(&"thigh_l"))
			changes[is_far] += int(now != last)
			last = now
		steps[is_far] = get_signal_emit_count(_body, "stepped") - before
	assert_gt(changes[false], 110, "every tick before her eyes")
	assert_almost_eq(changes[true], 120 / GuardBody.FAR_TICKS, 1, "far away")
	assert_gt(steps[true], 2)
	assert_almost_eq(steps[true], steps[false], 1, "as many steps")


func test_a_man_far_from_the_camera_stands_from_the_first_tick() -> void:
	var camera: Camera3D = add_child_autofree(Camera3D.new())
	camera.make_current()
	camera.position = Vector3(0.0, 1.6, GuardBody.FAR_M + 5.0)
	var arm: int = _skeleton.find_bone(&"upper_arm_l")
	assert_almost_eq(_skeleton.get_bone_pose_rotation(arm).angle_to(_skeleton.get_bone_rest(arm).basis.get_rotation_quaternion()), 0.0, 0.001)
	_show_tick(GuardBody.Pose.CALM, Vector3.ZERO)
	assert_gt(_skeleton.get_bone_pose_rotation(arm).angle_to(_skeleton.get_bone_rest(arm).basis.get_rotation_quaternion()), 0.05)


func test_no_foot_is_in_the_ground() -> void:
	for pose: GuardBody.Pose in [GuardBody.Pose.CALM, GuardBody.Pose.SEARCHING, GuardBody.Pose.ATTACKING, GuardBody.Pose.WOUNDED] as Array[GuardBody.Pose]:
		for speed: float in [0.0, BALANCE.guard_walk_m_s, BALANCE.guard_run_m_s] as Array[float]:
			var lowest: float = INF
			_show(pose, 0.5, Vector3.FORWARD * speed)
			for tick: int in 60:
				_show_tick(pose, Vector3.FORWARD * speed)
				lowest = minf(lowest, minf(_bone(FEET[0]).origin.y, _bone(FEET[1]).origin.y))
			assert_gt(lowest, SOLE_M, "%s at %.1f m/s" % [GuardBody.Pose.find_key(pose), speed])


# What the postures say


## From 15 m the lantern and the hammer tell what he is doing.
func test_postures_differ_from_afar() -> void:
	for man: int in GuardBody.MEN.size():
		_add_man(man)
		_show(GuardBody.Pose.CALM, 2.0, Vector3.FORWARD * BALANCE.guard_walk_m_s)
		assert_lt(_light_y(), 0.75, "on patrol the lantern hangs low")
		var light: Node3D = _guard.get_node("Body/Trunk/LanternArm/Lantern/Light")
		assert_lt(_guard.to_local(light.global_position).x, -0.3, "beside the coat and not in it")
		assert_lt(_body.get_hammer_grip().y, 1.0)
		_show(GuardBody.Pose.SEARCHING, 1.0)
		assert_gt(_light_y(), 1.3, "he lifts the lantern to look")
		assert_lt(_body.get_hammer_grip().y, 1.3)
		_show(GuardBody.Pose.SEARCHING, 1.0, Vector3.FORWARD * BALANCE.guard_search_m_s)
		assert_gt(_light_y(), 1.3, "and keeps it up while he walks")
		_show(GuardBody.Pose.ATTACKING, 1.0, Vector3.FORWARD * BALANCE.guard_run_m_s)
		assert_gt(_body.get_hammer_grip().y, 1.5, "he runs with the hammer raised")
		assert_lt(_light_y(), 1.2)


## The hammer goes up in the first half of the wind-up and lands when the blow falls.
func test_the_blow_lands_in_time() -> void:
	_show(GuardBody.Pose.ATTACKING, 1.0)
	var windup: int = roundi(BALANCE.enemy_windup_s / TICK_S)
	var heights: Array[float] = []
	for tick: int in windup:
		_show_tick(GuardBody.Pose.WINDUP, Vector3.ZERO)
		heights.append(_body.get_hammer_grip().y)
	var highest: float = heights.max()
	assert_gt(highest, 1.8, "above his head")
	assert_between(float(heights.find(highest)) / windup, 0.3, 0.8, "she sees it hang there")
	assert_gt(heights[roundi(windup * 0.8)], highest - 0.35, "it falls only at the end")
	assert_lt(heights[-1], 1.45, "it is down when the blow falls")
	assert_lt(_body.get_hammer_grip().z, -0.4, "in front of him")
	_show(GuardBody.Pose.STRUCK, 0.2)
	assert_lt(_body.get_hammer_grip().y, 1.1)


## The head goes all the way with the look, and he does not tilt it to the side.
func test_looks_where_he_looks() -> void:
	for look_deg: float in [-BALANCE.guard_look_deg, 60.0, BALANCE.guard_look_deg] as Array[float]:
		_show(GuardBody.Pose.SEARCHING, 1.0)
		var straight: Vector3 = _get_gaze()
		_show(GuardBody.Pose.SEARCHING, 0.5, Vector3.ZERO, look_deg)
		var turned: float = rad_to_deg(Vector3.FORWARD.signed_angle_to(_get_gaze() * Vector3(1.0, 0.0, 1.0), Vector3.UP))
		assert_almost_eq(turned, look_deg, 12.0)
		assert_almost_eq(_get_gaze().y, straight.y, 0.25)


func _get_gaze() -> Vector3:
	var bone: int = _skeleton.find_bone(&"head")
	return (_bone(&"head").basis.orthonormalized() * _skeleton.get_bone_global_rest(bone).basis.inverse() * Vector3.FORWARD).normalized()


## Every pose may follow every other one, and he never jumps from one into the next.
func test_postures_pass_into_each_other() -> void:
	var parts: Array[StringName] = [&"head", &"hand_r", &"hand_l", &"toes_r", &"toes_l", &"pelvis"]
	for first: GuardBody.Pose in GuardBody.STANDS:
		for second: GuardBody.Pose in GuardBody.STANDS:
			if first == second or first == GuardBody.Pose.DEAD or first == GuardBody.Pose.WINDUP and second == GuardBody.Pose.STRUCK:
				continue
			_show(first, 0.45)
			var before: Array[Vector3] = []
			for part: StringName in parts:
				before.append(_bone(part).origin)
			for tick: int in 4:
				_show_tick(second, Vector3.ZERO)
				for index: int in parts.size():
					var at: Vector3 = _bone(parts[index]).origin
					if at.distance_to(before[index]) > JUMP_M:
						fail_test("%s jumps %.2f m from %s to %s" % [parts[index], at.distance_to(before[index]), GuardBody.Pose.find_key(first), GuardBody.Pose.find_key(second)])
					before[index] = at
	pass_test("all changes were looked at")


# What he carries


func test_the_lantern_hangs_and_swings_and_takes_the_light_along() -> void:
	var tilt: Callable = func() -> float: return rad_to_deg((_bone(&"lantern").basis.orthonormalized() * _skeleton.get_bone_global_rest(_skeleton.find_bone(&"lantern")).basis.inverse() * Vector3.DOWN).angle_to(Vector3.DOWN))
	_show(GuardBody.Pose.CALM, 5.0)
	assert_lt(tilt.call() as float, 2.0, "it hangs straight down while he stands")
	var widest: float = 0.0
	for tick: int in 180:
		_show_tick(GuardBody.Pose.CALM, Vector3.FORWARD * BALANCE.guard_walk_m_s)
		widest = maxf(widest, tilt.call() as float)
	assert_between(widest, 4.0, 45.0, "it swings while he walks")
	var light: Node3D = _guard.get_node("Body/Trunk/LanternArm/Lantern/Light")
	assert_almost_eq(light.global_position.distance_to(_bone(&"lantern").origin), GuardBody.FLAME_M, 0.02, "the light is in it")


func test_the_lantern_stays_dry() -> void:
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	for depth: float in [0.6, 1.0, 1.15] as Array[float]:
		_guard.position = Vector3(0.0, WaterSystem.get_height() - depth, 0.0)
		_show(GuardBody.Pose.HURRYING, 1.0, Vector3.FORWARD * BALANCE.wade_speed_m_s)
		assert_gt(_light_y(), WaterSystem.get_height() + 0.1, "wading in %.2f m" % depth)
	_guard.position.y = WaterSystem.get_height() - BALANCE.swim_from_m
	for speed: float in [0.0, BALANCE.swim_speed_m_s] as Array[float]:
		_show(GuardBody.Pose.SWIMMING, 1.0, Vector3.FORWARD * speed)
		assert_gt(_light_y(), WaterSystem.get_height() + 0.1, "swimming at %.1f m/s" % speed)
		assert_gt(_bone(&"head").origin.y, WaterSystem.get_height() + 0.02, "and he can breathe")


func test_a_wounded_guard_drops_the_hammer_on_the_ground() -> void:
	add_block(Vector3(0.0, 0.3, 0.0), Vector3(10.0, 0.3, 10.0))
	await ticks(2)
	_guard.position.y = 0.3
	_show(GuardBody.Pose.ATTACKING, 0.5)
	var hammer: MeshInstance3D = _body.get_node("Model/Hammer")
	assert_false(hammer.visible)
	var hand: Vector3 = _body.get_hammer_grip()
	_show(GuardBody.Pose.WOUNDED, 1.0 * TICK_S)
	_body.drop_hammer()
	assert_true(hammer.visible)
	var reach: Vector2 = _get_reach_y(hammer)
	assert_between(hand.y, reach.x - 0.15, reach.y + 0.15, "it falls from his hand")
	_show(GuardBody.Pose.WOUNDED, 1.5, Vector3.FORWARD * BALANCE.guard_run_m_s)
	reach = _get_reach_y(hammer)
	assert_between(reach.x, 0.27, 0.33, "it lies on the ground")
	assert_lt(reach.y, 0.45, "on its side")
	assert_lt(hammer.global_position.distance_to(hand), 2.5, "where he lost it")


## He doubles up when he is hit, but not again when he comes from the rungs on his flight.
func test_staggers_once_when_he_is_hit() -> void:
	_show(GuardBody.Pose.WOUNDED, 1.0)
	var steady: Vector3 = _bone(&"chest").basis.y.normalized()
	var get_most_bent: Callable = func() -> float:
		var most: float = 0.0
		for tick: int in 40:
			_show_tick(GuardBody.Pose.WOUNDED, Vector3.ZERO)
			most = maxf(most, rad_to_deg(_bone(&"chest").basis.y.angle_to(steady)))
		return most
	_body.drop_hammer()
	assert_gt(get_most_bent.call() as float, 12.0)
	_show(GuardBody.Pose.CLIMBING, 0.5)
	_show(GuardBody.Pose.WOUNDED, 0.3)
	assert_lt(get_most_bent.call() as float, 5.0)


# The end


## On level ground, on a slope upward and downward, and with his feet toward a low bank.
func test_a_dead_guard_lies_on_the_ground() -> void:
	var slopes: Dictionary[String, float] = {"level": 0.0, "upward": 18.0, "downward": -18.0}
	for called: String in slopes:
		_add_man(_man)
		var block: Block = add_block(Vector3.ZERO, Vector3(8.0, 0.4, 8.0))
		block.rotation.x = deg_to_rad(slopes[called])
		block.position = block.basis * Vector3.DOWN * 0.2
		await ticks(3)
		_guard.die()
		_show(GuardBody.Pose.CALM, 3.0)
		var up: Vector3 = block.basis * Vector3.UP
		for part: StringName in [&"head", &"chest", &"pelvis", &"shin_r", &"shin_l", &"foot_r", &"foot_l", &"hand_r", &"hand_l"] as Array[StringName]:
			assert_between(_bone(part).origin.dot(up), -0.03, 0.42, "%s, %s" % [called, part])
		var head: Vector3 = _bone(&"head").origin
		_show(GuardBody.Pose.CALM, 1.0)
		assert_almost_eq(_bone(&"head").origin.distance_to(head), 0.0, 0.01, "and stays there")
		block.free()


## Dead in deep water he sinks to the ground instead of hanging where he swam.
func test_a_dead_guard_sinks() -> void:
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	add_block(Vector3.DOWN * 2.4, Vector3(8.0, 0.4, 8.0))
	await ticks(3)
	_guard.position.y = -BALANCE.swim_from_m
	_show(GuardBody.Pose.SWIMMING, 0.5)
	_guard.die()
	_show(GuardBody.Pose.SWIMMING, 4.0)
	for part: StringName in [&"head", &"pelvis", &"foot_r", &"foot_l"] as Array[StringName]:
		assert_between(_bone(part).origin.y, -2.43, -1.98, part)


# The rungs


## A hand holds a rung: it does not slide along the wall while he climbs.
func test_hands_hold_the_rungs() -> void:
	var up: Vector3 = Vector3.UP * BALANCE.climb_speed_m_s
	_show(GuardBody.Pose.CLIMBING, 0.6, up)
	var slid: float = 0.0
	var held: int = 0
	var before: Array[Vector3] = [_bone(HANDS[0]).origin, _bone(HANDS[1]).origin]
	for tick: int in 120:
		_show_tick(GuardBody.Pose.CLIMBING, up)
		for side: int in 2:
			var at: Vector3 = _bone(HANDS[side]).origin
			# The other hand reaches up at more than the speed of the body.
			if at.y - before[side].y < BALANCE.climb_speed_m_s * TICK_S:
				slid += absf(at.y - before[side].y)
				held += 1
			before[side] = at
	assert_gt(held, 110, "one of them always holds")
	assert_lt(slid / (BALANCE.climb_speed_m_s * 2.0), 0.12)
