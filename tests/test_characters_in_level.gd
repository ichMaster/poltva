extends CharactersLevelTest
## The named characters at their places in the level: dry in every water state, on the ground and
## beside the way, reached on foot and spoken to with E, and how they get out of the water. What
## the choice changes is in test_characters_after_choice.gd.

const ANSWERED: StringName = &"water_mark_answered"
## The state, the zone that they are in and the middle of the free way beside them.
const PLACES: Array[Array] = [
	["Teofila", DROUGHT, 4, Vector3(3.6, MIDDLE_TIER_Y, 27.0)],
	["Teofila", WORKING, 4, Vector3(3.6, MIDDLE_TIER_Y, 27.0)],
	["Teofila", SURGE, 4, Vector3(3.6, MIDDLE_TIER_Y, 27.0)],
	["Hnat", DROUGHT, 3, Vector3(-4.7, QUAY_Y, -19.0)],
	["Hnat", WORKING, 3, Vector3(-4.7, QUAY_Y, -19.0)],
	["Hnat", SURGE, 3, Vector3(-2.8, MIDDLE_TIER_Y, -19.8)],
	["Yurchyk", DROUGHT, 3, Vector3(2.8, MIDDLE_TIER_Y, 16.6)],
	["Yurchyk", WORKING, 3, Vector3(2.8, MIDDLE_TIER_Y, 16.6)],
	["Yurchyk", SURGE, 3, Vector3(2.8, MIDDLE_TIER_Y, 16.6)],
	# And beside the board with his maps.
	["Yurchyk", WORKING, 3, Vector3(2.8, MIDDLE_TIER_Y, 15.65)],
	["Sych", DROUGHT, 3, Vector3(-5.8, QUAY_Y, 20.6)],
	["Sych", WORKING, 3, Vector3(-5.8, QUAY_Y, 20.6)],
	["Sych", SURGE, 3, Vector3(-5.85, MIDDLE_TIER_Y, 19.2)],
	["Ostap", DROUGHT, 6, Vector3(-8.3, QUAY_Y, -89.4)],
	["Ostap", WORKING, 6, Vector3(-8.3, QUAY_Y, -89.4)],
	["Ostap", SURGE, 6, Vector3(-9.2, PLATFORM_Y, -94.1)],
	["FootbridgeGuard", DROUGHT, 2, Vector3(-0.4, QUAY_Y, 30.4)],
	["FootbridgeGuard", WORKING, 2, Vector3(-0.4, QUAY_Y, 30.4)],
	["FootbridgeGuard", SURGE, 1, Vector3(0.0, 2.725, 85.0)],
]


# Places


func test_everybody_stands_dry_on_the_ground_and_beside_the_way() -> void:
	assert_eq(_all().size(), 6)
	for place: Array in PLACES:
		var character: Character = _find(place[0] as String)
		var state: WaterSystem.State = place[1] as WaterSystem.State
		var name_of: String = "%s in %s" % [place[0], Lines.name_of(state)]
		WaterSystem.set_state_immediately(state)
		await wait_physics_frames(2)
		var feet: Vector3 = character.global_position
		assert_gt(feet.y, WaterSystem.get_height() + 0.1, "%s is dry" % name_of)
		assert_almost_eq(_ground_below(feet), feet.y, 0.05, "%s stands on the ground" % name_of)
		assert_eq(_touched(feet, BODY_M - 0.02), PackedStringArray(), "%s is in nothing solid" % name_of)
		assert_eq(Zone.number_at(get_tree(), feet), place[2] as int, "the zone of %s" % name_of)
		assert_false(character.is_on_the_way(), name_of)
		var free: Vector3 = place[3]
		assert_eq(_touched(free, FREE_M * 0.5), PackedStringArray(), "free beside %s" % name_of)
		assert_gt(_level_distance(free, feet), FREE_M * 0.5 + BODY_M, "%s leaves the way free" % name_of)


## Nor to the board and the crate with the maps, which are solid.
func test_no_resident_is_sent_to_where_a_character_stands() -> void:
	var places: Array[CrowdSchedule.Place] = CrowdSchedule.new().get_places()
	gut.p("%d places of the residents" % places.size())
	for state: WaterSystem.State in [DROUGHT, WORKING, SURGE] as Array[WaterSystem.State]:
		WaterSystem.set_state_immediately(state)
		await wait_physics_frames(2)
		var taken: Array[Node3D] = [
			_find("Yurchyk").get_node("MapOffer") as Node3D, _find("Sych").get_node("MapOffer") as Node3D]
		taken.append_array(_all())
		assert_eq(taken.size(), 8)
		for thing: Node3D in taken:
			for place: CrowdSchedule.Place in places:
				var way: Vector3 = place.position - thing.global_position
				if absf(way.y) < 1.5 and Vector2(way.x, way.z).length() < FREE_M:
					fail_test("%s is at the place %s" % [thing.name, place.id])


# Water


## Watches everybody through a change of the water, for so many seconds after it.
class Watch:
	var deepest: Dictionary[StringName, float] = {}
	var problems: PackedStringArray = []
	var arrived_s: Dictionary[StringName, float] = {}
	var set_out_s: Dictionary[StringName, float] = {}


func _change(from: WaterSystem.State, to: WaterSystem.State, after_s: float) -> Watch:
	WaterSystem.set_state_immediately(from)
	await wait_physics_frames(2)
	var watch: Watch = Watch.new()
	_clock.speed_up()
	WaterSystem.request_state(to)
	for tick: int in roundi((BALANCE.water_transition_s + after_s) * 60.0):
		await get_tree().physics_frame
		for character: Character in _all():
			var feet: Vector3 = character.global_position
			var id: StringName = character.who
			watch.deepest[id] = maxf(watch.deepest.get(id, 0.0) as float, WaterSystem.get_height() - feet.y)
			if not character.is_on_the_way():
				if watch.set_out_s.has(id) and not watch.arrived_s.has(id):
					watch.arrived_s[id] = tick / 60.0
				continue
			if not watch.set_out_s.has(id):
				watch.set_out_s[id] = tick / 60.0
			if tick % 6 != 0:
				continue
			if character.get_clip() != &"climb" and absf(_ground_below(feet) - feet.y) > 0.08:
				# On an edge, between the ground and the ladder, nothing is below.
				if not _is_beside_rungs(feet):
					watch.problems.append("%s is not on the ground at %.2v" % [id, feet])
			var touched: PackedStringArray = _touched(feet, 0.2)
			if not touched.is_empty():
				watch.problems.append("%s is in %s at %.2v" % [id, touched, feet])
	_clock.restore()
	return watch


## The clip for climbing has its hands on the rungs only on the line of Rungs.climber_at.
func test_the_ways_go_up_where_the_rungs_are() -> void:
	var ladders: int = 0
	for character: Character in _all():
		var points: PackedVector3Array = [character.global_position]
		for marker: Marker3D in character.way:
			points.append(marker.global_position)
		for index: int in range(1, points.size()):
			var lower: Vector3 = points[index - 1] if points[index - 1].y < points[index].y else points[index]
			var upper: Vector3 = points[index] if lower == points[index - 1] else points[index - 1]
			if upper.y - lower.y <= _level_distance(lower, upper):
				continue
			ladders += 1
			var nearest: Rungs = null
			for node: Node in get_tree().get_nodes_in_group(Rungs.GROUP):
				var found: Rungs = node as Rungs
				if nearest == null or found.climber_at(0.0).distance_to(lower) < nearest.climber_at(0.0).distance_to(lower):
					nearest = found
			gut.p("%s: %.2v and %.2v, rungs %.2v and %.2v" % [character.name, lower, upper,
					nearest.climber_at(0.0), nearest.climber_at(nearest.height)])
			for point: Vector3 in [lower, upper]:
				var on_the_line: Vector3 = nearest.climber_at(point.y - nearest.global_position.y)
				assert_lt(point.distance_to(on_the_line), 0.03, "%s at %.2v" % [character.name, point])
	assert_eq(ladders, 3, "one for Hnat, one for Ostap, one for Sych")


func _assert_change(watch: Watch, who_moves: Array[StringName], within_s: float) -> void:
	assert_eq(watch.problems, PackedStringArray())
	for character: Character in _all():
		var id: StringName = character.who
		assert_lt(watch.deepest[id], 0.01, "how deep %s was in the water" % id)
		assert_false(character.is_on_the_way(), "%s has arrived" % id)
		assert_eq(watch.set_out_s.has(id), id in who_moves, "whether %s has moved" % id)
		if id in who_moves:
			assert_lt(watch.arrived_s[id], within_s, "when %s was there" % id)
	gut.p("set out %s, arrived %s, deepest %s" % [watch.set_out_s, watch.arrived_s, watch.deepest])


func test_a_surge_wets_nobody_and_afterwards_they_come_back() -> void:
	var before: Dictionary[StringName, Vector3] = {}
	for character: Character in _all():
		before[character.who] = character.global_position
	_assert_change(await _change(WORKING, SURGE, 1.0), [&"hnat", &"guard", &"ostap", &"sych"], BALANCE.water_transition_s)
	var watch: Watch = await _change(SURGE, WORKING, 45.0)
	_assert_change(watch, [&"hnat", &"guard", &"ostap", &"sych"], BALANCE.water_transition_s + 45.0)
	for id: StringName in watch.set_out_s:
		assert_gte(watch.set_out_s[id], BALANCE.water_transition_s - 0.1, "%s waits until the water stands still" % id)
	for character: Character in _all():
		assert_true(character.global_position.is_equal_approx(before[character.who]), "%s is back" % character.who)


func test_a_surge_after_a_drought() -> void:
	_assert_change(await _change(DROUGHT, SURGE, 1.0), [&"hnat", &"guard", &"ostap", &"sych"], BALANCE.water_transition_s)


func test_nobody_moves_for_a_drought() -> void:
	_assert_change(await _change(WORKING, DROUGHT, 1.0), [], BALANCE.water_transition_s)
	_assert_change(await _change(DROUGHT, WORKING, 1.0), [], BALANCE.water_transition_s)


func test_turning_the_water_round_turns_them_round() -> void:
	var guard: Character = _find("FootbridgeGuard")
	var place: Vector3 = guard.global_position
	_clock.speed_up()
	WaterSystem.request_state(SURGE)
	await wait_physics_frames(60 * 10)
	assert_true(guard.is_on_the_way())
	WaterSystem.request_state(WORKING)
	await wait_physics_frames(60 * 85)
	assert_true(guard.global_position.is_equal_approx(place))


func test_after_a_failure_everybody_is_where_the_water_lets_them() -> void:
	_clock.speed_up()
	WaterSystem.request_state(SURGE)
	await wait_physics_frames(60 * 3)
	QuestState.report_failure(&"drowned")
	await wait_physics_frames(2)
	for character: Character in _all():
		assert_false(character.is_on_the_way())
		assert_almost_eq(_ground_below(character.global_position), character.global_position.y, 0.05)
	assert_almost_eq(_find("Hnat").global_position.y, QUAY_Y, 0.01)


func test_the_guard_walks_round_whoever_stands_in_his_way() -> void:
	var guard: Character = _find("FootbridgeGuard")
	for z: float in [34.0, 50.0, 70.0] as Array[float]:
		WaterSystem.set_state_immediately(WORKING)
		var place: Vector3 = Vector3(0.0, maxf(QUAY_Y, QUAY_Y + (z - 36.5) * 0.05), z)
		player.place_at(place)
		await wait_physics_frames(2)
		_clock.speed_up()
		WaterSystem.request_state(SURGE)
		var nearest: float = INF
		for tick: int in 60 * 25:
			await get_tree().physics_frame
			nearest = minf(nearest, guard.global_position.distance_to(player.global_position))
			if guard.global_position.z > z + 3.0:
				break
		_clock.restore()
		assert_gt(guard.global_position.z, z + 2.9, "he has passed her at z %.0f" % z)
		assert_gt(nearest, 0.6, "not through her at z %.0f" % z)


# On foot


func _assert_walk(state: WaterSystem.State, from: Vector3, route: Array[WalkStep], heard: Array[StringName]) -> void:
	WaterSystem.set_state_immediately(state)
	player.place_at(from)
	# The places change with the state in the next tick.
	await wait_physics_frames(2)
	await _assert_way(route, heard)


## Goes on from where she stands.
func _assert_way(route: Array[WalkStep], heard: Array[StringName]) -> void:
	var result: WalkResult = await walker.walk(route)
	assert_true(result.is_ok(), result.describe())
	assert_eq(_heard, heard)
	_heard.clear()


func _lines_of(talks: Array[StringName]) -> Array[StringName]:
	var lines: Array[StringName] = []
	for id: StringName in talks:
		lines.append_array(Talks.find(id).lines)
	return lines


## The whole way of the arrival leads past the guard, Sych, Yurchyk and Teofila. She does not stop
## at Sych, who calls her twice.
func test_from_the_tunnel_past_the_guard_and_yurchyk_to_teofila() -> void:
	var route: Array[WalkStep] = tunnel_to_end_bridge()
	route.append_array(end_bridge_to_bell_room())
	# After the bridge at z 11 she comes to Yurchyk.
	route.insert(route.size() - 2, WalkStep.to(Vector3(2.7, MIDDLE_TIER_Y, 15.4)))
	route.insert(route.size() - 2, WalkStep.use(_find("Yurchyk").get_node("MapOffer") as Interactable))
	route.insert(route.size() - 2, WalkStep.wait(0.2))
	route.insert(route.size() - 2, _silence())
	route.insert(route.size() - 2, _talk_to("Yurchyk"))
	route.insert(route.size() - 2, _silence())
	route.append_array([WalkStep.to(Vector3(3.6, MIDDLE_TIER_Y, 26.2)), _talk_to("Teofila"), _silence()] as Array[WalkStep])
	(player.get_node("Purse") as PlayerPurse).add_matches(BALANCE.map_price_matches)
	var heard: Array[StringName] = [&"sych_call_01", &"sych_call_02", &"yurchyk_sold_01"]
	heard.append_array(_lines_of([&"yurchyk_maps", &"teofila_bell"]))
	await _assert_walk(WORKING, Vector3(0.0, 0.8, 46.0), route, heard)
	await wait_physics_frames(2)
	assert_true(QuestState.knows(&"maps_get_old"))
	assert_true(QuestState.knows(&"bell_rings_by_itself"))


## At the working level on the quay, in a drought from the bed right below him, in a surge above.
func test_hnat_is_reached_in_every_state() -> void:
	await _assert_walk(WORKING, Vector3(-6.0, QUAY_Y, -12.0),
			[WalkStep.to(Vector3(-4.6, QUAY_Y, -17.6)), _talk_to("Hnat"), WalkStep.wait(0.2)], [&"hnat_offer_01"])
	assert_true(_find("Hnat").is_talking())
	VoicePlayer.break_off()
	QuestState.learn(&"hnat_pays_for_the_answer")
	await _assert_walk(DROUGHT, Vector3(-0.9, BED_Y, -15.0),
			[WalkStep.to(Vector3(-1.9, BED_Y, -18.3)), _talk_to("Hnat"), _silence()], _lines_of([&"hnat_wall"]))
	await wait_physics_frames(2)
	assert_true(QuestState.knows(&"hnat_guards_the_wall"))
	var up: Array[WalkStep] = [
		WalkStep.climb_up(rungs(FAR_LONG_LADDER)), WalkStep.to(Vector3(-3.0, MIDDLE_TIER_Y, -19.4)),
		_talk_to("Hnat"), _silence(), WalkStep.to(Vector3(-2.7, MIDDLE_TIER_Y, -12.0))]
	await _assert_walk(SURGE, Vector3(-3.4, AFLOAT_Y, -21.9), up, _lines_of([&"hnat_surge_1"]))


func test_ostap_is_reached_in_every_state() -> void:
	var home: Array[WalkStep] = [
		WalkStep.climb_up(rungs(Vector3(-3.0, BED_Y, -80.0))), WalkStep.to(Vector3(-5.4, QUAY_Y, -88.0)),
		WalkStep.to(Vector3(-8.2, QUAY_Y, -89.5)), _talk_to("Ostap"), _silence()]
	await _assert_walk(DROUGHT, Vector3(-1.5, BED_Y, -79.5), home, _lines_of([&"ostap_first"]))
	await wait_physics_frames(2)
	assert_true(QuestState.knows(&"ostap_is_alive"))
	await _assert_walk(WORKING, Vector3(-5.4, QUAY_Y, -86.0), home.slice(1), _lines_of([&"ostap_bell"]))
	var loft: Array[WalkStep] = [
		WalkStep.climb_up(rungs(Vector3(-7.3, QUAY_Y, -93.7))), WalkStep.to(Vector3(-9.0, PLATFORM_Y, -94.3)),
		_talk_to("Ostap"), _silence()]
	await _assert_walk(SURGE, Vector3(-5.0, AFLOAT_Y, -90.0), loft, _lines_of([&"ostap_water"]))


func test_in_a_surge_the_guard_waits_in_the_tunnel() -> void:
	await _assert_walk(SURGE, Vector3(0.0, 3.1, 93.0),
			[WalkStep.to(Vector3(0.0, 2.75, 85.5)), _talk_to("FootbridgeGuard"), _silence(), WalkStep.to(START)],
			_lines_of([&"guard_surge_1"]))


## While the water falls after a surge its state is the working one already, and the guard still
## waits up in the tunnel. He asks when he is back at the footbridge.
func test_the_guard_asks_only_at_the_footbridge() -> void:
	QuestState.start_level(player.global_transform)
	WaterSystem.set_state_immediately(SURGE)
	player.place_at(Vector3(0.0, 2.75, 85.5))
	await wait_physics_frames(3)
	var guard: Character = _find("FootbridgeGuard")
	assert_lt(player.global_position.distance_to(guard.global_position), BALANCE.guard_greets_at_m)
	_clock.speed_up()
	WaterSystem.request_state(WORKING)
	await wait_physics_frames(60)
	_assert_still_up(guard)
	assert_eq(_heard, [] as Array[StringName], "he does not speak first here")
	for line: StringName in [&"guard_surge_01", &"guard_surge_02"] as Array[StringName]:
		guard.begin_talk(player)
		await wait_physics_frames(5)
		assert_eq(_heard, [line] as Array[StringName], "what he says when he is asked")
		VoicePlayer.break_off()
		await wait_physics_frames(5)
		_heard.clear()
	WaterSystem.advance(BALANCE.water_transition_s - 5.0)
	while WaterSystem.is_moving():
		await get_tree().physics_frame
		assert_false(VoicePlayer.is_talking() or VoicePlayer.is_asking())
	while guard.is_on_the_way():
		await get_tree().physics_frame
	assert_eq(_heard, [] as Array[StringName], "nor on his way")
	player.place_at(Vector3(0.0, QUAY_Y, 31.8))
	await wait_physics_frames(10)
	assert_eq(_heard, [&"guard_mark_01"] as Array[StringName], "here he asks")


func _assert_still_up(guard: Character) -> void:
	assert_true(WaterSystem.is_moving())
	assert_true(guard.can_talk())
	assert_almost_eq(guard.global_position.z, 85.0, 0.1, "still up in the tunnel")


## Sych keeps his seat in the corner.
func test_all_but_ostap_look_at_the_canal_while_the_bell_rings() -> void:
	WaterSystem.set_state_immediately(DROUGHT)
	await wait_physics_frames(2)
	_clock.speed_up()
	QuestState.ring_bell()
	await wait_physics_frames(120)
	for character: Character in _all():
		var ahead: Vector3 = -character.get_figure().global_basis.z.normalized()
		var to_canal: Vector3 = Vector3(-signf(character.global_position.x), 0.0, 0.0)
		var goes_on: bool = character.who in [&"ostap", &"sych"]
		assert_eq(ahead.dot(to_canal) > 0.99, not goes_on, "%s looks along %.2v" % [character.who, ahead])
		if goes_on:
			assert_ne(character.get_clip(), &"look", "%s goes on" % character.who)
		else:
			# Teofila has no rail before her to lean on.
			var clip: StringName = &"idle" if character.who == &"teofila" else &"look"
			assert_eq(character.get_clip(), clip, character.who)
	await wait_physics_frames(int(BALANCE.bell_mask_s * 60.0))
	for title: String in ["Yurchyk", "FootbridgeGuard"]:
		assert_ne(_find(title).get_clip(), &"look", "afterwards %s goes on" % title)


## Myroslava counts them: four bowls for three people. They are only seen.
func test_four_bowls_and_a_basket_stand_on_the_table_of_teofila() -> void:
	await wait_physics_frames(2)
	var supper: Node3D = level.find_child("Supper", true, false)
	var on_the_table: PackedStringArray = []
	for node: Node in supper.get_children():
		var thing: MeshInstance3D = node as MeshInstance3D
		var box: AABB = thing.global_transform * thing.get_aabb()
		assert_almost_eq(_ground_below(box.get_center()), box.position.y, 0.005, "%s stands on the table" % thing.name)
		assert_lt(_level_distance(box.get_center(), _find("Teofila").global_position), 1.3, "%s is beside her" % thing.name)
		on_the_table.append(thing.name)
	assert_eq(on_the_table, PackedStringArray(["BowlOne", "BowlTwo", "BowlThree", "BowlFour", "Basket"]))
	assert_eq(supper.find_children("*", "CollisionObject3D", true, false).size(), 0)


func test_the_level_reports_what_the_characters_cost() -> void:
	await wait_physics_frames(5)
	assert_true(Performance.has_custom_monitor(Characters.MONITOR))
	assert_gt(int(Performance.get_custom_monitor(Characters.MONITOR)), 0)


## The arrival with a wrong answer: the marks are in the shaft at the side of the tunnel.
func test_the_guard_stops_her_and_sends_her_back_to_the_marks() -> void:
	QuestState.start_level(player.global_transform)
	var to_guard: Array[WalkStep] = [
		WalkStep.to(Vector3(0.0, QUAY_Y, 31.8)), WalkStep.wait_until(VoicePlayer.is_asking).named("wait for the question")]
	await _assert_walk(WORKING, Vector3(0.0, 0.8, 46.0), to_guard, _lines_of([&"guard_question"]))
	VoicePlayer.choose(0)
	var back: Array[WalkStep] = [_silence(), WalkStep.to(Vector3(1.0, 0.4, 39.0))]
	back.append_array(to_guard)
	await _assert_way(back,
			[&"myroslava_mark_03", &"guard_wrong_01", &"myroslava_mark_05", &"guard_mark_03"])
	assert_false(QuestState.knows(ANSWERED))
	VoicePlayer.choose(2)
	await _assert_way([WalkStep.wait_until(QuestState.knows.bind(ANSWERED), 120.0).named("hear the mission"), _silence()] as Array[WalkStep],
			([&"myroslava_mark_02", &"guard_right_01"] as Array[StringName]) + _lines_of([&"guard_who", &"guard_mission", &"guard_way"]))
	await wait_physics_frames(2)
	assert_true(QuestState.knows(ANSWERED))


func test_the_lanterns_take_no_light_from_the_walls() -> void:
	assert_eq(_lanterns().size(), 2, "Hnat and the guard")
	for state: WaterSystem.State in [DROUGHT, WORKING, SURGE] as Array[WaterSystem.State]:
		WaterSystem.set_state_immediately(state)
		await wait_physics_frames(2)
		assert_eq(_lamps_lost_to_lanterns(), PackedStringArray(), Lines.name_of(state))
