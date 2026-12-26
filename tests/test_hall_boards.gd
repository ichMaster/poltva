extends GutTest
## The boards over the bad places of the hall: several places look like the one that hides the door
## to the upper walkway, nothing stands in a way, and the model keeps to its budget.

const MODEL: PackedScene = preload("res://models/hall_boards.glb")
const TRIANGLE_LIMIT: int = 20_000
const MATERIALS: Array[String] = ["wood", "wood_dark", "rust", "rope", "sailcloth", "laundry", "raincoat"]
const LEAST_PATCHES: int = 4
const HEADROOM: float = 2.1
## So far may boards stand out from the wall in front of the ends of the galleries.
const FLAT_M: float = 0.2

var _root: Node3D
var _faces: Dictionary[String, PackedVector3Array] = {}


func before_all() -> void:
	_root = MODEL.instantiate()
	add_child(_root)
	_faces = HallParts.faces(_root)


func after_all() -> void:
	_root.free()


func test_budget_and_materials() -> void:
	var count: int = 0
	for key: String in _faces:
		count += _faces[key].size() / 3
	gut.p("%d triangles, %d objects" % [count, _faces.size()])
	assert_between(count, 1, TRIANGLE_LIMIT)
	for node: Node in _root.find_children("*", "MeshInstance3D", true, false):
		var mesh: ArrayMesh = (node as MeshInstance3D).mesh
		for surface: int in mesh.get_surface_count():
			assert_has(MATERIALS, mesh.surface_get_material(surface).resource_name, node.name)
			assert_true(ResourceLoader.exists("res://materials/%s.tres" % mesh.surface_get_material(surface).resource_name))
			assert_true(mesh.surface_get_format(surface) & Mesh.ARRAY_FORMAT_COLOR != 0, "%s, surface %d" % [node.name, surface])


## Boards on the end walls away from the door, each place at least a metre wide and a metre high.
func test_the_boards_before_the_door_are_not_the_only_ones() -> void:
	var walls: Dictionary[String, AABB] = {}
	var half: float = float(HallLayout.section("hall")["length"]) * 0.5
	var door: Dictionary = HallLayout.section("openings")["upper_walkway"]
	for key: String in _faces:
		var corners: PackedVector3Array = _faces[key]
		for index: int in range(0, corners.size(), 3):
			var middle: Vector3 = (corners[index] + corners[index + 1] + corners[index + 2]) / 3.0
			if half - absf(middle.z) > FLAT_M or middle.y < 0.4:
				continue
			if middle.z < 0.0 and absf(middle.x - float(door["x"])) < 3.2 and middle.y > 5.0 and middle.y < 8.6:
				continue
			var cell: String = "%d %d %d" % [signf(middle.z), roundi(middle.x / 4.0), roundi(middle.y / 3.2)]
			walls[cell] = walls[cell].expand(middle) if walls.has(cell) else AABB(middle, Vector3.ZERO)
	var places: int = walls.values().filter(func(place: AABB) -> bool: return place.size.x > 1.0 and place.size.y > 1.0).size()
	gut.p(str(walls))
	assert_gte(places, LEAST_PATCHES)


func test_nothing_stands_in_a_way() -> void:
	var tiers: Dictionary = HallLayout.section("tiers")
	var end: float = tiers["end_z"]
	var ways: Dictionary[String, AABB] = {}
	for deck: float in tiers["deck_y"] as Array:
		for side: float in [-1.0, 1.0]:
			ways["gallery at %.1f, side %d" % [deck, int(side)]] = AABB(Vector3(-6.5 if side < 0.0 else 1.5, deck + 0.02, -end), Vector3(5.0, HEADROOM, 2.0 * end))
	var landing: Dictionary = HallLayout.section("landings")
	for side: float in [-1.0, 1.0]:
		var near: float = minf(side * 21.0, side * 21.9)
		ways["landing at end %d" % int(side)] = AABB(Vector3(float(landing["x"][0]) + 0.2, float(landing["y"]) + 0.02, near), Vector3(1.2, HEADROOM, 0.9))
		ways["quay at end %d" % int(side)] = AABB(Vector3(-9.0, 0.32, minf(side * 21.0, side * 22.45)), Vector3(18.0, HEADROOM, 1.45))
	for title: String in ways:
		for key: String in _faces:
			var corners: PackedVector3Array = _faces[key]
			var inside: Vector3 = Vector3.INF
			for corner: Vector3 in corners:
				if ways[title].has_point(corner):
					inside = corner
			assert_eq(inside, Vector3.INF, "%s: %s" % [title, key])
