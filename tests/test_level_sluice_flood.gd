extends LevelWalkTest
## The flood after the choice in the whole level and with the real player: wherever she is in the sluice
## hall and in the tunnels beside it, however high the water stands there, she comes to the stairs and up
## to their dry landing before her air is used up. While it rises: test_level_sluice_flood_rising.gd.
## The lamps that go under stay dark.
##
## The rooms and the ways are in sluice_ways.gd.

const GANGWAY_Z: float = -94.85
const DEEP_BED_Y: float = -2.6
const LANDING: Vector3 = SluiceWays.LANDING
## While the water stands. The lowest one is the surge just after the choice, the last one the end.
const HEIGHTS: Array[float] = [2.6, 3.2, 3.8, 4.4, 5.25]
## The rooms with a low ceiling or a low way out: below these heights of the water she has to dive on her
## way, for less than so many seconds. Nowhere else and never before she has to go under.
const DIVES_FROM_M: Dictionary[StringName, float] = {
	&"service": 2.68, &"store": 2.58, &"drain": 0.0, &"entry": 2.68, &"machine": 4.68, &"ostap": 4.68}
const DIVES_S: float = 9.0
const EYES_WET_S: float = 1.0

var ways: SluiceWays
var failures: int = 0
## The rooms through which she has walked all the way out at this height.
var walked: Array[StringName] = []


## The people of the station never come to these rooms, and without them the tests take less time.
func before_each() -> void:
	super()
	level.get_node("CrowdDirector").free()
	ways = SluiceWays.new(self)
	walked.clear()
	player.player_failed.connect(func(_cause: StringName) -> void: failures += 1)


func after_each() -> void:
	WaterSystem.set_physics_process(true)
	QuestState.start_level(Transform3D.IDENTITY)
	super()


# While the water stands


## From every corner of every room into the next room, and from the outer rooms all the way, which leads
## through the others. After the silence Ostap stands in the doorway to the gangway until the water has
## taken him, and there is no room beside him, so out of his room she goes by the porch. One way after
## another takes longer than the level goes on after the choice, so nobody ends it here.
func test_out_of_every_room_at_every_height(height_m: float = use_parameters(HEIGHTS)) -> void:
	assert_eq(SluiceWays.OUTER_FIRST.size(), SluiceWays.ROOMS.size(), "every room")
	await _choose_and_fill(height_m, QuestState.SILENCE)
	for room: StringName in SluiceWays.OUTER_FIRST:
		await _leave_room_at(height_m, room, true)
	# The mouth of the passage lies deepest of all: over it the water stands high.
	await _start_with_all_her_air_at(Vector3(0.1, BED_Y, -75.9))
	var out: Array[WalkStep] = [WalkStep.to(Vector3(0.1, 0.0, -79.0)).at_any_height()]
	var result: WalkResult = await walker.walk(out + ways.from(&"near channel", height_m))
	_check_arrival("%.2f m, from the mouth of the passage" % height_m, result, DIVES_S)
	assert_eq(failures, 0, "%.2f m: nobody drowned" % height_m)


## After the truth he is gone, and she can go by the way that he took.
func test_out_of_the_room_of_ostap_over_the_far_bank_at_every_height(height_m: float = use_parameters(HEIGHTS)) -> void:
	await _choose_and_fill(height_m, QuestState.TRUTH)
	await _leave_room_at(height_m, &"ostap", false)
	assert_eq(failures, 0, "%.2f m: nobody drowned" % height_m)


# She is on the platform when it begins


## She stays at the wheel until she has to swim, and leaves while the water goes on rising.
func test_who_waits_at_the_old_wheel_can_still_leave() -> void:
	QuestState.begin_stage(5)
	await walker.walk([WalkStep.wait(20.0)])
	player.place_at(Vector3(5.0, PLATFORM_Y, -85.4))
	QuestState.choose(QuestState.SILENCE)
	var result: WalkResult = await walker.walk([WalkStep.wait(BALANCE.sluice_flood_deck_s - 1.0)])
	assert_eq(player.get_motion(), Player.Motion.WALK, "until then she has dry feet")
	assert_lt(WaterSystem.get_height_at(player.global_position), PLATFORM_Y)
	result = await walker.walk([WalkStep.wait(30.0)])
	assert_eq(player.get_motion(), Player.Motion.SWIM)
	result = await walker.walk(_from_platform_to_landing())
	assert_true(result.is_ok(), result.describe())
	assert_lt(result.under_water_s, 1.0)


## Everything goes on by itself here: the gangway falls under her, and the water rises.
func test_who_falls_with_the_gangway_comes_to_the_landing_before_the_end() -> void:
	QuestState.begin_stage(5)
	await walker.walk([WalkStep.wait(30.0)])
	player.place_at(Vector3(-2.0, PLATFORM_Y, GANGWAY_Z))
	QuestState.choose(QuestState.SILENCE)
	await walker.walk([WalkStep.wait(5.0)])
	var result: WalkResult = await walker.walk([
		WalkStep.climb_up(rungs(Vector3(3.0, DEEP_BED_Y, GANGWAY_Z))), WalkStep.to(Vector3(5.6, PLATFORM_Y, GANGWAY_Z)),
		WalkStep.to(Vector3(6.0, PLATFORM_Y, -88.0))] as Array[WalkStep] + _from_platform_to_landing())
	assert_true(result.is_ok(), result.describe())
	assert_lt(result.under_water_s, 1.0)


## Whoever comes back finds the water on the stairs, and the landing stays dry for good.
func test_the_full_hall_ends_on_the_stairs() -> void:
	QuestState.begin_stage(5)
	QuestState.choose(QuestState.TRUTH)
	QuestState.report_failure(&"drowned")
	await wait_physics_frames(5)
	assert_almost_eq(player.global_position, LANDING, Vector3.ONE * 0.1, "a failure leads back to here")
	assert_eq(player.get_motion(), Player.Motion.WALK)
	var result: WalkResult = await walker.walk([WalkStep.to(Vector3(4.1, 0.0, -78.6)).at_any_height()])
	assert_true(result.is_ok(), result.describe())
	assert_eq(player.get_motion(), Player.Motion.SWIM)
	result = await walker.walk(_from_platform_to_landing() + platform_to_hall().slice(2))
	assert_true(result.is_ok(), result.describe())
	assert_eq(result.zones[-1], 3)


func test_the_lamps_under_water_are_out_and_the_landing_is_lit() -> void:
	QuestState.begin_stage(5)
	QuestState.choose(QuestState.TRUTH)
	QuestState.report_failure(&"drowned")
	await walker.walk([WalkStep.wait(2.0)])
	var lit: PackedStringArray = []
	for light: OmniLight3D in level.get_node("SluiceHall/Lights").find_children("Lamp*", "OmniLight3D", true, false):
		if light.light_energy > 0.0 and light.is_visible_in_tree():
			lit.append(light.name)
			assert_gt(light.global_position.y, WaterSystem.get_height_at(light.global_position), light.name)
	assert_has(lit, "LampLanding")


# The ways


func _from_platform_to_landing() -> Array[WalkStep]:
	return ways.from(&"platform", BALANCE.sluice_flood_full_m)


## From the corners of a room, and from the ledge above it and the floor below that.
func _leave_room_at(height_m: float, room: StringName, by_the_porch: bool) -> void:
	if room == &"bank by the dam" and height_m > SluiceWays.HELD_FROM_M and height_m < SluiceWays.HELD_TO_M:
		# She floats there until the water rises: see test_level_sluice_flood_rising.gd.
		return
	# In the corners of the room of Ostap furniture stands, so there places between them are taken too.
	var starts: Array[Vector3] = ways.places_in(room, height_m, 1.0 if room == &"ostap" else INF)
	assert_gt(starts.size(), 0, "%.2f m: a place in %s" % [height_m, room])
	if SluiceWays.LEDGES.has(room):
		starts.append_array([SluiceWays.LEDGES[room], SluiceWays.BELOW_LEDGES[room]])
	if room in SluiceWays.WAYS_BY_WINDOW and height_m > SluiceWays.WINDOW_HELD_FROM_M and height_m < SluiceWays.WINDOW_HELD_TO_M:
		await _come_to_window(room, height_m, starts)
		return
	for start: Vector3 in starts:
		var way: Array[WalkStep] = ways.from(room, height_m, by_the_porch)
		var first_steps: int = ways.count_first_steps(room, height_m, by_the_porch)
		if SluiceWays.is_on_ledge(room, start):
			way = ways.from_ledge(room, height_m)
			first_steps += 1
		var dives: bool = height_m >= DIVES_FROM_M.get(room, INF) or start == SluiceWays.BELOW_LEDGES.get(room, Vector3.INF)
		var title: String = "%.2f m, from %s %.2v" % [height_m, room, start]
		await _start_with_all_her_air_at(start)
		if room not in walked:
			_check_arrival(title, await walker.walk(way), DIVES_S if dives else EYES_WET_S)
			walked.append_array(ways.rooms_on_way(room, height_m, by_the_porch))
			continue
		var result: WalkResult = await walker.walk(way.slice(0, first_steps))
		assert_true(result.is_ok(), "%s: %s" % [title, result.describe()])
		assert_lt(result.under_water_s, DIVES_S if dives else EYES_WET_S, title + ": under water")


## To the window between the machine chamber and the valves, before which she floats with her eyes above
## the water. How she gets in when it goes on rising is in test_level_sluice_flood_rising.gd.
func _come_to_window(room: StringName, height_m: float, starts: Array[Vector3]) -> void:
	for start: Vector3 in starts:
		var title: String = "%.2f m, from %s %.2v to the window" % [height_m, room, start]
		await _start_with_all_her_air_at(start)
		var result: WalkResult = await walker.walk(ways.to_window(room, height_m, SluiceWays.is_on_ledge(room, start)))
		assert_true(result.is_ok(), "%s: %s" % [title, result.describe()])
		assert_lt(result.under_water_s, DIVES_S, title + ": under water")
		assert_eq(player.get_motion(), Player.Motion.SWIM, title + ": she floats")
		assert_false(player.is_under_water(), title + ": with her eyes above the water")


## Of most starts she only walks the first steps, so she can still be under water when the next one begins.
func _start_with_all_her_air_at(place: Vector3) -> void:
	player.place_at(LANDING)
	var condition: PlayerCondition = player.get_node("Condition")
	await walker.walk([WalkStep.wait_until(func() -> bool: return condition.get_air_s() >= BALANCE.air_s)])
	player.place_at(place)


func _check_arrival(title: String, result: WalkResult, dive_s: float) -> void:
	gut.p("%s: %s" % [title, result.describe()])
	assert_true(result.is_ok(), "%s: %s" % [title, result.describe()])
	assert_eq(player.get_motion(), Player.Motion.WALK, title + ": she stands")
	assert_gt(result.position.y, WaterSystem.get_height_at(LANDING), title + ": in the dry")
	assert_lt(result.under_water_s, dive_s, title + ": under water")


## The gangway falls, and then the water of the flood rises to so many metres at once and stays there.
func _choose_and_fill(height_m: float, choice: StringName) -> void:
	level.get_node("Story").free()
	QuestState.begin_stage(5)
	WaterSystem.set_state_immediately(SURGE)
	WaterSystem.set_physics_process(false)
	QuestState.choose(choice)
	var tears_after_s: float = BALANCE.dam_tears_after_silence_s if choice == QuestState.SILENCE else BALANCE.dam_tears_after_truth_s
	await walker.walk([WalkStep.wait(tears_after_s + 5.0)])
	while WaterSystem.get_sluice_height() < height_m - 0.001:
		WaterSystem.advance(1.0 / 60.0)
