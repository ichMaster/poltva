class_name Lines
extends RefCounted
## What people say, from data/lines.json. One place reads the file, and everybody asks here.

const FILE: String = "res://data/lines.json"
const ANY: StringName = &"any"
## The name in front of a subtitle, as a key of texts/.
const NAMES: Dictionary[StringName, String] = {
	&"myroslava": "NAME_MYROSLAVA",
	&"teofila": "NAME_TEOFILA",
	&"hnat": "NAME_HNAT",
	&"yurchyk": "NAME_YURCHYK",
	&"ostap": "NAME_OSTAP",
	&"guard": "NAME_GUARD",
	&"sych": "NAME_SYCH",
	&"resident_1": "NAME_RESIDENT_1",
	&"resident_2": "NAME_RESIDENT_2",
	&"resident_3": "NAME_RESIDENT_3",
	&"resident_4": "NAME_RESIDENT_4",
}
## Whom the player does not know yet: the fact that changes it. Until then a subtitle begins
## with STRANGER.
const KNOWN_BY: Dictionary[StringName, StringName] = {&"ostap": &"ostap_is_known"}
const STRANGER: String = "NAME_STRANGER"


## One line. A missing recording is no error: then only the subtitle is shown.
class Line:
	var id: StringName
	var speaker: StringName
	var is_rumour: bool = false
	## The residents say it to each other when the water runs away before their eyes, and never again.
	var is_whisper: bool = false
	## The subtitle and the path of the recording, for each of Settings.LANGUAGES.
	var texts: Dictionary[String, String] = {}
	var audios: Dictionary[String, String] = {}
	## Both in the language of this moment. What is set here is the same in every language.
	var text: String:
		get:
			return texts.get(Settings.language, "")
		set(value):
			for language: String in Settings.LANGUAGES:
				texts[language] = value
	var audio: String:
		get:
			return audios.get(Settings.language, "")
		set(value):
			for language: String in Settings.LANGUAGES:
				audios[language] = value
	## The first stage of the story in which it may be heard. A note for whoever reads the file:
	## the water and the facts decide.
	var stage: int = 1
	## &"any", &"drought", &"working" or &"surge".
	var water: StringName = ANY
	## The facts of QuestState that the player must know.
	var requires: Array[StringName] = []
	## The facts that she must not know, because they have made the line untrue.
	var unless: Array[StringName] = []


static var _lines: Dictionary[StringName, Line] = {}


## The line, or null if there is none with this id.
static func find(id: StringName) -> Line:
	return _all().get(id)


static func get_ids() -> Array[StringName]:
	return _all().keys()


static func get_rumours() -> Array[Line]:
	return _all_that(func(line: Line) -> bool: return line.is_rumour)


## In the order in which they are said, which is that of the file.
static func get_whispers() -> Array[Line]:
	return _all_that(func(line: Line) -> bool: return line.is_whisper)


## The name of a speaker as far as the player knows it, in the language of this moment.
static func name_for(speaker: StringName) -> String:
	if KNOWN_BY.has(speaker) and not QuestState.knows(KNOWN_BY[speaker]):
		return TranslationServer.translate(STRANGER)
	return TranslationServer.translate(NAMES.get(speaker, String(speaker)))


## Whether it fits the water of this moment and what the player knows.
static func is_allowed(line: Line) -> bool:
	return (fits_water(line.water) and line.requires.all(QuestState.knows)
			and not line.unless.any(QuestState.knows))


## While the water moves, its state names where it is going. What people say about the drought or
## the working level is true only when the water has come there. A surge is one from the first
## second of the rise.
static func fits_water(water: StringName) -> bool:
	if water == ANY:
		return true
	var state: WaterSystem.State = WaterSystem.get_state()
	return water == name_of(state) and (state == WaterSystem.State.SURGE or not WaterSystem.is_moving())


## The name of a water state in the data files.
static func name_of(state: WaterSystem.State) -> StringName:
	return StringName(String(WaterSystem.State.keys()[state]).to_lower())


static func _all() -> Dictionary[StringName, Line]:
	if _lines.is_empty():
		var entries: Array = JSON.parse_string(FileAccess.get_file_as_string(FILE))
		for entry: Dictionary in entries:
			var line: Line = _read(entry)
			_lines[line.id] = line
	return _lines


static func _all_that(is_one: Callable) -> Array[Line]:
	var found: Array[Line] = []
	found.assign(_all().values().filter(is_one))
	return found


static func _read(entry: Dictionary) -> Line:
	var line: Line = Line.new()
	line.id = StringName(entry["id"] as String)
	line.speaker = StringName(entry["speaker"] as String)
	line.is_rumour = entry.get("kind", "") == "rumour"
	line.is_whisper = entry.get("kind", "") == "whisper"
	line.texts = {"uk": entry["text_uk"], "en": entry["text_en"]}
	line.audios = {"uk": "res://" + (entry["audio"] as String), "en": "res://" + (entry["audio_en"] as String)}
	line.stage = int(entry["stage"])
	line.water = StringName(entry["water"] as String)
	for fact: String in entry.get("requires", []):
		line.requires.append(StringName(fact))
	for fact: String in entry.get("unless", []):
		line.unless.append(StringName(fact))
	return line
