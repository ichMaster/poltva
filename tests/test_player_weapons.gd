extends PlayerTest
## The harpoon gun and the wrench: shots, reloading, damp, blows, and the zones in which
## neither of them does anything. Real buttons, real physics, and targets as enemies carry them.

const LEVEL: PackedScene = preload("res://level/dry_ford.tscn")
const LEFT: MouseButton = MOUSE_BUTTON_LEFT
const RIGHT: MouseButton = MOUSE_BUTTON_RIGHT
## Between the first zone of the station and the hall there is a stub that belongs to no zone.
const HALL_END: Vector3 = Vector3(0.0, 0.3, 21.4)
const STUB: Vector3 = Vector3(0.0, 0.3, 24.5)
const SHOTS: int = 2000

var weapons: PlayerWeapons
var _clock: WalkClock = WalkClock.new()
var _noises: Array[StringName] = []
var _sounds: Array[StringName] = []
var _drawn: Array[bool] = []


## Faster than the other tests of the player, because two thousand shots take their time.
func before_all() -> void:
	_clock.speed_up()
	NoiseBus.noise_emitted.connect(_on_noise)


func after_all() -> void:
	NoiseBus.noise_emitted.disconnect(_on_noise)
	_clock.restore()


func after_each() -> void:
	mouse(LEFT, false)
	mouse(RIGHT, false)
	super()


func _on_noise(_position: Vector3, radius: float, source: StringName) -> void:
	if source == &"player_shot":
		assert_eq(radius, BALANCE.shot_noise_radius_m)
		_noises.append(source)


## The player on dry ground, with her weapons put away.
func begin(feet_at: Vector3 = Vector3.ZERO) -> void:
	await start_at(feet_at)
	weapons = player.get_node("Camera/Weapons")
	_noises.clear()
	_sounds.clear()
	_drawn.clear()
	weapons.sounded.connect(func(sound: StringName) -> void: _sounds.append(sound))
	player.weapon_drawn.connect(func(is_drawn: bool) -> void: _drawn.append(is_drawn))


func begin_on_floor() -> void:
	add_block(Vector3.ZERO, Vector3(80.0, 0.5, 80.0))
	await begin()


func mouse(button: MouseButton, pressed: bool) -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = button
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


## Down and up again, and one tick for what follows.
func push(button: MouseButton) -> void:
	mouse(button, true)
	mouse(button, false)
	await ticks(1)


func take_gun_out() -> void:
	await push(LEFT)
	await ticks(30)
	assert_true(weapons.is_drawn())


## Never free it in the test: GUT keeps what it watches as the keys of a dictionary, and does
## not always come to an end with a key that is gone.
func add_target(place: Vector3) -> Target:
	var target: Target = Target.new()
	target.position = place
	add_child_autofree(target)
	watch_signals(target)
	return target


func hits_on(target: Target) -> int:
	return get_signal_emit_count(target, "was_hit")


func seen_harpoons() -> Array[Harpoon]:
	var result: Array[Harpoon] = []
	for node: Node in weapons.get_children():
		if node is Harpoon and (node as Harpoon).visible:
			result.append(node as Harpoon)
	return result


# Taking the gun out and putting it away


func test_begins_with_a_loaded_gun_that_is_put_away() -> void:
	await begin_on_floor()
	assert_eq(weapons.get_harpoons(), BALANCE.harpoon_start_count)
	assert_true(weapons.is_loaded())
	assert_false(weapons.is_damp())
	assert_false(weapons.is_drawn())
	assert_false((weapons.get_node("View/Gun") as Node3D).visible)
	assert_eq(_drawn, [] as Array[bool])


func test_q_takes_the_gun_out_and_puts_it_away() -> void:
	await begin_on_floor()
	var gun: Node3D = weapons.get_node("View/Gun")
	await tap(KEY_Q)
	assert_true(weapons.is_drawn())
	assert_true(await until(gun.is_visible_in_tree, 20.0))
	await tap(KEY_Q)
	assert_false(weapons.is_drawn())
	assert_true(await until(func() -> bool: return not gun.visible, 20.0))
	assert_eq(_drawn, [true, false] as Array[bool])
	assert_eq(_sounds, [&"gun_draw", &"gun_holster"] as Array[StringName])


func test_the_first_click_only_takes_the_gun_out() -> void:
	await begin_on_floor()
	await take_gun_out()
	assert_eq(weapons.get_harpoons(), BALANCE.harpoon_start_count)
	assert_eq(_noises.size(), 0)
	await push(LEFT)
	assert_eq(weapons.get_harpoons(), BALANCE.harpoon_start_count - 1)
	assert_false(weapons.is_loaded())
	assert_eq(_noises.size(), 1, "a shot is heard by others")
	assert_true(&"gun_shot" in _sounds)


func test_does_nothing_while_she_is_held() -> void:
	await begin_on_floor()
	player.set_held(true)
	await push(LEFT)
	await push(RIGHT)
	await tap(KEY_Q)
	assert_eq(_drawn, [] as Array[bool])
	player.set_held(false)
	await take_gun_out()
	player.set_held(true)
	await push(LEFT)
	assert_true(weapons.is_loaded())


## The player chooses something in the menu with it.
func test_a_click_during_a_pause_is_no_shot() -> void:
	await begin_on_floor()
	await take_gun_out()
	get_tree().paused = true
	await push(LEFT)
	await ticks(3)
	mouse(LEFT, true)
	get_tree().paused = false
	await ticks(5)
	mouse(LEFT, false)
	assert_true(weapons.is_loaded())
	await push(LEFT)
	assert_false(weapons.is_loaded())


func test_the_gun_is_away_on_rungs_and_comes_back() -> void:
	add_block(Vector3.ZERO, Vector3(20.0, 0.5, 20.0))
	add_block(Vector3(0.0, 3.0, -2.0), Vector3(3.0, 3.0, 2.0))
	add_rungs(Vector3(0.0, 0.0, -1.0), 3.0)
	await begin()
	await take_gun_out()
	press(KEY_W)
	assert_true(await until(func() -> bool: return player.get_motion() == Player.Motion.CLIMB, 3.0))
	await ticks(5)
	assert_false(weapons.is_drawn())
	await push(LEFT)
	await push(RIGHT)
	assert_true(weapons.is_loaded())
	assert_false(weapons.is_drawn())
	assert_true(await until(func() -> bool: return player.is_on_ground(), 5.0))
	assert_almost_eq(feet().y, 3.0, 0.05)
	release(KEY_W)
	await ticks(40)
	assert_true(weapons.is_drawn())
	assert_eq(_drawn, [true, false, true] as Array[bool])


# Shooting


func test_holding_the_button_makes_one_shot() -> void:
	await begin_on_floor()
	weapons.set_harpoons(4)
	await take_gun_out()
	mouse(LEFT, true)
	await ticks(8 * 60)
	assert_eq(weapons.get_harpoons(), 3)
	mouse(LEFT, false)


## She presses in every tick, so the time between two shots is the shortest that is possible.
func test_the_next_shot_is_possible_after_the_reload() -> void:
	await begin_on_floor()
	weapons.set_harpoons(3)
	await take_gun_out()
	await push(LEFT)
	assert_eq(weapons.get_harpoons(), 2)
	assert_false(weapons.is_loaded(), "the gun holds one harpoon")
	var waited: int = 0
	while weapons.get_harpoons() == 2 and waited < 600:
		await push(LEFT)
		waited += 1
	assert_almost_eq(waited * TICK_S, BALANCE.harpoon_reload_s, 2.0 * TICK_S)
	assert_eq(_sounds.count(&"gun_reload"), 2)


func test_putting_the_gun_away_interrupts_the_reload() -> void:
	await begin_on_floor()
	weapons.set_harpoons(2)
	await take_gun_out()
	await push(LEFT)
	await ticks(90)
	await tap(KEY_Q)
	await ticks(300)
	assert_false(weapons.is_loaded(), "nothing happens while it is away")
	await tap(KEY_Q)
	await ticks(90)
	assert_false(weapons.is_loaded(), "the reload begins anew")
	await ticks(40)
	assert_true(weapons.is_loaded())


func test_an_empty_gun_clicks_and_nobody_hears_it() -> void:
	await begin_on_floor()
	weapons.set_harpoons(0)
	await take_gun_out()
	await push(LEFT)
	assert_eq(_sounds, [&"gun_draw", &"gun_empty"] as Array[StringName])
	assert_eq(_noises.size(), 0)
	assert_eq(seen_harpoons().size(), 0)


func test_the_harpoon_is_on_the_gun_exactly_while_it_is_loaded() -> void:
	await begin_on_floor()
	weapons.set_harpoons(3)
	var model: Node3D = weapons.get_node("View/Gun/Harpoon")
	await take_gun_out()
	assert_true(await until(model.is_visible_in_tree, 20.0))
	var changes: int = 0
	var was_seen: bool = true
	for index: int in 500:
		if index in [10, 250]:
			mouse(LEFT, true)
			mouse(LEFT, false)
		await ticks(1)
		assert_eq(model.is_visible_in_tree(), weapons.is_loaded())
		changes += int(model.is_visible_in_tree() != was_seen)
		was_seen = model.is_visible_in_tree()
	assert_eq(changes, 4, "two shots and two reloads")


func test_a_harpoon_hits_what_is_in_the_middle_of_the_view() -> void:
	await begin_on_floor()
	await take_gun_out()
	for place: Vector3 in [Vector3(0.0, 0.0, -1.0), Vector3(3.0, 0.0, -10.0), Vector3(-14.0, 2.0, 18.0)]:
		var target: Target = add_target(place)
		var way: Vector3 = target.get_middle() - player.get_eyes()
		player.turn_to(atan2(-way.x, -way.z), atan2(way.y, Vector2(way.x, way.z).length()))
		weapons.set_harpoons(1)
		await push(LEFT)
		await ticks(60)
		assert_eq(hits_on(target), 1, "at %.1v" % place)
		assert_signal_emitted_with_parameters(target, "was_hit", [player.get_eyes()])
		assert_eq(_sounds.back(), &"harpoon_body")
		assert_eq(seen_harpoons().size(), 0)
		target.is_active = false


func test_a_harpoon_ends_at_its_range() -> void:
	await begin_on_floor()
	var eyes: Vector3 = player.get_eyes()
	var near: Target = add_target(Vector3(0.0, 0.0, -BALANCE.harpoon_range_m))
	await take_gun_out()
	await push(LEFT)
	await ticks(90)
	assert_eq(hits_on(near), 1, "its front is just within the range from %.1v" % eyes)
	near.position.z -= 1.0
	weapons.set_harpoons(1)
	await push(LEFT)
	await ticks(90)
	assert_eq(hits_on(near), 1)
	assert_eq(seen_harpoons().size(), 1, "it is not lost")
	var harpoon: Harpoon = seen_harpoons()[0]
	assert_true(harpoon.is_stuck())
	assert_almost_eq(harpoon.global_position, Vector3(0.0, 0.0, eyes.z - BALANCE.harpoon_range_m), Vector3.ONE * 0.05, "it lies on the ground there")
	assert_almost_eq(absf(harpoon.global_basis.z.y), 0.0, 0.01, "level")


## The wall is thinner than a hundredth of the way of a tick, and stands at many distances.
func test_a_harpoon_does_not_pass_through_a_wall() -> void:
	await begin_on_floor()
	await take_gun_out()
	var wall: Block = add_block(Vector3(0.0, 3.0, 0.0), Vector3(4.0, 3.0, 0.005))
	var target: Target = add_target(Vector3.ZERO)
	for index: int in 12:
		var distance: float = 1.0 + index * 1.13
		wall.position.z = -distance
		target.position.z = -distance - 0.35
		weapons.set_harpoons(1)
		await ticks(2)
		await push(LEFT)
		await ticks(45)
		assert_eq(_sounds.back(), &"harpoon_wall", "at %.2f m" % distance)
	assert_eq(hits_on(target), 0)
	assert_eq(seen_harpoons().size(), 12, "all of them stay in the wall, where she can take them")


func test_a_harpoon_moves_with_the_wall_it_is_in() -> void:
	await begin_on_floor()
	var gate: Block = add_block(Vector3(0.0, 3.0, -5.0), Vector3(4.0, 3.0, 0.2))
	await take_gun_out()
	await push(LEFT)
	await ticks(30)
	var harpoon: Harpoon = seen_harpoons()[0]
	assert_true(harpoon.is_stuck())
	assert_almost_eq(harpoon.global_position, Vector3(0.0, player.get_eyes().y, -4.96), Vector3.ONE * 0.05)
	var before: Vector3 = harpoon.global_position
	gate.position.x += 1.5
	await ticks(2)
	assert_almost_eq(harpoon.global_position, before + Vector3.RIGHT * 1.5, Vector3.ONE * 0.01)
	gate.free()
	await ticks(2)
	assert_eq(seen_harpoons().size(), 0)


func test_water_stops_a_harpoon() -> void:
	add_block(Vector3(0.0, 1.0, 5.0), Vector3(4.0, 0.5, 10.0))
	await begin(Vector3(0.0, 1.0, 0.5))
	await take_gun_out()
	player.turn_to(0.0, deg_to_rad(-60.0))
	var direction: Vector3 = Vector3(0.0, -sin(deg_to_rad(60.0)), -cos(deg_to_rad(60.0)))
	var surface: Vector3 = player.get_eyes() + direction * (player.get_eyes().y / -direction.y)
	var target: Target = add_target(surface + direction * 1.5 + Vector3.DOWN * 0.85)
	await push(LEFT)
	await ticks(60)
	assert_eq(hits_on(target), 1, "just below the surface")
	target.position = surface + direction * 7.0 + Vector3.DOWN * 0.85
	weapons.set_harpoons(1)
	await push(LEFT)
	await ticks(60)
	assert_eq(hits_on(target), 1, "deep in the water")
	assert_eq(seen_harpoons().size(), 1, "it sinks")
	assert_true(await until(func() -> bool: return seen_harpoons().is_empty(), 60.0), "and there is no ground here")


func test_nothing_strikes_the_player_or_a_target_that_is_not_active() -> void:
	await begin_on_floor()
	await take_gun_out()
	var own: Target = player.get_target_body()
	watch_signals(own)
	var fallen: Target = add_target(Vector3(0.0, 0.0, -1.0))
	fallen.is_active = false
	var behind: Target = add_target(Vector3(0.0, 0.0, -4.0))
	for pitch: float in [0.0, -89.0, 89.0]:
		player.turn_to(0.0, deg_to_rad(pitch))
		weapons.set_harpoons(1)
		await push(LEFT)
		await ticks(45)
		await push(RIGHT)
		await ticks(60)
	assert_signal_not_emitted(own, "was_hit")
	assert_eq(hits_on(fallen), 0)
	assert_eq(hits_on(behind), 1, "the harpoon flies on")


# Damp


## The gun is loaded again by hand after every shot; everything else is as with a player who
## clicks once in every tick.
func test_a_damp_gun_misfires_in_a_quarter_of_the_shots() -> void:
	await begin_on_floor()
	await take_gun_out()
	weapons.random.seed = 20261225
	weapons.set_damp(true)
	var misfires: int = 0
	for index: int in SHOTS:
		weapons.set_harpoons(1)
		await push(LEFT)
		misfires += weapons.get_harpoons()
	assert_almost_eq(float(misfires) / SHOTS, BALANCE.damp_misfire_chance, 0.03)
	assert_eq(_sounds.count(&"gun_misfire"), misfires, "a wet click each time")
	assert_eq(_sounds.count(&"gun_shot"), SHOTS - misfires)
	assert_eq(_noises.size(), SHOTS - misfires, "a misfire is heard by nobody")


func test_a_dry_gun_never_misfires() -> void:
	await begin_on_floor()
	await take_gun_out()
	for index: int in 400:
		weapons.set_harpoons(1)
		await push(LEFT)
		assert_eq(weapons.get_harpoons(), 0)


func test_after_a_misfire_she_can_soon_try_again() -> void:
	await begin_on_floor()
	await take_gun_out()
	weapons.set_damp(true)
	for index: int in 200:
		if &"gun_misfire" in _sounds:
			break
		weapons.set_harpoons(1)
		await push(LEFT)
	assert_true(weapons.is_loaded(), "the harpoon is still in the gun")
	weapons.set_damp(false)
	var waited: int = 0
	while weapons.is_loaded() and waited < 200:
		await push(LEFT)
		waited += 1
	assert_almost_eq(waited * TICK_S, 0.5, 2.0 * TICK_S)


func test_wading_leaves_the_gun_dry_and_swimming_makes_it_damp() -> void:
	add_block(Vector3(0.0, -0.9, 0.0), Vector3(4.0, 0.5, 4.0))
	add_block(Vector3(0.0, -2.0, -8.0), Vector3(4.0, 0.5, 12.0))
	await begin(Vector3(0.0, -0.9, 0.0))
	await take_gun_out()
	await ticks(60)
	assert_false(weapons.is_damp())
	press(KEY_W)
	assert_true(await until(func() -> bool: return player.get_motion() == Player.Motion.SWIM, 5.0))
	release(KEY_W)
	await ticks(3)
	assert_true(weapons.is_damp())
	assert_false(weapons.is_drawn(), "she swims with both hands")
	await push(LEFT)
	await push(RIGHT)
	assert_true(weapons.is_loaded())
	assert_false(weapons.is_drawn())
	press(KEY_S)
	assert_true(await until(func() -> bool: return player.get_motion() == Player.Motion.WALK, 5.0))
	release(KEY_S)
	await ticks(40)
	assert_true(weapons.is_drawn(), "the gun comes back")
	assert_true(weapons.is_damp(), "it does not dry by itself")


## The crack is a little narrower than she is, and she pulls herself out of it.
func test_the_gun_is_away_while_she_pulls_herself_over_an_edge() -> void:
	add_block(Vector3(-2.29, 0.0, 0.0), Vector3(4.0, 3.0, 10.0))
	add_block(Vector3(2.29, 0.0, 0.0), Vector3(4.0, 3.0, 10.0))
	await begin(Vector3.ZERO)
	await ticks(60)
	await take_gun_out()
	press(KEY_D)
	assert_true(await until(player.is_stepping_over_edge, 2.0))
	await ticks(1)
	assert_false(weapons.is_drawn())
	assert_true(await until(func() -> bool: return not player.is_stepping_over_edge(), 2.0))
	release(KEY_D)
	await ticks(ceili(BALANCE.gun_return_s / TICK_S) + 2)
	assert_true(weapons.is_drawn())


func add_thing(gives: StringName) -> Interactable:
	var thing: Interactable = Interactable.new()
	thing.position = Vector3(0.0, 1.5, -1.2)
	thing.gives = gives
	add_child_autofree(thing)
	return thing


func test_dries_at_a_thing_that_dries_the_gun() -> void:
	await begin_on_floor()
	weapons.set_damp(true)
	await take_gun_out()
	var drops: CPUParticles3D = weapons.get_node("View/Gun/Drops")
	assert_true(drops.emitting)
	assert_true(await until(func() -> bool: return &"gun_drip" in _sounds, 4.0), "a drop is heard")
	var other: Interactable = add_thing(&"")
	await ticks(2)
	await tap(KEY_E)
	assert_true(weapons.is_damp())
	other.free()
	var stove: Interactable = add_thing(&"dry_gun")
	stove.prompt = "Висушити"
	stove.prompt_without_need = "Тут сухо"
	var text: Label = player.get_node("Screen/Reach")
	await ticks(2)
	assert_eq(text.text, "E – Висушити")
	assert_false(&"gun_dry" in _sounds)
	await tap(KEY_E)
	assert_false(weapons.is_damp())
	assert_eq(_sounds.count(&"gun_dry"), 1, "the drops hiss")
	await ticks(2)
	assert_eq(text.text, "Тут сухо", "without the key, because there is nothing to dry")
	await tap(KEY_E)
	assert_eq(_sounds.count(&"gun_dry"), 1)
	assert_false(drops.emitting)
	var heard: int = _sounds.count(&"gun_drip")
	await ticks(300)
	assert_eq(_sounds.count(&"gun_drip"), heard)


func test_finds_a_harpoon_and_sees_the_number_for_a_moment() -> void:
	await begin_on_floor()
	weapons.set_harpoons(1)
	var count: Label = weapons.get_node("Screen/Count")
	assert_false(count.visible)
	await take_gun_out()
	assert_true(count.visible, "when the gun comes out")
	assert_eq(count.text, "1")
	await ticks(130)
	assert_false(count.visible)
	await push(LEFT)
	assert_true(count.visible, "after the shot")
	assert_eq(count.text, "0")
	await ticks(130)
	assert_false(count.visible)
	add_thing(&"harpoon")
	await ticks(2)
	await tap(KEY_E)
	assert_eq(weapons.get_harpoons(), 1)
	assert_true(&"pickup" in _sounds)
	assert_true(count.visible)
	assert_eq(count.text, "1")
	await ticks(100)
	assert_false(weapons.is_loaded())
	await ticks(30)
	assert_true(weapons.is_loaded(), "it goes into the empty gun")
	assert_true(count.visible, "and the number is seen again")
	await ticks(130)
	assert_false(count.visible)


## Three of them lie together, and one use takes them all.
func test_finds_several_harpoons_at_once() -> void:
	await begin_on_floor()
	add_thing(&"harpoon").amount = 3
	await ticks(2)
	await tap(KEY_E)
	assert_eq(weapons.get_harpoons(), BALANCE.harpoon_start_count + 3)
	assert_eq((weapons.get_node("Screen/Count") as Label).text, "%d" % (BALANCE.harpoon_start_count + 3))


# The wrench


func test_the_wrench_strikes_a_moment_after_the_key() -> void:
	await begin_on_floor()
	var target: Target = add_target(Vector3(0.0, 0.0, -1.5))
	mouse(RIGHT, true)
	var waited: int = 0
	while hits_on(target) == 0 and waited < 100:
		await ticks(1)
		waited += 1
	assert_almost_eq(waited * TICK_S, BALANCE.wrench_windup_s, 2.0 * TICK_S)
	assert_signal_emitted_with_parameters(target, "was_hit", [player.get_eyes()])
	await ticks(180)
	assert_eq(hits_on(target), 1, "one blow, also while the button is held")
	assert_eq(_sounds, [&"wrench_swing", &"wrench_body"] as Array[StringName])
	assert_eq(_drawn, [true, false] as Array[bool], "the wrench is a drawn weapon for the blow")
	assert_eq(_noises.size(), 0)


func test_blows_follow_each_other_no_faster_than_the_swing() -> void:
	await begin_on_floor()
	var target: Target = add_target(Vector3(0.0, 0.0, -1.5))
	var count: int = roundi(BALANCE.wrench_swing_s * 3.0 / TICK_S)
	for index: int in count:
		await push(RIGHT)
	assert_between(hits_on(target), 2, 3)


func test_the_wrench_reaches_as_far_as_it_should() -> void:
	await begin_on_floor()
	var radius: float = 0.3
	var target: Target = add_target(Vector3(0.0, 0.0, -BALANCE.wrench_reach_m - radius - 0.1))
	await push(RIGHT)
	await ticks(60)
	assert_eq(hits_on(target), 0, "too far")
	target.position.z = -BALANCE.wrench_reach_m - radius + 0.1
	await push(RIGHT)
	await ticks(60)
	assert_eq(hits_on(target), 1, "near enough")
	target.position = Vector3(radius + 0.15, 0.0, -1.0)
	await push(RIGHT)
	await ticks(60)
	assert_eq(hits_on(target), 2, "a little aside")
	target.position.x = radius + 0.6
	await push(RIGHT)
	await ticks(60)
	assert_eq(hits_on(target), 2, "beside her")


func test_the_wrench_strikes_only_the_nearest_and_not_through_a_wall() -> void:
	await begin_on_floor()
	var far: Target = add_target(Vector3(0.1, 0.0, -1.7))
	var near: Target = add_target(Vector3(-0.2, 0.0, -1.2))
	await push(RIGHT)
	await ticks(60)
	assert_eq([hits_on(near), hits_on(far)], [1, 0])
	add_block(Vector3(0.0, 3.0, -0.8), Vector3(4.0, 3.0, 0.02))
	await push(RIGHT)
	await ticks(60)
	assert_eq([hits_on(near), hits_on(far)], [1, 0])
	assert_eq(_sounds.back(), &"wrench_wall")


func test_no_shot_during_a_blow() -> void:
	await begin_on_floor()
	await take_gun_out()
	await push(RIGHT)
	await push(LEFT)
	assert_true(weapons.is_loaded())
	await ticks(60)
	await push(LEFT)
	assert_false(weapons.is_loaded())


# The view


## A wall is never nearer to her eyes than the sides of her body.
func test_the_models_are_too_small_to_reach_into_a_wall() -> void:
	await begin_on_floor()
	await take_gun_out()
	var camera: Camera3D = player.get_node("Camera")
	var count: int = 0
	for model: Node in weapons.get_node("View/Gun").find_children("*", "MeshInstance3D", true, false):
		var mesh: MeshInstance3D = model as MeshInstance3D
		var box: AABB = camera.global_transform.affine_inverse() * mesh.global_transform * mesh.get_aabb()
		for corner: int in 8:
			assert_lt(Vector2(box.get_endpoint(corner).x, box.get_endpoint(corner).z).length(), BALANCE.body_radius_m)
		count += 1
	assert_gt(count, 5)
	for shape: Node in weapons.find_children("*", "GeometryInstance3D", true, false):
		assert_eq((shape as GeometryInstance3D).cast_shadow, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)


# Whom she does not fight


func test_she_does_not_shoot_or_strike_a_friend() -> void:
	await begin_on_floor()
	var friend: Target = add_target(Vector3(0.0, 0.0, -1.0))
	friend.is_friend = true
	var enemy: Target = add_target(Vector3(0.0, 0.0, -6.0))
	await take_gun_out()
	await push(LEFT)
	await ticks(60)
	assert_eq(seen_harpoons().size(), 0, "no shot at him, or through him")
	await push(RIGHT)
	await ticks(60)
	assert_eq(hits_on(friend), 0)
	# Past him she may.
	friend.position.x = 2.0
	await ticks(3)
	await push(LEFT)
	await ticks(60)
	assert_eq(hits_on(enemy), 1)
	assert_eq(hits_on(friend), 0)


# The rule of the station, in the level itself


func test_weapons_do_nothing_in_the_station_and_work_elsewhere() -> void:
	WaterSystem.set_state_immediately(WaterSystem.State.DROUGHT)
	add_child_autofree(LEVEL.instantiate())
	for enemy: Node in get_tree().get_nodes_in_group(Enemy.GROUP):
		enemy.free()
	await begin(Vector3(0.0, 3.1, 95.0))
	var target: Target = add_target(Vector3.ZERO)
	var zones: Array[Zone] = []
	for node: Node in get_tree().get_nodes_in_group(Zone.GROUP):
		zones.append(node as Zone)
	assert_eq(zones.size(), 7)
	for zone: Zone in zones:
		var start: Transform3D = DebugKeys.start_of(zone)
		player.place_at(start.origin, start.basis.get_euler().y)
		await _try_weapons(target, not zone.number in [2, 3, 4], "zone %d" % zone.number)
	var in_station: Dictionary[String, Vector3] = {
		"canal bed": Vector3(0.0, -1.45, -3.0), "quay": Vector3(-8.15, 0.3, 10.0),
		"lowest tier": Vector3(-7.0, 2.4, 0.0), "middle tier": Vector3(2.7, 5.6, 11.0),
		"top tier": Vector3(7.0, 8.8, 0.0), "bell room": Vector3(2.7, 5.6, 25.5)}
	for place: String in in_station:
		player.place_at(in_station[place])
		await _try_weapons(target, false, place)
	player.place_at(HALL_END)
	await ticks(30)
	player.place_at(STUB)
	await _try_weapons(target, false, "between the zones 2 and 3")


## Whatever she can stand on or swim in between the ends of the hall belongs to the station, in
## every state of the water.
func test_every_place_of_the_hall_belongs_to_the_station() -> void:
	add_child_autofree(LEVEL.instantiate())
	await ticks(1)
	for state: String in ["drought", "working", "surge"]:
		var data: NavigationData = load("res://level/navigation/%s.res" % state)
		var places: PackedVector3Array = data.walk.vertices + data.swim.vertices
		var count: int = 0
		var wrong: PackedStringArray = []
		for place: Vector3 in places:
			if absf(place.z) > 21.0:
				continue
			count += 1
			if Zone.number_at(get_tree(), place) != 3:
				wrong.append("%.1v" % place)
		assert_gt(count, 100, state)
		assert_eq(wrong, PackedStringArray(), state)


## The gun is out when she comes from the tunnel, and she shoots in the first moment.
func test_the_rule_holds_from_the_first_step_into_the_station() -> void:
	add_child_autofree(LEVEL.instantiate())
	for enemy: Node in get_tree().get_nodes_in_group(Enemy.GROUP):
		enemy.free()
	for goes_in: bool in [true, false]:
		await begin(Vector3(0.0, 0.3, 40.0 if goes_in else 36.0))
		player.turn_to(0.0 if goes_in else PI)
		await tap(KEY_Q)
		await ticks(60)
		assert_true(weapons.is_drawn())
		press(KEY_W)
		var zone: int = 2 if goes_in else 1
		assert_true(await until(func() -> bool: return Zone.number_at(get_tree(), feet()) == zone, 5.0))
		await push(LEFT)
		await ticks(2)
		release(KEY_W)
		assert_eq(weapons.get_harpoons(), BALANCE.harpoon_start_count - (0 if goes_in else 1), "in zone %d" % zone)
		player.free()


func _try_weapons(target: Target, works: bool, where: String) -> void:
	target.is_active = false
	weapons.set_harpoons(1)
	await ticks(5)
	assert_eq(player.get_motion(), Player.Motion.WALK, where)
	_noises.clear()
	_sounds.clear()
	_drawn.clear()
	await tap(KEY_Q)
	assert_true(weapons.is_drawn(), where)
	await ticks(30)
	await push(LEFT)
	await ticks(60)
	assert_eq(weapons.get_harpoons(), 0 if works else 1, where)
	assert_eq(_noises.size(), 1 if works else 0, where)
	assert_eq(&"gun_shot" in _sounds, works, where)
	target.global_position = player.global_position - player.global_basis.z
	target.is_active = true
	var hits: int = hits_on(target)
	await push(RIGHT)
	await ticks(60)
	assert_eq(hits_on(target) - hits, 1 if works else 0, where)
	await tap(KEY_Q)
	assert_false(weapons.is_drawn(), where)
	await push(RIGHT)
	assert_true(weapons.is_drawn(), where)
	await ticks(60)
	assert_eq(hits_on(target) - hits, 2 if works else 0, where)
	assert_false(weapons.is_drawn(), where)
	assert_eq(&"wrench_swing" in _sounds, works, where)
