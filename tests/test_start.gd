extends GutTest
## The app starts the game, and the probe scene only for the tools. Criterion C-1 rests on it:
## a measurement must not load the game as well.

const Start: GDScript = preload("res://level/start.gd")
const GAME: String = "res://level/game.tscn"
const PROBE: String = "res://level/probe.tscn"
## How many of each the game holds. The tests of these scenes load them alone, so only this one
## notices that one is not in the game.
const PEOPLE_AND_GOODS: Dictionary[String, int] = {
	"Character": 5, "Matches": 5, "MapOffer": 1, "RagOffer": 1, "CrowdDirector": 1, "Rumours": 1,
}


func after_each() -> void:
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE


func test_the_app_begins_with_the_small_scene() -> void:
	var path: String = ProjectSettings.get_setting("application/run/main_scene")
	assert_eq(path, "res://level/start.tscn")
	var state: SceneState = (load(path) as PackedScene).get_state()
	assert_eq(state.get_node_count(), 1)


func test_without_arguments_the_game_starts() -> void:
	for arguments: PackedStringArray in [
		PackedStringArray(), PackedStringArray(["--unknown", "capture", "probe=1"]),
	]:
		assert_eq(Start.scene_for(arguments), GAME, str(arguments))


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
	assert_string_contains(loaded, "Completed load for: '%s'" % GAME)
	assert_false(loaded.contains(PROBE), "the game does without the probe")
	assert_false(loaded.contains("res://tools/"), "and without the tools")
	loaded = _run_app(["--probe"])
	assert_string_contains(loaded, "Completed load for: '%s'" % PROBE)
	assert_false(loaded.contains(GAME), "the probe does without the game")
	assert_false(loaded.contains("res://player/player.tscn"), "and without the player")


func test_the_game_holds_the_level_the_player_and_the_debug_keys() -> void:
	var game: Node3D = add_child_autofree((load(GAME) as PackedScene).instantiate())
	assert_eq(_zone_numbers(game), [1, 2, 3, 4, 5, 6, 7])
	assert_eq(game.find_children("*", "WorldEnvironment", true, false).size(), 1)
	assert_not_null(game.get_node_or_null("DebugKeys") as DebugKeys)
	for type: String in PEOPLE_AND_GOODS:
		assert_eq(game.find_children("*", type, true, false).size(), PEOPLE_AND_GOODS[type], type)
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
	var output: Array[String] = []
	var code: int = OS.execute(OS.get_executable_path(), PackedStringArray([
		"--headless", "--path", ProjectSettings.globalize_path("res://"), "--verbose",
		"--quit-after", "5", "--",
	]) + arguments, output, true)
	assert_eq(code, 0)
	return output[0]


func _zone_numbers(scene: Node) -> Array[int]:
	var result: Array[int] = []
	for node: Node in get_tree().get_nodes_in_group(Zone.GROUP):
		if scene.is_ancestor_of(node):
			result.append((node as Zone).number)
	result.sort()
	return result
