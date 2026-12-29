extends GutTest
## Zones 4 and 7 and the door that opens only from the walkway, with real rays and bodies.

const BELL_ROOM: PackedScene = preload("res://level/zones/zone_4_bell_room.tscn")
const WALKWAY: PackedScene = preload("res://level/zones/zone_7_walkway.tscn")
const BALANCE: Balance = preload("res://data/balance.tres")

const FLOOR_Y: float = 5.6
const DOOR_Z: float = -22.22
## The front of the boards on the side of the hall, from there.
const BOARDS_FRONT_M: float = 0.115
const GROUND: int = 1
## What stops or meets the look of the player: ground, moving ground and interactables.
const LOOK: int = 1 | 2 | 8
const EYES_M: float = 1.58
const RADIUS_M: float = 0.3
const HALL_WALL_Z: float = -22.5
const NO_HIT: float = INF


func after_each() -> void:
	WaterSystem.set_physics_process(true)
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)


# --- Zones --------------------------------------------------------------------------------

func test_floors_have_the_size_of_the_design() -> void:
	var sizes: Dictionary[PackedScene, AABB] = {
		BELL_ROOM: AABB(Vector3(-0.3, FLOOR_Y, 23.5), Vector3(6.0, 0.0, 6.0)),
		WALKWAY: AABB(Vector3(1.7, FLOOR_Y, -64.5), Vector3(2.0, 0.0, 40.0)),
	}
	for scene: PackedScene in sizes:
		var zone: Zone = await _enter(scene)
		var real: AABB = zone.get_floor_bounds()
		var wanted: AABB = sizes[scene]
		assert_almost_eq(real.size.x, wanted.size.x, wanted.size.x * 0.05, zone.name)
		assert_almost_eq(real.size.z, wanted.size.z, wanted.size.z * 0.05, zone.name)
		assert_almost_eq(real.get_center().x, wanted.get_center().x, 0.05, zone.name)
		assert_almost_eq(real.get_center().z, wanted.get_center().z, 0.05, zone.name)
		assert_almost_eq(real.end.y, FLOOR_Y, 0.001, zone.name)


func test_the_route_has_a_dry_floor_without_gaps_and_headroom() -> void:
	var routes: Dictionary[PackedScene, Vector2] = {BELL_ROOM: Vector2(22.5, 29.4), WALKWAY: Vector2(-64.45, -22.5)}
	var surge: float = WaterSystem.level_of(WaterSystem.State.SURGE)
	for scene: PackedScene in routes:
		var zone: Zone = await _enter(scene)
		if scene == WALKWAY:
			await _open(zone)
		var bad: PackedStringArray = PackedStringArray()
		var z: float = routes[scene].x + 0.01
		while z < routes[scene].y:
			for x: float in [2.15, 2.7, 3.25]:
				var above: Vector3 = Vector3(x, FLOOR_Y + 1.0, z)
				var ground: float = above.y - _distance(zone, above, Vector3.DOWN, 3.0)
				var roof: float = _distance(zone, above, Vector3.UP, 5.0) + 1.0
				if absf(ground - FLOOR_Y) > 0.01 or ground < surge or roof < 2.2:
					bad.append("x %.2f z %.2f: floor %.2f, room %.2f" % [x, z, ground, roof])
			z += 0.1
		assert_eq(bad.size(), 0, "%s: %s" % [zone.name, ", ".join(bad.slice(0, 5))])


func test_nothing_can_be_seen_past_the_walls() -> void:
	var bell_room: Zone = await _enter(BELL_ROOM)
	# At z 22.6 the way of the room ends inside the doorway of the hall, which goes on from there.
	_check_closed(bell_room, [Vector3(2.7, 7.2, 24.5), Vector3(0.2, 7.2, 29.0), Vector3(5.2, 6.6, 24.0), Vector3(2.7, 7.2, 23.0)],
			func(at: Vector3, to: Vector3) -> bool:
				var place: Vector3 = _at_z(at, to, 22.6)
				return to.z < 22.6 and place.x > 2.04 and place.x < 3.36 and place.y > FLOOR_Y - 0.01 and place.y < 7.86)
	var walkway: Zone = await _enter(WALKWAY)
	var eyes: Array[Vector3] = [Vector3(2.7, 7.2, -23.5), Vector3(5.0, 0.0, -44.0), Vector3(5.0, 5.0, -25.0), Vector3(5.0, 5.0, -64.0)]
	for z: float in [-64.0, -54.0, -44.0, -34.0, -25.0]:
		eyes.append(Vector3(3.3, 7.2, z))
	# The ledge begins at the landing of the sluice hall, over its full width.
	_check_closed(walkway, eyes, func(at: Vector3, to: Vector3) -> bool:
		var place: Vector3 = _at_z(at, to, -64.5)
		return to.z < -64.5 and place.x > 1.69 and place.x < 3.71 and place.y > FLOOR_Y and place.y < 8.21)


func test_the_rail_is_closed_along_the_whole_ledge() -> void:
	var zone: Zone = await _enter(WALKWAY)
	for height: float in [BALANCE.stand_height_m, BALANCE.crouch_height_m]:
		var body: CharacterBody3D = _body(height)
		var past: PackedStringArray = PackedStringArray()
		var z: float = -64.15
		while z < -24.8:
			for along: float in [-0.8, 0.0, 0.8]:
				body.global_position = Vector3(3.0, FLOOR_Y + 0.02, z)
				for step: int in 20:
					body.move_and_collide(Vector3(0.1, 0.0, 0.1 * along))
				if body.global_position.x > 3.4:
					past.append("%.2f" % z)
			z += 0.25
		assert_eq(past.size(), 0, "height %.1f, past the rail at z %s" % [height, ", ".join(past.slice(0, 5))])
	var tops: PackedStringArray = PackedStringArray()
	for index: int in 399:
		var over: Vector3 = Vector3(3.65, FLOOR_Y + 2.0, -64.45 + index * 0.1)
		var top: float = 2.0 - _distance(zone, over, Vector3.DOWN, 3.0)
		if top < 0.9 or top > 1.0:
			tops.append("%.2f m at z %.2f" % [top, over.z])
	assert_eq(tops.size(), 0, ", ".join(tops.slice(0, 5)))


func test_the_shaft_goes_down_to_the_bed_of_the_channel() -> void:
	var zone: Zone = await _enter(WALKWAY)
	for z: float in [-64.0, -50.0, -37.0, -25.0]:
		for x: float in [3.8, 5.2, 6.6]:
			var bed: float = FLOOR_Y - _distance(zone, Vector3(x, FLOOR_Y, z), Vector3.DOWN, 20.0)
			assert_almost_eq(bed, -1.45, 0.01, "x %.1f z %.1f" % [x, z])


func test_markers_stand_where_the_neighbours_expect_them() -> void:
	var bell_room: Zone = await _enter(BELL_ROOM)
	var walkway: Zone = await _enter(WALKWAY)
	assert_eq(bell_room.number, 4)
	assert_eq(walkway.number, 7)
	assert_eq(bell_room.get_exits(), {3: Vector3(2.7, FLOOR_Y, 21.7)} as Dictionary[int, Vector3])
	assert_eq(walkway.get_exits(), {3: Vector3(2.7, FLOOR_Y, -21.7), 6: Vector3(3.0, FLOOR_Y, -65.5)} as Dictionary[int, Vector3])
	for zone: Zone in [bell_room, walkway]:
		for state: WaterSystem.State in WaterSystem.State.values():
			var entry: Vector3 = zone.get_entry(state)
			assert_true(zone.get_floor_bounds().grow(0.01).has_point(entry), "%s starts on its floor" % zone.name)
			var body: CharacterBody3D = _body(BALANCE.stand_height_m)
			body.global_position = entry + Vector3.UP * 0.02
			assert_false(body.test_move(body.global_transform, Vector3.UP * 0.01), "%s has room to stand" % zone.name)
	assert_lt(walkway.get_entry(WaterSystem.State.SURGE).z, -63.0, "the route enters from the sluice hall")


func test_lights_keep_to_the_limits_of_the_grey_box() -> void:
	for scene: PackedScene in [BELL_ROOM, WALKWAY]:
		var zone: Zone = await _enter(scene)
		var lights: Array[Node] = zone.find_children("*", "OmniLight3D", true, false)
		assert_gt(lights.size(), 0)
		for light: OmniLight3D in lights:
			assert_false(light.shadow_enabled, light.name)
			assert_lte(light.omni_range, 9.0, light.name)
			assert_lt(light.light_energy, 1.201, light.name)
		for block: Node in zone.find_children("*", "StaticBody3D", true, false):
			var space: AABB = (block as Block).bounds()
			var near: int = lights.filter(func(light: OmniLight3D) -> bool:
				var at: Vector3 = light.global_position
				return at.distance_to(at.clamp(space.position, space.end)) < light.omni_range).size()
			assert_lte(near, 6, "lights near %s" % block.name)


# --- Door ---------------------------------------------------------------------------------

func test_from_the_hall_no_look_reaches_what_opens_the_door() -> void:
	var zone: Zone = await _enter(WALKWAY)
	await _add_wall_of_the_hall()
	await _add_landing()
	var inside: Interactable = zone.find_child("OpenFromInside", true, false)
	var leaf: Array[RID] = [
		(_door(zone).get_node("Leaf") as Block).get_rid(), (_door(zone).get_node("Leaf/Boards") as Block).get_rid(),
		(_door(zone).get_node("Leaf/ShutFromOutside") as Interactable).get_rid()]
	var targets: Array[Vector3] = _points_of(inside)
	var space: PhysicsDirectSpaceState3D = zone.get_world_3d().direct_space_state
	var looks: int = 0
	var without_leaf: int = 0
	var reached: PackedStringArray = PackedStringArray()
	for x: int in 23:
		for y: int in 18:
			for z: int in 14:
				# From the wall of the hall to two metres into the hall, and beside, above and below
				# the boards: wherever there is room for a body, also for one that falls.
				var eyes: Vector3 = Vector3(0.5 + x * 0.2, 4.4 + y * 0.25, HALL_WALL_Z + RADIUS_M + z * 0.15)
				if not _has_room_for_a_body(space, eyes):
					continue
				for target: Vector3 in targets:
					if eyes.distance_to(target) > BALANCE.reach_m:
						continue
					looks += 1
					if _look(space, eyes, eyes.direction_to(target)) == inside:
						reached.append("%s to %s" % [eyes, target])
					if _look(space, eyes, eyes.direction_to(target), leaf) == inside:
						without_leaf += 1
	gut.p("%d looks, %d would reach it without the leaf" % [looks, without_leaf])
	assert_gt(without_leaf, 1000, "these looks do go toward the door")
	assert_eq(reached.size(), 0, ", ".join(reached.slice(0, 3)))


func test_the_text_on_each_side_of_the_shut_door() -> void:
	var zone: Zone = await _enter(WALKWAY)
	var space: PhysicsDirectSpaceState3D = zone.get_world_3d().direct_space_state
	var from_walkway: Interactable = _look(space, Vector3(2.7, FLOOR_Y + EYES_M, DOOR_Z - 1.2), Vector3.BACK) as Interactable
	assert_not_null(from_walkway)
	assert_eq(tr(from_walkway.prompt), "Відсунути засув")
	assert_true(from_walkway.enabled)
	var from_hall: Interactable = _look(space, Vector3(2.7, FLOOR_Y + EYES_M, DOOR_Z + 1.2), Vector3.FORWARD) as Interactable
	assert_not_null(from_hall)
	assert_eq(tr(from_hall.prompt), "Зачинено зсередини")
	assert_true(from_hall.only_tells, "without a key")
	watch_signals(from_hall)
	from_hall.use(_body(BALANCE.stand_height_m))
	await wait_physics_frames(2)
	assert_signal_not_emitted(from_hall, "used")
	assert_false(_door(zone)._sliding)
	assert_eq(_door(zone).find_children("*", "Interactable", true, false).size(), 2, "and there is no other")


func test_nobody_passes_the_shut_door() -> void:
	var zone: Zone = await _enter(WALKWAY)
	await _add_landing()
	var door: OneWayDoor = _door(zone)
	assert_false(door.is_open())
	for height: float in [BALANCE.stand_height_m, BALANCE.crouch_height_m]:
		for x: float in [2.36, 2.7, 3.04]:
			assert_lt(_walk(Vector3(x, FLOOR_Y, -24.2), Vector3(x, FLOOR_Y, -21.4), height).z, DOOR_Z, "from the walkway at x %.2f" % x)
			assert_gt(_walk(Vector3(x, FLOOR_Y, -21.4), Vector3(x, FLOOR_Y, -24.2), height).z, DOOR_Z + BOARDS_FRONT_M, "from the hall at x %.2f" % x)


## The boards slide past whoever stands before them: nobody is pushed, and nobody is shut in.
func test_the_front_slides_past_whoever_stands_before_it() -> void:
	var zone: Zone = await _enter(WALKWAY)
	await _add_landing()
	var door: OneWayDoor = _door(zone)
	var bodies: Array[CharacterBody3D] = []
	for x: float in [2.31, 2.7, 3.09]:
		var body: CharacterBody3D = _body(BALANCE.stand_height_m)
		body.global_position = Vector3(x, FLOOR_Y + 0.02, DOOR_Z + BOARDS_FRONT_M + RADIUS_M + 0.01)
		bodies.append(body)
	door.open()
	while not door.is_open():
		await wait_physics_frames(1)
		for body: CharacterBody3D in bodies:
			assert_false(body.test_move(body.global_transform, Vector3.ZERO), "nothing touches it")
	assert_lt(_walk(bodies[1].global_position, Vector3(2.7, FLOOR_Y, -26.0)).z, -25.9, "and the way is free")


func test_use_from_the_walkway_slides_the_door_open_for_both_ways() -> void:
	var zone: Zone = await _enter(WALKWAY)
	var door: OneWayDoor = _door(zone)
	var leaf: Block = door.get_node("Leaf")
	var way: RouteLink = door.get_node("Way")
	var shut_x: float = leaf.global_position.x
	watch_signals(door)
	assert_eq(way.kind, RouteLink.Kind.DOOR)
	assert_true(way.one_way, "shut: only from the walkway")
	assert_lt(way.get_from().z, DOOR_Z, "the way starts on the walkway")
	assert_gt(way.get_to().z, DOOR_Z, "and leads to the hall")
	assert_eq(door.slide_s, BALANCE.door_open_s)
	await _add_landing()
	(zone.find_child("OpenFromInside", true, false) as Interactable).use(_body(BALANCE.stand_height_m))
	await wait_seconds(BALANCE.door_open_s * 0.5)
	assert_between(leaf.global_position.x - shut_x, door.slide_m * 0.1, door.slide_m * 0.9, "it slides, it does not jump")
	assert_false(door.is_open(), "not open before the leaf is out of the way")
	door.open()
	await wait_for_signal(door.opened, BALANCE.door_open_s * 0.5 + 0.3)
	assert_true(door.is_open())
	assert_false(way.one_way, "open: both ways")
	await wait_physics_frames(2)
	_check_passage("open")
	door.open()
	await wait_physics_frames(10)
	assert_signal_emit_count(door, "opened", 1)
	assert_almost_eq(leaf.global_position.x - shut_x, door.slide_m, 0.001, "a second time changes nothing")


func test_the_open_door_shows_no_text_and_stays_open_in_every_water_state() -> void:
	var zone: Zone = await _enter(WALKWAY)
	await _add_landing()
	await _open(zone)
	var space: PhysicsDirectSpaceState3D = zone.get_world_3d().direct_space_state
	for side: float in [-1.0, 1.0]:
		var hit: Object = _look(space, Vector3(2.7, FLOOR_Y + EYES_M, DOOR_Z + side), Vector3.FORWARD * side)
		assert_null(hit, "the look goes through the open door")
	WaterSystem.set_physics_process(false)
	for state: WaterSystem.State in [WaterSystem.State.SURGE, WaterSystem.State.DROUGHT, WaterSystem.State.WORKING]:
		WaterSystem.request_state(state)
		while WaterSystem.is_moving():
			WaterSystem.advance(5.0)
			await wait_physics_frames(2)
		assert_true(_door(zone).is_open())
		_check_passage(WaterSystem.State.keys()[state])


# --- Helpers ------------------------------------------------------------------------------

func _enter(scene: PackedScene) -> Zone:
	var zone: Zone = add_child_autofree(scene.instantiate())
	await wait_physics_frames(2)
	return zone


func _door(zone: Zone) -> OneWayDoor:
	return zone.find_children("*", "OneWayDoor", true, false)[0]


## The end wall of the hall around the doorway, which belongs to another zone.
func _add_wall_of_the_hall() -> void:
	var opening: Dictionary = HallLayout.section("openings")["upper_walkway"]
	var half: float = float(opening["width"]) * 0.5
	var top: float = FLOOR_Y + float(opening["height"])
	for part: AABB in [
		AABB(Vector3(-1.0, 3.0, 0.0), Vector3(3.7 - half, 8.0, 0.3)), AABB(Vector3(2.7 + half, 3.0, 0.0), Vector3(3.7, 8.0, 0.3)),
		AABB(Vector3(1.0, top, 0.0), Vector3(3.4, 3.0, 0.3)), AABB(Vector3(1.0, 3.0, 0.0), Vector3(3.4, FLOOR_Y - 3.0, 0.3)),
	]:
		var wall: Block = Block.new()
		wall.size = part.size
		wall.position = part.get_center() + Vector3(0.0, 0.0, HALL_WALL_Z - 0.3)
		add_child_autofree(wall)
	await wait_physics_frames(2)


## The landing of the hall before the door, which belongs to another zone.
func _add_landing() -> void:
	var x: Array = HallLayout.section("landings")["x"]
	var thickness: float = HallLayout.section("tiers")["deck_thickness"]
	var landing: Block = Block.new()
	landing.size = Vector3(float(x[1]) - float(x[0]), thickness, 2.5)
	landing.position = Vector3((float(x[0]) + float(x[1])) * 0.5, FLOOR_Y - thickness * 0.5, HALL_WALL_Z + 1.25)
	add_child_autofree(landing)
	await wait_physics_frames(2)


## Opens the door quickly from the walkway side.
func _open(zone: Zone) -> void:
	var door: OneWayDoor = _door(zone)
	door.slide_s = 0.05
	(zone.find_child("OpenFromInside", true, false) as Interactable).use(null)
	await wait_for_signal(door.opened, 1.0)
	await wait_physics_frames(2)


func _check_passage(when: String) -> void:
	assert_gt(_walk(Vector3(2.7, FLOOR_Y, -26.0), Vector3(2.7, FLOOR_Y, -21.4)).z, -21.5, "%s: to the hall" % when)
	assert_lt(_walk(Vector3(2.7, FLOOR_Y, -21.4), Vector3(2.7, FLOOR_Y, -26.0)).z, -25.9, "%s: to the walkway" % when)


func _body(height: float) -> CharacterBody3D:
	var body: CharacterBody3D = CharacterBody3D.new()
	body.collision_layer = 1 << 2
	body.collision_mask = 3
	var shape: CollisionShape3D = CollisionShape3D.new()
	var capsule: CapsuleShape3D = CapsuleShape3D.new()
	capsule.radius = RADIUS_M
	capsule.height = height
	shape.shape = capsule
	shape.position.y = height * 0.5
	body.add_child(shape)
	add_child_autofree(body)
	return body


## Pushes a body over the ground from one place toward another for longer than the way
## takes, and returns where it ends. It must keep ground under its feet.
func _walk(from: Vector3, to: Vector3, height: float = 1.7) -> Vector3:
	var body: CharacterBody3D = _body(height)
	body.global_position = from + Vector3.UP * 0.02
	var way: Vector3 = to - from
	for step: int in ceili(way.length() / 0.05) + 10:
		var left: Vector3 = (to - body.global_position).slide(Vector3.UP)
		var motion: Vector3 = left.limit_length(0.05)
		var hit: KinematicCollision3D = body.move_and_collide(motion)
		if hit != null:
			body.move_and_collide(hit.get_remainder().slide(hit.get_normal()))
		body.move_and_collide(Vector3.DOWN * 0.05)
	assert_almost_eq(body.global_position.y, from.y, 0.05, "keeps on the floor")
	var end: Vector3 = body.global_position
	body.queue_free()
	return end


func _distance(zone: Zone, from: Vector3, direction: Vector3, reach: float) -> float:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + direction * reach, GROUND)
	var hit: Dictionary = zone.get_world_3d().direct_space_state.intersect_ray(query)
	return NO_HIT if hit.is_empty() else from.distance_to(hit["position"])


## The first thing that a look of the player meets within reach.
func _look(space: PhysicsDirectSpaceState3D, eyes: Vector3, direction: Vector3, through: Array[RID] = []) -> Object:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(eyes, eyes + direction * BALANCE.reach_m, LOOK)
	query.collide_with_areas = true
	query.exclude = through
	var hit: Dictionary = space.intersect_ray(query)
	return null if hit.is_empty() else hit["collider"] as Object


func _has_room_for_a_body(space: PhysicsDirectSpaceState3D, eyes: Vector3) -> bool:
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	var ball: SphereShape3D = SphereShape3D.new()
	ball.radius = RADIUS_M - 0.01
	query.shape = ball
	query.transform.origin = eyes
	query.collision_mask = GROUND
	return space.intersect_shape(query, 1).is_empty()


func _is_in_ground(space: PhysicsDirectSpaceState3D, place: Vector3) -> bool:
	var query: PhysicsPointQueryParameters3D = PhysicsPointQueryParameters3D.new()
	query.position = place
	query.collision_mask = GROUND
	return not space.intersect_point(query, 1).is_empty()


## The middle, the corners and the middles of the edges and sides of a box to use.
func _points_of(thing: Interactable) -> Array[Vector3]:
	var result: Array[Vector3] = []
	for x: int in 3:
		for y: int in 3:
			for z: int in 3:
				result.append(thing.to_global((Vector3(x, y, z) - Vector3.ONE) * 0.499 * thing.size))
	return result


## Looks from each place into 1500 directions: each look must end at a block of the zone,
## except those that leave through an opening.
func _check_closed(zone: Zone, eyes: Array[Vector3], leaves: Callable) -> void:
	var space: PhysicsDirectSpaceState3D = zone.get_world_3d().direct_space_state
	var out: PackedStringArray = PackedStringArray()
	for at: Vector3 in eyes:
		for index: int in 1500:
			var up: float = 1.0 - 2.0 * (index + 0.5) / 1500.0
			var turn: float = index * PI * (3.0 - sqrt(5.0))
			var direction: Vector3 = Vector3(cos(turn) * sqrt(1.0 - up * up), up, sin(turn) * sqrt(1.0 - up * up))
			var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(at, at + direction * 100.0, GROUND)
			var hit: Dictionary = space.intersect_ray(query)
			if (hit.is_empty() or not zone.is_ancestor_of(hit["collider"])) and not leaves.call(at, at + direction * 100.0):
				out.append("%s toward %s" % [at, direction])
	assert_eq(out.size(), 0, "%s: %s" % [zone.name, ", ".join(out.slice(0, 3))])


## Where the line through two places crosses the plane at this z.
func _at_z(at: Vector3, to: Vector3, z: float) -> Vector3:
	return at.lerp(to, (z - at.z) / (to.z - at.z))
