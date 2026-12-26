extends GutTest
## The solid body of the hall: it agrees with what the models show, a person can walk
## everywhere she should and leaves the hall only through its openings.

const ZONE: PackedScene = preload("res://level/zones/zone_3_hall.tscn")
const BALANCE: Balance = preload("res://data/balance.tres")
## Ground and moving ground.
const SOLID: int = 3
const RADIUS: float = 0.3
## How far solid and visible floors may differ. Silt is soft: at the foot of the canal walls it
## lies higher than the bed.
const TOLERANCE: float = 0.12
const SILT_TOLERANCE: float = 0.15
## A visible wall may stand out from the solid one by less than the body is thick.
const WALL_TOLERANCE: float = 0.23
## The grid on which people are sent through the hall, and the lift of their feet over a slope.
const GRID: float = 0.25
const FEET: float = 0.06
const DIRECTIONS: Array[Vector3] = [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]

var _zone: Zone
var _space: PhysicsDirectSpaceState3D
var _body: PhysicsShapeQueryParameters3D
var _faces: Dictionary[String, PackedVector3Array] = {}
var _tiers: Dictionary = HallLayout.section("tiers")
var _decks: Array = _tiers["deck_y"]
var _reached: Dictionary[Vector3i, Vector3] = {}


func before_all() -> void:
	_zone = ZONE.instantiate()
	add_child(_zone)
	_faces = HallParts.faces(_zone.get_node("Hall"))
	await wait_physics_frames(2)
	_space = _zone.get_world_3d().direct_space_state
	var capsule: CapsuleShape3D = CapsuleShape3D.new()
	capsule.radius = RADIUS
	capsule.height = BALANCE.stand_height_m
	_body = PhysicsShapeQueryParameters3D.new()
	_body.shape = capsule
	_body.collision_mask = SOLID
	_reached = _walk_everywhere(_marker("Entry"), true)


func after_all() -> void:
	_zone.free()


# --- Helpers ------------------------------------------------------------------------------


func _marker(title: String) -> Vector3:
	return (_zone.get_node("Markers/" + title) as Marker3D).global_position


func _rungs() -> Array[Rungs]:
	var result: Array[Rungs] = []
	result.assign(_zone.find_children("*", "Rungs", true, false))
	return result


## Height of the first solid below a point, or NAN.
func _solid_below(from: Vector3, depth: float = 14.0) -> float:
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * depth, SOLID)
	var hit: Dictionary = _space.intersect_ray(ray)
	return NAN if hit.is_empty() else (hit["position"] as Vector3).y


func _seen(from: Vector3, to: Vector3, mesh: TriangleMesh) -> Vector3:
	var hit: Dictionary = mesh.intersect_segment(from, to)
	return Vector3.INF if hit.is_empty() else hit["position"]


## All faces of the meshes whose names begin with one of the words.
func _mesh_of(words: PackedStringArray) -> TriangleMesh:
	var faces: PackedVector3Array = []
	for title: String in _faces:
		for word: String in words:
			if title.begins_with(word):
				faces.append_array(_faces[title])
				break
	var mesh: TriangleMesh = TriangleMesh.new()
	mesh.create_from_faces(faces)
	return mesh


## Whether a standing person has room with her feet here.
func _fits(feet: Vector3) -> bool:
	_body.transform.origin = feet + Vector3.UP * (BALANCE.stand_height_m * 0.5)
	_body.motion = Vector3.ZERO
	return _space.intersect_shape(_body, 1).is_empty()


## Where a standing person comes to who is pushed along a line. The engine casts long ways
## less exactly, so she goes in short steps.
func _push(feet: Vector3, motion: Vector3) -> Vector3:
	var steps: int = ceili(motion.length() / GRID)
	_body.motion = motion / steps
	for step: int in steps:
		_body.transform.origin = feet + Vector3.UP * (BALANCE.stand_height_m * 0.5)
		var share: float = _space.cast_motion(_body)[0]
		if share < 1.0:
			return feet + _body.motion * share
		# A cast that starts in contact with a wall would go through it.
		_body.transform.origin += _body.motion
		if not _space.intersect_shape(_body, 1).is_empty():
			return feet
		feet += _body.motion
	return feet


func _key(feet: Vector3) -> Vector3i:
	return Vector3i(roundi(feet.x / GRID), roundi(feet.y / 0.3), roundi(feet.z / GRID))


## The place one step on, or INF if something is in the way. She climbs steps of the height in
## the balance values and falls off edges.
func _step(feet: Vector3, direction: Vector3) -> Vector3:
	for lift: float in [FEET, BALANCE.step_height_m]:
		var start: Vector3 = feet + Vector3.UP * lift
		if not _push(start, direction * GRID).is_equal_approx(start + direction * GRID):
			continue
		var there: Vector3 = start + direction * GRID
		there.y = _solid_below(there + Vector3.UP * 0.1)
		if is_nan(there.y):
			return there
		# On a corner between two slopes her round foot stands a little higher.
		for up: float in [FEET, 0.15, 0.25]:
			if _fits(there + Vector3.UP * up):
				return there
	return Vector3.INF


## In the doorways and tunnels behind the end walls.
func _is_outside(feet: Vector3) -> bool:
	return absf(feet.z) > 22.45


## Every place of the grid that a person can get to from the start, also by climbing if she may.
## She does not go on behind the end walls.
func _walk_everywhere(start: Vector3, climbs: bool) -> Dictionary[Vector3i, Vector3]:
	var result: Dictionary[Vector3i, Vector3] = {}
	var next: Array[Vector3] = [_on_grid(start)]
	var ladders: Array[Rungs] = _rungs() if climbs else ([] as Array[Rungs])
	while not next.is_empty():
		var feet: Vector3 = next.pop_back()
		var key: Vector3i = _key(feet)
		if result.has(key):
			continue
		result[key] = feet
		if is_nan(feet.y) or _is_outside(feet):
			continue
		for direction: Vector3 in DIRECTIONS:
			var there: Vector3 = _step(feet, direction)
			if there != Vector3.INF and not result.has(_key(there)):
				next.append(there)
		for ladder: Rungs in ladders:
			var ends: Array[Vector3] = [ladder.climber_at(0.0), ladder.get_landing()]
			for index: int in 2:
				if feet.distance_to(ends[index]) < GRID * 1.5:
					var other: Vector3 = _on_grid(ends[1 - index])
					if other != Vector3.INF and not result.has(_key(other)):
						next.append(other)
	return result


## The nearest place of the grid where a person has room on a floor of the same height.
func _on_grid(feet: Vector3) -> Vector3:
	var best: Vector3 = Vector3.INF
	for x: float in [floorf(feet.x / GRID), ceilf(feet.x / GRID)]:
		for z: float in [floorf(feet.z / GRID), ceilf(feet.z / GRID)]:
			var place: Vector3 = Vector3(x * GRID, feet.y, z * GRID)
			var y: float = _solid_below(place + Vector3.UP * 0.2, 0.4)
			if not is_nan(y) and _fits(place + Vector3.UP * FEET) and feet.distance_to(place) < feet.distance_to(best):
				best = place
	return best


func _is_reached(feet: Vector3) -> bool:
	return _reached.values().any(func(place: Vector3) -> bool: return place.distance_to(feet) < GRID * 1.5)


## The index of the tier whose deck is at this height, or -1.
func _tier_of(y: float) -> int:
	return _decks.find_custom(func(deck: float) -> bool: return absf(deck - y) < 0.1)


## The openings that the model of the tiers has above the stairs, for the given tier.
func _stairs_to(tier: int) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for stair: Dictionary in HallLayout.data()["stairs"]:
		if int(stair["from_tier"]) == tier - 1:
			result.append(stair)
	return result


func _middle_of(stair: Dictionary) -> Vector3:
	return Vector3(stair["x"], _decks[int(stair["from_tier"])], (float(stair["foot_z"]) + float(stair["head_z"])) * 0.5)


# --- Size and floors ----------------------------------------------------------------------


func test_the_floor_has_the_size_of_the_zone() -> void:
	var bounds: AABB = _zone.get_floor_bounds()
	assert_almost_eq(bounds.size.x, 18.0, 0.01)
	assert_almost_eq(bounds.size.z, 45.0, 0.01)
	assert_almost_eq(bounds.get_center().x, 0.0, 0.01)
	assert_almost_eq(bounds.get_center().z, 0.0, 0.01)


func test_quays_and_bed_are_where_they_are_seen() -> void:
	var ground: TriangleMesh = _mesh_of(["HallBay", "CanalBed", "Tunnel"])
	# Without the loose bricks that lie on it.
	var silt: TriangleMesh = _mesh_of(["CanalBed"])
	var worst: Dictionary[String, float] = {"quay": 0.0, "bed": 0.0, "stairs": 0.0}
	for z_index: int in 176:
		var z: float = -21.875 + z_index * 0.25
		for x_index: int in 35:
			var x: float = -8.5 + x_index * 0.5
			var place: String = "quay" if absf(x) > 3.0 else "bed"
			var from: Vector3 = Vector3(x, 0.35 if absf(x) > 3.0 else -0.95, z)
			var solid: float = _solid_below(from, 3.0)
			var seen: float = _seen(from, from + Vector3.DOWN * 3.0, ground if place == "quay" else silt).y
			if is_nan(solid) or absf(solid - _bed_or_quay(x)) > 0.01:
				# A thing stands here, or the stairs.
				continue
			# In a drought the channel in the silt is full of water.
			seen = maxf(seen, BALANCE.water_level_drought_m)
			worst[place] = maxf(worst[place], absf(solid - seen))
			var allowed: float = SILT_TOLERANCE if place == "bed" and absf(x) > 2.4 else TOLERANCE
			if not absf(solid - seen) <= allowed:
				fail_test("%s at x %.2f, z %.2f: solid %.2f, seen %.2f" % [place, x, z, solid, seen])
	var stairs: Dictionary = HallLayout.section("canal_stairs")
	for place: Array in stairs["places"]:
		var x: float = float(place[0]) * (3.0 - float(stairs["width"]) * 0.5)
		for index: int in 60:
			# The visible edge of a step is worn, so the points keep off the edges.
			var z: float = float(place[1]) + float(place[2]) * (0.05 + index * 0.053)
			var from: Vector3 = Vector3(x, 0.4, z)
			var solid: float = _solid_below(from, 3.0)
			var seen: float = _seen(from, from + Vector3.DOWN * 3.0, ground).y
			worst["stairs"] = maxf(worst["stairs"], absf(solid - seen))
			assert_almost_eq(solid, seen, TOLERANCE, "stairs at x %.2f, z %.2f" % [x, z])
	gut.p("greatest differences: %s" % worst)
	assert_gt(worst["quay"], 0.0, "quays were compared")
	assert_gt(worst["bed"], 0.0, "the bed was compared")


func _bed_or_quay(x: float) -> float:
	var hall: Dictionary = HallLayout.section("hall")
	return hall["quay_y"] if absf(x) > float(hall["canal_half_width"]) else hall["canal_bed_y"]


## On a grid over all decks and bridges: a floor where the model shows boards, none in the
## openings above the stairs and over the canal.
func test_decks_and_bridges_are_where_they_are_seen() -> void:
	var boards: TriangleMesh = _mesh_of(["Tier"])
	for height: float in _decks:
		var both: int = 0
		var only_seen: PackedStringArray = []
		var only_solid: int = 0
		for x_index: int in 67:
			for z_index: int in 209:
				var x: float = -6.6 + x_index * 0.2
				var z: float = -20.8 + z_index * 0.2
				var from: Vector3 = Vector3(x, height + 0.06, z)
				var solid: float = _solid_below(from, 0.2)
				var seen: float = _seen(from, from + Vector3.DOWN * 0.2, boards).y
				if is_nan(solid) and is_finite(seen):
					only_seen.append("(%.1f, %.1f)" % [x, z])
				elif not is_nan(solid) and is_finite(seen):
					both += 1
					if absf(solid - seen) > TOLERANCE:
						fail_test("deck at x %.1f, z %.1f: solid %.2f, seen %.2f" % [x, z, solid, seen])
				elif not is_nan(solid):
					only_solid += 1
		gut.p("deck %.1f: %d points of floor, %d in gaps between boards" % [height, both, only_solid])
		assert_gt(both, 9000, "floor of the tier at %.1f" % height)
		assert_eq(only_seen, PackedStringArray(), "boards without a floor at %.1f" % height)
		assert_lt(float(only_solid) / both, 0.08, "only gaps between boards have a floor but no board, at %.1f" % height)


func test_landings_jetties_and_the_end_bridge_have_floors() -> void:
	var landing: Dictionary = HallLayout.section("landings")
	var places: Array[Vector3] = []
	for end: float in [-1.0, 1.0]:
		for x: float in [float(landing["x"][0]) + 0.06, 2.7, float(landing["x"][1]) - 0.06]:
			for z: float in [float(landing["z"][0]) + 0.01, 21.4, 21.8, 22.2, float(landing["z"][1]) - 0.01]:
				places.append(Vector3(x, landing["y"], end * z))
	var ferry: Dictionary = HallLayout.section("ferry")
	var quay_y: float = HallLayout.section("hall")["quay_y"]
	for berth: Array in ferry["berths"]:
		var side: float = signf(berth[0])
		for x: float in [float(ferry["jetty_end_x"]) + 0.03, 1.8, 2.2, 2.6, 2.97]:
			for z: float in [-0.42, 0.0, 0.42]:
				places.append(Vector3(side * x, quay_y, float(berth[1]) + z))
		var beyond: Vector3 = Vector3(side * (float(ferry["jetty_end_x"]) - 0.02), quay_y + 0.3, berth[1])
		assert_almost_eq(_solid_below(beyond), -1.45, 0.001, "beyond the jetty")
	for x: float in [-2.8, -1.4, -1.0, 0.0, 0.7, 1.3, 2.8]:
		for z: float in [20.6, 21.0, 21.4, 21.8, 22.2]:
			places.append(Vector3(x, quay_y, z))
	var boards: TriangleMesh = _mesh_of(["Tier2", "Jetty", "EndBridge"])
	var gaps: int = 0
	for place: Vector3 in places:
		var from: Vector3 = place + Vector3.UP * 0.1
		assert_almost_eq(_solid_below(from, 1.0), place.y, 0.001, "floor at %s" % place)
		var seen: float = _seen(from, from + Vector3.DOWN * 0.3, boards).y
		if is_finite(seen):
			assert_almost_eq(place.y, seen, TOLERANCE, "board at %s" % place)
		else:
			gaps += 1
	assert_lt(gaps, places.size() / 8, "only gaps between boards show no floor")


# --- Walls --------------------------------------------------------------------------------


## Nobody gets so close to a wall that she could look through it.
func test_visible_walls_do_not_stand_out_from_the_solid_ones() -> void:
	var walls: TriangleMesh = _mesh_of(["HallBay", "HallShell", "Tunnel"])
	var rays: Array[PackedVector3Array] = []
	for y: float in [0.6, 1.5, 3.0]:
		for index: int in 219:
			var z: float = -21.8 + index * 0.2
			for side: float in [-1.0, 1.0]:
				rays.append(PackedVector3Array([Vector3(side * 7.8, y, z), Vector3(side * 10.0, y, z)]))
		for index: int in 26:
			for side: float in [-1.0, 1.0]:
				for end: float in [-1.0, 1.0]:
					rays.append(PackedVector3Array([
						Vector3(side * (3.4 + index * 0.2), y, end * 21.0), Vector3(side * (3.4 + index * 0.2), y, end * 24.0)]))
	for index: int in 85:
		for side: float in [-1.0, 1.0]:
			rays.append(PackedVector3Array([Vector3(0.0, -0.5, -21.0 + index * 0.5), Vector3(side * 4.0, -0.5, -21.0 + index * 0.5)]))
	var compared: int = 0
	for ray: PackedVector3Array in rays:
		var seen: Vector3 = _seen(ray[0], ray[1], walls)
		# The bodies of things and ladders are not walls.
		var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(ray[0], ray[1], SOLID)
		var hit: Dictionary = _space.intersect_ray(query)
		if not hit.is_empty() and (hit["collider"] as Node).get_parent().name in [&"Props", &"Connections"]:
			continue
		if hit.is_empty() and seen == Vector3.INF:
			continue
		compared += 1
		if hit.is_empty():
			# Only the way out of zone 5 is open on the height of these rays.
			assert_between(ray[0].x, -8.0, -6.8, "no solid wall at %s" % ray[0])
			continue
		if seen != Vector3.INF and seen.distance_to(ray[0]) < (hit["position"] as Vector3).distance_to(ray[0]) - WALL_TOLERANCE:
			fail_test("the wall seen at %s stands out from the solid one at %s" % [seen, hit["position"]])
	assert_gt(compared, 1200, "rays that met a wall")


## Pushed against the walls every 10 cm, a person stays in the hall. Only the doorways of the
## layout let her through.
func test_walls_hold() -> void:
	for index: int in 440:
		var z: float = -21.9 + index * 0.1
		for side: float in [-1.0, 1.0]:
			for y: float in [0.3, 2.6, 5.6, 8.8]:
				var end: Vector3 = _push(Vector3(side * 8.2, y + FEET, z), Vector3(side * 3.0, 0.0, 0.0))
				if absf(end.x) > 9.0 - RADIUS + 0.01:
					fail_test("through the side wall at %s" % end)
	var doors: Dictionary = HallLayout.section("openings")
	for end_sign: float in [-1.0, 1.0]:
		for y: float in [0.3, 3.1, 5.6, 8.8]:
			var passed: PackedFloat32Array = []
			for index: int in 173:
				var x: float = -8.6 + index * 0.1
				if y < 1.0 and absf(x) < 3.35:
					continue
				var end: Vector3 = _push(Vector3(x, y + FEET, end_sign * 22.0), Vector3(0.0, 0.0, end_sign * 3.0))
				if absf(end.z) > 22.6:
					passed.append(x)
			var expected: bool = false
			for key: String in doors:
				var door: Dictionary = doors[key]
				if float(door["end"]) == end_sign and is_equal_approx(door["y"], y):
					expected = true
					assert_almost_eq(passed[0], float(door["x"]) - 0.3, 0.11, "%s begins" % key)
					assert_almost_eq(passed[-1], float(door["x"]) + 0.3, 0.11, "%s ends" % key)
			if not expected:
				assert_eq(passed.size(), 0, "way through the end wall %d at height %.1f, x %s" % [end_sign, y, passed])


## The model has the same doorways as the body.
func test_doorways_are_open_in_the_model_too() -> void:
	var walls: TriangleMesh = _mesh_of(["HallBay", "HallShell"])
	var doors: Dictionary = HallLayout.section("openings")
	for key: String in doors:
		var door: Dictionary = doors[key]
		var end: float = door["end"]
		for across: float in [-0.45, 0.0, 0.45]:
			for up: float in [0.1, 1.0, 1.9]:
				var from: Vector3 = Vector3(float(door["x"]) + across * float(door["width"]), float(door["y"]) + up, end * 21.5)
				var to: Vector3 = Vector3(from.x, from.y, end * 22.79)
				assert_eq(_seen(from, to, walls), Vector3.INF, "%s: open at x %.2f, y %.2f in the model" % [key, from.x, from.y])
				var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, SOLID)
				assert_true(_space.intersect_ray(ray).is_empty(), "%s: open at x %.2f, y %.2f" % [key, from.x, from.y])


## The arch is made of flat parts. Wherever a person is pushed in the tunnel, walking or
## swimming, her body stays below the visible arch and between the walls.
func test_tunnels_hold() -> void:
	var radius: float = HallLayout.section("hall")["tunnel_radius"]
	for end: float in [-1.0, 1.0]:
		for z: float in [22.9, 24.5, 26.1]:
			for y: float in [-1.45, -0.6, 0.3, 0.8]:
				for index: int in 24:
					var angle: float = TAU * index / 24.0
					var from: Vector3 = Vector3(0.0, y + 0.02, end * z)
					assert_true(_fits(from), "room in the middle of the tunnel")
					var place: Vector3 = _push(from, Vector3(cos(angle), sin(angle), 0.0) * 5.0)
					var top: Vector2 = Vector2(place.x, place.y + BALANCE.stand_height_m - RADIUS - 0.3)
					assert_lte(absf(place.x), radius - RADIUS + 0.01, "between the walls")
					assert_gte(place.y, -1.46, "above the bed")
					if top.y > 0.0:
						assert_lte(top.length(), radius - RADIUS + 0.01, "under the arch at %s" % place)
	var bed: float = _solid_below(Vector3(1.0, 0.0, 24.0))
	assert_almost_eq(bed, -1.45, 0.001, "bed of the tunnel")
	assert_almost_eq(_solid_below(_marker("ExitTo5") + Vector3.UP * 0.5), _marker("ExitTo5").y, 0.001, "ExitTo5")


# --- Edges of the tiers -------------------------------------------------------------------


## Pushed toward an edge every 5 cm, a person passes only at bridges, landings and ladders.
func test_edges_of_the_tiers_hold() -> void:
	var ladders: Array = HallLayout.section("quay_ladders")["places"]
	var bridge_room: float = float(_tiers["bridge_width"]) * 0.5 - RADIUS + 0.025
	for tier: int in 3:
		var y: float = float(_decks[tier]) + FEET
		for side: float in [-1.0, 1.0]:
			for index: int in 827:
				var z: float = -20.65 + index * 0.05
				var over: Vector3 = _push(Vector3(side * 2.4, y, z), Vector3(side * -2.4, 0.0, 0.0))
				var is_bridge: bool = (_tiers["bridge_z"] as Array).any(func(b: float) -> bool: return absf(z - b) < bridge_room)
				if is_bridge != (absf(over.x) < 0.1):
					fail_test("inner edge of tier %d, side %d, z %.2f: stopped at x %.2f" % [tier + 1, side, z, over.x])
				if absf(z) < 18.85 and (side > 0.0 or absf(z) > 1.5):
					continue
				var from: Vector3 = Vector3(side * 5.95, y, z)
				if not _fits(from):
					continue
				var out: Vector3 = _push(from, Vector3(side * 2.0, 0.0, 0.0))
				var beside: float = INF
				for place: Array in ladders:
					if tier == 0 and float(place[0]) == side:
						beside = minf(beside, absf(float(place[1]) - z))
				if absf(beside - 0.1) < 0.03:
					# She touches the side of the gap.
					continue
				var is_ladder: bool = beside < 0.1
				if is_ladder != (absf(out.x) > 6.5):
					fail_test("outer edge of tier %d, side %d, z %.2f: stopped at x %.2f" % [tier + 1, side, z, out.x])
			for index: int in 84:
				var x: float = side * (1.95 + index * 0.05)
				for end: float in [-1.0, 1.0]:
					var from: Vector3 = Vector3(x, y, end * 20.7)
					if not _fits(from):
						continue
					var out: Vector3 = _push(from, Vector3(0.0, 0.0, end * 0.8))
					if _is_gap_at_the_end(tier, x) != (absf(out.z) > 21.1):
						fail_test("end of tier %d at x %.2f, end %d: stopped at z %.2f" % [tier + 1, x, end, out.z])
	assert_true(_is_gap_at_the_end(1, 2.7) and _is_gap_at_the_end(1, -3.4), "the end rail of the middle tier has gaps")


func _is_gap_at_the_end(tier: int, x: float) -> bool:
	var landing: Array = HallLayout.section("landings")["x"]
	var ladder_x: float = HallLayout.section("long_ladders")["places"][0][0]
	return tier == 1 and ((x > float(landing[0]) + RADIUS + 0.06 and x < float(landing[1]) - RADIUS - 0.06)
			or absf(x - ladder_x) < 0.076)


func test_openings_have_rails_on_three_sides() -> void:
	for tier: int in [2, 3]:
		for stair: Dictionary in _stairs_to(tier):
			var toward: float = signf(float(stair["head_z"]) - float(stair["foot_z"]))
			var middle: Vector3 = _middle_of(stair) + Vector3.UP * FEET
			assert_true(is_nan(_solid_below(middle + Vector3.FORWARD * toward * 0.3, 0.5)), "opening at %s" % middle)
			for offset: float in [-0.4, 0.0, 0.3]:
				for side: float in [-1.0, 1.0]:
					var beside: Vector3 = middle + Vector3(side * 0.95, 0.0, toward * offset)
					assert_gt(absf(_push(beside, Vector3(-side * 0.95, 0.0, 0.0)).x - middle.x), 0.7, "rail beside %s" % middle)
			var behind: Vector3 = middle - Vector3(0.0, 0.0, toward * 1.2)
			assert_gt(absf(_push(behind, Vector3(0.0, 0.0, toward)).z - middle.z), 0.9, "rail at the foot of %s" % middle)
			var before: Vector3 = Vector3(middle.x, middle.y, float(stair["head_z"]) + toward * 0.3)
			assert_almost_eq(_push(before, Vector3(0.0, 0.0, -toward * 0.8)).z, before.z - toward * 0.8, 0.01, "the head of %s is open" % middle)


## The solid front runs from the first to the last post of each row of homes in the model.
func test_homes_are_closed_from_post_to_post() -> void:
	for tier: int in 3:
		var height: float = _decks[tier]
		for side: float in [-1.0, 1.0]:
			var seen_z: PackedFloat32Array = []
			for title: String in _faces:
				if title.begins_with("Homes_%d" % (tier + 1)):
					for point: Vector3 in _faces[title]:
						if signf(point.x) == side and absf(point.x) < 4.8 and point.y < height + 1.6:
							seen_z.append(point.z)
			seen_z.sort()
			var edges: PackedFloat32Array = [seen_z[0]]
			for index: int in range(1, seen_z.size()):
				if seen_z[index] - seen_z[index - 1] > 3.0:
					edges.append_array([seen_z[index - 1], seen_z[index]])
			edges.append(seen_z[-1])
			assert_eq(edges.size(), 2 if side > 0.0 else 4, "rows of tier %d, side %d" % [tier + 1, side])
			for index: int in edges.size():
				# The body behind the front, at a height where nobody passes any more.
				var inward: float = 1.0 if index % 2 == 0 else -1.0
				var inside: Vector3 = Vector3(side * 4.2, height + 1.0, edges[index] + inward * 0.5)
				var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
						inside - Vector3(0.0, 0.0, inward * 1.5), inside, SOLID)
				var hit: Dictionary = _space.intersect_ray(ray)
				assert_false(hit.is_empty(), "end of a row at %s" % inside)
				if not hit.is_empty():
					# Posts keep away from the lamps, so a row can end up to 0.4 m earlier. In the
					# middle of the hall it does not: there the end leaves room for a climber.
					var is_at_end: bool = index == 0 or index == edges.size() - 1
					assert_almost_eq((hit["position"] as Vector3).z, edges[index], 0.45 if is_at_end else 0.1, "end of a row of tier %d" % (tier + 1))
			for index: int in 371:
				var z: float = -18.5 + index * 0.1
				if side < 0.0 and z > edges[1] and z < edges[2]:
					continue
				var end: Vector3 = _push(Vector3(side * 3.0, height + FEET, z), Vector3(side * 2.0, 0.0, 0.0))
				if absf(absf(end.x) + RADIUS - float(_tiers["homes_x"][0])) > 0.02:
					fail_test("front of tier %d at z %.1f: stopped at %.2f" % [tier + 1, z, end.x])


# --- Walking ------------------------------------------------------------------------------


func test_she_gets_everywhere_and_never_out_of_the_hall() -> void:
	var exits: Dictionary[String, int] = {}
	for place: Vector3 in _reached.values():
		if is_nan(place.y):
			# In the doorways the hall ends; the floor behind belongs to the neighbours.
			place.y = 5.6 if place.x > 2.0 else 0.0
			assert_true(_is_outside(place), "fell out of the hall at x %.2f, z %.2f" % [place.x, place.z])
		if _is_outside(place):
			var way: String = "door" if place.y > 3.0 else "tunnel"
			exits["%s %d" % [way, signf(place.z)]] = 1
			assert_lt(absf(place.x if way == "tunnel" else place.x - 2.7), 2.35 if way == "tunnel" else 0.31, "in the opening")
			continue
		assert_lt(absf(place.x), 8.75, "inside the side walls")
		var tier: int = _tier_of(place.y)
		if tier >= 0 and absf(place.x) > 3.65:
			var is_free: bool = absf(place.z) > 18.75 or (place.x < 0.0 and absf(place.z) < 1.6)
			# At the foot of a stair the homes leave more room for the climber.
			for stair: Dictionary in HallLayout.data()["stairs"]:
				if int(stair["from_tier"]) == tier + 1 and signf(stair["x"]) == signf(place.x):
					is_free = is_free or absf(place.z - float(stair["foot_z"])) < 0.7
			assert_true(is_free, "in a home at %s" % place)
			assert_lte(absf(place.x), 6.5, "on the deck")
	gut.p("%d places reached" % _reached.size())
	var found: Array = exits.keys()
	found.sort()
	# The bridge at the arrival end is too low to pass under it upright.
	assert_eq(found, ["door -1", "door 1", "tunnel -1"])


func test_walkways_can_be_walked_from_end_to_end() -> void:
	var lanes: Array[Vector3] = []
	for side: float in [-1.0, 1.0]:
		for step: int in 163:
			var z: float = -20.25 + step * GRID
			for height: float in _decks:
				for x: float in [2.0, 2.75, 3.5]:
					lanes.append(Vector3(side * x, height, z))
			# Along the canal under the lowest tier, and along the wall behind the stalls.
			lanes.append(Vector3(side * 3.25, 0.3, z))
			lanes.append(Vector3(side * 8.25, 0.3, z))
	for tier_height: float in _decks:
		for z: float in _tiers["bridge_z"]:
			for step: int in 13:
				lanes.append(Vector3(-1.5 + step * GRID, tier_height, z))
	for step: int in 23:
		lanes.append(Vector3(-2.75 + step * GRID, 0.3, 21.25))
	var missing: PackedStringArray = []
	for place: Vector3 in lanes:
		if not _reached.has(_key(place)):
			missing.append(str(place))
	assert_eq(missing, PackedStringArray(), "places of %d on the walkways that she cannot stand on" % lanes.size())


## The space under the lowest tier is lower than anywhere else on the quays.
func test_headroom_under_the_lowest_tier() -> void:
	var lowest: float = INF
	for side: float in [-1.0, 1.0]:
		for x: float in [3.3, 4.0, 5.0, 6.0]:
			for index: int in 41:
				var from: Vector3 = Vector3(side * x, 0.32, -20.0 + index)
				var up: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + Vector3.UP * 4.0, 2)
				lowest = minf(lowest, (_space.intersect_ray(up)["position"] as Vector3).y - 0.3)
	assert_between(lowest, BALANCE.stand_height_m + 0.1, 2.1)


func test_the_way_out_of_the_canal_is_near_and_can_be_walked() -> void:
	var bed: float = HallLayout.section("hall")["canal_bed_y"]
	var from_bed: Dictionary[Vector3i, Vector3] = _walk_everywhere(Vector3(0.0, bed, 8.0), false)
	assert_true(from_bed.has(_key(_on_grid(_marker("Entry")))), "up the canal stairs without climbing")
	# How far it is along the bed from the nearest stairs or rungs.
	var distance: Dictionary[Vector3i, float] = {}
	var next: Array[Vector3] = []
	for ladder: Rungs in _rungs():
		if absf(ladder.climber_at(0.0).y - bed) < 0.05:
			next.append(_on_grid(ladder.climber_at(0.0)))
	assert_eq(next.size(), 2, "rungs on the canal walls")
	for place: Vector3 in from_bed.values():
		if place.y > bed + 0.02 and place.y < bed + 0.3:
			next.append(place)
	for place: Vector3 in next:
		distance[_key(place)] = 0.0
	var farthest: float = 0.0
	while not next.is_empty():
		var place: Vector3 = next.pop_front()
		for direction: Vector3 in DIRECTIONS:
			var there: Vector3 = Vector3(place.x, bed, place.z) + direction * GRID
			var key: Vector3i = _key(there)
			if absf(place.y - bed) < 0.3 and from_bed.has(key) and not distance.has(key):
				distance[key] = distance[_key(place)] + GRID
				farthest = maxf(farthest, distance[key])
				next.append(from_bed[key])
	var beds: int = 0
	for place: Vector3 in from_bed.values():
		if absf(place.y - bed) < 0.01:
			beds += 1
			assert_true(distance.has(_key(place)), "a way up from %s" % place)
	gut.p("%d places on the bed, at most %.1f m from a way up" % [beds, farthest])
	assert_gt(beds, 1500)
	assert_lt(farthest + float(HallLayout.section("hall")["tunnel_depth"]), 20.0, "also from the ends of the tunnels")


func test_canal_stairs_are_not_steep() -> void:
	for place: Array in HallLayout.section("canal_stairs")["places"]:
		var x: float = float(place[0]) * 2.6
		var steepest: float = 0.0
		var length: float = 3.2
		for index: int in 31:
			var z: float = float(place[1]) + float(place[2]) * (0.95 + (length - 0.95) * index / 31.0)
			var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(x, 0.4, z), Vector3(x, -2.0, z), SOLID)
			var normal: Vector3 = _space.intersect_ray(ray)["normal"]
			steepest = maxf(steepest, rad_to_deg(normal.angle_to(Vector3.UP)))
		assert_between(steepest, 25.0, 40.0, "stairs at x %.1f" % x)


# --- Ladders, stairs and markers ----------------------------------------------------------


func test_rungs_start_and_end_on_a_floor_with_room_for_a_person() -> void:
	var expected: int = 2 + 3 + 2 + 6
	assert_eq(_rungs().size(), expected, "canal walls, quay ladders, long ladders and stairs")
	for ladder: Rungs in _rungs():
		for place: Vector3 in [ladder.climber_at(0.0), ladder.get_landing()]:
			assert_almost_eq(_solid_below(place + Vector3.UP * 0.5), place.y, 0.01, "%s: floor at %s" % [ladder.name, place])
			assert_true(_fits(place + Vector3.UP * FEET), "%s: room at %s" % [ladder.name, place])
			assert_true(_is_reached(place), "%s: a way to %s" % [ladder.name, place])
		var state_names: PackedStringArray = []
		for state: WaterSystem.State in WaterSystem.State.values():
			if not ladder.is_open_in(state):
				state_names.append(WaterSystem.State.keys()[state])
		var closed: PackedStringArray = ["SURGE"] if absf(ladder.climber_at(0.0).x) > 7.0 else []
		assert_eq(state_names, closed, "%s is closed in" % ladder.name)


## The rungs follow the ladders and stairs of the layout, whose models are seen.
func test_rungs_lie_on_the_visible_stairs() -> void:
	for stair: Dictionary in HallLayout.data()["stairs"]:
		var low: Vector3 = Vector3(stair["x"], _decks[int(stair["from_tier"]) - 1], stair["foot_z"])
		var high: Vector3 = Vector3(stair["x"], _decks[int(stair["from_tier"])], stair["head_z"])
		var found: Array[Rungs] = _rungs().filter(func(ladder: Rungs) -> bool: return ladder.global_position.distance_to(low) < 0.02)
		assert_eq(found.size(), 1, "stair at %s" % low)
		if found.is_empty():
			continue
		var head: Vector3 = found[0].to_global(Vector3(0.0, found[0].height, -found[0].lean))
		assert_almost_eq(head.distance_to(high), 0.0, 0.2, "head of the stair at %s" % low)
		assert_false(found[0].shown, "the model shows the stair")


## In a surge the deck stands higher. Whoever stands on it still reaches the stairs.
func test_the_lowest_stairs_are_reached_from_the_lifted_deck() -> void:
	var count: int = 0
	for ladder: Rungs in _rungs():
		if absf(ladder.climber_at(0.0).y - float(_decks[0])) > 0.01:
			continue
		count += 1
		var feet: Vector3 = ladder.climber_at(BALANCE.lowest_tier_lift_m)
		var query: PhysicsPointQueryParameters3D = PhysicsPointQueryParameters3D.new()
		query.collide_with_areas = true
		query.collide_with_bodies = false
		query.collision_mask = Rungs.PHYSICS_LAYER
		query.position = feet + ladder.get_forward() * RADIUS + Vector3.UP * 0.9
		assert_eq(_space.intersect_point(query).size(), 1, "%s in front of somebody at %s" % [ladder.name, feet])
	assert_eq(count, 3)


func test_markers_stand_where_a_person_has_room() -> void:
	assert_eq(_zone.number, 3)
	assert_eq(_zone.get_entry(WaterSystem.State.WORKING), _marker("Entry"))
	assert_eq(_zone.get_entry(WaterSystem.State.SURGE), _marker("EntrySurge"))
	var exits: Array = _zone.get_exits().keys()
	exits.sort()
	assert_eq(exits, [2, 4, 5])
	for title: String in ["Entry", "EntrySurge", "Market"]:
		var place: Vector3 = _marker(title)
		assert_almost_eq(_solid_below(place + Vector3.UP * 0.5), place.y, 0.01, "%s: floor" % title)
		assert_true(_fits(place + Vector3.UP * FEET), "%s: room" % title)
		assert_true(_is_reached(place), "%s: a way" % title)


# --- Things on the quays and in the canal -------------------------------------------------


## Wherever she can stand on the quays and the bed, no visible thing goes through her.
func test_things_that_are_seen_are_solid() -> void:
	var things: TriangleMesh = _mesh_of(["Market_", "FishCages", "WaterWheel"])
	var inside: PackedStringArray = []
	var count: int = 0
	for place: Vector3 in _reached.values():
		if is_nan(place.y) or place.y > 0.4 or _is_outside(place):
			continue
		count += 1
		for height: float in [0.7, 1.1, 1.5]:
			for across: Vector3 in [Vector3(0.15, 0.0, 0.0), Vector3(0.0, 0.0, 0.15)]:
				var middle: Vector3 = place + Vector3.UP * height
				if things.intersect_segment(middle - across, middle + across).size() > 0:
					inside.append("%.2v" % place)
	gut.p("%d places" % count)
	assert_gt(count, 5000)
	assert_eq(inside, PackedStringArray(), "places where a visible thing goes through her")


## And no box stands where nothing is seen.
func test_solid_things_are_seen() -> void:
	const CELL: float = 0.25
	var seen: Dictionary[Vector2i, bool] = {}
	for title: String in _faces:
		if not (title.begins_with("Market_") or title.begins_with("FishCages") or title.begins_with("W")):
			continue
		var faces: PackedVector3Array = _faces[title]
		for index: int in range(0, faces.size(), 3):
			var middle: Vector3 = (faces[index] + faces[index + 1] + faces[index + 2]) / 3.0
			if middle.y < 2.2:
				seen[Vector2i(roundi(middle.x / CELL), roundi(middle.z / CELL))] = true
	for node: Node in _zone.get_node("Props").get_children():
		var bounds: AABB = (node as Block).bounds()
		var from: Vector2i = Vector2i(ceili(bounds.position.x / CELL), ceili(bounds.position.z / CELL))
		var to: Vector2i = Vector2i(floori(bounds.end.x / CELL), floori(bounds.end.z / CELL))
		var empty: int = 0
		var cells: int = 0
		for x: int in range(from.x, to.x + 1):
			for z: int in range(from.y, to.y + 1):
				cells += 1
				var near: bool = false
				for dx: int in range(-1, 2):
					for dz: int in range(-1, 2):
						near = near or seen.has(Vector2i(x + dx, z + dz))
				empty += int(not near)
		assert_lte(float(empty), cells * 0.1, "%s at %.1v: %d of %d cells show nothing" % [node.name, bounds.get_center(), empty, cells])


# --- The lowest tier and the lids ---------------------------------------------------------


func test_the_lowest_tier_moves_as_one_and_takes_people_with_it() -> void:
	var tier: AnimatableBody3D = _zone.get_node("Connections/LowestTierBody")
	assert_true(tier.is_in_group(&"lowest_tier_body"))
	assert_eq(tier.collision_layer, 2)
	assert_false(tier.sync_to_physics)
	assert_eq(tier.position, Vector3.ZERO)
	var riders: Array[CharacterBody3D] = []
	for place: Vector3 in [Vector3(2.8, 2.45, 5.0), Vector3(0.0, 2.45, 11.0), Vector3(-5.9, 2.45, 0.6)]:
		var rider: CharacterBody3D = CharacterBody3D.new()
		var shape: CollisionShape3D = CollisionShape3D.new()
		shape.shape = _body.shape
		shape.position.y = BALANCE.stand_height_m * 0.5
		rider.add_child(shape)
		rider.collision_layer = 4
		rider.collision_mask = SOLID
		rider.position = place
		_zone.add_child(rider)
		riders.append(rider)
	var points: Array[Vector3] = [
		Vector3(2.5, 0.0, -15.0), Vector3(-5.5, 0.0, 19.5), Vector3(0.0, 0.0, -11.0), Vector3(1.545, 0.0, 3.0),
		Vector3(5.0, 0.0, 8.0), Vector3(-4.9, 0.0, -20.6),
	]
	var before: Array[float] = []
	for point: Vector3 in points:
		before.append(_top_of(tier, point))
	const TICKS: int = 60
	for tick: int in TICKS + 5:
		tier.position.y = BALANCE.lowest_tier_lift_m * minf(float(tick) / TICKS, 1.0)
		for rider: CharacterBody3D in riders:
			rider.velocity = Vector3(0.0, -2.0, 0.0)
			rider.move_and_slide()
		await wait_physics_frames(1)
	for index: int in points.size():
		assert_almost_eq(_top_of(tier, points[index]) - before[index], BALANCE.lowest_tier_lift_m, 0.001, "lifted at %s" % points[index])
	for rider: CharacterBody3D in riders:
		assert_almost_eq(rider.position.y, float(_decks[0]) + BALANCE.lowest_tier_lift_m, 0.05, "somebody at %s" % rider.position)
		rider.free()
	tier.position.y = 0.0
	await wait_physics_frames(2)
	assert_eq(_decks[0], 2.4)
	assert_almost_eq(before[0], 2.4, 0.001, "deck")
	assert_almost_eq(before[3], 3.4, 0.001, "rail")
	assert_almost_eq(before[4], float(_tiers["lowest_homes_top_y"]), 0.001, "homes")


## The highest solid of the lowest tier at a place.
func _top_of(tier: AnimatableBody3D, place: Vector3) -> float:
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			Vector3(place.x, 5.4, place.z), Vector3(place.x, 1.0, place.z), 2)
	var hit: Dictionary = _space.intersect_ray(ray)
	return NAN if hit.is_empty() or hit["collider"] != tier else (hit["position"] as Vector3).y


func test_lids_are_floors_only_when_shut() -> void:
	var lids: Array[Node] = get_tree().get_nodes_in_group(StairLid.GROUP).filter(func(node: Node) -> bool: return node is StairLid)
	assert_eq(lids.size(), 3)
	assert_eq(get_tree().get_node_count_in_group(StairLid.GROUP), 6, "and the three ladders from the quay, shut with them")
	for lid: StairLid in lids:
		assert_true(String(lid.name) in ["Lid_1", "Lid_2", "Lid_3"], lid.name)
		assert_false(lid.is_shut(), "open at first")
		# It is seen standing upright at one end, and the way through the opening stays free.
		var view: MeshInstance3D = lid.find_children("*", "MeshInstance3D", true, false)[0]
		var seen: AABB = view.global_transform * view.get_aabb()
		assert_lt(seen.size.z, 0.15, "upright")
		assert_gt(absf(seen.get_center().z - lid.global_position.z), 0.45, "at the end of the opening")
		assert_true(is_nan(_solid_below(lid.global_position + Vector3(0.0, 0.3, 0.55), 0.35)), "open: no floor")
	get_tree().call_group(StairLid.GROUP, &"set_shut", true)
	await wait_physics_frames(2)
	for stair: Dictionary in _stairs_to(2):
		var toward: float = signf(float(stair["head_z"]) - float(stair["foot_z"]))
		for x: float in [-0.4, 0.0, 0.4]:
			for z: float in [float(stair["foot_z"]) - toward * 0.1, _middle_of(stair).z, float(stair["head_z"]) + toward * 0.03]:
				var place: Vector3 = Vector3(float(stair["x"]) + x, 5.9, z)
				assert_almost_eq(_solid_below(place, 1.0), 5.6, 0.001, "shut: flush with the deck at %s" % place)
	for lid: StairLid in lids:
		assert_true(lid.visible)
		assert_true(_fits(lid.global_position + Vector3.UP * FEET), "somebody stands on the lid")
	get_tree().call_group(StairLid.GROUP, &"set_shut", false)
	await wait_physics_frames(2)
	assert_true(is_nan(_solid_below((lids[0] as StairLid).global_position + Vector3(0.0, 0.3, 0.55), 0.35)), "open again")


## In a surge the lowest tier can only be left: the links of its stairs lead up from the lifted
## deck and not down.
func test_in_a_surge_one_can_only_leave_the_lowest_tier() -> void:
	var lifted: float = float(_decks[0]) + BALANCE.lowest_tier_lift_m
	var up: int = 0
	for link: RouteLink in _zone.find_children("*", "RouteLink", true, false):
		var ends: Array[float] = [link.get_from().y, link.get_to().y]
		var is_tier: bool = ends.any(func(y: float) -> bool: return y > 2.3 and y < 3.2)
		if not is_tier:
			assert_true(link.is_open_in(WaterSystem.State.SURGE), "%s stays open" % link.get_parent().name)
		elif link.is_open_in(WaterSystem.State.SURGE):
			up += 1
			assert_true(link.one_way, "only up")
			assert_almost_eq(link.get_from().y, lifted, 0.001, "starts on the lifted deck")
			assert_almost_eq(link.get_to().y, 5.6, 0.001, "ends on the middle tier")
			for state: WaterSystem.State in [WaterSystem.State.DROUGHT, WaterSystem.State.WORKING]:
				assert_false(link.is_open_in(state), "the rungs lead both ways then")
	assert_eq(up, 3)


## The baker names the links whose ends are too far from the mesh, and leaves them out.
func test_every_ladder_and_stair_is_a_way_for_the_navigation() -> void:
	var tier: AnimatableBody3D = _zone.get_node("Connections/LowestTierBody")
	var baker: NavigationBaker = NavigationBaker.new(_zone)
	for state: WaterSystem.State in [WaterSystem.State.WORKING, WaterSystem.State.SURGE]:
		var is_surge: bool = state == WaterSystem.State.SURGE
		tier.position.y = BALANCE.lowest_tier_lift_m if is_surge else 0.0
		get_tree().call_group(StairLid.GROUP, &"set_shut", is_surge)
		var data: NavigationData = await baker.bake(state)
		var left_out: Array = Array(baker.report).filter(func(line: String) -> bool: return "left out" in line)
		assert_eq(left_out, [], "in the state %d" % state)
		for stair: Dictionary in HallLayout.data()["stairs"]:
			var deck: float = _decks[int(stair["from_tier"])]
			var found: int = 0
			for index: int in data.link_from.size():
				for end: Vector3 in [data.link_from[index], data.link_to[index]]:
					if absf(end.y - deck) < 0.1 and Vector2(end.x - float(stair["x"]), end.z - float(stair["head_z"])).length() < 0.9:
						found += 1
			assert_eq(found, 1, "the stair to %.1f at z %.1f in the state %d" % [deck, stair["head_z"], state])
	tier.position.y = 0.0
	get_tree().call_group(StairLid.GROUP, &"set_shut", false)
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	await wait_physics_frames(2)
