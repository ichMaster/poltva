extends GutTest
## Whoever looks for a way goes round a pool if the dry way is quicker than wading, and through it
## otherwise. In the sluice hall a guard whom the water surprises at the gates would else run through
## the deepest place.

const LEVEL: PackedScene = preload("res://level/dry_ford.tscn")
const BALANCE: Balance = preload("res://data/balance.tres")
const DROUGHT: WaterSystem.State = WaterSystem.State.DROUGHT
const ON_LAND: int = LevelNavigation.WALK | LevelNavigation.CLIMB
const FLOOR_Y: float = -1.4
const POOL_Y: float = -2.6
## Before the pool of the small mesh and behind it.
const NEAR: Vector3 = Vector3(0.0, FLOOR_Y, -1.0)
const FAR: Vector3 = Vector3(0.0, FLOOR_Y, -13.0)
## The dry way past the pool in the level, before the gates, and the bottom of the pool.
const AT_GATES: Array[Vector3] = [
	Vector3(-2.5, FLOOR_Y, -88.4), Vector3(-2.5, FLOOR_Y, -89.3), Vector3(-1.7, FLOOR_Y, -91.6), Vector3(1.7, FLOOR_Y, -91.6)]
const AT_ENTRANCE: Vector3 = Vector3(0.0, FLOOR_Y, -79.0)
const AT_STAIRS: Vector3 = Vector3(4.1, 3.0, -77.5)
const IN_POOL: Vector3 = Vector3(0.5, POOL_Y, -84.8)

var _world: SubViewport


func before_each() -> void:
	WaterSystem.set_state_immediately(DROUGHT)
	_world = SubViewport.new()
	_world.own_world_3d = true
	add_child_autofree(_world)


func after_each() -> void:
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)


func test_goes_round_if_that_is_quicker_and_through_if_not() -> void:
	var round_it: PackedVector3Array = await _find_past_pool(3.0)
	assert_almost_eq(_lowest(round_it), FLOOR_Y, 0.01, "a short way round")
	var through: PackedVector3Array = await _find_past_pool(14.0)
	assert_almost_eq(_lowest(through), POOL_Y, 0.01, "a long way round")


func test_nobody_runs_from_the_gates_through_the_pool() -> void:
	var level: Node3D = LEVEL.instantiate()
	_world.add_child(level)
	await wait_physics_frames(5)
	var navigation: LevelNavigation = level.get_node("LevelNavigation")
	for place: Vector3 in AT_GATES:
		for goal: Vector3 in [AT_STAIRS, AT_ENTRANCE] as Array[Vector3]:
			var way: PackedVector3Array = navigation.find_path(place, goal, ON_LAND)
			assert_false(way.is_empty(), "from %.1v to %.1v" % [place, goal])
			assert_gt(_lowest(way), WaterSystem.get_height() - BALANCE.wade_from_m, "from %.1v to %.1v" % [place, goal])
	assert_true(navigation.can_reach(AT_ENTRANCE, IN_POOL, ON_LAND), "one can go into it all the same")


func _lowest(way: PackedVector3Array) -> float:
	var lowest: float = INF
	for place: Vector3 in way:
		lowest = minf(lowest, place.y)
	return lowest


## A pool of 2 x 10 m with slopes at both ends, and a dry way round it that is so many metres away.
func _find_past_pool(aside_m: float) -> PackedVector3Array:
	var corners: PackedVector3Array = []
	for row: Vector2 in [Vector2(0.0, FLOOR_Y), Vector2(-2.0, FLOOR_Y), Vector2(-5.0, POOL_Y), Vector2(-9.0, POOL_Y),
			Vector2(-12.0, FLOOR_Y), Vector2(-14.0, FLOOR_Y)] as Array[Vector2]:
		for x: float in [-1.0, 1.0] as Array[float]:
			corners.append(Vector3(x, row.y, row.x))
		for x: float in [1.0 + aside_m, 2.0 + aside_m] as Array[float]:
			corners.append(Vector3(x, FLOOR_Y, row.x))
	var mesh: NavigationMesh = NavigationMesh.new()
	mesh.vertices = corners
	for row: int in 5:
		for column: int in 3:
			# Beside the pool there is a wall up to the dry way.
			if column != 1 or row in [0, 4]:
				var first: int = row * 4 + column
				mesh.add_polygon([first, first + 1, first + 5, first + 4])
	var data: NavigationData = NavigationData.new()
	data.state = DROUGHT
	data.walk = mesh
	data.swim = NavigationMesh.new()
	var navigation: LevelNavigation = LevelNavigation.new()
	navigation.data = [data]
	_world.add_child(navigation)
	await wait_physics_frames(3)
	var way: PackedVector3Array = navigation.find_path(NEAR, FAR, LevelNavigation.WALK)
	navigation.free()
	return way
