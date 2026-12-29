class_name Talks
extends RefCounted
## How lines form conversations, from data/talks.json. For each character the first talk in the
## file that is allowed now is the one to play.

const FILE: String = "res://data/talks.json"


## An answer that the player can choose at the end of a talk.
class Answer:
	## The short text of the option in each of Settings.LANGUAGES, and in the language of this moment.
	var texts: Dictionary[String, String] = {}
	var text: String:
		get:
			return texts[Settings.language]
	## What Myroslava says then.
	var line: StringName = &""
	## The talk that follows.
	var then: StringName = &""


class Talk:
	var id: StringName
	## The character, as Lines.Line.speaker.
	var who: StringName
	var water: StringName = Lines.ANY
	## Facts that the player must know, and facts that she must not know yet.
	var requires: Array[StringName] = []
	var unless: Array[StringName] = []
	## The lines in order, also those of Myroslava.
	var lines: Array[StringName] = []
	## What the player knows once the talk has ended.
	var teaches: Array[StringName] = []
	## What she knows as soon as a line of the talk is over, by the line. She keeps it if the
	## talk is broken off afterwards.
	var teaches_with: Dictionary[StringName, Array] = {}
	var answers: Array[Answer] = []
	## The talk that goes on by itself when this one has ended, if it is allowed then.
	var leads_to: StringName = &""
	## Can be reached only through an answer, or because another talk leads to it.
	var only_after: bool = false
	## Those with the same conditions take turns.
	var takes_turns: bool = false

	## Everything that she knows after the whole talk.
	func get_facts() -> Array[StringName]:
		var facts: Array[StringName] = []
		for line: StringName in teaches_with:
			facts.append_array(teaches_with[line])
		facts.append_array(teaches)
		return facts


static var _talks: Array[Talk] = []


static func find(id: StringName) -> Talk:
	for talk: Talk in _all():
		if talk.id == id:
			return talk
	return null


## All talks of a character that are allowed now, in the order of the file.
static func allowed_with(who: StringName) -> Array[Talk]:
	return _all().filter(func(talk: Talk) -> bool: return talk.who == who and is_allowed(talk))


## Whether a character can begin it.
static func is_allowed(talk: Talk) -> bool:
	return not talk.only_after and is_true_now(talk)


## Whether it fits the water of this moment and what the player knows. Asked for a talk to which
## another one leads.
static func is_true_now(talk: Talk) -> bool:
	return Lines.fits_water(talk.water) and talk.requires.all(QuestState.knows) \
			and not talk.unless.any(QuestState.knows)


static func get_all() -> Array[Talk]:
	return _all().duplicate()


static func _all() -> Array[Talk]:
	if _talks.is_empty():
		var entries: Array = JSON.parse_string(FileAccess.get_file_as_string(FILE))
		for entry: Dictionary in entries:
			_talks.append(_read(entry))
	return _talks


static func _read(entry: Dictionary) -> Talk:
	var talk: Talk = Talk.new()
	talk.id = StringName(entry["id"] as String)
	talk.who = StringName(entry["with"] as String)
	talk.water = StringName(entry.get("water", "any") as String)
	talk.requires = _names(entry, "requires")
	talk.unless = _names(entry, "unless")
	talk.lines = _names(entry, "lines")
	talk.teaches = _names(entry, "teaches")
	var with_lines: Dictionary = entry.get("teaches_with", {})
	for line: String in with_lines:
		talk.teaches_with[StringName(line)] = _names(with_lines, line)
	talk.leads_to = StringName(entry.get("leads_to", "") as String)
	talk.only_after = entry.get("only_after", false)
	talk.takes_turns = entry.get("turns", false)
	for each: Dictionary in entry.get("answers", []):
		var answer: Answer = Answer.new()
		answer.texts = {"uk": each["text_uk"], "en": each["text_en"]}
		answer.line = StringName(each["line"] as String)
		answer.then = StringName(each["then"] as String)
		talk.answers.append(answer)
	return talk


static func _names(entry: Dictionary, field: String) -> Array[StringName]:
	var names: Array[StringName] = []
	for name: String in entry.get(field, []):
		names.append(StringName(name))
	return names
