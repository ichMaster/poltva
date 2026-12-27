extends CharactersLevelTest
## The sluice needs two people. Ostap goes down to its bolt by his own short way as soon as she is on
## her way to the wheel, and is there in time. Once the sluice is open the water cuts him off: he calls
## his last words up to her, his lantern goes out, and he is gone. If she rings the bell after all, or
## fails before the choice, he is in his room again.

const TRUTH: StringName = QuestState.TRUTH
const SILENCE: StringName = QuestState.SILENCE
const IN_HIS_ROOM: Vector3 = Vector3(-8.7, PLATFORM_Y, -94.85)
## In between his two places in the room. As soon as the water rises he gets up and steps from one to the other.
const AT_HOME: Vector3 = Vector3(-8.68, PLATFORM_Y, -93.65)
const HOME_M: float = 0.12
const AT_HANDLE: Vector3 = Vector3(5.1, PLATFORM_Y, -84.0)
## Where she comes back to after the silence.
const TUNNEL_BEGINS: Vector3 = Vector3(-23.9, 6.2, -86.5)
## Above the porch, where he sets out.
const ON_GALLERY: Vector3 = Vector3(-13.3, 5.3, -92.8)
## He may come this much later than she does.
const LATE_S: float = 4.0
const AT_BOLT_WITHIN_S: float = 20.0
## From her place at the wheel its hub hides whatever is nearer to its axis than this, seen from above.
const PAST_HUB_DEG: float = 11.0


func after_each() -> void:
	super()
	QuestState.start_level(Transform3D.IDENTITY)


func _ostap() -> Ostap:
	return _find("Ostap") as Ostap


func _bolt() -> Vector3:
	return _ostap().after_silence.global_position


func _back_door() -> BackDoor:
	return level.find_child("BackDoor", true, false) as BackDoor


func _sluice() -> OldSluice:
	return level.find_children("*", "OldSluice", true, false)[0] as OldSluice


func _ticks(seconds: float) -> void:
	await wait_physics_frames(roundi(seconds * 60.0))


## The dam cracks and the water rises.
func _crack() -> void:
	QuestState.begin_stage(QuestState.LAST_STAGE)
	WaterSystem.request_state(SURGE)
	await wait_physics_frames(1)


## She turns the wheel as if E were held.
func _open_the_sluice() -> void:
	while QuestState.get_choice().is_empty():
		_sluice().turn(1.0 / 60.0)
		await get_tree().physics_frame


## She stands on the gallery until he is at the bolt.
func _let_him_come() -> void:
	player.place_at(ON_GALLERY)
	for tick: int in roundi(AT_BOLT_WITHIN_S * 60.0):
		await get_tree().physics_frame
		if _ostap().is_at_sluice():
			return
	fail_test("he is still at %.2v" % _ostap().global_position)


func _looks_at(ostap: Ostap, place: Vector3) -> bool:
	var way: Vector3 = (place - ostap.global_position) * Vector3(1.0, 0.0, 1.0)
	return -ostap.get_figure().global_basis.z.normalized().dot(way.normalized()) > 0.99


func _look_at(ostap: Ostap) -> void:
	var way: Vector3 = ostap.global_position + Vector3.UP - player.get_eyes()
	player.turn_to(atan2(-way.x, -way.z), atan2(way.y, Vector2(way.x, way.z).length()))


## The light of his lantern, or null if it does not shine.
func _lantern_of(ostap: Ostap) -> OmniLight3D:
	for node: Node in ostap.find_children("*", "OmniLight3D", true, false):
		if (node as OmniLight3D).is_visible_in_tree():
			return node as OmniLight3D
	return null


func _assert_at_home(title: String) -> void:
	var ostap: Ostap = _ostap()
	assert_almost_eq(ostap.global_position, AT_HOME, Vector3.ONE * HOME_M, "in his room %s" % title)
	assert_false(ostap.is_at_sluice(), title)
	assert_null(_lantern_of(ostap), "without his lantern %s" % title)


func _assert_gone(title: String) -> void:
	var ostap: Ostap = _ostap()
	assert_true(ostap.is_gone(), title)
	assert_false(ostap.is_visible_in_tree(), title)
	assert_false(ostap in _all(), title)
	assert_false(ostap.can_talk(), title)


# On his way


## Watches him in every tick while she walks.
class Watch:
	extends Node

	var test: Node
	var ostap: Ostap
	var her: Player
	var seconds: float = 0.0
	var set_out_s: float = INF
	var arrived_s: float = INF
	var nearest_to_her: float = INF
	var problems: PackedStringArray = []

	func _physics_process(delta: float) -> void:
		seconds += delta
		if is_inf(set_out_s) and ostap.global_position.distance_to(AT_HOME) > 2.0 * HOME_M:
			set_out_s = seconds
		if is_inf(arrived_s) and ostap.is_at_sluice():
			arrived_s = seconds
		if not ostap.is_on_the_way():
			return
		nearest_to_her = minf(nearest_to_her, ostap.global_position.distance_to(her.global_position))
		var feet: Vector3 = ostap.global_position
		var ground: float = test.call(&"_ground_below", feet)
		if absf(ground - feet.y) > 0.1:
			problems.append("not on the ground at %.2v" % feet)
		var touched: PackedStringArray = test.call(&"_touched", feet, 0.2)
		if not touched.is_empty():
			problems.append("in %s at %.2v" % [touched, feet])


func _watch_him() -> Watch:
	var watch: Watch = Watch.new()
	watch.test = self
	watch.ostap = _ostap()
	watch.her = player
	add_child_autofree(watch)
	return watch


## From his room, by the way that she knows. He goes when she is above the porch.
func test_he_is_at_the_bolt_when_she_comes_to_the_wheel(gait: WalkStep.Gait = use_parameters([
		WalkStep.Gait.RUN, WalkStep.Gait.WALK])) -> void:
	QuestState.learn(KeeperDoor.TOLD)
	player.place_at(IN_HIS_ROOM)
	await wait_physics_frames(2)
	await _crack()
	var watch: Watch = _watch_him()
	assert_false(_back_door().is_open())
	var result: WalkResult = await walker.walk(LastWays.to_wheel(gait))
	assert_true(result.is_ok(), result.describe())
	var at_wheel_s: float = watch.seconds
	_clock.speed_up()
	for tick: int in roundi(LATE_S * 60.0):
		if _ostap().is_at_sluice():
			break
		await get_tree().physics_frame
	_clock.restore()
	gut.p("he sets out after %.1f s and is there after %.1f s, she after %.1f s, nearest %.1f m" % [
		watch.set_out_s, watch.arrived_s, at_wheel_s, watch.nearest_to_her])
	assert_lt(watch.arrived_s, at_wheel_s, "he is there before her, so the bolt never moves by itself")
	assert_eq(watch.problems, PackedStringArray())
	assert_gt(watch.nearest_to_her, 0.6, "he does not get in her way")
	assert_true(_back_door().is_open(), "he has opened the door of the porch")
	assert_not_null(_lantern_of(_ostap()), "with his lantern")
	assert_almost_eq(_ostap().global_position, _bolt(), Vector3.ONE * 0.01)


func test_his_place_at_the_bolt() -> void:
	await wait_physics_frames(2)
	var feet: Vector3 = _bolt()
	assert_almost_eq(_ground_below(feet), feet.y, 0.02, "he stands on the ground")
	assert_eq(_touched(feet, BODY_M - 0.02), PackedStringArray(), "he is in nothing solid")
	assert_eq(Zone.number_at(get_tree(), feet), 6)
	var to_him: Vector3 = feet - LastWays.AT_WHEEL
	assert_gt(rad_to_deg(atan2(to_him.x, -to_him.z)), PAST_HUB_DEG, "she sees him beside the hub of the wheel")


## While she is below in the porch or anywhere else he waits, and before the crack he stays in his room.
func test_he_sets_out_only_when_she_goes_up_in_the_last_stage() -> void:
	player.place_at(ON_GALLERY)
	await _ticks(2.0)
	_assert_at_home("before the dam cracks")
	player.place_at(Vector3(-11.0, PLATFORM_Y, -94.85))
	await _crack()
	_clock.speed_up()
	for place: Vector3 in [Vector3(-11.0, PLATFORM_Y, -94.85), Vector3(-13.3, PLATFORM_Y, -97.2), AT_HANDLE] as Array[Vector3]:
		player.place_at(place)
		await _ticks(2.0)
		assert_eq(_lantern_of(_ostap()), null, "she is at %.1v" % place)
		assert_false(_ostap().is_at_sluice())
	player.place_at(ON_GALLERY)
	await _ticks(0.5)
	_clock.restore()
	assert_true(_ostap().is_on_the_way())
	assert_not_null(_lantern_of(_ostap()))


## He works at the bolt, looks up as soon as she stands at the wheel, and goes on when she leaves it.
func test_he_looks_up_when_she_is_at_the_wheel() -> void:
	await _crack()
	_clock.speed_up()
	await _let_him_come()
	player.place_at(TUNNEL_BEGINS)
	await _ticks(1.5)
	assert_true(_looks_at(_ostap(), _bolt() + Vector3.LEFT), "at the bolt")
	assert_eq(_ostap().get_clip(), Ostap.WORKS)
	player.place_at(LastWays.AT_WHEEL)
	await _ticks(1.5)
	assert_true(_looks_at(_ostap(), player.global_position), "up to her")
	assert_ne(_ostap().get_clip(), Ostap.WORKS)
	player.place_at(TUNNEL_BEGINS)
	await _ticks(1.5)
	_clock.restore()
	assert_true(_looks_at(_ostap(), _bolt() + Vector3.LEFT), "at the bolt again")
	assert_eq(_ostap().get_clip(), Ostap.WORKS)


## With a debug key, or in a test: he is on his way then as well.
func test_the_silence_without_her_brings_him_to_the_bolt_too() -> void:
	player.place_at(AT_HANDLE)
	await _crack()
	QuestState.choose(SILENCE)
	_clock.speed_up()
	await _ticks(AT_BOLT_WITHIN_S)
	_clock.restore()
	assert_almost_eq(_ostap().global_position, _bolt(), Vector3.ONE * 0.01)


# After the silence


## Both talks in their order, each once, and to their end, although she is far above him and holds a
## weapon. She stands at the wheel, or where the tunnel begins.
func test_he_calls_his_last_words_up_to_her(place: Vector3 = use_parameters([LastWays.AT_WHEEL, TUNNEL_BEGINS])) -> void:
	await _crack()
	_clock.speed_up()
	await _let_him_come()
	player.place_at(LastWays.AT_WHEEL)
	await _ticks(1.0)
	var heard: Array[StringName] = []
	var note: Callable = func(line: StringName) -> void: heard.append(line)
	VoicePlayer.line_began.connect(note)
	await _open_the_sluice()
	player.place_at(place)
	player.get_target_body().holds_weapon = true
	var ostap: Ostap = _ostap()
	var words: Array[StringName] = [&"ostap_silence_01", &"myroslava_silence_01"]
	words.append_array(Talks.find(&"ostap_surge_1").lines + Talks.find(&"ostap_surge_2").lines)
	assert_eq(words.size(), 7)
	var burns_s: float = 0.0
	var told_s: float = 0.0
	var last_began_s: float = 0.0
	for tick: int in 60 * 90:
		await get_tree().physics_frame
		if _lantern_of(ostap) != null:
			burns_s = tick / 60.0
		if ostap.is_talking():
			told_s = tick / 60.0
			if heard.size() < words.size():
				last_began_s = told_s
			assert_gt(player.global_position.distance_to(ostap.global_position), BALANCE.talk_ends_at_m)
		if ostap.is_gone():
			break
	_clock.restore()
	VoicePlayer.line_began.disconnect(note)
	gut.p("his last word ends after %.2f s, the lantern goes out after %.2f s" % [told_s, burns_s])
	assert_eq(heard, words)
	var last_word: AudioStream = load(Lines.find(words[-1]).audio)
	assert_gt(told_s - last_began_s, last_word.get_length(), "the last one is said to its end")
	assert_almost_eq(told_s, burns_s, 4.0, "the water ends it")
	_assert_gone("under the water")


## She has run into the tunnel at once.
func test_he_does_not_call_after_her_when_she_is_far_away() -> void:
	await _crack()
	_clock.speed_up()
	await _let_him_come()
	await _open_the_sluice()
	player.place_at(Vector3(-23.9, 6.2, -60.0))
	var ostap: Ostap = _ostap()
	for tick: int in 60 * 90:
		assert_false(ostap.is_talking())
		if ostap.is_gone():
			break
		await get_tree().physics_frame
	_clock.restore()
	_assert_gone("while she is away")


## The water reaches the lantern at his belt. From then on he is gone as soon as she does not look there.
func test_his_lantern_goes_out_and_he_is_gone_when_she_looks_away() -> void:
	await _crack()
	_clock.speed_up()
	await _let_him_come()
	player.place_at(LastWays.AT_WHEEL)
	await _open_the_sluice()
	var ostap: Ostap = _ostap()
	var out_at_m: float = 0.0
	for tick: int in 60 * 90:
		await get_tree().physics_frame
		_look_at(ostap)
		var deep_m: float = WaterSystem.get_height_at(ostap.global_position) - ostap.global_position.y
		if _lantern_of(ostap) == null:
			out_at_m = deep_m
			break
		assert_false(ostap.is_gone())
		assert_false(ostap.can_talk(), "nobody gets to him to talk")
	gut.p("the lantern goes out when the water is %.2f m deep at him" % out_at_m)
	assert_between(out_at_m, 0.6, 1.1, "at his belt")
	await wait_physics_frames(30)
	assert_false(ostap.is_gone(), "not while she looks")
	assert_true(_looks_at(ostap, player.global_position))
	for tick: int in 60 * 8:
		if ostap.is_talking():
			await get_tree().physics_frame
	assert_false(ostap.is_talking(), "the last words come to their end")
	player.turn_to(PI)
	await wait_physics_frames(3)
	_clock.restore()
	_assert_gone("when she looks away")


## Whoever goes on looking sees nothing but the dark: at the latest he is gone when the water closes
## over him.
func test_he_is_gone_at_the_latest_when_the_water_closes_over_him() -> void:
	await _crack()
	_clock.speed_up()
	await _let_him_come()
	player.place_at(LastWays.AT_WHEEL)
	await _open_the_sluice()
	var ostap: Ostap = _ostap()
	var deepest_m: float = 0.0
	for tick: int in 60 * 90:
		await get_tree().physics_frame
		_look_at(ostap)
		if ostap.is_gone():
			break
		deepest_m = maxf(deepest_m, WaterSystem.get_height_at(ostap.global_position) - ostap.global_position.y)
	_clock.restore()
	_assert_gone("the settling chamber is full")
	assert_between(deepest_m, 1.2, 1.9)


# Back again


## She comes back from the gallery and rings the bell. Wherever he is by then, he leaves his room for the
## hall as if he had never gone anywhere else.
func test_the_truth_after_he_has_set_out(after_s: float = use_parameters([1.5, 5.0, 25.0])) -> void:
	QuestState.learn(KeeperDoor.TOLD)
	await _crack()
	_clock.speed_up()
	player.place_at(ON_GALLERY)
	await _ticks(after_s)
	assert_not_null(_lantern_of(_ostap()), "he has set out")
	player.place_at(AT_HANDLE)
	await wait_physics_frames(2)
	var was_at: Vector3 = _ostap().global_position
	assert_true(_is_hidden_from_her(was_at), "she does not see where he was, at %.1v" % was_at)
	QuestState.choose(TRUTH)
	await wait_physics_frames(1)
	_assert_at_home("after %.1f s" % after_s)
	assert_true(_is_hidden_from_her(_ostap().global_position), "nor that he is in his room")
	for tick: int in 60 * 100:
		await get_tree().physics_frame
		if _ostap().global_position == _ostap().after_truth.global_position:
			break
	_clock.restore()
	assert_almost_eq(_ostap().global_position, _ostap().after_truth.global_position, Vector3.ONE * 0.01, "he comes to the hall")
	assert_false(_ostap().is_gone())


## From the eyes of the player to his middle and to his head.
func _is_hidden_from_her(feet: Vector3) -> bool:
	for height_m: float in [0.9, 1.6] as Array[float]:
		var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			player.get_eyes(), feet + Vector3.UP * height_m, SOLID)
		if player.get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			return false
	return true


## The stage begins anew: he is in his room, the back door is bolted, and he sets out once more.
func test_a_failure_before_the_choice_brings_him_back(after_s: float = use_parameters([3.0, 25.0])) -> void:
	await _crack()
	_clock.speed_up()
	player.place_at(ON_GALLERY)
	await _ticks(after_s)
	QuestState.report_failure(&"too_late")
	await wait_physics_frames(2)
	_assert_at_home("after a failure %.1f s later" % after_s)
	assert_false(_back_door().is_open(), "bolted again")
	await _ticks(2.0)
	_assert_at_home("and he stays there")
	WaterSystem.request_state(SURGE)
	await _let_him_come()
	_clock.restore()
	assert_true(_back_door().is_open(), "and once more he has opened it")
	assert_not_null(_lantern_of(_ostap()))


## After the choice nothing brings him back.
func test_a_failure_after_the_silence_leaves_him_gone() -> void:
	await _crack()
	_clock.speed_up()
	await _let_him_come()
	player.place_at(LastWays.AT_WHEEL)
	await _open_the_sluice()
	await _ticks(2.0)
	QuestState.report_failure(&"drowned")
	await wait_physics_frames(2)
	_clock.restore()
	_assert_gone("after a failure")
