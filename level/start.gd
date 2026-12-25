extends Node
## The first scene of the app. It loads nothing itself and goes on to the game, or to the probe
## scene if the app was started for one of the tools:
##   -- --capture=<folder> ...   pictures from the viewpoints, see CaptureTool
##   -- --measure=<file> ...     a measurement, see FrameOptions
##   -- --probe                  nothing but the free camera

const GAME: String = "res://level/game.tscn"
const PROBE: String = "res://level/probe.tscn"
## The arguments of the tools begin with one of these. What follows is up to them: they also
## say what is wrong with it.
const TOOL_PREFIXES: PackedStringArray = ["--capture", "--measure", "--probe"]


func _ready() -> void:
	# The tree is still busy with adding this scene.
	_go_on.call_deferred(scene_for(OS.get_cmdline_user_args()))


static func scene_for(arguments: PackedStringArray) -> String:
	for argument: String in arguments:
		for prefix: String in TOOL_PREFIXES:
			if argument.begins_with(prefix):
				return PROBE
	return GAME


func _go_on(path: String) -> void:
	var error: Error = get_tree().change_scene_to_file(path)
	if error != OK:
		printerr("Start: cannot open %s: %s" % [path, error_string(error)])
		get_tree().quit(1)
