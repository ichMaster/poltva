extends GutTest
## Criterion 4.6 and the file part of 4.5: every field comes back from the file, anything that is
## not a whole saved game is refused without a word in the log, and a game that cannot be written
## leaves the one before it as it was. Uses a real file of its own.

const DROUGHT: WaterSystem.State = WaterSystem.State.DROUGHT
const WORKING: WaterSystem.State = WaterSystem.State.WORKING
const SURGE: WaterSystem.State = WaterSystem.State.SURGE
## Values that none of the fields of a kind may hold.
const NO_COUNT: Array = [null, "3", true, [], {}, -1, 2.5, 1.0e12]
const NO_TIME: Array = [null, "3", true, [], {}, -0.5, 1.0e9, 1.7e308]
const NO_FLAG: Array = [null, "true", 1, 0, [], {}]
const NO_WATER: Array = ["flood", "", "DROUGHT", 0, true, [], {}]
const NO_NAMES: Array = [null, "a", 1, {}, [1], ["a", null], [["a"]]]

var _file: String = ScratchFiles.path_of("save_game.json")
var _log: Log = Log.new()


func before_all() -> void:
	OS.add_logger(_log)


func after_all() -> void:
	OS.remove_logger(_log)


func before_each() -> void:
	SaveGame.delete(_file)
	_log.entries.clear()


func after_each() -> void:
	SaveGame.delete(_file)
	QuestState.save_file = ""
	QuestState.prepare_new_game()
	QuestState.start_level(Transform3D.IDENTITY)


## Every field has a value that no new SaveGame has.
func _full_save() -> SaveGame:
	var save: SaveGame = SaveGame.new()
	save.stage = 5
	save.step = 2
	save.water = SURGE
	save.harpoons = 7
	save.has_wrench = false
	save.lamp_charge_s = 180.0 / 7.0
	save.gun_is_damp = true
	save.matches = 12
	save.rags = 2
	save.has_map = true
	save.map_water = DROUGHT
	save.has_free_map = true
	save.free_map_water = SURGE
	save.lines_heard = [&"teofila_bell_01", &"hnat_offer_01"]
	save.facts_known = [&"bell_rings_by_itself", &"bell_was_rung"]
	save.choice = QuestState.TRUTH
	save.things_taken = [&"Pickups/Tunnel", &"Matches/TopTier"]
	save.door_is_open = true
	save.since_offer_s = 500.0 / 7.0
	save.floors_visited = [&"quay", &"tier_3"]
	save.since_floors_s = 100.0 / 7.0
	save.played_s = 1234.0 + 1.0 / 60.0
	return save


## The values of all fields, whatever fields there are, so that a new one is not forgotten.
func _values_of(save: SaveGame) -> Dictionary:
	var values: Dictionary = {}
	for property: Dictionary in save.get_property_list():
		if property["usage"] & PROPERTY_USAGE_SCRIPT_VARIABLE:
			values[property["name"]] = save.get(property["name"] as StringName)
	return values


func _write(bytes: PackedByteArray) -> void:
	var file: FileAccess = FileAccess.open(_file, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()


func _read() -> String:
	return FileAccess.get_file_as_string(_file)


# There and back


func test_every_field_comes_back_from_the_file() -> void:
	var save: SaveGame = _full_save()
	var values: Dictionary = _values_of(save)
	var usual: Dictionary = _values_of(SaveGame.new())
	assert_eq(values.size(), 22, "the fields of the class")
	for field: String in values:
		assert_ne(values[field], usual[field], "%s is not the usual value, so its loss is seen" % field)
	assert_true(save.write_to(_file))
	assert_eq(_values_of(SaveGame.read_from(_file)), values)


func test_a_new_game_comes_back_from_the_file() -> void:
	assert_true(SaveGame.new().write_to(_file))
	assert_eq(_values_of(SaveGame.read_from(_file)), _values_of(SaveGame.new()))


func test_every_stage_water_and_choice_comes_back() -> void:
	for stage: int in range(1, QuestState.LAST_STAGE + 1):
		for water: WaterSystem.State in [DROUGHT, WORKING, SURGE]:
			var choices: Array[StringName] = [&""]
			if stage == QuestState.LAST_STAGE:
				choices.append_array([QuestState.TRUTH, QuestState.SILENCE])
			for choice: StringName in choices:
				var save: SaveGame = SaveGame.new()
				save.stage = stage
				save.water = water
				save.choice = choice
				save.has_map = true
				save.map_water = water
				save.has_free_map = stage % 2 == 0
				save.free_map_water = water if save.has_free_map else WORKING
				var back: SaveGame = SaveGame.from_text(save.to_text())
				assert_eq(_values_of(back), _values_of(save), "stage %d, water %d, %s" % [stage, water, choice])


## To the last digit, so whoever compares a loaded game with the saved one finds no difference.
func test_times_come_back_exactly() -> void:
	var chance: RandomNumberGenerator = RandomNumberGenerator.new()
	chance.seed = 4
	var changed: Array[float] = []
	for index: int in 3000:
		var save: SaveGame = SaveGame.new()
		save.lamp_charge_s = chance.randf_range(0.0, 200.0)
		save.played_s = chance.randf_range(0.0, 100000.0)
		var back: SaveGame = SaveGame.from_text(save.to_text())
		if back.lamp_charge_s != save.lamp_charge_s or back.played_s != save.played_s:
			changed.append(save.played_s)
	assert_eq(changed, [] as Array[float])
	var one: SaveGame = SaveGame.new()
	one.played_s = 1234.0 + 1.0 / 60.0
	assert_almost_eq(one.played_s, 1234.0 + 1.0 / 60.0, 0.0005, "nothing that anybody would notice is lost")


## In the shape of specification/Architecture.md, one field below the other.
func test_a_person_can_read_the_file() -> void:
	var save: SaveGame = _full_save()
	var text: String = save.to_text()
	assert_eq(save.to_text(), text, "the order is always the same")
	assert_eq(Array(text.split("\n")).slice(0, 14), [
		"{",
		"  \"version\": 1,",
		"  \"stage\": 5,",
		"  \"step\": 2,",
		"  \"water\": \"surge\",",
		"  \"equipment\": {",
		"    \"harpoons\": 7,",
		"    \"wrench\": false,",
		"    \"lamp_charge_s\": 25.714,",
		"    \"gun_damp\": true,",
		"    \"matches\": 12,",
		"    \"rags\": 2,",
		"    \"map\": \"drought\",",
		"    \"free_map\": \"surge\"",
	])
	assert_string_contains(text, "\n  \"choice\": \"truth\",\n")
	assert_string_contains(SaveGame.new().to_text(), "\n  \"choice\": null,\n")


# Broken files


## The three broken files of criterion 4.6, as the menu asks for them.
func test_a_cut_off_file_no_json_and_an_unknown_version_are_no_saved_game() -> void:
	var text: String = _full_save().to_text()
	QuestState.save_file = _file
	var broken: Dictionary[String, String] = {
		"cut off": text.left(floori(text.length() / 2.0)),
		"no JSON": "Полтва: this is no saved game",
		"unknown version": text.replace("\"version\": 1", "\"version\": 2"),
	}
	for title: String in broken:
		_write(broken[title].to_utf8_buffer())
		assert_true(QuestState.has_save(), "%s: there is a file" % title)
		assert_false(QuestState.prepare_saved_game(), title)
		assert_false(App.open_saved_game(get_tree()), title)
		assert_eq(_read(), broken[title], "%s: it is kept until a new game begins" % title)
	_write(text.to_utf8_buffer())
	assert_true(QuestState.prepare_saved_game(), "the whole file is one")
	assert_eq(_log.entries, PackedStringArray(), "nothing in the log")


func test_a_file_cut_off_at_any_byte_is_refused() -> void:
	var bytes: PackedByteArray = _full_save().to_text().to_utf8_buffer()
	assert_gt(bytes.size(), 400)
	var taken: Array[int] = []
	for size: int in bytes.size():
		_write(bytes.slice(0, size))
		if SaveGame.read_from(_file) != null or SaveGame.from_text(bytes.slice(0, size).get_string_from_utf8()) != null:
			taken.append(size)
	gut.p("cut off at %d places" % bytes.size())
	assert_eq(taken, [] as Array[int], "of %d bytes" % bytes.size())
	_write(bytes)
	assert_not_null(SaveGame.read_from(_file))
	assert_eq(_log.entries, PackedStringArray(), "nothing in the log")


## What a disk can leave instead of the text.
func test_bytes_that_are_no_text_are_refused_without_a_word() -> void:
	var bytes: PackedByteArray = _full_save().to_text().to_utf8_buffer()
	var zeros: PackedByteArray = []
	zeros.resize(bytes.size())
	var noise: PackedByteArray = []
	for index: int in bytes.size():
		noise.append((index * 197 + 131) % 256)
	var half: PackedByteArray = bytes.slice(0, 100) + zeros.slice(100)
	for content: PackedByteArray in [zeros, noise, half, PackedByteArray([0xc3]), PackedByteArray([0xff, 0xfe])]:
		_write(content)
		assert_null(SaveGame.read_from(_file))
	assert_null(SaveGame.read_from(_file + ".missing"))
	assert_eq(_log.entries, PackedStringArray(), "nothing in the log")
	assert_true(Engine.print_error_messages, "errors are told again")


func test_json_of_another_shape_is_refused() -> void:
	var text: String = _full_save().to_text()
	assert_string_contains(text, "1234.017")
	for other: String in [
			"", " ", "null", "true", "1", "\"stage\"", "[]", "{}", "[%s]" % text, "{\"save\": %s}" % text,
			text + text, text + "}", text.replace("1234.017", "1e999"), text.replace("1234.017", "nan")]:
		assert_null(SaveGame.from_text(other), other.left(40))
	assert_not_null(SaveGame.from_text(text))
	assert_eq(_log.entries, PackedStringArray(), "nothing in the log")


func test_every_field_must_be_there() -> void:
	var fields: Dictionary = JSON.parse_string(_full_save().to_text())
	var equipment: Dictionary = fields["equipment"]
	assert_not_null(SaveGame.from_text(JSON.stringify(fields)))
	for part: Dictionary in [fields, equipment]:
		for field: String in part.keys():
			var value: Variant = part[field]
			part.erase(field)
			if field in ["step", "since_offer_s", "floors_visited", "since_floors_s"]:
				# Files that were written before there was this field.
				var older: SaveGame = SaveGame.from_text(JSON.stringify(fields))
				assert_not_null(older, "without %s" % field)
				if older != null:
					assert_eq(older.get(field), SaveGame.new().get(field), field)
			elif field == "free_map":
				assert_not_null(SaveGame.from_text(JSON.stringify(fields)), "without %s" % field)
			else:
				assert_null(SaveGame.from_text(JSON.stringify(fields)), "without %s" % field)
			part[field] = value
	assert_not_null(SaveGame.from_text(JSON.stringify(fields)), "all of them are there again")


## A game from before the owner's wish of Dec 27, 2026, that the drought waits for the floors.
func test_a_file_that_knows_nothing_of_floors_is_a_saved_game() -> void:
	var fields: Dictionary = JSON.parse_string(_full_save().to_text())
	fields.erase("floors_visited")
	fields.erase("since_floors_s")
	var save: SaveGame = SaveGame.from_text(JSON.stringify(fields))
	assert_not_null(save)
	assert_eq(save.floors_visited, [] as Array[StringName])
	assert_eq(save.since_floors_s, 0.0)
	assert_eq(save.since_offer_s, 71.429)


## A game from before there were two kinds of maps. The one in it is as good as that of Sych.
func test_a_file_that_knows_only_one_kind_of_map_holds_that_of_sych() -> void:
	for map: Variant in ["surge", null]:
		var fields: Dictionary = JSON.parse_string(_full_save().to_text())
		var equipment: Dictionary = fields["equipment"]
		equipment["map"] = map
		equipment.erase("free_map")
		var save: SaveGame = SaveGame.from_text(JSON.stringify(fields))
		assert_not_null(save)
		assert_eq(save.has_map, map != null)
		if save.has_map:
			assert_eq(save.map_water, SURGE)
		assert_false(save.has_free_map)


func test_every_field_must_make_sense() -> void:
	var fields: Dictionary = JSON.parse_string(_full_save().to_text())
	var wrong: Dictionary[String, Array] = {
		"version": NO_COUNT + [0, 2], "stage": NO_COUNT + [0, 6], "step": NO_COUNT, "water": NO_WATER + [null],
		"equipment": [null, 1, "a", [], {}],
		"lines_heard": NO_NAMES, "facts_known": NO_NAMES, "things_taken": NO_NAMES,
		"choice": ["", "lie", "TRUTH", "none", 0, false, [], {}], "door_is_open": NO_FLAG, "since_offer_s": NO_TIME,
		"floors_visited": NO_NAMES, "since_floors_s": NO_TIME, "played_s": NO_TIME,
	}
	assert_eq(_sorted(wrong.keys()), _sorted(fields.keys()), "all fields are tried")
	_expect_refused(fields, fields, wrong)
	var equipment: Dictionary = fields["equipment"]
	var wrong_equipment: Dictionary[String, Array] = {
		"harpoons": NO_COUNT, "wrench": NO_FLAG, "lamp_charge_s": NO_TIME, "gun_damp": NO_FLAG,
		"matches": NO_COUNT, "rags": NO_COUNT, "map": NO_WATER, "free_map": NO_WATER,
	}
	assert_eq(_sorted(wrong_equipment.keys()), _sorted(equipment.keys()), "all of the equipment is tried")
	_expect_refused(fields, equipment, wrong_equipment)
	assert_eq(_log.entries, PackedStringArray(), "nothing in the log")


func test_a_choice_before_the_last_stage_is_refused() -> void:
	for choice: StringName in [QuestState.TRUTH, QuestState.SILENCE]:
		for stage: int in range(1, QuestState.LAST_STAGE + 1):
			var save: SaveGame = SaveGame.new()
			save.stage = stage
			save.choice = choice
			var back: SaveGame = SaveGame.from_text(save.to_text())
			assert_eq(back != null, stage == QuestState.LAST_STAGE, "%s in stage %d" % [choice, stage])


## "part" is the fields themselves or a dictionary in them.
func _expect_refused(fields: Dictionary, part: Dictionary, wrong: Dictionary[String, Array]) -> void:
	for field: String in wrong:
		var right: Variant = part[field]
		for value: Variant in wrong[field]:
			part[field] = value
			assert_null(SaveGame.from_text(JSON.stringify(fields)), "%s = %s" % [field, JSON.stringify(value)])
		part[field] = right
	assert_not_null(SaveGame.from_text(JSON.stringify(fields)), "with the right values")


func _sorted(names: Array) -> Array:
	names.sort()
	return names


# Writing


func test_a_new_file_takes_the_place_of_the_old_one() -> void:
	assert_true(SaveGame.new().write_to(_file))
	assert_true(_full_save().write_to(_file))
	assert_eq(_read(), _full_save().to_text())
	assert_false(FileAccess.file_exists(_file + SaveGame.UNFINISHED), "no second file is left")


## The app was ended in the middle of writing: the game before that goes on, and the next one is
## saved as always.
func test_a_half_written_second_file_harms_nothing() -> void:
	_full_save().write_to(_file)
	var unfinished: FileAccess = FileAccess.open(_file + SaveGame.UNFINISHED, FileAccess.WRITE)
	unfinished.store_string(_full_save().to_text().left(50))
	unfinished.close()
	assert_eq(_values_of(SaveGame.read_from(_file)), _values_of(_full_save()))
	assert_true(SaveGame.new().write_to(_file))
	assert_eq(_read(), SaveGame.new().to_text())


## Each way in which writing can fail: the second file cannot be opened, the text is no game that
## could be read again, and the second file cannot take the place of the first.
func test_a_failed_write_leaves_the_old_file_and_one_warning() -> void:
	QuestState.save_file = _file
	QuestState.start_level(Transform3D.IDENTITY)
	var before: String = _read()
	assert_not_null(SaveGame.from_text(before))
	assert_eq(_log.entries, PackedStringArray(), "nothing to tell so far")

	DirAccess.make_dir_absolute(_file + SaveGame.UNFINISHED)
	QuestState.save_game()
	DirAccess.remove_absolute(_file + SaveGame.UNFINISHED)
	_expect_one_warning("the second file cannot be opened")
	assert_eq(_read(), before)

	var spoil: Callable = func(save: SaveGame) -> void: save.harpoons = -1
	QuestState.saving.connect(spoil)
	QuestState.save_game()
	QuestState.saving.disconnect(spoil)
	_expect_one_warning("the text is no saved game")
	assert_eq(_read(), before)
	assert_false(FileAccess.file_exists(_file + SaveGame.UNFINISHED))

	SaveGame.delete(_file)
	DirAccess.make_dir_absolute(_file)
	QuestState.save_game()
	assert_true(DirAccess.dir_exists_absolute(_file))
	assert_false(FileAccess.file_exists(_file + SaveGame.UNFINISHED))
	DirAccess.remove_absolute(_file)
	_expect_one_warning("the second file cannot take the place of the first")

	QuestState.save_game()
	assert_not_null(SaveGame.read_from(_file), "afterwards it works again")
	assert_eq(_log.entries, PackedStringArray())


func test_deleting_removes_the_second_file_too() -> void:
	QuestState.save_file = _file
	QuestState.delete_save()
	assert_eq(_log.entries, PackedStringArray(), "nothing is there yet")
	_full_save().write_to(_file)
	for left: Array[String] in [[_file, _file + SaveGame.UNFINISHED], [_file + SaveGame.UNFINISHED]] as Array[Array]:
		for path: String in left:
			var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
			file.store_string("x")
			file.close()
		QuestState.delete_save()
		assert_false(QuestState.has_save())
		assert_false(FileAccess.file_exists(_file + SaveGame.UNFINISHED))
	assert_eq(_log.entries, PackedStringArray())


func test_nothing_is_written_without_a_file() -> void:
	watch_signals(QuestState)
	QuestState.start_level(Transform3D.IDENTITY)
	QuestState.begin_stage(3)
	assert_false(QuestState.has_save())
	assert_false(QuestState.prepare_saved_game())
	assert_signal_not_emitted(QuestState, "saving")
	QuestState.delete_save()
	assert_false(FileAccess.file_exists(_file))


func _expect_one_warning(title: String) -> void:
	assert_eq(_log.entries.size(), 1, "%s: %s" % [title, _log.entries])
	if not _log.entries.is_empty():
		assert_string_contains(_log.entries[0], "cannot save")
	_log.entries.clear()


## Everything that goes to the log as a warning or an error.
class Log:
	extends Logger

	var entries: PackedStringArray = []


	func _log_error(_function: String, _file: String, _line: int, code: String, rationale: String,
			_editor_notify: bool, _error_type: int, _backtraces: Array[ScriptBacktrace]) -> void:
		entries.append(code + rationale)


	func _log_message(message: String, error: bool) -> void:
		if error:
			entries.append(message)
