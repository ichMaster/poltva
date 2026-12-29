extends GutTest
## Criterion 4.7: every key can be remapped, subtitles can be turned off, and both survive a
## restart. Criterion 6.3: so does the language. Besides that, what a broken file does, the names of the
## keys, and the volumes.
## Keys and mouse buttons are real events. GUT lets a test fail for every error in the log, so
## these tests also show that a broken file is no reason for one.

const ACTIONS: Array[StringName] = [
	&"move_forward", &"move_back", &"move_left", &"move_right", &"run", &"crouch", &"interact",
	&"lamp", &"crank", &"shoot", &"strike", &"holster", &"map", &"answer_1", &"answer_2", &"answer_3",
	&"volume_down", &"volume_up", &"music_down", &"music_up", &"voice_down", &"voice_up",
	&"brightness_down", &"brightness_up", &"mouse_slower", &"mouse_faster",
	&"sound_switch", &"fullscreen_switch", &"subtitles_switch", &"captions_switch", &"key_list",
]
## The keys of the project in the order of ACTIONS, written down once more on purpose.
const USUAL_NAMES: PackedStringArray = [
	"W", "S", "A", "D", "Shift", "C", "E", "F", "R", "ліва кнопка миші", "права кнопка миші",
	"Q", "M", "1", "2", "3",
	"мінус", "=", "[", "]", "крапка з комою", "апостроф", "9", "0", "кома", "крапка", "N", "U", "T", "Y", "Tab",
]
const USUAL_ENGLISH_NAMES: PackedStringArray = [
	"W", "S", "A", "D", "Shift", "C", "E", "F", "R", "left mouse button", "right mouse button",
	"Q", "M", "1", "2", "3",
	"minus", "=", "[", "]", "semicolon", "apostrophe", "9", "0", "comma", "full stop", "N", "U", "T", "Y", "Tab",
]
## Their places on the keyboard, and those of the mouse buttons as 0.
const USUAL_KEYS: Array[Key] = [
	KEY_W, KEY_S, KEY_A, KEY_D, KEY_SHIFT, KEY_C, KEY_E, KEY_F, KEY_R, KEY_NONE, KEY_NONE,
	KEY_Q, KEY_M, KEY_1, KEY_2, KEY_3,
	KEY_MINUS, KEY_EQUAL, KEY_BRACKETLEFT, KEY_BRACKETRIGHT, KEY_SEMICOLON, KEY_APOSTROPHE, KEY_9, KEY_0,
	KEY_COMMA, KEY_PERIOD, KEY_N, KEY_U, KEY_T, KEY_Y, KEY_TAB,
]
## As many other keys, all of them free at the start.
const OTHER_KEYS: Array[Key] = [
	KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_CTRL, KEY_ALT, KEY_SPACE, KEY_L, KEY_ENTER,
	KEY_KP_0, KEY_KP_ENTER, KEY_SLASH, KEY_QUOTELEFT, KEY_F5, KEY_BACKSPACE, KEY_META,
	KEY_KP_SUBTRACT, KEY_KP_ADD, KEY_KP_1, KEY_KP_2, KEY_KP_3, KEY_KP_4, KEY_KP_5, KEY_KP_6, KEY_KP_7,
	KEY_KP_8, KEY_PAGEUP, KEY_PAGEDOWN, KEY_HOME, KEY_END, KEY_F6,
]
const BUSES: Array[StringName] = [
	&"Master", &"Ears", &"World", &"Own", &"Voice", &"EchoTunnel", &"EchoSmall", &"EchoHall", &"EchoBellRoom",
	&"EchoPassage", &"EchoSluice", &"EchoWalkway",
	&"EchoWayBack", &"Music",
]
## Every volume slider of the menu and the buses that it turns down. The others lie below these.
const VOLUMES: Dictionary[StringName, Array] = {
	&"volume_master": [&"Master"], &"volume_voice": [&"Voice"], &"volume_effects": [&"World", &"Own"],
	&"volume_music": [&"Music"],
}
## What a volume makes of the loudness of its buses: half the way is a quarter of the pressure.
const QUIETER_DB: Dictionary[float, float] = {0.25: -24.08, 0.5: -12.04, 1.0: 0.0}
## What a second process of the game does: it reads the file and says what it finds.
const SECOND_START: String = """extends SceneTree
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var settings: Node = root.get_node("Settings")
	var before: String = settings.key_name(&"lamp")
	settings.file = OS.get_cmdline_user_args()[0]
	settings.load_file()
	var said: PackedStringArray = [before, settings.key_name(&"lamp"), str(settings.subtitles_on), str(settings.text_scale)]
	for key: Key in [KEY_F, KEY_L] as Array[Key]:
		var event: InputEventKey = InputEventKey.new()
		event.physical_keycode = key
		event.pressed = true
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		said.append(str(Input.is_action_pressed(&"lamp")))
	print("FOUND ", " ".join(said))
	quit()
"""
## The same for the language, on a system that speaks the one that follows the file.
const START_ON_A_SYSTEM: String = """extends SceneTree
func _initialize() -> void:
	_run.call_deferred()
func _run() -> void:
	var settings: Node = root.get_node("Settings")
	settings.file = OS.get_cmdline_user_args()[0]
	settings.load_file("saved" in OS.get_cmdline_user_args())
	print("SYSTEM ", OS.get_locale_language(), " GAME ", settings.language, " ", TranslationServer.get_locale(), " ", settings.key_name(&"shoot"))
	quit()
"""
const UKRAINIAN_START: String = "GAME uk uk ліва кнопка миші"
const ENGLISH_START: String = "GAME en en left mouse button"

var _file: String = ScratchFiles.path_of("settings.cfg")


func before_each() -> void:
	Settings.reset()
	Settings.file = _file


func after_each() -> void:
	Settings.file = ""
	Settings.language = Settings.FIRST_LANGUAGE
	Settings.reset()
	Settings._window = get_window()
	if FileAccess.file_exists(_file):
		DirAccess.remove_absolute(_file)


# The keys


func test_the_menu_offers_every_action_except_the_pause() -> void:
	assert_eq(Settings.ACTIONS, ACTIONS)
	var in_project: Array[StringName] = []
	for action: StringName in InputMap.get_actions():
		if ProjectSettings.has_setting("input/" + action) and not String(action).begins_with("ui_"):
			in_project.append(action)
	in_project.erase(&"pause")
	for action: StringName in in_project:
		assert_has(ACTIONS, action, "it can be given another key")
	assert_eq(in_project.size(), ACTIONS.size())


func test_every_action_gets_another_key_and_keeps_it_after_a_restart() -> void:
	for index: int in ACTIONS.size():
		assert_true(_moves(ACTIONS[index], _usual_event(index)), "%s at first" % ACTIONS[index])
		Settings.set_key(ACTIONS[index], _key(OTHER_KEYS[index]))
	Settings.save()
	_assert_all_have_other_keys("at once")
	Settings.reset()
	for index: int in ACTIONS.size():
		assert_true(_moves(ACTIONS[index], _usual_event(index)), "%s after the reset" % ACTIONS[index])
		assert_false(_moves(ACTIONS[index], _key(OTHER_KEYS[index])), "%s after the reset" % ACTIONS[index])
	Settings.load_file()
	_assert_all_have_other_keys("loaded")


func test_every_action_can_have_every_mouse_button() -> void:
	for action: StringName in ACTIONS:
		for button: MouseButton in [MOUSE_BUTTON_LEFT, MOUSE_BUTTON_RIGHT, MOUSE_BUTTON_MIDDLE, MOUSE_BUTTON_XBUTTON1, MOUSE_BUTTON_XBUTTON2]:
			Settings.reset()
			Settings.set_key(action, _mouse(button))
			Settings.save()
			Settings.reset()
			Settings.load_file()
			assert_true(_moves(action, _mouse(button)), "%s with button %d" % [action, button])


func test_two_actions_swap_their_keys() -> void:
	Settings.set_key(&"lamp", _key(KEY_E))
	assert_eq([Settings.key_name(&"lamp"), Settings.key_name(&"interact")], ["E", "F"])
	assert_true(_moves(&"lamp", _key(KEY_E)))
	assert_false(_moves(&"interact", _key(KEY_E)), "one key does one thing")
	assert_true(_moves(&"interact", _key(KEY_F)))
	Settings.set_key(&"interact", _mouse(MOUSE_BUTTON_LEFT))
	assert_eq([Settings.key_name(&"interact"), Settings.key_name(&"shoot")], ["ліва кнопка миші", "F"])
	Settings.set_key(&"interact", _mouse(MOUSE_BUTTON_LEFT))
	assert_eq([Settings.key_name(&"interact"), Settings.key_name(&"shoot")], ["ліва кнопка миші", "F"], "its own key again")


## A swap in a circle: each of the three gets the key of the next one.
func test_swapped_keys_survive_a_restart() -> void:
	Settings.set_key(&"lamp", _key(KEY_R))
	Settings.set_key(&"crank", _key(KEY_Q))
	var names: Array[String] = [Settings.key_name(&"lamp"), Settings.key_name(&"crank"), Settings.key_name(&"holster")]
	assert_eq(names, ["R", "Q", "F"] as Array[String])
	Settings.save()
	Settings.reset()
	Settings.load_file()
	assert_eq([Settings.key_name(&"lamp"), Settings.key_name(&"crank"), Settings.key_name(&"holster")], names)


## The place on the keyboard counts, so nothing changes with the language.
func test_a_key_pressed_with_a_ukrainian_layout_is_known_by_its_place() -> void:
	var typed: InputEventKey = _key(KEY_K)
	typed.keycode = KEY_NONE
	typed.unicode = "л".unicode_at(0)
	typed.shift_pressed = true
	Settings.set_key(&"map", typed)
	assert_eq(Settings.key_name(&"map"), "K")
	assert_true(_moves(&"map", _key(KEY_K)), "without Shift too")


func test_some_keys_are_not_for_the_player() -> void:
	var wheel: Array[MouseButton] = [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN, MOUSE_BUTTON_WHEEL_LEFT, MOUSE_BUTTON_WHEEL_RIGHT]
	var refused: Array[InputEvent] = [_key(KEY_ESCAPE), _key(KEY_F1), _key(KEY_F2), _key(KEY_F3), _key(KEY_F4),
			_key(KEY_NONE), _key(KEY_UNKNOWN), InputEventMouseMotion.new(), InputEventJoypadButton.new()]
	for button: MouseButton in wheel:
		refused.append(_mouse(button))
	for event: InputEvent in refused:
		assert_false(Settings.can_be_key(event), str(event))
		Settings.set_key(&"interact", event)
		assert_eq(Settings.key_name(&"interact"), "E", str(event))
	assert_true(_moves(&"pause", _key(KEY_ESCAPE)))
	Settings.set_key(&"pause", _key(KEY_P))
	assert_false(_moves(&"pause", _key(KEY_P)), "Esc opens the pause menu, always")


## The key that is being swapped is down at that moment, and its release belongs to the other
## action already.
func test_no_action_goes_on_for_ever_after_a_swap() -> void:
	_send(_key(KEY_W), true)
	assert_true(Input.is_action_pressed(&"move_forward"))
	Settings.set_key(&"interact", _key(KEY_W))
	_send(_key(KEY_W), false)
	assert_false(Input.is_action_pressed(&"move_forward"))
	assert_false(Input.is_action_pressed(&"interact"))


func test_whoever_shows_a_key_hears_of_the_change() -> void:
	watch_signals(Settings)
	Settings.set_key(&"interact", _key(KEY_G))
	assert_signal_emit_count(Settings, "changed", 1)
	Settings.save()
	assert_signal_emit_count(Settings, "changed", 2)
	Settings.reset()
	assert_signal_emit_count(Settings, "changed", 3)
	Settings.load_file()
	assert_signal_emit_count(Settings, "changed", 4)


# The names of the keys


func test_the_usual_keys_by_name() -> void:
	assert_eq([USUAL_NAMES.size(), USUAL_KEYS.size(), OTHER_KEYS.size()], [ACTIONS.size(), ACTIONS.size(), ACTIONS.size()])
	for index: int in ACTIONS.size():
		assert_eq(Settings.key_name(ACTIONS[index]), USUAL_NAMES[index], ACTIONS[index])
	assert_eq(Settings.key_name(&"pause"), "Esc")


func test_names_are_what_a_ukrainian_player_reads() -> void:
	var names: Dictionary[Key, String] = {
		KEY_SPACE: "Пробіл", KEY_UP: "↑", KEY_DOWN: "↓", KEY_LEFT: "←", KEY_RIGHT: "→", KEY_CTRL: "Ctrl",
		KEY_ALT: "Option", KEY_META: "Command", KEY_TAB: "Tab", KEY_ENTER: "Enter", KEY_KP_5: "Num 5",
		KEY_COMMA: "кома", KEY_F5: "F5", KEY_G: "G", KEY_BRACKETLEFT: "[",
	}
	for key: Key in names:
		Settings.set_key(&"interact", _key(key))
		assert_eq(Settings.key_name(&"interact"), names[key])


func test_names_are_what_an_english_player_reads() -> void:
	_speak("en")
	var names: Dictionary[Key, String] = {
		KEY_SPACE: "Space", KEY_UP: "↑", KEY_CTRL: "Ctrl", KEY_ALT: "Option", KEY_META: "Command", KEY_TAB: "Tab",
		KEY_KP_5: "Num 5", KEY_COMMA: "comma", KEY_PERIOD: "full stop", KEY_MINUS: "minus", KEY_F5: "F5", KEY_G: "G",
	}
	for key: Key in names:
		Settings.set_key(&"interact", _key(key))
		assert_eq(Settings.key_name(&"interact"), names[key])
	for button: MouseButton in Settings.MOUSE_NAMES:
		assert_string_contains(Settings.name_of(_mouse(button)), "mouse button")


## Whoever shows a key asks for its name when "changed" comes, and must not get the old one.
func test_the_names_change_with_the_language() -> void:
	var heard: Array[String] = []
	var listen: Callable = func() -> void: heard.append(Settings.key_name(&"shoot"))
	assert_eq(Settings.key_name(&"shoot"), "ліва кнопка миші")
	Settings.changed.connect(listen)
	_speak("en")
	for index: int in ACTIONS.size():
		assert_eq(Settings.key_name(ACTIONS[index]), USUAL_ENGLISH_NAMES[index], ACTIONS[index])
	Settings.language = "uk"
	Settings.apply()
	Settings.changed.disconnect(listen)
	assert_eq(heard, ["left mouse button", "ліва кнопка миші"] as Array[String], "after save() and after apply()")
	for index: int in ACTIONS.size():
		assert_eq(Settings.key_name(ACTIONS[index]), USUAL_NAMES[index], ACTIONS[index])


## Hints are written "E – Взяти", so a key without a name would be a riddle.
func test_every_key_that_can_be_chosen_has_a_name_of_its_own(language: String = use_parameters(["uk", "en"])) -> void:
	_speak(language)
	var ukrainian: RegEx = RegEx.create_from_string("[а-яіїєґ]")
	var names: Dictionary[String, Key] = {}
	var codes: Array = range(32, 256) + range(KEY_ESCAPE, KEY_KP_9 + 1)
	for code: int in codes:
		if not Settings.can_be_key(_key(code as Key)):
			continue
		var name: String = Settings.name_of(_key(code as Key))
		assert_ne(name.strip_edges(), "", "key %d" % code)
		assert_false(name.begins_with("KEY_"), "\"%s\" is not translated" % name)
		if language == "en":
			assert_null(ukrainian.search(name.to_lower()), name)
		assert_false(names.has(name), "\"%s\" is key %d and %d" % [name, code, names.get(name, 0)])
		names[name] = code as Key
	assert_gt(names.size(), 100)


# Everything else that can be set


func test_values_survive_a_restart() -> void:
	var values: Dictionary[StringName, Variant] = {
		&"mouse_sensitivity": 1.7, &"invert_y": true, &"run_press": Settings.Press.TOGGLE,
		&"crouch_press": Settings.Press.HOLD, &"volume_master": 0.35, &"volume_voice": 0.0,
		&"volume_effects": 0.7, &"volume_music": 0.45, &"captions_on": true, &"subtitles_on": false, &"text_scale": 1.25, &"fullscreen": true,
		&"brightness": 1.15, &"head_bob": false, &"language": "en",
	}
	assert_eq(values.size(), Settings.VALUES.size(), "all of them")
	var usual: Dictionary[StringName, Variant] = {}
	for value: StringName in values:
		usual[value] = Settings.get(value)
		assert_ne(usual[value], values[value], value)
		Settings.set(value, values[value])
	Settings.save()
	Settings.reset()
	assert_eq(Settings.language, "en", "only the language stays, see below")
	Settings.language = usual[&"language"]
	for value: StringName in values:
		assert_eq(Settings.get(value), usual[value], "%s after the reset" % value)
	Settings.load_file()
	for value: StringName in values:
		assert_eq(Settings.get(value), values[value], "%s loaded" % value)


## What the sliders of the menu can reach must not be refused afterwards.
func test_the_ends_of_every_range_survive_a_restart() -> void:
	for value: StringName in Settings.RANGES:
		for end: float in [Settings.RANGES[value][0], Settings.RANGES[value][1]] as Array[float]:
			Settings.set(value, end)
			Settings.save()
			Settings.reset()
			Settings.load_file()
			assert_eq(Settings.get(value), end, value)


## Two processes, as when the player quits the game and starts it again.
func test_the_next_start_of_the_game_finds_the_settings() -> void:
	Settings.set_key(&"lamp", _key(KEY_L))
	Settings.subtitles_on = false
	Settings.text_scale = 1.5
	Settings.save()
	assert_string_contains(_start_again(SECOND_START, [_file]), "FOUND F L false 1.5 false true")


func test_without_a_file_nothing_is_written() -> void:
	Settings.file = ""
	Settings.subtitles_on = false
	Settings.save()
	assert_false(FileAccess.file_exists(_file))
	Settings.load_file()
	assert_true(Settings.subtitles_on, "nothing to read either")


# The language


func test_every_language_has_its_name_and_its_texts() -> void:
	assert_eq(Settings.LANGUAGES, ["uk", "en"] as Array[String])
	assert_eq(Settings.LANGUAGE_NAMES, {"uk": "Українська", "en": "English"} as Dictionary[String, String])
	for language: String in Settings.LANGUAGES:
		assert_has(TranslationServer.get_loaded_locales(), language)


func test_a_system_gets_its_own_language_or_english() -> void:
	var languages: Dictionary[String, String] = {
		"uk": "uk", "en": "en", "de": "en", "pl": "en", "ru": "en", "be": "en", "zh": "en", "": "en",
	}
	for system: String in languages:
		assert_eq(Settings.language_for(system), languages[system], "a system that speaks \"%s\"" % system)


## The app itself, each time as a new process, on systems that speak different languages.
func test_the_first_start_speaks_the_language_of_the_system() -> void:
	for system: String in ["uk-UA", "uk", "en-US", "pl-PL"]:
		var start: String = UKRAINIAN_START if system.begins_with("uk") else ENGLISH_START
		assert_string_contains(_start_on(system), "SYSTEM %s %s" % [system.left(2), start])
		assert_string_contains(_start_on("en-US" if system.begins_with("uk") else "uk-UA"), start, "it is kept from then on")
		DirAccess.remove_absolute(_file)


## Version 1.0.0 wrote no file before a setting was changed. Whoever has played it goes on in Ukrainian.
func test_somebody_with_a_saved_game_and_no_file_goes_on_in_ukrainian() -> void:
	var said: String = _start_on("en-US", "saved")
	assert_string_contains(said, "SYSTEM en " + UKRAINIAN_START)
	assert_string_contains(_start_on("en-US"), "SYSTEM en " + UKRAINIAN_START, "also after that")


## The argument --english is for one run.
func test_a_language_for_now_does_not_get_into_the_file() -> void:
	Settings.speak_for_now("en")
	assert_eq([Settings.language, TranslationServer.get_locale()], ["en", "en"])
	Settings.brightness = 1.2
	Settings.save()
	assert_eq(Settings.language, "en", "it goes on")
	assert_string_contains(FileAccess.get_file_as_string(_file), "language=\"uk\"")
	assert_string_contains(FileAccess.get_file_as_string(_file), "brightness=1.2")
	# What the player chooses counts, also if it is the same language in the end.
	_speak("uk")
	_speak("en")
	assert_string_contains(FileAccess.get_file_as_string(_file), "language=\"en\"")
	Settings.load_file()
	assert_eq(Settings.language, "en")


## Whatever the system speaks.
func test_the_language_that_was_chosen_survives_a_restart() -> void:
	_speak("en")
	assert_string_contains(FileAccess.get_file_as_string(_file), "language=\"en\"")
	assert_string_contains(_start_on("uk-UA"), "SYSTEM uk " + ENGLISH_START)
	_speak("uk")
	assert_string_contains(_start_on("en-US"), "SYSTEM en " + UKRAINIAN_START)


## That of version 1.0.0 has everything else.
func test_a_file_without_a_language_is_ukrainian() -> void:
	Settings.subtitles_on = false
	Settings.save()
	var lines: PackedStringArray = FileAccess.get_file_as_string(_file).split("\n")
	var old_lines: Array = Array(lines).filter(func(line: String) -> bool: return not line.begins_with("language="))
	assert_eq(old_lines.size(), lines.size() - 1)
	_write("\n".join(old_lines).to_utf8_buffer())
	assert_string_contains(_start_on("en-US"), "SYSTEM en " + UKRAINIAN_START)
	Settings.language = "en"
	Settings.load_file()
	assert_eq([Settings.language, Settings.subtitles_on], ["uk", false])


func test_a_language_that_the_game_does_not_know_is_ignored() -> void:
	for wrong: String in ["\"fr\"", "\"EN\"", "\"\"", "\"en uk\"", "\"english\"", "\"0\"", "en", "1", "true", "null", "[\"en\"]", "&\"en\""]:
		_write(("[values]\nlanguage=%s\nsubtitles_on=false\n" % wrong).to_utf8_buffer())
		Settings.load_file()
		assert_eq([Settings.language, TranslationServer.get_locale()], ["uk", "uk"], wrong)
		assert_eq(Settings.key_name(&"shoot"), "ліва кнопка миші", wrong)
		assert_false(Settings.subtitles_on, "the line after %s counts" % wrong)


## Whoever resets everything can go on reading.
func test_the_reset_leaves_the_language() -> void:
	_speak("en")
	Settings.brightness = 1.2
	Settings.set_key(&"interact", _key(KEY_COMMA))
	Settings.reset()
	Settings.save()
	assert_eq([Settings.language, TranslationServer.get_locale(), Settings.brightness], ["en", "en", 1.0])
	for index: int in ACTIONS.size():
		assert_eq(Settings.key_name(ACTIONS[index]), USUAL_ENGLISH_NAMES[index], ACTIONS[index])
	Settings.load_file()
	_assert_usual("the file after the reset", "en")


## They have no file, and what they check must not depend on the Mac on which they run.
func test_tests_and_tools_speak_ukrainian() -> void:
	Settings.file = ""
	Settings.language = "en"
	Settings.load_file()
	_assert_usual("no file", "uk", "")


# Broken files


func test_a_missing_file_leaves_the_usual_values() -> void:
	Settings.subtitles_on = false
	Settings.set_key(&"interact", _key(KEY_G))
	Settings.load_file()
	_assert_usual("missing", "uk" if OS.get_locale_language() == "uk" else "en")


func test_nonsense_leaves_the_usual_values() -> void:
	var texts: PackedStringArray = [
		"", "\n\n", "{\"subtitles_on\": false}", "[values", "[values]\nsubtitles_on", "[values]\nsubtitles_on=",
		"[values]\nsubtitles_on=0", "[values]\nsubtitles_on=\"false\"", "[other]\nsubtitles_on=false",
		"[values]\nsubtitles_on=null", "[values]\ntext_scale=1.3", "[values]\ntext_scale=\"1.5\"",
		"[values]\ntext_scale=true", "[values]\nvolume_master=-0.5", "[values]\nvolume_master=1.5",
		"[values]\nvolume_master=nan", "[values]\nvolume_master=inf", "[values]\nvolume_master=1e999",
		"[values]\nmouse_sensitivity=0", "[values]\nmouse_sensitivity=99999999999999999999999999",
		"[values]\nbrightness=0", "[values]\nbrightness=[1.2]", "[values]\nrun_press=2", "[values]\nrun_press=0.5",
		"[values]\ncrouch_press=-1", "[values]\ncrouch_press=true", "[values]\nfile=\"elsewhere\"",
		"[values]\nscript=0", "[keys]\ninteract=71", "[keys]\ninteract=\"key\"", "[keys]\ninteract=\"key 0\"",
		"[keys]\ninteract=\"key 4194305\"", "[keys]\ninteract=\"key 4194332\"", "[keys]\ninteract=\"key 999999999\"",
		"[keys]\ninteract=\"key 4194400\"", "[keys]\ninteract=\"key 71 72\"", "[keys]\ninteract=\"mouse 4\"",
		"[keys]\ninteract=\"mouse 77\"", "[keys]\ninteract=\"pad 1\"", "[keys]\npause=\"key 71\"",
		"[values]\nlanguage=\"fr\"", "[values]\nlanguage=en", "[keys]\nlanguage=\"en\"", "[language]\nlanguage=\"en\"",
		"[keys]\nui_accept=\"key 71\"", "[keys]\ninteract=\"key 71", "[keys]\ninteract=\"ключ 71\"",
	]
	for text: String in texts:
		Settings.language = "en"
		_write((text + "\n").to_utf8_buffer())
		Settings.load_file()
		_assert_usual(text)


func test_bytes_that_are_no_text_leave_the_usual_values() -> void:
	var bytes: PackedByteArray = PackedByteArray()
	for index: int in 2000:
		bytes.append((index * 7919 + index / 3) % 256)
	_write(bytes)
	Settings.load_file()
	_assert_usual("noise")
	assert_true("\n".to_ascii_buffer()[0] in bytes, "with ends of lines")
	_write(PackedByteArray([0xff, 0xfe, 0x00, 0xd8, 0x0a, 0xc3, 0x28]))
	Settings.load_file()
	_assert_usual("no letters")


## Wherever the file breaks off, each value is either the one that was set or the usual one.
func test_a_file_that_was_cut_off_gives_what_is_left_of_it() -> void:
	Settings.subtitles_on = false
	Settings.brightness = 1.25
	Settings.set_key(&"answer_3", _key(KEY_G))
	Settings.save()
	var whole: PackedByteArray = FileAccess.get_file_as_bytes(_file)
	var seen: Dictionary[String, bool] = {}
	for length: int in range(0, whole.size() + 1, 3) + [whole.size()]:
		_write(whole.slice(0, length))
		Settings.load_file()
		assert_true(Settings.brightness in [1.0, 1.25], "%d bytes: %s" % [length, Settings.brightness])
		assert_true(Settings.key_name(&"answer_3") in ["3", "G"], "%d bytes" % length)
		assert_eq(Settings.key_name(&"interact"), "E")
		seen["%s %s" % [Settings.subtitles_on, Settings.key_name(&"answer_3")]] = true
	assert_eq(seen.keys(), ["true 3", "false 3", "false G"])


func test_one_mistake_does_not_spoil_the_rest() -> void:
	_write("[values]\nvolume_voice=2.0\nsubtitles_on=false\nnew_in_version_9=true\n[keys]\nlamp=\"key 1\"\nmap=\"key 78\"\n".to_utf8_buffer())
	Settings.load_file()
	assert_eq(Settings.volume_voice, 1.0)
	assert_false(Settings.subtitles_on)
	assert_eq(Settings.key_name(&"lamp"), "F")
	assert_eq(Settings.key_name(&"map"), "N")


## ConfigFile alone would make such an object and run the script in it.
func test_a_file_cannot_bring_a_script_along() -> void:
	var trap: String = "Object(GDScript,\"script/source\":\"extends RefCounted\nfunc _init():\n\tInputMap.erase_action(&\\\"map\\\")\n\")"
	_write(("[values]\nsubtitles_on=%s\nhead_bob=Resource(\"res://default_bus_layout.tres\")\nbrightness=1.2\n" % trap).to_utf8_buffer())
	Settings.load_file()
	assert_true(Settings.subtitles_on)
	assert_true(Settings.head_bob)
	assert_eq(Settings.brightness, 1.2, "the line after it counts")
	assert_true(InputMap.has_action(&"map"))


func test_two_actions_never_share_a_key_whatever_the_file_says() -> void:
	_write("[keys]\nlamp=\"key 71\"\nmap=\"key 71\"\ncrank=\"key 69\"\n".to_utf8_buffer())
	Settings.load_file()
	var names: Dictionary[String, StringName] = {}
	for action: StringName in ACTIONS:
		var name: String = Settings.key_name(action)
		assert_ne(name, "", action)
		assert_false(names.has(name), "%s has the key of %s" % [action, names.get(name, &"")])
		names[name] = action


# Files from before the quick keys. They name the 16 actions of the game and no other


func _old_file(changed: Dictionary[StringName, InputEvent]) -> void:
	var text: String = "[values]\nvolume_master=0.5\n[keys]\n"
	for index: int in Settings.PLAY_ACTIONS.size():
		var event: InputEvent = changed.get(ACTIONS[index], _usual_event(index))
		if event is InputEventKey:
			text += "%s=\"key %d\"\n" % [ACTIONS[index], (event as InputEventKey).physical_keycode]
		else:
			text += "%s=\"mouse %d\"\n" % [ACTIONS[index], (event as InputEventMouseButton).button_index]
	_write(text.to_utf8_buffer())
	Settings.load_file()


func test_an_old_file_leaves_the_quick_keys_as_the_project_has_them() -> void:
	_old_file({})
	for index: int in ACTIONS.size():
		assert_eq(Settings.key_name(ACTIONS[index]), USUAL_NAMES[index], ACTIONS[index])
	assert_eq(Settings.volume_master, 0.5)


## Her key stays hers. The quick action gets one that has done nothing so far: not the one that she
## has given up, because she may still press it by habit, and least of all the mouse button.
func test_a_quick_key_that_an_old_file_has_given_to_the_game_stays_with_the_game() -> void:
	_old_file({&"lamp": _key(KEY_T), &"shoot": _key(KEY_N), &"map": _mouse(MOUSE_BUTTON_MIDDLE)})
	assert_eq([Settings.key_name(&"lamp"), Settings.key_name(&"shoot"), Settings.key_name(&"map")], ["T", "N", "середня кнопка миші"])
	assert_eq([Settings.key_name(&"sound_switch"), Settings.key_name(&"subtitles_switch")], ["K", "L"])
	for event: InputEvent in [_key(KEY_F), _key(KEY_M), _mouse(MOUSE_BUTTON_LEFT)]:
		for action: StringName in ACTIONS:
			assert_false(InputMap.action_has_event(action, event), "%s does nothing, not even %s" % [Settings.name_of(event), action])
	assert_eq(Settings.key_name(&"captions_switch"), "Y", "the others are as usual")
	_assert_all_different()
	Settings.save()
	Settings.reset()
	Settings.load_file()
	assert_eq([Settings.key_name(&"lamp"), Settings.key_name(&"subtitles_switch")], ["T", "L"], "the new file says the same")


## She walks with the keys at the right end of the keyboard, or has put everything there, also on the
## first keys that the quick actions would get instead.
func test_every_action_has_a_key_of_its_own_whatever_an_old_file_has_taken() -> void:
	var taken: Array[Key] = []
	taken.assign(USUAL_KEYS.slice(Settings.PLAY_ACTIONS.size()))
	for first: int in 5:
		var keys: Array[Key] = taken.slice(first * 3)
		keys.append_array(Settings.SPARE_KEYS)
		var changed: Dictionary[StringName, InputEvent] = {}
		for index: int in Settings.PLAY_ACTIONS.size():
			changed[ACTIONS[index]] = _key(keys[index])
		_old_file(changed)
		for index: int in Settings.PLAY_ACTIONS.size():
			assert_true(InputMap.action_has_event(ACTIONS[index], _key(keys[index])), "%s, %d" % [ACTIONS[index], first])
		for action: StringName in Settings.QUICK_ACTIONS:
			var key: Key = (InputMap.action_get_events(action)[0] as InputEventKey).physical_keycode
			assert_true(key in taken or key in Settings.SPARE_KEYS, "%s has %s" % [action, Settings.key_name(action)])
		_assert_all_different()


func test_the_spare_keys_are_free_and_enough() -> void:
	assert_gte(Settings.SPARE_KEYS.size(), Settings.PLAY_ACTIONS.size())
	for key: Key in Settings.SPARE_KEYS:
		assert_true(Settings.can_be_key(_key(key)))
		assert_false(key in USUAL_KEYS or key in [KEY_B, KEY_H], Settings.name_of(_key(key)))


## A file of this version says what the player has chosen, also if that is a mouse button.
func test_a_new_file_can_give_a_quick_action_any_key() -> void:
	Settings.set_key(&"shoot", _key(KEY_N))
	assert_eq(Settings.key_name(&"sound_switch"), "ліва кнопка миші", "they swap in the menu")
	Settings.save()
	Settings.reset()
	Settings.load_file()
	assert_eq([Settings.key_name(&"shoot"), Settings.key_name(&"sound_switch")], ["N", "ліва кнопка миші"])


func _assert_all_different() -> void:
	var names: Dictionary[String, StringName] = {}
	for action: StringName in ACTIONS:
		var name: String = Settings.key_name(action)
		assert_ne(name, "", action)
		assert_false(names.has(name), "%s has the key of %s" % [action, names.get(name, &"")])
		names[name] = action


# Sound


## The menus have the same bus, so they are silent too. The volumes stay as they are.
func test_the_sound_can_be_off_without_a_change_of_the_volumes() -> void:
	Settings.volume_master = 0.7
	Settings.volume_music = 0.4
	Settings.save()
	var loudness: Dictionary[StringName, float] = _loudness()
	Settings.sound_on = false
	Settings.save()
	assert_true(_is_mute(&"Master"))
	assert_eq(_loudness(), loudness)
	Settings.volume_music = 0.5
	Settings.save()
	assert_true(_is_mute(&"Master"), "another change does not turn it on")
	Settings.sound_on = true
	Settings.save()
	assert_false(_is_mute(&"Master"))
	assert_eq(Settings.volume_master, 0.7)
	Settings.volume_master = 0.0
	Settings.save()
	assert_true(_is_mute(&"Master"), "nothing is still silence")


## Nobody starts the game in silence without knowing why.
func test_the_next_start_has_its_sound_again() -> void:
	Settings.sound_on = false
	Settings.save()
	assert_false(FileAccess.get_file_as_string(_file).contains("sound_on"))
	Settings.load_file()
	assert_true(Settings.sound_on)
	assert_false(_is_mute(&"Master"))
	Settings.sound_on = false
	Settings.reset()
	assert_true(Settings.sound_on)
	assert_false(_is_mute(&"Master"))
	_write("[values]\nsound_on=false\n".to_utf8_buffer())
	Settings.load_file()
	assert_true(Settings.sound_on, "nor does a file say so")


## For a key that is held.
func test_a_change_can_be_heard_before_it_is_in_the_file() -> void:
	Settings.save()
	watch_signals(Settings)
	Settings.volume_master = 0.5
	Settings.apply()
	assert_signal_emit_count(Settings, "changed", 1)
	assert_almost_eq(_loudness()[&"Master"] - Settings._usual_volumes_db[&"Master"], -12.04, 0.01)
	assert_string_contains(FileAccess.get_file_as_string(_file), "volume_master=1.0")
	Settings.save()
	assert_string_contains(FileAccess.get_file_as_string(_file), "volume_master=0.5")


func test_every_volume_turns_its_own_buses_down_and_off() -> void:
	assert_eq(BUSES.size(), AudioServer.bus_count, "every bus is looked at")
	var volumes: Array = Settings.VALUES.filter(func(value: StringName) -> bool: return value.begins_with("volume_"))
	assert_eq(volumes.size(), VOLUMES.size())
	var usual: Dictionary[StringName, float] = _loudness()
	for volume: StringName in volumes:
		var its_buses: Array = VOLUMES.get(volume, [])
		assert_gt(its_buses.size(), 0, "%s has a bus" % volume)
		for value: float in QUIETER_DB:
			Settings.set(volume, value)
			Settings.save()
			var now: Dictionary[StringName, float] = _loudness()
			for bus: StringName in BUSES:
				var change_db: float = QUIETER_DB[value] if bus in its_buses else 0.0
				assert_almost_eq(now[bus] - usual[bus], change_db, 0.01, "%s at %.2f: %s" % [volume, value, bus])
				assert_false(_is_mute(bus), "%s at %.2f: %s" % [volume, value, bus])
		Settings.set(volume, 0.0)
		Settings.save()
		for bus: StringName in BUSES:
			assert_eq(_is_mute(bus), bus in its_buses, "%s at 0 silences %s" % [volume, bus])
		Settings.reset()
		assert_eq(_loudness(), usual)


func test_a_smaller_volume_is_always_quieter_and_nothing_is_silence() -> void:
	var master: int = AudioServer.get_bus_index(&"Master")
	var previous: float = INF
	for step: int in range(20, 0, -1):
		Settings.volume_master = step * 0.05
		Settings.save()
		assert_false(AudioServer.is_bus_mute(master))
		assert_lt(AudioServer.get_bus_volume_db(master), previous)
		previous = AudioServer.get_bus_volume_db(master)
	Settings.volume_master = 0.0
	Settings.save()
	assert_true(AudioServer.is_bus_mute(master))
	Settings.reset()
	assert_false(AudioServer.is_bus_mute(master))


## She hears them from the start on, not only after the next change in the menu.
func test_the_volumes_of_the_file_count_as_soon_as_it_is_loaded() -> void:
	var usual: Dictionary[StringName, float] = _loudness()
	_write("[values]\nvolume_master=0.5\nvolume_voice=0.25\nvolume_effects=0.0\n".to_utf8_buffer())
	Settings.load_file()
	var now: Dictionary[StringName, float] = _loudness()
	assert_almost_eq(now[&"Master"], usual[&"Master"] - 12.04, 0.01, "a quarter of the pressure")
	assert_almost_eq(now[&"Voice"], usual[&"Voice"] - 24.08, 0.01, "a sixteenth of it")
	for bus: StringName in BUSES:
		assert_eq(_is_mute(bus), bus in [&"World", &"Own"], bus)


## A bus that the project makes quieter stays so in relation to the others.
func test_the_loudness_of_the_project_is_the_full_volume() -> void:
	var voice: int = AudioServer.get_bus_index(&"Voice")
	var layout: float = AudioServer.get_bus_volume_db(voice)
	Settings._usual_volumes_db[&"Voice"] = -4.0
	Settings.save()
	assert_almost_eq(AudioServer.get_bus_volume_db(voice), -4.0, 0.01)
	Settings.volume_voice = 0.5
	Settings.save()
	assert_almost_eq(AudioServer.get_bus_volume_db(voice), -16.0, 0.1)
	Settings._usual_volumes_db[&"Voice"] = layout


# The window


## The window of a run without a screen does not tell its mode, so another one stands for it.
func test_full_screen_reaches_the_window_at_once_and_after_a_restart() -> void:
	assert_eq(Settings._window, get_tree().root, "the window of the game")
	var window: Window = autofree(Window.new())
	Settings._window = window
	Settings.fullscreen = true
	Settings.save()
	assert_eq(window.mode, Window.MODE_FULLSCREEN, "at once")
	Settings.reset()
	assert_eq(window.mode, Window.MODE_WINDOWED, "after the reset")
	Settings.load_file()
	assert_eq(window.mode, Window.MODE_FULLSCREEN, "loaded")
	Settings.fullscreen = false
	Settings.save()
	assert_eq(window.mode, Window.MODE_WINDOWED, "back at once")


## With the green button of the window, for example.
func test_a_window_changed_past_the_settings_stays_so_until_she_chooses_anew() -> void:
	var window: Window = autofree(Window.new())
	Settings._window = window
	window.mode = Window.MODE_FULLSCREEN
	Settings.brightness = 1.2
	Settings.save()
	assert_eq(window.mode, Window.MODE_FULLSCREEN, "another setting does not touch it")
	for fullscreen: bool in [true, false]:
		Settings.fullscreen = fullscreen
		Settings.save()
	assert_eq(window.mode, Window.MODE_WINDOWED)


func _assert_all_have_other_keys(when: String) -> void:
	for index: int in ACTIONS.size():
		assert_true(_moves(ACTIONS[index], _key(OTHER_KEYS[index])), "%s, the new key, %s" % [ACTIONS[index], when])
		assert_false(_moves(ACTIONS[index], _usual_event(index)), "%s, the old key, %s" % [ACTIONS[index], when])


func _assert_usual(text: String, language: String = "uk", file: String = _file) -> void:
	assert_eq([Settings.language, TranslationServer.get_locale()], [language, language], text)
	var names: PackedStringArray = USUAL_NAMES if language == "uk" else USUAL_ENGLISH_NAMES
	for index: int in ACTIONS.size():
		if Settings.key_name(ACTIONS[index]) != names[index]:
			fail_test("%s has %s after: %s" % [ACTIONS[index], Settings.key_name(ACTIONS[index]), text])
	assert_eq([Settings.mouse_sensitivity, Settings.invert_y, Settings.run_press, Settings.crouch_press,
			Settings.volume_master, Settings.volume_voice, Settings.volume_effects, Settings.volume_music,
			Settings.subtitles_on, Settings.captions_on, Settings.text_scale, Settings.fullscreen, Settings.brightness, Settings.head_bob],
			[1.0, false, Settings.Press.HOLD, Settings.Press.TOGGLE, 1.0, 1.0, 1.0, 1.0, true, false, 1.0, false, 1.0, true], text)
	assert_eq(Settings.file, file)


## Chooses a language as the menu does.
func _speak(language: String) -> void:
	Settings.language = language
	Settings.save()


## Starts the game once more, with the file of this test, on a system that speaks this language. macOS takes
## its language from this argument, for this one process.
func _start_on(system_language: String, has_played: String = "") -> String:
	return _start_again(START_ON_A_SYSTEM, [_file, "-AppleLanguages", "(%s)" % system_language, has_played])


## What a second process of the game writes when it runs this script.
func _start_again(text: String, arguments: PackedStringArray) -> String:
	var script: String = ScratchFiles.path_of("settings.gd")
	FileAccess.open(script, FileAccess.WRITE).store_string(text)
	var output: Array[String] = []
	var code: int = OS.execute(OS.get_executable_path(), PackedStringArray([
		"--headless", "--path", ProjectSettings.globalize_path("res://"), "-s", script, "--",
	]) + arguments, output, true)
	DirAccess.remove_absolute(script)
	assert_eq(code, 0)
	assert_false(output[0].contains("ERROR"), output[0])
	return output[0]


func _is_mute(bus: StringName) -> bool:
	return AudioServer.is_bus_mute(AudioServer.get_bus_index(bus))


func _loudness() -> Dictionary[StringName, float]:
	var result: Dictionary[StringName, float] = {}
	for bus: StringName in BUSES:
		result[bus] = AudioServer.get_bus_volume_db(AudioServer.get_bus_index(bus))
	return result


func _write(bytes: PackedByteArray) -> void:
	FileAccess.open(_file, FileAccess.WRITE).store_buffer(bytes)


## Whether the action goes on as long as the key or button is held, and ends with it.
func _moves(action: StringName, event: InputEvent) -> bool:
	_send(event, true)
	var goes_on: bool = Input.is_action_pressed(action)
	_send(event, false)
	assert_false(Input.is_action_pressed(action), "%s ends" % action)
	return goes_on


func _send(event: InputEvent, pressed: bool) -> void:
	var sent: InputEvent = event.duplicate()
	sent.set("pressed", pressed)
	Input.parse_input_event(sent)
	Input.flush_buffered_events()


## What the player presses for this action before anything has been set.
func _usual_event(index: int) -> InputEvent:
	var name: String = USUAL_NAMES[index]
	if name.contains("миші"):
		return _mouse(MOUSE_BUTTON_LEFT if name.begins_with("ліва") else MOUSE_BUTTON_RIGHT)
	return _key(USUAL_KEYS[index])


func _key(code: Key) -> InputEventKey:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	return event


func _mouse(button: MouseButton) -> InputEventMouseButton:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = button
	return event
