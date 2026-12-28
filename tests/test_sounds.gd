extends GutTest
## Every sound of the game is there, is clean and has the right level, loops go on without a
## click, and sounds that tell the player something can be told apart. All of it is measured
## in the samples that the engine plays.

const BALANCE: Balance = preload("res://data/balance.tres")
const RATE: int = 44100
const STEPS: Array[StringName] = [&"step_stone", &"step_wood", &"step_metal", &"step_soft", &"step_water"]
const LOOPS: Array[StringName] = [
	&"crank", &"breath_strained", &"feeler_idle", &"stove", &"dam_flood", &"overflow", &"winch", &"ferry_run",
	&"outlet_draw",
	&"swarm", &"feeler_crawl",
]
## The files of the sounds that never stop have a table and tests of their own.
const AMBIENCE: String = "ambience_"
## All names of the plan, with the least number of variants.
const LEAST: Dictionary[StringName, int] = {
	&"step_stone": 4, &"step_wood": 4, &"step_metal": 4, &"step_soft": 4, &"step_water": 4,
	&"swim": 3, &"land": 1, &"lamp_click": 1, &"crank": 1, &"gun_draw": 1, &"gun_holster": 1,
	&"gun_shot": 1, &"gun_reload": 1, &"gun_empty": 1, &"gun_misfire": 1, &"gun_drip": 3, &"gun_dry": 1,
	&"harpoon_wall": 1, &"harpoon_iron": 1, &"harpoon_water": 1, &"harpoon_body": 1, &"harpoon_out": 1, &"wrench_swing": 1, &"wrench_wall": 1,
	&"wrench_body": 1, &"pickup": 1, &"hurt": 1, &"breath_strained": 1, &"breath_gasp": 1,
	&"bell": 1, &"feeler_idle": 1, &"feeler_alert": 1, &"feeler_strike": 1, &"feeler_hurt": 1,
	&"feeler_die": 1, &"guard_alert": 1, &"guard_strike": 1, &"guard_hurt": 1, &"stove": 1,
	&"dam_crack": 1, &"dam_flood": 1, &"gates_jam": 1, &"overflow": 1, &"wheel_rusted": 1, &"wheel_rattle": 1,
	&"sluice_groan": 1, &"sluice_turn": 1, &"gangway_break": 1, &"hut_break": 1, &"walkway_collapse": 1,
	&"tier_break": 1, &"brickwork_break": 3, &"bricks_land": 3, &"bricks_sink": 2,
	&"cable_pull": 1, &"chalk_line": 1, &"menu_move": 1, &"menu_choose": 1,
	&"bars_slide": 1, &"bars_stop": 1, &"door_open": 1,
	&"winch": 1, &"tier_lifts": 1, &"tier_land": 1, &"lid_shut": 2, &"lid_open": 2, &"ferry_start": 1,
	&"ferry_run": 1, &"ferry_land": 1, &"crawl": 2, &"gangway_creak": 3, &"lamp_crackle": 3, &"lamp_out": 2,
	&"lamp_break": 2, &"rope_creak": 2, &"load_falls": 1, &"load_splash": 1,
	&"map_unfold": 1, &"map_fold": 1, &"matches_take": 1, &"matches_pay": 1, &"outlet_draw": 1,
	&"swarm": 1, &"feeler_hiss": 2, &"feeler_burst": 2, &"feeler_crawl": 1,
}
## The least and the greatest length in seconds, for sounds that belong to a movement.
const LENGTHS: Dictionary[StringName, Vector2] = {
	&"dam_crack": Vector2(3.5, 4.5), &"dam_flood": Vector2(5.5, 6.1), &"gates_jam": Vector2(0.8, 1.2),
	&"sluice_turn": Vector2(3.1, 3.8), &"sluice_groan": Vector2(1.8, 2.6), &"wheel_rattle": Vector2(2.0, 2.8),
	&"wheel_rusted": Vector2(0.3, 0.6), &"gangway_break": Vector2(2.5, 3.5), &"hut_break": Vector2(2.7, 3.2), &"tier_break": Vector2(4.5, 5.5),
	&"walkway_collapse": Vector2(2.8, 3.4),
	&"cable_pull": Vector2(0.8, 1.2), &"chalk_line": Vector2(1.8, 2.2), &"menu_move": Vector2(0.05, 0.12),
	&"menu_choose": Vector2(0.05, 0.12), &"door_open": Vector2(1.9, 2.6),
	&"crawl": Vector2(1.2, 1.8), &"lamp_crackle": Vector2(0.15, 0.45), &"map_unfold": Vector2(0.5, 0.9),
	&"map_fold": Vector2(0.5, 0.9), &"matches_pay": Vector2(0.6, 1.0),
}
## What can be heard while somebody speaks, with the least share of the speech that must come
## through, on average and in the worst third of a second.
const UNDER_VOICES: Dictionary[StringName, Vector2] = {
	&"dam_crack": Vector2(0.85, 0.6), &"dam_flood": Vector2(0.85, 0.85), &"gates_jam": Vector2(0.75, 0.6),
	&"overflow": Vector2(0.85, 0.85), &"wheel_rattle": Vector2(0.85, 0.75), &"sluice_groan": Vector2(0.85, 0.75),
	&"sluice_turn": Vector2(0.7, 0.4), &"gangway_break": Vector2(0.7, 0.4), &"hut_break": Vector2(0.7, 0.4), &"tier_break": Vector2(0.8, 0.5),
	&"walkway_collapse": Vector2(0.7, 0.4),
	&"cable_pull": Vector2(0.85, 0.75), &"chalk_line": Vector2(0.75, 0.7),
}
const OSTAP: Array[String] = ["ostap_bell_01", "ostap_bell_02", "ostap_drought_01"]
## How much each octave from 250 Hz to 8 kHz counts for understanding speech (ANSI S3.5).
const SPEECH_OCTAVES: Dictionary[int, float] = {
	250: 0.0617, 500: 0.1671, 1000: 0.2373, 2000: 0.2648, 4000: 0.2142, 8000: 0.0549,
}
const FFT_SIZE: int = 16384

static var _read: Dictionary[AudioStreamWAV, PackedFloat32Array] = {}


func after_all() -> void:
	_read.clear()


func test_every_name_has_its_sounds_and_every_file_a_name() -> void:
	var known: PackedStringArray = PackedStringArray()
	for name: StringName in LEAST:
		assert_not_null(Sounds.of(name), name)
		var files: Array[AudioStreamWAV] = _files(name)
		assert_gte(files.size(), LEAST[name], "variants of %s" % name)
		for file: AudioStreamWAV in files:
			known.append(file.resource_path)
	for file: String in DirAccess.get_files_at(Sounds.FOLDER):
		if file.ends_with(".wav") and not file.begins_with(AMBIENCE):
			assert_has(known, Sounds.FOLDER + file)
	assert_null(Sounds.of(&"no_such_sound"))


func test_variants_do_not_repeat() -> void:
	var steps: AudioStreamRandomizer = Sounds.of(&"step_stone")
	assert_eq(steps.playback_mode, AudioStreamRandomizer.PLAYBACK_RANDOM_NO_REPEATS)
	assert_same(Sounds.of(&"step_stone"), steps, "all players share one, so none repeats another")
	for name: StringName in LEAST:
		var files: Array[AudioStreamWAV] = _files(name)
		for number: int in range(1, files.size()):
			assert_ne(files[number].data, files[number - 1].data, "%s %d" % [name, number + 1])


func test_format_and_length() -> void:
	var bytes: int = 0
	for name: StringName in LEAST:
		for file: AudioStreamWAV in _files(name):
			var length: float = file.get_length()
			bytes += file.data.size()
			assert_eq(file.format, AudioStreamWAV.FORMAT_16_BITS, "%s is not compressed" % name)
			assert_eq(file.mix_rate, RATE, name)
			assert_false(file.stereo, "%s has one channel, so it can come from a place" % name)
			if name in STEPS:
				assert_between(length, 0.15, 0.351, name)
			elif name == &"gun_reload":
				assert_lt(length, BALANCE.harpoon_reload_s, name)
			elif name == &"bell":
				assert_between(length, BALANCE.bell_mask_s + 3.0, 0.5 * BALANCE.bell_interval_s, name)
			elif name == &"bars_slide":
				assert_almost_eq(length, BALANCE.door_open_s, 0.1, "as long as the leaf of bars rolls")
			elif LENGTHS.has(name):
				assert_between(length, LENGTHS[name].x, LENGTHS[name].y, name)
			else:
				assert_between(length, 0.05, 6.1, name)
	assert_lt(bytes / 1048576.0, 15.9, "megabytes of all sounds")


func test_levels() -> void:
	var loudest: Dictionary[StringName, float] = {}
	for name: StringName in LEAST:
		var levels: Array[float] = []
		for file: AudioStreamWAV in _files(name):
			var sound: PackedFloat32Array = _samples(file)
			var peak: float = 0.0
			var sum: float = 0.0
			for value: float in sound:
				peak = maxf(peak, absf(value))
				sum += value
			assert_between(linear_to_db(peak), -24.0, -2.99, "peak of %s" % file.resource_path)
			assert_lt(absf(sum / sound.size()), 0.0005, "offset of %s" % file.resource_path)
			levels.append(_loudest_moment(sound))
		loudest[name] = levels.max()
		assert_lt(levels.max() - levels.min(), 6.0, "all variants of %s are about as loud" % name)
	for name: StringName in STEPS:
		assert_gt(loudest[&"gun_shot"] - loudest[name], 10.0, "a shot is much louder than %s" % name)
		assert_gt(loudest[name], loudest[&"feeler_idle"] - 12.0, name)


func test_sounds_begin_and_end_in_silence() -> void:
	for name: StringName in LEAST:
		if name in LOOPS:
			continue
		for file: AudioStreamWAV in _files(name):
			var sound: PackedFloat32Array = _samples(file)
			var peak: float = _peak(sound, 0, sound.size())
			assert_eq(sound[0], 0.0, "first sample of %s" % file.resource_path)
			assert_lt(absf(sound[-1]), 0.0005, "last sample of %s" % file.resource_path)
			assert_lt(_peak(sound, sound.size() - 220, sound.size()), 0.03 * peak, "last 5 ms of %s" % file.resource_path)
			assert_eq(file.loop_mode, AudioStreamWAV.LOOP_DISABLED, name)


## Played by the engine itself for longer than one round.
func test_loops_go_on_without_a_click() -> void:
	for name: StringName in LOOPS:
		var file: AudioStreamWAV = Sounds.of(name)
		assert_eq(file.loop_mode, AudioStreamWAV.LOOP_FORWARD, name)
		var turn: int = file.loop_end - file.loop_begin
		var playback: AudioStreamPlayback = file.instantiate_playback()
		playback.start()
		var heard: PackedVector2Array = playback.mix_audio(RATE / AudioServer.get_mix_rate(), turn + 4000)
		assert_eq(heard.size(), turn + 4000, name)
		var unlike: float = 0.0
		for at: int in range(100, 3900):
			unlike = maxf(unlike, absf(heard[at].x - heard[at + turn].x))
		assert_lt(unlike, 0.0002, "%s: the second round is like the first" % name)
		# At a click the curve bends more sharply than anywhere in the 10 ms around it.
		var around: float = 0.0
		var at_seam: float = 0.0
		for at: int in range(turn - 220, turn + 220):
			if absi(at - turn - 1) <= 5:
				at_seam = maxf(at_seam, _bend(heard, at))
			else:
				around = maxf(around, _bend(heard, at))
		assert_lte(at_seam, 1.2 * around, "%s: where the end meets the start" % name)


## The same water is heard for minutes: nothing in six seconds may stand out, and where the end
## meets the start the sound changes no more than elsewhere.
func test_the_flood_is_even() -> void:
	var flood: PackedFloat32Array = _samples(_files(&"dam_flood")[0])
	var size: int = flood.size() - 1
	var twice: PackedFloat32Array = flood.slice(0, size)
	twice.append_array(flood.slice(0, size))
	var mean: float = _level(flood, 0, size)
	for from: int in range(0, size, RATE / 20):
		assert_almost_eq(_level(twice, from, from + RATE / 10), mean, 4.0, "at %.2f s" % (from / float(RATE)))
	var most: float = 0.0
	for from: int in range(0, size - 2 * FFT_SIZE, FFT_SIZE):
		most = maxf(most, _change(twice, from + FFT_SIZE))
	assert_lt(_change(twice, size), 1.2 * most, "the spectrum before and after the joint")


## The movements in the level are timed to these moments, tools/sounds/README.md names them.
func test_the_moments_inside_the_sounds() -> void:
	var turning: PackedFloat32Array = _samples(_files(&"sluice_turn")[0])
	var jerk_s: float = OldSluice.SOUND_TURNS_S / OldSluice.JERKS
	for jerk: int in OldSluice.JERKS:
		var one: PackedFloat32Array = turning.slice(int(jerk * jerk_s * RATE), int((jerk + 1) * jerk_s * RATE))
		assert_almost_eq(_loudest_at(one), OldSluice.STUCK_SHARE * jerk_s, 0.06, "in jerk %d the leaf gives way" % (jerk + 1))
	assert_almost_eq(_loudest_at(_samples(_files(&"dam_crack")[0])), 0.0, 0.06, "the crack comes first")
	assert_almost_eq(_loudest_at(_samples(_files(&"tier_break")[0])), 2.05, 0.08, "the floor hits the water")
	var wheel: PackedFloat32Array = _samples(_files(&"gates_jam")[0])
	assert_almost_eq(_loudest_at(wheel), 0.49, 0.06, "the wheel stops")
	var stop: int = int(0.49 * RATE)
	assert_lt(_level(wheel, stop + RATE / 5, stop + 3 * RATE / 10),
			_level(wheel, stop, stop + RATE / 10) - 12.0, "a hard stop")
	assert_almost_eq(_loudest_at(_samples(_files(&"door_open")[0])), BALANCE.door_open_s, 0.06, "the door meets its post")
	for file: AudioStreamWAV in _files(&"lid_open"):
		assert_almost_eq(_loudest_at(_samples(file)), 0.80, 0.06, "the lid meets the rail")
	for name: StringName in [&"bars_stop", &"tier_land", &"lid_shut", &"ferry_land"]:
		for file: AudioStreamWAV in _files(name):
			assert_almost_eq(_loudest_at(_samples(file)), 0.0, 0.06, "%s begins with its blow" % name)


## Ostap speaks while the dam breaks, the water runs and the old sluice opens.
func test_voices_can_be_understood_over_the_story() -> void:
	var voice: PackedFloat32Array = PackedFloat32Array()
	for octave: int in SPEECH_OCTAVES:
		voice.append(0.0)
	var pieces: int = 0
	for line: String in OSTAP:
		var spoken: PackedFloat32Array = _spoken("res://audio/voice/%s.ogg" % line)
		assert_gt(spoken.size(), RATE, line)
		for from: int in range(0, spoken.size() - FFT_SIZE, FFT_SIZE):
			pieces += 1
			var octaves: PackedFloat32Array = _speech_octaves(spoken, from)
			for at: int in voice.size():
				voice[at] += octaves[at]
	for at: int in voice.size():
		voice[at] /= pieces
	var bell: PackedFloat32Array = _speech_octaves(_samples(_files(&"bell")[0]), 0)
	var least: float = 1.0
	for limits: Vector2 in UNDER_VOICES.values():
		least = minf(least, limits.x)
	assert_lt(_understood(voice, bell), least - 0.1, "for comparison: the bell drowns out more than any of them may")
	for name: StringName in UNDER_VOICES:
		var sound: PackedFloat32Array = _samples(_files(name)[0])
		var worst: float = 1.0
		var sum: float = 0.0
		var count: int = 0
		for from: int in range(0, sound.size() - FFT_SIZE / 2, FFT_SIZE):
			var share: float = _understood(voice, _speech_octaves(sound, from))
			worst = minf(worst, share)
			sum += share
			count += 1
		assert_gt(sum / count, UNDER_VOICES[name].x, "%s, on average" % name)
		assert_gt(worst, UNDER_VOICES[name].y, "%s, at its loudest" % name)


func test_nothing_in_the_story_is_louder_than_the_bell() -> void:
	var bell: float = _loudest_moment(_samples(_files(&"bell")[0]))
	for name: StringName in UNDER_VOICES:
		assert_lt(_loudest_moment(_samples(_files(name)[0])), bell + 0.5, name)


func test_the_menu_is_quiet_and_choosing_is_deeper() -> void:
	var move: PackedFloat32Array = _samples(_files(&"menu_move")[0])
	var choose: PackedFloat32Array = _samples(_files(&"menu_choose")[0])
	assert_lt(_centre(choose), 0.75 * _centre(move))
	var step: float = _loudest_moment(_samples(_files(&"step_stone")[0]))
	assert_lt(_loudest_moment(move), step)
	assert_lt(_loudest_moment(choose), step + 1.0)


## The bell covers all other sounds for as long as no noise reaches the feelers, then it fades.
func test_the_bell_stays_loud_and_then_fades() -> void:
	var bell: PackedFloat32Array = _samples(_files(&"bell")[0])
	var wading: float = -100.0
	for file: AudioStreamWAV in _files(&"step_water"):
		wading = maxf(wading, _loudest_moment(_samples(file)))
	var half: int = RATE / 2
	var quietest: float = 0.0
	for start: int in range(0, int(BALANCE.bell_mask_s * RATE), half):
		quietest = minf(quietest, _level(bell, start, start + half))
	assert_gt(quietest, wading, "the quietest half second of the mask is above the loudest step in water")
	assert_lt(_level(bell, bell.size() - half, bell.size()), quietest - 25.0, "the end")
	var last: float = _level(bell, int(BALANCE.bell_mask_s * RATE), int(BALANCE.bell_mask_s * RATE) + half)
	for start: int in range(int(BALANCE.bell_mask_s * RATE) + half, bell.size() - half, half):
		var level: float = _level(bell, start, start + half)
		assert_lt(level, last + 1.0, "fades at %.1f s" % (start / float(RATE)))
		last = level


## Hum, prime, minor third, fifth and nominal of a church bell, not the overtones of a string.
func test_the_bell_has_the_partials_of_a_church_bell() -> void:
	var bell: PackedFloat32Array = _samples(_files(&"bell")[0])
	var power: PackedFloat32Array = _spectrum(bell, 5 * RATE)
	var width: float = RATE / float(FFT_SIZE)
	var found: Array[float] = []
	for at: int in range(int(100.0 / width), int(640.0 / width)):
		var around: float = 0.0
		for other: int in range(at - 8, at + 9):
			around = maxf(around, power[other])
		if power[at] == around and power[at] > 1e-4 * _highest(power):
			found.append(at * width)
	assert_eq(found.size(), 5, str(found))
	if found.size() == 5:
		assert_between(found[1] / found[0], 1.8, 2.05, "prime to hum")
		assert_between(found[2] / found[1], 1.17, 1.26, "a minor third above the prime")
		assert_between(found[3] / found[1], 1.45, 1.58, "a fifth above the prime")
		assert_between(found[4] / found[1], 1.95, 2.12, "nominal to prime")


## The two halves of each partial of a cracked bell are far apart, so what remains after the last
## blow swells again and again. The ringing of a whole bell would only fade.
func test_the_bell_is_cracked() -> void:
	var bell: PackedFloat32Array = _samples(_files(&"bell")[0])
	var nominal: float = 590.0
	var wide: int = RATE / 10
	var swells: int = 0
	var lowest: float = INF
	var is_rising: bool = false
	for from: int in range(5 * RATE, 9 * RATE, wide):
		var level: float = _tone(bell, from, wide, nominal)
		if not is_rising and level > lowest + 2.0:
			swells += 1
			is_rising = true
			lowest = level
		elif is_rising:
			is_rising = level >= lowest
			lowest = level
		else:
			lowest = minf(lowest, level)
	assert_gte(swells, 3, "swells of the nominal within four seconds")


## The step that sounds most like a given one is always a step on the same ground.
func test_grounds_can_be_told_apart() -> void:
	var profiles: Array[PackedFloat32Array] = []
	var grounds: Array[StringName] = []
	for name: StringName in STEPS:
		for file: AudioStreamWAV in _files(name):
			profiles.append(_profile(_samples(file)))
			grounds.append(name)
	for one: int in profiles.size():
		var nearest: int = -1
		var least: float = INF
		for other: int in profiles.size():
			var far: float = _distance(profiles[one], profiles[other])
			if other != one and far < least:
				least = far
				nearest = other
		assert_eq(grounds[nearest], grounds[one], "nearest to %s, file %d" % [grounds[one], one % 5 + 1])


func test_a_misfire_is_no_empty_gun() -> void:
	var dry: float = INF
	var wet: float = 0.0
	for file: AudioStreamWAV in _files(&"gun_empty"):
		dry = minf(dry, _centre(_samples(file)))
		assert_lt(file.get_length(), 0.15, "a short dry click")
	for file: AudioStreamWAV in _files(&"gun_misfire"):
		wet = maxf(wet, _centre(_samples(file)))
		assert_gt(file.get_length(), 0.3, "a click and then water")
	assert_gt(dry, wet * 1.7, "the dry click is much brighter: %.0f and %.0f Hz" % [dry, wet])


func test_the_buses() -> void:
	var ears: int = AudioServer.get_bus_index(&"Ears")
	var world: int = AudioServer.get_bus_index(&"World")
	var own: int = AudioServer.get_bus_index(&"Own")
	assert_gt(world, 0)
	assert_gt(own, 0)
	assert_eq(AudioServer.get_bus_send(world), &"Ears")
	assert_eq(AudioServer.get_bus_send(ears), &"Master")
	assert_eq(AudioServer.get_bus_send(own), &"Master")
	assert_true(AudioServer.get_bus_effect(ears, 0) is AudioEffectLowPassFilter)
	assert_false(AudioServer.is_bus_effect_enabled(ears, 0), "off above the water")
	assert_eq(AudioServer.get_bus_effect_count(own), 0, "her own breath is never muffled")
	assert_true(AudioServer.get_bus_effect(0, 0) is AudioEffectHardLimiter)
	assert_true(AudioServer.is_bus_effect_enabled(0, 0), "a shot under the bell does not crackle")


func _files(name: StringName) -> Array[AudioStreamWAV]:
	var found: Array[AudioStreamWAV] = []
	var stream: AudioStream = Sounds.of(name)
	if stream is AudioStreamWAV:
		found.append(stream)
	elif stream is AudioStreamRandomizer:
		for number: int in (stream as AudioStreamRandomizer).streams_count:
			found.append((stream as AudioStreamRandomizer).get_stream(number))
	return found


func _samples(file: AudioStreamWAV) -> PackedFloat32Array:
	if not _read.has(file):
		var sound: PackedFloat32Array = PackedFloat32Array()
		var data: PackedByteArray = file.data
		sound.resize(data.size() / 2)
		for at: int in sound.size():
			sound[at] = data.decode_s16(at * 2) / 32768.0
		_read[file] = sound
	return _read[file]


func _peak(sound: PackedFloat32Array, from: int, to: int) -> float:
	var peak: float = 0.0
	for at: int in range(from, to):
		peak = maxf(peak, absf(sound[at]))
	return peak


func _highest(values: PackedFloat32Array) -> float:
	var highest: float = 0.0
	for value: float in values:
		highest = maxf(highest, value)
	return highest


## The mean loudness of a part, in decibels. Taking the difference of neighbours first leaves
## out the deep bass, which hardly anybody hears.
func _level(sound: PackedFloat32Array, from: int, to: int) -> float:
	var sum: float = 0.0
	var held: float = 0.0
	for at: int in range(maxi(from, 1), to):
		held = 0.97 * (held + sound[at] - sound[at - 1])
		sum += held * held
	return linear_to_db(sqrt(sum / (to - from)) + 1e-6)


## The loudest tenth of a second.
func _loudest_moment(sound: PackedFloat32Array) -> float:
	var wide: int = mini(RATE / 10, sound.size())
	var loudest: float = -100.0
	for from: int in range(0, sound.size() - wide + 1, wide / 4):
		loudest = maxf(loudest, _level(sound, from, from + wide))
	return loudest


## When the loudest tenth of a second begins, in seconds.
func _loudest_at(sound: PackedFloat32Array) -> float:
	var wide: int = RATE / 10
	var loudest: float = -100.0
	var found: int = 0
	for from: int in range(0, sound.size() - wide + 1, RATE / 50):
		var level: float = _level(sound, from, from + wide)
		if level > loudest:
			loudest = level
			found = from
	return found / float(RATE)


## The moments, in seconds, at which the sound becomes this much louder at once.
func _hits(sound: PackedFloat32Array, louder_db: float) -> Array[float]:
	var hits: Array[float] = []
	var wide: int = RATE / 25
	var step: int = RATE / 100
	var most: float = louder_db
	var quietest: float = _loudest_moment(sound) - 30.0
	for at: int in range(wide, sound.size() - wide, step):
		var before: float = maxf(_level(sound, at - wide, at), quietest)
		var rise: float = _level(sound, at, at + wide) - before
		if rise < louder_db:
			most = louder_db
		elif most == louder_db:
			hits.append(at / float(RATE))
			most = rise
		elif rise > most:
			hits[-1] = at / float(RATE)
			most = rise
	return hits


## The samples of a recording without its pauses, as the engine plays it.
func _spoken(path: String) -> PackedFloat32Array:
	var recording: AudioStream = load(path)
	var playback: AudioStreamPlayback = recording.instantiate_playback()
	playback.start()
	var heard: PackedVector2Array = playback.mix_audio(
			RATE / AudioServer.get_mix_rate(), int(recording.get_length() * RATE))
	var sound: PackedFloat32Array = PackedFloat32Array()
	sound.resize(heard.size())
	for at: int in heard.size():
		sound[at] = heard[at].x
	var wide: int = RATE / 50
	var loudest: float = _loudest_moment(sound)
	var spoken: PackedFloat32Array = PackedFloat32Array()
	for from: int in range(0, sound.size() - wide, wide):
		if _level(sound, from, from + wide) > loudest - 25.0:
			spoken.append_array(sound.slice(from, from + wide))
	return spoken


## The power in each octave of SPEECH_OCTAVES.
func _speech_octaves(sound: PackedFloat32Array, from: int) -> PackedFloat32Array:
	var power: PackedFloat32Array = _spectrum(sound, from)
	var octaves: PackedFloat32Array = PackedFloat32Array()
	for middle: int in SPEECH_OCTAVES:
		var sum: float = 0.0
		for at: int in range(int(middle / sqrt(2.0) * FFT_SIZE / RATE), int(middle * sqrt(2.0) * FFT_SIZE / RATE)):
			sum += power[at]
		octaves.append(sum)
	return octaves


## The share of the speech that comes through a noise, from 0 to 1: an octave counts in full
## where the voice is 15 dB louder than the noise and not at all where it is 15 dB quieter.
func _understood(voice: PackedFloat32Array, noise: PackedFloat32Array) -> float:
	var share: float = 0.0
	var at: int = 0
	for octave: int in SPEECH_OCTAVES:
		var louder: float = 10.0 * log((voice[at] + 1e-9) / (noise[at] + 1e-9)) / log(10.0)
		share += SPEECH_OCTAVES[octave] * clampf((louder + 15.0) / 30.0, 0.0, 1.0)
		at += 1
	return share


## How much the spectrum changes at this place, in decibels an octave.
func _change(sound: PackedFloat32Array, at: int) -> float:
	var before: PackedFloat32Array = _speech_octaves(sound, at - FFT_SIZE)
	var after: PackedFloat32Array = _speech_octaves(sound, at)
	var sum: float = 0.0
	for octave: int in before.size():
		sum += absf(10.0 * log(after[octave] / before[octave]) / log(10.0))
	return sum / before.size()


## How strong one frequency is in a part, in decibels.
func _tone(sound: PackedFloat32Array, from: int, wide: int, hertz: float) -> float:
	var real: float = 0.0
	var imaginary: float = 0.0
	for at: int in wide:
		var weight: float = sound[from + at] * (0.5 - 0.5 * cos(TAU * at / wide))
		real += weight * cos(TAU * hertz * at / RATE)
		imaginary += weight * sin(TAU * hertz * at / RATE)
	return linear_to_db(sqrt(real * real + imaginary * imaginary) / wide + 1e-9)


func _bend(heard: PackedVector2Array, at: int) -> float:
	return absf(heard[at + 1].x - 2.0 * heard[at].x + heard[at - 1].x)


## Power by frequency; a value stands for RATE / FFT_SIZE hertz.
func _spectrum(sound: PackedFloat32Array, from: int = 0) -> PackedFloat32Array:
	var real: PackedFloat32Array = PackedFloat32Array()
	var imaginary: PackedFloat32Array = PackedFloat32Array()
	real.resize(FFT_SIZE)
	imaginary.resize(FFT_SIZE)
	var cut: bool = sound.size() - from > FFT_SIZE
	var bits: int = 14
	for at: int in FFT_SIZE:
		var value: float = sound[from + at] if from + at < sound.size() else 0.0
		if cut:
			value *= 0.5 - 0.5 * cos(TAU * at / FFT_SIZE)
		var turned: int = 0
		for bit: int in bits:
			turned = (turned << 1) | ((at >> bit) & 1)
		real[turned] = value
	var size: int = 2
	while size <= FFT_SIZE:
		var half: int = size / 2
		for k: int in half:
			var c: float = cos(TAU * k / size)
			var s: float = -sin(TAU * k / size)
			for a: int in range(k, FFT_SIZE, size):
				var b: int = a + half
				var x: float = real[b] * c - imaginary[b] * s
				var y: float = real[b] * s + imaginary[b] * c
				real[b] = real[a] - x
				imaginary[b] = imaginary[a] - y
				real[a] += x
				imaginary[a] += y
		size *= 2
	var power: PackedFloat32Array = PackedFloat32Array()
	power.resize(FFT_SIZE / 2)
	for at: int in power.size():
		power[at] = real[at] * real[at] + imaginary[at] * imaginary[at]
	return power


## The middle of the spectrum in hertz: how bright a sound is.
func _centre(sound: PackedFloat32Array) -> float:
	var power: PackedFloat32Array = _spectrum(sound)
	var sum: float = 0.0
	var weighted: float = 0.0
	for at: int in power.size():
		sum += power[at]
		weighted += power[at] * at * RATE / FFT_SIZE
	return weighted / sum


## The share of each octave from 60 Hz to 15 kHz in decibels, and how fast the sound dies away.
func _profile(sound: PackedFloat32Array) -> PackedFloat32Array:
	var power: PackedFloat32Array = _spectrum(sound)
	var whole: float = 0.0
	for value: float in power:
		whole += value
	var profile: PackedFloat32Array = PackedFloat32Array()
	var low: float = 60.0
	while low < 15000.0:
		var part: float = 0.0
		for at: int in range(int(low * FFT_SIZE / RATE), int(2.0 * low * FFT_SIZE / RATE)):
			part += power[at]
		profile.append(maxf(10.0 * log(part / whole + 1e-9) / log(10.0), -40.0))
		low *= 2.0
	var third: int = sound.size() / 3
	var begin: float = _level(sound, 0, third)
	profile.append(_level(sound, third, 2 * third) - begin)
	profile.append(_level(sound, 2 * third, sound.size()) - begin)
	return profile


func _distance(one: PackedFloat32Array, other: PackedFloat32Array) -> float:
	var sum: float = 0.0
	for at: int in one.size():
		sum += (one[at] - other[at]) ** 2
	return sqrt(sum / one.size())
