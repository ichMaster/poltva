extends GutTest
## The flood after the choice: the sluice hall fills further, over its platform and Ostap's room. After the silence
## the rest of the level keeps the height of the surge, and after the truth it fills to the same height. When it is where, that no height jumps, that a
## failure and a loaded game have the hall full at once, and that everybody who can be there asks
## WaterSystem for the height at a place.

const ZONE: PackedScene = preload("res://level/zones/zone_6_sluice.tscn")
const BALANCE: Balance = preload("res://data/balance.tres")
const DROUGHT: WaterSystem.State = WaterSystem.State.DROUGHT
const WORKING: WaterSystem.State = WaterSystem.State.WORKING
const SURGE: WaterSystem.State = WaterSystem.State.SURGE
const TICK_S: float = 1.0 / 60.0
const CHOICES: Array[StringName] = [QuestState.TRUTH, QuestState.SILENCE]
## How high the rest of the level stands in the end.
const LEVELS_M: Dictionary[StringName, float] = {
	QuestState.TRUTH: BALANCE.sluice_flood_full_m, QuestState.SILENCE: BALANCE.water_level_surge_m}
## Places in the sluice hall, global: over the channel, on the platform, in Ostap's room, on the ramp of the
## stairs and on their landing.
const INSIDE: Array[Vector3] = [
	Vector3(0.0, -1.4, -90.0), Vector3(5.0, 3.0, -84.0), Vector3(-8.2, 3.0, -94.3), Vector3(0.0, 3.5, -101.2),
	Vector3(4.1, 4.0, -75.0), Vector3(4.1, 5.6, -72.5),
	# In the drain, on the slope of the settling chamber, on the stair of the valves and on the one of the porch.
	Vector3(-20.6, 0.4, -80.4), Vector3(-24.0, -0.8, -83.1), Vector3(-19.0, 4.2, -86.3), Vector3(-13.3, 4.2, -95.1)]
## In the passage, on the upper walkway, in the hall of the station and in the brickwork.
const OUTSIDE: Array[Vector3] = [
	Vector3(0.0, -1.4, -75.8), Vector3(0.0, 1.0, -60.0), Vector3(2.7, 5.6, -67.0), Vector3(2.7, 5.6, -20.0),
	Vector3(0.0, 0.3, 10.0), Vector3(0.0, -1.4, -26.0)]
## In these folders is whoever can be in the sluice hall. What asks for the height of the whole level
## there does so because it means that one.
const FOLDERS: Array[String] = ["res://player", "res://actors", "res://actors/characters", "res://level", "res://level/asides"]
const MEANS_THE_LEVEL: Dictionary[String, int] = {
	# Whether the water of the level goes down and calls the feelers home, and whether the water at a
	# place stands higher than that.
	"feeler.gd": 2,
	# Where the guards flee to. They have fled before the choice.
	"mason_guard.gd": 5,
	# These draw or follow the water of the whole level, or stand in the hall of the station. The side water, a
	# second plane in the settling chamber, lies at its height too: the shader lifts both by the difference.
	"ambience.gd": 4, "captions.gd": 2, "debug_keys.gd": 1, "ferry.gd": 1, "hall.gd": 1, "hall_atmosphere.gd": 1,
	"hall_ground.gd": 1,
	"level_navigation.gd": 4, "light_grid.gd": 2, "lowest_tier.gd": 3, "lowest_tier_break.gd": 1, "outlet_sound.gd": 1,
	"side_water.gd": 2, "thin_brickwork.gd": 4, "water_surface.gd": 2, "wet_walls.gd": 1, "zone_air.gd": 1,
}

var _zone: Zone


func before_each() -> void:
	WaterSystem.set_physics_process(false)
	WaterSystem.set_state_immediately(DROUGHT)
	_zone = add_child_autofree(ZONE.instantiate())


func after_each() -> void:
	QuestState.start_level(Transform3D.IDENTITY)
	WaterSystem.set_state_immediately(WORKING)
	WaterSystem.set_physics_process(true)


# Where


func test_without_a_choice_there_is_one_height_everywhere() -> void:
	for state: WaterSystem.State in [DROUGHT, WORKING, SURGE]:
		WaterSystem.set_state_immediately(state)
		for place: Vector3 in INSIDE + OUTSIDE:
			assert_eq(WaterSystem.get_height_at(place), WaterSystem.get_height(), "%.1v" % place)
	QuestState.begin_stage(QuestState.LAST_STAGE)
	watch_signals(WaterSystem)
	_let_pass(BALANCE.water_transition_s + 30.0)
	assert_eq(WaterSystem.get_sluice_height(), BALANCE.water_level_surge_m, "it stays there without a choice")
	assert_false(WaterSystem.is_sluice_filling())
	assert_signal_emit_count(WaterSystem, "sluice_level_changed",
		get_signal_emit_count(WaterSystem, "water_level_changed"), "it moves as the rest does")


func test_after_the_choice_the_sluice_hall_fills_and_after_the_truth_everything() -> void:
	for choice: StringName in CHOICES:
		_crack_and_choose(choice, 20.0)
		_let_pass(BALANCE.sluice_flood_full_s + 1.0)
		assert_almost_eq(WaterSystem.get_height(), LEVELS_M[choice], 0.001, "the station after the %s" % choice)
		for place: Vector3 in INSIDE + _middles_of_rooms():
			assert_almost_eq(WaterSystem.get_height_at(place), BALANCE.sluice_flood_full_m, 0.001, "%s, %.1v" % [choice, place])
		for place: Vector3 in OUTSIDE:
			assert_almost_eq(WaterSystem.get_height_at(place), LEVELS_M[choice], 0.001, "%s, %.1v" % [choice, place])
		assert_false(WaterSystem.is_sluice_filling(), "it stands")


func test_the_last_height_is_over_everything_and_below_the_landing() -> void:
	var platform_y: float = 3.0
	assert_gt(BALANCE.sluice_flood_deck_m, platform_y - 0.001)
	assert_between(BALANCE.sluice_flood_full_m, 5.0, 5.4, "the landing of the stairs is at 5.6 m")
	for wheel: Node in _zone.find_children("*", "GateControl", true, false):
		assert_lt((wheel.get_node("Wheel") as Node3D).global_position.y, BALANCE.sluice_flood_full_m - 1.0)


# When


## Until the platform is under water she has the time for the stairs, however late she chose. Whoever
## chooses in the first seconds has more of it, because the passage still lets the water out.
func test_it_reaches_the_platform_and_the_end_in_time() -> void:
	for after_s: float in [1.0, 10.0, 20.0, 30.0, BALANCE.choice_time_s - 0.1] as Array[float]:
		_crack_and_choose(QuestState.SILENCE, after_s)
		var deck_s: float = INF
		var full_s: float = INF
		var last_m: float = WaterSystem.get_sluice_height()
		var fastest_m_s: float = 0.0
		var slowest_m_s: float = INF
		var apart_from_m: float = INF
		for tick: int in roundi(90.0 / TICK_S):
			WaterSystem.advance(TICK_S)
			var now_m: float = WaterSystem.get_sluice_height()
			fastest_m_s = maxf(fastest_m_s, (now_m - last_m) / TICK_S)
			slowest_m_s = minf(slowest_m_s, (now_m - last_m) / TICK_S)
			last_m = now_m
			if now_m > WaterSystem.get_height() + 0.001:
				apart_from_m = minf(apart_from_m, WaterSystem.get_height())
			if now_m >= BALANCE.sluice_flood_deck_m:
				deck_s = minf(deck_s, (tick + 1) * TICK_S)
			if now_m >= BALANCE.sluice_flood_full_m:
				full_s = minf(full_s, (tick + 1) * TICK_S)
		gut.p("chosen after %4.1f s: at the platform after %.1f s, full after %.1f s, at most %.3f m/s, apart from %.2f m on"
			% [after_s, deck_s, full_s, fastest_m_s, apart_from_m])
		var late_s: float = 2.0 if after_s >= 10.0 else 12.0
		assert_between(deck_s, BALANCE.sluice_flood_deck_s - 0.1, BALANCE.sluice_flood_deck_s + late_s, "chosen after %.0f s" % after_s)
		assert_almost_eq(full_s, BALANCE.sluice_flood_full_s, 0.1, "chosen after %.0f s" % after_s)
		assert_lt(fastest_m_s, BALANCE.sluice_flood_m_s + 0.001)
		assert_gte(slowest_m_s, 0.0, "it never falls")
		assert_gt(apart_from_m, _mouth_top_m() - 0.001, "as long as the mouth of the passage is open both are one")


func test_no_height_jumps_and_both_are_known_before_anybody_hears(choice: StringName = use_parameters(CHOICES)) -> void:
	QuestState.begin_stage(QuestState.LAST_STAGE)
	var wrong: Array[String] = []
	var seen: Array[float] = [WaterSystem.get_sluice_height()]
	var look: Callable = func(_height: float) -> void:
		var now_m: float = WaterSystem.get_sluice_height()
		if absf(now_m - seen[0]) > BALANCE.sluice_flood_m_s * TICK_S + 0.0001:
			wrong.append("from %.3f to %.3f" % [seen[0], now_m])
		if now_m < WaterSystem.get_height():
			wrong.append("below the rest of the level")
		seen[0] = now_m
	WaterSystem.water_level_changed.connect(look)
	WaterSystem.sluice_level_changed.connect(look)
	_let_pass(12.0)
	QuestState.choose(choice)
	_let_pass(70.0)
	WaterSystem.water_level_changed.disconnect(look)
	WaterSystem.sluice_level_changed.disconnect(look)
	assert_eq(wrong, [] as Array[String])


# Failures, loaded games and new ones


func test_after_a_failure_the_hall_is_full_at_once() -> void:
	for choice: StringName in CHOICES:
		_crack_and_choose(choice, 5.0)
		_let_pass(6.0)
		QuestState.report_failure(&"drowned")
		_assert_full(choice, "after a failure")
		_let_pass(5.0)
		_assert_full(choice, "later")


func test_a_loaded_game_after_the_choice_has_the_hall_full() -> void:
	for choice: StringName in CHOICES:
		var save: SaveGame = SaveGame.new()
		save.stage = QuestState.LAST_STAGE
		save.water = SURGE
		save.choice = choice
		QuestState._to_load = save
		QuestState.start_level(Transform3D.IDENTITY)
		assert_eq(QuestState.get_choice(), choice)
		_assert_full(choice, "loaded")


## The hall stays full, while the water of the station goes down in the dark.
func test_the_hall_is_still_full_in_the_final_shot() -> void:
	_crack_and_choose(QuestState.SILENCE, 5.0)
	_let_pass(3.0)
	QuestState.end_level()
	WaterSystem.set_state_immediately(WORKING)
	assert_eq(WaterSystem.get_height(), BALANCE.water_level_working_m)
	assert_eq(WaterSystem.get_height_at(INSIDE[1]), BALANCE.sluice_flood_full_m)
	WaterSystem.let_fall_from(2.0)
	assert_almost_eq(WaterSystem.get_height(), 2.0, 0.001)
	assert_eq(WaterSystem.get_height_at(INSIDE[1]), BALANCE.sluice_flood_full_m)


func test_a_failure_before_the_choice_and_a_new_game_have_no_flood() -> void:
	QuestState.begin_stage(QuestState.LAST_STAGE)
	_let_pass(BALANCE.water_transition_s - 0.5)
	QuestState.report_failure(&"too_late")
	assert_eq(WaterSystem.get_sluice_height(), BALANCE.water_level_drought_m, "the dam cracks again")
	QuestState.choose(QuestState.TRUTH)
	_let_pass(50.0)
	assert_gt(WaterSystem.get_sluice_height(), 4.0)
	QuestState.start_level(Transform3D.IDENTITY)
	_let_pass(1.0)
	assert_eq(WaterSystem.get_sluice_height(), WaterSystem.get_height(), "another game")
	WaterSystem.set_state_immediately(DROUGHT)
	assert_eq(WaterSystem.get_sluice_height(), BALANCE.water_level_drought_m)


func test_without_the_hall_there_is_only_one_height() -> void:
	_crack_and_choose(QuestState.TRUTH, 20.0)
	_let_pass(BALANCE.sluice_flood_full_s)
	_zone.free()
	assert_eq(WaterSystem.get_height_at(INSIDE[1]), WaterSystem.get_height())


# Who asks for it


## The shader lifts the plane by the difference of the two heights, so it has to follow both.
func test_the_water_is_drawn_at_the_height_of_the_hall_when_the_level_changes_later() -> void:
	var water: MeshInstance3D = add_child_autofree((load("res://level/water_surface.tscn") as PackedScene).instantiate())
	_crack_and_choose(QuestState.SILENCE, 0.0)
	WaterSystem.set_state_immediately(SURGE)
	for state: WaterSystem.State in [WORKING, SURGE] as Array[WaterSystem.State]:
		WaterSystem.set_state_immediately(state)
		var raised_m: float = (water.material_override as ShaderMaterial).get_shader_parameter(&"raised_m")
		assert_almost_eq(water.global_position.y + raised_m, WaterSystem.get_sluice_height(), 0.001)
		assert_gt(WaterSystem.get_sluice_height(), WaterSystem.get_height())


## The water of the settling chamber is a plane of its own beside the large one.
func test_the_water_of_the_settling_chamber_is_drawn_at_the_same_height() -> void:
	add_child_autofree((load("res://level/water_surface.tscn") as PackedScene).instantiate())
	var side: SideWater = _zone.find_children("*", "SideWater", true, false)[0]
	side._take_material()
	assert_not_null(side.material_override)
	_crack_and_choose(QuestState.SILENCE, 20.0)
	for wait_s: float in [0.0, 20.0, 20.0, 30.0] as Array[float]:
		_let_pass(wait_s)
		var raised_m: float = (side.material_override as ShaderMaterial).get_shader_parameter(&"raised_m")
		assert_almost_eq(side.global_position.y + raised_m, WaterSystem.get_sluice_height(), 0.001)
		# The box that the camera is asked about reaches as high as the shader lifts the plane.
		assert_gte(side.extra_cull_margin, raised_m - 0.001)
	assert_gt(WaterSystem.get_sluice_height(), WaterSystem.get_height() + 2.0)


func test_whoever_can_be_in_the_hall_asks_for_the_height_there() -> void:
	for folder: String in FOLDERS:
		for file: String in DirAccess.get_files_at(folder):
			if file.ends_with(".gd"):
				var code: String = FileAccess.get_file_as_string(folder.path_join(file))
				assert_eq(code.count("WaterSystem.get_height()"), MEANS_THE_LEVEL.get(file, 0) as int,
					"%s asks for the height of the whole level" % file)


# Tools of this test


## Every room of the hall and of the tunnels, those that stay dry as well. The long tunnel lies higher than any
## water, and the hall ends where it begins.
func _middles_of_rooms() -> Array[Vector3]:
	var middles: Array[Vector3] = []
	for room: StringName in SluiceWays.ROOMS:
		if room != &"way back":
			middles.append(SluiceWays.ROOMS[room].get_center())
	return middles


func _crack_and_choose(choice: StringName, after_s: float) -> void:
	QuestState.start_level(Transform3D.IDENTITY)
	WaterSystem.set_state_immediately(DROUGHT)
	QuestState.begin_stage(QuestState.LAST_STAGE)
	_let_pass(after_s)
	assert_true(QuestState.choose(choice))


func _assert_full(choice: StringName, time: String) -> void:
	var when: String = "%s, %s" % [choice, time]
	assert_eq(WaterSystem.get_state(), SURGE, when)
	assert_eq(WaterSystem.get_height(), LEVELS_M[choice], when)
	assert_eq(WaterSystem.get_height_at(INSIDE[1]), BALANCE.sluice_flood_full_m, when)
	assert_false(WaterSystem.is_sluice_filling(), when)


func _mouth_top_m() -> float:
	var rooms: SluiceRooms = _zone.find_children("*", "SluiceRooms", true, false)[0]
	return rooms.global_position.y + rooms.mouth_top_m


func _let_pass(seconds: float) -> void:
	for tick: int in roundi(seconds / TICK_S):
		WaterSystem.advance(TICK_S)
