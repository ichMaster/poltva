class_name LoadingScreen
extends Control
## Loads the game in the background and shows meanwhile that the app is alive. Nothing of the
## level exists before all of it is loaded, so nothing runs or sounds behind this picture.

## Between two dots after the word.
const DOT_S: float = 0.35
const DOTS: int = 3

var _passed_s: float = 0.0
## The window has been closed. The app ends when the loading is over: the engine writes an error
## for every file that it has to break off.
var _ends: bool = false

@onready var _word: Label = %Word


func _ready() -> void:
	get_tree().auto_accept_quit = false
	if ResourceLoader.load_threaded_request(App.GAME) != OK:
		_give_up()


func _exit_tree() -> void:
	get_tree().auto_accept_quit = true


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST:
		_ends = true


func _process(delta: float) -> void:
	_passed_s += delta
	_word.visible_characters = _word.text.length() - DOTS + int(_passed_s / DOT_S) % (DOTS + 1)
	match ResourceLoader.load_threaded_get_status(App.GAME):
		ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			pass
		ResourceLoader.THREAD_LOAD_LOADED:
			set_process(false)
			var game: PackedScene = ResourceLoader.load_threaded_get(App.GAME)
			if _ends:
				_leave_app()
			else:
				get_tree().change_scene_to_packed(game)
		_:
			_give_up()


func _leave_app() -> void:
	get_tree().quit()


func _give_up() -> void:
	set_process(false)
	push_error("LoadingScreen: cannot load %s" % App.GAME)
	App.open_menu.call_deferred(get_tree())
