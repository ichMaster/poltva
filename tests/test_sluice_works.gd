extends GutTest
## The look of the machinery of the sluice hall: gates, controls, dam, gangway, bell cable and rails.
## The solid blocks are what stops the player and they stay as they were, so the models have to
## keep to them, also while they move. What the machinery does is in test_zone_6.gd and
## test_choice.gd.

const ZONE: PackedScene = preload("res://level/zones/zone_6_sluice.tscn")
const BALANCE: Balance = preload("res://data/balance.tres")
const GREY_BOX: Shader = preload("res://level/blocks/block.gdshader")
const MATERIALS: String = "res://materials/"
const MODELS: PackedStringArray = [
	"sluice_works", "sluice_works_gates", "sluice_works_dam", "sluice_works_gangway", "sluice_works_pull",
]
const TICK_S: float = 1.0 / 60.0
## Everything of the machinery in the zone. The building has nearly as many, and both together
## about 150,000 in view.
const MOST_TRIANGLES: int = 65000
const MOST_SURFACES: int = 110
## Half the width of the hole for the cables in the plate at the vault.
const CABLE_HOLE_M: float = 0.062
const GANGWAY_Z: float = -94.85
## From the choice until the last piece of the gangway is in the water.
const BREAKS_S: float = 5.5
const PLATFORM_Y: float = 3.0
## Higher things are over the head of whoever walks there.
const HEAD_M: float = 2.2

var _zone: Zone
var _triangles: Dictionary[Mesh, TriangleMesh] = {}


func before_each() -> void:
	WaterSystem.set_physics_process(false)
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	_zone = add_child_autofree(ZONE.instantiate())
	await wait_physics_frames(2)


func after_each() -> void:
	_triangles.clear()
	QuestState.start_level(Transform3D.IDENTITY)
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	WaterSystem.set_physics_process(true)


# The gates


func test_the_model_of_a_leaf_is_where_the_solid_leaf_is() -> void:
	for control: GateControl in _controls():
		_assert_covers(control.leaf, Vector3.BACK, 0.05, 1.0, "at rest")
	WaterSystem.request_state(WaterSystem.State.SURGE)
	_run(BALANCE.gate_move_s * 0.5)
	for control: GateControl in _controls():
		_assert_covers(control.leaf, Vector3.BACK, 0.05, 1.0, "on its way")
	WaterSystem.set_state_immediately(WaterSystem.State.DROUGHT)
	for control: GateControl in _controls():
		_assert_covers(control.leaf, Vector3.BACK, 0.05, 1.0, "put at once")


## The teeth of the small wheel hold those of the rack, so the wheel cannot slip.
func test_the_gears_turn_as_far_as_the_rack_moves() -> void:
	var control: GateControl = _control(WaterSystem.State.SURGE)
	var pinion: Node3D = control.gear.get_node("Pinion")
	var spur: Node3D = control.gear.get_node("Spur")
	var other: Node3D = _control(WaterSystem.State.DROUGHT).gear.get_node("Pinion")
	var before_y: float = control.leaf.position.y
	var stood_at: float = _angle_of(other)
	var at_rack: Vector3 = Vector3.BACK * GateControl.PINION_RADIUS_M
	var on_wheel: Vector3 = pinion.transform.affine_inverse() * (pinion.transform.origin + at_rack)
	WaterSystem.request_state(WaterSystem.State.SURGE)
	_run(0.1)
	var rose_m: float = control.leaf.position.y - before_y
	assert_gt(rose_m, 0.005, "the leaf rises")
	var moved: Vector3 = pinion.transform * on_wheel - pinion.transform.origin - at_rack
	assert_almost_eq(moved.y, rose_m, 0.004, "the wheel goes along with the rack")
	_run(BALANCE.gate_move_s + 0.5)
	assert_almost_eq(control.leaf.position.y - before_y, control.leaf_lift_m, 0.001, "it is up")
	var turned: float = control.leaf_lift_m / GateControl.PINION_RADIUS_M
	assert_lt(absf(angle_difference(_angle_of(pinion), -turned)), 0.01, "the small wheel has turned with it")
	turned *= float(GateControl.PINION_TEETH) / GateControl.SPUR_TEETH
	assert_lt(absf(angle_difference(_angle_of(spur), turned)), 0.01, "the big one less, and the other way")
	assert_eq(_angle_of(other), stood_at, "the wheel of a leaf that stands does not turn")


func test_the_plates_are_plain_to_read() -> void:
	var shares: Array[float] = []
	for control: GateControl in _controls():
		var on_leaf: Array[Node] = control.leaf.find_children("Plate", "Node3D", true, false)
		var on_stand: Array[Node] = control.find_children("Plate", "Node3D", true, false)
		assert_eq([on_leaf.size(), on_stand.size()], [1, 1], "one on the leaf and one at the wheel")
		var gauges: Array[Mesh] = []
		for plate: Node in on_leaf + on_stand:
			var water: MeshInstance3D = plate.get_child(0)
			var gauge: MeshInstance3D = plate.get_child(1)
			gauges.append(gauge.mesh)
			# Nothing of the board covers the water: the marks and waves on it are thin.
			var covered: int = 0
			var half: Vector3 = (water.mesh as BoxMesh).size * 0.5
			var front: float = water.position.z + half.z
			for step: int in 60:
				var x: float = lerpf(-half.x, half.x, fposmod(step * 0.618, 1.0)) * 0.94
				var y: float = water.position.y + lerpf(-half.y, half.y, (step + 0.5) / 60.0)
				covered += int(_first_in(gauge.mesh, Vector3(x, y, 0.2), Vector3(x, y, front + 0.001)) < INF)
			assert_lt(covered, 24, "%s: the water is seen" % control.name)
			shares.append((water.mesh as BoxMesh).size.y / GateControl.PLATE_SIZE.y)
		assert_same(gauges[0], gauges[1], "both say the same")
	shares.sort()
	assert_gt(shares[2] - shares[0], 0.15, "three levels far enough apart")
	assert_gt(shares[4] - shares[2], 0.15)
	var board: float = GateControl.ENAMEL.albedo_color.get_luminance()
	assert_gt(board, GateControl.WATER_COLOR.get_luminance() * 1.5, "light board, dark water")


# Everything


func test_nothing_looks_like_the_grey_box() -> void:
	var grey: PackedStringArray = PackedStringArray()
	for view: MeshInstance3D in _views():
		for surface: int in view.mesh.get_surface_count():
			var material: ShaderMaterial = view.get_active_material(surface) as ShaderMaterial
			if material != null and material.shader == GREY_BOX:
				grey.append(String(_zone.get_path_to(view)))
	assert_eq(grey.size(), 0, ", ".join(grey))


func test_every_slot_of_the_models_has_its_material() -> void:
	for title: String in MODELS:
		var root: Node = autofree((load("res://models/%s.glb" % title) as PackedScene).instantiate())
		var views: Array[Node] = root.find_children("*", "MeshInstance3D", true, false)
		assert_gt(views.size(), 0, title)
		for view: MeshInstance3D in views:
			for surface: int in view.mesh.get_surface_count():
				var slot: String = view.mesh.surface_get_material(surface).resource_name
				assert_true(ResourceLoader.exists(MATERIALS + slot + ".tres"), "%s: %s" % [title, slot])


func test_the_works_leave_room_in_the_budget() -> void:
	var triangles: int = 0
	var surfaces: int = 0
	for view: MeshInstance3D in _views():
		surfaces += view.mesh.get_surface_count()
		triangles += view.mesh.get_faces().size() / 3
	assert_lt(triangles, MOST_TRIANGLES)
	assert_lt(surfaces, MOST_SURFACES)
	gut.p("%d triangles in %d surfaces" % [triangles, surfaces])


## The blocks are not drawn, so without a model before them there would be a wall of air.
func test_what_is_solid_is_seen() -> void:
	var gates: Node = _zone.get_node("Props/Gates")
	for title: String in ["PierLeft", "PierRight", "PierPlatform", "Beam"]:
		_assert_covers(gates.get_node(title) as Block, Vector3.BACK, 0.05, 1.0, "front")
	_assert_covers(gates.get_node("PierLeft") as Block, Vector3.RIGHT, 0.08, 0.95, "side")
	_assert_covers(gates.get_node("PierPlatform") as Block, Vector3.UP, 0.05, 1.0, "top")
	for number: int in range(1, 8):
		# Sandbags and stones are round, and timbers lean on them.
		_assert_covers(_dam().get_node("Stone%d" % number) as Block, Vector3.BACK, 0.17, 0.85, "front")
	for rail: Node in _zone.get_node("Props").get_children():
		if rail is Block and rail.name.begins_with("RailTop"):
			var long: Block = rail
			var found: int = 0
			for step: int in 20:
				var at: Vector3 = long.bounds().get_center() + Vector3.BACK * long.size.z * ((step + 0.5) / 20.0 - 0.5)
				found += int(_first_seen(at + Vector3.UP * 0.12, at + Vector3.DOWN * 0.12) < INF)
			assert_gt(found, 16, "%s is a pipe that is seen" % rail.name)


## What stands out from the solids must not be in the way of a body or of the eyes.
func test_nothing_stands_in_the_way_without_being_solid() -> void:
	var wrong: Dictionary[StringName, Vector3] = {}
	var works: Node = _zone.get_node("Props/Works")
	for view: MeshInstance3D in works.find_children("*", "MeshInstance3D", true, false):
		for corner: Vector3 in view.mesh.get_faces():
			var place: Vector3 = view.global_transform * corner
			var over: float = place.y - PLATFORM_Y
			var on_platform: bool = place.x > 3.35 and over > 0.05 and over < HEAD_M
			var on_gangway: bool = absf(place.z - GANGWAY_Z) < 0.38 and place.x > -7.3 and place.x < 2.9 \
					and over > 0.05 and over < HEAD_M
			if (on_platform or on_gangway) and not _is_at_solid(place, 0.06) and not _is_over_solid(place):
				wrong[view.name] = place.snappedf(0.01)
	assert_eq(wrong.size(), 0, str(wrong))


# The dam, the gangway and the cable


## They appear when they begin to fall, so the stones have to be before them in that moment.
func test_the_fragments_are_hidden_in_the_whole_dam() -> void:
	for title: String in ["Fragment1", "Fragment2"]:
		var fragment: MeshInstance3D = _dam().get_node(title)
		assert_gt(fragment.mesh.get_surface_count(), 0, title)
		assert_false(fragment.visible, title + " is not drawn in the whole dam")
		var place: Vector3 = fragment.global_position
		var from: Vector3 = place + Vector3.BACK * 3.0
		var seen_at: float = 3.0 - _first_seen(from, place, fragment)
		assert_gt(seen_at, fragment.get_aabb().size.z * 0.5 - 0.06, title + ": something is before it")


## The building has whole brickwork behind the dam, so the torn part lies before it, and only the
## stones hide it in the moment of the crack.
func test_the_crack_tears_a_hole_into_the_wall() -> void:
	var dam: Dam = _dam()
	var hole: MeshInstance3D = dam.get_node(Dam.HOLE)
	assert_false(hole.is_visible_in_tree(), "the dam is whole")
	var beside: Dictionary[Vector3, bool] = {}
	for corner: Vector3 in hole.mesh.get_faces():
		var covered: bool = false
		for number: int in range(4, 8):
			var bounds: AABB = (dam.get_node("Stone%d" % number) as Block).bounds()
			covered = covered or bounds.has_point(Vector3(corner.x, corner.y, bounds.get_center().z))
		if not covered:
			beside[corner.snappedf(0.01)] = true
	assert_eq(beside.size(), 0, "behind the stones: %s" % [beside.keys()])
	QuestState.begin_stage(QuestState.LAST_STAGE)
	dam._physics_process(Dam.CRACK_S)
	assert_true(hole.is_visible_in_tree(), "the dam is broken")
	for title: String in ["Fragment1", "Fragment2"]:
		assert_true((dam.get_node(title) as Node3D).is_visible_in_tree(), title + " has broken off")
	var others: Array[MeshInstance3D] = _building()
	for view: MeshInstance3D in _views():
		if view != hole and view.name not in [&"Jet", &"Foam"]:
			others.append(view)
	for x: float in [-1.5, 0.0, 1.5]:
		var from: Vector3 = Vector3(x, dam.hole.y, dam.hole.z + 0.3)
		var to: Vector3 = from + Vector3.FORWARD
		var at: float = _first_in(hole.mesh, from, to)
		assert_lt(at, 1.0, "the hole at %.1f" % x)
		assert_gt(_first_of(others, from, to), at, "nothing before it at %.1f" % x)


func test_the_water_of_the_dam_costs_nothing_until_it_runs() -> void:
	var dam: Dam = _dam()
	assert_false(dam.is_processing())
	assert_false((dam.get_node("Jet") as Node3D).visible)
	assert_false((dam.get_node("Foam") as Node3D).is_visible_in_tree())
	QuestState.begin_stage(QuestState.LAST_STAGE)
	dam._physics_process(Dam.CRACK_S)
	assert_true(dam.is_processing())
	var streaks: ShaderMaterial = (dam.get_node("Jet") as MeshInstance3D).material_override
	dam._process(TICK_S)
	var before: float = streaks.get_shader_parameter(&"flow")
	dam._process(1.0)
	assert_almost_eq(float(streaks.get_shader_parameter(&"flow")) - before, dam.streaks_m_s, 0.001, "it runs down")
	for title: String in ["Drops", "Mist"]:
		var many: MultiMeshInstance3D = dam.get_node("Foam/" + title)
		assert_gt(many.multimesh.instance_count, 0, title)
		assert_true(many.is_visible_in_tree(), title)


## The cable of the bell is one line: along the gangway, up, over the pulleys and through the hole
## that the building has for it in the vault. The one of the handle goes through the same hole.
func test_the_bell_cable_has_no_gap() -> void:
	var over_channel: AABB = _bounds(_zone.get_node("Props/Gangway") as Node3D, "Cable")
	var run: AABB = _bounds(_zone.get_node("Props/BellPull/Run") as Node3D)
	assert_almost_eq(over_channel.end.x, run.position.x, 0.12, "along x")
	assert_almost_eq(over_channel.get_center().y, run.position.y, 0.12, "in height")
	assert_almost_eq(over_channel.get_center().z, run.position.z, 0.12, "along the channel")
	var pull: Node3D = _zone.get_node("Props/BellPull")
	var vault_y: float = _vault_over(pull.global_position)
	for part: String in ["Run", "Hanging"]:
		var above: int = 0
		var aside_m: float = 0.0
		for view: MeshInstance3D in pull.get_node(part).find_children("*", "MeshInstance3D", true, false):
			for corner: Vector3 in view.mesh.get_faces():
				var place: Vector3 = view.global_transform * corner - pull.global_position
				if place.y + pull.global_position.y > vault_y:
					above += 1
					aside_m = maxf(aside_m, Vector2(place.x, place.z).length())
		assert_gt(above, 0, part + " goes into the vault")
		assert_lt(aside_m, CABLE_HOLE_M, part + " goes through the hole")
	for x_z: Vector2 in [Vector2(CABLE_HOLE_M, 0.0), Vector2(0.0, CABLE_HOLE_M)]:
		var beside: Vector3 = pull.global_position + Vector3(x_z.x, 0.0, x_z.y) * 1.5
		assert_lt(_vault_over(beside), vault_y, "the plate of the building is around the hole")


## The splintered wood hangs where the planks have been, so it must not be seen through them.
func test_the_broken_end_of_the_gangway_shows_when_the_planks_before_it_fall() -> void:
	var gangway: Gangway = _zone.get_node("Props/Gangway")
	var broken_end: Node3D = gangway.find_child("TornDeck", true, false)
	var planks: Node3D = gangway.get_node("Channel1")
	var rests_at: float = planks.position.y
	assert_false(broken_end.is_visible_in_tree(), "the gangway is whole")
	QuestState.begin_stage(QuestState.LAST_STAGE)
	assert_true(QuestState.choose(QuestState.SILENCE))
	var too_early: int = 0
	for tick: int in roundi(BREAKS_S / TICK_S):
		gangway._physics_process(TICK_S)
		too_early += int(planks.position.y == rests_at and broken_end.is_visible_in_tree())
	assert_true(gangway.is_broken())
	assert_lt(planks.position.y, rests_at - 1.0, "the planks have fallen")
	assert_eq(too_early, 0, "not before that")
	assert_true(broken_end.is_visible_in_tree(), "and then it is seen")


# Tools of this test


func _controls() -> Array[GateControl]:
	var result: Array[GateControl] = []
	result.assign(_zone.get_node("Props/Controls").get_children())
	return result


func _control(state: WaterSystem.State) -> GateControl:
	for control: GateControl in _controls():
		if control.state == state:
			return control
	return null


func _dam() -> Dam:
	return _zone.get_node("Props/Dam")


## How far a gear wheel is turned around its axle.
func _angle_of(wheel: Node3D) -> float:
	return Vector3.BACK.signed_angle_to(wheel.basis.z, Vector3.RIGHT)


func _run(seconds: float) -> void:
	for tick: int in roundi(seconds / TICK_S):
		WaterSystem.advance(TICK_S)
		for control: GateControl in _controls():
			control.move_parts(TICK_S)


## What is seen of the machinery, also the parts that blocks draw themselves.
func _views() -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	for part: Node in _zone.get_node("Props").get_children():
		if part.name in [&"Works", &"Gates", &"Controls", &"Dam", &"BellPull", &"Gangway"] or part.name.begins_with("Rail"):
			_add_views(part, result)
	return result


func _add_views(node: Node, result: Array[MeshInstance3D]) -> void:
	if node is Node3D and not (node as Node3D).visible:
		return
	if node is MeshInstance3D and (node as MeshInstance3D).mesh != null:
		result.append(node)
	for child: Node in node.get_children(true):
		_add_views(child, result)


## Looks at one face of a solid block from outside. At this share of the places something has to
## be seen no farther than this before or behind the face.
func _assert_covers(block: Block, face: Vector3, within_m: float, share: float, title: String) -> void:
	var bounds: AABB = block.bounds()
	var one: Vector3 = face.cross(Vector3.RIGHT if face != Vector3.RIGHT else Vector3.UP).abs()
	var two: Vector3 = face.cross(one).abs()
	var middle: Vector3 = bounds.get_center() + face * (bounds.size * 0.5).dot(face)
	var found: int = 0
	const STEPS: int = 9
	for i: int in STEPS:
		for j: int in STEPS:
			var place: Vector3 = middle + one * bounds.size.dot(one) * 0.96 * ((i + 0.5) / STEPS - 0.5) \
					+ two * bounds.size.dot(two) * 0.96 * ((j + 0.5) / STEPS - 0.5)
			found += int(_first_seen(place + face * within_m, place - face * within_m) < INF)
	assert_gte(float(found) / (STEPS * STEPS), share, "%s %s is seen" % [block.name, title])


## What is seen of the building, which another model shows.
func _building() -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	result.assign(_zone.get_node("Model/Building").find_children("*", "MeshInstance3D", true, false))
	return result


## The height of what is seen over a place at the platform.
func _vault_over(place: Vector3) -> float:
	return place.y + _first_of(_building(), place, place + Vector3.UP * 5.0)


## How far from the first place something is seen on the way to the second, or INF.
func _first_seen(from: Vector3, to: Vector3, except: MeshInstance3D = null) -> float:
	var views: Array[MeshInstance3D] = _views()
	views.erase(except)
	return _first_of(views, from, to)


func _first_of(views: Array[MeshInstance3D], from: Vector3, to: Vector3) -> float:
	var nearest: float = INF
	for view: MeshInstance3D in views:
		if not (view.global_transform * view.get_aabb()).grow(0.01).intersects_segment(from, to):
			continue
		var back: Transform3D = view.global_transform.affine_inverse()
		nearest = minf(nearest, _first_in(view.mesh, back * from, back * to))
	return nearest


func _first_in(mesh: Mesh, from: Vector3, to: Vector3) -> float:
	if not _triangles.has(mesh):
		_triangles[mesh] = mesh.generate_triangle_mesh()
	var hit: Dictionary = _triangles[mesh].intersect_segment(from, to)
	return INF if hit.is_empty() else from.distance_to(hit["position"] as Vector3)


func _is_at_solid(place: Vector3, within_m: float) -> bool:
	var ball: SphereShape3D = SphereShape3D.new()
	ball.radius = within_m
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.collision_mask = 1
	query.transform.origin = place
	return not _zone.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


## Nobody can be in a place under which a block stands on the platform, such as the pier.
func _is_over_solid(place: Vector3) -> bool:
	var foot: Vector3 = Vector3(place.x, PLATFORM_Y + BALANCE.step_height_m, place.z)
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(place, foot, 1)
	return place.y > foot.y and not _zone.get_world_3d().direct_space_state.intersect_ray(query).is_empty()


## The space of the visible meshes below a node, with this beginning of their names.
func _bounds(root: Node3D, beginning: String = "") -> AABB:
	var result: AABB = AABB()
	for view: MeshInstance3D in root.find_children(beginning + "*", "MeshInstance3D", true, false):
		if view.is_visible_in_tree():
			var bounds: AABB = view.global_transform * view.get_aabb()
			result = bounds if result.size == Vector3.ZERO else result.merge(bounds)
	return result
