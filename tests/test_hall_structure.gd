extends GutTest
## The brick shell of the main hall: its size, a surface without holes, the ways to the other
## zones, and the space it leaves free for the tiers, the quays, the painted marks and the water.

const MODEL: PackedScene = preload("res://models/hall_structure.glb")
const MATERIALS: Array[String] = [
	"brick", "stone", "silt", "wood", "wood_dark", "iron", "chain", "sailcloth", "raincoat",
	"laundry", "rope", "paint", "cress", "lamp_glass", "lamp_metal", "coat", "skin", "darkness",
]
const MAX_TRIANGLES: int = 150_000
## The doorways go at least this far out from the middle of the hall, through the whole wall.
const WALL_BACK_Z: float = 23.2
## So much may the stones around a mouth or doorway reach out of the brickwork behind them.
const STONE_EDGE_M: float = 0.03

## Every three points are one triangle, in the space of the hall.
static var _faces: Dictionary[String, PackedVector3Array] = {}
static var _solids: Dictionary[String, TriangleMesh] = {}

var _model: Node3D
var _hall: Dictionary = HallLayout.section("hall")
var _doorways: Dictionary = HallLayout.section("openings")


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


## A ray that leaves through a gap, or meets a surface from behind, would show as a hole. The
## only ways out are the two tunnels and the three doorways.
func test_no_holes_seen_from_inside() -> void:
	var eyes: Array[Vector3] = [Vector3(0.0, 0.0, 0.0), Vector3(0.0, 12.0, 5.0), Vector3(0.0, 2.0, -14.0)]
	for viewpoint: Dictionary in HallLayout.viewpoints():
		var position: Array = viewpoint["position"]
		eyes.append(HallLayout.vector(position))
	_check_all_around(eyes)


func test_no_holes_seen_from_the_tunnels_and_doorways() -> void:
	var eyes: Array[Vector3] = []
	for end: int in [-1, 1]:
		eyes.append(Vector3(0.5, 1.5, end * 25.8))
		eyes.append(Vector3(-1.8, -0.4, end * 23.6))
	for doorway: Dictionary in _doorways.values():
		eyes.append(Vector3(float(doorway["x"]) + 0.2, float(doorway["y"]) + 1.5, int(doorway["end"]) * 23.1))
	_check_all_around(eyes)


## The stones around a tunnel mouth stand out from the tunnel wall by a few centimetres. Whoever
## comes out of the tunnel sees that edge from behind, and must not see light in the joints.
func test_stones_around_the_mouths_are_closed_behind() -> void:
	var end_z: float = float(_hall["length"]) / 2.0
	var holes: Array[String] = []
	var bright_joints: Array[String] = []
	for end: int in [-1, 1]:
		# The rays start at the outer end, where the wall is even, so all of them start inside.
		for inset: float in [0.008, 0.02, 0.04, 0.07]:
			for place: Vector2 in _tunnel_outline(inset):
				_look(Vector3(place.x, place.y, end * (_tunnel_end_z() - 0.001)), Vector3(0.0, 0.0, -end), holes)
		var eye: Vector3 = Vector3(0.0, 0.8, end * (end_z + 2.0))
		for place: Vector2 in _tunnel_outline(0.001):
			var aim: Vector3 = Vector3(place.x, place.y, end * (end_z - 0.02))
			var hit: Dictionary = _first_hit(eye, (aim - eye).normalized())
			if hit.is_empty() or eye.distance_to(hit["position"] as Vector3) > eye.distance_to(aim) + 0.15:
				bright_joints.append(str(aim))
	assert_eq(holes.size(), 0, "\n".join(holes.slice(0, 5)))
	assert_eq(bright_joints.size(), 0, "joints at " + ", ".join(bright_joints.slice(0, 5)))


## The openings of the next zones are up to 5 cm wider than the doorways. From there one sees
## the ends of the brick sides, the lintel and the sill.
func test_doorways_are_closed_around_their_outer_ends() -> void:
	var outer_z: float = 23.25
	for key: String in _doorways:
		var doorway: Dictionary = _doorways[key]
		var end: int = doorway["end"]
		var half: Vector2 = Vector2(float(doorway["width"]), float(doorway["height"])) / 2.0
		var middle: Vector2 = Vector2(float(doorway["x"]), float(doorway["y"]) + half.y)
		for away: float in [0.025, 0.05, 0.1]:
			for step: int in 41:
				var across: float = lerpf(-1.0, 1.0, step / 40.0)
				for side: int in [-1, 1]:
					for offset: Vector2 in [Vector2(side * (half.x + away), across * half.y), Vector2(across * half.x, side * (half.y + away))]:
						var from: Vector3 = Vector3(middle.x + offset.x, middle.y + offset.y, end * 24.0)
						var hit: Dictionary = _first_hit(from, Vector3(0.0, 0.0, -end))
						var at: Vector3 = hit.get("position", Vector3.INF)
						assert_almost_eq(absf(at.z), outer_z, 0.001, "end of %s at %s" % [key, from])
						assert_true((hit["plane"] as Plane).is_point_over(from), "front of %s at %s" % [key, from])


func test_doorways_are_free_through_the_whole_wall() -> void:
	for key: String in _doorways:
		var doorway: Dictionary = _doorways[key]
		var end: int = doorway["end"]
		var width: float = doorway["width"]
		var height: float = doorway["height"]
		for column: int in 13:
			for row: int in 22:
				var x: float = float(doorway["x"]) + (width - 0.002) * (column / 12.0 - 0.5)
				var y: float = float(doorway["y"]) + 0.001 + (height - 0.002) * row / 21.0
				var hit: Dictionary = _first_hit(Vector3(x, y, end * 20.5), Vector3(0.0, 0.0, end))
				var at: Vector3 = hit.get("position", Vector3(x, y, end * INF))
				assert_gt(absf(at.z), WALL_BACK_Z, "%s is free at x %.2f, y %.2f" % [key, x, y])


func test_doorways_have_a_sill_at_their_height() -> void:
	var end_z: float = float(_hall["length"]) / 2.0
	for key: String in _doorways:
		var doorway: Dictionary = _doorways[key]
		for column: int in 7:
			for row: int in 8:
				var x: float = float(doorway["x"]) + (float(doorway["width"]) - 0.01) * (column / 6.0 - 0.5)
				var z: float = int(doorway["end"]) * lerpf(end_z, WALL_BACK_Z, row / 7.0)
				var sill: float = _height_below(Vector3(x, float(doorway["y"]) + 1.0, z), "")
				assert_almost_eq(sill, float(doorway["y"]), 0.01, "sill of %s at x %.2f, z %.2f" % [key, x, z])


func test_wall_around_the_doorways_is_closed() -> void:
	var end_z: float = float(_hall["length"]) / 2.0
	for key: String in _doorways:
		var doorway: Dictionary = _doorways[key]
		var end: int = doorway["end"]
		var half: Vector2 = Vector2(float(doorway["width"]), float(doorway["height"])) / 2.0
		var middle: Vector2 = Vector2(float(doorway["x"]), float(doorway["y"]) + half.y)
		for away: float in [STONE_EDGE_M, 0.15, 0.3, 0.45, 0.6]:
			for step: int in 21:
				var across: float = lerpf(-1.0, 1.0, step / 20.0)
				for side: int in [-1, 1]:
					for offset: Vector2 in [
						Vector2(side * (half.x + away), across * (half.y + away)),
						Vector2(across * (half.x + away), side * (half.y + away)),
					]:
						var from: Vector3 = Vector3(middle.x + offset.x, middle.y + offset.y, end * 20.5)
						var hit: Dictionary = _first_hit(from, Vector3(0.0, 0.0, end))
						var at: Vector3 = hit.get("position", Vector3.INF)
						assert_almost_eq(absf(at.z), end_z, 0.3, "wall beside %s at %s" % [key, from])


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


func test_canal_enters_and_leaves_through_open_tunnels() -> void:
	var tunnel_end_z: float = _tunnel_end_z()
	for end: int in [-1, 1]:
		var free: int = 0
		for column: int in 21:
			for row: int in 19:
				# Clear of the stones at the mouth, and of the bed.
				var place: Vector2 = Vector2(lerpf(-2.5, 2.5, column / 20.0), lerpf(-1.2, 2.8, row / 18.0))
				if not _in_tunnel(place, -0.1):
					continue
				free += 1
				var hit: Dictionary = _first_hit(Vector3(place.x, place.y, end * 21.0), Vector3(0.0, 0.0, end))
				assert_true(hit.is_empty(), "the tunnel is open at %s, end %d" % [place, end])
		assert_gt(free, 200, "rays through the tunnel")
		var tunnel: String = "TunnelPlusZ" if end > 0 else "TunnelMinusZ"
		var bounds: AABB = HallParts.bounds(_model)[tunnel]
		assert_almost_eq(bounds.end.z if end > 0 else -bounds.position.z, tunnel_end_z, 0.001, "end of the tunnel")
	for instance: MeshInstance3D in _model.find_children("Tunnel*", "MeshInstance3D", true, false):
		for surface: int in instance.mesh.get_surface_count():
			assert_ne(instance.mesh.surface_get_material(surface).resource_name, "darkness", "nothing closes the tunnel")


func test_bed_of_the_tunnels_meets_the_floor_of_the_next_zones() -> void:
	var bed_y: float = _hall["canal_bed_y"]
	for end: int in [-1, 1]:
		for step: int in 21:
			var x: float = lerpf(-2.55, 2.55, step / 20.0)
			var last: float = _height_below(Vector3(x, 0.0, end * (_tunnel_end_z() - 0.001)), "Tunnel")
			assert_almost_eq(last, bed_y, 0.005, "bed at the end of the tunnel, x %.2f, end %d" % [x, end])
			for z: float in [22.6, 23.5, 24.5, 25.5]:
				var height: float = _height_below(Vector3(x, 0.0, end * z), "Tunnel")
				assert_between(height, bed_y - 0.45, bed_y + 0.2, "bed at x %.2f, z %.1f" % [x, end * z])


## With a light in the hand one sees the tunnel up to its end: only a little darker than its mouth.
func test_tunnels_are_only_a_little_darker_than_the_hall() -> void:
	for instance: MeshInstance3D in _model.find_children("Tunnel*", "MeshInstance3D", true, false):
		for surface: int in instance.mesh.get_surface_count():
			var arrays: Array = instance.mesh.surface_get_arrays(surface)
			var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
			var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
			var mouth: Vector2 = Vector2.ZERO
			var last: Vector2 = Vector2.ZERO
			for index: int in points.size():
				var away: float = absf((instance.global_transform * points[index]).z)
				var shade: Vector2 = Vector2(colors[index].get_luminance(), 1.0)
				if away < 22.6:
					mouth += shade
				elif away > 26.4:
					last += shade
			var share: float = (last.x / last.y) / (mouth.x / mouth.y)
			assert_between(share, 0.5, 0.9, "%s, surface %d" % [instance.name, surface])


## The next zones are built of boxes. The brickwork around the round mouth closes the corners.
func test_outer_ends_of_the_tunnels_have_a_face() -> void:
	for end: int in [-1, 1]:
		for column: int in 25:
			for row: int in 23:
				var place: Vector2 = Vector2(lerpf(-3.05, 3.05, column / 24.0), lerpf(-1.4, 4.05, row / 22.0))
				if _in_tunnel(place, 0.05):
					continue
				var from: Vector3 = Vector3(place.x, place.y, end * 28.0)
				var hit: Dictionary = _first_hit(from, Vector3(0.0, 0.0, -end))
				var at: Vector3 = hit.get("position", Vector3.INF)
				assert_almost_eq(absf(at.z), _tunnel_end_z(), 0.001, "face at %s, end %d" % [place, end])
				assert_true((hit["plane"] as Plane).is_point_over(from), "front at %s, end %d" % [place, end])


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


func _tunnel_end_z() -> float:
	return float(_hall["length"]) / 2.0 + float(_hall["tunnel_depth"])


## Whether a place (x, y) lies in the cross-section of the tunnels, made wider by `margin`.
func _in_tunnel(place: Vector2, margin: float) -> bool:
	var radius: float = float(_hall["tunnel_radius"]) + margin
	var above: float = maxf(place.y - float(_hall["quay_y"]), 0.0)
	return Vector2(place.x, above).length() < radius and place.y > float(_hall["canal_bed_y"]) - margin


## Places (x, y) close together along the walls and the arch of the tunnels, `inset` metres
## inside of them.
func _tunnel_outline(inset: float) -> Array[Vector2]:
	var result: Array[Vector2] = []
	var radius: float = float(_hall["tunnel_radius"]) - inset
	var quay_y: float = _hall["quay_y"]
	for step: int in 700:
		result.append(Vector2(0.0, quay_y) + Vector2.from_angle(PI * step / 699.0) * radius)
	for step: int in 150:
		for side: int in [-1, 1]:
			result.append(Vector2(side * radius, lerpf(-1.3, quay_y, step / 149.0)))
	return result


## Looks from every place in 1000 directions.
func _check_all_around(eyes: Array[Vector3]) -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 1
	var holes: Array[String] = []
	for eye: Vector3 in eyes:
		for ray: int in 1000:
			_look(eye, Vector3(random.randfn(), random.randfn(), random.randfn()), holes)
	assert_eq(holes.size(), 0, "\n".join(holes.slice(0, 5)))


## Adds a line to `holes` if a ray meets nothing or the back of a surface before it has left
## the hall through a tunnel or a doorway.
func _look(eye: Vector3, towards: Vector3, holes: Array[String]) -> void:
	var direction: Vector3 = towards.normalized()
	var hit: Dictionary = _first_hit(eye, direction)
	if not hit.is_empty() and (hit["plane"] as Plane).is_point_over(eye):
		return
	var reach: float = eye.distance_to(hit["position"] as Vector3) if not hit.is_empty() else INF
	if _leaves_through_an_opening(eye, direction, reach):
		return
	if hit.is_empty():
		holes.append("%s towards %s: nothing" % [eye, direction])
	else:
		holes.append("%s towards %s: back of %s at %s" % [eye, direction, hit["mesh"], hit["position"]])


## Whether a ray crosses the outer end of a tunnel or a doorway within its first `reach` metres.
func _leaves_through_an_opening(eye: Vector3, direction: Vector3, reach: float) -> bool:
	var end: float = signf(direction.z)
	var way: float = (end * _tunnel_end_z() - eye.z) / direction.z
	var at: Vector3 = eye + direction * way
	if way < reach and _in_tunnel(Vector2(at.x, at.y), 0.001):
		return true
	way = (end * WALL_BACK_Z - eye.z) / direction.z
	at = eye + direction * way
	for doorway: Dictionary in _doorways.values():
		var half: Vector2 = Vector2(float(doorway["width"]), float(doorway["height"])) / 2.0
		var off: Vector2 = Vector2(at.x - float(doorway["x"]), at.y - float(doorway["y"]) - half.y).abs() - half
		if way > 0.0 and way < reach and end == signf(float(doorway["end"])) and maxf(off.x, off.y) < STONE_EDGE_M:
			return true
	return false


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
