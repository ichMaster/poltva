extends LevelWalkTest
## A rule of the project: a water change never traps the player without an exit. These are the
## places that rising water closes on one side. The player stays there as long as she can: until
## the water stands still or covers her eyes. Only then she leaves, and has to reach a floor
## above the water before her air is used up. Zone 5 is left out: it floods up to its ceiling,
## and whoever is there has the time of the transition (test_level_escape.gd).

const STUB_RUNGS_X: float = 1.2
const STUB_RUNGS_Z: float = 28.4


## Story would call the drought back at the latest `drought_latest_s` after she has come into the
## hall. Some of these tests take longer than that in one go. With Story: see
## test_level_no_traps_story.gd.
func before_each() -> void:
	super()
	level.get_node("Story").free()


## Between the gate and the arch before the hall. The crown of the arch is only 0.25 m above
## the surge, and the gate is under water.
func test_between_the_gate_and_the_arch_of_the_footbridge() -> void:
	for from: WaterSystem.State in [DROUGHT, WORKING]:
		var beside_y: float = BED_Y if from == DROUGHT else -BALANCE.swim_from_m
		await _leave("on the deck", from, SURGE, Vector3(0.0, QUAY_Y, 27.8), _deck_to_middle_tier())
		await _leave("at the gate", from, SURGE, Vector3(0.0, QUAY_Y, 28.5), _deck_to_middle_tier())
		for side: float in [-1.0, 1.0]:
			await _leave("beside the deck", from, SURGE, Vector3(side * 2.2, beside_y, 27.8), _deck_to_middle_tier())
	# There is no room to stand under the deck. She comes up beside it and waits there.
	var beside: Vector3 = Vector3(2.2, BED_Y, 27.6)
	var until_calm: WalkStep = WalkStep.wait_until(func() -> bool: return not WaterSystem.is_moving())
	await _leave("under the deck", DROUGHT, SURGE, beside,
			_with(WalkStep.to(beside).at_any_height(), _with(until_calm, _deck_to_middle_tier())),
			[WalkStep.crouch_to(Vector3(0.0, BED_Y, 27.3))])


func test_on_the_hall_side_of_the_arch() -> void:
	for from: WaterSystem.State in [DROUGHT, WORKING]:
		var beside_y: float = BED_Y if from == DROUGHT else -BALANCE.swim_from_m
		await _leave("on the deck", from, SURGE, Vector3(0.0, QUAY_Y, 25.0), _deck_to_middle_tier())
		for side: float in [-1.0, 1.0]:
			await _leave("beside the deck", from, SURGE, Vector3(side * 2.0, beside_y, 24.5), _deck_to_middle_tier())
	for side: float in [-1.0, 1.0]:
		await _leave("beside the deck", DROUGHT, WORKING, Vector3(side * 2.0, BED_Y, 24.5), [
			WalkStep.to(Vector3(side * 2.0, 0.0, 26.0)).at_any_height(),
			WalkStep.to(Vector3(side * 2.2, 0.0, STUB_RUNGS_Z)).at_any_height(),
			WalkStep.climb_up(rungs(Vector3(side * STUB_RUNGS_X, BED_Y, STUB_RUNGS_Z))),
			WalkStep.to(END_BRIDGE)])


func test_on_the_tunnel_side_of_the_gate() -> void:
	var up_the_tunnel: Array[WalkStep] = [
		WalkStep.to(Vector3(0.0, 0.0, 35.5)).at_any_height(), WalkStep.run_to(Vector3(0.0, 2.7, 85.0))]
	await _leave("on the deck", DROUGHT, SURGE, Vector3(0.0, QUAY_Y, 30.5), up_the_tunnel)
	await _leave("on the bed", DROUGHT, SURGE, Vector3(-2.2, BED_Y, 30.0), up_the_tunnel)
	await _leave("where the guard stands", WORKING, SURGE, Vector3(2.1, QUAY_Y, 30.2), up_the_tunnel)


## The stub of the tunnel before the brickwork. The water wheel stands in its mouth.
func test_before_the_brickwork() -> void:
	for from: WaterSystem.State in [DROUGHT, WORKING]:
		var y: float = BED_Y if from == DROUGHT else -BALANCE.swim_from_m
		await _leave("before the gap", from, SURGE, Vector3(0.0, y, -25.8), _brickwork_to_middle_tier())
		await _leave("behind the fish cages", from, SURGE, Vector3(-0.95, y, -26.1), _brickwork_to_middle_tier())
	await _leave("before the gap", DROUGHT, WORKING, Vector3(0.0, BED_Y, -25.8), [
		WalkStep.to(Vector3(-1.9, 0.0, -23.2)).at_any_height(),
		WalkStep.to(Vector3(-1.9, 0.0, -18.3)).at_any_height(),
		WalkStep.to(Vector3(0.0, 0.0, -16.5)).at_any_height(),
		WalkStep.to(Vector3(0.65, 0.0, -3.0)).at_any_height(),
		WalkStep.to(Vector3(2.4, 0.0, 0.0)).at_any_height(),
		WalkStep.to(Vector3(2.58, 0.125, 3.75)), WalkStep.to(STAIR_TOP)])


## The same place, left only when the surge already stands. The crown of the arch is above the
## water, so by Design.md, section "Water states", there has to be a way out on the surface.
func test_out_of_the_stub_before_the_brickwork_in_a_standing_surge() -> void:
	var is_out: bool = false
	var tries: PackedStringArray = []
	for side: float in [-1.0, 1.0]:
		# Under the crown and then aside, or along the side of the stub.
		for way: Array[Vector3] in [
			[Vector3(0.0, 0.0, -22.15), Vector3(side * 2.2, 0.0, -22.15)],
			[Vector3(side * 1.9, 0.0, -23.2)]] as Array[Array]:
			var route: Array[WalkStep] = []
			for place: Vector3 in way:
				route.append(WalkStep.to(place).at_any_height())
			route.append(WalkStep.to(Vector3(side * 2.0, 0.0, -17.5)).at_any_height())
			var result: WalkResult = await walk(SURGE, Vector3(0.0, AFLOAT_Y, -25.0), route)
			is_out = is_out or (result.is_ok() and result.under_water_s < 0.1)
			tries.append(result.describe())
	assert_true(is_out, "no way out into the hall with her eyes above the water:\n" + "\n".join(tries))


## Where something hangs low over the canal bed.
func test_under_the_end_bridge_and_the_jetties() -> void:
	for to: WaterSystem.State in [WORKING, SURGE]:
		await _leave("under the jetty", DROUGHT, to, Vector3(2.2, BED_Y, 5.6), _canal_to_dry_floor(to))
		await _leave("under the other jetty", DROUGHT, to, Vector3(-2.2, BED_Y, -2.0), _canal_to_dry_floor(to))
		await _leave("under the end bridge", DROUGHT, to, Vector3(0.0, BED_Y, 21.4),
				_with(WalkStep.to(Vector3(0.65, 0.0, 19.0)).at_any_height(), _canal_to_dry_floor(to)))


## The lowest tier hangs over the quays and rises while the water does.
func test_on_the_quays_under_the_lowest_tier() -> void:
	for start: Vector3 in [Vector3(4.0, QUAY_Y, 12.0), Vector3(-4.5, QUAY_Y, 14.0), Vector3(5.5, QUAY_Y, -12.0)]:
		var side: float = signf(start.x)
		var end: float = signf(start.z)
		await _leave("on the quay", WORKING, SURGE, start, [
			WalkStep.to(Vector3(4.2 * side, 0.0, start.z)).at_any_height(),
			WalkStep.to(Vector3(4.2 * side, 0.0, 21.6 * end)).at_any_height(),
			# Over the wheel, and until she swims again: falling past rungs she would hold them.
			WalkStep.to(Vector3(-2.2 if side > 0.0 else -4.2, 0.0, 21.6 * end)).at_any_height(),
			WalkStep.wait(1.0),
			WalkStep.climb_up(rungs(LONG_LADDER if end > 0.0 else FAR_LONG_LADDER))])


func test_in_the_sluice_hall() -> void:
	var to_platform: Array[WalkStep] = [
		WalkStep.to(Vector3(0.0, 0.0, -88.0)).at_any_height(),
		WalkStep.climb_up(rungs(Vector3(3.0, BED_Y, -88.0)))]
	await _leave("in the hideout", WORKING, SURGE, Vector3(-8.6, QUAY_Y, -88.0), to_platform)
	await _leave("before the gates", DROUGHT, SURGE, Vector3(0.0, BED_Y, -91.8), to_platform)
	await _leave("in the pool", DROUGHT, SURGE, Vector3(0.45, -2.6, -84.8), to_platform)


## The shaft beside the upper walkway has no way out, so nobody may get into it.
func test_nobody_gets_into_the_shaft_of_the_upper_walkway() -> void:
	for z: float in [-63.5, -52.0, -44.5, -30.0, -25.2]:
		var from: Vector3 = Vector3(2.7, MIDDLE_TIER_Y, z)
		var shaft: Vector3 = Vector3(5.2, MIDDLE_TIER_Y, z)
		for step: WalkStep in [WalkStep.run_to(shaft), WalkStep.crouch_to(shaft)]:
			var result: WalkResult = await walk(WORKING, from, [step.at_any_height()])
			assert_false(result.is_ok(), result.describe())
			assert_lt(result.position.x, 3.7, "she stays on the ledge")
			assert_almost_eq(result.lowest.y, MIDDLE_TIER_Y, 0.05)


# The ways out


## From the deck of the footbridge under the arch and along the end bridge to the long ladder.
func _deck_to_middle_tier() -> Array[WalkStep]:
	return [
		WalkStep.to(Vector3(0.0, 0.0, 23.4)).at_any_height(),
		WalkStep.to(Vector3(0.0, 0.0, 21.4)).at_any_height(),
		WalkStep.to(Vector3(-4.2, 0.0, 21.6)).at_any_height(),
		WalkStep.climb_up(rungs(LONG_LADDER))]


## Past the wheel, on the side where there is more room, to the other long ladder.
func _brickwork_to_middle_tier() -> Array[WalkStep]:
	return [
		WalkStep.to(Vector3(-1.9, 0.0, -23.2)).at_any_height(),
		WalkStep.to(Vector3(-1.9, 0.0, -18.3)).at_any_height(),
		WalkStep.to(Vector3(-4.2, 0.0, -19.0)).at_any_height(),
		WalkStep.to(Vector3(-4.2, 0.0, -21.6)).at_any_height(),
		WalkStep.climb_up(rungs(FAR_LONG_LADDER))]


## Along the middle of the canal to the stair, and in a surge over the quay to the long ladder.
func _canal_to_dry_floor(state: WaterSystem.State) -> Array[WalkStep]:
	if state == WORKING:
		return [
			WalkStep.to(Vector3(0.65, 0.0, 1.0)).at_any_height(),
			WalkStep.to(Vector3(2.4, 0.0, 0.2)).at_any_height(),
			WalkStep.to(Vector3(2.58, 0.125, 3.75)), WalkStep.to(STAIR_TOP)]
	return [
		WalkStep.to(Vector3(0.65, 0.0, 18.9)).at_any_height(),
		WalkStep.to(Vector3(-4.2, 0.0, 18.9)).at_any_height(),
		WalkStep.to(Vector3(-4.2, 0.0, 21.6)).at_any_height(),
		WalkStep.climb_up(rungs(LONG_LADDER))]


func _with(first: WalkStep, rest: Array[WalkStep]) -> Array[WalkStep]:
	var result: Array[WalkStep] = [first]
	result.append_array(rest)
	return result


## "Into" leads from the start to the place, before the water moves.
func _leave(place: String, from: WaterSystem.State, to: WaterSystem.State, start: Vector3, route: Array[WalkStep],
		into: Array[WalkStep] = []) -> void:
	var title: String = "%s %.1v, %s to %s" % [place, start, WaterSystem.State.keys()[from], WaterSystem.State.keys()[to]]
	WaterSystem.set_state_immediately(from)
	player.place_at(start)
	if not into.is_empty():
		var entry: WalkResult = await walker.walk(into)
		assert_true(entry.is_ok(), "%s: %s" % [title, entry.describe()])
	WaterSystem.request_state(to)
	var stay: WalkStep = WalkStep.wait_until(func() -> bool:
		return player.is_under_water() or not WaterSystem.is_moving()).named("stay as long as she can")
	var result: WalkResult = await walker.walk(_with(stay, route))
	gut.p("%s: left after %.1f s; %s" % [title, result.step_seconds[0], result.describe()])
	assert_true(result.is_ok(), "%s: %s" % [title, result.describe()])
	assert_true(player.is_on_ground(), title + ": stands on a floor")
	assert_gt(player.global_position.y, WaterSystem.level_of(to), title + ": above the water")
	assert_lt(result.under_water_s, BALANCE.air_s, title + ": her air lasts")
