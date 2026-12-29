extends GutTest
## Proves criteria 5.2 and 6.5, that every line has a final recording and a subtitle in both languages, criterion 3.8, that
## every line in lines.json has all fields and a recording of the right format, and the half of 3.6
## that lies in the data: the rumours, of which each can be heard. Also that every character always
## has something to say and that nothing in the files leads nowhere.
##
## For the story (criterion 4.8): the lines of all events are there, and the code plays them. Ostap tells
## everything before the choice whatever the water does, and after it only Hnat says how it has ended.

const TALKS: String = "res://data/talks.json"
const FIELDS: Array[String] = [
	"id", "speaker", "kind", "text_uk", "spoken_uk", "text_en", "audio", "audio_en", "stage", "water", "requires"]
## Those that only some lines have: the facts that make a rumour untrue, and an English text with the stress marked.
const SOMETIMES: Array[String] = ["unless", "spoken_en"]
const ENGLISH: String = "en"
const LANGUAGES: Array[String] = ["uk", ENGLISH]
## By the language: the fields of an entry, the folder of the recordings, and what is noted about them, see BUILT
## and HEARD.
const TEXT_IN: Dictionary[String, String] = {"uk": "text_uk", ENGLISH: "text_en"}
const AUDIO_IN: Dictionary[String, String] = {"uk": "audio", ENGLISH: "audio_en"}
const FOLDER_OF: Dictionary[String, String] = {"uk": "audio/voice", ENGLISH: "audio/voice/en"}
const KINDS: Array[String] = ["talk", "rumour", "event", "whisper", "aside"]
## What Myroslava says to herself: the id names the moment, and several for one moment are counted.
const ASIDES: String = "^myroslava_aside_[a-z]+(_[a-z]+)*_[0-9]{2}$"
const CHARACTERS: Array[StringName] = [&"guard", &"sych", &"teofila", &"hnat", &"yurchyk", &"ostap"]
const RESIDENTS: Array[StringName] = [&"resident_1", &"resident_2", &"resident_3", &"resident_4"]
const WATERS: Array[StringName] = [&"drought", &"working", &"surge"]
const TRUTH: StringName = &"bell_was_rung"
const SILENCE: StringName = &"gates_were_closed"
## Learned from what happens and not from somebody. The choice gives its facts in QuestState.
## The map of Sych shows the tunnels as soon as she has bought one, and she says to herself that they are missing
## on the one that Yurchyk hands out, see Asides.
const MAP_FACT: StringName = &"tunnels_are_on_the_map"
const MAPS_DIFFER: StringName = &"maps_differ"
const SEEN: Array[StringName] = [&"bell_was_seen_ringing", MAP_FACT, MAPS_DIFFER]
## The lines that Story, OstapCalls, Rescue and Ending play, with the stage to which their event belongs, from the
## plan of Phase 4.
const EVENTS: Dictionary[StringName, int] = {
	&"myroslava_intro_01": 1, &"myroslava_intro_02": 1, &"myroslava_intro_03": 1,
	&"myroslava_intro_04": 1, &"myroslava_intro_05": 1, &"myroslava_intro_06": 1,
	&"myroslava_intro_07": 1, &"myroslava_intro_08": 1, &"myroslava_intro_09": 1,
	&"myroslava_intro_11": 1, &"myroslava_intro_12": 1,
	&"myroslava_arrival_01": 1,
	&"myroslava_alone_01": 2, &"teofila_alone_01": 2, &"resident_1_calls_01": 2,
	&"resident_1_quarrel_01": 2, &"myroslava_quarrel_01": 2, &"resident_1_quarrel_02": 2,
	&"myroslava_quarrel_02": 2, &"resident_1_quarrel_03": 2,
	&"myroslava_drought_01": 3, &"myroslava_bricks_01": 3,
	&"ostap_wait_01": 4,
	&"ostap_crack_01": 5, &"myroslava_crack_01": 5, &"myroslava_hurry_01": 5, &"myroslava_hurry_02": 5,
	&"ostap_run_01": 5,
	&"ostap_calls_01": 5, &"ostap_calls_02": 5, &"ostap_calls_03": 5, &"ostap_calls_04": 5,
	&"myroslava_calls_01": 5, &"myroslava_calls_02": 5,
	&"ostap_truth_01": 5, &"myroslava_truth_01": 5,
	&"myroslava_silence_01": 5,
	&"hnat_calls_01": 5, &"hnat_calls_02": 5, &"hnat_calls_03": 5,
	&"hnat_rescue_01": 5, &"hnat_rescue_02": 5, &"hnat_rescue_03": 5, &"hnat_rescue_04": 5,
	&"hnat_meets_01": 5, &"hnat_meets_02": 5, &"hnat_meets_03": 5, &"hnat_meets_04": 5, &"hnat_meets_05": 5,
	&"myroslava_epilogue_truth_01": 5, &"myroslava_epilogue_truth_02": 5,
	&"myroslava_epilogue_silence_01": 5, &"myroslava_epilogue_silence_02": 5,
	&"myroslava_epilogue_silence_03": 5, &"myroslava_epilogue_silence_04": 5,
	&"myroslava_epilogue_silence_05": 5, &"myroslava_epilogue_silence_06": 5,
	&"myroslava_epilogue_silence_07": 5, &"myroslava_epilogue_silence_08": 5,
	&"myroslava_end_truth_01": 5, &"myroslava_end_truth_02": 5,
	&"myroslava_end_silence_01": 5, &"myroslava_end_silence_02": 5,
}
## The stage in which she meets somebody for the first time, and in which each water begins:
## the drought with stage 3, a surge at the gates of the sluice hall, which she reaches in stage 4.
const MET_IN: Dictionary[StringName, int] = {
	&"guard": 1, &"sych": 2, &"teofila": 2, &"hnat": 2, &"yurchyk": 2, &"ostap": 4,
	&"resident_1": 2, &"resident_2": 2, &"resident_3": 2, &"resident_4": 2,
}
const WATER_FROM: Dictionary[StringName, int] = {&"any": 1, &"working": 1, &"drought": 3, &"surge": 4}
const LAST_STAGE: int = 5
## Only after the silence Ostap calls for help, and Hnat calls her out of the water and pulls her up. These ids
## do not say so, nor do those with which he meets her at the door of the hall after the bell.
const AFTER_THE_SILENCE: String = "^((hnat|ostap|myroslava)_calls|hnat_rescue)_"
const AFTER_THE_BELL: String = "^hnat_meets_"
## What Hnat says after each choice.
const HNAT_TELLS: Dictionary[StringName, Array] = {
	TRUTH: [&"hnat_meets_01", &"hnat_meets_02", &"hnat_meets_03", &"hnat_meets_04", &"hnat_meets_05"],
	SILENCE: [&"hnat_calls_01", &"hnat_calls_02", &"hnat_calls_03",
			&"hnat_rescue_01", &"hnat_rescue_02", &"hnat_rescue_03", &"hnat_rescue_04"],
}
## She reads the inscription on the sluice, and guesses what it means.
const READS_THE_WORD: Array[StringName] = [&"myroslava_aside_sluice_02", &"myroslava_aside_sluice_03"]
## The only remark that belongs to one of the two choices: the water stands so deep only after it.
const ONLY_AFTER_THE_SILENCE: StringName = &"myroslava_aside_deep_01"
## Ostap says this when the dam has cracked, which no fact tells: before that the water stands at
## the drought while he speaks.
const AFTER_THE_CRACK: Array[StringName] = [&"ostap_now_01", &"ostap_now_02"]
## What Ostap must have said before the dam cracks, each with the words that say it, in this order. She has only
## a short time for the choice then, and nobody else tells her of it.
const TELLS_BEFORE_THE_CHOICE: Array[Array] = [
	["he has shut the water off with the red wheel", &"ostap_water_01", {
		"uk": ["я й перекрив", "червоним"], "en": ["shut", "red wheel"]}],
	["that was a mistake", &"ostap_water_02", {
		"uk": ["колесо заклинило", "Помилився"], "en": ["wheel", "jammed", "wrong"]}],
	["the dam breaks this night", &"ostap_dam_01", {
		"uk": ["Гребля", "Цю ніч не вдержить"], "en": ["dam", "night"]}],
	["the bell wakes the people", &"ostap_dam_02", {
		"uk": ["дзвін", "прокинуться"], "en": ["bell", "wake"]}],
	["the old sluice is the other way, and may not work", &"ostap_dam_03", {
		"uk": ["Або", "старий шлюз", "Чи працює", "не знаю"], "en": ["Or", "old sluice", "work", "might not"]}],
	["she is to look at the dam from the gangway", &"ostap_dam_04", {
		"uk": ["Іди глянь на греблю", "з містка"], "en": ["look at the dam", "gangway"]}],
]
## A talk is short, so that she can listen standing.
const MOST_LINES: int = 6
## In the one about the maps the seventh is a whisper of Yurchyk, by the owner's wish of Dec 27, 2026.
const MOST_LINES_OF: Dictionary[StringName, int] = {&"yurchyk_maps": 7}
## Letters a second, the pauses included, in recordings that are neither cut off nor stretched. A
## few words are said slowly and have the silence at both ends.
const SLOWEST: float = 6.0
const SLOWEST_SHORT: float = 3.0
const SHORT_LETTERS: int = 25
const FASTEST: float = 18.0
## A laugh or a sigh (HEARD in cast.py) takes as long as that many letters.
const ACT_LETTERS: int = 15
## Said by those who sell something, by Sych to whoever passes, and by the guard to a drawn weapon,
## not in a talk.
const OUTSIDE_TALKS: String = "^((yurchyk|sych|resident_2)_sold|(sych|resident_2)_poor|sych_call|guard_weapon)_"
## How each recording was made, the text it says and the checksum of the file.
const BUILT: Dictionary[String, String] = {
	"uk": "res://tools/voices/built.json", ENGLISH: "res://tools/voices/built_en.json"}
## Made with the designed voices, or by a person and noted with tools/make_voices.sh --by-hand.
## Whatever else is there, a computed draft above all, is not final.
const FINAL: Array[String] = ["voice", "by hand"]
## What was heard in each recording when it was made, with tabs between the columns.
const HEARD: Dictionary[String, String] = {
	"uk": "res://tools/voices/recordings_check.tsv", ENGLISH: "res://tools/voices/recordings_check_en.tsv"}
## The part of the letters that must agree. Rare words and names are heard with a letter wrong.
const AGREES: float = 0.9
## These recordings were listened to by nobody but a program, which wrote down a letter or a cry differently. The
## words are the same, and the owner is told of them. In every other recording all letters must agree.
const HEARD_DIFFERENTLY: Dictionary[String, Array] = {
	"uk": [&"guard_wrong_01", &"myroslava_aside_bricked_01", &"myroslava_mark_01", &"myroslava_ostap_04",
			&"myroslava_tunnels_08", &"resident_1_whisper_01", &"resident_1_whisper_03", &"resident_2_poor_01",
			&"resident_2_whisper_01", &"sych_sold_01", &"teofila_food_03", &"yurchyk_drought_01"],
	ENGLISH: [&"hnat_rescue_04", &"myroslava_aside_wayback_01", &"myroslava_story_01", &"ostap_now_02"],
}
## The beginning of the ids of the introduction, and how far the voice may move in it: the range of its
## notes in semitones and half that of its strength in decibels. The lines before had 21 on average.
const INTRODUCTION: String = "myroslava_intro_"
const CALM: float = 17.0
## The descriptions from which the voices were designed, and the request that makes them speak.
const CAST: String = "res://tools/voices/cast.py"
const REQUESTS: String = "res://tools/voices/eleven.py"
## The owner's wish of Dec 26, 2026: everybody speaks Ukrainian, and nobody with an accent.
const NATIVE: Array[String] = [
	"Native Ukrainian speaker", "speaks only Ukrainian", "clear standard Ukrainian pronunciation",
	"no foreign accent", "no English or Russian accent"]
## The end of a talk, where most facts are learned.
const AT_THE_END: StringName = &""
## Who tells what in the story: for each fact the talks in which somebody says it, and with
## which line she knows it. Written by hand from what is said, so that a fact in the wrong talk
## is noticed. It would give the story away or shut the talk that belongs to it.
const TOLD_IN: Dictionary[StringName, Dictionary] = {
	# The guard hears the right colour, asks where she comes from, gives her the mission and lets
	# her pass, or sends her back to the marks.
	&"mark_was_named": {&"guard_right": AT_THE_END},
	&"guard_knows_who_she_is": {&"guard_who": AT_THE_END},
	&"mission_was_given": {&"guard_mission": AT_THE_END},
	&"water_mark_answered": {&"guard_way": &"guard_story_06"},
	&"guard_sent_back": {&"guard_wrong": AT_THE_END, &"guard_wrong_again": AT_THE_END},
	# "Old things talk by themselves", says Teofila. That people say so is known from Ostap too.
	# Each of them once pretends that there is nothing behind the wall.
	&"sych_sells_maps": {&"sych_offer": AT_THE_END},
	&"sych_hides_the_tunnels": {&"sych_tunnels": AT_THE_END},
	&"guard_hides_the_tunnels": {&"guard_tunnels": AT_THE_END},
	&"teofila_hides_the_tunnels": {&"teofila_tunnels": AT_THE_END},
	&"hnat_hides_the_tunnels": {&"hnat_tunnels": AT_THE_END},
	&"yurchyk_hides_the_tunnels": {&"yurchyk_tunnels": AT_THE_END},
	&"bell_rings_by_itself": {&"teofila_bell": AT_THE_END, &"ostap_bell": AT_THE_END},
	# The ledger: six surges this year, and Ostap as the last whom the water has taken. He tells
	# her himself that he stands in it, if she meets him first.
	&"water_is_counted": {&"teofila_ledger": AT_THE_END},
	&"keeper_taken_by_water": {&"teofila_ledger": AT_THE_END, &"ostap_first": AT_THE_END},
	# Four bowls for three people.
	&"someone_eats_behind_the_wall": {&"teofila_food": AT_THE_END},
	&"teofila_shares_the_secret": {&"teofila_secret": AT_THE_END},
	&"hnat_pays_for_the_answer": {&"hnat_offer": AT_THE_END, &"hnat_offer_no_doubt": AT_THE_END},
	&"brickwork_is_fresh": {&"hnat_wall": AT_THE_END, &"yurchyk_wall": AT_THE_END},
	&"hnat_guards_the_wall": {&"hnat_wall": AT_THE_END},
	&"masons_will_close_the_canal": {&"hnat_canal": AT_THE_END},
	&"maps_get_old": {&"yurchyk_maps": AT_THE_END},
	&"yurchyk_told_of_the_passage": {&"yurchyk_wall": AT_THE_END},
	&"yurchyk_wants_higher": {&"yurchyk_top": AT_THE_END},
	# She calls him by his name, or he says it.
	&"ostap_is_known": {&"ostap_guessed": &"myroslava_ostap_01", &"ostap_first": &"ostap_first_02"},
	&"ostap_is_alive": {&"ostap_guessed": AT_THE_END, &"ostap_first": AT_THE_END},
	&"ostap_rings_the_bell": {&"ostap_bell": AT_THE_END},
	# Why he shut the water off, and what came of it.
	&"ostap_made_the_drought": {&"ostap_water": AT_THE_END},
	# Nobody else tells it, and the dam cracks after it.
	&"dam_will_break": {&"ostap_dam": AT_THE_END},
}
## When each rumour is true, and what she has to know before it means something to her or no
## longer gives anything away. Written by hand from what is said.
const TRUE_WHEN: Dictionary[StringName, Array] = {
	# The boat goes only at the working level.
	&"resident_1_boat_01": [&"working"],
	# The brickwork behind the fish cages is seen from the bed of the canal.
	&"resident_1_bricks_01": [&"drought"],
	# The lowest tier is lifted.
	&"resident_1_ladders_01": [&"surge"],
	# The sixth surge of the year, as in the ledger.
	&"resident_1_surges_01": [&"any", &"water_is_counted"],
	# Teofila buys four fish and eats little.
	&"resident_1_fish_01": [&"any", &"someone_eats_behind_the_wall"],
	# Advice that holds always.
	&"resident_2_wet_gun_01": [&"any"],
	&"resident_2_lamp_01": [&"any"],
	&"resident_3_whiskers_01": [&"any"],
	# The boat lies on the bed. That one can walk there he does not say: she has to find it herself.
	&"resident_2_bed_01": [&"drought"],
	# The footbridge is shut.
	&"resident_2_gate_01": [&"surge"],
	# The bricks were carried at night.
	&"resident_2_bricks_01": [&"any", &"brickwork_is_fresh"],
	# The knees foretell a surge, so it is not there yet.
	&"resident_3_knees_01": [&"working"],
	# The water has gone, and the pools are full.
	&"resident_3_pits_01": [&"drought"],
	# "They say it rings by itself": somebody has to have said so.
	&"resident_3_bell_01": [&"any", &"bell_rings_by_itself"],
	# Somebody does not believe that Ostap has drowned.
	&"resident_3_gates_01": [&"any", &"keeper_taken_by_water"],
	# They fall silent before the stranger who has seen the tunnels on the map.
	&"resident_1_tunnels_01": [&"any", &"tunnels_are_on_the_map"],
	&"resident_2_tunnels_01": [&"any", &"tunnels_are_on_the_map"],
	&"resident_3_tunnels_01": [&"any", &"tunnels_are_on_the_map"],
	&"resident_4_tunnels_01": [&"any", &"tunnels_are_on_the_map"],
	# It brings her to the bell, so she hears it from the beginning.
	&"resident_4_bell_01": [&"any"],
	# The wheel hardly turns.
	&"resident_4_wheel_01": [&"drought"],
	# The lamps are bright and then fail.
	&"resident_4_lamps_01": [&"surge"],
	&"resident_4_name_01": [&"any", &"hnat_pays_for_the_answer"],
	&"resident_4_maps_01": [&"any", &"maps_get_old"],
}
## What each choice makes untrue among the rumours that can be heard in a surge.
const UNTRUE_AFTER: Dictionary[StringName, Array] = {
	# There is no lowest tier any more.
	&"resident_1_ladders_01": [&"bell_was_rung"],
	# This was the seventh.
	&"resident_1_surges_01": [&"bell_was_rung", &"gates_were_closed"],
	# Everybody knows for whom Teofila bought the fish, and that Ostap lives.
	&"resident_1_fish_01": [&"bell_was_rung"],
	# After the silence he has.
	&"resident_3_gates_01": [&"bell_was_rung", &"gates_were_closed"],
	# Who rang is known, or the bell is silent for good.
	&"resident_3_bell_01": [&"bell_was_rung", &"gates_were_closed"],
	&"resident_4_bell_01": [&"bell_was_rung", &"gates_were_closed"],
	# There is nothing left to hide.
	&"resident_1_tunnels_01": [&"bell_was_rung", &"gates_were_closed"],
	&"resident_2_tunnels_01": [&"bell_was_rung", &"gates_were_closed"],
	&"resident_3_tunnels_01": [&"bell_was_rung", &"gates_were_closed"],
	&"resident_4_tunnels_01": [&"bell_was_rung", &"gates_were_closed"],
	# Hnat has nothing to give any more, or needs no name.
	&"resident_4_name_01": [&"bell_was_rung", &"gates_were_closed"],
}
## The folders whose scripts play no lines in the game.
const NOT_THE_GAME: Array[String] = ["addons", "tests", "tools", "teaser", "build"]
## Kept free of the borders between the two rows of a subtitle.
const LONGEST_TEXT: int = 90
## An English recording may be longer than the Ukrainian one by this part of it, or by this many seconds if the line
## is short. The scenes were cut to the Ukrainian ones and tried with others that were longer by as much, see
## test_speech_in_english.gd.
const LONGER: float = 0.4
const LONGER_SHORT_S: float = 1.0
const STRESS: String = "\u0301"


func after_each() -> void:
	_speak("uk")
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	QuestState.start_level(Transform3D.IDENTITY)


## One set of facts with everything that decides about a talk or a line.
func _allows(water: StringName, requires: Array[StringName], unless: Array[StringName],
		now: StringName, facts: Array[StringName]) -> bool:
	return (water == Lines.ANY or water == now) \
			and requires.all(func(fact: StringName) -> bool: return fact in facts) \
			and not unless.any(func(fact: StringName) -> bool: return fact in facts)


## The talks that a character may begin now: the first allowed, and those it takes turns with.
func _next(who: StringName, now: StringName, facts: Array[StringName]) -> Array[Talks.Talk]:
	var found: Array[Talks.Talk] = []
	for talk: Talks.Talk in Talks.get_all():
		if talk.who != who or talk.only_after \
				or not _allows(talk.water, talk.requires, talk.unless, now, facts):
			continue
		if found.is_empty() or (talk.takes_turns and _are_alike(talk, found[0])):
			found.append(talk)
		if not found[0].takes_turns:
			break
	return found


func _are_alike(one: Talks.Talk, other: Talks.Talk) -> bool:
	return one.water == other.water and one.requires == other.requires \
			and one.unless == other.unless


func _ids(talks: Array[Talks.Talk]) -> Array:
	return talks.map(func(talk: Talks.Talk) -> StringName: return talk.id)


## The first stage in which a talk can be held.
func _stage_of_talk(talk: Talks.Talk) -> int:
	var stage: int = maxi(MET_IN[talk.who], WATER_FROM[talk.water])
	for fact: StringName in talk.requires:
		stage = maxi(stage, _stage_of_fact(fact))
	return stage


## The first stage in which she can know something: that of the first talk in which she hears it.
func _stage_of_fact(fact: StringName) -> int:
	if fact in QuestState.CHOICE_FACTS.values():
		return LAST_STAGE
	if fact in SEEN:
		return 2
	var stage: int = LAST_STAGE + 1
	for id: StringName in TOLD_IN.get(fact, {}):
		stage = mini(stage, _stage_of_talk(Talks.find(id)))
	return stage


func _entries(file: String) -> Array:
	return JSON.parse_string(FileAccess.get_file_as_string(file))


func _speak(language: String) -> void:
	Settings.language = language
	Settings.apply()


## The text that is given to the voice. English marks a stress only where it could be read in two ways.
func _spoken(entry: Dictionary, language: String) -> String:
	return entry.get("spoken_" + language, entry[TEXT_IN[language]])


## Empty as long as nothing is recorded in a language.
func _built(language: String) -> Dictionary:
	assert_file_exists(BUILT[language])
	if not FileAccess.file_exists(BUILT[language]):
		return {}
	return JSON.parse_string(FileAccess.get_file_as_string(BUILT[language]))


## What was heard in the recordings, by the id: the fields of the row by the names of their columns.
func _heard(language: String) -> Dictionary[String, Dictionary]:
	assert_file_exists(HEARD[language])
	var rows: PackedStringArray = FileAccess.get_file_as_string(HEARD[language]).strip_edges().split("\n")
	var columns: PackedStringArray = rows[0].split("\t")
	var heard: Dictionary[String, Dictionary] = {}
	for row: String in rows.slice(1):
		var fields: PackedStringArray = row.split("\t")
		var found: Dictionary = {}
		for index: int in columns.size():
			found[columns[index]] = fields[index]
		heard[found["id"]] = found
	return heard


## Why a line has no final recording of its present text, or an empty text.
func _why_not_final(entry: Dictionary, built: Dictionary, language: String = "uk") -> String:
	var path: String = "res://" + (entry[AUDIO_IN[language]] as String)
	if not FileAccess.file_exists(path):
		return "the recording is missing"
	if not built.has(entry["id"]):
		return "nobody has noted how the file was made"
	var known: Dictionary = built[entry["id"]]
	if known["file"] != FileAccess.get_sha256(path).left(20):
		return "this is not the file that was recorded"
	if known["made_by"] not in FINAL:
		return "the recording is only a draft"
	if known["text"] != _spoken(entry, language):
		return "the text has changed since the recording"
	return ""


## Whether a line says these words in English, as words of their own. The words are a pattern.
func _says(id: StringName, words: String) -> bool:
	return RegEx.create_from_string("(?i)\\b(%s)\\b" % words).search(Lines.find(id).texts[ENGLISH]) != null


func _of_kind(kind: String) -> Array[StringName]:
	var found: Array[StringName] = []
	for entry: Dictionary in _entries(Lines.FILE):
		if entry["kind"] == kind:
			found.append(StringName(entry["id"] as String))
	return found


## The text of every script of the game, without the tests and the tools, by its path.
func _scripts(folder: String = "res://") -> Dictionary[String, String]:
	var found: Dictionary[String, String] = {}
	for file: String in DirAccess.get_files_at(folder):
		if file.ends_with(".gd"):
			found[folder.path_join(file)] = FileAccess.get_file_as_string(folder.path_join(file))
	for inner: String in DirAccess.get_directories_at(folder):
		if not inner.begins_with(".") and not (folder == "res://" and inner in NOT_THE_GAME):
			found.merge(_scripts(folder.path_join(inner)))
	return found


## The text of a table of cast.py.
func _table(name: String) -> String:
	return FileAccess.get_file_as_string(CAST).get_slice("\n%s = {\n" % name, 1).get_slice("\n}", 0)


## For each line the words before which the voice changes, each with how it goes on. Those of the English lines stand
## in files of their own.
func _turns(language: String = "uk") -> Dictionary[StringName, Array]:
	var table: String = _table("TURNS")
	if language == ENGLISH:
		table = ""
		for file: String in DirAccess.get_files_at(CAST.get_base_dir()):
			if file.begins_with("turns_en") and file.ends_with(".py"):
				var python: String = FileAccess.get_file_as_string(CAST.get_base_dir().path_join(file))
				table += python.get_slice("\nTURNS = {\n", 1).get_slice("\n}", 0) + "\n"
	var found: Dictionary[StringName, Array] = {}
	for entry: RegExMatch in RegEx.create_from_string("(?s)\"([a-z0-9_]+)\": \\((.*?\\),?\\s*)\\),(?=\n|$)").search_all(table):
		var turns: Array = []
		for turn: RegExMatch in RegEx.create_from_string("\\(\"([^\"]+)\", \"([^\"]+)\"\\)").search_all(entry.get_string(2)):
			turns.append([turn.get_string(1), turn.get_string(2)])
		found[StringName(entry.get_string(1))] = turns
	return found


## For each line how many times somebody laughs, sighs or coughs in it.
func _acts(language: String = "uk") -> Dictionary[StringName, int]:
	var python: String = FileAccess.get_file_as_string(CAST)
	var sounds: Array = RegEx.create_from_string("\"([a-z]+)\"").search_all(
			python.get_slice("\nHEARD = (", 1).get_slice(")", 0)).map(
			func(found: RegExMatch) -> String: return found.get_string(1))
	var is_heard: Callable = func(how: String) -> bool:
		return sounds.any(func(word: String) -> bool: return how.contains(word))
	var count: Dictionary[StringName, int] = {}
	for entry: RegExMatch in RegEx.create_from_string("\"([a-z0-9_]+)\": \"([^\"]+)\"").search_all(_table("DIRECTIONS")):
		if is_heard.call(entry.get_string(2)):
			count[StringName(entry.get_string(1))] = 1
	var turns: Dictionary[StringName, Array] = _turns(language)
	for id: StringName in turns:
		for turn: Array in turns[id]:
			if is_heard.call(turn[1]):
				count[id] = count.get(id, 0) + 1
	return count


## What stands between double quotes in the lines of a Python file that are not comments, as one text.
func _quoted(python: String) -> String:
	var text: String = ""
	for row: String in python.split("\n"):
		if not row.strip_edges().begins_with("#"):
			for found: RegExMatch in RegEx.create_from_string("\"([^\"]*)\"").search_all(row):
				text += found.get_string(1)
	return text


func test_every_line_has_all_fields() -> void:
	var ids: Array[String] = []
	for entry: Dictionary in _entries(Lines.FILE):
		var id: String = entry["id"]
		var more: int = SOMETIMES.filter(func(field: String) -> bool: return entry.has(field)).size()
		assert_eq(entry.keys().size(), FIELDS.size() + more, "%s: number of fields" % id)
		assert_true(entry.has_all(FIELDS), "%s: all fields" % id)
		# A talk has its conditions in talks.json, and an event happens once.
		assert_true(entry["kind"] == "rumour" or not entry.has("unless"), "%s: only a rumour asks for it" % id)
		assert_false(id in ids, "%s is there twice" % id)
		ids.append(id)
		assert_true(StringName(entry["speaker"] as String) in Lines.NAMES, "%s: speaker" % id)
		assert_true(id.begins_with(entry["speaker"] as String), "%s: the id names the speaker" % id)
		assert_true(entry["kind"] in KINDS, "%s: kind" % id)
		assert_between(entry["stage"] as float, 1.0, 5.0, "%s: stage" % id)
		assert_true(entry["water"] == "any" or StringName(entry["water"] as String) in WATERS,
				"%s: water" % id)
		for language: String in LANGUAGES:
			assert_eq(entry[AUDIO_IN[language]], "%s/%s.ogg" % [FOLDER_OF[language], id], "%s: audio" % id)
	assert_gt(ids.size(), 100, "the file was read")
	assert_eq(LANGUAGES, Settings.LANGUAGES, "a new language needs these checks too")


func test_a_subtitle_is_short_and_the_voice_says_the_same(language: String = use_parameters(LANGUAGES)) -> void:
	for entry: Dictionary in _entries(Lines.FILE):
		var text: String = entry[TEXT_IN[language]]
		assert_between(text.length(), 1, LONGEST_TEXT, "%s: length" % entry["id"])
		for sign: String in [STRESS, "*", "'", "\"", "...", "  "]:
			assert_false(text.contains(sign), "%s: no \"%s\" on the screen" % [entry["id"], sign])
		assert_eq(_spoken(entry, language).replace(STRESS, "").replace("*", ""), text, "%s: spoken text" % entry["id"])


## Whoever has chosen English cannot read a Cyrillic letter, and many of them look like Latin ones. The other way
## round the voice would say a Latin letter in another way.
func test_the_letters_are_those_of_the_language() -> void:
	var cyrillic: RegEx = RegEx.create_from_string("[\\x{0400}-\\x{04FF}]")
	var latin: RegEx = RegEx.create_from_string("[A-Za-z]")
	assert_not_null(cyrillic.search("Мlyny"), "it finds one among others")
	for entry: Dictionary in _entries(Lines.FILE):
		assert_null(cyrillic.search(entry["text_en"] as String), "%s: %s" % [entry["id"], entry["text_en"]])
		assert_null(cyrillic.search(_spoken(entry, ENGLISH)), "%s: as it is spoken" % entry["id"])
		assert_null(latin.search(entry["text_uk"] as String), "%s: %s" % [entry["id"], entry["text_uk"]])
	for talk: Talks.Talk in Talks.get_all():
		for answer: Talks.Answer in talk.answers:
			assert_ne(answer.texts[ENGLISH], "", "%s: an answer in English" % talk.id)
			assert_null(cyrillic.search(answer.texts[ENGLISH]), "%s: %s" % [talk.id, answer.texts[ENGLISH]])


func test_every_line_has_a_recording(language: String = use_parameters(LANGUAGES)) -> void:
	for entry: Dictionary in _entries(Lines.FILE):
		var path: String = "res://" + (entry[AUDIO_IN[language]] as String)
		assert_true(ResourceLoader.exists(path), "%s can be loaded" % path)
		if not FileAccess.file_exists(path):
			continue
		var head: PackedByteArray = FileAccess.get_file_as_bytes(path).slice(0, 64)
		assert_eq(head.slice(0, 4).get_string_from_ascii(), "OggS", "%s is OGG" % path)
		# The first packet of Vorbis: its name at 29, then the version, channels and the rate.
		assert_eq(head.slice(29, 35).get_string_from_ascii(), "vorbis", "%s is Vorbis" % path)
		assert_eq(head[39], 1, "%s is mono" % path)
		assert_eq(head.decode_u32(40), 48000, "%s has 48 kHz" % path)


func test_no_recording_is_cut_off_or_stretched(language: String = use_parameters(LANGUAGES)) -> void:
	_speak(language)
	var acts: Dictionary[StringName, int] = _acts(language)
	var recorded: int = 0
	for id: StringName in Lines.get_ids():
		var line: Lines.Line = Lines.find(id)
		if not ResourceLoader.exists(line.audio):
			continue
		recorded += 1
		var length_s: float = (load(line.audio) as AudioStream).get_length()
		var letters: int = line.text.length() + ACT_LETTERS * acts.get(id, 0)
		assert_between(letters / length_s, SLOWEST if letters > SHORT_LETTERS else SLOWEST_SHORT, FASTEST,
				"%s: %d letters in %.2f s" % [id, letters, length_s])
	assert_eq(recorded, Lines.get_ids().size(), "every line was measured")


## The introduction, the endings, the way to the bell and to the sluice and what Hnat says at the door were cut to
## the Ukrainian recordings.
func test_no_english_recording_takes_much_longer_than_the_ukrainian_one() -> void:
	var recorded: int = 0
	for id: StringName in Lines.get_ids():
		var audios: Dictionary[String, String] = Lines.find(id).audios
		if not ResourceLoader.exists(audios[ENGLISH]):
			continue
		recorded += 1
		var usual_s: float = (load(audios["uk"]) as AudioStream).get_length()
		var length_s: float = (load(audios[ENGLISH]) as AudioStream).get_length()
		assert_lte(length_s, usual_s + maxf(usual_s * LONGER, LONGER_SHORT_S), "%s: %.2f s, in Ukrainian %.2f s" % [id, length_s, usual_s])
	assert_eq(recorded, Lines.get_ids().size(), "every line was measured")


## Criteria 5.2 and 6.5. What a recording says is compared with its subtitle when it is made
## (tools/voices/recordings_check.tsv); here it must be that recording and still that text.
func test_every_line_has_its_final_recording(language: String = use_parameters(LANGUAGES)) -> void:
	var built: Dictionary = _built(language)
	var lines: int = 0
	for entry: Dictionary in _entries(Lines.FILE):
		lines += 1
		assert_ne((entry[TEXT_IN[language]] as String).strip_edges(), "", "%s: subtitle" % entry["id"])
		assert_eq(_why_not_final(entry, built, language), "", "%s: tools/make_voices.sh records it" % entry["id"])
	assert_gt(lines, 100, "the file was read")


## Whether the words are really the same is for a listener to say (criterion 5.3).
func test_every_recording_was_heard_and_says_its_line(language: String = use_parameters(LANGUAGES)) -> void:
	var heard: Dictionary[String, Dictionary] = _heard(language)
	var built: Dictionary = _built(language)
	for entry: Dictionary in _entries(Lines.FILE):
		var id: String = entry["id"]
		if built.has(id) and built[id]["made_by"] != "voice":
			continue
		assert_true(heard.has(id), "%s was heard" % id)
		if heard.has(id):
			assert_eq(heard[id]["text"], entry[TEXT_IN[language]], "%s: heard with this text" % id)
			assert_eq(heard[id]["file"], built[id]["file"], "%s: this file was heard" % id)
			var agrees: float = (heard[id]["agreement"] as String).to_float()
			assert_gte(agrees, AGREES, "%s: heard as \"%s\"" % [id, heard[id]["transcript"]])
			assert_eq(agrees < 1.0, StringName(id) in HEARD_DIFFERENTLY[language],
					"%s: heard as \"%s\"" % [id, heard[id]["transcript"]])


## The owner's wish of Dec 27, 2026: in the introduction she thinks aloud, sad and quiet. One mood from
## the first line to the last, no laugh, no sigh, and a voice that moves little.
func test_the_introduction_is_said_calmly(language: String = use_parameters(LANGUAGES)) -> void:
	var heard: Dictionary[String, Dictionary] = _heard(language)
	var built: Dictionary = _built(language)
	var turns: Dictionary[StringName, Array] = _turns(language)
	var acts: Dictionary[StringName, int] = _acts(language)
	var count: int = 0
	for id: String in heard:
		if not id.begins_with(INTRODUCTION):
			continue
		count += 1
		assert_false(turns.has(StringName(id)) or acts.has(StringName(id)), "%s: one calm direction" % id)
		if built[id]["made_by"] != "voice":
			continue
		assert_lt((heard[id]["liveliness"] as String).to_float(), CALM, "%s: the voice moves" % id)
		assert_null(RegEx.create_from_string("[(\\[]").search(heard[id]["transcript"] as String), "%s: only words are heard" % id)
	assert_eq(count, 11)


func test_a_recording_that_is_not_final_is_found() -> void:
	var built: Dictionary = _built("uk")
	var entry: Dictionary = _entries(Lines.FILE)[0]
	var id: String = entry["id"]
	var changed: Dictionary = entry.duplicate()
	changed["spoken_uk"] = (entry["spoken_uk"] as String) + " Так."
	assert_eq(_why_not_final(changed, built), "the text has changed since the recording")
	var draft: Dictionary = built.duplicate(true)
	draft[id]["made_by"] = "draft"
	assert_eq(_why_not_final(entry, draft), "the recording is only a draft")
	var missing: Dictionary = entry.duplicate()
	missing["audio"] = "audio/voice/nobody_has_recorded_this.ogg"
	assert_eq(_why_not_final(missing, built), "the recording is missing")
	var unknown: Dictionary = built.duplicate(true)
	unknown.erase(id)
	assert_eq(_why_not_final(entry, unknown), "nobody has noted how the file was made")
	var other: Dictionary = entry.duplicate()
	other["audio"] = _entries(Lines.FILE)[1]["audio"]
	assert_eq(_why_not_final(other, built), "this is not the file that was recorded")


## The same of the English ones, with the Ukrainian file in the place of one, so that it does not wait for them.
func test_an_english_recording_that_is_not_final_is_found() -> void:
	var entry: Dictionary = _entries(Lines.FILE)[0].duplicate()
	var id: String = entry["id"]
	entry["audio_en"] = entry["audio"]
	entry["text_en"] = "The footbridge is under water."
	var known: Dictionary = _built("uk")[id]
	known["text"] = entry["text_en"]
	var built: Dictionary = {id: known}
	assert_eq(_why_not_final(entry, built, ENGLISH), "", "it says the subtitle")
	entry["spoken_en"] = "The *footbridge is under water."
	assert_eq(_why_not_final(entry, built, ENGLISH), "the text has changed since the recording", "a stress counts")
	known["text"] = entry["spoken_en"]
	assert_eq(_why_not_final(entry, built, ENGLISH), "")
	entry["audio_en"] = "audio/voice/en/nobody_has_recorded_this.ogg"
	assert_eq(_why_not_final(entry, built, ENGLISH), "the recording is missing")


## Whether a voice really has no accent is for a listener to say (criterion 5.3).
func test_every_voice_is_designed_as_a_native_speaker_without_an_accent() -> void:
	var cast: String = FileAccess.get_file_as_string(CAST)
	var native: String = _quoted(cast.get_slice("\n_NATIVE = (", 1).get_slice("\n)", 0))
	for words: String in NATIVE:
		assert_string_contains(native, words)
	var speakers: Dictionary[String, bool] = {}
	for entry: Dictionary in _entries(Lines.FILE):
		speakers[entry["speaker"]] = true
	assert_eq(speakers.size(), 11)
	var voices: String = cast.get_slice("\nVOICES = {", 1).get_slice("\n}", 0)
	assert_eq(voices.count(": Voice("), speakers.size(), "a voice for every speaker")
	for speaker: String in speakers:
		var begins: RegEx = RegEx.create_from_string(
				"\"%s\": Voice\\(\\s*(\"[^\"]*\", ){3}[0-9., ]+\\s*f\"\\{_NATIVE\\} " % speaker)
		assert_not_null(begins.search(voices), "%s: the description begins with that sentence" % speaker)
	# Nor does anything else in that file speak of an accent or of another language. What gives the English lines their
	# accent stands in english.py.
	var rest: String = _quoted(cast.get_slice("\n_NATIVE = (", 1)).replace(native, "").to_lower()
	assert_gt(rest.length(), 1000, "the descriptions and the directions were read")
	for word: String in ["accent", "dialect", "foreign", "russian", "english", "polish"]:
		assert_false(rest.contains(word), "\"%s\" stands only in that sentence" % word)


func test_the_request_for_speech_names_the_language_of_the_line() -> void:
	var speak: String = FileAccess.get_file_as_string(REQUESTS).get_slice("\ndef speak(", 1).get_slice("\ndef ", 0)
	var parameters: Array = Array(speak.get_slice("):", 0).split(",")).map(
			func(parameter: String) -> String: return parameter.get_slice("=", 0).strip_edges())
	var named: RegExMatch = RegEx.create_from_string("\"language_code\": ([a-z_]+)[,}\n]").search(speak)
	assert_not_null(named, "it takes the language from whoever calls it")
	if named != null:
		assert_has(parameters, named.get_string(1), "and does not set it by itself")
	assert_eq(speak.count("language_code"), 1, "and no other language")


func test_no_recording_is_without_a_line(language: String = use_parameters(LANGUAGES)) -> void:
	var folder: String = "res://" + FOLDER_OF[language]
	assert_true(DirAccess.dir_exists_absolute(folder), folder)
	if not DirAccess.dir_exists_absolute(folder):
		return
	for file: String in DirAccess.get_files_at(folder):
		if file.ends_with(".ogg"):
			assert_not_null(Lines.find(StringName(file.get_basename())), "%s has a line" % file)


func test_every_line_is_used_exactly_once_as_a_kind() -> void:
	var in_talks: Dictionary[StringName, bool] = {}
	for talk: Talks.Talk in Talks.get_all():
		for id: StringName in talk.lines:
			in_talks[id] = true
		for answer: Talks.Answer in talk.answers:
			in_talks[answer.line] = true
	var outside: RegEx = RegEx.create_from_string(OUTSIDE_TALKS)
	var whispers: Array[StringName] = _of_kind("whisper")
	var asides: Array[StringName] = _of_kind("aside")
	for id: StringName in Lines.get_ids():
		var places: int = int(id in in_talks) + int(Lines.find(id).is_rumour) \
				+ int(outside.search(id) != null) + int(id in EVENTS) \
				+ int(id in whispers) + int(id in asides)
		assert_eq(places, 1, "%s belongs to talks, rumours, whispers, events, asides or none of them" % id)
		assert_eq(id in asides, String(id).begins_with("myroslava_aside_"), "%s: what she says to herself" % id)
	assert_gt(asides.size(), 0)
	var moment: RegEx = RegEx.create_from_string(ASIDES)
	for id: StringName in asides:
		assert_not_null(moment.search(id), "%s names its moment" % id)
		assert_eq(Lines.find(id).requires, ([SILENCE] if id == ONLY_AFTER_THE_SILENCE else []) as Array[StringName],
				"%s: the moment decides" % id)


## The owner's wish of Dec 27, 2026: Yurchyk's maps cost nothing, and only Sych speaks of a price.
func test_nobody_asks_matches_for_the_maps_of_yurchyk() -> void:
	for id: StringName in Lines.get_ids():
		if Lines.find(id).speaker == &"yurchyk":
			for word: String in ["сірник", "дешев", "купи", "борг", "плат"]:
				assert_false(Lines.find(id).text.to_lower().contains(word), "%s: %s" % [id, Lines.find(id).text])
			for word: String in ["match(es)?", "cheap(er)?", "buy", "bought", "owe", "debt", "pay", "price", "cost"]:
				assert_false(_says(id, word), "%s: %s" % [id, Lines.find(id).texts[ENGLISH]])
	assert_string_contains(Lines.find(&"sych_offer_01").text, "В Юрчика задурно, а в Сича три сірники")
	assert_true(_says(&"sych_offer_01", "three matches"), Lines.find(&"sych_offer_01").texts[ENGLISH])
	assert_eq((load("res://data/balance.tres") as Balance).map_price_matches, 3, "as he says")


func test_every_event_of_the_story_has_its_line() -> void:
	var kinds: Dictionary[StringName, String] = {}
	var only_after: Dictionary[StringName, RegEx] = {
		QuestState.TRUTH: RegEx.create_from_string(AFTER_THE_BELL),
		QuestState.SILENCE: RegEx.create_from_string(AFTER_THE_SILENCE),
	}
	for entry: Dictionary in _entries(Lines.FILE):
		kinds[StringName(entry["id"] as String)] = entry["kind"]
	for id: StringName in EVENTS:
		var line: Lines.Line = Lines.find(id)
		assert_not_null(line, "%s is there" % id)
		if line == null:
			continue
		assert_eq(kinds[id], "event", "%s: kind" % id)
		assert_eq(line.stage, EVENTS[id], "%s: stage" % id)
		assert_eq(line.water, Lines.ANY, "%s: the water moves while it is said" % id)
		var choices: Array = line.requires.filter(
				func(fact: StringName) -> bool: return fact in QuestState.CHOICE_FACTS.values())
		var wanted: Array = []
		for choice: StringName in QuestState.CHOICE_FACTS:
			if String(id).contains("_%s_" % choice) or only_after[choice].search(id) != null:
				wanted.append(QuestState.CHOICE_FACTS[choice])
		assert_eq(choices, wanted, "%s: after which choice" % id)
	for id: StringName in kinds:
		assert_true(kinds[id] != "event" or id in EVENTS, "%s: which event is it?" % id)


## A line that no script names is never heard, and a name without a line is silence in the game.
func test_the_code_plays_each_event_and_names_no_line_that_is_not_there() -> void:
	var scripts: Dictionary[String, String] = _scripts()
	assert_gt(scripts.size(), 50, "the scripts were read")
	var named: Dictionary[StringName, bool] = {}
	var a_line: RegEx = RegEx.create_from_string("\"((%s)_[a-z0-9_]*_[0-9]{2})\"" % "|".join(Lines.NAMES.keys()))
	for path: String in scripts:
		for found: RegExMatch in a_line.search_all(scripts[path]):
			var id: StringName = found.get_string(1)
			named[id] = true
			assert_true(id in Lines.get_ids(), "%s names %s" % [path, id])
	for id: StringName in EVENTS:
		assert_true(id in named, "%s is played by nobody" % id)


func test_a_talk_holds_only_lines_that_fit_it() -> void:
	for talk: Talks.Talk in Talks.get_all():
		assert_true(talk.who in CHARACTERS, "%s: with whom" % talk.id)
		assert_between(talk.lines.size(), 1, MOST_LINES_OF.get(talk.id, MOST_LINES) as int, "%s: number of lines" % talk.id)
		for id: StringName in talk.lines:
			var line: Lines.Line = Lines.find(id)
			assert_not_null(line, "%s: %s" % [talk.id, id])
			if line == null:
				continue
			assert_true(line.speaker in [talk.who, &"myroslava"], "%s: speaker of %s" % [talk.id, id])
			assert_true(line.water in [Lines.ANY, talk.water], "%s: water of %s" % [talk.id, id])
			for fact: StringName in line.requires:
				assert_true(fact in talk.requires, "%s: %s requires more" % [talk.id, id])


func test_a_fact_comes_with_a_line_of_its_talk() -> void:
	var found: int = 0
	for talk: Talks.Talk in Talks.get_all():
		for id: StringName in talk.teaches_with:
			found += 1
			assert_true(id in talk.lines, "%s teaches with %s, which it does not hold" % [talk.id, id])
			assert_false(talk.teaches_with[id].is_empty(), "%s: a fact with %s" % [talk.id, id])
			for fact: StringName in talk.teaches_with[id]:
				assert_false(fact in talk.teaches, "%s teaches %s twice" % [talk.id, fact])
				assert_true(fact in talk.get_facts(), "%s: %s is among all its facts" % [talk.id, fact])
	assert_gt(found, 0, "the field was read")


func test_each_fact_is_learned_where_it_is_told() -> void:
	var taught: Dictionary[StringName, Dictionary] = {}
	for talk: Talks.Talk in Talks.get_all():
		for fact: StringName in talk.teaches:
			taught.get_or_add(fact, {})[talk.id] = AT_THE_END
		for line: StringName in talk.teaches_with:
			for fact: StringName in talk.teaches_with[line]:
				taught.get_or_add(fact, {})[talk.id] = line
	for fact: StringName in taught:
		assert_true(TOLD_IN.has(fact), "%s is new: who tells it?" % fact)
	for fact: StringName in TOLD_IN:
		assert_eq(taught.get(fact, {}), TOLD_IN[fact], "%s: the talks, and the line" % fact)


## What decides is the water and what she knows. The stage beside them is a note, and must not say
## something else.
func test_the_stage_of_a_line_agrees_with_its_water_and_its_facts() -> void:
	var asides: Array[StringName] = _of_kind("aside")
	var stages: Dictionary[StringName, int] = {}
	for talk: Talks.Talk in Talks.get_all():
		var ids: Array[StringName] = talk.lines.duplicate()
		for answer: Talks.Answer in talk.answers:
			ids.append(answer.line)
		for id: StringName in ids:
			stages[id] = mini(stages.get(id, LAST_STAGE), _stage_of_talk(talk))
	for id: StringName in Lines.get_ids():
		var line: Lines.Line = Lines.find(id)
		var earliest: int = WATER_FROM[line.water]
		for fact: StringName in line.requires:
			earliest = maxi(earliest, _stage_of_fact(fact))
		assert_gte(line.stage, earliest, "%s: not before its water and its facts" % id)
		if id in AFTER_THE_CRACK:
			assert_eq(line.stage, LAST_STAGE, "%s: after the crack" % id)
		elif not id in EVENTS and not id in asides:
			assert_eq(line.stage, stages.get(id, maxi(earliest, MET_IN.get(line.speaker, 1) as int)) as int,
					"%s: the first stage in which it can be heard" % id)


## A condition that nothing fulfils would hide a line for good.
func test_every_fact_that_is_asked_for_can_be_learned() -> void:
	var learned: Array[StringName] = SEEN.duplicate()
	learned.append_array(QuestState.CHOICE_FACTS.values())
	for talk: Talks.Talk in Talks.get_all():
		learned.append_array(talk.get_facts())
	for talk: Talks.Talk in Talks.get_all():
		for fact: StringName in talk.requires + talk.unless:
			assert_true(fact in learned, "%s asks for %s" % [talk.id, fact])
	for id: StringName in Lines.get_ids():
		for fact: StringName in Lines.find(id).requires + Lines.find(id).unless:
			assert_true(fact in learned, "%s asks for %s" % [id, fact])


## The next talk goes on by itself. If she has broken it off, she can begin it herself.
func test_a_talk_leads_to_another_of_the_same_character() -> void:
	var found: int = 0
	for talk: Talks.Talk in Talks.get_all():
		if talk.leads_to == &"":
			continue
		found += 1
		var next: Talks.Talk = Talks.find(talk.leads_to)
		assert_not_null(next, "%s: %s" % [talk.id, talk.leads_to])
		if next == null:
			continue
		assert_ne(next.id, talk.id)
		assert_eq(next.who, talk.who, "%s: with the same character" % talk.id)
		assert_true(talk.answers.is_empty(), "%s: an answer would lead somewhere else" % talk.id)
		assert_true(next.water in [Lines.ANY, talk.water], "%s: %s fits its water" % [talk.id, next.id])
		assert_false(next.only_after, "%s can be begun again" % next.id)
		for fact: StringName in talk.get_facts():
			assert_false(fact in next.unless, "%s: %s would forbid %s" % [talk.id, fact, next.id])
	assert_gt(found, 0, "the field was read")


func test_an_answer_leads_to_a_talk() -> void:
	for talk: Talks.Talk in Talks.get_all():
		assert_true(talk.answers.size() in [0, 2, 3], "%s: number of answers" % talk.id)
		for answer: Talks.Answer in talk.answers:
			assert_eq(Lines.find(answer.line).speaker, &"myroslava", "%s: who answers" % talk.id)
			var after: Talks.Talk = Talks.find(answer.then)
			assert_not_null(after, "%s: %s" % [talk.id, answer.then])
			assert_true(after != null and after.only_after and after.who == talk.who,
					"%s: %s comes only after an answer" % [talk.id, answer.then])


func test_everybody_always_has_something_to_say() -> void:
	for who: StringName in CHARACTERS:
		var asked: Array[StringName] = []
		for talk: Talks.Talk in Talks.get_all():
			if talk.who == who and not talk.only_after:
				for fact: StringName in talk.requires + talk.unless:
					if not fact in asked:
						asked.append(fact)
		assert_lt(asked.size(), 13, "%s: few enough facts to try all sets" % who)
		var silent: Array[String] = []
		for bits: int in 1 << asked.size():
			var facts: Array[StringName] = []
			for index: int in asked.size():
				if bits & (1 << index):
					facts.append(asked[index])
			for water: StringName in WATERS:
				if _next(who, water, facts).is_empty():
					silent.append("%s %s" % [water, facts])
		assert_eq(silent, [] as Array[String], "%s has nothing to say" % who)


## She can turn the gates before she speaks to him, and he must not say something else then: the
## story goes on only when he has told everything.
func test_ostap_tells_all_whatever_the_water_does() -> void:
	for first: StringName in [&"ostap_first", &"ostap_guessed"] as Array[StringName]:
		for water: StringName in WATERS:
			var facts: Array[StringName] = Talks.find(first).requires.duplicate()
			for id: StringName in [first, &"ostap_bell", &"ostap_water", &"ostap_dam"] as Array[StringName]:
				assert_eq(_ids(_next(&"ostap", water, facts)), [id], "%s, knowing %s" % [water, facts])
				facts.append_array(Talks.find(id).get_facts())
			assert_true(&"dam_will_break" in facts)
			assert_eq(Talks.find(&"ostap_bell").leads_to, &"ostap_water", "without E")
			assert_eq(Talks.find(&"ostap_water").leads_to, &"ostap_dam", "without E")
			if water == &"surge":
				assert_eq(_ids(_next(&"ostap", water, facts)), [&"ostap_now_1", &"ostap_now_2"], "then he hurries her")


## Since Dec 28, 2026 he says it in few words. What she needs in order to go on is still all there, and the last
## thing that he says sends her to where the dam cracks.
func test_ostap_says_in_few_words_all_that_she_needs_for_the_choice(language: String = use_parameters(LANGUAGES)) -> void:
	_speak(language)
	var said: Array[StringName] = []
	for id: StringName in [&"ostap_bell", &"ostap_water", &"ostap_dam"] as Array[StringName]:
		said.append_array(Talks.find(id).lines)
	var at: int = -1
	for what: Array in TELLS_BEFORE_THE_CHOICE:
		var id: StringName = what[1]
		assert_gte(said.find(id), maxi(at, 0), "%s: %s comes after the one before" % [what[0], id])
		at = said.find(id)
		for words: String in what[2][language]:
			assert_string_contains(Lines.find(id).text, words)
	assert_eq(at, said.size() - 1, "and nothing after it")
	assert_eq(Talks.find(&"ostap_dam").leads_to, &"", "he lets her go")


## The owner's wishes of Dec 27 and 28, 2026: nobody waits in the hall to tell her how it has ended, neither after
## the silence nor after the bell. Hnat alone says it, and then the game ends.
func test_no_talk_belongs_to_a_choice() -> void:
	for choice: StringName in HNAT_TELLS:
		for talk: Talks.Talk in Talks.get_all():
			assert_does_not_have(talk.requires, choice, "%s" % talk.id)
			for id: StringName in talk.lines:
				assert_does_not_have(Lines.find(id).requires, choice, "%s: %s" % [talk.id, id])
		var said: Array = Array(Lines.get_ids()).filter(func(id: StringName) -> bool:
				return choice in Lines.find(id).requires and Lines.find(id).speaker == &"hnat")
		assert_eq(said, HNAT_TELLS[choice], "after %s" % choice)


## In the game itself, while the water still rises.
func test_the_choice_changes_at_once_which_rumours_are_true() -> void:
	for choice: StringName in QuestState.CHOICE_FACTS:
		QuestState.start_level(Transform3D.IDENTITY)
		WaterSystem.set_state_immediately(WaterSystem.State.DROUGHT)
		for fact: StringName in TOLD_IN:
			if _stage_of_fact(fact) < LAST_STAGE:
				QuestState.learn(fact)
		QuestState.begin_stage(LAST_STAGE)
		WaterSystem.request_state(WaterSystem.State.SURGE)
		assert_eq(_ids(Talks.allowed_with(&"ostap").slice(0, 2)), [&"ostap_now_1", &"ostap_now_2"], "before %s" % choice)
		assert_true(QuestState.choose(choice))
		assert_true(WaterSystem.is_moving())
		var fact: StringName = QuestState.CHOICE_FACTS[choice]
		for id: StringName in TRUE_WHEN:
			var is_true: bool = TRUE_WHEN[id][0] in [&"any", &"surge"] and not fact in UNTRUE_AFTER.get(id, []) \
					and TRUE_WHEN[id].slice(1).all(QuestState.knows)
			assert_eq(Lines.is_allowed(Lines.find(id)), is_true, "%s after %s" % [id, choice])


## Goes through everything that can be learned in the game, one talk after the other. Whatever
## she hears first, no rumour is lost to her: when nobody has anything new to teach, she knows
## what each of them asks for. She can buy a map at any time, and compares it at once with the one that
## Yurchyk gives her. After her choice nobody says anything but Hnat, so it does not count here.
##
## Some facts only note that a talk has been held: nothing else asks for them. Such a talk takes
## away nothing but itself, so it is held as soon as it can be, and not in every possible order.
func test_every_talk_and_every_rumour_can_be_heard() -> void:
	var lost: Array[String] = []
	var heard: Dictionary[StringName, bool] = {}
	var seen: Dictionary[String, bool] = {"": true}
	var waiting: Array[Array] = [[] as Array[StringName]]
	var only_noted: Array[StringName] = _only_noted()
	while not waiting.is_empty():
		var facts: Array[StringName] = waiting.pop_back()
		var learns_more: bool = false
		if not MAP_FACT in facts:
			learns_more = true
			_wait_for(facts + ([MAP_FACT] as Array[StringName]), seen, waiting)
		for id: StringName in Lines.get_ids():
			var line: Lines.Line = Lines.find(id)
			if line.is_rumour and WATERS.any(func(water: StringName) -> bool:
					return _allows(line.water, line.requires, line.unless, water, facts)):
				heard[id] = true
		var notes: Array[StringName] = []
		if MAP_FACT in facts and not MAPS_DIFFER in facts:
			notes.append(MAPS_DIFFER)
		for who: StringName in CHARACTERS:
			for water: StringName in WATERS:
				for talk: Talks.Talk in _next(who, water, facts):
					if talk.id in only_noted:
						notes.append_array(talk.get_facts().filter(
								func(fact: StringName) -> bool: return not fact in facts and not fact in notes))
						heard[talk.id] = true
		if not notes.is_empty():
			_wait_for(facts + notes, seen, waiting)
			continue
		for who: StringName in CHARACTERS:
			for water: StringName in WATERS:
				for talk: Talks.Talk in _next(who, water, facts):
					heard[talk.id] = true
					var ends: Array[Talks.Talk] = [talk]
					if not talk.answers.is_empty():
						ends.assign(talk.answers.map(func(answer: Talks.Answer) -> Talks.Talk:
								return Talks.find(answer.then)))
					for end: Talks.Talk in ends:
						heard[end.id] = true
						var now: Array[StringName] = facts.duplicate()
						for fact: StringName in talk.get_facts() + end.get_facts():
							if not fact in now:
								now.append(fact)
								learns_more = true
						_wait_for(now, seen, waiting)
		if learns_more:
			continue
		for line: Lines.Line in Lines.get_rumours():
			if not line.requires.all(func(fact: StringName) -> bool: return fact in facts):
				lost.append("%s, knowing %s" % [line.id, facts])
	assert_eq(lost, [] as Array[String], "rumours that can no longer be heard")
	for talk: Talks.Talk in Talks.get_all():
		assert_true(talk.id in heard, "%s can be heard" % talk.id)
	for line: Lines.Line in Lines.get_rumours():
		assert_true(line.id in heard, "%s can be heard" % line.id)


## The talks without answers whose facts are asked for by nothing but themselves.
func _only_noted() -> Array[StringName]:
	var asked_by: Dictionary[StringName, Array] = {}
	for talk: Talks.Talk in Talks.get_all():
		for fact: StringName in talk.requires + talk.unless:
			asked_by.get_or_add(fact, []).append(talk.id)
	for id: StringName in Lines.get_ids():
		for fact: StringName in Lines.find(id).requires + Lines.find(id).unless:
			asked_by.get_or_add(fact, []).append(id)
	return _ids_of(Talks.get_all().filter(func(talk: Talks.Talk) -> bool:
			return talk.answers.is_empty() and not talk.get_facts().is_empty() \
					and talk.get_facts().all(func(fact: StringName) -> bool:
							return asked_by.get(fact, []).all(func(id: StringName) -> bool: return id == talk.id))))


func _ids_of(talks: Array[Talks.Talk]) -> Array[StringName]:
	var ids: Array[StringName] = []
	ids.assign(_ids(talks))
	return ids


## Puts a set of facts among those to go on from, unless it has been there already.
func _wait_for(facts: Array[StringName], seen: Dictionary[String, bool], waiting: Array[Array]) -> void:
	facts.sort_custom(func(one: StringName, other: StringName) -> bool: return String(one) < String(other))
	var key: String = ",".join(facts)
	if not key in seen:
		seen[key] = true
		waiting.append(facts)


## Hnat tells her of the fresh brickwork too.
func test_yurchyk_tells_of_the_passage_whatever_hnat_has_said() -> void:
	var known: Array[StringName] = [&"maps_get_old"]
	known.append_array(Talks.find(&"hnat_wall").get_facts())
	assert_true(&"brickwork_is_fresh" in known)
	assert_eq(_next(&"yurchyk", &"working", known)[0].id, &"yurchyk_wall")
	known.append_array(Talks.find(&"yurchyk_wall").get_facts())
	assert_ne(_next(&"yurchyk", &"working", known)[0].id, &"yurchyk_wall", "once")
	assert_true(&"brickwork_is_fresh" in Talks.find(&"yurchyk_wall").get_facts(), "with him alone she learns it too")


## She does not ask who rings the bell, nor whether it rings by itself, once she knows.
func test_nobody_is_asked_about_the_bell_by_whoever_knows_the_answer() -> void:
	const ASKS: Array[StringName] = [&"myroslava_bell_01", &"myroslava_bell_02", &"myroslava_offer_02"]
	for who: StringName in CHARACTERS:
		for talk: Talks.Talk in Talks.get_all():
			if talk.who != who or not talk.lines.any(func(id: StringName) -> bool: return id in ASKS):
				continue
			assert_true(&"ostap_rings_the_bell" in talk.unless, "%s comes too late" % talk.id)
	var known: Array[StringName] = [&"ostap_rings_the_bell"]
	assert_eq(_next(&"teofila", &"working", known)[0].id, &"teofila_ledger", "Teofila goes on with the next")
	var offer: Talks.Talk = _next(&"hnat", &"working", known)[0]
	assert_true(&"hnat_offer_03" in offer.lines, "Hnat still makes his offer")
	assert_false(&"hnat_offer_04" in offer.lines, "without the answer to what she does not ask")
	assert_eq(offer.get_facts(), Talks.find(&"hnat_offer").get_facts(), "and she learns the same")


## The 24 that Design.md asks for in the station. None is about how her choice has ended: only Hnat says that.
func test_there_are_24_rumours_and_none_about_a_choice() -> void:
	var rumours: Array[Lines.Line] = Lines.get_rumours()
	assert_eq(rumours.size(), 24)
	for line: Lines.Line in rumours:
		for choice: StringName in HNAT_TELLS:
			assert_does_not_have(line.requires, choice, "%s" % line.id)
	var speakers: Array[StringName] = []
	for line: Lines.Line in rumours:
		assert_true(line.speaker in RESIDENTS, "%s is told by a resident" % line.id)
		if not line.speaker in speakers:
			speakers.append(line.speaker)
	assert_eq(speakers.size(), RESIDENTS.size(), "every voice tells some")
	for water: StringName in WATERS:
		var from_the_start: int = 0
		for line: Lines.Line in rumours:
			from_the_start += int(_allows(line.water, line.requires, line.unless, water, []))
		assert_gte(from_the_start, 5, "rumours at %s without any fact" % water)


func test_each_rumour_is_told_when_it_is_true() -> void:
	for line: Lines.Line in Lines.get_rumours():
		assert_true(TRUE_WHEN.has(line.id), "%s is new: when is it true?" % line.id)
		assert_eq([line.water] + line.requires, TRUE_WHEN.get(line.id, []), "%s: %s" % [line.id, line.text])
		assert_eq(line.unless, Array(UNTRUE_AFTER.get(line.id, []), TYPE_STRING_NAME, &"", null),
				"%s: untrue after %s" % [line.id, line.text])
	assert_eq(TRUE_WHEN.size(), Lines.get_rumours().size())


## The owner's wish of Dec 26, 2026: everybody speaks in their own way, and the player has to find
## the way over the bed of the canal and to the sluice alone.
func test_nobody_tells_where_the_way_goes() -> void:
	for id: StringName in Lines.get_ids():
		var line: Lines.Line = Lines.find(id)
		if String(line.speaker) == "ostap" or line.stage == LAST_STAGE:
			continue
		var text: String = line.text.to_lower()
		for words: String in ["дно", "дном", "пішки", "обхід на", "верхній обхід", "двері", "у шлюзі"]:
			assert_false(RegEx.create_from_string("(^|[^а-яґєії])%s([^а-яґєії]|$)" % words).search(text) != null,
					"%s gives the way away: %s" % [id, line.text])
		for words: String in ["bottom", "(river)?bed", "on foot", "walk (across|over|under)", "way round", "(upper )?walkway",
				"doors?", "in the sluice"]:
			assert_false(_says(id, words), "%s gives the way away: %s" % [id, line.texts[ENGLISH]])


func test_the_voice_changes_before_words_of_its_line(language: String = use_parameters(LANGUAGES)) -> void:
	var turns: Dictionary[StringName, Array] = _turns(language)
	assert_gt(turns.size(), 250, "the feeling changes within most lines")
	assert_gt(_acts(language).size(), 50, "people laugh, sigh and cough")
	for id: StringName in Lines.get_ids():
		var at: int = 0
		for turn: Array in turns.get(id, []):
			var found: int = Lines.find(id).texts[language].find(turn[0] as String, at)
			assert_gt(found, 0, "%s: \"%s\" stands after its beginning" % [id, turn[0]])
			at = found + 1
		turns.erase(id)
	assert_eq(turns.keys().filter(func(id: StringName) -> bool: return Lines.find(id) == null), [], "each belongs to a line")


## The owner's wish of Dec 26, 2026: all know that something is behind the wall, and all hide from
## her that there is a sluice. Ostap is the first to say the word. The owner's wish of Dec 27, 2026: only
## she herself reads it before that, on the leaf of the sluice in READS_THE_WORD, and guesses what it means.
func test_nobody_admits_that_there_is_a_sluice() -> void:
	for id: StringName in Lines.get_ids():
		var line: Lines.Line = Lines.find(id)
		if line.speaker != &"ostap" and line.stage < 4:
			assert_false(line.text.to_lower().contains("шлюз"), "%s: %s" % [id, line.text])
			assert_false(_says(id, "(sluice|shluza|floodgate)s?"), "%s: %s" % [id, line.texts[ENGLISH]])
		if String(id).begins_with(Asides.PREFIX) and not id in READS_THE_WORD:
			for word: String in ["шлюз", "сьлюз"]:
				assert_false(line.text.to_lower().contains(word), "%s: %s" % [id, line.text])
			assert_false(_says(id, "sluices?|shluza"), "%s: %s" % [id, line.texts[ENGLISH]])
	for id: StringName in READS_THE_WORD:
		assert_eq(Lines.find(id).stage, 4, "%s: she is there already" % id)
		assert_true(_says(id, "sluice|shluza"), "%s: %s" % [id, Lines.find(id).texts[ENGLISH]])
	for who: StringName in [&"sych", &"guard", &"teofila", &"hnat", &"yurchyk"] as Array[StringName]:
		var talk: Talks.Talk = Talks.find(StringName("%s_tunnels" % who))
		assert_not_null(talk, "%s is asked" % who)
		# Yurchyk is asked why they are not on his.
		var seen: StringName = MAPS_DIFFER if who == &"yurchyk" else MAP_FACT
		assert_true(seen in talk.requires, "%s: she has seen them on a map" % who)
		assert_true(&"ostap_is_alive" in talk.unless, "%s: she does not know better yet" % who)