extends PlayerTest
## The player uses things with E, sees their prompt and carries a light.


func before_each() -> void:
	add_block(Vector3.ZERO, Vector3(20.0, 0.5, 20.0))
	await start_at(Vector3.ZERO)


func _add_thing(place: Vector3, prompt: String = "Відчинити") -> Interactable:
	var thing: Interactable = Interactable.new()
	thing.position = place
	thing.size = Vector3(0.6, 0.6, 0.2)
	thing.prompt = prompt
	add_child_autofree(thing)
	watch_signals(thing)
	return thing


func _prompt() -> String:
	var label: Label = player.get_node("Screen/Reach")
	return label.text if label.visible else ""


func test_uses_the_thing_she_looks_at() -> void:
	var thing: Interactable = _add_thing(Vector3(0.0, 1.5, -1.5))
	await ticks(3)
	assert_eq(_prompt(), "E – Відчинити")
	press(KEY_E)
	await ticks(30)
	assert_signal_emit_count(thing.used, 1, "once for one press")
	assert_signal_emitted_with_parameters(thing.used, [player])
	release(KEY_E)
	await ticks(2)
	press(KEY_E)
	await ticks(2)
	assert_signal_emit_count(thing.used, 2)


func test_only_within_reach_and_in_sight() -> void:
	var thing: Interactable = _add_thing(Vector3(0.0, 1.5, -BALANCE.reach_m - 0.15))
	await ticks(3)
	assert_eq(_prompt(), "", "too far")
	thing.position.z = -BALANCE.reach_m
	await ticks(3)
	assert_ne(_prompt(), "", "near enough")
	player.turn_to(0.8)
	await ticks(3)
	assert_eq(_prompt(), "", "she looks aside")
	player.turn_to(0.0)
	add_block(Vector3(0.0, 2.0, -1.0), Vector3(2.0, 2.0, 0.08))
	await ticks(3)
	assert_eq(_prompt(), "", "a wall between")
	press(KEY_E)
	await ticks(5)
	assert_signal_not_emitted(thing.used)


func test_a_thing_in_the_face_of_a_block() -> void:
	add_block(Vector3(0.0, 1.8, -1.5), Vector3(0.6, 0.6, 0.2))
	_add_thing(Vector3(0.0, 1.5, -1.5))
	await ticks(3)
	assert_ne(_prompt(), "")


func test_a_disabled_thing_hides_nothing() -> void:
	var near: Interactable = _add_thing(Vector3(0.0, 1.5, -1.0), "Ближче")
	_add_thing(Vector3(0.0, 1.5, -1.6), "Далі")
	await ticks(3)
	assert_eq(_prompt(), "E – Ближче")
	near.enabled = false
	await ticks(3)
	assert_eq(_prompt(), "E – Далі")


func test_a_thing_that_only_tells_something_shows_no_key() -> void:
	var thing: Interactable = _add_thing(Vector3(0.0, 1.5, -1.0), "Відчиняється з іншого боку")
	thing.only_tells = true
	watch_signals(thing)
	await start_at(Vector3.ZERO)
	await ticks(5)
	assert_eq(_prompt(), "Відчиняється з іншого боку")
	press(KEY_E)
	await ticks(5)
	assert_signal_not_emitted(thing, "used")


func test_a_thing_without_a_prompt_works_silently() -> void:
	var thing: Interactable = _add_thing(Vector3(0.0, 1.5, -1.0), "")
	await ticks(3)
	assert_eq(_prompt(), "")
	press(KEY_E)
	await ticks(3)
	assert_signal_emitted(thing.used)


func test_eyes_inside_the_space_of_a_thing() -> void:
	var thing: Interactable = _add_thing(Vector3(0.0, 1.0, 0.0))
	thing.size = Vector3(3.0, 2.0, 3.0)
	await ticks(3)
	assert_ne(_prompt(), "")


func test_on_rungs_e_lets_go_and_uses_nothing() -> void:
	add_rungs(Vector3(0.0, 0.0, -1.0), 3.0)
	var thing: Interactable = _add_thing(Vector3(0.0, 2.6, -1.0))
	thing.size = Vector3(1.0, 5.0, 0.2)
	press(KEY_W)
	assert_true(await until(func() -> bool: return player.get_motion() == Player.Motion.CLIMB, 2.0))
	await ticks(30)
	assert_eq(_prompt(), "")
	press(KEY_E)
	await ticks(3)
	assert_eq(player.get_motion(), Player.Motion.WALK)
	assert_signal_not_emitted(thing.used)


func test_carries_a_warm_light_without_shadow() -> void:
	var lights: Array[Node] = player.find_children("*", "Light3D", true, false)
	assert_eq(lights.size(), 1)
	var light: Light3D = lights[0]
	assert_true(light.is_visible_in_tree())
	assert_false(light.shadow_enabled)
	assert_gt(light.light_color.r, light.light_color.b)
