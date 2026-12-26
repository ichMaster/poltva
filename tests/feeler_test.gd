class_name FeelerTest
extends PlayerTest
## What the tests of the feelers share: a passage like zone 5, the water in it, and one who is hunted.
##
## The passage has a floor at -1.45, and in it a pool that is 1.1 m deep in the drought, with a dry
## ledge beside it. In plan the pool is x -1 to 1 and z -3.5 to 3.5.

const FEELER: PackedScene = preload("res://actors/feeler.tscn")
const DROUGHT: WaterSystem.State = WaterSystem.State.DROUGHT
const WORKING: WaterSystem.State = WaterSystem.State.WORKING
const SURGE: WaterSystem.State = WaterSystem.State.SURGE

const FLOOR_M: float = -1.45
const POOL_BOTTOM_M: float = -2.6
const CEILING_M: float = 1.6
## The feet of somebody in the middle of the ledge.
const ON_LEDGE: Vector3 = Vector3(1.45, FLOOR_M, 0.0)
## The pool as a mesh for feelers has it, x and z.
const POOL: Rect2 = Rect2(-0.7, -2.6, 1.4, 5.2)


func before_all() -> void:
	super()
	NavigationServer3D.map_set_use_async_iterations(get_tree().root.world_3d.navigation_map, false)


func before_each() -> void:
	await until(func() -> bool: return not NoiseBus.is_masked(), 10.0)
	await ticks(2)


## A floor with the pool in it, 24 m long, with a wall on both sides.
func add_passage() -> void:
	add_block(Vector3(0.0, POOL_BOTTOM_M, 0.0), Vector3(2.0, 0.3, 7.0))
	add_block(Vector3(1.5, FLOOR_M, 0.0), Vector3(1.0, 1.45, 7.0))
	add_block(Vector3(0.5, FLOOR_M, 7.75), Vector3(3.0, 1.45, 8.5))
	add_block(Vector3(0.5, FLOOR_M, -7.75), Vector3(3.0, 1.45, 8.5))
	add_block(Vector3(-1.15, 3.0, 0.0), Vector3(0.3, 6.0, 24.0))
	add_block(Vector3(2.15, 3.0, 0.0), Vector3(0.3, 6.0, 24.0))


func add_ceiling(from_z: float, to_z: float) -> void:
	add_block(
		Vector3(0.5, CEILING_M + 0.3, (from_z + to_z) * 0.5), Vector3(3.6, 0.3, to_z - from_z)
	)


## Deep everywhere, for 40 m around.
func add_open_water() -> void:
	add_block(Vector3(0.0, -6.0, 0.0), Vector3(80.0, 0.5, 80.0))
	add_deep_water([Rect2(-38.0, -38.0, 76.0, 76.0)], 0.0)


## A mesh as LevelNavigation has it for the feelers. The rectangles are x and z.
func add_deep_water(parts: Array[Rect2], height: float) -> NavigationRegion3D:
	return _add_mesh(parts, height, LevelNavigation.DEEP)


## The same for the floors, over which they crawl. All of it is in one piece if one part covers it.
func add_floor(parts: Array[Rect2], height: float) -> NavigationRegion3D:
	return _add_mesh(parts, height, LevelNavigation.WALK)


func _add_mesh(parts: Array[Rect2], height: float, layers: int) -> NavigationRegion3D:
	var mesh: NavigationMesh = NavigationMesh.new()
	var vertices: PackedVector3Array = []
	for part: Rect2 in parts:
		for corner: Vector2 in [
			part.position, Vector2(part.end.x, part.position.y), part.end, Vector2(part.position.x, part.end.y),
		] as Array[Vector2]:
			vertices.append(Vector3(corner.x, height, corner.y))
	mesh.vertices = vertices
	for index: int in parts.size():
		mesh.add_polygon(PackedInt32Array([index * 4, index * 4 + 1, index * 4 + 2, index * 4 + 3]))
	var region: NavigationRegion3D = NavigationRegion3D.new()
	region.navigation_mesh = mesh
	region.navigation_layers = layers
	NavigationServer3D.region_set_use_async_iterations(region.get_rid(), false)
	add_child_autofree(region)
	return region


## In plan. Its height it finds itself.
func start_feeler(place: Vector3, refuge: Vector3 = Enemy.NOWHERE) -> Feeler:
	await ticks(2)
	var feeler: Feeler = FEELER.instantiate()
	feeler.position = Vector3(place.x, WaterSystem.get_height(), place.z)
	if refuge != Enemy.NOWHERE:
		feeler.refuge = add_marker(Vector3(refuge.x, WaterSystem.get_height(), refuge.z))
	add_child_autofree(feeler)
	await ticks(3)
	return feeler


func add_marker(place: Vector3) -> Marker3D:
	var marker: Marker3D = Marker3D.new()
	marker.position = place
	add_child_autofree(marker)
	return marker


func add_target(feet_at: Vector3) -> Target:
	var target: Target = Target.new()
	target.is_player = true
	target.position = feet_at
	add_child_autofree(target)
	return target


## Steps at this place until the feeler is sure.
func make_attack(feeler: Feeler, place: Vector3) -> void:
	for index: int in 100:
		if feeler.get_state() == Enemy.State.ATTACK:
			return
		NoiseBus.emit_noise(place, 14.0, &"player_run")
		await ticks(1)
	fail_test("It does not attack")


## How long it stays in this state, in seconds, half a minute at most.
func time_in(feeler: Feeler, state: Enemy.State) -> float:
	for tick: int in 1800:
		if feeler.get_state() != state:
			return tick * TICK_S
		await ticks(1)
	return INF


func kill(feeler: Feeler) -> void:
	for index: int in BALANCE.feeler_hits_to_die:
		(feeler.get_node("Target") as Target).hit(ON_LEDGE)


func plan_distance(feeler: Feeler, place: Vector3) -> float:
	return Vector2(feeler.global_position.x - place.x, feeler.global_position.z - place.z).length()


func ground_below(feeler: Feeler) -> float:
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		feeler.global_position, feeler.global_position + Vector3.DOWN * 20.0, 1
	)
	ray.hit_from_inside = true
	var hit: Dictionary = feeler.get_world_3d().direct_space_state.intersect_ray(ray)
	return INF if hit.is_empty() else (hit["position"] as Vector3).y
