class_name FrameRecorder
extends Node
## Measures the level and says whether it keeps the limits. It goes through the viewpoints of the
## hall, through viewpoints in all zones, or runs along a way through them. Does nothing unless
## the app starts with --measure=<file> after "--"; see FrameOptions for the rest.
## Start it with tools/measure.sh, which also supplies the GPU times and the memory.
## Exit code 0: everything passes. 2: a limit is missed. 1: an error, a missing value, or a
## run that does not count for the criteria.
##
## One run cannot judge everything; FrameReport explains why. A run in a window leaves the
## graphics open. A run with GODOT_MTL_OFF_SCREEN=1, which Godot's Metal driver reads,
## measures only the graphics, and with --measure-window=<file> it completes that result. A walk
## needs only the run in a window: it looks for single long frames, not for the average cost.
##
## How the time of a frame is divided (Godot 4.7.2, Main::iteration and SceneTree):
##   physics_frame signal   scripts of a tick start
##   tween in the tick      scripts, deferred calls and timers of the tick are done;
##                          the navigation and physics servers follow
##   process_frame signal   ticks are done, scripts of the frame start; frame time is
##                          counted from one of these signals to the next
##   deferred by a tween    scripts, deferred calls, timers and tweens are done;
##                          the navigation server follows
##   frame_pre_draw         drawing starts
##   frame_post_draw        drawing on the main thread is done
## The monitors TIME_PROCESS, TIME_PHYSICS_PROCESS and TIME_NAVIGATION_PROCESS are of no
## use for averages: they hold the longest time of the last second, and TIME_PROCESS
## includes the drawing.

const RENDER_SIZE: Vector2i = Vector2i(1920, 1080)
const CROWD_MONITOR: StringName = &"poltva/crowd_usec"
const ENEMIES_MONITOR: StringName = &"poltva/enemies_usec"
const CHARACTERS_MONITOR: StringName = &"poltva/characters_usec"
const PLAYER_LAMP: PackedScene = preload("res://player/player_lamp.tscn")
const LIGHT_GRID_GROUP: StringName = &"light_grid"
const RESIDENTS_GROUP: StringName = &"figures"
const HOLD_BRIGHT: StringName = &"hold_bright_phase"
## Left out after each move of the camera, but its longest frame is reported.
const SETTLE_SECONDS: float = 1.0
## The same if the water is put at another level as well: lamps, mist and people follow it.
const SETTLE_SECONDS_AFTER_WATER: float = 4.0
## How many pipelines the engine has compiled, by what asked for them. Those that it compiles in
## the background to replace a slower one hold nothing up and are left out.
const PIPELINE_COUNTERS: Array[RenderingServer.RenderingInfo] = [
	RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_CANVAS,
	RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_MESH,
	RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_SURFACE,
	RenderingServer.RENDERING_INFO_PIPELINE_COMPILATIONS_DRAW,
]
## Every change between two water states, from the working state that the scene starts in.
const WATER_ROUTE: Array[WaterSystem.State] = [
	WaterSystem.State.DROUGHT, WaterSystem.State.SURGE, WaterSystem.State.WORKING,
	WaterSystem.State.SURGE, WaterSystem.State.DROUGHT, WaterSystem.State.WORKING,
]
## Keeps the camera out of the water where the water covers a viewpoint.
const HEIGHT_ABOVE_WATER_M: float = 0.4
## Room for this many frames per second. With vertical sync no display comes close.
const RESERVED_FPS: int = 2000
const RESERVED_FPS_VSYNC: int = 250
## Lets the GPU end the last frames, so that their times are known.
const GPU_FINISH_SECONDS: float = 0.5
## GPU times for less than this share of the frames are not enough to judge by.
const GPU_COVERAGE: float = 0.99
## Godot's Metal driver presents only one frame per second if this is exactly "1".
const OFF_SCREEN_VARIABLE: String = "GODOT_MTL_OFF_SCREEN"
## A tween this long never ends during a run.
const ENDLESS_S: float = 1e7
const NO_CHANGE: int = -1


class Phase:
	enum Kind { WARMUP, SETTLE, COUNT, GPU_FINISH }
	var kind: Kind
	var viewpoint: int
	var seconds: float
	## A WaterSystem.State to go to at the start, or NO_CHANGE.
	var water: int = NO_CHANGE

	func _init(new_kind: Kind, new_viewpoint: int, new_seconds: float) -> void:
		kind = new_kind
		viewpoint = new_viewpoint
		seconds = new_seconds


var _run: FrameReport.Run
var _samples: FrameSamples
## The result of the run in a window, if this run completes it.
var _window_result: Dictionary = {}
var _phases: Array[Phase] = []
var _phase_index: int = -1
var _phase_end_usec: int = 0
var _viewport_rid: RID
var _tweens: Array[Tween] = []
## The light of the player's lamp at the camera, or null if no part of the run needs it.
var _lamp: SpotLight3D
var _measuring: bool = false
var _recording: bool = false
## Those of the monitors above that the level has.
var _crowd_monitors: Array[StringName] = []
var _others_monitors: Array[StringName] = []
var _grew: bool = false

# The frame that is being recorded.
var _label: int = FrameSamples.SETTLING
var _frame_start_usec: int = 0
var _frame_start_unix_s: float = 0.0
var _scripts_start_usec: int = 0
var _scripts_end_usec: int = 0
var _draw_start_usec: int = 0
var _tick_start_usec: int = 0
var _tick_scripts_end_usec: int = 0
var _tick_open: bool = false
var _drawn: bool = false
var _ticks: int = 0
var _process_usec: int = 0
var _tick_scripts_usec: int = 0
var _tick_servers_usec: int = 0
var _navigation_usec: int = 0
var _draw_usec: int = 0
var _recorder_usec: int = 0
var _crowd_in_frame_usec: int = 0
var _crowd_in_ticks_usec: int = 0
var _others_in_frame_usec: int = 0
var _others_in_ticks_usec: int = 0
## What the monitors showed when they were read last.
var _crowd_total_usec: int = 0
var _others_total_usec: int = 0
var _draw_calls: int = 0
var _primitives: int = 0
var _pipelines: int = 0
var _pipelines_before: int = 0
var _render_cpu_ms: float = 0.0
var _engine_gpu_ms: float = 0.0


func _ready() -> void:
	var options: FrameOptions = FrameOptions.parse(
		OS.get_cmdline_user_args(), HallLayout.viewpoints().size()
	)
	if options != null:
		_start(options)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and _measuring:
		_fail.call_deferred("the window was closed before the end")


## True from the start of a measurement until the app quits.
func is_measuring() -> bool:
	return _measuring


## The steps of a run. A tour shares the time equally between the viewpoints.
static func plan(options: FrameOptions, viewpoint_count: int) -> Array[Phase]:
	var viewpoints: Array[int] = []
	if options.viewpoint == FrameOptions.TOUR:
		viewpoints.assign(range(viewpoint_count))
	else:
		viewpoints.append(options.viewpoint - 1)
	var rounds: int = WATER_ROUTE.size() if options.water == FrameOptions.WATER_ALL else 1
	var seconds: float = options.seconds / (rounds * viewpoints.size())

	var phases: Array[Phase] = [Phase.new(Phase.Kind.WARMUP, viewpoints[0], options.warmup_seconds)]
	for round_index: int in rounds:
		var starts_round: bool = true
		for viewpoint: int in viewpoints:
			if viewpoint != phases[-1].viewpoint:
				phases.append(Phase.new(Phase.Kind.SETTLE, viewpoint, SETTLE_SECONDS))
				_change_water(phases[-1], rounds, round_index, starts_round)
				starts_round = false
			phases.append(Phase.new(Phase.Kind.COUNT, viewpoint, seconds))
			_change_water(phases[-1], rounds, round_index, starts_round)
			starts_round = false
	phases.append(Phase.new(Phase.Kind.GPU_FINISH, viewpoints[-1], GPU_FINISH_SECONDS))
	return phases


## The steps of a run through the zones. The camera settles, and the water changes, outside the
## counted time. Along a way the camera runs on into the next leg without a pause if it can.
static func plan_by_zone(stops: Array[FrameStop], warmup_seconds: float) -> Array[Phase]:
	var phases: Array[Phase] = [Phase.new(Phase.Kind.WARMUP, 0, warmup_seconds)]
	phases[0].water = FrameOptions.WATER_STATES[stops[0].water]
	for index: int in stops.size():
		var stop: FrameStop = stops[index]
		if index > 0:
			var before: FrameStop = stops[index - 1]
			if stop.water != before.water:
				phases.append(Phase.new(Phase.Kind.SETTLE, index, SETTLE_SECONDS_AFTER_WATER))
				phases[-1].water = FrameOptions.WATER_STATES[stop.water]
			elif not stop.goes_on_from(before):
				phases.append(Phase.new(Phase.Kind.SETTLE, index, SETTLE_SECONDS))
		phases.append(Phase.new(Phase.Kind.COUNT, index, stop.seconds))
	phases.append(Phase.new(Phase.Kind.GPU_FINISH, stops.size() - 1, GPU_FINISH_SECONDS))
	return phases


static func _change_water(phase: Phase, rounds: int, round_index: int, applies: bool) -> void:
	if applies and rounds > 1:
		phase.water = WATER_ROUTE[round_index]


func _start(options: FrameOptions) -> void:
	_measuring = true
	_run = FrameReport.Run.new()
	_run.options = options
	if options.error.is_empty() and DisplayServer.get_name() == "headless":
		options.error = "a run without a window draws nothing that could be measured"
	_run.off_screen = OS.get_environment(OFF_SCREEN_VARIABLE) == "1"
	if options.error.is_empty():
		options.error = _read_window_result(options.window_result_path)
	if options.error.is_empty():
		options.error = _clear_output(options.output_path)
	if not options.error.is_empty():
		_fail(options.error)
		return
	if options.walk:
		_run.stops = FrameStop.on_the_walk(options.zones)
	elif options.by_zone():
		_run.stops = FrameStop.in_zones(options.zones, options.seconds)
	else:
		_run.stops = FrameStop.in_hall()
	for stop: FrameStop in _run.stops:
		_run.viewpoint_names.append(stop.name)
	if options.by_zone():
		_phases = plan_by_zone(_run.stops, options.warmup_seconds)
		_run.lamps_held_bright = put_water(_phases[0].water as WaterSystem.State)
	else:
		_phases = plan(options, _run.stops.size())
	_set_up_view()
	if FrameOptions.WATER_STATES.has(options.water):
		_run.lamps_held_bright = put_water(FrameOptions.WATER_STATES[options.water])
		if options.water == "surge" and not _run.lamps_held_bright:
			_run.warnings.append("the lamps fail during the surge, so later viewpoints are dark")
	_place_camera(_phases[0].viewpoint)
	RenderingServer.frame_post_draw.connect(_on_first_frame_drawn, CONNECT_ONE_SHOT)


## Puts the water at the level of a state for a whole run. In a surge the lamps fail some
## seconds after the water stands, and the later viewpoints of a tour would be measured in the
## dark. So the lamps are kept in their bright phase, which costs the most. Returns whether
## that was needed and worked. A soak run changes the water in another way and keeps the
## failure of the lamps.
func put_water(state: WaterSystem.State) -> bool:
	var held: bool = false
	if state == WaterSystem.State.SURGE:
		for grid: Node in get_tree().get_nodes_in_group(LIGHT_GRID_GROUP):
			grid.set(HOLD_BRIGHT, true)
			held = grid.get(HOLD_BRIGHT) == true
	WaterSystem.set_state_immediately(state)
	return held


## Read before the measurement, so that a missing file does not cost a minute.
func _read_window_result(path: String) -> String:
	if path.is_empty():
		return ""
	if not _run.off_screen:
		return "a run that adds the graphics needs %s=1" % OFF_SCREEN_VARIABLE
	if not FileAccess.file_exists(path):
		return "there is no result of the run in a window at " + path
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	if parsed is not Dictionary or not parsed.has("verdicts"):
		return "%s holds no result" % path
	_window_result = parsed
	return ""


## Removes an older result, so that a run that breaks off cannot leave it behind.
func _clear_output(path: String) -> String:
	if FileAccess.file_exists(path) and DirAccess.remove_absolute(path) != OK:
		return "cannot replace " + path
	var error: Error = DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	return "" if error == OK else "cannot create the folder of " + path


func _set_up_view() -> void:
	_hide_interface()
	get_tree().call_group("probe_camera", "set_controls_enabled", false)
	var window: Window = get_tree().root
	window.mode = Window.MODE_WINDOWED
	window.size = RENDER_SIZE
	# macOS stops drawing a window that is covered by others.
	window.always_on_top = true
	# The engine draws at this size and only the finished picture is scaled to the window,
	# so neither Retina scaling nor the size of the window changes the work.
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	window.content_scale_size = RENDER_SIZE
	window.content_scale_factor = 1.0
	if not is_equal_approx(window.scaling_3d_scale, 1.0):
		_run.warnings.append("the 3D scale of the project, %s, was replaced by 1" % (
			window.scaling_3d_scale
		))
		window.scaling_3d_scale = 1.0
	if _run.options.empty:
		get_viewport().get_camera_3d().cull_mask = 0
	if _run.options.lamp or _run.stops.any(func(stop: FrameStop) -> bool: return stop.lamp):
		_add_lamp()
	Engine.max_fps = 0
	OS.low_processor_usage_mode = false
	DisplayServer.window_set_vsync_mode(
		DisplayServer.VSYNC_ENABLED if _run.options.vsync else DisplayServer.VSYNC_DISABLED
	)


## The light of the player's lamp at the camera, without the player and without its charge.
func _add_lamp() -> void:
	var lamp: Node = PLAYER_LAMP.instantiate()
	var light: SpotLight3D = lamp.get_node("Light")
	light.owner = null
	light.reparent(get_viewport().get_camera_3d(), false)
	light.show()
	_lamp = light
	lamp.free()


func _hide_interface() -> void:
	get_tree().call_group("probe_ui", "hide")


func _place_camera(viewpoint: int, elapsed_s: float = 0.0) -> void:
	var stop: FrameStop = _run.stops[viewpoint]
	get_viewport().get_camera_3d().global_transform = stop.view_at(
		elapsed_s, WaterSystem.get_height() + HEIGHT_ABOVE_WATER_M
	)
	if _lamp != null:
		_lamp.visible = stop.lamp or _run.options.lamp


func _on_first_frame_drawn() -> void:
	_run.engine_start_s = Time.get_ticks_usec() / 1e6
	_run.load_s = Time.get_unix_time_from_system() - _run.options.launched_unix_s
	_begin.call_deferred()


func _begin() -> void:
	_run.expected_size = RENDER_SIZE
	_run.machine = FrameMachine.describe()
	_run.engine = FrameMachine.engine()
	_run.load_before = FrameMachine.load_now()
	_viewport_rid = get_viewport().get_viewport_rid()
	RenderingServer.viewport_set_measure_render_time(_viewport_rid, true)
	_find_monitors()
	_samples = _run.samples
	var recorded_s: float = 0.0
	for phase: Phase in _phases:
		recorded_s += phase.seconds if phase.kind in [Phase.Kind.SETTLE, Phase.Kind.COUNT] else 0.0
	_samples.reserve(ceili(recorded_s) * (
		RESERVED_FPS_VSYNC if _run.options.vsync else RESERVED_FPS
	))
	get_tree().physics_frame.connect(_on_physics_frame)
	get_tree().process_frame.connect(_on_process_frame)
	RenderingServer.frame_pre_draw.connect(_on_pre_draw)
	RenderingServer.frame_post_draw.connect(_on_post_draw)
	_add_tween(Tween.TWEEN_PROCESS_PHYSICS, _on_tick_scripts_done)
	_add_tween(Tween.TWEEN_PROCESS_IDLE, _on_process_tween)


func _find_monitors() -> void:
	_crowd_monitors = _present([CROWD_MONITOR])
	_others_monitors = _present([ENEMIES_MONITOR, CHARACTERS_MONITOR])
	_read_people()


func _present(monitors: Array[StringName]) -> Array[StringName]:
	return monitors.filter(Performance.has_custom_monitor)


## Tweens run after all scripts and timers. This one is older than most, and what runs
## after it in a tick counts as physics.
func _add_tween(mode: Tween.TweenProcessMode, step: Callable) -> void:
	var tween: Tween = create_tween().set_process_mode(mode)
	tween.set_pause_mode(Tween.TWEEN_PAUSE_PROCESS).set_ignore_time_scale(true)
	tween.tween_method(step, 0.0, 1.0, ENDLESS_S)
	_tweens.append(tween)


func _on_physics_frame() -> void:
	var now: int = Time.get_ticks_usec()
	_close_tick(now)
	_tick_open = true
	_ticks += 1
	_tick_start_usec = now
	_tick_scripts_end_usec = now


func _on_tick_scripts_done(_progress: float) -> void:
	var now: int = Time.get_ticks_usec()
	_tick_scripts_usec += now - _tick_start_usec
	var used: Vector2i = _read_people()
	_crowd_in_ticks_usec += used.x
	_others_in_ticks_usec += used.y
	_tick_scripts_end_usec = Time.get_ticks_usec()
	_recorder_usec += _tick_scripts_end_usec - now


func _close_tick(now: int) -> void:
	if _tick_open:
		_tick_servers_usec += now - _tick_scripts_end_usec
		_tick_open = false


func _on_process_frame() -> void:
	var now: int = Time.get_ticks_usec()
	_close_tick(now)
	if _recording and _frame_start_usec > 0:
		_store_frame(now)
	_frame_start_usec = now
	_frame_start_unix_s = Time.get_unix_time_from_system()
	_ticks = 0
	_crowd_in_frame_usec = 0
	_crowd_in_ticks_usec = 0
	_others_in_frame_usec = 0
	_others_in_ticks_usec = 0
	_tick_scripts_usec = 0
	_tick_servers_usec = 0
	_drawn = false
	_process_usec = 0
	_navigation_usec = 0
	_draw_usec = 0
	_recorder_usec = 0
	if now >= _phase_end_usec:
		_next_phase(now)
	elif _recording:
		_run_on(now)
	_scripts_start_usec = Time.get_ticks_usec()
	_recorder_usec = _scripts_start_usec - now


## Moves the camera if this part of the run has a way. While it settles before a leg it stands
## where that begins.
func _run_on(now: int) -> void:
	var phase: Phase = _phases[_phase_index]
	if phase.kind == Phase.Kind.COUNT and _run.stops[phase.viewpoint].way != null:
		_place_camera(phase.viewpoint, phase.seconds - (_phase_end_usec - now) / 1e6)


func _on_process_tween(_progress: float) -> void:
	_on_scripts_done.call_deferred()


func _on_scripts_done() -> void:
	var now: int = Time.get_ticks_usec()
	_process_usec = now - _scripts_start_usec
	var used: Vector2i = _read_people()
	_crowd_in_frame_usec = used.x
	_others_in_frame_usec = used.y
	_scripts_end_usec = Time.get_ticks_usec()
	_recorder_usec += _scripts_end_usec - now


func _on_pre_draw() -> void:
	_draw_start_usec = Time.get_ticks_usec()
	if _process_usec > 0:
		_navigation_usec = _draw_start_usec - _scripts_end_usec


func _on_post_draw() -> void:
	var now: int = Time.get_ticks_usec()
	_drawn = true
	_draw_usec = now - _draw_start_usec
	_render_cpu_ms = (
		RenderingServer.viewport_get_measured_render_time_cpu(_viewport_rid)
		+ RenderingServer.get_frame_setup_time_cpu()
	)
	_engine_gpu_ms = RenderingServer.viewport_get_measured_render_time_gpu(_viewport_rid)
	_draw_calls = RenderingServer.get_rendering_info(
		RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME
	)
	_primitives = RenderingServer.get_rendering_info(
		RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME
	)
	var compiled: int = 0
	for counter: RenderingServer.RenderingInfo in PIPELINE_COUNTERS:
		compiled += RenderingServer.get_rendering_info(counter)
	_pipelines = compiled - _pipelines_before
	_pipelines_before = compiled
	_recorder_usec += Time.get_ticks_usec() - now


## What the crowd, and the enemies with the characters, have used since the last call. They work in
## the frames and in the ticks, so this is read at the end of both.
func _read_people() -> Vector2i:
	var crowd: int = _total_of(_crowd_monitors)
	var others: int = _total_of(_others_monitors)
	var used: Vector2i = Vector2i(crowd - _crowd_total_usec, others - _others_total_usec)
	_crowd_total_usec = crowd
	_others_total_usec = others
	return used


func _total_of(monitors: Array[StringName]) -> int:
	var total: int = 0
	for monitor: StringName in monitors:
		total += int(Performance.get_custom_monitor(monitor))
	return total


func _store_frame(now: int) -> void:
	_grew = _samples.begin_row() or _grew
	var row: int = _samples.count
	_samples.viewpoint[row] = _label
	_samples.start_unix_s[row] = _frame_start_unix_s
	_samples.frame_usec[row] = now - _frame_start_usec
	_samples.ticks[row] = _ticks
	_samples.process_usec[row] = _process_usec
	_samples.tick_scripts_usec[row] = _tick_scripts_usec
	_samples.tick_servers_usec[row] = _tick_servers_usec
	_samples.navigation_usec[row] = _navigation_usec
	_samples.draw_usec[row] = _draw_usec
	_samples.recorder_usec[row] = _recorder_usec
	_samples.crowd_in_frame_usec[row] = _crowd_in_frame_usec
	_samples.crowd_in_ticks_usec[row] = _crowd_in_ticks_usec
	_samples.others_in_frame_usec[row] = _others_in_frame_usec
	_samples.others_in_ticks_usec[row] = _others_in_ticks_usec
	_samples.draw_calls[row] = _draw_calls
	_samples.primitives[row] = _primitives
	_samples.pipelines[row] = _pipelines
	_samples.render_cpu_ms[row] = _render_cpu_ms
	_samples.gpu_span_ms[row] = _engine_gpu_ms
	_samples.count = row + 1
	if _label != FrameSamples.SETTLING and not _drawn:
		_run.undrawn_frames += 1


func _next_phase(now: int) -> void:
	_end_phase()
	_phase_index += 1
	if _phase_index >= _phases.size():
		_phase_end_usec = 1 << 62
		_finish.call_deferred()
		return
	var phase: Phase = _phases[_phase_index]
	_phase_end_usec = now + roundi(phase.seconds * 1e6)
	_recording = phase.kind in [Phase.Kind.SETTLE, Phase.Kind.COUNT]
	_label = phase.viewpoint if phase.kind == Phase.Kind.COUNT else FrameSamples.SETTLING
	# _start() has put the water of the warm-up there already.
	if phase.water != NO_CHANGE and phase.kind != Phase.Kind.WARMUP:
		if _run.options.by_zone():
			_run.lamps_held_bright = put_water(phase.water as WaterSystem.State) or _run.lamps_held_bright
		else:
			_move_water(phase.water as WaterSystem.State)
	if _phase_index == 1:
		_run.pipelines_at_start = _pipelines_before
	if phase.kind == Phase.Kind.SETTLE:
		_hide_interface()
		_place_camera(phase.viewpoint)
	else:
		_run_on(now)


func _end_phase() -> void:
	if _phase_index < 0 or _phases[_phase_index].kind != Phase.Kind.COUNT:
		return
	_run.water_at[_phases[_phase_index].viewpoint] = _water()
	_note_video_memory("total", RenderingServer.RENDERING_INFO_VIDEO_MEM_USED)
	_note_video_memory("textures", RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED)
	_note_video_memory("buffers", RenderingServer.RENDERING_INFO_BUFFER_MEM_USED)
	_run.engine_physics_max_ms = maxf(
		_run.engine_physics_max_ms if is_finite(_run.engine_physics_max_ms) else 0.0,
		Performance.get_monitor(Performance.TIME_PHYSICS_PROCESS) * 1000.0
	)


func _note_video_memory(key: String, info: RenderingServer.RenderingInfo) -> void:
	var megabytes: float = RenderingServer.get_rendering_info(info) / 1048576.0
	_run.video_memory[key] = maxf(_run.video_memory.get(key, 0.0), megabytes)


## A long soak run lets the water flow. A short one could not wait for it.
func _move_water(state: WaterSystem.State) -> void:
	var round_s: float = _run.options.seconds / WATER_ROUTE.size()
	if round_s > WaterSystem.BALANCE.water_transition_s:
		WaterSystem.request_state(state)
	else:
		WaterSystem.set_state_immediately(state)


func _finish() -> void:
	_stop_recording()
	if _grew:
		_run.warnings.append("more frames than expected; some frames include growing the arrays")
	_run.residents = get_tree().get_node_count_in_group(RESIDENTS_GROUP)
	_run.ticks_per_second = Engine.physics_ticks_per_second
	_run.water = _run.options.water if _run.options.water == FrameOptions.WATER_ALL else _water()
	if _run.options.by_zone():
		_run.water = FrameReport.WATER_BY_ZONE
	_run.vsync_on = DisplayServer.window_get_vsync_mode() != DisplayServer.VSYNC_DISABLED
	var picture: Image = get_viewport().get_texture().get_image()
	_run.rendered_size = Vector2i((
		Vector2(picture.get_size()) * get_viewport().scaling_3d_scale
	).round())
	_run.load_after = FrameMachine.load_now()
	var cores: int = OS.get_processor_count()
	_run.machine_busy = (
		FrameMachine.is_busy(_run.load_before, cores) or FrameMachine.is_busy(_run.load_after, cores)
	)
	_collect_memory()
	_collect_gpu_times()
	_collect_shown_pictures()
	_collect_gpu_use()
	_deliver()


func _deliver() -> void:
	var result: Dictionary = FrameReport.build(_run)
	if not _window_result.is_empty():
		var mismatch: String = FrameReport.mismatch(_window_result, result)
		if not mismatch.is_empty():
			print(FrameReport.table(result))
			_fail(mismatch)
			return
		result = FrameReport.combine(_window_result, result)
	print(FrameReport.table(result))
	var error: String = _save(result, _run.options.output_path)
	if not error.is_empty():
		_fail(error)
		return
	print("Saved ", _run.options.output_path)
	get_tree().quit(FrameReport.exit_code(result))


## The name of the state in which the water stands, or an empty string while it moves.
func _water() -> String:
	if WaterSystem.is_moving():
		return ""
	return FrameOptions.WATER_STATES.find_key(WaterSystem.get_state())


func _stop_recording() -> void:
	get_tree().physics_frame.disconnect(_on_physics_frame)
	get_tree().process_frame.disconnect(_on_process_frame)
	RenderingServer.frame_pre_draw.disconnect(_on_pre_draw)
	RenderingServer.frame_post_draw.disconnect(_on_post_draw)
	for tween: Tween in _tweens:
		tween.kill()


func _collect_memory() -> void:
	_run.peak_footprint_mb = FrameMachine.peak_footprint_mb()
	_run.peak_resident_mb = FrameMachine.parse_peak_resident_mb(
		FileAccess.get_file_as_string(_run.options.memory_path)
		if FileAccess.file_exists(_run.options.memory_path) else ""
	)
	# A release build does not count these and gives zero.
	if OS.get_static_memory_usage() > 0:
		_run.static_mb = OS.get_static_memory_usage() / 1048576.0
		_run.static_peak_mb = OS.get_static_memory_peak_usage() / 1048576.0


## The engine's own GPU times are zero on Metal. They are kept only for a driver that has
## them, and never taken for a measurement if they are zero. The engine has one time per
## frame, which then stands for both of FrameGpuTimes.
func _collect_gpu_times() -> void:
	if FileAccess.file_exists(_run.options.gpu_log_path):
		_samples.read_gpu_log(FileAccess.get_file_as_string(_run.options.gpu_log_path))
		_run.gpu_source = "Metal command buffers"
	elif FrameStats.median(_samples.float_column(_samples.gpu_span_ms)) > 0.0:
		_samples.gpu_added_ms = _samples.gpu_span_ms.duplicate()
		_run.gpu_source = "engine time stamps of the viewport"
	else:
		_forget_gpu_times("the engine gives no GPU times on Metal; start the app with tools/measure.sh")
		return
	var known: float = _samples.known_gpu_share()
	if known < GPU_COVERAGE:
		_forget_gpu_times("GPU times are known for only %d %% of the frames" % floori(known * 100.0))


func _forget_gpu_times(reason: String) -> void:
	_samples.gpu_span_ms.fill(NAN)
	_samples.gpu_added_ms.fill(NAN)
	_run.gpu_missing_reason = reason


func _collect_shown_pictures() -> void:
	if not FileAccess.file_exists(_run.options.shown_log_path) or _samples.count == 0:
		return
	var times: PackedFloat64Array = FrameShown.parse(
		FileAccess.get_file_as_string(_run.options.shown_log_path)
	)
	var starts: PackedFloat64Array = _samples.frame_starts()
	_run.on_screen = FrameShown.summary(times, starts[0], starts[-1])
	for viewpoint: int in _run.viewpoint_names.size():
		var rows: PackedInt32Array = _samples.rows_of(viewpoint)
		if not rows.is_empty():
			_run.on_screen_at[viewpoint] = FrameShown.summary(times, starts[rows[0]], starts[rows[-1]])


func _collect_gpu_use() -> void:
	if not FileAccess.file_exists(_run.options.gpu_use_log_path) or _samples.count == 0:
		return
	var use: FrameGpuUse = FrameGpuUse.parse(
		FileAccess.get_file_as_string(_run.options.gpu_use_log_path)
	)
	var starts: PackedFloat64Array = _samples.frame_starts()
	_run.gpu_use_log = use
	_run.gpu_use = use.between(starts[0], starts[-1], _samples.count)
	for viewpoint: int in _run.viewpoint_names.size():
		var rows: PackedInt32Array = _samples.rows_of(viewpoint)
		if not rows.is_empty():
			_run.gpu_use_at[viewpoint] = use.between(starts[rows[0]], starts[rows[-1] + 1], rows.size())


## Writes the file under another name first, so that a result is always complete.
func _save(result: Dictionary, path: String) -> String:
	var part: String = path + ".part"
	var file: FileAccess = FileAccess.open(part, FileAccess.WRITE)
	if file == null:
		return "cannot write " + part
	file.store_string(JSON.stringify(result, "\t", false) + "\n")
	var error: Error = file.get_error()
	file.close()
	if error == OK:
		error = DirAccess.rename_absolute(part, path)
	return "" if error == OK else "cannot write %s: %s" % [path, error_string(error)]


func _fail(message: String) -> void:
	printerr("Measure: ", message)
	get_tree().quit(FrameLimits.EXIT_ERROR)
