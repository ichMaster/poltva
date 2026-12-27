extends LevelWalkTest
## What Myroslava says to herself, in the real level: that nobody has to wait for it, and which of
## its places the level still lacks.

var _clock: WalkClock = WalkClock.new()
var _asides: Asides
var _said: Array[StringName] = []
## How far the nearest enemy was when each line began.
var _nearest_m: Array[float] = []


func before_each() -> void:
	_clock.speed_up()
	_said.clear()
	_nearest_m.clear()
	VoicePlayer.line_began.connect(_on_line_began)
	super()
	_asides = level.find_child("Asides", true, false)


func after_each() -> void:
	_clock.restore()
	VoicePlayer.line_began.disconnect(_on_line_began)
	VoicePlayer.break_off()
	VoicePlayer.break_off_rumour()
	super()


func has_enemies() -> bool:
	return true


func has_passed_the_guard() -> bool:
	return false


func _on_line_began(id: StringName) -> void:
	if String(id).begins_with(Asides.PREFIX):
		_said.append(id)
		gut.p("%s at %.1v" % [id, player.global_position])
		_nearest_m.append(_nearest_enemy_m())


func _nearest_enemy_m() -> float:
	var nearest_m: float = INF
	for node: Node in get_tree().get_nodes_in_group(Enemy.GROUP):
		if not (node as Enemy).is_dead():
			nearest_m = minf(nearest_m, (node as Enemy).global_position.distance_to(player.global_position))
	return nearest_m


## Lists what other parts of the level have to bring before every line can be heard. It passes when
## nothing is missing.
func test_the_places_that_the_level_still_lacks() -> void:
	var missing: PackedStringArray = []
	for what: StringName in _asides.get_missing_places():
		missing.append("\"%s\": a node whose name begins with %s" % [what, Asides.PLACES[what]])
	var feelers: Array[Vector3] = []
	for enemy: Node in get_tree().get_nodes_in_group(Enemy.GROUP):
		if enemy is Feeler and Zone.number_at(get_tree(), (enemy as Feeler).global_position + Vector3.UP * 3.0) == Asides.SLUICE:
			feelers.append((enemy as Feeler).global_position)
	if feelers.is_empty():
		missing.append("\"pool\": a feeler in zone 6")
	if not feelers.any(func(at: Vector3) -> bool: return feelers.filter(func(other: Vector3) -> bool:
			return other.distance_to(at) < _asides.swarm_within_m).size() >= _asides.swarm_from):
		missing.append("\"swarm\": %d feelers within %.0f m in zone 6" % [_asides.swarm_from, _asides.swarm_within_m])
	if missing.is_empty():
		pass_test("every moment has its place")
	else:
		pending("still missing: " + "; ".join(missing))


## She speaks in the tunnel by herself, and E begins the talk with the guard while she still does.
func test_no_talk_waits_for_her() -> void:
	player.place_at(START)
	var result: WalkResult = await walker.walk([WalkStep.wait(45.0)] as Array[WalkStep])
	assert_true(result.is_ok(), result.describe())
	assert_gt(_said.size(), 0, "she says something in the tunnel")
	var guard: Character = null
	for character: Character in get_tree().get_nodes_in_group(Character.GROUP):
		guard = character if character.who == &"guard" else guard
	player.place_at(guard.global_position + Vector3(0.0, 0.0, 1.6))
	await _run_for(1.0)
	while NoiseBus.is_masked():
		await _run_for(0.1)
	VoicePlayer.break_off()
	VoicePlayer.break_off_rumour()
	assert_true(VoicePlayer.play_rumour(&"myroslava_aside_idle_01", player))
	assert_false(VoicePlayer.is_talking())
	await _run_for(0.1)
	assert_true(guard.can_talk(), "she can talk to the guard while she speaks")
	guard.begin_talk(player)
	await _run_for(0.1)
	assert_true(guard.is_talking())
	assert_true(VoicePlayer.is_talking())


## On the search for Ostap she wades toward the sluice at the far end of the settling chamber. In the light of
## her lamp she reads what stands on it. In the long tunnel she reads the mark, and at its end she runs up to
## the brickwork. Nobody is in her way.
func test_what_she_reads_in_the_old_waterworks() -> void:
	for enemy: Node in get_tree().get_nodes_in_group(Enemy.GROUP):
		enemy.free()
	WaterSystem.set_state_immediately(DROUGHT)
	for line: StringName in [&"myroslava_aside_wade_01", &"myroslava_aside_idle_01"]:
		QuestState.hear(line)
	QuestState.set_checkpoint(4, Transform3D(Basis.IDENTITY, Vector3(-24.0, 0.3, -82.0)))
	player.place_at(Vector3(-24.0, 0.3, -82.0))
	var to_gate: WalkResult = await walker.walk(through_settling().slice(0, -1))
	assert_true(to_gate.is_ok(), to_gate.describe())
	assert_has(_said, &"myroslava_aside_gate_01")
	await _let_the_bell_ring()
	(player.get_node("Camera/Lamp") as PlayerLamp).set_switched_on(true)
	_said.clear()
	assert_true((await walk(DROUGHT, Vector3(-24.0, 0.3, -82.0), through_settling().slice(0, -1))).is_ok())
	await _run_for(20.0)
	assert_eq(_said, Asides.make_moments().filter(func(one: Asides.Moment) -> bool: return one.name == &"sluice")[0].lines)
	await _let_the_bell_ring()
	_said.clear()
	var route: Array[WalkStep] = [WalkStep.run_to(LastWays.JUNCTION)]
	route.append_array(LastWays.to_corridor(WalkStep.Gait.RUN).slice(1))
	route.append_array([WalkStep.run_to(CORRIDOR_BEND), WalkStep.run_to(CORRIDOR_END), WalkStep.wait(8.0)] as Array[WalkStep])
	var through_tunnel: WalkResult = await walk(DROUGHT, Vector3(-18.4, 5.3, -79.0), route)
	assert_true(through_tunnel.is_ok(), through_tunnel.describe())
	# In the dark there she may whisper her mantra as well. The wall breaks it off.
	var remarks: Array[StringName] = _said.filter(func(line: StringName) -> bool: return not line in _mantras())
	assert_eq(remarks, [
		&"myroslava_aside_wayback_01", &"myroslava_aside_bricked_01", &"myroslava_aside_bricked_02"] as Array[StringName])


func test_the_boat() -> void:
	QuestState.set_checkpoint(2, Transform3D(Basis.IDENTITY, END_BRIDGE))
	for line: StringName in [&"myroslava_aside_hall_01", Quarrel.LINES[0]]:
		QuestState.hear(line)
	var boat: Ferry = ferry()
	(level.find_child("Rumours", true, false) as Node).set_physics_process(false)
	player.place_at((boat.get_node("Hull") as Node3D).global_position + Vector3.UP * 0.4)
	await _run_for(1.0)
	assert_eq(player.get_ground(), boat.get_node("Hull"), "she stands in the boat")
	assert_eq(_said, [])
	(boat.get_node("Hull/Cross") as Interactable).use(player)
	await _run_for(4.0)
	assert_eq(_said, [&"myroslava_aside_boat_01"])


## Then nothing disturbs her until shortly before the next ring, and she may speak again.
func _let_the_bell_ring() -> void:
	VoicePlayer.break_off_rumour()
	await _run_for(BALANCE.aside_pause_s)
	QuestState.ring_bell()
	QuestState.hold_bell()
	await _run_for(BALANCE.bell_mask_s)


## Each way goes to and fro through one of the dark parts of the level.
func test_where_it_is_dark_her_mantra_comes(where: String = use_parameters(["tunnel", "passage", "rooms", "walkway"])) -> void:
	var way: PackedVector3Array = {
		"tunnel": [START, Vector3(0.0, QUAY_Y, 40.0)],
		"passage": PASSAGE.slice(1, 8),
		"rooms": [Vector3(-18.0, PLATFORM_Y, -98.8), Vector3(-16.7, PLATFORM_Y, -96.0), Vector3(-16.7, PLATFORM_Y, -87.6)],
		"walkway": [Vector3(2.7, MIDDLE_TIER_Y, -64.0), Vector3(2.7, MIDDLE_TIER_Y, -28.0)],
	}[where]
	_free_enemies()
	await _stroll(way, WORKING if where == "tunnel" else DROUGHT, 70.0)
	assert_eq(_mantras(), [_mantra(1)] as Array[StringName], "once in little more than a minute: %s" % [_said])


## In a new game it does not wait for the pause of the game before.
func test_in_a_new_game_it_comes_as_early_as_in_the_first() -> void:
	QuestState.hear(_mantra(1))
	for node: Node in [walker, player, level]:
		node.free()
	level = add_child_autofree(LEVEL.instantiate())
	player = add_child_autofree(PLAYER.instantiate())
	walker = add_child_autofree(ScriptedWalker.new(player))
	_asides = level.find_child("Asides", true, false)
	assert_false(QuestState.has_heard(_mantra(1)), "the player begins a new game")
	_free_enemies()
	await _stroll([START, Vector3(0.0, QUAY_Y, 40.0)], WORKING, 40.0)
	assert_eq(_mantras(), [_mantra(1)] as Array[StringName])


## The lamps of the hall are out as well in a drought, but people live there.
func test_in_the_hall_it_does_not_come_in_the_dark_either() -> void:
	_free_enemies()
	await _stroll([Vector3(3.6, QUAY_Y, 18.0), Vector3(3.6, QUAY_Y, 6.0)], DROUGHT, 70.0)
	assert_eq(_mantras(), [] as Array[StringName])


## The rooms beside the sluice hall with everything that lives there.
func test_it_does_not_come_near_an_enemy_of_the_level() -> void:
	await _stroll([Vector3(-18.0, PLATFORM_Y, -98.8), Vector3(-16.7, PLATFORM_Y, -96.0), Vector3(-16.7, PLATFORM_Y, -87.6)],
			DROUGHT, 70.0)
	for index: int in _said.size():
		if _said[index] in [_mantra(1), _mantra(2)]:
			assert_gt(_nearest_m[index], _asides.mantra_begins_m)
	gut.p("she said %s, with the nearest enemy at %s m" % [_said, _nearest_m])
	assert_lte(_mantras().size(), 1)


func _free_enemies() -> void:
	for enemy: Node in get_tree().get_nodes_in_group(Enemy.GROUP):
		enemy.free()


func _mantra(number: int) -> StringName:
	return StringName("%s%s_%02d" % [Asides.PREFIX, Asides.MANTRA, number])


func _mantras() -> Array[StringName]:
	return _said.filter(func(line: StringName) -> bool: return String(line).contains(Asides.MANTRA))


## She has arrived and heard what is said on arrival, and walks to and fro between these places.
func _stroll(places: PackedVector3Array, state: WaterSystem.State, seconds: float) -> void:
	QuestState.hear(Asides.ARRIVAL)
	for number: int in 3:
		QuestState.hear(StringName("%stunnel_%02d" % [Asides.PREFIX, number + 1]))
	WaterSystem.set_state_immediately(state)
	player.place_at(places[0])
	var until: int = Engine.get_physics_frames() + ceili(seconds / WalkClock.STEP_S)
	var index: int = 0
	var step: int = 1
	while Engine.get_physics_frames() < until:
		if index + step < 0 or index + step >= places.size():
			step = -step
		index += step
		var result: WalkResult = await walker.walk([WalkStep.to(places[index]).at_any_height()] as Array[WalkStep])
		if not result.is_ok():
			fail_test(result.describe())
			return


func _run_for(seconds: float) -> void:
	for step: int in ceili(seconds / WalkClock.STEP_S):
		await get_tree().physics_frame
