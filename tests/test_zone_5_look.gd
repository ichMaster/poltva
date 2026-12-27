extends GutTest
## What is seen of zone 5, the walled-up passage: the model lies on the solid blocks, closes the
## old tunnel but for the crawl hole, and shows where the way leads. Rays go through the
## triangles of the model; tests/test_zone_5.gd does the same with the solid blocks.

const ZONE: PackedScene = preload("res://level/zones/zone_5_passage.tscn")
## The long tunnel ends in a shaft over the corridor. What is seen of it: test_way_back_look.gd.
const WAY_BACK: PackedScene = preload("res://level/way_back.tscn")
const MAX_TRIANGLES: int = 170_000
const MAX_TRIANGLES_IN_VIEW: int = 150_000
## One of the 8 omni lights of a mesh can be the lamp of the player.
const LAMPS_AT_ONCE: int = 7

const BED: float = -1.45
const CEILING: float = 1.6
const UPPER_FLOOR: float = 3.1
const REACH: float = 2.2
const HALL_Z: float = -26.5
const END_Z: float = -76.5
const GAP: AABB = AABB(Vector3(-0.45, -1.45, -26.75), Vector3(0.9, 1.1, 0.25))
const HEADROOM_HALF: float = 0.7
## So far may the model lie before or behind the solid surface that it shows.
const FLOOR_TOLERANCE: float = 0.05
const PROUD: float = 0.065

## Every three points are one triangle, in global coordinates.
static var _faces: Dictionary[String, PackedVector3Array] = {}
static var _solids: Dictionary[String, TriangleMesh] = {}

var _zone: Zone
var _model: Node3D


func before_each() -> void:
	_zone = ZONE.instantiate()
	add_child_autofree(_zone)
	add_child_autofree(WAY_BACK.instantiate())
	_model = _zone.get_node("Model/Passage")
	await wait_physics_frames(2)
	if not _faces.is_empty():
		return
	for part: MeshInstance3D in _meshes():
		var faces: PackedVector3Array = part.global_transform * part.mesh.get_faces()
		_faces[part.name] = faces
		_solids[part.name] = TriangleMesh.new()
		_solids[part.name].create_from_faces(faces)


func after_all() -> void:
	_faces.clear()
	_solids.clear()


func test_nothing_of_the_grey_box_is_left() -> void:
	var blocks: int = 0
	for node: Node in _zone.find_children("*", "Block", true, false):
		var block: Block = node
		blocks += 1
		assert_eq(block.kind, Block.Kind.HIDDEN, block.name)
		# What lies inside the wall of the hall is stepped on by nobody.
		if not block.name.ends_with("InWall"):
			assert_ne(block.heard_as, Block.Kind.HIDDEN, "%s says what it sounds like" % block.name)
	assert_gt(blocks, 50)
	assert_false((_zone.get_node("Connections/WayOut/Rungs") as Rungs).shown)


func test_steps_sound_like_what_is_seen() -> void:
	for expected: Array in [["Props/Crates1", &"surface_wood"], ["Props/Pipes", &"surface_metal"], ["Props/TrackLedgeA", &"surface_soft"], ["Props/IslandCrates", &"surface_wood"], ["Floor/Ford", &"surface_soft"], ["Floor/PoolALedge", &"surface_stone"]]:
		assert_true(_zone.get_node(expected[0] as String).is_in_group(expected[1] as StringName), expected[0])


func test_floor_is_seen_where_it_is_solid() -> void:
	var bed: Array[String] = _parts(["Passage"])
	var wrong: Array[String] = []
	for column: int in 14:
		for row: int in 495:
			var from: Vector3 = Vector3(-1.35 + column * 0.2, -0.2, HALL_Z - 0.35 - row * 0.1)
			var solid: Dictionary = _solid_ray(from, from + Vector3.DOWN * 3.0)
			# On the props look the tests of the props, and in the pools the mud may be uneven.
			if solid.is_empty() or (solid["collider"] as Node).get_parent().name != &"Floor":
				continue
			var off: float = _height_below(from, bed) - (solid["position"] as Vector3).y
			var in_pool: bool = (solid["position"] as Vector3).y < BED - 0.05
			if absf(off) > (0.15 if in_pool else FLOOR_TOLERANCE):
				wrong.append("%.2v by %.3f" % [from, off])
	assert_eq(wrong.slice(0, 8), [] as Array[String], "%d places" % wrong.size())


func test_upper_floor_is_seen_where_it_is_solid() -> void:
	var way_out: Array[String] = _parts(["WayOut"])
	for place: Vector2 in [Vector2(-7.4, -23.6), Vector2(-7.4, -25.5), Vector2(-7.4, -28.0), Vector2(-5.0, -28.0), Vector2(-2.5, -27.6)]:
		assert_almost_eq(_height_below(Vector3(place.x, UPPER_FLOOR + 1.0, place.y), way_out), UPPER_FLOOR, 0.04, str(place))


func test_walls_are_seen_where_they_are_solid() -> void:
	var walls: Array[String] = _parts(["Passage", "WayOut"])
	var proud: Array[String] = []
	var behind: int = 0
	var rays: int = 0
	for side: float in [-1.0, 1.0]:
		for column: int in 248:
			for row: int in 12:
				var from: Vector3 = Vector3(side * 0.6, BED + 0.1 + row * 0.22, HALL_Z - 0.4 - column * 0.2)
				var hit: Dictionary = _first_hit(from, Vector3(side, 0.0, 0.0), walls)
				var at_rungs: bool = side < 0.0 and from.z < -27.4 and from.z > -28.6
				if hit.is_empty() or from.y > 1.05 or at_rungs:
					continue
				rays += 1
				var out: float = 1.5 - absf((hit["position"] as Vector3).x)
				if out > PROUD:
					proud.append("%.2v by %.3f" % [hit["position"], out])
				behind += 1 if out < -0.04 else 0
	assert_gt(rays, 4000)
	assert_eq(proud.slice(0, 8), [] as Array[String], "%d places" % proud.size())
	assert_lt(behind, rays / 25, "only drains and fallen bricks lie deeper")


func test_vault_leaves_room_to_stand_and_shows_the_solid_ceiling() -> void:
	var vault: Array[String] = _parts(["Vault"])
	for step: int in 490:
		for x: float in [-HEADROOM_HALF, -0.35, 0.0, 0.35, HEADROOM_HALF]:
			var from: Vector3 = Vector3(x, 0.8, HALL_Z - 0.35 - step * 0.1)
			if x < -0.4 and from.z > -28.6:
				continue
			var hit: Dictionary = _first_hit(from, Vector3.UP, vault)
			var height: float = (hit["position"] as Vector3).y if not hit.is_empty() else INF
			if height < CEILING - 0.001 or height > CEILING + 0.15:
				fail_test("vault at %.2v lies at %.2f" % [from, height])
				return
	pass_test("the vault keeps its height")


func test_crawl_hole_is_free() -> void:
	var middle: Vector3 = GAP.get_center()
	var blocked: Array[String] = []
	var brickwork: Array[String] = _parts(["Brickwork"])
	var around: Array[String] = brickwork + _parts(["Passage1", "Things1"])
	for i: int in 19:
		var share: float = i / 18.0
		for j: int in 19:
			var other: float = j / 18.0
			var x: float = lerpf(GAP.position.x + 0.005, GAP.end.x - 0.005, share)
			var y: float = lerpf(BED + 0.05, GAP.end.y - 0.005, other)
			var through: Dictionary = _first_hit(Vector3(x, y, HALL_Z + 0.3), Vector3.FORWARD, around)
			if not through.is_empty() and (through["position"] as Vector3).z > GAP.position.z - 0.3:
				blocked.append("%.2v" % through["position"])
			var z: float = lerpf(GAP.position.z + 0.005, GAP.end.z - 0.005, other)
			for side: float in [-1.0, 1.0]:
				var edge: Dictionary = _first_hit(Vector3(0.0, lerpf(BED + 0.05, GAP.end.y - 0.01, share), z), Vector3(side, 0.0, 0.0), brickwork)
				var reach: float = absf((edge["position"] as Vector3).x) if not edge.is_empty() else INF
				# At both faces the bricks are broken off, in the middle of the wall they are not.
				var in_core: bool = z > GAP.position.z + 0.06 and z < GAP.end.z - 0.06
				if reach < GAP.end.x - 0.001 or (in_core and reach > GAP.end.x + 0.06):
					blocked.append("side %.3f at z %.2f" % [reach, z])
			var above: Dictionary = _first_hit(Vector3(x, middle.y, z), Vector3.UP, brickwork)
			if above.is_empty() or (above["position"] as Vector3).y < GAP.end.y - 0.001:
				blocked.append("top at x %.2f z %.2f" % [x, z])
	assert_eq(blocked.slice(0, 8), [] as Array[String], "%d rays" % blocked.size())


## From the hall nothing is seen past the brickwork but through the crawl hole, near and far.
func test_brickwork_closes_the_old_tunnel() -> void:
	var hall: Dictionary = HallLayout.section("hall")
	var radius: float = hall["tunnel_radius"]
	var centre: float = hall["quay_y"]
	for layer: String in ["Brickwork", "BrickworkFar"]:
		var brickwork: Array[String] = _parts([layer])
		var open: Array[String] = []
		var closed: int = 0
		for column: int in int(2.0 * radius / 0.04):
			for row: int in int((centre + radius - BED) / 0.04):
				var place: Vector2 = Vector2(0.02 - radius + column * 0.04, BED + 0.06 + row * 0.04)
				if place.y > centre and place.distance_to(Vector2(0.0, centre)) > radius - 0.01:
					continue
				if absf(place.x) < GAP.end.x + 0.03 and place.y < GAP.end.y + 0.02:
					continue
				var hit: Dictionary = _first_hit(Vector3(place.x, place.y, HALL_Z + 0.1), Vector3.FORWARD, brickwork)
				if hit.is_empty() or (hit["position"] as Vector3).z < HALL_Z - 0.06 or not _shows_front(hit, Vector3.FORWARD):
					open.append("%.2v" % place)
				else:
					closed += 1
		assert_eq(open.slice(0, 8), [] as Array[String], "%s, %d places" % [layer, open.size()])
		assert_gt(closed, 10_000)


## The feeler that lives in the drain at the water of the ford comes out where the model has it. As in
## all drains, 0.44 m behind the mouth is a black surface, through which it glides.
func test_the_drain_of_the_first_feeler_is_open() -> void:
	var enemies: Node = (load("res://actors/enemies.tscn") as PackedScene).instantiate()
	var mouth: Vector3 = (enemies.get_node("Places/FeelerInDrain/Mouth") as Marker3D).position
	var out: Vector3 = -(enemies.get_node("Places/FeelerInDrain/Mouth") as Marker3D).basis.z
	enemies.free()
	var parts: Array[String] = _parts(["Passage"])
	for aside: Vector3 in [Vector3.ZERO, Vector3.UP * 0.2, Vector3.DOWN * 0.2, Vector3.BACK * 0.2, Vector3.FORWARD * 0.2]:
		var from: Vector3 = mouth + out * 0.6 + aside
		var hit: Dictionary = _first_hit(from, -out, parts)
		var free_m: float = INF if hit.is_empty() else from.distance_to(hit["position"] as Vector3)
		assert_gt(free_m, 0.6 + 0.4, "nothing closes it at %.1v" % aside)


func test_either_the_near_or_the_far_brickwork_is_shown() -> void:
	var near: MeshInstance3D = _model.get_node("Brickwork")
	var far: MeshInstance3D = _model.get_node("BrickworkFar")
	assert_gt(near.visibility_range_end, 15.0)
	assert_eq(far.visibility_range_begin, near.visibility_range_end)
	assert_eq((_model.get_node("BrickworkShadow") as MeshInstance3D).cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY)


## Every direction from places where the player can be ends at the front of a surface. The only
## openings are the crawl hole, the doorway to the hall, the opening into the sluice hall and the mouth of
## the long tunnel in the shaft over the corridor.
func test_no_holes_are_seen_from_inside() -> void:
	var holes: Array[String] = []
	var shell: Array[String] = _parts(["Passage", "Vault", "WayOut"]) + _parts(["Brickwork"])
	for eye: Vector3 in [
		Vector3(0.3, 0.2, -27.5), Vector3(-1.0, -0.9, -28.0), Vector3(0.9, 0.2, -31.5), Vector3(1.0, -0.4, -40.0), Vector3(0.0, 0.2, -50.0),
		Vector3(-1.0, -0.4, -60.0), Vector3(0.3, 0.2, -70.0), Vector3(-1.0, 1.7, -28.0), Vector3(-1.0, 3.0, -28.0), Vector3(-2.2, 4.7, -28.0),
		Vector3(-7.4, 4.7, -28.0), Vector3(-7.4, 4.1, -25.0),
	]:
		for index: int in 2000:
			var up: float = 1.0 - 2.0 * (index + 0.5) / 2000.0
			var turn: float = index * PI * (3.0 - sqrt(5.0))
			var direction: Vector3 = Vector3(cos(turn) * sqrt(1.0 - up * up), up, sin(turn) * sqrt(1.0 - up * up))
			var hit: Dictionary = _first_hit(eye, direction, shell)
			var end: Vector3 = eye + direction * 60.0
			var first: Vector3 = hit["position"] if not hit.is_empty() else end
			# A side that is not drawn, such as the back of a drip of mortar, shows what is close behind.
			while not hit.is_empty() and not _shows_front(hit, direction) and first.distance_to(hit["position"] as Vector3) < 0.3:
				hit = _first_hit((hit["position"] as Vector3) + direction * 0.0005, direction, shell)
			if not hit.is_empty() and _shows_front(hit, direction) and first.distance_to(hit["position"] as Vector3) < 0.3:
				continue
			if not _leaves_by_an_opening(eye, end if hit.is_empty() else first):
				holes.append("from %.1v towards %.2v, %s" % [eye, direction, hit.get("mesh", "nothing")])
	assert_eq(holes.slice(0, 8), [] as Array[String], "%d rays" % holes.size())


func test_rungs_are_modelled_where_one_climbs() -> void:
	var rungs: Rungs = _zone.get_node("Connections/WayOut/Rungs")
	var way_out: Array[String] = _parts(["WayOut"])
	var missing: Array[String] = []
	for number: int in range(1, int(rungs.height / Rungs.STEP_M)):
		var foot: Vector3 = rungs.global_position + Vector3.UP * number * Rungs.STEP_M
		var out: Vector3 = rungs.global_basis.z
		var hit: bool = false
		for step: int in 15:
			var from: Vector3 = foot + out * 0.4 + Vector3.UP * (step - 7) * 0.02
			var found: Dictionary = _first_hit(from, -out, way_out)
			hit = hit or (not found.is_empty() and foot.distance_to(found["position"] as Vector3) > 0.05 and (found["position"] as Vector3 - foot).dot(out) > 0.04)
		if not hit:
			missing.append("%.2f" % foot.y)
	assert_eq(missing, [] as Array[String])


## The boot prints are the clue that somebody goes this way: they follow each track to its end
## and are nowhere else.
func test_boot_prints_follow_the_tracks() -> void:
	var tracks: Array[Block] = []
	for node: Node in _zone.get_node("Props").get_children():
		if node.name.begins_with("Track"):
			tracks.append(node as Block)
	assert_eq(tracks.size(), 5)
	var trodden: Dictionary[String, bool] = {}
	var astray: int = 0
	for mesh_name: String in _faces:
		if not mesh_name.begins_with("Tracks"):
			continue
		for point: Vector3 in _faces[mesh_name]:
			var on_track: bool = false
			for track: Block in tracks:
				var place: Vector3 = track.global_transform.affine_inverse() * point
				if absf(place.x) < track.size.x * 0.5 + 0.12 and absf(place.z) < track.size.z * 0.5 + 0.25:
					on_track = true
					trodden["%s %d" % [track.name, floori(clampf(place.z / track.size.z + 0.5, 0.0, 0.999) * track.size.z)]] = true
			astray += 0 if on_track else 1
	assert_eq(astray, 0, "points beside the tracks")
	for track: Block in tracks:
		for metre: int in ceili(track.size.z):
			assert_has(trodden, "%s %d" % [track.name, metre])


## Cover must be seen as large as it is.
func test_props_fill_their_blocks() -> void:
	for node: Node in _zone.get_node("Props").get_children():
		if node.name.begins_with("Track"):
			continue
		var block: Block = node as Block
		var inside: Transform3D = block.global_transform.affine_inverse()
		var room: AABB = AABB(-block.size * 0.5, block.size).grow(0.045)
		var seen: AABB = AABB()
		var found: bool = false
		for mesh_name: String in _faces:
			var whole: String = HallParts.whole_name(mesh_name)
			var holds_props: bool = whole.begins_with("Things") or whole == "CagesInHall" or whole == "Brickwork"
			if not holds_props or (whole == "Brickwork") != node.name.begins_with("LooseBrick"):
				continue
			if not (_model.get_node(mesh_name) as MeshInstance3D).get_aabb().intersects(block.bounds()):
				continue
			for point: Vector3 in _faces[mesh_name]:
				var place: Vector3 = inside * point
				if room.has_point(place):
					seen = seen.expand(place) if found else AABB(place, Vector3.ZERO)
					found = true
		for axis: int in 3:
			assert_almost_eq(seen.size[axis], block.size[axis], 0.1, "%s, axis %d" % [block.name, axis])


## Nothing that is seen stands in the way where a body can go: the player would walk through it.
func test_nothing_seen_stands_in_the_free_space() -> void:
	var space: PhysicsDirectSpaceState3D = _zone.get_world_3d().direct_space_state
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	var ball: SphereShape3D = SphereShape3D.new()
	ball.radius = 0.075
	query.shape = ball
	var asked: Dictionary[Vector3i, bool] = {}
	var loose: Array[String] = []
	# The tub and the bricks stand on the cage behind the brickwork, where nobody can walk.
	var on_the_cage: AABB = (_zone.get_node("Props/FishCage") as Block).bounds().grow(0.12)
	on_the_cage.size.y += 0.6
	var rungs: AABB = AABB(Vector3(-1.5, BED, -28.3), Vector3(0.15, UPPER_FLOOR - BED, 0.6))
	for mesh_name: String in _faces:
		if HallParts.whole_name(mesh_name) in ["BrickworkFar", "BrickworkShadow"]:
			continue
		for point: Vector3 in _faces[mesh_name]:
			var cell: Vector3i = Vector3i((point / 0.04).round())
			if asked.has(cell):
				continue
			asked[cell] = true
			var ground: float = UPPER_FLOOR if point.y > 2.0 and point.x < -1.55 else BED
			# The side drains go on behind the solid walls.
			var in_drain: bool = absf(point.x) > 1.5 and point.y < 2.0
			var outside: bool = in_drain or point.z > HALL_Z or point.z < END_Z or point.y < BED + 0.075 or point.y > ground + REACH
			if outside or on_the_cage.has_point(point) or rungs.has_point(point):
				continue
			query.transform.origin = point
			if space.intersect_shape(query, 1).is_empty():
				loose.append("%s %.2v" % [mesh_name, point])
	assert_gt(asked.size(), 10_000)
	assert_eq(loose.slice(0, 12), [] as Array[String], "%d places" % loose.size())


## With more lamps than the renderer allows the light on a wall would jump. After a change of the
## lamps tools/build_models.sh zone_5 divides the meshes anew.
func test_no_mesh_is_reached_by_too_many_lamps() -> void:
	var lamps: Array[OmniLight3D] = []
	for zone_name: String in ["zone_6_sluice", "zone_7_walkway"]:
		var next: Node = (load("res://level/zones/%s.tscn" % zone_name) as PackedScene).instantiate()
		add_child_autofree(next)
	for node: Node in get_tree().root.find_children("*", "OmniLight3D", true, false):
		if (node as OmniLight3D).is_visible_in_tree():
			lamps.append(node as OmniLight3D)
	assert_gt(lamps.size(), 5)
	for part: MeshInstance3D in _meshes():
		var box: AABB = part.global_transform * part.get_aabb()
		var near: int = 0
		for lamp: OmniLight3D in lamps:
			var place: Vector3 = lamp.global_position
			near += 1 if place.distance_to(place.clamp(box.position, box.end)) < lamp.omni_range else 0
		assert_lte(near, LAMPS_AT_ONCE, part.name)


func test_budget_and_materials() -> void:
	var total: int = 0
	for part: MeshInstance3D in _meshes():
		total += _faces[part.name].size() / 3
		for surface: int in part.mesh.get_surface_count():
			var material: Material = part.get_active_material(surface)
			assert_true(material != null and material.resource_path.begins_with("res://materials/"), "%s, surface %d" % [part.name, surface])
	assert_lt(total, MAX_TRIANGLES)


func test_only_what_is_near_and_in_view_is_drawn() -> void:
	var camera: Camera3D = Camera3D.new()
	camera.fov = 75.0
	add_child_autofree(camera)
	for look: Array in [
		[Vector3(0.0, 0.0, -22.0), Vector3.FORWARD], [Vector3(0.0, -0.5, -26.6), Vector3.FORWARD], [Vector3(1.0, 0.2, -34.0), Vector3.BACK],
		[Vector3(1.0, 0.2, -40.0), Vector3.FORWARD], [Vector3(0.0, 0.2, -76.0), Vector3.BACK],
	]:
		camera.look_at_from_position(look[0] as Vector3, (look[0] as Vector3) + (look[1] as Vector3))
		var triangles: int = 0
		for part: MeshInstance3D in _meshes():
			var box: AABB = part.global_transform * part.get_aabb()
			var away: float = box.get_center().distance_to(camera.global_position)
			var in_range: bool = away >= part.visibility_range_begin and (part.visibility_range_end == 0.0 or away < part.visibility_range_end)
			var in_view: bool = camera.get_frustum().all(func(plane: Plane) -> bool: return plane.distance_to(box.get_support(-plane.normal)) < 0.0)
			triangles += _faces[part.name].size() / 3 if in_range and in_view else 0
		gut.p("%d triangles from %.1v" % [triangles, look[0]])
		assert_between(triangles, 1000, MAX_TRIANGLES_IN_VIEW, str(look[0]))


func _meshes() -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	for node: Node in _model.find_children("*", "MeshInstance3D", true, false):
		result.append(node as MeshInstance3D)
	return result


func _solid_ray(from: Vector3, to: Vector3) -> Dictionary:
	return _zone.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))


## The names of all meshes that are parts of the named ones. A name that ends in no digit stands
## also for its numbered sections, Passage for Passage1 to Passage5.
func _parts(names: Array[String]) -> Array[String]:
	var result: Array[String] = []
	for mesh_name: String in _solids:
		var whole: String = HallParts.whole_name(mesh_name)
		if whole in names or whole.rstrip("0123456789") in names:
			result.append(mesh_name)
	assert(not result.is_empty(), "no mesh for %s" % [names])
	return result


## The nearest triangle on a ray, in the meshes with these names.
func _first_hit(from: Vector3, direction: Vector3, parts: Array[String]) -> Dictionary:
	var result: Dictionary = {}
	var nearest: float = INF
	for mesh_name: String in parts:
		var hit: Dictionary = _solids[mesh_name].intersect_ray(from, direction)
		if hit.is_empty() or from.distance_to(hit["position"] as Vector3) >= nearest:
			continue
		nearest = from.distance_to(hit["position"] as Vector3)
		result = {"mesh": mesh_name, "position": hit["position"], "first": int(hit["face_index"]) * 3}
	return result


## Godot draws the side of a triangle on which its corners run clockwise.
func _shows_front(hit: Dictionary, direction: Vector3) -> bool:
	var faces: PackedVector3Array = _faces[hit["mesh"]]
	var first: int = hit["first"]
	return Plane(faces[first], faces[first + 1], faces[first + 2]).normal.dot(direction) < 0.001


func _height_below(from: Vector3, parts: Array[String]) -> float:
	var hit: Dictionary = _first_hit(from, Vector3.DOWN, parts)
	return (hit["position"] as Vector3).y if not hit.is_empty() else -INF


func _leaves_by_an_opening(eye: Vector3, end: Vector3) -> bool:
	if AABB(Vector3(-8.1, 5.15, -28.95), Vector3(0.15, 2.6, 1.9)).intersects_segment(eye, end) != null:
		return true
	var at_end: Variant = Plane(Vector3.BACK, END_Z + 0.02).intersects_segment(eye, end)
	if at_end != null:
		return absf((at_end as Vector3).x) < 1.6
	if AABB(GAP).grow(0.02).intersects_segment(eye, end) != null:
		return true
	return AABB(Vector3(-8.1, 3.0, -23.5), Vector3(1.4, 2.3, 1.0)).intersects_segment(eye, end) != null
