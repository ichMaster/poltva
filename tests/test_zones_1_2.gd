extends GutTest
## The entrance tunnel and the guard footbridge, measured with rays and with bodies of the
## heroine's size: outline, slope, headroom, closed walls, rails, the gate, the ways out of
## the water, the water marks and the first light.

const TUNNEL: PackedScene = preload("res://level/zones/zone_1_tunnel.tscn")
const FOOTBRIDGE: PackedScene = preload("res://level/zones/zone_2_footbridge.tscn")
const BALANCE: Balance = preload("res://data/balance.tres")
## Zone sizes in Design.md, length and width, and how far a zone may differ from them.
const TUNNEL_SIZE: Vector2 = Vector2(60.0, 4.0)
const FOOTBRIDGE_SIZE: Vector2 = Vector2(10.0, 6.0)
const TOLERANCE: float = 0.05
const BODY_RADIUS: float = 0.3
const HEADROOM_M: float = 2.2
const MAX_SLOPE_DEGREES: float = 40.0
const DECK_Y: float = 0.3
const BED_Y: float = -1.45
const GATE_Z: float = 29.0
## The two zones meet at the first of these, the hall begins at the second, and the deck ends
## at the third, on the end bridge of the hall.
const TUNNEL_END_Z: float = 36.5
const STUB_Z: float = 26.5
const DECK_END_Z: float = 22.3
const START_EYES: Vector3 = Vector3(0.0, 4.7, 95.0)

var _tunnel: Zone
var _footbridge: Zone
var _space: PhysicsDirectSpaceState3D


func before_all() -> void:
	_tunnel = TUNNEL.instantiate()
	_footbridge = FOOTBRIDGE.instantiate()
	add_child(_tunnel)
	add_child(_footbridge)
	await wait_physics_frames(2)
	_space = _tunnel.get_world_3d().direct_space_state


func after_all() -> void:
	_tunnel.free()
	_footbridge.free()


func test_the_floors_have_the_size_of_the_design() -> void:
	_assert_size(_tunnel, TUNNEL_SIZE)
	_assert_size(_footbridge, FOOTBRIDGE_SIZE)
	assert_eq(_tunnel.number, 1)
	assert_eq(_footbridge.number, 2)


func _assert_size(zone: Zone, size: Vector2) -> void:
	var bounds: AABB = zone.get_floor_bounds()
	assert_between(bounds.size.z, size.x * (1.0 - TOLERANCE), size.x * (1.0 + TOLERANCE), "%s: length" % zone.name)
	assert_between(bounds.size.x, size.y * (1.0 - TOLERANCE), size.y * (1.0 + TOLERANCE), "%s: width" % zone.name)


## The opening of the gate is 2 m high, as planned, so there only a standing body has to pass.
func test_the_route_is_even_and_high_enough() -> void:
	var problems: PackedStringArray = PackedStringArray()
	var steepest: float = 0.0
	for x: float in [-0.35, 0.0, 0.35]:
		var before: float = 3.1
		var z: float = 96.0
		while z > DECK_END_Z + 0.02:
			var ground: Dictionary = _ray(Vector3(x, before + 1.0, z), Vector3(x, before - 1.0, z))
			if ground.is_empty():
				problems.append("no floor at x %.2f, z %.2f" % [x, z])
				break
			var floor_y: float = (ground["position"] as Vector3).y
			if absf(floor_y - before) > 0.01:
				problems.append("a step of %.3f m at x %.2f, z %.2f" % [floor_y - before, x, z])
			steepest = maxf(steepest, rad_to_deg((ground["normal"] as Vector3).angle_to(Vector3.UP)))
			var above: Dictionary = _ray(Vector3(x, floor_y + 0.02, z), Vector3(x, floor_y + HEADROOM_M, z))
			if not above.is_empty() and absf(z - GATE_Z) > 0.151:
				problems.append("too low at x %.2f, z %.2f: %s" % [x, z, (above["collider"] as Node).name])
			before = floor_y
			z -= 0.05
	assert_eq(problems.size(), 0, "\n".join(problems.slice(0, 8)))
	assert_between(steepest, 1.0, MAX_SLOPE_DEGREES, "steepest place of the floor, degrees")
	assert_eq(_travel(Vector3(0.0, DECK_Y + 0.02, 31.0), Vector3(0.0, 0.0, -8.0), BALANCE.stand_height_m), 1.0,
		"a standing body passes the gate and the arch of the hall")


func test_tunnel_and_deck_meet_without_a_step() -> void:
	for x: float in [-1.1, 0.0, 1.1]:
		var tunnel_y: float = _floor_y(Vector3(x, 1.0, TUNNEL_END_Z + 0.02))
		var deck_y: float = _floor_y(Vector3(x, 1.0, TUNNEL_END_Z - 0.02))
		assert_almost_eq(tunnel_y, DECK_Y, 0.005, "tunnel at x %.1f" % x)
		assert_almost_eq(deck_y, DECK_Y, 0.005, "deck at x %.1f" % x)
	assert_almost_eq(_floor_y(Vector3(0.0, 1.0, STUB_Z)), DECK_Y, 0.001, "the deck goes on into the stub")
	assert_almost_eq(_floor_y(Vector3(0.0, 1.0, DECK_END_Z + 0.01)), DECK_Y, 0.001, "and reaches the end bridge")
	assert_true(_ray(Vector3(0.0, 1.0, DECK_END_Z - 0.01), Vector3(0.0, 0.0, DECK_END_Z - 0.01)).is_empty(), "and ends there")
	assert_almost_eq(_floor_y(Vector3(2.0, -1.0, STUB_Z + 0.4)), BED_Y, 0.001, "the bed meets the bed of the stub")


## A ray may leave the two zones only through the stub that leads into the hall. A ray that
## slips through a gap hits nothing, or something outside the rooms.
func test_floor_walls_and_ceiling_have_no_gaps() -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 12
	var eyes: Array[Vector3] = [
		START_EYES, Vector3(-1.7, 3.3, 92.4), Vector3(1.7, 5.9, 92.6), Vector3(0.0, 3.2, 67.0),
		Vector3(1.8, 2.0, 39.4), Vector3(-1.8, 0.6, 39.0), Vector3(2.25, -1.0, 39.0), Vector3(0.0, 2.0, 36.6),
		Vector3(2.8, 1.5, 36.3), Vector3(-2.8, -1.2, 36.3), Vector3(2.0, 3.8, 33.0), Vector3(-2.0, -0.5, 31.0),
		Vector3(0.0, 1.9, 28.0), Vector3(2.7, 3.7, 27.5), Vector3(-2.7, 3.7, 27.5), Vector3(2.8, 0.6, 27.0),
		Vector3(-2.8, -1.2, 28.0),
	]
	var holes: PackedStringArray = PackedStringArray()
	for eye: Vector3 in eyes:
		for index: int in 1500:
			var direction: Vector3 = Vector3(random.randfn(), random.randfn(), random.randfn()).normalized()
			var hit: Dictionary = _ray(eye, eye + direction * 200.0)
			if _leaves_into_the_hall(eye, direction, hit):
				continue
			if hit.is_empty():
				holes.append("%s towards %s: nothing" % [eye, direction])
			elif not _is_inside(hit["position"]):
				holes.append("%s towards %s: %s from outside" % [eye, direction, (hit["collider"] as Node).name])
	assert_eq(holes.size(), 0, "\n".join(holes.slice(0, 8)))


func _leaves_into_the_hall(eye: Vector3, direction: Vector3, hit: Dictionary) -> bool:
	if direction.z >= 0.0:
		return false
	var way: float = (STUB_Z - eye.z) / direction.z
	if not hit.is_empty() and eye.distance_to(hit["position"]) < way:
		return false
	return _is_in_the_stub(eye + direction * way)


## The section of the stub: the canal between two walls, and a half circle above the quays.
func _is_in_the_stub(place: Vector3) -> bool:
	var radius: float = HallLayout.section("hall")["tunnel_radius"]
	if place.y < DECK_Y:
		return absf(place.x) < radius and place.y > BED_Y - 0.01
	return Vector2(place.x, place.y - DECK_Y).length() < radius


func _is_inside(place: Vector3) -> bool:
	var margin: float = 0.01
	var footbridge: AABB = AABB(Vector3(-3.0, BED_Y, STUB_Z), Vector3(6.0, 4.0 - BED_Y, 10.0))
	var gauge: AABB = AABB(Vector3(2.0, -1.75, 38.4), Vector3(0.58, 4.65, 1.2))
	if footbridge.grow(margin).has_point(place) or gauge.grow(margin).has_point(place):
		return true
	var ground: float = clampf(remap(place.z, TUNNEL_END_Z, 92.5, DECK_Y, 3.1), DECK_Y, 3.1)
	return absf(place.x) < 2.0 + margin and place.z > TUNNEL_END_Z - margin and place.z < 97.1 + margin \
		and place.y > ground - margin and place.y < ground + 3.0 + margin


func test_the_grate_at_the_upper_end_lets_nobody_out() -> void:
	for x: int in range(-16, 17):
		for y: float in [3.45, 4.2, 5.0, 5.7]:
			var from: Vector3 = Vector3(x * 0.1, y, 96.0)
			assert_lt(_travel_of_a_ball(from, Vector3(0.0, 0.0, 1.5)), 0.3, "out at %s" % from)


## A surge closes the footbridge: all that is open in the wall lies under water then. This
## looks at the wall without the leaf of the gate, which is on layer 2.
func test_the_gate_wall_is_open_only_below_the_surge_level() -> void:
	var surge: float = WaterSystem.level_of(WaterSystem.State.SURGE)
	var wrong: PackedStringArray = PackedStringArray()
	var gate_points: int = 0
	var lowest: float = INF
	var highest: float = -INF
	for column: int in 120:
		for row: int in 109:
			var place: Vector3 = Vector3(-2.975 + column * 0.05, BED_Y + 0.025 + row * 0.05, GATE_Z)
			if _is_solid(place):
				continue
			if place.y > DECK_Y and absf(place.x) < 0.7:
				gate_points += 1
				lowest = minf(lowest, place.y)
				highest = maxf(highest, place.y)
			elif place.y > DECK_Y or absf(place.x) > 0.7:
				wrong.append(str(place))
	assert_eq(wrong.size(), 0, "holes beside the gate: " + ", ".join(wrong.slice(0, 5)))
	assert_almost_eq(gate_points * 0.05 * 0.05, 1.4 * 2.0, 0.15, "open area of the gate")
	assert_lt(highest, surge - 0.1, "top of the opening")
	assert_gt(lowest, BED_Y + 1.0, "threshold of the opening")
	assert_true(_is_solid(Vector3(0.0, surge, GATE_Z)), "closed at the surface of a surge")
	assert_true(_is_solid(Vector3(0.0, 4.02, GATE_Z)), "closed up to the ceiling")


func test_the_grate_closes_the_canal_under_the_deck() -> void:
	for side: float in [-1.0, 1.0]:
		for column: int in range(-28, 29):
			for y: float in [-1.14, -0.7, -0.21]:
				var from: Vector3 = Vector3(column * 0.1, y, GATE_Z + side * 0.5)
				assert_lt(_travel_of_a_ball(from, Vector3(0.0, 0.0, -side)), 0.3, "through at %s" % from)


func test_what_is_dry_in_which_water() -> void:
	var working: float = WaterSystem.level_of(WaterSystem.State.WORKING)
	var surge: float = WaterSystem.level_of(WaterSystem.State.SURGE)
	for z: float in [22.5, 25.0, 28.0, 31.0, 36.0]:
		var deck_y: float = _floor_y(Vector3(0.0, 1.0, z))
		assert_gt(deck_y, working + 0.1, "deck dry at the working level, z %.1f" % z)
		assert_lt(deck_y, surge - BALANCE.swim_from_m, "deck deep under a surge, z %.1f" % z)
	for z: float in [93.0, 95.0, 96.0]:
		assert_gt(_floor_y(Vector3(0.0, 4.0, z)), surge + 0.5, "landing dry in a surge, z %.1f" % z)
	assert_lt(_floor_y(Vector3(2.0, -0.5, 34.0)), working - BALANCE.swim_from_m, "one swims beside the deck")


## From the gate the way at the surface is free until the floor of the tunnel is near enough
## to walk, and from there it rises evenly out of the water (see the test of the route).
func test_a_swimmer_reaches_the_slope_in_a_surge() -> void:
	var surge: float = WaterSystem.level_of(WaterSystem.State.SURGE)
	var shore_z: float = INF
	for step: int in 600:
		var z: float = TUNNEL_END_Z + step * 0.1
		if z < 96.0 and _floor_y(Vector3(0.0, 5.0 if z > 60.0 else 3.2, z)) > surge - BALANCE.swim_from_m:
			shore_z = z
			break
	assert_between(shore_z, 50.0, 62.0, "where swimming ends")
	for x: float in [-0.7, 0.0, 0.7]:
		var feet: Vector3 = Vector3(x, surge - BALANCE.swim_from_m + 0.02, 30.5)
		assert_eq(_travel(feet, Vector3(0.0, 0.0, shore_z - 0.4 - feet.z), BALANCE.swim_from_m + 0.3), 1.0, "from the deck at x %.1f" % x)


## The gate wall and the deck divide the bed into four parts. At the working level nobody can
## swim under the deck, so each part needs a way up of its own.
func test_every_part_of_the_bed_has_rungs_up_to_the_deck() -> void:
	var parts: Dictionary[Vector2i, int] = {}
	for node: Node in _footbridge.find_children("*", "Area3D", true, false):
		var rungs: Rungs = node as Rungs
		if rungs == null:
			continue
		var foot: Vector3 = rungs.climber_at(0.0)
		var top: Vector3 = rungs.climber_at(rungs.height)
		parts[Vector2i(int(signf(foot.x)), int(signf(foot.z - GATE_Z)))] = 1
		assert_almost_eq(_floor_y(foot + Vector3.UP * 0.5), foot.y, 0.01, "%s stands on the bed" % rungs.name)
		assert_almost_eq(foot.y, BED_Y, 0.001, "%s starts at the bed" % rungs.name)
		var landing: Vector3 = rungs.get_landing()
		assert_almost_eq(_floor_y(landing + Vector3.UP * 0.5), landing.y, 0.01, "%s ends on the deck" % rungs.name)
		assert_almost_eq(landing.y, DECK_Y, 0.001, "%s reaches the deck" % rungs.name)
		var lift: Vector3 = Vector3.UP * 0.02
		assert_eq(_travel(foot + lift, top - foot, BALANCE.stand_height_m), 1.0, "%s: free way up" % rungs.name)
		assert_eq(_travel(top + lift, landing - top, BALANCE.stand_height_m), 1.0, "%s: free way onto the deck" % rungs.name)
		var far_z: Array[float] = [30.0, 36.0]
		if foot.z < GATE_Z:
			far_z = [27.2, 28.4]
		for z: float in far_z:
			var from: Vector3 = Vector3(signf(foot.x) * 2.4, foot.y, z) + lift
			assert_eq(_travel(from, foot + lift - from, BALANCE.crouch_height_m), 1.0, "%s: free way along the bed from z %.1f" % [rungs.name, z])
	assert_eq(parts.size(), 4, "parts of the bed with rungs")


func test_rails_close_every_edge_but_the_rungs() -> void:
	var rungs_z: Array[float] = []
	for node: Node in _footbridge.find_children("RungsHallSide*", "Area3D", true, false) \
			+ _footbridge.find_children("RungsTunnelSide*", "Area3D", true, false):
		rungs_z.append((node as Node3D).global_position.z)
	var open_places: int = 0
	for height: float in [BALANCE.stand_height_m, BALANCE.crouch_height_m]:
		for side: float in [-1.0, 1.0]:
			var z: float = DECK_END_Z + 0.3
			while z < TUNNEL_END_Z - 0.3:
				var beside_the_platform: bool = side > 0.0 and z > GATE_Z and z < 31.2
				if absf(z - GATE_Z) > 0.5 and not beside_the_platform:
					var way: float = _travel(Vector3(side * 0.6, DECK_Y + 0.02, z), Vector3(side, 0.0, 0.0), height)
					var at_rungs: bool = rungs_z.any(func(place: float) -> bool: return absf(place - z) < 0.45)
					if way == 1.0:
						open_places += 1
					assert_true(way < 0.5 or at_rungs, "over the edge at side %d, z %.2f" % [side, z])
				z += 0.1
		for x: float in [1.5, 1.8, 2.1, 2.5]:
			assert_lt(_travel(Vector3(x, DECK_Y + 0.02, 30.4), Vector3(0.0, 0.0, 1.5), height), 0.4, "off the guard's platform at x %.1f" % x)
		for x: float in [-1.65, -1.55, 1.55, 1.65]:
			assert_lt(_travel(Vector3(x, 0.45, 37.3), Vector3(0.0, 0.0, -1.5), height), 0.5, "off the end of the tunnel at x %.1f" % x)
	assert_gt(open_places, 0, "the openings at the rungs let a body through")


## The rails lie so low that a swimmer beside the deck gets back over them in a surge.
func test_a_swimmer_gets_over_the_rails_in_a_surge() -> void:
	var feet_y: float = WaterSystem.level_of(WaterSystem.State.SURGE) - BALANCE.swim_from_m
	for side: float in [-1.0, 1.0]:
		for z: float in [28.0, 32.2, 35.5]:
			assert_eq(_travel(Vector3(side * 2.2, feet_y, z), Vector3(-side * 2.2, 0.0, 0.0), BALANCE.swim_from_m + 0.3), 1.0, "over the rail at side %d, z %.1f" % [side, z])
		assert_eq(_travel(Vector3(side * 1.65, feet_y, 35.5), Vector3(0.0, 0.0, 3.0), BALANCE.swim_from_m + 0.3), 1.0, "into the tunnel at side %d" % side)


func test_what_reaches_into_the_hall_fits_under_the_arch() -> void:
	var found: int = 0
	for node: Node in _footbridge.get_node("Connections").get_children():
		var block: Block = node as Block
		if block == null:
			continue
		found += 1
		var bounds: AABB = block.bounds()
		assert_gt(bounds.position.z, DECK_END_Z - 0.001, "%s ends at the end bridge" % block.name)
		for corner: int in 8:
			assert_true(_is_in_the_stub(bounds.get_endpoint(corner)), "%s under the arch" % block.name)
	assert_gt(found, 2)


func test_markers_stand_on_free_floor() -> void:
	assert_eq(_tunnel.get_exits().keys(), [0, 2], "exits of zone 1")
	assert_eq(_footbridge.get_exits().keys(), [1, 3], "exits of zone 2")
	var places: Array[Vector3] = [_tunnel.get_entry(WaterSystem.State.WORKING), _footbridge.get_entry(WaterSystem.State.WORKING),
		_tunnel.get_exits()[0], _tunnel.get_exits()[2], _footbridge.get_exits()[1]]
	for place: Vector3 in places:
		assert_almost_eq(_floor_y(place + Vector3.UP * 0.5), place.y, 0.01, "floor at %s" % place)
		assert_eq(_travel(place + Vector3.UP * 0.04, Vector3.UP * 0.1, BALANCE.stand_height_m), 1.0, "room to stand at %s" % place)
	assert_gt(_tunnel.get_exits()[0].y, WaterSystem.level_of(WaterSystem.State.SURGE), "the way out of the level is dry")
	assert_lt(_tunnel.get_exits()[2].z, TUNNEL_END_Z)
	assert_gt(_footbridge.get_exits()[1].z, TUNNEL_END_Z)
	var bridge: Dictionary = HallLayout.section("end_bridge")
	var in_the_hall: Vector3 = _footbridge.get_exits()[3]
	assert_almost_eq(in_the_hall.z, float(bridge["z"]), float(bridge["width"]) * 0.5 - BODY_RADIUS, "on the end bridge of the hall")
	assert_almost_eq(in_the_hall.y, float(bridge["y"]), 0.001)


## The marks hang at the true heights, in a shaft of the wall that goes down below the drought
## level. Each has to be visible to somebody who stands in the tunnel.
func test_the_water_marks_can_be_seen_from_the_tunnel() -> void:
	var marks: Dictionary[String, WaterSystem.State] = {
		"MarkDrought": WaterSystem.State.DROUGHT, "MarkWorking": WaterSystem.State.WORKING, "MarkSurge": WaterSystem.State.SURGE,
	}
	for mark_name: String in marks:
		var mark: Block = _tunnel.get_node("Props/" + mark_name)
		assert_almost_eq(mark.global_position.y, WaterSystem.level_of(marks[mark_name]), 0.001, mark_name)
		assert_true(_can_be_seen(mark), "%s can be seen" % mark_name)
	var plate: Block = _tunnel.get_node("Props/TodayPlate")
	assert_true(_can_be_seen(plate), "the plate of today's mark can be seen")
	assert_true(plate.bounds().grow(0.01).intersects((_tunnel.get_node("Props/MarkWorking") as Block).bounds()), "it sits on today's mark")
	assert_ne(plate.kind, (_tunnel.get_node("Props/MarkWorking") as Block).kind, "and has a colour of its own")
	var line: Block = _tunnel.get_node("Props/SurgeLine")
	assert_almost_eq(line.global_position.y, WaterSystem.level_of(WaterSystem.State.SURGE), 0.001, "line of the surge")
	assert_almost_eq(_floor_y(Vector3(0.0, 4.0, line.bounds().end.z)), line.global_position.y, 0.05, "it ends where a surge ends")


func _can_be_seen(mark: Block) -> bool:
	var box: AABB = mark.bounds()
	# The middle of the side that looks into the tunnel.
	var target: Vector3 = Vector3(box.position.x, box.get_center().y, box.position.z + box.size.z * 0.2)
	for across: int in 34:
		for along: int in 9:
			var feet: Vector3 = Vector3(across * 0.05, 0.0, 37.4 + along * 0.4)
			feet.y = _floor_y(Vector3(feet.x, 1.5, feet.z)) + 0.03
			if _travel(feet, Vector3.UP * 0.01, BALANCE.stand_height_m) < 1.0:
				continue
			var eyes: Vector3 = feet + Vector3.UP * 1.55
			var hit: Dictionary = _ray(eyes, eyes + (target - eyes) * 1.05)
			if not hit.is_empty() and hit["collider"] == mark:
				return true
	return false


func test_nobody_falls_into_the_shaft_of_the_marks() -> void:
	for height: float in [BALANCE.stand_height_m, BALANCE.crouch_height_m]:
		for step: int in 13:
			var from: Vector3 = Vector3(1.2, 0.55, 38.4 + step * 0.1)
			assert_lt(from.x + _travel(from, Vector3.RIGHT, height), 1.95, "into the shaft at z %.1f" % from.z)


## From the start the lantern of the footbridge is in sight, and nothing yellow is nearer.
func test_the_lantern_is_the_first_yellow_light() -> void:
	var lantern: OmniLight3D = _footbridge.get_node("Lights/Lantern")
	var glass: Node3D = _footbridge.get_node("Props/LanternGlass")
	assert_true(_ray(START_EYES, glass.global_position).is_empty(), "free line of sight from the start")
	assert_lt(lantern.global_position.distance_to(glass.global_position), 0.6, "the light is at the lantern")
	assert_gt(lantern.light_color.r, lantern.light_color.b * 1.5, "the lantern is yellow")
	for light: OmniLight3D in _tunnel.get_node("Lights").get_children():
		assert_lt(light.light_color.r, light.light_color.b, "%s is not yellow" % light.name)
	for light: OmniLight3D in _tunnel.get_node("Lights").get_children() + _footbridge.get_node("Lights").get_children():
		assert_false(light.shadow_enabled, "%s: no shadow" % light.name)
		assert_between(light.omni_range, 0.5, 9.0, "%s: range" % light.name)
		assert_between(light.light_energy, 0.05, 1.201, "%s: energy" % light.name)
		assert_eq(light.get_groups().size(), 0, "%s: no group" % light.name)


func _ray(from: Vector3, to: Vector3) -> Dictionary:
	return _space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, 1))


## The height of the first floor below a place, or -100 if there is none within 6 m.
func _floor_y(from: Vector3) -> float:
	var hit: Dictionary = _ray(from, from + Vector3.DOWN * 6.0)
	return -100.0 if hit.is_empty() else (hit["position"] as Vector3).y


func _is_solid(place: Vector3) -> bool:
	var query: PhysicsPointQueryParameters3D = PhysicsPointQueryParameters3D.new()
	query.position = place
	query.collision_mask = 1
	return not _space.intersect_point(query, 1).is_empty()


## How much of a straight way a body of the given height can go, from 0 to 1. It starts with
## its feet at "feet" and does not slide along what it meets.
func _travel(feet: Vector3, way: Vector3, height: float) -> float:
	var capsule: CapsuleShape3D = CapsuleShape3D.new()
	capsule.radius = BODY_RADIUS
	capsule.height = height
	return _cast(capsule, feet + Vector3.UP * height * 0.5, way)


func _travel_of_a_ball(from: Vector3, way: Vector3) -> float:
	var ball: SphereShape3D = SphereShape3D.new()
	ball.radius = BODY_RADIUS
	return _cast(ball, from, way)


func _cast(shape: Shape3D, from: Vector3, way: Vector3) -> float:
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, from)
	query.motion = way
	query.collision_mask = 1
	if not _space.intersect_shape(query, 1).is_empty():
		return 0.0
	return _space.cast_motion(query)[0]
