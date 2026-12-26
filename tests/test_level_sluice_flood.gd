extends LevelWalkTest
## The flood after the choice in the whole level and with the real player: wherever she is in the sluice
## hall, and however high the water stands there, she comes to the stairs and up to their dry landing.
## The lamps that go under stay dark.

const GANGWAY_Z: float = -94.85
const DEEP_BED_Y: float = -2.6
const PLATFORM_RUNGS: Vector3 = Vector3(3.0, BED_Y, -88.0)
const LANDING: Vector3 = Vector3(4.1, MIDDLE_TIER_Y, -71.0)
## Up to this height of the water she climbs out of the channel by the rungs. When it stands higher she
## swims over the edge of the platform.
const RUNGS_TO_M: float = 3.9
const HEIGHTS: Array[float] = [2.6, 3.2, 3.8, 4.4, 5.25]
## The part of the gangway over the far bank stays, with its rails. When the water stands about its planks,
## whoever is on the far bank by the dam waits some seconds until it carries her over the first rail, and
## then goes along the planks to their torn end. At last she swims over it.
const HELD_FROM_M: float = 2.9
const HELD_TO_M: float = 3.6
const OVER_IT_FROM_M: float = 4.2
## Under the floor of the loft the water reaches the ceiling, and it stands high over the mouth of the
## passage. Nowhere else she has to go under.
const UNDER_WATER_S: Dictionary[String, float] = {"under the loft": 8.0, "the mouth of the passage": 8.0}


func after_each() -> void:
	WaterSystem.set_physics_process(true)
	QuestState.start_level(Transform3D.IDENTITY)
	super()


## One way after another takes longer than the level goes on after the choice, so nobody ends it here.
func test_she_comes_to_the_landing_from_every_place_at_every_height(height_m: float = use_parameters(HEIGHTS)) -> void:
	level.get_node("Story").free()
	_choose_in_a_surge()
	# The gangway falls.
	await walker.walk([WalkStep.wait(BALANCE.dam_tears_after_silence_s + 5.0)])
	_fill_to(height_m)
	for place: String in _ways(height_m):
		var way: Array = _ways(height_m)[place]
		player.place_at(way[0] as Vector3)
		var route: Array[WalkStep] = []
		route.assign(way[1] as Array)
		var result: WalkResult = await walker.walk(route + _from_platform_to_landing())
		var title: String = "%.2f m, from %s: " % [height_m, place]
		gut.p(title + result.describe())
		assert_true(result.is_ok(), title + result.describe())
		assert_eq(player.get_motion(), Player.Motion.WALK, title + "she stands")
		assert_gt(result.position.y, WaterSystem.get_height_at(LANDING), title + "in the dry")
		assert_lt(result.under_water_s, UNDER_WATER_S.get(place, 1.0) as float, title + "under water")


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


## Where she is, and how she comes from there onto the platform, or over it.
func _ways(height_m: float) -> Dictionary[String, Array]:
	var over_channel: Array[WalkStep] = [WalkStep.to(Vector3(-1.5, 0.0, -88.0)).at_any_height()]
	var behind_gates: Array[WalkStep] = []
	if height_m <= RUNGS_TO_M:
		over_channel.append(WalkStep.climb_up(rungs(PLATFORM_RUNGS)))
		behind_gates.append(WalkStep.climb_up(rungs(Vector3(3.0, DEEP_BED_Y, GANGWAY_Z))))
	over_channel.append(WalkStep.to(Vector3(6.0, 0.0, -88.0)).at_any_height())
	behind_gates.append(WalkStep.to(Vector3(5.6, 0.0, GANGWAY_Z)).at_any_height())
	behind_gates.append(WalkStep.to(Vector3(6.0, 0.0, -88.0)).at_any_height())
	var round_the_gates: Array[WalkStep] = [WalkStep.to(Vector3(-5.0, 0.0, -90.0)).at_any_height()]
	var over_torn_end: Array[WalkStep] = [
		WalkStep.to(Vector3(-6.8, 0.0, GANGWAY_Z)).at_any_height(), WalkStep.to(Vector3(-2.0, 0.0, GANGWAY_Z)).at_any_height()]
	var from_the_dam: Array[WalkStep] = round_the_gates + over_channel
	if height_m > HELD_FROM_M and height_m < OVER_IT_FROM_M:
		from_the_dam = [WalkStep.to(Vector3(-5.0, 0.0, GANGWAY_Z)).at_any_height()]
		from_the_dam.append_array(over_torn_end.slice(1) + behind_gates)
	var from_under_the_loft: Array[WalkStep] = [WalkStep.to(Vector3(-8.2, 0.0, -91.2)).at_any_height()]
	var from_mouth: Array[WalkStep] = [WalkStep.to(Vector3(0.1, 0.0, -79.0)).at_any_height()]
	var ways: Dictionary[String, Array] = {
		"the platform": [Vector3(4.6, PLATFORM_Y, -90.0), [WalkStep.to(Vector3(6.0, 0.0, -88.0)).at_any_height()]],
		"the far bank": [Vector3(-8.0, AFLOAT_Y, -80.0), over_channel],
		"the channel before the gates": [Vector3(0.0, AFLOAT_Y, -91.0), over_channel],
		"the channel behind the gates": [Vector3(0.0, AFLOAT_Y, -96.5), behind_gates],
		"the far bank by the dam": [Vector3(-5.0, AFLOAT_Y, -97.0), from_the_dam],
		"the loft": [Vector3(-8.2, PLATFORM_Y, -94.3), over_torn_end + behind_gates],
		"under the loft": [Vector3(-8.6, QUAY_Y, -93.0), from_under_the_loft + round_the_gates + over_channel],
		"the mouth of the passage": [Vector3(0.1, BED_Y, -75.9), from_mouth + over_channel],
	}
	if height_m > HELD_FROM_M and height_m < HELD_TO_M:
		ways.erase("the far bank by the dam")
	return ways


func _from_platform_to_landing() -> Array[WalkStep]:
	return [
		WalkStep.to(Vector3(5.6, 0.0, -82.0)).at_any_height(),
		WalkStep.to(Vector3(4.1, 0.0, -78.0)).at_any_height(), WalkStep.to(LANDING)]


func _choose_in_a_surge() -> void:
	QuestState.begin_stage(5)
	WaterSystem.set_state_immediately(SURGE)
	WaterSystem.set_physics_process(false)
	QuestState.choose(QuestState.SILENCE)


## The water of the flood rises to so many metres at once and stays there.
func _fill_to(height_m: float) -> void:
	while WaterSystem.get_sluice_height() < height_m - 0.001:
		WaterSystem.advance(1.0 / 60.0)
