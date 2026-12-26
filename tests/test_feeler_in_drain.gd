extends FeelerTest
## The feeler in the drain, the first one that she sees: nothing tells of it before she is near, it
## rears up before her without striking, and then it is one of the others.
##
## The place is shallow water between two walls. The mouth of the drain is in the wall at x 2, and
## she comes from +z.

const SCRIPT: Script = preload("res://actors/feeler_in_drain.gd")
const FORD_BOTTOM_M: float = -2.0
const MOUTH: Vector3 = Vector3(2.0, -1.62, 0.0)
## Before the box that wakes it, in it, and near enough for it to rear up.
const FAR: Vector3 = Vector3(0.3, FORD_BOTTOM_M, 9.0)
const COMING: Vector3 = Vector3(0.3, FORD_BOTTOM_M, 5.0)
const NEAR: Vector3 = Vector3(0.3, FORD_BOTTOM_M, 2.6)

var feeler: FeelerInDrain
var other: Feeler
var her: Target


func before_each() -> void:
	await super()
	add_block(Vector3(0.5, FORD_BOTTOM_M, 0.0), Vector3(3.0, 0.5, 24.0))
	add_block(Vector3(-1.15, 3.0, 0.0), Vector3(0.3, 6.0, 24.0))
	add_block(Vector3(2.15, 3.0, 0.0), Vector3(0.3, 6.0, 24.0))
	WaterSystem.set_state_immediately(DROUGHT)
	add_deep_water([Rect2(-0.7, -11.7, 2.4, 23.4)], -1.5)
	await ticks(2)
	her = add_target(FAR)
	var node: Node = FEELER.instantiate()
	node.set_script(SCRIPT)
	feeler = node as FeelerInDrain
	var mouth: Marker3D = add_marker(MOUTH)
	mouth.rotation.y = PI * 0.5
	feeler.mouth = mouth
	var wakes: FeelerBounds = FeelerBounds.new()
	wakes.kind = FeelerBounds.Kind.WAKES
	wakes.size = Vector3(3.0, 6.0, 12.0)
	add_child_autofree(wakes)
	feeler.wakes_in = wakes
	feeler.refuge = add_marker(Vector3(0.5, -1.5, -10.0))
	feeler.route = [add_marker(Vector3(0.5, -1.5, -3.0)), add_marker(Vector3(0.5, -1.5, -6.0))]
	add_child_autofree(feeler)
	other = FEELER.instantiate()
	other.waits_for = feeler
	other.position = Vector3(0.5, -1.5, -9.0)
	add_child_autofree(other)
	await ticks(3)


func test_nothing_tells_of_it_before_she_comes() -> void:
	watch_signals(feeler)
	await ticks(120)
	NoiseBus.emit_noise(Vector3(0.3, FORD_BOTTOM_M, 0.0), 14.0, &"player_water")
	await ticks(30)
	assert_true(feeler.is_hidden())
	assert_false(feeler.visible)
	assert_false((feeler.get_node("Target") as Target).is_active, "nothing can hit it")
	assert_eq(count_sounds(feeler), 0)
	assert_gt(feeler.global_position.x, MOUTH.x + 1.0, "in the wall")
	assert_true(other.is_lurking())
	assert_lt(other.global_position.y, WaterSystem.get_height() - Feeler.HANGS_M - 0.1, "the others are below the surface")
	assert_signal_not_emitted(feeler, "came_out")


## She passes those that lie before the first one, however near and loud she is.
func test_the_others_hear_nothing_before_it_has_shown_itself() -> void:
	var beside: Vector3 = other.global_position + Vector3(0.6, 0.0, 0.6)
	for tick: int in 60:
		NoiseBus.emit_noise(beside, BALANCE.run_noise_radius_m, &"player_run")
		await ticks(1)
	assert_eq(other.get_state(), Enemy.State.IDLE)
	her.position = COMING
	assert_true(await until(func() -> bool: return feeler.is_lurking(), 1.0))
	her.position = NEAR
	assert_true(await until(feeler.has_shown_itself, 3.0))
	her.position = FAR
	NoiseBus.emit_noise(beside, BALANCE.run_noise_radius_m, &"player_run")
	assert_true(await until(func() -> bool: return other.get_state() != Enemy.State.IDLE, 1.0), "now it hears her")


func test_it_lies_in_wait_below_the_surface_and_rears_up_before_her() -> void:
	watch_signals(feeler)
	her.position = COMING
	assert_true(await until(func() -> bool: return feeler.is_lurking(), 1.0))
	await ticks(150)
	assert_true(feeler.is_lurking(), "it waits as long as she is not near")
	assert_almost_eq(feeler.global_position.x, MOUTH.x - FeelerInDrain.WAITS_AT_M, 0.1)
	assert_lt(feeler.global_position.y, WaterSystem.get_height() - Feeler.HANGS_M - 0.1)
	assert_signal_not_emitted(feeler, "came_out")
	assert_false(feeler.has_shown_itself())
	her.position = NEAR
	await ticks(2)
	assert_true(feeler.is_rearing_up())
	assert_signal_emit_count(feeler, "came_out", 1)
	assert_true(feeler.has_shown_itself())
	await ticks(60)
	assert_almost_eq(feeler.global_position.y, WaterSystem.get_height() - Feeler.HANGS_M, 0.05)
	assert_lt(rad_to_deg((-feeler.global_basis.z).angle_to((her.position - feeler.global_position).slide(Vector3.UP))), 10.0, "it looks at her")
	assert_false(other.is_lurking(), "the others show themselves too")


func test_whoever_keeps_still_or_leaves_at_once_is_not_attacked() -> void:
	watch_signals(feeler)
	await meet()
	# These steps are drowned out by its own splash.
	for step: int in floori(BALANCE.feeler_ambush_deaf_s / 0.4) - 1:
		NoiseBus.emit_noise(her.position, 14.0, &"player_water")
		await ticks(24)
	await ticks(roundi(BALANCE.feeler_ambush_s / TICK_S))
	assert_false(feeler.is_rearing_up())
	assert_eq(feeler.get_state(), Enemy.State.IDLE)
	await ticks(180)
	assert_lt(feeler.global_position.z, -1.5, "it swims on along its route")
	assert_signal_not_emitted(feeler, "strike_began")
	assert_signal_emit_count(feeler, "came_out", 1, "and shows itself only once")


func test_whoever_goes_on_is_hunted() -> void:
	watch_signals(her)
	await meet()
	await ticks(roundi(BALANCE.feeler_ambush_deaf_s / TICK_S) + 5)
	assert_eq(feeler.get_state(), Enemy.State.IDLE)
	assert_true(await until(func() -> bool:
		if Engine.get_physics_frames() % 20 == 0:
			NoiseBus.emit_noise(her.position, 14.0, &"player_water")
		return get_signal_emit_count(her, "was_hit") > 0, 5.0))


## Its whiskers find her although she makes no sound.
func test_whoever_comes_into_its_whiskers_is_attacked_at_once() -> void:
	watch_signals(feeler)
	await meet()
	her.position = Vector3(0.3, FORD_BOTTOM_M, 1.2)
	await ticks(roundi(BALANCE.enemy_notice_s / TICK_S) - 5)
	assert_eq(feeler.get_state(), Enemy.State.IDLE)
	await ticks(10)
	assert_eq(feeler.get_state(), Enemy.State.ATTACK)
	assert_signal_emit_count(feeler, "strike_began", 1)


func test_the_bell_does_not_wake_it_and_sends_it_away_later() -> void:
	her.position = COMING
	await ticks(150)
	QuestState.ring_bell()
	await ticks(10)
	assert_true(feeler.is_lurking(), "it goes on waiting")
	assert_eq(feeler.get_state(), Enemy.State.IDLE)
	her.position = NEAR
	await ticks(10)
	assert_true(feeler.is_lurking(), "also while she passes")
	assert_true(await until(feeler.is_rearing_up, BALANCE.bell_mask_s))
	assert_false(NoiseBus.is_masked(), "it rears up when the bell has faded")
	QuestState.ring_bell()
	assert_eq(feeler.get_state(), Enemy.State.RETREAT)
	await ticks(240)
	assert_lt(plan_distance(feeler, feeler.refuge.global_position), 0.2, "in its refuge like the others")


func test_a_harpoon_drives_it_off() -> void:
	await meet()
	(feeler.get_node("Target") as Target).hit(her.position)
	assert_eq(feeler.get_state(), Enemy.State.RETREAT)
	assert_false(feeler.is_rearing_up())
	await ticks(200)
	assert_lt(feeler.global_position.z, -4.0)


func test_it_stays_inside_in_higher_water_and_comes_along_when_the_water_rises() -> void:
	WaterSystem.set_state_immediately(WORKING)
	her.position = NEAR
	await ticks(60)
	assert_true(feeler.is_hidden())
	assert_false(other.is_lurking(), "in higher water nobody waits for it")
	WaterSystem.set_state_immediately(DROUGHT)
	await meet()
	WaterSystem.request_state(WORKING)
	await until(func() -> bool: return not WaterSystem.is_moving(), 45.0)
	await ticks(60)
	assert_almost_eq(feeler.global_position.y, -Feeler.HANGS_M, 0.05)


func test_after_a_failure_it_waits_again_unless_she_has_seen_it() -> void:
	her.position = COMING
	await ticks(150)
	QuestState.checkpoint_restored.emit(4, Transform3D.IDENTITY)
	assert_true(feeler.is_hidden(), "she has not seen it yet")
	her.position = FAR
	await ticks(30)
	assert_true(feeler.is_hidden())
	await meet()
	await ticks(400)
	her.position = FAR
	QuestState.checkpoint_restored.emit(4, Transform3D.IDENTITY)
	assert_false(feeler.is_hidden())
	assert_eq(feeler.get_state(), Enemy.State.IDLE)
	assert_almost_eq(feeler.global_position, Vector3(MOUTH.x - FeelerInDrain.WAITS_AT_M, -1.5 - Feeler.HANGS_M, 0.0), Vector3.ONE * 0.05)


## She comes until it rears up.
func meet() -> void:
	her.position = COMING
	assert_true(await until(func() -> bool: return feeler._stay == FeelerInDrain.Stay.LIES_IN_WAIT, 5.0))
	her.position = NEAR
	assert_true(await until(feeler.is_rearing_up, 1.0))


func count_sounds(of: Feeler) -> int:
	var count: int = 0
	for node: Node in of.find_children("*", "AudioStreamPlayer3D", true, false):
		var sound: AudioStreamPlayer3D = node as AudioStreamPlayer3D
		count += int(sound.playing and not sound.stream_paused)
	return count
