extends GutTest
## The quarrel at the fish cages: who begins it, when and where, that those around look on, that it
## comes once, and that nothing in it holds the player. The hall, its people and their day are those
## of the level. A Target stands for the player.

const DIRECTOR: PackedScene = preload("res://actors/crowd/crowd_director.tscn")
const HALL: PackedScene = preload("res://level/zones/zone_3_hall.tscn")
const CHARACTERS: PackedScene = preload("res://actors/characters/characters.tscn")
const BALANCE: Balance = preload("res://data/balance.tres")
const STEPS_PER_S: int = 60
## When somebody tends the fish in the cage on the left quay near the entrance, and the place beside
## it. "She" is Myroslava in this file.
const AT_WORK_S: float = 200.0
const BESIDE_CAGE: Vector3 = Vector3(-3.6, 0.3, 10.8)
const AWAY: Vector3 = Vector3(-3.6, 0.3, 2.0)
## The whole quarrel takes about 22 s.
const LONG_S: float = 40.0

var _clock: WalkClock = WalkClock.new()
var _director: CrowdDirector
var _quarrel: Quarrel
var _her: Target
var _begun: Array[StringName] = []


func before_each() -> void:
	_clock.speed_up()
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	QuestState.start_level(Transform3D.IDENTITY)
	add_child_autofree(HALL.instantiate())
	QuestState.begin_stage(2)
	_begun.clear()
	VoicePlayer.line_began.connect(_on_line_began)
	await _run_for(0.1)
	_director = DIRECTOR.instantiate()
	add_child_autofree(_director)
	_quarrel = _director.get_node("Quarrel")
	# The rumours that somebody tells her have tests of their own.
	_director.get_node("Rumours").set_physics_process(false)
	_director.set_time_s(AT_WORK_S)
	var body: Node3D = add_child_autofree(Node3D.new())
	_her = Target.new()
	_her.is_player = true
	body.add_child(_her)
	_put_her(AWAY)
	await _run_for(0.5)


func after_each() -> void:
	_clock.restore()
	VoicePlayer.line_began.disconnect(_on_line_began)
	VoicePlayer.break_off()
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	QuestState.start_level(Transform3D.IDENTITY)


func _on_line_began(id: StringName) -> void:
	_begun.append(id)


func _put_her(feet: Vector3) -> void:
	(_her.get_parent() as Node3D).global_position = feet
	_her.eyes = feet + Vector3.UP * 1.6


func _run_for(seconds: float) -> void:
	for step: int in ceili(seconds * STEPS_PER_S):
		await get_tree().physics_frame


func _until(condition: Callable, seconds: float) -> bool:
	for step: int in ceili(seconds * STEPS_PER_S):
		if condition.call():
			return true
		await get_tree().physics_frame
	return condition.call()


## She stands beside the cage until the quarrel begins, and until the line with this number sounds.
func _begin(line: int = 0) -> void:
	_put_her(BESIDE_CAGE)
	assert_true(await _until(func() -> bool: return _begun.size() > line, LONG_S), "line %d is said" % line)


func _find_her_opponent() -> Resident:
	for resident: Resident in _director.get_residents():
		if resident.is_speaking or resident.is_listening:
			return resident
	return null


func test_the_lines_are_all_those_of_the_quarrel_and_the_first_two_are_of_two_people() -> void:
	var own: Array = Lines.get_ids().filter(func(id: StringName) -> bool: return String(id).contains("_quarrel_"))
	own.sort()
	var used: Array = Quarrel.LINES.duplicate()
	used.sort()
	assert_eq(used, own)
	for index: int in Quarrel.LINES.size():
		assert_eq(Lines.find(Quarrel.LINES[index]).speaker, Quarrel.VOICE if index % 2 == 0 else Quarrel.HEROINE)


func test_it_is_said_whole_and_in_order_while_she_stays() -> void:
	_put_her(BESIDE_CAGE)
	await _run_for(BALANCE.quarrel_after_s * 0.6)
	assert_eq(_begun, [], "not at once")
	await _begin()
	assert_true(await _until(func() -> bool: return not _quarrel.is_going_on(), LONG_S))
	assert_eq(_begun, Array(Quarrel.LINES))
	assert_false(VoicePlayer.is_talking())
	await _run_for(LONG_S)
	assert_eq(_begun.size(), Quarrel.LINES.size(), "and not again")


func test_the_resident_stands_and_looks_at_her_with_her_hands_moving_only_while_she_speaks() -> void:
	await _begin()
	var opponent: Resident = _find_her_opponent()
	assert_eq(opponent.voice, Quarrel.VOICE)
	assert_lt(opponent.get_position().distance_to(_her.global_position), BALANCE.quarrel_ends_at_m)
	var place: Vector3 = opponent.get_position()
	await _run_for(2.0)
	assert_true(opponent.is_speaking)
	assert_eq(opponent.clip, &"talk")
	var way: Vector3 = _her.global_position - opponent.get_position()
	assert_lt(absf(angle_difference(opponent.walker.heading, atan2(-way.x, -way.z))), 0.2)
	assert_true(await _until(func() -> bool: return _begun.size() == 2, LONG_S))
	await _run_for(1.0)
	assert_false(opponent.is_speaking)
	assert_true(opponent.is_listening)
	assert_eq(opponent.clip, &"idle")
	assert_lt(opponent.get_position().distance_to(place), 0.05, "still at the same place")
	assert_true(await _until(func() -> bool: return not _quarrel.is_going_on(), LONG_S))
	assert_false(opponent.is_speaking or opponent.is_listening)
	assert_true(await _until(func() -> bool: return opponent.clip == &"work_low", 5.0), "back to work")


## She goes before the end, and what is left is not said.
func test_she_can_walk_away() -> void:
	await _begin(1)
	assert_true(_her.is_active)
	_put_her(BESIDE_CAGE + Vector3(0.0, 0.0, -1.0))
	await _run_for(0.2)
	assert_true(_quarrel.is_going_on(), "a step does not end it")
	_put_her(AWAY)
	await _run_for(0.1)
	assert_false(_quarrel.is_going_on())
	assert_false(VoicePlayer.is_talking())
	assert_null(_find_her_opponent())
	_put_her(BESIDE_CAGE)
	await _run_for(LONG_S)
	assert_eq(_begun.size(), 2, "it is not begun again")


func test_what_else_ends_it(how: String = use_parameters(["a weapon", "the bell", "the water", "a failure", "the level is gone"])) -> void:
	await _begin()
	match how:
		"a weapon":
			_her.holds_weapon = true
		"the bell":
			QuestState.ring_bell()
		"the water":
			WaterSystem.request_state(WaterSystem.State.DROUGHT)
		"a failure":
			QuestState.report_failure(&"hits")
		"the level is gone":
			_director.get_parent().remove_child(_director)
	await _run_for(0.1)
	assert_false(VoicePlayer.is_talking(), how)
	assert_false(_quarrel.is_going_on(), how)
	assert_eq(_begun.size(), 1)
	if _director.get_parent() == null:
		_director.free()


func test_when_nobody_begins_it(why: String = use_parameters([
		"she walks", "she holds a weapon", "stage 1", "the drought", "somebody speaks", "it was heard", "nobody is there"])) -> void:
	match why:
		"she walks":
			_her.velocity = Vector3(1.4, 0.0, 0.0)
		"she holds a weapon":
			_her.holds_weapon = true
		"stage 1":
			QuestState.set_checkpoint(1, Transform3D.IDENTITY)
		"the drought":
			WaterSystem.set_state_immediately(WaterSystem.State.DROUGHT)
		"somebody speaks":
			# Longer than this test.
			for index: int in 5:
				VoicePlayer.play(&"myroslava_quarrel_01", null)
		"it was heard":
			QuestState.hear(Quarrel.LINES[0])
		"nobody is there":
			_director.set_time_s(300.0)
	_put_her(BESIDE_CAGE)
	await _run_for(10.0)
	assert_false(_quarrel.is_going_on())
	assert_false(Quarrel.LINES[0] in _begun)


## What she has come for is a talk, and E does nothing while somebody else speaks.
func test_not_beside_a_character() -> void:
	add_child_autofree(CHARACTERS.instantiate())
	await _run_for(0.5)
	var hnat: Character = null
	for character: Character in get_tree().get_nodes_in_group(Character.GROUP):
		hnat = character if character.name == "Hnat" else hnat
	assert_false(_quarrel._is_with_character(_her))
	_put_her(hnat.global_position + Vector3(0.0, 0.0, 1.5))
	assert_true(_quarrel._is_with_character(_her))


## The near ones turn their heads to whoever speaks, and back when it is over.
func test_those_around_look_on() -> void:
	await _begin()
	await _run_for(1.0)
	assert_gt(_quarrel._onlookers.size(), 0, "somebody is near")
	for resident: Resident in _quarrel._onlookers:
		assert_lt(resident.get_position().distance_to(_find_her_opponent().get_position()), 6.0)
		assert_eq(resident.sight.is_finite(), resident.mood == Resident.Mood.ROUTINE)
	_put_her(AWAY)
	await _run_for(0.5)
	assert_eq(_quarrel._onlookers.size(), 0)
	for resident: Resident in _director.get_residents():
		assert_false(resident.sight.is_finite())


## Her opponent looks into her eyes, as far as a neck goes, and the eyes follow. Only near the camera
## people have a head that turns.
func test_the_one_who_scolds_looks_at_her() -> void:
	var camera: Camera3D = add_child_autofree(Camera3D.new())
	camera.make_current()
	_put_her(BESIDE_CAGE)
	camera.global_position = _her.eyes
	await _begin()
	await _run_for(2.0)
	var figure: Figure = _find_her_opponent().figure
	assert_true(figure.is_close)
	assert_almost_eq(figure.get_face().w, 1.0, 0.01, "the eyes")
	var head: Vector4 = figure.get_face()
	for step: int in 90:
		figure.watch(_her.eyes, 1.0 / STEPS_PER_S)
	assert_almost_eq(Vector2(head.x, head.y), Vector2(figure.get_face().x, figure.get_face().y), Vector2.ONE * 0.1, "the head")
	_put_her(AWAY)
	await _run_for(1.5)
	assert_almost_eq(figure.get_face().w, 0.0, 0.01, "it is over")


## Every cage where somebody works is one where it can begin, in the working state only.
func test_it_can_begin_at_every_cage_that_somebody_tends() -> void:
	var tended: Dictionary[StringName, bool] = {}
	for time_s: int in range(0, 480, 5):
		_director.set_time_s(time_s)
		for resident: Resident in _director.get_residents():
			if resident.place != null and String(resident.place.id).begins_with(Quarrel.AT_CAGES):
				_put_her(resident.place.position + Vector3(0.4, 0.0, -1.0))
				tended[resident.place.id] = _quarrel._find_who_scolds(_her) == resident
	assert_gt(tended.size(), 2)
	assert_false(false in tended.values(), "%s" % tended)
