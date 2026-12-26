class_name FrameGpuUse
extends RefCounted
## How much of the GPU this app and all other programs used, from the file that frame_gpu_hook.m
## writes. The times of FrameGpuTimes include the time in which the GPU worked for others in the
## middle of a frame. macOS also adds up how long the GPU worked for each program, and that tells
## an expensive picture from a busy machine. It is reported and not judged.

const TIME: int = 0
const OWN: int = 1
const OTHERS: int = 2

## Rows of [Unix time, seconds of this app, seconds of the others], the last two counted from the
## start of the app.
var _rows: Array[PackedFloat64Array] = []


## A last line that is not complete is left out.
static func parse(text: String) -> FrameGpuUse:
	var use: FrameGpuUse = FrameGpuUse.new()
	for line: String in text.left(text.rfind("\n") + 1).split("\n", false):
		var row: PackedFloat64Array = line.split_floats(" ", false)
		if row.size() == 3 and row[TIME] > 0.0:
			use._rows.append(row)
	return use


## The use between two moments, in which this app drew `frames` pictures. Empty if the file does
## not reach over the whole time.
func between(from_unix_s: float, to_unix_s: float, frames: int) -> Dictionary:
	var first: PackedFloat64Array = _at(from_unix_s)
	var last: PackedFloat64Array = _at(to_unix_s)
	if first.is_empty() or last.is_empty() or to_unix_s <= from_unix_s or frames <= 0:
		return {}
	var length_s: float = to_unix_s - from_unix_s
	return {
		"own_ms_per_frame": (last[OWN] - first[OWN]) * 1000.0 / frames,
		"own_share": (last[OWN] - first[OWN]) / length_s,
		"others_share": (last[OTHERS] - first[OTHERS]) / length_s,
	}


## Between two rows the use is taken as even.
func _at(time: float) -> PackedFloat64Array:
	for index: int in range(1, _rows.size()):
		var before: PackedFloat64Array = _rows[index - 1]
		var after: PackedFloat64Array = _rows[index]
		if time < before[TIME] or time > after[TIME] or after[TIME] <= before[TIME]:
			continue
		var part: float = inverse_lerp(before[TIME], after[TIME], time)
		return [time, lerpf(before[OWN], after[OWN], part), lerpf(before[OTHERS], after[OTHERS], part)]
	return []
