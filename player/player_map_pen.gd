class_name MapPen
extends Control
## How Yurchyk draws his maps: lines that are never quite straight, walls with the earth behind them, boards,
## waves, signs and letters. What he draws with it is in MapTunnelsDrawing and in MapSheet.

const DROUGHT: WaterSystem.State = WaterSystem.State.DROUGHT
const WORKING: WaterSystem.State = WaterSystem.State.WORKING
const SURGE: WaterSystem.State = WaterSystem.State.SURGE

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

## How far the lines go astray now: less where all is drawn small.
var _shaky: float = ASTRAY
var _random: RandomNumberGenerator = RandomNumberGenerator.new()
## The boxes of all names and signs. Waves, boards, homes and red lines keep out of them.
var _taken: Array[Rect2] = []


# Lines


func _box(area: Rect2, color: Color, width: float) -> void:
	_line([
		area.position, Vector2(area.end.x, area.position.y), area.end,
		Vector2(area.position.x, area.end.y), area.position], color, width)


## A line as a hand draws it, never quite straight.
func _line(points: PackedVector2Array, color: Color, width: float) -> void:
	var drawn: PackedVector2Array = [points[0] + _astray(_shaky)]
	for index: int in points.size() - 1:
		var pieces: int = maxi(ceili(points[index].distance_to(points[index + 1]) / PIECE), 1)
		for piece: int in pieces:
			drawn.append(points[index].lerp(points[index + 1], (piece + 1.0) / pieces) + _astray(_shaky))
	draw_polyline(drawn, color, width, true)


func _astray(most: float) -> Vector2:
	return Vector2(_random.randf_range(-most, most), _random.randf_range(-most, most))


func _is_taken(point: Vector2) -> bool:
	for box: Rect2 in _taken:
		if box.has_point(point):
			return true
	return false


# Places


## A wall with the earth behind it. "side" is 1 if the earth is on the right of whoever walks along the points.
func _draw_wall(points: PackedVector2Array, side: float) -> void:
	_line(points, PENCIL, 3.5)
	_line(points, Color(PENCIL, AGAIN), 2.0)
	_draw_earth(points, side)


## Only the earth of such a wall.
func _draw_earth(points: PackedVector2Array, side: float) -> void:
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


# Water


## Waves over a space, so far from its edges and so far from each other.
func _draw_waves(space: Rect2, margin: float = 7.0, apart: float = 14.0) -> void:
	var area: Rect2 = space.grow_individual(-margin, -margin, -margin, -3.0)
	var y: float = area.position.y + WAVE + 1.6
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
		y += apart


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


# Signs and letters


func _draw_sign(sign_name: StringName, middle: Vector2, size: float, color: Color, width: float = 2.3) -> void:
	for stroke: PackedVector2Array in MapSigns.write(sign_name, size):
		var points: PackedVector2Array = []
		for point: Vector2 in stroke:
			points.append(middle + point + _astray(0.6))
		draw_polyline(points, color, width, true)


func _draw_cross(middle: Vector2, half: float) -> void:
	_line([middle + Vector2(-half, -half), middle + Vector2(half, half)], PENCIL, 4.6)
	_line([middle + Vector2(half, -half), middle + Vector2(-half, half)], PENCIL, 4.6)


func _write(text: String, place: Vector2, height: float, color: Color) -> void:
	for stroke: PackedVector2Array in MapLetters.write(text, height, _random):
		var points: PackedVector2Array = []
		for point: Vector2 in stroke:
			points.append(place + point)
		draw_polyline(points, color, maxf(height * 0.11, 2.3), true)


## A name around a place: the text, the box that it fills and the height of its letters.
func _name_at(text: String, middle: Vector2, height: float) -> Array:
	var size: Vector2 = Vector2(MapLetters.measure(text, height), height)
	return [text, Rect2(middle - size * 0.5, size), height]
