extends GutTest
## The two maps in both languages. The Ukrainian ones are those of version 1.0.0 to the last stroke. On the
## English ones every word is English, in letters of the same hand, and each has room. What is drawn on them is
## held against the level in tests/test_player_map.gd.

const PLAYER: PackedScene = preload("res://player/player.tscn")
const LATIN: String = "ABCDEFGHIJKLMNOPQRSTUVWXYZ"
const DIGITS: String = "0123456789"
## Latin letters that are written like a Cyrillic one.
const ALIKE: Dictionary[String, String] = {
	"A": "А", "B": "В", "C": "С", "E": "Е", "H": "Н", "I": "І", "K": "К", "M": "М", "P": "Р", "T": "Т", "X": "Х",
}
## A floor and the way to it have the same name.
const FLOORS: Dictionary[String, String] = {
	"ВНИЗ": "DOWN", "НА НИЖНІЙ": "TO LOWEST", "НА СЕРЕДНІЙ": "TO MIDDLE", "НА ВЕРХНІЙ": "TO TOP",
	"НИЖНІЙ ЯРУС": "LOWEST TIER", "СЕРЕДНІЙ ЯРУС": "MIDDLE TIER", "ВЕРХНІЙ ЯРУС": "TOP TIER",
}
## The rows on which a capital stands, see MapLetters.
const TOP: int = 0x2
const FOOT: int = 0xa
## No letter is wider than Щ.
const WIDEST: int = 7
## A line may come this far into the box of a name, whose letters are never quite straight.
const EDGE: float = 1.0
## So far apart are the strokes of two English names at least.
const APART: float = 2.0


func after_each() -> void:
	_speak(Settings.FIRST_LANGUAGE)


func test_the_ukrainian_maps_are_those_of_the_first_release() -> void:
	for sheet_name: String in FirstReleaseMap.FINGERPRINTS:
		var sheet: WatchedMapSheet = await _drawn(sheet_name)
		var expected: Array[Array] = []
		for on: String in FirstReleaseMap.NAMES:
			if sheet_name in on.split(" "):
				expected.append_array(FirstReleaseMap.NAMES[on])
		var names: Array[Array] = sheet.get_names()
		assert_eq(names.size(), expected.size(), sheet_name)
		for entry: Array in names:
			var middle: Vector2 = (entry[1] as Rect2).get_center()
			assert_true(expected.any(func(name_then: Array) -> bool:
				return name_then[0] == entry[0] and (name_then[1] as Vector2).distance_to(middle) < 0.02 and name_then[2] == entry[2]),
				"%s: %s at %.2v, %s high" % [sheet_name, entry[0], middle, entry[2]])
		assert_eq(sheet.get_fingerprint(), FirstReleaseMap.FINGERPRINTS[sheet_name], "%s: every stroke is the same" % sheet_name)


## Also after another language has been spoken in between.
func test_the_ukrainian_map_comes_back() -> void:
	var sheet: WatchedMapSheet = await _drawn("T1")
	_speak("en")
	sheet.forget()
	sheet.queue_redraw()
	await wait_process_frames(2)
	assert_has(sheet.words, "DRY FORD")
	assert_ne(sheet.get_fingerprint(), FirstReleaseMap.FINGERPRINTS["T1"])
	_speak("uk")
	sheet.forget()
	sheet.queue_redraw()
	await wait_process_frames(2)
	assert_eq(sheet.get_fingerprint(), FirstReleaseMap.FINGERPRINTS["T1"])


func test_the_whole_latin_alphabet_is_written_by_the_same_hand() -> void:
	var known: Dictionary[String, String] = {}
	for letter: String in LATIN + DIGITS:
		assert_true(MapLetters.STROKES.has(letter), "the letter " + letter)
		var strokes: String = MapLetters.STROKES.get(letter, "")
		assert_false(known.has(strokes), "%s looks like %s" % [letter, known.get(strokes, "")])
		known[strokes] = letter
		var rows: Array[int] = []
		for pair: String in strokes.replace("|", " ").split(" ", false):
			assert_eq(pair.length(), 2, letter)
			assert_lt(pair[0].hex_to_int(), WIDEST + 1, "%s is no wider than the others" % letter)
			rows.append(pair[1].hex_to_int())
		assert_eq(rows.min(), TOP, "%s is as high as the others" % letter)
		if letter != "Q":
			assert_eq(rows.max(), FOOT, "%s stands on the line" % letter)
		for stroke: String in strokes.split("|"):
			assert_gt(stroke.split(" ", false).size(), 1, "a stroke of %s has two ends" % letter)
	for letter: String in ALIKE:
		assert_eq(MapLetters.STROKES[letter], MapLetters.STROKES[ALIKE[letter]], "%s in both alphabets" % letter)
	for sign_name: String in ["'", "’"]:
		assert_true(MapLetters.STROKES.has(sign_name), "an apostrophe")


func test_the_english_maps_speak_only_english() -> void:
	var ukrainian: PackedStringArray = MapSheet.get_words()
	_speak("en")
	var english: PackedStringArray = MapSheet.get_words()
	assert_eq(english.size(), ukrainian.size())
	var signs: String = "'’!?,- "
	for index: int in english.size():
		assert_ne(english[index], "")
		assert_eq(FLOORS.get(ukrainian[index], english[index]), english[index])
		assert_false(english[index].begins_with("MAP_"), "%s has a text" % english[index])
		for letter: String in english[index]:
			assert_true(letter in LATIN or letter in DIGITS or letter in signs, "%s: %s" % [english[index], letter])
			assert_true(letter == " " or MapLetters.STROKES.has(letter), "%s: %s can be written" % [english[index], letter])
	assert_eq(english[0], "DRY FORD")
	assert_eq(ukrainian[0], "СУХИЙ БРІД")


## A wall, a board or the frame of a floor through a word.
func test_no_line_goes_through_a_name(language: String = use_parameters(["uk", "en"])) -> void:
	_speak(language)
	for sheet_name: String in FirstReleaseMap.FINGERPRINTS:
		var sheet: WatchedMapSheet = await _drawn(sheet_name)
		for entry: Array in sheet.get_names():
			var box: Rect2 = (entry[1] as Rect2).grow(-EDGE)
			var corners: PackedVector2Array = [
				box.position, Vector2(box.end.x, box.position.y), box.end, Vector2(box.position.x, box.end.y)]
			for line: PackedVector2Array in sheet.lines:
				if not Geometry2D.intersect_polyline_with_polygon(line, corners).is_empty():
					fail_test("%s: a line from %.0v to %.0v goes through %s" % [sheet_name, line[0], line[-1], entry[0]])
		assert_gt(sheet.lines.size(), 100, sheet_name)


## The boxes of the names are measured, and a hand writes some letters larger.
func test_the_strokes_of_no_two_english_names_touch() -> void:
	_speak("en")
	var paper: Rect2 = Rect2(Vector2.ZERO, Vector2(MapSheet.WIDTH, MapSheet.HEIGHT)).grow(-16.0)
	for sheet_name: String in FirstReleaseMap.FINGERPRINTS:
		var sheet: WatchedMapSheet = await _drawn(sheet_name)
		var boxes: Array[Rect2] = []
		for index: int in sheet.written.size():
			var strokes: Array[PackedVector2Array] = sheet.written[index][4]
			var box: Rect2 = Rect2(strokes[0][0], Vector2.ZERO)
			for stroke: PackedVector2Array in strokes:
				for point: Vector2 in stroke:
					box = box.expand(point)
			boxes.append(box)
			assert_true(paper.encloses(box), "%s: %s is on the paper" % [sheet_name, sheet.words[index]])
			for other: int in index:
				if boxes[other].grow(APART).intersects(box):
					assert_gt(_gap(strokes, sheet.written[other][4] as Array[PackedVector2Array]), APART,
						"%s: %s and %s" % [sheet_name, sheet.words[index], sheet.words[other]])


## The language can be changed in the pause menu while she holds a map.
func test_the_map_is_written_anew_in_the_language_of_this_moment() -> void:
	var player: Player = add_child_autofree(PLAYER.instantiate())
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	player.process_mode = Node.PROCESS_MODE_DISABLED
	var purse: PlayerPurse = player.get_node("Purse")
	var paper: SubViewport = player.get_node("Map/Paper")
	var sheet: MapSheet = paper.get_node("Sheet")
	var map: PlayerMap = player.get_node("Map")
	for kind: StringName in PlayerPurse.MAPS:
		purse.set_map(WaterSystem.State.SURGE, kind)
	watch_signals(sheet)
	for is_unfolded: bool in [false, true]:
		(player.get_node("Map/Screen/Picture") as TextureRect).visible = is_unfolded
		map._is_unfolded = is_unfolded
		for language: String in ["en", "uk"]:
			await wait_process_frames(2)
			paper.render_target_update_mode = SubViewport.UPDATE_DISABLED
			var drawn: int = get_signal_emit_count(sheet, "draw")
			_speak(language)
			assert_eq(paper.render_target_update_mode, SubViewport.UPDATE_ONCE, "the picture of the paper is taken again")
			await wait_process_frames(2)
			assert_eq(get_signal_emit_count(sheet, "draw"), drawn + 1)
			assert_eq(sheet.get_names()[0][0], "DRY FORD" if language == "en" else "СУХИЙ БРІД")
			assert_eq(sheet.get_names()[1][0], "SYCH'S MAP" if language == "en" else "МАПА СИЧА", "it is still the same one")
			assert_eq(sheet.get_state(), WaterSystem.State.SURGE)
			paper.render_target_update_mode = SubViewport.UPDATE_DISABLED
			Settings.apply()
			assert_eq(paper.render_target_update_mode, SubViewport.UPDATE_DISABLED, "not for any other setting")


func test_without_a_map_nothing_is_drawn_for_another_language() -> void:
	var player: Player = add_child_autofree(PLAYER.instantiate())
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	player.process_mode = Node.PROCESS_MODE_DISABLED
	var paper: SubViewport = player.get_node("Map/Paper")
	paper.render_target_update_mode = SubViewport.UPDATE_DISABLED
	_speak("en")
	assert_eq(paper.render_target_update_mode, SubViewport.UPDATE_DISABLED)
	(player.get_node("Purse") as PlayerPurse).set_map(WaterSystem.State.WORKING)
	assert_eq(((paper.get_node("Sheet") as MapSheet).get_names()[0] as Array)[0], "DRY FORD", "a new one is in English at once")


# --- Helpers ------------------------------------------------------------------------------

func _speak(language: String) -> void:
	Settings.language = language
	Settings.apply()


## A sheet by its name in FirstReleaseMap.
func _drawn(sheet_name: String) -> WatchedMapSheet:
	var sheet: WatchedMapSheet = WatchedMapSheet.new()
	add_child_autofree(sheet)
	sheet.show_map(int(sheet_name[1]) as WaterSystem.State, sheet_name[0] == "T")
	sheet.size = Vector2(MapSheet.WIDTH, MapSheet.HEIGHT)
	await wait_process_frames(2)
	assert_gt(sheet.words.size(), 0, "it is drawn")
	return sheet


func _gap(one: Array[PackedVector2Array], other: Array[PackedVector2Array]) -> float:
	var least: float = INF
	for a: PackedVector2Array in one:
		for b: PackedVector2Array in other:
			for i: int in a.size() - 1:
				for j: int in b.size() - 1:
					var near: PackedVector2Array = Geometry2D.get_closest_points_between_segments(a[i], a[i + 1], b[j], b[j + 1])
					least = minf(least, near[0].distance_to(near[1]))
	return least
