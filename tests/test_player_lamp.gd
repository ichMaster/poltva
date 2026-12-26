extends PlayerTest
## The player's lamp: how long it burns, what its light tells about the charge, the crank and
## who hears it, the key hints, and the place among the lights with shadows. The keys and the
## physics ticks are real; the light is read from the light itself.

const GRID: PackedScene = preload("res://level/light_grid.tscn")
const TUNNEL: PackedScene = preload("res://level/zones/zone_1_tunnel.tscn")
const FOOTBRIDGE: PackedScene = preload("res://level/zones/zone_2_footbridge.tscn")
const LIGHT_GRID: PackedScene = preload("res://level/light_grid.tscn")

var _lamp: PlayerLamp
var _light: SpotLight3D
var _clock: WalkClock = WalkClock.new()
## The feet at each noise of the crank.
var _noises: Array[Vector3] = []


func before_each() -> void:
	_noises.clear()
	NoiseBus.noise_emitted.connect(_on_noise)
	# The lamp burns for minutes, so this is faster than in the other tests of the player.
	_clock.speed_up()


func after_each() -> void:
	_clock.restore()
	NoiseBus.noise_emitted.disconnect(_on_noise)
	Sounds._streams.clear()
	super()


# The switch


func test_f_switches_the_light_on_and_off() -> void:
	await _start()
	assert_eq(_seen(), 0.0, "she starts in the dark")
	for round: int in 2:
		await tap(KEY_F)
		assert_gt(_seen(), 0.0)
		assert_true(player.get_target_body().lamp_is_on)
		await ticks(30)
		assert_gt(_seen(), 0.0, "stays on after the key")
		await tap(KEY_F)
		assert_eq(_seen(), 0.0)
		assert_false(player.get_target_body().lamp_is_on)


func test_a_key_held_down_switches_only_once() -> void:
	await _start()
	press(KEY_F)
	await ticks(60)
	assert_gt(_seen(), 0.0)
	release(KEY_F)
	await ticks(10)
	assert_gt(_seen(), 0.0)


func test_her_keys_do_nothing_while_she_is_held() -> void:
	await _start()
	player.set_held(true)
	await tap(KEY_F)
	assert_eq(_seen(), 0.0)
	press(KEY_R)
	await ticks(60)
	assert_eq(_lamp.get_charge_s(), BALANCE.lamp_start_charge_s)
	assert_eq(_noises.size(), 0)
	release(KEY_R)
	press(KEY_F)
	await ticks(5)
	player.set_held(false)
	await ticks(5)
	assert_eq(_seen(), 0.0, "a key from before does not count")


func test_the_charge_falls_only_while_the_lamp_is_on() -> void:
	await _start()
	await ticks(600)
	assert_eq(_lamp.get_charge_s(), BALANCE.lamp_start_charge_s)
	await tap(KEY_F)
	await ticks(600)
	assert_almost_eq(_lamp.get_charge_s(), BALANCE.lamp_start_charge_s - 10.0, 0.2)
	await tap(KEY_F)
	var rest: float = _lamp.get_charge_s()
	await ticks(300)
	assert_eq(_lamp.get_charge_s(), rest)


# Criterion 2.1


func test_a_full_lamp_lasts_four_minutes() -> void:
	await _start()
	_lamp.set_charge_s(BALANCE.lamp_charge_s)
	assert_almost_eq(await _burning_time(), 240.0, 1.0)
	assert_false(player.get_target_body().lamp_is_on)
	assert_true(_lamp.is_switched_on(), "it is empty and not switched off")


func test_the_crank_gives_light_at_the_rate_of_the_balance() -> void:
	await _start()
	_lamp.set_charge_s(0.0)
	press(KEY_R)
	await ticks(600)
	release(KEY_R)
	await ticks(2)
	assert_eq(_seen(), 0.0, "cranking does not switch it on")
	assert_almost_eq(await _burning_time(), 10.0 * BALANCE.crank_recharge_rate, 1.0)


func test_the_crank_gives_as_much_while_the_lamp_burns() -> void:
	await _start()
	_lamp.set_charge_s(60.0)
	await tap(KEY_F)
	press(KEY_R)
	var before: float = _lamp.get_charge_s()
	await ticks(600)
	release(KEY_R)
	assert_almost_eq(_lamp.get_charge_s() - before, 10.0 * (BALANCE.crank_recharge_rate - 1.0), 1.0)


func test_the_crank_fills_the_lamp_and_no_more() -> void:
	await _start()
	_lamp.set_charge_s(0.0)
	press(KEY_R)
	var fill_s: float = BALANCE.lamp_charge_s / BALANCE.crank_recharge_rate
	assert_false(await until(_is_full, fill_s - 0.5))
	assert_true(await until(_is_full, 1.0))
	await ticks(300)
	release(KEY_R)
	assert_almost_eq(await _burning_time(), 240.0, 1.0)


# What the light tells


func test_the_light_tells_how_much_charge_is_left() -> void:
	await _start()
	_lamp.set_switched_on(true)
	var full: Array[float] = await _watch(BALANCE.lamp_charge_s, 6.0)
	var enough: Array[float] = await _watch(BALANCE.lamp_dims_below_s + 8.0, 6.0)
	var weak: Array[float] = await _watch(BALANCE.lamp_dims_below_s * 0.5, 6.0)
	var last: Array[float] = await _watch(6.0, 5.9)
	assert_almost_eq(_mean(enough), _mean(full), _mean(full) * 0.01, "no change above the limit")
	assert_almost_eq(_unrest(full), 0.0, 0.001, "a charged lamp does not flicker")
	assert_lt(_mean(weak), _mean(full) * 0.55, "clearly weaker")
	assert_lt(_mean(last), _mean(weak) * 0.55, "and weaker again at the end")
	assert_gt(_unrest(weak), 0.05, "a weak lamp flickers")
	assert_gt(_unrest(last), _unrest(weak) * 1.5, "and more and more")
	assert_gt(last.min(), 0.0, "it is not out before the end")


func test_the_light_does_not_jump_at_the_limit() -> void:
	await _start()
	_lamp.set_switched_on(true)
	var values: Array[float] = await _watch(BALANCE.lamp_dims_below_s + 0.5, 1.0)
	for index: int in range(1, values.size()):
		assert_almost_eq(values[index], values[index - 1], values[0] * 0.05)


func test_the_flicker_has_no_rhythm() -> void:
	await _start()
	_lamp.set_switched_on(true)
	var values: Array[float] = await _watch(16.0, 14.0)
	var middle: float = _mean(values)
	var gaps: Array[float] = []
	var last_dip: int = -1
	for index: int in range(1, values.size()):
		if values[index] < middle * 0.7 and values[index - 1] >= middle * 0.7:
			if last_dip >= 0:
				gaps.append((index - last_dip) * TICK_S)
			last_dip = index
	assert_gt(gaps.size(), 5, "the light dips again and again")
	assert_gt(gaps.max(), gaps.min() * 2.0, "after pauses of different length")


func test_an_empty_lamp_lights_up_as_soon_as_she_cranks() -> void:
	await _start()
	_lamp.set_charge_s(0.5)
	_lamp.set_switched_on(true)
	assert_true(await until(func() -> bool: return _seen() > 0.0, 0.1))
	assert_true(await until(func() -> bool: return _seen() == 0.0, 1.0))
	await ticks(60)
	assert_eq(_seen(), 0.0)
	press(KEY_R)
	assert_true(await until(func() -> bool: return _seen() > 0.0, 0.1))
	assert_true(player.get_target_body().lamp_is_on)
	for index: int in 120:
		await ticks(1)
		assert_gt(_seen(), 0.0)


## Otherwise somebody who presses F in the dark would crank for nothing.
func test_the_key_does_not_switch_off_an_empty_lamp() -> void:
	await _start()
	_lamp.set_charge_s(0.0)
	_lamp.set_switched_on(true)
	await tap(KEY_F)
	assert_true(_lamp.is_switched_on())
	_lamp.set_switched_on(false)
	await tap(KEY_F)
	assert_true(_lamp.is_switched_on(), "but on")
	press(KEY_R)
	assert_true(await until(func() -> bool: return _seen() > 0.0, 0.2))
	release(KEY_R)
	await tap(KEY_F)
	assert_false(_lamp.is_switched_on(), "with some light in it the key works as always")


func test_the_target_shows_the_lamp_exactly_while_it_burns() -> void:
	await _start()
	_lamp.set_charge_s(1.0)
	var wrong: int = 0
	var changes: int = 0
	var was_seen: bool = false
	for index: int in 400:
		if index == 20 or index == 250:
			press(KEY_F)
		elif index == 30 or index == 260:
			release(KEY_F)
		elif index == 150:
			press(KEY_R)
		elif index == 200:
			release(KEY_R)
		await ticks(1)
		var is_seen: bool = _seen() > 0.0
		wrong += int(player.get_target_body().lamp_is_on != is_seen)
		changes += int(is_seen != was_seen)
		was_seen = is_seen
	assert_eq(wrong, 0)
	assert_eq(changes, 4, "on, empty, cranked, off")


func test_the_only_light_is_warm_and_casts_a_shadow() -> void:
	await _start()
	assert_eq(player.find_children("*", "Light3D", true, false), [_light] as Array[Node])
	assert_true(_light.shadow_enabled)
	assert_gt(_light.light_color.r, _light.light_color.b * 1.5)


func test_the_light_falls_on_the_ground_before_her() -> void:
	await _start()
	await tap(KEY_F)
	for ahead: float in [1.5, 5.0, 12.0]:
		var place: Vector3 = feet() + Vector3.FORWARD * ahead
		var way: Vector3 = place - _light.global_position
		var angle: float = rad_to_deg(way.angle_to(-_light.global_basis.z))
		assert_lt(angle, _light.spot_angle, "in the cone at %.1f m" % ahead)
		assert_lt(way.length(), _light.spot_range * 0.8, "near enough at %.1f m" % ahead)
	var from_eyes: Vector3 = _light.global_position - player.get_eyes()
	assert_lt(from_eyes.x, -0.1, "from the left hand")
	assert_lt(Vector2(from_eyes.x, from_eyes.z).length(), BALANCE.body_radius_m, "but not from inside a wall")


# The crank


func test_cranking_is_heard_twice_a_second() -> void:
	await _start()
	await ticks(60)
	assert_eq(_noises.size(), 0)
	press(KEY_R)
	press(KEY_W)
	await ticks(600)
	release(KEY_W)
	release(KEY_R)
	assert_between(_noises.size(), 19, 21)
	assert_gt(_noises[0].z - _noises[-1].z, 10.0, "each one from where she is")
	assert_almost_eq(_noises[-1].y, 0.0, 0.01, "at her feet")
	await ticks(60)
	assert_between(_noises.size(), 19, 21, "silent after the key")


func test_a_full_lamp_stops_the_crank() -> void:
	await _start()
	await tap(KEY_F)
	_lamp.set_charge_s(BALANCE.lamp_charge_s - 8.0)
	press(KEY_R)
	assert_true(await until(_is_full, 3.0))
	var heard: int = _noises.size()
	assert_gt(heard, 1)
	await ticks(180)
	assert_eq(_noises.size(), heard, "no noise for nothing")
	assert_false(_lamp.is_cranking())
	release(KEY_R)
	await ticks(60)
	press(KEY_R)
	await ticks(5)
	assert_gt(_noises.size(), heard, "it turns again with a new press")


func test_on_the_rungs_the_light_stays_but_the_crank_does_not_turn() -> void:
	add_rungs(Vector3(0, 0, -2), 5.0)
	add_block(Vector3(0, 5, -3.5), Vector3(4, 5, 2.4))
	await _start()
	await tap(KEY_F)
	press(KEY_W)
	assert_true(await until(func() -> bool: return player.get_motion() == Player.Motion.CLIMB, 3.0))
	press(KEY_R)
	await ticks(60)
	assert_eq(player.get_motion(), Player.Motion.CLIMB)
	assert_gt(_seen(), 0.0)
	assert_eq(_noises.size(), 0)
	assert_lt(_lamp.get_charge_s(), BALANCE.lamp_start_charge_s)


func test_in_deep_water_the_light_stays_but_the_crank_does_not_turn() -> void:
	add_block(Vector3(0, -3, 0), Vector3(30, 1, 30))
	await _start_at(Vector3(0, -1.2, 0))
	assert_true(await until(func() -> bool: return player.get_motion() == Player.Motion.SWIM, 3.0))
	await tap(KEY_F)
	press(KEY_R)
	await ticks(60)
	assert_eq(player.get_motion(), Player.Motion.SWIM)
	assert_gt(_seen(), 0.0)
	assert_eq(_noises.size(), 0)
	assert_lt(_lamp.get_charge_s(), BALANCE.lamp_start_charge_s)


func test_the_sounds_of_the_switch_and_the_crank() -> void:
	var click_sound: AudioStreamWAV = _sound(&"lamp_click")
	var crank_sound: AudioStreamWAV = _sound(&"crank")
	await _start()
	var click: AudioStreamPlayer = _lamp.get_node("Click")
	var crank: AudioStreamPlayer = _lamp.get_node("Crank")
	assert_eq(click.stream, click_sound)
	assert_eq(crank.stream, crank_sound)
	assert_eq([click.bus, crank.bus], [&"World", &"World"])
	assert_false(click.playing)
	watch_signals(click)
	await tap(KEY_F)
	# On a busy machine the short sound can be over by now.
	assert_true(click.playing or get_signal_emit_count(click, "finished") > 0)
	assert_false(crank.playing)
	press(KEY_R)
	await ticks(5)
	assert_true(crank.playing)
	release(KEY_R)
	await ticks(2)
	assert_false(crank.playing)


# Key hints


func test_darkness_brings_the_key_of_the_lamp_once() -> void:
	await _start()
	var wait_s: float = _lamp.dark_before_hint_s
	await ticks(roundi((wait_s - 1.0) / TICK_S))
	assert_eq(_hint(), "")
	assert_true(await until(func() -> bool: return _hint() == "F – лампа", 2.0))
	assert_true(await until(func() -> bool: return _hint() == "", _lamp.hint_shown_s + 0.5), "goes by itself")
	await ticks(roundi((wait_s + 5.0) / TICK_S))
	assert_eq(_hint(), "", "and does not come again")


func test_the_hint_waits_while_she_reads_the_map() -> void:
	await _start()
	assert_true(await until(func() -> bool: return _hint() != "", 6.0))
	(player.get_node("Purse") as PlayerPurse).set_map(WaterSystem.State.WORKING)
	var map: PlayerMap = player.get_node("Map")
	map.unfold()
	assert_true(map.is_unfolded())
	await ticks(roundi((_lamp.hint_shown_s + 1.0) / TICK_S))
	assert_false((_lamp.get_node("Hints") as CanvasLayer).visible)
	map.fold()
	await ticks(2)
	assert_true((_lamp.get_node("Hints") as CanvasLayer).visible)
	assert_eq(_hint(), "F – лампа", "all of its time is left")


func test_the_hint_goes_when_she_takes_the_lamp() -> void:
	await _start()
	assert_true(await until(func() -> bool: return _hint() != "", 6.0))
	await tap(KEY_F)
	assert_eq(_hint(), "")


func test_whoever_has_found_the_key_gets_no_hint() -> void:
	await _start()
	await tap(KEY_F)
	await tap(KEY_F)
	await ticks(600)
	assert_eq(_hint(), "")


func test_the_hint_waits_for_darkness() -> void:
	var lamp: OmniLight3D = OmniLight3D.new()
	lamp.omni_range = 6.0
	lamp.position = Vector3(2, 2, 0)
	lamp.add_to_group(PlayerLamp.LAMP_GROUP)
	add_child_autofree(lamp)
	await _start()
	await ticks(600)
	assert_eq(_hint(), "", "beside a station lamp")
	lamp.hide()
	assert_true(await until(func() -> bool: return _hint() != "", 6.0), "after it has gone out")


func test_a_lamp_behind_a_wall_does_not_count() -> void:
	var lamp: OmniLight3D = OmniLight3D.new()
	lamp.omni_range = 6.0
	lamp.position = Vector3(2, 2, 0)
	lamp.add_to_group(PlayerLamp.LAMP_GROUP)
	add_child_autofree(lamp)
	add_block(Vector3(1, 4, 0), Vector3(0.2, 4, 6))
	await _start()
	assert_true(await until(func() -> bool: return _hint() != "", 6.0))


## The lights are as LightGrid sets them in the level: some daylight falls through the street grating
## where she starts, and the tunnel behind it is dark.
func test_the_entrance_tunnel_is_dark_and_the_footbridge_is_not() -> void:
	add_child_autofree(TUNNEL.instantiate())
	add_child_autofree(FOOTBRIDGE.instantiate())
	add_child_autofree(LIGHT_GRID.instantiate())
	await _start_at(Vector3(0, 3.1, 95))
	await ticks(10)
	assert_gt(_lamp.get_light_at(Vector3(0, 3.1 + BALANCE.stand_height_m - 0.12, 95)), _lamp.dark_below, "daylight")
	for z: int in range(90, 41, -2):
		var floor_y: float = clampf(3.1 - (92.5 - z) * 0.05, 0.3, 3.1)
		var eyes: Vector3 = Vector3(0, floor_y + BALANCE.stand_height_m - 0.12, z)
		assert_lt(_lamp.get_light_at(eyes), _lamp.dark_below, "dark at z %d" % z)
	assert_gt(_lamp.get_light_at(Vector3(0, 1.9, 31)), _lamp.dark_below, "the lantern of the guard")
	assert_eq(_hint(), "", "not in the daylight")
	press(KEY_W)
	assert_true(await until(func() -> bool: return _hint() == "F – лампа", 12.0), "after some seconds of the way")
	release(KEY_W)
	gut.p("the hint comes at z %.1f" % player.global_position.z)
	assert_gt(player.global_position.z, 60.0, "well before the footbridge")


func test_the_first_weak_light_brings_the_key_of_the_crank_once() -> void:
	await _start()
	await tap(KEY_F)
	await ticks(roundi((BALANCE.lamp_start_charge_s - BALANCE.lamp_dims_below_s - 0.5) / TICK_S))
	assert_eq(_hint(), "")
	assert_true(await until(func() -> bool: return _hint() == "R – крутити ручку (тримати)", 1.0))
	press(KEY_R)
	assert_true(await until(func() -> bool: return _hint() == "", 1.5), "goes when she does it")
	release(KEY_R)
	_lamp.set_charge_s(20.0)
	await ticks(120)
	assert_eq(_hint(), "")


func test_the_hint_for_the_crank_waits_until_she_can_turn_it() -> void:
	add_block(Vector3(0, -3, 0), Vector3(30, 1, 30))
	await _start_at(Vector3(0, -1.2, 0))
	assert_true(await until(func() -> bool: return player.get_motion() == Player.Motion.SWIM, 3.0))
	await tap(KEY_F)
	_lamp.set_charge_s(30.0)
	await ticks(120)
	assert_eq(_hint(), "")
	add_block(Vector3(0, 0.2, 0), Vector3(8, 0.5, 8))
	player.place_at(Vector3(0, 0.2, 0))
	assert_true(await until(func() -> bool: return _hint() != "", 1.0))


# Shadows


## Counts at the end of every frame, when nothing changes any more before the picture.
class ShadowCounter extends Node:
	var most: int = 0
	var of_grid: int = 0

	func _init() -> void:
		process_priority = 1000

	func _process(_delta: float) -> void:
		var all: int = 0
		of_grid = 0
		for node: Node in get_tree().root.find_children("*", "Light3D", true, false):
			var light: Light3D = node as Light3D
			if light.shadow_enabled and light.is_visible_in_tree():
				all += 1
				of_grid += int(light is OmniLight3D)
		most = maxi(most, all)


func test_the_lamp_takes_one_of_the_six_shadows_while_it_burns() -> void:
	add_child_autofree(GRID.instantiate())
	var counter: ShadowCounter = ShadowCounter.new()
	add_child_autofree(counter)
	add_block(Vector3(0, 5.6, 0), Vector3(16, 0.5, 40))
	await _start_at(Vector3(0, 5.6, 0))
	await _frames(20)
	assert_eq(counter.of_grid, 6)
	for round: int in 3:
		_lamp.set_charge_s(BALANCE.lamp_charge_s)
		await tap(KEY_F)
		await _frames(2)
		assert_gt(_seen(), 0.0)
		assert_eq(counter.of_grid, 5, "gives one up at once")
		await _frames(20)
		assert_eq(counter.of_grid, 5)
		await tap(KEY_F)
		await _frames(20)
		assert_eq(counter.of_grid, 6, "and has it back")
	assert_eq(counter.most, 6, "never more in any frame")


func _start() -> void:
	add_block(Vector3(0, 0, 0), Vector3(60, 1, 60))
	await _start_at(Vector3.ZERO)


func _start_at(place: Vector3) -> void:
	await start_at(place)
	_lamp = player.get_node("Camera/Lamp")
	_light = _lamp.get_node("Light")


## The light as it leaves the lamp, or 0.
func _seen() -> float:
	if not _light.is_visible_in_tree():
		return 0.0
	return _light.light_energy * _light.light_color.srgb_to_linear().get_luminance()


## Switches the lamp on and measures how long there is light.
func _burning_time() -> float:
	await tap(KEY_F)
	assert_gt(_seen(), 0.0)
	# The key was held for 4 ticks and the light came with the first of them.
	var count: int = 6
	while _seen() > 0.0 and count < 30000:
		await get_tree().physics_frame
		count += 1
	return count * TICK_S


## The light in every tick from this charge on.
func _watch(charge_s: float, seconds: float) -> Array[float]:
	_lamp.set_charge_s(charge_s)
	await ticks(30)
	_lamp.set_charge_s(charge_s)
	var values: Array[float] = []
	for index: int in roundi(seconds / TICK_S):
		await get_tree().physics_frame
		values.append(_seen())
	return values


func _mean(values: Array[float]) -> float:
	var sum: float = 0.0
	for value: float in values:
		sum += value
	return sum / values.size()


## The usual distance from the mean, as a part of it.
func _unrest(values: Array[float]) -> float:
	var middle: float = _mean(values)
	var sum: float = 0.0
	for value: float in values:
		sum += absf(value - middle)
	return sum / values.size() / middle


func _is_full() -> bool:
	return _lamp.get_charge_s() > BALANCE.lamp_charge_s - 0.1


func _hint() -> String:
	var label: Label = _lamp.get_node("Hints/Hint")
	return label.text if label.is_visible_in_tree() else ""


## A second of silence under the name of a sound, until the test is over.
func _sound(sound_name: StringName) -> AudioStreamWAV:
	var stream: AudioStreamWAV = AudioStreamWAV.new()
	stream.data.resize(44100)
	stream.mix_rate = 44100
	Sounds._streams[sound_name] = stream
	return stream


func _frames(count: int) -> void:
	for index: int in count:
		await get_tree().process_frame


func _on_noise(place: Vector3, radius: float, source: StringName) -> void:
	if source == &"player_crank":
		assert_eq(radius, BALANCE.crank_noise_radius_m)
		_noises.append(place)
