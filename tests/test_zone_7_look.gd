extends GutTest
## The final look of the upper walkway: it closes the view, agrees with the solid ground below
## it, leaves the way free, and the model of the door moves with the leaf.

const WALKWAY: PackedScene = preload("res://level/zones/zone_7_walkway.tscn")

const FLOOR_Y: float = 5.6
const RAIL_X: float = 3.65
## Where one can stand on the ledge: the capsule of the player keeps its radius from the wall.
const WALL_X: float = 1.7
const DOOR_Z: float = -22.22
## The passage of the door between its brick sides, and where it ends at the wall of the hall.
const PASSAGE: Rect2 = Rect2(2.04, FLOOR_Y - 0.01, 1.32, 2.27)
const PASSAGE_END_Z: float = -23.25
## The ledge is open to the landing of the sluice hall.
const LANDING: Rect2 = Rect2(1.69, FLOOR_Y - 0.01, 2.02, 2.62)
const START_Z: float = -64.5
const MAX_TRIANGLES: int = 150_000
const MAX_MESHES: int = 40
## So much may something stand out from the wall beside the ledge, which is itself out of true by
## up to 1.7 cm. Above HEADS_Y there are the pipe and its brackets.
const DECORATION_M: float = 0.065
const HEADS_Y: float = 7.72
const SLIT: Vector3 = Vector3(0.0012, 0.0012, 0.0012)

## The triangles of every surface, named after its mesh and its material: three points each, in
## the space of the level.
static var _faces: Dictionary[String, PackedVector3Array] = {}
static var _solids: Dictionary[String, TriangleMesh] = {}
## Cloth is drawn from both sides.
static var _two_sided: Dictionary[String, bool] = {}

## No constant: the compiler would read its colour only once.
var _glow: StandardMaterial3D = preload("res://materials/zone_7_glow.tres")
var _zone: Zone
var _model: Node3D


func before_each() -> void:
	_zone = WALKWAY.instantiate()
	add_child_autofree(_zone)
	_model = _zone.get_node("Model")
	if not _faces.is_empty():
		return
	for instance: MeshInstance3D in _meshes(_model):
		if instance.name == "DoorGlow":
			continue
		var faces: PackedVector3Array = instance.global_transform * instance.mesh.get_faces()
		var first: int = 0
		# Mesh.get_faces() lists the surfaces in order.
		for surface: int in instance.mesh.get_surface_count():
			var indices: PackedInt32Array = instance.mesh.surface_get_arrays(surface)[Mesh.ARRAY_INDEX]
			var key: String = "%s %s" % [instance.name, instance.mesh.surface_get_material(surface).resource_name]
			_faces[key] = faces.slice(first, first + indices.size())
			_solids[key] = TriangleMesh.new()
			_solids[key].create_from_faces(_faces[key])
			first += indices.size()
			var material: ShaderMaterial = instance.get_active_material(surface) as ShaderMaterial
			_two_sided[key] = material != null and material.shader.code.contains("cull_disabled")


func after_all() -> void:
	_faces.clear()
	_solids.clear()
	_two_sided.clear()


# --- The ledge and the shaft --------------------------------------------------------------

## The bodies of the lamps are looked after by tests/test_final_look.gd.
func test_no_plain_block_is_seen_and_each_sounds_like_its_model() -> void:
	var sounds: Dictionary[String, Block.Kind] = {
		"Ledge": Block.Kind.STONE, "ThresholdFloor": Block.Kind.STONE, "Rail": Block.Kind.METAL,
		"Leaf": Block.Kind.WOOD, "Boards": Block.Kind.WOOD, "FrameBeside": Block.Kind.STONE, "Sill": Block.Kind.WOOD,
		"BeamAbove": Block.Kind.WOOD, "Batten": Block.Kind.WOOD, "Handle": Block.Kind.METAL,
	}
	var checked: int = 0
	for node: Node in _zone.find_children("*", "Block", true, false):
		var block: Block = node
		if block.name.begins_with("LampShade"):
			continue
		assert_eq(block.kind, Block.Kind.HIDDEN, block.name)
		for start: String in sounds:
			if block.name.begins_with(start) and not block.name.begins_with("LedgeWall"):
				checked += 1
				assert_true(block.is_in_group(Block.SURFACES[sounds[start]]), "%s sounds like its model" % block.name)
	assert_eq(checked, 21, "two halves of the ledge, two of the threshold, eight parts of the rail, nine of the door")


func test_budget_and_materials() -> void:
	var triangles: int = 0
	var instances: Array[MeshInstance3D] = _meshes(_zone.get_node("Model"))
	instances.append_array(_meshes(_door().get_node("Leaf/Model")))
	for instance: MeshInstance3D in instances:
		triangles += instance.mesh.get_faces().size() / 3
		for surface: int in instance.mesh.get_surface_count():
			var material: Material = instance.get_active_material(surface)
			var slot: String = instance.mesh.surface_get_material(surface).resource_name
			assert_not_null(material, "%s, surface %d" % [instance.name, surface])
			assert_true(ResourceLoader.exists("res://materials/%s.tres" % slot), "%s: a material named %s" % [instance.name, slot])
	assert_between(triangles, 20_000, MAX_TRIANGLES)
	assert_lt(instances.size(), MAX_MESHES)


## A ray that meets nothing, or a surface from behind, would show as a hole. The ways out are
## the open end at the landing of the sluice hall and the passage of the door.
func test_no_holes_seen_from_the_ledge() -> void:
	var eyes: Array[Vector3] = [Vector3(2.7, 7.2, -24.2)]
	for z: float in [-63.9, -60.3, -56.1, -52.0, -47.7, -43.4, -39.2, -34.9, -30.6, -26.4]:
		eyes.append(Vector3(2.1, FLOOR_Y + 1.6, z))
		eyes.append(Vector3(3.35, FLOOR_Y + 1.0, z))
		# Over the rail: from here the player looks down to the bed and up behind the girders.
		eyes.append(Vector3(RAIL_X + 0.1, FLOOR_Y + 1.6, z))
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 7
	var holes: PackedStringArray = PackedStringArray()
	for eye: Vector3 in eyes:
		for ray: int in 700:
			var direction: Vector3 = Vector3(random.randfn(), random.randfn(), random.randfn()).normalized()
			# What only one ray gets through is narrower than 4 mm: an edge between two pieces.
			if _is_hole(eye, direction) and _is_hole(eye + SLIT, direction) and _is_hole(eye - SLIT, direction):
				var hit: Dictionary = _first_hit(eye, direction)
				holes.append("%s towards %s: %s at %s" % [eye, direction, hit.get("mesh", "nothing"), hit.get("position", "")])
	assert_eq(holes.size(), 0, "\n".join(holes.slice(0, 8)))


func test_floor_that_is_seen_lies_on_the_solid_floor() -> void:
	var bad: PackedStringArray = PackedStringArray()
	var z: float = START_Z + 0.05
	while z < PASSAGE_END_Z:
		for x: float in [1.95, 2.3, 2.7, 3.1, 3.47]:
			if z > -24.6 and (x < 2.1 or x > 3.3):
				continue
			var height: float = _height_below(Vector3(x, FLOOR_Y + 1.5, z))
			# The joints between the slabs are deeper than their worn tops.
			if height > FLOOR_Y + 0.02 or height < FLOOR_Y - 0.04:
				bad.append("x %.2f, z %.2f: %.3f" % [x, z, height])
		z += 0.13
	assert_eq(bad.size(), 0, ", ".join(bad.slice(0, 6)))


func test_way_along_the_ledge_and_through_the_door_is_free() -> void:
	var ledge: AABB = _space(Vector3(WALL_X + DECORATION_M, FLOOR_Y + 0.06, START_Z), Vector3(RAIL_X - 0.12, HEADS_Y, -24.55))
	# The posts of the door and the hold of its bolt stand at the sides, where no body gets.
	var passage: AABB = _space(Vector3(PASSAGE.position.x + 0.1, FLOOR_Y + 0.06, -24.5), Vector3(PASSAGE.end.x - 0.07, 7.65, DOOR_Z - 0.2))
	for mesh_name: String in _faces:
		for space: AABB in [ledge, passage]:
			var at: Vector3 = _first_point_in(mesh_name, space)
			assert_eq(at, Vector3.INF, "%s stays out of the way" % mesh_name)


## The solid rail stops the player also where its model has rusted through, so there has to be
## something to see at both heights everywhere.
func test_both_bars_of_the_rail_are_seen_where_they_stop_the_player() -> void:
	for height: float in [6.51, 6.05]:
		var gaps: PackedStringArray = PackedStringArray()
		var z: float = -64.1
		while z < -24.9:
			var seen: bool = false
			for step: int in 25:
				var eye: Vector3 = Vector3(2.7, height + 0.01 * (step - 12), z)
				var hit: Dictionary = _first_hit(eye, Vector3.RIGHT)
				seen = seen or (not hit.is_empty() and absf((hit["position"] as Vector3).x - RAIL_X) < 0.13)
			if not seen:
				gaps.append("%.1f" % z)
			z += 0.2
		assert_eq(gaps.size(), 0, "no bar at the height %.2f at z %s" % [height, ", ".join(gaps.slice(0, 8))])


func test_shaft_shows_its_bed_in_a_drought_and_hides_it_at_the_working_level() -> void:
	var highest: float = -INF
	var lowest: float = INF
	var z: float = -63.5
	while z < -25.0:
		for x: float in [4.2, 4.8, 5.4, 6.0]:
			var height: float = _height_below(Vector3(x, 0.5, z))
			highest = maxf(highest, height)
			lowest = minf(lowest, height)
		z += 0.5
	assert_gt(lowest, -1.75, "the bed is closed")
	assert_lt(highest, WaterSystem.level_of(WaterSystem.State.WORKING) - 0.3, "nothing of the bed stands out of the water")
	assert_gt(highest, WaterSystem.level_of(WaterSystem.State.DROUGHT), "in a drought there is ground to see")


# --- The door -----------------------------------------------------------------------------

func test_leaf_is_a_door_towards_the_walkway_and_nothing_but_boards_towards_the_hall() -> void:
	var solid: AABB = (_door().get_node("Leaf") as Block).bounds()
	var solid_boards: AABB = (_door().get_node("Leaf/Boards") as Block).bounds()
	var ledge_side: float = INF
	var planks: AABB = AABB(solid.get_center(), Vector3.ZERO)
	var boards: AABB = AABB()
	for instance: MeshInstance3D in _meshes(_door().get_node("Leaf/Model")):
		var box: AABB = instance.global_transform * instance.get_aabb()
		if instance.name == "Boards":
			boards = box
			continue
		if instance.name.begins_with("Leaf"):
			planks = planks.merge(box)
		assert_lt(box.end.z, solid_boards.position.z + 0.02, "%s is hidden behind the boards" % instance.name)
		ledge_side = minf(ledge_side, box.position.z)
	assert_lt(ledge_side, solid.position.z - 0.03, "bolt and bar on the side of the walkway")
	assert_almost_eq(planks.position.x, solid.position.x, 0.03)
	assert_almost_eq(planks.end.x, solid.end.x, 0.03)
	assert_almost_eq(planks.end.y, solid.end.y, 0.03)
	# The boards reach over the doorway and its stone frame, and stop her where they are seen.
	assert_almost_eq(boards.position.x, solid_boards.position.x, 0.03)
	assert_almost_eq(boards.end.x, solid_boards.end.x, 0.03)
	assert_almost_eq(boards.position.y, solid_boards.position.y, 0.03)
	assert_almost_eq(boards.end.y, solid_boards.end.y, 0.03)
	assert_lt(boards.position.x, PASSAGE.position.x - 0.3)
	assert_gt(boards.end.x, PASSAGE.end.x + 0.3)
	assert_gt(boards.end.y, PASSAGE.end.y + 0.3)
	assert_between(boards.end.z - solid_boards.end.z, 0.0, 0.12, "what hangs on them is flat")


## The chinks of the leaf glow towards the walkway. From the hall no light may be seen there.
func test_no_glow_towards_the_hall() -> void:
	var seen: int = 0
	for instance: MeshInstance3D in _meshes(_door()):
		if instance.name != "Chinks":
			continue
		var faces: PackedVector3Array = instance.global_transform * instance.mesh.get_faces()
		for index: int in range(0, faces.size(), 3):
			seen += 1
			assert_false(Plane(faces[index], faces[index + 1], faces[index + 2]).is_point_over(Vector3(2.7, FLOOR_Y + 1.6, -20.0)))
	assert_gt(seen, 0)
	for node: Node in _zone.find_children("*", "OmniLight3D", true, false):
		var lamp: OmniLight3D = node
		# Lamps far from the camera cast no shadows, so their light would go through the wall.
		assert_gt(DOOR_Z + 0.115 - lamp.global_position.z, lamp.omni_range, "the light of %s ends before the boards" % lamp.name)


func test_model_slides_with_the_leaf_and_unlocks_first() -> void:
	var door: OneWayDoor = _door()
	var bolt: Node3D = door.get_node("Leaf/Model/Door/Bolt")
	var bar: Node3D = door.get_node("Leaf/Model/Door/Bar")
	var bolt_x: float = bolt.position.x
	var shut: AABB = _seen_leaf(door)
	assert_lt(shut.position.x, PASSAGE.position.x + 0.01, "shut: the passage is covered")
	assert_gt(shut.end.x, PASSAGE.end.x - 0.01)
	door.slide_s = 0.6
	door.unlock_s = 0.1
	door.open()
	await wait_seconds(0.25)
	assert_almost_eq(bolt.position.x - bolt_x, door.bolt_m, 0.001, "the bolt is drawn while the leaf still slides")
	assert_almost_eq(absf(bar.rotation_degrees.z), door.bar_degrees, 0.1)
	assert_false(door.is_open())
	await wait_for_signal(door.opened, 2.0)
	await wait_physics_frames(2)
	assert_gt(_seen_leaf(door).position.x, PASSAGE.end.x - 0.01, "open: nothing of the leaf is left in the passage")


## In a loaded game the door is open at once, and so is its model.
func test_loaded_door_has_its_model_out_of_the_way() -> void:
	var save: SaveGame = SaveGame.new()
	save.door_is_open = true
	var door: OneWayDoor = _door()
	var bolt: Node3D = door.get_node("Leaf/Model/Door/Bolt")
	var bolt_x: float = bolt.position.x
	door._on_loaded(save)
	assert_gt(_seen_leaf(door).position.x, PASSAGE.end.x - 0.01)
	assert_almost_eq(bolt.position.x - bolt_x, door.bolt_m, 0.001, "the bolt is drawn")
	assert_almost_eq((door.get_node("Leaf/Model/Door/Bar") as Node3D).rotation_degrees.z, -door.bar_degrees, 0.1, "the bar is up")


func test_glow_follows_the_nearest_lamp_of_the_hall() -> void:
	var near: OmniLight3D = _lamp(Vector3(2.7, 8.0, DOOR_Z + 3.0), 0.5)
	var far: OmniLight3D = _lamp(Vector3(2.7, 8.0, DOOR_Z + 9.0), 0.05)
	var behind: OmniLight3D = _lamp(Vector3(2.7, 8.0, DOOR_Z - 1.0), 0.05)
	await wait_process_frames(3)
	var bright: float = _glow.albedo_color.get_luminance()
	assert_gt(bright, 0.1, "light comes through the chinks")
	far.light_color = Color.WHITE
	behind.light_color = Color.WHITE
	await wait_process_frames(2)
	assert_almost_eq(_glow.albedo_color.get_luminance(), bright, 0.001, "other lamps do not matter")
	near.light_color = Color(0.1, 0.1, 0.1)
	await wait_process_frames(2)
	assert_lt(_glow.albedo_color.get_luminance(), bright * 0.7, "it gets darker with the lamp")
	near.visible = false
	await wait_process_frames(2)
	assert_almost_eq(_glow.albedo_color.get_luminance(), 0.0, 0.001, "dark hall, no glow")


## The light on the threshold and on the sides of the passage is seen only from its front.
func test_glow_faces_whoever_comes_along_the_ledge() -> void:
	var glow: MeshInstance3D = _model.find_child("DoorGlow", true, false)
	var faces: PackedVector3Array = glow.global_transform * glow.mesh.get_faces()
	var eye: Vector3 = Vector3(2.7, FLOOR_Y + 1.6, -25.5)
	var hidden: int = 0
	for index: int in range(0, faces.size(), 3):
		if not Plane(faces[index], faces[index + 1], faces[index + 2]).is_point_over(eye):
			hidden += 1
	assert_gt(faces.size(), 0)
	assert_eq(hidden, 0, "triangles of the glow that nobody sees")


# --- Helpers ------------------------------------------------------------------------------

func _door() -> OneWayDoor:
	return _zone.find_children("*", "OneWayDoor", true, false)[0]


func _lamp(at: Vector3, grey: float) -> OmniLight3D:
	var lamp: OmniLight3D = OmniLight3D.new()
	lamp.light_color = Color(grey, grey, grey)
	lamp.add_to_group(OneWayDoor.LAMP_GROUP)
	add_child_autofree(lamp)
	lamp.global_position = at
	return lamp


func _seen_leaf(door: OneWayDoor) -> AABB:
	var result: AABB = AABB()
	for instance: MeshInstance3D in _meshes(door.get_node("Leaf/Model")):
		if instance.name.begins_with("Leaf") or instance.name == "Boards":
			var box: AABB = instance.global_transform * instance.get_aabb()
			result = result.merge(box) if result.has_volume() else box
	return result


func _meshes(root: Node) -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		result.append(node as MeshInstance3D)
	return result


func _space(from: Vector3, to: Vector3) -> AABB:
	return AABB(from, to - from)


func _is_hole(eye: Vector3, direction: Vector3) -> bool:
	var hit: Dictionary = _first_hit(eye, direction)
	var reach: float = eye.distance_to(hit["position"] as Vector3) if not hit.is_empty() else INF
	return not hit.get("front", false) and not _leaves(eye, direction, reach)


## Whether a ray goes out at one of the two open ends within its first `reach` metres.
func _leaves(eye: Vector3, direction: Vector3, reach: float) -> bool:
	var ways: Dictionary[float, Rect2] = {START_Z: LANDING, PASSAGE_END_Z: PASSAGE}
	for end_z: float in ways:
		var way: float = (end_z - eye.z) / direction.z
		var at: Vector3 = eye + direction * way
		if way > 0.0 and way <= reach + 0.01 and ways[end_z].has_point(Vector2(at.x, at.y)):
			return true
	return false


## The nearest triangle on a ray, and whether the ray meets its front.
func _first_hit(from: Vector3, direction: Vector3) -> Dictionary:
	var result: Dictionary = {}
	var nearest: float = INF
	for mesh_name: String in _solids:
		var hit: Dictionary = _solids[mesh_name].intersect_ray(from, direction)
		if hit.is_empty() or from.distance_to(hit["position"] as Vector3) >= nearest:
			continue
		nearest = from.distance_to(hit["position"] as Vector3)
		var first: int = int(hit["face_index"]) * 3
		var faces: PackedVector3Array = _faces[mesh_name]
		var front: bool = Plane(faces[first], faces[first + 1], faces[first + 2]).is_point_over(from) or _two_sided[mesh_name]
		result = {"mesh": mesh_name, "position": hit["position"], "front": front}
	return result


func _height_below(from: Vector3) -> float:
	var hit: Dictionary = _first_hit(from, Vector3.DOWN)
	return (hit["position"] as Vector3).y if not hit.is_empty() else -INF


## A corner of a triangle that reaches into a space, or Vector3.INF.
func _first_point_in(mesh_name: String, space: AABB) -> Vector3:
	var faces: PackedVector3Array = _faces[mesh_name]
	for index: int in range(0, faces.size(), 3):
		var bounds: AABB = AABB(faces[index], Vector3.ZERO).expand(faces[index + 1]).expand(faces[index + 2])
		if space.intersects(bounds):
			return faces[index]
	return Vector3.INF
