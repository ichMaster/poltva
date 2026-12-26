extends GutTest
## The final look of the entrance tunnel: the model covers the solid blocks without gaps, leaves
## the player her room, stands where the blocks are, and hides nothing that she has to see.
## What is seen is measured with rays against the triangles of the model, on a layer of its own.

const TUNNEL: PackedScene = preload("res://level/zones/zone_1_tunnel.tscn")
const BALANCE: Balance = preload("res://data/balance.tres")
const SEEN_LAYER: int = 1 << 19
const END_Z: float = 36.5
const KINK_Z: float = 92.5
const GRATE_Z: float = 96.5
const TOP_Y: float = 3.1
const FOOT_Y: float = 0.3
const HALF_WIDTH: float = 2.0
const EYES_M: float = 1.58
const BODY_RADIUS: float = 0.3
const START_EYES: Vector3 = Vector3(0.0, 4.68, 95.0)
## Where the two gratings of the street are in the vault.
const GRATINGS_Z: Array[float] = [95.6, 66.0]
const LANTERN: Vector3 = Vector3(0.0, 2.82, 29.35)
## At most this many omni lights light a mesh, and one place stays free.
const LAMPS_PER_MESH: int = 7
const MOST_TRIANGLES: int = 150_000

var _tunnel: Zone
var _model: Node3D
var _views: Array[MeshInstance3D] = []
var _space: PhysicsDirectSpaceState3D


func before_all() -> void:
	_tunnel = TUNNEL.instantiate()
	add_child(_tunnel)
	_model = _tunnel.get_node("Model")
	for view: MeshInstance3D in _model.find_children("*", "MeshInstance3D", true, false):
		_views.append(view)
		# Single sided, as the renderer draws it: a face that is turned away is a hole.
		var shape: CollisionShape3D = CollisionShape3D.new()
		shape.shape = view.mesh.create_trimesh_shape()
		var body: StaticBody3D = StaticBody3D.new()
		body.name = view.name
		body.collision_layer = SEEN_LAYER
		body.add_child(shape)
		add_child(body)
	await wait_physics_frames(2)
	_space = _tunnel.get_world_3d().direct_space_state


func after_all() -> void:
	for body: Node in find_children("*", "StaticBody3D", false, false):
		body.free()
	_tunnel.free()


func test_no_block_of_the_grey_box_is_seen_and_each_says_how_it_sounds() -> void:
	var blocks: Array[Node] = _tunnel.find_children("*", "StaticBody3D", true, false)
	assert_gt(blocks.size(), 20)
	for node: Node in blocks:
		var block: Block = node as Block
		assert_eq(block.kind, Block.Kind.HIDDEN, "%s is hidden" % block.name)
		if not block.name.begins_with("Mark") and block.name != &"SurgeLine":
			assert_ne(block.heard_as, Block.Kind.HIDDEN, "%s says what it is made of" % block.name)


func test_every_surface_has_a_material_of_the_game() -> void:
	assert_gt(_views.size(), 10)
	for view: MeshInstance3D in _views:
		for surface: int in view.mesh.get_surface_count():
			var slot: String = view.mesh.surface_get_material(surface).resource_name
			var material: Material = view.get_active_material(surface)
			assert_eq(material.resource_path, "res://materials/%s.tres" % slot, "%s of %s" % [slot, view.name])
			if slot.begins_with("zone_1_") and material is ShaderMaterial:
				_assert_known_uniforms(slot, material as ShaderMaterial)


func _assert_known_uniforms(slot: String, material: ShaderMaterial) -> void:
	var known: PackedStringArray = []
	for uniform: Dictionary in material.shader.get_shader_uniform_list():
		known.append(uniform["name"])
	for line: String in FileAccess.get_file_as_string(material.resource_path).split("\n"):
		if line.begins_with("shader_parameter/"):
			assert_has(known, line.trim_prefix("shader_parameter/").get_slice(" = ", 0), slot)


func test_the_model_keeps_its_budget() -> void:
	var triangles: int = 0
	for view: MeshInstance3D in _views:
		for surface: int in view.mesh.get_surface_count():
			triangles += (view.mesh as ArrayMesh).surface_get_array_index_len(surface) / 3
	assert_between(triangles, 20_000, MOST_TRIANGLES)


## The renderer lights a mesh with the lamps whose range overlaps its box, at most eight.
func test_no_mesh_is_reached_by_too_many_lamps() -> void:
	var lamps: Array[Node] = _tunnel.find_children("*", "OmniLight3D", true, false)
	assert_gt(lamps.size(), 0)
	for view: MeshInstance3D in _views:
		var box: AABB = view.global_transform * view.get_aabb()
		var reached: int = 0
		for lamp: OmniLight3D in lamps:
			reached += int(AABB(lamp.global_position, Vector3.ZERO).grow(lamp.omni_range).intersects(box))
		# The lantern of the footbridge is not in this scene.
		assert_lt(reached + int(box.position.z < 40.0), LAMPS_PER_MESH + 1, view.name)


## Whoever stands or walks in the tunnel sees a surface wherever she looks. Rays may leave only
## through the open end to the footbridge, and must not go through a wall before they hit.
func test_the_look_has_no_gaps() -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 31
	var holes: PackedStringArray = PackedStringArray()
	for z: float in [96.0, 93.2, 90.4, 86.7, 82.5, 80.6, 76.5, 71.0, 68.0, 66.0, 60.1, 57.2, 52.0, 47.1, 43.0, 41.0, 39.0, 37.5]:
		for x: float in [-1.6, 0.0, 1.6]:
			var eye: Vector3 = Vector3(x, _ground_y(z) + EYES_M, z)
			for index: int in 350:
				var way: Vector3 = Vector3(random.randfn(), random.randfn(), random.randfn()).normalized()
				var hit: Dictionary = _look(eye, eye + way * 90.0)
				if way.z < 0.0 and (hit.is_empty() or (hit["position"] as Vector3).z < END_Z):
					var at_the_end: Vector3 = eye + way * ((END_Z - eye.z) / way.z)
					if absf(at_the_end.x) < HALF_WIDTH + 0.02 and absf(at_the_end.y - 1.8) < 1.55:
						continue
				if hit.is_empty():
					holes.append("%s towards %s: nothing" % [eye, way])
				elif not _is_near_the_room(hit["position"]) and not _is_seen_through_a_grating(eye, hit):
					holes.append("%s towards %s: only %s" % [eye, way, hit["position"]])
	assert_eq(holes.size(), 0, "%d of them: %s" % [holes.size(), "\n".join(holes.slice(0, 8))])


## The room with the niches and inlets in its walls, the shaft of the marks, the gratings of the
## street above and the way behind the grate.
func _is_near_the_room(place: Vector3) -> bool:
	var above: float = place.y - _ground_y(place.z)
	if absf(place.x) < HALF_WIDTH + 0.12 and above > -0.1 and above < 3.12 and place.z > END_Z - 0.1 and place.z < 101.6:
		return true
	if AABB(Vector3(1.6, -1.8, 38.35), Vector3(1.02, 4.75, 1.3)).has_point(place):
		return true
	if above > 2.9 and above < 4.6 and (absf(place.z - GRATINGS_Z[0]) < 0.5 or absf(place.z - GRATINGS_Z[1]) < 0.4):
		return true
	return absf(place.x) < HALF_WIDTH + 0.75 and above > 0.0 and above < 1.9


## The sky and the street are above the gratings, and nowhere else can they be seen.
func _is_seen_through_a_grating(eye: Vector3, hit: Dictionary) -> bool:
	if not (hit["collider"] as Node).name.begins_with("Sky"):
		return false
	var place: Vector3 = hit["position"]
	for z: float in GRATINGS_Z:
		var in_the_vault: Vector3 = eye.lerp(place, (_ground_y(z) + 3.0 - eye.y) / (place.y - eye.y))
		if maxf(absf(in_the_vault.x), absf(in_the_vault.z - z)) < 0.42:
			return true
	return false


## The introduction looks up through the upper grating from about 2 m: between the bars there is
## the sky, and the bars, the kerb and the house above take only a part of it.
func test_the_sky_is_seen_through_the_upper_grating() -> void:
	var eye: Vector3 = Vector3(0.05, 5.1, 95.4)
	var sky: int = 0
	var all: int = 0
	for x: int in range(-7, 8):
		for z: int in range(-7, 8):
			var hit: Dictionary = _look(eye, eye.lerp(Vector3(x * 0.045, 7.57, GRATINGS_Z[0] + z * 0.045), 10.0))
			assert_false(hit.is_empty(), "nothing at %d, %d" % [x, z])
			all += 1
			sky += int(not hit.is_empty() and (hit["collider"] as Node).name.begins_with("Sky"))
	assert_between(float(sky) / all, 0.35, 0.95, "share of the opening")


## The paving lies at the solid floor, so that nobody wades in it or floats above it.
func test_the_seen_floor_lies_on_the_solid_one() -> void:
	var worst: float = 0.0
	var z: float = END_Z + 0.05
	while z < 96.4:
		for x: float in [-1.5, -1.0, -0.6, 0.0, 0.6, 1.0, 1.5]:
			var hit: Dictionary = _look(Vector3(x, _ground_y(z) + 0.4, z), Vector3(x, _ground_y(z) - 0.4, z))
			assert_false(hit.is_empty(), "a floor at x %.1f, z %.2f" % [x, z])
			if not hit.is_empty():
				worst = maxf(worst, absf((hit["position"] as Vector3).y - _ground_y(z)))
		z += 0.37
	assert_between(worst, 0.001, 0.045, "farthest from the solid floor")


## Nothing of the model stands where a body can walk: within the space of a capsule that follows
## the walls there is only the floor and what stands out of a wall by 5 cm.
func test_nothing_stands_in_the_way() -> void:
	var wrong: PackedStringArray = PackedStringArray()
	for view: MeshInstance3D in _views:
		for surface: int in view.mesh.get_surface_count():
			for point: Vector3 in view.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX] as PackedVector3Array:
				var place: Vector3 = view.global_transform * point
				if place.z < END_Z + 0.2 or place.z > GRATE_Z - 0.35:
					continue
				var above: float = place.y - _ground_y(place.z)
				if absf(place.x) < 1.2 and above > 0.06 and above < 2.1:
					wrong.append("%s at %s" % [view.name, place])
				elif absf(place.x) < HALF_WIDTH - 0.075 and above > 0.16 and above < 1.75:
					wrong.append("%s at %s, beside the wall" % [view.name, place])
	assert_eq(wrong.size(), 0, "%d of them: %s" % [wrong.size(), "\n".join(wrong.slice(0, 8))])


## A swimmer in a surge has her eyes just above the water, below the vault, also at its sides.
func test_the_eyes_of_a_swimmer_stay_below_the_vault() -> void:
	var eyes_y: float = WaterSystem.level_of(WaterSystem.State.SURGE) + BALANCE.swim_eyes_m
	var near: SphereShape3D = SphereShape3D.new()
	near.radius = 0.07
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = near
	query.collision_mask = SEEN_LAYER
	for x: float in [-HALF_WIDTH + BODY_RADIUS, -1.0, 0.0, 1.0, HALF_WIDTH - BODY_RADIUS]:
		var z: float = END_Z
		while z < 56.0:
			query.transform = Transform3D(Basis.IDENTITY, Vector3(x, eyes_y, z))
			var met: Array[Dictionary] = _space.intersect_shape(query, 1)
			assert_true(met.is_empty(), "in the way at x %.1f, z %.1f: %s" % [x, z, met])
			z += 0.25


func test_the_lantern_can_be_seen_from_the_start() -> void:
	for x: float in [-0.12, 0.0, 0.12]:
		var hit: Dictionary = _look(START_EYES + Vector3(x, 0.0, 0.0), LANTERN)
		assert_true(hit.is_empty(), "in the way at x %.2f: %s" % [x, hit.get("position", "")])


## From the place where she stops before the shaft she sees each mark, and none is behind the
## bricks, the frame or the rail.
func test_the_model_leaves_the_water_marks_in_sight() -> void:
	var marks: WaterMarks = _tunnel.get_node("Props/WaterMarks")
	var paint: PackedVector3Array = []
	for view: MeshInstance3D in marks.find_children("*", "MeshInstance3D", true, false):
		for point: Vector3 in view.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array:
			paint.append(view.global_transform * point)
	for state: WaterSystem.State in WaterMarks.COLORS:
		var level: float = WaterSystem.level_of(state)
		var best: float = 0.0
		for x: float in [0.2, 0.8, 1.4, 1.65]:
			var eye: Vector3 = Vector3(x, _ground_y(39.0) + EYES_M, 39.0)
			var seen: int = 0
			var all: int = 0
			for point: Vector3 in paint:
				# The date above a line, and the line itself.
				if point.y < level - 0.05 or point.y > level + 0.36 or absf(point.z - 39.0) > 0.42:
					continue
				all += 1
				seen += int(_look(eye, point.move_toward(eye, 0.012)).is_empty())
			assert_gt(all, 50, "paint of %s" % WaterMarks.LABELS[state])
			best = maxf(best, float(seen) / all)
		assert_gt(best, 0.8, "%s can be read" % WaterMarks.LABELS[state])


## The word of today's mark stands on a tin plate, which differs from the bricks behind it.
func test_the_plate_of_today_is_seen_where_its_block_is() -> void:
	var plate: AABB = (_tunnel.get_node("Props/TodayPlate") as Block).bounds()
	var tin: AABB = AABB()
	for view: MeshInstance3D in _views:
		for surface: int in view.mesh.get_surface_count():
			if view.mesh.surface_get_material(surface).resource_name != "iron_painted":
				continue
			for point: Vector3 in view.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX] as PackedVector3Array:
				if plate.grow(0.05).has_point(view.global_transform * point):
					var place: AABB = AABB(view.global_transform * point, Vector3.ZERO)
					tin = place if tin == AABB() else tin.merge(place)
	assert_almost_eq(tin.position.y, plate.position.y, 0.01, "its lower edge")
	assert_almost_eq(tin.end.y, plate.end.y, 0.01, "its upper edge")
	assert_almost_eq(tin.size.z, plate.size.z, 0.02, "its width")
	assert_gt(tin.position.x, WaterMarks.PLATE_X - 0.02, "it is behind the paint")


## The white line of the highest water runs along the left wall at its height, on the bricks.
func test_the_surge_line_is_painted_at_its_height() -> void:
	var line: MeshInstance3D = null
	for view: MeshInstance3D in _views:
		if view.name == &"SurgeLine":
			line = view
	assert_not_null(line)
	if line == null:
		return
	var level: float = WaterSystem.level_of(WaterSystem.State.SURGE)
	var from_z: float = INF
	var to_z: float = -INF
	for point: Vector3 in line.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array:
		assert_between(point.y, level - 0.06, level + 0.32, "paint at %s" % point)
		assert_lt(point.x, -1.7, "on the left wall")
		from_z = minf(from_z, point.z)
		to_z = maxf(to_z, point.z)
		if point.y < _ground_y(point.z) + 0.08:
			# At its upper end the line runs into the dirt at the foot of the wall.
			continue
		# A ray through the very edge of the paint may miss it and end on the bricks behind.
		var hit: Dictionary = _look(point + Vector3(0.05, 0.0, 0.0), point + Vector3(0.0005, 0.0, 0.0))
		assert_true(hit.is_empty(), "%s covers it at %s" % [(hit.get("collider", _model) as Node).name, point])
	assert_almost_eq(from_z, END_Z, 0.15, "it begins at the footbridge")
	assert_almost_eq(_ground_y(to_z), level, 0.05, "and ends where a surge ends")


## The harpoon and the matches lie on the floor of the tunnel. Dirt must not bury them.
func test_the_things_to_pick_up_are_not_buried() -> void:
	var pickups: Node = (load("res://level/pickups.tscn") as PackedScene).instantiate()
	var matches: Node = (load("res://level/matches_in_level.tscn") as PackedScene).instantiate()
	for place: Vector3 in [(pickups.get_node("Tunnel") as Node3D).position, (matches.get_node("Tunnel") as Node3D).position]:
		var eye: Vector3 = Vector3(place.x * 0.3, _ground_y(place.z) + EYES_M, place.z + (1.0 if place.z < 60.0 else -1.0))
		var hit: Dictionary = _look(eye, place + Vector3.UP * 0.03)
		assert_true(hit.is_empty(), "%s is in sight: %s" % [place, hit.get("position", "")])
	pickups.free()
	matches.free()


func _ground_y(z: float) -> float:
	return clampf(remap(z, END_Z, KINK_Z, FOOT_Y, TOP_Y), FOOT_Y, TOP_Y)


func _look(from: Vector3, to: Vector3) -> Dictionary:
	return _space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, SEEN_LAYER))
