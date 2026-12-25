extends GutTest
## The props of the hall: what has to stay free, what stands on what, and the wall of marks.

const MODEL: PackedScene = preload("res://models/hall_props.glb")
const STRUCTURE: PackedScene = preload("res://models/hall_structure.glb")
const TIERS: PackedScene = preload("res://models/hall_tiers.glb")
const HALL: PackedScene = preload("res://level/hall.tscn")
const BALANCE: Balance = preload("res://data/balance.tres")
const TRIANGLE_LIMIT: int = 250_000
const HEADROOM: float = 2.1
const LAMPS: PackedScene = preload("res://level/light_grid.tscn")
## Free distance around the feet and heads of the stairs, for each tier. In the middle tier the
## last homes stand 0.9 m away, and the folds of their curtains reach 5 cm further.
const ROOM_AT_STAIRS_M: Array[float] = [0.9, 0.85, 0.85]
const ROOM_ON_THE_QUAY_M: float = 0.9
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
	for key: String in ["Boat", "MooringRopes_1", "MooringRopes_2", "WaterWheel"]:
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


## In a drought the way to zone 5 leads over the bed of the canal, past the wheel on either side.
func test_people_can_walk_past_the_wheel_on_the_bed_of_the_canal() -> void:
	var hall: Dictionary = HallLayout.section("hall")
	var bed_y: float = hall["canal_bed_y"]
	# The silt and the bricks that lie in it reach up to here.
	var silt_y: float = bed_y + 0.25
	# The stones around the mouth of the tunnel stand out from the end wall by almost this much.
	var end_z: float = -float(hall["length"]) / 2.0 + 0.2
	var everything: Dictionary[String, PackedVector3Array] = _hall_faces()
	for side: float in [-1.0, 1.0]:
		var way: AABB = _box(Vector3(side * 1.45, silt_y, end_z), Vector3(side * 2.75, bed_y + 1.8, -19.0))
		for key: String in everything:
			var touching: PackedStringArray = PackedStringArray()
			for triangle: PackedVector3Array in _triangles_near(everything[key], way):
				touching.append("%.2v" % triangle[0])
			assert_eq(touching.size(), 0, "%s is in the way beside the wheel on side %d at %s" % [key, int(side), ", ".join(touching.slice(0, 4))])


## Godot moves the boat between the berths and the ropes of each berth up and down by their origins.
func test_boat_and_ropes_have_their_origin_at_the_water_line_of_their_berth() -> void:
	var boat: MeshInstance3D = _root.find_child("Boat", true, false)
	assert_almost_eq(boat.global_position, _berth(1), Vector3.ONE * 0.001, "Boat")
	assert_almost_eq(boat.global_basis.get_euler(), Vector3.ZERO, Vector3.ONE * 0.001, "the boat is not turned")
	for number: int in [1, 2]:
		var ropes: MeshInstance3D = _root.find_child("MooringRopes_%d" % number, true, false)
		assert_almost_eq(ropes.global_position, _berth(number), Vector3.ONE * 0.001, "MooringRopes_%d" % number)


## Other scenes build the solid boat from the sizes in the layout file.
func test_boat_has_the_size_of_the_layout() -> void:
	var ferry: Dictionary = HallLayout.section("ferry")
	var low: Vector3 = Vector3.INF
	var high: Vector3 = -Vector3.INF
	var side_y: float = -INF
	for corner: Vector3 in _boat_at(1):
		var point: Vector3 = corner - _berth(1)
		low = low.min(point)
		high = high.max(point)
		if absf(point.z) < 0.3:
			side_y = maxf(side_y, point.y)
	assert_almost_eq(high.z - low.z, float(ferry["boat_length"]), 0.05, "length")
	for reach: float in [-low.x, high.x]:
		assert_almost_eq(reach, float(ferry["boat_half_width"]), 0.03, "half of the width")
	assert_almost_eq(side_y, float(ferry["gunwale_above_water"]), 0.01, "gunwale in the middle of the boat")


## At a berth the boat moves straight up and down with its ropes, so it is free if nothing lies in
## its outline seen from above.
func test_boat_is_free_from_its_lowest_to_its_highest_place() -> void:
	var places: Vector2 = _boat_heights()
	# In a drought the boat lies in the silt, which is up to this deep.
	var silt_y: float = float(HallLayout.section("hall")["canal_bed_y"]) + 0.25
	var everything: Dictionary[String, PackedVector3Array] = _hall_faces()
	for number: int in [1, 2]:
		var boat: PackedVector3Array = _boat_at(number)
		boat.append_array(_faces["MooringRopes_%d" % number])
		var swept: AABB = _bounds_of(boat)
		swept.position.y += places.x
		swept.size.y += places.y - places.x
		for key: String in everything:
			if key == "Boat" or key.begins_with("MooringRopes"):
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
			assert_eq(touching.size(), 0, "%s is in the way of the boat at berth %d at %s" % [key, number, ", ".join(touching.slice(0, 4))])


## The boat crosses in a straight line without turning, so all it passes over, seen from above,
## lies inside the convex outline around its two berths. The water can begin to rise or fall while
## the boat is on its way, so nothing may stand there at any height. At the working level the
## people on board pass too.
func test_boat_is_free_on_its_whole_way_between_the_berths() -> void:
	var places: Vector2 = _boat_heights()
	var silt_y: float = float(HallLayout.section("hall")["canal_bed_y"]) + 0.25
	var from_above: PackedVector2Array = PackedVector2Array()
	var swept: AABB = _bounds_of(_boat_at(1)).merge(_bounds_of(_boat_at(2)))
	for number: int in [1, 2]:
		for corner: Vector3 in _boat_at(number):
			from_above.append(Vector2(corner.x, corner.z))
	var way: PackedVector2Array = Geometry2D.convex_hull(from_above)
	var floor_y: float = HallLayout.section("ferry")["floor_above_water"]
	var top: float = maxf(swept.end.y + places.y, floor_y + HEADROOM)
	swept.position.y += places.x
	swept.end.y = top
	var everything: Dictionary[String, PackedVector3Array] = _hall_faces()
	for key: String in everything:
		if key == "Boat" or key.begins_with("MooringRopes"):
			continue
		var touching: PackedStringArray = PackedStringArray()
		for triangle: PackedVector3Array in _triangles_near(everything[key], swept):
			if maxf(triangle[0].y, maxf(triangle[1].y, triangle[2].y)) < silt_y:
				continue
			if _reaches_into(triangle, way):
				touching.append("%.2v" % triangle[0])
		assert_eq(touching.size(), 0, "%s is in the way of the ferry at %s" % [key, ", ".join(touching.slice(0, 4))])


## At every height a loop of the ropes of each berth lies around each of its two posts in the canal.
func test_boat_is_moored_at_every_height() -> void:
	var places: Vector2 = _boat_heights()
	var bed_y: float = HallLayout.section("hall")["canal_bed_y"]
	var posts: Array[AABB] = []
	for piece: AABB in _pieces(_faces["Mooring"]):
		if piece.position.y < bed_y:
			posts.append(piece)
	assert_eq(posts.size(), 4, "posts that stand in the bed of the canal")
	for number: int in [1, 2]:
		var boat: AABB = _bounds_of(_boat_at(number))
		var ropes: Array[AABB] = _pieces(_faces["MooringRopes_%d" % number])
		var moored: int = 0
		for post: AABB in posts:
			if absf(post.get_center().z - _berth(number).z) > boat.size.z / 2.0:
				continue
			moored += 1
			var loops: int = 0
			for piece: AABB in ropes:
				var around: bool = piece.position.x < post.position.x and piece.end.x > post.end.x \
						and piece.position.z < post.position.z and piece.end.z > post.end.z
				if around and piece.size.x < 2.0 and piece.size.z < 2.0:
					loops += 1
					assert_lt(post.position.y, piece.position.y + places.x, "the post reaches below the rope in a drought")
					assert_gt(post.end.y, piece.end.y + places.y, "the post reaches above the rope in the surge")
					assert_true(piece.intersects(boat), "the rope is tied to the boat")
			assert_eq(loops, 1, "ropes of berth %d around the post at %s" % [number, post.get_center()])
		assert_eq(moored, 2, "posts at berth %d" % number)


## At the working level a step leads from the end of each jetty over the side of the boat.
func test_a_jetty_leads_from_the_quay_to_the_boat() -> void:
	var quay: float = HallLayout.section("hall")["quay_y"]
	var wall_x: float = HallLayout.section("hall")["canal_half_width"]
	for number: int in [1, 2]:
		# Distances from the middle of the canal toward the quay of this berth.
		var side: float = signf(_berth(number).x)
		var middle: float = _berth(number).z
		var side_x: float = -INF
		for corner: Vector3 in _boat_at(number):
			if absf(corner.z - middle) < 0.5:
				side_x = maxf(side_x, side * corner.x)
		var planks: AABB = AABB()
		for piece: AABB in _pieces(_faces["Jetty_%d" % number]):
			if absf(piece.end.y - quay) < 0.02 and piece.size.z > 0.8:
				planks = piece if planks.size == Vector3.ZERO else planks.merge(piece)
		assert_almost_eq(planks.end.y, quay, 0.01, "jetty %d: as high as the quay" % number)
		assert_gt(maxf(side * planks.position.x, side * planks.end.x), wall_x - 0.03, "jetty %d: begins at the quay" % number)
		var end_x: float = minf(side * planks.position.x, side * planks.end.x)
		assert_between(end_x - side_x, 0.03, 0.25, "gap between jetty %d and the side of the boat" % number)
		assert_almost_eq(planks.get_center().z, middle, 0.3, "jetty %d: ends at the middle of the boat" % number)
		_assert_free(_box(Vector3(side * (end_x + 0.01), quay + 0.02, middle - 0.35), Vector3(side * (wall_x + 1.0), quay + 1.8, middle + 0.35)),
				"the way over jetty %d" % number)


## A person stands on the floorboards in the middle of the boat and has room to turn.
func test_the_middle_of_the_boat_is_free_for_a_person() -> void:
	var floor_y: float = HallLayout.section("ferry")["floor_above_water"]
	var half: Vector2 = Vector2(0.3, 0.6)
	var berth: Vector3 = _berth(1)
	_assert_free(_box(berth + Vector3(-half.x, floor_y + 0.01, -half.y), berth + Vector3(half.x, floor_y + HEADROOM, half.y)), "place in the boat")
	var boat: MeshInstance3D = _root.find_child("Boat", true, false)
	var solid: TriangleMesh = boat.mesh.generate_triangle_mesh()
	for x: float in [-half.x, 0.0, half.x]:
		for z: float in [-half.y, 0.0, half.y]:
			# The point lies beside the edges between the triangles, where a line can slip through.
			var hit: Dictionary = solid.intersect_segment(Vector3(x + 0.003, 1.0, z + 0.007), Vector3(x + 0.003, -1.0, z + 0.007))
			assert_false(hit.is_empty(), "floor at %.1f, %.1f" % [x, z])
			if not hit.is_empty():
				var place: Vector3 = hit["position"]
				assert_almost_eq(place.y, floor_y, 0.005, "height of the floor at %.1f, %.1f" % [x, z])


func test_homes_stand_on_their_decks() -> void:
	var tiers: Dictionary = HallLayout.section("tiers")
	var decks: Array = tiers["deck_y"]
	for key: String in _bounds:
		if not (key.begins_with("Homes") or key.begins_with("Curtains")):
			continue
		var tier: int = int(key.get_slice("_", 1))
		var bounds: AABB = _bounds[key]
		assert_almost_eq(bounds.position.y, float(decks[tier - 1]), 0.03, "%s: lowest point" % key)
		if tier == 1:
			assert_lte(bounds.end.y, float(tiers["lowest_homes_top_y"]), "%s: highest point" % key)
		elif tier < decks.size():
			assert_lte(bounds.end.y, float(decks[tier]) - float(tiers["deck_thickness"]) + 0.02, "%s: highest point" % key)


## Godot moves the node LowestTier, so it has to hold all that stands on that deck and nothing else.
func test_all_that_stands_on_the_lowest_tier_rises_with_it() -> void:
	var tiers: Dictionary = HallLayout.section("tiers")
	var deck: float = tiers["deck_y"][0]
	var group: Node3D = _lowest_tier()
	assert_eq(group.transform, Transform3D.IDENTITY, "the node stands at the origin")
	var rising: PackedStringArray = PackedStringArray()
	for node: Node in group.find_children("*", "MeshInstance3D", true, false):
		var part: MeshInstance3D = node
		rising.append(part.name)
		var box: AABB = part.global_transform * part.get_aabb()
		assert_between(box.position.y, deck - 0.03, float(tiers["lowest_homes_top_y"]), "%s: lowest point" % part.name)
		assert_lte(box.end.y, float(tiers["lowest_homes_top_y"]), "%s: highest point" % part.name)
	assert_gt(rising.size(), 0, "meshes that rise")
	for side: float in [-1.0, 1.0]:
		var above_the_deck: AABB = _box(Vector3(side * float(tiers["inner_x"]), deck + 0.02, -float(tiers["end_z"])),
				Vector3(side * float(tiers["outer_x"]), deck + 1.0, tiers["end_z"]))
		for instance: MeshInstance3D in _instances():
			if instance.name in rising:
				continue
			var staying: int = 0
			for triangle: PackedVector3Array in _triangles_near(instance.global_transform * instance.mesh.get_faces(), above_the_deck):
				staying += 1
			assert_eq(staying, 0, "%s stays behind when the deck rises" % instance.name)


## In a surge the lowest tier rises toward the middle one.
func test_the_risen_tier_touches_nothing_above_it() -> void:
	var tiers: Dictionary = HallLayout.section("tiers")
	var group: Node3D = _lowest_tier()
	group.position.y = BALANCE.lowest_tier_lift_m
	var risen: Dictionary[String, PackedVector3Array] = HallParts.faces(group)
	group.position.y = 0.0
	var top: float = -INF
	for key: String in risen:
		for corner: Vector3 in risen[key]:
			top = maxf(top, corner.y)
	assert_gt(top, float(tiers["lowest_homes_top_y"]), "the tier has risen")
	# The middle tier with its beams and its homes.
	var above: Dictionary[String, PackedVector3Array] = _hall_faces()
	var compared: int = 0
	for key: String in above:
		if key.begins_with("Tier2") or key.begins_with("Frame2") or key.begins_with("Homes_2") or key.begins_with("Curtains_2"):
			compared += 1
			assert_gt(_bounds_of(above[key]).position.y, top + 0.05, "%s begins above the homes" % key)
	assert_gt(compared, 3, "parts of the middle tier")
	var lamps: Array[AABB] = _lamp_boxes()
	assert_gt(lamps.size(), HallLayout.lamp_positions().size(), "parts of the lamps")
	for key: String in risen:
		for lamp: AABB in lamps:
			assert_eq(_points_inside(risen[key], lamp.grow(0.03)), 0, "%s at the lamp at %.2v" % [key, lamp.get_center()])
	# The laundry keeps clear of the homes, of the rails with their posts, and of people on the bridges.
	var deck: float = float(tiers["deck_y"][0]) + BALANCE.lowest_tier_lift_m
	var end: float = tiers["end_z"]
	var kept_free: Array[AABB] = []
	for side: float in [-1.0, 1.0]:
		kept_free.append(_box(Vector3(side * 1.45, deck, -end), Vector3(side * 1.65, deck + 1.15, end)))
		kept_free.append(_box(Vector3(side * 6.35, deck, -end), Vector3(side * 6.5, deck + 1.15, end)))
		kept_free.append(_box(Vector3(side * float(tiers["homes_x"][0]), deck, -end), Vector3(side * float(tiers["homes_x"][1]), top, end)))
	for z: float in tiers["bridge_z"]:
		var half: float = float(tiers["bridge_width"]) / 2.0
		kept_free.append(_box(Vector3(-1.6, deck, z - half), Vector3(1.6, deck + HEADROOM, z + half)))
	var ropes: int = 0
	for key: String in _faces:
		if key.begins_with("Laundry"):
			ropes += 1
			for place: AABB in kept_free:
				assert_eq(_points_inside(_faces[key], place), 0, "%s in the way of the risen tier at %.1v" % [key, place.get_center()])
	assert_gt(ropes, 0, "laundry")


## Every home has cloth at its front, and no home is longer than 3 m.
func test_curtains_hang_in_front_along_the_whole_lowest_tier() -> void:
	var tiers: Dictionary = HallLayout.section("tiers")
	var deck: float = tiers["deck_y"][0]
	var front: float = tiers["homes_x"][0]
	for side: float in [-1.0, 1.0]:
		for step: int in 34:
			var z: float = -18.0 + step
			if side < 0.0 and z < 2.2 and z + 3.0 > -1.8:
				continue
			var place: AABB = _box(Vector3(side * (front - 0.05), deck + 0.4, z), Vector3(side * (front + 0.9), deck + 1.5, z + 3.0))
			assert_true(_corner_inside("Curtains_1", place), "curtain in front, side %d, z %.0f to %.0f" % [int(side), z, z + 3.0])


func test_stairs_between_the_tiers_are_free() -> void:
	var tiers: Dictionary = HallLayout.section("tiers")
	var decks: Array = tiers["deck_y"]
	for stair: Dictionary in HallLayout.data()["stairs"]:
		var from_tier: int = stair["from_tier"]
		var x: float = stair["x"]
		var ends: Array[float] = [stair["foot_z"], stair["head_z"]]
		for index: int in 2:
			var tier: int = from_tier + index
			var deck: float = decks[tier - 1]
			var place: Vector3 = Vector3(x, deck, ends[index])
			_assert_room(place, ROOM_AT_STAIRS_M[tier - 1], "stair on tier %d at %s" % [tier, place])
			# A climber stands on the side away from the stair and goes from there to the walkway.
			var away: float = signf(ends[index] - ends[1 - index])
			_assert_free(_box(Vector3(signf(x) * float(tiers["walkway_x"][0]), deck + 0.05, ends[index]),
					Vector3(x + signf(x) * 0.36, deck + 1.9, ends[index] + away * 0.72)), "way from the stair at %s" % place)


func test_ladders_stairs_and_jetties_are_free_on_the_quays() -> void:
	var quay: float = HallLayout.section("hall")["quay_y"]
	for place: Vector3 in _ways_from_the_quays():
		_assert_room(place, ROOM_ON_THE_QUAY_M, "quay at %.2v" % place)
	var stairs: Dictionary = HallLayout.section("canal_stairs")
	var wall_x: float = HallLayout.section("hall")["canal_half_width"]
	for stair: Array in stairs["places"]:
		var side: float = stair[0]
		_assert_free(_box(Vector3(side * (wall_x - float(stairs["width"])), quay - 0.1, stair[1]),
				Vector3(side * wall_x, quay + HEADROOM, float(stair[1]) + float(stair[2]) * float(stairs["landing"]))), "upper landing of the canal stairs at z %.1f" % stair[1])
	var bridge: Dictionary = HallLayout.section("end_bridge")
	var half: float = float(bridge["width"]) / 2.0
	for side: float in [-1.0, 1.0]:
		_assert_free(_box(Vector3(side * 2.0, quay + 0.05, float(bridge["z"]) - half), Vector3(side * (wall_x + ROOM_ON_THE_QUAY_M), quay + HEADROOM, float(bridge["z"]) + half)),
				"end bridge, side %d" % int(side))


## A person who needs a way 1 m wide starts at the end bridge and tries to get everywhere.
func test_a_way_of_one_metre_leads_along_both_quays() -> void:
	const CELL: float = 0.1
	var hall: Dictionary = HallLayout.section("hall")
	var inner: float = hall["canal_half_width"]
	var outer: float = float(hall["width"]) / 2.0
	var end: float = float(hall["length"]) / 2.0
	var quay: float = hall["quay_y"]
	var reach: int = roundi(0.5 / CELL)
	var size: Vector2i = Vector2i(roundi((outer - inner) / CELL), roundi(2.0 * end / CELL))
	for side: float in [-1.0, 1.0]:
		var taken: Dictionary[Vector2i, bool] = {}
		var place: AABB = _box(Vector3(side * inner, quay + 0.05, -end), Vector3(side * outer, quay + 1.8, end))
		for key: String in _faces:
			for triangle: PackedVector3Array in _triangles_near(_faces[key], place) if _bounds[key].intersects(place) else []:
				var box: AABB = _bounds_of(triangle)
				var near: float = minf(side * box.position.x, side * box.end.x)
				var far: float = maxf(side * box.position.x, side * box.end.x)
				for a: int in range(floori((near - inner) / CELL), floori((far - inner) / CELL) + 1):
					for b: int in range(floori((box.position.z + end) / CELL), floori((box.end.z + end) / CELL) + 1):
						taken[Vector2i(a, b)] = true
		var closed: Dictionary[Vector2i, bool] = {}
		for cell: Vector2i in taken:
			for a: int in range(-reach, reach + 1):
				for b: int in range(-reach, reach + 1):
					if a * a + b * b < reach * reach:
						closed[cell + Vector2i(a, b)] = true
		var first: Vector2i = Vector2i(reach, roundi((float(HallLayout.section("end_bridge")["z"]) + end) / CELL))
		var reached: Dictionary[Vector2i, bool] = {first: true}
		var queue: Array[Vector2i] = [first]
		while not queue.is_empty():
			var cell: Vector2i = queue.pop_back()
			for step: Vector2i in [Vector2i.LEFT, Vector2i.RIGHT, Vector2i.UP, Vector2i.DOWN]:
				var next: Vector2i = cell + step
				if next.x < reach or next.x > size.x - reach or next.y < reach or next.y > size.y - reach:
					continue
				if not reached.has(next) and not closed.has(next):
					reached[next] = true
					queue.append(next)
		var goals: Array[Vector3] = _ways_from_the_quays()
		goals.append(Vector3(side * (inner + 0.6), quay, -end + 0.8))
		for goal: Vector3 in goals:
			if goal.x * side < 0.0:
				continue
			var nearest: float = INF
			for cell: Vector2i in reached:
				nearest = minf(nearest, Vector2(inner + cell.x * CELL, -end + cell.y * CELL).distance_to(Vector2(absf(goal.x), goal.z)))
			assert_lt(nearest, 0.65, "the way reaches %.2v" % goal)


## The node whose children rise in a surge.
func _lowest_tier() -> Node3D:
	return _root.find_child("LowestTier", true, false)


## The bounds of the parts of the lamps that can be seen, a box for every part of every lamp.
func _lamp_boxes() -> Array[AABB]:
	var grid: Node3D = LAMPS.instantiate()
	add_child(grid)
	var result: Array[AABB] = []
	for node: Node in grid.find_children("*", "MeshInstance3D", true, false):
		var part: MeshInstance3D = node
		if part.is_visible_in_tree():
			result.append(_bounds_of(part.global_transform * part.mesh.get_faces()))
	grid.free()
	return result


## How many triangles have a point inside a box.
func _points_inside(corners: PackedVector3Array, place: AABB) -> int:
	var count: int = 0
	for triangle: PackedVector3Array in _triangles_near(corners, place):
		for point: Vector3 in _samples(triangle, 0.03):
			if place.has_point(point):
				count += 1
				break
	return count


## Where people leave the quays: feet of the ladders, tops of the canal stairs, roots of the jetties.
func _ways_from_the_quays() -> Array[Vector3]:
	var result: Array[Vector3] = []
	var quay: float = HallLayout.section("hall")["quay_y"]
	var wall_x: float = HallLayout.section("hall")["canal_half_width"]
	var ladders: Dictionary = HallLayout.section("quay_ladders")
	for place: Array in ladders["places"]:
		result.append(Vector3(float(place[0]) * float(ladders["foot_x"]), quay, place[1]))
	for place: Array in HallLayout.section("long_ladders")["places"]:
		result.append(Vector3(place[0], quay, place[1]))
	for place: Array in HallLayout.section("canal_stairs")["places"]:
		result.append(Vector3(float(place[0]) * wall_x, quay, place[1]))
	for berth: Array in HallLayout.section("ferry")["berths"]:
		result.append(Vector3(signf(berth[0]) * wall_x, quay, berth[1]))
	return result


## Nothing stands within a distance of a place on a floor. The canal has its own tests, so the
## jetties and their posts do not count. A strut of the water wheel ends on the edge of the quay
## 0.78 m from a long ladder, on the side away from the climber, so low that people step over it.
func _assert_room(place: Vector3, room: float, what: String) -> void:
	var around: AABB = _box(place + Vector3(-room, 0.05, -room), place + Vector3(room, HEADROOM, room))
	for key: String in _faces:
		if key.begins_with("Jetty") or key.begins_with("Mooring") or not _bounds[key].intersects(around):
			continue
		var nearest: float = INF
		var lowest: float = place.y + (BALANCE.step_height_m if key == "WheelFrame" else 0.05)
		for triangle: PackedVector3Array in _triangles_near(_faces[key], around):
			for point: Vector3 in _samples(triangle, 0.03):
				if point.y > lowest and point.y < around.end.y:
					nearest = minf(nearest, Vector2(point.x - place.x, point.z - place.z).length())
		assert_gte(nearest, room, "%s: %s" % [what, key])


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


## The place of the boat at a berth, 1 or 2, at the working level.
func _berth(number: int) -> Vector3:
	var berths: Array = HallLayout.section("ferry")["berths"]
	var place: Array = berths[number - 1]
	return Vector3(place[0], 0.0, place[1])


## Triangle corners of the boat at a berth, at the working level. The model shows it at berth 1.
func _boat_at(number: int) -> PackedVector3Array:
	return Transform3D(Basis.IDENTITY, _berth(number) - _berth(1)) * _faces["Boat"]


func _bounds_of(corners: PackedVector3Array) -> AABB:
	var result: AABB = AABB(corners[0], Vector3.ZERO)
	for corner: Vector3 in corners:
		result = result.expand(corner)
	return result


## Whether a triangle, seen from above, lies partly inside a convex outline.
func _reaches_into(triangle: PackedVector3Array, outline: PackedVector2Array) -> bool:
	for k: int in 3:
		var a: Vector2 = Vector2(triangle[k].x, triangle[k].z)
		var b: Vector2 = Vector2(triangle[(k + 1) % 3].x, triangle[(k + 1) % 3].z)
		if Geometry2D.is_point_in_polygon(a, outline):
			return true
		for i: int in outline.size() - 1:
			if Geometry2D.segment_intersects_segment(a, b, outline[i], outline[i + 1]) != null:
				return true
	return Geometry2D.point_is_inside_triangle(outline[0], Vector2(triangle[0].x, triangle[0].z),
			Vector2(triangle[1].x, triangle[1].z), Vector2(triangle[2].x, triangle[2].z))


## The lowest and the highest place of the boat's water line, as the node that moves it says.
func _boat_heights() -> Vector2:
	var hall: Node3D = HALL.instantiate()
	var nodes: Array[Node] = [hall]
	nodes.append_array(hall.find_children("*", "", true, false))
	var draught: float = NAN
	for node: Node in nodes:
		if "boat_draught_m" in node:
			draught = node.get("boat_draught_m")
	hall.free()
	assert_false(is_nan(draught), "a node of the hall has boat_draught_m")
	return Vector2(float(HallLayout.section("hall")["canal_bed_y"]) + draught, BALANCE.water_level_surge_m)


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
