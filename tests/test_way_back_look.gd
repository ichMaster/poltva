extends GutTest
## What is seen of the long tunnel between the sluice hall and the main hall: the model lies on the solid
## blocks and closes the whole way, the marks on its walls point to where they say, and only what is near is
## drawn. Rays go through the triangles of the model. The walks are in test_way_back.gd.
##
## The shaft at the end of the tunnel is in the corridor of zone 5, so that zone is there as well.

const WAY_BACK: PackedScene = preload("res://level/way_back.tscn")
const ZONE_5: PackedScene = preload("res://level/zones/zone_5_passage.tscn")
const ZONE_6: PackedScene = preload("res://level/zones/zone_6_sluice.tscn")
const MAX_TRIANGLES: int = 90_000
## What can be drawn of it at once.
const MAX_TRIANGLES_IN_VIEW: int = 80_000
const MAX_PIECE_M: float = 15.5
## One of the 8 omni lights of a mesh can be the lamp of the player.
const LAMPS_AT_ONCE: int = 7

const TUNNEL_Y: float = 6.2
const CORRIDOR_Y: float = 3.1
const MIDDLE_X: float = -23.9
const MIDDLE_Z: float = -28.0
const LOGGIA_Z: float = -88.7
## From here on toward +x the ramp to the tank room belongs to zone 6.
const JUNCTION_X: float = -20.9
const BRICKED_UP_Z: float = -23.3
## x and y of the edge of the sill, which boots have worn hollow.
const SILL_EDGE: Vector2 = Vector2(-8.0, 5.4)
## Up to here the walls are straight. Above it the vault leaves her the room to stand beside them.
const STRAIGHT_M: float = 1.2
const STAND_M: float = 1.75
## So far may the model lie before or behind the solid surface that it shows, on the floors and on the steps.
const FLOOR_TOLERANCE: float = 0.05
const STEP_TOLERANCE: float = 0.16
## So deep are the holes from which bricks have fallen.
const HOLE_M: float = 0.45
const EYES: Array[Vector3] = [
	Vector3(-23.9, 7.8, -87.5), Vector3(-23.4, 7.2, -83.0), Vector3(-23.9, 7.8, -79.0), Vector3(-22.0, 7.6, -79.0),
	Vector3(-23.6, 7.8, -74.5), Vector3(-24.4, 6.6, -70.0), Vector3(-23.9, 7.8, -61.0), Vector3(-23.4, 7.8, -52.0),
	Vector3(-23.9, 7.2, -44.0), Vector3(-23.6, 7.8, -35.8), Vector3(-23.87, 7.8, -28.05), Vector3(-21.0, 7.8, -28.0),
	Vector3(-19.2, 7.3, -27.8), Vector3(-15.0, 7.0, -28.0), Vector3(-9.0, 7.0, -28.0), Vector3(-7.4, 5.9, -28.0),
	Vector3(-7.4, 4.7, -27.6),
]
## The marks with an arrow: the mesh, the tail of the arrow, and its head.
const ARROWS: Array[Array] = [
	["Marks_Junction", Vector3(-25.0, 6.98, -78.92), Vector3(-25.0, 6.98, -77.95)],
	["Marks_Start", Vector3(-25.0, 6.95, -83.9), Vector3(-25.0, 6.95, -81.8)],
	["Marks_Half", Vector3(-25.0, 6.94, -58.38), Vector3(-25.0, 6.94, -55.95)],
	["Marks_Turn", Vector3(-24.62, 6.79, -26.9), Vector3(-23.08, 6.79, -26.9)],
]
const SHAFT_HALF_M: float = 0.04

## Every three points are one triangle, in global coordinates.
static var _faces: Dictionary[String, PackedVector3Array] = {}
static var _solids: Dictionary[String, TriangleMesh] = {}

var _way_back: WayBack
var _zone: Zone


func before_each() -> void:
	_way_back = WAY_BACK.instantiate()
	add_child_autofree(_way_back)
	_zone = ZONE_5.instantiate()
	add_child_autofree(_zone)
	await wait_physics_frames(2)
	if not _faces.is_empty():
		return
	for part: MeshInstance3D in _meshes() + _corridor():
		var faces: PackedVector3Array = part.global_transform * part.mesh.get_faces()
		_faces[part.name] = faces
		_solids[part.name] = TriangleMesh.new()
		_solids[part.name].create_from_faces(faces)


func after_all() -> void:
	_faces.clear()
	_solids.clear()


func test_nothing_of_the_grey_box_is_left() -> void:
	var blocks: Array[Node] = _way_back.find_children("*", "Block", true, false)
	assert_gt(blocks.size(), 30)
	for block: Block in blocks:
		assert_eq(block.kind, Block.Kind.HIDDEN, block.name)
		if block.get_parent().name == &"Floor":
			assert_true(block.is_in_group(&"surface_stone"), "steps on %s" % block.name)


## Every direction from places along the whole way ends at the front of a surface, and that lies where the
## solid blocks are. She sees out of it only into the loggia, into the ramp to the tank room, and through the
## corridor to the bricks at its end.
func test_the_whole_way_is_closed() -> void:
	var shell: Array[String] = _names(["Tunnel", "Turn", "End", "Junction", "WayOut"])
	var props: Array[RID] = _props()
	var holes: Array[String] = []
	for eye: Vector3 in EYES:
		for index: int in 2500:
			var up: float = 1.0 - 2.0 * (index + 0.5) / 2500.0
			var turn: float = index * PI * (3.0 - sqrt(5.0))
			var direction: Vector3 = Vector3(cos(turn) * sqrt(1.0 - up * up), up, sin(turn) * sqrt(1.0 - up * up))
			if _leaves_by_an_opening(eye, direction, props):
				continue
			var hit: Dictionary = _first_hit(eye, direction, shell)
			var first: Vector3 = hit.get("position", eye)
			# A side that is not drawn, such as the back of a drip of mortar, shows what is close behind.
			while not hit.is_empty() and not _shows_front(hit, direction) and first.distance_to(hit["position"] as Vector3) < 0.3:
				hit = _first_hit((hit["position"] as Vector3) + direction * 0.0005, direction, shell)
			var solid: Dictionary = _solid_ray(eye, eye + direction * 80.0, props)
			if hit.is_empty() or not _shows_front(hit, direction):
				holes.append("from %.1v towards %.2v, %s" % [eye, direction, hit.get("mesh", "nothing")])
			elif solid.is_empty():
				holes.append("from %.1v towards %.2v, no block" % [eye, direction])
			elif eye.distance_to(hit["position"] as Vector3) > eye.distance_to(solid["position"] as Vector3) + HOLE_M:
				# At a sharp angle a hollow is long. Measured straight into the wall it is not deep.
				var behind: float = ((solid["position"] as Vector3) - (hit["position"] as Vector3)).dot(solid["normal"] as Vector3)
				var on_sill: bool = Vector2(solid["position"].x, solid["position"].y).distance_to(SILL_EDGE) < 0.12
				if behind > HOLE_M and not on_sill:
					holes.append("from %.1v towards %.2v, %s lies %.2f m behind the block" % [eye, direction, hit["mesh"], behind])
	assert_eq(holes.slice(0, 8), [] as Array[String], "%d rays" % holes.size())


func test_the_floor_is_seen_where_it_is_solid() -> void:
	var ground: Array[String] = _names(["Tunnel", "Turn", "End", "Junction", "Things"])
	var wrong: Array[String] = []
	var asked: int = 0
	for place: Vector3 in _places_on_the_floor():
		var from: Vector3 = place + Vector3.UP * 0.6
		var on_steps: bool = (_solid_ray(from, from + Vector3.DOWN)["collider"] as Block).form == Block.Form.RAMP
		var seen: float = _height_below(from, ground)
		asked += 1
		if absf(seen - place.y) > (STEP_TOLERANCE if on_steps else FLOOR_TOLERANCE):
			wrong.append("at %.2v the model has %.2f" % [place, seen])
	assert_gt(asked, 600)
	assert_eq(wrong.slice(0, 12), [] as Array[String], "%d of %d places" % [wrong.size(), asked])


## Nothing that is seen stands in the way where a body can go: the player would walk through it.
func test_nothing_seen_stands_in_the_free_space() -> void:
	var ball: SphereShape3D = SphereShape3D.new()
	ball.radius = 0.075
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	var asked: Dictionary[Vector3i, bool] = {}
	var props: Array[RID] = _props()
	var loose: Array[String] = []
	for part: MeshInstance3D in _meshes():
		for point: Vector3 in _faces[part.name]:
			var cell: Vector3i = Vector3i((point / 0.04).round())
			if asked.has(cell) or _way_back.get_number(point) != WayBack.NUMBER:
				continue
			asked[cell] = true
			var ground: float = _floor_below(point + Vector3.UP * 0.1, props)
			if point.y < ground + 0.075 or point.y > ground + STRAIGHT_M:
				continue
			query.transform.origin = point
			if _way_back.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
				loose.append("%s %.2v" % [part.name, point])
	assert_gt(asked.size(), 5_000)
	assert_eq(loose.slice(0, 12), [] as Array[String], "%d places" % loose.size())


## Also close beside the walls, where the axis of her body is 0.3 m away from them.
func test_the_vault_leaves_her_room_to_stand() -> void:
	var shell: Array[String] = _names(["Tunnel", "Turn", "End", "Junction"])
	var low: Array[String] = []
	var least: float = INF
	for place: Vector3 in _places_on_the_floor([Vector2(-24.4, -23.1), Vector2(-28.6, -27.4), Vector2(-79.3, -78.7)]):
		var hit: Dictionary = _first_hit(place + Vector3.UP * 0.8, Vector3.UP, shell)
		var room: float = (hit["position"] as Vector3).y - place.y if not hit.is_empty() else INF
		least = minf(least, room)
		if room < STAND_M:
			low.append("%.2f m at %.2v" % [room, place])
	gut.p("at least %.2f m" % least)
	assert_eq(low.slice(0, 12), [] as Array[String], "%d places" % low.size())


## The head of an arrow is wider than its shaft and lies at the end to which it points.
func test_the_marks_point_to_where_they_say() -> void:
	for arrow: Array in ARROWS:
		var tail: Vector3 = arrow[1]
		var head: Vector3 = arrow[2]
		var way: Vector3 = tail.direction_to(head)
		var long: float = tail.distance_to(head)
		# How far the paint reaches above and below the line of the shaft, near each end.
		var at_tail: Vector2 = Vector2.ZERO
		var at_head: Vector2 = Vector2.ZERO
		for point: Vector3 in _faces[arrow[0]]:
			var from_tail: Vector3 = point - tail
			var along: float = from_tail.dot(way)
			var up: float = from_tail.y
			if absf(from_tail.dot(way.cross(Vector3.UP))) > 0.05 or absf(up) > 0.14 or along < -0.05 or along > long + 0.05:
				continue
			if along < 0.25:
				at_tail = Vector2(minf(at_tail.x, up), maxf(at_tail.y, up))
			elif along > long - 0.25:
				at_head = Vector2(minf(at_head.x, up), maxf(at_head.y, up))
		var what: String = "%s from %.1v to %.1v: %.2v and %.2v" % [arrow[0], tail, head, at_tail, at_head]
		assert_true(at_head.x < -SHAFT_HALF_M and at_head.y > SHAFT_HALF_M, "a head: " + what)
		assert_true(at_tail.x > -SHAFT_HALF_M or at_tail.y < SHAFT_HALF_M, "none at the other end: " + what)


## The remark on the way back is said by whoever looks at the first mark.
func test_the_marker_of_the_remark_is_on_the_first_mark() -> void:
	var marker: Marker3D = _way_back.get_node("Markers/AsideWayBack")
	var mark: AABB = _bounds("Marks_Junction")
	assert_true(mark.grow(0.05).has_point(marker.global_position), "%.2v in %s" % [marker.global_position, mark])
	var from: Vector3 = Vector3(-21.0, 7.5, -79.0)
	var hit: Dictionary = _solid_ray(from, marker.global_position + Vector3.LEFT * 0.2)
	assert_lt((hit["position"] as Vector3).distance_to(marker.global_position), 0.1, "seen from the ramp")


## She runs out of its light into the dark, and nothing at the other end tells her what waits there.
func test_one_oil_lantern_burns_at_the_beginning_and_none_at_the_end() -> void:
	var lamps: Array[Node] = _way_back.find_children("*", "Light3D", true, false)
	assert_eq(lamps.size(), 1)
	var lamp: ZoneLamp = lamps[0]
	assert_eq(lamp.source, ZoneLamp.Source.OIL, "it does not know the water")
	assert_has(ZoneLamp.all(get_tree()), lamp)
	var hanger: Vector3 = lamp.global_position + lamp.hanger
	var into_wall: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, lamp.turn) * 0.25
	assert_false(_solid_ray(lamp.global_position, hanger + into_wall).is_empty(), "it hangs on a wall")
	assert_lt(lamp.global_position.z, -80.0)


func test_no_mesh_is_reached_by_too_many_lamps() -> void:
	add_child_autofree(ZONE_6.instantiate())
	var lamps: Array[OmniLight3D] = []
	for node: Node in get_tree().root.find_children("*", "OmniLight3D", true, false):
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
		assert_lt((part.global_transform * part.get_aabb()).get_longest_axis_size(), MAX_PIECE_M, part.name)
		for surface: int in part.mesh.get_surface_count():
			var material: Material = part.get_active_material(surface)
			assert_true(material != null and material.resource_path.begins_with("res://materials/"), "%s, surface %d" % [part.name, surface])
	gut.p("%d triangles" % total)
	assert_lt(total, MAX_TRIANGLES)


func test_only_what_is_near_and_in_view_is_drawn() -> void:
	var camera: Camera3D = add_child_autofree(Camera3D.new())
	camera.fov = 75.0
	for look: Array in [
		[Vector3(MIDDLE_X, 7.8, -87.0), Vector3.BACK], [Vector3(MIDDLE_X, 7.8, -55.0), Vector3.BACK],
		[Vector3(MIDDLE_X, 7.8, -30.0), Vector3.FORWARD], [Vector3(-19.0, 7.2, MIDDLE_Z), Vector3.RIGHT],
	]:
		camera.look_at_from_position(look[0] as Vector3, (look[0] as Vector3) + (look[1] as Vector3))
		var triangles: int = 0
		var things: int = 0
		for part: MeshInstance3D in _meshes():
			var box: AABB = part.global_transform * part.get_aabb()
			var is_near: bool = part.visibility_range_end == 0.0 or box.get_center().distance_to(camera.global_position) < part.visibility_range_end
			var in_view: bool = camera.get_frustum().all(func(plane: Plane) -> bool: return plane.distance_to(box.get_support(-plane.normal)) < 0.0)
			triangles += _faces[part.name].size() / 3 if is_near and in_view else 0
			things += 1 if is_near and part.name.begins_with("Things_") else 0
		gut.p("%d triangles from %.1v" % [triangles, look[0]])
		assert_between(triangles, 1000, MAX_TRIANGLES_IN_VIEW, str(look[0]))
		assert_between(things, 1, 4, "small things far away are not drawn")


## The tunnel has a number of its own for the echo, the sounds and the air, and the corridor below its end
## belongs to zone 5. The zones do not know the tunnel.
func test_every_place_on_the_way_has_its_number() -> void:
	for eye: Vector3 in EYES:
		var expected: int = WayBack.NUMBER if eye.y > 5.5 and eye.x < -8.4 else WayBack.CORRIDOR_ZONE
		assert_eq(WayBack.number_at(get_tree(), eye), expected, "at %.1v" % eye)
	for place: Vector3 in _places_on_the_floor():
		assert_eq(WayBack.number_at(get_tree(), place + Vector3.UP * 0.9), WayBack.NUMBER, "at %.1v" % place)
	assert_eq(WayBack.number_at(get_tree(), Vector3(0.0, 0.2, -50.0)), 5, "elsewhere the zones are asked")


func _meshes() -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	for node: Node in _way_back.get_node("Model").find_children("*", "MeshInstance3D", true, false):
		result.append(node as MeshInstance3D)
	return result


## The corridor of zone 5 with the shaft.
func _corridor() -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	for node: Node in _zone.get_node("Model").find_children("WayOut*", "MeshInstance3D", true, false):
		result.append(node as MeshInstance3D)
	return result


## The names of all meshes that begin so.
func _names(beginnings: Array[String]) -> Array[String]:
	var result: Array[String] = []
	for mesh_name: String in _solids:
		if beginnings.any(func(beginning: String) -> bool: return mesh_name.begins_with(beginning)):
			result.append(mesh_name)
	return result


func _bounds(mesh_name: String) -> AABB:
	var part: MeshInstance3D = _way_back.get_node("Model").find_child(mesh_name, true, false)
	return part.global_transform * part.get_aabb()


## Places on the floors 0.35 m apart, beside the pipe, the gutter and what else lies there: across the tunnel (x), across
## its last part (z) and across the ramp (z).
func _places_on_the_floor(across: Array[Vector2] = [Vector2(-24.0, -23.3), Vector2(-28.8, -27.4), Vector2(-79.2, -78.8)]) -> Array[Vector3]:
	var above: Array[Vector3] = []
	for share: float in [0.0, 0.5, 1.0]:
		for row: int in 168:
			above.append(Vector3(lerpf(across[0].x, across[0].y, share), TUNNEL_Y, -88.5 + 0.35 * row))
		for column: int in 43:
			above.append(Vector3(-23.0 + 0.35 * column, TUNNEL_Y, lerpf(across[1].x, across[1].y, share)))
		for column: int in 5:
			above.append(Vector3(-22.6 + 0.35 * column, TUNNEL_Y, lerpf(across[2].x, across[2].y, share)))
	var result: Array[Vector3] = []
	for place: Vector3 in above:
		var hit: Dictionary = _solid_ray(place + Vector3.UP, place + Vector3.DOWN * 1.5)
		if not hit.is_empty() and (hit["collider"] as Node).get_parent().name == &"Floor":
			result.append(hit["position"] as Vector3)
	return result


func _solid_ray(from: Vector3, to: Vector3, without: Array[RID] = []) -> Dictionary:
	return _way_back.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1, without))


## The pipe, the lanterns, the bench and what has fallen down.
func _props() -> Array[RID]:
	var result: Array[RID] = []
	for body: Node in _way_back.get_node("Props").find_children("*", "Block", true, false):
		result.append((body as Block).get_rid())
	return result


func _floor_below(from: Vector3, without: Array[RID]) -> float:
	var hit: Dictionary = _solid_ray(from, from + Vector3.DOWN * 4.0, without)
	return (hit["position"] as Vector3).y if not hit.is_empty() else -INF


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


func _leaves_by_an_opening(eye: Vector3, direction: Vector3, props: Array[RID]) -> bool:
	var end: Vector3 = eye + direction * 80.0
	for opening: AABB in [
		AABB(Vector3(-25.0, TUNNEL_Y, LOGGIA_Z - 0.1), Vector3(2.2, 2.35, 0.1)),
		AABB(Vector3(JUNCTION_X, 5.8, -79.6), Vector3(0.1, 2.4, 1.2)),
		AABB(Vector3(-8.0, CORRIDOR_Y, BRICKED_UP_Z), Vector3(1.2, 2.0, 0.1)),
		# From the shaft along the corridor to the old rungs, which test_zone_5_look.gd looks at.
		AABB(Vector3(-6.2, CORRIDOR_Y, -28.9), Vector3(0.1, 2.0, 1.8)),
	]:
		var at: Variant = opening.grow(0.03).intersects_segment(eye, end)
		if at == null:
			continue
		var solid: Dictionary = _solid_ray(eye, end, props)
		if solid.is_empty() or eye.distance_to(solid["position"] as Vector3) > eye.distance_to(at as Vector3) - 0.05:
			return true
	return false
