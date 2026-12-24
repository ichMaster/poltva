class_name FrameShown
extends RefCounted
## How long the pictures of a run stayed on the screen, from the times that frame_gpu_hook.m
## writes. A frame can be drawn and never appear: macOS shows only a part of the frames of an
## app that draws faster than the screen, and none while the screen is locked or a screen
## saver runs. The times of such a run say nothing about what a player sees.

## A picture that stays longer missed the pace of 60 per second (criterion 0.2). The third of a
## millisecond above 1/60 s is for the rounding of the times.
const LATE_MS: float = 17.0


## One line per picture: the Unix time at which it appeared.
static func parse(text: String) -> PackedFloat64Array:
	var times: PackedFloat64Array = []
	for line: String in text.split("\n", false):
		if line.is_valid_float():
			times.append(line.to_float())
	times.sort()
	return times


## The pictures between two moments. The time before the first and after the last of them
## counts for "longest_ms", so a screen that is locked on the way does not stay unnoticed.
static func summary(times: PackedFloat64Array, from_unix_s: float, to_unix_s: float) -> Dictionary:
	var before: float = from_unix_s
	var pictures: int = 0
	var late: int = 0
	var longest: float = 0.0
	for time: float in times:
		if time < from_unix_s or time > to_unix_s:
			continue
		var stay_ms: float = (time - before) * 1000.0
		pictures += 1
		late += int(stay_ms > LATE_MS)
		longest = maxf(longest, stay_ms)
		before = time
	return {
		"pictures": pictures,
		"late": late,
		"late_percent": 100.0 * late / pictures if pictures > 0 else NAN,
		"longest_ms": maxf(longest, (to_unix_s - before) * 1000.0),
	}
