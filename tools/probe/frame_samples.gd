class_name FrameSamples
extends RefCounted
## One row per recorded frame, in arrays that are allocated before the recording starts,
## and the cost of each part of the performance budget worked out from them.
##
## Physics ticks run 60 times per second however many frames are drawn. Without vertical
## sync most frames hold no tick, and a plain average per frame would make the physics look
## several times cheaper than it is in the game. So the cost of a tick is averaged per tick
## and then counted as often as it occurs in a frame at 60 fps.

## The viewpoint of a frame that is recorded but left out of all results.
const SETTLING: int = -1
const TARGET_FPS: float = 60.0
const GROWTH: int = 2

var count: int = 0
var frame_usec: PackedInt32Array = []
var start_unix_s: PackedFloat64Array = []
## Which viewpoint the frame belongs to, from 0, or SETTLING.
var viewpoint: PackedInt32Array = []
var ticks: PackedInt32Array = []
## Scripts, deferred calls, timers and tweens of the frame, and of its physics ticks.
var process_usec: PackedInt32Array = []
var tick_scripts_usec: PackedInt32Array = []
## Physics and navigation servers in the ticks, and navigation between scripts and drawing.
var tick_servers_usec: PackedInt32Array = []
var navigation_usec: PackedInt32Array = []
var draw_usec: PackedInt32Array = []
var recorder_usec: PackedInt32Array = []
## What the crowd used among the scripts of the frame, and among those of its ticks. Zero if there
## is no crowd monitor.
var crowd_in_frame_usec: PackedInt32Array = []
var crowd_in_ticks_usec: PackedInt32Array = []
## The same for the enemies and the characters together.
var others_in_frame_usec: PackedInt32Array = []
var others_in_ticks_usec: PackedInt32Array = []
var draw_calls: PackedInt32Array = []
var primitives: PackedInt32Array = []
## How many pipelines, that is shaders ready for the GPU, the engine compiled in the frame.
var pipelines: PackedInt32Array = []
var render_cpu_ms: PackedFloat32Array = []
## The two GPU times of FrameGpuTimes, filled in after the recording. NAN where not known.
var gpu_span_ms: PackedFloat32Array = []
var gpu_added_ms: PackedFloat32Array = []


func reserve(rows: int) -> void:
	for column: StringName in _column_names():
		var values: Variant = get(column)
		values.resize(rows)
		set(column, values)


func capacity() -> int:
	return frame_usec.size()


## Makes room for one more row. Returns true if the arrays had to grow, which takes time
## and should not happen while recording.
func begin_row() -> bool:
	if count < capacity():
		return false
	reserve(maxi(count * GROWTH, 64))
	return true


## Start of every frame and the end of the last one, as Unix times.
func frame_starts() -> PackedFloat64Array:
	var starts: PackedFloat64Array = start_unix_s.slice(0, count)
	if count > 0:
		starts.append(starts[-1] + frame_usec[count - 1] / 1e6)
	return starts


## Works out both GPU times of every row from what frame_gpu_hook.m has written.
func read_gpu_log(text: String) -> void:
	var times: FrameGpuTimes.PerFrame = FrameGpuTimes.per_frame(
		FrameGpuTimes.parse(text), frame_starts()
	)
	for row: int in count:
		gpu_span_ms[row] = times.span_ms[row]
		gpu_added_ms[row] = times.added_ms[row]


## The rows of the counted frames of a viewpoint.
func rows_of(only: int) -> PackedInt32Array:
	var rows: PackedInt32Array = []
	for row: int in _range_of(only):
		if viewpoint[row] == only:
			rows.append(row)
	return rows


## Milliseconds of every counted frame. SETTLING as `only` means all viewpoints.
func frame_ms(only: int = SETTLING) -> PackedFloat64Array:
	return _collect(only, func(row: int) -> float: return frame_usec[row] / 1000.0)


## Share of the counted frames whose GPU time is known, from 0 to 1.
func known_gpu_share() -> float:
	return known_gpu_span_ms().size() / float(maxi(frame_ms().size(), 1))


func known_gpu_span_ms(only: int = SETTLING) -> PackedFloat64Array:
	return _known(float_column(gpu_span_ms, only))


func known_gpu_added_ms(only: int = SETTLING) -> PackedFloat64Array:
	return _known(float_column(gpu_added_ms, only))


## Share of the time during which the GPU worked for this app. NAN if that is not known.
## Only the added time can tell: the other one counts the overlap of two frames twice.
func gpu_busy_share(only: int = SETTLING) -> float:
	var gpu_total: float = 0.0
	var frame_total: float = 0.0
	for row: int in _range_of(only):
		if _counts(row, only) and not is_nan(gpu_added_ms[row]):
			gpu_total += gpu_added_ms[row]
			frame_total += frame_usec[row] / 1000.0
	return gpu_total / frame_total if frame_total > 0.0 else NAN


## The frames that are left out of all results.
func settling_ms() -> PackedFloat64Array:
	var result: PackedFloat64Array = []
	for row: int in count:
		if viewpoint[row] == SETTLING:
			result.append(frame_usec[row] / 1000.0)
	return result


func column_ms(column: PackedInt32Array, only: int = SETTLING) -> PackedFloat64Array:
	return _collect(only, func(row: int) -> float: return column[row] / 1000.0)


func column_values(column: PackedInt32Array, only: int = SETTLING) -> PackedFloat64Array:
	return _collect(only, func(row: int) -> float: return column[row])


func float_column(column: PackedFloat32Array, only: int = SETTLING) -> PackedFloat64Array:
	return _collect(only, func(row: int) -> float: return column[row])


## False without a crowd monitor, and also if it only ever showed zero: thirty figures
## cannot be free, so that would be a monitor nobody fills.
func has_crowd() -> bool:
	for row: int in count:
		if crowd_in_frame_usec[row] > 0 or crowd_in_ticks_usec[row] > 0:
			return true
	return false


## Everything the scripts cost except the crowd, the enemies, the characters and the recorder.
func other_logic(ticks_per_second: float, only: int = SETTLING) -> Dictionary:
	var in_frame: Callable = func(row: int) -> float:
		return maxi(process_usec[row] - _people_in_frame_usec(row), 0) / 1000.0
	var in_ticks: Callable = func(row: int) -> float:
		return maxi(tick_scripts_usec[row] - _people_in_ticks_usec(row), 0) / 1000.0
	return _part(in_frame, in_ticks, ticks_per_second, only)


## The crowd, the enemies and the characters.
func crowd(ticks_per_second: float, only: int = SETTLING) -> Dictionary:
	if not has_crowd():
		return _missing_part()
	var in_frame: Callable = func(row: int) -> float: return _people_in_frame_usec(row) / 1000.0
	var in_ticks: Callable = func(row: int) -> float: return _people_in_ticks_usec(row) / 1000.0
	return _part(in_frame, in_ticks, ticks_per_second, only)


func physics_navigation(ticks_per_second: float, only: int = SETTLING) -> Dictionary:
	var in_frame: Callable = func(row: int) -> float: return navigation_usec[row] / 1000.0
	var in_ticks: Callable = func(row: int) -> float: return tick_servers_usec[row] / 1000.0
	return _part(in_frame, in_ticks, ticks_per_second, only)


## What no other part explains: sound, events of the system, waiting between two frames.
func rest_ms(only: int = SETTLING) -> PackedFloat64Array:
	return _collect(only, func(row: int) -> float:
		return (
			frame_usec[row] - process_usec[row] - tick_scripts_usec[row] - tick_servers_usec[row]
			- navigation_usec[row] - draw_usec[row] - recorder_usec[row]
		) / 1000.0
	)


func _people_in_frame_usec(row: int) -> int:
	return crowd_in_frame_usec[row] + others_in_frame_usec[row]


func _people_in_ticks_usec(row: int) -> int:
	return crowd_in_ticks_usec[row] + others_in_ticks_usec[row]


## `in_frame` and `in_ticks` give the milliseconds of a row that occur once per frame and
## in its physics ticks.
func _part(
	in_frame: Callable, in_ticks: Callable, ticks_per_second: float, only: int
) -> Dictionary:
	var rows: PackedFloat64Array = []
	var frame_total: float = 0.0
	var tick_total: float = 0.0
	var tick_count: int = 0
	for row: int in _range_of(only):
		if not _counts(row, only):
			continue
		var frame_part: float = in_frame.call(row)
		var tick_part: float = in_ticks.call(row)
		rows.append(frame_part + tick_part)
		frame_total += frame_part
		tick_total += tick_part
		tick_count += ticks[row]
	if rows.is_empty():
		return _missing_part()
	var per_tick: float = tick_total / tick_count if tick_count > 0 else 0.0
	return {
		"average": frame_total / rows.size() + per_tick * ticks_per_second / TARGET_FPS,
		"p99": FrameStats.percentile(rows, 99.0),
		"max": FrameStats.percentile(rows, 100.0),
		"average_of_recorded_frames": (frame_total + tick_total) / rows.size(),
	}


func _missing_part() -> Dictionary:
	return {"average": NAN, "p99": NAN, "max": NAN, "average_of_recorded_frames": NAN}


func _collect(only: int, value_of: Callable) -> PackedFloat64Array:
	var result: PackedFloat64Array = []
	for row: int in _range_of(only):
		if _counts(row, only):
			result.append(value_of.call(row))
	return result


func _known(values: PackedFloat64Array) -> PackedFloat64Array:
	var result: PackedFloat64Array = []
	for value: float in values:
		if not is_nan(value):
			result.append(value)
	return result


## The rows among which those of a viewpoint lie. A run through all zones has too many rows to go
## through all of them for each viewpoint.
func _range_of(only: int) -> Array:
	if only == SETTLING:
		return range(count)
	var first: int = viewpoint.find(only)
	return range(first, mini(viewpoint.rfind(only) + 1, count)) if first >= 0 else []


func _counts(row: int, only: int) -> bool:
	return viewpoint[row] == only if only != SETTLING else viewpoint[row] != SETTLING


static func _column_names() -> Array[StringName]:
	return [
		&"frame_usec", &"start_unix_s", &"viewpoint", &"ticks", &"process_usec", &"tick_scripts_usec",
		&"tick_servers_usec", &"navigation_usec", &"draw_usec", &"recorder_usec",
		&"crowd_in_frame_usec", &"crowd_in_ticks_usec", &"others_in_frame_usec", &"others_in_ticks_usec",
		&"draw_calls", &"primitives", &"pipelines", &"render_cpu_ms", &"gpu_span_ms", &"gpu_added_ms",
	]
