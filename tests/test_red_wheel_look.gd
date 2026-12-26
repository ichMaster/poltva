extends GutTest
## The models of the red wheel and of what hangs on it: the bar and the wire that hold it, the one shaft
## to the three gates, and the gears and racks of the leaves. They are looked at in the places that the
## scenes give them, without the script that moves them. That one is tested in test_sluice_works.gd.

const PARTS: PackedScene = preload("res://models/sluice_works_gates.glb")
const WORKS: PackedScene = preload("res://models/sluice_works.glb")
const ZONE: PackedScene = preload("res://level/zones/zone_6_sluice.tscn")
const CONTROL: PackedScene = preload("res://level/gate_control.tscn")
const GATES: Array[String] = ["Drought", "Working", "Surge"]
## Along the shaft something of it has to be seen at every one of these steps.
const STEP_M: float = 0.03
## At a corner two cone wheels take up this much of both ways.
const CORNER_M: float = 0.07

var _parts: Node
var _zone: Node
var _triangles: Dictionary[Mesh, TriangleMesh] = {}


func before_all() -> void:
	# Not in the tree, so that nothing of the level runs.
	_parts = PARTS.instantiate()
	_zone = ZONE.instantiate()


func after_all() -> void:
	_parts.free()
	_zone.free()
	_triangles.clear()


func test_the_model_has_one_stand_with_its_wheel_and_no_plates() -> void:
	var names: Array[String] = []
	for view: Node in _parts.find_children("*", "MeshInstance3D", true, false):
		names.append(String(view.name))
	names.sort()
	assert_eq(names, ["HandWheel", "LeafDrought", "LeafSurge", "LeafWorking", "Pinion", "Spur", "Stand", "Wedge"] as Array[String])


## At a try the wheel gives way by the jerk of the script. There a spoke meets the bar.
func test_the_bar_leaves_the_wheel_the_play_of_its_jerk() -> void:
	var control: GateControl = autofree(CONTROL.instantiate())
	var wheel: Transform3D = (control.get_node("Wheel") as Node3D).transform
	var wedge: Mesh = _mesh("Wedge")
	for share: float in [0.0, 0.25, 0.5, 0.75, 1.0]:
		var turned: Transform3D = wheel.rotated_local(Vector3.BACK, deg_to_rad(control.jerk_deg) * share)
		assert_eq(_crossings(wedge, Transform3D.IDENTITY, _mesh("HandWheel"), turned), 0, "free at %.2f of the jerk" % share)
	var beyond: Transform3D = wheel.rotated_local(Vector3.BACK, deg_to_rad(control.jerk_deg + 2.0))
	assert_gt(_crossings(wedge, Transform3D.IDENTITY, _mesh("HandWheel"), beyond), 0, "and no farther")


func test_the_bar_goes_through_the_wheel_and_is_tied_to_the_stand() -> void:
	var control: GateControl = autofree(CONTROL.instantiate())
	var hub: Vector3 = (control.get_node("Wheel") as Node3D).position
	var wedge: Mesh = _mesh("Wedge")
	var low: Vector3 = Vector3(0.0, INF, 0.0)
	var high: Vector3 = Vector3(0.0, -INF, 0.0)
	for corner: Vector3 in wedge.get_faces():
		low = corner if corner.y < low.y else low
		high = corner if corner.y > high.y else high
	assert_lt(low.z, hub.z - 0.03, "below it ends behind the wheel")
	assert_gt(high.z, hub.z + 0.1, "above before it")
	var rim_m: float = _mesh("HandWheel").get_aabb().size.x * 0.5
	assert_gt(high.y, hub.y + rim_m, "and over the rim")
	# The lower end touches the column.
	var stand: Mesh = _mesh("Stand")
	assert_lt(_first_in(stand, low, low + Vector3.FORWARD * 0.1), 0.05, "it leans on the stand")
	# Wire is on all sides of the column, a little above the end of the bar.
	var sides: Dictionary[Vector2, bool] = {}
	for corner: Vector3 in wedge.get_faces():
		if absf(corner.y - low.y - 0.04) < 0.03:
			for side: Vector2 in [Vector2.LEFT, Vector2.RIGHT, Vector2.UP, Vector2.DOWN]:
				if Vector2(corner.x, corner.z).dot(side) > 0.05:
					sides[side] = true
	assert_eq(sides.size(), 4, "wire goes round the column")


## From the hand wheel to the farthest gear there is no gap in it, except for the cone wheels at the corners.
func test_one_shaft_leads_from_the_wheel_to_all_gates() -> void:
	var stand: Vector3 = _place("Props/Controls").origin + (_zone.get_node("Props/Controls").get_child(0) as Node3D).position
	var pier: AABB = _bounds("Props/Gates/PierPlatform")
	var axle: Vector3 = _place("Props/Gates/GearSurge").origin + (_parts.get_node("Spur") as Node3D).position
	var at_edge: Vector3 = Vector3(_bounds("Floor/Platform").position.x, stand.y, stand.z)
	var below: Vector3 = at_edge + Vector3(-0.1, -0.06, 0.0)
	# It rises before the pier and goes over it in one plane.
	var x: float = pier.get_center().x - 0.03
	var z: float = pier.end.z + 0.075
	var runs: Dictionary[String, int] = {
		"from the stand to the edge": _gaps(stand + Vector3.LEFT * 0.1, at_edge, Vector3.UP),
		"along the edge": _gaps(below + Vector3.FORWARD * CORNER_M, Vector3(below.x, below.y, z + CORNER_M), Vector3.RIGHT),
		"up beside the pier": _gaps(Vector3(x, stand.y + 0.12, z), Vector3(x, axle.y - CORNER_M, z), Vector3.RIGHT),
		"over the pier": _gaps(Vector3(x, axle.y, z - CORNER_M), Vector3(x, axle.y, axle.z + CORNER_M), Vector3.UP),
		"over the gates": _gaps(
			Vector3(x - CORNER_M, axle.y, axle.z), Vector3(_place("Props/Gates/GearDrought").origin.x, axle.y, axle.z), Vector3.UP),
	}
	for title: String in runs:
		assert_eq(runs[title], 0, title)


## The racks are made for the place of the leaves in the scene. If a leaf is put higher or lower there,
## the models have to be built again.
func test_the_teeth_of_every_gate_fit_into_each_other() -> void:
	for gate: String in GATES:
		var gear: Transform3D = _place("Props/Gates/Gear" + gate)
		var leaf: Transform3D = _place("Props/Gates/Leaf" + gate)
		var pinion: Transform3D = gear * (_parts.get_node("Pinion") as Node3D).transform
		var spur: Transform3D = gear * (_parts.get_node("Spur") as Node3D).transform
		assert_eq(_crossings(_mesh("Pinion"), pinion, _mesh("Leaf" + gate), leaf), 0, gate + ": the small wheel and the rack")
		assert_eq(_crossings(_mesh("Pinion"), pinion, _mesh("Spur"), spur), 0, gate + ": the small wheel and the big one")
		# They hold each other: moved apart by the height of a tooth they would not overlap any more.
		var small: AABB = pinion * _mesh("Pinion").get_aabb()
		assert_true(small.intersects(leaf * _mesh("Leaf" + gate).get_aabb()), gate + ": the rack is reached")
		assert_true(small.intersects(spur * _mesh("Spur").get_aabb()), gate + ": the big wheel is reached")


# Tools of this test


func _mesh(part: String) -> Mesh:
	return (_parts.get_node(part) as MeshInstance3D).mesh


## The place of a node of the zone, which is not in the tree.
func _place(path: String) -> Transform3D:
	var node: Node = _zone.get_node(path)
	var result: Transform3D = Transform3D.IDENTITY
	while node is Node3D and node != _zone:
		result = (node as Node3D).transform * result
		node = node.get_parent()
	return result


func _bounds(path: String) -> AABB:
	var size: Vector3 = (_zone.get_node(path) as Block).size
	return _place(path) * AABB(-size * 0.5, size)


## At how many steps of a straight way there is nothing of the works on a short line across it.
func _gaps(from: Vector3, to: Vector3, across: Vector3) -> int:
	var works: Node = autofree(WORKS.instantiate())
	var frame: Array[Node] = works.find_children("Frame*", "MeshInstance3D", true, false)
	assert_gt(frame.size(), 0)
	var missing: int = 0
	var steps: int = ceili(from.distance_to(to) / STEP_M)
	for step: int in steps + 1:
		var at: Vector3 = from.lerp(to, float(step) / steps)
		var is_seen: bool = false
		for view: MeshInstance3D in frame:
			for way: float in [1.0, -1.0]:
				var reach: Vector3 = across * 0.08 * way
				is_seen = is_seen or _first_in(view.mesh, at + reach, at - reach) < INF
		missing += int(not is_seen)
	return missing


## How often an edge of one mesh goes through a face of the other.
func _crossings(one: Mesh, place_of_one: Transform3D, other: Mesh, place_of_other: Transform3D) -> int:
	return _edges_through(one, place_of_other.affine_inverse() * place_of_one, other) \
			+ _edges_through(other, place_of_one.affine_inverse() * place_of_other, one)


func _edges_through(edges: Mesh, to_faces: Transform3D, faces: Mesh) -> int:
	var found: int = 0
	var near: AABB = faces.get_aabb()
	var corners: PackedVector3Array = to_faces * edges.get_faces()
	for index: int in corners.size():
		var from: Vector3 = corners[index]
		var to: Vector3 = corners[index + 1 if index % 3 < 2 else index - 2]
		if near.intersects_segment(from, to) and _first_in(faces, from, to) < INF:
			found += 1
	return found


func _first_in(mesh: Mesh, from: Vector3, to: Vector3) -> float:
	if not _triangles.has(mesh):
		_triangles[mesh] = mesh.generate_triangle_mesh()
	var hit: Dictionary = _triangles[mesh].intersect_segment(from, to)
	return INF if hit.is_empty() else from.distance_to(hit["position"] as Vector3)
