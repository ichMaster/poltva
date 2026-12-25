class_name MenuScreen
extends Control
## What the main menu and the pause menu share: a column of entries, and in its place a question
## or the settings. Afterwards the focus is on the entry again that has led there.
##
## The scene needs these nodes with unique names: Column with everything that gives way, Entries
## in it, and Question.

const SETTINGS: String = "res://menu/settings_menu.tscn"

var _settings: SettingsMenu
## The entry that has led to the question or to the settings.
var _left_from: Button
## What happens after a yes.
var _then: Callable

@onready var _column: Control = %Column
@onready var _entries: MenuEntries = %Entries
@onready var _question: MenuQuestion = %Question


func _ready() -> void:
	_question.answered.connect(_on_answered)


## Whether neither a question nor the settings are open.
func shows_entries() -> bool:
	return _column.is_visible_in_tree()


func show_entries(chosen: Button = null) -> void:
	_column.show()
	_entries.take_focus(chosen)


## Asks, and calls "then" after a yes.
func ask(title: String, text: String, yes: String, then: Callable) -> void:
	_leave_entries()
	_then = then
	_question.ask(title, text, yes)


func open_settings() -> void:
	_leave_entries()
	_settings = (load(SETTINGS) as PackedScene).instantiate()
	_settings.closed.connect(_on_settings_closed)
	add_child(_settings)


func _leave_entries() -> void:
	_left_from = get_viewport().gui_get_focus_owner() as Button
	_column.hide()


func _on_answered(is_yes: bool) -> void:
	show_entries(_left_from)
	if is_yes:
		_then.call()


## Not freed at once: it is still busy with the key or the click that has closed it.
func _on_settings_closed() -> void:
	_settings.hide()
	_settings.queue_free()
	_settings = null
	show_entries(_left_from)
