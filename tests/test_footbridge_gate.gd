extends LevelWalkTest
## Criterion 3.9 of phase 3: the water marks in the entrance tunnel, which hold the answer to
## the question of the guard, and the gate that the right answer opens. The gate is shut at the
## beginning of these tests, unlike in the other tests of the level.

const GATE: PackedScene = preload("res://level/footbridge_gate.tscn")
const KEYS: PackedScene = preload("res://level/debug_keys.tscn")
const FACT: StringName = &"water_mark_answered"
const STATES: Array[WaterSystem.State] = [DROUGHT, WORKING, SURGE]
const GATE_Z: float = 29.0
## No body gets nearer to the middle of the wall than this. The leaf is 6 cm thick.
const NEAREST_M: float = 0.03 + 0.3 - 0.01
const BEFORE: Vector3 = Vector3(0.0, QUAY_Y, 31.0)
const BEHIND: Vector3 = Vector3(0.0, QUAY_Y, 27.8)
const SHAFT_Z: float = 39.0
const MARKS_GROUP: StringName = &"water_marks"
## The guard asks again only when she has been so near to the marks.
const SEEN_FROM_M: float = 3.0

var gate: FootbridgeGate


func before_each() -> void:
	super()
	gate = level.find_children("*", "FootbridgeGate", true, false)[0]


func has_passed_the_guard() -> bool:
	return false


# The gate


func test_the_gate_is_shut_until_the_answer_and_then_stays_open() -> void:
	var through: Array[WalkStep] = [WalkStep.to(BEHIND)]
	var result: WalkResult = await walk(WORKING, BEFORE, through)
	assert_false(result.is_ok(), "shut")
	assert_gt(result.position.z, GATE_Z + NEAREST_M, result.describe())
	assert_false(gate.is_open())
	assert_null(sound(&"Rolling").stream, "silent so far")
	QuestState.learn(&"brickwork_is_fresh")
	QuestState.learn(FACT)
	result = await walker.walk([WalkStep.wait_until(gate.is_open, 10.0)])
	assert_true(result.is_ok(), result.describe())
	assert_between(result.seconds, 1.0, 2.5, "it takes about two seconds")
	assert_same(sound(&"Rolling").stream, Sounds.of(&"bars_slide"))
	assert_same(sound(&"Stop").stream, Sounds.of(&"bars_stop"))
	result = await walker.walk([
		WalkStep.to(BEHIND), WalkStep.to(END_BRIDGE), WalkStep.wait(30.0), WalkStep.to(BEFORE), WalkStep.to(BEHIND)])
	assert_true(result.is_ok(), result.describe())


## Nothing of the leaf may stay in the opening or stand out of the wall.
func test_the_open_leaf_is_inside_the_wall() -> void:
	QuestState.learn(FACT)
	await wait_physics_frames(3)
	var wall: AABB = (level.get_node("GuardFootbridge/Walls/GateWallRight") as Block).bounds()
	for view: MeshInstance3D in gate.get_node("Leaf").find_children("*", "MeshInstance3D", true, false):
		assert_true(wall.grow(0.05).encloses(view.global_transform * view.get_aabb()), "%s" % view.name)
	var body: CollisionShape3D = gate.get_node("Leaf/Shape")
	var box: AABB = body.global_transform * AABB((body.shape as BoxShape3D).size * -0.5, (body.shape as BoxShape3D).size)
	assert_gte(box.position.x, wall.position.x, "nothing is left in the opening")


## Before the first tick of the level the answer can be known already, as it is in the other
## tests of the level.
func test_it_stands_open_at_once_for_whoever_knows_the_answer() -> void:
	QuestState.learn(FACT)
	var result: WalkResult = await walk(WORKING, Vector3(0.0, QUAY_Y, 29.8), [WalkStep.to(BEHIND).within(1.2)])
	assert_true(result.is_ok(), result.describe())
	assert_null(sound(&"Rolling").stream, "without a sound")


func test_a_failure_leaves_it_open_and_ends_its_way() -> void:
	await wait_physics_frames(3)
	QuestState.learn(FACT)
	await wait_physics_frames(20)
	assert_false(gate.is_open(), "it still slides")
	QuestState.report_failure(&"hits")
	assert_true(gate.is_open(), "at once")
	assert_false(sound(&"Rolling").playing)
	await wait_physics_frames(3)
	assert_true(gate.is_open())


func test_a_failure_before_the_answer_leaves_it_shut() -> void:
	await wait_physics_frames(3)
	QuestState.report_failure(&"hits")
	var result: WalkResult = await walk(WORKING, BEFORE, [WalkStep.to(BEHIND)])
	assert_false(result.is_ok())
	assert_gt(result.position.z, GATE_Z + NEAREST_M, result.describe())


## The start of the level forgets all facts.
func test_a_new_start_shuts_it_but_never_on_her() -> void:
	await wait_physics_frames(3)
	QuestState.learn(FACT)
	assert_true((await walk(WORKING, BEFORE, [
		WalkStep.wait_until(gate.is_open, 10.0), WalkStep.to(Vector3(0.0, QUAY_Y, GATE_Z)).near(0.1)])).is_ok())
	QuestState.start_level(Transform3D(Basis.IDENTITY, START))
	await wait_physics_frames(10)
	assert_true(gate.is_open(), "she stands in it")
	player.place_at(START)
	await wait_physics_frames(5)
	assert_false(gate.is_open())
	var result: WalkResult = await walk(WORKING, BEFORE, [WalkStep.to(BEHIND)])
	assert_false(result.is_ok(), "shut again")
	assert_gt(result.position.z, GATE_Z + NEAREST_M, result.describe())


## With her body in every water state: over the deck, beside it, under it, and on the surface of
## a surge. "Up" and "aside" are the places from which she tries.
func test_nobody_gets_past_the_shut_gate() -> void:
	var ways: Dictionary[WaterSystem.State, Array] = {
		DROUGHT: [Vector3(-2.7, BED_Y, 30.5), Vector3(-1.5, BED_Y, 30.5), Vector3(1.5, BED_Y, 30.5), Vector3(2.7, BED_Y, 30.5)],
		WORKING: [Vector3(-2.7, -1.2, 30.5), Vector3(-1.5, -1.2, 30.5), Vector3(1.5, -1.2, 32.5), Vector3(2.7, -1.2, 32.5)],
		SURGE: [Vector3(-2.7, AFLOAT_Y, 30.5), Vector3(-1.4, AFLOAT_Y, 30.5), Vector3(-0.5, AFLOAT_Y, 30.5),
			Vector3(0.0, AFLOAT_Y, 30.5), Vector3(0.5, AFLOAT_Y, 30.5), Vector3(1.4, AFLOAT_Y, 30.5), Vector3(2.7, AFLOAT_Y, 30.5)],
	}
	var nearest: float = INF
	for state: WaterSystem.State in STATES:
		var tries: Array[Array] = []
		for from: Vector3 in ways[state]:
			tries.append([from, WalkStep.run_to(Vector3(from.x, from.y, 27.5)).at_any_height()])
		if state == DROUGHT:
			# Under the deck, where the grate is.
			for x: float in [-0.35, 0.0, 0.35]:
				tries.append([Vector3(1.6, BED_Y, 30.5), WalkStep.crouch_to(Vector3(x, BED_Y, 30.2)), WalkStep.crouch_to(Vector3(x, BED_Y, 27.5))])
		if state != SURGE:
			for x: float in [-0.95, -0.65, -0.3, 0.0, 0.3, 0.65, 0.95]:
				tries.append([Vector3(x, QUAY_Y, 30.5), WalkStep.run_to(Vector3(x, QUAY_Y, 27.5))])
				tries.append([Vector3(x, QUAY_Y, 30.5), WalkStep.crouch_to(Vector3(x, QUAY_Y, 27.5))])
			# From the end of the rail, where the deck has no edge to hold on to, along the wall.
			tries.append([Vector3(-0.8, QUAY_Y, 29.6), WalkStep.run_to(Vector3(-2.4, QUAY_Y, 28.4))])
			tries.append([Vector3(2.0, QUAY_Y, 30.2), WalkStep.run_to(Vector3(2.8, QUAY_Y, 28.0))])
		for attempt: Array in tries:
			var route: Array[WalkStep] = []
			route.assign(attempt.slice(1))
			var result: WalkResult = await walk(state, attempt[0] as Vector3, route)
			var title: String = "%s, from %.2v: %s" % [WaterSystem.State.keys()[state], attempt[0], result.describe()]
			assert_eq(result.failed_step, route.size() - 1, title)
			assert_gt(result.position.z, GATE_Z + NEAREST_M, title)
			nearest = minf(nearest, result.position.z - GATE_Z)
	gut.p("she came as near as %.2f m to the middle of the wall" % nearest)
	assert_lt(nearest, 0.5, "she did press against it")


## She pushes against the wall all the time while the water rises from the bed to the ceiling,
## and while it falls. She needs no air here, so that nothing brings her back to the start.
func test_nobody_is_washed_past_the_shut_gate() -> void:
	(player.get_node("Condition") as PlayerCondition).free()
	await push_during(DROUGHT, SURGE, Vector3(-2.2, BED_Y, 32.0))
	await push_during(DROUGHT, SURGE, Vector3(0.0, QUAY_Y, 32.0))
	await push_during(DROUGHT, SURGE, Vector3(2.2, BED_Y, 32.0))
	await push_during(SURGE, DROUGHT, Vector3(0.0, AFLOAT_Y, 32.0))


func push_during(from: WaterSystem.State, to: WaterSystem.State, start: Vector3) -> void:
	WaterSystem.set_state_immediately(from)
	player.place_at(start)
	WaterSystem.request_state(to)
	var farthest: float = INF
	while WaterSystem.is_moving():
		# Each of these ends when she has come no farther for three seconds.
		var result: WalkResult = await walker.walk([WalkStep.run_to(Vector3(start.x, 0.0, 27.5)).at_any_height()])
		farthest = minf(farthest, result.position.z)
	assert_between(farthest, GATE_Z + NEAREST_M, GATE_Z + 0.5, "from %.1v, %s to %s" % [
		start, WaterSystem.State.keys()[from], WaterSystem.State.keys()[to]])


## A rule of the project: a water change never traps her. She stays before the shut gate until the
## water covers her eyes or stands still, and only then goes back up the tunnel.
func test_a_surge_leaves_the_way_back_up_the_tunnel_open() -> void:
	var in_the_water: float = -BALANCE.swim_from_m
	for start: Array in [
		[DROUGHT, Vector3(0.0, QUAY_Y, 29.5)], [DROUGHT, Vector3(-2.2, BED_Y, 30.0)],
		[WORKING, Vector3(2.1, QUAY_Y, 30.2)], [WORKING, Vector3(2.2, in_the_water, 33.0)],
	]:
		WaterSystem.set_state_immediately(start[0] as WaterSystem.State)
		player.place_at(start[1] as Vector3)
		WaterSystem.request_state(SURGE)
		var result: WalkResult = await walker.walk([
			WalkStep.wait_until(func() -> bool: return player.is_under_water() or not WaterSystem.is_moving()),
			WalkStep.to(Vector3(0.0, 0.0, 35.5)).at_any_height(),
			WalkStep.run_to(Vector3(0.0, 2.7, 85.0))])
		var title: String = "from %.1v: %s" % [start[1], result.describe()]
		assert_true(result.is_ok(), title)
		assert_gt(player.global_position.y, WaterSystem.level_of(SURGE), title)
		assert_lt(result.under_water_s, BALANCE.air_s, title)


func test_the_keys_for_the_zones_answer_the_guard_from_zone_3_on() -> void:
	add_child_autofree(KEYS.instantiate())
	for number: int in range(1, 8):
		QuestState.start_level(Transform3D(Basis.IDENTITY, START))
		await wait_physics_frames(3)
		assert_false(gate.is_open(), "shut before the jump to zone %d" % number)
		var event: InputEventKey = InputEventKey.new()
		event.physical_keycode = (KEY_0 + number) as Key
		event.shift_pressed = true
		event.pressed = true
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		assert_eq(QuestState.knows(FACT), number > 2, "zone %d" % number)
	var result: WalkResult = await walk(WORKING, END_BRIDGE, [
		WalkStep.wait_until(gate.is_open, 10.0), WalkStep.to(BEHIND), WalkStep.to(BEFORE)])
	assert_true(result.is_ok(), "from the hall back into the tunnel: " + result.describe())


# The guard's places


func test_the_guard_has_room_and_leaves_the_way_free() -> void:
	var markers: Node = level.get_node("GuardFootbridge/Markers")
	var place: Marker3D = markers.get_node("GuardPlace")
	var in_a_surge: Marker3D = markers.get_node("GuardPlaceSurge")
	await wait_physics_frames(2)
	for marker: Marker3D in [place, in_a_surge]:
		assert_almost_eq(floor_below(marker.global_position), marker.global_position.y, 0.02, "%s is on the floor" % marker.name)
		assert_true(has_room(marker.global_position, 0.5), "%s: one metre of room" % marker.name)
	assert_gt(place.global_position.y, WaterSystem.level_of(WORKING) + 0.2)
	assert_gt(in_a_surge.global_position.y, WaterSystem.level_of(SURGE) + 0.2, "dry in a surge")
	assert_gt((-place.global_basis.z).dot(Vector3.BACK), 0.9, "he looks at who comes down the tunnel")
	assert_gt((-in_a_surge.global_basis.z).dot(Vector3.FORWARD), 0.9, "he looks down at the water")
	assert_between(place.global_position.z, GATE_Z + 0.5, 31.0, "before the gate")
	# People of 0.6 m, and the way of her body beside them.
	var body: float = 2.0 * BALANCE.body_radius_m
	assert_gt(place.global_position.x - body, 0.8, "beside the deck, not on the way to the gate")
	assert_gt(in_a_surge.global_position.x - body - -2.0, 0.9 + body, "room to pass on the other side")


# The marks


## The guard's talk names colours, and the paint has them: one mark for each answer. The mark of
## the state in which the level begins has the colour of the right one.
func test_the_colours_of_the_marks_fit_the_answers_of_the_guard() -> void:
	var looks: Dictionary[String, Callable] = {
		"Біла": func(color: Color) -> bool: return color.s < 0.1 and color.v > 0.8,
		"Помаранчева": func(color: Color) -> bool: return color.s > 0.8 and color.h > 0.03 and color.h < 0.11,
		"Синя": func(color: Color) -> bool: return color.s > 0.6 and color.h > 0.55 and color.h < 0.68,
	}
	for id: StringName in [&"guard_question", &"guard_question_again"]:
		var talk: Talks.Talk = Talks.find(id)
		assert_eq(talk.answers.size(), WaterMarks.COLORS.size(), "%s: an answer for every mark" % id)
		for answer: Talks.Answer in talk.answers:
			assert_has(looks, answer.text)
			var marks: Array[WaterSystem.State] = []
			for state: WaterSystem.State in STATES:
				if looks[answer.text].call(WaterMarks.COLORS[state]):
					marks.append(state)
			assert_eq(marks.size(), 1, "one mark is %s" % answer.text)
			assert_eq(opens_the_gate(answer), WORKING in marks, "%s: %s" % [id, answer.text])


## Read from the paint itself: the line of each colour goes across the shaft at the level of its
## water state, and only today's has the word above it.
func test_each_mark_is_painted_at_the_height_of_its_water() -> void:
	for state: WaterSystem.State in STATES:
		var level_y: float = WaterSystem.level_of(state)
		var left: float = INF
		var right: float = -INF
		var above: int = 0
		for point: Vector3 in paint_of(state):
			if absf(point.y - level_y) < 0.06:
				left = minf(left, point.z)
				right = maxf(right, point.z)
			elif point.y > level_y and point.y < level_y + 0.35:
				above += 1
			elif state != SURGE:
				# White is also the scale beside the marks.
				assert_between(point.y, level_y - 0.5, level_y + 0.35, "%s paint elsewhere" % WaterSystem.State.keys()[state])
		assert_gt(right - left, 1.0, "%s: across the shaft" % WaterSystem.State.keys()[state])
		assert_gt(above, 50, "%s: with letters" % WaterSystem.State.keys()[state])
	assert_eq(WaterMarks.LABELS[WORKING], "СЬОГОДНІ")
	for word: String in WaterMarks.LABELS.values():
		for letter: String in word:
			assert_has(WallBrush.GLYPHS, letter)


## The word of today's mark is seen, and lit by her lamp, from the middle of the tunnel and from
## 3 m away. The highest mark is seen from there too.
func test_the_mark_of_today_can_be_read_from_the_tunnel() -> void:
	var word: PackedVector3Array = []
	for point: Vector3 in paint_of(WORKING):
		if point.y > 0.15:
			word.append(point)
	var line: PackedVector3Array = []
	for point: Vector3 in paint_of(SURGE):
		if point.y > WaterSystem.level_of(SURGE) - 0.05:
			line.append(point)
	assert_gt(word.size(), 50)
	var letters: Vector2 = Vector2(INF, -INF)
	for point: Vector3 in word:
		letters = Vector2(minf(letters.x, point.y), maxf(letters.y, point.y))
	assert_gt(letters.y - letters.x, 0.12, "the letters are high enough for 3 m")
	for x: float in [-0.45, 0.0, 0.5]:
		for z: float in [SHAFT_Z - 0.4, SHAFT_Z, SHAFT_Z + 0.4]:
			var feet: Vector3 = Vector3(x, 0.0, z)
			feet.y = floor_below(Vector3(x, 1.5, z))
			player.place_at(feet)
			var mark: Vector3 = Vector3(2.55, 0.25, SHAFT_Z)
			var way: Vector3 = mark - player.get_eyes()
			player.turn_to(atan2(-way.x, -way.z), atan2(way.y, Vector2(way.x, way.z).length()))
			await wait_physics_frames(2)
			var light: Vector3 = (player.get_node("Camera/Lamp/Light") as Node3D).global_position
			assert_gt(share_seen(player.get_eyes(), word), 0.95, "the word from %.2v" % feet)
			assert_gt(share_seen(light, word), 0.95, "the light of her lamp from %.2v" % feet)
			assert_gt(share_seen(player.get_eyes(), line), 0.95, "the highest mark from %.2v" % feet)


## The guard asks again only when she has been near this node. She comes near it on the straight
## way through the tunnel, but not at his place.
func test_the_place_before_the_marks_is_where_she_looks_at_them() -> void:
	var nodes: Array[Node] = get_tree().get_nodes_in_group(MARKS_GROUP)
	assert_eq(nodes.size(), 1)
	var marks: Vector3 = (nodes[0] as Node3D).global_position
	var feet: Vector3 = Vector3(0.0, floor_below(Vector3(0.0, 1.5, SHAFT_Z)), SHAFT_Z)
	player.place_at(feet)
	await wait_physics_frames(2)
	assert_almost_eq(marks.y, player.get_eyes().y, 0.3, "at the height of her eyes")
	assert_lt(marks.distance_to(feet), SEEN_FROM_M)
	assert_lt(marks.distance_to(player.get_eyes()), SEEN_FROM_M)
	assert_gt(share_seen(player.get_eyes(), [marks]), 0.5, "nothing is between")
	var guard: Vector3 = (level.get_node("GuardFootbridge/Markers/GuardPlace") as Marker3D).global_position
	assert_gt(marks.distance_to(guard), SEEN_FROM_M + BALANCE.talk_ends_at_m, "a few steps from the guard")


## The renderer lights a mesh with at most 8 omni lights, by boxes. One place stays free for the
## lantern of the guard.
func test_the_marks_and_the_gate_get_all_lamps_that_reach_them() -> void:
	await wait_physics_frames(2)
	var views: Array[Node] = gate.find_children("*", "MeshInstance3D", true, false)
	views.append_array(level.find_children("*", "WaterMarks", true, false)[0].find_children("*", "MeshInstance3D", true, false))
	assert_gt(views.size(), 4)
	for view: MeshInstance3D in views:
		var box: AABB = view.global_transform * view.get_aabb()
		assert_true(box.has_volume(), "%s has a mesh" % view.get_path())
		var lamps: PackedStringArray = []
		for lamp: OmniLight3D in level.find_children("*", "OmniLight3D", true, false):
			if AABB(lamp.global_position, Vector3.ZERO).grow(lamp.omni_range).intersects(box):
				lamps.append(lamp.name)
		assert_lt(lamps.size(), 8, "%s: %s" % [view.get_path(), lamps])


# The whole arrival


## The guard is left out: a wrong answer teaches her nothing, and the right one the fact.
func test_the_way_from_the_start_to_the_marks_and_through_the_gate() -> void:
	var marks: Node3D = get_tree().get_first_node_in_group(MARKS_GROUP)
	var result: WalkResult = await walk(WORKING, START, [
		WalkStep.to(Vector3(0.0, QUAY_Y, 36.0)), WalkStep.to(BEFORE), WalkStep.to(BEHIND).named("through the shut gate")])
	assert_eq(result.failed_step, 2, result.describe())
	result = await walker.walk(back_to_the_marks())
	assert_true(result.is_ok(), result.describe())
	assert_lt(player.global_position.distance_to(marks.global_position), SEEN_FROM_M)
	assert_eq(QuestState.get_stage(), 1)
	result = await walker.walk([WalkStep.to(BEFORE)])
	QuestState.learn(FACT)
	result = await walker.walk([WalkStep.wait_until(gate.is_open, 10.0), WalkStep.to(BEHIND), WalkStep.to(END_BRIDGE)])
	assert_true(result.is_ok(), result.describe())
	assert_eq(QuestState.get_stage(), 2, "the checkpoint behind the gate")


## Criterion 3.9 as she plays it, with the guard himself: he stops her, she says a wrong colour,
## he sends her to the marks and does not ask before she has been there, she comes back with the
## right one, and he opens.
func test_the_arrival_with_the_guard() -> void:
	var result: WalkResult = await walk(WORKING, START, [
		WalkStep.to(Vector3(0.0, QUAY_Y, 36.0)), WalkStep.to(BEFORE)])
	assert_true(result.is_ok(), result.describe())
	assert_not_null(guard_talk(), "he can be spoken to")
	assert_true(await is_asked(), "the question")
	await answer(&"guard_question", false)
	assert_true(QuestState.knows(&"guard_sent_back"))
	assert_false(QuestState.knows(FACT))
	assert_lt(player.global_position.distance_to(BEFORE), 1.0, "nobody has put her anywhere else")
	result = await walker.walk([WalkStep.to(BEHIND)])
	assert_false(result.is_ok(), "the gate is still shut")
	assert_false(await is_asked(), "he does not ask again before she has looked")
	result = await walker.walk(back_to_the_marks() + ([WalkStep.wait(1.0), WalkStep.to(BEFORE)] as Array[WalkStep]))
	assert_true(result.is_ok(), result.describe())
	assert_true(await is_asked(), "the question again")
	await answer(&"guard_question_again", true)
	result = await walker.walk([
		WalkStep.wait_until(QuestState.knows.bind(FACT), 120.0).named("hear the mission"),
		WalkStep.wait_until(gate.is_open, 10.0), WalkStep.to(BEHIND), WalkStep.to(END_BRIDGE)])
	assert_true(result.is_ok(), result.describe())
	assert_eq(QuestState.get_stage(), 2, "the checkpoint behind the gate")


## He speaks first when she comes to him, or she does with E.
func is_asked() -> bool:
	var result: WalkResult = await walker.walk([
		WalkStep.to(BEFORE), WalkStep.wait_until(VoicePlayer.is_talking, 3.0), WalkStep.wait_until(VoicePlayer.is_asking, 30.0)])
	if result.failed_step == 1:
		result = await walker.walk([WalkStep.use(guard_talk()), WalkStep.wait_until(VoicePlayer.is_asking, 30.0)])
	return result.is_ok()


## Chooses an answer that is right or wrong and hears what he says to it.
func answer(id: StringName, is_right: bool) -> void:
	var answers: Array[Talks.Answer] = Talks.find(id).answers
	for index: int in answers.size():
		if opens_the_gate(answers[index]) == is_right:
			VoicePlayer.choose(index)
			break
	var result: WalkResult = await walker.walk([WalkStep.wait(1.0),
		WalkStep.wait_until(func() -> bool: return not VoicePlayer.is_talking(), 40.0), WalkStep.wait(0.5)])
	assert_true(result.is_ok(), result.describe())


## Whether the talks that follow this answer end with the open gate.
func opens_the_gate(given: Talks.Answer) -> bool:
	var talk: Talks.Talk = Talks.find(given.then)
	while not FACT in talk.get_facts():
		if talk.leads_to == &"":
			return false
		talk = Talks.find(talk.leads_to)
	return true


## The prompt of the guard: the one for talking that is nearest to his place.
func guard_talk() -> Interactable:
	var place: Marker3D = level.get_node("GuardFootbridge/Markers/GuardPlace")
	for node: Node in get_tree().get_nodes_in_group(Interactable.GROUP):
		var thing: Interactable = node as Interactable
		if tr(thing.prompt) == "Поговорити" and thing.global_position.distance_to(place.global_position) < 3.0:
			return thing
	return null


func back_to_the_marks() -> Array[WalkStep]:
	return [WalkStep.to(Vector3(0.0, QUAY_Y, 36.0)), WalkStep.to(Vector3(0.0, 0.425, SHAFT_Z))]


# Looking and measuring


func sound(player_name: StringName) -> AudioStreamPlayer3D:
	return gate.get_node("Leaf/" + player_name) as AudioStreamPlayer3D


## The corners of the strokes in the shaft that have the colour of a mark, global. The brush
## changes the colour a little along each stroke.
func paint_of(state: WaterSystem.State) -> PackedVector3Array:
	var wanted: Color = WaterMarks.COLORS[state]
	var found: PackedVector3Array = []
	for view: MeshInstance3D in level.find_children("*", "WaterMarks", true, false)[0].find_children("*", "MeshInstance3D", true, false):
		var arrays: Array = view.mesh.surface_get_arrays(0)
		var points: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX]
		var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR]
		if view.material_override is ShaderMaterial and (view.material_override as ShaderMaterial).shader.resource_path.contains("masonry"):
			continue
		for index: int in points.size():
			var color: Color = colors[index].linear_to_srgb()
			var place: Vector3 = view.global_transform * points[index]
			var is_same: bool = absf(color.r - wanted.r) + absf(color.g - wanted.g) + absf(color.b - wanted.b) < 0.33
			if place.x > 2.0 and is_same:
				found.append(place)
	return found


## How many of the places are in sight from a point, from 0 to 1.
func share_seen(from: Vector3, places: PackedVector3Array) -> float:
	var space: PhysicsDirectSpaceState3D = level.get_world_3d().direct_space_state
	var seen: int = 0
	for place: Vector3 in places:
		# The paint lies on a wall, so the ray ends just before it.
		var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, place.move_toward(from, 0.02), 3)
		seen += int(space.intersect_ray(ray).is_empty())
	return float(seen) / places.size()


func floor_below(place: Vector3) -> float:
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(place + Vector3.UP * 0.5, place + Vector3.DOWN * 3.0, 3)
	var hit: Dictionary = level.get_world_3d().direct_space_state.intersect_ray(ray)
	return -100.0 if hit.is_empty() else (hit["position"] as Vector3).y


## Whether an upright body of this radius fits there.
func has_room(feet: Vector3, radius: float) -> bool:
	var shape: CylinderShape3D = CylinderShape3D.new()
	shape.radius = radius
	shape.height = 1.7
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = Transform3D(Basis.IDENTITY, feet + Vector3.UP * (0.05 + 0.85))
	query.collision_mask = 3
	return level.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()
