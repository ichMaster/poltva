extends LevelWalkTest
## The rule of test_level_no_traps.gd in the sluice hall and in the tunnels beside it: a surge never traps
## her in one of these rooms. She stays until the water stands still or covers her eyes, leaves then, and
## has to reach the dry landing of the stairs before her air is used up.
##
## The rooms and the ways are in sluice_ways.gd. From every corner of every room she walks into the next
## room, and from the outer rooms all the way, which leads through the others.

const GANGWAY_Z: float = SluiceWays.GANGWAY_Z
const FLOODED: Array[StringName] = [&"store", &"drain", &"settling landing", &"machine", &"service", &"settling", &"entry",
	&"far bank", &"channel before the gates", &"bank by the dam", &"near bank", &"near channel"]
const DRY: Array[StringName] = [&"balcony", &"way back", &"walkway", &"lamps", &"porch", &"keepers", &"pipe", &"valves", &"tank", &"outlet",
	&"end of the porch", &"stair", &"far gallery", &"near gallery", &"platform behind the arch",
	&"platform behind the wall", &"platform"]

var ways: SluiceWays
## The rooms through which she has walked all the way out in this test.
var walked: Array[StringName] = []


## Nothing but the tests changes the water here. The people of the station never come to these rooms, and
## without them the tests take less time.
func before_each() -> void:
	super()
	level.get_node("Story").free()
	level.get_node("CrowdDirector").free()
	ways = SluiceWays.new(self)
	walked.clear()


## Behind the gates she gets only after the choice: see test_level_sluice_flood.gd.
func test_every_room_is_looked_at() -> void:
	var rooms: Array[StringName] = FLOODED + DRY + ([&"ostap", &"channel behind the gates"] as Array[StringName])
	for room: StringName in SluiceWays.ROOMS:
		assert_has(rooms, room)


func test_in_the_rooms_that_a_surge_floods(from: WaterSystem.State = use_parameters([DROUGHT, WORKING])) -> void:
	for room: StringName in FLOODED:
		WaterSystem.set_state_immediately(from)
		await wait_physics_frames(2)
		var places: Array[Vector3] = ways.places_in(room, WaterSystem.get_height(), INF)
		assert_gt(places.size(), 1, "places in %s" % room)
		for index: int in places.size():
			# On a dry floor she stands at the same places in both states. The drought is the longer rise.
			if from == DROUGHT or index == 0 or places[index].y < BALANCE.water_level_working_m:
				await _stay_and_leave(room, from, places[index])
	for room: StringName in SluiceWays.LEDGES:
		await _stay_and_leave(room, from, SluiceWays.LEDGES[room])
		await _stay_and_leave(room, from, SluiceWays.BELOW_LEDGES[room])


## The water lifts her, and the iron is over her head.
func test_below_the_iron_walkway(from: WaterSystem.State = use_parameters([DROUGHT, WORKING])) -> void:
	var start: Vector3 = SluiceWays.UNDER_WALKWAY
	start.y = start.y if from == DROUGHT else -BALANCE.swim_from_m
	await _stay_and_leave(&"settling", from, start)


## The lowest places in the bed.
func test_before_the_gates_and_in_the_pool() -> void:
	await _stay_and_leave(&"channel before the gates", DROUGHT, Vector3(0.0, BED_Y, -91.8))
	await _stay_and_leave(&"near channel", DROUGHT, Vector3(0.45, -2.6, -84.8))


## Before the mouths of the drains in the settling chamber, out of which the feelers come.
func test_before_the_drains_of_the_feelers(from: WaterSystem.State = use_parameters([DROUGHT, WORKING])) -> void:
	for drain: String in ["DrainWestNear", "DrainEast", "DrainWestFar"]:
		var mouth: Vector3 = (level.find_child(drain, true, false) as Marker3D).global_position
		# One step before it, toward the middle of the chamber.
		var before: Vector3 = Vector3(mouth.x + signf(-23.9 - mouth.x) * 0.5, -2.0, mouth.z)
		before.y = -2.0 if from == DROUGHT else -BALANCE.swim_from_m
		await _stay_and_leave(&"settling", from, before)


## The drain between the machine chamber and the settling chamber is so low that she crawls. She stays in it
## until the water covers her eyes, at both ends and in its middle, and leaves to either side.
func test_in_the_drain_that_she_crawls_through(from: WaterSystem.State = use_parameters([DROUGHT, WORKING])) -> void:
	for x: float in [-20.0, -20.6, -21.2]:
		var into: Array[WalkStep] = [WalkStep.crouch_to(Vector3(x, QUAY_Y, -80.4))]
		await _stay_and_leave(&"drain", from, Vector3(-18.95, QUAY_Y, -80.4), into)
		var onward: Array[WalkStep] = [WalkStep.to(Vector3(-22.4, 0.0, -80.4)).at_any_height()]
		onward.append_array(ways.from(&"settling landing", BALANCE.water_level_surge_m))
		await _rise_and_walk("in the drain, and on", from, Vector3(-18.95, QUAY_Y, -80.4), onward, true, into)


## The water of a surge does not come up to these rooms, so it makes no difference how it has risen.
func test_in_the_rooms_that_stay_dry_in_a_surge() -> void:
	WaterSystem.set_state_immediately(SURGE)
	for room: StringName in DRY:
		await _leave_dry_room(room)


## Over the water, past the bolt and along the whole railing.
func test_from_the_far_end_of_the_iron_walkway() -> void:
	WaterSystem.set_state_immediately(SURGE)
	player.place_at(Vector3(-26.0, PLATFORM_Y, -100.45))
	var result: WalkResult = await walker.walk([WalkStep.to(Vector3(-20.2, PLATFORM_Y, -99.9))])
	assert_true(result.is_ok(), result.describe())
	assert_eq(result.under_water_s, 0.0)


## With the door to the gangway shut, as it is until Ostap has told about the dam: she draws its bolt, or
## goes by the porch. And with the door open.
func test_in_the_room_of_ostap() -> void:
	var door: KeeperDoor = level.find_child("KeeperDoor", true, false) as KeeperDoor
	WaterSystem.set_state_immediately(SURGE)
	assert_false(door.is_open(), "the door is shut")
	await _leave_dry_room(&"ostap", true)
	assert_false(door.is_open(), "she went by the porch")
	player.place_at(Vector3(-9.0, PLATFORM_Y, -94.6))
	var result: WalkResult = await walker.walk([
		WalkStep.to(Vector3(-8.4, PLATFORM_Y, -94.3)), WalkStep.use(door.get_node("OpenFromInside") as Interactable),
		WalkStep.wait_until(door.is_open, BALANCE.door_open_s + 1.0).named("wait until the door is open")])
	assert_true(result.is_ok(), result.describe())
	assert_true(door.is_open())
	walked.clear()
	await _leave_dry_room(&"ostap")


# The ways out


func _leave_dry_room(room: StringName, by_the_porch: bool = false) -> void:
	var surge_m: float = BALANCE.water_level_surge_m
	var places: Array[Vector3] = ways.places_in(room, surge_m, INF)
	assert_gt(places.size(), 0, "a place in %s" % room)
	for place: Vector3 in places:
		assert_gt(place.y, surge_m, "%s is dry at %.1v" % [room, place])
		player.place_at(place)
		var is_whole: bool = room not in walked
		var way: Array[WalkStep] = ways.from(room, surge_m, by_the_porch)
		if not is_whole:
			way = way.slice(0, ways.count_first_steps(room, surge_m, by_the_porch))
		_check("%s %.1v" % [room, place], await walker.walk(way), is_whole, SluiceWays.end_of(room))
		if is_whole:
			walked.append_array(ways.rooms_on_way(room, surge_m, by_the_porch))


## "Into" leads from the start to the place, before the water moves.
func _stay_and_leave(room: StringName, from: WaterSystem.State, start: Vector3, into: Array[WalkStep] = []) -> void:
	var surge_m: float = BALANCE.water_level_surge_m
	var is_whole: bool = room not in walked
	var is_on_ledge: bool = SluiceWays.is_on_ledge(room, start)
	var way: Array[WalkStep] = ways.from_ledge(room, surge_m) if is_on_ledge else ways.from(room, surge_m)
	if not is_whole:
		way = way.slice(0, ways.count_first_steps(room, surge_m) + int(is_on_ledge))
	await _rise_and_walk(room, from, start, way, is_whole, into)
	if is_whole:
		walked.append_array(ways.rooms_on_way(room, surge_m))


func _rise_and_walk(place: String, from: WaterSystem.State, start: Vector3, way: Array[WalkStep], is_whole: bool,
		into: Array[WalkStep]) -> void:
	var title: String = "%s %.1v, from %s" % [place, start, WaterSystem.State.keys()[from]]
	WaterSystem.set_state_immediately(from)
	player.place_at(start)
	if not into.is_empty():
		var entry: WalkResult = await walker.walk(into)
		assert_true(entry.is_ok(), "%s: %s" % [title, entry.describe()])
	WaterSystem.request_state(SURGE)
	var stay: WalkStep = WalkStep.wait_until(func() -> bool:
		return player.is_under_water() or not WaterSystem.is_moving()).named("stay as long as she can")
	_check(title, await walker.walk(([stay] as Array[WalkStep]) + way), is_whole)


func _check(title: String, result: WalkResult, is_whole: bool, end: Vector3 = SluiceWays.LANDING) -> void:
	gut.p("%s: %s" % [title, result.describe()])
	assert_true(result.is_ok(), "%s: %s" % [title, result.describe()])
	assert_lt(result.under_water_s, BALANCE.air_s, title + ": her air lasts")
	if is_whole:
		assert_true(player.is_on_ground(), title + ": stands on a floor")
		assert_almost_eq(player.global_position, end, Vector3.ONE * 0.6, title + ": at the end of the way")
