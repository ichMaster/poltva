extends GutTest
## What a player gets and reads before the game starts, in both languages: the export with its texts and
## voices, the installers and the pages about the download.

const PRESETS: Array[String] = ["preset.0", "preset.1"]
const INSTALLER: String = "res://tools/installer/poltva.nsi"
const HELP_UKRAINIAN: String = "res://tools/installer/how_to_open_on_mac.txt"
const HELP_ENGLISH: String = "res://tools/installer/how_to_open_on_mac_en.txt"


func test_the_build_takes_the_texts_and_voices_of_every_language() -> void:
	var presets: ConfigFile = _presets()
	for preset: String in PRESETS:
		assert_eq(str(presets.get_value(preset, "export_filter")), "all_resources", preset)
		var left_out: PackedStringArray = str(presets.get_value(preset, "exclude_filter")).split(",")
		for language: String in Settings.LANGUAGES:
			var texts: String = "texts/%s.po" % language
			assert_true(ResourceLoader.exists("res://" + texts), "%s is a resource, so the export takes it" % texts)
			assert_false(_matches(texts, left_out), "%s: %s" % [preset, texts])
		for folder: String in ["audio/voice", "audio/voice/en"]:
			assert_false(_matches(folder + "/guard_mark_01.ogg", left_out), "%s: %s" % [preset, folder])


## macOS and Windows show one text to everybody, whatever language the system has.
func test_the_copyright_is_in_both_languages() -> void:
	var presets: ConfigFile = _presets()
	for preset: String in PRESETS:
		var copyright: String = presets.get_value(preset + ".options", "application/copyright")
		assert_string_contains(copyright, "Усі права захищено.")
		assert_string_contains(copyright, "All rights reserved.")


## NSIS takes the first language for a system that has none of them.
func test_the_installer_for_windows_says_everything_in_both_languages() -> void:
	var script: String = FileAccess.get_file_as_string(INSTALLER)
	var english: int = script.find("!insertmacro MUI_LANGUAGE \"English\"")
	assert_gt(english, 0)
	assert_gt(script.find("!insertmacro MUI_LANGUAGE \"Ukrainian\""), english, "English is the first")
	var texts: Dictionary[String, PackedStringArray] = {}
	for found: RegExMatch in RegEx.create_from_string("(?m)^LangString (\\w+) \\$\\{LANG_(\\w+)\\} \"(.+)\"$").search_all(script):
		var languages: PackedStringArray = texts.get_or_add(found.get_string(1), PackedStringArray())
		languages.append(found.get_string(2))
		assert_eq(_is_cyrillic(found.get_string(3)), found.get_string(2) == "UKRAINIAN", found.get_string())
	assert_gt(texts.size(), 3)
	for text: String in texts:
		assert_eq(texts[text], PackedStringArray(["ENGLISH", "UKRAINIAN"]), text)
	for line: String in script.split("\n"):
		if not line.contains("${LANG_UKRAINIAN}"):
			assert_false(_is_cyrillic(line), line)


func test_the_help_in_the_disk_image_is_in_both_languages() -> void:
	var ukrainian: String = FileAccess.get_file_as_string(HELP_UKRAINIAN)
	var english: String = FileAccess.get_file_as_string(HELP_ENGLISH)
	assert_true(_is_cyrillic(ukrainian))
	assert_false(_is_cyrillic(english))
	assert_eq(english.split("\n").size(), ukrainian.split("\n").size(), "the same steps")
	for name: String in ["Applications", "System Settings", "Privacy & Security", "Open Anyway"]:
		assert_string_contains(english, name)
	var script: String = FileAccess.get_file_as_string("res://tools/make_installers.sh")
	for file: String in [HELP_UKRAINIAN, HELP_ENGLISH]:
		assert_string_contains(script, "add_help %s " % file.get_file())


## The links lead to the files of this version. The page of the release gets its number from
## tools/make_installers.sh.
func test_the_pages_offer_this_version_for_download() -> void:
	var version: String = ProjectSettings.get_setting("application/config/version")
	_assert_links("res://README.md", version)
	_assert_links("res://tools/installer/release.md", "@VERSION@")


func _assert_links(page: String, version: String) -> void:
	var text: String = FileAccess.get_file_as_string(page)
	for file: String in ["mac.dmg", "windows-setup.exe"]:
		assert_string_contains(text, "/releases/download/v%s/Poltva-%s-%s" % [version, version, file])
	for found: RegExMatch in RegEx.create_from_string("Poltva-([\\d.]+|@VERSION@)-|/download/v([^/]+)/").search_all(text):
		assert_eq(found.get_string(1) + found.get_string(2), version, "%s: %s" % [page, found.get_string()])


func _presets() -> ConfigFile:
	var presets: ConfigFile = ConfigFile.new()
	assert_eq(presets.load("res://export_presets.cfg"), OK)
	return presets


func _matches(path: String, filters: PackedStringArray) -> bool:
	for filter: String in filters:
		if path.matchn(filter.strip_edges()):
			return true
	return false


func _is_cyrillic(text: String) -> bool:
	return RegEx.create_from_string("\\p{Cyrillic}").search(text) != null
