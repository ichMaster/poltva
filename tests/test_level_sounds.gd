extends LevelWalkTest
## LevelSounds in the real level: what moves or is used there is heard where it is and for as long
## as it moves, and what is put somewhere at once is not heard at all.
##
## A player of LevelSounds gets its stream when it plays, so the stream tells what was heard last.

const AT_THE_GATES: Vector3 = Vector3(5.2, PLATFORM_Y, -84.0)
const LOFT_END: Vector3 = Vector3(-6.6, PLATFORM_Y, -94.85)
## Past the end of the gangway.
const PLATFORM_END: Vector3 = Vector3(3.8, PLATFORM_Y, -94.85)
const CONTROLS: String = "SluiceHall/Props/Controls/"
const GATES: String = "SluiceHall/Props/Gates/"

var sounds: LevelSounds


func before_each() -> void:
	super()
	# The people of the story would use doors and speak in the middle of a test.
	level.get_node("Story").free()
	sounds = level.get_node("LevelSounds") as LevelSounds
	_forget()


func after_each() -> void:
	QuestState.start_level(Transform3D.IDENTITY)
	super()


func test_there_is_a_file_for_every_sound() -> void:
	for name: StringName in LevelSounds.NAMES:
		assert_not_null(Sounds.of(name), name)


# The gates


func test_the_gates_are_heard_while_their_leaves_move() -> void:
	player.place_at(AT_THE_GATES)
	var wheel: Interactable = level.get_node(CONTROLS + "ControlSurge/Interactable")
	var leaf: Node3D = level.get_node(GATES + "LeafSurge")
	wheel.use(player)
	_assert_heard("GateWheel", &"gate_wheel", wheel.global_position)
	_assert_heard("GatesRun", &"gate_run", (level.get_node(GATES + "GearWorking") as Node3D).global_position)
	await _let_pass(BALANCE.gate_move_s - 0.5)
	assert_true(_player("GatesRun").playing, "the leaves still move")
	assert_false(_is_heard("GatesStop"))
	var before_y: float = leaf.global_position.y
	await _let_pass(1.0)
	assert_gt(leaf.global_position.y, before_y, "it has moved until now")
	before_y = leaf.global_position.y
	_assert_heard("GatesStop", &"gate_stop", (level.get_node(GATES + "LeafWorking") as Node3D).global_position, 1.0)
	assert_false(_player("GatesRun").playing)
	await _let_pass(0.5)
	assert_eq(leaf.global_position.y, before_y, "it has arrived")


func test_after_the_crack_the_gates_have_the_sounds_of_the_story() -> void:
	QuestState.begin_stage(QuestState.LAST_STAGE)
	assert_true(WaterSystem.is_moving())
	(level.get_node(CONTROLS + "ControlWorking/Interactable") as Interactable).use(player)
	assert_eq(QuestState.get_choice(), QuestState.SILENCE)
	await _let_pass(0.5)
	for title: String in ["GateWheel", "GatesRun", "GatesStop"]:
		assert_false(_is_heard(title), title)


# The lowest tier


func test_the_winches_are_heard_while_the_tier_moves_and_the_lids_when_they_fall() -> void:
	var tier: Node3D = get_tree().get_first_node_in_group(LevelSounds.TIER_BODY_GROUP)
	player.place_at(Vector3(5.0, MIDDLE_TIER_Y, 6.0))
	WaterSystem.request_state(SURGE)
	await _let_pass(0.3)
	assert_gt(tier.position.y, 0.0)
	_assert_all_winch(true)
	_assert_heard("Tier", &"tier_lifts")
	assert_false(_are_lids_heard(&"lid_shut"), "they are still falling")
	await _let_pass(sounds.lid_falls_s)
	assert_true(_are_lids_heard(&"lid_shut"))
	await _wait_until(func() -> bool: return is_equal_approx(tier.position.y, BALANCE.lowest_tier_lift_m))
	await _let_pass(0.1)
	_assert_all_winch(false)
	_assert_heard("Tier", &"tier_lifts")

	_forget()
	WaterSystem.request_state(WORKING)
	await _wait_until(func() -> bool: return tier.position.y < 0.5 * BALANCE.lowest_tier_lift_m)
	_assert_all_winch(true)
	assert_false(_is_heard("Tier"), "nothing is heard of it before it lands")
	assert_false(_are_lids_heard(&"lid_open"))
	await _wait_until(func() -> bool: return tier.position.y == 0.0)
	await _let_pass(0.1)
	_assert_all_winch(false)
	_assert_heard("Tier", &"tier_land")
	assert_true(_are_lids_heard(&"lid_open"))


func test_a_winch_turns_faster_with_the_tier() -> void:
	var winch: AudioStreamPlayer3D = _player("Winches/Winch1")
	WaterSystem.request_state(SURGE)
	await _let_pass(0.5)
	var slow: Vector2 = Vector2(winch.volume_db, winch.pitch_scale)
	await _let_pass(BALANCE.lowest_tier_lift_s * 0.5)
	assert_gt(winch.volume_db, slow.x + 3.0)
	assert_gt(winch.pitch_scale, slow.y * 1.1)


func test_every_winch_is_heard_at_its_rope() -> void:
	var ropes: Array[Node] = level.find_children("WinchRope_*", "MeshInstance3D", true, false)
	var winches: Array[Node] = sounds.get_node("Winches").get_children()
	assert_eq(winches.size(), ropes.size())
	for winch: AudioStreamPlayer3D in winches:
		var nearest: float = INF
		for rope: MeshInstance3D in ropes:
			nearest = minf(nearest, plan_distance(rope.global_transform * rope.get_aabb().get_center(), winch.global_position))
		assert_lt(nearest, 1.2, winch.name)


# Whatever moves at once


func test_what_is_put_somewhere_at_once_is_not_heard() -> void:
	WaterSystem.request_state(SURGE)
	_call_to(1).use(player)
	await _let_pass(2.0)
	WaterSystem.set_state_immediately(SURGE)
	await _let_pass(0.1)
	for node: AudioStreamPlayer3D in _players():
		if node.stream in [Sounds.of(&"gate_run"), Sounds.of(&"winch"), Sounds.of(&"ferry_run")]:
			assert_false(node.playing, "%s stops with the water" % node.name)
	_forget()
	for state: WaterSystem.State in [WORKING, DROUGHT, SURGE, WORKING]:
		WaterSystem.set_state_immediately(state)
		await _let_pass(1.5)
		_assert_silence("water state %d" % state)


func test_a_checkpoint_ends_what_was_heard() -> void:
	WaterSystem.request_state(SURGE)
	await _let_pass(2.0)
	assert_true(_player("GatesRun").playing)
	QuestState.checkpoint_restored.emit(1, Transform3D(Basis.IDENTITY, AT_THE_GATES))
	assert_false(_player("GatesRun").playing)


# The ferry and the door


func test_the_ferry_is_heard_on_its_way() -> void:
	var ferry: Ferry = level.find_children("*", "Ferry", true, false)[0]
	var hull: Node3D = ferry.get_node("Hull")
	_call_to(1).use(player)
	assert_true(ferry.is_crossing())
	_assert_heard("Ferry", &"ferry_start", hull.global_position, 1.5)
	await _let_pass(0.5 * BALANCE.ferry_crossing_s)
	_assert_heard("FerryRun", &"ferry_run", hull.global_position, 1.5)
	assert_gt(_player("FerryRun").volume_db, -1.0)
	await _wait_until(func() -> bool: return not ferry.is_crossing())
	await _let_pass(0.1)
	assert_false(_player("FerryRun").playing)
	_assert_heard("Ferry", &"ferry_land", hull.global_position, 1.5)


func test_the_door_of_the_walkway_is_heard_when_it_is_opened() -> void:
	var door: OneWayDoor = level.find_child("DoorToHall", true, false)
	(door.get_node("Leaf/OpenFromInside") as Interactable).use(player)
	_assert_heard("Door", &"door_open", door.global_position + Vector3.UP, 1.0)


# Under the player


func test_the_gangway_creaks_only_while_she_walks_on_it() -> void:
	player.place_at(LOFT_END)
	await _let_pass(1.5)
	assert_false(_is_heard("UnderPlayer"), "she stands")
	await _go([WalkStep.to(PLATFORM_END)])
	_assert_heard("UnderPlayer", &"gangway_creak")
	_forget()
	await _go([WalkStep.to(PLATFORM_END + Vector3.RIGHT * 1.4), WalkStep.to(AT_THE_GATES)])
	assert_false(_is_heard("UnderPlayer"), "on stone")


func test_the_hole_is_heard_when_she_crawls_through() -> void:
	WaterSystem.set_state_immediately(DROUGHT)
	player.place_at(Vector3(0.0, BED_Y, -25.0))
	await _let_pass(0.5)
	assert_false(_is_heard("UnderPlayer"), "before the hole")
	await _go([WalkStep.crouch_to(Vector3(0.0, BED_Y, -28.2))])
	_assert_heard("UnderPlayer", &"crawl")
	var shape: CollisionShape3D = sounds.get_node("Hole/Shape")
	var holes: int = 0
	for link: RouteLink in get_tree().get_nodes_in_group(RouteLink.GROUP):
		if link.kind == RouteLink.Kind.CRAWL:
			holes += 1
			var middle: Vector3 = (link.get_from() + link.get_to()) * 0.5 + Vector3.UP * 0.5
			var inside: AABB = AABB(-(shape.shape as BoxShape3D).size * 0.5, (shape.shape as BoxShape3D).size)
			assert_true(inside.has_point(shape.global_transform.affine_inverse() * middle), "%.1v" % middle)
	assert_eq(holes, 1, "holes in the level")


# The lamps


func test_lamps_crackle_when_they_fail_and_not_before() -> void:
	player.place_at(Vector3(5.0, MIDDLE_TIER_Y, 2.0))
	WaterSystem.request_state(SURGE)
	await _wait_until(func() -> bool: return not WaterSystem.is_moving())
	await _let_pass(BALANCE.surge_bright_s - 0.5)
	for index: int in 3:
		assert_false(_is_heard("Lamps/Lamp%d" % (index + 1)), "all lamps burn")
	await _let_pass(BALANCE.surge_failing_s + 1.0)
	var heard: int = 0
	for index: int in 3:
		var voice: AudioStreamPlayer3D = _player("Lamps/Lamp%d" % (index + 1))
		if voice.stream == null:
			continue
		heard += 1
		assert_has([Sounds.of(&"lamp_crackle"), Sounds.of(&"lamp_out")], voice.stream)
		var nearest: float = INF
		for lamp: OmniLight3D in get_tree().get_nodes_in_group(LevelSounds.LAMP_GROUP):
			nearest = minf(nearest, lamp.global_position.distance_to(voice.global_position))
		assert_lt(nearest, 0.05, "at a lamp")
	assert_gt(heard, 0)


func test_a_lamp_of_another_zone_is_heard_failing_too() -> void:
	var lamp: OmniLight3D = level.get_node("UpperWalkway/Lights/LedgeLamp1")
	player.place_at(Vector3(2.7, lamp.global_position.y - 2.4, lamp.global_position.z))
	WaterSystem.request_state(SURGE)
	await _wait_until(func() -> bool: return not WaterSystem.is_moving())
	var heard: Array[AudioStream] = []
	var places: Array[Vector3] = []
	var listen: Callable = _collect_lamp_sounds.bind(heard, places)
	get_tree().physics_frame.connect(listen)
	await _let_pass(BALANCE.surge_bright_s - 0.5)
	assert_eq(heard.size(), 0, "all lamps burn")
	await _let_pass(BALANCE.surge_failing_s + 1.0)
	get_tree().physics_frame.disconnect(listen)
	assert_false(lamp.visible, "it has failed")
	var of_this_lamp: Array[AudioStream] = []
	for index: int in heard.size():
		if places[index].distance_to(lamp.global_position) < 0.05:
			of_this_lamp.append(heard[index])
	assert_has(of_this_lamp, Sounds.of(&"lamp_crackle"), "it stutters")
	assert_eq(of_this_lamp.count(Sounds.of(&"lamp_out")), 1, "it goes out once")


## Called in every physics step. Notes each sound of a lamp and frees its player at once. Otherwise
## a player is busy until the audio thread has finished the sound, in real time, while the steps go
## many times faster: when the lamp of this test fails, all three players can still be busy.
func _collect_lamp_sounds(heard: Array[AudioStream], places: Array[Vector3]) -> void:
	for voice: AudioStreamPlayer3D in sounds.get_node("Lamps").get_children():
		if voice.stream != null:
			heard.append(voice.stream)
			places.append(voice.global_position)
			voice.stop()
			voice.stream = null


# What the tests share


func _player(path: String) -> AudioStreamPlayer3D:
	return sounds.get_node(path) as AudioStreamPlayer3D


func _players() -> Array[Node]:
	return sounds.find_children("*", "AudioStreamPlayer3D", true, false)


func _forget() -> void:
	for node: AudioStreamPlayer3D in _players():
		node.stream = null


func _is_heard(path: String) -> bool:
	return _player(path).stream != null


func _assert_heard(path: String, name: StringName, place: Vector3 = Vector3.INF, within_m: float = 0.7) -> void:
	assert_eq(_player(path).stream, Sounds.of(name), "%s plays %s" % [path, name])
	if place.is_finite():
		assert_lt(_player(path).global_position.distance_to(place), within_m, "%s, where it is" % path)


func _assert_all_winch(wind: bool) -> void:
	for winch: AudioStreamPlayer3D in sounds.get_node("Winches").get_children():
		assert_eq(winch.playing, wind, winch.name)


func _assert_silence(when: String) -> void:
	for node: AudioStreamPlayer3D in _players():
		assert_null(node.stream, "%s, %s" % [node.name, when])


## Whether each lid of the level has a player with this sound at its place.
func _are_lids_heard(name: StringName) -> bool:
	var lids: Array[Node] = get_tree().get_nodes_in_group(StairLid.GROUP).filter(
		func(node: Node) -> bool: return node is StairLid)
	assert_eq(lids.size(), 3)
	return lids.all(func(lid: StairLid) -> bool:
		return _players().any(func(node: AudioStreamPlayer3D) -> bool:
			return node.stream == Sounds.of(name) and node.global_position.distance_to(lid.global_position) < 0.1))


## Seen from above.
func plan_distance(one: Vector3, other: Vector3) -> float:
	return Vector2(one.x, one.z).distance_to(Vector2(other.x, other.z))


func _call_to(berth: int) -> Interactable:
	var ferry: Node = level.find_children("*", "Ferry", true, false)[0]
	return ferry.get_node(["CallToFirstBerth", "CallToSecondBerth"][berth] as String) as Interactable


func _let_pass(seconds: float) -> void:
	await walker.walk([WalkStep.wait(seconds)])


func _go(route: Array[WalkStep]) -> void:
	var result: WalkResult = await walker.walk(route)
	assert_true(result.is_ok(), result.describe())


func _wait_until(condition: Callable) -> void:
	await _go([WalkStep.wait_until(condition)])
