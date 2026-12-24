extends GutTest
## The hanging tiers: heights, free space for people and homes, chains, budget and materials.

const MODEL: PackedScene = preload("res://models/hall_tiers.glb")
const MATERIALS: Array[String] = [
	"brick", "stone", "silt", "wood", "wood_dark", "iron", "chain", "sailcloth", "raincoat",
	"laundry", "rope", "paint", "cress", "lamp_glass", "lamp_metal", "coat", "skin", "darkness",
]
const MAX_TRIANGLES: int = 150000
## Each surface is a draw call. Without the division for the lamps, see HallParts, there are 60.
const MAX_SURFACES: int = 210
## Boards differ in height by a few centimetres.
const DECK_TOLERANCE: float = 0.05
const HEADROOM: float = 2.1

var _model: Node3D
var _faces: Dictionary[String, PackedVector3Array] = {}
var _all: TriangleMesh
var _decks: TriangleMesh
var _heights: Array[float] = []


func before_all() -> void:
	_model = MODEL.instantiate()
	var every_face: PackedVector3Array = []
	var deck_faces: PackedVector3Array = []
	add_child(_model)
	_faces = HallParts.faces(_model)
	for mesh_name: String in _faces:
		every_face.append_array(_faces[mesh_name])
		if mesh_name.begins_with("Tier"):
			deck_faces.append_array(_faces[mesh_name])
	_all = TriangleMesh.new()
	_all.create_from_faces(every_face)
	_decks = TriangleMesh.new()
	_decks.create_from_faces(deck_faces)
	for height: float in HallLayout.section("tiers")["deck_y"]:
		_heights.append(height)


func after_all() -> void:
	_model.free()


func _meshes() -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	for node: Node in _model.find_children("*", "MeshInstance3D", true, false):
		result.append(node as MeshInstance3D)
	return result


## Height of the first surface below a point, or NAN if there is none down to the given depth.
func _floor_below(mesh: TriangleMesh, x: float, from_y: float, z: float, depth: float) -> float:
	var from: Vector3 = Vector3(x, from_y, z)
	var hit: Dictionary = mesh.intersect_segment(from, from + Vector3.DOWN * depth)
	return NAN if hit.is_empty() else (hit["position"] as Vector3).y


## Triangles whose bounds reach into a box, as "mesh at point". Every piece runs close to an
## axis, so bounds are precise enough.
func _intruders(box: AABB) -> Array[String]:
	var result: Array[String] = []
	for mesh_name: String in _faces:
		var faces: PackedVector3Array = _faces[mesh_name]
		for i: int in range(0, faces.size(), 3):
			var bounds: AABB = AABB(faces[i], Vector3.ZERO).expand(faces[i + 1]).expand(faces[i + 2])
			if bounds.intersects(box):
				result.append("%s at %s" % [mesh_name, bounds.get_center()])
	return result


func _box(from: Vector3, to: Vector3) -> AABB:
	return AABB(from, to - from).abs()


func test_deck_tops_are_at_their_heights() -> void:
	for index: int in _heights.size():
		var tier: String = "Tier%d" % (index + 1)
		assert_true(_faces.has(tier), "%s exists" % tier)
		for instance: MeshInstance3D in _meshes():
			if instance.name == tier or instance.name.begins_with(tier + "_"):
				var top: float = instance.get_aabb().end.y
				assert_almost_eq(top, _heights[index], DECK_TOLERANCE, "top of %s" % instance.name)


func test_walkers_have_a_floor_under_them() -> void:
	for height: float in _heights:
		var samples: int = 0
		var missing: int = 0
		for side: int in [-1, 1]:
			for x: float in [2.0, 2.4, 2.9, 3.4]:
				for step: int in 416:
					var z: float = -20.8 + step * 0.1
					samples += 1
					var y: float = _floor_below(_decks, side * x, height + 1.0, z, 1.0 + 0.1)
					if is_nan(y):
						missing += 1
					elif absf(y - height) > DECK_TOLERANCE:
						fail_test("board at %.2f instead of %.2f" % [y, height])
		assert_lt(float(missing) / samples, 0.08, "share of gaps in the deck at %.1f" % height)


func test_canal_is_open_through_all_tiers() -> void:
	var tiers: Dictionary = HallLayout.section("tiers")
	var bridges: Array = tiers["bridge_z"]
	var reach: float = float(tiers["bridge_width"]) / 2.0 + 0.2
	for step: int in 81:
		var z: float = -20.0 + step * 0.5
		var over_bridge: bool = bridges.any(func(b: float) -> bool: return absf(z - b) < reach)
		for x: float in [-1.35, -0.7, 0.0, 0.7, 1.35]:
			var y: float = _floor_below(_all, x, 13.0, z, 12.0)
			if over_bridge:
				continue
			assert_true(is_nan(y), "open above the canal at x %.2f, z %.1f" % [x, z])


func test_bridges_join_the_galleries() -> void:
	for height: float in _heights:
		for z: float in HallLayout.section("tiers")["bridge_z"]:
			var found: int = 0
			for step: int in 31:
				var y: float = _floor_below(_decks, -1.5 + step * 0.1, height + 1.0, z, 1.1)
				found += int(not is_nan(y) and absf(y - height) <= DECK_TOLERANCE)
			assert_gt(found, 26, "bridge at height %.1f, z %.1f" % [height, z])


func test_walking_lane_is_clear() -> void:
	var tiers: Dictionary = HallLayout.section("tiers")
	var lane: Array = tiers["walkway_x"]
	var end: float = tiers["end_z"]
	for height: float in _heights:
		var low: float = height + DECK_TOLERANCE
		for side: int in [-1, 1]:
			var found: Array[String] = _intruders(_box(
				Vector3(side * float(lane[0]), low, -end), Vector3(side * float(lane[1]), height + HEADROOM, end)))
			assert_eq(found, [] as Array[String], "lane at %.1f, side %d" % [height, side])
		for z: float in tiers["bridge_z"]:
			var found: Array[String] = _intruders(_box(
				Vector3(-1.6, low, z - 0.65), Vector3(1.6, height + HEADROOM, z + 0.65)))
			assert_eq(found, [] as Array[String], "bridge at %.1f, z %.1f" % [height, z])


## Ladders and winches keep to z 19..21 at both ends and, on the left, to -1.5..1.5.
func test_strip_for_homes_is_free() -> void:
	var homes: Array = HallLayout.section("tiers")["homes_x"]
	for height: float in _heights:
		for side: int in [-1, 1]:
			var stretches: Array = [[-19.0, 19.0]] if side > 0 else [[-19.0, -1.5], [1.5, 19.0]]
			for stretch: Array in stretches:
				var found: Array[String] = _intruders(_box(
					Vector3(side * float(homes[0]), height + DECK_TOLERANCE, stretch[0]),
					Vector3(side * float(homes[1]), height + HEADROOM, stretch[1])))
				assert_eq(found, [] as Array[String], "homes at %.1f, side %d" % [height, side])


func test_decks_open_above_the_stairs() -> void:
	var stairs: Array = [[2, 1, 19.9], [2, -1, -19.9], [2, -1, 0.8], [3, 1, -19.9], [3, -1, 19.9], [3, -1, -0.8]]
	for entry: Array in stairs:
		var height: float = _heights[int(entry[0]) - 1]
		for dz: float in [-0.4, 0.0, 0.4]:
			for x: float in [4.6, 4.875, 5.15]:
				var z: float = float(entry[2]) + dz
				var y: float = _floor_below(_decks, int(entry[1]) * x, height + 0.5, z, 0.7)
				assert_true(is_nan(y), "opening in tier %d at z %.1f" % [entry[0], z])
		var below: Array[String] = _intruders(_box(
			Vector3(int(entry[1]) * 4.6, height - 3.0, float(entry[2]) - 0.6),
			Vector3(int(entry[1]) * 5.1, height - 0.1, float(entry[2]) + 0.6)))
		assert_gt(below.size(), 0, "stair under the opening in tier %d" % entry[0])


func test_chains_run_from_the_lowest_deck_to_the_vault() -> void:
	var hall: Dictionary = HallLayout.section("hall")
	var spring: float = hall["vault_spring_y"]
	var rise: float = float(hall["vault_apex_y"]) - spring
	var columns: Array[Vector2] = []
	var points: Array[PackedFloat32Array] = []
	for mesh_name: String in _faces:
		if not mesh_name.begins_with("Chains"):
			continue
		for vertex: Vector3 in _faces[mesh_name]:
			var place: Vector2 = Vector2(vertex.x, vertex.z)
			var index: int = columns.find_custom(
				func(c: Vector2) -> bool: return c.distance_squared_to(place) < 0.1)
			if index < 0:
				index = columns.size()
				columns.append(place)
				points.append(PackedFloat32Array())
			points[index].append(vertex.y)
	assert_gt(columns.size(), 20, "number of chains")
	for index: int in columns.size():
		var x: float = columns[index].x
		var vault: float = spring + rise * sqrt(1.0 - pow(x / (float(hall["width"]) / 2.0), 2.0))
		var heights: PackedFloat32Array = points[index]
		heights.sort()
		var label: String = "chain at x %.1f, z %.1f" % [x, columns[index].y]
		assert_almost_eq(heights[0], _heights[0], 0.15, "%s reaches the lowest deck" % label)
		assert_almost_eq(heights[-1], vault, 0.15, "%s reaches the vault" % label)
		var widest: float = 0.0
		for i: int in range(1, heights.size()):
			widest = maxf(widest, heights[i] - heights[i - 1])
		assert_lt(widest, 0.5, "%s is broken only by the beams it carries" % label)


func test_timber_keeps_clear_of_the_lamps() -> void:
	var lamps: Dictionary = HallLayout.section("lamps")
	for group: String in ["under_tier_2", "under_tier_3"]:
		for values: Array in lamps[group]:
			var lamp: Vector3 = HallLayout.vector(values)
			var found: Array[String] = _intruders(AABB(lamp, Vector3.ZERO).grow(0.2))
			found = found.filter(func(text: String) -> bool: return not text.begins_with("Iron"))
			assert_eq(found, [] as Array[String], "around the lamp at %s" % lamp)


func test_footbridge_crosses_the_canal() -> void:
	var bridge: Dictionary = HallLayout.section("end_bridge")
	var found: int = 0
	for step: int in 59:
		var y: float = _floor_below(_all, -2.9 + step * 0.1, 1.4, float(bridge["z"]), 2.0)
		found += int(not is_nan(y) and absf(y - float(bridge["y"])) <= DECK_TOLERANCE)
	assert_gt(found, 50, "boards across the canal")


func test_triangles_and_draw_calls_stay_in_the_budget() -> void:
	var triangles: int = 0
	var surfaces: int = 0
	for mesh_name: String in _faces:
		triangles += _faces[mesh_name].size() / 3
	for instance: MeshInstance3D in _meshes():
		surfaces += instance.mesh.get_surface_count()
	gut.p("%d triangles, %d surfaces" % [triangles, surfaces])
	assert_lte(triangles, MAX_TRIANGLES)
	assert_lte(surfaces, MAX_SURFACES)


func test_materials_and_tones() -> void:
	for instance: MeshInstance3D in _meshes():
		for surface: int in instance.mesh.get_surface_count():
			var material: Material = instance.mesh.surface_get_material(surface)
			assert_has(MATERIALS, material.resource_name, instance.name)
			var colors: Variant = instance.mesh.surface_get_arrays(surface)[Mesh.ARRAY_COLOR]
			assert_true(colors is PackedColorArray, "%s has a tone per vertex" % instance.name)
