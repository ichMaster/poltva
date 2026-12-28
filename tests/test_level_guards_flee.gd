extends LevelWalkTest
## The guards from the moment when the dam cracks, in the real level: a part of criterion 4.4 of
## phase 4. They run up the stairs of zone 7 from wherever they are, strike nobody and are in
## nobody's way, also after a failure and in a loaded game.

const TICK_S: float = WalkClock.STEP_S
## In the doorway to the stairs, which everybody has to pass.
const IN_DOORWAY: Vector3 = Vector3(4.1, PLATFORM_Y, -77.8)
const BESIDE_WHEEL: Vector3 = Vector3(4.6, PLATFORM_Y, -91.5)
## The old wheel stands on a post at x = 4.3, in the straight line from there to the stairs.
const OLD_WHEEL_Z: float = -86.4
## From here she sees the guard on the platform.
const ON_PLATFORM: Vector3 = Vector3(7.0, PLATFORM_Y, -78.8)
## Where she sees nobody, and nobody sees her.
const FAR_AWAY: Vector3 = Vector3(0.0, QUAY_Y, 21.4)
const END_OF_PASSAGE: Vector3 = Vector3(0.1, BED_Y, -31.0)
## A guard swims from this depth on. A swimmer is exactly swim_from_m deep, give or take the last
## digit, so what counts is 1 cm less.
const SWIMS_FROM_M: float = 1.2 - 0.01
## From the farthest end of the passage a guard needs less than this.
const FLIGHT_S: float = 55.0

var clock: WalkClock = WalkClock.new()
var hits_on_her: int = 0
## Every attack and every raised arm since the last crack.
var threats: PackedStringArray = []


func has_enemies() -> bool:
	return true


## How the level ends for her is not looked at here: Hnat would take her wherever she is in the hall.
func before_each() -> void:
	super()
	level.get_node("Rescue").free()
	clock.speed_up()
	hits_on_her = 0
	threats.clear()
	listen()


func after_each() -> void:
	clock.restore()
	QuestState.start_level(Transform3D.IDENTITY)
	super()


# From every part of the route


func test_each_guard_gets_out_from_every_part_of_his_way() -> void:
	# Below, and farther into the passage than his route leads him: he hunts there as well.
	var places: Dictionary[String, Array] = {
		"GuardPassage": [Vector3(0.0, BED_Y, -78.6), Vector3(0.3, BED_Y, -69.2), END_OF_PASSAGE,
			# In the machine chamber he goes round the engine.
			Vector3(-15.3, QUAY_Y, -78.0), Vector3(-15.5, QUAY_Y, -82.8), Vector3(-18.9, QUAY_Y, -82.8), Vector3(-18.8, QUAY_Y, -79.0)],
		"GuardChannel": [Vector3(-2.5, BED_Y, -85.0), Vector3(-1.0, BED_Y, -88.6), Vector3(-1.7, BED_Y, -91.6), Vector3(1.9, BED_Y, -91.6)],
		"GuardPlatform": [Vector3(5.4, PLATFORM_Y, -91.6), Vector3(5.0, PLATFORM_Y, -99.6), Vector3(8.4, PLATFORM_Y, -99.6),
			Vector3(8.2, PLATFORM_Y, -88.4), Vector3(8.2, PLATFORM_Y, -92.8)],
	}
	for guard_name: String in places:
		var guard: MasonGuard = find_guard(guard_name)
		for marker: Node in level.get_node("Enemies/Places/" + guard_name).get_children().filter(
				func(node: Node) -> bool: return node.name.begins_with("Route")):
			var is_near: Callable = func(place: Vector3) -> bool: return place.distance_to((marker as Marker3D).global_position) < 2.0
			assert_true(places[guard_name].any(is_near), "%s goes to %.1v too" % [guard_name, (marker as Marker3D).global_position])
		for place: Vector3 in places[guard_name]:
			await check_flight(guard, place)


func check_flight(guard: MasonGuard, from: Vector3) -> void:
	var title: String = "%s from %.1v" % [guard.name, from]
	await begin_stage_4()
	put(guard, from)
	# Until he has noticed where he is.
	await ticks(40)
	crack()
	var flight: Flight = await follow(guard)
	gut.p("%s: gone after %.1f s at %.1v, water up to %.2f m, swam %.1f s" % [
		title, flight.seconds, flight.last, flight.deepest_m, flight.swum_s])
	# The surge overtakes whoever is at the far end of the passage: in the ford the water is over his
	# head after some seconds, and he swims the rest.
	check_that_he_got_out(flight, title, 25.0 if from == END_OF_PASSAGE else 0.0)


## After the truth the water rushes up while she is on the walkway, and comes to rest while he still runs before her.
func test_he_runs_on_when_the_flood_has_rushed_up() -> void:
	for guard: MasonGuard in guards():
		await begin_stage_4()
		put(guard, Vector3(4.1, PLATFORM_Y, -78.6))
		await ticks(40)
		crack()
		var stood_at: Array[Vector3] = []
		var note: Callable = func(_state: WaterSystem.State) -> void:
			if not WaterSystem.is_moving():
				stood_at.append(guard.global_position)
		WaterSystem.water_state_changed.connect(note)
		var flight: Flight = await follow(guard, true)
		WaterSystem.water_state_changed.disconnect(note)
		assert_eq(stood_at.size(), 1, "%s: the water has come to rest" % guard.name)
		assert_between(stood_at[0].z if stood_at.size() == 1 else 0.0, -64.0, -28.0, "%s: while he was on the walkway" % guard.name)
		assert_eq(WaterSystem.get_height(), BALANCE.sluice_flood_full_m)
		check_that_he_got_out(flight, String(guard.name))


## She is on his heels all the way and sees him, so he has to go the whole way.
func follow(guard: MasonGuard, lets_flood_rush: bool = false) -> Flight:
	var flight: Flight = Flight.new(guard)
	for tick: int in roundi(FLIGHT_S / TICK_S):
		player.place_at(guard.global_position + guard.global_basis.z * 0.9)
		if lets_flood_rush and Zone.number_at(get_tree(), player.global_position) == 7:
			WaterSystem.let_flood_rush()
		await get_tree().physics_frame
		if guard.is_gone():
			break
		watch_flight(flight, tick)
	return flight


func check_that_he_got_out(flight: Flight, title: String, swims_at_most_s: float = 0.0) -> void:
	var end: Vector3 = flight.guard.way_out.global_position
	assert_true(flight.guard.is_gone(), "%s: he is gone, and was at %.1v" % [title, flight.last])
	assert_lt(flight.last.distance_to(end), 2.0, "%s: he got to the end of the walkway" % title)
	assert_eq(flight.wrong, "", "%s: he goes on real ways" % title)
	assert_lt(flight.longest_stand_s, 1.0, "%s: he does not stop" % title)
	assert_lte(flight.swum_s, swims_at_most_s, "%s: he gets out before the water is deep" % title)


## What was seen of one flight so far.
class Flight:
	var guard: MasonGuard
	var last: Vector3
	var seconds: float = 0.0
	var deepest_m: float = 0.0
	var swum_s: float = 0.0
	var stand_s: float = 0.0
	var longest_stand_s: float = 0.0
	var wrong: String = ""

	func _init(of: MasonGuard) -> void:
		guard = of
		last = of.global_position


func watch_flight(flight: Flight, tick: int) -> void:
	var now: Vector3 = flight.guard.global_position
	var middle: Vector3 = Vector3.UP * 0.9
	var moved_m: float = flight.last.distance_to(now)
	var is_too_far: bool = moved_m > 0.15 and not is_step(flight.last, now)
	if flight.wrong == "" and (is_too_far or not is_free(flight.last + middle, now + middle)):
		flight.wrong = "from %.2v to %.2v" % [flight.last, now]
	flight.stand_s = 0.0 if moved_m > 0.001 else flight.stand_s + TICK_S
	flight.longest_stand_s = maxf(flight.longest_stand_s, flight.stand_s)
	var depth_m: float = WaterSystem.get_height() - now.y
	flight.deepest_m = maxf(flight.deepest_m, depth_m)
	flight.swum_s += TICK_S if depth_m > SWIMS_FROM_M else 0.0
	flight.last = now
	flight.seconds = (tick + 1) * TICK_S


## A step up or down on real ground, such as the kerb of the pool: as far in plan as he runs in a tick,
## no higher than she steps, and his feet are on the floor before and after it.
func is_step(from: Vector3, to: Vector3) -> bool:
	var way: Vector3 = to - from
	if Vector2(way.x, way.z).length() > 0.15 or absf(way.y) > BALANCE.step_height_m:
		return false
	for feet: Vector3 in [from, to] as Array[Vector3]:
		if is_free(feet + Vector3.UP * 0.3, feet + Vector3.DOWN * 0.05):
			return false
	return true


# She is safe from them


## The one on the platform has raised his arm when the dam cracks, and the others come up to her.
## She has her lamp on and does not move.
func test_nobody_strikes_her_in_the_minute_after_the_crack() -> void:
	await begin_stage_4()
	var guard: MasonGuard = find_guard("GuardPlatform")
	player.place_at(guard.global_position + Vector3(0.0, 0.0, -4.0))
	switch_lamp_on()
	assert_true(await until(func() -> bool: return "GuardPlatform strikes" in threats, 10.0), "he attacks her")
	await ticks(roundi(BALANCE.enemy_windup_s * 0.8 / TICK_S))
	assert_eq(hits_on_her, 0)
	crack()
	for tick: int in roundi(60.0 / TICK_S):
		await get_tree().physics_frame
		for each: MasonGuard in guards():
			each.notice(player.global_position)
	assert_eq(hits_on_her, 0, "the blow does not land, and no other one follows")
	assert_eq(threats, PackedStringArray())
	for each: MasonGuard in guards():
		assert_true(each.is_gone(), "%s is gone" % each.name)


## She runs from the wheel to the hall right after the crack, with all three around her. The
## stairs are too narrow to pass somebody, so whoever is just before her there costs her the
## moment that he needs longer than she does. On the walkway she gets past.
func test_the_way_to_the_hall_is_free_when_she_runs() -> void:
	var alone_s: float = await go_to_hall(BESIDE_WHEEL, {}, WalkStep.Gait.RUN)
	var cases: Array[Dictionary] = [
		# As they begin.
		{"GuardPassage": Vector3(0.3, BED_Y, -70.3), "GuardChannel": Vector3(-2.5, BED_Y, -85.05), "GuardPlatform": Vector3(8.2, PLATFORM_Y, -88.9)},
		# Before her, one behind the other.
		{"GuardPassage": Vector3(4.1, PLATFORM_Y, -80.0), "GuardChannel": Vector3(4.6, PLATFORM_Y, -84.0), "GuardPlatform": Vector3(5.0, PLATFORM_Y, -88.0)},
		# At the feet of the rungs, so that they come up when she passes.
		{"GuardPassage": Vector3(1.0, BED_Y, -77.6), "GuardChannel": Vector3(1.7, BED_Y, -89.0), "GuardPlatform": Vector3(5.4, PLATFORM_Y, -91.6)},
	]
	for places: Dictionary in cases:
		var seconds: float = await go_to_hall(BESIDE_WHEEL, places, WalkStep.Gait.RUN)
		assert_lt(seconds, alone_s + 2.0, "nearly as fast as alone, from %s" % places)
	assert_eq(hits_on_her, 0)


## She walks, and they come from behind.
func test_they_pass_her_when_she_walks() -> void:
	var alone_s: float = await go_to_hall(IN_DOORWAY, {}, WalkStep.Gait.WALK)
	var seconds: float = await go_to_hall(IN_DOORWAY, {
		"GuardPassage": Vector3(4.6, PLATFORM_Y, -80.5), "GuardChannel": Vector3(4.1, PLATFORM_Y, -84.0),
		"GuardPlatform": Vector3(5.0, PLATFORM_Y, -86.0)}, WalkStep.Gait.WALK)
	assert_lt(seconds, alone_s + 1.0, "they do not hold her up")
	assert_eq(hits_on_her, 0)


## In the doorway to the stairs, where a failure leads her back to, and in the middle of the walkway. She
## looks at them.
func test_they_get_past_her_when_she_stands_in_their_way() -> void:
	for place: Vector3 in [IN_DOORWAY, return_place().origin, Vector3(4.1, 3.45, -76.1), Vector3(2.7, MIDDLE_TIER_Y, -50.0)] as Array[Vector3]:
		await begin_stage_4()
		var began: Vector3 = Vector3(4.6, PLATFORM_Y, -84.0)
		for guard: MasonGuard in guards():
			put(guard, began)
			began.z -= 1.5
		player.place_at(place, PI)
		await ticks(3)
		crack()
		var stands_at: Vector3 = player.global_position
		var all_gone: Callable = func() -> bool: return guards().all(func(guard: MasonGuard) -> bool: return guard.is_gone())
		assert_true(await until(all_gone, 30.0), "they are gone from %.1v" % place)
		assert_almost_eq(player.global_position, stands_at, Vector3.ONE * 0.05, "they did not push her from %.1v" % place)
	assert_eq(hits_on_her, 0)


## Seconds from the crack until she is at the door to the hall. The guards stand at these places
## when the dam cracks. Without places nobody is there.
func go_to_hall(from: Vector3, places: Dictionary, gait: WalkStep.Gait) -> float:
	await begin_stage_4()
	if places.is_empty():
		crack()
		await until(func() -> bool: return guards().all(func(guard: MasonGuard) -> bool: return guard.is_gone()), FLIGHT_S)
	else:
		for guard_name: String in places:
			put(find_guard(guard_name), places[guard_name])
		await ticks(2)
	player.place_at(from)
	if not places.is_empty():
		crack()
	var nearest: Array[float] = [INF]
	var look: Callable = func() -> void:
		for guard: MasonGuard in guards():
			if not guard.is_gone() and player.global_position.y > MIDDLE_TIER_Y - 0.1:
				nearest[0] = minf(nearest[0], guard.global_position.distance_to(player.global_position))
	get_tree().physics_frame.connect(look)
	var route: Array[WalkStep] = [
		WalkStep.to(Vector3(4.1, PLATFORM_Y, -77.6), gait), WalkStep.to(Vector3(4.1, MIDDLE_TIER_Y, -71.0), gait),
		WalkStep.to(Vector3(2.7, MIDDLE_TIER_Y, -67.5), gait),
		# On the side where nobody runs.
		WalkStep.to(Vector3(2.3, MIDDLE_TIER_Y, -62.0), gait), WalkStep.to(Vector3(2.3, MIDDLE_TIER_Y, -25.2), gait)]
	if from.z < OLD_WHEEL_Z:
		route.push_front(WalkStep.to(Vector3(5.0, PLATFORM_Y, OLD_WHEEL_Z), gait))
	var result: WalkResult = await walker.walk(route)
	clock.speed_up()
	get_tree().physics_frame.disconnect(look)
	assert_true(result.is_ok(), result.describe())
	gut.p("%.1f s, nobody on the walkway nearer than %.1f m" % [result.seconds, nearest[0]])
	return result.seconds


# After a failure and in a loaded game


func test_after_a_failure_they_are_back_and_flee_again() -> void:
	var beginnings: Dictionary[MasonGuard, Vector3] = {}
	await begin_stage_4()
	for guard: MasonGuard in guards():
		beginnings[guard] = guard.global_position
	# One has been wounded before.
	var wounded: MasonGuard = find_guard("GuardChannel")
	(wounded.get_node("Target") as Target).hit(wounded.global_position)
	await ticks(roundi(10.0 / TICK_S))
	beginnings[wounded] = wounded.refuge.global_position
	assert_almost_eq(wounded.global_position, beginnings[wounded], Vector3.ONE * 0.1)
	player.place_at(BESIDE_WHEEL)
	# From the end of the gangway, to which a failure leads back, she would see none of them. Here she sees one.
	QuestState.set_place(5, Transform3D(Basis(Vector3.UP, deg_to_rad(12.0)), ON_PLATFORM))
	QuestState.begin_stage(5)
	# Once while they are on the way, and once when they are gone.
	for wait_s: float in [5.0, 30.0]:
		await ticks(roundi(wait_s / TICK_S))
		QuestState.report_failure(&"too_late")
		for guard: MasonGuard in guards():
			assert_almost_eq(guard.global_position, beginnings[guard], Vector3.ONE * 0.1, "%s is back" % guard.name)
			assert_true(guard.visible and not guard.is_gone(), "%s can be seen" % guard.name)
	assert_eq(wounded.get_state(), Enemy.State.RETREAT)
	threats.clear()
	await ticks(20)
	assert_true(find_guard("GuardPassage").is_gone(), "whom she cannot see is gone at once")
	var seen: MasonGuard = find_guard("GuardPlatform")
	assert_false(seen.is_gone(), "whom she sees runs")
	assert_gt(seen.global_position.distance_to(beginnings[seen]), 0.5)
	check_that_he_got_out(await follow(seen), "GuardPlatform after a failure")
	assert_true(await until(func() -> bool: return wounded.is_gone(), FLIGHT_S), "the wounded one too")
	assert_eq(threats, PackedStringArray())
	assert_eq(hits_on_her, 0)


## The dam cracks in the same moment in which he is put there, and the mesh of the surge does not
## show him any way.
func test_after_a_failure_he_finds_out_of_the_passage() -> void:
	await begin_stage_4()
	QuestState.begin_stage(5)
	await ticks(roundi(20.0 / TICK_S))
	QuestState.report_failure(&"too_late")
	check_that_he_got_out(await follow(find_guard("GuardPassage")), "GuardPassage after a failure")


## After an earlier stage they are where they belong, whatever was before. Debug keys do that.
func test_in_an_earlier_stage_they_hunt_again() -> void:
	await begin_stage_4()
	crack()
	await ticks(roundi(30.0 / TICK_S))
	await begin_stage_4()
	var guard: MasonGuard = find_guard("GuardPlatform")
	assert_false(guard.is_gone())
	player.place_at(guard.global_position + Vector3(0.0, 0.0, -4.0))
	switch_lamp_on()
	assert_true(await until(func() -> bool: return hits_on_her > 0, 10.0), "he strikes")


func test_in_a_loaded_game_before_the_choice_they_flee_at_once() -> void:
	await load_game(&"")
	assert_eq(QuestState.get_stage(), 5)
	assert_almost_eq(player.global_position, return_place().origin, Vector3.ONE * 0.1)
	assert_false(find_guard("GuardPlatform").is_gone())
	switch_lamp_on()
	await ticks(60)
	assert_true(find_guard("GuardPlatform").is_gone(), "she cannot see him from the end of the gangway")
	var all_gone: Callable = func() -> bool: return guards().all(func(guard: MasonGuard) -> bool: return guard.is_gone())
	assert_true(await until(all_gone, 35.0), "all are gone")
	assert_eq(threats, PackedStringArray())
	assert_eq(hits_on_her, 0)


func test_after_the_choice_they_are_not_there() -> void:
	for choice: StringName in [QuestState.TRUTH, QuestState.SILENCE] as Array[StringName]:
		await load_game(choice)
		check_that_nobody_is_there("in a loaded game with %s" % choice)
		await ticks(120)
		QuestState.report_failure(&"drowned")
		check_that_nobody_is_there("after a failure with %s" % choice)
		# The water of the final shot.
		WaterSystem.set_state_immediately(WORKING)
		await ticks(30)
		check_that_nobody_is_there("in the final shot with %s" % choice)
	await begin_stage_4()
	QuestState.begin_stage(5)
	QuestState.choose(QuestState.SILENCE)
	await ticks(30)
	QuestState.report_failure(&"drowned")
	check_that_nobody_is_there("after a choice while they still ran")


func check_that_nobody_is_there(title: String) -> void:
	for guard: MasonGuard in guards():
		assert_true(guard.is_gone(), "%s: %s is gone" % [title, guard.name])
		assert_false(guard.is_visible_in_tree(), "%s: nobody sees %s, nor his lantern" % [title, guard.name])
		assert_false((guard.get_node("Target") as Target).is_active, "%s: nobody meets %s" % [title, guard.name])
		assert_false(guard.is_in_group(Enemy.GROUP), "%s: nobody finds %s" % [title, guard.name])


## A saved game of stage 5 goes on in a new level, as App does it.
func load_game(choice: StringName) -> void:
	walker.free()
	player.free()
	level.free()
	var save: SaveGame = SaveGame.new()
	save.stage = 5
	save.water = DROUGHT if choice.is_empty() else SURGE
	save.choice = choice
	WaterSystem.set_state_immediately(WORKING)
	QuestState._to_load = save
	level = add_child_autofree(LEVEL.instantiate())
	level.get_node("Rescue").free()
	player = add_child_autofree(PLAYER.instantiate())
	walker = add_child_autofree(ScriptedWalker.new(player))
	threats.clear()
	listen()


# Helpers


## The place to which a failure in stage 5 leads back.
func return_place() -> Transform3D:
	return (level.get_node("Checkpoints/GangwayEnd/Place") as Marker3D).global_transform


## All three where they begin, the bed dry, and she is out of the way.
func begin_stage_4() -> void:
	QuestState.start_level(Transform3D(Basis.IDENTITY, FAR_AWAY))
	player.place_at(FAR_AWAY)
	WaterSystem.set_state_immediately(DROUGHT)
	QuestState.set_checkpoint(4, Transform3D(Basis.IDENTITY, FAR_AWAY))
	QuestState.report_failure(&"restart")
	await ticks(5)
	threats.clear()


func listen() -> void:
	player.get_target_body().was_hit.connect(func(_from: Vector3) -> void: hits_on_her += 1)
	for guard: MasonGuard in guards():
		guard.strike_began.connect(func() -> void: threats.append("%s strikes" % guard.name))
		guard.state_changed.connect(func(state: Enemy.State) -> void:
			if state == Enemy.State.SEARCH or state == Enemy.State.ATTACK:
				threats.append("%s is in %s" % [guard.name, Enemy.State.keys()[state]]))


## Also those who are gone.
func guards() -> Array[MasonGuard]:
	var found: Array[MasonGuard] = []
	for node: Node in level.get_node("Enemies").get_children():
		if node is MasonGuard:
			found.append(node as MasonGuard)
	return found


func find_guard(guard_name: String) -> MasonGuard:
	return level.get_node("Enemies/" + guard_name)


## The dam cracks, and she makes her choice, so that no failure for its time follows.
func crack() -> void:
	QuestState.begin_stage(5)
	QuestState.choose(QuestState.TRUTH)
	threats.clear()


func put(guard: MasonGuard, place: Vector3) -> void:
	guard.global_position = place
	guard.reset_physics_interpolation()


func switch_lamp_on() -> void:
	var lamp: PlayerLamp = player.get_node("Camera/Lamp")
	lamp.set_charge_s(BALANCE.lamp_charge_s)
	lamp.set_switched_on(true)


func until(condition: Callable, seconds: float) -> bool:
	for tick: int in ceili(seconds / TICK_S):
		if condition.call():
			return true
		await get_tree().physics_frame
	return condition.call()


func ticks(count: int) -> void:
	for tick: int in count:
		await get_tree().physics_frame


func is_free(from: Vector3, to: Vector3) -> bool:
	if from.is_equal_approx(to):
		return true
	return level.get_world_3d().direct_space_state.intersect_ray(
		PhysicsRayQueryParameters3D.create(from, to, Enemy.SOLID)).is_empty()
