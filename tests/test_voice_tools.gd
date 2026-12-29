extends GutTest
## The tools that record the voices, above all for the English lines. They run in the Python of Blender, and so
## do their tests: tools/voices/test_english.py. Nothing here asks ElevenLabs or needs a key.

const TOOL: String = "res://tools/make_voices.sh"
const TESTS: String = "res://tools/voices/test_english.py"


func test_the_english_voices() -> void:
	var output: Array[String] = []
	var code: int = OS.execute("blender", PackedStringArray([
		"--background", "--factory-startup", "--python-exit-code", "1", "--python", ProjectSettings.globalize_path(TESTS),
	]), output, true)
	assert_eq(code, 0, "".join(output))
	# If nothing ran, the code would be 0 as well.
	assert_string_contains("".join(output), "tests of the English voices, 0 failed")


## Before Blender is started and before anything is written.
func test_there_are_no_english_drafts(options: Array = use_parameters([
	["--draft", "--english"], ["--english", "--draft"], ["--draft", "teofila_bell_01", "--english"],
])) -> void:
	var output: Array[String] = []
	var script: String = ProjectSettings.globalize_path(TOOL)
	assert_eq(OS.execute("/bin/sh", PackedStringArray([script] + options), output, true), 1, str(options))
	assert_string_contains("".join(output), "--draft speaks only Ukrainian")
