extends PlayerTest
## The player with real keys against real feelers, from the key to the end: criterion 2.2, how
## far each of her noises reaches, 2.3, that the bell hides the crank and the shot too, and 2.5,
## that her weapons kill a feeler with two hits.
##
## The other tests look at one side each: what she sends, or what a feeler does with it.

const FEELER: PackedScene = preload("res://actors/feeler.tscn")
const DROUGHT: WaterSystem.State = WaterSystem.State.DROUGHT
const FLOOR_M: float = -1.45
## The water stands here in the drought, and feelers a little below.
const IN_POOL_M: float = -1.7

var _weapons: PlayerWeapons


func after_each() -> void:
	await until(func() -> bool: return not NoiseBus.is_masked(), 10.0)
	super()


func _push(button: MouseButton) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = button
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()
	await ticks(1)


func _look_at(place: Vector3) -> void:
	var way: Vector3 = place - player.get_eyes()
	player.turn_to(atan2(-way.x, -way.z), atan2(way.y, Vector2(way.x, way.z).length()))


func _add_feeler(place: Vector3) -> Feeler:
	var feeler: Feeler = FEELER.instantiate()
	feeler.position = place
	add_child_autofree(feeler)
	return feeler


## A pool 2 m wide and 7 m long with a dry floor around three sides of it.
func _add_pool() -> void:
	WaterSystem.set_state_immediately(DROUGHT)
	add_block(Vector3(0.0, -2.6, 0.0), Vector3(2.0, 0.3, 7.0))
	add_block(Vector3(1.5, FLOOR_M, 0.0), Vector3(1.0, 1.45, 7.0))
	add_block(Vector3(0.5, FLOOR_M, 7.75), Vector3(3.0, 1.45, 8.5))
	add_block(Vector3(0.5, FLOOR_M, -7.75), Vector3(3.0, 1.45, 8.5))
	await ticks(3)


func _begin(place: Vector3) -> void:
	await start_at(place)
	_weapons = player.get_node("Camera/Weapons")


## She makes the noise with her own keys, and one feeler is half a metre nearer than it can hear and
## another one half a metre farther away. They keep beside her, so the distance never changes. It
## hears a noise from feeler_hears_share times its radius.
func test_a_feeler_hears_her_as_far_as_the_criterion_says() -> void:
	add_block(Vector3(0.0, -6.0, 0.0), Vector3(200.0, 0.5, 200.0))
	var cases: Dictionary[String, Array] = {
		# The keys, the height of the ground and the radius.
		"walking": [[KEY_W], 0.5, 4.0],
		"cranking": [[KEY_R], 0.5, 8.0],
		"running": [[KEY_W, KEY_SHIFT], 0.5, 10.0],
		"wading": [[KEY_W], -0.6, 14.0],
	}
	for title: String in cases:
		var ground_m: float = cases[title][1]
		var radius: float = cases[title][2] * BALANCE.feeler_hears_share
		var ground: Block = add_block(Vector3(0.0, ground_m, 0.0), Vector3(2.0, 0.4, 60.0))
		await _begin(Vector3(0.0, ground_m, 25.0))
		var inside: Feeler = _add_feeler(Vector3(5.0, -0.2, -60.0))
		var outside: Feeler = _add_feeler(Vector3(-5.0, -0.2, -60.0))
		await ticks(5)
		var heard: Array[bool] = [false, false]
		var above: float = ground_m + 0.2
		for key: Key in cases[title][0]:
			press(key)
		for tick: int in 240:
			inside.global_position = Vector3(feet().x, -0.2, feet().z - sqrt(pow(radius - 0.5, 2.0) - above * above))
			outside.global_position = Vector3(feet().x, -0.2, feet().z - sqrt(pow(radius + 0.5, 2.0) - above * above))
			await ticks(1)
			heard[0] = heard[0] or inside.get_state() != Enemy.State.IDLE
			heard[1] = heard[1] or outside.get_state() != Enemy.State.IDLE
		for key: Key in cases[title][0]:
			release(key)
		assert_eq(heard, [true, false] as Array[bool], title)
		inside.free()
		outside.free()
		player.free()
		ground.free()


func test_the_bell_hides_the_crank_and_the_shot() -> void:
	add_block(Vector3(0.0, 0.5, 0.0), Vector3(20.0, 0.5, 20.0))
	await _begin(Vector3(0.0, 0.5, 0.0))
	_weapons.set_harpoons(2)
	await _push(MOUSE_BUTTON_LEFT)
	await ticks(30)
	var heard: Array[StringName] = []
	var listen: Callable = func(_place: Vector3, _radius: float, source: StringName) -> void: heard.append(source)
	NoiseBus.noise_emitted.connect(listen)
	QuestState.ring_bell()
	press(KEY_R)
	await ticks(60)
	await _push(MOUSE_BUTTON_LEFT)
	await ticks(roundi((BALANCE.bell_mask_s - 1.0) / TICK_S) - 10)
	assert_eq(_weapons.get_harpoons(), 1, "she has shot")
	assert_eq(heard, [] as Array[StringName], "nobody hears it for 6 seconds")
	await ticks(60)
	assert_true(&"player_crank" in heard, "afterwards the crank is heard")
	release(KEY_R)
	await _push(MOUSE_BUTTON_LEFT)
	await ticks(5)
	assert_true(&"player_shot" in heard, "and the shot")
	NoiseBus.noise_emitted.disconnect(listen)


func test_two_harpoons_kill_a_feeler() -> void:
	await _add_pool()
	var feeler: Feeler = _add_feeler(Vector3(0.0, IN_POOL_M, 0.0))
	await _begin(Vector3(0.5, FLOOR_M, 6.0))
	_weapons.set_harpoons(3)
	await _push(MOUSE_BUTTON_LEFT)
	await ticks(30)
	_look_at(feeler.global_position)
	await _push(MOUSE_BUTTON_LEFT)
	await ticks(60)
	assert_eq(feeler.get_state(), Enemy.State.RETREAT, "after one")
	assert_false(feeler.is_dead())
	await ticks(roundi(BALANCE.harpoon_reload_s / TICK_S))
	_look_at(feeler.global_position)
	await _push(MOUSE_BUTTON_LEFT)
	await ticks(60)
	assert_true(feeler.is_dead(), "after two")


## At the edge of the pool, half a metre from it.
func test_two_blows_with_the_wrench_kill_a_feeler() -> void:
	await _add_pool()
	for is_crouched: bool in [false, true]:
		var feeler: Feeler = _add_feeler(Vector3(0.6, IN_POOL_M, 0.0))
		await _begin(Vector3(1.1, FLOOR_M, 0.0))
		if is_crouched:
			await tap(KEY_C)
			await ticks(30)
		for blow: int in 2:
			assert_false(feeler.is_dead(), "before blow %d" % (blow + 1))
			# The first blow has thrown it back, and here nothing leads it to her again.
			feeler.global_position = Vector3(0.6, feeler.global_position.y, 0.0)
			_look_at(feeler.global_position)
			await _push(MOUSE_BUTTON_RIGHT)
			await ticks(90)
		assert_true(feeler.is_dead(), "crouched" if is_crouched else "standing")
		feeler.free()
		player.free()
