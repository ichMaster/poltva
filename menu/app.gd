class_name App
extends RefCounted
## The ways between the main menu, the game and the credits. Every scene uses these, so that only
## this script knows what has to be put in order in between.

const MENU: String = "res://menu/main_menu.tscn"
const LOADING: String = "res://menu/loading.tscn"
const GAME: String = "res://level/game.tscn"
const CREDITS: String = "res://menu/credits.tscn"

## Whether the level that is loading or running began in the main menu as a new game.
static var is_new_game: bool = false


## Starts the level from the beginning, with the introduction.
static func open_new_game(tree: SceneTree) -> void:
	is_new_game = true
	_go_to(tree, LOADING)
	QuestState.prepare_new_game(true)


## Goes on with the saved game. False if the file is missing or broken: then nothing happens.
static func open_saved_game(tree: SceneTree) -> bool:
	if not QuestState.prepare_saved_game():
		return false
	is_new_game = false
	_go_to(tree, LOADING)
	return true


static func open_menu(tree: SceneTree) -> void:
	_go_to(tree, MENU)
	_calm_water()


static func open_credits(tree: SceneTree) -> void:
	_go_to(tree, CREDITS)
	_calm_water()


## The level leaves the tree at once, and the next scene comes at the end of the frame. The
## autoloads outlive both. They are put in order in between, when nobody in the level can answer
## any more: a checkpoint could take the falling water for the beginning of its stage and save it.
static func _go_to(tree: SceneTree, scene: String) -> void:
	var error: Error = tree.change_scene_to_file(scene)
	if error != OK:
		push_error("App: cannot open %s: %s" % [scene, error_string(error)])
		return
	tree.paused = false
	VoicePlayer.break_off()
	VoicePlayer.break_off_rumour()


static func _calm_water() -> void:
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
