class_name MapSheet
extends Control
## The sheet of paper with the map that Yurchyk has drawn, for one water state. It is a plan and
## not to scale: the route leads from the left to the right, and the side +x of the level is
## below. MapWays says which ways are open: these are red. A closed one has a cross.

const WATER_NAMES: Dictionary[WaterSystem.State, String] = {
	WaterSystem.State.DROUGHT: "МАЛА ВОДА",
	WaterSystem.State.WORKING: "ЗВИЧАЙНА ВОДА",
	WaterSystem.State.SURGE: "ВЕЛИКА ВОДА",
}
const PAPER: Color = Color(0.83, 0.75, 0.58)
const EDGE: Color = Color(0.5, 0.4, 0.26)
const PENCIL: Color = Color(0.19, 0.16, 0.14)
const RED: Color = Color(0.72, 0.13, 0.08)
const BLUE: Color = Color(0.13, 0.32, 0.55)
const BRICK: Color = Color(0.62, 0.3, 0.16)
## So long is a straight piece of a line that is drawn by hand, and so far it goes astray.
const PIECE: float = 22.0
const ASTRAY: float = 1.1

## The outlines of the places.
const TUNNEL: Rect2 = Rect2(55.0, 290.0, 215.0, 72.0)
const FOOTBRIDGE: Rect2 = Rect2(270.0, 268.0, 112.0, 116.0)
const HALL: Rect2 = Rect2(430.0, 172.0, 320.0, 336.0)
const BELL_ROOM: Rect2 = Rect2(268.0, 520.0, 126.0, 112.0)
const PASSAGE: Rect2 = Rect2(792.0, 290.0, 148.0, 72.0)
const SLUICE: Rect2 = Rect2(940.0, 220.0, 190.0, 288.0)
const WALKWAY: Rect2 = Rect2(750.0, 432.0, 190.0, 40.0)
## The canal, from the footbridge to the end of the sluice hall.
const CANAL: Rect2 = Rect2(270.0, 300.0, 860.0, 52.0)

## Text, its place and its height.
const NAMES: Array[Array] = [
	["СУХИЙ БРІД", Vector2(60.0, 52.0), 40.0],
	["ТУНЕЛЬ", Vector2(92.0, 252.0), 24.0],
	["МІСТОК", Vector2(262.0, 230.0), 24.0],
	["ЗАЛА", Vector2(536.0, 124.0), 34.0],
	["РИНОК", Vector2(470.0, 408.0), 20.0],
	["ЧОВЕН", Vector2(614.0, 372.0), 19.0],
	["НИЖНІЙ ЯРУС", Vector2(500.0, 184.0), 19.0],
	["СЕРЕДНІЙ ЯРУС", Vector2(498.0, 471.0), 19.0],
	["ДЗВІН", Vector2(286.0, 648.0), 24.0],
	["ЦЕГЛА!", Vector2(764.0, 248.0), 22.0],
	["ХІД", Vector2(844.0, 372.0), 22.0],
	["ШЛЮЗ", Vector2(984.0, 178.0), 28.0],
	["ВЕРХНІЙ ОБХІД", Vector2(724.0, 526.0), 22.0],
	["Є ХІД", Vector2(824.0, 604.0), 22.0],
	["НЕМА ХОДУ", Vector2(824.0, 648.0), 22.0],
]
const WATER_NAME_END: Vector2 = Vector2(1128.0, 60.0)
const WATER_NAME_HEIGHT: float = 30.0

## The lines of the ways in MapWays, and where the cross is if they are closed.
const WAY_LINES: Dictionary[StringName, Array] = {
	&"footbridge": [Vector2(72.0, 326.0), Vector2(270.0, 326.0), Vector2(444.0, 326.0)],
	&"market": [Vector2(446.0, 340.0), Vector2(456.0, 392.0), Vector2(552.0, 394.0)],
	&"boat": [Vector2(600.0, 378.0), Vector2(600.0, 276.0)],
	&"lowest_tier": [Vector2(640.0, 268.0), Vector2(640.0, 212.0)],
	&"bell_room": [Vector2(446.0, 464.0), Vector2(414.0, 502.0), Vector2(366.0, 556.0)],
	&"middle_tier": [Vector2(466.0, 452.0), Vector2(724.0, 452.0)],
	&"canal_bed": [Vector2(566.0, 398.0), Vector2(578.0, 340.0), Vector2(784.0, 326.0)],
	&"passage": [Vector2(800.0, 326.0), Vector2(960.0, 328.0), Vector2(1024.0, 428.0)],
	&"stairs": [Vector2(1072.0, 452.0), Vector2(954.0, 452.0)],
	&"upper_walkway": [Vector2(932.0, 452.0), Vector2(740.0, 452.0)],
}
const CROSSES: Dictionary[StringName, Vector2] = {
	&"footbridge": Vector2(326.0, 326.0),
	&"market": Vector2(500.0, 393.0),
	&"boat": Vector2(600.0, 326.0),
	&"lowest_tier": Vector2(640.0, 238.0),
	&"canal_bed": Vector2(700.0, 330.0),
	&"passage": Vector2(866.0, 326.0),
}
## Ways that can be used only in the direction in which they are drawn.
const ONE_WAY: Array[StringName] = [&"upper_walkway"]
## The pools that a drought leaves, middle and size.
const POOLS: Array[Vector4] = [
	Vector4(834.0, 344.0, 20.0, 9.0), Vector4(898.0, 306.0, 20.0, 9.0), Vector4(1000.0, 326.0, 26.0, 18.0),
]

var _state: WaterSystem.State = WaterSystem.State.WORKING
var _random: RandomNumberGenerator = RandomNumberGenerator.new()


func show_state(state: WaterSystem.State) -> void:
	_state = state
	queue_redraw()


func get_state() -> WaterSystem.State:
	return _state


## All words of the sheet, for the test of the letters.
static func get_words() -> PackedStringArray:
	var words: PackedStringArray = []
	for entry: Array in NAMES:
		words.append(entry[0] as String)
	words.append_array(WATER_NAMES.values())
	return words


func _draw() -> void:
	# Every map is a little different, and the same one is always the same.
	_random.seed = 40 + _state
	_draw_paper()
	_draw_water()
	_draw_places()
	for entry: Array in NAMES:
		_write(entry[0] as String, entry[1] as Vector2, entry[2] as float, PENCIL)
	var water: String = WATER_NAMES[_state]
	var length: float = MapLetters.measure(water, WATER_NAME_HEIGHT)
	var start: Vector2 = WATER_NAME_END - Vector2(length, 0.0)
	_write(water, start, WATER_NAME_HEIGHT, BLUE)
	_line([start + Vector2(-4.0, 44.0), start + Vector2(length, 42.0)], BLUE, 3.0)
	for way: StringName in MapWays.get_ways():
		if MapWays.is_open(way, _state):
			_draw_way(way)
		elif CROSSES.has(way):
			_draw_cross(CROSSES[way], 13.0)
	_dash([Vector2(752.0, 616.0), Vector2(810.0, 616.0)])
	_draw_cross(Vector2(782.0, 660.0), 11.0)


# Paper


func _draw_paper() -> void:
	var outline: PackedVector2Array = []
	var corners: PackedVector2Array = [
		Vector2(6.0, 8.0), Vector2(size.x - 8.0, 5.0), Vector2(size.x - 5.0, size.y - 7.0), Vector2(9.0, size.y - 5.0),
	]
	for index: int in corners.size():
		var from: Vector2 = corners[index]
		var to: Vector2 = corners[(index + 1) % corners.size()]
		for step: int in 24:
			outline.append(from.lerp(to, step / 24.0) + _astray(2.2))
	draw_colored_polygon(outline, PAPER)
	for stain: int in 9:
		var place: Vector2 = Vector2(_random.randf() * size.x, _random.randf() * size.y)
		var radius: float = _random.randf_range(30.0, 90.0)
		place = place.clamp(Vector2.ONE * (radius + 14.0), size - Vector2.ONE * (radius + 14.0))
		draw_circle(place, radius, Color(EDGE, 0.05))
		draw_circle(place + _astray(6.0), radius * 0.7, Color(EDGE, 0.04))
	outline.append(outline[0])
	draw_polyline(outline, Color(EDGE, 0.35), 14.0, true)
	draw_polyline(outline, EDGE, 3.0, true)
	# It was folded twice across and once along.
	for share: float in [1.0 / 3.0, 2.0 / 3.0]:
		_fold(Vector2(size.x * share, 10.0), Vector2(size.x * share, size.y - 10.0), Vector2.RIGHT)
	_fold(Vector2(12.0, size.y * 0.5), Vector2(size.x - 12.0, size.y * 0.5), Vector2.DOWN)


func _fold(from: Vector2, to: Vector2, aside: Vector2) -> void:
	draw_line(from, to, Color(EDGE, 0.45), 2.0, true)
	draw_line(from + aside * 2.5, to + aside * 2.5, Color(1.0, 0.96, 0.84, 0.4), 2.5, true)


# Water


func _draw_water() -> void:
	match _state:
		WaterSystem.State.DROUGHT:
			for pool: Vector4 in POOLS:
				_draw_pool(Vector2(pool.x, pool.y), Vector2(pool.z, pool.w))
		WaterSystem.State.WORKING:
			_draw_waves(CANAL.grow_individual(-8.0, -6.0, -8.0, -4.0), 15.0, 0.8)
		WaterSystem.State.SURGE:
			for flooded: Rect2 in [
				Rect2(150.0, TUNNEL.position.y, 120.0, TUNNEL.size.y), FOOTBRIDGE, PASSAGE,
				# Not the middle tier and what is above it.
				Rect2(HALL.position, Vector2(HALL.size.x, 262.0)),
				Rect2(382.0, 300.0, 48.0, 52.0), Rect2(750.0, 300.0, 42.0, 52.0),
				Rect2(SLUICE.position, Vector2(SLUICE.size.x, 150.0)),
			]:
				_draw_waves(flooded.grow_individual(-7.0, -8.0, -7.0, -4.0), 13.0, 0.75)


func _draw_waves(area: Rect2, distance: float, strength: float) -> void:
	var y: float = area.position.y + 4.0
	while y < area.end.y:
		var points: PackedVector2Array = []
		var shift: float = _random.randf() * TAU
		var x: float = area.position.x
		while x <= area.end.x:
			points.append(Vector2(x, y + sin(x * 0.23 + shift) * 2.4 + _random.randf_range(-0.5, 0.5)))
			x += 6.0
		if points.size() > 1:
			draw_polyline(points, Color(BLUE, strength * 0.7), 2.0, true)
		y += distance


func _draw_pool(middle: Vector2, half: Vector2) -> void:
	var points: PackedVector2Array = []
	for index: int in 17:
		points.append(middle + Vector2.from_angle(TAU * index / 16.0) * half + _astray(0.8))
	draw_colored_polygon(points.slice(0, 16), Color(BLUE, 0.35))
	draw_polyline(points, BLUE, 2.5, true)


# Places


func _draw_places() -> void:
	for place: Rect2 in [TUNNEL, FOOTBRIDGE, HALL, BELL_ROOM, PASSAGE, SLUICE, WALKWAY]:
		_box(place, PENCIL, 3.5)
	# The canal between its banks, also where it leaves the hall on both sides.
	for y: float in [CANAL.position.y, CANAL.end.y]:
		_line([Vector2(382.0, y), Vector2(792.0, y)], PENCIL, 2.5)
		_line([Vector2(940.0, y), Vector2(1130.0, y)], PENCIL, 2.5)
	# The boards of the footbridge.
	for x: float in [288.0, 306.0, 346.0, 364.0]:
		_line([Vector2(x, 306.0), Vector2(x, 346.0)], PENCIL, 2.0)
	_draw_bricks(Rect2(776.0, 296.0, 20.0, 60.0))
	_draw_boat(Vector2(600.0, 350.0))
	# Stalls.
	for x: float in [476.0, 508.0, 540.0]:
		_box(Rect2(x, 366.0, 18.0, 14.0), PENCIL, 2.0)
	_draw_ladder(Vector2(652.0, 212.0), Vector2(652.0, 264.0))
	_draw_bell(Vector2(331.0, 574.0))
	# The three gates of the sluice.
	for y: float in [306.0, 322.0, 338.0]:
		_box(Rect2(1076.0, y, 9.0, 10.0), PENCIL, 2.5)


func _draw_bricks(area: Rect2) -> void:
	draw_rect(area, Color(BRICK, 0.45))
	_box(area, BRICK, 2.5)
	var y: float = area.position.y + 12.0
	var is_shifted: bool = false
	while y < area.end.y:
		_line([Vector2(area.position.x, y), Vector2(area.end.x, y)], BRICK, 2.0)
		var x: float = area.position.x + (13.0 if is_shifted else 7.0)
		_line([Vector2(x, y - 12.0), Vector2(x, y)], BRICK, 2.0)
		is_shifted = not is_shifted
		y += 12.0


## With the oars that he has drawn as well.
func _draw_boat(middle: Vector2) -> void:
	_line([
		middle + Vector2(-26.0, -8.0), middle + Vector2(-16.0, 7.0), middle + Vector2(16.0, 7.0),
		middle + Vector2(26.0, -8.0), middle + Vector2(-26.0, -8.0)], PENCIL, 2.5)
	_line([middle + Vector2(-6.0, -13.0), middle + Vector2(-20.0, 13.0)], PENCIL, 2.0)
	_line([middle + Vector2(6.0, -13.0), middle + Vector2(20.0, 13.0)], PENCIL, 2.0)


func _draw_ladder(top: Vector2, foot: Vector2) -> void:
	var half: Vector2 = Vector2(7.0, 0.0)
	_line([top - half, foot - half], PENCIL, 2.0)
	_line([top + half, foot + half], PENCIL, 2.0)
	for rung: int in range(1, 6):
		var middle: Vector2 = top.lerp(foot, rung / 6.0)
		_line([middle - half, middle + half], PENCIL, 2.0)


func _draw_bell(middle: Vector2) -> void:
	_line([
		middle + Vector2(-30.0, 24.0), middle + Vector2(-20.0, 12.0), middle + Vector2(-16.0, -14.0),
		middle + Vector2(-6.0, -26.0), middle + Vector2(6.0, -26.0), middle + Vector2(16.0, -14.0),
		middle + Vector2(20.0, 12.0), middle + Vector2(30.0, 24.0), middle + Vector2(-30.0, 24.0)], PENCIL, 3.0)
	_line([middle + Vector2(0.0, 24.0), middle + Vector2(-3.0, 34.0), middle + Vector2(4.0, 34.0)], PENCIL, 3.0)


# Ways


func _draw_way(way: StringName) -> void:
	var points: PackedVector2Array = PackedVector2Array(WAY_LINES[way])
	_dash(points)
	_draw_arrow(points[-1], points[-1] - points[-2])
	if not way in ONE_WAY:
		_draw_arrow(points[0], points[0] - points[1])


func _dash(points: PackedVector2Array) -> void:
	for index: int in points.size() - 1:
		var from: Vector2 = points[index]
		var to: Vector2 = points[index + 1]
		var length: float = from.distance_to(to)
		var count: int = maxi(roundi(length / 19.0), 1)
		for part: int in count:
			_line([from.lerp(to, part / float(count)), from.lerp(to, (part + 0.62) / count)], RED, 4.0)


func _draw_arrow(tip: Vector2, direction: Vector2) -> void:
	var back: Vector2 = -direction.normalized() * 13.0
	_line([tip + back.rotated(0.55), tip, tip + back.rotated(-0.55)], RED, 4.0)


func _draw_cross(middle: Vector2, half: float) -> void:
	_line([middle + Vector2(-half, -half), middle + Vector2(half, half)], PENCIL, 5.0)
	_line([middle + Vector2(half, -half), middle + Vector2(-half, half)], PENCIL, 5.0)


# The hand


func _write(text: String, place: Vector2, height: float, color: Color) -> void:
	for stroke: PackedVector2Array in MapLetters.write(text, height, _random):
		var points: PackedVector2Array = []
		for point: Vector2 in stroke:
			points.append(place + point)
		draw_polyline(points, color, maxf(height * 0.11, 2.4), true)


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
