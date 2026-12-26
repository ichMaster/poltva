class_name CrowdRail
extends RefCounted
## Where somebody stands who looks down at the water: the places along the rails of the tiers and
## along the edges of the quays. They are found once and shared by everybody. No place is in the way
## of a stair, a ladder or a bridge, and a gallery stays wide enough to pass behind them.
##
## CrowdDirector asks here for one person after the other, so that they come to stand in twos and
## threes.

## How far from the middle of the canal they stand on a tier and on a quay.
const TIER_X_M: float = 1.92
const QUAY_X_M: float = 3.35
const END_M: float = 20.3
## Two who stand side by side are so far apart, and nobody comes nearer to somebody than the second.
const BESIDE_M: float = 0.7
const LEAST_M: float = 0.66
## Whoever is no farther along the rail than this belongs to the same group.
const TOGETHER_M: float = 1.05
const MOST_TOGETHER: int = 3
## A place beside somebody is worth a way that is longer by this.
const COMPANY_M: float = 3.0


## The places of one floor on one side of the canal, in their order along it.
class Line:
	var y: float
	var side: float
	var places: PackedVector3Array = []


static var _lines: Array[Line] = []


## All of them. The first call looks at the ground.
static func lines() -> Array[Line]:
	if _lines.is_empty():
		var hall: Dictionary = HallLayout.section("hall")
		var decks: Array = HallLayout.section("tiers")["deck_y"]
		for side: float in [-1.0, 1.0]:
			_lines.append(_find_line(hall["quay_y"], QUAY_X_M, side))
			for deck_y: float in decks:
				_lines.append(_find_line(deck_y, TIER_X_M, side))
	return _lines


## The place for somebody whose feet are here, no farther away than within_m, or INF. "taken" holds
## the places of the others.
static func find_place(feet: Vector3, within_m: float, taken: PackedVector3Array) -> Vector3:
	var best: Vector3 = Vector3.INF
	var least: float = INF
	for line: Line in lines():
		if absf(line.y - feet.y) > 0.5 or not (line.side * feet.x > 0.0 or CrowdRoom.is_on_bridge(feet)):
			continue
		var near: PackedVector3Array = []
		for place: Vector3 in taken:
			if absf(place.y - line.y) < 0.5 and place.x * line.side > 0.0 \
					and absf(place.z - feet.z) < within_m + MOST_TOGETHER * TOGETHER_M:
				near.append(place)
		for place: Vector3 in line.places:
			var way_m: float = Vector2(place.x - feet.x, place.z - feet.z).length()
			if way_m > within_m or _is_taken(place, near):
				continue
			var together: int = _count_together(place, near)
			if together > MOST_TOGETHER:
				continue
			var cost: float = way_m - (COMPANY_M if together > 1 else 0.0)
			if cost < least:
				least = cost
				best = place
	return best


static func _find_line(y: float, x: float, side: float) -> Line:
	var ways: CrowdWays = CrowdWays.shared()
	var line: Line = Line.new()
	line.y = y
	line.side = side
	var run: PackedVector3Array = []
	for number: int in floori(2.0 * END_M / BESIDE_M) + 2:
		var place: Vector3 = Vector3(side * x, y, -END_M + number * BESIDE_M)
		if place.z <= END_M and ways.cell(ways.floor_of(place), Vector2(place.x, place.z)) == CrowdWays.FREE:
			run.append(place)
		elif not run.is_empty():
			# They lie side by side, so if one of them can be reached, so can the others. To ask that
			# takes much longer than all the rest.
			if CrowdWays.is_free_place(run[run.size() / 2], WaterSystem.State.WORKING):
				line.places.append_array(run)
			run.clear()
	return line


static func _is_taken(place: Vector3, near: PackedVector3Array) -> bool:
	for other: Vector3 in near:
		if Vector2(place.x - other.x, place.z - other.z).length() < LEAST_M:
			return true
	return false


## How many would stand together there, with whoever comes to this place.
static func _count_together(place: Vector3, near: PackedVector3Array) -> int:
	var count: int = 1
	for direction: float in [-1.0, 1.0]:
		var at_z: float = place.z
		var goes_on: bool = true
		while goes_on:
			var next_z: float = INF
			for other: Vector3 in near:
				var way_z: float = (other.z - at_z) * direction
				if way_z > 0.01 and way_z <= TOGETHER_M and way_z < absf(next_z - at_z):
					next_z = other.z
			goes_on = is_finite(next_z)
			if goes_on:
				count += 1
				at_z = next_z
	return count
