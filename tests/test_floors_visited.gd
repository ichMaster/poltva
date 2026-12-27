extends GutTest
## When a floor of the settlement counts as visited: see FloorsVisited. The feet are a Target that is
## put from place to place. The real player on the real stairs is in test_story_in_level.gd and in the
## playthroughs, and what follows from the floors is in test_story.gd.

const BALANCE: Balance = preload("res://data/balance.tres")
const HALL: int = 3
const BELL_ROOM: int = 4
const TICK_S: float = 1.0 / 60.0
const ALL: Array[StringName] = [&"quay", &"tier_1", &"tier_2", &"tier_3", &"bell_room"]

var _floors: FloorsVisited
var _her: Target
var _quay_y: float = HallLayout.section("hall")["quay_y"]
var _decks: Array = HallLayout.section("tiers")["deck_y"]


func before_each() -> void:
	_floors = FloorsVisited.new()
	_her = add_child_autofree(Target.new())
	_her.is_on_ground = true


func test_each_floor_counts_after_some_seconds_on_either_side() -> void:
	var heights: Dictionary[StringName, float] = {
		&"quay": _quay_y, &"tier_1": _decks[0], &"tier_2": _decks[1], &"tier_3": _decks[2]}
	for side: float in [-1.0, 1.0]:
		var expected: Array[StringName] = []
		_floors = FloorsVisited.new()
		for place: StringName in heights:
			_stay(Vector3(side * 3.2, heights[place], 4.0), HALL, BALANCE.floor_counts_after_s - 0.1)
			assert_eq(_get_visited(), expected, "%s, not yet" % place)
			_stay(Vector3(side * 3.2, heights[place], -9.0), HALL, 0.2)
			expected.append(place)
			assert_eq(_get_visited(), expected, "side %d" % side)
		_stay(Vector3(2.7, _decks[1], 25.5), BELL_ROOM, BALANCE.floor_counts_after_s - 0.1)
		assert_false(_floors.are_all_visited())
		_stay(Vector3(2.7, _decks[1], 25.5), BELL_ROOM, 0.2)
		assert_eq(_get_visited(), ALL)
		assert_true(_floors.are_all_visited())


func test_the_seconds_add_up() -> void:
	for time: int in 4:
		assert_eq(_get_visited(), [] as Array[StringName])
		_stay(Vector3(2.7, _decks[2], 4.0), HALL, BALANCE.floor_counts_after_s / 4.0 + 0.05)
		_stay(Vector3(0.0, 0.0, 60.0), 1, 20.0)
	assert_eq(_get_visited(), [&"tier_3"] as Array[StringName])


func test_whoever_climbs_falls_or_swims_is_on_no_floor() -> void:
	_her.is_on_ground = false
	for y: float in [_quay_y, _decks[0], _decks[1], _decks[2]]:
		_stay(Vector3(-3.4, y, 21.1), HALL, BALANCE.floor_counts_after_s * 5.0)
	_stay(Vector3(2.7, _decks[1], 25.5), BELL_ROOM, BALANCE.floor_counts_after_s * 5.0)
	assert_eq(_get_visited(), [] as Array[StringName])


## The bed, the canal stairs and the boat are below the quays. Other zones have floors at the heights
## of the hall.
func test_other_ground_is_no_floor_of_the_settlement() -> void:
	const LONG_S: float = 60.0
	var hall: Dictionary = HallLayout.section("hall")
	var stairs: Dictionary = HallLayout.section("canal_stairs")
	var highest_step_y: float = _quay_y - (_quay_y - float(hall["canal_bed_y"])) / (float(stairs["steps"]) + 1.0)
	_stay(Vector3(0.0, hall["canal_bed_y"], 0.0), HALL, LONG_S)
	_stay(Vector3(2.58, highest_step_y, 3.75), HALL, LONG_S)
	_stay(Vector3(-0.7, HallLayout.section("ferry")["floor_above_water"], -2.0), HALL, LONG_S)
	for zone: int in [0, 1, 2, 5, 6, 7]:
		for y: float in [_quay_y, _decks[0], _decks[1], _decks[2]]:
			_stay(Vector3(2.7, y, -40.0), zone, LONG_S)
	assert_eq(_get_visited(), [] as Array[StringName])


func test_the_lowest_tier_is_the_same_floor_while_it_is_lifted() -> void:
	_stay(Vector3(2.7, float(_decks[0]) + BALANCE.lowest_tier_lift_m, 4.0), HALL, BALANCE.floor_counts_after_s + 0.1)
	assert_eq(_get_visited(), [&"tier_1"] as Array[StringName])


func test_it_counts_the_time_since_the_last_floor() -> void:
	_visit_all_but(&"tier_1")
	_stay(Vector3(2.7, _decks[1], 4.0), HALL, 30.0)
	assert_eq(_floors.get_since_last_s(), 0.0, "one is missing")
	# Two steps more, because of rounding.
	_stay(Vector3(2.7, _decks[0], 4.0), HALL, BALANCE.floor_counts_after_s + 2.0 * TICK_S)
	assert_true(_floors.are_all_visited())
	assert_almost_eq(_floors.get_since_last_s(), 0.0, 0.04)
	_stay(Vector3(0.0, 0.3, 60.0), 1, 30.0)
	assert_almost_eq(_floors.get_since_last_s(), 30.0, 0.04, "wherever she is")


func test_the_saved_game_keeps_the_floors_and_the_time() -> void:
	_visit_all_but(&"tier_3")
	_go_on_from_the_file()
	assert_eq(_get_visited(), [&"quay", &"tier_1", &"tier_2", &"bell_room"] as Array[StringName])
	assert_false(_floors.are_all_visited())
	_stay(Vector3(2.7, _decks[2], 4.0), HALL, BALANCE.floor_counts_after_s + 20.0)
	_go_on_from_the_file()
	assert_true(_floors.are_all_visited())
	assert_almost_eq(_floors.get_since_last_s(), 20.0, 0.04)
	_stay(Vector3(2.7, _decks[2], 4.0), HALL, 10.0)
	assert_almost_eq(_floors.get_since_last_s(), 30.0, 0.08)


# What the tests share


func _stay(place: Vector3, zone: int, seconds: float) -> void:
	_her.global_position = place
	for tick: int in roundi(seconds / TICK_S):
		_floors.watch(_her, zone, TICK_S)


func _visit_all_but(missing: StringName) -> void:
	var heights: Array = [_quay_y] + _decks
	for index: int in heights.size():
		if ALL[index] != missing:
			_stay(Vector3(-2.7, heights[index], 4.0), HALL, BALANCE.floor_counts_after_s + 0.1)
	if missing != &"bell_room":
		_stay(Vector3(2.7, _decks[1], 25.5), BELL_ROOM, BALANCE.floor_counts_after_s + 0.1)


func _get_visited() -> Array[StringName]:
	var save: SaveGame = SaveGame.new()
	_floors.write_to(save)
	return save.floors_visited


func _go_on_from_the_file() -> void:
	var save: SaveGame = SaveGame.new()
	_floors.write_to(save)
	_floors = FloorsVisited.new()
	_floors.read_from(SaveGame.from_text(save.to_text()))
