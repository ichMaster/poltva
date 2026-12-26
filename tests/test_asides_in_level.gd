extends LevelWalkTest
## What Myroslava says to herself, in the real level: that nobody has to wait for it, and which of
## its places the level still lacks.

var _clock: WalkClock = WalkClock.new()
var _asides: Asides
var _said: Array[StringName] = []


func before_each() -> void:
	_clock.speed_up()
	_said.clear()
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


func _run_for(seconds: float) -> void:
	for step: int in ceili(seconds / WalkClock.STEP_S):
		await get_tree().physics_frame
