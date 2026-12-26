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
const BALANCE: Balance = preload("res://data/balance.tres")
## How far a link or a strap reaches from the axis of its chain.
const CHAIN_REACH: float = 0.11

var _model: Node3D
var _faces: Dictionary[String, PackedVector3Array] = {}
## What rises with the lowest tier, at rest, and what stays.
var _moving: Dictionary[String, PackedVector3Array] = {}
var _fixed: Dictionary[String, PackedVector3Array] = {}
var _all: TriangleMesh
var _decks: TriangleMesh
var _heights: Array[float] = []


func before_all() -> void:
	_model = MODEL.instantiate()
	var every_face: PackedVector3Array = []
	var deck_faces: PackedVector3Array = []
	add_child(_model)
	_faces = HallParts.faces(_model)
	_moving = HallParts.faces(_model.get_node("LowestTier"))
	for mesh_name: String in _faces:
		if not _moving.has(mesh_name):
			_fixed[mesh_name] = _faces[mesh_name]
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
func _intruders(box: AABB, among: Dictionary[String, PackedVector3Array] = _faces) -> Array[String]:
	var result: Array[String] = []
	for mesh_name: String in among:
		var faces: PackedVector3Array = among[mesh_name]
		for i: int in range(0, faces.size(), 3):
			var bounds: AABB = AABB(faces[i], Vector3.ZERO).expand(faces[i + 1]).expand(faces[i + 2])
			if bounds.intersects(box):
				result.append("%s at %s" % [mesh_name, bounds.get_center()])
	return result


func _box(from: Vector3, to: Vector3) -> AABB:
	return AABB(from, to - from).abs()


## The same for the lowest tier alone after it has risen.
func _intruders_of_lifted_tier(box: AABB) -> Array[String]:
	return _intruders(AABB(box.position + Vector3.DOWN * BALANCE.lowest_tier_lift_m, box.size), _moving)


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


func test_the_lowest_tier_is_all_that_rises() -> void:
	var lowest: Node3D = _model.get_node("LowestTier")
	assert_eq(lowest.transform, Transform3D.IDENTITY)
	for mesh_name: String in _moving:
		for corner: Vector3 in _moving[mesh_name]:
			if corner.y < _heights[0] - 0.35 or corner.y > _heights[0] + 1.25:
				fail_test("%s at %s is not at the height of the lowest tier" % [mesh_name, corner])
				break
	for instance: MeshInstance3D in _meshes():
		for kind: String in ["Chains", "Stairs", "Ladders", "WinchRope", "EndBridge", "Tier2", "Tier3", "Frame2", "Frame3"]:
			if instance.name.begins_with(kind):
				assert_false(lowest.is_ancestor_of(instance), "%s stays" % instance.name)
	for side: int in [-1, 1]:
		for end: int in [-1, 1]:
			var drum: AABB = AABB(Vector3(side * 4.9, _heights[0] + 0.72, end * 20.62), Vector3.ZERO).grow(0.3)
			var kinds: Dictionary[String, bool] = {}
			for text: String in _intruders(drum, _moving):
				kinds[text.get_slice("_", 0)] = true
			for kind: String in ["Iron1", "Frame1", "Ropes1"]:
				assert_has(kinds, kind, "winch at side %d, end %d" % [side, end])


## Of what stays, only the hangers, the ways up and the ropes of the winches reach into the
## height of the lowest tier.
func test_nothing_of_the_lowest_tier_stays_behind() -> void:
	var axes: Array[Vector2] = _hanger_axes()
	var band: AABB = _box(Vector3(-6.75, _heights[0] - 0.3, -21.1), Vector3(6.75, _heights[0] + 1.2, 21.1))
	var kinds: Dictionary[String, int] = {}
	for mesh_name: String in _fixed:
		var faces: PackedVector3Array = _fixed[mesh_name]
		for i: int in range(0, faces.size(), 3):
			var bounds: AABB = AABB(faces[i], Vector3.ZERO).expand(faces[i + 1]).expand(faces[i + 2])
			if not bounds.intersects(band):
				continue
			var kind: String = mesh_name.get_slice("_", 0)
			kinds[kind] = kinds.get(kind, 0) + 1
			var at: Vector3 = bounds.get_center()
			if kind in ["Stairs1", "Ladders", "WinchRope"] or _is_at_hanger(at, axes):
				continue
			if kind == "Ropes" and _is_at_quay_ladder(at):
				continue
			fail_test("%s at %s should rise with the lowest tier" % [mesh_name, at])
			break
	for kind: String in ["Chains", "Iron", "Stairs1", "Ladders", "WinchRope"]:
		assert_has(kinds, kind)


func test_the_lifted_tier_touches_nothing_that_stays() -> void:
	var axes: Array[Vector2] = _hanger_axes()
	for share: float in [0.0, 0.5, 1.0]:
		var lift: float = BALANCE.lowest_tier_lift_m * share
		var lifted: Dictionary[String, PackedVector3Array] = {}
		for mesh_name: String in _moving:
			lifted[mesh_name] = Transform3D(Basis.IDENTITY, Vector3.UP * lift) * _moving[mesh_name]
		var ropes: Dictionary[String, bool] = {}
		var hangers: int = 0
		var wrong: Dictionary[String, Vector3] = {}
		for contact: Dictionary in _contacts(lifted, _fixed):
			var at: Vector3 = contact["at"]
			var stays: String = contact["second"]
			var moves: String = contact["first"]
			if _is_at_hanger(at, axes):
				hangers += 1
			elif stays.begins_with("WinchRope"):
				ropes[stays] = true
			elif stays.begins_with("Stairs1") and at.y < _heights[0] + lift + 0.05 and not moves.begins_with("Iron1"):
				pass
			elif stays.begins_with("Ladders") and _is_at_quay_ladder(at):
				pass
			elif not wrong.has("%s and %s" % [moves, stays]):
				wrong["%s and %s" % [moves, stays]] = at
		assert_eq(wrong, {} as Dictionary[String, Vector3], "contacts at a lift of %.2f m" % lift)
		assert_gt(hangers, 0, "the chains go through the straps")


func test_the_lifted_tier_stays_below_lamps_and_beams() -> void:
	for values: Array in HallLayout.section("lamps")["under_tier_2"]:
		var lamp: Vector3 = HallLayout.vector(values)
		var space: AABB = _box(lamp + Vector3(-0.25, -0.75, -0.25), lamp + Vector3(0.25, 0.1, 0.25))
		assert_eq(_intruders_of_lifted_tier(space), [] as Array[String], "lamp at %s" % lamp)
	var top: float = -INF
	for mesh_name: String in _moving:
		for corner: Vector3 in _moving[mesh_name]:
			top = maxf(top, corner.y + BALANCE.lowest_tier_lift_m)
	assert_lt(top, _heights[1] - 0.8, "lifted rails and winches keep below the sheaves")


## Godot shortens the ropes by a scale along y. Both hanging parts then have to end as far
## above the lifted deck as before.
func test_winch_ropes_can_be_shortened() -> void:
	var ropes: Array[MeshInstance3D] = _meshes().filter(
		func(m: MeshInstance3D) -> bool: return m.name.begins_with("WinchRope"))
	assert_eq(ropes.size(), 4)
	var lift: float = BALANCE.lowest_tier_lift_m
	for rope: MeshInstance3D in ropes:
		var place: Vector3 = rope.global_position
		var box: AABB = rope.get_aabb()
		assert_almost_eq(box.end.y, 0.0, 0.001, "%s hangs from its origin" % rope.name)
		var sheave: Array[String] = _intruders(AABB(place, Vector3.ZERO).grow(0.05), _fixed)
		assert_true(sheave.any(func(t: String) -> bool: return t.begins_with("Iron_")), "origin at the sheave")
		var ends: Array[float] = [INF, INF]
		var tops: Array[float] = [-INF, -INF]
		for corner: Vector3 in rope.mesh.get_faces():
			var part: int = int(corner.z > 0.0)
			ends[part] = minf(ends[part], corner.y)
			tops[part] = maxf(tops[part], corner.y)
		var factor: float = 1.0 - lift / -box.position.y
		gut.p("%s: length %.4f m, scale %.4f" % [rope.name, -box.position.y, factor])
		assert_gt(factor, 0.2)
		for part: int in 2:
			assert_almost_eq(tops[part], 0.0, 0.001)
			assert_almost_eq(ends[part] * factor, ends[part] + lift, 0.002, "%s, part %d" % [rope.name, part])
			# The rope over the sheave goes on at the upper end, drum or rod at the lower one.
			var z: float = place.z + (box.end.z - 0.017 if part == 1 else box.position.z + 0.017)
			var above: AABB = AABB(Vector3(place.x, place.y, z), Vector3.ZERO).grow(0.03)
			assert_gt(_intruders(above, _fixed).size(), 0, "%s goes on over the sheave" % rope.name)
			var below: AABB = AABB(Vector3(place.x, place.y + ends[part], z), Vector3.ZERO).grow(0.03)
			assert_gt(_intruders(below, _moving).size(), 0, "%s is held at its lower end" % rope.name)


func test_landings_lead_to_the_doors() -> void:
	var landing: Dictionary = HallLayout.section("landings")
	var floor_y: float = landing["y"]
	var wall: float = landing["z"][1]
	for end: int in [-1, 1]:
		for x: float in [2.1, 2.4, 2.7, 3.0, 3.3]:
			var open: float = 0.0
			var widest: float = 0.0
			for step: int in 305:
				# From the last boards of the tier to the wall.
				var z: float = 20.98 + step * 0.005
				if z > wall - 0.01:
					break
				var y: float = _floor_below(_decks, x, floor_y + 1.0, end * z, 1.1)
				open = open + 0.005 if is_nan(y) else 0.0
				widest = maxf(widest, open)
				if not is_nan(y) and absf(y - floor_y) > 0.02:
					fail_test("board at %.3f, x %.1f, z %.2f" % [y, x, end * z])
			assert_lt(widest, 0.031, "slit between boards at x %.1f, end %d" % [x, end])
		var way: AABB = _box(Vector3(2.1, floor_y + 0.03, end * 20.0), Vector3(3.3, floor_y + HEADROOM, end * wall))
		assert_eq(_intruders(way), [] as Array[String], "free way to the door, end %d" % end)
		for x: float in landing["x"]:
			var from: Vector3 = Vector3(x, floor_y, end * 21.1)
			# Before the upper walkway it ends where the boards slide along the wall, which stand out from it
			# by 0.4 m. The solid rail reaches to the wall at both ends.
			var ends_before: float = 0.66 if end < 0.0 else 0.25
			var gaps: Array[Vector2] = _gaps_in_rail(from, Vector3(x, floor_y, end * (wall - ends_before)))
			assert_eq(gaps, [] as Array[Vector2], "rail beside the landing")
		for x: float in [2.05, 2.7, 3.35]:
			var beams: Array[String] = _intruders(_box(
				Vector3(x - 0.06, floor_y - 0.3, end * 21.2), Vector3(x + 0.06, floor_y - 0.06, end * 22.2)))
			assert_gt(beams.size(), 0, "beam under the landing at x %.2f" % x)


func test_long_ladders_can_be_climbed() -> void:
	var data: Dictionary = HallLayout.section("long_ladders")
	var foot: float = data["bottom_y"]
	var top: float = data["top_y"]
	var ladders: TriangleMesh = TriangleMesh.new()
	var faces: PackedVector3Array = PackedVector3Array()
	for mesh_name: String in _fixed:
		if mesh_name.begins_with("Ladders"):
			faces.append_array(_fixed[mesh_name])
	ladders.create_from_faces(faces)
	for place: Array in data["places"]:
		var x: float = place[0]
		var z: float = place[1]
		var end: float = signf(z)
		var rungs: Array[float] = [foot]
		var first: float = NAN
		for step: int in ceili((top - foot) / 0.004) + 5:
			var y: float = foot + 0.02 + step * 0.004
			var hit: bool = not ladders.intersect_segment(Vector3(x, y, z + end * 0.4), Vector3(x, y, z - end * 0.05)).is_empty()
			if hit and is_nan(first):
				first = y
			elif not hit and not is_nan(first):
				rungs.append((first + y) / 2.0)
				first = NAN
		assert_between(rungs.size(), 15, 25, "rungs of the ladder at z %.2f" % z)
		assert_almost_eq(rungs[-1], top, 0.03, "the last rung is level with the deck")
		var distance: float = (rungs[-1] - foot) / (rungs.size() - 1)
		assert_between(distance, 0.25, 0.32)
		for i: int in range(1, rungs.size()):
			assert_almost_eq(rungs[i] - rungs[i - 1], distance, 0.012, "distance below rung %d" % i)
		var climber: AABB = _box(Vector3(x - 0.3, foot + 0.05, z + end * 0.08), Vector3(x + 0.3, top + HEADROOM, z + end * 0.73))
		assert_eq(_intruders(climber), [] as Array[String], "space for the climber")
		assert_eq(_intruders_of_lifted_tier(climber), [] as Array[String], "the same with the lifted tier")
		var ladder: AABB = _box(Vector3(x - 0.3, foot, z - 0.035), Vector3(x + 0.3, top - 0.5, z + 0.035))
		assert_eq(_intruders(ladder, _moving), [] as Array[String], "the lowest tier keeps clear of the ladder")
		assert_eq(_intruders_of_lifted_tier(ladder), [] as Array[String], "the lifted one as well")
		var step_off: AABB = _box(Vector3(x - 0.3, top + 0.03, z + end * 0.3), Vector3(x + 0.3, top + HEADROOM, end * 19.5))
		assert_eq(_intruders(step_off), [] as Array[String], "way from the ladder to the deck")
		for hand: int in [-1, 1]:
			var pole: AABB = AABB(Vector3(x + hand * 0.33, top + 0.9, z), Vector3.ZERO).grow(0.03)
			assert_gt(_intruders(pole, _fixed).size(), 0, "the poles are handholds above the deck")


func test_rails_are_open_only_where_people_pass() -> void:
	var landing_x: Array = HallLayout.section("landings")["x"]
	for tier: int in [1, 2, 3]:
		var y: float = _heights[tier - 1]
		for side: int in [-1, 1]:
			var expected: Array[Vector2] = []
			for z: float in HallLayout.section("tiers")["bridge_z"]:
				expected.append(Vector2(z - 0.75, z + 0.75))
			var gaps: Array[Vector2] = _gaps_in_rail(Vector3(side * 1.545, y, -20.9), Vector3(side * 1.545, y, 20.9))
			_assert_gaps(gaps, -20.9, expected, "tier %d, side %d, along the canal" % [tier, side])
			for end: int in [-1, 1]:
				expected.clear()
				if tier == 2 and side > 0:
					# The posts stand on the landing.
					expected.append(Vector2(float(landing_x[0]) + 0.08, float(landing_x[1]) - 0.08))
				for place: Array in HallLayout.section("long_ladders")["places"]:
					var x: float = place[0]
					if tier == 2 and x * side > 0.0 and float(place[1]) * end > 0.0:
						expected.append(Vector2(absf(x) - 0.375, absf(x) + 0.375))
				gaps = _gaps_in_rail(Vector3(side * 1.6, y, end * 21.06), Vector3(side * 6.4, y, end * 21.06))
				_assert_gaps(gaps, 1.6, expected, "tier %d, side %d, end %d" % [tier, side, end])


## Gaps are measured from the start of a rail, the expected ones from the middle of the hall.
func _assert_gaps(gaps: Array[Vector2], start: float, expected: Array[Vector2], where: String) -> void:
	assert_eq(gaps.size(), expected.size(), "number of gaps: %s" % where)
	for i: int in mini(gaps.size(), expected.size()):
		assert_almost_eq(gaps[i].x + start, expected[i].x, 0.1, "gap begins: %s" % where)
		assert_almost_eq(gaps[i].y + start, expected[i].y, 0.1, "gap ends: %s" % where)


## The stretches of a line across or along the hall above which no post, rope or bar of a
## rail runs, as distances from the start of the line. The line lies at the height of a deck.
func _gaps_in_rail(from: Vector3, to: Vector3) -> Array[Vector2]:
	const STEP: float = 0.02
	var axis: int = (to - from).abs().max_axis_index()
	var direction: float = signf(to[axis] - from[axis])
	var line: AABB = _box(from + Vector3.UP * 0.35, to + Vector3.UP).grow(0.07)
	var covered: PackedByteArray = PackedByteArray()
	covered.resize(ceili(from.distance_to(to) / STEP))
	for mesh_name: String in _faces:
		if mesh_name.begins_with("Chains") or mesh_name.begins_with("Ladders"):
			continue
		var faces: PackedVector3Array = _faces[mesh_name]
		for i: int in range(0, faces.size(), 3):
			var bounds: AABB = AABB(faces[i], Vector3.ZERO).expand(faces[i + 1]).expand(faces[i + 2])
			if bounds.intersects(line):
				var a: float = (bounds.position[axis] - from[axis]) * direction / STEP
				var b: float = (bounds.end[axis] - from[axis]) * direction / STEP
				for step: int in range(maxi(floori(minf(a, b)), 0), mini(ceili(maxf(a, b)), covered.size())):
					covered[step] = 1
	covered.append(1)
	var result: Array[Vector2] = []
	var closed_until: int = 0
	for step: int in covered.size():
		if covered[step] == 1:
			if step - closed_until > 3:
				result.append(Vector2(closed_until, step) * STEP)
			closed_until = step + 1
	return result


## The places (x, z) of all chains and rods: what stays and stands upright between the rails
## of the lifted tier and the sheaves.
func _hanger_axes() -> Array[Vector2]:
	var columns: Array[Rect2] = []
	for mesh_name: String in _fixed:
		if not (mesh_name.begins_with("Chains") or mesh_name.begins_with("Iron")):
			continue
		for corner: Vector3 in _fixed[mesh_name]:
			if corner.y < 3.65 or corner.y > 4.8:
				continue
			var place: Vector2 = Vector2(corner.x, corner.z)
			var index: int = columns.find_custom(
				func(c: Rect2) -> bool: return c.get_center().distance_to(place) < 0.25)
			if index < 0:
				columns.append(Rect2(place, Vector2.ZERO))
			else:
				columns[index] = columns[index].expand(place)
	var result: Array[Vector2] = []
	for column: Rect2 in columns:
		assert_lt(column.size.length(), 0.25, "only chains and rods at %s" % column.get_center())
		result.append(column.get_center())
	return result


func _is_at_hanger(at: Vector3, axes: Array[Vector2]) -> bool:
	return axes.any(func(axis: Vector2) -> bool: return axis.distance_to(Vector2(at.x, at.z)) < CHAIN_REACH)


func _is_at_quay_ladder(at: Vector3) -> bool:
	var places: Array = HallLayout.section("quay_ladders")["places"]
	return places.any(func(place: Array) -> bool:
		return at.x * float(place[0]) > 6.0 and absf(at.z - float(place[1])) < 0.4)


## Where edges of the first meshes go through faces of the second or the other way round.
func _contacts(first: Dictionary[String, PackedVector3Array], second: Dictionary[String, PackedVector3Array]) -> Array[Dictionary]:
	var result: Array[Dictionary] = _pierced(first, second)
	for contact: Dictionary in _pierced(second, first):
		result.append({"first": contact["second"], "second": contact["first"], "at": contact["at"]})
	return result


func _pierced(edges_of: Dictionary[String, PackedVector3Array], faces_of: Dictionary[String, PackedVector3Array]) -> Array[Dictionary]:
	var all: PackedVector3Array = PackedVector3Array()
	var names: Array[String] = []
	var ends: PackedInt32Array = PackedInt32Array()
	for mesh_name: String in faces_of:
		all.append_array(faces_of[mesh_name])
		names.append(mesh_name)
		ends.append(all.size() / 3)
	var solid: TriangleMesh = TriangleMesh.new()
	solid.create_from_faces(all)
	var bounds: AABB = AABB(all[0], Vector3.ZERO)
	for corner: Vector3 in all:
		bounds = bounds.expand(corner)
	var result: Array[Dictionary] = []
	for mesh_name: String in edges_of:
		var faces: PackedVector3Array = edges_of[mesh_name]
		for i: int in faces.size():
			var a: Vector3 = faces[i]
			var b: Vector3 = faces[i - 2 if i % 3 == 2 else i + 1]
			if bounds.intersects_segment(a, b) == null:
				continue
			var hit: Dictionary = solid.intersect_segment(a, b)
			if not hit.is_empty():
				result.append({
					"first": mesh_name, "second": names[ends.bsearch(int(hit["face_index"]), false)], "at": hit["position"]})
	return result
