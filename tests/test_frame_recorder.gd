extends GutTest
## The tool that decides whether the game is fast enough: criteria 0.2, 0.3 and 0.5 for the hall,
## and 5.4 for all zones. Without a window nothing is drawn, so these tests give it recordings with
## known content.

const RECORDER: PackedScene = preload("res://tools/probe/frame_recorder.tscn")
const LIGHT_GRID: PackedScene = preload("res://level/light_grid.tscn")
const LEVEL: PackedScene = preload("res://level/dry_ford.tscn")
## The solid ground and walls of the level.
const SOLID: int = 1
const TICKS_PER_SECOND: float = 60.0
const VIEWPOINTS: int = 5


## The two runs of one measurement.
class Runs:
	var window: FrameReport.Run
	var graphics: FrameReport.Run

	## As tools/measure.sh gets it: the run in the window comes back from its file.
	func result() -> Dictionary:
		var first: Dictionary = JSON.parse_string(JSON.stringify(FrameReport.build(window)))
		return FrameReport.combine(first, FrameReport.build(graphics))


# Averages and percentiles

func test_statistics_of_known_data() -> void:
	var values: PackedFloat64Array = []
	for number: int in range(100, 0, -1):
		values.append(number)
	assert_almost_eq(FrameStats.average(values), 50.5, 0.0001)
	assert_almost_eq(FrameStats.median(values), 50.5, 0.0001)
	assert_eq(FrameStats.percentile(values, 95.0), 95.0)
	assert_eq(FrameStats.percentile(values, 99.0), 99.0)
	assert_eq(FrameStats.percentile(values, 100.0), 100.0)
	assert_eq(values[0], 100.0, "the data keeps its order")
	var summary: Dictionary = FrameStats.summary(values)
	assert_eq([summary["p95"], summary["p99"], summary["max"]], [95.0, 99.0, 100.0])


func test_a_percentile_never_hides_one_slow_frame_in_fifty() -> void:
	var values: PackedFloat64Array = []
	values.resize(50)
	values.fill(4.0)
	values[20] = 30.0
	assert_eq(FrameStats.percentile(values, 99.0), 30.0)
	assert_eq(FrameStats.median(values), 4.0)


func test_statistics_of_nothing_are_not_zero() -> void:
	assert_true(is_nan(FrameStats.average([])))
	assert_true(is_nan(FrameStats.median([])))
	assert_true(is_nan(FrameStats.percentile([], 99.0)))
	assert_true(is_nan(FrameStats.summary([])["p99"]))


# Command line

func test_no_measure_argument_means_nothing_to_do() -> void:
	assert_null(FrameOptions.parse([], VIEWPOINTS))
	assert_null(FrameOptions.parse(["--capture=/tmp/shots", "--other"], VIEWPOINTS))
	assert_null(FrameOptions.parse(["--measure-seconds=10"], VIEWPOINTS))


func test_defaults_are_the_measurement_of_the_roadmap() -> void:
	var options: FrameOptions = FrameOptions.parse(["--measure=/tmp/a.json"], VIEWPOINTS)
	assert_eq(options.error, "")
	assert_eq(options.output_path, "/tmp/a.json")
	assert_eq(options.seconds, 60.0)
	assert_eq(options.warmup_seconds, 5.0)
	assert_eq(options.viewpoint, FrameOptions.TOUR)
	assert_false(options.vsync)
	assert_false(options.empty)
	assert_false(options.lamp)
	assert_false(options.first_start)
	assert_eq(options.water, "", "the water stays as it is")
	assert_true(is_nan(options.launched_unix_s))
	assert_false(options.by_zone() or options.walk, "the tour of the hall")


func test_all_arguments_are_read_and_foreign_ones_ignored() -> void:
	var options: FrameOptions = FrameOptions.parse([
		"--capture=/tmp/shots", "--measure=/tmp/a b=c.json", "--measure-seconds=12.5",
		"--measure-warmup=0", "--measure-viewpoint=5", "--measure-water=surge",
		"--measure-shown-log=/tmp/a.shown",
		"--measure-vsync=1", "--measure-launched=1780000000.25", "verbose",
		"--measure-window=/tmp/a b=c.window.json", "--measure-first-start=1",
		"--measure-invalid=an old build", "--measure-warning=a busy GPU", "--measure-empty=1",
		"--measure-lamp=1", "--measure-gpu-use-log=/tmp/a.use",
	], VIEWPOINTS)
	assert_eq(options.error, "")
	assert_eq(options.output_path, "/tmp/a b=c.json")
	assert_eq(options.seconds, 12.5)
	assert_eq(options.warmup_seconds, 0.0)
	assert_eq(options.viewpoint, 5)
	assert_eq(options.water, "surge")
	assert_true(options.vsync)
	assert_true(options.empty)
	assert_true(options.lamp)
	assert_almost_eq(options.launched_unix_s, 1780000000.25, 0.001)
	assert_eq(options.window_result_path, "/tmp/a b=c.window.json")
	assert_eq(options.shown_log_path, "/tmp/a.shown")
	assert_eq(options.gpu_use_log_path, "/tmp/a.use")
	assert_true(options.first_start)
	assert_eq(options.invalid_reasons, PackedStringArray(["an old build"]))
	assert_eq(options.warnings, PackedStringArray(["a busy GPU"]))


func test_a_wrong_argument_is_an_error_and_not_a_default(argument: String = use_parameters([
	"--measure=relative.json", "--measure=", "--measure=user://a.json",
	"--measure-seconds=0", "--measure-seconds=-5", "--measure-seconds=ten", "--measure-seconds=nan",
	"--measure-warmup=-1", "--measure-viewpoint=0", "--measure-viewpoint=6",
	"--measure-viewpoint=first", "--measure-water=mud", "--measure-vsync=yes",
	"--measure-second=10", "--measure-vsync", "--measure-window=measure.window.json",
	"--measure-first-start=yes", "--measure-invalid=", "--measure-empty=yes", "--measure-lamp=yes",
	"--measure-zones=", "--measure-zones=8", "--measure-zones=0", "--measure-zones=5,x",
	"--measure-zones=5,", "--measure-walk=yes",
])) -> void:
	var options: FrameOptions = FrameOptions.parse(["--measure=/tmp/a.json", argument], VIEWPOINTS)
	assert_not_null(options)
	assert_ne(options.error, "", argument)


func test_the_zones_are_read(given: Array = use_parameters([
	[["--measure-zones=all"], [1, 2, 3, 4, 5, 6, 7], 10.0],
	[["--measure-zones=6,5"], [5, 6], 10.0],
	[["--measure-seconds=3", "--measure-zones=4"], [4], 3.0],
	[["--measure-zones=4", "--measure-seconds=3"], [4], 3.0],
	[["--measure-walk=1"], [1, 2, 3, 4, 5, 6, 7], NAN],
	[["--measure-walk=1", "--measure-zones=5,6"], [5, 6], NAN],
])) -> void:
	var options: FrameOptions = _options(given[0])
	assert_eq(options.error, "")
	assert_true(options.by_zone())
	assert_eq(Array(options.zones), given[1])
	assert_eq(options.has_all_zones(), given[1].size() == 7)
	assert_eq(options.walk, "--measure-walk=1" in given[0])
	if not options.walk:
		assert_eq(options.seconds, given[2], "for each viewpoint")


func test_options_that_contradict_each_other_are_an_error(more: Array = use_parameters([
	["--measure-zones=all", "--measure-viewpoint=2"], ["--measure-zones=5", "--measure-water=surge"],
	["--measure-walk=1", "--measure-seconds=60"], ["--measure-walk=1", "--measure-water=all"],
])) -> void:
	assert_ne(_options(more).error, "", str(more))


## Only what is refused before anything is started or removed.
func test_the_script_refuses_what_it_cannot_measure(refused: Array = use_parameters([
	["numbers from 1 to 7", "--zones", "8"], ["numbers from 1 to 7", "--zones", "5,x"],
	["viewpoints and water of their own", "--zones", "5", "--water", "surge"],
	["viewpoints and water of their own", "--walk", "--viewpoint", "2"],
	["viewpoints and water of their own", "--soak", "5", "--zones"],
	["time comes from the way", "--walk", "--seconds", "60"],
	["time comes from the way", "--frames", "--walk"],
])) -> void:
	var output: Array[String] = []
	var script: String = ProjectSettings.globalize_path("res://tools/measure.sh")
	var code: int = OS.execute("/bin/sh", PackedStringArray([script] + refused.slice(1)), output, true)
	assert_eq(code, 1, str(refused))
	assert_string_contains("".join(output), refused[0])


# Steps of a run

func test_a_tour_shares_the_whole_time_equally_and_settles_after_each_move() -> void:
	var phases: Array[FrameRecorder.Phase] = _plan(["--measure-seconds=60"])
	var counted: Dictionary[int, float] = {}
	var place: int = phases[0].viewpoint
	assert_eq(phases[0].kind, FrameRecorder.Phase.Kind.WARMUP)
	assert_eq(phases[0].seconds, 5.0)
	for phase: FrameRecorder.Phase in phases.slice(1):
		if phase.kind == FrameRecorder.Phase.Kind.COUNT:
			assert_eq(phase.viewpoint, place, "counts only where the camera has settled")
			counted[phase.viewpoint] = counted.get(phase.viewpoint, 0.0) + phase.seconds
		elif phase.kind == FrameRecorder.Phase.Kind.SETTLE:
			assert_gt(phase.seconds, 0.0)
			place = phase.viewpoint
	assert_eq(counted.size(), VIEWPOINTS)
	for viewpoint: int in counted:
		assert_almost_eq(counted[viewpoint], 12.0, 0.001)


func test_one_viewpoint_gets_the_whole_time() -> void:
	var phases: Array[FrameRecorder.Phase] = _plan(["--measure-viewpoint=3"])
	assert_eq(phases[1].kind, FrameRecorder.Phase.Kind.COUNT)
	assert_eq(phases[1].viewpoint, 2, "counted from zero")
	assert_eq(phases[1].seconds, 60.0)


func test_a_soak_run_shows_every_viewpoint_during_every_change_of_the_water() -> void:
	var phases: Array[FrameRecorder.Phase] = _plan(
		["--measure-water=all", "--measure-seconds=300", "--measure-vsync=1"]
	)
	var changes: Dictionary[Vector2i, Dictionary] = {}
	var change: Vector2i = Vector2i(WaterSystem.State.WORKING, WaterSystem.State.WORKING)
	var counted: float = 0.0
	for phase: FrameRecorder.Phase in phases:
		if phase.water != FrameRecorder.NO_CHANGE:
			change = Vector2i(change.y, phase.water)
			changes[change] = {}
		if phase.kind == FrameRecorder.Phase.Kind.COUNT:
			changes[change][phase.viewpoint] = true
			counted += phase.seconds
	assert_eq(changes.size(), 6, "every change between two states")
	for seen: Vector2i in changes:
		assert_ne(seen.x, seen.y)
		assert_eq(changes[seen].size(), VIEWPOINTS)
	assert_almost_eq(counted, 300.0, 0.001)


# Steps of a run through the zones

func test_every_zone_is_measured_with_the_water_that_a_player_finds_there() -> void:
	var states: Dictionary[int, Array] = {}
	var names: Dictionary[String, bool] = {}
	for stop: FrameStop in _all_stops():
		names[stop.name] = true
		if stop.water not in states.get_or_add(stop.zone, []):
			states[stop.zone].append(stop.water)
		assert_eq(stop.lamp, stop.zone in [1, 5, 6], "%s: the dark zones are seen by her lamp" % stop.name)
		for viewpoint: Dictionary in HallLayout.zone_viewpoints():
			if stop.name.begins_with(viewpoint["name"]):
				assert_has(viewpoint["water"], stop.water, stop.name)
				assert_eq(stop.zone, int(viewpoint["zone"]), stop.name)
	assert_eq(names.size(), _all_stops().size(), "each has a name of its own")
	assert_eq(states.size(), 7)
	assert_eq(states[3], ["working", "surge"])
	assert_eq(states[5], ["drought"])
	assert_has(states[6], "surge")
	assert_eq(states[7], ["surge"])


func test_the_water_changes_and_the_camera_moves_outside_the_counted_time() -> void:
	var stops: Array[FrameStop] = _all_stops()
	var phases: Array[FrameRecorder.Phase] = FrameRecorder.plan_by_zone(stops, 5.0)
	assert_eq(phases[0].kind, FrameRecorder.Phase.Kind.WARMUP)
	var state: int = phases[0].water
	var place: int = phases[0].viewpoint
	var counted: Array[int] = []
	var length_s: float = 0.0
	for phase: FrameRecorder.Phase in phases:
		length_s += phase.seconds
		if phase.water != FrameRecorder.NO_CHANGE:
			state = phase.water
		if phase.kind == FrameRecorder.Phase.Kind.SETTLE:
			place = phase.viewpoint
			var changes: bool = phase.water != FrameRecorder.NO_CHANGE
			assert_gte(phase.seconds, 3.0 if changes else 1.0)
		elif phase.kind == FrameRecorder.Phase.Kind.COUNT:
			assert_eq(phase.water, FrameRecorder.NO_CHANGE)
			assert_eq(phase.viewpoint, place, "counts only where the camera has settled")
			assert_eq(state, FrameOptions.WATER_STATES[stops[place].water], stops[place].name)
			assert_gte(phase.seconds, 10.0)
			counted.append(phase.viewpoint)
	assert_eq(counted, Array(range(stops.size()), TYPE_INT, &"", null), "each of them once")
	assert_between(2.0 * length_s / 60.0, 6.0, 8.0, "minutes for both runs")


func test_some_zones_begin_in_their_own_water() -> void:
	var stops: Array[FrameStop] = FrameStop.in_zones([5, 6], 2.0)
	var phases: Array[FrameRecorder.Phase] = FrameRecorder.plan_by_zone(stops, 1.0)
	assert_eq(phases[0].water, WaterSystem.State.DROUGHT)
	for stop: FrameStop in stops:
		assert_has([5, 6], stop.zone)
		assert_eq(stop.seconds, 2.0)


func test_the_walk_runs_through_all_zones_without_a_jump() -> void:
	var stops: Array[FrameStop] = _all_legs()
	var zones: Dictionary[int, bool] = {}
	var length_s: float = 0.0
	var before: Transform3D = stops[0].view_at(0.0, -INF)
	for stop: FrameStop in stops:
		zones[stop.zone] = true
		length_s += stop.seconds
		for step: int in ceili(stop.seconds / FrameWay.STEP_S) + 1:
			var view: Transform3D = stop.view_at(step * FrameWay.STEP_S, -INF)
			var speed: float = view.origin.distance_to(before.origin) / FrameWay.STEP_S
			var turn: float = rad_to_deg((-view.basis.z).angle_to(-before.basis.z)) / FrameWay.STEP_S
			if speed > FrameWay.BALANCE.run_speed_m_s * 1.01 or turn > 400.0:
				fail_test("%s jumps at %.2v: %.1f m/s, %.0f degrees/s" % [stop.name, view.origin, speed, turn])
				return
			before = view
	assert_eq(zones.size(), 7)
	# The way of the story leads over the platform and the gangway into the lower rooms, and later back over them.
	assert_between(length_s / 60.0, 2.0, 3.5, "minutes")


func test_the_walk_pauses_only_where_the_water_changes() -> void:
	var stops: Array[FrameStop] = _all_legs()
	var pauses: Array[int] = []
	for phase: FrameRecorder.Phase in FrameRecorder.plan_by_zone(stops, 5.0):
		if phase.kind == FrameRecorder.Phase.Kind.SETTLE:
			assert_ne(phase.water, FrameRecorder.NO_CHANGE, stops[phase.viewpoint].name)
			assert_ne(stops[phase.viewpoint].water, stops[phase.viewpoint - 1].water)
			pauses.append(phase.viewpoint)
	assert_eq(pauses.size(), 2, "the drought and the great surge")


func test_a_part_of_the_walk_is_the_same_as_in_the_whole_one() -> void:
	var part: Array[FrameStop] = FrameStop.on_the_walk([4, 7])
	assert_eq(part.size(), 2)
	var whole: Array[FrameStop] = _all_legs().filter(
		func(stop: FrameStop) -> bool: return stop.zone in [4, 7]
	)
	for index: int in 2:
		assert_eq(part[index].view_at(1.0, -INF), whole[index].view_at(1.0, -INF))
	assert_false(part[1].goes_on_from(part[0]), "so the camera settles before the second leg")


func test_the_camera_looks_where_it_runs_and_keeps_its_direction_on_a_ladder() -> void:
	var way: FrameWay = FrameWay.along([Vector3.ZERO, Vector3(20.0, 0.0, 0.0), Vector3(20.0, 6.0, 0.0)])
	var run_s: float = 20.0 / FrameWay.BALANCE.run_speed_m_s
	assert_eq(way.place_at(0.0), Vector3.ZERO)
	assert_almost_eq(way.place_at(way.seconds()), Vector3(20.0, 6.0, 0.0), Vector3.ONE * 0.001)
	assert_almost_eq(
		way.seconds(), FrameWay.LOOK_ROUND_S + run_s + 6.0 / FrameWay.BALANCE.climb_speed_m_s, 0.05
	)
	for time_s: float in [FrameWay.LOOK_ROUND_S + 1.0, FrameWay.LOOK_ROUND_S + run_s + 2.0]:
		assert_almost_eq(-way.view_at(time_s).basis.z, Vector3.RIGHT, Vector3.ONE * 0.01)
	var seen: Vector3 = Vector3.ZERO
	for part: int in 8:
		seen += -way.view_at(FrameWay.LOOK_ROUND_S * part / 8.0).basis.z
	assert_lt(seen.length(), 4.0, "it looks round before it runs")


## The places of the legs come from the ways of LevelWalkTest. This finds what no longer fits when
## the level or the file changes.
func test_the_walk_goes_where_a_player_can_go() -> void:
	add_child_autofree(LEVEL.instantiate())
	await wait_physics_frames(2)
	var space: PhysicsDirectSpaceState3D = get_viewport().find_world_3d().direct_space_state
	for stop: FrameStop in _all_legs():
		var start: Vector3 = stop.way.place_at(0.0)
		assert_eq(Zone.number_at(get_tree(), start), stop.zone, "%s begins in it" % stop.name)
		var before: Vector3 = start
		var inside_s: float = 0.0
		for step: int in ceili(stop.seconds / 0.1):
			var place: Vector3 = stop.way.place_at(step * 0.1)
			inside_s += 0.1 if Zone.number_at(get_tree(), place) == stop.zone else 0.0
			var below: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
				place, place + Vector3.DOWN * 8.0, SOLID
			)
			if space.intersect_ray(below).is_empty() and place.y < 6.0:
				fail_test("%s: no ground below %.2v" % [stop.name, place])
			if not place.is_equal_approx(before):
				var wall: Dictionary = space.intersect_ray(
					PhysicsRayQueryParameters3D.create(before, place, SOLID)
				)
				# She or Ostap opens these doors, and here nobody does.
				var door: Node = (wall["collider"] as Node).owner if not wall.is_empty() else null
				if not wall.is_empty() and door is not OneWayDoor and door is not KeeperDoor:
					fail_test("%s: %s stands in the way at %.2v" % [
						stop.name, (wall["collider"] as Node).get_path(), place
					])
			before = place
		assert_gt(inside_s, 0.6 * stop.seconds, "%s lies mostly in it" % stop.name)


# Verdicts

func test_the_limits_are_those_of_the_documents() -> void:
	var budget: String = FileAccess.get_file_as_string("res://specification/Architecture.md")
	budget = budget.get_slice("## Performance budget", 1).get_slice("\n## ", 0)
	assert_string_contains(budget, "| Graphics | %d ms |" % FrameLimits.graphics_ms("Apple M1"))
	assert_string_contains(budget, "| Crowd and enemies | %s ms |" % FrameLimits.CROWD_MS)
	assert_string_contains(
		budget, "| Physics and navigation | %s ms |" % FrameLimits.PHYSICS_NAVIGATION_MS
	)
	assert_string_contains(budget, "| Other logic | %s ms |" % FrameLimits.OTHER_LOGIC_MS)
	var roadmap: String = FileAccess.get_file_as_string("res://specification/Roadmap.md")
	assert_string_contains(roadmap, "at most %d %% of the pictures" % roundi(FrameLimits.LATE_PICTURES_PERCENT))
	assert_string_contains(roadmap, "within %s ms instead" % FrameLimits.graphics_ms("Apple M1 Pro"))


func test_an_unknown_chip_gets_the_limit_of_the_target() -> void:
	assert_false(FrameLimits.knows_chip("Apple M9 Ultra"))
	assert_eq(FrameLimits.graphics_ms("Apple M9 Ultra"), 9.0)


func test_a_value_at_the_limit_passes_and_above_it_fails() -> void:
	assert_true(_passes(16.6, 16.6))
	assert_true(_passes(16.6, 16600 / 1000.0), "microseconds from the clock")
	assert_true(_passes(16.6, 16.599))
	assert_false(_passes(16.6, 16.601))
	assert_false(_passes(16.6, 16.60001), "rounding for the file does not help")
	assert_true(_passes(16.6, 0.0))


func test_a_missing_value_has_no_verdict() -> void:
	for value: float in [NAN, INF, -1.0]:
		var verdict: Dictionary = FrameLimits.verdict("0.2", 4.5, "ms", value, "no data")
		assert_null(verdict["pass"])
		assert_null(verdict["value"])
		assert_eq(verdict["reason"], "no data")


func test_exit_codes() -> void:
	var good: Dictionary = {"pass": true}
	var bad: Dictionary = {"pass": false}
	var missing: Dictionary = {"pass": null}
	assert_eq(FrameLimits.exit_code({"a": good, "b": good}), 0)
	assert_eq(FrameLimits.exit_code({"a": good, "b": bad}), 2)
	assert_eq(FrameLimits.exit_code({"a": good, "b": missing}), 1)
	assert_eq(FrameLimits.exit_code({"a": missing, "b": bad}), 2)
	assert_eq(FrameLimits.exit_code({"a": bad, "b": missing}), 2)
	assert_eq(FrameLimits.exit_code({}), 1)
	assert_false(FrameLimits.all_pass({"a": good, "b": missing}))
	assert_false(FrameLimits.all_pass({}))


# GPU times

func test_the_overlap_of_two_frames_counts_in_both_spans_and_once_in_the_added_time() -> void:
	# The second buffer starts while the first one still runs, as with a busy GPU.
	var times: FrameGpuTimes.PerFrame = _gpu_per_frame(
		"100.001 5.000 5.010\n100.011 5.002 5.020\n100.021 5.030 5.036\n", [100.0, 100.01, 100.02, 100.03]
	)
	assert_almost_eq(times.added_ms[0], 10.0, 0.001)
	assert_almost_eq(times.added_ms[1], 10.0, 0.001, "8 of its 18 ms were shared")
	assert_almost_eq(times.added_ms[2], 6.0, 0.001)
	assert_almost_eq(times.span_ms[0], 10.0, 0.001)
	assert_almost_eq(times.span_ms[1], 18.0, 0.001)
	assert_almost_eq(times.span_ms[2], 6.0, 0.001)


func test_a_frame_spans_from_its_first_buffer_to_the_end_of_its_last() -> void:
	var times: FrameGpuTimes.PerFrame = _gpu_per_frame(
		"100.001 5.000 5.001\n100.002 5.004 5.007\n", [100.0, 100.01, 100.02]
	)
	assert_almost_eq(times.added_ms[0], 4.0, 0.001, "without the pause between the two")
	assert_almost_eq(times.span_ms[0], 7.0, 0.001, "with it")
	assert_true(is_nan(times.added_ms[1]), "no buffer means unknown, not free")
	assert_true(is_nan(times.span_ms[1]))


func test_a_short_buffer_inside_a_long_one_does_not_shorten_the_frame() -> void:
	# As in a real recording: the last buffer to start is not the last to end.
	var times: FrameGpuTimes.PerFrame = _gpu_per_frame(
		"100.002 5.004 5.005\n100.001 5.000 5.007\n100.011 5.006 5.012\n", [100.0, 100.01, 100.02]
	)
	assert_almost_eq(times.span_ms[0], 7.0, 0.001)
	assert_almost_eq(times.added_ms[0], 7.0, 0.001)
	assert_almost_eq(times.span_ms[1], 6.0, 0.001)
	assert_almost_eq(times.added_ms[1], 5.0, 0.001)


func test_broken_lines_and_buffers_that_never_ran_are_left_out() -> void:
	var buffers: Array[PackedFloat64Array] = FrameGpuTimes.parse(
		"100.0 0.0 0.0\nnonsense\n100.0 5.0 5.001\n100.1 6.0 6.0"
	)
	assert_eq(buffers.size(), 1)
	assert_eq(FrameGpuTimes.parse("").size(), 0)


func test_a_recording_takes_both_times_of_its_own_frames() -> void:
	# Three frames of 10 ms. The buffers before and after them belong to nothing here.
	var samples: FrameSamples = FrameSamples.new()
	for index: int in 3:
		_add_frames(samples, 1, {
			"viewpoint": index - 1, "start_unix_s": 100.0 + index * 0.01, "frame_usec": 10000,
		})
	samples.read_gpu_log(
		"99.991 4.990 5.002\n100.001 5.000 5.010\n100.011 5.008 5.019\n100.0111 5.018 5.020\n"
		+ "100.021 5.019 5.030\n100.031 5.029 5.040\n"
	)
	var expected: Array[Vector2] = [Vector2(10.0, 8.0), Vector2(12.0, 10.0), Vector2(11.0, 10.0)]
	for row: int in 3:
		assert_almost_eq(samples.gpu_span_ms[row], expected[row].x, 0.001, "start to end")
		assert_almost_eq(samples.gpu_added_ms[row], expected[row].y, 0.001, "added")


# Costs from a recording

func test_settling_frames_are_left_out_of_every_result() -> void:
	var samples: FrameSamples = FrameSamples.new()
	_add_frames(samples, 50, {"viewpoint": 0, "frame_usec": 4000, "process_usec": 100})
	_add_frames(samples, 5, {
		"viewpoint": FrameSamples.SETTLING, "frame_usec": 90000, "process_usec": 50000,
		"gpu_span_ms": 80.0, "gpu_added_ms": 80.0,
	})
	_add_frames(samples, 50, {"viewpoint": 1, "frame_usec": 6000, "process_usec": 300})
	assert_eq(samples.frame_ms().size(), 100)
	assert_eq(FrameStats.percentile(samples.frame_ms(), 100.0), 6.0)
	assert_almost_eq(samples.other_logic(TICKS_PER_SECOND)["max"], 0.3, 0.0001)
	assert_almost_eq(samples.other_logic(TICKS_PER_SECOND)["average"], 0.2, 0.0001)
	assert_eq(FrameStats.percentile(samples.known_gpu_span_ms(), 100.0), 3.0)
	assert_eq(FrameStats.percentile(samples.known_gpu_added_ms(), 100.0), 3.0)
	assert_eq(samples.frame_ms(1).size(), 50)
	assert_eq(FrameStats.percentile(samples.settling_ms(), 100.0), 90.0, "but it is reported")


func test_physics_costs_the_same_at_any_frame_rate() -> void:
	# 1.2 ms per tick. At 240 fps one frame in four holds a tick, at 30 fps each holds two.
	var fast: FrameSamples = FrameSamples.new()
	for repeat: int in 25:
		_add_frames(fast, 3, {"ticks": 0})
		_add_frames(fast, 1, {"ticks": 1, "tick_servers_usec": 1200})
	var slow: FrameSamples = FrameSamples.new()
	_add_frames(slow, 50, {"ticks": 2, "tick_servers_usec": 2400})
	assert_almost_eq(fast.physics_navigation(TICKS_PER_SECOND)["average"], 1.2, 0.0001)
	assert_almost_eq(slow.physics_navigation(TICKS_PER_SECOND)["average"], 1.2, 0.0001)
	assert_almost_eq(fast.physics_navigation(120.0)["average"], 2.4, 0.0001, "two ticks in 1/60 s")
	assert_almost_eq(fast.physics_navigation(TICKS_PER_SECOND)["p99"], 1.2, 0.0001)


func test_a_crowd_that_runs_every_frame_is_not_other_logic() -> void:
	var samples: FrameSamples = FrameSamples.new()
	for index: int in 40:
		var crowd: int = 1000 + index % 2 * 10
		_add_frames(samples, 1, {
			"ticks": index % 2, "process_usec": crowd + 200, "tick_scripts_usec": index % 2 * 100,
			"crowd_in_frame_usec": crowd,
		})
	assert_almost_eq(samples.crowd(TICKS_PER_SECOND)["average"], 1.005, 0.0001)
	assert_almost_eq(samples.other_logic(TICKS_PER_SECOND)["average"], 0.3, 0.0001)


## Every second frame has a tick.
func test_the_enemies_and_the_characters_count_with_the_crowd() -> void:
	var samples: FrameSamples = FrameSamples.new()
	for index: int in 40:
		var crowd: int = 1000 + index % 2 * 10
		var ticks: int = index % 2
		_add_frames(samples, 1, {
			"ticks": ticks, "process_usec": crowd + 200, "tick_scripts_usec": ticks * 750,
			"crowd_in_frame_usec": crowd, "others_in_ticks_usec": ticks * 650,
		})
	assert_almost_eq(samples.crowd(TICKS_PER_SECOND)["average"], 1.655, 0.0001)
	assert_almost_eq(samples.other_logic(TICKS_PER_SECOND)["average"], 0.3, 0.0001)


func test_a_crowd_that_runs_in_physics_ticks_is_not_other_logic() -> void:
	var samples: FrameSamples = FrameSamples.new()
	for index: int in 40:
		var ticks: int = 1 if index % 4 == 0 else 0
		var crowd: int = 2000 + index
		_add_frames(samples, 1, {
			"ticks": ticks, "process_usec": 200, "tick_scripts_usec": (crowd + 300 + 100) * ticks,
			"crowd_in_ticks_usec": crowd * ticks, "others_in_ticks_usec": 300 * ticks,
		})
	assert_almost_eq(samples.crowd(TICKS_PER_SECOND)["average"], 2.318, 0.0001)
	assert_almost_eq(samples.other_logic(TICKS_PER_SECOND)["average"], 0.3, 0.0001)


## As in the game: people move in the ticks and choose their details in the frames. What they do in
## a tick has to go from the tick, however many frames there are to one tick.
func test_people_who_work_in_the_frames_and_in_the_ticks_are_not_other_logic() -> void:
	for frames_per_tick: int in [1, 2, 4]:
		var samples: FrameSamples = FrameSamples.new()
		for index: int in 40:
			var ticks: int = 1 if index % frames_per_tick == 0 else 0
			_add_frames(samples, 1, {
				"ticks": ticks, "process_usec": 20 + 80 + 150, "tick_scripts_usec": (300 + 200 + 90) * ticks,
				"crowd_in_frame_usec": 20, "crowd_in_ticks_usec": 300 * ticks,
				"others_in_frame_usec": 80, "others_in_ticks_usec": 200 * ticks,
			})
		var name: String = "%d frames to a tick" % frames_per_tick
		assert_almost_eq(samples.crowd(TICKS_PER_SECOND)["average"], 0.6, 0.0001, name)
		assert_almost_eq(samples.other_logic(TICKS_PER_SECOND)["average"], 0.24, 0.0001, name)


func test_a_recording_can_outgrow_its_arrays() -> void:
	var samples: FrameSamples = FrameSamples.new()
	samples.reserve(2)
	assert_false(samples.begin_row())
	samples.count = 2
	samples.frame_usec[1] = 7000
	assert_true(samples.begin_row())
	assert_gt(samples.capacity(), 2)
	assert_eq(samples.frame_usec[1], 7000)


func test_the_busy_share_compares_whole_times_and_skips_what_is_unknown() -> void:
	var samples: FrameSamples = FrameSamples.new()
	# Spans overlap, so a share made from them would be too high.
	_add_frames(samples, 10, {
		"viewpoint": 0, "frame_usec": 4000, "gpu_added_ms": 4.0, "gpu_span_ms": 4.7,
	})
	_add_frames(samples, 10, {
		"viewpoint": 1, "frame_usec": 8000, "gpu_added_ms": 2.0, "gpu_span_ms": 7.9,
	})
	_add_frames(samples, 1, {
		"viewpoint": 1, "frame_usec": 90000, "gpu_added_ms": NAN, "gpu_span_ms": NAN,
	})
	_add_frames(samples, 9, {"viewpoint": FrameSamples.SETTLING, "frame_usec": 90000})
	assert_almost_eq(samples.gpu_busy_share(), 0.5, 0.0001)
	assert_almost_eq(samples.gpu_busy_share(0), 1.0, 0.0001)
	assert_almost_eq(samples.gpu_busy_share(1), 0.25, 0.0001)
	assert_eq(samples.known_gpu_span_ms().size(), 20)
	assert_eq(samples.known_gpu_added_ms().size(), 20)
	assert_almost_eq(samples.known_gpu_share(), 20.0 / 21.0, 0.0001)
	assert_true(is_nan(FrameSamples.new().gpu_busy_share()))


# The whole result

func test_a_good_measurement_meets_the_criteria() -> void:
	var result: Dictionary = _good_runs().result()
	assert_eq(result["verdicts"].size(), 7)
	for key: String in result["verdicts"]:
		assert_eq(result["verdicts"][key]["pass"], true, key)
	assert_true(result["criteria_met"])
	assert_eq(FrameReport.exit_code(result), FrameLimits.EXIT_PASSED)
	assert_eq(result["warnings"], [])
	assert_eq(FrameReport.table(result).get_slice("\nResult: ", 1), "every limit is kept")


## The criterion of the Roadmap asks for thirty.
func test_a_hall_with_fewer_people_does_not_count() -> void:
	var runs: Runs = _good_runs()
	runs.window.residents = FrameLimits.FULL_RESIDENTS - 1
	var result: Dictionary = runs.result()
	assert_false(result["valid_for_criteria"])
	assert_string_contains(FrameReport.table(result), "only 29 residents lived in the hall instead of 30")


func test_missing_gpu_times_are_never_a_pass(gpu_ms: float = use_parameters([NAN, 0.0])) -> void:
	var runs: Runs = _good_runs()
	runs.graphics.samples.gpu_span_ms.fill(gpu_ms)
	runs.graphics.samples.gpu_added_ms.fill(gpu_ms)
	runs.graphics.gpu_missing_reason = "no GPU times"
	var result: Dictionary = runs.result()
	assert_null(result["verdicts"]["graphics"]["pass"])
	assert_false(result["passed"])
	assert_false(result["criteria_met"])
	assert_eq(FrameLimits.exit_code(result["verdicts"]), FrameLimits.EXIT_ERROR)
	assert_string_contains(FrameReport.table(result), "NOT MEASURED graphics: no GPU times")


func test_each_limit_is_applied_to_its_own_part() -> void:
	var runs: Runs = _good_runs()
	_set_gpu_ms(runs.graphics, 4.6)
	_assert_only_miss(runs, "graphics")
	runs.window.machine["chip"] = "Apple M1"
	runs.graphics.machine["chip"] = "Apple M1"
	assert_true(runs.result()["passed"], "4.6 ms are enough on an M1")
	runs = _good_runs()
	runs.window.samples.tick_servers_usec.fill(1501)
	_assert_only_miss(runs, "physics_navigation")
	runs = _good_runs()
	runs.window.samples.process_usec.fill(1000 + 601)
	_assert_only_miss(runs, "other_logic")
	runs = _good_runs()
	runs.window.samples.process_usec.fill(2501 + 100)
	runs.window.samples.crowd_in_frame_usec.fill(2501)
	_assert_only_miss(runs, "crowd")
	# The crowd takes 1 ms, and there is one tick per frame.
	runs = _good_runs()
	runs.window.samples.tick_scripts_usec.fill(1501 + 100)
	runs.window.samples.others_in_ticks_usec.fill(1501)
	_assert_only_miss(runs, "crowd")
	runs = _good_runs()
	runs.window.peak_resident_mb = 2049.0
	_assert_only_miss(runs, "memory")
	runs = _good_runs()
	runs.window.load_s = 10.1
	_assert_only_miss(runs, "load")


func test_more_than_one_late_picture_in_a_hundred_misses_the_limit() -> void:
	var runs: Runs = _good_runs()
	_show(runs.window, 0, 1000, 10)
	assert_true(runs.result()["criteria_met"], "1 % is allowed")
	_show(runs.window, 0, 1000, 11)
	_assert_only_miss(runs, "late_pictures")
	_assert_row(runs.result(), "Over 1/60 s, % \\(worst\\) .* 1.10 +1.0 +MISSED")


func test_late_pictures_of_one_viewpoint_do_not_hide_among_those_of_others() -> void:
	# 1 picture in 20 of the second viewpoint is late, but only 1 in 200 of all.
	var runs: Runs = _good_runs()
	_show(runs.window, 0, 900, 0)
	_show(runs.window, 1, 100, 5)
	var result: Dictionary = runs.result()
	assert_almost_eq(float(result["verdicts"]["late_pictures"]["value"]), 5.0, 0.001)
	assert_eq(result["verdicts"]["late_pictures"]["pass"], false)
	assert_string_contains("\n".join(result["warnings"]), "second: late_pictures is 5.00 %, above 1")


func test_late_pictures_are_not_judged_without_their_times_or_vertical_sync() -> void:
	var runs: Runs = _good_runs()
	runs.window.on_screen_at.erase(1)
	var result: Dictionary = runs.result()
	assert_null(result["verdicts"]["late_pictures"]["pass"], "one viewpoint is not known")
	assert_string_contains(FrameReport.table(result), "NOT MEASURED late_pictures: no times")
	assert_eq(FrameReport.exit_code(result), FrameLimits.EXIT_ERROR)
	runs = _good_runs()
	runs.window.vsync_on = false
	result = runs.result()
	assert_null(result["verdicts"]["late_pictures"]["pass"])
	_assert_does_not_count(result, "vertical sync off")


func test_a_long_frame_that_nobody_sees_is_not_judged() -> void:
	var runs: Runs = _good_runs()
	runs.window.samples.frame_usec.fill(16700)
	assert_true(runs.result()["criteria_met"], "the pictures on the screen count")


func test_an_expensive_viewpoint_does_not_hide_behind_cheap_ones() -> void:
	# Cheap viewpoints draw more frames in the same time. 100 frames of 2 ms and 10 of 8 ms:
	# the average by frames would be 2.5 ms and pass.
	var runs: Runs = _good_runs()
	runs.graphics.samples = FrameSamples.new()
	_add_drawn(runs.graphics, 100, 0, 2.0)
	_add_drawn(runs.graphics, 10, 1, 8.0)
	var result: Dictionary = runs.result()
	assert_almost_eq(float(result["verdicts"]["graphics"]["value"]), 5.0, 0.0001)
	assert_eq(result["verdicts"]["graphics"]["pass"], false)
	assert_string_contains("\n".join(result["warnings"]), "second: graphics is 8.00 ms")


func test_frames_that_were_not_drawn_make_the_times_useless() -> void:
	var runs: Runs = _good_runs()
	for run: FrameReport.Run in [runs.window, runs.graphics]:
		run.undrawn_frames = 1
	_assert_no_pass_for_times(runs)
	runs = _good_runs()
	for run: FrameReport.Run in [runs.window, runs.graphics]:
		run.rendered_size = Vector2i(960, 540)
	_assert_no_pass_for_times(runs)


func test_a_useless_run_spoils_what_it_judges_and_the_whole_result() -> void:
	var runs: Runs = _good_runs()
	runs.graphics.undrawn_frames = 1
	var result: Dictionary = runs.result()
	assert_null(result["verdicts"]["graphics"]["pass"])
	assert_eq(result["verdicts"]["late_pictures"]["pass"], true)
	assert_false(result["valid_for_criteria"])
	runs = _good_runs()
	runs.window.undrawn_frames = 1
	result = runs.result()
	assert_eq(result["verdicts"]["graphics"]["pass"], true)
	assert_null(result["verdicts"]["late_pictures"]["pass"])
	assert_false(result["valid_for_criteria"])


func test_the_time_of_every_picture_on_the_screen_is_worked_out() -> void:
	var times: PackedFloat64Array = FrameShown.parse("99.0\n100.03\n100.01\nbroken\n100.02\n101.5\n")
	var shown: Dictionary = FrameShown.summary(times, 100.0, 100.04)
	assert_eq(shown["pictures"], 3)
	assert_eq(shown["late"], 0)
	assert_almost_eq(float(shown["longest_ms"]), 10.0, 0.01)
	shown = FrameShown.summary(times, 100.01, 101.6)
	assert_eq(shown["late"], 1, "a picture that stays longer than 1/60 s")
	assert_almost_eq(float(shown["late_percent"]), 25.0, 0.01)
	assert_almost_eq(float(shown["longest_ms"]), 1470.0, 0.01)


func test_a_run_that_reached_no_screen_is_not_judged() -> void:
	# The screen is locked from the start, or after half of the time.
	for text: String in ["", "100.0\n100.5\n101.0\n"]:
		var runs: Runs = _good_runs()
		runs.window.on_screen = FrameShown.summary(FrameShown.parse(text), 100.0, 103.0)
		var result: Dictionary = runs.result()
		assert_null(result["verdicts"]["late_pictures"]["pass"], text)
		assert_true(result["verdicts"]["graphics"]["pass"], "it needs no screen")
		assert_false(result["valid_for_criteria"], text)
		assert_eq(FrameReport.exit_code(result), FrameLimits.EXIT_ERROR, text)
		assert_string_contains(FrameReport.table(result), "no picture reached the screen")


func test_an_app_that_stands_still_is_not_taken_for_a_locked_screen() -> void:
	var runs: Runs = _good_runs()
	runs.window.samples.frame_usec[5] = 2500000
	runs.window.on_screen = FrameShown.summary(FrameShown.parse("100.0\n102.5\n103.0\n"), 100.0, 103.0)
	assert_true(runs.result()["valid_for_criteria"])


func test_pictures_are_counted_for_each_viewpoint() -> void:
	var runs: Runs = _good_runs()
	runs.window.on_screen_at[1] = FrameShown.summary(FrameShown.parse("100.0\n100.03\n"), 100.0, 100.04)
	var result: Dictionary = runs.result()
	assert_eq(result["viewpoints"][0]["on_screen"]["late"], 0)
	assert_eq(result["viewpoints"][1]["on_screen"]["late"], 1)
	assert_string_contains(FrameReport.table(result), "50.00 % stayed longer")


func test_a_run_that_differs_from_the_roadmap_does_not_count() -> void:
	var changes: Dictionary[String, Callable] = {
		"debug": func(run: FrameReport.Run) -> void: run.engine["build"] = "debug",
		"unknown chip": func(run: FrameReport.Run) -> void: run.machine["chip"] = "Apple M9 Ultra",
		"short": func(run: FrameReport.Run) -> void: run.options.seconds = 10.0,
		"cold": func(run: FrameReport.Run) -> void: run.options.warmup_seconds = 1.0,
		"vsync": func(run: FrameReport.Run) -> void: run.vsync_on = not run.vsync_on,
		"empty": func(run: FrameReport.Run) -> void: run.options.empty = true,
		"lamp": func(run: FrameReport.Run) -> void: run.options.lamp = true,
		"renderer": func(run: FrameReport.Run) -> void: run.engine["renderer"] = "forward_plus",
		"unknown renderer": func(run: FrameReport.Run) -> void: run.engine["renderer"] = "",
		"unknown project": func(run: FrameReport.Run) -> void: run.engine["project_renderer"] = "",
		"driver": func(run: FrameReport.Run) -> void: run.engine["driver"] = "vulkan",
		"one viewpoint": func(run: FrameReport.Run) -> void: run.options.viewpoint = 2,
		"a viewpoint without frames": func(run: FrameReport.Run) -> void:
			run.viewpoint_names = ["first", "second", "third"],
		"drought": func(run: FrameReport.Run) -> void: run.water = "drought",
		"surge": func(run: FrameReport.Run) -> void: run.water = "surge",
		"changing water": func(run: FrameReport.Run) -> void: run.water = "",
		"old build": func(run: FrameReport.Run) -> void:
			run.options.invalid_reasons = ["the build is older than data/balance.tres"],
	}
	for key: String in changes:
		var runs: Runs = _good_runs()
		changes[key].call(runs.window)
		changes[key].call(runs.graphics)
		_assert_does_not_count(runs.result(), key)
		# The two runs of one measurement cannot differ like this, but each must notice it.
		for run: FrameReport.Run in [runs.window, runs.graphics]:
			_assert_does_not_count(FrameReport.build(run), key)


func test_everything_wrong_at_once_is_an_error_even_if_a_limit_is_missed() -> void:
	var runs: Runs = _good_runs()
	for run: FrameReport.Run in [runs.window, runs.graphics]:
		run.options.viewpoint = 2
		run.water = "surge"
		run.options.invalid_reasons = ["the build is older than project.godot"]
	var result: Dictionary = runs.result()
	assert_true(result["passed"], "each limit by itself is kept")
	assert_eq(result["invalid_reasons"], [
		"the build is older than project.godot", "only the viewpoint second was measured",
		"the water state was \"surge\" instead of \"working\"",
	])
	_assert_does_not_count(result, "all three")
	_set_gpu_ms(runs.graphics, 4.6)
	result = runs.result()
	assert_eq(FrameLimits.exit_code(result["verdicts"]), FrameLimits.EXIT_MISSED)
	_assert_does_not_count(result, "and a missed limit")
	_assert_row(result, "Graphics, start to end +4.60 .*MISSED")


func test_a_quick_look_still_shows_the_whole_report() -> void:
	var runs: Runs = _good_runs()
	for run: FrameReport.Run in [runs.window, runs.graphics]:
		run.options.seconds = 5.0
	var full: PackedStringArray = FrameReport.table(_good_runs().result()).split("\n")
	var quick: PackedStringArray = FrameReport.table(runs.result()).split("\n")
	assert_eq(quick.size(), full.size() + 1, "one more line, with the reason")
	assert_eq(quick.slice(2, -2), full.slice(2, -1), "and the same numbers")


func test_any_renderer_counts_if_the_project_is_set_to_it() -> void:
	var runs: Runs = _good_runs()
	for run: FrameReport.Run in [runs.window, runs.graphics]:
		run.engine["renderer"] = "forward_plus"
		run.engine["project_renderer"] = "forward_plus"
	assert_true(runs.result()["criteria_met"])


func test_the_renderer_of_the_project_is_read_from_its_settings() -> void:
	var project: ConfigFile = ConfigFile.new()
	assert_eq(project.load("res://project.godot"), OK)
	assert_eq(
		FrameMachine.engine()["project_renderer"],
		project.get_value("rendering", "renderer/rendering_method", "forward_plus")
	)


func test_the_result_is_valid_json_without_invented_numbers() -> void:
	var runs: Runs = _good_runs()
	runs.window.load_s = NAN
	var parsed: Variant = JSON.parse_string(JSON.stringify(runs.result()))
	assert_true(parsed is Dictionary)
	assert_null(parsed["load_s"])
	assert_null(parsed["verdicts"]["load"]["pass"])
	assert_null(parsed["memory_mb"]["static"], "a release build does not count it")
	assert_eq(parsed["rendered_size"], [1920.0, 1080.0])


# The two runs of a measurement

func test_the_gpu_time_of_the_window_is_shown_but_never_judged(
	gpu_ms: float = use_parameters([0.5, 3.9])
) -> void:
	var runs: Runs = _good_runs()
	_set_gpu_ms(runs.graphics, 4.6)
	runs.window.samples.gpu_span_ms.fill(gpu_ms)
	runs.window.samples.gpu_added_ms.fill(gpu_ms - 0.1)
	var result: Dictionary = runs.result()
	assert_eq(result["verdicts"]["graphics"]["pass"], false)
	assert_almost_eq(float(result["verdicts"]["graphics"]["value"]), 4.6, 0.0001)
	assert_almost_eq(float(result["budget_ms"]["graphics"]["average"]), 4.6, 0.0001)
	assert_almost_eq(float(result["budget_ms"]["graphics_in_window"]["average"]), gpu_ms, 0.0001)
	assert_almost_eq(
		float(result["budget_ms"]["graphics_in_window_added"]["average"]), gpu_ms - 0.1, 0.0001
	)
	for viewpoint: Dictionary in result["viewpoints"]:
		assert_almost_eq(float(viewpoint["budget_ms"]["graphics"]["average"]), 4.6, 0.0001)
		assert_almost_eq(
			float(viewpoint["budget_ms"]["graphics_in_window"]["average"]), gpu_ms, 0.0001
		)
	_assert_row(result, "Window, start to end +%.2f .*varying clock, not judged" % gpu_ms)
	_assert_row(result, "Window, added time +%.2f .*varying clock, not judged" % (gpu_ms - 0.1))


func test_the_graphics_are_judged_from_start_to_end_and_not_by_the_added_time() -> void:
	# As in the first full measurement: 4.17 ms added, 4.89 ms from start to end.
	var runs: Runs = _good_runs()
	runs.graphics.samples.gpu_added_ms.fill(4.17)
	runs.graphics.samples.gpu_span_ms.fill(4.89)
	runs.graphics.samples.frame_usec.fill(4200)
	_assert_only_miss(runs, "graphics")
	var result: Dictionary = runs.result()
	assert_almost_eq(float(result["verdicts"]["graphics"]["value"]), 4.89, 0.0001)
	assert_almost_eq(float(result["budget_ms"]["graphics"]["average"]), 4.89, 0.0001)
	assert_almost_eq(float(result["budget_ms"]["graphics_added"]["average"]), 4.17, 0.0001)
	assert_almost_eq(float(result["budget_ms"]["graphics"]["busy_share"]), 4.17 / 4.2, 0.0001)
	for viewpoint: Dictionary in result["viewpoints"]:
		assert_almost_eq(float(viewpoint["budget_ms"]["graphics"]["average"]), 4.89, 0.0001)
		assert_almost_eq(float(viewpoint["budget_ms"]["graphics_added"]["average"]), 4.17, 0.0001)
	_assert_row(result, "Graphics, start to end +4.89 .* 4.5 +MISSED")
	_assert_row(result, "Graphics, added time +4.17 [^\n]* not judged")
	runs.graphics.samples.gpu_span_ms.fill(4.49)
	assert_true(runs.result()["criteria_met"])


func test_spans_that_overlap_do_not_hide_the_pauses_of_the_gpu() -> void:
	var runs: Runs = _good_runs()
	runs.graphics.samples.gpu_span_ms.fill(4.0)
	runs.graphics.samples.gpu_added_ms.fill(3.5)
	runs.graphics.samples.frame_usec.fill(4000)
	var result: Dictionary = runs.result()
	assert_null(result["verdicts"]["graphics"]["pass"])
	assert_string_contains(
		result["verdicts"]["graphics"]["reason"], "4.00 ms from frame to frame, 3.50 ms on the GPU"
	)


func test_the_result_says_that_a_limit_applies_to_the_average_over_the_viewpoints() -> void:
	var runs: Runs = _good_runs()
	runs.graphics.samples = FrameSamples.new()
	_add_drawn(runs.graphics, 100, 0, 2.0)
	_add_drawn(runs.graphics, 10, 1, 6.0)
	var result: Dictionary = runs.result()
	assert_eq(result["verdicts"]["graphics"]["pass"], true)
	assert_true(result["criteria_met"])
	for key: String in ["graphics", "crowd", "physics_navigation", "other_logic"]:
		assert_string_starts_with(result["verdicts"][key]["applies_to"], FrameReport.EQUAL_WEIGHT)
	assert_string_contains(result["verdicts"]["graphics"]["applies_to"], "from the start of a frame's")
	for key: String in result["verdicts"]:
		assert_ne(result["verdicts"][key]["applies_to"], "", key)
	var table: String = FrameReport.table(result)
	assert_string_contains(table, "Limits of graphics, crowd, physics and other logic: for " + FrameReport.EQUAL_WEIGHT)
	assert_string_contains(table, "NOTE: graphics run: second: graphics is 6.00 ms, above 4.5")


func test_the_median_stands_next_to_the_average_and_is_not_judged() -> void:
	# One frame in ten is slower because another program used the GPU.
	var runs: Runs = _good_runs()
	_set_gpu_ms(runs.graphics, 4.4)
	for row: int in runs.graphics.samples.count:
		if row % 10 == 0:
			runs.graphics.samples.gpu_span_ms[row] = 7.4
	_assert_only_miss(runs, "graphics")
	var result: Dictionary = runs.result()
	assert_almost_eq(float(result["budget_ms"]["graphics"]["average"]), 4.7, 0.0001)
	assert_almost_eq(float(result["budget_ms"]["graphics"]["median"]), 4.4, 0.0001)
	assert_almost_eq(float(result["budget_ms"]["graphics_in_window"]["median"]), 3.0, 0.0001)
	assert_almost_eq(float(result["viewpoints"][1]["budget_ms"]["graphics"]["median"]), 4.4, 0.0001)
	_assert_row(result, "average +median +99 %")
	_assert_row(result, "Graphics, start to end +4.70 +4.40 +7.40 ")


func test_the_median_of_a_tour_has_the_same_weights_as_the_average() -> void:
	var runs: Runs = _good_runs()
	runs.graphics.samples = FrameSamples.new()
	_add_drawn(runs.graphics, 100, 0, 2.0)
	_add_drawn(runs.graphics, 10, 1, 6.0)
	assert_almost_eq(float(runs.result()["budget_ms"]["graphics"]["median"]), 4.0, 0.0001)


func test_the_loading_time_says_whether_it_was_a_first_start() -> void:
	var runs: Runs = _good_runs()
	assert_eq(runs.result()["first_start"], false)
	_assert_row(runs.result(), "Load, s .* 3.00 +10.0  ok, shader caches not removed")
	runs.window.options.first_start = true
	assert_eq(runs.result()["first_start"], true, "from the run in the window, which starts first")
	assert_true(runs.result()["criteria_met"])
	_assert_row(runs.result(), "Load, s .* 3.00 +10.0  ok, first start, shader caches removed")


func test_the_report_names_what_is_left_out_after_a_change_of_viewpoint() -> void:
	var runs: Runs = _good_runs()
	assert_string_contains(FrameReport.table(runs.result()), "no frame after the warm-up is left out")
	_add_frames(runs.window.samples, 20, {"viewpoint": FrameSamples.SETTLING, "frame_usec": 5000})
	_add_frames(runs.window.samples, 1, {"viewpoint": FrameSamples.SETTLING, "frame_usec": 48600})
	_add_frames(runs.graphics.samples, 1, {"viewpoint": FrameSamples.SETTLING, "frame_usec": 11600})
	var result: Dictionary = runs.result()
	assert_eq(result["settling_ms"]["left_out_seconds_after_each_move"], FrameRecorder.SETTLE_SECONDS)
	assert_eq(result["settling_ms"]["frames"], 21.0)
	assert_almost_eq(float(result["settling_ms"]["max"]), 48.6, 0.0001)
	assert_string_contains(FrameReport.table(result), (
		"Left out: the first 1 s after each change of viewpoint. Longest frame in it:"
		+ " 48.60 ms in the window, 11.60 ms in the graphics run"
	))
	assert_true(result["criteria_met"], "it is shown and not judged")


func test_an_expensive_window_run_does_not_fail_the_graphics() -> void:
	var runs: Runs = _good_runs()
	runs.window.samples.gpu_span_ms.fill(5.47)
	runs.window.samples.gpu_added_ms.fill(5.47)
	var result: Dictionary = runs.result()
	assert_true(result["criteria_met"])
	assert_eq(result["warnings"], [])


func test_a_window_run_alone_leaves_the_graphics_open() -> void:
	var result: Dictionary = FrameReport.build(_good_runs().window)
	assert_null(result["verdicts"]["graphics"]["pass"])
	assert_eq(result["verdicts"]["graphics"]["reason"], FrameReport.JUDGED_OFF_SCREEN)
	assert_null(result["budget_ms"]["graphics"]["average"])
	for key: String in result["verdicts"]:
		assert_eq(result["verdicts"][key]["pass"], null if key == "graphics" else true, key)
	assert_eq(FrameLimits.exit_code(result["verdicts"]), FrameLimits.EXIT_ERROR)


func test_a_graphics_run_alone_judges_nothing_else() -> void:
	var run: FrameReport.Run = _good_runs().graphics
	var result: Dictionary = FrameReport.build(run)
	for key: String in result["verdicts"]:
		assert_eq(result["verdicts"][key]["pass"], true if key == "graphics" else null, key)
	assert_eq(FrameLimits.exit_code(result["verdicts"]), FrameLimits.EXIT_ERROR)


func test_frames_paced_to_the_display_leave_the_graphics_not_measured(
	paced: Array = use_parameters([[8360, 4.4], [8360, 2.4], [16670, 4.0], [4450, 4.0]])
) -> void:
	# GODOT_MTL_OFF_SCREEN had no effect: the frames wait and the clock is lower.
	var runs: Runs = _good_runs()
	runs.graphics.samples.frame_usec.fill(paced[0])
	runs.graphics.samples.gpu_added_ms.fill(paced[1])
	runs.graphics.samples.gpu_span_ms.fill(paced[1])
	var result: Dictionary = runs.result()
	assert_null(result["verdicts"]["graphics"]["pass"])
	assert_string_contains(result["verdicts"]["graphics"]["reason"], "GODOT_MTL_OFF_SCREEN")
	assert_almost_eq(
		float(result["budget_ms"]["graphics"]["average"]), paced[1], 0.0001, "the time is still shown"
	)
	assert_eq(FrameLimits.exit_code(result["verdicts"]), FrameLimits.EXIT_ERROR)
	assert_false(result["criteria_met"])


func test_a_busy_gpu_is_measured_in_spite_of_a_few_long_frames() -> void:
	var runs: Runs = _good_runs()
	for row: int in runs.graphics.samples.count:
		runs.graphics.samples.frame_usec[row] = 20000 if row == 20 else 3050
	assert_eq(runs.result()["verdicts"]["graphics"]["pass"], true)


func test_one_viewpoint_with_pauses_is_named() -> void:
	var runs: Runs = _good_runs()
	runs.graphics.samples = FrameSamples.new()
	_add_drawn(runs.graphics, 100, 0, 4.0)
	_add_drawn(runs.graphics, 20, 1, 1.0, 2000)
	var result: Dictionary = runs.result()
	assert_eq(result["verdicts"]["graphics"]["pass"], true)
	assert_string_contains("\n".join(result["warnings"]), "second: the GPU was busy only 50 %")


func test_the_whole_second_run_stays_in_the_result() -> void:
	var runs: Runs = _good_runs()
	var result: Dictionary = runs.result()
	assert_eq(result["graphics_run"]["frames"], runs.graphics.samples.count)
	assert_almost_eq(float(result["graphics_run"]["frame_time_ms"]["average"]), 3.0, 0.0001)
	assert_almost_eq(float(result["frame_time_ms"]["average"]), 4.0, 0.0001, "from the window")


func test_notes_say_which_run_they_are_about() -> void:
	var runs: Runs = _good_runs()
	runs.window.warnings = ["in both", "only here"]
	runs.graphics.warnings = ["in both", "only there"]
	assert_eq(
		runs.result()["warnings"], ["in both", "window run: only here", "graphics run: only there"]
	)


func test_two_runs_that_do_not_belong_together_are_refused() -> void:
	var window: Dictionary = FrameReport.build(_good_runs().window)
	var graphics: Dictionary = FrameReport.build(_good_runs().graphics)
	assert_eq(FrameReport.mismatch(window, graphics), "")
	assert_eq(FrameReport.mismatch(_through_file(window), graphics), "", "as read from the file")
	assert_ne(FrameReport.mismatch(window, window), "")
	assert_ne(FrameReport.mismatch(graphics, graphics), "")
	assert_ne(FrameReport.mismatch({"verdicts": {}}, graphics), "a result of an older version")
	var changes: Dictionary[String, Callable] = {
		"seconds": func(run: FrameReport.Run) -> void: run.options.seconds = 61.0,
		"viewpoint": func(run: FrameReport.Run) -> void: run.options.viewpoint = 1,
		"water": func(run: FrameReport.Run) -> void: run.water = "surge",
		"revision": func(run: FrameReport.Run) -> void: run.options.revision = "abc",
		"renderer": func(run: FrameReport.Run) -> void: run.engine["renderer"] = "forward_plus",
		"chip": func(run: FrameReport.Run) -> void: run.machine["chip"] = "Apple M1",
		"places": func(run: FrameReport.Run) -> void: run.viewpoint_names = ["first", "third"],
	}
	for key: String in changes:
		var run: FrameReport.Run = _good_runs().graphics
		changes[key].call(run)
		assert_ne(FrameReport.mismatch(window, FrameReport.build(run)), "", key)


# Zones

func test_a_level_that_is_fast_enough_everywhere_meets_the_criterion() -> void:
	var result: Dictionary = _zone_runs().result()
	assert_true(result["criteria_met"], "\n".join(result["invalid_reasons"]))
	assert_eq(FrameReport.exit_code(result), FrameLimits.EXIT_PASSED)
	assert_eq(result["warnings"], [])
	assert_eq(result["verdicts"].size(), 7)
	for part: String in ["late_pictures", "graphics"]:
		assert_eq(result["verdicts"][part]["criterion"], "5.4")
	var numbers: Array = result["zones"].map(func(zone: Dictionary) -> int: return int(zone["zone"]))
	assert_eq(numbers, [1, 2, 3, 3, 4, 5, 6, 6, 7], "the hall and the sluice in two states")
	_assert_row(result, "30 residents lived in the hall")
	assert_eq(
		FrameReport.table(result).get_slice("\nResult: ", 1),
		"every limit is kept in every zone that was measured"
	)


func test_an_expensive_zone_does_not_hide_behind_cheap_ones() -> void:
	var runs: Runs = _zone_runs()
	_set_zone(runs.graphics, "zone 6, surge", 4.7)
	var result: Dictionary = runs.result()
	assert_lt(float(result["budget_ms"]["graphics"]["average"]), 4.5, "the average of all is fine")
	assert_eq(result["verdicts"]["graphics"]["pass"], false)
	assert_almost_eq(float(result["verdicts"]["graphics"]["value"]), 4.7, 0.0001)
	assert_eq(result["verdicts"]["graphics"]["zone"], "zone 6, surge")
	assert_eq(FrameReport.exit_code(result), FrameLimits.EXIT_MISSED)
	_assert_row(result, "zone 6, surge +4.70 .* MISSED: graphics")
	_assert_row(result, "zone 6, drought +3.00 .* ok")
	_assert_row(result, "Result: a limit is missed in zone 6, surge \\(graphics\\)$")


func test_the_graphics_of_a_zone_are_the_average_over_its_viewpoints() -> void:
	var runs: Runs = _zone_runs()
	_set_stop(runs.graphics, "z7_walkway, surge", 5.4)
	var result: Dictionary = runs.result()
	assert_true(result["criteria_met"])
	_assert_row(result, "zone 7, surge +4.20 .* ok")
	_assert_row(result, "  z7_walkway +5.40 ")
	assert_string_contains("\n".join(result["warnings"]), "z7_walkway, surge: graphics is 5.40 ms")


func test_late_pictures_at_one_viewpoint_miss_the_limit_of_its_zone() -> void:
	var runs: Runs = _zone_runs()
	_show(runs.window, _index(runs.window, "4_top_tier, surge"), 1000, 11)
	var result: Dictionary = runs.result()
	assert_eq(result["verdicts"]["late_pictures"]["pass"], false)
	assert_eq(result["verdicts"]["late_pictures"]["zone"], "zone 3, surge")
	_assert_row(result, "zone 3, surge .* 1.10 .* MISSED: late pictures")
	_assert_row(result, "zone 3, working .* 0.00 .* ok")


## A cheap zone waits for the processor. The GPU has pauses then, at a lower clock.
func test_pauses_of_the_gpu_matter_only_above_the_limit() -> void:
	var runs: Runs = _zone_runs()
	_set_zone(runs.graphics, "zone 4, working", 1.0, 3000)
	var result: Dictionary = runs.result()
	assert_true(result["criteria_met"])
	_assert_row(result, "zone 4, working +1.00 +1.00 +- +- +33 ")
	_set_zone(runs.graphics, "zone 4, working", 4.6, 9000)
	result = runs.result()
	assert_null(result["verdicts"]["graphics"]["pass"], "it may be fast enough")
	assert_eq(FrameReport.exit_code(result), FrameLimits.EXIT_ERROR)
	_assert_row(result, "zone 4, working .* not measured: graphics")
	_assert_row(result, "NOT MEASURED graphics: zone 4, working: 4.60 ms, but the GPU was busy only 51 %")
	_set_zone(runs.graphics, "zone 7, surge", 4.7)
	result = runs.result()
	assert_eq(result["verdicts"]["graphics"]["pass"], false, "a missed limit counts more")
	assert_eq(FrameReport.exit_code(result), FrameLimits.EXIT_MISSED)


## 50 % for others makes every frame twice as long. Such a run proves neither a pass nor a miss.
func test_other_programs_on_the_gpu_leave_a_zone_above_the_limit_open() -> void:
	var runs: Runs = _zone_runs()
	_set_zone(runs.graphics, "zone 5, drought", 5.2)
	for index: int in runs.graphics.stops.size():
		runs.graphics.gpu_use_at[index] = {"own_ms_per_frame": 2.1, "own_share": 0.5, "others_share": 0.5}
	var result: Dictionary = runs.result()
	assert_null(result["verdicts"]["graphics"]["pass"])
	_assert_row(result, "zone 5, drought +5.20 +5.20 +2.10 +50 .* not measured: graphics")
	_assert_row(result, "zone 5, drought: 5.20 ms, but the GPU worked 50 % .* only 2.10 ms per frame")
	for index: int in runs.graphics.stops.size():
		runs.graphics.gpu_use_at[index] = {"own_ms_per_frame": 4.6, "own_share": 0.5, "others_share": 0.5}
	assert_eq(runs.result()["verdicts"]["graphics"]["pass"], false, "too expensive by itself")
	for index: int in runs.graphics.stops.size():
		runs.graphics.gpu_use_at[index] = {"own_ms_per_frame": 4.0, "own_share": 0.8, "others_share": 0.1}
	assert_eq(runs.result()["verdicts"]["graphics"]["pass"], false, "nobody else is to blame")


func test_missing_times_of_one_zone_are_never_a_pass() -> void:
	var runs: Runs = _zone_runs()
	_set_zone(runs.graphics, "zone 5, drought", NAN, 3000)
	assert_null(runs.result()["verdicts"]["graphics"]["pass"])
	runs = _zone_runs()
	runs.window.on_screen_at.erase(_index(runs.window, "z5_pool_a, drought"))
	var result: Dictionary = runs.result()
	assert_null(result["verdicts"]["late_pictures"]["pass"])
	_assert_row(result, "zone 5, drought .* not measured: late pictures")


func test_a_measurement_by_zones_that_is_not_complete_does_not_count() -> void:
	var changes: Dictionary[String, Callable] = {
		"only a part of the zones was measured: 5, 6": func(run: FrameReport.Run) -> void: run.options.zones = [5, 6],
		"each viewpoint was measured for only 9.0 s instead of 10.0": func(run: FrameReport.Run) -> void: run.options.seconds = 9.0,
		"z6_sluice_wheel, surge: the water was at \"working\"": func(run: FrameReport.Run) -> void:
			run.water_at[_index(run, "z6_sluice_wheel, surge")] = "working",
		"z7_shaft, surge: the water was at \"unknown\"": func(run: FrameReport.Run) -> void:
			run.water_at[_index(run, "z7_shaft, surge")] = "",
		"only 20 of 21 viewpoints have frames": func(run: FrameReport.Run) -> void: run.viewpoint_names.append("more"),
		"the lamp of the player was lit": func(run: FrameReport.Run) -> void: run.options.lamp = true,
	}
	for reason: String in changes:
		var runs: Runs = _zone_runs()
		changes[reason].call(runs.window)
		changes[reason].call(runs.graphics)
		var result: Dictionary = runs.result()
		_assert_does_not_count(result, reason)
		assert_eq(result["invalid_reasons"], [reason])


func test_runs_through_different_zones_do_not_belong_together() -> void:
	var window: Dictionary = _through_file(FrameReport.build(_zone_runs().window))
	var graphics: FrameReport.Run = _zone_runs().graphics
	assert_eq(FrameReport.mismatch(window, FrameReport.build(graphics)), "")
	graphics.options.zones = [5, 6]
	assert_ne(FrameReport.mismatch(window, FrameReport.build(graphics)), "")


# The walk

func test_a_smooth_walk_passes_with_one_run() -> void:
	var result: Dictionary = FrameReport.build(_walk_run())
	assert_true(result["criteria_met"], "\n".join(result["invalid_reasons"]))
	assert_eq(FrameReport.exit_code(result), FrameLimits.EXIT_PASSED)
	assert_eq(result["verdicts"].keys(), ["late_pictures"], "it judges nothing else")
	assert_eq(result["zones"].size(), 10)
	_assert_row(result, "zone 5, drought .* ok")


func test_a_zone_that_stutters_is_named() -> void:
	var run: FrameReport.Run = _walk_run()
	_show(run, _index(run, "zone 5, drought"), 500, 6)
	var result: Dictionary = FrameReport.build(run)
	assert_eq(FrameReport.exit_code(result), FrameLimits.EXIT_MISSED)
	_assert_row(result, "zone 5, drought .* 500 +6 +- +75 +1.20 .* MISSED: late pictures")
	_assert_row(result, "Result: a limit is missed in zone 5, drought \\(late pictures\\)$")


func test_the_longest_frames_of_a_walk_are_reported_with_their_place() -> void:
	var run: FrameReport.Run = _walk_run()
	var leg: int = _index(run, "zone 6, surge")
	var row: int = run.samples.rows_of(leg)[10]
	run.samples.frame_usec[row] = 180000
	run.samples.draw_usec[row] = 171000
	run.samples.pipelines[row] = 7
	var at_s: float = run.samples.start_unix_s[row]
	run.gpu_use_log = FrameGpuUse.parse("%f 1.0 1.0\n%f 1.0 2.5\n" % [at_s - 1.0, at_s + 2.0])
	run.samples.frame_usec[run.samples.rows_of(0)[3]] = 40000
	var result: Dictionary = FrameReport.build(run)
	var frames: Array = result["longest_frames"]
	assert_eq(frames.size(), FrameZones.LONGEST_FRAMES)
	assert_almost_eq(float(frames[0]["ms"]), 180.0, 0.001)
	assert_almost_eq(float(frames[1]["ms"]), 40.0, 0.001)
	assert_eq(frames[0]["name"], "zone 6, surge")
	assert_eq(frames[0]["pipelines"], 7)
	# The rows of a leg lie half a second apart.
	assert_almost_eq(float(frames[0]["seconds_after_the_leg_began"]), 5.0, 0.001)
	var place: Vector3 = run.stops[leg].way.place_at(5.0)
	assert_almost_eq(HallLayout.vector(frames[0]["place"]), place, Vector3.ONE * 0.01)
	_assert_row(result, "180.0 ms +zone 6, surge +5.0 s at \\(%s, %s, %s\\) .* drawing 171.0 ms, 7 pipelines, others 50 %%" % [
		FrameReport.in_digits(place.x, 1), FrameReport.in_digits(place.y, 1), FrameReport.in_digits(place.z, 1)
	])


func test_a_part_of_the_walk_does_not_count() -> void:
	var run: FrameReport.Run = _walk_run()
	run.options.zones = [5]
	_assert_does_not_count(FrameReport.build(run), "one zone")


# The use of the GPU by this app and by others

func test_the_use_of_the_gpu_is_divided_between_this_app_and_the_others() -> void:
	var use: FrameGpuUse = FrameGpuUse.parse("100.0 1.0 5.0\n101.0 1.6 5.2\nbroken\n102.0 2.2 5.8\n103.0 2.")
	var found: Dictionary = use.between(100.5, 101.5, 200)
	assert_almost_eq(float(found["own_ms_per_frame"]), 3.0, 0.0001)
	assert_almost_eq(float(found["own_share"]), 0.6, 0.0001)
	assert_almost_eq(float(found["others_share"]), 0.4, 0.0001)
	assert_eq(use.between(99.0, 101.0, 100), {}, "not known from the beginning")
	assert_eq(use.between(101.0, 102.5, 100), {}, "nor to the end")
	assert_eq(FrameGpuUse.parse("").between(100.0, 101.0, 100), {})


func test_a_gpu_that_others_use_is_named_and_not_judged() -> void:
	var runs: Runs = _good_runs()
	runs.window.gpu_use = {"own_ms_per_frame": 4.1, "own_share": 0.4, "others_share": 0.12}
	runs.graphics.gpu_use = {"own_ms_per_frame": 2.9, "own_share": 0.7, "others_share": 0.31}
	var result: Dictionary = runs.result()
	assert_true(result["criteria_met"])
	assert_eq(result["warnings"], [
		"graphics run: other programs used 31 % of the GPU during the run, so the times may be too high"
	])
	_assert_row(result, "GPU in the graphics run: it worked 2.90 ms per frame for this app, and 31 % ")
	_assert_row(result, "GPU in the window: it worked 4.10 ms per frame for this app, and 12 % ")


# Facts about the machine

func test_system_programs_are_read_correctly() -> void:
	assert_eq(FrameMachine.parse_load_averages("{ 8.81 12.05 11.18 }"), PackedFloat64Array([8.81, 12.05, 11.18]))
	assert_eq(FrameMachine.parse_load_averages("{ 8,81 12,05 11,18 }")[0], 8.81)
	var processes: String = (
		"    1   7.5 /sbin/launchd\n   42 300.0 /Applications/Poltva.app/Contents/MacOS/Poltva\n"
		+ "  400  90.0 /System/Library/SkyLight/WindowServer\n  500 142.5 /opt/homebrew/bin/some program\n"
	)
	assert_almost_eq(FrameMachine.parse_other_cores(processes, 42), 1.5, 0.0001)
	assert_true(is_nan(FrameMachine.parse_other_cores("", 42)))
	assert_almost_eq(FrameMachine.parse_peak_footprint_mb(
		"Auxiliary data:\n    phys_footprint: 1048576 B\n    phys_footprint_peak: 2097152 B\n"
	), 2.0, 0.0001)
	assert_true(is_nan(FrameMachine.parse_peak_footprint_mb("no such process")))
	assert_eq(FrameMachine.parse_peak_resident_mb(" 1024\n 4096\n2048\n"), 4.0)
	assert_true(is_nan(FrameMachine.parse_peak_resident_mb("")))
	assert_true(FrameMachine.is_low_power_mode(" sleep 0\n lowpowermode         1\n"))
	assert_false(FrameMachine.is_low_power_mode(" sleep 1\n lowpowermode         0\n"))


func test_a_busy_machine_is_noticed() -> void:
	assert_false(FrameMachine.is_busy({"load_averages": PackedFloat64Array([2.0]), "other_processes_cores": 0.3}, 10))
	assert_true(FrameMachine.is_busy({"load_averages": PackedFloat64Array([8.8]), "other_processes_cores": 0.3}, 10))
	assert_true(FrameMachine.is_busy({"load_averages": PackedFloat64Array([2.0]), "other_processes_cores": 1.5}, 10))
	assert_true(FrameMachine.is_busy({"load_averages": PackedFloat64Array(), "other_processes_cores": NAN}, 10))


# The node in the scene

func test_does_nothing_without_arguments() -> void:
	var before: Array[int] = _connections()
	var size: Vector2i = get_window().content_scale_size
	watch_signals(WaterSystem)
	var recorder: FrameRecorder = RECORDER.instantiate()
	add_child_autofree(recorder)
	await wait_process_frames(3)
	assert_false(recorder.is_measuring())
	assert_eq(_connections(), before, "listens to nothing")
	assert_eq(recorder.get_child_count(), 0)
	assert_false(recorder.is_processing() or recorder.is_physics_processing())
	assert_eq(get_window().content_scale_size, size)
	assert_signal_not_emitted(WaterSystem, "water_state_changed")


## The monitors only grow. A frame can have several ticks or none, and people work in both.
func test_the_times_of_people_are_divided_into_the_frame_and_its_ticks() -> void:
	var clocks: Dictionary[StringName, int] = {
		&"poltva/crowd_usec": 70000, &"poltva/enemies_usec": 4000, &"poltva/characters_usec": 900,
	}
	for monitor: StringName in clocks:
		Performance.add_custom_monitor(monitor, func() -> int: return clocks[monitor])
	assert_eq(_record_two_ticks(clocks), PackedInt32Array([10, 600, 60, 1300]))
	Performance.remove_custom_monitor(&"poltva/characters_usec")
	assert_eq(_record_two_ticks(clocks), PackedInt32Array([10, 600, 20, 800]), "a level without characters")
	Performance.remove_custom_monitor(&"poltva/enemies_usec")
	Performance.remove_custom_monitor(&"poltva/crowd_usec")
	assert_eq(_record_two_ticks(clocks), PackedInt32Array([0, 0, 0, 0]))


## A frame in which the crowd uses 10, the enemies 20 and the characters 40 microseconds, with two
## ticks of 300, 400 and 250: what of it is found for the crowd and for the others.
func _record_two_ticks(clocks: Dictionary[StringName, int]) -> PackedInt32Array:
	var recorder: FrameRecorder = autofree(RECORDER.instantiate())
	recorder._samples = FrameSamples.new()
	recorder._find_monitors()
	_use(clocks, 10, 20, 40)
	recorder._on_scripts_done()
	for tick: int in 2:
		_use(clocks, 300, 400, 250)
		recorder._on_tick_scripts_done(0.0)
	recorder._store_frame(Time.get_ticks_usec())
	var samples: FrameSamples = recorder._samples
	return [
		samples.crowd_in_frame_usec[0], samples.crowd_in_ticks_usec[0],
		samples.others_in_frame_usec[0], samples.others_in_ticks_usec[0],
	]


func _use(clocks: Dictionary[StringName, int], crowd: int, enemies: int, characters: int) -> void:
	clocks[&"poltva/crowd_usec"] += crowd
	clocks[&"poltva/enemies_usec"] += enemies
	clocks[&"poltva/characters_usec"] += characters


func test_the_lamps_do_not_fail_while_a_surge_is_measured() -> void:
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	var recorder: FrameRecorder = add_child_autofree(RECORDER.instantiate())
	assert_false(recorder.put_water(WaterSystem.State.SURGE), "there are no lamps yet")
	var grid: LightGrid = add_child_autofree(LIGHT_GRID.instantiate())
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	assert_false(recorder.put_water(WaterSystem.State.DROUGHT))
	assert_false(grid.hold_bright_phase, "only a surge needs it")
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	assert_true(recorder.put_water(WaterSystem.State.SURGE))
	assert_eq(WaterSystem.get_state(), WaterSystem.State.SURGE)
	grid.advance(1.0)
	var bright: float = _light_of(grid)
	for second: int in 120:
		grid.advance(1.0)
	assert_almost_eq(_light_of(grid), bright, bright * 0.2, "after two minutes as at the start")
	grid.hold_bright_phase = false
	for second: int in 60:
		grid.advance(1.0)
	assert_lt(_light_of(grid), bright * 0.5, "without it they fail")
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)


## The measurement of the hall stays comparable with those of the earlier phases.
func test_the_viewpoints_of_the_hall_are_seen_as_the_camera_tools_show_them() -> void:
	var camera: Camera3D = add_child_autofree(Camera3D.new())
	var stops: Array[FrameStop] = FrameStop.in_hall()
	assert_eq(stops.size(), VIEWPOINTS)
	for index: int in VIEWPOINTS:
		var viewpoint: Dictionary = HallLayout.viewpoints()[index]
		var from: Vector3 = HallLayout.vector(viewpoint["position"])
		camera.look_at_from_position(from, HallLayout.vector(viewpoint["target"]))
		assert_eq(stops[index].name, viewpoint["name"])
		assert_true(stops[index].view_at(0.0, -1.0).is_equal_approx(camera.global_transform), stops[index].name)
		assert_eq(stops[index].view_at(0.0, 20.0).origin, Vector3(from.x, 20.0, from.z), "above the water")


func test_the_camera_runs_along_and_carries_the_lamp_only_where_it_is_needed() -> void:
	var camera: Camera3D = add_child_autofree(Camera3D.new())
	camera.make_current()
	var recorder: FrameRecorder = add_child_autofree(RECORDER.instantiate())
	recorder._run = FrameReport.Run.new()
	recorder._run.stops = _all_legs()
	recorder._add_lamp()
	var lamp: SpotLight3D = camera.get_child(0)
	for index: int in recorder._run.stops.size():
		var stop: FrameStop = recorder._run.stops[index]
		recorder.put_water(FrameOptions.WATER_STATES[stop.water])
		for time_s: float in [0.0, stop.seconds]:
			recorder._place_camera(index, time_s)
			assert_almost_eq(camera.global_position.x, stop.way.place_at(time_s).x, 0.001)
			assert_almost_eq(camera.global_position.z, stop.way.place_at(time_s).z, 0.001)
			assert_gte(camera.global_position.y, WaterSystem.get_height() + 0.39, stop.name)
		assert_eq(lamp.visible, stop.zone in [1, 5, 6], stop.name)
	recorder._run.options.lamp = true
	recorder._place_camera(recorder._run.stops.size() - 1)
	assert_true(lamp.visible, "with --lamp it is lit everywhere")
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)


func _light_of(grid: LightGrid) -> float:
	var total: float = 0.0
	for lamp: Node in grid.get_children():
		if lamp is StationLamp:
			var light: OmniLight3D = (lamp as StationLamp).light
			total += light.light_energy * light.light_color.srgb_to_linear().r
	return total


func _connections() -> Array[int]:
	return [
		get_tree().process_frame.get_connections().size(),
		get_tree().physics_frame.get_connections().size(),
		RenderingServer.frame_pre_draw.get_connections().size(),
		RenderingServer.frame_post_draw.get_connections().size(),
	]


func _plan(arguments: Array[String]) -> Array[FrameRecorder.Phase]:
	return FrameRecorder.plan(_options(arguments), VIEWPOINTS)


func _options(arguments: Array) -> FrameOptions:
	return FrameOptions.parse(PackedStringArray(["--measure=/tmp/a.json"] + arguments), VIEWPOINTS)


func _all_stops() -> Array[FrameStop]:
	return FrameStop.in_zones(PackedInt32Array(FrameOptions.ALL_ZONES), 10.0)


func _all_legs() -> Array[FrameStop]:
	return FrameStop.on_the_walk(PackedInt32Array(FrameOptions.ALL_ZONES))


func _passes(limit: float, value: float) -> bool:
	return FrameLimits.verdict("0.2", limit, "ms", value)["pass"]


func _gpu_per_frame(text: String, frame_starts: PackedFloat64Array) -> FrameGpuTimes.PerFrame:
	return FrameGpuTimes.per_frame(FrameGpuTimes.parse(text), frame_starts)


## Adds equal rows. What `values` leaves out gets an ordinary value.
func _add_frames(samples: FrameSamples, rows: int, values: Dictionary) -> void:
	var row_values: Dictionary = {
		"frame_usec": 4000, "viewpoint": 0, "ticks": 1, "process_usec": 1100,
		"gpu_span_ms": 3.0, "gpu_added_ms": 3.0,
		"crowd_in_frame_usec": 0, "crowd_in_ticks_usec": 0,
		"others_in_frame_usec": 0, "others_in_ticks_usec": 0,
	}
	row_values.merge(values, true)
	for index: int in rows:
		samples.begin_row()
		for column: String in row_values:
			var data: Variant = samples.get(column)
			data[samples.count] = row_values[column]
			samples.set(column, data)
		samples.count += 1


## Two runs of 60 seconds of a scene that keeps every limit, on an M1 Pro.
func _good_runs() -> Runs:
	var runs: Runs = Runs.new()
	runs.window = _good_run()
	runs.window.vsync_on = true
	for viewpoint: int in 2:
		_show(runs.window, viewpoint, 1000, 0)
	runs.graphics = _good_run()
	runs.graphics.off_screen = true
	_set_gpu_ms(runs.graphics, 3.0)
	return runs


func _good_run() -> FrameReport.Run:
	var run: FrameReport.Run = _run_with(["first", "second"], 100)
	run.options = _options([])
	run.water = "working"
	return run


## Two runs through all zones that keep every limit.
func _zone_runs() -> Runs:
	var runs: Runs = Runs.new()
	runs.window = _run_by_zone(["--measure-zones=all"], _all_stops(), 20)
	runs.window.vsync_on = true
	runs.graphics = _run_by_zone(["--measure-zones=all"], _all_stops(), 20)
	runs.graphics.off_screen = true
	_set_gpu_ms(runs.graphics, 3.0)
	return runs


## The rows of a leg begin half a second apart from one another.
func _walk_run() -> FrameReport.Run:
	var run: FrameReport.Run = _run_by_zone(["--measure-walk=1"], _all_legs(), 20)
	run.vsync_on = true
	for row: int in run.samples.count:
		run.samples.start_unix_s[row] = 100.0 + row * 0.5
	return run


func _run_by_zone(arguments: Array, stops: Array[FrameStop], rows: int) -> FrameReport.Run:
	var names: Array = stops.map(func(stop: FrameStop) -> String: return stop.name)
	var run: FrameReport.Run = _run_with(PackedStringArray(names), rows)
	run.options = _options(arguments)
	run.stops = stops
	run.water = FrameReport.WATER_BY_ZONE
	for index: int in stops.size():
		run.water_at[index] = stops[index].water
		_show(run, index, 1000, 0)
	return run


func _index(run: FrameReport.Run, viewpoint_name: String) -> int:
	var index: int = run.viewpoint_names.find(viewpoint_name)
	assert_gte(index, 0, viewpoint_name)
	return index


## What the graphics of one viewpoint, or of all in a zone, take.
func _set_stop(run: FrameReport.Run, viewpoint_name: String, gpu_ms: float, frame_usec: int = 0) -> void:
	for row: int in run.samples.rows_of(_index(run, viewpoint_name)):
		run.samples.gpu_span_ms[row] = gpu_ms
		run.samples.gpu_added_ms[row] = gpu_ms
		run.samples.frame_usec[row] = frame_usec if frame_usec > 0 else roundi(gpu_ms * 1000.0)


func _set_zone(run: FrameReport.Run, zone_name: String, gpu_ms: float, frame_usec: int = 0) -> void:
	for stop: FrameStop in run.stops:
		if FrameStop.zone_name(stop.zone, stop.water) == zone_name:
			_set_stop(run, stop.name, gpu_ms, frame_usec)


func _run_with(names: PackedStringArray, rows: int) -> FrameReport.Run:
	var run: FrameReport.Run = FrameReport.Run.new()
	run.residents = FrameLimits.FULL_RESIDENTS
	run.viewpoint_names = names
	for viewpoint: int in names.size():
		_add_frames(run.samples, rows, {
			"viewpoint": viewpoint, "process_usec": 1100, "tick_scripts_usec": 100,
			"tick_servers_usec": 300, "navigation_usec": 0,
			"crowd_in_frame_usec": 1000,
		})
	run.expected_size = Vector2i(1920, 1080)
	run.rendered_size = run.expected_size
	run.machine = {"chip": "Apple M1 Pro"}
	run.engine = {
		"build": "release", "renderer": "mobile", "project_renderer": "mobile", "driver": "metal",
	}
	run.load_s = 3.0
	run.peak_resident_mb = 300.0
	run.peak_footprint_mb = 500.0
	return run


## The pictures of a viewpoint came 120 times per second, but the first ones stayed for 25 ms.
func _show(run: FrameReport.Run, viewpoint: int, pictures: int, late: int) -> void:
	var times: PackedFloat64Array = []
	var time: float = 100.0
	for index: int in pictures:
		time += 0.025 if index < late else 1.0 / 120.0
		times.append(time)
	run.on_screen_at[viewpoint] = FrameShown.summary(times, 100.0, time)


## Without presenting, a frame takes as long as the GPU needs for it.
func _set_gpu_ms(run: FrameReport.Run, gpu_ms: float) -> void:
	run.samples.gpu_span_ms.fill(gpu_ms)
	run.samples.gpu_added_ms.fill(gpu_ms)
	run.samples.frame_usec.fill(roundi(gpu_ms * 1000.0))


## Adds frames that take `gpu_ms` on the GPU, and as long from one to the next if nothing
## else is given.
func _add_drawn(
	run: FrameReport.Run, rows: int, viewpoint: int, gpu_ms: float, frame_usec: int = 0
) -> void:
	_add_frames(run.samples, rows, {
		"viewpoint": viewpoint, "gpu_span_ms": gpu_ms, "gpu_added_ms": gpu_ms,
		"frame_usec": frame_usec if frame_usec > 0 else roundi(gpu_ms * 1000.0),
	})


func _through_file(result: Dictionary) -> Dictionary:
	return JSON.parse_string(JSON.stringify(result))


func _assert_only_miss(runs: Runs, missed: String) -> void:
	var result: Dictionary = runs.result()
	for key: String in result["verdicts"]:
		assert_eq(result["verdicts"][key]["pass"], key != missed, "%s, expected miss: %s" % [key, missed])
	assert_eq(FrameLimits.exit_code(result["verdicts"]), FrameLimits.EXIT_MISSED)
	assert_eq(FrameReport.exit_code(result), FrameLimits.EXIT_MISSED)


func _assert_no_pass_for_times(runs: Runs) -> void:
	var result: Dictionary = runs.result()
	for key: String in ["late_pictures", "graphics", "crowd", "physics_navigation", "other_logic"]:
		assert_null(result["verdicts"][key]["pass"], key)
	assert_false(result["passed"])
	assert_false(result["valid_for_criteria"])


func _assert_does_not_count(result: Dictionary, message: String) -> void:
	assert_false(result["valid_for_criteria"], message)
	assert_false(result["criteria_met"], message)
	assert_eq(FrameReport.exit_code(result), FrameLimits.EXIT_ERROR, message)
	var table: String = FrameReport.table(result)
	assert_string_contains(table, "NOT VALID FOR THE CRITERIA")
	assert_string_contains(table.get_slice("\nResult: ", 1), "does not count for the criteria")


func _assert_row(result: Dictionary, pattern: String) -> void:
	var table: String = FrameReport.table(result)
	assert_not_null(RegEx.create_from_string(pattern).search(table), "%s in\n%s" % [pattern, table])
