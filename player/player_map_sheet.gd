class_name MapSheet
extends MapTunnelsDrawing
## The sheet of paper with a map that Yurchyk has drawn, for one water state. MapPlaces says what stands
## where, MapWays which ways are open: these are red. A closed one has a cross.
##
## There are two maps of the same station. The true one, from the crate of Sych, shows the abandoned tunnels
## behind the boards at the end of the middle tier. On the other one, from Yurchyk's own board, he has to
## leave them out: there is earth behind the wall, as everywhere, and nothing tells that something is missing.
## In both of them no way leads there, and behind the end wall of the hall there is nothing at the canal. What
## the player finds there never comes on the map.
##
## The names here and in MapPlaces and MapTunnels are keys of texts/, and they are translated while it is drawn.
##
## This node draws what the boy has drawn. shaders/hands_ink.gdshader gives the lines the grain of the
## paper, and shaders/hands_paper.gdshader is the paper below them.

const WATER_NAMES: Dictionary[WaterSystem.State, String] = {
	DROUGHT: "MAP_LOW_WATER", WORKING: "MAP_USUAL_WATER", SURGE: "MAP_HIGH_WATER",
}
const WIDTH: float = 1590.0
const HEIGHT: float = 860.0

const TITLE: Array = ["MAP_TITLE", Vector2(170.0, 60.0), 34.0]
## Under the title: from whom she has it. The key goes from one map to the other.
const WHOSE: Dictionary[bool, String] = {true: "MAP_OF_SYCH", false: "MAP_OF_YURCHYK"}
const WHOSE_AT: Vector2 = Vector2(170.0, 99.0)
const WHOSE_HEIGHT: float = 18.0
const WATER_NAME: Vector2 = Vector2(1428.0, 62.0)
const WATER_NAME_HEIGHT: float = 25.0
const WATER_LINE_GAP: float = 40.0

## What the red line, the cross and the signs without a name mean: the text, the middle of the sign and the
## sign, or none for the first two.
const LEGEND_TEXT: float = 34.0
const LEGEND: Array[Array] = [
	["MAP_WAY_OPEN", Vector2(1352.0, 556.0), &""],
	["MAP_WAY_CLOSED", Vector2(1352.0, 592.0), &""],
	["MAP_STAIRS", Vector2(1352.0, 628.0), &"stairs"],
	["MAP_LADDER", Vector2(1352.0, 664.0), &"ladder"],
	["MAP_BUNK", Vector2(1352.0, 700.0), &"bunk"],
	["MAP_BENCH", Vector2(1352.0, 736.0), &"bench"],
	["MAP_CAGE", Vector2(1352.0, 772.0), &"cage"],
]

var _state: WaterSystem.State = WORKING
var _is_true: bool = true


## With the abandoned tunnels if it is a true one.
func show_map(state: WaterSystem.State, is_true: bool) -> void:
	_state = state
	_is_true = is_true
	queue_redraw()


func get_state() -> WaterSystem.State:
	return _state


func is_true_one() -> bool:
	return _is_true


## The names that are on it, in the language of this moment: the text, the box that it fills and the height of its
## letters.
func get_names() -> Array[Array]:
	var names: Array[Array] = [_name_at(tr(TITLE[0] as String), TITLE[1] as Vector2, TITLE[2] as float)]
	names.append(_name_at(tr(WHOSE[_is_true]), WHOSE_AT, WHOSE_HEIGHT))
	names.append(_name_at(tr(WATER_NAMES[_state]), WATER_NAME, WATER_NAME_HEIGHT))
	for entry: Array in MapPlaces.NAMES:
		var there: Array = MapPlaces.place_and_height(entry)
		names.append(_name_at(tr(entry[0] as String), MapPlaces.at(entry[1] as StringName, there[0] as Vector2), there[1] as float))
	for thing: MapPlaces.Thing in MapPlaces.get_things(_state):
		if thing.text != "":
			names.append(_name_at(tr(thing.text), get_sign_place(thing) + thing.get_text_at(), thing.height))
	for entry: Array in LEGEND:
		var text: String = tr(entry[0] as String)
		var size: Vector2 = Vector2(MapLetters.measure(text, MapPlaces.SMALL), MapPlaces.SMALL)
		var start: Vector2 = (entry[1] as Vector2) + Vector2(LEGEND_TEXT, -size.y * 0.5)
		names.append([text, Rect2(start, size), MapPlaces.SMALL])
	if _is_true:
		for entry: Array in MapTunnels.get_names():
			var there: Array = MapPlaces.place_and_height(entry)
			names.append(_name_at(tr(entry[0] as String), there[0] as Vector2, there[1] as float))
	return names


static func get_sign_place(thing: MapPlaces.Thing) -> Vector2:
	return MapPlaces.at(thing.plan, thing.place)


## All words of all sheets in the language of this moment, for the test of the letters.
static func get_words() -> PackedStringArray:
	var keys: PackedStringArray = [TITLE[0] as String]
	for entry: Array in MapPlaces.NAMES + LEGEND + MapTunnels.get_names():
		keys.append(entry[0] as String)
	for thing: MapPlaces.Thing in MapPlaces.THINGS:
		if thing.text != "":
			keys.append(thing.text)
	keys.append_array(WATER_NAMES.values())
	keys.append_array(WHOSE.values())
	var words: PackedStringArray = []
	for key: String in keys:
		words.append(TranslationServer.translate(key))
	return words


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
	for way: StringName in MapWays.get_ways():
		if MapWays.is_open(way, _state):
			_draw_way(way)
		else:
			for cross: Array in MapPlaces.CROSSES.get(way, []):
				_draw_cross(MapPlaces.at(cross[0] as StringName, cross[1] as Vector2), 13.0)
	for thing: MapPlaces.Thing in MapPlaces.get_things(_state):
		_draw_thing(thing)
	_draw_legend()
	if _is_true:
		_draw_tunnels(_state)
	for entry: Array in get_names():
		var is_water: bool = entry[0] == tr(WATER_NAMES[_state])
		_write(entry[0] as String, (entry[1] as Rect2).position, entry[2] as float, BLUE if is_water else PENCIL)


func _find_what_is_taken() -> void:
	_taken.clear()
	for entry: Array in get_names():
		_taken.append((entry[1] as Rect2).grow(ROOM))
	for thing: MapPlaces.Thing in MapPlaces.get_things(_state):
		if thing.sign_name != &"":
			_taken.append(Rect2(get_sign_place(thing), Vector2.ZERO).grow(thing.get_sign_size() * 0.5))


# Water


func _draw_water() -> void:
	var name_box: Rect2 = _name_at(tr(WATER_NAMES[_state]), WATER_NAME, WATER_NAME_HEIGHT)[1]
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
	var doors: Array[Vector2] = [MapPlaces.BELL_DOOR]
	if _is_true:
		doors.append(MapPlaces.BOARDED_DOOR)
		_draw_boarded_door(plan.at(MapPlaces.BOARDED_DOOR))
	else:
		# He has to leave the second one out, and draws the earth behind a wall there.
		_draw_earth([
			plan.at(Vector2(MapPlaces.RAIL_X, -end_z)), plan.at(Vector2(MapPlaces.OUTER_X, -end_z))], -1.0)
	for door: Vector2 in doors:
		var landing: float = signf(door.y) * end_z
		for x: float in [door.x - 0.8, door.x + 0.8]:
			_line([plan.at(Vector2(x, landing)), plan.at(Vector2(x, door.y))], PENCIL, 2.2)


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
