extends GutTest
## The props of the hall: what has to stay free, what stands on what, and the wall of marks.

const MODEL: PackedScene = preload("res://models/hall_props.glb")
const STRUCTURE: PackedScene = preload("res://models/hall_structure.glb")
const TIERS: PackedScene = preload("res://models/hall_tiers.glb")
const HALL: PackedScene = preload("res://level/hall.tscn")
const BALANCE: Balance = preload("res://data/balance.tres")
const TRIANGLE_LIMIT: int = 250_000
const HEADROOM: float = 2.1
const MATERIALS: Array[String] = [
	"brick", "stone", "silt", "wood", "wood_dark", "iron", "chain", "sailcloth", "raincoat", "laundry",
	"rope", "paint", "cress", "lamp_glass", "lamp_metal", "coat", "skin", "darkness",
]

var _root: Node3D
## Triangle corners of every object, in hall coordinates.
var _faces: Dictionary[String, PackedVector3Array] = {}
var _bounds: Dictionary[String, AABB] = {}


func before_all() -> void:
	_root = MODEL.instantiate()
	add_child(_root)
	_faces = HallParts.faces(_root)
	_bounds = HallParts.bounds(_root)


func after_all() -> void:
	_root.free()


func test_triangles_stay_within_the_limit() -> void:
	var count: int = 0
	for key: String in _faces:
		count += _faces[key].size() / 3
	gut.p("%d triangles, %d objects" % [count, _faces.size()])
	assert_gt(count, 0)
	assert_lte(count, TRIANGLE_LIMIT)


func test_only_agreed_materials_are_used() -> void:
	for instance: MeshInstance3D in _instances():
		for surface: int in instance.mesh.get_surface_count():
			var material: Material = instance.mesh.surface_get_material(surface)
			assert_not_null(material, "%s has a material on surface %d" % [instance.name, surface])
			assert_has(MATERIALS, material.resource_name, instance.name)


func test_every_surface_has_vertex_colours() -> void:
	for instance: MeshInstance3D in _instances():
		var mesh: ArrayMesh = instance.mesh
		for surface: int in mesh.get_surface_count():
			assert_true(mesh.surface_get_format(surface) & Mesh.ARRAY_FORMAT_COLOR != 0, "%s, surface %d" % [instance.name, surface])


func test_curtains_hang_on_every_tier_on_both_sides_along_the_whole_hall() -> void:
	var decks: Array = HallLayout.section("tiers")["deck_y"]
	for deck: float in decks:
		for side: float in [-1.0, 1.0]:
			for quarter: int in 4:
				var place: AABB = _box(Vector3(side * 3.8, deck, -18.0 + quarter * 9.0), Vector3(side * 6.5, deck + 2.6, -9.0 + quarter * 9.0))
				assert_true(_corner_inside("Curtains", place), "curtain at height %.1f, side %d, quarter %d" % [deck, int(side), quarter])


func test_walkways_and_bridges_are_free() -> void:
	var tiers: Dictionary = HallLayout.section("tiers")
	var walkway: Array = tiers["walkway_x"]
	var decks: Array = tiers["deck_y"]
	var bridges: Array = tiers["bridge_z"]
	var half_bridge: float = float(tiers["bridge_width"]) / 2.0
	var end: float = tiers["end_z"]
	for deck: float in decks:
		var low: float = deck + 0.01
		var high: float = deck + HEADROOM
		for side: float in [-1.0, 1.0]:
			_assert_free(_box(Vector3(side * float(walkway[0]), low, -end), Vector3(side * float(walkway[1]), high, end)), "walkway at %.1f" % deck)
		for z: float in bridges:
			_assert_free(_box(Vector3(-1.6, low, z - half_bridge), Vector3(1.6, high, z + half_bridge)), "bridge at %.1f, z %.0f" % [deck, z])
		_assert_free(_box(Vector3(-6.4, low, -1.75), Vector3(-3.9, high, 1.75)), "place for the ladder at %.1f" % deck)


func test_strip_along_the_quay_walls_is_free() -> void:
	var quay: float = HallLayout.section("hall")["quay_y"]
	for side: float in [-1.0, 1.0]:
		_assert_free(_box(Vector3(side * 8.0, quay + 0.01, -19.0), Vector3(side * 8.95, quay + HEADROOM, 19.0)), "quay wall on side %d" % int(side))


func test_nothing_touches_the_lamps() -> void:
	for lamp: Vector3 in HallLayout.lamp_positions():
		var nearest: float = INF
		for key: String in _faces:
			if not _bounds[key].grow(0.3).has_point(lamp):
				continue
			var corners: PackedVector3Array = _faces[key]
			for i: int in range(0, corners.size(), 3):
				if corners[i].distance_squared_to(lamp) > 16.0:
					continue
				for k: int in 3:
					var point: Vector3 = Geometry3D.get_closest_point_to_segment(lamp, corners[i + k], corners[i + (k + 1) % 3])
					nearest = minf(nearest, point.distance_to(lamp))
		assert_gte(nearest, 0.25, "lamp at %s" % lamp)


func test_highest_water_mark_is_above_every_child() -> void:
	var quay: float = HallLayout.section("hall")["quay_y"]
	var highest: float = HallLayout.section("marks_wall")["highest_water_mark_y"]
	assert_almost_eq(highest, BALANCE.water_level_surge_m, 0.001, "the highest mark is the level of the surge")
	var line: AABB = _bounds["MarksWallHighest"]
	var children: AABB = _bounds["MarksWallChildren"]
	assert_almost_eq(line.get_center().y, highest, 0.03, "the line lies at the highest level")
	assert_gt(line.position.y, children.end.y + 0.5, "clearly above the children")
	assert_between(children.end.y, quay + 1.2, quay + 1.45, "the tallest child")
	assert_lte(line.position.z, children.position.z, "the line reaches over all the children's marks")
	assert_gte(line.end.z, children.end.z, "the line reaches over all the children's marks")


func test_marks_lie_on_the_wall_and_face_the_hall() -> void:
	var wall: Dictionary = HallLayout.section("marks_wall")
	var half: float = float(wall["width"]) / 2.0
	for key: String in ["MarksWall", "MarksWallHighest", "MarksWallChildren"]:
		var bounds: AABB = _bounds[key]
		assert_between(float(wall["x"]) - bounds.end.x, 0.009, 0.02, "%s keeps off the wall" % key)
		assert_between(float(wall["x"]) - bounds.position.x, 0.009, 0.02, "%s stays near the wall" % key)
		assert_gte(bounds.position.z, float(wall["z"]) - half, key)
		assert_lte(bounds.end.z, float(wall["z"]) + half, key)
		var corners: PackedVector3Array = _faces[key]
		var turned: int = 0
		for i: int in range(0, corners.size(), 3):
			# Front faces wind clockwise in Godot.
			if (corners[i + 2] - corners[i]).cross(corners[i + 1] - corners[i]).x > 0.0:
				turned += 1
		assert_eq(turned, 0, "%s: triangles that face the wall" % key)


func test_view_of_the_marks_is_free() -> void:
	var wall: Dictionary = HallLayout.section("marks_wall")
	var eye: Vector3 = Vector3.INF
	for view: Dictionary in HallLayout.viewpoints():
		if view["name"] == "5_marks_wall":
			var position: Array = view["position"]
			eye = HallLayout.vector(position)
	assert_ne(eye, Vector3.INF, "viewpoint of the wall")
	var blocked: int = 0
	for instance: MeshInstance3D in _instances():
		var solid: TriangleMesh = instance.mesh.generate_triangle_mesh()
		var to_local: Transform3D = instance.global_transform.affine_inverse()
		for column: int in 9:
			for row: int in 6:
				var target: Vector3 = Vector3(float(wall["x"]) - 0.03, 0.5 + row * 0.42, float(wall["z"]) - 1.9 + column * 0.475)
				if not solid.intersect_segment(to_local * eye, to_local * target).is_empty():
					blocked += 1
	assert_eq(blocked, 0, "sight lines to the wall that something blocks")


func test_moving_things_are_whole_meshes() -> void:
	for key: String in ["Boat", "WaterWheel"]:
		var parts: int = 0
		for instance: MeshInstance3D in _instances():
			if HallParts.whole_name(instance.name) == key:
				parts += 1
		assert_eq(parts, 1, "%s is one mesh" % key)


## The wheel turns around x, so all that counts is how far from the axle it reaches at each x.
func test_wheel_can_turn_on_its_axle() -> void:
	var wheel: MeshInstance3D = _root.find_child("WaterWheel", true, false)
	assert_not_null(wheel, "WaterWheel")
	var place: Array = HallLayout.section("water_wheel")["position"]
	var axle: Vector3 = HallLayout.vector(place)
	assert_almost_eq(wheel.global_position, axle, Vector3.ONE * 0.001, "origin on the axle")
	const SLICE: float = 0.005
	const AXLE_IN_ITS_BEARING: float = 0.07
	var reach_at: Dictionary[int, float] = {}
	var reach: float = 0.0
	var corners: PackedVector3Array = _faces["WaterWheel"]
	for i: int in range(0, corners.size(), 3):
		var far: float = 0.0
		for k: int in 3:
			far = maxf(far, _distance_from_axle(corners[i + k], axle))
		reach = maxf(reach, far)
		var low: float = minf(corners[i].x, minf(corners[i + 1].x, corners[i + 2].x))
		var high: float = maxf(corners[i].x, maxf(corners[i + 1].x, corners[i + 2].x))
		for slice: int in range(floori(low / SLICE), floori(high / SLICE) + 1):
			reach_at[slice] = maxf(reach_at.get(slice, 0.0), far)
	assert_gt(reach, 1.5, "a wheel of its size")
	var swept: AABB = _bounds["WaterWheel"].merge(AABB(axle, Vector3.ZERO).grow(0.1))
	swept.position = Vector3(swept.position.x, axle.y - reach, axle.z - reach)
	swept.size = Vector3(swept.size.x, reach * 2.0, reach * 2.0)
	var everything: Dictionary[String, PackedVector3Array] = _hall_faces()
	for key: String in everything:
		if key == "WaterWheel":
			continue
		var touching: PackedStringArray = PackedStringArray()
		for triangle: PackedVector3Array in _triangles_near(everything[key], swept):
			for point: Vector3 in _samples(triangle, 0.03):
				var distance: float = _distance_from_axle(point, axle)
				if distance > AXLE_IN_ITS_BEARING and distance < reach_at.get(floori(point.x / SLICE), 0.0) - 0.001:
					touching.append("%.2v" % point)
					break
		assert_eq(touching.size(), 0, "%s is in the way of the wheel at %s" % [key, ", ".join(touching.slice(0, 4))])


## The boat moves straight up and down, so it is free if nothing lies in its outline seen from above.
func test_boat_is_free_from_its_lowest_to_its_highest_place() -> void:
	var places: Vector2 = _boat_heights()
	# In a drought the boat lies in the silt, which is up to this deep.
	var silt_y: float = float(HallLayout.section("hall")["canal_bed_y"]) + 0.25
	var boat: PackedVector3Array = _faces["Boat"]
	var swept: AABB = _bounds["Boat"]
	swept.position.y += places.x
	swept.size.y += places.y - places.x
	var everything: Dictionary[String, PackedVector3Array] = _hall_faces()
	for key: String in everything:
		if key == "Boat":
			continue
		var touching: PackedStringArray = PackedStringArray()
		for triangle: PackedVector3Array in _triangles_near(everything[key], swept):
			if maxf(triangle[0].y, maxf(triangle[1].y, triangle[2].y)) < silt_y:
				continue
			for i: int in range(0, boat.size(), 3):
				var low: float = minf(boat[i].y, minf(boat[i + 1].y, boat[i + 2].y)) + places.x
				var high: float = maxf(boat[i].y, maxf(boat[i + 1].y, boat[i + 2].y)) + places.y
				if low > maxf(triangle[0].y, maxf(triangle[1].y, triangle[2].y)):
					continue
				if high < minf(triangle[0].y, minf(triangle[1].y, triangle[2].y)):
					continue
				if _overlap_from_above(triangle, boat, i):
					touching.append("%.2v" % triangle[0])
					break
		assert_eq(touching.size(), 0, "%s is in the way of the boat at %s" % [key, ", ".join(touching.slice(0, 4))])


## At every height a loop of the boat's own rope lies around each of two posts in the canal.
func test_boat_is_moored_at_every_height() -> void:
	var places: Vector2 = _boat_heights()
	var bed_y: float = HallLayout.section("hall")["canal_bed_y"]
	var posts: Array[AABB] = []
	for piece: AABB in _pieces(_faces["Mooring"]):
		if piece.position.y < bed_y:
			posts.append(piece)
	assert_eq(posts.size(), 2, "posts that stand in the bed of the canal")
	for post: AABB in posts:
		var loops: int = 0
		for piece: AABB in _pieces(_faces["Boat"]):
			var around: bool = piece.position.x < post.position.x and piece.end.x > post.end.x \
					and piece.position.z < post.position.z and piece.end.z > post.end.z
			if around and piece.size.x < 2.0 and piece.size.z < 2.0:
				loops += 1
				assert_lt(post.position.y, piece.position.y + places.x, "the post reaches below the rope in a drought")
				assert_gt(post.end.y, piece.end.y + places.y, "the post reaches above the rope in the surge")
		assert_eq(loops, 1, "ropes of the boat around the post at %s" % post.get_center())


## At the working level a step leads from the end of the jetty over the side of the boat.
func test_a_jetty_leads_from_the_quay_to_the_boat() -> void:
	var quay: float = HallLayout.section("hall")["quay_y"]
	var wall_x: float = -float(HallLayout.section("hall")["canal_half_width"])
	var boat: AABB = _bounds["Boat"]
	var middle: float = boat.get_center().z
	var side_x: float = INF
	for corner: Vector3 in _faces["Boat"]:
		if absf(corner.z - middle) < 0.5:
			side_x = minf(side_x, corner.x)
	var planks: AABB = AABB()
	for piece: AABB in _pieces(_faces["Jetty"]):
		if absf(piece.end.y - quay) < 0.02 and piece.size.z > 0.8:
			planks = piece if planks.size == Vector3.ZERO else planks.merge(piece)
	assert_almost_eq(planks.end.y, quay, 0.01, "as high as the quay")
	assert_lt(planks.position.x, wall_x + 0.03, "begins at the quay")
	assert_between(side_x - planks.end.x, 0.03, 0.25, "gap between the jetty and the side of the boat")
	assert_almost_eq(planks.get_center().z, middle, 0.3, "ends at the middle of the boat")


func test_homes_stand_on_their_decks() -> void:
	var tiers: Dictionary = HallLayout.section("tiers")
	var decks: Array = tiers["deck_y"]
	for key: String in _bounds:
		if not (key.begins_with("Homes") or key.begins_with("Curtains")):
			continue
		var tier: int = int(key.get_slice("_", 1))
		var bounds: AABB = _bounds[key]
		assert_almost_eq(bounds.position.y, float(decks[tier - 1]), 0.03, "%s: lowest point" % key)
		if tier < decks.size():
			assert_lte(bounds.end.y, float(decks[tier]) - float(tiers["deck_thickness"]) + 0.02, "%s: highest point" % key)


## Splits the model into connected pieces and follows what touches what, starting from the floors,
## the walls and the undersides of the decks.
func test_nothing_floats() -> void:
	var pieces: Array[AABB] = []
	var owners: Array[String] = []
	for key: String in _faces:
		# The boat lies on the water, and the marks are painted 1 to 2 cm in front of the wall.
		if key == "Boat" or key.begins_with("MarksWall"):
			continue
		for piece: AABB in _pieces(_faces[key]):
			pieces.append(piece.grow(0.02))
			owners.append(key)
	var cells: Dictionary[Vector3i, PackedInt32Array] = {}
	for index: int in pieces.size():
		for cell: Vector3i in _cells(pieces[index]):
			if not cells.has(cell):
				cells[cell] = PackedInt32Array()
			cells[cell].append(index)
	var held: PackedByteArray = PackedByteArray()
	held.resize(pieces.size())
	var queue: Array[int] = []
	for index: int in pieces.size():
		if _touches_structure(pieces[index]):
			held[index] = 1
			queue.append(index)
	assert_gt(queue.size(), 0, "some pieces stand on the floors")
	while not queue.is_empty():
		var current: int = queue.pop_back()
		for cell: Vector3i in _cells(pieces[current]):
			for other: int in cells[cell]:
				if held[other] == 0 and pieces[current].intersects(pieces[other]):
					held[other] = 1
					queue.append(other)
	var floating: PackedStringArray = PackedStringArray()
	for index: int in pieces.size():
		if held[index] == 0:
			floating.append("%s at %s" % [owners[index], pieces[index].get_center()])
	gut.p("%d pieces" % pieces.size())
	assert_eq(floating.size(), 0, ", ".join(floating.slice(0, 8)))


func _instances() -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	for node: Node in _root.find_children("*", "MeshInstance3D", true, false):
		result.append(node as MeshInstance3D)
	return result


## The lowest and the highest place of the boat's water line, as the hall moves it.
func _boat_heights() -> Vector2:
	var hall: Node3D = HALL.instantiate()
	var lowest: float = float(HallLayout.section("hall")["canal_bed_y"]) + float(hall.get("boat_draught_m"))
	hall.free()
	return Vector2(lowest, BALANCE.water_level_surge_m)


## The props together with the walls, the canal and the decks.
func _hall_faces() -> Dictionary[String, PackedVector3Array]:
	var result: Dictionary[String, PackedVector3Array] = _faces.duplicate()
	for scene: PackedScene in [STRUCTURE, TIERS]:
		var model: Node3D = scene.instantiate()
		add_child(model)
		result.merge(HallParts.faces(model))
		model.free()
	return result


func _triangles_near(corners: PackedVector3Array, place: AABB) -> Array[PackedVector3Array]:
	var result: Array[PackedVector3Array] = []
	var end: Vector3 = place.end
	for i: int in range(0, corners.size(), 3):
		var low: Vector3 = corners[i].min(corners[i + 1]).min(corners[i + 2])
		var high: Vector3 = corners[i].max(corners[i + 1]).max(corners[i + 2])
		if low.x < end.x and low.y < end.y and low.z < end.z \
				and high.x > place.position.x and high.y > place.position.y and high.z > place.position.z:
			result.append(corners.slice(i, i + 3))
	return result


## Points spread over a triangle, no further apart than a step.
func _samples(triangle: PackedVector3Array, step: float) -> PackedVector3Array:
	var u: Vector3 = triangle[1] - triangle[0]
	var v: Vector3 = triangle[2] - triangle[0]
	var rows: int = ceili(maxf(u.length(), maxf(v.length(), (v - u).length())) / step)
	var result: PackedVector3Array = PackedVector3Array()
	for a: int in rows + 1:
		for b: int in rows + 1 - a:
			result.append(triangle[0] + u * (float(a) / rows) + v * (float(b) / rows))
	return result


func _distance_from_axle(point: Vector3, axle: Vector3) -> float:
	return Vector2(point.y - axle.y, point.z - axle.z).length()


func _overlap_from_above(triangle: PackedVector3Array, others: PackedVector3Array, start: int) -> bool:
	var a: Array[Vector2] = []
	var b: Array[Vector2] = []
	for k: int in 3:
		a.append(Vector2(triangle[k].x, triangle[k].z))
		b.append(Vector2(others[start + k].x, others[start + k].z))
	if a[0].max(a[1]).max(a[2]).x < b[0].min(b[1]).min(b[2]).x or b[0].max(b[1]).max(b[2]).x < a[0].min(a[1]).min(a[2]).x:
		return false
	if a[0].max(a[1]).max(a[2]).y < b[0].min(b[1]).min(b[2]).y or b[0].max(b[1]).max(b[2]).y < a[0].min(a[1]).min(a[2]).y:
		return false
	for i: int in 3:
		for k: int in 3:
			if Geometry2D.segment_intersects_segment(a[i], a[(i + 1) % 3], b[k], b[(k + 1) % 3]) != null:
				return true
	return Geometry2D.point_is_inside_triangle(a[0], b[0], b[1], b[2]) or Geometry2D.point_is_inside_triangle(b[0], a[0], a[1], a[2])


func _box(a: Vector3, b: Vector3) -> AABB:
	return AABB(a, b - a).abs()


func _corner_inside(prefix: String, place: AABB) -> bool:
	for key: String in _faces:
		if key.begins_with(prefix) and _bounds[key].intersects(place):
			for corner: Vector3 in _faces[key]:
				if place.has_point(corner):
					return true
	return false


func _assert_free(place: AABB, what: String) -> void:
	var found: PackedStringArray = PackedStringArray()
	for key: String in _faces:
		var count: int = _blockers(key, place)
		if count > 0:
			found.append("%d triangles of %s" % [count, key])
	assert_eq(found.size(), 0, "%s: %s" % [what, ", ".join(found)])


## How many triangles of an object reach into a box.
func _blockers(key: String, place: AABB) -> int:
	if not _bounds[key].intersects(place):
		return 0
	var corners: PackedVector3Array = _faces[key]
	var count: int = 0
	for i: int in range(0, corners.size(), 3):
		var a: Vector3 = corners[i]
		var b: Vector3 = corners[i + 1]
		var c: Vector3 = corners[i + 2]
		var low: Vector3 = a.min(b).min(c)
		var high: Vector3 = a.max(b).max(c)
		if low.x > place.end.x or low.y > place.end.y or low.z > place.end.z:
			continue
		if high.x < place.position.x or high.y < place.position.y or high.z < place.position.z:
			continue
		if place.intersects_segment(a, b) != null or place.intersects_segment(b, c) != null or place.intersects_segment(c, a) != null:
			count += 1
	return count


## Bounds of the connected pieces of a mesh. Corners at the same place belong together.
func _pieces(corners: PackedVector3Array) -> Array[AABB]:
	var ids: Dictionary[Vector3i, int] = {}
	var parent: PackedInt32Array = PackedInt32Array()
	var corner_ids: PackedInt32Array = PackedInt32Array()
	for corner: Vector3 in corners:
		var key: Vector3i = Vector3i((corner * 2000.0).round())
		if not ids.has(key):
			ids[key] = parent.size()
			parent.append(parent.size())
		corner_ids.append(ids[key])
	for i: int in range(0, corner_ids.size(), 3):
		for k: int in [1, 2]:
			parent[_find(parent, corner_ids[i])] = _find(parent, corner_ids[i + k])
	var boxes: Dictionary[int, AABB] = {}
	for i: int in corners.size():
		var piece: int = _find(parent, corner_ids[i])
		boxes[piece] = boxes[piece].expand(corners[i]) if boxes.has(piece) else AABB(corners[i], Vector3.ZERO)
	var result: Array[AABB] = []
	result.assign(boxes.values())
	return result


func _find(parent: PackedInt32Array, start: int) -> int:
	var index: int = start
	while parent[index] != index:
		index = parent[index]
	return index


func _cells(piece: AABB) -> Array[Vector3i]:
	var result: Array[Vector3i] = []
	var low: Vector3i = Vector3i(piece.position.floor())
	var high: Vector3i = Vector3i(piece.end.floor())
	for x: int in range(low.x, high.x + 1):
		for y: int in range(low.y, high.y + 1):
			for z: int in range(low.z, high.z + 1):
				result.append(Vector3i(x, y, z))
	return result


func _touches_structure(piece: AABB) -> bool:
	var hall: Dictionary = HallLayout.section("hall")
	var tiers: Dictionary = HallLayout.section("tiers")
	var decks: Array = tiers["deck_y"]
	var reach: float = maxf(absf(piece.position.x), absf(piece.end.x))
	if reach >= float(hall["width"]) / 2.0 or piece.position.z <= -float(hall["length"]) / 2.0:
		return true
	if piece.position.y <= float(hall["canal_bed_y"]):
		return true
	var quay: float = hall["quay_y"]
	if reach >= float(hall["canal_half_width"]) and piece.position.y <= quay and piece.end.y >= quay:
		return true
	if reach < float(tiers["inner_x"]) or reach > float(tiers["outer_x"]) + 0.12:
		return false
	for deck: float in decks:
		if piece.position.y <= deck and piece.end.y >= deck - float(tiers["deck_thickness"]):
			return true
	return false
