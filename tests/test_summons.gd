extends GutTest
## Whoever does not find Hnat is sent to him: some minutes after the beginning of stage 2, by the
## nearest woman with the voice of the line, again and again until she has heard his offer. The line, the
## facts and the VoicePlayer are real. A director with a few people who stand still takes the place of
## the crowd, and the time is counted by hand.

const BALANCE: Balance = preload("res://data/balance.tres")
const VOICE: StringName = &"resident_1"
const TICK_S: float = 0.1
const NEAR: Vector3 = Vector3(3.0, 0.0, 0.0)
const FARTHER: Vector3 = Vector3(-9.0, 0.0, 0.0)


## Takes the place of the crowd: it does nothing but answer who is there.
class StandInDirector:
	extends CrowdDirector

	var people: Array[Resident] = []

	func _enter_tree() -> void:
		pass

	func _ready() -> void:
		pass

	func _exit_tree() -> void:
		pass

	func _process(_delta: float) -> void:
		pass

	func _physics_process(_delta: float) -> void:
		pass

	func get_residents() -> Array[Resident]:
		return people


var director: StandInDirector
var summons: Summons
var player: Target
var _calls: int = 0


func before_each() -> void:
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	QuestState.start_level(Transform3D.IDENTITY)
	_calls = 0
	VoicePlayer.line_began.connect(_on_line_began)
	player = Target.new()
	player.is_player = true
	add_child_autofree(player)
	director = StandInDirector.new()
	summons = Summons.new()
	summons.set_physics_process(false)
	director.add_child(summons)
	add_child_autofree(director)


func after_each() -> void:
	VoicePlayer.line_began.disconnect(_on_line_began)
	VoicePlayer.break_off()
	VoicePlayer.break_off_rumour()
	# The end of a bell that still rings.
	VoicePlayer._physics_process(60.0)
	QuestState.start_level(Transform3D.IDENTITY)


func test_she_is_sent_to_hnat_again_and_again_until_she_has_talked_to_him() -> void:
	var person: Resident = _add_person(VOICE, NEAR)
	_let_pass(BALANCE.summons_first_s * 2.0)
	assert_eq(_calls, 0, "not before she has passed the guard")
	QuestState.begin_stage(2)
	_let_pass(BALANCE.summons_first_s - 1.0)
	assert_eq(_calls, 0)
	_let_pass(1.2)
	assert_eq(_calls, 1)
	assert_true(person.is_speaking)
	_end_line()
	assert_false(person.is_speaking)
	for again: int in 2:
		_let_pass(BALANCE.summons_again_s - 1.0)
		assert_eq(_calls, 1 + again)
		_let_pass(1.2)
		assert_eq(_calls, 2 + again)
		_end_line()
	QuestState.learn(Summons.OFFER)
	_let_pass(BALANCE.summons_first_s + BALANCE.summons_again_s)
	assert_eq(_calls, 3, "she knows it now")


func test_whoever_has_talked_to_hnat_is_never_sent_to_him() -> void:
	_add_person(VOICE, NEAR)
	QuestState.begin_stage(2)
	_let_pass(BALANCE.summons_first_s - 5.0)
	QuestState.learn(Summons.OFFER)
	_let_pass(BALANCE.summons_first_s * 2.0)
	assert_eq(_calls, 0)


func test_in_no_other_stage() -> void:
	_add_person(VOICE, NEAR)
	for stage: int in [3, 4, 5]:
		QuestState.begin_stage(stage)
		_let_pass(BALANCE.summons_first_s + 10.0)
		assert_eq(_calls, 0, "stage %d" % stage)


func test_it_is_the_nearest_with_this_voice_who_can_be_heard() -> void:
	_add_person(&"resident_2", Vector3(1.0, 0.0, 0.0))
	var far: Resident = _add_person(VOICE, Vector3(BALANCE.rumour_heard_m + 0.5, 0.0, 0.0))
	QuestState.begin_stage(2)
	_let_pass(BALANCE.summons_first_s + 20.0)
	assert_eq(_calls, 0, "nobody is near enough")
	var farther: Resident = _add_person(VOICE, FARTHER)
	var near: Resident = _add_person(VOICE, NEAR)
	near.is_hidden = true
	_let_pass(0.5)
	assert_true(farther.is_speaking, "somebody asleep says nothing")
	_end_line()
	near.is_hidden = false
	_let_pass(BALANCE.summons_again_s + 0.5)
	assert_true(near.is_speaking)
	assert_false(farther.is_speaking or far.is_speaking)
	assert_eq(_calls, 2)


func test_a_conversation_an_answer_a_weapon_and_the_bell_go_first() -> void:
	_add_person(VOICE, NEAR)
	QuestState.begin_stage(2)
	VoicePlayer.play(&"guard_mark_01", player)
	_let_pass(BALANCE.summons_first_s + 10.0)
	assert_eq(_calls, 0, "somebody talks to her")
	VoicePlayer.break_off()
	_let_pass(Summons.QUIET_S - 0.3)
	assert_eq(_calls, 0, "this may be the breath between two parts")
	VoicePlayer.ask(["Так", "Ні"])
	_let_pass(10.0)
	assert_eq(_calls, 0, "she is asked")
	VoicePlayer.break_off()
	player.holds_weapon = true
	_let_pass(10.0)
	assert_eq(_calls, 0, "she holds a weapon")
	player.holds_weapon = false
	QuestState.ring_bell()
	_let_pass(Summons.QUIET_S + 1.0)
	assert_eq(_calls, 0, "the bell rings")
	VoicePlayer._physics_process(BALANCE.bell_mask_s + 0.1)
	_let_pass(0.5)
	assert_eq(_calls, 1)


func test_whoever_is_hushed_or_flees_says_no_more() -> void:
	var person: Resident = _add_person(VOICE, NEAR)
	QuestState.begin_stage(2)
	_let_pass(BALANCE.summons_first_s + 0.5)
	assert_true(VoicePlayer.is_busy())
	person.mood = Resident.Mood.WATCHING
	_let_pass(TICK_S)
	assert_true(VoicePlayer.is_busy(), "the bell only interrupts it")
	person.mood = Resident.Mood.HUSHED
	_let_pass(TICK_S)
	assert_false(VoicePlayer.is_busy())
	assert_false(person.is_speaking)


func test_a_failure_and_the_end_of_the_level_end_the_line() -> void:
	var person: Resident = _add_person(VOICE, NEAR)
	QuestState.begin_stage(2)
	_let_pass(BALANCE.summons_first_s + 0.5)
	assert_true(person.is_speaking)
	QuestState.report_failure(&"restart")
	assert_false(VoicePlayer.is_busy() or person.is_speaking)
	_let_pass(BALANCE.summons_again_s + 0.5)
	assert_eq(_calls, 2, "a failure does not set the time back")
	director.free()
	assert_false(VoicePlayer.is_busy())


func test_without_a_player_the_time_stands_still() -> void:
	_add_person(VOICE, NEAR)
	QuestState.begin_stage(2)
	player.is_active = false
	_let_pass(BALANCE.summons_first_s * 2.0)
	player.is_active = true
	_let_pass(BALANCE.summons_first_s - 1.0)
	assert_eq(_calls, 0)
	_let_pass(1.2)
	assert_eq(_calls, 1)


func _add_person(voice: StringName, place: Vector3) -> Resident:
	var person: Resident = Resident.new()
	person.index = director.people.size()
	person.voice = voice
	person.figure = Figure.new()
	director.add_child(person.figure)
	person.figure.position = place
	director.people.append(person)
	return person


func _let_pass(seconds: float) -> void:
	for step: int in roundi(seconds / TICK_S):
		summons.advance(TICK_S)


func _end_line() -> void:
	VoicePlayer.break_off_rumour()


func _on_line_began(id: StringName) -> void:
	if id == Summons.LINE:
		_calls += 1
