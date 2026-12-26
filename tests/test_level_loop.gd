extends LevelWalkTest
## Criteria 1.1 and 1.2 of phase 1: the seven zones have their sizes, and the player can walk
## the loop through them in a drought.

## Metres along the canal and across it: specification/Design.md, section "Level layout".
const SIZES: Dictionary[int, Vector2] = {
	1: Vector2(60.0, 4.0), 2: Vector2(10.0, 6.0), 3: Vector2(45.0, 18.0), 4: Vector2(6.0, 6.0),
	5: Vector2(50.0, 3.0), 6: Vector2(25.0, 20.0), 7: Vector2(40.0, 2.0),
}
## Metres across the rooms that lie beside a zone and belong to it.
const BESIDE: Dictionary[int, float] = {6: 16.0}
const TOLERANCE: float = 0.05


func test_seven_zones_are_scenes_of_their_own_and_have_their_sizes() -> void:
	var numbers: Array[int] = []
	var scenes: Dictionary[String, bool] = {}
	for node: Node in get_tree().get_nodes_in_group(Zone.GROUP):
		var zone: Zone = node as Zone
		numbers.append(zone.number)
		scenes[zone.scene_file_path] = true
		assert_eq(zone.get_parent(), level, "%s is a zone of the level" % zone.name)
		assert_eq(zone.global_transform, Transform3D.IDENTITY, "%s stands at the origin" % zone.name)
		var bounds: AABB = zone.get_floor_bounds()
		var size: Vector2 = SIZES[zone.number]
		gut.p("zone %d: %.2f x %.2f m" % [zone.number, bounds.size.z, bounds.size.x])
		assert_almost_eq(bounds.size.z, size.x, size.x * TOLERANCE, "zone %d along the canal" % zone.number)
		var across: float = size.y + BESIDE.get(zone.number, 0.0)
		assert_almost_eq(bounds.size.x, across, across * TOLERANCE, "zone %d across it" % zone.number)
	numbers.sort()
	assert_eq(numbers, [1, 2, 3, 4, 5, 6, 7] as Array[int])
	assert_eq(scenes.size(), 7, "every zone has another scene")
	assert_false(scenes.has(""), "no zone is only a node of the level")


## The floor alone does not make a zone: its walls stand as far apart as its size says. The
## upper walkway has a rail on one side, so there the look goes low.
func test_the_room_between_the_walls_is_as_wide_as_the_zone() -> void:
	await wait_physics_frames(2)
	var space: PhysicsDirectSpaceState3D = level.get_world_3d().direct_space_state
	for node: Node in get_tree().get_nodes_in_group(Zone.GROUP):
		var zone: Zone = node as Zone
		var floor_box: AABB = zone.get_floor_bounds()
		var up: float = 0.45 if zone.number == 7 else 1.5
		var widest: float = 0.0
		for step: int in range(1, 20):
			var from: Vector3 = Vector3(floor_box.get_center().x, floor_box.end.y + up, floor_box.position.z + floor_box.size.z * step / 20.0)
			var room: float = 0.0
			for side: Vector3 in [Vector3.LEFT, Vector3.RIGHT]:
				var hit: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + side * 40.0, 3))
				room += INF if hit.is_empty() else from.distance_to(hit["position"])
			if is_finite(room):
				widest = maxf(widest, room)
		var width: float = SIZES[zone.number].y
		gut.p("zone %d: %.2f m between the walls" % [zone.number, widest])
		assert_almost_eq(widest, width, width * TOLERANCE, "zone %d" % zone.number)


func test_the_loop_can_be_walked_in_a_drought() -> void:
	var route: Array[WalkStep] = []
	route.append_array(tunnel_to_end_bridge())
	route.append_array(end_bridge_to_bell_room())
	route.append_array(bell_room_to_end_bridge())
	route.append_array(end_bridge_to_canal_stair())
	route.append_array(canal_stair_to_wheel())
	route.append_array(wheel_to_brickwork())
	route.append_array(through_the_gap())
	route.append_array(passage_to_sluice(-27.6))
	route.append_array(platform_to_hall())
	var result: WalkResult = await walk(DROUGHT, START, route)
	gut.p(result.describe())
	assert_true(result.is_ok(), result.describe())
	assert_eq(result.zones, [1, 2, 3, 4, 3, 5, 6, 7, 3] as Array[int])
	assert_does_not_have(result.motions, Player.Motion.SWIM, "with dry feet")
