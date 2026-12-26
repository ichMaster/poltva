extends GutTest
## What is seen of the sluice hall: the model of tools/blender/zone_6.py over the solid blocks of
## the scene. It must cover them without holes, lie on them, and leave the way free. The machinery
## of the hall has models and tests of its own.

const ZONE: PackedScene = preload("res://level/zones/zone_6_sluice.tscn")
const NEIGHBOURS: Array[PackedScene] = [
	preload("res://level/zones/zone_5_passage.tscn"), preload("res://level/zones/zone_7_walkway.tscn"),
	preload("res://level/stoves.tscn"),
]
## Nodes of the scene that belong to the machinery.
const MACHINERY: Array[String] = ["Gates", "Controls", "Rail", "Dam", "BellPull", "Gangway"]
## Cloth and paper are single sheets that one may see from behind. They close no wall.
const SHEETS: Array[String] = ["sailcloth", "laundry", "coat", "paper"]
const GROUND: int = 1
const MAX_TRIANGLES: int = 150_000
const MAX_LAMPS: int = 8
## So far may decoration stand out where people walk, with the unevenness of old masonry.
const DECORATION_M: float = 0.065
## Higher above the ground than this nobody walks into anything.
const OVERHEAD_M: float = 2.2
## The edges of the steps stand so far above the smooth ramp on which people walk.
const STEP_M: float = 0.12
## Below its ceiling of solid blocks at 8 m nothing may hang lower than this over the whole hall.
const LOWEST_CEILING_Y: float = 7.59
const HIGHEST_CEILING_Y: float = 8.06
## The blind arches are the only places where one sees deeper than the solid wall.
const NICHE_M: float = 0.66
const NEAR_Z: float = -76.5
const LANDING_END_Z: float = -64.5

## Every three points are one triangle, in the space of the level. The sheets are left out.
static var _faces: PackedVector3Array = PackedVector3Array()
static var _seen: TriangleMesh

var _zone: Zone


func before_each() -> void:
	_zone = add_child_autofree(ZONE.instantiate())
	await wait_physics_frames(2)
	if _seen != null:
		return
	for instance: MeshInstance3D in _meshes():
		for surface: int in instance.mesh.get_surface_count():
			if instance.mesh.surface_get_material(surface).resource_name in SHEETS:
				continue
			var arrays: Array = instance.mesh.surface_get_arrays(surface)
			var points: PackedVector3Array = instance.global_transform * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			for index: int in arrays[Mesh.ARRAY_INDEX] as PackedInt32Array:
				_faces.append(points[index])
	_seen = TriangleMesh.new()
	_seen.create_from_faces(_faces)


func after_all() -> void:
	_faces.clear()
	_seen = null


func test_the_blocks_are_solid_and_heard_but_not_seen() -> void:
	var checked: int = 0
	for node: Node in _zone.find_children("*", "StaticBody3D", true, false):
		var block: Block = node as Block
		if block == null or _is_machinery(block):
			continue
		checked += 1
		assert_eq(block.kind, Block.Kind.HIDDEN, "%s is not seen" % block.name)
		assert_ne(block.heard_as, Block.Kind.HIDDEN, "%s says what it is made of" % block.name)
	assert_gt(checked, 40, "blocks of the building")
	for path: String in ["Loft", "BedFrame", "Table"]:
		assert_true(_zone.get_node("Props/Hideout/" + path).is_in_group(&"surface_wood"), "steps on wood: " + path)


func test_every_surface_has_a_material_of_the_library() -> void:
	var slots: Dictionary[String, bool] = {}
	var triangles: int = 0
	for instance: MeshInstance3D in _meshes():
		for surface: int in instance.mesh.get_surface_count():
			var slot: String = instance.mesh.surface_get_material(surface).resource_name
			var given: Material = instance.get_surface_override_material(surface)
			assert_not_null(given, "%s of %s" % [slot, instance.name])
			if given != null:
				assert_eq(given.resource_path, "res://materials/%s.tres" % slot, instance.name)
			slots[slot] = true
			var indices: PackedInt32Array = instance.mesh.surface_get_arrays(surface)[Mesh.ARRAY_INDEX]
			triangles += indices.size() / 3
	assert_between(triangles, 10_000, MAX_TRIANGLES, "triangles")
	assert_lt(slots.size(), 30, "different materials: %s" % [slots.keys()])


## The renderer lights a mesh with eight lamps at most and leaves out the others without a word.
func test_no_part_is_reached_by_more_lamps_than_are_drawn() -> void:
	var lamps: Array[Node] = _zone.find_children("*", "OmniLight3D", true, false)
	for scene: PackedScene in NEIGHBOURS:
		lamps.append_array((add_child_autofree(scene.instantiate()) as Node).find_children("*", "OmniLight3D", true, false))
	assert_gt(lamps.size(), 6, "lamps of the zone and its neighbours")
	for instance: MeshInstance3D in _meshes():
		var bounds: AABB = instance.global_transform * instance.get_aabb()
		var count: int = 0
		for node: Node in lamps:
			var lamp: OmniLight3D = node as OmniLight3D
			var at: Vector3 = lamp.global_position
			if at.distance_to(at.clamp(bounds.position, bounds.end)) < lamp.omni_range:
				count += 1
		assert_true(count <= MAX_LAMPS, "%s is reached by %d lamps" % [instance.name, count])


## A ray that leaves through a gap, or meets a surface from behind, would show as a hole.
func test_no_holes_seen_from_inside() -> void:
	var eyes: Array[Vector3] = [
		Vector3(0.0, 0.2, -80.0), Vector3(-6.0, 1.9, -87.5), Vector3(-6.5, 1.9, -98.0), Vector3(-8.0, 4.6, -93.5),
		Vector3(6.0, 4.6, -90.0), Vector3(6.5, 4.6, -99.0), Vector3(0.0, 1.5, -97.5), Vector3(-2.5, 0.1, -92.0),
		Vector3(4.1, 6.2, -75.0), Vector3(2.6, 7.2, -68.0), Vector3(4.2, 7.2, -71.5),
	]
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 6
	var holes: Array[String] = []
	for eye: Vector3 in eyes:
		for ray: int in 2500:
			_look(eye, Vector3(random.randfn(), random.randfn(), random.randfn()).normalized(), holes)
	# Straight at the blind arches and at the ceiling, close together: their pieces meet there.
	for z: float in _steps(-101.3, -76.7, 0.09):
		for y: float in _steps(3.1, 7.5, 0.11):
			_look(Vector3(-8.0, y, z), Vector3.LEFT, holes)
			_look(Vector3(8.0, y, z), Vector3.RIGHT, holes)
		for x: float in _steps(-9.25, 9.25, 0.31):
			_look(Vector3(x, 7.4, z), Vector3.UP, holes)
	assert_eq(holes.size(), 0, "\n".join(holes.slice(0, 8)))


## Where one can walk the seen floor lies on the solid one, so that nobody floats or sinks in.
func test_floors_lie_on_the_solid_ones() -> void:
	var wrong: Array[String] = []
	var checked: int = 0
	for spot: Vector4 in [
		Vector4(-9.8, -3.1, 2.2, 0.3), Vector4(3.1, 9.8, 5.0, 3.0), Vector4(-2.9, 2.9, 1.0, -1.45), Vector4(1.9, 4.7, 7.4, 5.6),
	]:
		var is_landing: bool = spot.w > 5.0
		for x: float in _steps(spot.x, spot.y, 0.17):
			for z: float in _steps(-72.0 if is_landing else -101.23, -64.7 if is_landing else -76.7, 0.17):
				var from: Vector3 = Vector3(x, spot.z, z)
				var solid: Dictionary = _solid_hit(from, from + Vector3.DOWN * 6.0)
				# Furniture, walls and the machinery stand on the floors.
				if solid.is_empty() or absf((solid["position"] as Vector3).y - spot.w) > 0.01:
					continue
				checked += 1
				var seen: Dictionary = _seen.intersect_ray(from, Vector3.DOWN)
				var away: float = INF if seen.is_empty() else (seen["position"] as Vector3).y - spot.w
				if (away < -0.035 or away > DECORATION_M) and not _is_at_furniture(from + Vector3.DOWN * (from.y - spot.w - away)):
					wrong.append("%s: %.3f" % [from, away])
	assert_gt(checked, 10_000, "places on the floors")
	assert_eq(wrong.size(), 0, "\n".join(wrong.slice(0, 8)))


func test_steps_lie_on_the_ramp() -> void:
	for z: float in _steps(-76.8, -72.3, 0.05):
		for x: float in [3.4, 4.1, 4.8]:
			var from: Vector3 = Vector3(x, 5.5 if z < -75.9 else 7.4, z)
			var solid: Dictionary = _solid_hit(from, from + Vector3.DOWN * 5.0)
			var seen: Dictionary = _seen.intersect_ray(from, Vector3.DOWN)
			assert_almost_eq((seen["position"] as Vector3).y, (solid["position"] as Vector3).y, STEP_M, "step at %s" % from)


## Seen from the floor the walls stand where the solid ones do. Only the blind arches are deeper.
func test_walls_stand_where_the_solid_ones_do() -> void:
	var wrong: Array[String] = []
	for z: float in _steps(-101.0, -77.0, 0.23):
		for y: float in _steps(0.6, 2.4, 0.3):
			_check_wall(Vector3(-4.0, y, z), Vector3.LEFT, 0.0, wrong)
		for y: float in _steps(3.3, 5.0, 0.3):
			_check_wall(Vector3(9.0, y, z), Vector3.RIGHT, NICHE_M if y > 3.9 else 0.0, wrong)
		for y: float in _steps(-1.3, 0.0, 0.3):
			_check_wall(Vector3(-1.5, y, z), Vector3.LEFT, 0.5, wrong)
			_check_wall(Vector3(1.5, y, z), Vector3.RIGHT, 0.5, wrong)
	assert_eq(wrong.size(), 0, "\n".join(wrong.slice(0, 8)))


## Decoration stands out by a few centimetres at most, or hangs over people's heads, or lies on
## furniture. Everything is measured at the points of the model.
func test_nothing_stands_in_the_way() -> void:
	var done: Dictionary[Vector3i, bool] = {}
	var wrong: Array[String] = []
	var free: int = 0
	for instance: MeshInstance3D in _meshes():
		for surface: int in instance.mesh.get_surface_count():
			var points: PackedVector3Array = instance.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			for point: Vector3 in points:
				var at: Vector3 = instance.global_transform * point
				var cell: Vector3i = Vector3i((at / 0.04).round())
				if done.has(cell):
					continue
				done[cell] = true
				if at.z > LANDING_END_Z or at.y > LOWEST_CEILING_Y or not _solids_around(at).is_empty():
					continue
				free += 1
				var ground: Dictionary = _solid_hit(at, at + Vector3.DOWN * 12.0)
				# Outside of the solid blocks there is no ground, and nobody.
				if ground.is_empty() or at.y - (ground["position"] as Vector3).y > OVERHEAD_M:
					continue
				var below: Node = ground["collider"]
				var is_step: bool = below.name == "StairRamp" and at.y - (ground["position"] as Vector3).y < STEP_M
				if is_step or _is_furniture(below) or _is_at_furniture(at):
					continue
				wrong.append("%s %s at %s" % [instance.name, instance.mesh.surface_get_material(surface).resource_name, at])
	assert_gt(free, 1000, "points away from the blocks")
	assert_eq(wrong.size(), 0, "\n".join(wrong.slice(0, 12)))


func test_the_ceiling_stays_above_everything() -> void:
	var wrong: Array[String] = []
	for x: float in _steps(-9.95, 9.95, 0.17):
		for z: float in _steps(-101.3, -76.6, 0.13):
			var from: Vector3 = Vector3(x, 7.55, z)
			var hit: Dictionary = _seen.intersect_ray(from, Vector3.UP)
			if hit.is_empty():
				wrong.append("%s: nothing" % from)
				continue
			var y: float = (hit["position"] as Vector3).y
			if y < LOWEST_CEILING_Y or y > HIGHEST_CEILING_Y:
				wrong.append("%s: %.2f" % [from, y])
	assert_eq(wrong.size(), 0, "\n".join(wrong.slice(0, 8)))


## A surge reaches 2.5 m. What would not outlast it, his books and the map, lies higher.
func test_the_papers_of_the_keeper_stay_dry() -> void:
	var flood: float = WaterSystem.level_of(WaterSystem.State.SURGE)
	var dry: int = 0
	for instance: MeshInstance3D in _meshes():
		for surface: int in instance.mesh.get_surface_count():
			if instance.mesh.surface_get_material(surface).resource_name != "paper":
				continue
			for point: Vector3 in instance.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX] as PackedVector3Array:
				if point.y > flood + 0.3:
					dry += 1
	assert_gt(dry, 100, "books and the map above the flood")


# --- Measuring ---

## The model without the machinery.
func _meshes() -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	for node: Node in _zone.get_node("Model/Building").find_children("*", "MeshInstance3D", true, false):
		result.append(node as MeshInstance3D)
	return result


func _is_machinery(node: Node) -> bool:
	var path: String = str(_zone.get_path_to(node))
	return MACHINERY.any(func(word: String) -> bool: return path.begins_with("Props/" + word))


## Things lie on the furniture of the hideout, and nobody walks over it or over the gates.
func _is_furniture(node: Node) -> bool:
	return node.get_parent().name == "Hideout" or _is_machinery(node)


## Bedding and pots are higher than their solid block and may hang over its edge a little.
func _is_at_furniture(at: Vector3) -> bool:
	return _solids_around(at + Vector3.DOWN * STEP_M).any(_is_furniture)


## The solid bodies that decoration at this place may belong to.
func _solids_around(at: Vector3) -> Array[Node]:
	var ball: SphereShape3D = SphereShape3D.new()
	ball.radius = DECORATION_M
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.collision_mask = GROUND
	query.transform.origin = at
	var result: Array[Node] = []
	for hit: Dictionary in _zone.get_world_3d().direct_space_state.intersect_shape(query, 4):
		result.append(hit["collider"] as Node)
	return result


func _solid_hit(from: Vector3, to: Vector3) -> Dictionary:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, GROUND)
	return _zone.get_world_3d().direct_space_state.intersect_ray(query)


func _steps(from: float, to: float, step: float) -> Array[float]:
	var result: Array[float] = []
	for index: int in floori((to - from) / step) + 1:
		result.append(from + index * step)
	return result


## Adds a line if the seen wall is more than 5 cm away from the solid one, or up to `deeper`.
func _check_wall(from: Vector3, direction: Vector3, deeper: float, wrong: Array[String]) -> void:
	var solid: Dictionary = _solid_hit(from, from + direction * 9.0)
	if solid.is_empty() or absf((solid["normal"] as Vector3).dot(direction)) < 0.99:
		return
	var seen: Dictionary = _seen.intersect_ray(from, direction)
	if not seen.is_empty():
		var before: Vector3 = (seen["position"] as Vector3) - direction * 0.02
		var below: Dictionary = _solid_hit(before, before + Vector3.DOWN * 9.0)
		if _is_furniture(solid["collider"] as Node) or (not below.is_empty() and _is_furniture(below["collider"] as Node)):
			return
	var way: float = from.distance_to(solid["position"] as Vector3)
	var away: float = INF if seen.is_empty() else from.distance_to(seen["position"] as Vector3) - way
	if away < -DECORATION_M - 0.02 or away > 0.035 + deeper:
		wrong.append("%s %s: %.3f" % [from, direction, away])


## Adds a line if a ray meets nothing, or a surface from behind, before it leaves toward zone 5
## or zone 7.
func _look(eye: Vector3, direction: Vector3, holes: Array[String]) -> void:
	var hit: Dictionary = _seen.intersect_ray(eye, direction)
	if not hit.is_empty():
		var first: int = int(hit["face_index"]) * 3
		if Plane(_faces[first], _faces[first + 1], _faces[first + 2]).is_point_over(eye):
			return
	var reach: float = INF if hit.is_empty() else eye.distance_to(hit["position"] as Vector3)
	if direction.z > 0.0:
		var passage: Vector3 = eye + direction * (NEAR_Z + 0.1 - eye.z) / direction.z
		if eye.z < NEAR_Z and passage.distance_to(eye) < reach and absf(passage.x) < 1.6 and passage.y < 1.7:
			return
		var landing: Vector3 = eye + direction * (LANDING_END_Z - 0.05 - eye.z) / direction.z
		if landing.distance_to(eye) < reach and landing.x > 1.6 and landing.x < 3.8 and landing.y > 5.5:
			return
	holes.append("%s towards %s: %s" % [eye, direction, "nothing" if hit.is_empty() else "back at %s" % hit["position"]])
