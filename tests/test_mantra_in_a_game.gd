extends LevelWalkTest
## The owner's wish of Dec 27, 2026: she whispers her mantra about 8 times in a whole game. This plays a game of
## 31 minutes in the real level in fast time, at the pace of somebody who looks round: 3 minutes in the
## entrance, 8 in the settlement, 4 in the drought, 12 in the old waterworks and 4 in the surge, up to the way
## back after the silence.
##
## Real are the level, the light, the crowd with its rumours and whispers, the bell and everything that she says to
## herself. Played by this test are her ways, the talks, which take as long as their recordings, and danger: the
## enemies stand still, and now and then one of them is after her. She walks, runs and stands by turns.
##
## A whisper counts as heard when she had whispered so much of it as she herself takes for enough. Rumours, the
## bell, a run and danger cut some of them off.

## How long each part of the game takes, in seconds. Ostap talks to her at the end of the fourth.
const ENTRANCE_S: float = 180.0
const SETTLEMENT_S: float = 480.0
const DROUGHT_S: float = 240.0
const SEARCH_S: float = 600.0
const OSTAP_S: float = 120.0
const SURGE_S: float = 240.0
const PARTS: Array[String] = ["entrance", "settlement", "drought", "waterworks", "surge"]
## About 8 times.
const FEWEST: int = 6
const MOST: int = 10
## Spread over the whole game: never so long without one, where the time from the talk with Ostap until the
## choice counts, in which she is silent. So many at most in one part, and in every part one, except in the
## drought, which can be over before the pause is.
const LONGEST_WITHOUT_S: float = 660.0
const MOST_IN_A_PART: int = 4
## What is said in the settlement and in the drought, one talk after a few ways.
const TALKS: Array[StringName] = [
	&"sych_offer", &"teofila_bell", &"yurchyk_maps", &"teofila_ledger", &"hnat_canal", &"teofila_food", &"yurchyk_top"]
const DROUGHT_TALKS: Array[StringName] = [&"teofila_secret"]
const OSTAP_TALKS: Array[StringName] = [&"ostap_first", &"ostap_bell", &"ostap_water", &"ostap_dam"]
## About one way in three she runs, and at the end of each she looks round for between x and y.
const RUNS_SHARE: float = 0.33
const LOOKS_ROUND_S: Vector2 = Vector2(2.0, 12.0)
## In the waterworks somebody is after her now and then: so long apart, for so long, and so near. Half of them
## come nearer than she can bear without holding her breath for a while.
const HUNTS_EVERY_S: Vector2 = Vector2(80.0, 140.0)
const HUNT_S: Vector2 = Vector2(8.0, 20.0)
const HUNTER_AT_M: Vector2 = Vector2(9.0, 18.0)
## And twice she fails.
const FAILS_AFTER_S: Array[float] = [200.0, 420.0]


## One time that she whispered.
class Whisper:
	var line: StringName
	var part: int
	var began_s: float
	var ended_s: float = INF
	var is_heard: bool = false
	var is_whole: bool = false
	var end: String = ""


var _clock: WalkClock = WalkClock.new()
var _asides: Asides
var _whispers: Array[Whisper] = []
var _ticks: int = 0
var _part: int = 0
var _part_ends_s: float = 0.0
var _random: RandomNumberGenerator = RandomNumberGenerator.new()
var _hunter: Enemy
var _until_hunt_s: float = INF
var _hunt_left_s: float = 0.0
var _failures: Array[float] = []


func before_each() -> void:
	_clock.speed_up()
	_whispers.clear()
	_ticks = 0
	super()
	_asides = level.find_child("Asides", true, false)
	# She passes through the residents, because the walker finds no way round somebody who stands on the quay.
	for target: Target in get_tree().get_nodes_in_group(Target.ENEMY_GROUP):
		if not target.get_parent() is Enemy:
			target.remove_from_group(Target.ENEMY_GROUP)
	QuestState.bell_rang.connect(_on_bell_rang)
	VoicePlayer.line_began.connect(_on_line_began)
	VoicePlayer.line_ended.connect(_on_line_ended)
	get_tree().physics_frame.connect(_on_tick)


func after_each() -> void:
	get_tree().physics_frame.disconnect(_on_tick)
	QuestState.bell_rang.disconnect(_on_bell_rang)
	VoicePlayer.line_began.disconnect(_on_line_began)
	VoicePlayer.line_ended.disconnect(_on_line_ended)
	VoicePlayer.break_off()
	VoicePlayer.break_off_rumour()
	_clock.restore()
	super()
	QuestState.start_level(Transform3D.IDENTITY)


func has_enemies() -> bool:
	return true


func test_about_eight_times_in_a_whole_game() -> void:
	await _play_game(1889)


## Another number gives other ways, stops, runs and hunts.
func _play_game(number: int) -> void:
	_asides._random.seed = number
	_random.seed = number
	for enemy: Enemy in get_tree().get_nodes_in_group(Enemy.GROUP):
		enemy.process_mode = Node.PROCESS_MODE_DISABLED
		_hunter = enemy
	await _play_entrance()
	await _play_settlement()
	await _play_drought()
	await _play_waterworks()
	await _play_surge()
	var heard: Array[Whisper] = _whispers.filter(func(one: Whisper) -> bool: return one.is_heard)
	for one: Whisper in _whispers:
		gut.p("%6.1f s  %-10s  %s  %.1f s%s" % [
				one.began_s, PARTS[one.part], one.line, one.ended_s - one.began_s, "" if one.is_whole else "  cut off" + one.end])
	gut.p("heard %d times, %d of them to the end, and %d times cut off early, in %.1f minutes" % [heard.size(),
			_whispers.filter(func(one: Whisper) -> bool: return one.is_whole).size(), _whispers.size() - heard.size(), _now_s() / 60.0])
	assert_between(heard.size(), FEWEST, MOST)
	for index: int in range(1, _whispers.size()):
		var before: Whisper = _whispers[index - 1]
		assert_gte(_whispers[index].began_s - before.ended_s,
				_asides.mantra_pause_s.x if before.is_heard else _asides.mantra_again_s, "never close together")
		assert_ne(_whispers[index].line, before.line, "the other verses each time")
	for index: int in range(1, heard.size()):
		assert_lt(heard[index].began_s - heard[index - 1].ended_s, LONGEST_WITHOUT_S, "spread over the whole game")
	for part: int in PARTS.size():
		var times: int = heard.filter(func(one: Whisper) -> bool: return one.part == part).size()
		assert_between(times, 0 if PARTS[part] == "drought" else 1, MOST_IN_A_PART, PARTS[part])


# The game, part by part


func _play_entrance() -> void:
	_begin_part(0, ENTRANCE_S)
	QuestState.set_checkpoint(1, Transform3D(Basis.IDENTITY, START))
	player.place_at(START)
	while not _is_over():
		await _go([Vector3(0.0, QUAY_Y, 40.0)])
		await _go([START])


func _play_settlement() -> void:
	_begin_part(1, SETTLEMENT_S)
	QuestState.set_checkpoint(2, Transform3D(Basis.IDENTITY, END_BRIDGE))
	await _look_round_the_hall(TALKS)


## The water falls before her eyes, and people whisper about it. At last she goes through the passage.
func _play_drought() -> void:
	_begin_part(2, DROUGHT_S * 0.5)
	QuestState.begin_stage(3)
	WaterSystem.request_state(DROUGHT)
	await _look_round_the_hall(DROUGHT_TALKS)
	_begin_part(2, DROUGHT_S * 0.5)
	WaterSystem.set_state_immediately(DROUGHT)
	player.place_at(PASSAGE[0])
	while not _is_over():
		await _go(PASSAGE.slice(1))
		await _go(_back(PASSAGE))


## Through the rooms from the settling chamber to the door of Ostap and back, until she meets him.
func _play_waterworks() -> void:
	_begin_part(3, SEARCH_S)
	var rooms: Array[Vector3] = []
	for step: WalkStep in settling_to_ostap().slice(0, -1):
		rooms.append(step.target)
	QuestState.set_checkpoint(4, Transform3D(Basis.IDENTITY, rooms[0]))
	_failures = FAILS_AFTER_S.duplicate()
	_until_hunt_s = _between(HUNTS_EVERY_S)
	player.place_at(rooms[0])
	while not _is_over():
		await _go(rooms.slice(1))
		if player.global_position.distance_to(rooms[-1]) < 2.0:
			await _go(_back(rooms))
	_until_hunt_s = INF
	_end_hunt()
	_begin_part(3, OSTAP_S)
	for talk: StringName in OSTAP_TALKS:
		await _talk(talk)
	await _run_for(maxf(_part_ends_s - _now_s(), 0.0))


## She runs to the wheel, opens the old sluice, and goes back through the long tunnel.
func _play_surge() -> void:
	_begin_part(4, SURGE_S)
	QuestState.begin_stage(QuestState.LAST_STAGE)
	await _run_for(SURGE_S * 0.4)
	assert_true(QuestState.choose(QuestState.SILENCE))
	await _run_for(10.0)
	player.place_at(LastWays.JUNCTION)
	while not _is_over():
		await _go([LastWays.TURN])
		await _go([LastWays.JUNCTION])


# Parts of the ways


## Along both quays, over the footbridge, and up to the bell room, with a talk now and then.
func _look_round_the_hall(talks: Array[StringName]) -> void:
	var ways: Array[Array] = [
		[Vector3(-4.3, QUAY_Y, 21.7), Vector3(-4.1, QUAY_Y, 20.2), Vector3(-3.7, QUAY_Y, 12.0), Vector3(-3.7, QUAY_Y, -10.0),
			Vector3(-4.6, QUAY_Y, -17.6)],
		[Vector3(-3.7, QUAY_Y, -10.0), Vector3(-3.7, QUAY_Y, 12.0), Vector3(-4.1, QUAY_Y, 20.2), Vector3(-4.3, QUAY_Y, 21.7), END_BRIDGE],
		[Vector3(3.6, QUAY_Y, 21.4), Vector3(3.6, QUAY_Y, 6.0), Vector3(3.6, QUAY_Y, 21.4), END_BRIDGE],
	]
	player.place_at(END_BRIDGE)
	var talk_every_s: float = (_part_ends_s - _now_s()) / (talks.size() + 1)
	var next_talk_s: float = _now_s() + talk_every_s
	var left: Array[StringName] = talks.duplicate()
	var index: int = 0
	while not _is_over():
		if index % 4 < 3:
			var points: Array[Vector3] = []
			points.assign(ways[index % 4])
			await _go(points)
		else:
			await _walk(end_bridge_to_bell_room())
			await _walk([WalkStep.wait(_between(LOOKS_ROUND_S))])
			await _walk(bell_room_to_end_bridge())
		index += 1
		if not left.is_empty() and _now_s() >= next_talk_s:
			next_talk_s += talk_every_s
			await _talk(left.pop_front())


func _back(points: Array[Vector3]) -> Array[Vector3]:
	var back: Array[Vector3] = points.slice(0, -1)
	back.reverse()
	return back


## A way at a walk, or now and then at a run, and a look round at its end.
func _go(points: Array[Vector3]) -> void:
	var gait: WalkStep.Gait = WalkStep.Gait.RUN if _random.randf() < RUNS_SHARE else WalkStep.Gait.WALK
	var route: Array[WalkStep] = []
	for point: Vector3 in points:
		route.append(WalkStep.to(point, gait).at_any_height())
	route.append(WalkStep.wait(_between(LOOKS_ROUND_S)))
	await _walk(route)


## Step by step, so that the part ends in time and she can fail in the middle.
func _walk(route: Array[WalkStep]) -> void:
	for step: WalkStep in route:
		if _is_over():
			return
		if not _failures.is_empty() and _part == 3 and _now_s() > _part_ends_s - SEARCH_S + _failures[0]:
			_failures.pop_front()
			_end_hunt()
			QuestState.report_failure(&"hits")
			await _run_for(3.0)
			return
		var result: WalkResult = await walker.walk([step] as Array[WalkStep])
		if not result.is_ok():
			fail_test(result.describe())
			_part_ends_s = 0.0
			return


## Both stand, and what they say takes as long as it takes. She learns from it what she learns in the game.
func _talk(id: StringName) -> void:
	var talk: Talks.Talk = Talks.find(id)
	for line: StringName in talk.lines:
		VoicePlayer.play(line, player)
	for fact: StringName in talk.get_facts():
		QuestState.learn(fact)
	while VoicePlayer.is_talking():
		await _run_for(0.5)


func _run_for(seconds: float) -> void:
	for step: int in ceili(seconds / WalkClock.STEP_S):
		await get_tree().physics_frame


# Time and danger


func _now_s() -> float:
	return _ticks * WalkClock.STEP_S


func _begin_part(part: int, seconds: float) -> void:
	_part = part
	_part_ends_s = _now_s() + seconds


func _is_over() -> bool:
	return _now_s() >= _part_ends_s


func _between(range_s: Vector2) -> float:
	return _random.randf_range(range_s.x, range_s.y)


func _on_tick() -> void:
	_ticks += 1
	_until_hunt_s -= WalkClock.STEP_S
	if _until_hunt_s <= 0.0:
		_until_hunt_s = _between(HUNTS_EVERY_S)
		_hunt_left_s = _between(HUNT_S)
		_hunter._state = Enemy.State.SEARCH
		_hunter.global_position = player.global_position + Vector3.RIGHT * _between(HUNTER_AT_M)
	elif _hunt_left_s > 0.0:
		_hunt_left_s -= WalkClock.STEP_S
		if _hunt_left_s <= 0.0:
			_end_hunt()


func _end_hunt() -> void:
	_hunt_left_s = 0.0
	_hunter._state = Enemy.State.IDLE
	_hunter.global_position = Vector3(0.0, -200.0, 0.0)


func _on_line_began(id: StringName) -> void:
	if not _whispers.is_empty() and _now_s() - _whispers[-1].ended_s < 1.5:
		_whispers[-1].end += ", before %s" % id
	if String(id).contains("_%s_" % Asides.MANTRA):
		var one: Whisper = Whisper.new()
		one.line = id
		one.part = _part
		one.began_s = _now_s()
		_whispers.append(one)


func _on_line_ended(id: StringName) -> void:
	if not _whispers.is_empty() and _whispers[-1].line == id and _whispers[-1].ended_s == INF:
		var one: Whisper = _whispers[-1]
		one.ended_s = _now_s()
		one.is_whole = one.ended_s - one.began_s >= _asides._length_of(id)
		one.is_heard = one.ended_s - one.began_s >= _asides._length_of(id) * _asides.mantra_heard_from
		if _asides._is_in_danger(player.get_target_body(), _asides.mantra_ends_m):
			one.end += ", in danger"
		if player.velocity.length() > BALANCE.walk_speed_m_s * Asides.RUNS_TIMES or player.get_motion() != Player.Motion.WALK:
			one.end += ", at a run, a climb or a swim"
		for moment: Asides.Moment in _asides._moments.values():
			if moment.left_s > 0.0:
				one.end += ", for a remark of \"%s\"" % moment.name


func _on_bell_rang(_duration: float) -> void:
	if not _whispers.is_empty() and _now_s() - _whispers[-1].began_s < _asides._length_of(_whispers[-1].line):
		_whispers[-1].end += ", by the bell"
