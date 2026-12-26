class_name MapSheet
extends Control
## The sheet of paper with the map that Yurchyk has drawn, for one water state. MapPlaces says what
## stands where, MapWays which ways are open: these are red. A closed one has a cross.
##
## The end wall of the hall is the end of what the people talk about. Behind the boards at the end of the
## middle tier there are abandoned tunnels, they say, and nobody has been there: the boy has drawn a
## broken line around nothing, and a question mark. No way leads there. What the player finds behind the
## wall never comes on the map.
##
## This node draws what the boy has drawn. shaders/hands_ink.gdshader gives the lines the grain of the
## paper, and shaders/hands_paper.gdshader is the paper below them.

const DROUGHT: WaterSystem.State = WaterSystem.State.DROUGHT
const WORKING: WaterSystem.State = WaterSystem.State.WORKING
const SURGE: WaterSystem.State = WaterSystem.State.SURGE

const WATER_NAMES: Dictionary[WaterSystem.State, String] = {
	DROUGHT: "МАЛА ВОДА", WORKING: "ЗВИЧАЙНА ВОДА", SURGE: "ВЕЛИКА ВОДА",
}
const PENCIL: Color = Color(0.15, 0.125, 0.11)
const RED: Color = Color(0.72, 0.13, 0.08)
const BLUE: Color = Color(0.13, 0.32, 0.55)
## So long is a straight piece of a line that is drawn by hand, and so far it goes astray.
const PIECE: float = 22.0
const ASTRAY: float = 1.1
## A wall is a line drawn twice, and the second one is lighter.
const AGAIN: float = 0.45
## Beside a wall there is earth: short lines at this distance, so long.
const EARTH_GAP: float = 8.5
const EARTH: float = 7.0
## How high a wave is.
const WAVE: float = 2.4
## Nothing else is drawn so near to a name.
const ROOM: float = 3.0

const WIDTH: float = 1590.0
const HEIGHT: float = 860.0

const TITLE: Array = ["СУХИЙ БРІД", Vector2(170.0, 60.0), 34.0]
const WATER_NAME: Vector2 = Vector2(1428.0, 62.0)
const WATER_NAME_HEIGHT: float = 25.0
const WATER_LINE_GAP: float = 40.0

## The tunnels that nobody knows: pieces of an outline with gaps between them, short lines inside, the name
## and the question mark.
const UNKNOWN_NAME: Array[Array] = [
	["ЗАКИНУТІ", Vector2(1440.0, 262.0), 23.0], ["ТУНЕЛІ", Vector2(1440.0, 296.0), 23.0],
]
const UNKNOWN_SIGN: Array = ["?", Vector2(1530.0, 330.0), 40.0]
const UNKNOWN_OUTLINE: Array[Array] = [
	[Vector2(1312.0, 262.0), Vector2(1330.0, 238.0), Vector2(1366.0, 226.0)],
	[Vector2(1392.0, 219.0), Vector2(1446.0, 224.0), Vector2(1470.0, 214.0)],
	[Vector2(1502.0, 222.0), Vector2(1532.0, 232.0)],
	[Vector2(1310.0, 304.0), Vector2(1322.0, 330.0), Vector2(1350.0, 344.0)],
	[Vector2(1378.0, 350.0), Vector2(1424.0, 342.0), Vector2(1448.0, 352.0)],
]
const UNKNOWN_SPACE: Rect2 = Rect2(1322.0, 236.0, 226.0, 104.0)

## What the red line, the cross and the signs without a name mean: the text, the middle of the sign and the
## sign, or none for the first two.
const LEGEND_TEXT: float = 34.0
const LEGEND: Array[Array] = [
	["Є ХІД", Vector2(1352.0, 556.0), &""],
	["НЕМА ХОДУ", Vector2(1352.0, 592.0), &""],
	["СХОДИ", Vector2(1352.0, 628.0), &"stairs"],
	["ДРАБИНА", Vector2(1352.0, 664.0), &"ladder"],
	["НАРИ", Vector2(1352.0, 700.0), &"bunk"],
	["ЛАВКА", Vector2(1352.0, 736.0), &"bench"],
	["САДОК НА РИБУ", Vector2(1352.0, 772.0), &"cage"],
]

var _state: WaterSystem.State = WORKING
var _random: RandomNumberGenerator = RandomNumberGenerator.new()
## The boxes of all names and signs. Waves, boards, homes and red lines keep out of them.
var _taken: Array[Rect2] = []


func show_state(state: WaterSystem.State) -> void:
	_state = state
	queue_redraw()


func get_state() -> WaterSystem.State:
	return _state


## The names that are on it: the text, the box that it fills and the height of its letters.
func get_names() -> Array[Array]:
	var names: Array[Array] = [_name_at(TITLE[0] as String, TITLE[1] as Vector2, TITLE[2] as float)]
	names.append(_name_at(WATER_NAMES[_state], WATER_NAME, WATER_NAME_HEIGHT))
	for entry: Array in MapPlaces.NAMES:
		names.append(_name_at(entry[0] as String, MapPlaces.at(entry[1] as StringName, entry[2] as Vector2), entry[3] as float))
	for thing: MapPlaces.Thing in MapPlaces.get_things(_state):
		if thing.text != "":
			names.append(_name_at(thing.text, get_sign_place(thing) + thing.text_at, thing.height))
	for entry: Array in UNKNOWN_NAME + [UNKNOWN_SIGN] as Array[Array]:
		names.append(_name_at(entry[0] as String, entry[1] as Vector2, entry[2] as float))
	for entry: Array in LEGEND:
		var size: Vector2 = Vector2(MapLetters.measure(entry[0] as String, MapPlaces.SMALL), MapPlaces.SMALL)
		var start: Vector2 = (entry[1] as Vector2) + Vector2(LEGEND_TEXT, -size.y * 0.5)
		names.append([entry[0], Rect2(start, size), MapPlaces.SMALL])
	return names


static func get_sign_place(thing: MapPlaces.Thing) -> Vector2:
	return MapPlaces.at(thing.plan, thing.place)


## All words of all sheets, for the test of the letters.
static func get_words() -> PackedStringArray:
	var words: PackedStringArray = [TITLE[0] as String, UNKNOWN_SIGN[0] as String]
	for entry: Array in MapPlaces.NAMES + UNKNOWN_NAME + LEGEND:
		words.append(entry[0] as String)
	for thing: MapPlaces.Thing in MapPlaces.THINGS:
		words.append(thing.text)
	words.append_array(WATER_NAMES.values())
	return words


func _name_at(text: String, middle: Vector2, height: float) -> Array:
	var size: Vector2 = Vector2(MapLetters.measure(text, height), height)
	return [text, Rect2(middle - size * 0.5, size), height]


func _draw() -> void:
	# Every map is a little different, and the same one is always the same.
	_random.seed = 40 + _state
	_find_what_is_taken()
	_draw_water()
	_draw_tunnel()
	_draw_bell_room()
	_draw_quays()
	for tier: StringName in [MapPlaces.LOWEST, MapPlaces.MIDDLE, MapPlaces.TOP]:
		_draw_tier(tier)
	_draw_unknown()
	for way: StringName in MapWays.get_ways():
		if MapWays.is_open(way, _state):
			_draw_way(way)
		else:
			for cross: Array in MapPlaces.CROSSES.get(way, []):
				_draw_cross(MapPlaces.at(cross[0] as StringName, cross[1] as Vector2), 13.0)
	for thing: MapPlaces.Thing in MapPlaces.get_things(_state):
		_draw_thing(thing)
	_draw_legend()
	for entry: Array in get_names():
		var is_water: bool = entry[0] == WATER_NAMES[_state]
		_write(entry[0] as String, (entry[1] as Rect2).position, entry[2] as float, BLUE if is_water else PENCIL)


func _find_what_is_taken() -> void:
	_taken.clear()
	for entry: Array in get_names():
		_taken.append((entry[1] as Rect2).grow(ROOM))
	for thing: MapPlaces.Thing in MapPlaces.get_things(_state):
		if thing.sign_name != &"":
			_taken.append(Rect2(get_sign_place(thing), Vector2.ZERO).grow(thing.get_sign_size() * 0.5))


func _is_taken(point: Vector2) -> bool:
	for box: Rect2 in _taken:
		if box.has_point(point):
			return true
	return false


# Water


func _draw_water() -> void:
	var name_box: Rect2 = _name_at(WATER_NAMES[_state], WATER_NAME, WATER_NAME_HEIGHT)[1]
	var line_y: float = name_box.position.y + WATER_LINE_GAP
	_line([Vector2(name_box.position.x - 4.0, line_y + 2.0), Vector2(name_box.end.x, line_y)], BLUE, 3.0)
	var quays: MapPlaces.Plan = MapPlaces.PLANS[MapPlaces.QUAYS]
	var bridge: MapPlaces.Plan = MapPlaces.PLANS[MapPlaces.FOOTBRIDGE]
	match _state:
		WORKING:
			_draw_waves(quays.space(
				Vector2(-MapPlaces.CANAL_HALF, MapPlaces.HALL_END_Z), Vector2(MapPlaces.CANAL_HALF, -MapPlaces.HALL_END_Z)))
			_draw_waves(bridge.space(
				Vector2(-MapPlaces.FOOTBRIDGE_HALF, MapPlaces.FOOTBRIDGE_Z.x), Vector2(MapPlaces.FOOTBRIDGE_HALF, MapPlaces.FOOTBRIDGE_Z.y)))
		SURGE:
			_draw_waves(quays.space(
				Vector2(-MapPlaces.HALL_HALF, MapPlaces.HALL_END_Z), Vector2(MapPlaces.HALL_HALF, -MapPlaces.HALL_END_Z)))
			_draw_waves(bridge.space(
				Vector2(-MapPlaces.FOOTBRIDGE_HALF, MapPlaces.FOOTBRIDGE_Z.x), Vector2(MapPlaces.FOOTBRIDGE_HALF, MapPlaces.FOOTBRIDGE_Z.y)))
			_draw_waves(MapPlaces.PLANS[MapPlaces.TUNNEL].space(
				Vector2(-MapPlaces.TUNNEL_HALF, MapPlaces.SURGE_REACHES_Z), Vector2(MapPlaces.TUNNEL_HALF, MapPlaces.TUNNEL_Z.y)))


func _draw_waves(space: Rect2) -> void:
	var area: Rect2 = space.grow_individual(-7.0, -7.0, -7.0, -3.0)
	var y: float = area.position.y + 4.0
	while y < area.end.y:
		# From left to right between the boxes that this wave would run into.
		var free: PackedVector2Array = [Vector2(area.position.x, area.end.x)]
		for box: Rect2 in _taken:
			if box.position.y < y + WAVE and box.end.y > y - WAVE:
				free = _without(free, box.position.x, box.end.x)
		var shift: float = _random.randf() * TAU
		for span: Vector2 in free:
			var points: PackedVector2Array = []
			var x: float = span.x
			while x <= span.y:
				points.append(Vector2(x, y + sin(x * 0.23 + shift) * WAVE + _random.randf_range(-0.5, 0.5)))
				x += 7.0
			if points.size() > 2:
				_draw_wave(points)
		y += 14.0


func _draw_wave(points: PackedVector2Array) -> void:
	draw_polyline(points, Color(BLUE, 0.5), 1.9, true)


## What is left of these spans without the one between two places. A span is its start and its end.
func _without(spans: PackedVector2Array, from: float, to: float) -> PackedVector2Array:
	var left: PackedVector2Array = []
	for span: Vector2 in spans:
		if to <= span.x or from >= span.y:
			left.append(span)
			continue
		if from > span.x:
			left.append(Vector2(span.x, from))
		if to < span.y:
			left.append(Vector2(to, span.y))
	return left


# Places


func _draw_tunnel() -> void:
	var tunnel: MapPlaces.Plan = MapPlaces.PLANS[MapPlaces.TUNNEL]
	var bridge: MapPlaces.Plan = MapPlaces.PLANS[MapPlaces.FOOTBRIDGE]
	var half: float = MapPlaces.TUNNEL_HALF
	for side: float in [-1.0, 1.0]:
		var wall: PackedVector2Array = [
			tunnel.at(Vector2(half * side, MapPlaces.TUNNEL_Z.x)), tunnel.at(Vector2(half * side, MapPlaces.TUNNEL_Z.y)),
			bridge.at(Vector2(MapPlaces.FOOTBRIDGE_HALF * side, MapPlaces.FOOTBRIDGE_Z.x)),
			bridge.at(Vector2(MapPlaces.FOOTBRIDGE_HALF * side, MapPlaces.FOOTBRIDGE_Z.y)),
		]
		_draw_wall(wall, side)
		var deck: float = MapPlaces.FOOTBRIDGE_DECK_HALF * side
		_line([bridge.at(Vector2(deck, MapPlaces.FOOTBRIDGE_Z.x)), bridge.at(Vector2(deck, MapPlaces.FOOTBRIDGE_Z.y))], PENCIL, 2.0)
	for z: float in [35.6, 33.8, 27.6, 25.8, 24.0]:
		_line([bridge.at(Vector2(-MapPlaces.FOOTBRIDGE_DECK_HALF, z)), bridge.at(Vector2(MapPlaces.FOOTBRIDGE_DECK_HALF, z))], PENCIL, 1.8)


func _draw_bell_room() -> void:
	var plan: MapPlaces.Plan = MapPlaces.PLANS[MapPlaces.BELL_ROOM]
	var room: Rect2 = plan.space(MapPlaces.BELL_ROOM_SPACE.position, MapPlaces.BELL_ROOM_SPACE.end)
	_draw_wall([Vector2(room.end.x, room.position.y), room.position, Vector2(room.position.x, room.end.y), room.end], -1.0)
	var door: Vector2 = plan.at(MapPlaces.BELL_DOOR)
	_line([Vector2(room.end.x, room.position.y), door + Vector2(0.0, -8.0)], PENCIL, 3.0)
	_line([door + Vector2(0.0, 8.0), room.end], PENCIL, 3.0)


func _draw_quays() -> void:
	var plan: MapPlaces.Plan = MapPlaces.PLANS[MapPlaces.QUAYS]
	var half: float = MapPlaces.HALL_HALF
	var end_z: float = MapPlaces.HALL_END_Z
	for side: float in [-1.0, 1.0]:
		var bridge: float = MapPlaces.FOOTBRIDGE_HALF * side
		_draw_wall([
			plan.at(Vector2(bridge, end_z)), plan.at(Vector2(half * side, end_z)), plan.at(Vector2(half * side, -end_z)),
			plan.at(Vector2(0.0, -end_z)),
		], side)
		_line([plan.at(Vector2(MapPlaces.CANAL_HALF * side, end_z)), plan.at(Vector2(MapPlaces.CANAL_HALF * side, -end_z))], PENCIL, 2.5)
	_draw_boards(plan.space(
		Vector2(-MapPlaces.CANAL_HALF, MapPlaces.END_BRIDGE_Z + MapPlaces.END_BRIDGE_HALF),
		Vector2(MapPlaces.CANAL_HALF, MapPlaces.END_BRIDGE_Z - MapPlaces.END_BRIDGE_HALF)))
	for berth: Vector2 in MapPlaces.BERTHS:
		var side: float = signf(berth.x)
		_draw_boards(plan.space(
			Vector2(MapPlaces.CANAL_HALF * side, berth.y + 0.5), Vector2(MapPlaces.JETTY_END_X * side, berth.y - 0.5)))
	for cage: Vector2 in MapPlaces.CAGES:
		_draw_cage(plan.at(cage))
	_draw_boat(plan)


## Two galleries with the homes along the wall, and the bridges between them.
func _draw_tier(tier: StringName) -> void:
	var plan: MapPlaces.Plan = MapPlaces.PLANS[tier]
	var end_z: float = MapPlaces.TIER_END_Z
	for side: float in [-1.0, 1.0]:
		var gallery: Rect2 = plan.space(Vector2(MapPlaces.RAIL_X * side, end_z), Vector2(MapPlaces.OUTER_X * side, -end_z))
		_box(gallery, PENCIL, 3.0)
		_box(gallery, Color(PENCIL, AGAIN), 1.8)
	for z: float in MapPlaces.BRIDGES_Z:
		_draw_boards(plan.space(
			Vector2(-MapPlaces.RAIL_X, z + MapPlaces.BRIDGE_HALF), Vector2(MapPlaces.RAIL_X, z - MapPlaces.BRIDGE_HALF)))
	for row: Vector3 in MapPlaces.HOMES:
		_draw_homes(plan, row)
	if tier != MapPlaces.MIDDLE:
		return
	# The landings before the two doors, and the boards that are nailed over the second one.
	for door: Vector2 in [MapPlaces.BELL_DOOR, MapPlaces.BOARDED_DOOR]:
		var landing: float = signf(door.y) * end_z
		for x: float in [door.x - 0.8, door.x + 0.8]:
			_line([plan.at(Vector2(x, landing)), plan.at(Vector2(x, door.y))], PENCIL, 2.2)
	_draw_boarded_door(plan.at(MapPlaces.BOARDED_DOOR))


## One home beside the other, and beds in some of them.
func _draw_homes(plan: MapPlaces.Plan, row: Vector3) -> void:
	var from: Vector2 = plan.at(Vector2(MapPlaces.HOMES_X * row.x, row.y))
	var to: Vector2 = plan.at(Vector2(MapPlaces.OUTER_X * row.x, row.z))
	_line([from, Vector2(to.x, from.y)], Color(PENCIL, 0.6), 1.8)
	var count: int = maxi(roundi((to.x - from.x) / 54.0), 1)
	var wide: float = (to.x - from.x) / count
	for index: int in count + 1:
		var x: float = from.x + wide * index
		var post: Vector2 = Vector2(x, from.y)
		if not _is_taken(post) and not _is_taken(Vector2(x, to.y)):
			_line([post, Vector2(x, to.y)], Color(PENCIL, 0.6), 1.8)
		var middle: Vector2 = Vector2(x + wide * 0.5, (from.y + to.y) * 0.5)
		if index < count and index % 2 == 0 and not _is_taken(middle) and not _is_taken(middle + Vector2(12.0, 0.0)) and not _is_taken(middle - Vector2(12.0, 0.0)):
			_draw_sign(&"bunk", middle, 17.0, Color(PENCIL, 0.75), 1.6)


func _draw_boarded_door(middle: Vector2) -> void:
	for x: float in [-3.0, 5.0]:
		_line([middle + Vector2(x, -17.0), middle + Vector2(x, 17.0)], PENCIL, 3.0)
	for y: float in [-13.0, -5.0, 3.0, 11.0]:
		_line([middle + Vector2(-19.0, y + _random.randf_range(-4.0, 4.0)), middle + Vector2(20.0, y + _random.randf_range(-4.0, 4.0))], PENCIL, 2.6)


func _draw_unknown() -> void:
	for piece: Array in UNKNOWN_OUTLINE:
		_line(PackedVector2Array(piece), Color(PENCIL, 0.7), 2.4)
	var x: float = UNKNOWN_SPACE.position.x
	while x < UNKNOWN_SPACE.end.x:
		var start: Vector2 = Vector2(x, UNKNOWN_SPACE.position.y + _random.randf_range(0.0, 74.0))
		var end: Vector2 = start + Vector2(-13.0, 26.0) * _random.randf_range(0.7, 1.2)
		if not _is_taken(start) and not _is_taken(end) and not _is_taken((start + end) * 0.5):
			_line([start, end], Color(PENCIL, 0.35), 1.8)
		x += 9.0


## A wall with the earth behind it. "side" is 1 if the earth is on the right of whoever walks along the points.
func _draw_wall(points: PackedVector2Array, side: float) -> void:
	_line(points, PENCIL, 3.5)
	_line(points, Color(PENCIL, AGAIN), 2.0)
	for index: int in points.size() - 1:
		var along: Vector2 = points[index].direction_to(points[index + 1])
		var out: Vector2 = Vector2(-along.y, along.x) * side
		for step: int in int(points[index].distance_to(points[index + 1]) / EARTH_GAP):
			var foot: Vector2 = points[index] + along * (step + 0.5) * EARTH_GAP
			var end: Vector2 = foot + (out + along * 0.6) * EARTH * _random.randf_range(0.7, 1.2)
			if not _is_taken(end):
				draw_line(foot, end + _astray(ASTRAY), Color(PENCIL, AGAIN), 1.8, true)


## The boards of a bridge or a jetty, drawn across the way that leads over it.
func _draw_boards(space: Rect2) -> void:
	_box(space, PENCIL, 2.2)
	var y: float = space.position.y + 8.0
	while y < space.end.y - 2.0:
		_line([Vector2(space.position.x, y), Vector2(space.end.x, y)], Color(PENCIL, 0.7), 1.6)
		y += 8.0


func _draw_cage(middle: Vector2) -> void:
	var box: Rect2 = Rect2(middle, Vector2.ZERO).grow_individual(13.0, 8.0, 13.0, 8.0)
	_box(box, PENCIL, 2.0)
	for x: float in [-6.0, 0.0, 6.0]:
		_line([middle + Vector2(x, -8.0), middle + Vector2(x, 8.0)], Color(PENCIL, 0.7), 1.4)


## The boat lies at the berth of the left quay, afloat or on the ground.
func _draw_boat(plan: MapPlaces.Plan) -> void:
	var berth: Vector2 = MapPlaces.BERTHS[0]
	var half: Vector2 = Vector2(MapPlaces.BOAT_HALF.y * plan.scale.x, MapPlaces.BOAT_HALF.x * plan.scale.y)
	var middle: Vector2 = plan.at(berth)
	var hull: PackedVector2Array = []
	for point: Vector2 in [
		Vector2(-1.0, 0.0), Vector2(-0.72, 0.9), Vector2(0.0, 1.15), Vector2(0.72, 0.9), Vector2(1.0, 0.0),
		Vector2(0.72, -0.9), Vector2(0.0, -1.15), Vector2(-0.72, -0.9), Vector2(-1.0, 0.0),
	]:
		hull.append(middle + point * half)
	_line(hull, PENCIL, 3.0)
	for x: float in [-0.45, 0.45]:
		_line([middle + Vector2(x * half.x, -half.y), middle + Vector2(x * half.x, half.y)], PENCIL, 2.0)
	_line([middle + Vector2(-0.3 * half.x, -half.y * 0.5), middle + Vector2(0.35 * half.x, half.y * 0.6)], PENCIL, 1.8)


# Things


func _draw_thing(thing: MapPlaces.Thing) -> void:
	if thing.sign_name == &"":
		return
	var place: Vector2 = get_sign_place(thing)
	var is_open: bool = thing.way != &"" and MapWays.is_open(thing.way, _state)
	_draw_sign(thing.sign_name, place, thing.get_sign_size(), RED if is_open else PENCIL)
	if thing.way != &"" and not is_open:
		_draw_cross(place, 13.0)


func _draw_sign(sign_name: StringName, middle: Vector2, size: float, color: Color, width: float = 2.3) -> void:
	for stroke: PackedVector2Array in MapSigns.write(sign_name, size):
		var points: PackedVector2Array = []
		for point: Vector2 in stroke:
			points.append(middle + point + _astray(0.6))
		draw_polyline(points, color, width, true)


func _draw_legend() -> void:
	for index: int in LEGEND.size():
		var place: Vector2 = LEGEND[index][1]
		match index:
			0:
				_dash([place + Vector2(-20.0, 0.0), place + Vector2(20.0, 0.0)])
			1:
				_draw_cross(place, 10.0)
			_:
				if LEGEND[index][2] == &"cage":
					_draw_cage(place)
				else:
					_draw_sign(LEGEND[index][2] as StringName, place, 22.0, PENCIL)


# Ways


func _draw_way(way: StringName) -> void:
	for line: Array in MapPlaces.WAY_LINES.get(way, []):
		var points: PackedVector2Array = []
		for place: Vector2 in line.slice(1):
			points.append(MapPlaces.at(line[0] as StringName, place))
		_dash(points)
		if way in MapPlaces.WITH_ARROW and line == (MapPlaces.WAY_LINES[way] as Array)[-1]:
			_draw_arrow(points[-1], points[-1] - points[-2])


## A row of red dashes. Those that would go through a name or a sign are left out.
func _dash(points: PackedVector2Array) -> void:
	for index: int in points.size() - 1:
		var from: Vector2 = points[index]
		var to: Vector2 = points[index + 1]
		var length: float = from.distance_to(to)
		var count: int = maxi(roundi(length / 19.0), 1)
		for part: int in count:
			var start: Vector2 = from.lerp(to, part / float(count))
			var end: Vector2 = from.lerp(to, (part + 0.62) / count)
			if not _is_taken(start) and not _is_taken(end):
				_line([start, end], RED, 3.4)


func _draw_arrow(tip: Vector2, direction: Vector2) -> void:
	if _is_taken(tip):
		return
	var back: Vector2 = -direction.normalized() * 12.0
	_line([tip + back.rotated(0.55), tip, tip + back.rotated(-0.55)], RED, 3.4)


func _draw_cross(middle: Vector2, half: float) -> void:
	_line([middle + Vector2(-half, -half), middle + Vector2(half, half)], PENCIL, 4.6)
	_line([middle + Vector2(half, -half), middle + Vector2(-half, half)], PENCIL, 4.6)


# The hand


func _write(text: String, place: Vector2, height: float, color: Color) -> void:
	for stroke: PackedVector2Array in MapLetters.write(text, height, _random):
		var points: PackedVector2Array = []
		for point: Vector2 in stroke:
			points.append(place + point)
		draw_polyline(points, color, maxf(height * 0.11, 2.3), true)


func _box(area: Rect2, color: Color, width: float) -> void:
	_line([
		area.position, Vector2(area.end.x, area.position.y), area.end,
		Vector2(area.position.x, area.end.y), area.position], color, width)


## A line as a hand draws it, never quite straight.
func _line(points: PackedVector2Array, color: Color, width: float) -> void:
	var drawn: PackedVector2Array = [points[0] + _astray(ASTRAY)]
	for index: int in points.size() - 1:
		var pieces: int = maxi(ceili(points[index].distance_to(points[index + 1]) / PIECE), 1)
		for piece: int in pieces:
			drawn.append(points[index].lerp(points[index + 1], (piece + 1.0) / pieces) + _astray(ASTRAY))
	draw_polyline(drawn, color, width, true)


func _astray(most: float) -> Vector2:
	return Vector2(_random.randf_range(-most, most), _random.randf_range(-most, most))
