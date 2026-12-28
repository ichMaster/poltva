extends GutTest
## The end of the silence with Rescue alone and a stand-in for the player: when Hnat calls and what he
## says, when he takes her and how, and that she comes to him in any case. What happens to the real player
## in the level is in test_rescue_in_level.gd.

const RESCUE: PackedScene = preload("res://level/ending/rescue.tscn")
const BALANCE: Balance = preload("res://data/balance.tres")
const SILENCE: StringName = QuestState.SILENCE
## Steps by hand would not move VoicePlayer, so the simulation runs faster than the clock.
const TICK_S: float = 1.0 / 60.0
const SURFACE_Y: float = 2.5
const AFLOAT_Y: float = 1.3
const MIDDLE_TIER_Y: float = 5.6
const NEAR_THE_HOLE: Vector3 = Vector3(-7.4, AFLOAT_Y, -21.0)
const CALLS: Array[StringName] = [&"hnat_calls_01", &"hnat_calls_02"]
const ASTRAY: StringName = &"hnat_calls_03"
const LONG_LINE: StringName = &"myroslava_epilogue_silence_01"
const TALK: Array[StringName] = [&"hnat_rescue_02", &"hnat_rescue_04", &"hnat_rescue_03"]

var rescue: Rescue
## The opening in the end wall, as it is in the scene.
var opening: AABB
var her: Target
var _clock: WalkClock = WalkClock.new()
var _now_s: float = 0.0
## The lines that began and ended, and what Rescue has said, each with its time.
var _began: Array[Array] = []
var _ended_s: Dictionary[StringName, float] = {}
var _signals: Array[Array] = []


func before_each() -> void:
	QuestState.start_level(Transform3D.IDENTITY)
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	_now_s = 0.0
	_began.clear()
	_ended_s.clear()
	_signals.clear()
	rescue = RESCUE.instantiate()
	opening = rescue.opening
	# There is no zone here: she is in the hall wherever she is.
	rescue.opening = AABB(Vector3.ONE * -100.0, Vector3.ONE * 200.0)
	add_child_autofree(rescue)
	her = Target.new()
	her.is_player = true
	add_child_autofree(her)
	_swim(NEAR_THE_HOLE)
	VoicePlayer.line_began.connect(_on_line_began)
	VoicePlayer.line_ended.connect(_on_line_ended)
	QuestState.level_ended.connect(_on_level_ended)
	rescue.saw_her.connect(func() -> void: _signals.append(["saw", _now_s]))
	rescue.spared_her.connect(func() -> void: _signals.append(["spared", _now_s]))
	rescue.took_her.connect(func(how: Rescue.How, to: Transform3D) -> void: _signals.append(["took", _now_s, how, to]))
	get_tree().physics_frame.connect(_on_physics_frame)
	_clock.speed_up()


func after_each() -> void:
	_clock.restore()
	get_tree().physics_frame.disconnect(_on_physics_frame)
	VoicePlayer.line_began.disconnect(_on_line_began)
	VoicePlayer.line_ended.disconnect(_on_line_ended)
	QuestState.level_ended.disconnect(_on_level_ended)
	VoicePlayer.break_off()
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	QuestState.start_level(Transform3D.IDENTITY)


func _on_physics_frame() -> void:
	_now_s += TICK_S


func _on_line_began(id: StringName) -> void:
	_began.append([id, _now_s])


func _on_line_ended(id: StringName) -> void:
	_ended_s[id] = _now_s


func _on_level_ended(_choice: StringName) -> void:
	_signals.append(["end", _now_s])


func _choose(choice: StringName) -> void:
	QuestState.begin_stage(QuestState.LAST_STAGE)
	assert_true(QuestState.choose(choice))


func _swim(feet: Vector3) -> void:
	her.global_position = feet
	her.depth_m = SURFACE_Y - feet.y
	her.is_on_ground = false


func _stand(feet: Vector3) -> void:
	her.global_position = feet
	her.depth_m = 0.0
	her.is_on_ground = true


func _wait_s(seconds: float) -> void:
	await wait_physics_frames(roundi(seconds / TICK_S))


func _wait_for(condition: Callable, seconds: float) -> bool:
	for tick: int in roundi(seconds / TICK_S):
		if condition.call():
			return true
		await get_tree().physics_frame
	return false


func _said() -> Array[StringName]:
	var ids: Array[StringName] = []
	for entry: Array in _began:
		ids.append(entry[0])
	return ids


func _when(what: String) -> float:
	for entry: Array in _signals:
		if entry[0] == what:
			return entry[1]
	return INF


func _count(what: String) -> int:
	return _signals.filter(func(entry: Array) -> bool: return entry[0] == what).size()


func _how() -> Rescue.How:
	return _signals.filter(func(entry: Array) -> bool: return entry[0] == "took")[0][2]


## Within his reach, but not at the very place.
func _in_reach() -> Vector3:
	return rescue.get_place_in_water() + Vector3(-BALANCE.rescue_reach_m + 0.1, AFLOAT_Y - SURFACE_Y, 0.0)


## From the moment he has her on: his sentences one after the other, the silence, and the end.
func _assert_he_asks_and_the_level_ends() -> void:
	assert_true(await _wait_for(QuestState.is_ended, 40.0), "the level ends")
	assert_eq(_said().slice(-TALK.size()), TALK)
	assert_almost_eq(_when("end") - _ended_s[TALK[-1]], BALANCE.rescue_silence_s, 0.1, "she does not answer")
	assert_eq(_count("took"), 1)
	assert_eq(_count("end"), 1)
	await _wait_s(5.0)
	assert_eq(_said().slice(-TALK.size()), TALK, "nothing more is said")


# When it begins


func test_it_does_nothing_without_the_silence(choice: StringName = use_parameters([&"", QuestState.TRUTH])) -> void:
	if not choice.is_empty():
		_choose(choice)
	await _wait_s(BALANCE.rescue_call_pause_s * 2.0)
	_swim(_in_reach())
	await _wait_s(BALANCE.rescue_latest_s + 5.0)
	assert_eq(_signals, [] as Array[Array])
	assert_eq(_began, [] as Array[Array])
	assert_eq(rescue.get_part(), Rescue.Part.WAITING)


func test_it_waits_until_she_is_in_the_hall() -> void:
	rescue.opening = opening
	_stand(Vector3(-7.4, 3.1, -27.6))
	_choose(SILENCE)
	await _wait_s(BALANCE.rescue_latest_s + 5.0)
	assert_eq(_signals, [] as Array[Array], "she may stay in the tunnel as long as she likes")
	_stand(Vector3(-7.4, 3.1, -22.6))
	await _wait_s(0.1)
	assert_eq(_count("saw"), 1, "from the opening she sees the light")


# The calls


func test_he_calls_again_and_again_with_pauses() -> void:
	_choose(SILENCE)
	await _wait_s(30.0)
	assert_lt(_began[0][1] as float, 0.2, "at once")
	assert_eq(_said().slice(0, 4), [CALLS[0], CALLS[1], CALLS[0], CALLS[1]] as Array[StringName])
	for index: int in range(1, 4):
		var length_s: float = Lines.find(_began[index - 1][0] as StringName).text.length() / VoicePlayer.LETTERS_PER_S
		var from_s: float = _began[index - 1][1]
		assert_gt(_began[index][1] as float - from_s, BALANCE.rescue_call_pause_s + length_s * 0.3, "a pause after call %d" % index)
		assert_lt(_began[index][1] as float - from_s, BALANCE.rescue_call_pause_s + 8.0, "but not a long one")
	assert_eq(_count("spared"), 1)
	assert_eq(_count("took"), 0)


func test_a_call_is_louder_than_what_people_say() -> void:
	_choose(SILENCE)
	await _wait_s(0.2)
	assert_almost_eq(VoicePlayer._story_sound.volume_db, BALANCE.rescue_call_louder_db, 0.01)
	_swim(_in_reach())
	await _wait_s(0.2)
	assert_eq(_said()[-1], &"hnat_rescue_01")
	assert_almost_eq(VoicePlayer._story_sound.volume_db, 0.0, 0.01, "he has her")


func test_he_calls_her_back_when_she_swims_away() -> void:
	_choose(SILENCE)
	_swim(Vector3(0.0, AFLOAT_Y, -20.6))
	await _wait_s(1.0)
	_swim(Vector3(-BALANCE.rescue_astray_m + 0.2, AFLOAT_Y, -20.6))
	await _wait_s(12.0)
	assert_does_not_have(_said(), ASTRAY, "a little back is not away")
	_swim(Vector3(-BALANCE.rescue_astray_m - 0.3, AFLOAT_Y, -20.6))
	assert_true(await _wait_for(func() -> bool: return ASTRAY in _said(), 6.0), "he calls her back")
	var count: int = _said().count(ASTRAY)
	await _wait_s(12.0)
	assert_eq(_said().count(ASTRAY), count, "once, while she comes no farther away")
	_swim(Vector3(-7.0, AFLOAT_Y, -10.0))
	assert_true(await _wait_for(func() -> bool: return _said().count(ASTRAY) == count + 1, 8.0), "and again when she does")


# He has her


func test_out_of_the_water_he_takes_her_by_the_hand() -> void:
	_choose(SILENCE)
	await _wait_s(1.0)
	assert_eq(_count("took"), 0)
	_swim(_in_reach())
	await _wait_s(0.1)
	assert_eq(_count("took"), 1)
	assert_eq(_how(), Rescue.How.BY_THE_HAND)
	assert_eq(_said()[-1], &"hnat_rescue_01", "the call is broken off")
	assert_eq(_signals[-1][3], (rescue.get_node("BesideHim") as Marker3D).global_transform)
	await _assert_he_asks_and_the_level_ends()
	assert_gt(_began[-2][1] as float - _when("took"), Rescue.STANDS_S, "he speaks when she stands")
	assert_false((rescue.get_node("Screen") as CanvasLayer).visible)


func test_over_the_deck_she_only_stops_before_him() -> void:
	var beside_him: Vector3 = (rescue.get_node("BesideHim") as Marker3D).global_position
	_stand(beside_him + Vector3(-4.0, 0.0, 1.0))
	_choose(SILENCE)
	await _wait_s(1.0)
	assert_eq(_count("took"), 0)
	her.is_on_ground = false
	her.global_position = beside_him + Vector3(-1.0, 1.0, 0.0)
	await _wait_s(0.2)
	assert_eq(_count("took"), 0, "not while she falls past him")
	_stand(beside_him + Vector3(-1.0, 0.0, 0.0))
	await _wait_s(0.2)
	assert_eq(_how(), Rescue.How.ON_FOOT)
	await _assert_he_asks_and_the_level_ends()
	assert_does_not_have(_said(), &"hnat_rescue_01", "nobody needs a hand")


# In any case


func test_whoever_does_not_come_stands_beside_him_after_a_while() -> void:
	_choose(SILENCE)
	assert_true(await _wait_for(func() -> bool: return _count("took") == 1, BALANCE.rescue_latest_s + 3.0))
	assert_almost_eq(_when("took") - _when("saw"), BALANCE.rescue_latest_s + Rescue.DARKENS_S, 0.2)
	assert_eq(_how(), Rescue.How.IN_THE_DARK)
	var dark: ColorRect = rescue.get_node("Screen/Dark")
	assert_true((rescue.get_node("Screen") as CanvasLayer).visible)
	assert_almost_eq(dark.color.a, 1.0, 0.01, "nobody sees her put there")
	assert_true(await _wait_for(func() -> bool: return not (rescue.get_node("Screen") as CanvasLayer).visible, 3.0), "and the picture comes back")
	await _assert_he_asks_and_the_level_ends()


func test_up_on_the_tiers_he_calls_and_waits_for_a_shorter_time() -> void:
	_stand(Vector3(2.7, MIDDLE_TIER_Y, -21.4))
	_choose(SILENCE)
	assert_true(await _wait_for(func() -> bool: return _count("took") == 1, BALANCE.rescue_from_above_s + 8.0))
	assert_between(_when("took") - _when("saw"), BALANCE.rescue_from_above_s, BALANCE.rescue_from_above_s + 5.0)
	assert_eq(_said().slice(0, 2), CALLS, "he calls her there too")
	assert_does_not_have(_said(), ASTRAY)
	assert_almost_eq(_when("spared") - _when("took"), -Rescue.DARKENS_S, 0.1, "until then the others can speak with her")
	assert_eq(_how(), Rescue.How.IN_THE_DARK)
	await _assert_he_asks_and_the_level_ends()


## The line of a resident goes on for longer than she may stay up there.
func test_up_on_the_tiers_nobody_is_cut_off() -> void:
	_stand(Vector3(2.7, MIDDLE_TIER_Y, -21.4))
	for index: int in 5:
		VoicePlayer.play(LONG_LINE, null)
	_choose(SILENCE)
	await _wait_for(func() -> bool: return not VoicePlayer.is_talking(), 90.0)
	assert_gt(_now_s, BALANCE.rescue_from_above_s + 3.0, "a long talk")
	assert_eq(_count("took"), 0)
	assert_true(await _wait_for(func() -> bool: return _count("took") == 1, 8.0), "but after it she comes to him")
	assert_eq(_said().slice(0, 5).count(LONG_LINE), 5, "and he does not call into it")


func test_after_the_way_back_to_the_checkpoint_it_begins_again() -> void:
	_choose(SILENCE)
	await _wait_s(BALANCE.rescue_latest_s - 5.0)
	rescue.opening = opening
	_stand(Vector3(-7.4, 3.1, -40.0))
	QuestState.report_failure(&"restart")
	await _wait_s(10.0)
	assert_eq(rescue.get_part(), Rescue.Part.WAITING)
	assert_eq(_count("took"), 0)
	rescue.opening = AABB(Vector3.ONE * -100.0, Vector3.ONE * 200.0)
	_swim(NEAR_THE_HOLE)
	await _wait_s(BALANCE.rescue_latest_s - 5.0)
	assert_eq(_count("took"), 0, "she has the whole time once more")
	assert_eq(_count("spared"), 2, "and is spared once more")
	_swim(_in_reach())
	await _wait_s(0.1)
	assert_eq(_how(), Rescue.How.BY_THE_HAND)
