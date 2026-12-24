class_name FrameGpuTimes
extends RefCounted
## GPU time per frame from the file that tools/probe/frame_gpu_hook.m writes: one line per
## Metal command buffer with the time of its commit, its start and its end on the GPU.
##
## Without presenting, the GPU starts on a frame before it ends the one before, so every
## frame has two times. What the frame costs alone at the same clock lies between them:
##   span    from the start of its first command buffer to the end of its last. The time in
##           which two frames overlap counts in both. FrameReport judges this one.
##   added   only the time that the frame adds to the frames before it. The sum over all
##           frames is the time during which the GPU was busy with this app.

const COMMIT: int = 0
const START: int = 1
const END: int = 2


## Milliseconds of every frame. A frame without any command buffer has NAN in both.
class PerFrame:
	var span_ms: PackedFloat64Array = []
	var added_ms: PackedFloat64Array = []

	func _init(frames: int) -> void:
		span_ms.resize(frames)
		span_ms.fill(NAN)
		added_ms.resize(frames)
		added_ms.fill(NAN)


## Rows of [commit, start, end], ordered by the start. Leaves out buffers that the GPU did
## not run and a last line that is not complete.
static func parse(text: String) -> Array[PackedFloat64Array]:
	var buffers: Array[PackedFloat64Array] = []
	for line: String in text.left(text.rfind("\n") + 1).split("\n", false):
		var times: PackedFloat64Array = line.split_floats(" ", false)
		if times.size() == 3 and times[START] > 0.0 and times[END] >= times[START]:
			buffers.append(times)
	buffers.sort_custom(func(a: PackedFloat64Array, b: PackedFloat64Array) -> bool:
		return a[START] < b[START]
	)
	return buffers


## `buffers` come from parse(). A buffer belongs to the frame in which it was committed.
## `frame_starts` holds ascending Unix times, and its last entry is the end of the last frame.
static func per_frame(
	buffers: Array[PackedFloat64Array], frame_starts: PackedFloat64Array
) -> PerFrame:
	var frames: int = maxi(frame_starts.size() - 1, 0)
	var result: PerFrame = PerFrame.new(frames)
	var first_start: PackedFloat64Array = []
	first_start.resize(frames)
	var last_end: PackedFloat64Array = []
	last_end.resize(frames)
	var busy_until: float = 0.0
	for buffer: PackedFloat64Array in buffers:
		var added_s: float = maxf(buffer[END] - maxf(buffer[START], busy_until), 0.0)
		busy_until = maxf(busy_until, buffer[END])
		var frame: int = frame_starts.bsearch(buffer[COMMIT], false) - 1
		if frame < 0 or frame >= frames:
			continue
		if is_nan(result.added_ms[frame]):
			result.added_ms[frame] = 0.0
			first_start[frame] = buffer[START]
			last_end[frame] = buffer[END]
		last_end[frame] = maxf(last_end[frame], buffer[END])
		result.added_ms[frame] += added_s * 1000.0
		result.span_ms[frame] = (last_end[frame] - first_start[frame]) * 1000.0
	return result
