class_name TeaserFilm
extends Node
## Plays the shots of film.plan one after the other. tools/make_teaser.sh calls it for the film and for
## single pictures:
##   godot --path . --rendering-method forward_plus --fixed-fps 120 res://teaser/film/film.tscn -- [arguments]
##       --shot 07_town        only this shot
##       --size 1920x1080      of the pictures. One that is higher than wide is framed by "upright" of the plan
##       --rate 30             pictures in a second
##       --exposures 4         so many moments make one picture. --fixed-fps has to be rate times exposures
##       --from 1.0 --to 2.0   a part of the shot
##       --at 0.5,1.0          only the pictures at these times of the shot
##       --heads               tells where Myroslava's head is in every picture: column, row, height, angle
##       --out file            the pictures as a film without sound, nearly without loss; a folder with --at
##       --pieces              writes file.000.mkv, file.001.mkv ... with a second each, and goes on behind those
##                             that are there. So a run that was broken off is not lost
## A picture is the mean of its exposures in linear light. That gives moving things their blur and thin
## things smooth edges. The finished pictures go into ffmpeg through a pipe, so none lie on the disk.

const PLAN: String = "res://teaser/film/film.plan"
const SHOTS: String = "res://teaser/film/shots/%s.tscn"
## The fog and the reflections of the renderer need so many frames before they have settled.
const WARM_UP: int = 14
const WARM_UP_BETWEEN: int = 8
## Share of the time between two pictures in which the camera is open.
const SHUTTER: float = 0.6
## Where the camera looks in the exposures, in pixels: the edges get smooth.
const JITTER: Array[Vector2] = [Vector2(-0.125, -0.375), Vector2(0.375, -0.125), Vector2(-0.375, 0.125), Vector2(0.125, 0.375)]

## True while time passes without a picture. What is only seen need not follow then.
static var is_skipping: bool = false

var _plan: Array = []
var _shot: TeaserShot
var _number: int = -1
var _only: String = ""
var _from_s: float = 0.0
var _to_s: float = INF
var _at: PackedFloat64Array = []
var _rate: float = 30.0
var _exposures: int = 1
var _size: Vector2i = Vector2i(1920, 1080)
var _out: String = ""
var _in_pieces: bool = false
var _piece: int = 0
var _pipe: FileAccess
var _encoder: int = 0

var _picture: int = 0
var _exposure: int = 0
var _warm: int = 0
var _now_s: float = 0.0
var _is_finished: bool = false
var _her: TeaserFigure
var _face_angle: float = 180.0
var _face_at_s: float = 0.0
var _tells_heads: bool = false
var _written: int = 0
## How bright the last picture was, and whether this one has been made a second time.
var _bright: float = -1.0
## The field of view that the shot has asked for, before an upright picture changes it.
var _fov: float = 0.0
var _is_repeated: bool = false
var _began_ms: int = 0

@onready var _print: SubViewport = $Print
@onready var _sum: SubViewport = $Print/Sum
@onready var _stage: SubViewport = $Print/Sum/Stage
@onready var _add: ShaderMaterial = ($Print/Sum/Add as TextureRect).material
@onready var _grade: ShaderMaterial = ($Print/Grade as ColorRect).material


func _ready() -> void:
	_read_arguments()
	_plan = JSON.parse_string(FileAccess.get_file_as_string(PLAN))["shots"]
	for view: SubViewport in [_print, _sum, _stage] as Array[SubViewport]:
		view.size = _size
	RenderingServer.camera_attributes_set_dof_blur_quality(RenderingServer.DOF_BLUR_QUALITY_HIGH, true)
	RenderingServer.camera_attributes_set_dof_blur_bokeh_shape(RenderingServer.DOF_BOKEH_CIRCLE)
	TeaserSet.raise_quality(_stage)
	_began_ms = Time.get_ticks_msec()
	_next_shot()


func _read_arguments() -> void:
	var words: PackedStringArray = OS.get_cmdline_user_args()
	for i: int in words.size():
		var value: String = words[i + 1] if i + 1 < words.size() else ""
		match words[i]:
			"--shot": _only = value
			"--from": _from_s = float(value)
			"--to": _to_s = float(value)
			"--at": _at = value.split_floats(",")
			"--rate": _rate = float(value)
			"--exposures": _exposures = int(value)
			"--size": _size = Vector2i(int(value.get_slice("x", 0)), int(value.get_slice("x", 1)))
			"--heads": _tells_heads = true
			"--out": _out = value
			"--pieces": _in_pieces = true


func _next_shot() -> void:
	if _her != null:
		print("teaser: %s shows her from %.0f degrees, at %.2f s" % [_plan[_number]["name"], _face_angle, _face_at_s])
		_her = null
	if _shot != null:
		_shot.free()
		_shot = null
	_number += 1
	while _number < _plan.size() and _only != "" and _plan[_number]["name"] != _only:
		_number += 1
	if _number >= _plan.size():
		_end()
		return
	var entry: Dictionary = _plan[_number]
	_shot = (load(SHOTS % entry["name"]) as PackedScene).instantiate()
	_stage.add_child(_shot)
	TeaserSet.raise_quality(_stage)
	_shot.length_s = float(entry["to"]) - float(entry["from"])
	_shot.build()
	_shot.lay_over($Print/Poster as TextureRect, _size)
	_grade.set_shader_parameter(&"shape", float(_size.x) / float(_size.y) if _is_upright() else _shot.shape)
	_fov = _shot.camera.fov
	_shot.take_clocks()
	_her = _find_her()
	_face_angle = 180.0
	_shot.camera.make_current()
	_now_s = 0.0
	_picture = 0
	_exposure = 0
	_warm = WARM_UP
	_go_to(_time_of(0))
	if _in_pieces:
		_go_behind_pieces()


## Time passes in the same steps as when the pictures were made, so everybody is at the same place afterwards.
func _go_behind_pieces() -> void:
	_piece = 0
	while FileAccess.file_exists(_piece_file(_piece)):
		_piece += 1
	if _piece == 0:
		return
	is_skipping = true
	while _picture < _piece * roundi(_rate) and not _is_over(_picture):
		for exposure: int in _exposures:
			_show(_moment_of(_picture, exposure))
		_picture += 1
	is_skipping = false
	if _is_over(_picture):
		_next_shot()
	else:
		_show(_time_of(_picture))


func _piece_file(number: int) -> String:
	return "%s.%03d.mkv" % [_out, number]


func _moment_of(picture: int, exposure: int) -> float:
	return _before_cut(_time_of(picture), SHUTTER * float(exposure) / (_rate * float(_exposures)))


func _time_of(picture: int) -> float:
	return _at[picture] if not _at.is_empty() else _from_s + float(picture) / _rate


func _is_over(picture: int) -> bool:
	if not _at.is_empty():
		return picture >= _at.size()
	# Counted over the whole film, so that the cuts stay on the music.
	var from_s: float = float(_plan[_number]["from"])
	return picture >= roundi((from_s + _shot.length_s) * _rate) - roundi(from_s * _rate) or _time_of(picture) >= _to_s - 0.0001


func _is_cut(picture: int) -> bool:
	for cut_s: float in _shot.cuts:
		if _time_of(picture - 1) < cut_s - 0.0001 and _time_of(picture) >= cut_s - 0.0001:
			return true
	return false


## The moment of an exposure. No picture shows both sides of a cut.
func _before_cut(from_s: float, later_s: float) -> float:
	for cut_s: float in _shot.cuts:
		if from_s < cut_s - 0.0001 and from_s + later_s >= cut_s - 0.002:
			return maxf(from_s, cut_s - 0.002)
	return from_s + later_s


## Lets time pass in small steps without a picture.
func _go_to(time_s: float) -> void:
	is_skipping = true
	while _now_s + 1.0 / 30.0 < time_s:
		_show(_now_s + 1.0 / 30.0)
	is_skipping = false
	_show(time_s)


func _process(_delta: float) -> void:
	if _is_finished:
		_is_finished = false
		var is_kept: bool = _keep()
		_picture += 1 if is_kept else 0
		if not is_kept:
			_warm = 2
		elif _is_over(_picture):
			_next_shot()
		elif not _at.is_empty():
			_warm = WARM_UP_BETWEEN
			_go_to(_time_of(_picture))
		elif _is_cut(_picture):
			_warm = WARM_UP_BETWEEN
			_show(_time_of(_picture))
	if _shot == null:
		return
	if _warm > 0:
		_warm -= 1
		_add.set_shader_parameter(&"weight", 1.0)
		_show(_now_s)
		return
	_show(_moment_of(_picture, _exposure))
	if _exposures > 1:
		var pixel: float = deg_to_rad(_shot.camera.fov) / float(_size.y)
		var aside: Vector2 = JITTER[_exposure % JITTER.size()] * pixel
		_shot.camera.rotate_object_local(Vector3.UP, aside.x)
		_shot.camera.rotate_object_local(Vector3.RIGHT, aside.y)
	_add.set_shader_parameter(&"weight", 1.0 / float(_exposure + 1))
	_exposure += 1
	if _exposure == _exposures:
		_exposure = 0
		# It is drawn after this, so it is there at the next call.
		_is_finished = true


func _show(time_s: float) -> void:
	# When a picture is made a second time, the people wait until the time has caught up with them.
	var step_s: float = maxf(time_s - _now_s, 0.0)
	_now_s = maxf(time_s, _now_s)
	_shot.camera.fov = _fov
	_shot.show_at(time_s, step_s)
	_fov = _shot.camera.fov
	if _is_upright():
		_frame_upright(time_s)
	_shot.let_pass(step_s)
	_shot.settle(time_s)
	_watch_face(time_s)
	_grade.set_shader_parameter(&"picture", float(_picture + 1000 * _number))
	_grade.set_shader_parameter(&"darkness", _shot.get(&"darkness") if &"darkness" in _shot else 0.0)


func _is_upright() -> bool:
	return _size.y > _size.x


## An upright picture shows less than a third of the width of the other one. The plan says for every shot how much
## wider the camera looks, and what is in the middle at which time: the place in the wide picture, from -0.5 at its
## left edge to 0.5 at its right one. With "lower" it also looks down, by this share of the height.
func _frame_upright(time_s: float) -> void:
	if not _plan[_number].has("upright"):
		return
	var framing: Dictionary = _plan[_number]["upright"]
	var half: float = tan(deg_to_rad(_fov) * 0.5)
	var places: Array = framing["middle"]
	var middle: float = places[0][1]
	for i: int in range(1, places.size()):
		middle = lerpf(middle, places[i][1], TeaserShot.ease_between(places[i - 1][0], places[i][0], time_s))
	_shot.camera.fov = rad_to_deg(2.0 * atan(half * float(framing["wider"])))
	_shot.camera.rotate_object_local(Vector3.UP, -atan(middle * 2.0 * half * 16.0 / 9.0))
	_shot.camera.rotate_object_local(Vector3.RIGHT, -atan(float(framing.get("lower", 0.0)) * 2.0 * half))


## Her face is never seen: how near the camera comes to it, as the angle between where she looks and where the
## camera is. 180 degrees are from behind, 90 from the side.
func _watch_face(time_s: float) -> void:
	if _her == null or is_skipping or _warm > 0:
		return
	var head: Transform3D = _her.place_of("head")
	if not _shot.camera.is_position_in_frustum(head.origin):
		return
	var angle: float = rad_to_deg((-head.basis.z).angle_to(_shot.camera.global_position - head.origin))
	if _tells_heads and _exposure == 0:
		var at: Vector2 = _shot.camera.unproject_position(head.origin)
		var high: float = _shot.camera.unproject_position(head.origin + _shot.camera.global_basis.y * 0.3).distance_to(at)
		print("head: %d %.0f %.0f %.0f %.0f" % [_picture, at.x, at.y, high, angle])
	if angle < _face_angle:
		_face_angle = angle
		_face_at_s = time_s


func _find_her() -> TeaserFigure:
	for node: Node in _shot.find_children("*", "TeaserFigure", true, false):
		if (node as TeaserFigure).who == TeaserFigure.HEROINE:
			return node as TeaserFigure
	return null


# --- The finished pictures ---

## Hands the picture on. False if it has to be made again.
func _keep() -> bool:
	if _out.is_empty():
		_written += 1
		return true
	var picture: Image = _print.get_texture().get_image()
	if not _at.is_empty():
		_written += 1
		picture.convert(Image.FORMAT_RGB8)
		picture.save_jpg(_out.path_join("%s_%05.2f.jpg" % [_plan[_number]["name"], _time_of(_picture)]), 0.94)
		return true
	if _is_doubtful(picture):
		return false
	_written += 1
	if _pipe == null:
		_open_pipe()
	picture.convert(Image.FORMAT_RGBAH)
	if not _pipe.store_buffer(picture.get_data()):
		push_error("ffmpeg takes no more pictures")
		get_tree().quit(1)
	if _in_pieces and ((_picture + 1) % roundi(_rate) == 0 or _is_over(_picture + 1)):
		_close_pipe()
		DirAccess.rename_absolute(_out + ".part.mkv", _piece_file(_piece))
		_piece += 1
	return true


## A GPU that is busy with other programs sometimes leaves out the lights of a picture. A picture that is much
## darker or brighter than the one before is made once more, and then it counts.
func _is_doubtful(picture: Image) -> bool:
	var small: Image = picture.duplicate()
	small.convert(Image.FORMAT_RGBF)
	small.resize(48, 27, Image.INTERPOLATE_BILINEAR)
	var bright: float = 0.0
	for y: int in 27:
		for x: int in 48:
			bright += small.get_pixel(x, y).get_luminance() / (27.0 * 48.0)
	var is_new: bool = _bright < 0.0 or _is_cut(_picture) or _picture == 0
	var is_other: bool = not is_new and absf(bright - _bright) > 0.12 * maxf(bright, _bright) + 0.004
	if is_other and not _is_repeated:
		print("again: %s at %.2f s, %.4f after %.4f" % [_plan[_number]["name"], _time_of(_picture), bright, _bright])
		_is_repeated = true
		return true
	_is_repeated = false
	_bright = bright
	return false


func _open_pipe() -> void:
	var process: Dictionary = OS.execute_with_pipe("ffmpeg", ["-hide_banner", "-loglevel", "error", "-y",
			"-f", "rawvideo", "-pix_fmt", "rgbaf16le", "-s", "%dx%d" % [_size.x, _size.y], "-r", str(_rate), "-i", "-",
			"-vf", "scale=out_color_matrix=bt709:out_range=tv:flags=accurate_rnd+full_chroma_int,format=yuv420p10le",
			"-colorspace", "bt709", "-color_primaries", "bt709", "-color_trc", "bt709",
			"-c:v", "libx264", "-preset", "fast", "-crf", "12", _out + ".part.mkv" if _in_pieces else _out])
	assert(not process.is_empty(), "ffmpeg cannot be started")
	_pipe = process["stdio"]
	_encoder = process["pid"]


func _close_pipe() -> void:
	if _pipe == null:
		return
	_pipe.close()
	_pipe = null
	while OS.is_process_running(_encoder):
		OS.delay_msec(50)


func _end() -> void:
	set_process(false)
	_close_pipe()
	print("teaser: %d pictures in %.0f s" % [_written, (Time.get_ticks_msec() - _began_ms) / 1000.0])
	get_tree().quit()
