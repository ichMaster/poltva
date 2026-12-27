class_name MapTunnelsDrawing
extends MapPen
## The part of a true map that shows the abandoned tunnels, drawn as Yurchyk draws the rest: walls twice, stairs,
## pillars, pipes and water. MapTunnels says what stands where. The way through is never red: nobody has gone it.

## The strokes are finer than in the station, because all is drawn smaller here.
const ROOM_WALL: float = 2.6
const FINE: float = 1.7
const LIGHT: Color = Color(PENCIL, 0.6)
const STEADIER: float = 0.6
## What lies under something else.
const BELOW: Color = Color(PENCIL, 0.38)
## So far apart are steps, boards and waves.
const STEP: float = 4.4
const WAVES_APART: float = 9.0
## The sign of the ladder in the basin, how far its middle lies from the ladder, and how much of an island looks
## out of the water.
const LADDER_DOWN: float = 17.0
const LADDER_UNDER_PLANKS: Vector2 = Vector2(9.0, 0.0)
const HEAP: float = 0.5
## The signs of the ladders in the old hall, and how far their middles lie from the ladders.
const HALL_LADDER: float = 13.0
const LADDER_ON_PLATFORM: Vector2 = Vector2(0.0, -7.0)
const LADDER_ON_BANK: Vector2 = Vector2(-6.0, 0.0)
## The same for the one that leads down from the planks over the great basin.
const LADDER_ON_PLANKS: Vector2 = Vector2(-7.0, 0.0)


func _draw_tunnels(state: WaterSystem.State) -> void:
	_shaky = ASTRAY * STEADIER
	_draw_water_of_tunnels(state)
	_draw_walkway()
	_draw_long_tunnel()
	_draw_arrow_to_rooms()
	_draw_old_passage()
	_draw_old_hall()
	_draw_old_rooms()
	_draw_lower_rooms()
	_shaky = ASTRAY


# Water


## The basins always hold some water, also in a drought. The heaps and the ladder stand out of it.
func _draw_water_of_tunnels(state: WaterSystem.State) -> void:
	for island: Rect2 in MapTunnels.ISLANDS:
		_taken.append(_get_heap(island))
	_taken.append(Rect2(_get_ladder_down(), Vector2.ZERO).grow(LADDER_DOWN * 0.5))
	var is_low: bool = state == DROUGHT
	var is_high: bool = state == SURGE
	var hall: Rect2 = MapTunnels.HALL
	if is_low:
		_draw_waves(MapTunnels.space(MapTunnels.HALL_BASIN), 4.0, WAVES_APART)
	else:
		var from_x: float = hall.position.x if is_high else -MapTunnels.CHANNEL_HALF
		_draw_waves(MapTunnels.space(Rect2(from_x, hall.position.y, MapTunnels.CHANNEL_HALF - from_x, hall.size.y)), 4.0, WAVES_APART)
	var basin: Rect2 = MapTunnels.LOWER_ROOMS[&"basin"]
	var shore: float = basin.end.y if is_high else MapTunnels.get_shore_z(WaterSystem.level_of(state))
	_draw_waves(MapTunnels.LOWER.space(basin.position, Vector2(basin.end.x, shore)), 4.0, WAVES_APART)
	if is_high:
		for room: StringName in [&"service", &"machines", &"store"]:
			var space: Rect2 = MapTunnels.LOWER_ROOMS[room]
			_draw_waves(MapTunnels.LOWER.space(space.position, space.end), 4.0, WAVES_APART)


# The two long ways


## The ledge behind the boards, with its rail, the landing and the stairs into the old hall.
func _draw_walkway() -> void:
	var ledge: Rect2 = MapTunnels.LEDGE
	var landing: Rect2 = MapTunnels.LANDING
	var stairs: Rect2 = MapTunnels.HALL_STAIRS
	var start_z: float = -MapPlaces.HALL_END_Z - 1.0
	_draw_long_line(ledge.position.x, start_z, landing.position.y)
	_draw_long_line(ledge.end.x, start_z, ledge.position.y, FINE)
	for z: float in [-26.0, -28.6]:
		var post: Vector2 = MapTunnels.at(Vector2(ledge.end.x, z))
		_line([post + Vector2(0.0, -2.5), post + Vector2(0.0, 2.5)], PENCIL, FINE)
	_draw_ink([
		Vector2(landing.position.x, landing.position.y), Vector2(stairs.position.x, landing.position.y),
		Vector2(stairs.position.x, MapTunnels.HALL.end.y)], MapTunnels.UPPER)
	_draw_ink([
		ledge.position + Vector2(ledge.size.x, 0.0), Vector2(landing.end.x, landing.end.y),
		Vector2(stairs.end.x, MapTunnels.HALL.end.y)], MapTunnels.UPPER)
	_draw_steps(MapTunnels.space(stairs), true)
	_draw_break(MapTunnels.at(Vector2(ledge.position.x, 0.0)).y, MapTunnels.at(Vector2(ledge.end.x, 0.0)).y)


func _draw_long_tunnel() -> void:
	var tunnel: Rect2 = MapTunnels.TUNNEL
	var turn: Rect2 = MapTunnels.TUNNEL_TURN
	var to_hall: Vector2 = MapTunnels.TUNNEL_TO_HALL_X
	var told: float = MapTunnels.TUNNEL_TOLD_TO_Z
	# The outer wall on the way to the hall, and the inner one with the door of the tank room.
	_draw_long_line(tunnel.position.x, turn.end.y, tunnel.position.y)
	_draw_ink([Vector2(tunnel.position.x, turn.end.y), Vector2(to_hall.x, turn.end.y), Vector2(to_hall.x, told)], MapTunnels.NEAR_DOOR)
	_draw_ink([Vector2(tunnel.end.x, turn.position.y), Vector2(to_hall.y, turn.position.y), Vector2(to_hall.y, told)], MapTunnels.NEAR_DOOR)
	var door: Rect2 = MapTunnels.DOORS[&"tank_to_tunnel"].space
	_draw_long_line(tunnel.end.x, turn.position.y, door.end.y)
	_draw_ink([Vector2(tunnel.end.x, door.position.y), Vector2(tunnel.end.x, tunnel.position.y)], MapTunnels.UPPER)
	# On to the hall, as they say.
	for x: float in [to_hall.x, to_hall.y]:
		var from: Vector2 = MapTunnels.at(Vector2(x, told))
		var to: Vector2 = MapTunnels.at(Vector2(x, -MapPlaces.HALL_END_Z))
		_line([from.lerp(to, 0.35), from.lerp(to, 0.8)], LIGHT, FINE)
	_draw_steps(MapTunnels.space(MapTunnels.TURN_STAIRS), false)
	# A pipe with its joints runs along the whole of the outer wall.
	var pipe_x: float = MapTunnels.TUNNEL_PIPE_X + 0.5
	_draw_long_line(pipe_x, turn.end.y - 0.5, tunnel.position.y, FINE, LIGHT)
	var pipe: Rect2 = MapTunnels.space(Rect2(pipe_x, tunnel.position.y, 0.0, MapTunnels.CUT_Z.y - tunnel.position.y))
	for x: float in range(int(pipe.position.x) + 8, int(pipe.end.x) - 4, 13):
		_line([Vector2(x, pipe.position.y - 1.8), Vector2(x, pipe.position.y + 1.8)], LIGHT, FINE)
	_draw_break(MapTunnels.at(tunnel.position).y, MapTunnels.at(tunnel.end).y)
	_draw_earth([
		MapTunnels.at(Vector2(to_hall.x, turn.end.y)), MapTunnels.at(Vector2(tunnel.position.x, turn.end.y)),
		MapTunnels.at(tunnel.position)], -1.0)


## Wall by wall along z, with the gap where the plan is cut.
func _draw_long_line(x: float, from_z: float, to_z: float, width: float = ROOM_WALL, color: Color = PENCIL) -> void:
	var pieces: Array[Vector2] = [Vector2(from_z, maxf(to_z, MapTunnels.CUT_Z.x)), Vector2(minf(from_z, MapTunnels.CUT_Z.y), to_z)]
	for piece: Vector2 in pieces:
		if piece.x > piece.y:
			_line([MapTunnels.at(Vector2(x, piece.x)), MapTunnels.at(Vector2(x, piece.y))], color, width)


## Two bent strokes across a way: it goes on for long here.
func _draw_break(top: float, bottom: float) -> void:
	for z: float in [MapTunnels.CUT_Z.x, MapTunnels.CUT_Z.y]:
		var x: float = MapTunnels.at(Vector2(0.0, z)).x
		var middle: float = (top + bottom) * 0.5
		_line([
			Vector2(x + 1.0, top - 5.0), Vector2(x - 1.0, middle - 1.0), Vector2(x + 4.0, middle - 3.0),
			Vector2(x - 4.0, middle + 3.0), Vector2(x + 1.0, middle + 1.0), Vector2(x - 1.0, bottom + 5.0)], PENCIL, FINE)


## Only its end at the old hall. Then the lines break off, and there is a question mark.
func _draw_old_passage() -> void:
	var passage: Rect2 = MapTunnels.OLD_PASSAGE
	for x: float in [passage.position.x, passage.end.x]:
		_draw_ink([Vector2(x, passage.end.y), Vector2(x, MapTunnels.OLD_PASSAGE_KNOWN_TO_Z)], MapTunnels.UPPER, LIGHT)
		_draw_ink([Vector2(x, MapTunnels.OLD_PASSAGE_KNOWN_TO_Z + 1.0), Vector2(x, passage.end.y - passage.size.y)], MapTunnels.UPPER, BELOW)


# The old hall


func _draw_old_hall() -> void:
	var hall: Rect2 = MapTunnels.HALL
	var half: float = MapTunnels.CHANNEL_HALF
	_draw_room(hall, MapTunnels.DOORS, MapTunnels.UPPER, 3.2)
	var corner: Vector2 = MapTunnels.at(Vector2(hall.end.x, hall.end.y))
	var far: Vector2 = MapTunnels.at(Vector2(hall.end.x, hall.position.y))
	_draw_earth([
		MapTunnels.at(Vector2(MapTunnels.HALL_STAIRS.end.x + 1.0, hall.end.y)), corner, far,
		MapTunnels.at(Vector2(hall.position.x, hall.position.y))], 1.0)
	for x: float in [-half, half]:
		_draw_ink([Vector2(x, hall.end.y), Vector2(x, hall.position.y)], MapTunnels.UPPER)
	# The rail of the platform.
	for z: float in range(-79, -101, -3):
		var post: Vector2 = MapTunnels.at(Vector2(half, z))
		_line([post + Vector2(0.0, -2.5), post + Vector2(0.0, 1.5)], PENCIL, FINE)
	_draw_planks()
	_draw_sign(&"ladder", MapTunnels.at(MapTunnels.PLATFORM_LADDER) + LADDER_ON_PLATFORM, HALL_LADDER, PENCIL, FINE)
	_draw_sign(&"ladder", MapTunnels.at(MapTunnels.BANK_LADDER) + LADDER_ON_BANK, HALL_LADDER, PENCIL, FINE)
	_box(MapTunnels.space(MapTunnels.HALL_BASIN), PENCIL, FINE)
	for heap: Vector2 in MapTunnels.FALLEN:
		_draw_stones(MapTunnels.at(heap))
	for pillar: Rect2 in MapTunnels.PILLARS:
		_fill(MapTunnels.space(pillar))
	for piece: Vector2 in MapTunnels.PLATFORM_WALL:
		_draw_ink([Vector2(MapTunnels.PLATFORM_WALL_X, piece.x), Vector2(MapTunnels.PLATFORM_WALL_X, piece.y)], MapTunnels.UPPER)
	_draw_round(MapTunnels.space(MapTunnels.AIR_VESSEL), PENCIL)
	for piece: Rect2 in MapTunnels.GALLERY:
		var boards: Rect2 = MapTunnels.space(piece)
		_line([Vector2(boards.position.x, boards.end.y), boards.end], PENCIL, FINE)
		_draw_steps(boards, true, LIGHT)


## The way over the channel to the bank, board by board, with a rail on both sides.
func _draw_planks() -> void:
	var planks: Rect2 = MapTunnels.space(MapTunnels.PLANKS)
	for x: float in [planks.position.x, planks.end.x]:
		_line([Vector2(x, planks.position.y), Vector2(x, planks.end.y)], PENCIL, FINE)
	_draw_steps(planks, false, LIGHT)


# The rooms


## Their name stands beside them.
func _draw_arrow_to_rooms() -> void:
	var from: Vector2 = MapTunnels.ARROW_TO_ROOMS[0]
	var tip: Vector2 = MapTunnels.ARROW_TO_ROOMS[1]
	var back: Vector2 = tip.direction_to(from) * 6.0
	_line([from, tip], PENCIL, FINE)
	_line([tip + back.rotated(0.6), tip, tip + back.rotated(-0.6)], PENCIL, FINE)


func _draw_old_rooms() -> void:
	# What lies under them: the way in on the bank, and the great basin.
	_box(MapTunnels.space(MapTunnels.LOWER_ROOMS[&"service"]), BELOW, FINE)
	var basin: Rect2 = MapTunnels.space(MapTunnels.LOWER_ROOMS[&"basin"])
	_line([Vector2(basin.end.x, basin.position.y), basin.position, Vector2(basin.position.x, basin.end.y), basin.end], BELOW, FINE)
	for room: StringName in MapTunnels.ROOMS:
		_draw_room(MapTunnels.ROOMS[room], MapTunnels.DOORS, MapTunnels.UPPER)
	for door: StringName in MapTunnels.DOORS:
		_draw_jambs(MapTunnels.DOORS[door], MapTunnels.UPPER)
	for stairs: Rect2 in [MapTunnels.VALVE_STAIRS, MapTunnels.STAIR_DOWN]:
		_draw_steps(MapTunnels.space(stairs), true)
		_box(MapTunnels.space(stairs), PENCIL, FINE)
	_draw_steps(MapTunnels.space(MapTunnels.TANK_STAIRS), true)
	_draw_stones(MapTunnels.at(MapTunnels.BARRICADE.get_center()))
	_draw_round(MapTunnels.space(MapTunnels.TANK), PENCIL)
	_draw_round(MapTunnels.space(MapTunnels.TANK).grow(-3.5), LIGHT)
	for thing: Rect2 in [MapTunnels.BUNK, MapTunnels.TABLE, MapTunnels.LAMP_SHELF, MapTunnels.VALVE_PIPE]:
		_box(MapTunnels.space(thing), LIGHT, FINE)
	var pipes: Rect2 = MapTunnels.space(MapTunnels.ROOMS[&"pipes"])
	_line([Vector2(pipes.position.x, pipes.position.y + 2.8), Vector2(pipes.end.x, pipes.position.y + 2.8)], LIGHT, FINE)
	# The planks over the great basin, with the ladder down into it.
	var planks: Rect2 = MapTunnels.space(MapTunnels.BASIN_PLANKS)
	_draw_steps(planks, false, LIGHT)
	_box(planks, PENCIL, FINE)
	_box(MapTunnels.space(MapTunnels.BASIN_PLANKS_TO_DOOR), PENCIL, FINE)
	_draw_sign(&"ladder", MapTunnels.at(MapTunnels.LADDER) + LADDER_ON_PLANKS, HALL_LADDER, PENCIL, FINE)


func _draw_lower_rooms() -> void:
	var plan: MapPlaces.Plan = MapTunnels.LOWER
	for room: StringName in MapTunnels.LOWER_ROOMS:
		_draw_room(MapTunnels.LOWER_ROOMS[room], MapTunnels.LOWER_DOORS, plan, 3.0)
	for door: StringName in MapTunnels.LOWER_DOORS:
		_draw_jambs(MapTunnels.LOWER_DOORS[door], plan)
	var basin: Rect2 = MapTunnels.LOWER_ROOMS[&"basin"]
	_draw_earth([
		plan.at(basin.end), plan.at(Vector2(basin.position.x, basin.end.y)), plan.at(basin.position),
		plan.at(Vector2(basin.end.x, basin.position.y)), plan.at(Vector2(basin.end.x, -88.0))], -1.0)
	# The bank of the basin, and its slope into the water.
	var bank: Rect2 = plan.space(Vector2(basin.position.x, MapTunnels.BASIN_SLOPE_Z.x), Vector2(basin.end.x, MapTunnels.BASIN_SLOPE_Z.y))
	var y: float = bank.position.y + 5.0
	for span: Vector2 in _free_down(bank.position.x, bank.position.y, bank.end.y):
		_line([Vector2(bank.position.x, span.x), Vector2(bank.position.x, span.y)], PENCIL, FINE)
	while y < bank.end.y:
		var end: Vector2 = Vector2(bank.position.x + bank.size.x * _random.randf_range(0.25, 0.6), y)
		if not _is_taken(end):
			_line([Vector2(bank.position.x, y), end], LIGHT, FINE)
		y += 6.0
	for island: Rect2 in MapTunnels.ISLANDS:
		_draw_island(_get_heap(island), basin.position.x == island.position.x)
	for drain: Vector3 in MapTunnels.DRAINS:
		_draw_drain(plan.at(Vector2(drain.x, drain.y)), drain.z)
	_draw_steps(plan.space(MapTunnels.BASIN_LEDGE.position, MapTunnels.BASIN_LEDGE.end), true, LIGHT)
	_draw_steps(plan.space(MapTunnels.MACHINE_LEDGE.position, MapTunnels.MACHINE_LEDGE.end), false, LIGHT)
	_draw_pump(plan.space(MapTunnels.PUMP.position, MapTunnels.PUMP.end))
	_draw_steps(plan.space(MapTunnels.STORE_SHELF.position, MapTunnels.STORE_SHELF.end), true, LIGHT)
	var crates: Rect2 = plan.space(MapTunnels.STORE_CRATES.position, MapTunnels.STORE_CRATES.end)
	_box(crates, LIGHT, FINE)
	_line([crates.position, crates.end], LIGHT, FINE)
	_draw_sign(&"ladder", _get_ladder_down(), LADDER_DOWN, PENCIL, 2.0)
	# Here one comes in from the bank of the old hall.
	var way_in: Rect2 = MapTunnels.LOWER_DOORS[&"hall_to_service"].space
	var foot: Vector2 = plan.at(Vector2(way_in.end.x, way_in.get_center().y)) + Vector2(0.0, 5.0)
	_line([foot, foot + Vector2(0.0, -22.0)], PENCIL, FINE)
	_line([foot + Vector2(-4.0, -16.0), foot + Vector2(0.0, -22.0), foot + Vector2(4.0, -16.0)], PENCIL, FINE)


# Parts


## The four walls of a room with a gap at each of these doors that is in one of them.
func _draw_room(room: Rect2, doors: Dictionary[StringName, MapTunnels.Door], plan: MapPlaces.Plan, width: float = ROOM_WALL) -> void:
	for along_x: bool in [true, false]:
		var from: float = room.position.x if along_x else room.position.y
		var to: float = room.end.x if along_x else room.end.y
		for side: float in ([room.position.y, room.end.y] if along_x else [room.position.x, room.end.x]):
			var spans: PackedVector2Array = [Vector2(from, to)]
			for door: MapTunnels.Door in doors.values():
				var opening: Rect2 = door.space
				var start: float = opening.position.y if along_x else opening.position.x
				var end: float = opening.end.y if along_x else opening.end.x
				if door.is_along_x == along_x or side < start - 0.05 or side > end + 0.05:
					continue
				spans = _without(spans, opening.position.x if along_x else opening.position.y, opening.end.x if along_x else opening.end.y)
			for span: Vector2 in spans:
				if along_x:
					_draw_ink([Vector2(span.x, side), Vector2(span.y, side)], plan, PENCIL, width)
				else:
					_draw_ink([Vector2(side, span.x), Vector2(side, span.y)], plan, PENCIL, width)


## The two sides of an opening, through the thickness of the wall.
func _draw_jambs(door: MapTunnels.Door, plan: MapPlaces.Plan) -> void:
	var space: Rect2 = door.space
	if door.is_along_x:
		for z: float in [space.position.y, space.end.y]:
			_line([plan.at(Vector2(space.position.x, z)), plan.at(Vector2(space.end.x, z))], PENCIL, FINE)
	else:
		for x: float in [space.position.x, space.end.x]:
			_line([plan.at(Vector2(x, space.position.y)), plan.at(Vector2(x, space.end.y))], PENCIL, FINE)


## A wall through these places of a plan, drawn twice as every wall.
func _draw_ink(places: PackedVector2Array, plan: MapPlaces.Plan, color: Color = PENCIL, width: float = ROOM_WALL) -> void:
	var points: PackedVector2Array = []
	for place: Vector2 in places:
		points.append(plan.at(place))
	_line(points, color, width)
	_line(points, Color(color, color.a * AGAIN), width * 0.6)


## Steps or boards across a way, which leads from left to right on the sheet or from top to bottom.
func _draw_steps(area: Rect2, is_level: bool, color: Color = PENCIL) -> void:
	var long: float = area.size.x if is_level else area.size.y
	var count: int = maxi(roundi(long / STEP), 2)
	for index: int in count + 1:
		var share: float = index / float(count)
		if is_level:
			var x: float = lerpf(area.position.x, area.end.x, share)
			_line([Vector2(x, area.position.y), Vector2(x, area.end.y)], color, 1.5)
		else:
			var y: float = lerpf(area.position.y, area.end.y, share)
			_line([Vector2(area.position.x, y), Vector2(area.end.x, y)], color, 1.5)


func _draw_round(area: Rect2, color: Color) -> void:
	var points: PackedVector2Array = []
	for index: int in 13:
		points.append(area.get_center() + Vector2.from_angle(index * TAU / 12.0) * area.size * 0.5 + _astray(0.4))
	draw_polyline(points, color, FINE, true)


## The box of the heap on an island, at the wall where the island lies.
func _get_heap(island: Rect2) -> Rect2:
	var area: Rect2 = MapTunnels.LOWER.space(island.position, island.end)
	var is_at_top: bool = island.position.x == MapTunnels.LOWER_ROOMS[&"basin"].position.x
	var high: float = area.size.y * HEAP
	return Rect2(area.position + Vector2(0.0, 0.0 if is_at_top else area.size.y - high), Vector2(area.size.x, high))


func _get_ladder_down() -> Vector2:
	return MapTunnels.LOWER.at(MapTunnels.LADDER) + LADDER_UNDER_PLANKS


## A heap of stones that looks out of the water, at the upper wall of the basin or at the lower one.
func _draw_island(area: Rect2, is_at_top: bool) -> void:
	var foot: float = area.position.y if is_at_top else area.end.y
	var peak: float = area.end.y if is_at_top else area.position.y
	var points: PackedVector2Array = []
	for share: float in [0.0, 0.14, 0.34, 0.5, 0.68, 0.86, 1.0]:
		points.append(Vector2(lerpf(area.position.x, area.end.x, share), lerpf(foot, peak, sin(share * PI))) + _astray(1.0))
	_line(points, PENCIL, FINE)
	for share: float in [0.3, 0.5, 0.7]:
		var stone: Vector2 = Vector2(lerpf(area.position.x, area.end.x, share), lerpf(foot, peak, 0.4))
		_line([stone + Vector2(-3.0, 1.5), stone + Vector2(0.0, -2.0), stone + Vector2(3.5, 1.0)], LIGHT, 1.5)


## Some fallen bricks.
func _draw_stones(middle: Vector2) -> void:
	for place: Vector2 in [Vector2(-5.0, 1.5), Vector2(0.5, -1.5), Vector2(1.5, 3.0), Vector2(6.5, 0.5)]:
		var stone: Vector2 = middle + place + _astray(1.0)
		_line([stone + Vector2(-2.0, 1.2), stone + Vector2(-0.8, -1.6), stone + Vector2(2.0, -0.6), stone + Vector2(1.2, 1.6), stone + Vector2(-2.0, 1.2)], LIGHT, 1.5)


## The mouth of a drain, and the pipe behind it for a short way.
func _draw_drain(mouth: Vector2, side: float) -> void:
	var long: float = 7.0 if side < 0.0 else 18.0
	for x: float in [-4.0, 4.0]:
		_line([mouth + Vector2(x, 0.0), mouth + Vector2(x, long * side)], PENCIL, FINE)
	_line([mouth + Vector2(-6.5, 3.0 * side), mouth + Vector2(6.5, 3.0 * side)], PENCIL, FINE)


## What is free of names on a line from top to bottom. A span is its start and its end.
func _free_down(x: float, from: float, to: float) -> PackedVector2Array:
	var free: PackedVector2Array = [Vector2(from, to)]
	for box: Rect2 in _taken:
		if box.position.x < x and box.end.x > x:
			free = _without(free, box.position.y, box.end.y)
	return free


func _draw_pump(area: Rect2) -> void:
	_box(area, PENCIL, FINE)
	_draw_round(area.grow(-3.5), PENCIL)
	_line([Vector2(area.position.x, area.get_center().y), Vector2(area.end.x, area.get_center().y)], LIGHT, FINE)


## A pillar or a piece of wall, seen from above.
func _fill(area: Rect2) -> void:
	_box(area, PENCIL, FINE)
	_line([area.position, area.end], PENCIL, FINE)
