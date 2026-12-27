class_name FloorsVisited
extends RefCounted
## On which floors of the settlement she has been: the quays and the three tiers of the main hall,
## and the bell room. Story lets the drought wait for them, so that she has time to look round.
##
## A floor counts when she has stood or walked on it for some seconds in all, on either side of the
## canal. Whoever only climbs or falls past it or swims has not been there. The saved game keeps the
## floors, and a failure takes none of them away.

const BALANCE: Balance = preload("res://data/balance.tres")
## The numbers of the zones.
const HALL: int = 3
const BELL_ROOM: int = 4

const BELL_ROOM_FLOOR: StringName = &"bell_room"
## From the lowest one up, as crowd.json calls them.
const HALL_FLOORS: Array[StringName] = [&"quay", &"tier_1", &"tier_2", &"tier_3"]
## Feet may be so far below the boards on which they stand.
const TOLERANCE_M: float = 0.05

var _visited: Array[StringName] = []
## How long she has been on each floor that does not count yet.
var _spent_s: Dictionary[StringName, float] = {}
## How long ago the last of all floors was visited. Zero as long as one is missing.
var _since_last_s: float = 0.0
## How high each floor of the hall lies.
var _heights: Dictionary[StringName, float] = {}


func _init() -> void:
	var levels: Array = [HallLayout.section("hall")["quay_y"]]
	levels.append_array(HallLayout.section("tiers")["deck_y"] as Array)
	for index: int in HALL_FLOORS.size():
		_heights[HALL_FLOORS[index]] = levels[index]


## Called in every step of the physics before the drought. "zone" is where she is now, or 0.
func watch(her: Target, zone: int, delta: float) -> void:
	if are_all_visited():
		_since_last_s += delta
		return
	var place: StringName = _find_floor(her, zone)
	if place.is_empty() or place in _visited:
		return
	_spent_s[place] = _spent_s.get(place, 0.0) + delta
	if _spent_s[place] >= BALANCE.floor_counts_after_s:
		_visited.append(place)


func are_all_visited() -> bool:
	return _visited.has(BELL_ROOM_FLOOR) and HALL_FLOORS.all(_visited.has)


func get_since_last_s() -> float:
	return _since_last_s


func write_to(save: SaveGame) -> void:
	save.floors_visited = _visited.duplicate()
	save.since_floors_s = _since_last_s


func read_from(save: SaveGame) -> void:
	_visited = save.floors_visited.duplicate()
	_since_last_s = save.since_floors_s
	_spent_s.clear()


## The floor on which she stands, or empty. In the hall it is the highest one that is not above her
## feet, so the lowest tier is itself also while it is lifted, and so is a floor on which she has
## stepped onto a crate.
func _find_floor(her: Target, zone: int) -> StringName:
	if not her.is_on_ground:
		return &""
	if zone == BELL_ROOM:
		return BELL_ROOM_FLOOR
	var found: StringName = &""
	if zone == HALL:
		for place: StringName in HALL_FLOORS:
			if her.global_position.y >= _heights[place] - TOLERANCE_M:
				found = place
	return found
