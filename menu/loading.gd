class_name LoadingScreen
extends Control
## Loads the game and covers it with a picture that moves until the game can be played without a
## hitch. All that costs time at the beginning of the level is done behind this picture:
##
##   READING    the files are read on other threads
##   PREPARING  what is slow is done ahead in small portions, see LevelPreparation
##   DRAWING    the level is in the tree behind the picture and stands still, because the tree is
##              paused. Everything is drawn, see FirstDraw, until the engine has nothing left to
##              make ready. At the first start of a build on a Mac this takes the longest
##
## Then the level becomes the current scene and goes on, and the picture fades. The game has not
## been played for a moment before that: no clock of it has moved.

enum Step { READING, PREPARING, DRAWING }

## How much of the loading is over when a step begins.
const PROGRESS: Dictionary[Step, float] = {Step.READING: 0.0, Step.PREPARING: 0.4, Step.DRAWING: 0.7}
## The thread that reads the files hands meshes and pictures to the main thread and waits until it
## has taken them. If that happened only once in a picture, the reading would take ten times as
## long. So the main thread asks for them this long in every picture, at these intervals.
const TAKING_USEC: int = 6000
const TAKING_EVERY_USEC: int = 100
## The level is ready when so many pictures in a row took no longer than this, and the engine made
## no shader ready in them. A slow Mac must not wait for that forever.
const CALM_PICTURES: int = 6
const CALM_PICTURE_S: float = 0.034
const LONGEST_DRAWING_S: float = 1.5

var _step: Step = Step.READING
var _preparation: LevelPreparation
var _first_draw: FirstDraw
## The level, as long as it belongs to this scene.
var _game: Node
var _drawing_s: float = 0.0
var _calm_pictures: int = 0
var _compiled: int = 0
## The window has been closed. The app ends when the files are read: the engine writes an error for
## every file that it has to break off.
var _ends: bool = false
var _began_usec: int = Time.get_ticks_usec()
var _last_usec: int = _began_usec
var _longest_picture_s: float = 0.0

@onready var _curtain: LoadingCurtain = %Curtain


func _ready() -> void:
	get_tree().auto_accept_quit = false
	if ResourceLoader.load_threaded_request(App.GAME) != OK:
		_give_up()


func _exit_tree() -> void:
	get_tree().auto_accept_quit = true
	get_viewport().disable_3d = false
	if _preparation != null:
		_preparation.finish()
	if _game != null:
		# The way to the game has been left before its end.
		_game.queue_free()


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_ends = true


## The level is in the tree already, but nobody sees it. Its pause menu would take Esc and end the
## pause in which it waits.
func _input(_event: InputEvent) -> void:
	if _step == Step.DRAWING:
		get_viewport().set_input_as_handled()


func get_step() -> Step:
	return _step


func _process(_delta: float) -> void:
	# The engine shortens delta after a long picture, because the physics cannot catch up.
	var now_usec: int = Time.get_ticks_usec()
	var picture_s: float = (now_usec - _last_usec) / 1000000.0
	_last_usec = now_usec
	_longest_picture_s = maxf(_longest_picture_s, picture_s)
	if _step == Step.READING:
		_read()
	elif _ends:
		set_process(false)
		_leave_app()
	elif _step == Step.PREPARING:
		if _preparation.go_on():
			_enter_level()
	elif _first_draw == null:
		_begin_to_draw()
	else:
		_wait_until_calm(picture_s)


func _read() -> void:
	var until: int = Time.get_ticks_usec() + TAKING_USEC
	while Time.get_ticks_usec() < until:
		RenderingServer.force_sync()
		OS.delay_usec(TAKING_EVERY_USEC)
	var share: Array[float] = []
	match ResourceLoader.load_threaded_get_status(App.GAME, share):
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			_curtain.progress = share[0] * PROGRESS[Step.PREPARING]
		ResourceLoader.THREAD_LOAD_LOADED:
			var game: PackedScene = ResourceLoader.load_threaded_get(App.GAME)
			_go_on_to(Step.PREPARING)
			if not _ends:
				_game = game.instantiate()
				_preparation = LevelPreparation.new(_game)
		_:
			_give_up()


func _go_on_to(step: Step) -> void:
	_step = step
	_curtain.progress = PROGRESS[step]


## The longest picture of all: every part of the level begins now. So the level itself is drawn
## only in the next one.
func _enter_level() -> void:
	_go_on_to(Step.DRAWING)
	get_tree().paused = true
	get_viewport().disable_3d = true
	get_tree().root.add_child(_game)
	_preparation.finish()
	_preparation = null


func _begin_to_draw() -> void:
	get_viewport().disable_3d = false
	_first_draw = FirstDraw.new()
	_first_draw.collect(_game)
	# The camera of the player, or that of the introduction.
	get_viewport().get_camera_3d().add_child(_first_draw)
	_first_draw.begin()


func _wait_until_calm(picture_s: float) -> void:
	if not _first_draw.go_on():
		_curtain.progress = lerpf(PROGRESS[Step.DRAWING], 1.0, _first_draw.get_progress())
		return
	_drawing_s += picture_s
	var compiled: int = FirstDraw.count_compiled()
	_calm_pictures = _calm_pictures + 1 if compiled == _compiled and picture_s <= CALM_PICTURE_S else 0
	_compiled = compiled
	if (_calm_pictures >= CALM_PICTURES or _drawing_s >= LONGEST_DRAWING_S) and _curtain.is_read():
		_open_level()


func _open_level() -> void:
	set_process(false)
	_first_draw.queue_free()
	var tree: SceneTree = get_tree()
	tree.auto_accept_quit = true
	tree.current_scene = _game
	# The window may have lost the focus meanwhile. Then the pause menu is open already.
	var pause: PauseMenu = _game.find_children("*", "PauseMenu", true, false)[0]
	tree.paused = pause.is_open()
	_game = null
	if DebugKeys.are_on:
		print("Loading: %.2f s, the longest picture %.2f s" % [
			(Time.get_ticks_usec() - _began_usec) / 1000000.0, _longest_picture_s])
	_curtain.lift()
	queue_free()


func _leave_app() -> void:
	get_tree().quit()


func _give_up() -> void:
	set_process(false)
	push_error("LoadingScreen: cannot load %s" % App.GAME)
	App.open_menu.call_deferred(get_tree())
