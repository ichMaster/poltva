extends GutTest
## Ostap calls for help after the silence: OstapCalls alone and a stand-in for the player. When he calls, from
## where and how loudly, what she says to it, and when nothing more is heard of him. The same with the real
## player on her ways: test_playthrough_silence.gd and test_playthrough_odd_ways.gd.

const SCENE: PackedScene = preload("res://level/story/ostap_calls.tscn")
const BALANCE: Balance = preload("res://data/balance.tres")
const SILENCE: StringName = QuestState.SILENCE
const TICK_S: float = 1.0 / 60.0
const AFTER: StringName = &"myroslava_silence_01"
const LONG_LINE: StringName = &"myroslava_epilogue_silence_01"
const LAST: StringName = &"myroslava_calls_02"
const ALL: Array[StringName] = [
	&"ostap_calls_01", &"myroslava_calls_01", &"ostap_calls_02", &"ostap_calls_03", &"ostap_calls_04", LAST]
const HIS: Array[StringName] = [&"ostap_calls_01", &"ostap_calls_02", &"ostap_calls_03", &"ostap_calls_04"]
const EYES_M: float = 1.6
const PLACE: Vector3 = Vector3(-8.0, 2.5, -93.0)
## Before the wheel of the old sluice, in the tunnel, and before the wall at its end.
const AT_WHEEL: Vector3 = Vector3(-23.9, 6.2, -91.4)
const IN_THE_TUNNEL: Vector3 = Vector3(-23.9, 6.2, -50.0)
const BEFORE_THE_WALL: Vector3 = Vector3(-7.4, 3.1, -24.0)
## All of it takes about 40 seconds.
const PATIENCE_S: float = 70.0

var calls: OstapCalls
var her: Target
var _body: Node3D
var _clock: WalkClock = WalkClock.new()
var _now_s: float = 0.0
var _began: Dictionary[StringName, float] = {}
var _ended: Dictionary[StringName, float] = {}
## Of each line: how loud it is played, and from where.
var _louder_db: Dictionary[StringName, float] = {}
var _from: Dictionary[StringName, Vector3] = {}
var _order: Array[StringName] = []


func before_each() -> void:
	QuestState.start_level(Transform3D.IDENTITY)
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	_now_s = 0.0
	for log: Dictionary in [_began, _ended, _louder_db, _from]:
		log.clear()
	_order.clear()
	_body = add_child_autofree(Node3D.new())
	her = Target.new()
	her.is_player = true
	her.is_on_ground = true
	_body.add_child(her)
	_stand(AT_WHEEL)
	_add_calls()
	VoicePlayer.line_began.connect(_on_line_began)
	VoicePlayer.line_ended.connect(_on_line_ended)
	get_tree().physics_frame.connect(_on_physics_frame)
	_clock.speed_up()


func after_each() -> void:
	_clock.restore()
	get_tree().physics_frame.disconnect(_on_physics_frame)
	VoicePlayer.line_began.disconnect(_on_line_began)
	VoicePlayer.line_ended.disconnect(_on_line_ended)
	VoicePlayer.break_off()
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	QuestState.start_level(Transform3D.IDENTITY)


func _add_calls() -> void:
	calls = SCENE.instantiate()
	calls.position = PLACE
	add_child_autofree(calls)


func _stand(feet: Vector3) -> void:
	_body.global_position = feet
	her.eyes = feet + Vector3.UP * EYES_M


func _on_physics_frame() -> void:
	_now_s += TICK_S


func _on_line_began(id: StringName) -> void:
	_order.append(id)
	_began[id] = _now_s
	_louder_db[id] = VoicePlayer._story_sound.volume_db
	_from[id] = VoicePlayer._story_sound.global_position


func _on_line_ended(id: StringName) -> void:
	_ended[id] = _now_s


## She has opened the old sluice and has said her word.
func _open(says_it: bool = true) -> void:
	QuestState.begin_stage(QuestState.LAST_STAGE)
	assert_true(QuestState.choose(SILENCE))
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	if says_it:
		VoicePlayer.play(AFTER, _body)


func _wait_s(seconds: float) -> void:
	await wait_physics_frames(roundi(seconds / TICK_S))


func _wait_for(condition: Callable, seconds: float) -> bool:
	for tick: int in roundi(seconds / TICK_S):
		if condition.call():
			return true
		await get_tree().physics_frame
	return false


func _wait_for_line(id: StringName) -> void:
	assert_true(await _wait_for(func() -> bool: return _began.has(id), PATIENCE_S), id)


func _said() -> Array[StringName]:
	return _order.filter(func(id: StringName) -> bool: return id in ALL)


## The owner's wish of Dec 28, 2026.
func test_he_calls_several_times_and_then_nothing_more_is_heard() -> void:
	await _wait_s(5.0)
	assert_eq(_order, [] as Array[StringName], "not before the choice")
	_open()
	assert_true(await _wait_for(func() -> bool: return _ended.has(LAST), PATIENCE_S))
	assert_eq(_order, ([AFTER] as Array[StringName]) + ALL)
	assert_lt(_began[HIS[0]] - _ended[AFTER], 0.5, "he calls into her last word")
	assert_lt(_began[&"myroslava_calls_01"] - _ended[HIS[0]], 0.5, "and she answers at once")
	assert_lt(_began[HIS[1]] - _ended[&"myroslava_calls_01"], 0.5, "and he calls again at once")
	assert_almost_eq(_began[HIS[2]] - _ended[HIS[1]], BALANCE.ostap_calls_pause_s, 0.1)
	assert_almost_eq(_began[HIS[3]] - _ended[HIS[2]], BALANCE.ostap_calls_pause_s, 0.1)
	assert_almost_eq(_began[LAST] - _ended[HIS[3]], BALANCE.ostap_given_up_after_s, 0.1)
	assert_true(calls.is_over())
	await _wait_s(20.0)
	assert_eq(_order.size(), ALL.size() + 1, "and that is all")


func test_not_after_the_truth() -> void:
	QuestState.begin_stage(QuestState.LAST_STAGE)
	QuestState.choose(QuestState.TRUTH)
	VoicePlayer.play(AFTER, _body)
	await _wait_s(20.0)
	assert_eq(_said(), [] as Array[StringName])


func test_he_waits_for_what_she_says_at_the_wheel() -> void:
	_open(false)
	await _wait_s(10.0)
	assert_eq(_order, [] as Array[StringName])


## A call over a distance, each one weaker than the last, from the side where his hut was.
func test_his_voice_comes_from_the_flood() -> void:
	_open()
	await _wait_for_line(LAST)
	for index: int in HIS.size():
		assert_almost_eq(_louder_db[HIS[index]], BALANCE.ostap_calls_louder_db - calls.weaker_db * index, 0.01, HIS[index])
		var to_him: Vector3 = calls.global_position - her.eyes
		to_him.y = WaterSystem.get_height_at(calls.global_position) - her.eyes.y
		var heard_from: Vector3 = _from[HIS[index]] - her.eyes
		assert_lt(heard_from.angle_to(to_him), deg_to_rad(1.0), HIS[index])
		assert_almost_eq(heard_from.length(), calls.sounds_from_m, 0.01, HIS[index])
	assert_almost_eq(_louder_db[&"myroslava_calls_01"], 0.0, 0.01, "she does not shout as far")


func test_near_him_it_comes_from_the_water_itself() -> void:
	_stand(Vector3(-11.0, 3.0, -94.85))
	_open()
	await _wait_for_line(HIS[0])
	assert_almost_eq(_from[HIS[0]], Vector3(PLACE.x, WaterSystem.get_height_at(PLACE), PLACE.z), Vector3.ONE * 0.05)


## In the tunnel he is still heard behind her.
func test_in_the_tunnel_he_is_heard_behind_her(at: Vector3 = use_parameters([IN_THE_TUNNEL, BEFORE_THE_WALL])) -> void:
	_stand(at)
	_open()
	await _wait_for_line(LAST)
	assert_eq(_said(), ALL)
	assert_lt(_from[HIS[1]].z, at.z - 10.0)


## Somebody else speaks, or she says something to herself: he waits, and nothing is broken off.
func test_he_breaks_nothing_off() -> void:
	_open()
	await _wait_for_line(HIS[1])
	assert_true(await _wait_for(func() -> bool: return _ended.has(HIS[1]), 20.0))
	assert_true(VoicePlayer.play_rumour(LONG_LINE, _body))
	await _wait_for_line(HIS[2])
	assert_almost_eq(_began[HIS[2]] - _ended[LONG_LINE], BALANCE.ostap_calls_pause_s, 0.1)
	assert_gt(_ended[LONG_LINE] - _began[LONG_LINE], 3.0)


func test_with_her_mouth_under_water_she_says_nothing() -> void:
	_open()
	await _wait_for_line(HIS[0])
	_stand(Vector3(PLACE.x, WaterSystem.get_height_at(PLACE) - 3.0, PLACE.z))
	await _wait_s(12.0)
	assert_eq(_said(), [HIS[0]] as Array[StringName])
	_stand(AT_WHEEL)
	await _wait_for_line(&"myroslava_calls_01")


## In the hall Hnat calls her.
func test_hnat_ends_it() -> void:
	_open()
	await _wait_for_line(HIS[1])
	calls.fall_silent()
	assert_false(VoicePlayer.is_talking())
	await _wait_s(20.0)
	assert_eq(_said().size(), 3)


## It breaks off only its own words, and before the choice Rescue has nothing to say to it.
func test_it_ends_no_line_of_others() -> void:
	_open()
	assert_true(await _wait_for(VoicePlayer.is_talking, 1.0))
	calls.fall_silent()
	assert_true(VoicePlayer.is_talking())


func test_after_a_failure_he_is_not_heard_again() -> void:
	_open()
	await _wait_for_line(HIS[1])
	QuestState.checkpoint_restored.emit(QuestState.LAST_STAGE, Transform3D.IDENTITY)
	assert_false(VoicePlayer.is_talking())
	await _wait_for_line(LAST)
	assert_eq(_said(), [HIS[0], &"myroslava_calls_01", HIS[1], LAST] as Array[StringName])
	QuestState.checkpoint_restored.emit(QuestState.LAST_STAGE, Transform3D.IDENTITY)
	await _wait_s(20.0)
	assert_eq(_said().size(), 4, "she has given him up")


func test_leaving_the_level_ends_his_call() -> void:
	_open()
	await _wait_for_line(HIS[0])
	calls.free()
	assert_false(VoicePlayer.is_talking())


func test_the_lines_are_in_the_data() -> void:
	assert_eq(OstapCalls.LINES, ALL)
	for id: StringName in ALL:
		var line: Lines.Line = Lines.find(id)
		assert_not_null(line, id)
		assert_eq(line.speaker, &"ostap" if id in HIS else &"myroslava", id)
