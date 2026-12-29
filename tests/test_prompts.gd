extends GutTest
## Criterion 6.2 of phase 6 for what the player reads during the game beside a thing, about her lamp and about what
## she carries: every prompt, hint and note is a key of texts/ with a text in both languages, it follows the
## language at once, and in English it has room as well.

const KEY: String = "(PROMPT|HINT|NOTE|COUNT)_[A-Z0-9_]+"
const CYRILLIC: String = "[\\x{0400}-\\x{04FF}]"
const FOLDERS: Array[String] = ["res://actors", "res://level", "res://player"]


class Texts:
	static func of(language: String, key: String) -> String:
		var texts: Translation = load("res://texts/%s.po" % language)
		return texts.get_plural_message(key, key, 1) if key.begins_with("COUNT_") else texts.get_message(key)

	static func is_key(text: String) -> bool:
		return find("^%s$" % KEY, text).size() == 1

	static func find(pattern: String, text: String) -> Array[RegExMatch]:
		return RegEx.create_from_string(pattern).search_all(text)

	## As from the menu or from the settings during the game.
	static func speak(language: String) -> void:
		Settings.language = language
		Settings.save()


class TestKeys:
	extends GutTest

	## Where each key and each text of a prompt was found.
	var _found: Dictionary[String, String] = {}

	func before_each() -> void:
		_found.clear()

	## In scenes the properties for prompts and hints, in scripts their usual values, and in both of them everything
	## that looks like such a key, for example in a constant or in a call of tr().
	func test_everything_that_the_level_can_show_is_a_key_with_two_texts() -> void:
		for path: String in _files_in(FOLDERS):
			if path.ends_with(".tscn"):
				var state: SceneState = (load(path) as PackedScene).get_state()
				for node: int in state.get_node_count():
					for property: int in state.get_node_property_count(node):
						if _is_for_a_text(state.get_node_property_name(node, property)):
							_note(state.get_node_property_value(node, property), path)
			else:
				var script: GDScript = load(path)
				for property: Dictionary in script.get_script_property_list():
					if _is_for_a_text(property["name"] as String):
						_note(script.get_property_default_value(property["name"] as StringName), path)
			for quoted: RegExMatch in Texts.find("\"(%s)\"" % KEY, FileAccess.get_file_as_string(path)):
				_note(quoted.get_string(1), path)
		assert_true(_found.has("PROMPT_BUY_RAG"), "in a scene")
		assert_true(_found.has("PROMPT_LIFT_HARPOON"), "a usual value of a script")
		assert_true(_found.has("PROMPT_TALK_ARMED"), "in a constant")
		assert_true(_found.has("PROMPT_NO_MATCHES"), "in a function")
		assert_true(_found.has("HINT_WIPE_GUN"), "a hint")
		assert_gt(_found.size(), 35)
		_check_found()

	## Also names of numbers, such as hint_shown_s: _note() takes only texts.
	func _is_for_a_text(property: String) -> bool:
		return property.contains("prompt") or property.contains("hint") or property.begins_with("offer_with")

	func _files_in(folders: Array[String]) -> PackedStringArray:
		var result: PackedStringArray = []
		for folder: String in folders:
			for file: String in DirAccess.get_files_at(folder):
				if file.get_extension() in ["gd", "tscn"]:
					result.append(folder.path_join(file))
			var inner: Array[String] = []
			for name_of_inner: String in DirAccess.get_directories_at(folder):
				inner.append(folder.path_join(name_of_inner))
			result.append_array(_files_in(inner))
		return result

	func _note(value: Variant, where: String) -> void:
		if value is String and value != "":
			_found[value] = where

	func _check_found() -> void:
		for key: String in _found:
			assert_true(Texts.is_key(key), "%s in %s is a key" % [key, _found[key]])
			for language: String in Settings.LANGUAGES:
				assert_ne(Texts.of(language, key), "", "%s of %s in %s" % [key, _found[key], language])
			assert_eq(Texts.find(CYRILLIC, Texts.of("en", key)).size(), 0, "%s in English" % key)
			assert_gt(Texts.find(CYRILLIC, Texts.of("uk", key)).size(), 0, "%s in Ukrainian" % key)


class TestLevel:
	extends LevelWalkTest

	func after_each() -> void:
		QuestState.start_level(Transform3D.IDENTITY)
		WaterSystem.set_state_immediately(WORKING)
		super()

	## Some things change their prompt with the story, and the harpoons and the people get theirs when the level begins.
	func test_every_thing_has_a_key_at_every_stage_and_after_each_choice() -> void:
		await wait_physics_frames(2)
		var seen: Dictionary[String, bool] = {}
		for stage: int in range(2, QuestState.LAST_STAGE + 1):
			_check_things("stage %d" % (stage - 1), seen)
			QuestState.begin_stage(stage)
			await wait_physics_frames(2)
		_check_things("stage %d" % QuestState.LAST_STAGE, seen)
		for choice: StringName in [QuestState.TRUTH, QuestState.SILENCE]:
			QuestState.start_level(Transform3D.IDENTITY)
			QuestState.begin_stage(QuestState.LAST_STAGE)
			QuestState.choose(choice)
			await wait_physics_frames(2)
			_check_things(choice, seen)
		for key: String in ["PROMPT_BELL_CABLE", "PROMPT_BELL_RING", "PROMPT_BELL_RUNG", "PROMPT_SLUICE_REST",
				"PROMPT_SLUICE_OPEN", "PROMPT_SLUICE_OPENED", "PROMPT_WHEEL_JAMMED", "PROMPT_TAKE_HARPOONS_3",
				"PROMPT_TALK", "PROMPT_DOOR_UNBOLT", "PROMPT_FERRY_CROSS"] as Array[String]:
			assert_true(seen.has(key), key)

	func _check_things(when: String, seen: Dictionary[String, bool]) -> void:
		var count: int = 0
		for node: Node in get_tree().get_nodes_in_group(Interactable.GROUP):
			var thing: Interactable = node as Interactable
			for key: String in [thing.prompt, thing.prompt_without_need] as Array[String]:
				if key.is_empty():
					continue
				count += 1
				seen[key] = true
				if not Texts.is_key(key) or Texts.of("en", key).is_empty() or Texts.of("uk", key).is_empty():
					fail_test("%s: %s has \"%s\"" % [when, thing.get_path(), key])
		assert_gt(count, 30, when)


class TestLanguage:
	extends PlayerTest

	const MAP_CRATE: PackedScene = preload("res://level/trade/map_crate.tscn")

	var _purse: PlayerPurse

	func before_each() -> void:
		add_block(Vector3.ZERO, Vector3(20.0, 0.5, 20.0))
		await start_at(Vector3.ZERO)
		_purse = player.get_node("Purse")
		_purse.pay(_purse.get_matches())

	func after_each() -> void:
		get_tree().paused = false
		Texts.speak(Settings.FIRST_LANGUAGE)
		Settings.reset()
		super()

	## Nobody writes the prompt during a pause, and that is when the language is chosen in the menu.
	func test_a_prompt_changes_with_the_language_also_during_a_pause(case: Array = use_parameters([
		[&"plain", 0, "E – Мапа", "E – Map"],
		[&"only_tells", 0, "Мапа", "Map"],
		[&"stuck", 0, "Мапа", "Map"],
		[&"needless", 0, "Мапа на цю воду вже є", "You already have a map for this water level"],
		[&"for_1", 1, "E – Мапа – 1 сірник", "E – Map – 1 match"],
		[&"for_3", 5, "E – Мапа – 3 сірники", "E – Map – 3 matches"],
		[&"for_3", 2, "Мапа – 3 сірники (є лише 2)", "Map – 3 matches (you only have 2)"],
		[&"for_3", 0, "Мапа – 3 сірники (немає жодного)", "Map – 3 matches (you have none)"],
	])) -> void:
		var thing: Interactable = Interactable.new()
		thing.position = Vector3(0.0, 1.5, -1.2)
		thing.prompt = "PROMPT_BUY_MAP"
		match case[0]:
			&"only_tells":
				thing.only_tells = true
			&"stuck":
				thing.say("PROMPT_BUY_MAP", true)
			&"needless":
				thing.prompt_without_need = "PROMPT_HAS_MAP"
				thing.gives = PlayerPurse.TRUE_MAP
				_purse.set_map(WaterSystem.get_state())
			&"for_1":
				thing.price = 1
			&"for_3":
				thing.price = 3
		add_child_autofree(thing)
		_purse.add_matches(case[1])
		await ticks(3)
		assert_eq(_prompt(), case[2])
		get_tree().paused = true
		Texts.speak("en")
		assert_eq(_prompt(), case[3], "at once")
		get_tree().paused = false
		await ticks(3)
		assert_eq(_prompt(), case[3], "and still when the game goes on")
		Texts.speak("uk")
		assert_eq(_prompt(), case[2], "and back")

	## The thing is gone since the last look, and the language changes before the next one.
	func test_the_language_can_change_when_the_thing_is_gone() -> void:
		var thing: Interactable = Interactable.new()
		thing.position = Vector3(0.0, 1.5, -1.2)
		thing.prompt = "PROMPT_TALK"
		add_child(thing)
		await ticks(3)
		assert_eq(_prompt(), "E – Поговорити")
		thing.free()
		Texts.speak("en")
		await ticks(3)
		assert_eq(_prompt(), "")

	func test_the_notes_change_with_the_language() -> void:
		var note: Label = _purse.get_node("Screen/Note")
		var weapons: PlayerWeapons = player.get_node("Camera/Weapons")
		_purse.add_matches(BALANCE.map_price_matches + 2)
		var crate: Interactable = MAP_CRATE.instantiate()
		crate.position = Vector3(0.0, 0.0, -1.3)
		crate.rotation.y = PI
		add_child_autofree(crate)
		player.turn_to(0.0, -0.55)
		await ticks(3)
		await tap(KEY_E)
		assert_true(note.visible)
		_assert_in_both(note, "Сірники: 2\nM – скласти", "Matches: 2\nM – fold the map")
		await tap(KEY_M)
		_assert_in_both(note, "Сірники: 2\nM – мапа", "Matches: 2\nM – map")
		_purse.set_map(WaterSystem.get_state(), PlayerPurse.FREE_MAP)
		(player.get_node("Map") as PlayerMap).turned.emit(false)
		await tap(KEY_M)
		_assert_in_both(note, "Сірники: 2\nM – мапа Юрчика", "Matches: 2\nM – Yurchyk’s map")
		await tap(KEY_M)
		await tap(KEY_M)
		player.turn_to(PI)
		_purse.add_rags(2)
		weapons.set_damp(true)
		await tap(KEY_Q)
		await ticks(30)
		_assert_in_both(note, "E – протерти рушницю", "E – wipe the gun dry")
		await tap(KEY_E)
		_assert_in_both(note, "Ганчірки: 1", "Rags: 1")

	func test_the_hints_of_the_lamp_change_with_the_language() -> void:
		var lamp: PlayerLamp = player.get_node("Camera/Lamp")
		var hint: Label = lamp.get_node("Hints/Hint")
		assert_true(await until(func() -> bool: return hint.visible, 10.0), "she stands in the dark")
		_assert_in_both(hint, "F – лампа", "F – lamp")
		lamp.set_charge_s(BALANCE.lamp_dims_below_s * 0.5)
		await tap(KEY_F)
		assert_true(hint.visible)
		_assert_in_both(hint, "R – крутити ручку (тримати)", "R – turn the crank (hold)")

	func test_the_numbers_of_the_matches_in_english() -> void:
		Texts.speak("en")
		var words: Dictionary[int, String] = {
			0: "0 matches", 1: "1 match", 2: "2 matches", 5: "5 matches", 11: "11 matches", 21: "21 matches",
		}
		for count: int in words:
			assert_eq(PlayerPurse.name_matches(count), words[count])

	func _assert_in_both(label: Label, ukrainian: String, english: String) -> void:
		assert_eq(label.text, ukrainian)
		get_tree().paused = true
		Texts.speak("en")
		assert_eq(label.text, english, "at once")
		Texts.speak("uk")
		assert_eq(label.text, ukrainian, "and back")
		get_tree().paused = false

	func _prompt() -> String:
		var label: Label = player.get_node("Screen/Reach")
		return label.text if label.visible else ""


## As test_screen_texts.gd has it with the longest Ukrainian texts, here with all of them in English.
class TestRoom:
	extends GutTest

	const PLAYER: PackedScene = preload("res://player/player.tscn")
	const BALANCE: Balance = preload("res://data/balance.tres")
	const WINDOWS: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1600)]
	## So far from the edge of the screen every letter stays.
	const EDGE: float = 8.0
	## Whoever cannot pay reads the longest prompt.
	const GOODS: Array[String] = ["PROMPT_BUY_MAP", "PROMPT_BUY_RAG"]
	const HINTS: Array[String] = ["HINT_LAMP", "HINT_CRANK"]
	const NOTES: Array[String] = ["HINT_FOLD_MAP", "HINT_NEXT_MAP", "HINT_MAP", "HINT_WIPE_GUN"]

	var _player: Player
	var _usual_size: Vector2i

	func before_each() -> void:
		_usual_size = get_window().size
		_player = add_child_autofree(PLAYER.instantiate())
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		_player.process_mode = Node.PROCESS_MODE_DISABLED

	func after_each() -> void:
		VoicePlayer.break_off()
		VoicePlayer.offer_skip(false)
		Texts.speak(Settings.FIRST_LANGUAGE)
		Settings.reset()
		get_window().size = _usual_size

	func test_the_longest_texts_with_the_longest_key_have_room_in_the_largest_size() -> void:
		Settings.text_scale = Settings.TEXT_SCALES.max()
		Texts.speak("en")
		var key: String = _longest(_names_of_keys(), _label("Screen/Reach"))
		assert_eq(key, "middle mouse button")
		var reach: Label = _label("Screen/Reach")
		var lamp: Label = _label("Camera/Lamp/Hints/Hint")
		var note: Label = _label("Purse/Screen/Note")
		reach.text = _longest(_prompts(key), reach)
		lamp.text = _longest(_with_key(HINTS, key), lamp)
		var lines: String = "%s\n%s\n" % [tr("NOTE_MATCHES") % 12, tr("NOTE_RAGS") % 3]
		gut.p("%s | %s" % [reach.text, lamp.text])
		for screen: Vector2i in WINDOWS:
			get_window().size = screen
			VoicePlayer.break_off()
			VoicePlayer.play(_longest_line(), _player, 0.0, true)
			VoicePlayer.offer_skip(true)
			VoicePlayer.ask(PackedStringArray(["White", "Orange", "Blue"]))
			for hint: String in _with_key(NOTES, key):
				note.text = lines + hint
				for label: Label in [reach, lamp, note] as Array[Label]:
					label.visible = true
				await wait_process_frames(3)
				assert_lte(note.get_line_count(), 4, "two rows for \"%s\"" % hint)
				assert_eq(note.get_visible_line_count(), note.get_line_count())
				_check_places("%s in %s" % [hint, screen])

	func _check_places(what: String) -> void:
		var screen: Rect2 = get_viewport().get_visible_rect()
		var places: Dictionary[String, Rect2] = {
			"subtitle": (VoicePlayer.get_node("Parts/Subtitle") as Control).get_global_rect(),
			"answers": (VoicePlayer.get_node("Parts/Answers") as Control).get_global_rect(),
		}
		for path: String in ["Screen/Reach", "Camera/Lamp/Hints/Hint", "Purse/Screen/Note"] as Array[String]:
			places[path] = _label(path).get_global_rect()
		var names: Array[String] = places.keys()
		for index: int in names.size():
			var place: Rect2 = places[names[index]]
			assert_true(place.has_area(), names[index])
			assert_true(screen.grow(-EDGE).encloses(place), "%s: %s %s on %s" % [what, names[index], place, screen])
			for other: String in names.slice(index + 1):
				assert_false(place.intersects(places[other]), "%s: %s %s and %s %s" % [what, names[index], place, other, places[other]])

	func _label(path: String) -> Label:
		return _player.get_node(path)

	## Every prompt as PlayerReach writes it, also those that in the game stand without a key.
	func _prompts(key: String) -> Array[String]:
		var result: Array[String] = []
		for quoted: RegExMatch in Texts.find("msgid \"(PROMPT_.*)\"", FileAccess.get_file_as_string("res://texts/en.po")):
			result.append("%s – %s" % [key, tr(quoted.get_string(1))])
		assert_gt(result.size(), 30)
		var price: String = PlayerPurse.name_matches(maxi(BALANCE.map_price_matches, BALANCE.rag_price_matches))
		for good: String in GOODS:
			result.append("%s – %s – %s" % [key, tr(good), price])
			result.append("%s – %s %s" % [tr(good), price, tr("PROMPT_TOO_FEW_MATCHES") % 2])
		return result

	func _with_key(hints: Array[String], key: String) -> Array[String]:
		var result: Array[String] = []
		for hint: String in hints:
			result.append(tr(hint) % key)
		return result

	func _names_of_keys() -> Array[String]:
		var result: Array[String] = []
		for button: MouseButton in Settings.MOUSE_NAMES:
			result.append(tr(Settings.MOUSE_NAMES[button]))
		for code: Key in Settings.KEY_NAMES:
			result.append(tr(Settings.KEY_NAMES[code]))
		return result

	func _longest_line() -> StringName:
		var ids: Array[StringName] = Lines.get_ids()
		var longest: StringName = ids[0]
		for id: StringName in ids:
			if Lines.find(id).text.length() > Lines.find(longest).text.length():
				longest = id
		return longest

	func _longest(texts: Array[String], label: Label) -> String:
		var font: Font = label.get_theme_font(&"font")
		var longest: String = ""
		for text: String in texts:
			if font.get_string_size(text).x > font.get_string_size(longest).x:
				longest = text
		return longest
