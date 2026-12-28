extends LevelWalkTest
## The loss of the lowest tier in the real level, once the player has told the truth: when it
## breaks away, what goes with it, what hangs empty afterwards, that it never comes back, and
## that the player gets out of the water in every state. Rescue and Ending are taken out of the
## level, because they would begin the final shots in the middle of a test.

const SIDES: Array[float] = [-1.0, 1.0]
const SOUND: StringName = &"tier_break"
## The feet of the stairs to the middle tier. They stay, because they hang from it.
const STAIRS: Array[Vector3] = [Vector3(4.875, 2.4, 19.4), Vector3(-4.875, 2.4, -19.4), Vector3(-4.875, 2.4, 1.22)]
const QUAY_LADDERS: Array[Vector3] = [Vector3(7.42, 0.3, 19.6), Vector3(7.42, 0.3, -19.6), Vector3(-7.42, 0.3, -0.8)]
## Everything has come to rest so long after the break has begun.
const AT_REST_S: float = 21.0
## In the sound tier_break the floor hits the water at these moments: one end, then the other.
const HITS_S: Array[float] = [2.05, 2.32]
## A place in zone 6 from which nobody sees the hall.
const AT_THE_GATES: Vector3 = Vector3(5.2, PLATFORM_Y, -84.0)

var _tier: LowestTier
var _break: TierBreak
var _hall: Node3D
var _streams: Dictionary[StringName, AudioStream] = {}


func before_each() -> void:
	_streams = Sounds._streams.duplicate()
	# A sound of another package. It may be missing, and here only its name counts.
	Sounds._streams[SOUND] = AudioStreamGenerator.new()
	_enter_level()


func after_each() -> void:
	WaterSystem.set_physics_process(true)
	Sounds._streams = _streams
	QuestState.start_level(Transform3D.IDENTITY)
	super()


func _enter_level() -> void:
	super.before_each()
	for name: String in ["Rescue", "Story", "Ending"]:
		level.get_node(name).free()
	_tier = level.find_children("*", "LowestTier", true, false)[0] as LowestTier
	_break = _tier.get_node("Break") as TierBreak
	_hall = _tier.get_parent() as Node3D
	# She is in the sluice hall, from where nobody sees the main hall, so it would not be drawn.
	(level.get_node("MainHall") as Zone).hidden_from.clear()


# --- When it breaks away ------------------------------------------------------------------


func test_it_breaks_away_after_the_surge_has_reached_its_height() -> void:
	player.place_at(AT_THE_GATES)
	var solid: Array[bool] = []
	_tier.lost.connect(func() -> void: solid.append(_is_there_a_deck(LOWEST_TIER_Y + BALANCE.lowest_tier_lift_m)))
	QuestState.begin_stage(5)
	assert_true(QuestState.choose(QuestState.TRUTH))
	await _wait_until(func() -> bool: return WaterSystem.get_height() >= BALANCE.water_level_surge_m)
	assert_true(WaterSystem.is_moving(), "the flood goes on over it")
	assert_false(_break.is_physics_processing(), "it does not break before the water is as high as in any surge")
	assert_true(_is_there_a_deck(LOWEST_TIER_Y + BALANCE.lowest_tier_lift_m), "it has risen as in any surge")
	var waited: float = await _wait_until(_break.is_physics_processing)
	assert_almost_eq(waited, BALANCE.tier_breaks_after_s, 0.1, "seconds after the water has come so high")
	assert_same(_sound().stream, Sounds.of(SOUND))
	assert_true(_sound().playing, "it is heard, though she is far away")
	assert_eq(_sound().bus, &"World")
	assert_false(_tier.is_lost(), "the chains are only giving way")
	assert_eq(solid, [] as Array[bool])
	waited = await _wait_until(_tier.is_lost)
	assert_between(waited, 1.7, 2.05, "seconds until the pieces fall, after the last chain in the sound")
	await _let_pass(8.0)
	assert_eq(solid, [false] as Array[bool], "told once, when nobody can stand on it any more")
	_assert_gone("in the surge")


func test_it_stays_after_a_silence() -> void:
	WaterSystem.set_state_immediately(SURGE)
	QuestState.begin_stage(5)
	await _let_pass(5.0)
	assert_false(_break.is_physics_processing(), "nothing happens without a choice")
	QuestState.choose(QuestState.SILENCE)
	await _let_pass(10.0)
	assert_false(_tier.is_lost())
	assert_true(_is_there_a_deck(LOWEST_TIER_Y + BALANCE.lowest_tier_lift_m), "in the surge")
	QuestState.report_failure(&"drowned")
	assert_false(_tier.is_lost(), "after a failure")
	WaterSystem.request_state(WORKING)
	await _wait_until(func() -> bool: return not WaterSystem.is_moving())
	await _let_pass(0.1)
	assert_true(_is_there_a_deck(LOWEST_TIER_Y), "it has come down as after any surge")
	for lid: StairLid in _lids():
		assert_false(lid.is_shut(), "its stairs are open again")
	for foot: Vector3 in QUAY_LADDERS:
		assert_true(rungs(foot).is_open(), "and so are its ladders")
	for part: Node3D in _parts():
		assert_true(part.is_visible_in_tree())


# --- What goes with it and what stays -----------------------------------------------------


## The pieces must not rise into the middle tier when they tilt, and they may vanish only when
## the murky water hides them.
func test_the_pieces_tilt_sink_and_are_gone_under_water() -> void:
	var meshes: Array[MeshInstance3D] = []
	for part: Node3D in _parts():
		for mesh: MeshInstance3D in part.find_children("*", "MeshInstance3D", true, false):
			meshes.append(mesh)
	assert_gt(meshes.size(), 40)
	await _begin_the_break()
	# The sound was made for the water of a surge that stands.
	WaterSystem.set_physics_process(false)
	WaterSystem._height = BALANCE.water_level_surge_m
	var clock: WalkClock = WalkClock.new()
	clock.speed_up()
	var top_before: float = _top_of(meshes)
	var highest: float = -INF
	var most_tilted: float = 0.0
	var top: float = top_before
	# The beams at the end by the footbridge and at the other one.
	var ends: Array[MeshInstance3D] = [_hall.find_child("Frame1_R3", true, false), _hall.find_child("Frame1_R0", true, false)]
	var hits_s: Array[float] = [NAN, NAN]
	var ticks: int = 0
	while _parts()[0].visible:
		await get_tree().physics_frame
		ticks += 1
		for index: int in ends.size():
			if is_nan(hits_s[index]) and _underside_of(ends[index]) <= WaterSystem.get_height():
				hits_s[index] = ticks * WalkClock.STEP_S
		if _parts()[0].visible:
			top = _top_of(meshes)
			highest = maxf(highest, top)
			for mesh: MeshInstance3D in meshes:
				most_tilted = maxf(most_tilted, rad_to_deg(mesh.global_basis.y.angle_to(Vector3.UP)))
	clock.restore()
	gut.p("hits the water at %.2f and %.2f s, gone at %.2f s; highest %.2f m, tilted %.1f degrees, top when it vanishes %.2f m" % [
		hits_s[0], hits_s[1], ticks * WalkClock.STEP_S, highest, most_tilted, top])
	for index: int in ends.size():
		assert_almost_eq(hits_s[index], HITS_S[index], 0.06, "seconds until it hits the water, as in the sound")
	assert_lt(highest, top_before + 0.02, "nothing rises toward the middle tier")
	assert_between(most_tilted, 5.0, 15.0, "it is seen to tilt")
	assert_lt(top, WaterSystem.get_height() - 0.8, "the highest corner when it vanishes")
	for mesh: MeshInstance3D in meshes:
		assert_false(mesh.is_visible_in_tree(), mesh.name)


## The ladders are tied to its edge. No lamp hangs on it or below it, so none goes out.
func test_the_ladders_from_the_quay_go_with_it_and_no_lamps() -> void:
	# Those of the hall. LightGrid holds the lamps of the other zones as well.
	var half_length: float = HallLayout.section("hall")["length"] / 2.0
	var lamps: Array[Node] = level.get_node("LightGrid").find_children("*", "StationLamp", true, false)
	lamps = lamps.filter(func(lamp: StationLamp) -> bool: return absf(lamp.global_position.z) < half_length)
	assert_gt(lamps.size(), 20)
	for lamp: StationLamp in lamps:
		var at: Vector3 = lamp.global_position
		assert_false(absf(at.x) < 6.6 and at.y < 4.8, "the lamp at %.1v" % at)
	var middles: Array[Vector3] = []
	for foot: Vector3 in QUAY_LADDERS:
		middles.append(Vector3(signf(foot.x) * 7.01, 1.35, foot.z))
	for middle: Vector3 in middles:
		assert_eq(_meshes_at(middle, "Ladders_*"), 1, "the ladder at %.1v is seen" % middle)
		assert_true(_is_solid_beside(middle), "and solid")
	_lose_at_once()
	for state: WaterSystem.State in [SURGE, WORKING, DROUGHT]:
		WaterSystem.set_state_immediately(state)
		await _let_pass(0.1)
		for index: int in middles.size():
			assert_eq(_meshes_at(middles[index], "Ladders_*"), 0, "the ladder at %.1v" % middles[index])
			assert_false(_is_solid_beside(middles[index]), "its body")
			assert_false(rungs(QUAY_LADDERS[index]).is_open(), "nobody climbs into the air")
	for foot: Vector3 in [LONG_LADDER, FAR_LONG_LADDER]:
		assert_eq(_meshes_at(foot + Vector3.UP * 3.0, "Ladders_*"), 1, "the long ladders stay")


## The empty chains are what the choice leaves to see.
func test_the_chains_and_the_ropes_stay_and_swing_only_for_a_while() -> void:
	var ropes: Array[Node] = _hall.find_children("WinchRope_*", "MeshInstance3D", true, false)
	var chain_ends: int = _empty_chains()
	assert_gt(chain_ends, 6, "meshes with chains down to the lowest tier")
	await _begin_the_break()
	var hang_at: Array[Vector3] = _lower_ends(ropes)
	await _wait_until(_tier.is_lost)
	var furthest: float = 0.0
	var swing: float = 0.0
	for step: int in 40:
		await _let_pass(0.1)
		swing = maxf(swing, _swing_of_the_chains())
		for index: int in ropes.size():
			furthest = maxf(furthest, _lower_ends(ropes)[index].distance_to(hang_at[index]))
	assert_between(furthest, 0.04, 0.4, "metres by which a rope swings")
	assert_between(swing, 0.02, 0.1, "radians by which a chain swings")
	await _let_pass(AT_REST_S)
	assert_false(_break.is_physics_processing(), "no work after that")
	assert_false(_tier.is_physics_processing())
	assert_eq(_swing_of_the_chains(), 0.0)
	assert_eq(_empty_chains(), chain_ends)
	for index: int in ropes.size():
		var rope: MeshInstance3D = ropes[index]
		assert_true(rope.is_visible_in_tree())
		assert_almost_eq(_lower_ends(ropes)[index], hang_at[index], Vector3.ONE * 0.001, "it hangs straight again")


# --- At once ------------------------------------------------------------------------------


## The file itself is tested with QuestState. Here a saved game goes on in a level that has just
## been loaded.
func test_a_loaded_game_begins_without_it() -> void:
	level.free()
	player.free()
	walker.free()
	WaterSystem.set_state_immediately(WORKING)
	var save: SaveGame = SaveGame.new()
	save.stage = 5
	save.water = SURGE
	save.choice = QuestState.TRUTH
	QuestState._to_load = save
	_enter_level()
	assert_eq(WaterSystem.get_state(), SURGE)
	_assert_gone_at_once()
	await _let_pass(0.1)
	_assert_gone("in a loaded game")


func test_a_failure_after_the_choice_leaves_it_lost() -> void:
	QuestState.begin_stage(5)
	QuestState.choose(QuestState.TRUTH)
	await _let_pass(10.0)
	assert_false(_tier.is_lost(), "the water still rises")
	QuestState.report_failure(&"drowned")
	_assert_gone_at_once()
	await _let_pass(0.1)
	_assert_gone("after a failure")


func test_a_failure_while_it_falls_ends_the_fall() -> void:
	await _begin_the_break()
	await _wait_until(_tier.is_lost)
	await _let_pass(0.5)
	assert_true(_parts()[0].visible, "the pieces are still seen")
	QuestState.report_failure(&"drowned")
	_assert_gone_at_once()


## She is on the walkway and hears it, and when the water stands the hall is as it will be, without a movement.
func test_when_the_flood_has_rushed_it_is_gone_and_still_heard() -> void:
	QuestState.begin_stage(5)
	QuestState.choose(QuestState.TRUTH)
	await _let_pass(6.0)
	WaterSystem.let_flood_rush()
	await _wait_until(_break.is_physics_processing)
	assert_true(_sound().playing)
	await _wait_until(func() -> bool: return not WaterSystem.is_moving())
	assert_false(_break.is_physics_processing())
	assert_true(_sound().playing, "nothing cuts the sound off")
	_assert_gone("behind the door")
	QuestState.report_failure(&"drowned")
	_assert_gone_at_once()


## The final shots put the water somewhere at once.
func test_the_final_shots_show_the_hall_without_it() -> void:
	QuestState.begin_stage(5)
	QuestState.choose(QuestState.TRUTH)
	await _let_pass(15.0)
	assert_false(_tier.is_lost())
	WaterSystem.set_state_immediately(SURGE)
	_assert_gone_at_once()
	await _let_pass(0.1)
	_assert_gone("under the water")
	WaterSystem.let_fall_from(2.0)
	await _let_pass(0.1)
	_assert_gone("while the water falls")


# --- For good -----------------------------------------------------------------------------


func test_it_never_comes_back() -> void:
	await _begin_the_break()
	await _wait_until(_tier.is_lost)
	for state: WaterSystem.State in [WORKING, SURGE, DROUGHT]:
		WaterSystem.request_state(state)
		while WaterSystem.is_moving():
			await _let_pass(8.0)
			for lid: StairLid in _lids():
				assert_true(lid.is_shut(), "the lids stay shut")
		_assert_gone("state %d" % state)


# --- The player ---------------------------------------------------------------------------


## In the story she cannot be there: the lids shut long before she comes from the sluice.
func test_whoever_stands_on_it_falls_into_the_water_and_gets_out() -> void:
	var lifted_y: float = LOWEST_TIER_Y + BALANCE.lowest_tier_lift_m
	WaterSystem.set_state_immediately(SURGE)
	player.place_at(Vector3(-2.7, lifted_y, 4.0))
	QuestState.begin_stage(5)
	QuestState.choose(QuestState.TRUTH)
	var fall: WalkResult = await walker.walk([WalkStep.wait_until(_tier.is_lost), WalkStep.wait(3.0)])
	assert_eq(fall.motion, Player.Motion.SWIM, fall.describe())
	assert_almost_eq(fall.position.y, AFLOAT_Y, 0.15, "she swims")
	assert_lt(fall.under_water_s, 1.0, "and is not held down")
	# Every stair and long ladder leads her to the middle tier, the stairs through their lids.
	for foot: Vector3 in STAIRS:
		var stair: Rungs = rungs(foot)
		var start: Vector3 = stair.climber_at(0.0) - stair.get_forward() * 1.5
		await _get_out(SURGE, Vector3(start.x, AFLOAT_Y, start.z), [WalkStep.climb_up(stair)])
	for foot: Vector3 in [LONG_LADDER, FAR_LONG_LADDER]:
		await _get_out(SURGE, Vector3(-4.2, AFLOAT_Y, signf(foot.z) * 17.0), [
			WalkStep.to(Vector3(-4.2, 0.0, signf(foot.z) * 21.6)).at_any_height(), WalkStep.climb_up(rungs(foot))])


## The water falls with her in it, also with her on the foot of a stair, which then ends in the
## air. The lids keep the stairs shut from above, and the long ladders lead up in every state.
func test_nobody_is_trapped_when_the_water_falls_again() -> void:
	_lose_at_once()
	# Along the canal, where no stalls stand, and then round the solid ladder.
	var before_ladder: Vector3 = Vector3(3.4, QUAY_Y, 19.0)
	var beside_ladder: Vector3 = Vector3(4.6, QUAY_Y, 20.0)
	for foot: Vector3 in STAIRS:
		var stair: Rungs = rungs(foot)
		var end: float = signf(foot.z) if absf(foot.z) > 10.0 else 1.0
		var side: float = signf(foot.x)
		var start: Vector3 = stair.climber_at(0.0) - stair.get_forward() * 0.6
		for state: WaterSystem.State in [WORKING, DROUGHT]:
			WaterSystem.set_state_immediately(SURGE)
			player.place_at(Vector3(start.x, AFLOAT_Y, start.z))
			WaterSystem.request_state(state)
			var stay: WalkResult = await walker.walk([WalkStep.wait_until(func() -> bool: return not WaterSystem.is_moving())])
			assert_true(player.is_on_ground(), "she stands under the stair, %s" % stay.describe())
			var up: WalkResult = await walker.walk([WalkStep.climb_up(stair).within(3.0)])
			assert_false(up.is_ok(), "the stair ends out of her reach")
			await _walk_out(state, [
				WalkStep.to(Vector3(3.4 * side, QUAY_Y, player.global_position.z)).at_any_height(),
				WalkStep.to(before_ladder * Vector3(side, 1.0, end)).at_any_height(),
				WalkStep.to(beside_ladder * Vector3(side, 1.0, end)).at_any_height(),
				WalkStep.to(Vector3(4.6 * side, QUAY_Y, 21.6 * end)).at_any_height(),
				WalkStep.to(Vector3(-4.2, QUAY_Y, 21.6 * end)).at_any_height(),
				WalkStep.climb_up(rungs(LONG_LADDER if end > 0.0 else FAR_LONG_LADDER))])


func test_the_middle_tier_and_the_quay_stay_connected_without_it() -> void:
	_lose_at_once()
	WaterSystem.set_state_immediately(WORKING)
	for foot: Vector3 in STAIRS:
		var stair: Rungs = rungs(foot)
		player.place_at(stair.get_landing())
		var over: WalkResult = await walker.walk([WalkStep.to(stair.climber_at(stair.height)).at_any_height()])
		assert_almost_eq(over.lowest.y, MIDDLE_TIER_Y, 0.05, "the lid holds her: %s" % over.describe())
	player.place_at(Vector3(-2.7, MIDDLE_TIER_Y, 19.5))
	var result: WalkResult = await walker.walk([
		WalkStep.climb_down(rungs(LONG_LADDER)), WalkStep.to(END_BRIDGE),
		WalkStep.to(Vector3(-4.2, QUAY_Y, 21.6)), WalkStep.climb_up(rungs(LONG_LADDER))])
	assert_true(result.is_ok(), result.describe())


# --- Helpers ------------------------------------------------------------------------------


## The truth is told in a standing surge. Afterwards the first chain is about to give way.
func _begin_the_break() -> void:
	WaterSystem.set_state_immediately(SURGE)
	QuestState.begin_stage(5)
	QuestState.choose(QuestState.TRUTH)
	var waited: float = await _wait_until(_break.is_physics_processing)
	assert_almost_eq(waited, BALANCE.tier_breaks_after_s, 0.1, "seconds after the choice")


## The state long after the break, as in a loaded game.
func _lose_at_once() -> void:
	QuestState.begin_stage(5)
	QuestState.choose(QuestState.TRUTH)
	WaterSystem.set_state_immediately(SURGE)
	assert_true(_tier.is_lost())


func _let_pass(seconds: float) -> void:
	await walker.walk([WalkStep.wait(seconds)])


## The simulated seconds until the condition is met.
func _wait_until(condition: Callable) -> float:
	var result: WalkResult = await walker.walk([WalkStep.wait_until(condition)])
	assert_true(result.is_ok(), result.describe())
	return result.seconds


func _get_out(state: WaterSystem.State, from: Vector3, route: Array[WalkStep]) -> void:
	WaterSystem.set_state_immediately(state)
	player.place_at(from)
	await _walk_out(state, route)


func _walk_out(state: WaterSystem.State, route: Array[WalkStep]) -> void:
	var result: WalkResult = await walker.walk(route)
	assert_true(result.is_ok(), "state %d: %s" % [state, result.describe()])
	assert_almost_eq(result.position.y, MIDDLE_TIER_Y, 0.05, "on the middle tier")
	assert_lt(result.under_water_s, BALANCE.air_s)


## Right after the call that has put everything in its place, before any time has passed.
func _assert_gone_at_once() -> void:
	assert_true(_tier.is_lost(), "lost at once")
	assert_false(_sound().playing, "without a sound")
	assert_false(_break.is_physics_processing(), "without a movement")
	assert_false(_tier.is_physics_processing())
	assert_eq(_swing_of_the_chains(), 0.0)
	for part: Node3D in _parts():
		assert_false(part.visible, "its meshes")


func _assert_gone(when: String) -> void:
	assert_true(_tier.is_lost(), when)
	for part: Node3D in _parts():
		assert_false(part.is_visible_in_tree(), "%s: its meshes" % when)
	for lift: float in [0.0, BALANCE.lowest_tier_lift_m]:
		assert_false(_is_there_a_deck(LOWEST_TIER_Y + lift), "%s: its deck at %.1f" % [when, LOWEST_TIER_Y + lift])
	# Homes, rails, winches and bridges: what is still solid between the two tiers belongs to
	# the stairs, the long ladders and the boat, which a surge lifts between the galleries.
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(13.2, 2.8, 42.3)
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.transform.origin = Vector3(0.0, 3.8, 0.0)
	query.collision_mask = BodyProbe.GROUND_LAYERS
	var others: PackedStringArray = []
	for hit: Dictionary in _space().intersect_shape(query, 64):
		var solid: String = (hit["collider"] as Node).name
		if not (solid.begins_with("StairBody") or solid.begins_with("LongLadderBody") or solid == "Hull"):
			others.append(solid)
	assert_eq(others, PackedStringArray(), "%s: solid where it was" % when)
	assert_gt(_empty_chains(), 6, "%s: its chains hang empty" % when)
	for lid: StairLid in _lids():
		assert_true(lid.is_shut(), "%s: the lids over its stairs are shut" % when)


## Whether there is something to stand on at this height, on both sides and on a bridge.
func _is_there_a_deck(height: float) -> bool:
	var found: int = 0
	var places: Array[Vector2] = [Vector2(0.0, 11.0), Vector2(0.0, -11.0)]
	for side: float in SIDES:
		for z: float in [-18.0, -7.0, 5.0, 15.0]:
			places.append(Vector2(side * 2.7, z))
	for place: Vector2 in places:
		var from: Vector3 = Vector3(place.x, height + 0.3, place.y)
		var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 0.6, BodyProbe.GROUND_LAYERS)
		found += int(not _space().intersect_ray(ray).is_empty())
	assert_true(found == 0 or found == places.size(), "all of the deck or nothing at %.1f, found %d" % [height, found])
	return found > 0


func _is_solid_beside(place: Vector3) -> bool:
	var ball: SphereShape3D = SphereShape3D.new()
	ball.radius = 0.15
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.transform.origin = place
	query.collision_mask = BodyProbe.GROUND_LAYERS
	return not _space().intersect_shape(query, 1).is_empty()


func _space() -> PhysicsDirectSpaceState3D:
	return player.get_world_3d().direct_space_state


func _parts() -> Array[Node3D]:
	var result: Array[Node3D] = []
	result.assign(_hall.find_children(LowestTier.PARTS, "Node3D", true, false))
	return result


func _lids() -> Array[Node]:
	var result: Array[Node] = level.find_children("*", "StairLid", true, false)
	assert_eq(result.size(), 3)
	return result


func _sound() -> AudioStreamPlayer3D:
	return _break.get_node("Sound") as AudioStreamPlayer3D


func _top_of(meshes: Array[MeshInstance3D]) -> float:
	var top: float = -INF
	for mesh: MeshInstance3D in meshes:
		top = maxf(top, (mesh.global_transform * mesh.get_aabb()).end.y)
	return top


## The height of the middle of its lower side.
func _underside_of(mesh: MeshInstance3D) -> float:
	var box: AABB = mesh.get_aabb()
	return (mesh.global_transform * Vector3(box.get_center().x, box.position.y, box.get_center().z)).y


## How many meshes of these names are seen at a place.
func _meshes_at(place: Vector3, names: String) -> int:
	return _hall.find_children(names, "MeshInstance3D", true, false).filter(func(mesh: MeshInstance3D) -> bool:
		return mesh.is_visible_in_tree() and (mesh.global_transform * mesh.get_aabb()).has_point(place)).size()


## How many meshes show chains that reach down to where the lowest tier hung.
func _empty_chains() -> int:
	return _hall.find_children("Chains_*", "MeshInstance3D", true, false).filter(func(mesh: MeshInstance3D) -> bool:
		return mesh.is_visible_in_tree() and (mesh.global_transform * mesh.get_aabb()).position.y < LOWEST_TIER_Y + 0.2).size()


func _swing_of_the_chains() -> float:
	var chain: MeshInstance3D = _hall.find_children("Chains_*", "MeshInstance3D", true, false)[0]
	return (chain.get_active_material(0) as ShaderMaterial).get_shader_parameter(&"swing_angle")


func _lower_ends(ropes: Array[Node]) -> Array[Vector3]:
	var result: Array[Vector3] = []
	for rope: MeshInstance3D in ropes:
		result.append(rope.global_transform * Vector3(0.0, rope.get_aabb().position.y, 0.0))
	return result
