extends GutTest
## The app starts with the main menu, with the game only when it is asked for, and with the probe
## scene for the tools. Criterion C-1 rests on it: a measurement must not load the game as well.

const Start: GDScript = preload("res://level/start.gd")
const MENU: String = "res://menu/main_menu.tscn"
const LOADING: String = "res://menu/loading.tscn"
const GAME: String = "res://level/game.tscn"
const PROBE: String = "res://level/probe.tscn"
## How many of each the game holds. The tests of these scenes load them alone, so only this one
## notices that one is not in the game.
const HELD_BY_THE_GAME: Dictionary[String, int] = {
	# People, beasts and goods.
	"Character": 6, "MasonGuard": 3, "Feeler": 11, "CrowdDirector": 1, "Rumours": 1, "Whispers": 1, "Summons": 1, "Matches": 5,
	"HarpoonPickup": 12,
	"MapOffer": 2, "RagOffer": 1,
	# What moves or can be used.
	"Bell": 1, "Dam": 1, "Ferry": 1, "Gangway": 1, "LowestTier": 1, "Stove": 2, "Checkpoint": 8, "LevelNavigation": 1,
	# Light, air, water on the walls, and sound.
	"LightGrid": 1, "ZoneAir": 1, "WetWalls": 1, "LevelSounds": 1, "Ambience": 1, "ZoneEcho": 1,
	# The story and the screen.
	"Story": 1, "Ending": 1, "Intro": 1, "Captions": 1, "PauseMenu": 1,
}
## What an earlier start has left: L is the key of the lamp, and there are no subtitles.
const SETTINGS_LEFT: String = "[values]\nsubtitles_on=false\n[keys]\nlamp=\"key 76\"\n"
## Opens the first scene in another process as the app does, says which files are in use, what was
## loaded, whether there are debug keys and which language is spoken, and saves the settings and the
## game. It stops at once if the folder is not the one of this test. The menu is waited for; the other
## scenes would take long to load.
const LOOK_AT_FILES: String = """extends SceneTree
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	if OS.get_user_data_dir() != "%s":
		print("WRONG FOLDER ", OS.get_user_data_dir())
		quit()
		return
	var settings: Node = root.get_node("Settings")
	var quest: Node = root.get_node("QuestState")
	var start: Node = (load("res://level/start.tscn") as PackedScene).instantiate()
	root.add_child(start)
	if OS.get_cmdline_user_args().is_empty():
		for frame: int in 5:
			await process_frame
		print("SCENE ", current_scene.scene_file_path)
	else:
		start.free()
	print("DEBUG KEYS ", (load("res://level/debug_keys.gd") as GDScript).get("are_on"))
	print("LANGUAGE ", settings.language, " ", TranslationServer.get_locale())
	print("FILES [", quest.save_file, "] [", settings.file, "] ", settings.key_name(&"lamp"), " ", settings.subtitles_on)
	settings.brightness = 1.2
	settings.save()
	quest.save_game()
	quit()
"""
## Opens the main menu in another process, presses the button of the other language and quits. Says which
## language is spoken before and after, and what the entry for a new game says.
const CHANGE_LANGUAGE: String = """extends SceneTree
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	if OS.get_user_data_dir() != "%s":
		print("WRONG FOLDER ", OS.get_user_data_dir())
		quit()
		return
	change_scene_to_file("res://level/start.tscn")
	while current_scene == null or current_scene.scene_file_path != "res://menu/main_menu.tscn":
		await process_frame
	_tell("BEFORE")
	current_scene.get_node("%%Language").pressed.emit()
	_tell("AFTER")
	quit()
func _tell(when: String) -> void:
	print(when, " ", root.get_node("Settings").language, " ", tr(current_scene.get_node("%%NewGame").text))
"""
## Goes from the first scene to the running game in another process, as the app does: through the
## main menu with Enter, or straight on with --game. Says which scenes have run, whether the
## introduction has begun and whether the game is saved. It gives up after two minutes.
const PLAY: String = """extends SceneTree
var path: String = ""
func _initialize() -> void:
	_run.call_deferred()
func _process(_delta: float) -> bool:
	var is_too_late: bool = Time.get_ticks_msec() > 120000
	if is_too_late:
		var share: Array = []
		var status: int = ResourceLoader.load_threaded_get_status("res://level/game.tscn", share)
		print("STANDS STILL in ", path, ", status of the loading ", status, " ", share)
	return is_too_late
func _run() -> void:
	if OS.get_user_data_dir() != "%s":
		print("WRONG FOLDER ", OS.get_user_data_dir())
		quit()
		return
	change_scene_to_file("res://level/start.tscn")
	while path != "res://level/game.tscn":
		await process_frame
		if current_scene == null or current_scene.scene_file_path == path:
			continue
		path = current_scene.scene_file_path
		print("SCENE ", path)
		if path == "res://menu/main_menu.tscn":
			await process_frame
			for pressed: bool in [true, false]:
				var event: InputEventKey = InputEventKey.new()
				event.keycode = KEY_ENTER
				event.physical_keycode = KEY_ENTER
				event.pressed = pressed
				Input.parse_input_event(event)
	for tick: int in 30:
		await physics_frame
	var quest: Node = root.get_node("QuestState")
	print("INTRODUCTION ", quest.is_in_intro(), ", SAVED ", quest.has_save(), ", PAUSED ", paused)
	print("QUITS")
	quit()
"""
## The renderer without a window keeps its meshes in a store without a lock, and the loading screen
## reads the level on other threads. About one of two hundred loadings meets a mesh that is not
## finished, and then the engine writes one of these. The real renderer has the lock.
const UNFINISHED_MESH: PackedStringArray = [
	"unimplemented base type encountered in renderer scene cull", "Parameter \"m\" is null",
]
## The folder that the started app takes for the home of the user, so that it finds neither the
## saved game nor the settings of the player.
var _home: String


func before_each() -> void:
	_home = ScratchFiles.path_of("start")
	DirAccess.make_dir_recursive_absolute(_home)


func after_each() -> void:
	_remove(_home)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func test_the_app_begins_with_the_small_scene() -> void:
	var path: String = ProjectSettings.get_setting("application/run/main_scene")
	assert_eq(path, "res://level/start.tscn")
	var state: SceneState = (load(path) as PackedScene).get_state()
	assert_eq(state.get_node_count(), 1)


func test_without_arguments_the_menu_comes_first() -> void:
	for arguments: PackedStringArray in [
		PackedStringArray(), PackedStringArray(["--unknown", "capture", "probe=1", "game"]),
	]:
		assert_eq(Start.scene_for(arguments), MENU, str(arguments))


func test_the_game_starts_without_the_menu_if_it_is_asked_for() -> void:
	assert_eq(Start.scene_for(PackedStringArray(["--game"])), GAME)
	assert_eq(Start.scene_for(PackedStringArray(["--unknown", "--game"])), GAME)
	assert_eq(Start.scene_for(PackedStringArray(["--game", "--probe"])), PROBE, "the tools go first")
	assert_eq(Start.scene_for(PackedStringArray(["--debug-keys", "--game"])), GAME)
	assert_eq(Start.scene_for(PackedStringArray(["--debug-keys"])), MENU, "the keys say nothing about the scene")


func test_every_argument_of_the_tools_leads_to_the_probe() -> void:
	for arguments: PackedStringArray in [
		PackedStringArray(["--capture=/a", "--capture-states=surge"]),
		PackedStringArray(["--unknown", "--capture=/a"]),
		PackedStringArray(["--measure=/a.json", "--measure-seconds=5"]),
		PackedStringArray(["--measure-seconds=5", "--measure=/a.json"]),
		PackedStringArray(["--probe"]),
	]:
		assert_eq(Start.scene_for(arguments), PROBE, str(arguments))
		if arguments[0] != "--probe":
			assert_true(
				CaptureTool.parse_arguments(arguments) != null
				or FrameOptions.parse(arguments, 5) != null,
				"a tool does take %s" % str(arguments)
			)


func test_only_the_chosen_scene_is_loaded() -> void:
	var loaded: String = _run_app([])
	assert_string_contains(loaded, "Completed load for: '%s'" % MENU)
	assert_eq(_level_scenes_in(loaded), ["res://level/start.tscn"] as Array[String], "the menu does without the level")
	assert_false(loaded.contains("res://models/"), "so that it is there at once")
	loaded = _run_app(["--game"])
	assert_string_contains(loaded, "Completed load for: '%s'" % GAME)
	assert_false(loaded.contains(MENU), "the game does without the menu")
	assert_false(loaded.contains(PROBE), "without the probe")
	assert_false(loaded.contains("res://tools/"), "and without the tools")
	assert_true(DirAccess.dir_exists_absolute(_user_folder()), "the app has used the folder of this test")
	assert_false(FileAccess.file_exists(_user_folder() + "/save.json"), "a game without the menu is not saved")
	loaded = _run_app(["--probe"])
	assert_string_contains(loaded, "Completed load for: '%s'" % PROBE)
	assert_false(loaded.contains(GAME), "the probe does without the game")
	assert_false(loaded.contains("res://player/player.tscn"), "and without the player")


func test_the_app_reads_and_writes_the_files_of_the_player() -> void:
	_leave_settings()
	var said: String = _look_at_files([])
	assert_string_contains(said, "SCENE " + MENU)
	assert_string_contains(said, "DEBUG KEYS false")
	assert_string_contains(said, "FILES [user://save.json] [user://settings.cfg] L false")
	var settings: ConfigFile = ConfigFile.new()
	assert_eq(settings.load(_user_folder() + "/settings.cfg"), OK)
	assert_eq(settings.get_value("values", "brightness"), 1.2, "written")
	assert_eq(settings.get_value("keys", "lamp"), "key 76", "with what was there before")
	assert_not_null(SaveGame.read_from(_user_folder() + "/save.json"), "the game is saved")


func test_the_debug_keys_are_there_if_they_are_asked_for() -> void:
	assert_string_contains(_look_at_files(["--game", "--debug-keys"]), "DEBUG KEYS true")
	# This is how the arguments of "open build/Poltva.app --args --debug-keys" arrive: without "--".
	var said: String = _look_at_files([], ["--debug-keys"])
	assert_string_contains(said, "DEBUG KEYS true")
	assert_string_contains(said, "SCENE " + MENU)


## Settings from before there was a choice of the language, so without the argument it is the Ukrainian version.
func test_the_game_speaks_english_if_it_is_asked_for() -> void:
	_leave_settings()
	assert_string_contains(_look_at_files(["--probe"]), "LANGUAGE uk uk")
	assert_string_contains(_look_at_files(["--game"]), "LANGUAGE uk uk")
	assert_string_contains(_look_at_files(["--game", "--english"]), "LANGUAGE en en")
	var said: String = _look_at_files([], ["--english"])
	assert_string_contains(said, "SCENE " + MENU)
	assert_string_contains(said, "LANGUAGE en en", "and it goes before the settings of the player")
	assert_string_contains(_look_at_files([]), "LANGUAGE uk uk", "which it leaves as they were, although they were saved")


## Somebody has played version 1.0.0 and never changed a setting. The Mac of this test speaks another language.
func test_a_saved_game_without_settings_goes_on_in_ukrainian() -> void:
	const ON_AN_ENGLISH_MAC: PackedStringArray = ["-AppleLanguages", "(en-US)"]
	assert_string_contains(_look_at_files(ON_AN_ENGLISH_MAC), "LANGUAGE en en", "a first start")
	assert_eq(DirAccess.remove_absolute(_user_folder() + "/settings.cfg"), OK)
	assert_true(FileAccess.file_exists(_user_folder() + "/save.json"))
	assert_string_contains(_look_at_files(ON_AN_ENGLISH_MAC), "LANGUAGE uk uk")


## Three starts of the app one after the other: each finds the language that the one before has left.
func test_the_language_chosen_in_the_main_menu_survives_a_restart() -> void:
	_leave_settings()
	assert_string_contains(_change_language(), "BEFORE uk Нова гра\nAFTER en New game\n")
	assert_string_contains(_change_language(), "BEFORE en New game\nAFTER uk Нова гра\n")
	assert_string_contains(_change_language(), "BEFORE uk Нова гра\nAFTER en New game\n")


## The only test that reads the level as the loading screen does in the app: on other threads, and
## nothing of it is there before. The other ones have read it beforehand.
func test_a_new_game_from_the_menu_runs_without_an_error() -> void:
	var said: String = _play([])
	if _tells_only_of_unfinished_meshes(said):
		# In this case, and in no other, it may be tried once more: see UNFINISHED_MESH.
		gut.p("A mesh was not finished, which happens only without a window. Once more.")
		# Without the game that has been saved, which the menu would offer first.
		_remove(_user_folder())
		said = _play([])
	assert_eq(_errors_in(said), PackedStringArray(), "nothing is reported")
	assert_eq(_scenes_of(said), PackedStringArray([MENU, LOADING, GAME]))
	assert_string_contains(said, "INTRODUCTION true, SAVED true, PAUSED false")
	assert_string_contains(said, "ENDED WITH 0")


func test_the_game_without_the_menu_begins_with_the_introduction() -> void:
	var said: String = _play(["--game"])
	assert_eq(_errors_in(said), PackedStringArray())
	assert_eq(_scenes_of(said), PackedStringArray([GAME]))
	assert_string_contains(said, "INTRODUCTION true, SAVED false, PAUSED false")
	assert_string_contains(said, "ENDED WITH 0")


## That a game without the menu leaves them alone is seen above, where the whole game is loaded.
func test_a_tool_leaves_the_files_of_the_player_alone() -> void:
	_leave_settings()
	assert_string_contains(_look_at_files(["--probe"]), "FILES [] [] F true")
	assert_eq(FileAccess.get_file_as_string(_user_folder() + "/settings.cfg"), SETTINGS_LEFT)
	assert_false(FileAccess.file_exists(_user_folder() + "/save.json"))


func test_the_game_holds_the_level_the_player_and_the_debug_keys() -> void:
	var game: Node3D = add_child_autofree((load(GAME) as PackedScene).instantiate())
	assert_eq(_zone_numbers(game), [1, 2, 3, 4, 5, 6, 7])
	assert_eq(game.find_children("*", "WorldEnvironment", true, false).size(), 1)
	assert_not_null(game.get_node_or_null("DebugKeys") as DebugKeys)
	for type: String in HELD_BY_THE_GAME:
		assert_eq(game.find_children("*", type, true, false).size(), HELD_BY_THE_GAME[type], type)
	assert_not_null(game.get_node_or_null("DryFord/WaterSurface"), "the water")
	var players: Array[Node] = game.find_children("*", "CharacterBody3D", true, false)
	assert_eq(players.size(), 1)
	var player: Player = players[0]
	assert_almost_eq(player.global_position, Vector3(0.0, 3.1, 95.0), Vector3.ONE * 0.05)
	var camera: Camera3D = get_viewport().get_camera_3d()
	assert_true(player.is_ancestor_of(camera), "seen through the eyes of the player")
	assert_almost_eq(-camera.global_basis.z, Vector3.FORWARD, Vector3.ONE * 0.01, "looks into the tunnel")


func test_the_probe_holds_the_whole_level_too() -> void:
	var probe: Node3D = add_child_autofree((load(PROBE) as PackedScene).instantiate())
	assert_eq(_zone_numbers(probe), [1, 2, 3, 4, 5, 6, 7])
	assert_eq(probe.find_children("*", "CharacterBody3D", true, false).size(), 0)
	assert_true(get_viewport().get_camera_3d() is ProbeCamera)


## Starts the app as the user does, without a window, and returns what it writes.
func _run_app(arguments: PackedStringArray) -> String:
	return _run_godot(["--verbose", "--quit-after", "5"], arguments)


## Starts LOOK_AT_FILES with the arguments of the app and returns what it writes. The arguments
## before the "--" are among those of the engine.
func _look_at_files(arguments: PackedStringArray, before: PackedStringArray = PackedStringArray()) -> String:
	var script: String = _home.path_join("look_at_files.gd")
	FileAccess.open(script, FileAccess.WRITE).store_string(LOOK_AT_FILES % _user_folder())
	return _run_godot(PackedStringArray(["-s", script]) + before, arguments)


func _change_language() -> String:
	var script: String = _home.path_join("change_language.gd")
	FileAccess.open(script, FileAccess.WRITE).store_string(CHANGE_LANGUAGE % _user_folder())
	return _run_godot(["-s", script], [])


## Starts PLAY with the arguments of the app and returns what it writes, and with which code it ends.
func _play(arguments: PackedStringArray) -> String:
	var script: String = _home.path_join("play.gd")
	FileAccess.open(script, FileAccess.WRITE).store_string(PLAY % _user_folder())
	var output: Array[String] = []
	var code: int = _execute(["-s", script], arguments, output)
	return output[0] + "ENDED WITH %d" % code


## Runs Godot like _execute, without a mistake, and returns what it writes.
func _run_godot(options: PackedStringArray, arguments: PackedStringArray) -> String:
	var output: Array[String] = []
	assert_eq(_execute(options, arguments, output), 0)
	assert_false(output[0].contains("SCRIPT ERROR"), "no errors with %s" % str(arguments))
	return output[0]


## Another process with the home folder of this test. Returns its exit code.
func _execute(options: PackedStringArray, arguments: PackedStringArray, output: Array[String]) -> int:
	return OS.execute("/usr/bin/env", PackedStringArray([
		"HOME=" + _home, OS.get_executable_path(),
		"--headless", "--path", ProjectSettings.globalize_path("res://"),
	]) + options + PackedStringArray(["--"]) + arguments, output, true)


## Every line in which the engine or a script reports an error while PLAY goes on. When it quits in the
## middle of the level, the engine reports the sounds that are still heard.
func _errors_in(output: String) -> PackedStringArray:
	return PackedStringArray(Array(output.get_slice("QUITS", 0).split("\n")).filter(
			func(line: String) -> bool: return line.contains("ERROR")))


func _tells_only_of_unfinished_meshes(output: String) -> bool:
	var errors: Array = Array(_errors_in(output))
	return not errors.is_empty() and errors.all(func(line: String) -> bool:
		return Array(UNFINISHED_MESH).any(func(known: String) -> bool: return line.contains(known)))


## The scenes that PLAY has told of, in their order.
func _scenes_of(output: String) -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	for found: RegExMatch in RegEx.create_from_string("(?m)^SCENE (\\S+)$").search_all(output):
		result.append(found.get_string(1))
	return result


func _leave_settings() -> void:
	DirAccess.make_dir_recursive_absolute(_user_folder())
	FileAccess.open(_user_folder() + "/settings.cfg", FileAccess.WRITE).store_string(SETTINGS_LEFT)


## The scenes of the level that were loaded, each once.
func _level_scenes_in(output: String) -> Array[String]:
	var result: Array[String] = []
	for found: RegExMatch in RegEx.create_from_string("res://level/[a-z0-9_/]+\\.tscn").search_all(output):
		if not found.get_string() in result:
			result.append(found.get_string())
	return result


## Removes the folder of this test with everything in it.
func _remove(folder: String) -> void:
	for file: String in DirAccess.get_files_at(folder):
		DirAccess.remove_absolute(folder.path_join(file))
	for child: String in DirAccess.get_directories_at(folder):
		_remove(folder.path_join(child))
	DirAccess.remove_absolute(folder)


## Where the started app keeps the files of the player.
func _user_folder() -> String:
	return _home + OS.get_user_data_dir().trim_prefix(OS.get_environment("HOME").trim_suffix("/"))


func _zone_numbers(scene: Node) -> Array[int]:
	var result: Array[int] = []
	for node: Node in get_tree().get_nodes_in_group(Zone.GROUP):
		if scene.is_ancestor_of(node):
			result.append((node as Zone).number)
	result.sort()
	return result
