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
		if path.begins_with("res://tools/") or path.begins_with("res://tests/"):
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
	# The export puts it beside the package of the game.
	unneeded.append("res://tools/icon/icon.icns")
	unneeded.append("res://addons/gut/gut.gd")
	for path: String in unneeded:
		assert_true(_matches(path, left_out), "%s is left out" % path)
	for key: String in ["export_filter", "include_filter", "exclude_filter", "script_export_mode"]:
		assert_eq(presets.get_value("preset.1", key), presets.get_value("preset.0", key), "Windows gets the same: " + key)


## The project and the build name the same version, and the build has its own icon. The engine
## takes its own icon without a word if the file is not there.
func test_the_build_is_the_release_of_the_project() -> void:
	var presets: ConfigFile = ConfigFile.new()
	assert_eq(presets.load("res://export_presets.cfg"), OK)
	var version: String = ProjectSettings.get_setting("application/config/version")
	assert_not_null(RegEx.create_from_string("^[1-9]\\d*\\.\\d+\\.\\d+$").search(version), version)
	for key: String in ["short_version", "version"]:
		assert_eq(str(presets.get_value("preset.0.options", "application/" + key)), version, key)
	assert_eq(str(presets.get_value("preset.0.options", "application/app_category")), "Games")
	assert_ne(str(presets.get_value("preset.0.options", "application/copyright")), "")
	var icon: String = presets.get_value("preset.0.options", "application/icon")
	assert_eq(icon.get_extension(), "icns")
	assert_eq(FileAccess.get_file_as_bytes(icon).slice(0, 4).get_string_from_ascii(), "icns", icon)
	var window_icon: Texture2D = load(str(ProjectSettings.get_setting("application/config/icon")))
	assert_gte(window_icon.get_width(), 256)


func test_the_build_for_windows_is_the_same_release() -> void:
	var presets: ConfigFile = ConfigFile.new()
	assert_eq(presets.load("res://export_presets.cfg"), OK)
	assert_eq(presets.get_value("preset.1", "name"), "Windows", "tools/make_installers.sh asks for it by this name")
	var version: String = str(ProjectSettings.get_setting("application/config/version")) + ".0"
	for key: String in ["file_version", "product_version"]:
		assert_eq(str(presets.get_value("preset.1.options", "application/" + key)), version, key)
	assert_true(presets.get_value("preset.1.options", "shader_baker/enabled"))
	var icon: String = presets.get_value("preset.1.options", "application/icon")
	assert_eq(FileAccess.get_file_as_bytes(icon).slice(0, 4), PackedByteArray([0, 0, 1, 0]), icon)


## The window opens in the colour in which the first screen begins, without the picture of the
## engine. Otherwise it would flash.
func test_the_window_opens_in_the_dark_of_the_first_screen() -> void:
	assert_false(bool(ProjectSettings.get_setting("application/boot_splash/show_image")))
	var dark: Color = ProjectSettings.get_setting("application/boot_splash/bg_color")
	var backdrop: ColorRect = autofree((load("res://menu/backdrop.tscn") as PackedScene).instantiate())
	assert_eq(backdrop.color, dark)
	var picture: ShaderMaterial = (backdrop.get_node("Picture") as CanvasItem).material
	assert_eq(picture.get_shader_parameter("shown"), 0.0, "the picture comes later")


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


## The engine reads the level on worker threads. While one of them compiles a script, a preload of a
## scene that brings a script of its own waits for another thread, which may wait for the compiler:
## then the loading never ends. What the autoloads have read before cannot be waited for.
func test_no_script_of_the_level_preloads_what_brings_a_script() -> void:
	var is_read_before: PackedStringArray = ["res://data/balance.tres", "res://audio/music/pieces.tres"]
	var preload_: RegEx = RegEx.create_from_string("preload\\(\"(res://[^\"]+\\.t(?:scn|res))\"\\)")
	var count: int = 0
	for folder: String in ["res://actors", "res://level", "res://player", "res://menu"] as Array[String]:
		for path: String in _files(folder, "gd"):
			for found: RegExMatch in preload_.search_all(FileAccess.get_file_as_string(path)):
				var resource: String = found.get_string(1)
				count += 1
				if resource in is_read_before:
					continue
				assert_false(_brings_a_script(resource), "%s preloads %s; give it to the scene with @export instead" % [path, resource])
	assert_gt(count, 20)


func _brings_a_script(path: String) -> bool:
	for entry: String in ResourceLoader.get_dependencies(path):
		var other: String = entry.get_slice("::", 2) if "::" in entry else entry
		if other.get_extension() == "gd" or other.get_extension() in ["tscn", "tres"] and _brings_a_script(other):
			return true
	return false
