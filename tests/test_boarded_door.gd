extends LevelWalkTest
## The door between the hall and the upper walkway, in the level. From the hall it is a wall of old
## boards: no light, no gap, and nothing in the way of whoever stands before it. Whoever comes near and
## looks at it reads that it is barred from the inside, and nothing opens it from there. When it is
## opened from the walkway, all of the boards move, and they do so without touching anything.

const DOORWAY_X: Vector2 = Vector2(2.1, 3.3)
const DOORWAY_TOP_Y: float = 7.7
const HALL_WALL_Z: float = -22.5
## The outline of the boards that move, and the front of the deepest thing that hangs on them.
const FRONT: Rect2 = Rect2(1.7, 5.62, 2.0, 2.6)
const FRONT_Z: float = -22.105
const HANGING_Z: float = -21.98
## From lying under the lowest board to standing on a rail.
const EYE_HEIGHTS: Array[float] = [0.35, 0.9, 1.58, 2.6]
const SHUT: String = "Зачинено зсередини"
const EYES_ON_THE_WALKWAY: Array[Vector3] = [Vector3(2.7, MIDDLE_TIER_Y + 1.58, -23.4), Vector3(2.5, MIDDLE_TIER_Y + 0.9, -23.0)]
const BEFORE_IT: Vector3 = Vector3(2.7, MIDDLE_TIER_Y, -21.3)

var door: OneWayDoor


func before_each() -> void:
	super()
	door = level.find_child("DoorToHall", true, false) as OneWayDoor


## The player looks with her own eyes from every place on the landing, the galleries, the quays, the
## bed and the tiers above and below, at every part of the front and of the wall around it. What opens the
## door is never found from there.
func test_from_the_hall_only_one_text_is_found_and_it_has_no_key() -> void:
	WaterSystem.set_state_immediately(DROUGHT)
	await wait_physics_frames(2)
	assert_eq(_find_texts(EYES_ON_THE_WALKWAY).keys(), ["E – Відсунути засув"], "the same looks from the walkway")
	var eyes: Array[Vector3] = _eyes_in_the_hall()
	assert_gt(eyes.size(), 150)
	var shut: Dictionary[String, int] = _find_texts(eyes)
	assert_eq(shut.keys(), [SHUT], "shut")
	assert_gt(shut.get(SHUT, 0), 1000, "it is found from everywhere before the boards")
	# As soon as it begins to slide, and after that, there is none.
	(door.get_node("Leaf/OpenFromInside") as Interactable).use(player)
	while not door.is_open():
		assert_eq(_find_texts(eyes).size(), 0, "while it slides")
		await wait_seconds(BALANCE.door_open_s * 0.2)
	assert_eq(_find_texts(eyes).size(), 0, "open")


## With the key E, in every water and at every stage of the story.
func test_e_does_not_open_it_from_the_hall() -> void:
	for stage: int in range(1, 6):
		QuestState._stage = stage
		for state: WaterSystem.State in [DROUGHT, WORKING, SURGE]:
			var title: String = "stage %d, %s" % [stage, WaterSystem.State.keys()[state]]
			await _stand_before_it(state)
			assert_eq(player.get_target(), door.get_node("Leaf/ShutFromOutside") as Interactable, title)
			assert_eq((player.get_node("Screen/Reach") as PlayerReach).text, SHUT, title)
			await _press(&"interact")
			await wait_physics_frames(20)
			_assert_shut(title)


## With everything that she carries. In the station she lowers the gun instead of shooting, so the harpoon
## is let off here without her; and blows with the wrench.
func test_no_weapon_opens_it_from_the_hall() -> void:
	var weapons: PlayerWeapons = player.get_node("Camera/Weapons")
	for state: WaterSystem.State in [DROUGHT, WORKING, SURGE]:
		var title: String = WaterSystem.State.keys()[state]
		await _stand_before_it(state)
		weapons.set_harpoons(2)
		if not weapons.is_gun_out():
			await _press(&"holster")
		await wait_seconds(BALANCE.gun_return_s + BALANCE.gun_draw_s + 0.3)
		assert_true(weapons.is_gun_out(), title)
		await _press(&"shoot")
		await wait_seconds(0.2)
		assert_eq(weapons.get_harpoons(), 2, "%s: not among people" % title)
		weapons._fire()
		await wait_seconds(0.4)
		assert_eq(weapons.get_harpoons(), 1, "%s: a harpoon has hit the boards" % title)
		for blow: int in 3:
			await _press(&"strike")
			assert_true(weapons.is_drawn(), title)
			await wait_seconds(0.8)
		await _press(&"interact")
		_assert_shut(title)


## No ray from the hall gets past the boards: neither light nor the walkway is seen behind them.
func test_no_gap_is_seen_from_the_hall() -> void:
	var meshes: Array[TriangleMesh] = _meshes_near_the_door()
	assert_gt(meshes.size(), 5)
	var gaps: PackedStringArray = []
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 11
	var looks: int = 0
	for eye: Vector3 in [
		Vector3(2.7, 7.2, -21.0), Vector3(2.2, 6.0, -21.4), Vector3(3.2, 6.0, -21.4), Vector3(2.7, 7.2, -15.0),
		Vector3(-2.7, 7.2, -18.0), Vector3(4.4, 7.2, -20.6), Vector3(-2.7, 10.4, -19.0), Vector3(6.0, 1.9, -17.0),
		Vector3(0.0, 0.1, -12.0), Vector3(2.3, 8.0, -21.6), Vector3(3.1, 8.0, -21.6), Vector3(2.7, 5.9, -21.6),
	]:
		for index: int in 900:
			looks += 1
			var target: Vector3 = Vector3(
				random.randf_range(DOORWAY_X.x - 0.3, DOORWAY_X.y + 0.3), random.randf_range(MIDDLE_TIER_Y + 0.02, DOORWAY_TOP_Y + 0.3), HALL_WALL_Z)
			var nearest: Vector3 = _nearest_hit(meshes, eye, eye.direction_to(target))
			if nearest == Vector3.INF or nearest.z < HALL_WALL_Z + 0.09:
				gaps.append("%.2v to %.2v: %.2v" % [eye, target, nearest])
	assert_eq(gaps.size(), 0, "%d of %d: %s" % [gaps.size(), looks, "; ".join(gaps.slice(0, 5))])


## What stands and hangs there is where nobody walks: beside the landing, or flat on the boards.
func test_nothing_on_the_landing_is_in_her_way() -> void:
	var way: AABB = AABB(Vector3(2.1, MIDDLE_TIER_Y + 0.03, HANGING_Z), Vector3(1.2, 2.1, 1.5))
	assert_eq(_models_in(way, [level]), [] as Array[String])
	# The whole way that the front takes, with everything that hangs on it. What stays there is behind it
	# or beside it: the boards of the left side lie over its edge, and it slides away from them.
	var beside: float = FRONT.position.x + 0.45
	var swept: AABB = AABB(Vector3(beside, FRONT.position.y, FRONT_Z), Vector3(FRONT.end.x + door.slide_m - beside, FRONT.size.y, HANGING_Z - FRONT_Z))
	assert_eq(_models_in(swept, [level], door), [] as Array[String], "nothing is in the way of the front")


func test_the_landing_is_free_when_the_front_has_slid_away() -> void:
	await _open()
	# The posts of the door and the holds of its bolt and its bar stand at the sides.
	var way: AABB = AABB(Vector3(2.24, MIDDLE_TIER_Y + 0.03, -24.0), Vector3(1.02, 2.0, 3.0))
	assert_eq(_models_in(way, [level]), [] as Array[String])
	assert_gt(_front().position.x, DOORWAY_X.y, "nothing of it is left before the doorway")
	var result: WalkResult = await walk(WORKING, Vector3(2.7, MIDDLE_TIER_Y, -20.5), [WalkStep.to(Vector3(2.7, MIDDLE_TIER_Y, -26.0))])
	assert_true(result.is_ok(), result.describe())


## She stands on the landing, close to the boards, while somebody opens them from behind.
func test_the_front_does_not_touch_her() -> void:
	for x: float in [2.25, 2.7, 3.15]:
		player.place_at(Vector3(x, MIDDLE_TIER_Y, FRONT_Z + 0.33))
		await wait_physics_frames(5)
		var before: Vector3 = player.global_position
		door._leaf.position.x = 0.0
		door._sliding = false
		door._open = false
		door.open()
		var furthest: float = 0.0
		while not door.is_open():
			await wait_physics_frames(2)
			furthest = maxf(furthest, player.global_position.distance_to(before))
		assert_lt(furthest, 0.02, "at x %.2f" % x)


func test_a_saved_game_has_the_front_out_of_the_way() -> void:
	await _open()
	var save: SaveGame = SaveGame.new()
	door._on_saving(save)
	assert_true(save.door_is_open)
	var other: OneWayDoor = (load("res://level/one_way_door.tscn") as PackedScene).instantiate()
	other.position = door.position + Vector3(0.0, 40.0, 0.0)
	add_child_autofree(other)
	other._on_loaded(SaveGame.from_text(save.to_text()))
	assert_true(other.is_open())
	assert_almost_eq((other.get_node("Leaf") as Node3D).position.x, door.slide_m, 0.001)
	assert_eq(_texts_of(other), 0, "and nothing there has a text any more")


## At the end of the story she comes back along the walkway: the key E lifts the bar, the front gives way, and
## she walks out into the hall.
func test_at_the_end_she_comes_out_through_it() -> void:
	QuestState._stage = 5
	var result: WalkResult = await walk(SURGE, Vector3(2.7, MIDDLE_TIER_Y, -28.0), [
		WalkStep.to(Vector3(2.7, MIDDLE_TIER_Y, -23.7)),
		WalkStep.use(door.get_node("Leaf/OpenFromInside") as Interactable),
		WalkStep.wait(BALANCE.door_open_s + 0.3),
		WalkStep.to(Vector3(2.7, MIDDLE_TIER_Y, -19.0))])
	assert_true(result.is_ok(), result.describe())
	assert_true(door.is_open())
	assert_gt(_front().position.x, DOORWAY_X.y, "the boards of the hall have gone with it")


# --- Helpers ------------------------------------------------------------------------------

func _open() -> void:
	door.slide_s = 0.05
	(door.get_node("Leaf/OpenFromInside") as Interactable).use(player)
	await wait_for_signal(door.opened, 2.0)
	await wait_physics_frames(2)


## On the landing, close to the boards, and looking straight at them.
func _stand_before_it(state: WaterSystem.State) -> void:
	WaterSystem.set_state_immediately(state)
	player.place_at(BEFORE_IT)
	await wait_physics_frames(5)


func _assert_shut(title: String) -> void:
	assert_false(door.is_open(), title)
	assert_false(door._sliding, title)
	assert_eq(door._leaf.position.x, 0.0, title)


func _texts_of(of: OneWayDoor) -> int:
	return of.find_children("*", "Interactable", true, false).filter(func(thing: Node) -> bool: return (thing as Interactable).enabled).size()


## The outline of the boards that move, where they are now.
func _front() -> AABB:
	var boards: MeshInstance3D = door.find_children("Boards", "MeshInstance3D", true, false)[0]
	return boards.global_transform * boards.get_aabb()


## Places where her eyes can be: a body fits around them, and the floor of a tier, the landing, a
## stair, the quay or the bed is not far below, or she falls or climbs past.
func _eyes_in_the_hall() -> Array[Vector3]:
	var result: Array[Vector3] = []
	var space: PhysicsDirectSpaceState3D = level.get_world_3d().direct_space_state
	var room: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	var ball: SphereShape3D = SphereShape3D.new()
	ball.radius = BALANCE.body_radius_m - 0.02
	room.shape = ball
	room.collision_mask = 1
	for x: int in 15:
		for z: int in 6:
			for floor_y: float in [MIDDLE_TIER_Y - 1.6, MIDDLE_TIER_Y - 0.8, MIDDLE_TIER_Y, TOP_TIER_Y - 0.6]:
				for height: float in EYE_HEIGHTS:
					var eye: Vector3 = Vector3(0.9 + x * 0.25, floor_y + height, HALL_WALL_Z + 0.3 + z * 0.3)
					room.transform.origin = eye
					if space.intersect_shape(room, 1).is_empty():
						result.append(eye)
	return result


## A short press of the key or the button of an action.
func _press(action: StringName) -> void:
	for is_pressed: bool in [true, false]:
		var event: InputEventAction = InputEventAction.new()
		event.action = action
		event.pressed = is_pressed
		Input.parse_input_event(event)
		await wait_physics_frames(3)


## The texts that her own Reach shows from these places, looking at every part of the front and beside
## it, and from how many looks.
func _find_texts(eyes: Array[Vector3]) -> Dictionary[String, int]:
	var reach: PlayerReach = player.get_node("Screen/Reach")
	var found: Dictionary[String, int] = {}
	for eye: Vector3 in eyes:
		for x: int in 9:
			for y: int in 8:
				var target: Vector3 = Vector3(1.5 + x * 0.3, MIDDLE_TIER_Y + 0.1 + y * 0.34, -22.42)
				reach.look(eye, eye.direction_to(target), BALANCE.reach_m)
				if reach.get_target() != null and door.is_ancestor_of(reach.get_target()):
					found[reach.text] = found.get(reach.text, 0) + 1
	reach.look_away()
	return found


func _meshes_near_the_door() -> Array[TriangleMesh]:
	var place: AABB = AABB(Vector3(0.0, 4.0, -23.3), Vector3(6.0, 5.5, 2.3))
	var result: Array[TriangleMesh] = []
	for node: Node in level.find_children("*", "MeshInstance3D", true, false):
		var instance: MeshInstance3D = node
		if not _is_of_a_model(instance) or not instance.is_visible_in_tree() or not (instance.global_transform * instance.get_aabb()).intersects(place):
			continue
		var faces: PackedVector3Array = instance.global_transform * instance.mesh.get_faces()
		var near: PackedVector3Array = []
		for index: int in range(0, faces.size(), 3):
			if AABB(faces[index], Vector3.ZERO).expand(faces[index + 1]).expand(faces[index + 2]).intersects(place):
				near.append_array(faces.slice(index, index + 3))
		if near.is_empty():
			continue
		var mesh: TriangleMesh = TriangleMesh.new()
		mesh.create_from_faces(near)
		result.append(mesh)
	return result


## The nearest place where a ray meets one of the models, or INF.
func _nearest_hit(meshes: Array[TriangleMesh], from: Vector3, direction: Vector3) -> Vector3:
	var nearest: Vector3 = Vector3.INF
	for mesh: TriangleMesh in meshes:
		var hit: Dictionary = mesh.intersect_ray(from, direction)
		if not hit.is_empty() and from.distance_to(hit["position"] as Vector3) < from.distance_to(nearest):
			nearest = hit["position"]
	return nearest


## The meshes of the models that reach into a space. "without" and what is below it does not count.
func _models_in(space: AABB, roots: Array[Node3D], without: Node = null) -> Array[String]:
	var result: Array[String] = []
	for root: Node3D in roots:
		for node: Node in root.find_children("*", "MeshInstance3D", true, false):
			var instance: MeshInstance3D = node
			if not _is_of_a_model(instance) or without != null and without.is_ancestor_of(instance):
				continue
			if not (instance.global_transform * instance.get_aabb()).intersects(space):
				continue
			var faces: PackedVector3Array = instance.global_transform * instance.mesh.get_faces()
			for index: int in range(0, faces.size(), 3):
				if _is_in(space, faces[index], faces[index + 1], faces[index + 2]):
					result.append("%s at %.2v" % [instance.name, (faces[index] + faces[index + 1] + faces[index + 2]) / 3.0])
					break
	return result


## What the scripts make, such as the water and the lit air around the lamps, is no model.
func _is_of_a_model(instance: MeshInstance3D) -> bool:
	return instance.mesh != null and instance.owner != null and instance.owner.scene_file_path.begins_with("res://models/")


## Whether an edge of a triangle goes through a space.
func _is_in(space: AABB, a: Vector3, b: Vector3, c: Vector3) -> bool:
	return space.intersects_segment(a, b) != null or space.intersects_segment(b, c) != null or space.intersects_segment(c, a) != null
