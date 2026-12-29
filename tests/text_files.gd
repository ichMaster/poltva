class_name TextFiles
extends RefCounted
## What the tests of the texts share: the files in texts/ as they are written and not as the engine has
## read them, and the strings of every file that goes into the app.


## A string of a script, a scene or a resource, and where it stands.
class Found:
	var path: String
	var line: int
	var text: String

	func _to_string() -> String:
		return "%s:%d \"%s\"" % [path.trim_prefix("res://"), line, text.c_escape()]


## One text of a file in texts/. A text with a number has as many forms as the language needs.
class Entry:
	var key: String
	var line: int
	var forms: PackedStringArray = []
	var is_plural: bool = false
	## The second key of a text with a number.
	var plural_key: String = ""


const FOLDER: String = "res://texts/"
const PRESETS: String = "res://export_presets.cfg"
const PROJECT: String = "res://project.godot"
## Comments come out of the search as empty groups, so a string in a comment is none.
const SCRIPT_STRINGS: String = "#[^\\n]*|\"\"\"((?:[^\\\\]|\\\\[\\s\\S])*?)\"\"\"|\"((?:[^\"\\\\\\n]|\\\\[\\s\\S])*)\"|'((?:[^'\\\\\\n]|\\\\[\\s\\S])*)'"
const SCENE_STRINGS: String = "\"((?:[^\"\\\\]|\\\\[\\s\\S])*)\""
const SHADER_COMMENTS: String = "//[^\\n]*|/\\*[\\s\\S]*?\\*/"
const CYRILLIC: String = "[\\x{0400}-\\x{052F}]"
const LATIN: String = "[A-Za-z\\x{00C0}-\\x{024F}]+"
const PLACEHOLDER: String = "%[-+ 0-9.*]*[a-zA-Z%]"

static var _patterns: Dictionary[String, RegEx] = {}


static func path_of(language: String) -> String:
	return FOLDER + language + ".po"


## The texts in the order of the file. The first one, without a key, is the head of the file.
static func read(language: String) -> Array[Entry]:
	var entries: Array[Entry] = []
	var number: int = 0
	## To what a row that begins with a quotation mark belongs.
	var goes_on: String = ""
	for row: String in FileAccess.get_file_as_string(path_of(language)).split("\n"):
		number += 1
		if row.is_empty() or row.begins_with("#"):
			continue
		var word: String = row.get_slice(" ", 0) if not row.begins_with("\"") else goes_on
		var text: String = row.substr(row.find("\"") + 1).trim_suffix("\"").c_unescape()
		if row.begins_with("msgid "):
			entries.append(Entry.new())
			entries[-1].line = number
			entries[-1].key = text
		elif word == "msgid":
			entries[-1].key += text
		elif word == "msgid_plural":
			entries[-1].is_plural = true
			entries[-1].plural_key += text
		elif not row.begins_with("\""):
			entries[-1].forms.append(text)
		else:
			entries[-1].forms[-1] += text
		goes_on = word
	return entries


## The head of the file: "Language" and so on.
static func read_head(language: String) -> Dictionary[String, String]:
	var head: Dictionary[String, String] = {}
	for row: String in read(language)[0].forms[0].split("\n", false):
		head[row.get_slice(": ", 0)] = row.substr(row.find(": ") + 2)
	return head


static func by_key(language: String) -> Dictionary[String, Entry]:
	var found: Dictionary[String, Entry] = {}
	for entry: Entry in read(language).slice(1):
		found[entry.key] = entry
	return found


static func find_all(pattern: String, text: String) -> Array[RegExMatch]:
	if not _patterns.has(pattern):
		_patterns[pattern] = RegEx.create_from_string(pattern)
	return _patterns[pattern].search_all(text)


static func words_in(text: String, pattern: String) -> PackedStringArray:
	var words: PackedStringArray = []
	for found: RegExMatch in find_all(pattern, text):
		words.append(found.get_string())
	return words


static func has_cyrillic(text: String) -> bool:
	return not find_all(CYRILLIC, text).is_empty()


## "%s", "%d" and so on, in their order. "%%" is only a sign.
static func placeholders_in(text: String) -> PackedStringArray:
	var found: PackedStringArray = words_in(text, PLACEHOLDER)
	while "%%" in found:
		found.remove_at(found.find("%%"))
	return found


## A pattern that finds this text with anything in the places of "%s" and so on.
static func pattern_of(text: String) -> String:
	var pattern: String = ""
	var rest: int = 0
	for found: RegExMatch in find_all(PLACEHOLDER, text):
		pattern += _escaped(text.substr(rest, found.get_start() - rest))
		pattern += "%" if found.get_string() == "%%" else ".*"
		rest = found.get_end()
	return pattern + _escaped(text.substr(rest))


static func _escaped(text: String) -> String:
	return RegEx.create_from_string("[^\\w\\s]").sub(text, "\\$0", true)


## All files with one of these endings that the app is built from, by the filters of the builds. A new
## folder is among them by itself.
static func in_app(endings: PackedStringArray) -> PackedStringArray:
	var presets: ConfigFile = ConfigFile.new()
	if presets.load(PRESETS) != OK:
		return []
	var left_out: PackedStringArray = []
	for section: String in presets.get_sections():
		var filter: String = presets.get_value(section, "exclude_filter", "")
		if not filter.is_empty():
			var parts: PackedStringArray = filter.split(",")
			# A file is in the app if one of the builds holds it.
			left_out = parts if left_out.is_empty() else PackedStringArray(
					Array(left_out).filter(func(part: String) -> bool: return part in parts))
	var found: PackedStringArray = []
	_look_into("res://", endings, left_out, found)
	return found


static func _look_into(folder: String, endings: PackedStringArray, left_out: PackedStringArray, found: PackedStringArray) -> void:
	if FileAccess.file_exists(folder.path_join(".gdignore")):
		return
	for file: String in DirAccess.get_files_at(folder):
		var path: String = folder.path_join(file)
		if file.get_extension() in endings and not _is_left_out(path, left_out):
			found.append(path)
	for inner: String in DirAccess.get_directories_at(folder):
		if not inner.begins_with(".") and not _is_left_out(folder.path_join(inner) + "/", left_out):
			_look_into(folder.path_join(inner), endings, left_out, found)


static func _is_left_out(path: String, left_out: PackedStringArray) -> bool:
	return Array(left_out).any(func(part: String) -> bool: return path.trim_prefix("res://").match(part))


## Every string of a script, a scene, a resource or a JSON file, and of a shader all that is no comment.
static func strings_in(path: String) -> Array[Found]:
	var content: String = FileAccess.get_file_as_string(path)
	var ending: String = path.get_extension()
	var found: Array[Found] = []
	if ending in ["gdshader", "gdshaderinc"]:
		for part: String in _cut(content, SHADER_COMMENTS):
			found.append(_found(path, 0, part))
		return found
	var line: int = 1
	var counted_to: int = 0
	for hit: RegExMatch in find_all(SCRIPT_STRINGS if ending == "gd" else SCENE_STRINGS, content):
		line += content.count("\n", counted_to, hit.get_start()) if hit.get_start() > counted_to else 0
		counted_to = hit.get_start()
		for group: int in range(1, hit.get_group_count() + 1):
			if not hit.get_string(group).is_empty():
				found.append(_found(path, line, _unescape(hit.get_string(group))))
	return found


static func _found(path: String, line: int, text: String) -> Found:
	var found: Found = Found.new()
	found.path = path
	found.line = line
	found.text = text
	return found


## The engine knows more signs with a backslash than c_unescape().
static func _unescape(text: String) -> String:
	for sign_code: RegExMatch in find_all("\\\\u([0-9a-fA-F]{4})", text):
		text = text.replace(sign_code.get_string(), char(sign_code.get_string(1).hex_to_int()))
	return text.c_unescape()


static func _cut(content: String, pattern: String) -> PackedStringArray:
	var parts: PackedStringArray = []
	var from: int = 0
	for hit: RegExMatch in find_all(pattern, content):
		parts.append(content.substr(from, hit.get_start() - from))
		from = hit.get_end()
	parts.append(content.substr(from))
	return parts
