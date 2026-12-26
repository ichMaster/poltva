extends GutTest
## The final look of the bell room: the model covers the solid blocks, matches them where the
## player walks and looks, and takes no room from the player.

const ROOM: PackedScene = preload("res://level/zones/zone_4_bell_room.tscn")
const BELL: PackedScene = preload("res://level/bell.tscn")

const INSIDE: AABB = AABB(Vector3(-0.3, 5.6, 23.5), Vector3(6.0, 5.0, 6.0))
const FLOOR_Y: float = 5.6
## Above this nobody can reach.
const REACH_Y: float = FLOOR_Y + 2.2
## So far may a thing stand out of a solid block that the player can walk along.
const MOST_OUT_M: float = 0.0505
const MOST_TRIANGLES: int = 150_000
## The lamp belongs to the package of the light.
const LAMP: PackedStringArray = ["LampRod", "LampShade"]

var _room: Zone
var _blocks: Array[Block] = []


func before_each() -> void:
	_room = add_child_autofree(ROOM.instantiate())
	_blocks.assign(_room.find_children("*", "Block", true, false).filter(
			func(block: Node) -> bool: return not LAMP.has(block.name)))


func test_no_block_of_the_grey_box_is_seen_and_each_sounds_like_its_model() -> void:
	assert_gt(_blocks.size(), 15)
	for block: Block in _blocks:
		assert_eq(block.kind, Block.Kind.HIDDEN, block.name)
		assert_ne(block.heard_as, Block.Kind.HIDDEN, "%s says what it sounds like" % block.name)
	var boards: Block = _room.find_child("Boards", true, false) as Block
	assert_true(boards.is_in_group(&"surface_wood"), "steps in the room sound on wood")


func test_every_surface_has_a_material_of_the_library() -> void:
	var surfaces: int = 0
	for model: MeshInstance3D in _models():
		for i: int in model.mesh.get_surface_count():
			var material: Material = model.get_active_material(i)
			surfaces += 1
			assert_true(material != null and material.resource_path.begins_with("res://materials/"),
					"%s, surface %d" % [model.name, i])
	assert_gt(surfaces, 10)


func test_it_stays_within_the_budget() -> void:
	var bell: Node3D = add_child_autofree(BELL.instantiate())
	var triangles: int = 0
	var models: Array[MeshInstance3D] = _models()
	models.append_array(_meshes_below(bell))
	for model: MeshInstance3D in models:
		triangles += int(model.mesh.get_faces().size() / 3.0)
	gut.p("%d triangles in %d meshes" % [triangles, models.size()])
	assert_between(triangles, 20_000, MOST_TRIANGLES)


## The feet stand on what is seen: the boards, the rug and the mat are at the height of the block.
func test_the_floor_is_seen_where_it_is_solid() -> void:
	var solid: Array[TriangleMesh] = _solid_models()
	var bad: PackedStringArray = PackedStringArray()
	for i: int in 23:
		for j: int in 23:
			var from: Vector3 = Vector3(lerpf(-0.2, 5.6, i / 22.0), FLOOR_Y + 0.4, lerpf(23.6, 29.4, j / 22.0))
			var y: float = from.y - _distance(solid, from, Vector3.DOWN)
			# Under the table stand her chest and her stool.
			if absf(y - FLOOR_Y) > 0.02 and not _is_over_the_way_of(from, ["TableTop"]):
				bad.append("x %.2f z %.2f: %.3f" % [from.x, from.z, y])
	assert_eq(bad.size(), 0, ", ".join(bad.slice(0, 5)))


## No hole in the model: whoever looks from within the room sees a surface in every direction,
## and never further away than the solid wall, but for bricks and boards that lie deeper.
func test_the_room_is_closed_all_around() -> void:
	var solid: Array[TriangleMesh] = _solid_models()
	var holes: PackedStringArray = PackedStringArray()
	for eye: Vector3 in [Vector3(2.7, 7.2, 24.4), Vector3(0.6, 7.2, 28.6), Vector3(4.4, 7.2, 25.2)] as Array[Vector3]:
		for i: int in 600:
			var height: float = 1.0 - 2.0 * (i + 0.5) / 600.0
			var around: float = i * 2.39996
			var way: Vector3 = Vector3(cos(around) * sqrt(1.0 - height ** 2), height, sin(around) * sqrt(1.0 - height ** 2))
			var place: Vector3 = eye + way * _distance(solid, eye, way)
			var is_doorway: bool = place.z < 23.51 and way.z < 0.0
			if not is_doorway and not INSIDE.grow(0.35).has_point(place):
				holes.append("from %s toward %s" % [eye, way.snappedf(0.01)])
	assert_eq(holes.size(), 0, ", ".join(holes.slice(0, 5)))


## The player is stopped by the blocks only. What the model has more than 5 cm away from them is
## out of reach above, or it would be walked through.
func test_nothing_stands_in_the_way_that_is_not_solid() -> void:
	var solids: Array[Rect2] = []
	for block: Block in _blocks:
		var box: AABB = block.bounds()
		if box.end.y > FLOOR_Y + 0.05 and box.position.y < FLOOR_Y + 1.7:
			solids.append(Rect2(box.position.x, box.position.z, box.size.x, box.size.z).grow(MOST_OUT_M))
	var bad: Dictionary[String, Vector3] = {}
	var seen: int = 0
	for model: MeshInstance3D in _models():
		for i: int in model.mesh.get_surface_count():
			for vertex: Vector3 in model.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX] as PackedVector3Array:
				var at: Vector3 = model.global_transform * vertex
				if at.y < FLOOR_Y + 0.05 or at.y > REACH_Y:
					continue
				seen += 1
				if not solids.any(func(solid: Rect2) -> bool: return solid.has_point(Vector2(at.x, at.z))):
					bad["%s, surface %d" % [model.name, i]] = at
	assert_gt(seen, 5000)
	assert_eq(bad.size(), 0, str(bad))


## A tube of matches lies in a corner. The model must not hide it.
func test_the_matches_are_in_plain_sight() -> void:
	var solid: Array[TriangleMesh] = _solid_models()
	var matches: Vector3 = Vector3(-0.02, FLOOR_Y + 0.05, 29.2)
	for eye: Vector3 in [Vector3(2.7, 7.2, 24.0), Vector3(2.0, 7.2, 27.0)] as Array[Vector3]:
		var way: Vector3 = matches - eye
		assert_gt(_distance(solid, eye, way.normalized()), way.length() - 0.02, "from %s" % eye)


## The meshes of the room without the bell and the lamp.
func _models() -> Array[MeshInstance3D]:
	return _meshes_below(_room).filter(
			func(model: MeshInstance3D) -> bool: return not _blocks_or_lamp(model))


func _blocks_or_lamp(model: MeshInstance3D) -> bool:
	var above: Node = model.get_parent()
	while above != null and above != _room:
		if above is Block or String(above.name).begins_with("Lamp") or above.name == "Lights":
			return true
		above = above.get_parent()
	return false


func _meshes_below(root: Node) -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	result.assign(root.find_children("*", "MeshInstance3D", true, false))
	return result


## The same meshes as triangles for rays. All of them stand without a turn or a shift, but for
## the supper, which has nothing to do with walls and floors.
func _solid_models() -> Array[TriangleMesh]:
	var result: Array[TriangleMesh] = []
	for model: MeshInstance3D in _models():
		if model.global_transform.is_equal_approx(Transform3D.IDENTITY):
			result.append(model.mesh.generate_triangle_mesh())
	assert_gt(result.size(), 5)
	return result


func _distance(solid: Array[TriangleMesh], from: Vector3, way: Vector3) -> float:
	var nearest: float = 1000.0
	for mesh: TriangleMesh in solid:
		var hit: Dictionary = mesh.intersect_ray(from, way)
		if not hit.is_empty():
			nearest = minf(nearest, from.distance_to(hit["position"] as Vector3))
	return nearest


func _is_over_the_way_of(at: Vector3, names: PackedStringArray) -> bool:
	return _blocks.any(func(block: Block) -> bool:
		var box: AABB = block.bounds().grow(0.05)
		return names.has(block.name) and at.x > box.position.x and at.x < box.end.x and at.z > box.position.z and at.z < box.end.z)
