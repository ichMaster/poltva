extends PlayerTest
## The steps of the player: how many she makes, how far others hear them, and what they sound
## like. The noise is received as an enemy receives it, through NoiseBus.noise_emitted. The
## inner class walks through the real level.


## A noise as NoiseBus passed it on, with the time in physics ticks.
class HeardNoise:
	var place: Vector3
	var radius: float
	var source: StringName
	var tick: int


## Collects what is heard until it is freed.
class Listener:
	extends Node
	var noises: Array[HeardNoise] = []
	## The greatest distance of a noise from the feet that made it.
	var farthest_off_m: float = 0.0
	## Name of the sound and source of every step.
	var steps: Array[Array] = []

	var _player: Player

	func _init(player: Player) -> void:
		_player = player
		NoiseBus.noise_emitted.connect(_on_noise)
		(player.get_node("Steps") as PlayerSteps).stepped.connect(_on_step)

	func clear() -> void:
		noises.clear()
		steps.clear()

	func sounds() -> Array:
		return _different(0)

	func sources() -> Array:
		return _different(1)

	## The level distances between one noise and the next.
	func gaps() -> Array[float]:
		var result: Array[float] = []
		for index: int in range(1, noises.size()):
			var way: Vector3 = noises[index].place - noises[index - 1].place
			result.append(Vector2(way.x, way.z).length())
		return result

	func _different(part: int) -> Array:
		var result: Array = []
		for step: Array in steps:
			if step[part] not in result:
				result.append(step[part])
		return result

	func _on_noise(place: Vector3, radius: float, source: StringName) -> void:
		var noise: HeardNoise = HeardNoise.new()
		noise.place = place
		noise.radius = radius
		noise.source = source
		noise.tick = Engine.get_physics_frames()
		noises.append(noise)
		if is_instance_valid(_player):
			farthest_off_m = maxf(farthest_off_m, place.distance_to(_player.global_position))

	func _on_step(sound: StringName, source: StringName) -> void:
		steps.append([sound, source])


const STEP: StringName = &"player_step"
const RUN: StringName = &"player_run"
const WATER: StringName = &"player_water"
const SURFACES: Dictionary[Block.Kind, StringName] = {
	Block.Kind.STONE: &"step_stone",
	Block.Kind.BRICK: &"step_stone",
	Block.Kind.FRESH_BRICK: &"step_stone",
	Block.Kind.WOOD: &"step_wood",
	Block.Kind.METAL: &"step_metal",
	Block.Kind.SOFT: &"step_soft",
}

var heard: Listener


func start_at(place: Vector3, yaw: float = 0.0) -> void:
	await super(place, yaw)
	heard = add_child_autofree(Listener.new(player))


func _add_floor(y: float = 0.0) -> Block:
	return add_block(Vector3(0.0, y, 0.0), Vector3(20.0, 0.5, 80.0))


## Every noise came from this source with this radius, and there was one.
func _assert_all_heard(source: StringName, radius: float, text: String) -> void:
	assert_gt(heard.noises.size(), 0, text)
	for noise: HeardNoise in heard.noises:
		if noise.source != source or noise.radius != radius:
			fail_test("%s: %s at %.1f m" % [text, noise.source, noise.radius])
			return
	assert_lt(heard.farthest_off_m, 0.1, "%s: from where she is" % text)


## One tick of the way is the most by which a step can come late.
func _assert_gaps(length: float, speed: float, text: String) -> void:
	assert_gt(heard.gaps().size(), 3, text)
	for gap: float in heard.gaps():
		assert_almost_eq(gap, length, speed * TICK_S + 0.001, text)


# How many steps and how far they are heard


func test_a_walk_is_heard_at_every_step() -> void:
	_add_floor()
	await start_at(Vector3(0.0, 0.0, 30.0))
	press(KEY_W)
	assert_true(await until(func() -> bool: return not heard.noises.is_empty(), 0.4), "the first step comes soon")
	var first: float = 30.0 - feet().z
	assert_between(first, 0.1, BALANCE.step_length_m * 0.6)
	assert_almost_eq(heard.noises[0].place, feet(), Vector3.ONE * 0.05, "at her feet")
	await ticks(600)
	_assert_all_heard(STEP, BALANCE.step_noise_radius_m, "walking")
	_assert_gaps(BALANCE.step_length_m, BALANCE.walk_speed_m_s, "walking")
	assert_almost_eq(heard.noises.size(), roundi((30.0 - feet().z - first) / BALANCE.step_length_m) + 1, 1, "none is left out")
	assert_eq(heard.steps.size(), heard.noises.size())


func test_running_makes_longer_and_louder_steps() -> void:
	_add_floor()
	await start_at(Vector3(0.0, 0.0, 30.0))
	press(KEY_SHIFT)
	press(KEY_W)
	await ticks(60)
	heard.clear()
	await ticks(400)
	_assert_all_heard(RUN, BALANCE.run_noise_radius_m, "running")
	_assert_gaps(BALANCE.run_step_length_m, BALANCE.run_speed_m_s, "running")


func test_crouched_steps_are_quiet() -> void:
	_add_floor()
	await start_at(Vector3(0.0, 0.0, 30.0))
	press(KEY_C)
	press(KEY_W)
	await ticks(30)
	heard.clear()
	await ticks(500)
	_assert_all_heard(STEP, BALANCE.crouch_noise_radius_m, "crouched")
	_assert_gaps(BALANCE.step_length_m, BALANCE.crouch_speed_m_s, "crouched")


func test_the_real_speed_tells_whether_she_runs() -> void:
	_add_floor()
	add_block(Vector3(3.0, 2.5, 0.0), Vector3(1.0, 2.5, 80.0))
	await start_at(Vector3(2.0, 0.0, 30.0), deg_to_rad(-60.0))
	press(KEY_SHIFT)
	press(KEY_W)
	await ticks(60)
	heard.clear()
	assert_between(await measure_speed(180), 1.8, 2.5, "a wall holds her back")
	_assert_all_heard(STEP, BALANCE.step_noise_radius_m, "with the key for running held")


## Only whoever wades crouched is quieter: she cannot swim more quietly.
func test_moving_through_water_is_heard_farthest() -> void:
	var depths: Array[float] = [0.3, 0.6, 3.0]
	var gaits: Array[Array] = [[], [KEY_C], [KEY_SHIFT]]
	for depth: float in depths:
		_add_floor(-depth)
		await start_at(Vector3(0.0, -minf(depth, BALANCE.swim_from_m), 35.0))
		await ticks(30)
		for keys: Array in gaits:
			var text: String = "%.1f m deep, keys %s" % [depth, keys]
			for key: Key in keys:
				press(key)
			press(KEY_W)
			await ticks(30)
			heard.clear()
			await ticks(200)
			var is_quiet: bool = KEY_C in keys and depth < BALANCE.swim_from_m
			_assert_all_heard(
				WATER, BALANCE.crouch_wade_noise_radius_m if is_quiet else BALANCE.wade_noise_radius_m, text)
			_assert_gaps(BALANCE.step_length_m, BALANCE.run_speed_m_s, text)
			assert_eq(heard.sounds(), [&"swim" if depth > 1.0 else &"step_water"], text)
			for key: Key in keys:
				release(key)
		release(KEY_W)
		player.free()
		for block: Node in find_children("*", "Block", false, false):
			block.free()


func test_a_puddle_changes_only_the_sound() -> void:
	_add_floor(-0.2)
	await start_at(Vector3(0.0, -0.2, 30.0))
	press(KEY_W)
	await ticks(200)
	_assert_all_heard(STEP, BALANCE.step_noise_radius_m, "0.2 m deep")
	assert_eq(heard.sounds(), [&"step_water"])


func test_small_moves_add_up_to_steps() -> void:
	_add_floor()
	await start_at(Vector3(0.0, 0.0, 30.0))
	for time: int in 30:
		press(KEY_W)
		await ticks(5)
		release(KEY_W)
		await ticks(30)
	var way: float = 30.0 - feet().z
	assert_gt(way, 2.0)
	assert_gt(heard.noises.size(), int(way / BALANCE.step_length_m) - 1, "in short pieces she is not silent")


# Keeping still


func test_who_keeps_still_makes_no_noise() -> void:
	add_block(Vector3(0.0, -0.1, 0.0), Vector3(4.0, 0.5, 4.0))
	add_block(Vector3(10.0, -0.6, 0.0), Vector3(4.0, 0.5, 4.0))
	add_block(Vector3(20.0, -5.0, 0.0), Vector3(4.0, 0.5, 4.0))
	await start_at(Vector3.ZERO)
	for place: Vector3 in [Vector3(0.0, -0.1, 0.0), Vector3(10.0, -0.6, 0.0), Vector3(20.0, -1.2, 0.0)]:
		player.place_at(place)
		await ticks(300)
		press(KEY_C)
		await ticks(60)
		release(KEY_C)
		await ticks(60)
		assert_eq(heard.steps, [], "at %s" % place)


func test_water_that_rises_and_falls_makes_no_noise() -> void:
	_add_floor(-1.45)
	# A slope under the surface and one above it, where a floating body is moved aside.
	add_block(Vector3(0.0, 0.5, 5.0), Vector3(20.0, 1.95, 6.0), Block.Form.RAMP)
	for state: WaterSystem.State in [WaterSystem.State.SURGE, WaterSystem.State.DROUGHT]:
		WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
		if player == null:
			await start_at(Vector3(0.0, -0.9, 6.5))
		player.place_at(Vector3(0.0, -1.2, 7.5))
		await ticks(60)
		heard.clear()
		WaterSystem.request_state(state)
		while WaterSystem.is_moving():
			await ticks(10)
		assert_eq(heard.steps, [], "to %s" % WaterSystem.State.keys()[state])


func test_who_is_pushed_makes_no_noise() -> void:
	_add_floor(-3.0)
	var boat: Block = add_block(Vector3(-3.0, 0.3, 0.0), Vector3(1.2, 0.6, 4.3))
	boat.collision_layer = 1 << 1
	await start_at(Vector3(0.0, -1.2, 0.3))
	await ticks(30)
	heard.clear()
	for tick: int in 180:
		boat.position.x += 1.3 * TICK_S
		await ticks(1)
	assert_gt(feet().x, 1.2, "the boat has moved her")
	assert_eq(heard.steps, [])


func test_ground_that_carries_her_makes_no_noise() -> void:
	var deck: Block = add_block(Vector3(0.0, 0.1, 0.0), Vector3(4.0, 0.3, 30.0))
	deck.collision_layer = 1 << 1
	await start_at(Vector3(0.0, 0.1, -10.0), PI)
	var speed: Vector3 = Vector3(0.6, 0.05, 2.0)
	for tick: int in 240:
		deck.position += speed * TICK_S
		await ticks(1)
	assert_gt(player.velocity.length(), 1.9, "she is on the way")
	assert_eq(heard.steps, [])
	# In the direction of the deck she would be as fast as somebody who runs.
	press(KEY_W)
	var start: float = feet().z - deck.position.z
	for tick: int in 300:
		deck.position += speed * TICK_S
		await ticks(1)
	var walked: float = feet().z - deck.position.z - start
	assert_almost_eq(walked, BALANCE.walk_speed_m_s * 5.0, 0.2)
	_assert_all_heard(STEP, BALANCE.step_noise_radius_m, "walking on it")
	assert_almost_eq(heard.noises.size(), roundi(walked / BALANCE.step_length_m), 1, "only her own way counts")


func test_who_is_held_or_put_elsewhere_makes_no_noise() -> void:
	_add_floor()
	add_block(Vector3(0.0, -6.0, 100.0), Vector3(20.0, 0.5, 20.0))
	await start_at(Vector3(0.0, 0.0, 30.0))
	player.set_held(true)
	press(KEY_W)
	await ticks(120)
	assert_eq(heard.steps, [], "held")
	release(KEY_W)
	player.set_held(false)
	# From the one in the air she is taken in the middle of the fall.
	for place: Vector3 in [Vector3(0.0, 0.0, -20.0), Vector3(0.0, -6.0, 100.0), Vector3(0.0, 5.0, 0.0), Vector3.ZERO]:
		player.place_at(place)
		await ticks(20)
		assert_eq(heard.steps, [], "put at %s" % place)


func test_the_bell_drowns_the_steps() -> void:
	_add_floor()
	await start_at(Vector3(0.0, 0.0, 35.0))
	press(KEY_W)
	await ticks(60)
	heard.clear()
	QuestState.ring_bell()
	var rang_at: int = Engine.get_physics_frames()
	await ticks(roundi(BALANCE.bell_mask_s / TICK_S) + 60)
	assert_gt(heard.steps.size(), 15, "the player hears them")
	assert_gt(heard.noises.size(), 0, "after the bell others do as well")
	assert_almost_eq((heard.noises[0].tick - rang_at) * TICK_S, BALANCE.bell_mask_s, 0.4, "but not while it rings")


# Rungs and falls


func test_climbing_is_heard_every_half_metre() -> void:
	WaterSystem.set_state_immediately(WaterSystem.State.DROUGHT)
	add_block(Vector3(0.0, 0.0, 5.0), Vector3(10.0, 0.5, 10.0))
	add_block(Vector3(0.0, 6.0, -5.0), Vector3(10.0, 6.5, 10.0))
	# Other rungs that are near, to see that she tells them apart.
	add_rungs(Vector3(1.5, 0.0, 0.0), 6.0).add_to_group(&"surface_wood")
	var rungs: Rungs = add_rungs(Vector3.ZERO, 6.0)
	var is_climbing: Callable = func() -> bool: return player.get_motion() == Player.Motion.CLIMB
	await start_at(Vector3(0.0, 0.0, 0.5))
	for group: StringName in [&"", &"surface_wood"]:
		if group != &"":
			rungs.add_to_group(group)
		player.place_at(Vector3(0.0, 0.0, 0.5))
		press(KEY_W)
		assert_true(await until(is_climbing, 1.0))
		await until(func() -> bool: return feet().y > 0.3, 1.0)
		heard.clear()
		var from: float = feet().y
		await until(func() -> bool: return feet().y > 5.3, 6.0)
		release(KEY_W)
		assert_almost_eq(heard.noises.size(), roundi((feet().y - from) / 0.5), 1)
		_assert_all_heard(STEP, BALANCE.step_noise_radius_m, "climbing")
		assert_eq(heard.sounds(), [&"step_metal" if group == &"" else &"step_wood"])
		await ticks(5)
		heard.clear()
		await ticks(120)
		assert_eq(heard.steps, [], "hanging on them")
		press(KEY_S)
		await ticks(120)
		release(KEY_S)
		assert_between(heard.noises.size(), 5, 7, "down as well")


func test_a_fall_is_heard_like_running() -> void:
	_add_floor(-10.0)
	WaterSystem.set_state_immediately(WaterSystem.State.DROUGHT)
	var kinds: Array[Block.Kind] = [Block.Kind.WOOD, Block.Kind.STONE]
	for drop: float in [0.4, 0.6, 3.0]:
		add_block(Vector3(0.0, drop, 1.0), Vector3(4.0, 0.3, 4.0))
		add_block(Vector3(0.0, 0.0, -5.0), Vector3(4.0, 0.3, 14.0)).kind = kinds[0]
		await start_at(Vector3(0.0, drop, 0.0))
		press(KEY_W)
		assert_true(await until(func() -> bool: return feet().y < 0.001, 3.0))
		await ticks(1)
		release(KEY_W)
		await ticks(60)
		var landings: Array[HeardNoise] = heard.noises.filter(func(noise: HeardNoise) -> bool: return noise.source == RUN)
		assert_eq(landings.size(), 0 if drop < 0.5 else 1, "from %.1f m" % drop)
		assert_eq(heard.steps.has([&"land", RUN]), drop > 0.5, "from %.1f m" % drop)
		if drop > 0.5:
			assert_eq(landings[0].radius, BALANCE.run_noise_radius_m)
			assert_almost_eq(landings[0].place.y, 0.0, 0.001, "where she lands")
		player.free()
		for block: Node in find_children("*", "Block", false, false):
			block.free()


func test_a_fall_into_the_water_is_heard_once() -> void:
	_add_floor(-4.0)
	add_block(Vector3(0.0, 0.3, 0.0), Vector3(4.0, 0.3, 4.0))
	add_block(Vector3(10.0, 2.0, 0.0), Vector3(4.0, 0.3, 4.0))
	add_block(Vector3(10.0, -0.6, 0.0), Vector3(8.0, 0.3, 20.0))
	await start_at(Vector3(0.0, 0.3, -1.7))
	for place: Vector3 in [Vector3(0.0, 0.3, -1.7), Vector3(10.0, 2.0, -1.7)]:
		player.place_at(place)
		heard.clear()
		press(KEY_W)
		assert_true(await until(func() -> bool: return feet().y < -0.3, 3.0))
		release(KEY_W)
		await ticks(90)
		assert_eq(heard.steps.filter(func(step: Array) -> bool: return step[1] != STEP), [[&"step_water", WATER]],
				"from %.1f m" % place.y)
		assert_eq(heard.noises[-1].radius, BALANCE.wade_noise_radius_m)


# What it sounds like


func test_the_ground_says_what_it_sounds_like() -> void:
	WaterSystem.set_state_immediately(WaterSystem.State.DROUGHT)
	var ground: Block = _add_floor()
	await start_at(Vector3(0.0, 0.0, 35.0))
	press(KEY_W)
	for kind: Block.Kind in SURFACES:
		for is_seen: bool in [true, false]:
			ground.heard_as = Block.Kind.HIDDEN if is_seen else kind
			ground.kind = kind if is_seen else Block.Kind.HIDDEN
			await ticks(2)
			heard.clear()
			await ticks(60)
			assert_eq(heard.sounds(), [SURFACES[kind]], "%s, seen: %s" % [Block.Kind.keys()[kind], is_seen])
	ground.heard_as = Block.Kind.HIDDEN
	heard.clear()
	await ticks(60)
	assert_eq(heard.sounds(), [&"step_stone"], "a hidden block that says nothing")


func test_any_body_can_say_what_it_sounds_like() -> void:
	WaterSystem.set_state_immediately(WaterSystem.State.DROUGHT)
	var body: AnimatableBody3D = AnimatableBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.shape = BoxShape3D.new()
	(shape.shape as BoxShape3D).size = Vector3(4.0, 0.2, 40.0)
	body.add_child(shape)
	add_child_autofree(body)
	await start_at(Vector3(0.0, 0.1, 15.0))
	press(KEY_W)
	await ticks(60)
	assert_eq(heard.sounds(), [&"step_stone"], "it says nothing")
	body.add_to_group(&"surface_wood")
	heard.clear()
	await ticks(60)
	assert_eq(heard.sounds(), [&"step_wood"])


func test_her_feet_play_the_sounds_as_loud_as_others_hear_them() -> void:
	# Stand-ins, so that the test does not depend on the files in audio/effects/.
	var before: Dictionary[StringName, AudioStream] = Sounds._streams.duplicate()
	for sound: StringName in [&"step_wood", &"land"] as Array[StringName]:
		var stream: AudioStreamWAV = AudioStreamWAV.new()
		stream.data = PackedByteArray([0, 0, 0, 0])
		Sounds._streams[sound] = stream
	WaterSystem.set_state_immediately(WaterSystem.State.DROUGHT)
	_add_floor().kind = Block.Kind.WOOD
	add_block(Vector3(0.0, 1.0, 35.0), Vector3(4.0, 0.3, 4.0)).kind = Block.Kind.WOOD
	await start_at(Vector3(0.0, 0.0, 30.0))
	var both: Array[Node] = player.find_children("*Foot", "AudioStreamPlayer3D", true, false)
	assert_eq(both.size(), 2)
	for foot: AudioStreamPlayer3D in both:
		assert_eq(foot.bus, &"World")
		assert_almost_eq(foot.global_position, feet(), Vector3.ONE * 0.2, "at her feet")
		assert_eq(foot.attenuation_model, AudioStreamPlayer3D.ATTENUATION_DISABLED,
				"else the short way to her ears makes all steps equally loud")
	# The feet that began to play with each step.
	var played: Array[Array] = []
	(player.get_node("Steps") as PlayerSteps).stepped.connect(func(_sound: StringName, _source: StringName) -> void:
		played.append(both.filter(func(foot: AudioStreamPlayer3D) -> bool: return foot.playing))
		for foot: AudioStreamPlayer3D in both:
			foot.stop())
	press(KEY_W)
	var loudness: Array[float] = []
	for key: Key in [KEY_C, KEY_NONE, KEY_SHIFT]:
		if key != KEY_NONE:
			press(key)
		await ticks(90)
		loudness.append((played[-1][0] as AudioStreamPlayer3D).volume_db)
		if key != KEY_NONE:
			release(key)
			await ticks(20)
	release(KEY_W)
	assert_lt(loudness[0], loudness[1], "crouched is quieter")
	assert_lt(loudness[1], loudness[2], "running is louder")
	assert_gt(played.size(), 6)
	for index: int in played.size():
		assert_eq(played[index].size(), 1, "one sound for a step")
		assert_eq((played[index][0] as AudioStreamPlayer3D).stream, Sounds.of(&"step_wood"))
		if index > 0:
			assert_ne(played[index][0], played[index - 1][0], "the feet take turns")
	player.place_at(Vector3(0.0, 1.0, 33.5))
	press(KEY_W)
	assert_true(await until(func() -> bool: return not played.is_empty() and played[-1].size() == 2, 2.0))
	assert_eq(played[-1].map(func(foot: AudioStreamPlayer3D) -> AudioStream: return foot.stream).filter(
			func(stream: AudioStream) -> bool: return stream == Sounds.of(&"land")).size(), 1, "a landing")
	assert_has(played[-1].map(func(foot: AudioStreamPlayer3D) -> AudioStream: return foot.stream), Sounds.of(&"step_wood"),
			"together with what she lands on")
	Sounds._streams = before


class TestInTheLevel:
	extends LevelWalkTest

	var heard: Listener


	func before_each() -> void:
		super()
		heard = add_child_autofree(Listener.new(player))
		# The boat reaches its berth in the physics space with the first ticks.
		for tick: int in 3:
			await get_tree().physics_frame


	## Walks from one place to another and tells what her steps sounded like.
	func _sounds_from(state: WaterSystem.State, from: Vector3, to: Vector3) -> Array:
		WaterSystem.set_state_immediately(state)
		player.place_at(from)
		await walker.walk([WalkStep.wait(0.2)] as Array[WalkStep])
		heard.clear()
		var result: WalkResult = await walker.walk([WalkStep.to(to)] as Array[WalkStep])
		assert_true(result.is_ok(), result.describe())
		return heard.sounds()


	func _assert_sound(sound: StringName, state: WaterSystem.State, from: Vector3, to: Vector3, text: String) -> void:
		assert_eq(await _sounds_from(state, from, to), [sound], text)


	func test_every_zone_sounds_like_what_it_is_made_of() -> void:
		await _assert_sound(&"step_stone", WORKING, START, Vector3(0.0, 3.1, 93.5), "zone 1, the landing")
		await _assert_sound(&"step_wood", WORKING, Vector3(0.0, QUAY_Y, 35.0), Vector3(0.0, QUAY_Y, 32.0), "zone 2, the footbridge")
		await _assert_sound(&"step_wood", WORKING, Vector3(2.7, MIDDLE_TIER_Y, 28.0), Vector3(2.7, MIDDLE_TIER_Y, 25.5), "zone 4, the bell room")
		await _assert_sound(&"step_stone", DROUGHT, Vector3(-1.0, BED_Y, -30.0), Vector3(-1.0, BED_Y, -32.0), "zone 5, the bed")
		await _assert_sound(&"step_soft", DROUGHT, Vector3(1.05, BED_Y, -38.0), Vector3(1.05, BED_Y, -40.5), "zone 5, the trodden silt")
		await _assert_sound(&"step_stone", WORKING, Vector3(4.1, PLATFORM_Y, -84.0), Vector3(4.1, PLATFORM_Y, -80.0), "zone 6, the platform")
		await _assert_sound(&"step_stone", WORKING, Vector3(2.7, MIDDLE_TIER_Y, -50.0), Vector3(2.7, MIDDLE_TIER_Y, -46.0), "zone 7, the ledge")


	func test_the_hall_sounds_like_its_models() -> void:
		await _assert_sound(&"step_stone", WORKING, Vector3(3.6, QUAY_Y, 19.0), Vector3(3.6, QUAY_Y, 16.0), "the quay")
		await _assert_sound(&"step_wood", WORKING, END_BRIDGE, Vector3(2.0, QUAY_Y, 21.4), "the bridge at the arrival")
		await _assert_sound(&"step_wood", WORKING, Vector3(-2.8, QUAY_Y, -2.0), Vector3(-1.7, QUAY_Y, -2.0), "the jetty")
		await _assert_sound(&"step_stone", DROUGHT, Vector3(2.58, 0.125, 3.75), Vector3(2.58, -1.0, 1.4), "the stair into the canal")
		await _assert_sound(&"step_soft", DROUGHT, Vector3(0.0, BED_Y, -9.0), Vector3(0.0, BED_Y, -13.0), "the bed of the canal")
		await _assert_sound(&"step_soft", DROUGHT, Vector3(-1.0, BED_Y, -22.8), Vector3(0.0, BED_Y, -24.7), "the bed in the tunnel")
		await _assert_sound(&"step_wood", WORKING, Vector3(2.7, LOWEST_TIER_Y, 15.0), Vector3(2.7, LOWEST_TIER_Y, 12.0), "the lowest tier")
		await _assert_sound(&"step_wood", WORKING, Vector3(2.7, MIDDLE_TIER_Y, 15.0), Vector3(2.7, MIDDLE_TIER_Y, 12.0), "the middle tier")
		await _assert_sound(&"step_wood", WORKING, Vector3(1.4, TOP_TIER_Y, 11.0), Vector3(-1.4, TOP_TIER_Y, 11.0), "a bridge of the top tier")
		await _assert_sound(&"step_wood", WORKING, Vector3(2.7, MIDDLE_TIER_Y, 21.2), Vector3(2.7, MIDDLE_TIER_Y, 22.2), "the boards to the bell room")
		var lifted: float = LOWEST_TIER_Y + BALANCE.lowest_tier_lift_m
		await _assert_sound(&"step_wood", SURGE, Vector3(2.7, lifted, 15.0), Vector3(2.7, lifted, 12.0), "the lifted tier")
		await _assert_sound(&"step_wood", SURGE, Vector3(4.875, MIDDLE_TIER_Y, 19.5), Vector3(4.875, MIDDLE_TIER_Y, 20.2), "a lid over a stair")


	func test_the_boat_sounds_like_wood() -> void:
		await _assert_sound(&"step_wood", WORKING, Vector3(-0.7, 0.075, -3.2), Vector3(-0.7, 0.075, -0.8), "the boat")


	func test_ladders_of_iron_and_of_wood() -> void:
		var stair: Rungs = rungs(Vector3(-4.875, LOWEST_TIER_Y, 1.22))
		var ways: Dictionary[Rungs, StringName] = {
			rungs(LONG_LADDER): &"step_metal", rungs(SLUICE_RUNGS): &"step_metal",
			rungs(Vector3(7.42, QUAY_Y, 19.6)): &"step_wood", stair: &"step_wood"}
		for way: Rungs in ways:
			WaterSystem.set_state_immediately(DROUGHT)
			player.place_at(way.climber_at(0.0) - way.get_forward() * 0.3)
			await walker.walk([WalkStep.wait(0.2)] as Array[WalkStep])
			var on_rungs: Array[StringName] = []
			var note: Callable = func(sound: StringName, _source: StringName) -> void:
				if player.get_motion() == Player.Motion.CLIMB:
					on_rungs.append(sound)
			(player.get_node("Steps") as PlayerSteps).stepped.connect(note)
			var result: WalkResult = await walker.walk([WalkStep.climb_up(way)] as Array[WalkStep])
			(player.get_node("Steps") as PlayerSteps).stepped.disconnect(note)
			assert_true(result.is_ok(), result.describe())
			assert_between(on_rungs.size(), floori(way.height / 0.5) - 1, ceili(way.height / 0.5), way.name)
			for sound: StringName in on_rungs:
				assert_eq(sound, ways[way], way.name)


	func test_the_ferry_and_the_rising_tier_carry_her_without_a_step() -> void:
		var boat: AnimatableBody3D = ferry().get_node("Hull")
		player.place_at(boat.global_position + Vector3(0.0, 0.075, 0.5))
		await walker.walk([WalkStep.wait(0.5)] as Array[WalkStep])
		heard.clear()
		var from: Vector3 = player.global_position
		var result: WalkResult = await walker.walk([
			WalkStep.use(boat.get_node("Cross") as Interactable),
			WalkStep.wait(BALANCE.ferry_crossing_s + 0.5)] as Array[WalkStep])
		assert_true(result.is_ok(), result.describe())
		assert_gt(player.global_position.distance_to(from), 5.0, "she has crossed")
		assert_eq(heard.steps, [], "on the boat")
		player.place_at(Vector3(2.7, LOWEST_TIER_Y, 12.0))
		WaterSystem.request_state(SURGE)
		await walker.walk([WalkStep.wait(BALANCE.lowest_tier_lift_s + 0.5)] as Array[WalkStep])
		assert_almost_eq(player.global_position.y, LOWEST_TIER_Y + BALANCE.lowest_tier_lift_m, 0.01, "she has been lifted")
		assert_eq(heard.steps, [], "on the tier")
