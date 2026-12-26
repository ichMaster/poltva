class_name CaptureTool
extends Node
## Saves a picture of every viewpoint and quits, when the app is started with
##   -- --capture=<absolute folder> [--capture-states=working,drought,surge]
##      [--capture-views=z5,z6_dam]   the viewpoints of the other zones whose names begin with one
##                                    of these words, instead of the five of the hall. Without
##                                    states each is taken in all states in which one can be there.
## Exit code 0, or 1 if a picture could not be saved. Without --capture it does nothing.

const PICTURE_SIZE: Vector2i = Vector2i(1920, 1080)
const STATES: Dictionary[String, WaterSystem.State] = {
	"drought": WaterSystem.State.DROUGHT,
	"working": WaterSystem.State.WORKING,
	"surge": WaterSystem.State.SURGE,
}

## Frames of 1/60 s. If frames are shorter, the tool waits for as much time.
@export var settle_frames: int = 90
## After a change of the water, which also changes the light.
@export var settle_frames_after_water: int = 180
## A viewpoint that the water covers is raised this far above it.
@export var height_above_water_m: float = 0.4

var _capturing: bool = false


class Request:
	var folder: String = ""
	## Empty: the working state in the hall, and all possible ones in the other zones.
	var states: PackedStringArray = []
	## Beginnings of names of viewpoints. Empty: the five of the hall.
	var views: PackedStringArray = []
	## Not empty if the arguments cannot be carried out.
	var error: String = ""

	## The viewpoints to take in each state, by the name of the state.
	func pictures() -> Dictionary[String, Array]:
		var result: Dictionary[String, Array] = {}
		var is_hall: bool = views.is_empty()
		var wanted: PackedStringArray = states
		if wanted.is_empty():
			wanted = PackedStringArray(["working"]) if is_hall else PackedStringArray(STATES.keys())
		for state: String in wanted:
			var found: Array[Dictionary] = HallLayout.viewpoints()
			if not is_hall:
				found = HallLayout.zone_viewpoints().filter(
					func(viewpoint: Dictionary) -> bool:
						var fits: Callable = func(word: String) -> bool: return String(viewpoint["name"]).begins_with(word)
						return Array(views).any(fits) and state in (viewpoint["water"] as Array)
				)
			if not found.is_empty():
				result[state] = found
		return result


func _ready() -> void:
	var request: Request = parse_arguments(OS.get_cmdline_user_args())
	if request != null:
		get_tree().quit(await capture(request))


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST and _capturing:
		printerr("Capture: the window was closed before the last picture")
		get_tree().quit(1)


## Returns null if no capture is asked for. Skips arguments meant for other tools.
static func parse_arguments(arguments: PackedStringArray) -> Request:
	var request: Request = Request.new()
	var asked: bool = false
	for argument: String in arguments:
		var value: String = argument.substr(argument.find("=") + 1)
		if argument.begins_with("--capture="):
			asked = true
			request.folder = value
		elif argument.begins_with("--capture-states="):
			request.states = value.split(",", false)
			if request.states.is_empty():
				request.error = "no water state is given"
		elif argument.begins_with("--capture-views="):
			request.views = value.split(",", false)
	if not asked:
		return null
	if not request.folder.is_absolute_path():
		request.error = "the folder must be an absolute path, not \"%s\"" % request.folder
	elif request.pictures().is_empty() and request.error.is_empty():
		request.error = "no viewpoint fits %s" % ", ".join(request.views)
	for view: String in request.views:
		if not HallLayout.zone_viewpoints().any(func(viewpoint: Dictionary) -> bool:
				return String(viewpoint["name"]).begins_with(view)):
			request.error = "no viewpoint fits %s" % view
	for state: String in request.states:
		if not STATES.has(state):
			request.error = "unknown water state \"%s\"" % state
	return request


func is_capturing() -> bool:
	return _capturing


## Takes all the pictures and returns the exit code.
func capture(request: Request) -> int:
	if request.error.is_empty() and DirAccess.make_dir_recursive_absolute(request.folder) != OK:
		request.error = "cannot create the folder " + request.folder
	if not request.error.is_empty():
		printerr("Capture: ", request.error)
		return 1
	_capturing = true
	get_tree().call_group("probe_ui", "hide")
	get_tree().call_group("probe_camera", "set_controls_enabled", false)
	_set_picture_size()
	var pictures: Dictionary[String, Array] = request.pictures()
	for state: String in pictures:
		for viewpoint: Dictionary in pictures[state]:
			await _settle(_set_water(STATES[state]), viewpoint)
			var path: String = request.folder.path_join("%s_%s.png" % [state, viewpoint["name"]])
			var error: String = _save(_take_picture(), path)
			if not error.is_empty():
				printerr("Capture: %s: %s" % [path, error])
				_capturing = false
				return 1
			print("Captured ", path)
	_capturing = false
	return 0


## Returns how many frames the picture needs to settle. The lamps start a surge bright and
## fail later, so every picture of a surge starts it again and shows its bright phase.
func _set_water(state: WaterSystem.State) -> int:
	var changes: bool = state != WaterSystem.get_state() or state == WaterSystem.State.SURGE
	if state == WaterSystem.State.SURGE:
		WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	WaterSystem.set_state_immediately(state)
	return settle_frames_after_water if changes else settle_frames


func _settle(frames: int, viewpoint: Dictionary) -> void:
	_place_camera(viewpoint)
	var time_left_s: float = frames / 60.0
	var frames_left: int = frames
	while frames_left > 0 or time_left_s > 0.0:
		await get_tree().process_frame
		frames_left -= 1
		time_left_s -= get_process_delta_time()
		# macOS stops drawing a window that is covered by others.
		if not DisplayServer.window_can_draw():
			_draw_now()


func _place_camera(viewpoint: Dictionary) -> void:
	var from: Vector3 = HallLayout.vector(viewpoint["position"])
	from.y = maxf(from.y, WaterSystem.get_height() + height_above_water_m)
	get_viewport().get_camera_3d().look_at_from_position(
		from, HallLayout.vector(viewpoint["target"])
	)


## Makes the engine draw at the size of the picture, whatever the size of the window and
## the scaling of the display.
func _set_picture_size() -> void:
	var window: Window = get_tree().root
	window.content_scale_mode = Window.CONTENT_SCALE_MODE_VIEWPORT
	window.content_scale_aspect = Window.CONTENT_SCALE_ASPECT_KEEP
	window.content_scale_size = PICTURE_SIZE


func _take_picture() -> Image:
	if DisplayServer.get_name() == "headless":
		return null
	_draw_now()
	return get_viewport().get_texture().get_image()


func _draw_now() -> void:
	RenderingServer.force_draw(false, get_process_delta_time())


## Returns what went wrong, or an empty string.
func _save(picture: Image, path: String) -> String:
	if picture == null or picture.is_empty():
		return "there is no picture; a run without a window does not draw"
	if picture.get_size() != PICTURE_SIZE:
		return "the picture is %s instead of %s" % [picture.get_size(), PICTURE_SIZE]
	picture.convert(Image.FORMAT_RGB8)
	var result: Error = picture.save_png(path)
	return "" if result == OK else error_string(result)
