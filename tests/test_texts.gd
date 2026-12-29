extends GutTest
## Criterion 6.1 of phase 6: every text of the game is there in both languages. The texts of the screen stand
## in texts/ under the same keys, the lines and the answers in data/, and nothing is left in a script, a scene or a
## resource of the app. The files are read as they are written, so a text that is added later is looked at as well.
## What the player really sees is in test_english.gd.

const LANGUAGES: Array[String] = ["uk", "en"]
## The endings of the files in which a text can stand. Models, pictures and sounds have no text of the screen.
const WITH_TEXT: PackedStringArray = ["gd", "tscn", "tres", "json", "gdshader", "gdshaderinc"]
const LINES: String = "res://data/lines.json"
const TALKS: String = "res://data/talks.json"

## What the Ukrainian texts write in Latin letters.
const LATIN_NAMES: Dictionary[String, String] = {
	"Claude Code": "a program", "Claude Opus": "its model", "ElevenLabs": "a service", "Suno": "a service",
	"Godot Engine": "the engine", "Esc": "a key", "PageUp": "a key", "PageDown": "a key", "F1": "a key", "F4": "a key",
}

## Where Ukrainian letters may stand in the app, which strings there, as a pattern, and why. All other texts
## belong into texts/. "level/probe*" is also the free camera, which has its help in a scene of its own.
const UKRAINIAN_ALLOWED: Dictionary[String, Array] = {
	"level/footbridge_gate/wall_brush.gd": ["^.$", "the letters that the brush can paint on a wall"],
	"level/footbridge_gate/water_marks.gd": ["^СЬОГОДНІ$", "painted on the wall beside the mark of the day"],
	"player/player_map_letters.gd": ["^.$", "the letters that the boy can draw"],
	"level/debug_keys.*": ["", "help for whoever checks the level. No player sees it"],
	"level/probe*": ["", "help for whoever checks the level. No player sees it"],
	"menu/*": ["^Українська$", "each language has its own name for itself, in both languages of the menus"],
	"autoload/settings.gd": ["^Українська$", "the same"],
}
## The same for the files with data: the fields that hold the Ukrainian text beside the English one.
const UKRAINIAN_FIELDS: Dictionary[String, PackedStringArray] = {
	LINES: ["text_uk", "spoken_uk"], TALKS: ["text_uk"],
}

const KEY: String = "^[A-Z][A-Z0-9]*(_[A-Z0-9]+)+$"
## A key that a script puts together: "STAGE_%d", or "CAPTION_" with the rest after it.
const PART_OF_KEY: String = "^[A-Z][A-Z0-9]*_([A-Z0-9_]*%[sd][A-Z0-9_]*|[A-Z0-9_]*_|)$"
## Files with strings that look like keys and are something else.
const NO_KEYS: Dictionary[String, String] = {
	"actors/crowd/crowd_ways.gd": "names of constants in level/hall_ground.gd",
	"tools/probe/frame_recorder.gd": "a variable of the system",
}

## The properties by which a node of a scene shows a text.
const TEXT_PROPERTIES: Array[StringName] = [
	&"text", &"prompt", &"prompt_without_need", &"offer_with_weapon", &"tooltip_text", &"placeholder_text", &"title",
]
## Texts of a scene that are the same in every language: the names of people and programs.
const NO_TRANSLATION: Dictionary[String, PackedStringArray] = {
	"menu/credits.tscn": ["Author", "Engine", "Blender", "Python", "Gut"],
}

## All strings of the app, read once.
static var _strings: Array[TextFiles.Found] = []


func after_each() -> void:
	TranslationServer.set_locale(Settings.language)


func after_all() -> void:
	_strings.clear()


# The two files


func test_both_languages_have_the_same_keys_in_the_same_order() -> void:
	var keys: Array[PackedStringArray] = []
	for language: String in LANGUAGES:
		var own: PackedStringArray = []
		for entry: TextFiles.Entry in TextFiles.read(language).slice(1):
			assert_false(entry.key in own, "%s.po:%d: %s is there twice" % [language, entry.line, entry.key])
			assert_true(_is_key(entry.key), "%s.po:%d: \"%s\" has the form of a key" % [language, entry.line, entry.key])
			own.append(entry.key)
		assert_gt(own.size(), 300, "%s.po has been read" % language)
		keys.append(own)
	assert_eq(_without(keys[0], keys[1]), PackedStringArray(), "only in uk.po")
	assert_eq(_without(keys[1], keys[0]), PackedStringArray(), "only in en.po")
	assert_eq(keys[0], keys[1], "in the same order, so that one can lay them side by side")


func test_each_file_says_which_language_it_is() -> void:
	assert_eq(LANGUAGES, Settings.LANGUAGES)
	for language: String in LANGUAGES:
		var head: Dictionary[String, String] = TextFiles.read_head(language)
		assert_eq(head.get("Language", ""), language)
		assert_string_contains(head.get("Content-Type", ""), "UTF-8")


func test_no_text_is_empty() -> void:
	for language: String in LANGUAGES:
		for entry: TextFiles.Entry in TextFiles.read(language).slice(1):
			assert_gt(entry.forms.size(), 0, "%s.po:%d: %s" % [language, entry.line, entry.key])
			for form: String in entry.forms:
				assert_false(form.strip_edges().is_empty(), "%s.po:%d: %s is empty" % [language, entry.line, entry.key])


## In the same order as well, because the values are put in one after another.
func test_the_places_for_names_and_numbers_agree() -> void:
	var english: Dictionary[String, TextFiles.Entry] = TextFiles.by_key("en")
	var with_places: int = 0
	for entry: TextFiles.Entry in TextFiles.read("uk").slice(1):
		if not english.has(entry.key):
			continue
		var wanted: PackedStringArray = TextFiles.placeholders_in(entry.forms[0])
		with_places += 1 if not wanted.is_empty() else 0
		for form: String in entry.forms + english[entry.key].forms:
			assert_eq(TextFiles.placeholders_in(form), wanted, "%s: \"%s\"" % [entry.key, form])
	assert_gt(with_places, 15)


func test_the_forms_for_numbers_are_complete() -> void:
	var plurals: Array[PackedStringArray] = []
	for language: String in LANGUAGES:
		var rule: String = TextFiles.read_head(language).get("Plural-Forms", "")
		var count: int = rule.get_slice("nplurals=", 1).get_slice(";", 0).to_int()
		assert_eq(count, {"uk": 3, "en": 2}[language], rule)
		var own: PackedStringArray = []
		for entry: TextFiles.Entry in TextFiles.read(language).slice(1):
			if entry.is_plural:
				own.append(entry.key)
				assert_eq(entry.plural_key, entry.key, "the scripts ask with the same key twice")
				assert_eq(TextFiles.placeholders_in(entry.forms[0]), PackedStringArray(["%d"]))
			assert_eq(entry.forms.size(), count if entry.is_plural else 1, "%s.po: %s" % [language, entry.key])
		plurals.append(own)
	assert_eq(plurals[0], plurals[1])
	assert_has(plurals[0], "COUNT_MATCHES")


## The rule of each language, with the engine that the game uses.
func test_a_number_gets_the_right_form() -> void:
	var expected: Dictionary[String, Dictionary] = {
		"uk": {
			1: "1 сірник", 2: "2 сірники", 4: "4 сірники", 5: "5 сірників", 11: "11 сірників", 12: "12 сірників",
			14: "14 сірників", 21: "21 сірник", 23: "23 сірники", 25: "25 сірників", 111: "111 сірників", 112: "112 сірників",
		},
		"en": {1: "1 match", 2: "2 matches", 5: "5 matches", 11: "11 matches", 21: "21 matches", 101: "101 matches"},
	}
	for language: String in expected:
		TranslationServer.set_locale(language)
		for number: int in expected[language]:
			assert_eq(tr_n("COUNT_MATCHES", "COUNT_MATCHES", number) % number, expected[language][number])


## project.godot names the files, and the engine reads in them what stands there.
func test_the_engine_knows_every_text() -> void:
	for language: String in LANGUAGES:
		TranslationServer.set_locale(language)
		for entry: TextFiles.Entry in TextFiles.read(language).slice(1):
			var known: String = tr_n(entry.key, entry.key, 1) if entry.is_plural else tr(entry.key)
			assert_eq(known, entry.forms[0], "%s: %s" % [language, entry.key])


func test_the_english_texts_hold_no_ukrainian_letter() -> void:
	for entry: TextFiles.Entry in TextFiles.read("en"):
		for form: String in entry.forms:
			assert_false(TextFiles.has_cyrillic(form), "en.po:%d: %s: \"%s\"" % [entry.line, entry.key, form])


## A single Latin letter in a Ukrainian word looks the same and is found here too.
func test_the_ukrainian_texts_hold_no_latin_word_but_names() -> void:
	var met: Dictionary[String, bool] = {}
	for entry: TextFiles.Entry in TextFiles.read("uk").slice(1):
		for form: String in entry.forms:
			var rest: String = form
			for place: String in TextFiles.placeholders_in(form):
				rest = rest.replace(place, "")
			for known: String in LATIN_NAMES:
				if known in rest:
					met[known] = true
					rest = rest.replace(known, "")
			assert_eq(TextFiles.words_in(rest, TextFiles.LATIN), PackedStringArray(), "uk.po:%d: \"%s\"" % [entry.line, form])
	assert_eq(met.size(), LATIN_NAMES.size(), "each of the names is still needed: %s" % [met.keys()])


# What people say


func test_every_line_has_both_texts() -> void:
	var lines: Array = JSON.parse_string(FileAccess.get_file_as_string(LINES))
	assert_eq(lines.size(), Lines.get_ids().size())
	var missing: PackedStringArray = []
	for line: Dictionary in lines:
		for language: String in LANGUAGES:
			if String(line.get("text_" + language, "")).strip_edges().is_empty():
				missing.append("%s: text_%s" % [line["id"], language])
		assert_false(TextFiles.has_cyrillic(line.get("text_en", "")), "%s: %s" % [line["id"], line.get("text_en", "")])
		for field: String in ["text_uk", "spoken_uk"]:
			assert_eq(TextFiles.words_in(line[field], TextFiles.LATIN), PackedStringArray(), "%s: %s" % [line["id"], line[field]])
	assert_eq(missing.size(), 0, "without a text: %s" % _first_of(missing))


func test_every_answer_has_both_texts() -> void:
	var answers: int = 0
	for talk: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(TALKS)):
		for answer: Dictionary in talk.get("answers", []):
			answers += 1
			for language: String in LANGUAGES:
				assert_false(String(answer.get("text_" + language, "")).strip_edges().is_empty(), "%s: %s" % [talk["id"], answer])
			assert_false(TextFiles.has_cyrillic(answer.get("text_en", "")), "%s: %s" % [talk["id"], answer])
			assert_eq(TextFiles.words_in(answer["text_uk"], TextFiles.LATIN), PackedStringArray(), "%s: %s" % [talk["id"], answer])
	assert_eq(answers, 6, "three colours, twice")


# What scripts, scenes and resources hold


func test_the_search_reads_what_it_should() -> void:
	var files: PackedStringArray = TextFiles.in_app(WITH_TEXT)
	for path: String in [
		"autoload/settings.gd", "menu/credits.tscn", "menu/theme.tres", "data/lines.json", "level/hall_layout.json",
		"player/player_purse.gd", "materials/brick.tres", "shaders/hands_paper.gdshader", "actors/feeler.tscn",
	]:
		assert_has(files, "res://" + path)
	for path: String in files:
		assert_false(path.begins_with("res://tests/") or path.begins_with("res://addons/"), path)
	var sample: Array[TextFiles.Found] = TextFiles.strings_in("res://menu/quick_settings.gd")
	assert_false(sample.any(func(found: TextFiles.Found) -> bool: return "Tab shows" in found.text), "no comments")
	assert_true(sample.any(func(found: TextFiles.Found) -> bool: return found.text == "%d %%"))


func test_no_ukrainian_text_is_left_outside_of_the_files_for_it() -> void:
	var left: PackedStringArray = []
	var needed: Dictionary[String, bool] = {}
	for found: TextFiles.Found in _all_strings():
		if UKRAINIAN_FIELDS.has(found.path) or not TextFiles.has_cyrillic(found.text):
			continue
		var place: String = _allowed_at(found)
		if place.is_empty():
			left.append(str(found))
		needed[place] = true
	assert_eq(left.size(), 0, "\n" + "\n".join(left))
	for place: String in UKRAINIAN_ALLOWED:
		if UKRAINIAN_ALLOWED[place][0] != "^Українська$":
			assert_true(needed.has(place), "%s still needs its exception: %s" % [place, UKRAINIAN_ALLOWED[place][1]])


func test_the_data_hold_ukrainian_only_beside_the_english_text() -> void:
	for path: String in UKRAINIAN_FIELDS:
		var found: Dictionary[String, bool] = {}
		_find_fields(JSON.parse_string(FileAccess.get_file_as_string(path)), "", found)
		var fields: Array[String] = found.keys()
		fields.sort()
		var wanted: Array[String] = []
		wanted.assign(UKRAINIAN_FIELDS[path])
		wanted.sort()
		assert_eq(fields, wanted, path)


func test_every_key_that_the_game_names_exists() -> void:
	var known: Dictionary[String, TextFiles.Entry] = TextFiles.by_key("uk")
	var unknown: PackedStringArray = []
	var named: int = 0
	for found: TextFiles.Found in _all_strings():
		if NO_KEYS.has(found.path.trim_prefix("res://")):
			continue
		if _is_key(found.text):
			named += 1
			if not known.has(found.text):
				unknown.append(str(found))
		elif _is_part_of_key(found.text) and not known.keys().any(_fits.bind(found.text)):
			unknown.append(str(found))
	assert_gt(named, 300, "the game names its texts by their keys")
	assert_eq(unknown.size(), 0, "\n" + "\n".join(unknown))


func test_every_key_is_used() -> void:
	var used: Dictionary[String, bool] = {}
	var parts: Dictionary[String, bool] = {}
	for found: TextFiles.Found in _all_strings():
		if _is_part_of_key(found.text):
			parts[found.text] = true
		used[found.text] = true
	var idle: PackedStringArray = []
	for key: String in TextFiles.by_key("uk"):
		if not used.has(key) and not parts.keys().any(func(part: String) -> bool: return _fits(key, part)):
			idle.append(key)
	assert_eq(idle.size(), 0, ", ".join(idle))


## So an English word that somebody has written into a scene is found too, which no other test here would see.
func test_every_text_of_a_scene_is_a_key() -> void:
	var known: Dictionary[String, TextFiles.Entry] = TextFiles.by_key("uk")
	var others: PackedStringArray = []
	var texts: int = 0
	for path: String in TextFiles.in_app(["tscn"]):
		var short: String = path.trim_prefix("res://")
		if short.match("level/debug_keys.*") or short.match("level/probe*"):
			continue
		var state: SceneState = (load(path) as PackedScene).get_state()
		for node: int in state.get_node_count():
			for property: int in state.get_node_property_count(node):
				var value: Variant = state.get_node_property_value(node, property)
				if not state.get_node_property_name(node, property) in TEXT_PROPERTIES or not value is String:
					continue
				texts += 1
				if known.has(value) or TextFiles.find_all("\\p{L}", value).is_empty():
					continue
				if not String(state.get_node_name(node)) in NO_TRANSLATION.get(short, PackedStringArray()):
					others.append("%s: %s \"%s\"" % [short, state.get_node_path(node), value])
	assert_gt(texts, 60)
	assert_eq(others.size(), 0, "\n" + "\n".join(others))


# Helpers


static func _all_strings() -> Array[TextFiles.Found]:
	if _strings.is_empty():
		for path: String in TextFiles.in_app(WITH_TEXT):
			_strings.append_array(TextFiles.strings_in(path))
		_strings.append_array(TextFiles.strings_in(TextFiles.PROJECT))
	return _strings


static func _is_key(text: String) -> bool:
	return not TextFiles.find_all(KEY, text).is_empty()


static func _is_part_of_key(text: String) -> bool:
	return not TextFiles.find_all(PART_OF_KEY, text).is_empty()


## Whether a script that puts keys together from this part can mean the key.
static func _fits(key: String, part: String) -> bool:
	return key.match(part.replace("%s", "*").replace("%d", "*") + ("*" if part.ends_with("_") else ""))


## The entry of UKRAINIAN_ALLOWED for a string, or nothing.
static func _allowed_at(found: TextFiles.Found) -> String:
	for place: String in UKRAINIAN_ALLOWED:
		if not found.path.trim_prefix("res://").match(place):
			continue
		var pattern: String = UKRAINIAN_ALLOWED[place][0]
		if pattern.is_empty() or not TextFiles.find_all(pattern, found.text).is_empty():
			return place
	return ""


static func _find_fields(value: Variant, field: String, found: Dictionary[String, bool]) -> void:
	if value is Array:
		for each: Variant in value as Array:
			_find_fields(each, field, found)
	elif value is Dictionary:
		for name: String in value as Dictionary:
			_find_fields((value as Dictionary)[name], name, found)
	elif value is String and TextFiles.has_cyrillic(value as String):
		found[field] = true


static func _without(all: PackedStringArray, others: PackedStringArray) -> PackedStringArray:
	return PackedStringArray(Array(all).filter(func(one: String) -> bool: return not one in others))


static func _first_of(all: PackedStringArray) -> String:
	return "%d, such as %s" % [all.size(), ", ".join(all.slice(0, 5))] if not all.is_empty() else "none"
