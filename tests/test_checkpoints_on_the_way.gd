extends LevelWalkTest
## The two checkpoints on the way through stage 4, in the real level: one behind the dark entrance of
## the sluice hall, after the ford and before the rooms, and one behind the water of the settling
## chamber. Whoever fails on the search for Ostap does not have to begin again at the brickwork.

const ENEMIES: PackedScene = preload("res://actors/enemies.tscn")
const TICKS_PER_S: int = 60
const STAGE: int = 4
## What she has to see from each place: the way on.
const NEXT_ON_THE_WAY: Array[Vector3] = [Vector3(-16.0, 1.0, -77.9), Vector3(-16.7, 3.9, -96.6)]
const ELSEWHERE: Vector3 = Vector3(5.0, MIDDLE_TIER_Y, 0.0)

var _places: Array[Checkpoint] = []
var _restored: Array[Transform3D] = []
var _reached: int = 0
var _clock: WalkClock = WalkClock.new()


func before_each() -> void:
	WaterSystem.set_state_immediately(DROUGHT)
	super()
	player.place_at(START)
	QuestState.start_level(player.global_transform)
	_places.clear()
	for node: Node in level.find_children("*", "Area3D", true, false):
		if node is Checkpoint and (node as Checkpoint).step > 0:
			_places.append(node as Checkpoint)
	_places.sort_custom(func(a: Checkpoint, b: Checkpoint) -> bool: return a.step < b.step)
	_restored.clear()
	_reached = 0
	QuestState.checkpoint_reached.connect(_on_checkpoint_reached)
	QuestState.checkpoint_restored.connect(_on_checkpoint_restored)


func after_each() -> void:
	QuestState.checkpoint_reached.disconnect(_on_checkpoint_reached)
	QuestState.checkpoint_restored.disconnect(_on_checkpoint_restored)
	super()


func test_the_level_has_two_of_them_and_they_are_closed_when_the_water_is_there() -> void:
	assert_eq(_places.size(), 2)
	for index: int in _places.size():
		assert_eq(_places[index].stage, STAGE)
		assert_eq(_places[index].step, index + 1)
		assert_true(_places[index].is_open_in(DROUGHT))
		assert_false(_places[index].is_open_in(WORKING))
		assert_false(_places[index].is_open_in(SURGE))
		assert_gt(_places[index].get_place().origin.y, WaterSystem.level_of(DROUGHT), "on dry ground")


## The way of the search, with a failure after each of them. She goes on from where she was put.
func test_the_search_leads_through_both_and_a_failure_leads_back() -> void:
	QuestState.begin_stage(STAGE)
	_reached = 0
	player.place_at(Vector3(0.1, BED_Y, -75.5))
	await _go_on(sluice_to_settling().slice(0, 2))
	assert_eq(_reached, 0, "not in the entrance of the hall")
	await _go_on(sluice_to_settling().slice(2, 3))
	await _fail_and_come_back(0)
	await _go_on(sluice_to_settling().slice(2))
	var settling: Array[WalkStep] = through_settling()
	await _go_on(settling.slice(0, -1))
	assert_eq(_reached, 1, "not before she is out of the water")
	await _go_on(settling.slice(-1))
	await _go_on(settling_to_ostap().slice(0, 1))
	await _fail_and_come_back(1)
	await _go_on(settling_to_ostap())
	assert_eq(_reached, 2, "each of them once")
	assert_eq(QuestState.get_stage(), STAGE)


func test_they_do_not_count_after_the_dam_has_cracked() -> void:
	QuestState.set_checkpoint(QuestState.LAST_STAGE, Transform3D(Basis.IDENTITY, START))
	for checkpoint: Checkpoint in _places:
		player.place_at(ELSEWHERE)
		await _seconds(0.1)
		player.place_at(checkpoint.get_place().origin)
		await _seconds(0.1)
	assert_eq(_reached, 0)


func test_from_each_place_she_sees_where_the_way_goes_on() -> void:
	for index: int in _places.size():
		var place: Transform3D = _places[index].get_place()
		player.place_at(place.origin, place.basis.get_euler().y)
		await wait_physics_frames(2)
		var camera: Camera3D = player.get_node("Camera") as Camera3D
		var seen: Vector2 = camera.unproject_position(NEXT_ON_THE_WAY[index]) / camera.get_viewport().get_visible_rect().size
		assert_true(not camera.is_position_behind(NEXT_ON_THE_WAY[index]) and Rect2(0.05, 0.05, 0.9, 0.9).has_point(seen),
				"step %d: the way is in the picture, at %.2v" % [index + 1, seen])
		var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
				player.get_eyes(), NEXT_ON_THE_WAY[index], BodyProbe.GROUND_LAYERS)
		assert_eq(player.get_world_3d().direct_space_state.intersect_ray(ray), {}, "step %d: nothing is before it" % (index + 1))


## The guard of the machine rooms and the feelers go back to where they began. She stands there for a while,
## with her lamp as it is, and nobody strikes her.
func test_no_enemy_waits_for_her_at_a_place() -> void:
	add_child_autofree(ENEMIES.instantiate())
	await wait_physics_frames(2)
	QuestState.begin_stage(STAGE)
	for checkpoint: Checkpoint in _places:
		QuestState.reach_checkpoint_on_the_way(STAGE, checkpoint.step, checkpoint.get_place())
		QuestState.report_failure(&"restart")
		var nearest: float = INF
		_clock.speed_up()
		for tick: int in 6 * TICKS_PER_S:
			await get_tree().physics_frame
			for enemy: Node in get_tree().get_nodes_in_group(Enemy.GROUP):
				nearest = minf(nearest, (enemy as Node3D).global_position.distance_to(player.global_position))
		_clock.restore()
		gut.p("step %d: no enemy nearer than %.1f m" % [checkpoint.step, nearest])
		assert_gt(nearest, 3.0, "step %d" % checkpoint.step)
		assert_eq((player.get_node("Condition") as PlayerCondition).get_hits(), 0, "step %d" % checkpoint.step)


func _go_on(route: Array[WalkStep]) -> void:
	var result: WalkResult = await walker.walk(route)
	assert_true(result.is_ok(), result.describe())


func _fail_and_come_back(index: int) -> void:
	var place: Transform3D = _places[index].get_place()
	assert_eq(_reached, index + 1)
	player.place_at(ELSEWHERE)
	QuestState.report_failure(&"hits")
	await _seconds(2.0)
	assert_eq(_restored.back(), place)
	assert_eq(WaterSystem.get_state(), DROUGHT)
	assert_almost_eq(player.global_position, place.origin, Vector3.ONE * 0.05)
	assert_almost_eq(-player.global_basis.z, -place.basis.z, Vector3.ONE * 0.01)
	assert_true(player.is_on_ground())


func _seconds(seconds: float) -> void:
	_clock.speed_up()
	for tick: int in roundi(seconds * TICKS_PER_S):
		await get_tree().physics_frame
	_clock.restore()


func _on_checkpoint_reached(_stage: int) -> void:
	_reached += 1


func _on_checkpoint_restored(_stage: int, place: Transform3D) -> void:
	_restored.append(place)
