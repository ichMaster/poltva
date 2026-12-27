extends Node
## Measures the echo of each zone and compares it with that of a real room of its size and
## material. tools/measure_echo.sh starts it:
##   -- [--folder=<absolute path>]
## With a folder it writes decay.csv, how the echo of each zone falls, and a recorded line with
## the echo of each zone, to listen to.
##
## The time of the real room is that of Eyring: 0.161 * volume / (-surface * ln(1 - a)), where a is
## the mean absorption. The zones 6 and 7 are kept shorter than that. In the bare sluice hall words
## would run into each other, and the walkway would echo as long as the main hall. The way back, which
## stands here as number 8, echoes longer: the formula knows nothing of a narrow tunnel that leads the
## sound along for sixty metres.

## The share of the sound around 500 to 1000 Hz that a surface swallows, as textbooks of acoustics
## give it. Old brickwork has deep open joints; smooth brick would have half of that. Boards
## include the timber of decks and ladders, cloth the curtains, coats, paper and people. Through an
## opening into another zone or shaft everything is lost.
const ABSORPTION: Dictionary[StringName, float] = {
	&"brick": 0.08, &"stone": 0.03, &"water": 0.01, &"boards": 0.12, &"cloth": 0.5, &"open": 1.0,
}
## Volume in cubic metres and surfaces in square metres, rounded, at the working level of the
## water; in zone 5 in the drought, when the player walks there.
const ROOMS: Array[Dictionary] = [
	{&"volume": 720, &"brick": 600, &"stone": 240, &"open": 12},
	{&"volume": 240, &"brick": 170, &"water": 36, &"boards": 48, &"open": 15},
	{&"volume": 9100, &"brick": 2300, &"stone": 550, &"water": 260, &"boards": 1400, &"cloth": 330, &"open": 30},
	{&"volume": 144, &"brick": 96, &"stone": 36, &"boards": 90, &"cloth": 12, &"open": 2},
	{&"volume": 450, &"brick": 450, &"stone": 150, &"open": 18},
	{&"volume": 3500, &"brick": 1130, &"stone": 420, &"water": 120, &"boards": 40, &"open": 20},
	{&"volume": 1300, &"brick": 840, &"stone": 280, &"water": 132, &"open": 6},
	{&"volume": 360, &"brick": 430, &"stone": 170, &"open": 10},
]
const LINE: StringName = &"guard_mark_01"
const CLICK_S: float = 4.0
## The echo after the end of the line.
const LINE_ENDS_S: float = 3.0
const CURVE_STEP_S: float = 0.02


func _ready() -> void:
	var folder: String = ""
	for argument: String in OS.get_cmdline_user_args():
		if not argument.begins_with("--folder="):
			printerr("measure_echo: unknown argument %s" % argument)
			get_tree().quit(1)
			return
		folder = argument.trim_prefix("--folder=")
	var meter: EchoMeter = EchoMeter.new()
	add_child(meter)
	var buses: Array[StringName] = ZoneEcho.BUSES.slice(1)
	var clicks: Dictionary[StringName, PackedVector2Array] = await meter.record(buses, EchoMeter.click(), CLICK_S)
	var echoes: Array[EchoMeter.Echo] = []
	print("[echo] zone  bus           room, s  echo, s  sound over echo, dB  first 50 ms over the rest, dB")
	for index: int in buses.size():
		var echo: EchoMeter.Echo = EchoMeter.measure(clicks[buses[index]])
		echoes.append(echo)
		print("[echo] %4d  %-12s  %7.2f  %7.2f  %19.1f  %28.1f" % [
				index + 1, buses[index], _time_of_room(ROOMS[index]), echo.seconds, echo.direct_db, echo.clarity_db])
	var ok: bool = true
	if not folder.is_empty():
		ok = _write_curves(folder.path_join("decay.csv"), echoes)
		var line: AudioStream = load(Lines.find(LINE).audio) as AudioStream
		var spoken: Dictionary[StringName, PackedVector2Array] = await meter.record(buses, line, line.get_length() + LINE_ENDS_S)
		for index: int in buses.size():
			ok = _write_sound(folder.path_join("zone_%d_%s.wav" % [index + 1, buses[index]]), spoken[buses[index]]) and ok
	get_tree().quit(0 if ok else 1)


func _time_of_room(room: Dictionary) -> float:
	var surface: float = 0.0
	var swallowed: float = 0.0
	for material: StringName in ABSORPTION:
		surface += room.get(material, 0)
		swallowed += room.get(material, 0) * ABSORPTION[material]
	return 0.161 * room[&"volume"] / (-surface * log(1.0 - swallowed / surface))


## A row for each moment, a column for each zone, in dB.
func _write_curves(path: String, echoes: Array[EchoMeter.Echo]) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		printerr("measure_echo: %s cannot be written: %s" % [path, error_string(FileAccess.get_open_error())])
		return false
	file.store_line("seconds,zone_1,zone_2,zone_3,zone_4,zone_5,zone_6,zone_7,way_back")
	for step: int in range(0, echoes[0].decay_db.size(), roundi(CURVE_STEP_S / EchoMeter.STEP_S)):
		var row: PackedStringArray = ["%.2f" % (step * EchoMeter.STEP_S)]
		for echo: EchoMeter.Echo in echoes:
			row.append("%.1f" % echo.decay_db[step])
		file.store_line(",".join(row))
	return true


func _write_sound(path: String, frames: PackedVector2Array) -> bool:
	var bytes: PackedByteArray = []
	bytes.resize(frames.size() * 4)
	for index: int in frames.size():
		bytes.encode_s16(index * 4, roundi(clampf(frames[index].x, -1.0, 1.0) * 0x7fff))
		bytes.encode_s16(index * 4 + 2, roundi(clampf(frames[index].y, -1.0, 1.0) * 0x7fff))
	var sound: AudioStreamWAV = AudioStreamWAV.new()
	sound.format = AudioStreamWAV.FORMAT_16_BITS
	sound.mix_rate = roundi(AudioServer.get_mix_rate())
	sound.stereo = true
	sound.data = bytes
	var error: Error = sound.save_to_wav(path)
	if error != OK:
		printerr("measure_echo: %s cannot be written: %s" % [path, error_string(error)])
	return error == OK
