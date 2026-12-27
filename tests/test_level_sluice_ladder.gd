extends LevelWalkTest
## The way from the mouth of the passage to the left bank of the sluice hall, walked by the real player: out of the
## channel on the right only, over the gangway and down its ladder. The ladder serves in every state of the water, and
## whoever runs past it is not led off the planks. Where the ladder stands and what is seen of it is in
## tests/test_zone_6.gd, and the enemies on this way are in tests/test_level_sneaking_platform.gd.

const GANGWAY_Z: float = -94.85
const MOUTH: Vector3 = Vector3(0.1, BED_Y, -75.5)
const IN_TUNNEL: Vector3 = Vector3(-10.4, QUAY_Y, -77.9)
## On the planks, on the side of the channel from which she comes to the ladder.
const ON_PLANKS: Vector3 = Vector3(-4.6, PLATFORM_Y, GANGWAY_Z)
## Beside the middle of the planks, as near to the rail with the opening as she can walk.
const ALONG_RAIL_Z: float = GANGWAY_Z + 0.12
## The part of the gangway that stays when the dam breaks is over the bank only.
const BEFORE_LEAF: Vector3 = Vector3(-7.0, PLATFORM_Y, GANGWAY_Z)
## She has to see the platform, the wheel, the handle and the dam on this way, but it is no journey.
const LONGEST_S: float = 40.0
## So long she presses against the wall of the bank.
const PUSHES_S: float = 1.5


func test_the_way_to_the_lower_rooms_leads_over_the_platform() -> void:
	var result: WalkResult = await walk(DROUGHT, MOUTH, sluice_to_bank() + bank_to_tunnel())
	gut.p("from the mouth of the passage to the service passage: %s" % result.describe())
	assert_true(result.is_ok(), result.describe())
	assert_almost_eq(result.position, IN_TUNNEL, Vector3(0.3, 0.1, 0.3))
	assert_does_not_have(result.motions, Player.Motion.SWIM)
	assert_almost_eq(result.highest.y, PLATFORM_Y, 0.1, "over the platform")
	assert_lt(result.seconds, LONGEST_S)


## Nothing on the left takes her up, wherever she presses against the wall.
func test_no_way_leads_up_on_the_left_in_a_drought() -> void:
	for z: float in [-76.8, -77.4, -77.9, -78.4, -79.0, -80.5, -82.5, -85.2, -88.0]:
		var result: WalkResult = await walk(DROUGHT, Vector3(-2.4, BED_Y, z), [
			WalkStep.to(Vector3(-4.0, QUAY_Y, z)).within(PUSHES_S)] as Array[WalkStep])
		assert_false(result.is_ok(), "z %.1f" % z)
		assert_lt(result.highest.y, BED_Y + 0.2, "z %.1f" % z)
		assert_gt(result.position.x, -3.0, "z %.1f" % z)


func test_the_ladder_serves_both_ways_in_every_state(state: WaterSystem.State = use_parameters([DROUGHT, WORKING, SURGE])) -> void:
	await _go_down_and_up(state)


## The gangway over the channel is gone then, and the hut with it. What is left hangs over the bank.
func test_the_ladder_serves_when_the_dam_is_broken(state: WaterSystem.State = use_parameters([DROUGHT, WORKING, SURGE])) -> void:
	var gangway: Gangway = level.find_child("Gangway", true, false) as Gangway
	gangway.break_away()
	assert_true(gangway.is_broken())
	await wait_until(func() -> bool: return not gangway.is_physics_processing(), 20.0)
	await _go_down_and_up(state)


## Whoever falls off the bank has only the way round, and it serves again.
func test_whoever_falls_off_the_bank_goes_round_again() -> void:
	var result: WalkResult = await walk(DROUGHT, Vector3(-4.4, QUAY_Y, -80.5), ([
		WalkStep.to(Vector3(-1.4, BED_Y, -80.5))] as Array[WalkStep]) + sluice_to_bank() + bank_to_tunnel())
	assert_true(result.is_ok(), result.describe())
	assert_almost_eq(result.lowest.y, BED_Y, 0.1, "she was on the bed")
	assert_almost_eq(result.position, IN_TUNNEL, Vector3(0.3, 0.1, 0.3))


## From the leaf of Ostap's door to the platform and back, on the middle line and along the rail with the opening.
func test_nobody_who_runs_over_the_gangway_is_led_down_the_ladder(z: float = use_parameters([GANGWAY_Z, ALONG_RAIL_Z])) -> void:
	var here: Vector3 = Vector3(BEFORE_LEAF.x, PLATFORM_Y, z)
	var there: Vector3 = Vector3(3.2, PLATFORM_Y, z)
	var result: WalkResult = await walk(DROUGHT, here, [
		WalkStep.run_to(there), WalkStep.run_to(here), WalkStep.run_to(there)] as Array[WalkStep])
	assert_true(result.is_ok(), result.describe())
	assert_does_not_have(result.motions, Player.Motion.CLIMB)
	assert_almost_eq(result.lowest.y, PLATFORM_Y, 0.1)


## Beside the opening the rail holds her, and so does the one on the other side. A failure in the last stage brings
## her back to x -4.0.
func test_the_rail_holds_her_beside_the_ladder() -> void:
	for place: Vector2 in [Vector2(-4.0, 1.0), Vector2(-5.4, 1.0), Vector2(-7.0, 1.0), Vector2(-6.2, -1.0), Vector2(0.0, 1.0)]:
		var result: WalkResult = await walk(DROUGHT, Vector3(place.x, PLATFORM_Y, GANGWAY_Z), [
			WalkStep.to(Vector3(place.x, PLATFORM_Y, GANGWAY_Z + place.y * 1.5)).within(PUSHES_S)] as Array[WalkStep])
		assert_false(result.is_ok(), "x %.1f" % place.x)
		assert_almost_eq(result.lowest.y, PLATFORM_Y, 0.1, "x %.1f" % place.x)


func _go_down_and_up(state: WaterSystem.State) -> void:
	var ladder: Rungs = rungs(GANGWAY_LADDER)
	var on_bank: Vector3 = Vector3(-6.2, AFLOAT_Y if state == SURGE else QUAY_Y, -92.4)
	var result: WalkResult = await walk(state, ON_PLANKS, [
		WalkStep.climb_down(ladder), WalkStep.to(on_bank), WalkStep.climb_up(ladder), WalkStep.to(ON_PLANKS)] as Array[WalkStep])
	assert_true(result.is_ok(), result.describe())
	assert_has(result.motions, Player.Motion.CLIMB)
	assert_almost_eq(result.position, ON_PLANKS, Vector3(0.3, 0.1, 0.3))
	if state == SURGE:
		assert_has(result.motions, Player.Motion.SWIM, "the bank is under water")
	else:
		assert_almost_eq(result.lowest.y, QUAY_Y, 0.1)
