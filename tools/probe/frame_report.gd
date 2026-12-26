class_name FrameReport
extends RefCounted
## Turns a finished recording into the result: the JSON data with a verdict per limit, and
## the short table for the terminal.
##
## Two runs of the app make one measurement. In a window, frames wait for the display, the
## GPU has pauses and macOS lowers its clock, so the time of the graphics says little about
## their cost. A second run without presenting keeps the GPU busy and judges only the
## graphics; the run in the window judges everything else. It has vertical sync, as the game,
## because without it an app on macOS draws faster than the screen takes its pictures and waits
## for a free one: an empty picture has long frames then, too.
##
## Without presenting, two frames overlap on the GPU. FrameGpuTimes gives two times for that,
## and the cost of a frame lies between them. The larger one, from start to end, is judged.

const PART_TITLES: Dictionary[String, String] = {
	"graphics": "Graphics, start to end",
	"graphics_added": "Graphics, added time",
	"graphics_in_window": "Window, start to end",
	"graphics_in_window_added": "Window, added time",
	"crowd": "Crowd and enemies",
	"physics_navigation": "Physics, navigation",
	"other_logic": "Other logic",
	"render_cpu": "Render, CPU",
	"main_thread_draw": "Drawing, main thread",
	"rest_of_frame": "Rest of the frame",
	"recorder": "This recorder",
}
const LIMITED_PARTS: Array[String] = ["graphics", "crowd", "physics_navigation", "other_logic"]
const NOT_JUDGED: Dictionary[String, String] = {
	"graphics_added": "not judged",
	"graphics_in_window": "varying clock, not judged",
	"graphics_in_window_added": "varying clock, not judged",
}
## What only the run without presenting gives to a whole measurement.
const GRAPHICS_PARTS: Array[String] = ["graphics", "graphics_added"]
const EQUAL_WEIGHT: String = "the average over the viewpoints, each with equal weight"
## Which number of the result each limit applies to.
const APPLIES_TO: Dictionary[String, String] = {
	"late_pictures": "the highest share of a viewpoint's pictures that stayed on the screen for"
		+ " longer than 1/60 s",
	"graphics": EQUAL_WEIGHT + ", of the GPU time from the start of a frame's first command"
		+ " buffer to the end of its last",
	"crowd": EQUAL_WEIGHT,
	"physics_navigation": EQUAL_WEIGHT,
	"other_logic": EQUAL_WEIGHT,
	"memory": "the highest value of the run",
	"load": "the time from the start of the process to the first drawn frame",
}
## The same in a measurement by zones, where it differs.
const APPLIES_TO_ZONES: Dictionary[String, String] = {
	"graphics": "the highest value of a zone, which is the average over its viewpoints, each with"
		+ " equal weight, of the GPU time from the start of a frame's first command buffer to the"
		+ " end of its last",
}
## The setting "water" of a measurement by zones: each viewpoint has its own state.
const WATER_BY_ZONE: String = "by zone"
const RUN_WINDOW: String = "window"
const RUN_GRAPHICS: String = "graphics"
const RUN_BOTH: String = "both"
const JUDGED_IN_WINDOW: String = "judged in the run with a window"
const JUDGED_OFF_SCREEN: String = (
	"the clock of the GPU varies in a window; tools/measure.sh adds a run without presenting"
)
const NO_TIMES_OF_PICTURES: String = "no times of the pictures on the screen"
const VSYNC_WAS_ON: String = "vertical sync was on"
const VSYNC_WAS_OFF: String = "vertical sync was off"
const NOTES: Array[String] = [
	"All times are milliseconds.",
	"The average of crowd, physics_navigation and other_logic is the cost in a frame at 60 fps:"
	+ " the cost per frame plus the cost per physics tick. average_of_recorded_frames is lower"
	+ " when more than 60 frames per second are drawn, because most of them hold no tick.",
	"other_logic is everything between the start of processing and the drawing, with node"
	+ " processing of the engine, deferred calls, timers and tweens, but without the crowd, the"
	+ " enemies and the characters.",
	"crowd is the crowd, the enemies and the characters together.",
	"rest_of_frame is what no part explains: sound, system events, waiting between frames,"
	+ " and the callbacks of physics bodies.",
	"The limits of graphics, crowd, physics_navigation and other_logic apply to the average over"
	+ " the viewpoints, each with equal weight, although a viewpoint that is cheap to draw has"
	+ " more frames. A single viewpoint above a limit is named in the warnings and does not miss"
	+ " it. The median of a tour in budget_ms is the average of the medians of the viewpoints."
	+ " p99, max and frame_time_ms are taken over all frames.",
	"late_pictures applies to every viewpoint: its value is the highest of their shares, because"
	+ " the late pictures of one viewpoint would disappear among those of the others. It comes from"
	+ " the times at which macOS showed the pictures. frame_time_ms is not judged.",
	"graphics is the GPU time from the start of a frame's first command buffer to the end of its"
	+ " last, in a run with GODOT_MTL_OFF_SCREEN=1. That run is in graphics_run; it presents only"
	+ " one frame per second, so the GPU has no pauses and keeps its full clock. Its frames"
	+ " overlap on the GPU, and this time counts the overlap in both frames, so it is rather too"
	+ " high than too low.",
	"graphics_added is only the time that a frame adds to the frames before it, in the same run."
	+ " It is rather too low, because a frame that is drawn alone cannot share time with another"
	+ " one. It is not judged.",
	"graphics_in_window and graphics_in_window_added are the same two times in the run with a"
	+ " window. They are measured at a varying clock and are not judged.",
	"busy_share is the share of the time during which the GPU was busy with this app. It comes"
	+ " from the added time.",
	"Other programs that use the GPU make single frames slower. No frame is left out for that;"
	+ " a median well below the average shows it. The median is not judged.",
	"settling_ms is about the frames that no other number contains: those of the first second"
	+ " after each change of viewpoint.",
	"gpu_use comes from the sums that macOS keeps for every program: own_ms_per_frame is the time"
	+ " that the GPU worked for this app per frame, without the time in which it worked for others"
	+ " in the middle of a frame, and others_share is the share of the time in which it worked for"
	+ " them. The window server is one of them. It is not judged.",
]
const NOTES_ZONES: Array[String] = [
	"The measurement goes through viewpoints in all zones. late_pictures and graphics are judged for"
	+ " each zone and each state of the water, see zones, and the verdict on the whole level is the"
	+ " one of the worst. The other limits apply to the average over all viewpoints.",
	"A zone that is cheap to draw leaves the GPU pauses, and at a lower clock its time is longer. So"
	+ " a time within the limit counts in spite of pauses. A time above it then counts as not"
	+ " measured. The same is true if other programs used much of the GPU and the time that it"
	+ " worked for this app is within the limit.",
]
const NOTES_WALK: Array[String] = [
	"The camera ran along a way through the level. Only the late pictures of each zone are judged."
	+ " longest_frames shows where single frames took long. pipelines is how many shaders the engine"
	+ " made ready for the GPU in that frame.",
]


## Everything that is known after the recording.
class Run:
	var options: FrameOptions = FrameOptions.new()
	var samples: FrameSamples = FrameSamples.new()
	var ticks_per_second: float = 60.0
	var viewpoint_names: PackedStringArray = []
	## What the viewpoints are. Needed only by zones.
	var stops: Array[FrameStop] = []
	## The app ran with GODOT_MTL_OFF_SCREEN=1, which measures the graphics and nothing else.
	var off_screen: bool = false
	## The state in which the water stood, a key of FrameOptions.WATER_STATES or WATER_ALL.
	## Empty if it is not known or the water moved.
	var water: String = ""
	## The state in which the water stood at the end of each viewpoint. Empty while it moved.
	var water_at: Dictionary[int, String] = {}
	## The lamps were kept in the bright phase of a surge.
	var lamps_held_bright: bool = false
	var gpu_source: String = "none"
	var gpu_missing_reason: String = ""
	var expected_size: Vector2i = Vector2i.ZERO
	var rendered_size: Vector2i = Vector2i.ZERO
	var undrawn_frames: int = 0
	## How many people lived in the hall.
	var residents: int = 0
	## How many pipelines the engine had compiled when the first frame was counted.
	var pipelines_at_start: int = 0
	## What FrameShown found out about the run in the window. Empty if it is not known.
	## It covers the whole time from the first recorded frame to the last.
	var on_screen: Dictionary = {}
	## The same for the counted frames of each viewpoint.
	var on_screen_at: Dictionary[int, Dictionary] = {}
	## The same two for what FrameGpuUse found out.
	var gpu_use: Dictionary = {}
	var gpu_use_log: FrameGpuUse = FrameGpuUse.new()
	var gpu_use_at: Dictionary[int, Dictionary] = {}
	var vsync_on: bool = false
	var load_s: float = NAN
	var engine_start_s: float = NAN
	var peak_resident_mb: float = NAN
	var peak_footprint_mb: float = NAN
	var static_mb: float = NAN
	var static_peak_mb: float = NAN
	var video_memory: Dictionary = {}
	var machine: Dictionary = {}
	var engine: Dictionary = {}
	var load_before: Dictionary = {}
	var load_after: Dictionary = {}
	var machine_busy: bool = false
	var engine_physics_max_ms: float = NAN
	var warnings: PackedStringArray = []


static func build(run: Run) -> Dictionary:
	var samples: FrameSamples = run.samples
	var viewpoints: Array[Dictionary] = _viewpoints(run)
	var budget: Dictionary = _budget(run, FrameSamples.SETTLING)
	_weigh_viewpoints_equally(budget, viewpoints)
	var frame_time: Dictionary = FrameStats.summary(samples.frame_ms())
	var zones: Array[Dictionary] = []
	if run.options.by_zone():
		zones = FrameZones.judge(
			run, viewpoints, _why_late_not_judged(run), _why_graphics_not_judged(run, budget)
		)
	var verdicts: Dictionary = _verdicts(run, viewpoints, zones, budget)
	var invalid: PackedStringArray = _invalid_reasons(run, viewpoints)
	var warnings: PackedStringArray = _warnings(run, verdicts, viewpoints)
	var passed: bool = FrameLimits.all_pass(verdicts)
	var result: Dictionary = {
		"run": RUN_GRAPHICS if run.off_screen else RUN_WINDOW,
		"criteria_met": passed and invalid.is_empty(),
		"passed": passed,
		"valid_for_criteria": invalid.is_empty(),
		"invalid_reasons": invalid,
		"warnings": warnings,
		"verdicts": verdicts,
		"date": Time.get_datetime_string_from_system(true) + "Z",
		"revision": run.options.revision,
		"machine": run.machine,
		"engine": run.engine,
		"settings": {
			"seconds": counted_seconds(run),
			"warmup_seconds": run.options.warmup_seconds,
			"viewpoint": _viewpoint_setting(run),
			"zones": ",".join(Array(run.options.zones).map(str)),
			"walk": run.options.walk,
			"water": run.water if not run.water.is_empty() else "unknown",
			"lamps_held_bright": run.lamps_held_bright,
			"vsync": run.vsync_on,
			"empty": run.options.empty,
			"lamp": run.options.lamp,
			"physics_ticks_per_second": run.ticks_per_second,
		},
		"rendered_size": [run.rendered_size.x, run.rendered_size.y],
		"load_before": run.load_before,
		"load_after": run.load_after,
		"machine_busy": run.machine_busy,
		"frames": samples.frame_ms().size(),
		"undrawn_frames": run.undrawn_frames,
		"on_screen": run.on_screen,
		"frame_time_ms": frame_time,
		"budget_ms": budget,
		"viewpoints": viewpoints,
		"zones": zones,
		"residents": run.residents,
		"pipelines_at_start": run.pipelines_at_start,
		"longest_frames": FrameZones.longest_frames(run) if run.options.walk else [],
		"settling_ms": {
			"left_out_seconds_after_each_move": FrameRecorder.SETTLE_SECONDS,
			"frames": samples.settling_ms().size(),
			"max": FrameStats.percentile(samples.settling_ms(), 100.0),
		},
		"engine_physics_max_ms": run.engine_physics_max_ms,
		"graphics_source": run.gpu_source,
		"gpu_use": run.gpu_use,
		"video_memory_mb": run.video_memory,
		"memory_mb": {
			"peak_footprint": run.peak_footprint_mb,
			"peak_resident": run.peak_resident_mb,
			"static": run.static_mb,
			"static_peak": run.static_peak_mb,
		},
		"load_s": run.load_s,
		"first_start": run.options.first_start,
		"load_from_engine_start_s": run.engine_start_s,
		"notes": NOTES + (NOTES_WALK if run.options.walk else NOTES_ZONES if run.options.by_zone() else []),
	}
	return _for_json(result)


## Why two results are not the two runs of one measurement, or an empty string.
static func mismatch(window: Dictionary, graphics: Dictionary) -> String:
	if window.get("run", "") != RUN_WINDOW or graphics.get("run", "") != RUN_GRAPHICS:
		return "a run in a window and a run without presenting are needed"
	for key: String in ["revision", "engine", "settings"]:
		if _without_vsync(window[key]) != _without_vsync(graphics[key]):
			return "the two runs differ in %s: %s and %s" % [key, window[key], graphics[key]]
	if window["machine"].get("chip", "") != graphics["machine"].get("chip", ""):
		return "the two runs are from different machines"
	if _names(window) != _names(graphics):
		return "the two runs recorded different viewpoints"
	return ""


## The result of a whole measurement: the graphics of the run without presenting, and
## everything else from the run in the window.
static func combine(window: Dictionary, graphics: Dictionary) -> Dictionary:
	var result: Dictionary = window.duplicate(true)
	result["run"] = RUN_BOTH
	result["verdicts"]["graphics"] = graphics["verdicts"]["graphics"]
	for part: String in GRAPHICS_PARTS:
		result["budget_ms"][part] = graphics["budget_ms"][part]
		for list: String in ["viewpoints", "zones"]:
			for index: int in result[list].size():
				result[list][index]["budget_ms"][part] = graphics[list][index]["budget_ms"][part]
	for index: int in result["zones"].size():
		result["zones"][index]["verdicts"]["graphics"] = graphics["zones"][index]["verdicts"]["graphics"]
	_take_gpu_use(result, graphics)
	for list: String in ["viewpoints", "zones"]:
		for index: int in result[list].size():
			_take_gpu_use(result[list][index], graphics[list][index])
	result["graphics_in_window_source"] = window["graphics_source"]
	result["graphics_source"] = graphics["graphics_source"]
	result["machine_busy"] = window["machine_busy"] or graphics["machine_busy"]
	result["warnings"] = _of_both(window["warnings"], graphics["warnings"])
	result["invalid_reasons"] = _of_both(window["invalid_reasons"], graphics["invalid_reasons"])
	result["valid_for_criteria"] = result["invalid_reasons"].is_empty()
	result["passed"] = FrameLimits.all_pass(result["verdicts"])
	result["criteria_met"] = result["passed"] and result["valid_for_criteria"]
	result["graphics_run"] = graphics.duplicate(true)
	result["graphics_run"].erase("notes")
	return result


## The run without presenting says what the picture costs, so its use of the GPU is the main one.
static func _take_gpu_use(entry: Dictionary, graphics: Dictionary) -> void:
	entry["gpu_use_in_window"] = entry["gpu_use"]
	entry["gpu_use"] = graphics["gpu_use"]


## How long frames were counted in the whole run.
static func counted_seconds(run: Run) -> float:
	if not run.options.by_zone():
		return run.options.seconds
	var seconds: float = 0.0
	for stop: FrameStop in run.stops:
		seconds += stop.seconds
	return snappedf(seconds, 0.1)


## The exit code of the app. Only a result that counts for the criteria can say that the
## limits are kept or that one is missed.
static func exit_code(result: Dictionary) -> int:
	if not result["valid_for_criteria"]:
		return FrameLimits.EXIT_ERROR
	return FrameLimits.exit_code(result["verdicts"])


## Only the run in a window has vertical sync.
static func _without_vsync(value: Variant) -> Variant:
	if value is not Dictionary:
		return value
	var rest: Dictionary = (value as Dictionary).duplicate()
	rest.erase("vsync")
	return rest


static func _names(result: Dictionary) -> Array[String]:
	var names: Array[String] = []
	for viewpoint: Dictionary in result["viewpoints"]:
		names.append(viewpoint["name"])
	return names


## Says from which run a text comes, unless both runs have it.
static func _of_both(window: Array, graphics: Array) -> Array[String]:
	var texts: Array[String] = []
	for text: String in window:
		texts.append(text if text in graphics else "window run: " + text)
	for text: String in graphics:
		if text not in window:
			texts.append("graphics run: " + text)
	return texts


## Lines for the terminal.
static func table(result: Dictionary) -> String:
	var size: Array = result["rendered_size"]
	var lines: PackedStringArray = []
	lines.append("%d frames in %s s at %d x %d, %s, %s build%s" % [
		result["frames"], result["settings"]["seconds"], size[0], size[1],
		result["machine"].get("chip", "?"), result["engine"].get("build", "?"),
		", vertical sync " + ("on" if result["settings"]["vsync"] else "off")
				+ (", empty picture" if result["settings"]["empty"] else ""),
	])
	if result.has("graphics_run"):
		lines.append("Graphics: %d frames in %s s without presenting, %s ms from frame to frame" % [
			result["graphics_run"]["frames"], result["graphics_run"]["settings"]["seconds"],
			in_digits(result["graphics_run"]["frame_time_ms"]["average"]),
		])
	if result["settings"]["walk"]:
		lines.append_array(FrameZones.walk_lines(result))
	else:
		lines.append_array(_part_lines(result))
		if result["zones"].is_empty():
			lines.append_array(_viewpoint_lines(result))
		else:
			lines.append_array(FrameZones.lines(result))
	lines.append_array(_gpu_use_lines(result))
	lines.append(_left_out(result))
	if result["settings"]["lamps_held_bright"]:
		lines.append("The lamps were kept in the bright phase of the surge for the whole run"
				if result["zones"].is_empty() else "In the surge the lamps were kept in their bright phase")
	if not result["zones"].is_empty():
		lines.append("%d residents lived in the hall" % result["residents"])
	var verdicts: Dictionary = result["verdicts"]
	for key: String in verdicts:
		if verdicts[key]["pass"] == null:
			lines.append("NOT MEASURED %s: %s" % [key, verdicts[key]["reason"]])
	for warning: String in result["warnings"]:
		lines.append("NOTE: " + warning)
	for reason: String in result["invalid_reasons"]:
		lines.append("NOT VALID FOR THE CRITERIA: " + reason)
	lines.append("Result: " + _conclusion(result))
	return "\n".join(lines)


## One line for each part of a frame, with its limit.
static func _part_lines(result: Dictionary) -> PackedStringArray:
	var lines: PackedStringArray = []
	lines.append(_row("", ["average", "median", "99 %", "max", "limit"], ""))
	var verdicts: Dictionary = result["verdicts"]
	lines.append(_part_row("Frame time, ms", result["frame_time_ms"], {}))
	lines.append(_part_row(
		"Over 1/60 s, % (worst)", {"max": verdicts["late_pictures"]["value"]}, verdicts["late_pictures"]
	))
	for part: String in PART_TITLES:
		lines.append(_part_row(
			PART_TITLES[part], result["budget_ms"][part],
			verdicts[part] if part in LIMITED_PARTS else {}, NOT_JUDGED.get(part, "")
		))
	lines.append(_part_row("Memory, MB", {"max": verdicts["memory"]["value"]}, verdicts["memory"]))
	lines.append(_part_row(
		"Load, s", {"max": verdicts["load"]["value"]}, verdicts["load"],
		"" if verdicts["load"]["value"] == null
		else "first start, shader caches removed" if result["first_start"]
		else "shader caches not removed"
	))
	if result["zones"].is_empty():
		lines.append("Limits of graphics, crowd, physics and other logic: for " + EQUAL_WEIGHT)
	else:
		lines.append(
			"Limits: late pictures and graphics for each zone, the worst of which stands here; the others"
			+ " for the average over all viewpoints"
		)
	lines.append(
		"Start to end: from the first command buffer of a frame to its last, with the overlap of two"
		+ " frames. Added: without it"
	)
	return lines


## The viewpoints of the hall.
static func _viewpoint_lines(result: Dictionary) -> PackedStringArray:
	var lines: PackedStringArray = []
	for viewpoint: Dictionary in result["viewpoints"]:
		var budget: Dictionary = viewpoint["budget_ms"]
		lines.append((
			"%-16s frame 99 %% %s ms, GPU %s ms (median %s, added %s, window %s),"
			+ " %s draw calls, %s primitives"
		) % [
			viewpoint["name"], in_digits(viewpoint["frame_time_ms"]["p99"]),
			in_digits(budget["graphics"]["average"]), in_digits(budget["graphics"]["median"]),
			in_digits(budget["graphics_added"]["average"]),
			in_digits(budget["graphics_in_window"]["average"]),
			in_digits(viewpoint["draw_calls"]["max"], 0), in_digits(viewpoint["primitives"]["max"], 0),
		])
	lines.append("The GPU was busy %s %% of the time in the graphics run, %s %% in the window" % [
		in_percent(result["budget_ms"]["graphics"]["busy_share"]),
		in_percent(result["budget_ms"]["graphics_in_window"]["busy_share"]),
	])
	for viewpoint: Dictionary in result["viewpoints"]:
		var shown: Dictionary = viewpoint["on_screen"]
		if not shown.is_empty():
			lines.append(
				"%-16s on the screen: %d pictures, %s %% stayed longer than 1/60 s, the longest %s ms" % [
					viewpoint["name"], shown["pictures"], in_digits(shown["late_percent"]),
					in_digits(shown["longest_ms"], 1),
				]
			)
	return lines


## How much of the GPU others used, as far as it is known.
static func _gpu_use_lines(result: Dictionary) -> PackedStringArray:
	var lines: PackedStringArray = []
	var titles: Dictionary[String, String] = {
		"gpu_use": "in the graphics run" if result["run"] != RUN_WINDOW else "in the window",
		"gpu_use_in_window": "in the window",
	}
	for key: String in titles:
		var use: Dictionary = result.get(key, {})
		if not use.is_empty():
			lines.append("GPU %s: it worked %s ms per frame for this app, and %s %% of the time for others" % [
				titles[key], in_digits(use["own_ms_per_frame"]), in_percent(use["others_share"]),
			])
	return lines


static func _conclusion(result: Dictionary) -> String:
	var text: String = "not everything could be measured"
	match FrameLimits.exit_code(result["verdicts"]):
		FrameLimits.EXIT_PASSED:
			text = "every limit is kept"
		FrameLimits.EXIT_MISSED:
			text = "a limit is missed"
	if not result["zones"].is_empty():
		text = FrameZones.conclusion(result, text)
	if not result["valid_for_criteria"]:
		text += ", %s this run does not count for the criteria" % ("but" if result["passed"] else "and")
	return text


## The frames after a change of viewpoint are in no other number, so they are named here.
static func _left_out(result: Dictionary) -> String:
	var settling: Dictionary = result["settling_ms"]
	if settling["frames"] == 0:
		return "The viewpoint did not change, so no frame after the warm-up is left out"
	var longest: String = "%s ms" % in_digits(settling["max"])
	if result.has("graphics_run"):
		longest += " in the window, %s ms in the graphics run" % (
			in_digits(result["graphics_run"]["settling_ms"]["max"])
		)
	if not result["zones"].is_empty():
		return (
			"Left out: %s s after each jump of the camera, %s s if the water changed too."
			+ " Longest frame in it: %s"
		) % [
			in_digits(FrameRecorder.SETTLE_SECONDS, 0),
			in_digits(FrameRecorder.SETTLE_SECONDS_AFTER_WATER, 0), longest
		]
	return "Left out: the first %s s after each change of viewpoint. Longest frame in it: %s" % [
		in_digits(settling["left_out_seconds_after_each_move"], 0), longest
	]


## Not a number if it is not known for one of the viewpoints.
static func worst_late_percent(viewpoints: Array[Dictionary]) -> float:
	var worst: float = NAN
	for viewpoint: Dictionary in viewpoints:
		var percent: float = viewpoint["on_screen"].get("late_percent", NAN)
		if is_nan(percent):
			return NAN
		worst = _larger(worst, percent)
	return worst


## Every limit in the tour of the hall. By zones, the first two are those of the worst zone, and a
## walk judges only the late pictures.
static func _verdicts(
	run: Run, viewpoints: Array[Dictionary], zones: Array[Dictionary], budget: Dictionary
) -> Dictionary:
	var verdicts: Dictionary = {}
	if run.options.by_zone():
		verdicts["late_pictures"] = FrameZones.worst(zones, "late_pictures")
		if not run.options.walk:
			verdicts["graphics"] = FrameZones.worst(zones, "graphics")
	else:
		var why_not_late: String = _why_late_not_judged(run)
		verdicts["late_pictures"] = FrameLimits.verdict(
			"0.2", FrameLimits.LATE_PICTURES_PERCENT, "%",
			worst_late_percent(viewpoints) if why_not_late.is_empty() else NAN,
			why_not_late if not why_not_late.is_empty() else NO_TIMES_OF_PICTURES
		)
		var why_not_graphics: String = _why_graphics_not_judged(run, budget)
		if why_not_graphics.is_empty():
			why_not_graphics = _why_gpu_had_pauses(run, budget)
		verdicts["graphics"] = FrameLimits.verdict(
			"0.2", FrameLimits.graphics_ms(run.machine.get("chip", "")), "ms",
			budget["graphics"]["average"] if why_not_graphics.is_empty() else NAN, why_not_graphics
		)
	if not run.options.walk:
		verdicts.merge(_other_verdicts(run, budget))
	for key: String in verdicts:
		verdicts[key]["applies_to"] = APPLIES_TO[key]
		if run.options.by_zone() and APPLIES_TO_ZONES.has(key):
			verdicts[key]["applies_to"] = APPLIES_TO_ZONES[key]
	return verdicts


static func _other_verdicts(run: Run, budget: Dictionary) -> Dictionary:
	var unusable: String = _why_unusable(run)
	var memory: float = _larger(run.peak_footprint_mb, run.peak_resident_mb)
	var memory_reason: String = "the system gave no memory size"
	var load_s: float = run.load_s
	var load_reason: String = "the time of launch is not known; start the app with tools/measure.sh"
	if run.off_screen:
		unusable = JUDGED_IN_WINDOW
		memory = NAN
		memory_reason = JUDGED_IN_WINDOW
		load_s = NAN
		load_reason = JUDGED_IN_WINDOW
	return {
		"crowd": FrameLimits.verdict(
			"0.3", FrameLimits.CROWD_MS, "ms",
			budget["crowd"]["average"] if unusable.is_empty() else NAN,
			unusable if not unusable.is_empty() else "no time in the monitor poltva/crowd_usec"
		),
		"physics_navigation": FrameLimits.verdict(
			"0.3", FrameLimits.PHYSICS_NAVIGATION_MS, "ms",
			budget["physics_navigation"]["average"] if unusable.is_empty() else NAN, unusable
		),
		"other_logic": FrameLimits.verdict(
			"0.3", FrameLimits.OTHER_LOGIC_MS, "ms",
			budget["other_logic"]["average"] if unusable.is_empty() else NAN, unusable
		),
		"memory": FrameLimits.verdict(
			"0.5", FrameLimits.MEMORY_MB, "MB", memory, memory_reason
		),
		"load": FrameLimits.verdict(
			"0.5", FrameLimits.LOAD_S, "s", load_s, load_reason
		),
	}


static func _why_late_not_judged(run: Run) -> String:
	if run.off_screen:
		return JUDGED_IN_WINDOW
	var unusable: String = _why_unusable(run)
	return VSYNC_WAS_OFF if unusable.is_empty() and not run.vsync_on else unusable


static func _why_graphics_not_judged(run: Run, budget: Dictionary) -> String:
	var unusable: String = _why_unusable(run)
	if not unusable.is_empty():
		return unusable
	if not run.off_screen:
		return JUDGED_OFF_SCREEN
	if run.vsync_on:
		return VSYNC_WAS_ON
	var gpu: float = budget["graphics"]["average"]
	# A frame that was drawn never costs nothing: zero means that nobody measured it.
	if not is_finite(gpu) or gpu <= 0.0:
		return run.gpu_missing_reason if not run.gpu_missing_reason.is_empty() else "no GPU times"
	return ""


static func _why_gpu_had_pauses(run: Run, budget: Dictionary) -> String:
	var busy_share: float = budget["graphics"]["busy_share"]
	if busy_share < FrameLimits.GPU_BUSY_SHARE:
		return (
			"the GPU was busy only %s %% of the time (%.2f ms from frame to frame, %.2f ms on the"
			+ " GPU), so its clock was not at full speed; GODOT_MTL_OFF_SCREEN had no effect, or"
			+ " something else than the GPU held the frames up"
		) % [
			in_percent(busy_share), FrameStats.average(run.samples.frame_ms()),
			budget["graphics_added"]["average"]
		]
	return ""


## Why no time of this run can be used, or an empty string.
static func _why_unusable(run: Run) -> String:
	if run.samples.frame_ms().is_empty():
		return "no frames were recorded"
	if run.undrawn_frames > 0:
		return "%d frames were not drawn: the window was covered or the display was off" % (
			run.undrawn_frames
		)
	# If the app itself stands still, there is no new picture either; that is no fault of the screen.
	var longest_frame_ms: float = maxf(
		FrameStats.percentile(run.samples.frame_ms(), 100.0),
		_larger(FrameStats.percentile(run.samples.settling_ms(), 100.0), 0.0)
	)
	var unseen_ms: float = run.on_screen.get("longest_ms", 0.0)
	if unseen_ms > longest_frame_ms + FrameLimits.UNSEEN_MS:
		return (
			"for %.1f s no picture reached the screen: it was locked or off, or a screen saver ran"
		) % (unseen_ms / 1000.0)
	if run.rendered_size != run.expected_size:
		return "the picture was %d x %d instead of %d x %d" % [
			run.rendered_size.x, run.rendered_size.y, run.expected_size.x, run.expected_size.y
		]
	return ""


## What makes a run differ from the measurement that the Roadmap describes.
static func _invalid_reasons(run: Run, viewpoints: Array[Dictionary]) -> PackedStringArray:
	var reasons: PackedStringArray = run.options.invalid_reasons.duplicate()
	if run.engine.get("build", "") != "release":
		reasons.append("this is not a release build")
	if run.vsync_on == run.off_screen:
		reasons.append(VSYNC_WAS_ON if run.vsync_on else VSYNC_WAS_OFF)
	if run.options.empty:
		reasons.append("nothing was drawn")
	if run.options.lamp:
		reasons.append("the lamp of the player was lit")
	if run.residents < FrameLimits.FULL_RESIDENTS:
		reasons.append("only %d residents lived in the hall instead of %d" % [run.residents, FrameLimits.FULL_RESIDENTS])
	if run.options.by_zone():
		reasons.append_array(FrameZones.invalid_reasons(run))
	elif run.options.seconds < FrameLimits.FULL_SECONDS:
		reasons.append("only %s s were measured instead of %s" % [
			run.options.seconds, FrameLimits.FULL_SECONDS
		])
	if run.options.warmup_seconds < FrameLimits.FULL_WARMUP_SECONDS:
		reasons.append("the warm-up took %s s instead of %s" % [
			run.options.warmup_seconds, FrameLimits.FULL_WARMUP_SECONDS
		])
	if run.options.viewpoint != FrameOptions.TOUR:
		reasons.append("only the viewpoint %s was measured" % _viewpoint_setting(run))
	elif viewpoints.size() < run.viewpoint_names.size():
		reasons.append("only %d of %d viewpoints have frames" % [
			viewpoints.size(), run.viewpoint_names.size()
		])
	if run.water.is_empty():
		reasons.append("the water moved, or its state is not known")
	elif not run.options.by_zone() and run.water != FrameLimits.FULL_WATER:
		reasons.append("the water state was \"%s\" instead of \"%s\"" % [
			run.water, FrameLimits.FULL_WATER
		])
	var renderer: String = run.engine.get("renderer", "")
	var project_renderer: String = run.engine.get("project_renderer", "")
	if renderer.is_empty() or renderer != project_renderer:
		reasons.append("the renderer was \"%s\", but the project is set to \"%s\"" % [
			renderer, project_renderer
		])
	var chip: String = run.machine.get("chip", "")
	if not FrameLimits.knows_chip(chip):
		reasons.append("the Roadmap has no graphics limit for the chip \"%s\"" % chip)
	if run.engine.get("driver", "") != "metal":
		reasons.append("the driver is not Metal, so this is only a cross-check")
	var unusable: String = _why_unusable(run)
	if not unusable.is_empty():
		reasons.append(unusable)
	return reasons


static func _warnings(
	run: Run, verdicts: Dictionary, viewpoints: Array[Dictionary]
) -> PackedStringArray:
	var warnings: PackedStringArray = run.warnings.duplicate()
	warnings.append_array(run.options.warnings)
	if run.machine_busy:
		warnings.append("other programs were busy, so the times may be too high")
	if run.machine.get("low_power_mode", false):
		warnings.append("low power mode is on, so the times may be too high")
	if not run.off_screen and not run.vsync_on and not run.gpu_missing_reason.is_empty():
		warnings.append("no GPU time in the window: " + run.gpu_missing_reason)
	var others_share: float = run.gpu_use.get("others_share", 0.0)
	if others_share > FrameLimits.OTHERS_ON_GPU_SHARE:
		warnings.append(
			"other programs used %s %% of the GPU during the run, so the times may be too high"
			% in_percent(others_share)
		)
	for viewpoint: Dictionary in viewpoints:
		# The table of the zones has a column for this.
		if run.options.by_zone():
			break
		var busy_share: float = viewpoint["budget_ms"]["graphics"]["busy_share"]
		if verdicts["graphics"]["pass"] != null and busy_share < FrameLimits.GPU_BUSY_SHARE:
			warnings.append(
				"%s: the GPU was busy only %s %% of the time, so its time may be too high" % [
					viewpoint["name"], in_percent(busy_share)
				]
			)
	# The average of a tour can hide a viewpoint that is over the limit.
	for viewpoint: Dictionary in viewpoints:
		var values: Dictionary = {"late_pictures": viewpoint["on_screen"].get("late_percent", NAN)}
		for part: String in LIMITED_PARTS:
			values[part] = viewpoint["budget_ms"][part]["average"]
		for key: String in values:
			if verdicts.has(key) and verdicts[key]["pass"] != null and values[key] > verdicts[key]["limit"]:
				warnings.append("%s: %s is %.2f %s, above %s" % [
					viewpoint["name"], key, values[key], verdicts[key]["unit"], verdicts[key]["limit"]
				])
	return warnings


static func _viewpoints(run: Run) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for index: int in run.viewpoint_names.size():
		var frames: PackedFloat64Array = run.samples.frame_ms(index)
		if frames.is_empty():
			continue
		result.append({
			"name": run.viewpoint_names[index],
			"frames": frames.size(),
			"frame_time_ms": FrameStats.summary(frames),
			"budget_ms": _budget(run, index),
			"on_screen": run.on_screen_at.get(index, {}),
			"draw_calls": _average_and_max(run.samples, run.samples.draw_calls, index),
			"primitives": _average_and_max(run.samples, run.samples.primitives, index),
			"gpu_use": run.gpu_use_at.get(index, {}),
		})
		if run.options.by_zone():
			var stop: FrameStop = run.stops[index]
			result[-1].merge({"zone": stop.zone, "water": stop.water, "seconds": stop.seconds})
			result[-1]["pipelines"] = _sum(run.samples.column_values(run.samples.pipelines, index))
	return result


static func _sum(values: PackedFloat64Array) -> int:
	var total: float = 0.0
	for value: float in values:
		total += value
	return roundi(total)


## Without vertical sync, cheap viewpoints have more frames and would pull the averages down.
## The median gets the same weights, so that it can be compared with the average.
static func _weigh_viewpoints_equally(budget: Dictionary, viewpoints: Array[Dictionary]) -> void:
	for part: String in budget:
		for key: String in budget[part]:
			if not key.begins_with("average") and key != "median":
				continue
			var values: PackedFloat64Array = []
			for viewpoint: Dictionary in viewpoints:
				values.append(viewpoint["budget_ms"][part][key])
			budget[part][key] = FrameStats.average(values)


static func _budget(run: Run, viewpoint: int) -> Dictionary:
	var samples: FrameSamples = run.samples
	var span: Dictionary = _spread(samples.known_gpu_span_ms(viewpoint))
	span["busy_share"] = samples.gpu_busy_share(viewpoint)
	var added: Dictionary = _spread(samples.known_gpu_added_ms(viewpoint))
	var no_span: Dictionary = _spread([])
	no_span["busy_share"] = NAN
	return {
		"graphics": span if run.off_screen else no_span,
		"graphics_added": added if run.off_screen else _spread([]),
		"graphics_in_window": no_span if run.off_screen else span,
		"graphics_in_window_added": _spread([]) if run.off_screen else added,
		"crowd": samples.crowd(run.ticks_per_second, viewpoint),
		"physics_navigation": samples.physics_navigation(run.ticks_per_second, viewpoint),
		"other_logic": samples.other_logic(run.ticks_per_second, viewpoint),
		"render_cpu": _spread(samples.float_column(samples.render_cpu_ms, viewpoint)),
		"main_thread_draw": _spread(samples.column_ms(samples.draw_usec, viewpoint)),
		"rest_of_frame": _spread(samples.rest_ms(viewpoint)),
		"recorder": _spread(samples.column_ms(samples.recorder_usec, viewpoint)),
	}


static func _spread(values: PackedFloat64Array) -> Dictionary:
	return {
		"average": FrameStats.average(values),
		"median": FrameStats.median(values),
		"p99": FrameStats.percentile(values, 99.0),
		"max": FrameStats.percentile(values, 100.0),
	}


static func _average_and_max(
	samples: FrameSamples, column: PackedInt32Array, viewpoint: int
) -> Dictionary:
	var values: PackedFloat64Array = samples.column_values(column, viewpoint)
	return {
		"average": FrameStats.average(values),
		"max": FrameStats.percentile(values, 100.0),
	}


static func _viewpoint_setting(run: Run) -> String:
	var index: int = run.options.viewpoint - 1
	if run.options.viewpoint == FrameOptions.TOUR or index >= run.viewpoint_names.size():
		return "tour"
	return run.viewpoint_names[index]


static func _larger(first: float, second: float) -> float:
	if not is_finite(first):
		return second
	return maxf(first, second) if is_finite(second) else first


## One line of the table. What `values` does not hold becomes "-". Without a verdict the line
## has no limit. `remark` follows the verdict.
static func _part_row(
	title: String, values: Dictionary, verdict: Dictionary, remark: String = ""
) -> String:
	var columns: Array[String] = []
	for key: String in ["average", "median", "p99", "max"]:
		columns.append(in_digits(values.get(key)))
	columns.append(str(verdict["limit"]) if verdict.has("limit") else "")
	var marks: PackedStringArray = []
	if verdict.has("limit"):
		marks.append(
			"not measured" if verdict["pass"] == null else "ok" if verdict["pass"] else "MISSED"
		)
	if not remark.is_empty():
		marks.append(remark)
	return _row(title, columns, ", ".join(marks))


static func _row(title: String, columns: Array[String], mark: String) -> String:
	return ("%-22s %9s %9s %9s %9s %8s  %s" % ([title] + columns + [mark])).rstrip(" ")


static func in_digits(value: Variant, decimals: int = 2) -> String:
	if value == null:
		return "-"
	return String.num(float(value), decimals).pad_decimals(decimals)


## Rounded down, so that a share below a limit never looks as if it reached it.
static func in_percent(share: Variant) -> String:
	return "-" if share == null or is_nan(share) else str(floori(float(share) * 100.0))


## JSON has no NAN, so what was not measured becomes null.
static func _for_json(value: Variant) -> Variant:
	if value is float:
		return snappedf(value, 0.0001) if is_finite(value) else null
	if value is Dictionary:
		var entries: Dictionary = {}
		for key: Variant in value:
			entries[key] = _for_json(value[key])
		return entries
	if value is Array or value is PackedStringArray:
		var items: Array = []
		for item: Variant in value:
			items.append(_for_json(item))
		return items
	return value
