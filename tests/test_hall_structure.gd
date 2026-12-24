extends GutTest
## The brick shell of the main hall: its size, a surface without holes, and the space it
## leaves free for the tiers, the quays, the painted marks and the water.

const MODEL: PackedScene = preload("res://models/hall_structure.glb")
const MATERIALS: Array[String] = [
	"brick", "stone", "silt", "wood", "wood_dark", "iron", "chain", "sailcloth", "raincoat",
	"laundry", "rope", "paint", "cress", "lamp_glass", "lamp_metal", "coat", "skin", "darkness",
]
const MAX_TRIANGLES: int = 150_000

## Every three points are one triangle, in the space of the hall.
static var _faces: Dictionary[String, PackedVector3Array] = {}
static var _solids: Dictionary[String, TriangleMesh] = {}

var _model: Node3D
var _hall: Dictionary = HallLayout.section("hall")


func before_each() -> void:
	_model = MODEL.instantiate()
	add_child_autofree(_model)
	if not _faces.is_empty():
		return
	for instance: MeshInstance3D in _meshes():
		var faces: PackedVector3Array = instance.global_transform * instance.mesh.get_faces()
		_faces[instance.name] = faces
		_solids[instance.name] = TriangleMesh.new()
		_solids[instance.name].create_from_faces(faces)


func after_all() -> void:
	_faces.clear()
	_solids.clear()


func test_shell_has_the_size_of_the_hall() -> void:
	var bounds: AABB = HallParts.bounds(_model)["HallShell"]
	assert_almost_eq(bounds.size.x, float(_hall["width"]), 0.5, "width")
	assert_almost_eq(bounds.size.z, float(_hall["length"]), 1.0, "length")
	assert_almost_eq(bounds.end.y, float(_hall["vault_apex_y"]), 0.2, "top of the vault")
	assert_almost_eq(bounds.get_center().x, 0.0, 0.1, "centred across")
	assert_almost_eq(bounds.get_center().z, 0.0, 0.1, "centred along")


func test_shell_faces_the_interior() -> void:
	var points: PackedVector3Array = PackedVector3Array()
	var normals: PackedVector3Array = PackedVector3Array()
	for part: MeshInstance3D in _model.find_children("HallShell*", "MeshInstance3D", true, false):
		var arrays: Array = part.mesh.surface_get_arrays(0)
		points.append_array(arrays[Mesh.ARRAY_VERTEX])
		normals.append_array(arrays[Mesh.ARRAY_NORMAL])
	assert_gt(points.size(), 10_000, "points of the shell")
	var middle: Vector3 = Vector3(0.0, 6.0, 0.0)
	var wrong_normals: int = 0
	for index: int in points.size():
		if normals[index].dot(middle - points[index]) <= 0.0:
			wrong_normals += 1
	assert_eq(wrong_normals, 0, "normals that look out of the hall")
	var faces: PackedVector3Array = HallParts.faces(_model)["HallShell"]
	var wrong_faces: int = 0
	for index: int in range(0, faces.size(), 3):
		var plane: Plane = Plane(faces[index], faces[index + 1], faces[index + 2])
		if not plane.is_point_over(middle):
			wrong_faces += 1
	assert_eq(wrong_faces, 0, "triangles with their front outside")


## A ray that leaves through a gap, or meets a surface from behind, would show as a hole.
func test_no_holes_seen_from_inside() -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 1
	var eyes: Array[Vector3] = [Vector3(0.0, 0.0, 0.0), Vector3(0.0, 12.0, 5.0), Vector3(0.0, 2.0, -14.0)]
	for viewpoint: Dictionary in HallLayout.viewpoints():
		var position: Array = viewpoint["position"]
		eyes.append(HallLayout.vector(position))
	var holes: Array[String] = []
	for eye: Vector3 in eyes:
		for ray: int in 1000:
			var direction: Vector3 = Vector3(random.randfn(), random.randfn(), random.randfn()).normalized()
			var hit: Dictionary = _first_hit(eye, direction)
			if hit.is_empty():
				holes.append("%s towards %s: nothing" % [eye, direction])
			elif not (hit["plane"] as Plane).is_point_over(eye):
				holes.append("%s towards %s: back of %s at %s" % [eye, direction, hit["mesh"], hit["position"]])
	assert_eq(holes.size(), 0, "\n".join(holes.slice(0, 5)))


func test_bed_is_bare_in_a_drought_and_covered_at_the_working_level() -> void:
	var drought: float = WaterSystem.level_of(WaterSystem.State.DROUGHT)
	var working: float = WaterSystem.level_of(WaterSystem.State.WORKING)
	var bare: int = 0
	var wet: int = 0
	var highest: float = -INF
	var lowest: float = INF
	for z: int in range(-22, 23):
		for step: int in 12:
			var from: Vector3 = Vector3(-2.75 + 0.5 * step, 0.0, z)
			var height: float = _height_below(from, "CanalBed")
			highest = maxf(highest, height)
			lowest = minf(lowest, height)
			if height > drought:
				bare += 1
			else:
				wet += 1
	assert_gt(bare, wet * 2, "most of the bed can be walked on in a drought")
	assert_gt(wet, 0, "a little water stays in the channel")
	assert_lt(highest, working - 1.0, "the working level covers the bed")
	assert_gt(lowest, drought - 0.5, "the channel is shallow")


func test_quays_are_level_and_free() -> void:
	var quay_y: float = _hall["quay_y"]
	for side: int in [-1, 1]:
		for z: int in range(-22, 23, 2):
			for x: float in [3.3, 4.5, 6.0, 7.5, 8.3]:
				var height: float = _height_below(Vector3(side * x, 2.2, z), "")
				assert_almost_eq(height, quay_y, 0.03, "quay at x %.1f, z %d" % [side * x, z])
		var corner: Vector3 = Vector3(3.1 if side > 0 else -8.4, quay_y + 0.05, -22.2)
		var space: AABB = AABB(corner, Vector3(5.3, 2.2 - corner.y, 44.4))
		for mesh_name: String in _faces:
			assert_eq(_triangles_in(mesh_name, space), 0, mesh_name + " stays off the quay")


func test_space_of_the_tiers_is_free() -> void:
	var tiers: Dictionary = HallLayout.section("tiers")
	var outer: float = tiers["outer_x"]
	var end: float = tiers["end_z"]
	var space: AABB = AABB(Vector3(-outer, 2.2, -end), Vector3(2.0 * outer, 8.8, 2.0 * end))
	for mesh_name: String in _faces:
		assert_eq(_triangles_in(mesh_name, space), 0, mesh_name + " stays out of the tiers")


func test_wall_of_marks_is_flat_and_clear() -> void:
	var marks: Dictionary = HallLayout.section("marks_wall")
	var wall_x: float = marks["x"]
	var middle_z: float = marks["z"]
	var width: float = marks["width"]
	for row: int in 10:
		for column: int in 17:
			var y: float = 0.35 + 2.65 * row / 9.0
			var z: float = middle_z + width * (column / 16.0 - 0.5)
			var hit: Dictionary = _first_hit(Vector3(7.0, y, z), Vector3.RIGHT)
			var at: Vector3 = hit.get("position", Vector3.ZERO)
			assert_eq(hit.get("mesh", ""), "HallShell", "bare wall at y %.2f, z %.2f" % [y, z])
			assert_almost_eq(at.x, wall_x, 0.01, "flat wall at y %.2f, z %.2f" % [y, z])


func test_canal_enters_and_leaves_through_tunnels() -> void:
	var length: float = _hall["length"]
	var depth: float = _hall["tunnel_depth"]
	for direction: Vector3 in [Vector3.FORWARD, Vector3.BACK]:
		var hit: Dictionary = _first_hit(Vector3(0.0, 1.0, 0.0), direction)
		var at: Vector3 = hit.get("position", Vector3.ZERO)
		assert_almost_eq(absf(at.z), length / 2.0 + depth, 0.2, "end of the tunnel")
		assert_eq(_material_of(hit), "darkness", "the tunnel ends in darkness")


func test_budget_and_materials() -> void:
	var triangles: int = 0
	for mesh_name: String in _faces:
		triangles += _faces[mesh_name].size() / 3
	assert_lt(triangles, MAX_TRIANGLES)
	for instance: MeshInstance3D in _meshes():
		for surface: int in instance.mesh.get_surface_count():
			var material: Material = instance.mesh.surface_get_material(surface)
			assert_not_null(material, "%s, surface %d" % [instance.name, surface])
			assert_has(MATERIALS, material.resource_name, instance.name)


func _meshes() -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	for node: Node in _model.find_children("*", "MeshInstance3D", true, false):
		result.append(node as MeshInstance3D)
	return result


## The nearest triangle on a ray: its mesh, the part of that mesh, first point, plane and the position of the hit.
func _first_hit(from: Vector3, direction: Vector3, only: String = "") -> Dictionary:
	var result: Dictionary = {}
	var nearest: float = INF
	for mesh_name: String in _solids:
		if not mesh_name.begins_with(only):
			continue
		var hit: Dictionary = _solids[mesh_name].intersect_ray(from, direction)
		if hit.is_empty():
			continue
		var at: Vector3 = hit["position"]
		if from.distance_to(at) >= nearest:
			continue
		nearest = from.distance_to(at)
		var first: int = int(hit["face_index"]) * 3
		var faces: PackedVector3Array = _faces[mesh_name]
		result = {
			"mesh": HallParts.whole_name(mesh_name), "part": mesh_name, "position": at, "first": first,
			"plane": Plane(faces[first], faces[first + 1], faces[first + 2]),
		}
	return result


func _height_below(from: Vector3, only: String) -> float:
	var hit: Dictionary = _first_hit(from, Vector3.DOWN, only)
	return (hit["position"] as Vector3).y if not hit.is_empty() else -INF


## The name of the material that a ray hit. Mesh.get_faces() lists the surfaces in order.
func _material_of(hit: Dictionary) -> String:
	if hit.is_empty():
		return ""
	var mesh_name: String = hit["part"]
	var first: int = hit["first"]
	var mesh: Mesh = (_model.find_child(mesh_name, true, false) as MeshInstance3D).mesh
	var passed: int = 0
	for surface: int in mesh.get_surface_count():
		var indices: PackedInt32Array = mesh.surface_get_arrays(surface)[Mesh.ARRAY_INDEX]
		passed += indices.size()
		if first < passed:
			return mesh.surface_get_material(surface).resource_name
	return ""


func _triangles_in(mesh_name: String, space: AABB) -> int:
	var count: int = 0
	var faces: PackedVector3Array = _faces[mesh_name]
	for index: int in range(0, faces.size(), 3):
		var bounds: AABB = AABB(faces[index], Vector3.ZERO).expand(faces[index + 1]).expand(faces[index + 2])
		if space.intersects(bounds):
			count += 1
	return count
