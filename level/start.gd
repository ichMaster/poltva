extends Node
## The first scene of the app. It loads nothing itself and goes on to the main menu, or straight
## to the game or the probe scene if the app was started for it:
##   -- --game                   a new game without the menu, which is not saved
##   -- --capture=<folder> ...   pictures from the viewpoints, see CaptureTool
##   -- --measure=<file> ...     a measurement, see FrameOptions
##   -- --probe                  nothing but the free camera

const MENU: String = "res://menu/main_menu.tscn"
const GAME: String = "res://level/game.tscn"
const GAME_ARGUMENT: String = "--game"
const PROBE: String = "res://level/probe.tscn"
## The arguments of the tools begin with one of these. What follows is up to them: they also
## say what is wrong with it.
const TOOL_PREFIXES: PackedStringArray = ["--capture", "--measure", "--probe"]


func _ready() -> void:
	var scene: String = scene_for(OS.get_cmdline_user_args())
	if scene == MENU:
		# Only the app itself reads and writes the files of the player, no tool and no test.
		QuestState.save_file = QuestState.SAVE_FILE
		Settings.file = Settings.SETTINGS_FILE
		Settings.load_file()
	# The tree is still busy with adding this scene.
	_go_on.call_deferred(scene)


static func scene_for(arguments: PackedStringArray) -> String:
	for argument: String in arguments:
		for prefix: String in TOOL_PREFIXES:
			if argument.begins_with(prefix):
				return PROBE
	return GAME if GAME_ARGUMENT in arguments else MENU


func _go_on(path: String) -> void:
	var error: Error = get_tree().change_scene_to_file(path)
	if error != OK:
		printerr("Start: cannot open %s: %s" % [path, error_string(error)])
		get_tree().quit(1)
