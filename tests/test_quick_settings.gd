extends GutTest
## The keys that change a setting while the game goes on, the display that tells what has changed,
## and the list of all keys. The keys are real events, and the file is one of the tests. Criterion 6.3:
## all of it follows the language, also when that is changed during the game.

const QUICK: PackedScene = preload("res://menu/quick_settings.tscn")
const PAUSE_MENU: PackedScene = preload("res://menu/pause_menu.tscn")
const GAME: PackedScene = preload("res://level/game.tscn")
const PLAYER: PackedScene = preload("res://player/player.tscn")
const LINE: StringName = &"teofila_bell_01"
const TICK_S: float = WalkClock.STEP_S
## The key for less and for more of each number, the step, and what the display says, written down once
## more on purpose.
const DIALS: Dictionary[StringName, Array] = {
	&"volume_master": [KEY_MINUS, KEY_EQUAL, 0.1, "Гучність", ["мінус", "тихіше", "=", "гучніше"]],
	&"volume_music": [KEY_BRACKETLEFT, KEY_BRACKETRIGHT, 0.1, "Музика", ["[", "тихіше", "]", "гучніше"]],
	&"volume_voice": [KEY_SEMICOLON, KEY_APOSTROPHE, 0.1, "Голоси", ["крапка з комою", "тихіше", "апостроф", "гучніше"]],
	&"brightness": [KEY_9, KEY_0, 0.1, "Яскравість", ["9", "темніше", "0", "світліше"]],
	&"mouse_sensitivity": [KEY_COMMA, KEY_PERIOD, 0.1, "Чутливість миші", ["кома", "повільніше", "крапка", "швидше"]],
}
const ENGLISH_DIALS: Dictionary[StringName, Array] = {
	&"volume_master": ["Volume", ["minus", "quieter", "=", "louder"]],
	&"volume_music": ["Music", ["[", "quieter", "]", "louder"]],
	&"volume_voice": ["Voices", ["semicolon", "quieter", "apostrophe", "louder"]],
	&"brightness": ["Brightness", ["9", "darker", "0", "brighter"]],
	&"mouse_sensitivity": ["Mouse sensitivity", ["comma", "slower", "full stop", "faster"]],
}
## The same for what is on or off: the key, the title, and what is said when it is on and off.
const SWITCHES: Dictionary[StringName, Array] = {
	&"subtitles_on": [KEY_T, "Субтитри", ["увімкнено", "T", "вимкнути"], ["вимкнено", "T", "увімкнути"]],
	&"captions_on": [KEY_Y, "Підписи до звуків", ["увімкнено", "Y", "вимкнути"], ["вимкнено", "Y", "увімкнути"]],
	&"fullscreen": [KEY_U, "Гра", ["на весь екран", "U", "у вікно"], ["у вікні", "U", "на весь екран"]],
}
const ENGLISH_SWITCHES: Dictionary[StringName, Array] = {
	&"subtitles_on": ["Subtitles", ["on", "T", "turn off"], ["off", "T", "turn on"]],
	&"captions_on": ["Sound captions", ["on", "Y", "turn off"], ["off", "Y", "turn on"]],
	&"fullscreen": ["Display mode", ["full screen", "U", "window"], ["windowed", "U", "full screen"]],
}
## What the list says, from top to bottom: the titles of its groups, and the rows.
const LISTED: PackedStringArray = [
	"Гра", "Іти", "Бігти", "Присісти", "Говорити, брати, відчиняти", "Лампа", "Крутити ручку (тримати)",
	"Стріляти", "Ударити ключем", "Дістати чи сховати зброю", "Мапа", "Відповіді в розмові", "Пауза",
	"Налаштування", "Гучність", "Музика", "Голоси", "Яскравість", "Чутливість миші",
	"Вимкнути чи увімкнути звук", "Субтитри", "Підписи до звуків", "На весь екран чи у вікні", "Цей список",
]
const ENGLISH_LISTED: PackedStringArray = [
	"Game", "Walk", "Run", "Crouch", "Talk, take, open", "Lamp", "Turn the crank (hold)",
	"Shoot", "Strike with the wrench", "Draw or put away the weapon", "Map", "Answers in a conversation", "Pause",
	"Settings", "Volume", "Music", "Voices", "Brightness", "Mouse sensitivity",
	"Turn the sound off or on", "Subtitles", "Sound captions", "Full screen or window", "This list",
]
## As long as a line may be, see phases/phase-6/glossary.md.
const LONGEST_ENGLISH_LINE: String = "Would you believe it, dearie, the bell rang all night long and nobody came to look at it."
## The keys for whoever checks the level, see DebugKeys: alone, and with Shift.
const DEBUG_KEYS: Array[Key] = [KEY_F1, KEY_F2, KEY_F3, KEY_F4, KEY_B, KEY_H]
const DEBUG_KEYS_WITH_SHIFT: Array[Key] = [KEY_1, KEY_2, KEY_3, KEY_4, KEY_5, KEY_6, KEY_7]

var quick: QuickSettings
var _file: String = ScratchFiles.path_of("quick_settings.cfg")
var _clock: WalkClock = WalkClock.new()
var _held: Array[Key] = []
## The English words of the line, which a test replaces.
var _line_text: String = Lines.find(LINE).texts["en"]


func before_each() -> void:
	Settings.reset()
	Settings.file = _file
	Settings._window = autofree(Window.new())
	DebugKeys.are_on = false
	_begin_level()


func after_each() -> void:
	get_tree().paused = false
	_clock.restore()
	for key: Key in _held.duplicate():
		_send(key, false)
	VoicePlayer.break_off()
	Lines.find(LINE).texts["en"] = _line_text
	Settings.file = ""
	Settings.language = Settings.FIRST_LANGUAGE
	Settings.reset()
	Settings._window = get_window()
	if FileAccess.file_exists(_file):
		DirAccess.remove_absolute(_file)
	DebugKeys.are_on = true
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	QuestState.prepare_new_game()
	_begin_level()
	MousePointer.set_caught(false)


# What the keys do


func test_two_keys_change_each_number_and_stop_at_its_ends() -> void:
	_add_quick()
	for setting: StringName in DIALS:
		var less: Key = DIALS[setting][0]
		var more: Key = DIALS[setting][1]
		var step: float = DIALS[setting][2]
		var limits: Array = Settings.RANGES[setting]
		var usual: float = Settings.get(setting)
		await _strike(less)
		assert_almost_eq(float(Settings.get(setting)), usual - step, 0.001, "%s: less" % setting)
		assert_almost_eq(float(_saved(setting)), usual - step, 0.001, "%s is in the file" % setting)
		await _strike(more)
		assert_almost_eq(float(Settings.get(setting)), usual, 0.001, "%s: more" % setting)
		for end: int in 2:
			Settings.set(setting, limits[end] + (0.05 if end == 0 else -0.05))
			for time: int in 2:
				await _strike([less, more][end] as Key)
				assert_eq(float(Settings.get(setting)), float(limits[end]), "%s stops at %s" % [setting, limits[end]])
			Settings.file = _file
			Settings.load_file()
			assert_eq(float(Settings.get(setting)), float(limits[end]), "%s: the next start knows it" % setting)
	assert_eq(DIALS.size(), Settings.RANGES.size() - 1, "all but the volume of the effects")


## The menu has smaller steps. The keys go on from any value.
func test_a_value_between_two_steps_is_no_obstacle() -> void:
	_add_quick()
	Settings.volume_master = 0.55
	await _strike(KEY_EQUAL)
	assert_almost_eq(Settings.volume_master, 0.65, 0.001)
	assert_eq(_value(), "65 %")


func test_one_key_switches_and_switches_back() -> void:
	_add_quick()
	for setting: StringName in SWITCHES:
		var usual: bool = Settings.get(setting)
		for wanted: bool in [not usual, usual]:
			await _strike(SWITCHES[setting][0] as Key)
			assert_eq(Settings.get(setting), wanted, setting)
			assert_eq(_saved(setting), wanted, "%s is in the file" % setting)
			var said: Array = SWITCHES[setting][2 if wanted else 3]
			assert_eq([_title(), _value()], [SWITCHES[setting][1], said[0]])
			assert_eq(_keys_of_display(), said.slice(1), "what the key does next")
			assert_false(_bar().visible)
	assert_eq(Settings._window.mode, Window.MODE_WINDOWED)


## With the green button of the window, for example. One press is enough then.
func test_the_key_for_the_whole_screen_goes_by_what_is_seen() -> void:
	_add_quick()
	Settings._window.mode = Window.MODE_FULLSCREEN
	await _strike(KEY_U)
	assert_eq(Settings._window.mode, Window.MODE_WINDOWED)
	assert_false(Settings.fullscreen)
	await _strike(KEY_U)
	assert_eq(Settings._window.mode, Window.MODE_FULLSCREEN)
	assert_true(Settings.fullscreen)


func test_the_sound_goes_off_and_comes_back_as_loud_as_before() -> void:
	_add_quick()
	Settings.volume_master = 0.6
	Settings.save()
	var loudness: float = AudioServer.get_bus_volume_db(0)
	await _strike(KEY_N)
	assert_true(AudioServer.is_bus_mute(0))
	assert_eq(Settings.volume_master, 0.6, "off is no volume")
	assert_eq([_title(), _value(), _keys_of_display()], ["Звук", "вимкнено", ["N", "увімкнути"]])
	await _strike(KEY_N)
	assert_false(AudioServer.is_bus_mute(0))
	assert_eq(AudioServer.get_bus_volume_db(0), loudness)
	assert_eq([_title(), _value()], ["Гучність", "60 %"], "she sees how loud it is again")


func test_louder_and_quieter_turn_the_sound_on() -> void:
	_add_quick()
	Settings.volume_master = 0.5
	for key: Key in [KEY_EQUAL, KEY_MINUS]:
		await _strike(KEY_N)
		assert_false(Settings.sound_on)
		await _strike(key)
		assert_true(Settings.sound_on)
		assert_false(AudioServer.is_bus_mute(0))
	assert_almost_eq(Settings.volume_master, 0.5, 0.001, "each of them counts as a step too")


## Otherwise she would turn up the music and wonder why she hears nothing.
func test_the_display_says_that_the_sound_is_off() -> void:
	_add_quick()
	await _strike(KEY_N)
	for key: Key in [KEY_BRACKETLEFT, KEY_SEMICOLON]:
		await _strike(key)
		assert_false(Settings.sound_on, "only the whole volume turns it on")
		assert_eq(_value(), "90 %")
		assert_eq(_keys_of_display(), ["N", "увімкнути звук"])
	await _strike(KEY_9)
	assert_eq(_keys_of_display(), ["9", "темніше", "0", "світліше"], "the brightness has nothing to do with it")


# A held key


func test_a_held_key_goes_on_until_it_is_let_go() -> void:
	_add_quick()
	_send(KEY_MINUS, true)
	assert_almost_eq(Settings.volume_master, 0.9, 0.001, "at once")
	await _wait(quick.repeats_after_s - 0.1)
	assert_almost_eq(Settings.volume_master, 0.9, 0.001, "a short press is one step")
	await _wait(0.1 + quick.repeats_every_s * 3.5)
	assert_between(Settings.volume_master, 0.45, 0.65)
	assert_eq(_value(), "%d %%" % roundi(Settings.volume_master * 100.0))
	assert_almost_eq(AudioServer.get_bus_volume_db(0), _loudness_of(Settings.volume_master), 0.01, "heard at once")
	var reached: float = Settings.volume_master
	_send(KEY_MINUS, false)
	await _wait(1.0)
	assert_almost_eq(Settings.volume_master, reached, 0.101, "no more after that")
	reached = Settings.volume_master
	await _wait(0.5)
	assert_eq(Settings.volume_master, reached)
	_send(KEY_MINUS, true)
	await _wait(3.0)
	assert_eq(Settings.volume_master, 0.0, "to the end and not beyond")
	assert_true(_display().visible, "the display stays as long as the key is held")


## The engine repeats a held key too, as fast as the system says.
func test_the_repeated_events_of_the_system_do_not_count() -> void:
	_add_quick()
	_send(KEY_MINUS, true)
	for time: int in 5:
		_send(KEY_MINUS, true, false, true)
	assert_almost_eq(Settings.volume_master, 0.9, 0.001)


func test_the_file_is_written_when_the_key_is_let_go() -> void:
	_add_quick()
	Settings.save()
	_send(KEY_MINUS, true)
	await _wait(quick.repeats_after_s + quick.repeats_every_s * 2.5)
	assert_lt(Settings.volume_master, 0.85)
	assert_almost_eq(float(_saved(&"volume_master")), 1.0, 0.001, "not at every step")
	_send(KEY_MINUS, false)
	await _wait(0.1)
	assert_almost_eq(float(_saved(&"volume_master")), Settings.volume_master, 0.001)


## The pause and the way to the menu can come before the key is let go.
func test_a_key_that_is_never_let_go_is_saved_too(way: String = use_parameters(["pause", "leaving"])) -> void:
	_add_quick()
	Settings.save()
	_send(KEY_MINUS, true)
	await _wait(0.1)
	if way == "pause":
		get_tree().paused = true
	else:
		quick.free()
	assert_almost_eq(float(_saved(&"volume_master")), 0.9, 0.001)
	get_tree().paused = false
	await _wait(1.0)
	assert_almost_eq(Settings.volume_master, 0.9, 0.001, "it does not go on afterwards")


## An app that was started with --game has no file of settings.
func test_without_a_file_the_keys_work_and_nothing_is_written() -> void:
	Settings.file = ""
	_add_quick()
	await _strike(KEY_MINUS)
	await _strike(KEY_T)
	assert_almost_eq(Settings.volume_master, 0.9, 0.001)
	assert_false(Settings.subtitles_on)
	assert_false(FileAccess.file_exists(_file))


# The display


func test_the_display_says_what_has_changed_and_with_which_keys() -> void:
	_add_quick()
	assert_false(_display().visible)
	for setting: StringName in DIALS:
		await _strike(DIALS[setting][0] as Key)
		assert_true(_display().is_visible_in_tree())
		assert_eq(_title(), str(DIALS[setting][3]), "one display, and the last press counts")
		assert_eq(_value(), "%d %%" % roundi(Settings.get(setting) * 100.0))
		assert_eq(_keys_of_display(), DIALS[setting][4])
		assert_true(_bar().visible)
		var limits: Array = Settings.RANGES[setting]
		assert_almost_eq(_bar().ratio, inverse_lerp(limits[0], limits[1], Settings.get(setting)), 0.011, setting)


func test_the_display_speaks_english() -> void:
	_speak("en")
	_add_quick()
	for setting: StringName in DIALS:
		await _strike(DIALS[setting][0] as Key)
		assert_eq([_title(), _keys_of_display()], ENGLISH_DIALS[setting])
	for setting: StringName in SWITCHES:
		for time: int in 2:
			await _strike(SWITCHES[setting][0] as Key)
			var said: Array = ENGLISH_SWITCHES[setting][1 if Settings.get(setting) else 2]
			assert_eq([_title(), _value()], [ENGLISH_SWITCHES[setting][0], said[0]])
			assert_eq(_keys_of_display(), said.slice(1), setting)
	await _strike(KEY_N)
	assert_eq([_title(), _value(), _keys_of_display()], ["Sound", "off", ["N", "turn on"]])
	await _strike(KEY_BRACKETLEFT)
	assert_eq(_keys_of_display(), ["N", "turn the sound on"])


## Otherwise it would jump about with every other key, and reach the captions in the middle.
func test_the_display_is_equally_wide_for_all_settings_and_keys(language: String = use_parameters(["uk", "en"])) -> void:
	_speak(language)
	_add_quick()
	for text_scale: float in Settings.TEXT_SCALES:
		Settings.text_scale = text_scale
		Settings.save()
		for key: Variant in [KEY_MINUS, KEY_Y, KEY_SEMICOLON, KEY_N, KEY_PERIOD, KEY_Y, MOUSE_BUTTON_XBUTTON1]:
			if key == MOUSE_BUTTON_XBUTTON1:
				Settings.set_key(&"mouse_slower", _button(MOUSE_BUTTON_XBUTTON1))
				await _strike(KEY_PERIOD)
			else:
				await _strike(key as Key)
			await _frames(3)
			assert_eq(_display().size.x, 400.0 + 100.0 * (text_scale - 1.0), "%s at %s" % [_title(), text_scale])
			var cap: Label = quick.get_node("%FirstCap")
			assert_gt(cap.get_theme_font_size(&"font_size"), 20)
			assert_eq(cap.size.x, cap.get_minimum_size().x, "the frame fits the name")


func test_the_display_goes_after_a_while() -> void:
	_add_quick()
	await _strike(KEY_MINUS)
	await _wait(quick.shown_s - 0.3)
	assert_true(_display().visible)
	await _strike(KEY_T)
	await _wait(quick.shown_s - 0.3)
	assert_true(_display().visible, "a new press begins anew")
	await _wait(0.5)
	assert_false(_display().visible)
	assert_between(quick.shown_s, 1.5, 3.0)


func test_the_texts_let_the_mouse_through() -> void:
	_add_quick()
	for control: Node in quick.find_children("*", "Control", true, false):
		assert_eq((control as Control).mouse_filter, Control.MOUSE_FILTER_IGNORE, str(quick.get_path_to(control)))


# Where the keys do nothing


func test_nothing_happens_during_a_pause_and_in_the_menus() -> void:
	_add_quick()
	var pause: PauseMenu = add_child_autofree(PAUSE_MENU.instantiate())
	await _strike(KEY_TAB)
	assert_true(quick.is_list_open())
	pause.open()
	assert_false(quick.visible, "the menu has a list of its own")
	watch_signals(Settings)
	_press_all_quick_keys()
	assert_signal_not_emitted(Settings, "changed")
	(pause.get_node("%Screen") as MenuScreen).open_settings()
	await _frames(2)
	var menu: SettingsMenu = pause.find_children("*", "SettingsMenu", true, false)[0]
	_press_all_quick_keys()
	assert_signal_not_emitted(Settings, "changed")
	assert_true(Settings.sound_on)
	menu._wait_for_key(&"map")
	_send(KEY_N, true)
	_send(KEY_N, false)
	assert_eq([Settings.key_name(&"map"), Settings.key_name(&"sound_switch")], ["N", "M"], "the key goes to the action")
	assert_true(Settings.sound_on, "and does nothing else")
	menu.closed.emit()
	pause.close()
	await _until(func() -> bool: return not get_tree().paused)
	assert_true(quick.visible)
	assert_true(quick.is_list_open(), "as it was left")
	await _strike(KEY_M)
	assert_false(Settings.sound_on, "in the game the new key counts")


## A key that goes down in a menu and is still held when the game goes on.
func test_a_key_held_since_the_pause_does_nothing() -> void:
	_add_quick()
	get_tree().paused = true
	_send(KEY_MINUS, true)
	get_tree().paused = false
	_send(KEY_MINUS, true, false, true)
	await _wait(1.0)
	assert_eq(Settings.volume_master, 1.0)


func test_whatever_has_been_used_here_is_no_key_for_others() -> void:
	var others: Listener = add_child_autofree(Listener.new())
	_add_quick()
	for key: Key in [KEY_MINUS, KEY_N, KEY_TAB, KEY_T]:
		await _strike(key)
	assert_eq(others.pressed, [] as Array[Key])
	await _strike(KEY_K)
	assert_eq(others.pressed, [KEY_K] as Array[Key])


# The list of all keys


func test_tab_shows_and_hides_the_list_and_the_game_goes_on() -> void:
	_add_quick()
	assert_false(quick.is_list_open())
	await _strike(KEY_TAB)
	assert_true(quick.is_list_open())
	assert_true(_list().is_visible_in_tree())
	assert_false(get_tree().paused)
	await _strike(KEY_MINUS)
	assert_almost_eq(Settings.volume_master, 0.9, 0.001, "the keys work while it is read")
	assert_true(quick.is_list_open())
	await _strike(KEY_TAB)
	assert_false(quick.is_list_open())


func test_every_action_is_in_the_list_with_its_key_and_what_it_does() -> void:
	_add_quick()
	var listed: Array[StringName] = []
	for title: String in KeyList.GROUPS:
		for row: Array in KeyList.GROUPS[title]:
			listed.append_array(row.slice(1))
	var wanted: Array[StringName] = Settings.ACTIONS.duplicate()
	wanted.append(&"pause")
	assert_eq(listed.size(), wanted.size(), "each once")
	for action: StringName in wanted:
		assert_has(listed, action)
	var rows: Dictionary[String, Array] = _rows_of(_list())
	assert_eq(_words_of(_list()), LISTED)
	assert_eq(rows["Іти"], ["W", "A", "S", "D"])
	assert_eq(rows["Стріляти"], ["ліва кнопка миші"])
	assert_eq(rows["Відповіді в розмові"], ["1", "2", "3"])
	assert_eq(rows["Пауза"], ["Esc"])
	assert_eq(rows["Гучність"], ["мінус", "="])
	assert_eq(rows["Цей список"], ["Tab"])


## Also while it is open, and in the pause menu.
func test_the_lists_name_the_keys_of_the_moment() -> void:
	_add_quick()
	var pause: PauseMenu = add_child_autofree(PAUSE_MENU.instantiate())
	await _strike(KEY_TAB)
	Settings.set_key(&"move_forward", _event(KEY_UP))
	Settings.set_key(&"sound_switch", _event(KEY_E))
	Settings.set_key(&"key_list", _event(KEY_K))
	for list: KeyList in [_list(), pause.get_node("%KeyList")]:
		var rows: Dictionary[String, Array] = _rows_of(list)
		assert_eq(rows["Іти"], ["↑", "A", "S", "D"])
		assert_eq(rows["Говорити, брати, відчиняти"], ["N"], "they have swapped")
		assert_eq(rows["Вимкнути чи увімкнути звук"], ["E"])
		assert_eq(rows["Цей список"], ["K"])
	assert_eq((pause.get_node("%KeyHint") as Label).text, "K – клавіші під час гри")
	assert_eq(_hint().text, "K – клавіші")
	await _strike(KEY_TAB)
	assert_true(quick.is_list_open(), "the old key does nothing any more")
	await _strike(KEY_K)
	assert_false(quick.is_list_open())


## In the settings, which the pause menu opens. Both lists and everything else follow at once, and the open
## list has the size that the new words need.
func test_the_language_can_be_changed_during_the_game() -> void:
	_add_quick()
	var pause: PauseMenu = add_child_autofree(PAUSE_MENU.instantiate())
	await _strike(KEY_TAB)
	await _strike(KEY_MINUS)
	assert_eq([_title(), _keys_of_display()], ["Гучність", DIALS[&"volume_master"][4]])
	var ukrainian: Vector2 = _plate().size
	pause.open()
	(pause.get_node("%Screen") as MenuScreen).open_settings()
	await _frames(2)
	var menu: SettingsMenu = pause.find_children("*", "SettingsMenu", true, false)[0]
	var choices: Array[Node] = menu.find_child("language", true, false).get_children()
	(choices[1] as Button).pressed.emit()
	assert_eq([Settings.language, _saved(&"language")], ["en", "en"])
	menu.closed.emit()
	pause.close()
	await _until(func() -> bool: return not get_tree().paused)
	await _frames(2)
	for list: KeyList in [_list(), pause.get_node("%KeyList")]:
		assert_eq(_words_of(list), ENGLISH_LISTED)
		assert_eq(_rows_of(list)["Shoot"], ["left mouse button"])
		assert_eq(_rows_of(list)["Volume"], ["minus", "="])
	assert_eq(_hint().text, "Tab – controls")
	assert_eq([_title(), _keys_of_display()], ENGLISH_DIALS[&"volume_master"], "the display too")
	assert_true(quick.is_list_open())
	assert_eq(_plate().size, _plate().get_combined_minimum_size())
	assert_ne(_plate().size, ukrainian)
	_speak("uk")
	await _frames(2)
	assert_eq(_words_of(_list()), LISTED)
	assert_eq(_plate().size, ukrainian, "and back")


## Then no name of a key changes, but the words beside them do.
func test_the_list_follows_the_language_when_all_keys_are_letters() -> void:
	_add_quick()
	var code: int = KEY_A
	for action: StringName in Settings.ACTIONS:
		Settings.set_key(action, _event((code if code <= KEY_Z else code - KEY_Z - 1 + KEY_0) as Key))
		code += 1
	quick._switch_list()
	await _frames(2)
	var ukrainian: Vector2 = _plate().size
	watch_signals(_list())
	_speak("en")
	await _frames(2)
	assert_signal_emit_count(_list(), "names_changed", 1, "the plate and the pause menu hear of the new size")
	assert_eq(_plate().size, _plate().get_combined_minimum_size())
	assert_ne(_plate().size, ukrainian)
	Settings.apply()
	assert_signal_emit_count(_list(), "names_changed", 1, "another change of the settings is none for the list")


## It leaves the middle of the view free, has room for names of any length, and at the usual size it
## ends above the subtitles.
func test_the_list_stays_at_its_side_in_every_size(language: String = use_parameters(["uk", "en"])) -> void:
	Lines.find(LINE).texts["en"] = LONGEST_ENGLISH_LINE
	_speak(language)
	_add_quick()
	var speaker: Node3D = add_child_autofree(Node3D.new())
	var window: Vector2i = get_window().size
	for screen: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(1440, 900)]:
		get_window().size = screen
		for with_mouse: bool in [false, true]:
			Settings.reset()
			if with_mouse:
				Settings.set_key(&"volume_down", _button(MOUSE_BUTTON_XBUTTON1))
				Settings.set_key(&"volume_up", _button(MOUSE_BUTTON_XBUTTON2))
				Settings.set_key(&"move_forward", _button(MOUSE_BUTTON_MIDDLE))
			for text_scale: float in Settings.TEXT_SCALES:
				Settings.text_scale = text_scale
				Settings.save()
				if not quick.is_list_open():
					await _strike(KEY_TAB)
				await _frames(3)
				var what: String = "%s at %s, mouse: %s" % [screen, text_scale, with_mouse]
				var area: Rect2 = get_viewport().get_visible_rect()
				var plate: Rect2 = _plate().get_global_rect()
				assert_true(area.grow(-20.0).encloses(plate), "%s: %s on %s" % [what, plate, area])
				assert_lt(plate.end.x, area.size.x * 0.5, what)
				if text_scale == 1.0:
					assert_lt(plate.end.x, area.size.x * 0.36, what)
					assert_eq(_list().letter_size, 20, what)
				else:
					assert_gt(_list().letter_size, 20, what)
				if text_scale == 1.0 and not with_mouse:
					VoicePlayer.play(LINE, speaker)
					await _frames(3)
					var subtitle: Rect2 = (VoicePlayer.get_node("Parts/Subtitle") as Control).get_global_rect()
					assert_true((VoicePlayer.get_node("Parts/Subtitle/Rows/Second") as Control).visible, "it has two rows")
					assert_lt(plate.end.y, subtitle.position.y, what)
					VoicePlayer.break_off()
				for label: Label in _list().find_children("*", "Label", true, false):
					assert_true(plate.encloses(label.get_global_rect()), "%s: %s" % [what, label.text])
					if label.theme_type_variation == &"KeyCap":
						assert_eq(label.size.x, label.get_minimum_size().x, "%s: %s" % [what, label.text])
	get_window().size = window


## A whole screen can be higher than the window was, in the units of the texts, and the other way round.
func test_the_open_list_keeps_its_room_in_another_window() -> void:
	_add_quick()
	Settings.text_scale = 1.5
	Settings.save()
	var window: Vector2i = get_window().size
	get_window().size = Vector2i(1280, 960)
	await _frames(2)
	await _strike(KEY_TAB)
	var before: int = _list().letter_size
	for screen: Vector2i in [Vector2i(1280, 720), Vector2i(1280, 960)]:
		get_window().size = screen
		await _frames(3)
		var plate: Rect2 = _plate().get_global_rect()
		assert_true(get_viewport().get_visible_rect().grow(-20.0).encloses(plate), "%s in %s" % [plate, screen])
	assert_eq(_list().letter_size, before)
	get_window().size = window


# The line about the list


func test_a_new_game_tells_of_the_list_until_it_has_been_opened() -> void:
	_add_quick()
	assert_false(_hint().visible)
	await _wait(quick.hint_after_s + 0.2)
	assert_true(_hint().is_visible_in_tree())
	assert_eq(_hint().text, "Tab – клавіші")
	_speak("en")
	assert_eq(_hint().text, "Tab – controls")
	assert_true(_hint().visible)
	_speak("uk")
	assert_eq(_hint().text, "Tab – клавіші")
	await _strike(KEY_MINUS)
	assert_true(_hint().visible, "another key does not count")
	await _strike(KEY_TAB)
	assert_false(_hint().visible)
	await _strike(KEY_TAB)
	_clock.speed_up()
	await _wait(10.0)
	assert_false(_hint().visible, "it does not come back")


func test_the_line_goes_by_itself_after_a_minute() -> void:
	_add_quick()
	_clock.speed_up()
	await _wait(quick.hint_after_s + quick.hint_shown_s - 1.0)
	assert_true(_hint().visible)
	get_tree().paused = true
	await _wait(5.0)
	get_tree().paused = false
	assert_true(_hint().visible, "a pause does not count")
	await _wait(1.5)
	assert_false(_hint().visible)
	assert_almost_eq(quick.hint_shown_s, 60.0, 15.0)
	await _wait(30.0)
	assert_false(_hint().visible)


func test_a_saved_game_goes_on_without_the_line() -> void:
	QuestState._played_s = 200.0
	_add_quick()
	_clock.speed_up()
	await _wait(10.0)
	assert_false(_hint().visible)


# In the whole game


## The pictures of the introduction swallow all keys but these, and only others tell how to skip them.
func test_in_the_introduction_only_the_display_is_there() -> void:
	_clock.speed_up()
	QuestState.prepare_new_game(true)
	var game: Node = _add_game()
	var intro: Intro = game.get_node("Intro")
	await _wait(5.0)
	assert_true(QuestState.is_in_intro())
	await _strike(KEY_MINUS)
	await _strike(KEY_T)
	assert_almost_eq(Settings.volume_master, 0.9, 0.001)
	assert_false(Settings.subtitles_on)
	assert_true(_display().is_visible_in_tree())
	assert_false((intro.get_node("Screen/Hint") as Label).visible)
	assert_gte(quick.layer, (intro.get_node("Screen") as CanvasLayer).layer, "over its dark")
	assert_gt(quick.get_index(), intro.get_index(), "drawn later, and first to hear of a key")
	assert_false(_hint().visible)
	await _strike(KEY_TAB)
	assert_false(quick.is_list_open())
	assert_true((intro.get_node("Screen/Hint") as Label).visible, "for the introduction Tab is a key like others")
	QuestState.end_intro()
	await _wait(quick.hint_after_s + 0.5)
	assert_true(_hint().visible, "once she can walk")
	await _strike(KEY_TAB)
	assert_true(quick.is_list_open())


func test_in_the_final_shots_only_the_display_is_there() -> void:
	_clock.speed_up()
	var game: Node = _add_game()
	var ending: Ending = game.find_children("*", "Ending", true, false)[0]
	ending.open_credits = func(_tree: SceneTree) -> void: pass
	await _wait(quick.hint_after_s + 0.5)
	assert_true(_hint().visible)
	await _strike(KEY_TAB)
	assert_true(quick.is_list_open())
	QuestState.begin_stage(QuestState.LAST_STAGE)
	assert_true(QuestState.choose(QuestState.TRUTH))
	QuestState.end_level()
	assert_false(quick.is_list_open())
	await _wait(4.0)
	assert_true(ending.is_going_on())
	await _strike(KEY_EQUAL)
	await _strike(KEY_MINUS)
	assert_almost_eq(Settings.volume_master, 0.9, 0.001)
	assert_true(_display().is_visible_in_tree())
	assert_gte(quick.layer, (ending.get_node("Screen") as CanvasLayer).layer, "over their dark")
	assert_true(game.get_node("QuickSettings").is_greater_than(ending), "drawn later")
	assert_false((ending.get_node("Screen/Hint") as Label).visible)
	await _strike(KEY_TAB)
	assert_false(quick.is_list_open())
	assert_false(_hint().visible)
	assert_true((ending.get_node("Screen/Hint") as Label).visible)


# The keys themselves


## Every key does one thing: those of the project, Esc, and those of DebugKeys.
func test_no_two_actions_share_a_key() -> void:
	var owners: Dictionary[String, StringName] = {}
	var actions: Array[StringName] = Settings.ACTIONS.duplicate()
	actions.append(&"pause")
	for action: StringName in actions:
		assert_eq(InputMap.action_get_events(action).size(), 1, action)
		var name: String = Settings.key_name(action)
		assert_ne(name, "", action)
		assert_false(owners.has(name), "%s: %s and %s" % [name, action, owners.get(name, &"")])
		owners[name] = action
	for key: Key in DEBUG_KEYS:
		for action: StringName in actions:
			assert_false(InputMap.event_is_action(_event(key), action), "%s is a debug key" % Settings.name_of(_event(key)))
	for key: Key in DEBUG_KEYS_WITH_SHIFT:
		for action: StringName in Settings.QUICK_ACTIONS:
			var with_shift: InputEventKey = _event(key)
			with_shift.shift_pressed = true
			assert_false(InputMap.event_is_action(with_shift, action), "Shift and %s" % Settings.name_of(_event(key)))


## In the game with both, as with --game --debug-keys.
func test_the_debug_keys_go_on_working_beside_them() -> void:
	DebugKeys.are_on = true
	var debug: DebugKeys = add_child_autofree((load("res://level/debug_keys.tscn") as PackedScene).instantiate())
	_add_quick()
	watch_signals(QuestState)
	watch_signals(Settings)
	for key: Key in [KEY_F1, KEY_F3, KEY_F2]:
		_send(key, true)
		_send(key, false)
		assert_eq(WaterSystem.get_state(), DebugKeys.WATER_KEYS[key])
	await _strike(KEY_B)
	assert_signal_emitted(QuestState, "bell_rang")
	await _strike(KEY_H)
	assert_false(debug.visible)
	assert_signal_not_emitted(Settings, "changed")
	await _strike(KEY_TAB)
	await _frames(2)
	await _strike(KEY_H)
	var help: Rect2 = (debug.get_node("Panel") as Control).get_global_rect()
	assert_false((quick.get_node("%ListPlate") as Control).get_global_rect().intersects(help), "both can be read")


## She may hold Shift to run at the same time.
func test_the_keys_work_while_she_runs() -> void:
	_add_quick()
	_send(KEY_SHIFT, true)
	_send(KEY_9, true, true)
	_send(KEY_9, false, true)
	assert_almost_eq(Settings.brightness, 0.9, 0.001)


## A sign that the letters do not have would be an empty box.
func test_every_sign_can_be_written() -> void:
	_add_quick()
	var font: Font = _hint().get_theme_font(&"font")
	# Most of them are keys of texts/.
	var texts: PackedStringArray = [QuickSettings.HINT, PauseMenu.KEY_HINT, QuickSettings.TURN_SOUND_ON, "100 %"]
	for title: String in KeyList.GROUPS:
		texts.append(title)
		for row: Array in KeyList.GROUPS[title]:
			texts.append(row[0] as String)
	for dial: QuickSettings.Dial in quick._dials:
		texts.append_array([dial.title, dial.less_text, dial.more_text])
	for switch: QuickSettings.Switch in quick._switches:
		texts.append_array([switch.title, switch.on_text, switch.off_text, switch.turn_on_text, switch.turn_off_text])
	texts.append_array(Settings.KEY_NAMES.values())
	texts.append_array(Settings.MOUSE_NAMES.values())
	for language: String in Settings.LANGUAGES:
		_speak(language)
		for text: String in texts:
			for letter: String in tr(text):
				# The engine takes these from a font of the system, as it does in the settings menu.
				if not letter in "↑↓←→":
					assert_true(font.has_char(letter.unicode_at(0)), "%s in \"%s\"" % [letter, tr(text)])


# Helpers


## Whoever stands before the scene in the tree hears of a key after it.
class Listener:
	extends Node
	var pressed: Array[Key] = []

	func _input(event: InputEvent) -> void:
		var key: InputEventKey = event as InputEventKey
		if key != null and key.pressed:
			pressed.append(key.physical_keycode)


func _begin_level() -> void:
	QuestState.start_level(Transform3D.IDENTITY)
	QuestState._played_s = 0.0


func _add_quick() -> void:
	QuestState._played_s = QuestState._played_s if QuestState._played_s > 100.0 else 0.0
	quick = add_child_autofree(QUICK.instantiate())


func _add_game() -> Node:
	var game: Node = GAME.instantiate()
	game.get_node("PauseMenu").free()
	add_child_autofree(game)
	quick = game.get_node("QuickSettings")
	return game


func _display() -> Control:
	return quick.get_node("%Display")


func _bar() -> ProgressBar:
	return quick.get_node("%Bar")


func _title() -> String:
	return (quick.get_node("%Title") as Label).text


func _value() -> String:
	return (quick.get_node("%Value") as Label).text


func _hint() -> Label:
	return quick.get_node("%Hint")


func _list() -> KeyList:
	return quick.get_node("%KeyList")


## What the list stands on.
func _plate() -> Control:
	return quick.get_node("%ListPlate")


## Chooses a language as the menu does.
func _speak(language: String) -> void:
	Settings.language = language
	Settings.save()


## The keys that the display names, each with what it does.
func _keys_of_display() -> Array:
	var said: Array = []
	for number: String in ["First", "Second"]:
		if (quick.get_node("%" + number + "Cap") as Label).is_visible_in_tree():
			said.append((quick.get_node("%" + number + "Cap") as Label).text)
			said.append((quick.get_node("%" + number + "Word") as Label).text)
	return said


## What the list says, and the keys beside it.
func _rows_of(list: KeyList) -> Dictionary[String, Array]:
	var rows: Dictionary[String, Array] = {}
	var cells: Array[Node] = list.get_children()
	for index: int in range(0, cells.size(), 2):
		if cells[index] is VBoxContainer:
			var keys: Array = []
			for cap: Node in cells[index].find_children("*", "Label", true, false):
				keys.append((cap as Label).text)
			rows[_read(cells[index + 1])] = keys
	return rows


## All words of the list as the player reads them, without the keys.
func _words_of(list: KeyList) -> PackedStringArray:
	var words: PackedStringArray = []
	for cell: Node in list.get_children():
		if cell is Label:
			words.append(_read(cell))
	return words


## Most labels hold a key of texts/ and translate it.
func _read(label: Node) -> String:
	return label.atr((label as Label).text)


func _saved(setting: StringName) -> Variant:
	var file: ConfigFile = ConfigFile.new()
	assert_eq(file.load(_file), OK)
	return file.get_value("values", setting, "nothing")


func _loudness_of(volume: float) -> float:
	return Settings._usual_volumes_db[&"Master"] + linear_to_db(volume * volume)


func _press_all_quick_keys() -> void:
	for action: StringName in Settings.QUICK_ACTIONS:
		# Tab and the arrows move the focus in a menu, and that is all.
		var event: InputEventKey = InputMap.action_get_events(action)[0]
		for pressed: bool in [true, false]:
			_send(event.physical_keycode, pressed)


## Down and up again, and the step in which the scene hears of it.
func _strike(key: Key) -> void:
	_send(key, true)
	await _wait(TICK_S * 2.0)
	_send(key, false)
	await _wait(TICK_S * 2.0)


func _send(key: Key, pressed: bool, with_shift: bool = false, is_echo: bool = false) -> void:
	if pressed and not is_echo:
		_held.append(key)
	elif not pressed:
		_held.erase(key)
	var event: InputEventKey = _event(key)
	event.pressed = pressed
	event.shift_pressed = with_shift
	event.echo = is_echo
	Input.parse_input_event(event)
	Input.flush_buffered_events()


## Only the place of the key counts. The letter on it is one of another layout.
func _event(key: Key) -> InputEventKey:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = key
	event.keycode = KEY_UNKNOWN
	return event


func _button(button: MouseButton) -> InputEventMouseButton:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = button
	return event


func _wait(seconds: float) -> void:
	for tick: int in ceili(seconds / TICK_S):
		await get_tree().physics_frame


func _until(condition: Callable) -> void:
	for picture: int in 1000:
		if condition.call():
			return
		await get_tree().process_frame
	fail_test("it does not come to that")


func _frames(count: int) -> void:
	for index: int in count:
		await get_tree().process_frame
