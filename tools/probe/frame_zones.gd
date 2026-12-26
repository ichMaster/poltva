class_name FrameZones
extends RefCounted
## The part of FrameReport about a measurement of the whole level (criterion 5.4): the verdict on
## each zone in each state of the water, the lines about them for the terminal, and the longest
## frames of a walk with the places where they happened.
##
## A zone keeps the limits if at each of its viewpoints at most 1 % of the pictures are late, and
## if its graphics, as the average over its viewpoints, are within their limit. A walk judges only
## the late pictures.
##
## A time of the graphics above the limit is not a miss but not measured if the run itself shows
## that something else made it that long: pauses of the GPU, or other programs that use it.

const CRITERION: String = "5.4"
const PART_NAMES: Dictionary[String, String] = {
	"late_pictures": "late pictures", "graphics": "graphics",
}
const LONGEST_FRAMES: int = 10
## The use of the GPU by others is known every half second, so it is asked for this long around a
## long frame.
const AROUND_S: float = 0.5
## The worst first.
enum { MISSED, NOT_MEASURED, KEPT }


## One entry for each zone in each state of the water, in the order of the zones. The last two say
## why nothing of that kind can be judged in this run, or are empty.
static func judge(
	run: FrameReport.Run, viewpoints: Array[Dictionary], why_not_late: String, why_not_graphics: String
) -> Array[Dictionary]:
	var parts: Dictionary[String, Array] = {}
	for number: int in FrameOptions.ALL_ZONES:
		for viewpoint: Dictionary in viewpoints:
			if viewpoint["zone"] == number:
				parts.get_or_add(FrameStop.zone_name(number, viewpoint["water"]), []).append(viewpoint)
	var zones: Array[Dictionary] = []
	for zone_name: String in parts:
		var own: Array[Dictionary] = []
		own.assign(parts[zone_name])
		var zone: Dictionary = {
			"name": zone_name,
			"zone": own[0]["zone"],
			"water": own[0]["water"],
			"viewpoints": own.map(func(viewpoint: Dictionary) -> String: return viewpoint["name"]),
			"budget_ms": _average_budget(own),
			"gpu_use": _average_gpu_use(own),
		}
		zone["verdicts"] = {"late_pictures": _judge_late(own, why_not_late)}
		if not run.options.walk:
			zone["verdicts"]["graphics"] = _judge_graphics(run, zone, why_not_graphics)
		zones.append(zone)
	return zones


## The verdict on the whole level: that of the worst zone, whose name it holds.
static func worst(zones: Array[Dictionary], part: String) -> Dictionary:
	var found: Dictionary = {}
	for zone: Dictionary in zones:
		var verdict: Dictionary = zone["verdicts"][part]
		if found.is_empty() or _is_worse(verdict, found):
			found = verdict.duplicate()
			found["zone"] = zone["name"]
	if found.is_empty():
		return FrameLimits.verdict(CRITERION, 0.0, "", NAN, "no frames were recorded")
	return found


## What makes a run differ from the measurement of the whole level.
static func invalid_reasons(run: FrameReport.Run) -> PackedStringArray:
	var reasons: PackedStringArray = []
	var options: FrameOptions = run.options
	if not options.has_all_zones():
		reasons.append("only a part of the zones was measured: %s" % ", ".join(Array(options.zones).map(str)))
	if not options.walk and options.seconds < FrameLimits.FULL_SECONDS_IN_ZONES:
		reasons.append("each viewpoint was measured for only %s s instead of %s" % [
			options.seconds, FrameLimits.FULL_SECONDS_IN_ZONES
		])
	for index: int in run.stops.size():
		var stood: String = run.water_at.get(index, "")
		if stood != run.stops[index].water:
			reasons.append("%s: the water was at \"%s\"" % [
				run.stops[index].name, stood if not stood.is_empty() else "unknown"
			])
	return reasons


## The frames of a walk that took the longest, and where the camera was.
static func longest_frames(run: FrameReport.Run) -> Array[Dictionary]:
	var samples: FrameSamples = run.samples
	var rows: Array[Vector2i] = []
	var leg_starts: Dictionary[int, float] = {}
	for row: int in samples.count:
		var leg: int = samples.viewpoint[row]
		if leg == FrameSamples.SETTLING:
			continue
		if not leg_starts.has(leg):
			leg_starts[leg] = samples.start_unix_s[row]
		rows.append(Vector2i(samples.frame_usec[row], row))
	rows.sort()
	rows.reverse()
	var frames: Array[Dictionary] = []
	for found: Vector2i in rows.slice(0, LONGEST_FRAMES):
		var row: int = found.y
		var stop: FrameStop = run.stops[samples.viewpoint[row]]
		var after_s: float = samples.start_unix_s[row] - leg_starts[samples.viewpoint[row]]
		var place: Vector3 = stop.way.place_at(after_s) if stop.way != null else Vector3.INF
		frames.append({
			"ms": found.x / 1000.0,
			"name": stop.name,
			"seconds_after_the_leg_began": after_s,
			"place": [place.x, place.y, place.z],
			"logic_ms": (
				samples.process_usec[row] + samples.tick_scripts_usec[row]
				+ samples.tick_servers_usec[row] + samples.navigation_usec[row]
			) / 1000.0,
			"draw_ms": samples.draw_usec[row] / 1000.0,
			"pipelines": samples.pipelines[row],
			"others_share": run.gpu_use_log.between(
				samples.start_unix_s[row] - AROUND_S,
				samples.start_unix_s[row] + found.x / 1e6 + AROUND_S, 1
			).get("others_share", NAN),
		})
	return frames


## Lines for the terminal: each zone with its verdict, and its viewpoints below it.
static func lines(result: Dictionary) -> PackedStringArray:
	var rows: PackedStringArray = [_row([
		"", "GPU, ms", "median", "own", "others, %", "busy, %", "late, %", "longest", "crowd", "physics",
		"logic", "draw calls", "primitives",
	])]
	for zone: Dictionary in result["zones"]:
		var budget: Dictionary = zone["budget_ms"]
		rows.append(_row([
			zone["name"], FrameReport.in_digits(budget["graphics"]["average"]),
			FrameReport.in_digits(budget["graphics"]["median"]),
			FrameReport.in_digits(zone["gpu_use"].get("own_ms_per_frame")),
			FrameReport.in_percent(zone["gpu_use"].get("others_share")),
			FrameReport.in_percent(budget["graphics"]["busy_share"]),
			FrameReport.in_digits(zone["verdicts"]["late_pictures"]["value"]), "",
			FrameReport.in_digits(budget["crowd"]["average"]),
			FrameReport.in_digits(budget["physics_navigation"]["average"]),
			FrameReport.in_digits(budget["other_logic"]["average"]), "", "",
		], _mark(zone)))
		for viewpoint: Dictionary in _viewpoints_of(zone, result):
			budget = viewpoint["budget_ms"]
			var shown: Dictionary = viewpoint["on_screen"]
			rows.append(_row([
				"  " + String(viewpoint["name"]).get_slice(",", 0),
				FrameReport.in_digits(budget["graphics"]["average"]),
				FrameReport.in_digits(budget["graphics"]["median"]),
				FrameReport.in_digits(viewpoint["gpu_use"].get("own_ms_per_frame")),
				FrameReport.in_percent(viewpoint["gpu_use"].get("others_share")),
				FrameReport.in_percent(budget["graphics"]["busy_share"]),
				FrameReport.in_digits(shown.get("late_percent")), FrameReport.in_digits(shown.get("longest_ms"), 1),
				FrameReport.in_digits(budget["crowd"]["average"]),
				FrameReport.in_digits(budget["physics_navigation"]["average"]),
				FrameReport.in_digits(budget["other_logic"]["average"]),
				FrameReport.in_digits(viewpoint["draw_calls"]["max"], 0),
				FrameReport.in_digits(viewpoint["primitives"]["max"], 0),
			]))
	rows.append(
		"GPU: from start to end, which is judged. Own: the time it worked for this app per frame, without"
		+ " the time for others in between. Longest: ms that a picture stayed"
	)
	return rows


## Lines for the terminal about a walk.
static func walk_lines(result: Dictionary) -> PackedStringArray:
	var rows: PackedStringArray = [_row([
		"", "seconds", "pictures", "late", "others, %", "busy, %", "late, %", "longest", "crowd", "physics",
		"logic", "draw calls", "pipelines",
	])]
	for zone: Dictionary in result["zones"]:
		for leg: Dictionary in _viewpoints_of(zone, result):
			var budget: Dictionary = leg["budget_ms"]
			var shown: Dictionary = leg["on_screen"]
			rows.append(_row([
				leg["name"], FrameReport.in_digits(leg["seconds"], 1),
				FrameReport.in_digits(shown.get("pictures"), 0), FrameReport.in_digits(shown.get("late"), 0),
				FrameReport.in_percent(leg["gpu_use"].get("others_share")),
				FrameReport.in_percent(budget["graphics_in_window"]["busy_share"]),
				FrameReport.in_digits(shown.get("late_percent")), FrameReport.in_digits(shown.get("longest_ms"), 1),
				FrameReport.in_digits(budget["crowd"]["average"]),
				FrameReport.in_digits(budget["physics_navigation"]["average"]),
				FrameReport.in_digits(budget["other_logic"]["average"]),
				FrameReport.in_digits(leg["draw_calls"]["max"], 0), FrameReport.in_digits(leg["pipelines"], 0),
			], _mark(zone)))
	rows.append(
		("Limit: %s %% late pictures in each zone. Longest: ms that a picture stayed. Pipelines: shaders"
		+ " that the engine made ready for the GPU on the way, after %d before it") % [
			FrameLimits.LATE_PICTURES_PERCENT, result["pipelines_at_start"]
		]
	)
	rows.append(
		"The longest frames, x y z in metres. Drawing includes waiting for the screen. Others: the share"
		+ " of the GPU that other programs used at that moment"
	)
	for frame: Dictionary in result["longest_frames"]:
		var place: Array = frame["place"]
		rows.append((
			"  %7s ms  %-18s %5s s at (%s, %s, %s)  logic %s ms, drawing %s ms, %d pipelines,"
			+ " others %s %%"
		) % [
			FrameReport.in_digits(frame["ms"], 1), frame["name"],
			FrameReport.in_digits(frame["seconds_after_the_leg_began"], 1),
			FrameReport.in_digits(place[0], 1), FrameReport.in_digits(place[1], 1),
			FrameReport.in_digits(place[2], 1), FrameReport.in_digits(frame["logic_ms"], 1),
			FrameReport.in_digits(frame["draw_ms"], 1), frame["pipelines"],
			FrameReport.in_percent(frame["others_share"]),
		])
	return rows


## `otherwise` is what the verdicts say together. It names the zones that miss a limit.
static func conclusion(result: Dictionary, otherwise: String) -> String:
	var missed: PackedStringArray = []
	for zone: Dictionary in result["zones"]:
		var parts: PackedStringArray = _parts_with(zone, false)
		if not parts.is_empty():
			missed.append("%s (%s)" % [zone["name"], ", ".join(parts)])
	if missed.is_empty():
		var passed: bool = FrameLimits.exit_code(result["verdicts"]) == FrameLimits.EXIT_PASSED
		return otherwise + (" in every zone that was measured" if passed else "")
	return "a limit is missed in " + "; ".join(missed)


static func _judge_late(viewpoints: Array[Dictionary], why_not: String) -> Dictionary:
	return FrameLimits.verdict(
		CRITERION, FrameLimits.LATE_PICTURES_PERCENT, "%",
		FrameReport.worst_late_percent(viewpoints) if why_not.is_empty() else NAN,
		why_not if not why_not.is_empty() else FrameReport.NO_TIMES_OF_PICTURES
	)


## Pauses of the GPU make its times longer and never shorter. A zone that is cheap to draw has
## them although nothing is wrong, so they matter only for a time above the limit.
static func _judge_graphics(run: FrameReport.Run, zone: Dictionary, why_not: String) -> Dictionary:
	var graphics: Dictionary = zone["budget_ms"]["graphics"]
	var limit: float = FrameLimits.graphics_ms(run.machine.get("chip", ""))
	var reason: String = why_not
	if reason.is_empty() and not graphics["average"] > 0.0:
		reason = "%s: no GPU times" % zone["name"]
	elif reason.is_empty() and graphics["average"] > limit:
		reason = _why_time_is_too_high(zone, limit)
	return FrameLimits.verdict(
		CRITERION, limit, "ms", graphics["average"] if reason.is_empty() else NAN, reason
	)


## A time above the limit that this run cannot prove, or an empty string.
static func _why_time_is_too_high(zone: Dictionary, limit: float) -> String:
	var graphics: Dictionary = zone["budget_ms"]["graphics"]
	if graphics["busy_share"] < FrameLimits.GPU_BUSY_SHARE:
		return (
			"%s: %.2f ms, but the GPU was busy only %s %% of the time, so its clock was not at full speed"
		) % [
			zone["name"], graphics["average"], FrameReport.in_percent(graphics["busy_share"])
		]
	var use: Dictionary = zone["gpu_use"]
	if use.get("others_share", 0.0) > FrameLimits.OTHERS_ON_GPU_SHARE and use["own_ms_per_frame"] <= limit:
		return (
			"%s: %.2f ms, but the GPU worked %s %% of the time for other programs and only %.2f ms per"
			+ " frame for this app"
		) % [
			zone["name"], graphics["average"], FrameReport.in_percent(use["others_share"]),
			use["own_ms_per_frame"]
		]
	return ""


## Empty if it is not known for one of the viewpoints.
static func _average_gpu_use(viewpoints: Array[Dictionary]) -> Dictionary:
	var use: Dictionary = {}
	for key: String in ["own_ms_per_frame", "own_share", "others_share"]:
		var values: PackedFloat64Array = []
		for viewpoint: Dictionary in viewpoints:
			if viewpoint["gpu_use"].is_empty():
				return {}
			values.append(viewpoint["gpu_use"][key])
		use[key] = FrameStats.average(values)
	return use


## The averages, the medians and the busy shares of several viewpoints, each with equal weight.
static func _average_budget(viewpoints: Array[Dictionary]) -> Dictionary:
	var budget: Dictionary = {}
	for part: String in viewpoints[0]["budget_ms"]:
		budget[part] = {}
		for key: String in ["average", "median", "busy_share"]:
			var values: PackedFloat64Array = []
			for viewpoint: Dictionary in viewpoints:
				values.append(viewpoint["budget_ms"][part].get(key, NAN))
			if viewpoints[0]["budget_ms"][part].has(key):
				budget[part][key] = FrameStats.average(values)
	return budget


static func _is_worse(verdict: Dictionary, than: Dictionary) -> bool:
	if _rank(verdict) != _rank(than):
		return _rank(verdict) < _rank(than)
	return verdict["value"] != null and verdict["value"] > than["value"]


static func _rank(verdict: Dictionary) -> int:
	if verdict["pass"] == null:
		return NOT_MEASURED
	return KEPT if verdict["pass"] else MISSED


## The names of the parts of a zone that have this verdict.
static func _parts_with(zone: Dictionary, passed: Variant) -> PackedStringArray:
	var names: PackedStringArray = []
	for part: String in zone["verdicts"]:
		if zone["verdicts"][part]["pass"] == passed:
			names.append(PART_NAMES[part])
	return names


static func _mark(zone: Dictionary) -> String:
	var missed: PackedStringArray = _parts_with(zone, false)
	if not missed.is_empty():
		return "MISSED: " + ", ".join(missed)
	var open: PackedStringArray = _parts_with(zone, null)
	return "ok" if open.is_empty() else "not measured: " + ", ".join(open)


static func _viewpoints_of(zone: Dictionary, result: Dictionary) -> Array:
	var names: Array = zone["viewpoints"]
	return (result["viewpoints"] as Array).filter(
		func(viewpoint: Dictionary) -> bool: return viewpoint["name"] in names
	)


static func _row(columns: Array, mark: String = "") -> String:
	var row: String = "%-28s %8s %8s %8s %9s %8s %8s %8s %6s %8s %6s %10s %11s  %s" % (columns + [mark])
	return row.strip_edges(false, true)
