class_name PauseMenu
extends CanvasLayer
## Esc stops the game and opens this: go on, back to the checkpoint, settings, main menu. Beside the
## entries stand all keys of the game. It also opens when the window loses the focus, so that nothing
## happens to her behind another window.
##
## The whole scene tree stands still meanwhile, with its sounds and the clocks of the autoloads.
## Only this scene goes on: its process_mode is "always".

## The app gets the focus of the system a moment after its window has opened. Before that nobody
## can tell whether the player is there.
const FOCUS_CHECK_TICKS: int = 30
## Under the entries, the key that shows the same list during the game.
const KEY_HINT: String = "%s – клавіші під час гри"
## The picture comes back within this time after the return to a checkpoint.
const CLEARING_S: float = 0.6

var _goes_back: bool = false
## The menu is shut, and the game goes on a moment later.
var _is_closing: bool = false
## The last physics tick before the menu was shut.
var _closed_after_tick: int = 0
var _ticks_until_focus_check: int = FOCUS_CHECK_TICKS

@onready var _screen: MenuScreen = %Screen
@onready var _cover: ColorRect = %Cover
@onready var _resume: Button = %Resume
@onready var _restart: Button = %Restart
@onready var _to_settings: Button = %Settings
@onready var _leave: Button = %Leave
@onready var _key_hint: Label = %KeyHint


func _ready() -> void:
	_screen.hide()
	_cover.hide()
	set_process(false)
	_resume.pressed.connect(close)
	_restart.pressed.connect(_on_restart_pressed)
	_to_settings.pressed.connect(_screen.open_settings)
	_leave.pressed.connect(_on_leave_pressed)
	Settings.changed.connect(_write_key_hint)
	_write_key_hint()


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_WM_WINDOW_FOCUS_OUT:
		if is_node_ready():
			_stop()


func _unhandled_input(event: InputEvent) -> void:
	if not event.is_action_pressed(&"pause"):
		return
	if not is_open():
		open()
	elif _screen.shows_entries():
		close()
	get_viewport().set_input_as_handled()


func _physics_process(_delta: float) -> void:
	_ticks_until_focus_check -= 1
	if _ticks_until_focus_check <= 0:
		set_physics_process(false)
		if not get_window().has_focus():
			_stop()


## Only while the game is about to go on and while the picture comes back.
func _process(delta: float) -> void:
	if _is_closing:
		_let_play()
	elif _cover.visible:
		_cover.color.a -= delta / CLEARING_S
		_cover.visible = _cover.color.a > 0.0
	else:
		set_process(false)


func _write_key_hint() -> void:
	_key_hint.text = KEY_HINT % Settings.key_name(QuickSettings.LIST_ACTION)


func is_open() -> bool:
	return _screen.visible


## Not during the final shots, where the same key held down leaves out the rest.
func open() -> void:
	if not QuestState.is_ended():
		_stop()


## Whoever turns to another window must not miss the words of the final shots, so they wait as well.
## There is no way back to the checkpoint from there.
func _stop() -> void:
	if is_open():
		return
	_is_closing = false
	_restart.visible = not QuestState.is_ended()
	get_tree().paused = true
	MousePointer.set_caught(false)
	_screen.show()
	_screen.show_entries()


## The menu is gone at once, and the game goes on a moment later.
func close() -> void:
	if not is_open():
		return
	_screen.hide()
	MousePointer.set_caught(true)
	_is_closing = true
	_closed_after_tick = Engine.get_physics_frames()
	set_process(true)


## Input counts a key that has gone down as pressed in the tick that follows, also if it is up
## again by then. After that tick nothing is left of the key or click that has closed the menu.
##
## The pause must not end within a tick, only between two of them, as here in _process(). The
## physics server keeps a list of the bodies that have moved in a tick and empties it at the
## beginning of the next one, but not during a pause. If it goes on in the middle of a tick, the
## same bodies come into the list twice, which is an error.
func _let_play() -> void:
	if Engine.get_physics_frames() <= _closed_after_tick:
		return
	_is_closing = false
	get_tree().paused = false
	if _goes_back:
		_goes_back = false
		QuestState.report_failure(&"restart")


func _on_restart_pressed() -> void:
	_screen.ask(
		"Повернутися до контрольної точки?",
		"Шлях, пройдений після неї, доведеться пройти ще раз.",
		"Повернутися", _go_back)


func _go_back() -> void:
	_goes_back = true
	_cover.color.a = 1.0
	_cover.show()
	close()


func _on_leave_pressed() -> void:
	_screen.ask(
		"Вийти до головного меню?",
		"Гра продовжиться з останньої контрольної точки." if QuestState.has_save()
				else "Цю гру не збережено, тож продовжити її не вдасться.",
		"Вийти", func() -> void: App.open_menu(get_tree()))
