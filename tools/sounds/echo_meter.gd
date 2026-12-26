class_name EchoMeter
extends Node
## Plays a sound through buses of the game and measures the echo of each. Works without a window
## and without a sound card: the engine then mixes for nobody, at the normal pace. All buses are
## measured at the same time.


## What a click leaves behind. The times and ratios are means of octaves, as rooms are measured:
## the time of those around 500 and 1000 Hz, the ratios also of that around 2000 Hz.
class Echo:
	## How long the echo alone needs to fall by 60 dB, taken from its fall from -5 to -35 dB.
	var seconds: float
	## By how much the sound itself is stronger than its echo.
	var direct_db: float
	## By how much the first 50 ms are stronger than all that follows. Speech stays clear above 0,
	## and good above 3.
	var clarity_db: float
	## The fall of the echo in the octave around 1000 Hz, in dB, one value for each STEP_S. Each is
	## the energy still to come, 0 at the first one.
	var decay_db: PackedFloat32Array


const STEP_S: float = 0.001
## The echoes of the engine begin 25 ms after the sound, so what comes earlier is the sound itself.
const DIRECT_S: float = 0.02
const EARLY_S: float = 0.05
const TIME_OCTAVES_HZ: PackedFloat32Array = [500.0, 1000.0]
const OCTAVES_HZ: PackedFloat32Array = [500.0, 1000.0, 2000.0]
const CURVE_OCTAVE_HZ: float = 1000.0
## A biquad of this width, two of them one after the other, lets about one octave through.
const OCTAVE_Q: float = 1.41
const FIT_FROM_DB: float = -5.0
const FIT_TO_DB: float = -35.0
const SILENCE: float = 0.0001
const SPARE_S: float = 0.5


## A single sample, in which all frequencies are equally strong.
static func click() -> AudioStreamWAV:
	var sound: AudioStreamWAV = _silence(DIRECT_S)
	var bytes: PackedByteArray = sound.data
	bytes.encode_s16(0, 0x7000)
	sound.data = bytes
	return sound


## What comes out of each of these buses in the time after the sound has begun, before the
## volumes of the buses. The buses are left as they were.
func record(buses: Array[StringName], sound: AudioStream, seconds: float) -> Dictionary[StringName, PackedVector2Array]:
	var captures: Dictionary[StringName, AudioEffectCapture] = {}
	var players: Array[AudioStreamPlayer] = []
	var wanted: int = ceili(seconds * AudioServer.get_mix_rate())
	for bus: StringName in buses:
		var capture: AudioEffectCapture = AudioEffectCapture.new()
		capture.buffer_length = seconds + 2.0 * SPARE_S
		captures[bus] = capture
		AudioServer.add_bus_effect(AudioServer.get_bus_index(bus), capture)
		# The engine stops mixing a bus that has been silent for a while. The silence that plays
		# along keeps it awake.
		for stream: AudioStream in [_silence(capture.buffer_length), sound]:
			var player: AudioStreamPlayer = AudioStreamPlayer.new()
			player.stream = stream
			player.bus = bus
			add_child(player)
			players.append(player)
	for bus: StringName in buses:
		captures[bus].clear_buffer()
	for player: AudioStreamPlayer in players:
		player.play()
	var result: Dictionary[StringName, PackedVector2Array] = {}
	for bus: StringName in buses:
		# The sound begins a little later than the recording.
		while captures[bus].get_frames_available() < wanted + SPARE_S * AudioServer.get_mix_rate():
			await get_tree().process_frame
		var frames: PackedVector2Array = captures[bus].get_buffer(captures[bus].get_frames_available())
		result[bus] = _from_first_sound(frames, wanted)
	for player: AudioStreamPlayer in players:
		player.queue_free()
	for bus: StringName in buses:
		var index: int = AudioServer.get_bus_index(bus)
		for effect: int in range(AudioServer.get_bus_effect_count(index) - 1, -1, -1):
			if AudioServer.get_bus_effect(index, effect) == captures[bus]:
				AudioServer.remove_bus_effect(index, effect)
	return result


## Measures what a click has left behind.
static func measure(click_heard: PackedVector2Array) -> Echo:
	var echo: Echo = Echo.new()
	for octave_hz: float in OCTAVES_HZ:
		var energy: PackedFloat64Array = _energy_of(click_heard, octave_hz)
		var from: int = roundi(DIRECT_S / STEP_S)
		var early: int = roundi(EARLY_S / STEP_S)
		var after: PackedFloat64Array = _still_to_come(energy)
		echo.direct_db += _db((after[0] - after[from]) / after[from]) / OCTAVES_HZ.size()
		echo.clarity_db += _db((after[0] - after[early]) / after[early]) / OCTAVES_HZ.size()
		var decay_db: PackedFloat32Array = []
		for step: int in range(from, after.size()):
			decay_db.append(_db(after[step] / after[from]))
		if octave_hz in TIME_OCTAVES_HZ:
			echo.seconds += _time_of(decay_db) / TIME_OCTAVES_HZ.size()
		if octave_hz == CURVE_OCTAVE_HZ:
			echo.decay_db = decay_db
	return echo


static func _silence(seconds: float) -> AudioStreamWAV:
	var sound: AudioStreamWAV = AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = roundi(AudioServer.get_mix_rate())
	var bytes: PackedByteArray = []
	bytes.resize(2 * roundi(seconds * sound.mix_rate))
	sound.data = bytes
	return sound


static func _from_first_sound(frames: PackedVector2Array, wanted: int) -> PackedVector2Array:
	var first: int = 0
	while first < frames.size() and maxf(absf(frames[first].x), absf(frames[first].y)) < SILENCE:
		first += 1
	var result: PackedVector2Array = frames.slice(first, first + wanted)
	result.resize(wanted)
	return result


## The energy in one octave, for each STEP_S.
static func _energy_of(frames: PackedVector2Array, octave_hz: float) -> PackedFloat64Array:
	var rate: float = AudioServer.get_mix_rate()
	var turn: float = TAU * octave_hz / rate
	var alpha: float = sin(turn) / (2.0 * OCTAVE_Q)
	var gain: float = alpha / (1.0 + alpha)
	var back_1: float = -2.0 * cos(turn) / (1.0 + alpha)
	var back_2: float = (1.0 - alpha) / (1.0 + alpha)
	var energy: PackedFloat64Array = []
	energy.resize(ceili(frames.size() / rate / STEP_S) + 1)
	var in_1: Vector2 = Vector2.ZERO
	var in_2: Vector2 = Vector2.ZERO
	var mid_1: Vector2 = Vector2.ZERO
	var mid_2: Vector2 = Vector2.ZERO
	var out_1: Vector2 = Vector2.ZERO
	var out_2: Vector2 = Vector2.ZERO
	for index: int in frames.size():
		var now: Vector2 = frames[index]
		var mid: Vector2 = (now - in_2) * gain - mid_1 * back_1 - mid_2 * back_2
		var out: Vector2 = (mid - mid_2) * gain - out_1 * back_1 - out_2 * back_2
		in_2 = in_1
		in_1 = now
		mid_2 = mid_1
		mid_1 = mid
		out_2 = out_1
		out_1 = out
		energy[int(index / rate / STEP_S)] += out.length_squared()
	return energy


static func _still_to_come(energy: PackedFloat64Array) -> PackedFloat64Array:
	var result: PackedFloat64Array = energy.duplicate()
	for step: int in range(energy.size() - 2, -1, -1):
		result[step] += result[step + 1]
	return result


## The time for 60 dB from the straight line that lies closest to the fall.
static func _time_of(decay_db: PackedFloat32Array) -> float:
	var count: float = 0.0
	var mean: Vector2 = Vector2.ZERO
	var points: PackedVector2Array = []
	for step: int in decay_db.size():
		if decay_db[step] <= FIT_FROM_DB and decay_db[step] >= FIT_TO_DB:
			points.append(Vector2(step * STEP_S, decay_db[step]))
			mean += points[-1]
			count += 1.0
	if count < 2.0:
		return 0.0
	mean /= count
	var along: float = 0.0
	var across: float = 0.0
	for point: Vector2 in points:
		along += (point.x - mean.x) * (point.x - mean.x)
		across += (point.x - mean.x) * (point.y - mean.y)
	return -60.0 * along / across


static func _db(ratio: float) -> float:
	return 10.0 * log(maxf(ratio, 1e-12)) / log(10.0)
