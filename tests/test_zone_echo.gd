extends GutTest
## Criterion 5.6: voices echo more in the hall than in the passages. The echoes are measured: a
## click goes through the bus of each zone, and the engine mixes it as it does in the game, only
## for nobody. Besides that, the echo of all other sounds follows the player from zone to zone.

const LEVEL: PackedScene = preload("res://level/dry_ford.tscn")
const HALL: int = 3
const SLUICE: int = 6
## Shorter than the longest echo: its fall by 35 dB is over after half of its time.
const CLICK_S: float = 2.5
const FRAME_S: float = 1.0 / 60.0
## Where a head is in each zone.
const PLACES: Dictionary[int, Vector3] = {
	1: Vector3(0.0, 2.5, 50.0), 2: Vector3(0.0, 1.9, 33.0), 3: Vector3(6.0, 1.9, 5.0), 4: Vector3(2.7, 7.2, 26.5),
	5: Vector3(0.0, 0.2, -50.0), 6: Vector3(6.0, 4.6, -90.0), 7: Vector3(2.7, 7.2, -40.0),
	WayBack.NUMBER: Vector3(-23.9, 7.8, -55.0),
}

var _level: Node3D
var _echo: ZoneEcho
var _camera: Camera3D


func after_each() -> void:
	if is_instance_valid(_level):
		_level.free()


# How each zone echoes


func test_the_hall_echoes_longer_and_stronger_than_the_passages() -> void:
	var meter: EchoMeter = add_child_autofree(EchoMeter.new())
	var buses: Array[StringName] = ZoneEcho.BUSES.slice(1)
	var clicks: Dictionary[StringName, PackedVector2Array] = await meter.record(buses, EchoMeter.click(), CLICK_S)
	var echoes: Dictionary[int, EchoMeter.Echo] = {}
	for zone: int in range(1, ZoneEcho.BUSES.size()):
		var echo: EchoMeter.Echo = EchoMeter.measure(clicks[ZoneEcho.BUSES[zone]])
		echoes[zone] = echo
		gut.p("zone %d: %.2f s, %.1f dB, %.1f dB" % [zone, echo.seconds, echo.direct_db, echo.clarity_db])
		assert_between(echo.seconds, 0.5, 3.2, "zone %d" % zone)
		assert_gt(echo.clarity_db, 3.0, "every word stays clear in zone %d" % zone)
	for zone: int in [2, 4, 5]:
		assert_gt(echoes[HALL].seconds, echoes[zone].seconds * 1.8, "clearly longer than in zone %d" % zone)
		assert_lt(echoes[HALL].direct_db, echoes[zone].direct_db - 4.0, "clearly stronger than in zone %d" % zone)
	for zone: int in [1, 7, WayBack.NUMBER]:
		assert_gt(echoes[HALL].seconds, echoes[zone].seconds * 1.2, "longer than in zone %d" % zone)
		assert_lt(echoes[HALL].direct_db, echoes[zone].direct_db - 2.0, "stronger than in zone %d" % zone)
	assert_gt(echoes[SLUICE].seconds, echoes[HALL].seconds, "bare walls against wood and cloth")
	for zone: int in [1, 2, 4, 5, 7]:
		assert_gt(echoes[WayBack.NUMBER].seconds, echoes[zone].seconds, "the long tunnel after zone %d" % zone)
	for bus: StringName in buses:
		assert_eq(AudioServer.get_bus_effect_count(AudioServer.get_bus_index(bus)), 1, "the meter has left %s as it was" % bus)


## The meter itself, with a sound whose fall is known.
func test_the_meter_finds_a_fall_that_is_known() -> void:
	var frames: PackedVector2Array = []
	frames.resize(roundi(2.0 * AudioServer.get_mix_rate()))
	frames[0] = Vector2.ONE
	var noise: RandomNumberGenerator = RandomNumberGenerator.new()
	noise.seed = 1
	for index: int in range(roundi(0.03 * AudioServer.get_mix_rate()), frames.size()):
		var at_s: float = index / AudioServer.get_mix_rate()
		frames[index] = Vector2.ONE * noise.randf_range(-0.05, 0.05) * db_to_linear(-60.0 * at_s / 1.2)
	assert_almost_eq(EchoMeter.measure(frames).seconds, 1.2, 0.06)


func test_the_buses_of_the_zones() -> void:
	for bus: StringName in ZoneEcho.BUSES:
		var index: int = AudioServer.get_bus_index(bus)
		assert_gt(index, AudioServer.get_bus_index(&"Voice"), "%s is there, and mixed before its goal" % bus)
		assert_eq(AudioServer.get_bus_send(index), &"Voice", bus)
		assert_eq(AudioServer.get_bus_effect_count(index), 1, bus)
		assert_true(AudioServer.is_bus_effect_enabled(index, ZoneEcho.REVERB_EFFECT), bus)
		assert_eq(ZoneEcho.reverb_of(bus).dry, 1.0, "the voice itself is as loud in %s as everywhere" % bus)
	var world: int = AudioServer.get_bus_index(ZoneEcho.WORLD_BUS)
	assert_eq(AudioServer.get_bus_effect_count(world), 1)
	assert_true(AudioServer.is_bus_effect_enabled(world, ZoneEcho.REVERB_EFFECT))
	assert_eq(ZoneEcho.reverb_of(ZoneEcho.WORLD_BUS).dry, 1.0)
	for dry: StringName in [&"Own", &"Music"]:
		assert_eq(AudioServer.get_bus_effect_count(AudioServer.get_bus_index(dry)), 0, "%s has no echo" % dry)
		assert_eq(AudioServer.get_bus_send(AudioServer.get_bus_index(dry)), &"Master", dry)


# The echo around the player


func test_the_sounds_around_her_echo_as_the_zone_does() -> void:
	_enter_level()
	for zone: int in PLACES:
		_camera.position = PLACES[zone]
		_let_pass(ZoneEcho.CHECK_S + ZoneEcho.CHANGE_S + 0.1)
		_assert_echoes_like(zone)


func test_the_first_echo_is_there_at_once() -> void:
	_enter_level()
	_camera.position = PLACES[HALL]
	_let_pass(FRAME_S)
	_assert_echoes_like(HALL)


## No value may jump while something still echoes. The time after which a sound is repeated can
## only jump, so it does that when nothing is repeated.
func test_the_echo_changes_smoothly_from_zone_to_zone() -> void:
	_enter_level()
	_camera.position = PLACES[6]
	_let_pass(FRAME_S)
	for zone: int in [WayBack.NUMBER, 5, 1, 2, 3, 4]:
		_camera.position = PLACES[zone]
		_assert_no_jump(ZoneEcho.CHECK_S + ZoneEcho.CHANGE_S + 0.1)
		_assert_echoes_like(zone)


func test_she_turns_back_in_the_middle_of_the_change() -> void:
	_enter_level()
	_camera.position = PLACES[1]
	_let_pass(FRAME_S)
	for part: float in [0.3, 0.5, 0.8]:
		_camera.position = PLACES[5]
		_assert_no_jump(ZoneEcho.CHECK_S + ZoneEcho.CHANGE_S * part)
		_camera.position = PLACES[1]
		_assert_no_jump(ZoneEcho.CHECK_S + ZoneEcho.CHANGE_S + 0.1)
		_assert_echoes_like(1)


func test_outside_of_all_zones_the_last_echo_stays() -> void:
	_enter_level()
	_camera.position = PLACES[HALL]
	_let_pass(FRAME_S)
	_camera.position = Vector3(500.0, 0.0, 0.0)
	_let_pass(3.0)
	_assert_echoes_like(HALL)
	_camera.free()
	_let_pass(3.0)
	_assert_echoes_like(HALL)


## A change of the echo of the world must not touch the echoes of the voices.
func test_the_echoes_of_the_zones_stay_as_they_are() -> void:
	var before: Array[Array] = []
	for bus: StringName in ZoneEcho.BUSES:
		before.append(_values(ZoneEcho.reverb_of(bus)))
	_enter_level()
	for zone: int in PLACES:
		_camera.position = PLACES[zone]
		_let_pass(1.0)
	for index: int in before.size():
		assert_eq(_values(ZoneEcho.reverb_of(ZoneEcho.BUSES[index])), before[index], ZoneEcho.BUSES[index])


## The level with a camera instead of the player. Its echo moves only when a test lets time pass.
func _enter_level() -> void:
	_level = LEVEL.instantiate()
	add_child(_level)
	_echo = _level.get_node("ZoneEcho")
	_echo.set_process(false)
	_camera = Camera3D.new()
	_level.add_child(_camera)
	_camera.make_current()


func _let_pass(seconds: float) -> void:
	for frame: int in ceili(seconds / FRAME_S):
		_echo._process(FRAME_S)


func _assert_no_jump(seconds: float) -> void:
	var around: AudioEffectReverb = ZoneEcho.reverb_of(ZoneEcho.WORLD_BUS)
	var last: Array[float] = _values(around)
	var most: float = 0.0
	for frame: int in ceili(seconds / FRAME_S):
		_echo._process(FRAME_S)
		var now: Array[float] = _values(around)
		if now[0] != last[0]:
			assert_lt(maxf(last[1], now[1]), 0.01, "nothing is repeated when the time of the repeat changes")
		for index: int in range(1, now.size()):
			most = maxf(most, absf(now[index] - last[index]))
		last = now
	assert_between(most, 0.0001, 0.015, "the largest step of a frame")


func _assert_echoes_like(zone: int) -> void:
	var now: Array[float] = _values(ZoneEcho.reverb_of(ZoneEcho.WORLD_BUS))
	var wanted: Array[float] = _values(ZoneEcho.reverb_of(ZoneEcho.BUSES[zone]))
	for index: int in wanted.size():
		assert_almost_eq(now[index], wanted[index], 0.0001, "value %d in zone %d" % [index, zone])


## The time of the repeat stands first, its strength second.
func _values(reverb: AudioEffectReverb) -> Array[float]:
	return [reverb.predelay_msec, reverb.predelay_feedback, reverb.room_size, reverb.damping, reverb.hipass, reverb.wet, reverb.spread, reverb.dry]
