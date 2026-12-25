extends GutTest
## Every script and shader of the project compiles, also those that no other test uses.
## Untyped declarations are errors, so this covers the second half of criterion C-3.

const LEFT_OUT: Array[String] = ["addons", "build", "phases", "specification"]


func test_every_script_compiles() -> void:
	var paths: PackedStringArray = _files("res://", ".gd")
	assert_gt(paths.size(), 40)
	for path: String in paths:
		var script: GDScript = load(path)
		assert_true(script != null and script.can_instantiate(), path)


func test_untyped_code_is_an_error() -> void:
	assert_eq(int(ProjectSettings.get_setting("debug/gdscript/warnings/untyped_declaration")), 2)


func test_every_shader_compiles() -> void:
	var paths: PackedStringArray = _files("res://", ".gdshader")
	assert_gt(paths.size(), 10)
	for path: String in paths:
		var shader: Shader = load(path)
		assert_true(_declares_uniform(shader.code), "%s has a uniform, or this test cannot tell if it compiles" % path)
		assert_gt(shader.get_shader_uniform_list().size(), 0, path)


## The export takes every resource and leaves out what the filters name. Files that are no
## resources, such as json, come along only if a filter names them.
func test_the_build_holds_what_the_game_reads_and_no_tests_or_generators() -> void:
	var presets: ConfigFile = ConfigFile.new()
	assert_eq(presets.load("res://export_presets.cfg"), OK)
	assert_eq(str(presets.get_value("preset.0", "export_filter")), "all_resources")
	var included: PackedStringArray = str(presets.get_value("preset.0", "include_filter")).split(",")
	var left_out: PackedStringArray = str(presets.get_value("preset.0", "exclude_filter")).split(",")
	var json: PackedStringArray = _files("res://", ".json")
	assert_has(json, "res://level/hall_layout.json")
	for path: String in json:
		if path.begins_with("res://tools/"):
			assert_true(_matches(path, left_out), "%s is left out" % path)
		else:
			assert_true(_matches(path, included), "%s is taken along" % path)
	var needed: PackedStringArray = PackedStringArray()
	for ending: String in [".gd", ".tscn", ".tres", ".res", ".gdshader", ".gdshaderinc", ".json", ".glb", ".png", ".wav", ".ogg"]:
		for folder: String in ["actors", "audio", "autoload", "data", "level", "materials", "menu", "models", "player", "shaders", "tools/probe"]:
			needed.append_array(_files("res://" + folder, ending))
	assert_gt(needed.size(), 100)
	for path: String in needed:
		if path != "res://shaders/water_textures.gd":
			assert_false(_matches(path, left_out), "%s is not left out" % path)
	var unneeded: PackedStringArray = _files("res://tests", ".gd")
	for path: String in _files("res://tools", ".gd"):
		if not path.begins_with("res://tools/probe/"):
			unneeded.append(path)
	unneeded.append("res://shaders/water_textures.gd")
	unneeded.append("res://addons/gut/gut.gd")
	for path: String in unneeded:
		assert_true(_matches(path, left_out), "%s is left out" % path)


func _matches(path: String, filters: PackedStringArray) -> bool:
	for filter: String in filters:
		if path.trim_prefix("res://").matchn(filter.strip_edges()):
			return true
	return false


func _declares_uniform(code: String) -> bool:
	if RegEx.create_from_string("(?m)^uniform ").search(code) != null:
		return true
	for found: RegExMatch in RegEx.create_from_string("(?m)^#include \"(.+)\"").search_all(code):
		if _declares_uniform((load(found.get_string(1)) as ShaderInclude).code):
			return true
	return false


func _files(folder: String, ending: String) -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	for file: String in DirAccess.get_files_at(folder):
		if file.ends_with(ending):
			result.append(folder.path_join(file))
	for child: String in DirAccess.get_directories_at(folder):
		if not child.begins_with(".") and not (folder == "res://" and child in LEFT_OUT):
			result.append_array(_files(folder.path_join(child), ending))
	return result
