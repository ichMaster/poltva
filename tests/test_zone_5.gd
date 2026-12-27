extends GutTest
## Zone 5, the walled-up passage: the gap in the brickwork, the two pools and the ford between them,
## the shaft with its rungs and the corridor above the surge. Rays and bodies go through the
## real blocks of the scene.

const ZONE: PackedScene = preload("res://level/zones/zone_5_passage.tscn")
## The mouth of its long tunnel opens over the landing.
const WAY_BACK: PackedScene = preload("res://level/way_back.tscn")
const BALANCE: Balance = preload("res://data/balance.tres")
const GROUND: int = 1
const RADIUS: float = 0.3
const SIZE: Vector2 = Vector2(3.0, 50.0)

const BED: float = -1.45
const CEILING: float = 1.6
const UPPER_FLOOR: float = 3.1
const HEADROOM: float = 2.5
const FREE_WAY: float = 0.9
const STEEPEST_DEG: float = 35.0
## The rooms of the zone, from the plan of the level.
const PASSAGE: AABB = AABB(Vector3(-1.5, -2.6, -76.5), Vector3(3.0, 4.2, 49.75))
## The water between the pools that a drought leaves. Its ground is as high as the bottom of the box.
const FORD: AABB = AABB(Vector3(-1.5, -2.0, -56.0), Vector3(3.0, 0.5, 13.0))
const GAP: AABB = AABB(Vector3(-0.45, -1.45, -26.75), Vector3(0.9, 1.1, 0.25))
const SHAFT: AABB = AABB(Vector3(-1.5, 1.6, -28.5), Vector3(1.0, 3.5, 1.0))
const LANDING: AABB = AABB(Vector3(-8.0, 3.1, -28.9), Vector3(6.5, 2.0, 1.8))
const CORRIDOR: AABB = AABB(Vector3(-8.0, 3.1, -27.1), Vector3(1.2, 2.0, 4.6))
## The corridor is higher before the wall of the hall, and the shaft of the tunnel stands over its beginning.
const HIGH_CORRIDOR: AABB = AABB(Vector3(-8.0, 3.1, -27.1), Vector3(1.2, 3.4, 3.85))
const DROP_SHAFT: AABB = AABB(Vector3(-8.0, 3.1, -28.9), Vector3(1.8, 4.6, 1.8))
## The grid of the rays that look at the floor and the ceiling. It begins just behind the
## brickwork, so that no ray meets an edge of the pools or the shaft.
const CELL: float = 0.1
const FIRST_ROW_Z: float = -26.8
const ROWS: int = 497
const COLUMNS: int = 30

var _zone: Zone
var _way_back: WayBack
var _drought: float = WaterSystem.level_of(WaterSystem.State.DROUGHT)
var _working: float = WaterSystem.level_of(WaterSystem.State.WORKING)
var _surge: float = WaterSystem.level_of(WaterSystem.State.SURGE)


func before_each() -> void:
	_zone = ZONE.instantiate()
	add_child_autofree(_zone)
	_way_back = WAY_BACK.instantiate()
	add_child_autofree(_way_back)
	# The bed of the hall in front of the brickwork belongs to another scene.
	var bed: Block = Block.new()
	bed.size = Vector3(5.2, 0.3, 3.0)
	bed.position = Vector3(0.0, BED - 0.15, GAP.end.z + 1.5)
	add_child_autofree(bed)
	await wait_physics_frames(2)
	# move_and_slide takes the time of a physics step only inside a physics frame.
	await get_tree().physics_frame


func test_floor_has_the_size_of_the_zone() -> void:
	var floor_bounds: AABB = _zone.get_floor_bounds()
	assert_eq(_zone.number, 5)
	assert_almost_eq(floor_bounds.size.x, SIZE.x, SIZE.x * 0.05, "width")
	assert_almost_eq(floor_bounds.size.z, SIZE.y, SIZE.y * 0.05, "length")
	assert_almost_eq(floor_bounds.get_center().x, 0.0, 0.05, "middle across")
	assert_almost_eq(floor_bounds.end.z, -26.5, 0.05, "begins at the brickwork")


func test_gap_lets_only_a_crouched_body_through() -> void:
	var hall_side: Vector3 = Vector3(0.0, BED, GAP.end.z + 0.8)
	var inside: Vector3 = Vector3(0.0, BED, GAP.position.z - 0.8)
	for way: Array in [[hall_side, inside], [inside, hall_side]]:
		var from: Vector3 = way[0]
		var to: Vector3 = way[1]
		var crouched: CharacterBody3D = _body(BALANCE.crouch_height_m, from)
		assert_true(_walk(crouched, to), "crouched from z %.1f, stands at %s" % [from.z, crouched.position])
		var standing: CharacterBody3D = _body(BALANCE.stand_height_m, from)
		assert_false(_walk(standing, to), "standing from z %.1f" % from.z)


func test_brickwork_has_no_other_hole() -> void:
	var hall: Dictionary = HallLayout.section("hall")
	var half_width: float = hall["tunnel_radius"]
	var top: float = float(hall["quay_y"]) + half_width
	var open: Array[Vector2] = []
	for column: int in int(2.0 * half_width / 0.05) + 1:
		for row: int in int((top - BED) / 0.05):
			var place: Vector2 = Vector2(column * 0.05 - half_width, BED + 0.03 + row * 0.05)
			var from: Vector3 = Vector3(place.x, place.y, GAP.end.z + 0.05)
			if _ray(from, from + Vector3.FORWARD * 0.35).is_empty():
				open.append(place)
	assert_gt(open.size(), 0, "there is a gap")
	var found: Rect2 = Rect2(open[0], Vector2.ZERO)
	for place: Vector2 in open:
		found = found.expand(place)
	assert_almost_eq(found.position, Vector2(GAP.position.x, GAP.position.y), Vector2.ONE * 0.06, "corner of the gap")
	assert_almost_eq(found.size, Vector2(GAP.size.x, GAP.size.y), Vector2.ONE * 0.1, "all openings lie in the gap")
	assert_lt(found.end.y + 0.05, _working, "at the working level the whole gap is under water")
	var sill: Dictionary = _ray(GAP.get_center(), GAP.get_center() + Vector3.DOWN * 2.0)
	assert_gt((sill["position"] as Vector3).y, _drought, "in a drought the gap is dry")


## A square of 0.9 m moves over the cells of the floor that are dry, level and free up to 2.5 m. It
## gets past each pool from both ends of the zone, and no farther than to the ford.
func test_dry_ways_lead_past_the_pools_to_the_ford() -> void:
	var tops: Array[PackedFloat32Array] = _floor_tops()
	assert_almost_eq(_dry_way_from(tops, 0), FORD.end.z, 0.2, "from the hall")
	assert_almost_eq(_dry_way_from(tops, tops.size() - roundi(FREE_WAY / CELL)), FORD.position.z, 0.2, "from the sluice")


func test_a_standing_body_walks_the_whole_way() -> void:
	var body: CharacterBody3D = _body(BALANCE.stand_height_m, _marker("Entry"))
	for ways: Array in [
		[true, Vector2(1.05, -35.5), Vector2(1.05, -42.9)],
		[false, Vector2(0.8, -48.2), Vector2(0.8, -50.4), Vector2(-1.05, -56.1)],
		[true, Vector2(-1.05, -63.5), Vector2(0.0, -76.0)],
	]:
		var lowest: float = INF
		for place: Vector2 in ways.slice(1):
			assert_true(_walk(body, Vector3(place.x, BED, place.y)), "to %s, stands at %s" % [place, body.position])
			lowest = minf(lowest, body.position.y)
		assert_eq(lowest > _drought, ways[0], "with dry feet to %s" % ways[-1])


## The part of the way that she has to wade: from wall to wall, with one dry place in it.
func test_the_ford_is_under_water_from_wall_to_wall_even_in_a_drought() -> void:
	var tops: Array[PackedFloat32Array] = _floor_tops()
	var island: AABB = _island()
	var first: float = -INF
	var last: float = INF
	var full_depth_m: float = 0.0
	for row: int in tops.size():
		var z: float = FIRST_ROW_Z - (row + 0.5) * CELL
		var is_wet: bool = true
		var is_deep: bool = true
		for column: int in tops[row].size():
			var x: float = PASSAGE.position.x + (column + 0.5) * CELL
			if x < island.end.x and z > island.position.z and z < island.end.z:
				continue
			var depth: float = _drought - tops[row][column]
			is_wet = is_wet and depth > 0.0
			is_deep = is_deep and depth >= 0.4 and depth <= 0.6
		if is_wet:
			first = maxf(first, z)
			last = minf(last, z)
		if is_deep:
			full_depth_m += CELL
	assert_between(first - last, 12.0, 16.0, "length of the water from wall to wall")
	assert_almost_eq(Vector2(first, last), Vector2(FORD.end.z, FORD.position.z), Vector2.ONE * 0.2, "where it is")
	assert_gt(full_depth_m, 10.0, "0.4 to 0.6 m deep over this length")
	assert_gt(0.5, BALANCE.wade_from_m, "deep enough to be heard in")


## Whoever stands on it is out of the reach of a feeler, and it is near enough to run there.
func test_an_island_stands_in_the_middle_of_the_ford() -> void:
	var island: AABB = _island()
	assert_gt(island.end.y, _drought + BALANCE.feeler_reach_up_m + 0.1, "high enough")
	for gap_m: float in [FORD.end.z - island.end.z, island.position.z - FORD.position.z]:
		assert_between(gap_m, 4.0, 6.0, "distance to the dry ledge")
	assert_gt(PASSAGE.end.x - island.end.x, 1.2, "the water beside it is wide enough")
	for z: float in [island.get_center().z, island.get_center().z - 0.4, island.get_center().z + 0.4]:
		var heights: Array[float] = []
		for x: float in [0.4, -0.075, -0.425, -1.05]:
			heights.append(_floor_below(Vector3(x, 0.5, z)))
		for index: int in range(1, heights.size()):
			assert_between(heights[index] - heights[index - 1], 0.1, BALANCE.step_height_m, "step %d at z %.1f" % [index, z])
	assert_true(_is_free(Vector3(-1.05, island.end.y + 0.02, island.get_center().z), BALANCE.stand_height_m), "one can stand there")


func test_two_deep_pools_with_a_ledge_on_alternating_sides() -> void:
	var tops: Array[PackedFloat32Array] = _floor_tops()
	var pools: Array[Dictionary] = []
	for row: int in tops.size():
		var z: float = FIRST_ROW_Z - (row + 0.5) * CELL
		var wet_x: float = 0.0
		var wet: int = 0
		var deepest: float = 0.0
		for column: int in tops[row].size():
			var top: float = tops[row][column]
			# Deeper than the ford between them.
			if top < _drought - 0.6:
				wet += 1
				wet_x += PASSAGE.position.x + (column + 0.5) * CELL
				deepest = maxf(deepest, _drought - top)
		if wet == 0:
			continue
		if pools.is_empty() or float(pools[-1]["end"]) - z > 1.5 * CELL:
			pools.append({"start": z, "x": wet_x / wet, "depth": 0.0})
		pools[-1]["end"] = z
		pools[-1]["depth"] = maxf(pools[-1]["depth"], deepest)
	assert_eq(pools.size(), 2, "pools")
	if pools.size() != 2:
		return
	assert_lt(float(pools[0]["x"]) * float(pools[1]["x"]), 0.0, "on alternating sides")
	for index: int in 2:
		var start: float = pools[index]["start"]
		var end: float = pools[index]["end"]
		var x: float = pools[index]["x"]
		assert_almost_eq(start - end, 5.5, 0.5, "length of the pool at z %.1f" % start)
		assert_gt(pools[index]["depth"], 1.0, "depth of the pool at z %.1f" % start)
		# One end rises to the dry bed, and the other one to the ford.
		var ends: Array[Vector3] = [Vector3(x, BED, start + 2.0), Vector3(x, BED, end - 2.0)]
		for way: Array in [ends, [ends[1], ends[0]]]:
			var body: CharacterBody3D = _body(BALANCE.stand_height_m, way[0] as Vector3)
			var middle: Vector3 = Vector3(x, PASSAGE.position.y, (start + end) * 0.5)
			assert_true(_walk(body, middle), "into the pool from %s, stands at %s" % [way[0], body.position])
			assert_lt(body.position.y, _drought - 1.0, "stands on the bottom")
			assert_true(_walk(body, way[1] as Vector3), "out of the pool to %s, stands at %s" % [way[1], body.position])


func test_ceiling_is_closed_except_for_the_shaft() -> void:
	var holes: Array[Vector3] = []
	var lowest: float = INF
	var highest: float = -INF
	var open_cells: int = 0
	for row: int in ROWS:
		for column: int in COLUMNS:
			var from: Vector3 = _cell(column, row, 0.0)
			var hit: Dictionary = _ray(from, from + Vector3.UP * 10.0)
			var y: float = INF if hit.is_empty() else (hit["position"] as Vector3).y
			if y < CEILING + 0.05:
				lowest = minf(lowest, y)
				highest = maxf(highest, y)
			elif SHAFT.has_point(Vector3(from.x, SHAFT.get_center().y, from.z)) and y < SHAFT.end.y + 0.05:
				open_cells += 1
			else:
				holes.append(from)
	assert_eq(holes.size(), 0, "holes above %s" % [holes.slice(0, 5)])
	assert_eq(open_cells, roundi(SHAFT.size.x * SHAFT.size.z / (CELL * CELL)), "the shaft is open over 1 x 1 m")
	assert_almost_eq(highest, lowest, 0.01, "no edge hangs down that could catch a swimmer")
	assert_gte(lowest - BED, HEADROOM, "headroom")
	assert_gte(lowest - _working, 0.7, "air above the working level")
	assert_gt(_surge, highest, "a surge floods the passage to its ceiling")


func test_rungs_lead_from_floor_to_floor() -> void:
	var rungs: Rungs = _zone.find_child("Rungs", true, false)
	var foot: Vector3 = rungs.climber_at(0.0)
	assert_almost_eq(_floor_below(foot), foot.y, 0.05, "floor at the foot")
	var top: Vector3 = rungs.get_landing()
	assert_almost_eq(_floor_below(top), top.y, 0.02, "floor at the top")
	assert_lt(rungs.get_forward().distance_to(Vector3.LEFT), 0.01, "the climber looks at the wall")
	var blocked: Array[float] = []
	var up: float = 0.03
	while up <= rungs.height:
		if not _is_free(rungs.climber_at(up), BALANCE.stand_height_m):
			blocked.append(up)
		up += 0.05
	assert_eq(blocked.size(), 0, "the climber hits something at %s" % [blocked.slice(0, 5)])
	for share: int in 11:
		var place: Vector3 = rungs.climber_at(rungs.height).lerp(top, share / 10.0) + Vector3.UP * 0.03
		assert_true(_is_free(place, BALANCE.stand_height_m), "climbs out over %s" % place)
	assert_gt(top.y, _surge, "the floor at the top stays dry")
	# The rungs stick out of the wall behind them over their whole length up to the edge.
	for height: float in [BED + 0.2, 0.0, CEILING + 0.1, 2.3, UPPER_FLOOR - 0.1]:
		var from: Vector3 = Vector3(rungs.global_position.x + 0.3, height, rungs.global_position.z)
		var hit: Dictionary = _ray(from, from + Vector3.LEFT)
		assert_almost_eq((hit.get("position", Vector3.INF) as Vector3).x, rungs.global_position.x, 0.01, "wall at y %.1f" % height)


## The water presses her against the ceiling. She only steers toward the rungs.
func test_a_swimmer_under_the_ceiling_gets_up_the_shaft() -> void:
	var rungs: Rungs = _zone.find_child("Rungs", true, false)
	var height: float = BALANCE.stand_height_m
	for start: Vector2 in [Vector2(1.1, -27.2), Vector2(0.0, -27.2), Vector2(-1.1, -31.0), Vector2(0.4, -34.0), Vector2(1.1, -28.0)]:
		var body: CharacterBody3D = _body(height, Vector3(start.x, CEILING - height - 0.05, start.y))
		body.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
		for step: int in 600:
			var aim: Vector3 = (rungs.climber_at(0.0) - body.position).slide(Vector3.UP)
			body.velocity = aim.limit_length(1.0) * BALANCE.swim_speed_m_s
			if body.position.y + height < _surge + 0.2:
				body.velocity.y = 1.0
			body.move_and_slide()
		assert_gt(body.position.y + height, _surge + 0.1, "from %s: head above the water, feet at %s" % [start, body.position])
		var query: PhysicsPointQueryParameters3D = PhysicsPointQueryParameters3D.new()
		query.position = rungs.climber_at(body.position.y - BED) + rungs.get_forward() * 0.3
		query.collide_with_areas = true
		query.collision_mask = Rungs.PHYSICS_LAYER
		assert_eq(_space().intersect_point(query).size(), 1, "the rungs are in front of her")
		assert_lt(body.position.distance_to(rungs.climber_at(body.position.y - BED)), 0.15, "she is at the rungs")


func test_way_out_leads_to_the_hall_and_only_down() -> void:
	var rungs: Rungs = _zone.find_child("Rungs", true, false)
	var drop: RouteLink = _zone.find_child("DropToHall", true, false)
	var body: CharacterBody3D = _body(BALANCE.stand_height_m, rungs.get_landing())
	assert_true(_walk(body, Vector3(-7.4, UPPER_FLOOR, -28.0)), "along the landing, stands at %s" % body.position)
	assert_true(_walk(body, CORRIDOR.end + Vector3(-0.6, -2.0, -0.6)), "along the corridor, stands at %s" % body.position)
	assert_almost_eq(body.position.y, UPPER_FLOOR, 0.05, "at one height")
	for room: AABB in [LANDING, CORRIDOR]:
		for column: int in int(room.size.x / 0.2):
			for row: int in int(room.size.z / 0.2):
				var at: Vector3 = room.position + Vector3(0.1 + column * 0.2, 1.0, 0.1 + row * 0.2)
				var below: Dictionary = _ray(at, at + Vector3.DOWN * 5.0)
				var above: Dictionary = _ray(at, at + Vector3.UP * 5.0)
				if below.is_empty() or above.is_empty():
					fail_test("open above or below %s" % at)
					continue
				var headroom: float = (above["position"] as Vector3).y - (below["position"] as Vector3).y
				if headroom < 2.0 - 0.001 or absf((below["position"] as Vector3).y - UPPER_FLOOR) > 0.01:
					fail_test("at %s the floor is %s, the headroom %.2f" % [at, below["position"], headroom])
	var opening: Dictionary = HallLayout.section("openings")["way_out_of_zone_5"]
	var hall: Dictionary = HallLayout.section("hall")
	var wall_z: float = -float(hall["length"]) * 0.5
	assert_almost_eq(CORRIDOR.end.z, wall_z, 0.01, "the corridor ends at the wall of the hall")
	assert_almost_eq(CORRIDOR.get_center().x, float(opening["x"]), 0.01)
	assert_almost_eq(UPPER_FLOOR, float(opening["y"]), 0.01)
	var before_hall: Vector3 = Vector3(-7.4, UPPER_FLOOR, wall_z + 0.6)
	assert_false(_walk(body, before_hall), "the brickwork closes the opening")
	assert_almost_eq(body.position.y, UPPER_FLOOR, 0.05, "and she stands before it")
	assert_false(_ray(drop.get_from() + Vector3.UP * 1.5, before_hall + Vector3.UP * 1.5).is_empty(), "for a ray too")
	var brickwork: ThinBrickwork = _zone.find_child("ThinBrickwork", true, false)
	var block: Block = _ray(drop.get_from() + Vector3.UP * 1.5, before_hall + Vector3.UP * 1.5)["collider"]
	for blow: int in BALANCE.brickwork_blows:
		assert_false(brickwork.is_open(), "after %d blows" % blow)
		block.struck.emit()
		await wait_physics_frames(2)
		if blow < BALANCE.brickwork_blows - 1:
			block = _ray(drop.get_from() + Vector3.UP * 1.5, before_hall + Vector3.UP * 1.5)["collider"]
	assert_true(brickwork.is_open(), "she has broken it")
	assert_true(_walk(body, drop.get_from()), "to where the way down begins")
	assert_true(_walk(body, before_hall), "through the opening")
	for step: int in 30:
		body.velocity = Vector3.DOWN * 5.0
		body.move_and_slide()
	assert_lt(body.position.y, 1.0, "nothing holds her in front of the opening")
	assert_true(drop.one_way)
	assert_eq(drop.kind, RouteLink.Kind.DROP)
	assert_almost_eq(_floor_below(drop.get_from()), drop.get_from().y, 0.02, "begins on the floor")
	assert_almost_eq(drop.get_to(), Vector3(float(opening["x"]), float(hall["quay_y"]), wall_z + 0.7), Vector3.ONE * 0.01, "ends on the quay")
	assert_almost_eq(drop.get_to(), _marker("ExitTo3"), Vector3.ONE * 0.01)
	assert_gt(UPPER_FLOOR - _surge, BALANCE.climb_out_m, "nobody climbs up there out of the water")
	assert_gt(UPPER_FLOOR - float(hall["quay_y"]), BALANCE.stand_height_m + 0.5, "nor from the quay")


func test_gap_is_a_crawl_that_the_water_closes() -> void:
	var gap: RouteLink = _zone.find_child("Gap", true, false)
	assert_eq(gap.kind, RouteLink.Kind.CRAWL)
	assert_false(gap.one_way)
	assert_true(gap.is_open_in(WaterSystem.State.DROUGHT))
	assert_false(gap.is_open_in(WaterSystem.State.WORKING))
	assert_false(gap.is_open_in(WaterSystem.State.SURGE))
	assert_gt(gap.get_from().z, GAP.end.z, "begins in the hall")
	assert_lt(gap.get_to().z, GAP.position.z, "ends in the passage")
	for end: Vector3 in [gap.get_from(), gap.get_to()]:
		assert_almost_eq(_floor_below(end), end.y, 0.05, "floor at %s" % end)
		assert_true(_is_free(end + Vector3.UP * 0.05, BALANCE.stand_height_m), "one can stand at %s" % end)


func test_somebody_can_stand_at_the_markers() -> void:
	for state: WaterSystem.State in WaterSystem.State.values():
		var entry: Vector3 = _zone.get_entry(state)
		assert_almost_eq(_floor_below(entry), entry.y, 0.05, "floor at the entry %d" % state)
		assert_true(_is_free(entry + Vector3.UP * 0.05, BALANCE.stand_height_m), "room at the entry %d" % state)
	assert_gt(_zone.get_entry(WaterSystem.State.SURGE).y, _surge, "dry in a surge")
	assert_eq(_zone.get_exits().keys(), [3, 6] as Array[int])


## Every ray from inside ends inside or in the long tunnel, or leaves through one of the three openings.
func test_no_gaps_to_the_outside() -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 5
	var eyes: Array[Vector3] = [
		Vector3(-1.0, 1.8, -28.0), Vector3(-1.0, 3.5, -28.0), Vector3(-1.8, 3.3, -27.3), Vector3(-1.8, 4.9, -28.7),
		Vector3(-5.0, 4.0, -28.0), Vector3(-7.4, 4.0, -28.0), Vector3(-7.4, 4.0, -25.0), Vector3(-0.5, -2.2, -39.0),
		Vector3(0.5, -2.2, -59.0), Vector3(-7.4, 6.2, -25.0), Vector3(-7.1, 6.8, -28.0),
	]
	for step: int in 17:
		eyes.append(Vector3(0.0, 0.5 if step % 2 == 0 else -0.9, -27.2 - step * 3.0))
	var leaks: Array[String] = []
	for eye: Vector3 in eyes:
		for ray: int in 800:
			var direction: Vector3 = Vector3(random.randfn(), random.randfn(), random.randfn()).normalized()
			if _leaves_through_an_opening(eye, direction):
				continue
			var hit: Dictionary = _ray(eye, eye + direction * 100.0)
			if hit.is_empty() or not _is_inside(hit["position"] as Vector3):
				leaks.append("%s towards %s: %s" % [eye, direction, hit.get("position", "nothing")])
	assert_eq(leaks.size(), 0, "\n".join(leaks.slice(0, 5)))


func _leaves_through_an_opening(eye: Vector3, direction: Vector3) -> bool:
	for opening: Array in [[PASSAGE, PASSAGE.position.z], [GAP, GAP.position.z], [CORRIDOR, CORRIDOR.end.z]]:
		var room: AABB = opening[0]
		var z: float = opening[1]
		var way: float = (z - eye.z) / direction.z
		if way <= 0.0:
			continue
		var at: Vector3 = eye + direction * way
		var hit: Dictionary = _ray(eye, at)
		if room.grow(0.001).has_point(Vector3(at.x, at.y, z)) and hit.is_empty():
			return true
	return false


func _is_inside(point: Vector3) -> bool:
	for room: AABB in [PASSAGE, GAP, SHAFT, LANDING, CORRIDOR, HIGH_CORRIDOR, DROP_SHAFT]:
		if room.grow(0.01).has_point(point):
			return true
	return _way_back.get_number(point) == WayBack.NUMBER


## The middle of a cell of the floor. Row 0 lies behind the brickwork.
func _cell(column: int, row: int, y: float) -> Vector3:
	return Vector3(PASSAGE.position.x + (column + 0.5) * CELL, y, FIRST_ROW_Z - (row + 0.5) * CELL)


## For every cell, by rows from the brickwork to the sluice, the height of the first thing
## below the headroom.
func _floor_tops() -> Array[PackedFloat32Array]:
	var result: Array[PackedFloat32Array] = []
	for row: int in ROWS:
		var tops: PackedFloat32Array = PackedFloat32Array()
		for column: int in COLUMNS:
			tops.append(_floor_below(_cell(column, row, BED + HEADROOM)))
		result.append(tops)
	return result


## How far a square gets that begins anywhere in this row: the z of its far end.
func _dry_way_from(tops: Array[PackedFloat32Array], first_row: int) -> float:
	var reach: int = roundi(FREE_WAY / CELL)
	var rows: int = tops.size() - reach + 1
	var columns: int = tops[0].size() - reach + 1
	var seen: Dictionary[Vector2i, bool] = {}
	var open: Array[Vector2i] = []
	for column: int in columns:
		if _is_dry_square(tops, Vector2i(column, first_row), reach):
			open.append(Vector2i(column, first_row))
			seen[Vector2i(column, first_row)] = true
	assert_gt(open.size(), 0, "a dry place in row %d" % first_row)
	var farthest: int = first_row
	while not open.is_empty():
		var at: Vector2i = open.pop_back()
		if absi(at.y - first_row) > absi(farthest - first_row):
			farthest = at.y
		for step: Vector2i in [Vector2i.DOWN, Vector2i.UP, Vector2i.LEFT, Vector2i.RIGHT]:
			var next: Vector2i = at + step
			if next.x < 0 or next.y < 0 or next.x >= columns or next.y >= rows or seen.has(next):
				continue
			seen[next] = true
			if _is_dry_square(tops, next, reach):
				open.append(next)
	return FIRST_ROW_Z - (farthest + (reach if farthest > first_row else 0)) * CELL


## The crates in the ford and the steps beside them.
func _island() -> AABB:
	var result: AABB = AABB()
	for node: Node in _zone.get_node("Props").get_children():
		if node.name.begins_with("Island"):
			var bounds: AABB = (node as Block).bounds()
			result = bounds if result.size == Vector3.ZERO else result.merge(bounds)
	return result


func _is_dry_square(tops: Array[PackedFloat32Array], corner: Vector2i, reach: int) -> bool:
	for row: int in reach:
		for column: int in reach:
			var top: float = tops[corner.y + row][corner.x + column]
			if top <= _drought or top > BED + 0.05:
				return false
	return true


func _marker(marker_name: String) -> Vector3:
	return (_zone.get_node("Markers/" + marker_name) as Marker3D).global_position


func _space() -> PhysicsDirectSpaceState3D:
	return _zone.get_world_3d().direct_space_state


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	return _space().intersect_ray(PhysicsRayQueryParameters3D.create(from, to, GROUND))


func _floor_below(place: Vector3) -> float:
	var hit: Dictionary = _ray(place + Vector3.UP * 0.1, place + Vector3.DOWN * 10.0)
	return -INF if hit.is_empty() else (hit["position"] as Vector3).y


## Whether an upright body with its feet at a place touches nothing.
func _is_free(feet: Vector3, height: float) -> bool:
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = _capsule(height)
	query.transform.origin = feet + Vector3.UP * height * 0.5
	query.collision_mask = GROUND
	return _space().intersect_shape(query, 1).is_empty()


func _capsule(height: float) -> CapsuleShape3D:
	var capsule: CapsuleShape3D = CapsuleShape3D.new()
	capsule.radius = RADIUS
	capsule.height = height
	return capsule


## A body with its origin between the feet, as the player has.
func _body(height: float, feet: Vector3) -> CharacterBody3D:
	var body: CharacterBody3D = CharacterBody3D.new()
	body.collision_layer = 0
	body.collision_mask = GROUND
	body.floor_max_angle = deg_to_rad(STEEPEST_DEG)
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.shape = _capsule(height)
	shape.position.y = height * 0.5
	body.add_child(shape)
	body.position = feet + Vector3.UP * 0.02
	add_child_autofree(body)
	return body


## Walks straight to a place on the floor. False if something stops the body on the way.
func _walk(body: CharacterBody3D, to: Vector3) -> bool:
	for step: int in 1200:
		var way: Vector3 = (to - body.position).slide(Vector3.UP)
		if way.length() < 0.06:
			return true
		var pace: Vector3 = way.normalized() * BALANCE.walk_speed_m_s
		body.velocity = Vector3(pace.x, body.velocity.y - 9.8 / 60.0, pace.z)
		body.move_and_slide()
	return false
