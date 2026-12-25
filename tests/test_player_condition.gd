extends PlayerTest
## Hits, the air under water, and the way back to the checkpoint: criterion 2.8 of the Roadmap.

## The basin is in the middle, and the dry floor beside it.
const BED: Vector3 = Vector3(0.0, -1.45, 0.0)
const DRY: Vector3 = Vector3(30.0, 0.5, 0.0)
const CHECKPOINT: Vector3 = Vector3(34.0, 0.5, 3.0)
const CHECKPOINT_YAW: float = 1.2
const SOUNDS: Array[StringName] = [&"hurt", &"breath_strained", &"breath_gasp"]
## Longer than the picture takes to go dark or to come back.
const FADE_S: float = 1.0

var condition: PlayerCondition
var _found_sounds: Dictionary[StringName, AudioStream] = {}
var _clock: WalkClock = WalkClock.new()


## Sounds that nobody hears, so that the tests can tell which one is played where.
func before_all() -> void:
	super()
	_clock.speed_up()
	for name: StringName in SOUNDS:
		_found_sounds[name] = Sounds.of(name)
		var stream: AudioStreamWAV = AudioStreamWAV.new()
		stream.mix_rate = 8000
		var silence: PackedByteArray = PackedByteArray()
		silence.resize(8000 * 60)
		stream.data = silence
		Sounds._streams[name] = stream


func after_all() -> void:
	for name: StringName in SOUNDS:
		Sounds._streams[name] = _found_sounds[name]
	_clock.restore()
	super()


func before_each() -> void:
	add_block(BED, Vector3(40.0, 0.5, 40.0))
	# A passage whose ceiling is under water in a surge.
	add_block(Vector3(0.0, 5.0, 0.0), Vector3(3.0, 3.4, 12.0))
	for side: float in [-1.0, 1.0]:
		add_block(Vector3(side * 2.0, 5.0, 0.0), Vector3(1.0, 6.45, 12.0))
	add_block(DRY + Vector3.RIGHT * 2.0, Vector3(16.0, 0.5, 20.0))
	await start_at(DRY)
	condition = player.get_node("Condition")
	QuestState.set_checkpoint(1, Transform3D(Basis(Vector3.UP, CHECKPOINT_YAW), CHECKPOINT))
	watch_signals(player)


## Under the ceiling, with the water above it.
func _go_under_water() -> void:
	WaterSystem.set_state_immediately(WaterSystem.State.DROUGHT)
	player.place_at(BED)
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	assert_true(await until(player.is_under_water, 1.0), "she is held under water")


func _hit(from: Vector3 = Vector3(100.0, 1.0, 0.0)) -> void:
	player.get_target_body().hit(from)


func _hit_and_wait(count: int) -> void:
	for index: int in count:
		_hit()
		await _wait(BALANCE.hit_pause_s + 0.05)


func _wait(seconds: float) -> void:
	await ticks(roundi(seconds / TICK_S))


func _has_failed() -> bool:
	return get_signal_emit_count(player, "player_failed") > 0


func _is_at_checkpoint() -> bool:
	return feet().distance_to(CHECKPOINT) < 0.01


func _cover() -> ColorRect:
	return condition.get_node("Picture/Cover")


func _shown(parameter: StringName) -> Variant:
	return (_cover().material as ShaderMaterial).get_shader_parameter(parameter)


func _is_muffled() -> bool:
	return AudioServer.is_bus_effect_enabled(AudioServer.get_bus_index(&"World"), 0)


func _sound(name: StringName) -> AudioStreamPlayer:
	for sound: AudioStreamPlayer in condition.find_children("*", "AudioStreamPlayer", true, false):
		if sound.stream == Sounds.of(name):
			return sound
	return null


# Hits


func test_the_third_hit_leads_back_with_all_hits_restored() -> void:
	for failure: int in [1, 2]:
		await _hit_and_wait(2)
		assert_eq(condition.get_hits(), 2)
		await _wait(5.0)
		assert_signal_emit_count(player, "player_failed", failure - 1, "two hits are not too many")
		assert_true(player.takes_keys())
		_hit()
		assert_false(player.takes_keys(), "the third one is")
		assert_true(await until(_is_at_checkpoint, FADE_S), "back at the checkpoint")
		assert_signal_emit_count(player, "player_failed", failure)
		assert_signal_emitted_with_parameters(player, "player_failed", [&"hits"])
		assert_almost_eq(player.rotation.y, CHECKPOINT_YAW, 0.001)
		assert_eq(condition.get_hits(), 0)
		assert_true(player.takes_keys())
		player.place_at(DRY)


func test_hits_within_the_pause_do_not_count() -> void:
	_hit()
	for index: int in 5:
		_hit()
		await _wait(BALANCE.hit_pause_s / 6.0)
	assert_eq(condition.get_hits(), 1)
	await _wait(BALANCE.hit_pause_s / 6.0 + 0.05)
	_hit()
	assert_eq(condition.get_hits(), 2, "the pause is over, and the hits in it did not make it longer")


func test_only_a_new_checkpoint_restores_hits() -> void:
	await _hit_and_wait(2)
	QuestState.reach_checkpoint(1, Transform3D(Basis.IDENTITY, DRY))
	assert_eq(condition.get_hits(), 2, "the same one again does not")
	await _wait(30.0)
	assert_eq(condition.get_hits(), 2, "nor does time")
	QuestState.reach_checkpoint(2, Transform3D(Basis.IDENTITY, DRY))
	assert_eq(condition.get_hits(), 0)
	await _hit_and_wait(2)
	assert_false(_has_failed())
	_hit()
	await _wait(FADE_S)
	assert_true(_has_failed())


func test_the_picture_shows_where_a_blow_came_from() -> void:
	player.turn_to(0.7, 0.2)
	var sides: Dictionary[Vector3, Vector2] = {
		Vector3.FORWARD: Vector2.UP, Vector3.BACK: Vector2.DOWN,
		Vector3.LEFT: Vector2.LEFT, Vector3.RIGHT: Vector2.RIGHT,
	}
	for side: Vector3 in sides:
		condition.restore()
		_hit(player.global_position + player.global_basis * (side * 1.2) + Vector3.UP)
		await ticks(1)
		var blow: Vector2 = _shown(&"blow")
		assert_gt(blow.dot(sides[side]), 0.9, "a blow from %s" % side)
	# As she turns to the right, what was on her right comes before her.
	player.turn_to(player.rotation.y - PI * 0.5)
	await ticks(1)
	var turned: Vector2 = _shown(&"blow")
	assert_gt(turned.dot(Vector2.UP), 0.8)
	await _wait(2.0)
	turned = _shown(&"blow")
	assert_eq(turned, Vector2.ZERO, "only for a moment")


func test_the_jolt_does_not_change_where_she_looks() -> void:
	var camera: Camera3D = player.get_node("Camera")
	player.turn_to(0.7, 0.3)
	await ticks(2)
	var ahead: Vector3 = -camera.global_basis.z
	var eyes: Vector3 = player.get_eyes()
	_hit(player.global_position + player.global_basis.x)
	var greatest_tilt: float = 0.0
	for index: int in 5:
		await get_tree().process_frame
		greatest_tilt = maxf(greatest_tilt, absf(camera.rotation.z))
		assert_almost_eq(-camera.global_basis.z, ahead, Vector3.ONE * 0.0001)
		assert_almost_eq(player.get_eyes(), eyes, Vector3.ONE * 0.0001)
	assert_gt(greatest_tilt, 0.001, "the picture tilts")
	await _wait(1.0)
	await get_tree().process_frame
	assert_almost_eq(camera.rotation.z, 0.0, 0.0001, "and is upright again")
	assert_eq(Vector2(camera.h_offset, camera.v_offset), Vector2.ZERO)


func test_the_edge_stays_darker_after_every_hit() -> void:
	var left: Array[float] = [0.0]
	for hits: int in [1, 2]:
		_hit()
		await ticks(1)
		assert_gt(float(_shown(&"hurt")), 0.95, "it darkens at once")
		await _wait(1.0)
		assert_gt(float(_shown(&"hurt")), left[-1] + 0.4, "and clears slowly")
		await _wait(8.0)
		assert_true(_cover().visible)
		left.append(float(_shown(&"hurt")))
		assert_between(left[-1], left[-2] + 0.2, 0.8, "after %d" % hits)
	QuestState.reach_checkpoint(2, Transform3D(Basis.IDENTITY, DRY))
	await _wait(6.0)
	assert_false(_cover().visible, "a checkpoint clears it")


# Air


func test_twenty_seconds_under_water_lead_back() -> void:
	await _hit_and_wait(2)
	await _go_under_water()
	assert_eq(condition.get_hits(), 2, "drowning restores these too")
	var under_s: float = 0.0
	while player.takes_keys() and under_s < BALANCE.air_s + 5.0:
		await ticks(1)
		under_s += TICK_S
	assert_almost_eq(under_s, BALANCE.air_s, 0.1)
	assert_true(player.is_under_water(), "she was there all the time")
	assert_true(await until(_is_at_checkpoint, FADE_S), "back at the checkpoint")
	assert_signal_emit_count(player, "player_failed", 1)
	assert_signal_emitted_with_parameters(player, "player_failed", [&"drowned"])
	assert_eq(condition.get_hits(), 0)
	assert_eq(condition.get_air_s(), BALANCE.air_s)


func test_nineteen_seconds_do_not_and_the_air_comes_back() -> void:
	await _go_under_water()
	await _wait(BALANCE.air_s - 1.0)
	assert_true(player.takes_keys())
	assert_almost_eq(condition.get_air_s(), 1.0, 0.1)
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	assert_true(await until(func() -> bool: return not player.is_under_water(), 0.2), "she comes up")
	var before: float = condition.get_air_s()
	await _wait(BALANCE.air_recovery_s * 0.5)
	assert_almost_eq(condition.get_air_s(), before + BALANCE.air_s * 0.5, 0.2, "half the time, half the air")
	await _wait(BALANCE.air_recovery_s * 0.5)
	assert_eq(condition.get_air_s(), BALANCE.air_s)
	assert_false(_has_failed())


func test_air_that_has_come_back_counts_for_the_next_time() -> void:
	await _go_under_water()
	await _wait(15.0)
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	await _wait(1.0)
	var air: float = condition.get_air_s()
	assert_between(air, 10.0, 13.0, "some of it")
	await _go_under_water()
	await _wait(air - 0.5)
	assert_true(player.takes_keys())
	await _wait(1.0)
	assert_false(player.takes_keys())
	await until(_has_failed, FADE_S)
	assert_true(_has_failed())


func test_full_air_also_at_a_checkpoint_under_water() -> void:
	await _go_under_water()
	QuestState.set_checkpoint(1, Transform3D(Basis.IDENTITY, feet()))
	assert_true(await until(_has_failed, BALANCE.air_s + FADE_S))
	assert_eq(condition.get_air_s(), BALANCE.air_s)
	assert_true(player.takes_keys())
	await _wait(BALANCE.air_s - 0.5)
	assert_true(player.is_under_water())
	assert_true(player.takes_keys(), "she could swim all this time")
	assert_signal_emit_count(player, "player_failed", 1)
	await _wait(1.0)
	assert_false(player.takes_keys())


func test_the_view_narrows_as_the_air_gets_less() -> void:
	await _go_under_water()
	var before: float = 0.0
	for quarter: int in 3:
		await _wait(BALANCE.air_s * 0.25)
		assert_true(_cover().visible)
		assert_gt(float(_shown(&"breathless")), before + 0.2)
		before = _shown(&"breathless")


# Failure


func test_nothing_reaches_her_while_the_picture_is_dark() -> void:
	await _hit_and_wait(2)
	player.place_at(DRY)
	_hit()
	press(KEY_W)
	var target: Target = player.get_target_body()
	var ticks_dark: int = 0
	while not _has_failed() and ticks_dark < 600:
		ticks_dark += 1
		_hit()
		assert_null(Target.find_player(get_tree()), "nobody notices her")
		assert_eq(condition.get_hits(), 3)
		await ticks(1)
	assert_signal_emit_count(player, "player_failed", 1)
	assert_almost_eq(float(_shown(&"darkness")), 1.0, 0.001, "the picture was black before she was moved")
	assert_eq(feet(), CHECKPOINT, "W did nothing before")
	assert_true(target.is_active)
	assert_eq(Target.find_player(get_tree()), target)
	await _wait(FADE_S)
	assert_gt(feet().distance_to(CHECKPOINT), 1.0, "and works again")
	_hit()
	assert_eq(condition.get_hits(), 1)


func test_she_stands_still_until_the_picture_is_black() -> void:
	await _hit_and_wait(2)
	_hit()
	press(KEY_W)
	var start: Vector3 = feet()
	var ticks_dark: int = 0
	while not _has_failed() and ticks_dark < 200:
		assert_eq(feet(), start)
		await ticks(1)
		ticks_dark += 1
	assert_almost_eq(ticks_dark * TICK_S, 0.8, 0.1)


func test_the_water_stands_as_at_the_checkpoint() -> void:
	WaterSystem.request_state(WaterSystem.State.SURGE)
	await _wait(5.0)
	await _hit_and_wait(3)
	assert_true(_has_failed())
	assert_eq(WaterSystem.get_state(), WaterSystem.State.WORKING)
	assert_false(WaterSystem.is_moving())
	assert_eq(WaterSystem.get_height(), BALANCE.water_level_working_m)


func test_the_air_does_not_run_out_during_a_failure() -> void:
	await _go_under_water()
	await _wait(BALANCE.air_s - 3.4)
	await _hit_and_wait(2)
	_hit()
	assert_true(await until(_has_failed, FADE_S))
	await _wait(3.0)
	assert_signal_emit_count(player, "player_failed", 1)
	assert_signal_emitted_with_parameters(player, "player_failed", [&"hits"])


## A key of the owner or a menu, for example.
func test_is_clean_when_something_else_sends_her_to_a_checkpoint() -> void:
	await _go_under_water()
	await _wait(12.0)
	await _hit_and_wait(2)
	QuestState.report_failure(&"")
	assert_eq(condition.get_hits(), 0)
	assert_eq(condition.get_air_s(), BALANCE.air_s)
	await ticks(3)
	assert_true(_is_at_checkpoint())
	assert_false(_cover().visible)
	assert_false(_is_muffled())
	assert_false(_sound(&"breath_gasp").playing)


func test_a_failure_that_has_begun_ends_with_the_checkpoint() -> void:
	await _hit_and_wait(2)
	_hit()
	await _wait(0.4)
	assert_false(player.takes_keys())
	QuestState.report_failure(&"")
	assert_true(player.takes_keys())
	assert_true(player.get_target_body().is_active)
	await _wait(3.0)
	assert_signal_not_emitted(player, "player_failed")
	assert_false(_cover().visible)


# The picture and the sounds


func test_nothing_is_drawn_without_a_reason() -> void:
	for index: int in 3:
		await get_tree().process_frame
	await ticks(2)
	assert_false(_cover().visible)
	press(KEY_W)
	await _wait(1.0)
	assert_false(_cover().visible, "while she walks")
	release(KEY_W)
	await _go_under_water()
	await ticks(5)
	assert_true(_cover().visible)
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	await _wait(1.0)
	assert_false(_cover().visible, "with all her air again")
	await _hit_and_wait(3)
	assert_true(_has_failed())
	await _wait(FADE_S)
	assert_false(_cover().visible, "after a failure")


func test_covers_the_whole_picture_and_lets_the_mouse_through() -> void:
	assert_eq(_cover().get_global_rect(), _cover().get_viewport_rect())
	assert_eq(_cover().mouse_filter, Control.MOUSE_FILTER_IGNORE)


func test_the_world_is_muffled_only_under_water() -> void:
	assert_false(_is_muffled())
	await _go_under_water()
	await ticks(2)
	assert_true(_is_muffled())
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	await ticks(3)
	assert_false(_is_muffled())
	await _go_under_water()
	await ticks(2)
	assert_true(_is_muffled())
	remove_child(player)
	assert_false(_is_muffled(), "nobody is there to hear it")
	add_child(player)
	await ticks(2)
	assert_true(_is_muffled())


func test_a_hit_hurts_aloud() -> void:
	var sound: AudioStreamPlayer = _sound(&"hurt")
	assert_eq(sound.bus, &"Own")
	assert_false(sound.playing)
	_hit()
	assert_true(sound.playing)
	sound.stop()
	_hit()
	assert_false(sound.playing, "not within the pause")


func test_breath_gets_louder_and_ends_with_a_gasp() -> void:
	await _go_under_water()
	var breath: AudioStreamPlayer = _sound(&"breath_strained")
	var gasp: AudioStreamPlayer = _sound(&"breath_gasp")
	assert_eq([breath.bus, gasp.bus], [&"Own", &"Own"])
	await _wait(BALANCE.air_s * 0.5 - 0.5)
	assert_false(breath.playing, "in the first half")
	await _wait(2.0)
	assert_true(breath.playing)
	var before: float = breath.volume_linear
	assert_gt(before, 0.0)
	await _wait(5.0)
	assert_gt(breath.volume_linear, before + 0.3)
	assert_false(gasp.playing)
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	await _wait(1.0)
	assert_true(gasp.playing)
	assert_false(breath.playing)


func test_no_gasp_after_a_moment_under_water() -> void:
	await _go_under_water()
	await _wait(1.0)
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	await _wait(1.0)
	assert_false(player.is_under_water())
	assert_false(_sound(&"breath_gasp").playing)
