extends GutTest
## Proves criterion 3.8, that every line in lines.json has all fields and a draft recording, and
## the half of 3.6 that lies in the data: 20 rumours, of which each can be heard. Also that every
## character always has something to say and that nothing in the files leads nowhere.

const TALKS: String = "res://data/talks.json"
const FIELDS: Array[String] = [
	"id", "speaker", "kind", "text_uk", "spoken_uk", "audio", "stage", "water", "requires"]
const CHARACTERS: Array[StringName] = [&"guard", &"teofila", &"hnat", &"yurchyk", &"ostap"]
const RESIDENTS: Array[StringName] = [&"resident_1", &"resident_2", &"resident_3", &"resident_4"]
const WATERS: Array[StringName] = [&"drought", &"working", &"surge"]
## Said by those who sell something, and by the guard to a drawn weapon, not in a talk.
const OUTSIDE_TALKS: String = "^((yurchyk|resident_2)_(sold|poor)|guard_weapon)_"
## What each draft recording was made from: its text and the checksum of the file.
const BUILT: String = "res://tools/voices/built.json"
## The end of a talk, where most facts are learned.
const AT_THE_END: StringName = &""
## Who tells what in the story: for each fact the talks in which somebody says it, and with
## which line she knows it. Written by hand from what is said, so that a fact in the wrong talk
## is noticed. It would give the story away or shut the talk that belongs to it.
const TOLD_IN: Dictionary[StringName, Dictionary] = {
	# The guard lets her pass, or sends her back to the marks.
	&"water_mark_answered": {&"guard_right": &"guard_right_01"},
	&"guard_sent_back": {&"guard_wrong": AT_THE_END, &"guard_wrong_again": AT_THE_END},
	# "Old things talk by themselves", says Teofila. That people say so is known from Ostap too.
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
	&"resident_2_door_01": [&"any"],
	&"resident_3_whiskers_01": [&"any"],
	# The boat lies on the bed, and the canal can be walked.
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
	# Ostap is gone.
	&"resident_3_gates_01": [&"any", &"keeper_taken_by_water"],
	# It brings her to the bell, so she hears it from the beginning.
	&"resident_4_bell_01": [&"any"],
	# The wheel hardly turns.
	&"resident_4_wheel_01": [&"drought"],
	# The lamps are bright and then fail.
	&"resident_4_lamps_01": [&"surge"],
	&"resident_4_name_01": [&"any", &"hnat_pays_for_the_answer"],
	&"resident_4_maps_01": [&"any", &"maps_get_old"],
}
## Kept free of the borders between the two rows of a subtitle.
const LONGEST_TEXT: int = 90
const STRESS: String = "\u0301"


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


func _entries(file: String) -> Array:
	return JSON.parse_string(FileAccess.get_file_as_string(file))


func test_every_line_has_all_fields() -> void:
	var ids: Array[String] = []
	for entry: Dictionary in _entries(Lines.FILE):
		var id: String = entry["id"]
		assert_eq(entry.keys().size(), FIELDS.size(), "%s: number of fields" % id)
		assert_true(entry.has_all(FIELDS), "%s: all fields" % id)
		assert_false(id in ids, "%s is there twice" % id)
		ids.append(id)
		assert_true(StringName(entry["speaker"] as String) in Lines.NAMES, "%s: speaker" % id)
		assert_true(id.begins_with(entry["speaker"] as String), "%s: the id names the speaker" % id)
		assert_true(entry["kind"] in ["talk", "rumour"], "%s: kind" % id)
		assert_between(entry["stage"] as float, 1.0, 5.0, "%s: stage" % id)
		assert_true(entry["water"] == "any" or StringName(entry["water"] as String) in WATERS,
				"%s: water" % id)
		assert_eq(entry["audio"], "audio/voice/%s.ogg" % id, "%s: audio" % id)
	assert_gt(ids.size(), 100, "the file was read")


func test_a_subtitle_is_short_and_the_voice_says_the_same() -> void:
	for entry: Dictionary in _entries(Lines.FILE):
		var text: String = entry["text_uk"]
		var spoken: String = entry["spoken_uk"]
		assert_between(text.length(), 1, LONGEST_TEXT, "%s: length" % entry["id"])
		assert_eq(spoken.replace(STRESS, "").replace("*", ""), text, "%s: spoken text" % entry["id"])


func test_every_line_has_a_recording() -> void:
	for entry: Dictionary in _entries(Lines.FILE):
		var path: String = "res://" + (entry["audio"] as String)
		assert_true(ResourceLoader.exists(path), "%s can be loaded" % path)
		var head: PackedByteArray = FileAccess.get_file_as_bytes(path).slice(0, 64)
		assert_eq(head.slice(0, 4).get_string_from_ascii(), "OggS", "%s is OGG" % path)
		# The first packet of Vorbis: its name at 29, then the version, channels and the rate.
		assert_eq(head.slice(29, 35).get_string_from_ascii(), "vorbis", "%s is Vorbis" % path)
		assert_eq(head[39], 1, "%s is mono" % path)
		assert_eq(head.decode_u32(40), 48000, "%s has 48 kHz" % path)


## The draft of a line whose text has changed since would say something else than the subtitle.
## A file that did not come from tools/voices/ is a recording of an actor, and nobody but a
## listener can tell what it says.
func test_a_draft_recording_says_the_text_of_its_line() -> void:
	var built: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(BUILT))
	var line_of: Dictionary[String, String] = {}
	for id: String in built:
		line_of[built[id]["file"]] = id
	var drafts: int = 0
	for entry: Dictionary in _entries(Lines.FILE):
		var checksum: String = FileAccess.get_sha256("res://" + (entry["audio"] as String)).left(20)
		if not line_of.has(checksum):
			continue
		drafts += 1
		assert_eq(line_of[checksum], entry["id"], "%s: the recording of this line" % entry["id"])
		assert_eq(built[line_of[checksum]]["text"], entry["spoken_uk"],
				"%s: tools/make_voices.sh makes the recording again" % entry["id"])
	assert_gt(drafts, 0, "no draft is left, and this test can go")


func test_no_recording_is_without_a_line() -> void:
	for file: String in DirAccess.get_files_at("res://audio/voice"):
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
	for id: StringName in Lines.get_ids():
		var places: int = int(id in in_talks) + int(Lines.find(id).is_rumour) \
				+ int(outside.search(id) != null)
		assert_eq(places, 1, "%s belongs to talks, rumours or neither" % id)


func test_a_talk_holds_only_lines_that_fit_it() -> void:
	for talk: Talks.Talk in Talks.get_all():
		assert_true(talk.who in CHARACTERS, "%s: with whom" % talk.id)
		assert_between(talk.lines.size(), 1, 6, "%s: number of lines" % talk.id)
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
		assert_lt(asked.size(), 12, "%s: few enough facts to try all sets" % who)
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


## Goes through everything that can be learned in the game, one talk after the other. Whatever
## she hears first, no rumour is lost to her: when nobody has anything new to teach, she knows
## what each of them asks for.
func test_every_talk_and_every_rumour_can_be_heard() -> void:
	var lost: Array[String] = []
	var heard: Dictionary[StringName, bool] = {}
	var seen: Dictionary[String, bool] = {"": true}
	var waiting: Array[Array] = [[] as Array[StringName]]
	while not waiting.is_empty():
		var facts: Array[StringName] = waiting.pop_back()
		var learns_more: bool = false
		for id: StringName in Lines.get_ids():
			var line: Lines.Line = Lines.find(id)
			if line.is_rumour and WATERS.any(func(water: StringName) -> bool:
					return _allows(line.water, line.requires, [], water, facts)):
				heard[id] = true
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
						now.sort_custom(func(one: StringName, other: StringName) -> bool:
								return String(one) < String(other))
						var key: String = ",".join(now)
						if not key in seen:
							seen[key] = true
							waiting.append(now)
		for line: Lines.Line in Lines.get_rumours():
			if not learns_more and not line.requires.all(func(fact: StringName) -> bool: return fact in facts):
				lost.append("%s, knowing %s" % [line.id, facts])
	assert_eq(lost, [] as Array[String], "rumours that can no longer be heard")
	for talk: Talks.Talk in Talks.get_all():
		assert_true(talk.id in heard, "%s can be heard" % talk.id)
	for line: Lines.Line in Lines.get_rumours():
		assert_true(line.id in heard, "%s can be heard" % line.id)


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


func test_there_are_20_rumours_and_enough_of_them_from_the_start() -> void:
	var rumours: Array[Lines.Line] = Lines.get_rumours()
	assert_eq(rumours.size(), 20)
	var speakers: Array[StringName] = []
	for line: Lines.Line in rumours:
		assert_true(line.speaker in RESIDENTS, "%s is told by a resident" % line.id)
		if not line.speaker in speakers:
			speakers.append(line.speaker)
	assert_eq(speakers.size(), RESIDENTS.size(), "every voice tells some")
	for water: StringName in WATERS:
		var from_the_start: int = 0
		for line: Lines.Line in rumours:
			from_the_start += int(_allows(line.water, line.requires, [], water, []))
		assert_gte(from_the_start, 5, "rumours at %s without any fact" % water)


func test_each_rumour_is_told_when_it_is_true() -> void:
	for line: Lines.Line in Lines.get_rumours():
		assert_true(TRUE_WHEN.has(line.id), "%s is new: when is it true?" % line.id)
		assert_eq([line.water] + line.requires, TRUE_WHEN.get(line.id, []), "%s: %s" % [line.id, line.text])
	assert_eq(TRUE_WHEN.size(), Lines.get_rumours().size())
