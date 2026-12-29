extends GutTest
## Criterion 6.6 of phase 6: the Ukrainian version is the same as in release 1.0.0. What that release said
## stands in tests/data/, taken from its tag: the lines and conversations with all their fields, the
## recordings as checksums, and every Ukrainian text in its scripts and scenes. tests/data/README.md tells how the
## files were made. Nobody changes them: where this test fails, the game of today has to go back.
##
## Texts that are new since then are allowed, and stand in a list here.

const DATA: String = "res://tests/data/first_release.json"
const SCREENS: String = "res://tests/data/first_release_screens.json"
const RECORDINGS: String = "res://audio/voice/"
const RECORDING_COUNT: int = 358

## What a line and an answer have got since then.
const NEW_LINE_FIELDS: PackedStringArray = ["text_en", "audio_en", "spoken_en"]
const NEW_ANSWER_FIELDS: PackedStringArray = ["text_en"]

## The keys in texts/uk.po whose texts were not in the release, and why they are there.
const NEW_TEXTS: Dictionary[String, String] = {
	"MENU_ACCENT": "only the English version shows it", "CREDITS_ACCENT": "only the English version shows it",
	"SIGN_TODAY": "the signs are translated only for whoever cannot read them", "SIGN_TO_DRY_FORD": "the same",
	"SIGN_DRY_FORD_50_M": "the same", "SIGN_HIGHEST_WATER": "the same", "SIGN_TO_SLUICE_VALVE": "the same",
	"SETTINGS_LANGUAGE": "the choice of the language",
}
## Texts of the release that stand in texts/ in another form: the key, and how the old text comes out of it.
const IN_ANOTHER_FORM: Dictionary[String, Array] = {
	" (є лише %d)": ["PROMPT_TOO_FEW_MATCHES", " {text}", "the space belongs to the prompt before it"],
	" (немає жодного)": ["PROMPT_NO_MATCHES", " {text}", "the same"],
	"Tab – клавіші під час гри": ["HINT_KEYS_DURING_GAME", "{text}", "the key was only an example in the scene"],
}
const EXAMPLE_KEY: String = "Tab"
## The data hold only texts with Ukrainian letters. This one of the release has none.
const WITHOUT_LETTERS: Dictionary[String, String] = {"SETTINGS_KEY_SET": "«%s» – %s."}
## Texts of the release that no player has ever seen, so they may go or change.
const NEVER_SEEN: Dictionary[String, String] = {
	"Запитання?": "a scene showed it only in the editor", "Що буде далі.": "a scene showed it only in the editor",
}
const FOR_CHECKERS: PackedStringArray = ["level/debug_keys.gd", "level/debug_keys.tscn", "level/probe_camera.gd", "level/probe_camera.tscn"]
## Letters that are painted or drawn in the station and on the map. They stay where they are.
const PAINTED: PackedStringArray = [
	"level/footbridge_gate/wall_brush.gd", "level/footbridge_gate/water_marks.gd", "player/player_map_letters.gd",
]
const MENUS: String = "menu/"
## The functions stand in another order there. What they write is seen on the screens.
const REARRANGED: PackedStringArray = ["player/player_purse.gd"]
## What stands on a screen of the Ukrainian version since then, by the beginnings of the names of the screens. It stands
## beside the old texts, which are all there.
const NEW_ON_SCREEN: Dictionary[String, PackedStringArray] = {
	"main menu": ["English"],
	"settings, page Subtitles": ["Мова", "Українська", "English"],
}
## Texts that stand on a screen in another form, by the old one, and why.
const OTHER_ON_SCREEN: Dictionary[String, Array] = {
	"Завантаження…": ["Завантаження...", "three dots come one by one; before, the last letters came and went with them"],
}
## Screens that the release did not have, by the beginnings of their names.
const NEW_SCREENS: Array[String] = ["sign "]
const PROMPTS: String = "prompt "
const NO_BREAK: String = "\u00a0"

static var _release: Dictionary = {}


func before_all() -> void:
	_release = JSON.parse_string(FileAccess.get_file_as_string(DATA))


func after_all() -> void:
	_release = {}


func test_the_data_come_from_the_release() -> void:
	assert_eq(_release["release"], "v1.0.0")
	assert_eq(_release["commit"], "411bddf97fbe708c56fa94bc777fb1a8d048fd13")
	assert_eq((_release["lines"] as Array).size(), RECORDING_COUNT)
	assert_eq((_release["recordings"] as Dictionary).size(), RECORDING_COUNT)
	assert_gt((_release["texts"] as Dictionary).size(), 40, "files with texts")


func test_the_lines_are_the_same_in_every_field() -> void:
	var today: Array = JSON.parse_string(FileAccess.get_file_as_string(Lines.FILE))
	assert_eq(_ids(today), _ids(_release["lines"] as Array), "the same lines in the same order")
	_assert_same_rows(today, _release["lines"] as Array, NEW_LINE_FIELDS)


func test_the_conversations_and_answers_are_the_same() -> void:
	var today: Array = JSON.parse_string(FileAccess.get_file_as_string(Talks.FILE))
	assert_eq(_ids(today), _ids(_release["talks"] as Array))
	var answers: int = 0
	for talk: Dictionary in today:
		for answer: Dictionary in talk.get("answers", []):
			answers += 1
			for field: String in NEW_ANSWER_FIELDS:
				answer.erase(field)
	assert_eq(answers, 6)
	_assert_same_rows(today, _release["talks"] as Array, [])


## The bytes of the files. The English recordings lie in a folder of their own.
func test_the_recordings_are_the_same() -> void:
	var before: Dictionary = _release["recordings"]
	var today: PackedStringArray = []
	for file: String in DirAccess.get_files_at(RECORDINGS):
		if file.get_extension() == "ogg":
			today.append(file.get_basename())
	assert_eq(today.size(), RECORDING_COUNT)
	var changed: PackedStringArray = []
	for id: String in before:
		if FileAccess.get_sha256(RECORDINGS + id + ".ogg") != before[id]:
			changed.append(id)
	assert_eq(changed, PackedStringArray(), "missing or another recording")


## The game takes them for the lines when it speaks Ukrainian.
func test_ukrainian_lines_sound_with_these_recordings() -> void:
	assert_eq(Settings.language, "uk", "tests begin in Ukrainian")
	for before: Dictionary in _release["lines"]:
		var line: Lines.Line = Lines.find(StringName(before["id"] as String))
		assert_eq(line.audio, "res://" + (before["audio"] as String))
		assert_eq(line.text, before["text_uk"])


func test_every_text_of_the_release_is_still_there() -> void:
	var texts: Dictionary[String, bool] = {}
	var by_key: Dictionary[String, TextFiles.Entry] = TextFiles.by_key("uk")
	for key: String in by_key:
		for form: String in by_key[key].forms:
			texts[form] = true
	var missing: PackedStringArray = []
	var compared: int = 0
	for file: String in _release["texts"]:
		if file in FOR_CHECKERS or file in PAINTED:
			continue
		for text: String in _release["texts"][file]:
			compared += 1
			if not texts.has(text) and not NEVER_SEEN.has(text) and not _follows(text, by_key):
				missing.append("%s: \"%s\"" % [file, _show_spaces(text)])
	assert_gt(compared, 350)
	assert_eq(missing.size(), 0, "\n" + "\n".join(missing))


## Each at its place: in the scripts and scenes stand the keys of the same texts in the same order as the texts did. Two
## prompts that have changed places are found by this, though no screen shows which thing has which prompt. The menus
## have screens for all their texts.
func test_every_file_says_its_texts_in_the_same_order() -> void:
	var by_key: Dictionary[String, TextFiles.Entry] = TextFiles.by_key("uk")
	var differences: PackedStringArray = []
	var compared: int = 0
	for file: String in _release["texts"]:
		if file in FOR_CHECKERS or file in PAINTED or file.begins_with(MENUS):
			continue
		var before: PackedStringArray = []
		for text: String in _release["texts"][file]:
			if not NEVER_SEEN.has(text) and not IN_ANOTHER_FORM.has(text) and not text in before:
				before.append(text)
		var today: PackedStringArray = []
		for found: TextFiles.Found in TextFiles.strings_in("res://" + file):
			if not by_key.has(found.text) or NEW_TEXTS.has(found.text) or WITHOUT_LETTERS.has(found.text) or _is_in_another_form(found.text):
				continue
			for form: String in by_key[found.text].forms:
				if not form in today:
					today.append(form)
		compared += before.size()
		if file in REARRANGED:
			before.sort()
			today.sort()
		if today != before:
			differences.append("%s: %s and before %s" % [file, _show_spaces(str(today)), _show_spaces(str(before))])
	assert_gt(compared, 150)
	assert_eq(differences.size(), 0, "\n" + "\n".join(differences))


func test_what_is_painted_in_the_station_is_the_same() -> void:
	for file: String in PAINTED:
		var today: Array = TextFiles.strings_in("res://" + file).map(func(found: TextFiles.Found) -> String: return found.text)
		for text: String in _release["texts"][file]:
			assert_has(today, text, file)


func test_other_texts_are_new_on_purpose() -> void:
	var before: Dictionary[String, bool] = {}
	for file: String in _release["texts"]:
		for text: String in _release["texts"][file]:
			before[text] = true
	for text: String in IN_ANOTHER_FORM:
		before[_text_of(IN_ANOTHER_FORM[text][0] as String)] = true
	for key: String in WITHOUT_LETTERS:
		before[WITHOUT_LETTERS[key]] = true
	var unknown: PackedStringArray = []
	var by_key: Dictionary[String, TextFiles.Entry] = TextFiles.by_key("uk")
	for key: String in by_key:
		var is_old: bool = Array(by_key[key].forms).all(func(form: String) -> bool: return before.has(form))
		if not is_old and not NEW_TEXTS.has(key):
			unknown.append("%s: \"%s\"" % [key, _show_spaces("\" \"".join(by_key[key].forms))])
		assert_false(is_old and NEW_TEXTS.has(key), "%s is not new" % key)
	for key: String in NEW_TEXTS:
		assert_true(by_key.has(key), "%s is still there" % key)
	assert_eq(unknown.size(), 0, "\n" + "\n".join(unknown))


## Not only the texts are there, but each at its place: every screen is opened in Ukrainian and read. A key that stands
## at the wrong place is found by this.
func test_every_screen_says_the_same() -> void:
	var before: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(SCREENS))
	var level_files: PackedScene = load(App.GAME)
	var window_size: Vector2i = get_tree().root.size
	get_tree().root.size = Vector2i(1920, 1080)
	var screens: GameScreens = GameScreens.new()
	add_child(screens)
	var differences: PackedStringArray = []
	var prompts: Dictionary[String, bool] = {}
	var compared: int = 0
	for names: PackedStringArray in [GameScreens.MENU_SCREENS + screens.get_settings_screens(), PackedStringArray()]:
		if names.is_empty():
			await screens.enter_game()
			names = screens.get_game_screens()
		for screen: String in names:
			await screens.open(screen)
			var texts: PackedStringArray = []
			for text: String in screens.read().get_all():
				# The licences of the parts of the engine belong to its version.
				if text.length() <= ShownTexts.MOST_LETTERS:
					texts.append(text)
			if screen.begins_with(PROMPTS):
				for text: String in texts:
					prompts[text] = true
			elif before.has(screen):
				compared += 1
				var difference: String = _difference_between(PackedStringArray(before[screen] as Array), texts, _new_on(screen))
				if difference != "":
					differences.append("%s: %s" % [screen, difference])
			elif not NEW_SCREENS.any(func(beginning: String) -> bool: return screen.begins_with(beginning)):
				differences.append("%s: the release had no such screen" % screen)
	await screens.finish()
	screens.free()
	get_tree().root.size = window_size
	assert_not_null(level_files)
	for text: String in before[PROMPTS.strip_edges()]:
		if not prompts.has(text):
			differences.append("no thing has the prompt \"%s\"" % _show_spaces(text))
	assert_eq(compared, before.size() - 1, "all screens of the release")
	assert_eq(differences.size(), 0, "\n" + "\n".join(differences))


# Helpers


static func _new_on(screen: String) -> PackedStringArray:
	for beginning: String in NEW_ON_SCREEN:
		if screen.begins_with(beginning):
			return NEW_ON_SCREEN[beginning]
	return PackedStringArray()


## The same texts in the same order, apart from the new ones. Empty if so.
static func _difference_between(before: PackedStringArray, today: PackedStringArray, new_ones: PackedStringArray) -> String:
	var rest: Array = Array(today)
	for text: String in new_ones:
		rest.erase(text)
	for old: String in OTHER_ON_SCREEN:
		if before.has(old) and rest.has(OTHER_ON_SCREEN[old][0]):
			rest[rest.find(OTHER_ON_SCREEN[old][0])] = old
	if PackedStringArray(rest) == before:
		return ""
	var gone: Array = Array(before).filter(func(text: String) -> bool: return not text in rest)
	var added: Array = rest.filter(func(text: String) -> bool: return not text in before)
	if gone.is_empty() and added.is_empty():
		return "the same texts in another order or number: %s and before %s" % [rest, before]
	return "%s instead of %s" % [_show_spaces(str(added)), _show_spaces(str(gone))]


func _assert_same_rows(today: Array, before: Array, new_fields: PackedStringArray) -> void:
	for index: int in mini(today.size(), before.size()):
		var row: Dictionary = (today[index] as Dictionary).duplicate()
		for field: String in new_fields:
			row.erase(field)
		var old: Dictionary = before[index]
		if row != old:
			for field: String in old.keys() + row.keys():
				if row.get(field) != old.get(field):
					fail_test("%s: %s was %s and is %s" % [old["id"], field, old.get(field), row.get(field)])
	assert_gt(before.size(), 0)


func _ids(rows: Array) -> Array:
	return rows.map(func(row: Dictionary) -> String: return row["id"])


static func _follows(text: String, by_key: Dictionary[String, TextFiles.Entry]) -> bool:
	if not IN_ANOTHER_FORM.has(text) or not by_key.has(IN_ANOTHER_FORM[text][0]):
		return false
	var today: String = by_key[IN_ANOTHER_FORM[text][0]].forms[0]
	return text == (IN_ANOTHER_FORM[text][1] as String).replace("{text}", today).replace("%s", EXAMPLE_KEY)


static func _is_in_another_form(key: String) -> bool:
	return IN_ANOTHER_FORM.values().any(func(form: Array) -> bool: return form[0] == key)


static func _text_of(key: String) -> String:
	return TextFiles.by_key("uk")[key].forms[0]


static func _show_spaces(text: String) -> String:
	return text.replace(NO_BREAK, "<no-break space>").replace("\n", "\\n")
