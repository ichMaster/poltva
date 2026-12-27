extends GutTest
## HiddenParts keeps from being drawn what walls hide in the sluice hall and its tunnels. Whatever it
## hides must really be out of sight: here lines are drawn from everywhere in a room to the parts that are
## not drawn from there, and a wall has to stand in the way of each.

const LEVEL: PackedScene = preload("res://level/dry_ford.tscn")
## Lines from one room to one part, and the places to choose their ends from.
const LINES: int = 5000
const EYES: int = 120
const SEED: int = 6
## Eyes are at most so high over a floor: she stands, hangs on rungs or swims.
const OVER_FLOOR_M: Vector2 = Vector2(0.5, 4.2)
## The models stand out a little before the solid walls.
const PROUD_M: float = 0.18
const BURIED_M: float = 0.03
## A corner lies on the face of a wall or a floor that other rooms may share. So the end of a line is moved
## so far into the room of its mesh, if there is one.
const INTO_ROOM_M: float = 0.3
## A door can be open, however it stands now.
const CAN_OPEN: Array[String] = ["SluiceHall/Props/KeeperDoor/Leaf", "SluiceHall/Props/BackDoor/Leaf"]
## So many of the lines may be free: through a chink one sees a hand's breadth of a dark wall far away.
const CHINKS: float = 0.012

var _level: Node3D
var _hidden: HiddenParts
var _space: PhysicsDirectSpaceState3D
var _random: RandomNumberGenerator = RandomNumberGenerator.new()


func before_all() -> void:
	WaterSystem.set_physics_process(false)
	WaterSystem.set_state_immediately(WaterSystem.State.DROUGHT)
	_level = LEVEL.instantiate()
	add_child(_level)
	_hidden = _level.get_node("HiddenParts")
	await wait_physics_frames(3)
	_space = _level.get_world_3d().direct_space_state


func after_all() -> void:
	_level.free()
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	WaterSystem.set_physics_process(true)


func test_every_part_is_in_the_level() -> void:
	for part: HiddenPart in _hidden.parts:
		assert_gt(part.unseen_from.size(), 0, part.resource_scene_unique_id)
		for path: NodePath in part.nodes:
			assert_true(_hidden.get_node_or_null(path) is Node3D, "%s is there" % path)
		for room: StringName in part.unseen_from:
			assert_true(_hidden.rooms.has(room), "%s is a room" % room)


## The part that is looked at last would decide.
func test_no_node_is_in_two_parts() -> void:
	var seen: Array[NodePath] = []
	for part: HiddenPart in _hidden.parts:
		for path: NodePath in part.nodes:
			assert_does_not_have(seen, path)
			seen.append(path)


func test_walls_hide_what_is_not_drawn() -> void:
	var solid: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
	var open: Array[RID] = []
	for path: String in CAN_OPEN:
		open.append((_level.get_node(path) as CollisionObject3D).get_rid())
	for body: CollisionObject3D in _level.find_children("*", "CharacterBody3D", true, false):
		open.append(body.get_rid())
	solid.exclude = open
	var eyes: Dictionary[StringName, Array] = {}
	for room: StringName in _hidden.rooms:
		eyes[room] = _find_eyes(_hidden.rooms[room], solid)
		assert_gt(eyes[room].size(), 5, "places in %s" % room)
	for part: HiddenPart in _hidden.parts:
		# Each pair has its own places, so that another room or part does not change the lines of all others.
		_random.seed = hash([SEED, part.resource_scene_unique_id])
		var targets: PackedVector3Array = _find_targets(part)
		for room: StringName in part.unseen_from:
			_random.seed = hash([SEED, part.resource_scene_unique_id, room])
			var free: int = 0
			var example: String = ""
			for line: int in LINES:
				var eye: Vector3 = eyes[room][_random.randi() % eyes[room].size()]
				var target: Vector3 = targets[_random.randi() % targets.size()]
				solid.from = eye
				solid.to = target
				var hit: Dictionary = _space.intersect_ray(solid)
				if hit.is_empty() or (hit["position"] as Vector3).distance_to(target) < PROUD_M:
					free += 1
					example = "from %.1v to %.1v" % [eye, target]
			assert_lte(free, int(LINES * CHINKS), "%s seen from %s, %s" % [part.nodes[0], room, example])


func test_from_outside_the_rooms_everything_is_drawn() -> void:
	for eye: Vector3 in [Vector3(0.0, 0.1, -20.0), Vector3(0.0, 2.0, 0.0), Vector3(4.0, 7.2, -70.0)] as Array[Vector3]:
		_hidden.look_from(eye)
		for part: HiddenPart in _hidden.parts:
			for path: NodePath in part.nodes:
				assert_true((_hidden.get_node(path) as Node3D).visible, "%s from %.1v" % [path, eye])


func test_a_part_is_drawn_again_where_it_can_be_seen() -> void:
	var hall: Node3D = _level.get_node("SluiceHall/Model/Building")
	var settling: Node3D = _level.get_node("SluiceHall/Model/Tunnels/Settling_2")
	_hidden.look_from(Vector3(5.0, 4.6, -90.0))
	assert_true(hall.visible)
	assert_false(settling.visible)
	_hidden.look_from(Vector3(-24.0, 0.0, -90.0))
	assert_false(hall.visible)
	assert_true(settling.visible)
	# At the wheel over the sluice.
	_hidden.look_from(Vector3(-23.9, 7.8, -91.2))
	assert_false(hall.visible)
	for path: String in ["Props/OldSluice", "Model/Tower/Tower", "Model/Tower/Loggia", "../WayBack/Model"]:
		assert_true((_level.get_node("SluiceHall").get_node(path) as Node3D).visible, path)
	# High over the water before the gate, on the way of the camera of the ending.
	for eye: Vector3 in [Ending.PEOPLE_WAYS[QuestState.SILENCE][0][0], Ending.PEOPLE_WAYS[QuestState.SILENCE][0][2]] as Array[Vector3]:
		_hidden.look_from(eye)
		assert_false(hall.visible)
		assert_true(settling.visible)
		for path: String in ["Props/OldSluice", "Model/Tower/Tower", "Model/Tower/Tower_Vault", "Model/Tower/Loggia"]:
			assert_true((_level.get_node("SluiceHall").get_node(path) as Node3D).visible, path)


# Places


## Places in a room where her eyes can be.
func _find_eyes(room: AABB, solid: PhysicsRayQueryParameters3D) -> Array[Vector3]:
	_random.seed = SEED
	var found: Array[Vector3] = []
	for attempt: int in EYES * 20:
		if found.size() >= EYES:
			break
		var eye: Vector3 = room.position + room.size * Vector3(_random.randf(), _random.randf(), _random.randf())
		if _is_solid(eye):
			continue
		solid.from = eye
		solid.to = eye + Vector3.DOWN * OVER_FLOOR_M.y
		var hit: Dictionary = _space.intersect_ray(solid)
		if not hit.is_empty() and eye.y - (hit["position"] as Vector3).y > OVER_FLOOR_M.x:
			found.append(eye)
	return found


## Corners of the meshes of a part, and of the boxes around whatever is drawn otherwise.
func _find_targets(part: HiddenPart) -> PackedVector3Array:
	var all: PackedVector3Array = []
	for path: NodePath in part.nodes:
		var top: Node = _hidden.get_node(path)
		var drawn: Array[Node] = top.find_children("*", "GeometryInstance3D", true, false)
		if top is GeometryInstance3D:
			drawn.append(top)
		for view: GeometryInstance3D in drawn:
			var mesh: ArrayMesh = (view as MeshInstance3D).mesh as ArrayMesh if view is MeshInstance3D else null
			if mesh == null or (view as MeshInstance3D).skeleton != NodePath("") and view.has_node((view as MeshInstance3D).skeleton) \
					and view.get_node((view as MeshInstance3D).skeleton) is Skeleton3D:
				all.append(view.global_transform * view.get_aabb().get_center())
				continue
			var middle: Vector3 = view.global_transform * view.get_aabb().get_center()
			for surface: int in mesh.get_surface_count():
				var corners: PackedVector3Array = mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
				for number: int in mini(12, corners.size()):
					var corner: Vector3 = view.global_transform * corners[_random.randi() % corners.size()]
					var inside: Vector3 = corner.move_toward(middle, INTO_ROOM_M)
					if not _is_solid(inside):
						all.append(inside)
					elif not _is_buried(corner):
						all.append(corner)
	return all


## A corner deep in a wall or a floor is never seen, from neither side.
func _is_buried(corner: Vector3) -> bool:
	for way: Vector3 in [Vector3.UP, Vector3.DOWN, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK] as Array[Vector3]:
		if not _is_solid(corner + way * BURIED_M):
			return false
	return true


func _is_solid(place: Vector3) -> bool:
	var point: PhysicsPointQueryParameters3D = PhysicsPointQueryParameters3D.new()
	point.position = place
	return not _space.intersect_point(point, 1).is_empty()
