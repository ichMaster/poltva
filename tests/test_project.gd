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
