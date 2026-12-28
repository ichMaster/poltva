extends LevelWalkTest
## The second way out of the tunnels beside the sluice hall: from the room of the tank up to the wheel of
## the sluice, which stands high over it, and through the long tunnel back to Dry Ford. Its end is bricked
## up, and she breaks the thin wall there. What is seen of the tunnel: test_way_back_look.gd.

const TUNNEL_Y: float = 6.2
const TANK: Vector3 = Vector3(-18.4, GALLERY_Y, -79.0)
const JUNCTION: Vector3 = Vector3(-23.9, TUNNEL_Y, -79.0)
## Before the wheel, with the gate below her.
const AT_WHEEL: Vector3 = Vector3(-23.9, TUNNEL_Y, -91.4)
const TURN: Vector3 = Vector3(-23.9, TUNNEL_Y, -28.0)
const MOUTH: Vector3 = Vector3(-9.0, 5.4, -28.0)
const CORRIDOR: Vector3 = Vector3(-7.2, 3.1, -28.0)
const NEAR_ENOUGH_TO_READ_M: float = 4.0
## Without a window the picture is square, so its real shape is reckoned with here.
const SCREEN_SHAPE: float = 16.0 / 9.0

var way_back: WayBack


func before_each() -> void:
	super()
	way_back = WayBack.of(get_tree())


func test_she_comes_from_the_tank_to_the_wheel() -> void:
	var result: WalkResult = await walk(DROUGHT, TANK, [WalkStep.to(JUNCTION), WalkStep.to(AT_WHEEL)])
	assert_true(result.is_ok(), result.describe())
	assert_gt(player.global_position.y, BALANCE.sluice_flood_full_m, "no water of the flood comes up here")


## On that walk she looks only ahead, and has each iron plate that points to the wheel before her, whole and near
## enough to read it, first the one in the junction.
func test_she_passes_both_plates_on_the_way_to_the_wheel() -> void:
	var seen_s: Dictionary[String, float] = {}
	var first: Array[String] = []
	var plates: Array[Node] = way_back.find_children("Plate_*", "MeshInstance3D", true, false)
	assert_eq(plates.size(), 2)
	var camera: Camera3D = player.get_node("Camera")
	var look: Callable = func() -> void:
		for plate: MeshInstance3D in plates:
			var box: AABB = plate.global_transform * plate.mesh.get_aabb()
			var is_whole: bool = camera.global_position.distance_to(box.get_center()) < NEAR_ENOUGH_TO_READ_M
			for corner: int in 8:
				var place: Vector3 = box.get_endpoint(corner)
				is_whole = is_whole and _is_in_picture(camera, place) and _is_free(camera.global_position, place + Vector3.RIGHT * 0.02)
			if is_whole:
				seen_s[plate.name] = seen_s.get(plate.name, 0.0) + get_physics_process_delta_time()
				if plate.name not in first:
					first.append(plate.name)
	get_tree().physics_frame.connect(look)
	var result: WalkResult = await walk(DROUGHT, TANK, [WalkStep.to(JUNCTION), WalkStep.to(AT_WHEEL)])
	get_tree().physics_frame.disconnect(look)
	assert_true(result.is_ok(), result.describe())
	gut.p(seen_s)
	assert_eq(first, ["Plate_Junction", "Plate_Start"] as Array[String])
	for plate: String in seen_s:
		assert_gt(seen_s[plate], 0.4, "%s: long enough to notice it" % plate)


func test_the_long_tunnel_leads_back_to_dry_ford() -> void:
	var route: Array[WalkStep] = [
		WalkStep.to(JUNCTION), WalkStep.to(TURN), WalkStep.to(MOUTH), WalkStep.to(CORRIDOR).at_any_height()]
	route.append_array(corridor_to_hall())
	var result: WalkResult = await walk(DROUGHT, AT_WHEEL, route)
	assert_true(result.is_ok(), result.describe())
	gut.p("from the wheel to the hall in %.1f s" % result.seconds)


## Over the edge in the middle and at both sides of the sill, at every speed. She lands in the corridor
## without a hit and goes on at once.
func test_she_goes_over_the_edge_at_every_speed() -> void:
	var condition: PlayerCondition = player.get_node("Condition")
	for gait: WalkStep.Gait in [WalkStep.Gait.WALK, WalkStep.Gait.RUN, WalkStep.Gait.CROUCH]:
		for beside: float in [-0.6, 0.0, 0.55]:
			var where: String = "gait %d, %.2f m beside the middle" % [gait, beside]
			var before_it: Vector3 = Vector3(-10.0, MOUTH.y, MOUTH.z + beside)
			var result: WalkResult = await walk(DROUGHT, before_it, [
				WalkStep.to(Vector3(CORRIDOR.x, CORRIDOR.y, before_it.z), gait).at_any_height().within(6.0),
				WalkStep.wait_until(player.is_on_ground, 2.0), WalkStep.to(CORRIDOR_BEND, gait)])
			assert_true(result.is_ok(), "%s: %s" % [where, result.describe()])
			assert_almost_eq(player.global_position.y, CORRIDOR.y, 0.05, where)
			assert_eq(condition.get_hits(), 0, "%s: nothing hurts her" % where)


## Slowly, a hand's breadth further each time, until she falls. She never stays hanging on the edge or
## between the edge and the wall opposite.
func test_she_does_not_stick_to_the_sill() -> void:
	for beside: float in [-0.55, 0.0, 0.55]:
		var x: float = MOUTH.x + 0.4
		WaterSystem.set_state_immediately(DROUGHT)
		player.place_at(Vector3(x, MOUTH.y, MOUTH.z + beside))
		while player.global_position.y > MOUTH.y - 0.3 and x < CORRIDOR.x:
			x += 0.1
			var result: WalkResult = await walker.walk([
				WalkStep.crouch_to(Vector3(x, MOUTH.y, MOUTH.z + beside)).near(0.06).at_any_height().within(1.5), WalkStep.wait(0.3)])
			assert_true(result.is_ok() or not player.is_on_ground(), "at x %.2f: %s" % [x, result.describe()])
		await walker.walk([WalkStep.wait(1.0)])
		assert_true(player.is_on_ground())
		assert_almost_eq(player.global_position.y, CORRIDOR.y, 0.05, "%.2f m beside the middle" % beside)


## From the corridor below nobody climbs back into the tunnel, at whatever speed and from wherever.
func test_the_drop_leads_only_one_way() -> void:
	for gait: WalkStep.Gait in [WalkStep.Gait.WALK, WalkStep.Gait.RUN, WalkStep.Gait.CROUCH]:
		for from: Vector3 in [CORRIDOR, CORRIDOR_BEND, Vector3(-3.0, CORRIDOR.y, -28.0)]:
			var result: WalkResult = await walk(DROUGHT, from, [WalkStep.to(MOUTH, gait).within(4.0)])
			assert_false(result.is_ok())
			assert_lt(player.global_position.y, CORRIDOR.y + 0.4, "from %.1v" % from)
	for node: Node in get_tree().get_nodes_in_group(Rungs.GROUP):
		assert_ne(way_back.get_number((node as Rungs).get_landing()), WayBack.NUMBER, "no rungs lead into the tunnel")


## The drop is only for her, and no other link touches the tunnel. So no enemy and no resident finds a way
## through it.
func test_only_she_finds_the_way() -> void:
	var found: Array[String] = []
	for node: Node in get_tree().get_nodes_in_group(RouteLink.GROUP):
		var link: RouteLink = node as RouteLink
		var ends: Array[int] = [
			way_back.get_number(link.get_from() + Vector3.UP), way_back.get_number(link.get_to() + Vector3.UP)]
		if WayBack.NUMBER not in ends:
			continue
		found.append(link.name)
		assert_true(link.only_player, link.name)
		assert_true(link.one_way, link.name)
		assert_eq(link.kind, RouteLink.Kind.DROP)
		assert_eq(ends, [WayBack.NUMBER, WayBack.CORRIDOR_ZONE] as Array[int], "from the tunnel to the corridor")
	assert_eq(found, ["DropToCorridor"] as Array[String])


## In every state of the water, and when the sluice hall is full after the choice.
func test_the_tunnel_is_always_dry() -> void:
	WaterSystem.set_physics_process(false)
	for choice: StringName in [&"", QuestState.SILENCE]:
		if not choice.is_empty():
			QuestState.choose(choice)
		for state: WaterSystem.State in [DROUGHT, WORKING, SURGE]:
			WaterSystem.set_state_immediately(state)
			var most: float = -INF
			for room: AABB in way_back.rooms:
				for column: int in range(1, 6):
					for row: int in range(1, 41):
						var place: Vector3 = room.position + room.size * Vector3(column / 6.0, 0.6, row / 41.0)
						place.y = _floor_below(place)
						most = maxf(most, WaterSystem.get_height_at(place) - place.y)
			assert_lt(most, -0.04, "state %d, choice '%s'" % [state, choice])
	WaterSystem.set_physics_process(true)
	QuestState.start_level(Transform3D.IDENTITY)


## Only from the porch.
func test_the_back_door_is_opened_from_the_porch() -> void:
	var door: BackDoor = level.find_child("BackDoor", true, false) as BackDoor
	var keepers: Vector3 = Vector3(-16.4, PLATFORM_Y, -97.25)
	var porch: Vector3 = Vector3(-13.2, PLATFORM_Y, -97.25)
	var from_there: WalkResult = await walk(DROUGHT, keepers, [WalkStep.to(porch).within(4.0)])
	assert_false(from_there.is_ok(), "bolted on the other side")
	var result: WalkResult = await walk(DROUGHT, porch, [
		WalkStep.use(door.get_node("OpenFromInside") as Interactable),
		WalkStep.wait_until(door.is_open, 5.0).named("wait until the door is open"), WalkStep.to(keepers)])
	assert_true(result.is_ok(), result.describe())
	QuestState.checkpoint_restored.emit(5, player.global_transform)
	assert_false(door.is_open(), "bolted again after a failure")


func _is_in_picture(camera: Camera3D, point: Vector3) -> bool:
	var there: Vector3 = camera.to_local(point)
	var half: float = tan(deg_to_rad(camera.fov * 0.5)) * -there.z
	return there.z < 0.0 and absf(there.y) < half and absf(there.x) < half * SCREEN_SHAPE


func _is_free(from: Vector3, to: Vector3) -> bool:
	return level.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1)).is_empty()


func _floor_below(from: Vector3) -> float:
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 4.0, 1)
	var hit: Dictionary = level.get_world_3d().direct_space_state.intersect_ray(ray)
	return (hit["position"] as Vector3).y if not hit.is_empty() else INF
