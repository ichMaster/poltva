class_name MainMenu
extends MenuScreen
## The first thing the player sees: go on, new game, settings, credits, quit, and the other language.
##
## A saved game that cannot be read does not disappear by itself. The menu says what is wrong and
## offers to begin anew, and the file stays until a new game has begun.

## The five stages of the story, from 1 on. The fourth begins behind the brickwork, before she knows what is
## there, so it has the name that the map gives to it. These are keys of texts/.
const STAGE_NAMES: Array[String] = ["STAGE_1", "STAGE_2", "STAGE_3", "STAGE_4", "STAGE_5"]

## Null if there is none, or none that can be read.
var _save: SaveGame

@onready var _continue: Button = %Continue
@onready var _new_game: Button = %NewGame
@onready var _to_settings: Button = %Settings
@onready var _to_credits: Button = %Credits
@onready var _quit: Button = %Quit
@onready var _language: Button = %Language
@onready var _note: Label = %SaveNote


func _ready() -> void:
	super()
	MousePointer.set_caught(false)
	_continue.pressed.connect(_on_continue_pressed)
	_new_game.pressed.connect(_on_new_game_pressed)
	_to_settings.pressed.connect(open_settings)
	_to_credits.pressed.connect(func() -> void: App.open_credits(get_tree()))
	_quit.pressed.connect(_leave_app)
	_language.pressed.connect(_on_language_pressed)
	_save = _read_save()
	_continue.visible = QuestState.has_save()
	_note.visible = _continue.visible
	Settings.changed.connect(_write_texts)
	_write_texts()
	show_entries()


## What the menu says about a saved game: the stage and the time that was played up to it.
static func describe(save: SaveGame) -> String:
	var minutes: int = floori(save.played_s / 60.0)
	var time: String = TranslationServer.translate(&"MENU_UNDER_A_MINUTE")
	if minutes > 0:
		time = TranslationServer.translate(&"MENU_MINUTES") % minutes
	return TranslationServer.translate(&"MENU_SAVE_STATE") % [
		save.stage, STAGE_NAMES.size(), TranslationServer.translate(STAGE_NAMES[save.stage - 1]), time]


func _write_texts() -> void:
	_note.text = describe(_save) if _save != null else "MENU_SAVE_UNREADABLE"
	_language.text = Settings.LANGUAGE_NAMES[_get_other_language()]


func _get_other_language() -> String:
	var index: int = Settings.LANGUAGES.find(Settings.language)
	return Settings.LANGUAGES[(index + 1) % Settings.LANGUAGES.size()]


func _read_save() -> SaveGame:
	return SaveGame.read_from(QuestState.save_file)


func _open_saved_game() -> bool:
	return App.open_saved_game(get_tree())


func _open_new_game() -> void:
	App.open_new_game(get_tree())


func _leave_app() -> void:
	get_tree().quit()


func _on_continue_pressed() -> void:
	if _save != null and _open_saved_game():
		return
	ask("MENU_SAVE_UNREADABLE", "MENU_SAVE_BROKEN_TEXT", "MENU_SAVE_BROKEN_YES", _open_new_game)


## In the first stage the saved game is the beginning of the level, so nothing would be lost. Nor
## with a file that cannot be read.
func _on_new_game_pressed() -> void:
	if _save == null or _save.stage <= 1:
		_open_new_game()
		return
	ask("MENU_NEW_GAME_ASK", tr("MENU_NEW_GAME_TEXT") % describe(_save), "MENU_NEW_GAME_YES", _open_new_game)


func _on_language_pressed() -> void:
	Settings.language = _get_other_language()
	Settings.save()
