extends LevelWalkTest
## The abandoned tunnels on a true map, held against the level: walls, doors, stairs and things stand where they
## are, and the doors lead from one room into the next. What must not be on the map, and what the other map
## leaves out, is in tests/test_player_map.gd.

const NEAR: float = 0.05
## The walls are looked for this far behind the line that is drawn, and in steps of this length.
const BEHIND: float = 0.12
const STEP: float = 0.4
## How far a way is followed beyond the two sides of a door.
const BEYOND: float = 0.25

## For each room a height at which its walls stand, also over a shut door.
const ROOM_HEIGHTS: Dictionary[StringName, float] = {
	&"tank": 7.0, &"outlet": 7.0, &"valves": 5.4, &"pipes": 5.4, &"lamps": 5.4, &"keepers": 5.4, &"stair": 6.5,
	&"balcony": 8.0,
}
const LOWER_ROOM_HEIGHTS: Dictionary[StringName, float] = {
	&"service": 1.5, &"machines": 2.2, &"store": 2.2, &"basin": 1.0,
}
const HALL_WALLS_Y: float = 7.0
## A height at which one goes through each door.
const DOOR_HEIGHTS: Dictionary[StringName, float] = {
	&"hall_to_walkway": 5.0, &"hall_to_old_passage": 0.3, &"hall_to_lower_rooms": 1.5, &"gallery_to_outlet": 6.5,
	&"gallery_to_stair": 6.5, &"tank_to_outlet": 6.5, &"tank_to_valves": 6.5, &"tank_to_tunnel": 7.4,
	&"valves_to_pipes": 4.2, &"pipes_to_lamps": 4.2, &"pipes_to_keepers": 4.2, &"keepers_to_basin": 4.2,
	&"balcony_to_tunnel": 7.4,
}
const LOWER_DOOR_HEIGHTS: Dictionary[StringName, float] = {
	&"hall_to_service": 1.5, &"service_to_machines": 1.5, &"machines_to_store": 1.5, &"machines_to_basin": 0.9,
}
const TUNNEL_WALLS_Y: float = 7.5
const TURN_WALLS_Y: float = 6.8
const WALKWAY_Y: float = 6.8


func test_the_walls_of_all_rooms_stand_where_they_are_drawn() -> void:
	for room: StringName in MapTunnels.ROOMS:
		_assert_walls(room, MapTunnels.ROOMS[room], MapTunnels.DOORS, ROOM_HEIGHTS[room])
	for room: StringName in MapTunnels.LOWER_ROOMS:
		_assert_walls(room, MapTunnels.LOWER_ROOMS[room], MapTunnels.LOWER_DOORS, LOWER_ROOM_HEIGHTS[room])
	_assert_walls(&"hall", MapTunnels.HALL, MapTunnels.DOORS, HALL_WALLS_Y)


func test_every_door_is_as_wide_as_it_is_drawn_and_leads_through_the_wall() -> void:
	assert_eq(MapTunnels.DOORS.keys(), DOOR_HEIGHTS.keys(), "all doors are tried")
	assert_eq(MapTunnels.LOWER_DOORS.keys(), LOWER_DOOR_HEIGHTS.keys(), "all doors below are tried")
	for door: StringName in MapTunnels.DOORS:
		_assert_door(door, MapTunnels.DOORS[door], DOOR_HEIGHTS[door])
	for door: StringName in MapTunnels.LOWER_DOORS:
		_assert_door(door, MapTunnels.LOWER_DOORS[door], LOWER_DOOR_HEIGHTS[door])


## A door that is drawn joins two places, and no place is drawn that no way leads to.
func test_everything_hangs_together() -> void:
	var upper: Dictionary[StringName, Rect2] = {
		&"hall": MapTunnels.HALL, &"walkway": MapTunnels.LANDING.merge(MapTunnels.HALL_STAIRS), &"tunnel": MapTunnels.TUNNEL,
		&"old passage": MapTunnels.OLD_PASSAGE,
	}
	for room: StringName in MapTunnels.ROOMS:
		upper[room] = MapTunnels.ROOMS[room]
	var lower: Dictionary[StringName, Rect2] = MapTunnels.LOWER_ROOMS.duplicate()
	lower[&"hall"] = MapTunnels.HALL
	_assert_joined(upper, MapTunnels.DOORS, [&"hall_to_lower_rooms", &"keepers_to_basin"])
	_assert_joined(lower, MapTunnels.LOWER_DOORS, [])
	# The two that lead from the one plan into the other.
	assert_true(_touches(MapTunnels.LOWER_ROOMS[&"service"], MapTunnels.DOORS[&"hall_to_lower_rooms"].space))
	assert_true(_touches(MapTunnels.LOWER_ROOMS[&"basin"], MapTunnels.DOORS[&"keepers_to_basin"].space))


func test_the_long_tunnel_and_the_walkway_run_as_in_the_level() -> void:
	var tunnel: Rect2 = MapTunnels.TUNNEL
	var turn: Rect2 = MapTunnels.TUNNEL_TURN
	_assert_place("TunnelFloor", tunnel)
	var to_the_end: Rect2 = _place_of("TurnFloor").merge(_place_of("EndFloor"))
	assert_almost_eq(Vector2(turn.position.y, turn.end.y), Vector2(to_the_end.position.y, to_the_end.end.y), Vector2.ONE * NEAR)
	# The outer wall over the whole length, and the inner one up to the door of the tank room and behind it.
	var door: Rect2 = MapTunnels.DOORS[&"tank_to_tunnel"].space
	_assert_wall("the outer wall", Vector2(tunnel.position.x, turn.end.y), tunnel.position, Vector2.LEFT, TUNNEL_WALLS_Y)
	_assert_wall("the inner wall", Vector2(tunnel.end.x, turn.position.y), Vector2(tunnel.end.x, -74.0), Vector2.RIGHT, TUNNEL_WALLS_Y)
	_assert_wall("the inner wall", Vector2(tunnel.end.x, -75.1), Vector2(tunnel.end.x, door.end.y), Vector2.RIGHT, TUNNEL_WALLS_Y)
	_assert_wall("the inner wall", Vector2(tunnel.end.x, door.position.y), Vector2(tunnel.end.x, tunnel.position.y), Vector2.RIGHT, TUNNEL_WALLS_Y)
	# Where it bends toward the hall. It gets narrower only at its end.
	_assert_wall("the turn", Vector2(tunnel.position.x, turn.end.y), Vector2(-8.4, turn.end.y), Vector2.DOWN, TURN_WALLS_Y)
	_assert_wall("the turn", Vector2(tunnel.end.x, turn.position.y), Vector2(-8.4, turn.position.y), Vector2.UP, TURN_WALLS_Y)
	assert_almost_eq(MapTunnels.TUNNEL_TO_HALL_X.x, _place_of("EndSill").end.x, NEAR)
	assert_gt(MapTunnels.TUNNEL_TO_HALL_X.y, MapTunnels.TUNNEL_TO_HALL_X.x)
	assert_lt(MapTunnels.TUNNEL_TOLD_TO_Z, -MapPlaces.HALL_END_Z - 1.5, "it breaks off before the hall")
	assert_almost_eq(MapTunnels.TUNNEL_PIPE_X, _place_of("Pipe").get_center().x, NEAR)
	_assert_place("TurnStair", MapTunnels.TURN_STAIRS)
	_assert_place("JunctionStair", MapTunnels.TANK_STAIRS)
	_assert_place("LedgeNear", MapTunnels.LEDGE, "LedgeFar")
	_assert_place("LandingFloor", MapTunnels.LANDING)
	_assert_place("StairRamp", MapTunnels.HALL_STAIRS)
	_assert_wall("the walkway", Vector2(MapTunnels.LEDGE.position.x, -24.6), MapTunnels.LANDING.position, Vector2.LEFT, WALKWAY_Y)
	assert_almost_eq(MapTunnels.LEDGE.get_center().x, MapPlaces.BOARDED_DOOR.x, NEAR, "it begins behind the boards")


func test_the_things_are_where_they_stand_in_the_level() -> void:
	var things: Dictionary[String, Rect2] = {
		"PoolBottom": MapTunnels.HALL_BASIN, "GalleryNear": MapTunnels.GALLERY[0],
		"GalleryBroken": MapTunnels.GALLERY[1], "GalleryFar": MapTunnels.GALLERY[2], "CrossWall3": MapTunnels.PILLARS[0],
		"CrossWall5": MapTunnels.PILLARS[1], "CrossWall9": MapTunnels.PILLARS[2], "PlatformArch1": MapTunnels.PILLARS[3],
		"PlatformArch3": MapTunnels.PILLARS[4], "AirVessel": MapTunnels.AIR_VESSEL, "ValveStair": MapTunnels.VALVE_STAIRS,
		"StairDown": MapTunnels.STAIR_DOWN, "WaterTank": MapTunnels.TANK, "ValvePipe": MapTunnels.VALVE_PIPE,
		"KeepersBunk": MapTunnels.BUNK, "KeepersTable": MapTunnels.TABLE, "LampRoomShelf": MapTunnels.LAMP_SHELF,
		"Barricade": MapTunnels.BARRICADE, "DeadPump": MapTunnels.PUMP, "MachineLedge": MapTunnels.MACHINE_LEDGE,
		"StoreShelf": MapTunnels.STORE_SHELF, "StoreCrates": MapTunnels.STORE_CRATES, "SettlingLedge": MapTunnels.BASIN_LEDGE,
	}
	for thing: String in things:
		_assert_place(thing, things[thing])
	assert_almost_eq(MapTunnels.CHANNEL_HALF, _place_of("BedNear").end.x, NEAR)
	for piece: Vector2 in MapTunnels.PLATFORM_WALL:
		for z: float in [piece.x, piece.y]:
			var inside: float = move_toward(z, (piece.x + piece.y) * 0.5, BEHIND)
			var outside: float = move_toward(z, (piece.x + piece.y) * 0.5, -BEHIND)
			assert_true(_is_solid(Vector3(MapTunnels.PLATFORM_WALL_X, 5.0, inside)), "the wall on the platform at z %.1f" % z)
			assert_false(_is_solid(Vector3(MapTunnels.PLATFORM_WALL_X, 5.0, outside)), "the wall on the platform ends at z %.1f" % z)
	var ladder: Vector3 = _node("RungsSettling").global_position
	assert_almost_eq(MapTunnels.LADDER, Vector2(ladder.x, ladder.z), Vector2.ONE * NEAR)
	_assert_place("Walkway", MapTunnels.BASIN_PLANKS)
	_assert_place("WalkwayBranch", MapTunnels.BASIN_PLANKS_TO_DOOR)


## Up to the platform, over the planks and down to the bank with the door to the lower rooms. No other way leads out
## of the channel in a drought, so nothing else may be drawn on its edges.
func test_the_way_through_the_hall_goes_over_the_planks() -> void:
	var ladders: Dictionary[String, Vector2] = {
		"RungsPlatformNear": MapTunnels.PLATFORM_LADDER, "RungsGangway": MapTunnels.BANK_LADDER,
	}
	for rungs: String in ladders:
		var foot: Vector3 = _node(rungs).global_position
		assert_almost_eq(ladders[rungs], Vector2(foot.x, foot.z), Vector2.ONE * NEAR, rungs)
	var gangway: Gangway = _node("Gangway") as Gangway
	var planks: Rect2 = MapTunnels.PLANKS
	assert_almost_eq(planks.get_center().y, gangway.global_position.z, NEAR, "they lie where the gangway does")
	assert_almost_eq(planks.end.x, MapTunnels.CHANNEL_HALF, NEAR, "from the platform")
	for x: float in [planks.position.x + NEAR, planks.get_center().x, planks.end.x - NEAR]:
		var top: Vector3 = _ground_below(Vector3(x, gangway.global_position.y + 1.0, planks.get_center().y))
		assert_almost_eq(top.y, gangway.global_position.y, NEAR, "planks at x %.1f" % x)
	assert_between(MapTunnels.BANK_LADDER.x, planks.position.x, -MapTunnels.CHANNEL_HALF, "over the bank a ladder leads down")
	assert_almost_eq(MapTunnels.BANK_LADDER.y, planks.end.y, NEAR, "at their side")
	assert_lt(MapTunnels.BANK_LADDER.x - planks.position.x, 0.5, "and nothing is drawn behind it")


func test_the_basin_has_its_slope_its_islands_and_its_drains() -> void:
	var slope: Rect2 = _place_of("SettlingSlope")
	assert_almost_eq(MapTunnels.BASIN_SLOPE_Z, Vector2(slope.end.y, slope.position.y), Vector2.ONE * NEAR)
	for index: int in 2:
		var parts: Array[Node] = _zone(6).get_node("Props/Islands").get_children().filter(
			func(part: Node) -> bool: return part.name.begins_with(["Rim", "Pump"][index]))
		assert_eq(parts.size(), 4)
		var island: Rect2 = _rect_of(parts[0] as Block)
		for part: Node in parts:
			island = island.merge(_rect_of(part as Block))
		_assert_same("island %d" % index, MapTunnels.ISLANDS[index], island)
	var drains: Array[String] = ["DrainWestNear", "DrainEast", "DrainWestFar"]
	for index: int in drains.size():
		var mouth: Vector3 = _node(drains[index]).global_position
		var drawn: Vector3 = MapTunnels.DRAINS[index]
		assert_almost_eq(Vector2(drawn.x, drawn.y), Vector2(mouth.x, mouth.z), Vector2.ONE * NEAR, drains[index])
		assert_eq(drawn.z, signf(drawn.x - MapTunnels.LOWER_ROOMS[&"basin"].get_center().x), "%s leads away from the basin" % drains[index])
	# The waves end where the water does.
	assert_almost_eq(MapTunnels.LOWER_FLOOR_Y, _top_of("SettlingLanding"), NEAR)
	assert_almost_eq(MapTunnels.LOWER_FLOOR_Y, _top_of("FarBankNear"), NEAR)
	assert_almost_eq(MapTunnels.BASIN_BOTTOM_Y, _top_of("SettlingFloor"), NEAR)
	for state: WaterSystem.State in [DROUGHT, WORKING, SURGE]:
		WaterSystem.set_state_immediately(state)
		var height: float = WaterSystem.get_height()
		var shore: float = MapTunnels.get_shore_z(WaterSystem.level_of(state))
		assert_gt(height, MapTunnels.BASIN_BOTTOM_Y, "there is water in it")
		if height < MapTunnels.LOWER_FLOOR_Y:
			var ground: Vector3 = _ground_below(Vector3(slope.get_center().x, 1.5, shore))
			assert_almost_eq(ground.y, height, NEAR, "the shore at the state %d" % state)
	WaterSystem.set_state_immediately(DROUGHT)
	assert_lt(_top_of("PoolBottom"), WaterSystem.get_height(), "the basin in the hall holds water in a drought")
	assert_gt(_top_of("BedNear"), WaterSystem.get_height(), "and the channel has none")
	WaterSystem.set_state_immediately(WORKING)
	assert_lt(_top_of("BedNear"), WaterSystem.get_height())
	assert_gt(_top_of("FarBankNear"), WaterSystem.get_height(), "the bank is dry")
	assert_gt(MapTunnels.LOWER_FLOOR_Y, WaterSystem.get_height(), "and so are the rooms below")
	WaterSystem.set_state_immediately(SURGE)
	assert_lt(MapTunnels.LOWER_FLOOR_Y, WaterSystem.get_height())


## The walkway goes on from the boards on the plan of the middle tier, and the three plans in a row meet.
func test_the_plans_join() -> void:
	var boards: Vector2 = MapPlaces.at(MapPlaces.MIDDLE, MapPlaces.BOARDED_DOOR)
	var walkway: Vector2 = MapTunnels.at(Vector2(MapPlaces.BOARDED_DOOR.x, MapTunnels.LEDGE.end.y))
	assert_lt(absf(walkway.y - boards.y), 1.0, "at the same height on the sheet")
	assert_between(walkway.x - boards.x, 0.0, 30.0)
	for x: float in [-26.4, 0.0, 10.0]:
		for pair: Array in [[MapTunnels.NEAR_DOOR, MapTunnels.CUT, MapTunnels.CUT_Z.x], [MapTunnels.CUT, MapTunnels.UPPER, MapTunnels.CUT_Z.y]]:
			var place: Vector2 = Vector2(x, pair[2] as float)
			assert_almost_eq((pair[0] as MapPlaces.Plan).at(place), (pair[1] as MapPlaces.Plan).at(place), Vector2.ONE * 0.5)


# Helpers


func _zone(number: int) -> Zone:
	return level.find_children("*", "Zone", true, false).filter(func(zone: Zone) -> bool: return zone.number == number)[0]


## A block or another node behind the end wall of the hall, by its name.
func _node(node_name: String) -> Node3D:
	for part: Node in [_zone(6), _zone(7), level.get_node("WayBack")]:
		var found: Node = part.find_child(node_name, true, false)
		if found != null:
			return found as Node3D
	fail_test("there is no %s" % node_name)
	return null


func _rect_of(block: Block) -> Rect2:
	var size: Vector3 = (block.global_basis * block.size).abs()
	return Rect2(block.global_position.x - size.x * 0.5, block.global_position.z - size.z * 0.5, size.x, size.z)


func _place_of(block_name: String) -> Rect2:
	return _rect_of(_node(block_name) as Block)


func _top_of(block_name: String) -> float:
	var block: Block = _node(block_name) as Block
	return block.global_position.y + block.size.y * 0.5


func _assert_place(block_name: String, drawn: Rect2, and_block: String = "") -> void:
	var there: Rect2 = _place_of(block_name)
	if and_block != "":
		there = there.merge(_place_of(and_block))
	_assert_same(block_name, drawn, there)


func _assert_same(title: String, drawn: Rect2, there: Rect2) -> void:
	assert_almost_eq(drawn.position, there.position, Vector2.ONE * NEAR, title)
	assert_almost_eq(drawn.end, there.end, Vector2.ONE * NEAR, title)


func _is_solid(point: Vector3) -> bool:
	return not _blocks_at(point).is_empty()


func _blocks_at(point: Vector3) -> Array[Block]:
	var query: PhysicsPointQueryParameters3D = PhysicsPointQueryParameters3D.new()
	query.position = point
	query.collision_mask = BodyProbe.GROUND_LAYERS
	var blocks: Array[Block] = []
	for hit: Dictionary in level.get_world_3d().direct_space_state.intersect_point(query):
		if hit["collider"] is Block:
			blocks.append(hit["collider"] as Block)
	return blocks


func _ground_below(point: Vector3) -> Vector3:
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(point, point + Vector3.DOWN * 6.0, BodyProbe.GROUND_LAYERS)
	return level.get_world_3d().direct_space_state.intersect_ray(ray).get("position", Vector3.INF)


## Behind the line there is a wall, and it ends there: something else may stand before it.
func _assert_wall(title: String, from: Vector2, to: Vector2, out: Vector2, height: float) -> void:
	var along: Vector2 = from.direction_to(to)
	var wrong: Array[Vector2] = []
	for step: int in int((from.distance_to(to) - BEHIND * 2.0) / STEP) + 1:
		var place: Vector2 = from + along * (BEHIND + step * STEP)
		var behind: Vector2 = place + out * BEHIND
		var before: Vector2 = place - out * BEHIND
		if not _blocks_at(Vector3(behind.x, height, behind.y)).any(
				func(block: Block) -> bool: return not _rect_of(block).has_point(before)):
			wrong.append(place)
	assert_eq(wrong, [] as Array[Vector2], "%s, on the side %.0v" % [title, out])


func _assert_walls(title: StringName, room: Rect2, doors: Dictionary[StringName, MapTunnels.Door], height: float) -> void:
	var corners: PackedVector2Array = [
		room.position, Vector2(room.end.x, room.position.y), room.end, Vector2(room.position.x, room.end.y), room.position]
	var out: PackedVector2Array = [Vector2.UP, Vector2.RIGHT, Vector2.DOWN, Vector2.LEFT]
	for side: int in 4:
		if title == &"balcony" and side == 0:
			# No wall but a rail, and the basin below it.
			assert_almost_eq(room.position.y, _node("LoggiaRailTop").global_position.z, 0.15)
			continue
		var from: Vector2 = corners[side]
		var to: Vector2 = corners[side + 1]
		var spans: Array[Vector2] = [Vector2(0.0, from.distance_to(to))]
		for door: MapTunnels.Door in doors.values():
			if door.is_along_x != (absf(out[side].x) > 0.5) or not door.space.grow(NEAR).intersects(Rect2(from, Vector2.ZERO).expand(to).grow(0.01)):
				continue
			var a: float = (door.space.position - from).dot(from.direction_to(to))
			var b: float = (door.space.end - from).dot(from.direction_to(to))
			spans = _cut_out(spans, minf(a, b), maxf(a, b))
		for span: Vector2 in spans:
			if span.y - span.x > BEHIND * 2.0:
				_assert_wall(title, from + from.direction_to(to) * span.x, from + from.direction_to(to) * span.y, out[side], height)


func _cut_out(spans: Array[Vector2], from: float, to: float) -> Array[Vector2]:
	var left: Array[Vector2] = []
	for span: Vector2 in spans:
		if to <= span.x or from >= span.y:
			left.append(span)
			continue
		if from > span.x:
			left.append(Vector2(span.x, from))
		if to < span.y:
			left.append(Vector2(to, span.y))
	return left


## Nothing stands in it, also a little beyond its two sides, and beside it there is the wall.
func _assert_door(title: StringName, door: MapTunnels.Door, height: float) -> void:
	var through: Vector2 = Vector2.RIGHT if door.is_along_x else Vector2.DOWN
	var across: Vector2 = Vector2(through.y, through.x)
	var middle: Vector2 = door.space.get_center()
	var half: Vector2 = door.space.size * 0.5
	var reach: float = half.dot(through) + BEYOND
	for step: int in 9:
		for beside: float in [-0.5, 0.0, 0.5]:
			var place: Vector2 = middle + through * lerpf(-reach, reach, step / 8.0) + across * half.dot(across) * beside
			assert_false(_is_solid(Vector3(place.x, height, place.y)), "%s is open at %.1v" % [title, place])
	for side: float in [-1.0, 1.0]:
		var edge: Vector2 = middle + across * side * (half.dot(across) + BEHIND)
		assert_true(_is_solid(Vector3(edge.x, height, edge.y)), "%s has its side at %.1v" % [title, edge])


func _touches(room: Rect2, door: Rect2) -> bool:
	return room.grow(NEAR * 2.0).intersects(door)


func _assert_joined(places: Dictionary[StringName, Rect2], doors: Dictionary[StringName, MapTunnels.Door], leads_away: Array[StringName]) -> void:
	var reached: Array[StringName] = [&"hall"]
	for door: StringName in doors:
		var joined: Array = places.keys().filter(
			func(place: StringName) -> bool: return _touches(places[place], doors[door].space))
		if door in leads_away:
			continue
		assert_eq(joined.size(), 2, "%s joins two places: %s" % [door, joined])
	for round: int in places.size():
		for door: StringName in doors:
			var joined: Array = places.keys().filter(
				func(place: StringName) -> bool: return _touches(places[place], doors[door].space))
			if joined.any(func(place: StringName) -> bool: return place in reached):
				for place: StringName in joined:
					if not place in reached:
						reached.append(place)
	for place: StringName in places:
		assert_has(reached, place, "a way leads to %s" % place)
