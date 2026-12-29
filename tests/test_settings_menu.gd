extends GutTest
## The settings menu, moved with real mouse and key events, while the tree is paused as in the
## pause menu. What the settings do is tested where they are read, and the file in
## test_settings.gd. Criterion 6.3: the language can be changed here, and the menu follows at once.

const MENU: PackedScene = preload("res://menu/settings_menu.tscn")
## What stands beside the key of each action, written down once more on purpose.
const LABELS: Dictionary[StringName, String] = {
	&"move_forward": "Іти вперед", &"move_back": "Іти назад", &"move_left": "Крок ліворуч",
	&"move_right": "Крок праворуч", &"run": "Бігти", &"crouch": "Присісти",
	&"interact": "Говорити, брати, відчиняти", &"lamp": "Лампа", &"crank": "Крутити ручку лампи",
	&"shoot": "Стріляти", &"strike": "Ударити ключем", &"holster": "Дістати чи сховати зброю",
	&"map": "Мапа", &"answer_1": "Перша відповідь", &"answer_2": "Друга відповідь",
	&"answer_3": "Третя відповідь",
	&"volume_down": "Гучність: тихіше", &"volume_up": "Гучність: гучніше",
	&"music_down": "Музика: тихіше", &"music_up": "Музика: гучніше",
	&"voice_down": "Голоси: тихіше", &"voice_up": "Голоси: гучніше",
	&"brightness_down": "Яскравість: темніше", &"brightness_up": "Яскравість: світліше",
	&"mouse_slower": "Чутливість миші: менша", &"mouse_faster": "Чутливість миші: більша",
	&"sound_switch": "Вимкнути чи увімкнути звук", &"fullscreen_switch": "На весь екран чи у вікні",
	&"subtitles_switch": "Субтитри", &"captions_switch": "Підписи до звуків", &"key_list": "Список клавіш",
}
const ENGLISH_LABELS: Dictionary[StringName, String] = {
	&"move_forward": "Walk forward", &"move_back": "Walk back", &"move_left": "Step left",
	&"move_right": "Step right", &"run": "Run", &"crouch": "Crouch",
	&"interact": "Talk, take, open", &"lamp": "Lamp", &"crank": "Turn the lamp’s crank",
	&"shoot": "Shoot", &"strike": "Strike with the wrench", &"holster": "Draw or put away the weapon",
	&"map": "Map", &"answer_1": "First answer", &"answer_2": "Second answer",
	&"answer_3": "Third answer",
	&"volume_down": "Volume: down", &"volume_up": "Volume: up",
	&"music_down": "Music: down", &"music_up": "Music: up",
	&"voice_down": "Voices: down", &"voice_up": "Voices: up",
	&"brightness_down": "Brightness: darker", &"brightness_up": "Brightness: brighter",
	&"mouse_slower": "Mouse sensitivity: lower", &"mouse_faster": "Mouse sensitivity: higher",
	&"sound_switch": "Turn the sound off or on", &"fullscreen_switch": "Full screen or window",
	&"subtitles_switch": "Subtitles", &"captions_switch": "Sound captions", &"key_list": "Show controls",
}
## The longest time in which a timer of the menu must have run out, on a busy machine too.
const PATIENCE_MS: int = 10000
const TABS: PackedStringArray = ["Керування", "Швидкі клавіші", "Звук", "Субтитри", "Екран"]
const ENGLISH_TABS: PackedStringArray = ["Controls", "Quick keys", "Sound", "Subtitles", "Display"]
## What stands in front of the rows of each page but those for the keys, from top to bottom.
const ROWS: Array[Array] = [
	["Чутливість миші", "Інвертувати вертикаль миші", "Клавіша бігу", "Клавіша присідання"], [],
	["Звук", "Загальна гучність", "Голоси", "Музика", "Інші звуки"],
	["Мова", "Субтитри", "Підписи до звуків", "Розмір тексту"],
	["Гра", "Погойдування під час ходьби", "Яскравість"],
]
const ENGLISH_ROWS: Array[Array] = [
	["Mouse sensitivity", "Invert mouse Y axis", "Run key", "Crouch key"], [],
	["Sound", "Master volume", "Voices", "Music", "Sound effects"],
	["Language", "Subtitles", "Sound captions", "Text size"],
	["Display mode", "Head bob while walking", "Brightness"],
]
const QUICK_KEYS: int = 1
const SOUND: int = 2
const SUBTITLES: int = 3
const DISPLAY: int = 4
const SIZES: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(1440, 900)]
## The smallest letters that can be read, in pixels of the screen for which the menus are set.
const SMALLEST_LETTERS: int = 20


## Stands for the menu that has opened the settings, and for the game below it.
class Opener:
	extends CanvasLayer
	var seen: Array[String] = []

	func _input(event: InputEvent) -> void:
		if event.is_pressed() and not event is InputEventMouseMotion:
			seen.append("input " + event.as_text())

	func _unhandled_input(event: InputEvent) -> void:
		if event.is_pressed() and not event is InputEventMouseMotion:
			seen.append("unhandled " + event.as_text())


var _file: String = ScratchFiles.path_of("settings_menu.cfg")
## The English words of the sample line, which a test replaces.
var _sample_text: String = Lines.find(SettingsMenu.SAMPLE_LINE).texts["en"]
var _opener: Opener
var _menu: SettingsMenu


func before_each() -> void:
	Settings.reset()
	Settings.file = _file
	_opener = Opener.new()
	_opener.process_mode = Node.PROCESS_MODE_ALWAYS
	# Above the window of GUT, which would get some of the clicks.
	_opener.layer = 1000
	add_child_autofree(_opener)
	get_tree().paused = true
	_menu = MENU.instantiate()
	_opener.add_child(_menu)
	await _frames(2)


func after_each() -> void:
	get_tree().paused = false
	Settings.file = ""
	Settings.language = Settings.FIRST_LANGUAGE
	Settings.reset()
	Lines.find(SettingsMenu.SAMPLE_LINE).texts["en"] = _sample_text
	if FileAccess.file_exists(_file):
		DirAccess.remove_absolute(_file)


# Opening and closing


func test_it_opens_on_the_first_page_with_the_keyboard_ready() -> void:
	assert_eq(_tabs().map(_read), Array(TABS))
	assert_eq(_page_number(), 0)
	assert_eq(_focus(), _tabs()[0])
	_menu.visible = false
	await _press(KEY_ESCAPE)
	assert_eq(_opener.seen.size(), 2, "while it is hidden it takes no key")
	watch_signals(_menu)
	_click(_tabs()[1])
	assert_eq(_page_number(), 0)
	_menu.visible = true
	await _frames(1)
	assert_eq(_focus(), _tabs()[0], "opened again")


func test_esc_closes_it_and_reaches_nobody_else() -> void:
	watch_signals(_menu)
	await _press(KEY_ESCAPE)
	assert_signal_emit_count(_menu, "closed", 1)
	assert_eq(_opener.seen, [] as Array[String])


func test_the_button_closes_it_too() -> void:
	watch_signals(_menu)
	await _click(_menu.get_node("%Done"))
	assert_signal_emit_count(_menu, "closed", 1)


func test_whoever_opened_it_may_free_it_at_once() -> void:
	_menu.closed.connect(_menu.queue_free)
	await _press(KEY_ESCAPE)
	await _frames(2)
	assert_false(is_instance_valid(_menu))
	Settings.save()
	assert_push_error_count(0)


# Keyboard


## With the arrow keys alone she gets from the first tab to everything on each page and to the
## buttons below it.
func test_the_arrows_reach_everything() -> void:
	for page: int in TABS.size():
		_menu._open_page(page)
		await _frames(2)
		var reached: Array[Control] = [_tabs()[page]]
		var next: int = 0
		while next < reached.size():
			for side: Side in [SIDE_LEFT, SIDE_TOP, SIDE_RIGHT, SIDE_BOTTOM]:
				# Left and right change the value of a slider.
				if reached[next] is Slider and side in [SIDE_LEFT, SIDE_RIGHT]:
					continue
				var neighbour: Control = reached[next].find_valid_focus_neighbor(side)
				if neighbour != null and not neighbour in reached:
					reached.append(neighbour)
			next += 1
		for control: Control in _controls():
			assert_has(reached, control, "%s on the page %s" % [_describe(control), TABS[page]])
		assert_gt(reached.size(), 8)


func test_the_keyboard_opens_a_page_and_changes_a_value() -> void:
	for tab: int in range(1, SOUND + 1):
		await _press(KEY_RIGHT)
		assert_eq(_focus(), _tabs()[tab])
	assert_eq(_page_number(), 0, "passing by opens nothing")
	await _press(KEY_ENTER)
	assert_eq(_page_number(), SOUND)
	await _press(KEY_DOWN)
	assert_eq(_focus(), _menu.find_child("sound_on", true, false).get_child(0))
	await _press(KEY_DOWN)
	assert_eq(_focus(), _slider(&"volume_master"))
	await _press(KEY_LEFT)
	await _press(KEY_LEFT)
	assert_almost_eq(Settings.volume_master, 0.9, 0.001)
	assert_almost_eq(float(_saved("volume_master")), 0.9, 0.001, "saved at once")
	assert_eq(_number(&"volume_master"), "90 %")
	await _press(KEY_RIGHT)
	assert_almost_eq(Settings.volume_master, 0.95, 0.001)


func test_the_focus_can_be_seen() -> void:
	var theme: Theme = _menu.theme
	assert_false(theme.get_stylebox(&"focus", &"Button") is StyleBoxEmpty)
	assert_ne(theme.get_icon(&"grabber", &"HSlider"), theme.get_icon(&"grabber_highlight", &"HSlider"))


# Values


func test_a_click_chooses_each_value() -> void:
	var values: Dictionary[StringName, Array] = {
		&"invert_y": [false, true], &"run_press": [Settings.Press.HOLD, Settings.Press.TOGGLE],
		&"crouch_press": [Settings.Press.HOLD, Settings.Press.TOGGLE], &"subtitles_on": [false, true],
		&"text_scale": Settings.TEXT_SCALES, &"language": Settings.LANGUAGES, &"fullscreen": [false, true], &"head_bob": [false, true],
	}
	var pages: Dictionary[StringName, int] = {
		&"subtitles_on": SUBTITLES, &"text_scale": SUBTITLES, &"language": SUBTITLES, &"fullscreen": DISPLAY, &"head_bob": DISPLAY,
	}
	watch_signals(Settings)
	for setting: StringName in values:
		await _click(_tabs()[pages.get(setting, 0)])
		var buttons: Array[Node] = _menu.find_child(setting, true, false).get_children()
		assert_eq(buttons.size(), values[setting].size(), setting)
		var seen: Array = []
		for button: Button in buttons:
			await _click(button)
			seen.append(Settings.get(setting))
			assert_eq(str(_saved(setting)), str(Settings.get(setting)), "%s is saved at once" % setting)
			assert_eq(buttons.filter(func(other: Button) -> bool: return other.button_pressed), [button], "one is chosen")
		for value: Variant in values[setting]:
			assert_has(seen, value, setting)
	assert_signal_emitted(Settings, "changed")


func test_a_slider_follows_the_mouse() -> void:
	for setting: StringName in Settings.RANGES:
		await _click(_tabs()[{&"mouse_sensitivity": 0, &"brightness": DISPLAY}.get(setting, SOUND)])
		var slider: HSlider = _slider(setting)
		var box: Rect2 = slider.get_global_rect()
		var middle: float = box.get_center().y
		await _drag(box.get_center(), Vector2(box.position.x - 30.0, middle))
		assert_almost_eq(float(Settings.get(setting)), float(Settings.RANGES[setting][0]), 0.001, "%s all the way down" % setting)
		await _drag(Vector2(box.position.x + 2.0, middle), Vector2(box.end.x + 30.0, middle))
		assert_almost_eq(float(Settings.get(setting)), float(Settings.RANGES[setting][1]), 0.001, "%s all the way up" % setting)
		assert_almost_eq(float(_saved(setting)), float(Settings.RANGES[setting][1]), 0.001)
		assert_eq(_number(setting), "%d %%" % roundi(Settings.RANGES[setting][1] * 100.0))


func test_the_wheel_changes_nothing() -> void:
	await _click(_tabs()[SOUND])
	_send_mouse(MOUSE_BUTTON_WHEEL_DOWN, _slider(&"volume_master").get_global_rect().get_center(), true)
	_send_mouse(MOUSE_BUTTON_WHEEL_DOWN, _slider(&"volume_master").get_global_rect().get_center(), false)
	await _frames(1)
	assert_eq(Settings.volume_master, 1.0)


func test_a_volume_can_be_heard_when_the_slider_is_let_go() -> void:
	await _click(_tabs()[SOUND])
	var voice: AudioStreamPlayer = _menu.get_node("VoiceSample")
	var effect: AudioStreamPlayer = _menu.get_node("EffectSample")
	assert_eq(voice.bus, &"Voice")
	assert_eq(Settings.BUSES[effect.bus], &"volume_effects")
	var box: Rect2 = _slider(&"volume_voice").get_global_rect()
	_send_mouse(MOUSE_BUTTON_LEFT, box.get_center(), true)
	await _frames(2)
	assert_false(voice.playing, "not while the slider is held")
	_send_mouse(MOUSE_BUTTON_LEFT, box.get_center(), false)
	await _frames(1)
	assert_true(voice.playing)
	assert_false(effect.playing)
	box = _slider(&"volume_effects").get_global_rect()
	await _drag(box.get_center(), box.get_center() + Vector2(60.0, 0.0))
	assert_true(effect.playing)
	assert_false(voice.playing, "one after the other")


## With the arrow keys there is no letting go. The sound comes a moment after the last press. The
## timer stands still during the press, so it does not matter how long a frame takes.
func test_a_volume_can_be_heard_a_moment_after_the_arrow_keys() -> void:
	await _click(_tabs()[SOUND])
	var effect: AudioStreamPlayer = _menu.get_node("EffectSample")
	var moment: Timer = _menu.get_node("SampleWait")
	var heard: Array[bool] = []
	moment.timeout.connect(func() -> void: heard.append(effect.playing))
	moment.paused = true
	_slider(&"volume_effects").grab_focus()
	await _press(KEY_LEFT)
	assert_false(effect.playing, "not yet")
	assert_almost_eq(moment.time_left, 0.3, 0.001)
	moment.paused = false
	var last_ms: int = Time.get_ticks_msec() + PATIENCE_MS
	while heard.is_empty() and Time.get_ticks_msec() < last_ms:
		await _frames(1)
	assert_eq(heard, [true] as Array[bool], "although the tree is paused")


## Off is no value of the file, but the page says it and offers two ways back.
func test_the_page_of_the_sound_says_when_it_is_off() -> void:
	Settings.sound_on = false
	Settings.volume_master = 0.6
	Settings.save()
	await _click(_tabs()[SOUND])
	var choices: Array[Node] = _menu.find_child("sound_on", true, false).get_children()
	assert_eq(choices.map(_read), ["Увімкнено", "Вимкнено"])
	assert_eq(choices.map(func(button: Button) -> bool: return button.button_pressed), [false, true])
	assert_string_contains(_note(), "Звук вимкнено")
	assert_eq(_number(&"volume_master"), "60 %", "as it will be again")
	await _click(choices[0] as Button)
	assert_true(Settings.sound_on)
	assert_false(AudioServer.is_bus_mute(0))
	assert_false(_note().contains("Звук вимкнено"))
	await _click(choices[1] as Button)
	assert_false(Settings.sound_on)
	assert_true(AudioServer.is_bus_mute(0))
	assert_string_contains(_note(), "Звук вимкнено")
	_slider(&"volume_music").grab_focus()
	await _press(KEY_LEFT)
	assert_false(Settings.sound_on, "the music alone does not turn it on")
	_slider(&"volume_master").grab_focus()
	await _press(KEY_RIGHT)
	assert_true(Settings.sound_on, "as with the keys in the game")
	assert_eq(choices.map(func(button: Button) -> bool: return button.button_pressed), [true, false])
	assert_false(_note().contains("Звук вимкнено"))


func test_the_subtitle_shows_its_size() -> void:
	await _click(_tabs()[SUBTITLES])
	var text: Label = _menu.get_node("%SubtitleText")
	var usual: int = text.get_theme_font_size(&"font_size")
	assert_eq(usual, VoicePlayer.TALK_LETTER_SIZE)
	await _click(_menu.find_child("text_scale", true, false).get_child(2))
	assert_eq(text.get_theme_font_size(&"font_size"), roundi(usual * 1.5))
	await _frames(1)
	assert_true(_menu.get_global_rect().encloses((_menu.get_node("%SubtitleSample") as Control).get_global_rect()))
	await _click(_menu.find_child("subtitles_on", true, false).get_child(1))
	assert_eq((_menu.get_node("%SubtitleSample") as Control).modulate.a, 0.0, "nothing to see without subtitles")


## Off by default, so its place on the page stays empty until somebody turns the captions on.
func test_the_caption_of_a_sound_shows_what_it_is() -> void:
	await _click(_tabs()[SUBTITLES])
	var sample: Control = _menu.get_node("%CaptionSample")
	var text: Label = _menu.get_node("%CaptionText")
	assert_eq(sample.modulate.a, 0.0)
	var place: Rect2 = sample.get_global_rect()
	await _click(_menu.find_child("captions_on", true, false).get_child(0))
	assert_eq(sample.modulate.a, 1.0)
	assert_eq(sample.get_global_rect(), place, "nothing on the page moves")
	assert_eq(text.text, "[мацак поруч, ліворуч]")
	assert_eq(text.get_theme_font_size(&"font_size"), Captions.LETTER_SIZE)
	await _click(_menu.find_child("text_scale", true, false).get_child(2))
	await _frames(1)
	assert_eq(text.get_theme_font_size(&"font_size"), roundi(Captions.LETTER_SIZE * 1.5))
	assert_true(_menu.get_global_rect().encloses(sample.get_global_rect()))


func test_the_test_picture_follows_the_brightness() -> void:
	await _click(_tabs()[DISPLAY])
	var signs: Array[Node] = _menu.get_node("%Signs").get_children()
	var before: Array = signs.map(func(shade: ColorRect) -> float: return shade.color.get_luminance())
	assert_lt(before[0], before[1])
	assert_lt(before[1], before[2])
	var box: Rect2 = _slider(&"brightness").get_global_rect()
	await _drag(box.get_center(), Vector2(box.end.x, box.get_center().y))
	for index: int in signs.size():
		assert_gt((signs[index] as ColorRect).color.get_luminance(), before[index])


# Keys


func test_every_action_can_be_given_a_key() -> void:
	var keys: Array[Key] = [
		KEY_UP, KEY_DOWN, KEY_LEFT, KEY_RIGHT, KEY_CTRL, KEY_ALT, KEY_SPACE, KEY_L, KEY_ENTER, KEY_KP_0,
		KEY_KP_ENTER, KEY_SLASH, KEY_QUOTELEFT, KEY_F5, KEY_BACKSPACE, KEY_META,
		KEY_KP_SUBTRACT, KEY_KP_ADD, KEY_KP_1, KEY_KP_2, KEY_KP_3, KEY_KP_4, KEY_KP_5, KEY_KP_6, KEY_KP_7,
		KEY_KP_8, KEY_PAGEUP, KEY_PAGEDOWN, KEY_HOME, KEY_END, KEY_F6,
	]
	assert_eq(keys.size(), Settings.ACTIONS.size())
	assert_eq(_key_buttons().size(), Settings.ACTIONS.size())
	for index: int in Settings.ACTIONS.size():
		var action: StringName = Settings.ACTIONS[index]
		var button: Button = _key_button(action)
		var page: int = QUICK_KEYS if action in Settings.QUICK_ACTIONS else 0
		await _click(_tabs()[page])
		assert_true(button.is_visible_in_tree(), "%s is on the page %s" % [action, TABS[page]])
		assert_eq(button.text, Settings.key_name(action))
		await _click(button)
		assert_eq(_read(button), "Натисніть клавішу…")
		await _press(keys[index])
		assert_eq(button.text, Settings.name_of(_key(keys[index])), action)
		assert_eq(str(_saved_key(action)), "key %d" % keys[index], "saved at once")
		assert_eq(_focus(), button, "the key itself does nothing in the menu")
		assert_eq(_page_number(), page)
	assert_eq(_opener.seen.filter(func(what: String) -> bool: return not what.contains("Mouse")), [] as Array[String])


## With a wrong word beside it she would change another action than the one she reads.
func test_every_key_stands_beside_the_name_of_its_action(language: String = use_parameters(["uk", "en"])) -> void:
	_speak(language)
	var labels: Dictionary[StringName, String] = LABELS if language == "uk" else ENGLISH_LABELS
	assert_eq(labels.size(), _key_buttons().size())
	for action: StringName in labels:
		if action == Settings.QUICK_ACTIONS[0]:
			await _click(_tabs()[QUICK_KEYS])
		var row: Control = _key_button(action).get_parent()
		var label: Label = row.get_parent().get_child(row.get_index() - 1) as Label
		assert_eq(_read(label), labels[action], action)
		assert_almost_eq(label.get_global_rect().get_center().y, row.get_global_rect().get_center().y, 1.0, "in one line")
		assert_lte(label.get_global_rect().end.x, row.get_global_rect().position.x, "%s is on its left" % action)


func test_the_keyboard_alone_can_change_a_key() -> void:
	_key_button(&"lamp").grab_focus()
	await _press(KEY_ENTER)
	assert_eq(_read(_key_button(&"lamp")), "Натисніть клавішу…")
	await _press(KEY_ENTER)
	assert_eq(Settings.key_name(&"lamp"), "Enter")
	assert_eq(_key_button(&"lamp").text, "Enter", "it does not begin again")


## Two that belong together stand beside each other, and the note of the page comes back after Esc.
func test_the_quick_keys_have_a_page_of_their_own() -> void:
	await _click(_tabs()[QUICK_KEYS])
	assert_string_contains(_note(), "під час гри")
	for index: int in range(0, 10, 2):
		var less: Rect2 = _key_button(Settings.QUICK_ACTIONS[index]).get_global_rect()
		var more: Rect2 = _key_button(Settings.QUICK_ACTIONS[index + 1]).get_global_rect()
		assert_eq(less.position.y, more.position.y)
		assert_lt(less.end.x, more.position.x)
	await _press(KEY_DOWN)
	assert_eq(_focus(), _key_button(&"volume_down"))
	await _press(KEY_RIGHT)
	assert_eq(_focus(), _key_button(&"volume_up"))
	await _press(KEY_ENTER)
	assert_eq(_read(_key_button(&"volume_up")), "Натисніть клавішу…")
	await _press(KEY_ESCAPE)
	assert_eq(_key_button(&"volume_up").text, "=")
	assert_string_contains(_note(), "під час гри")
	await _press(KEY_ENTER)
	await _press(KEY_N)
	assert_eq([_key_button(&"volume_up").text, _key_button(&"sound_switch").text], ["N", "="])
	assert_string_contains(_note(), "помінялися")
	assert_eq(Settings.volume_master, 1.0, "nothing is louder or quieter here")
	assert_true(Settings.sound_on)


func test_a_mouse_button_can_be_a_key() -> void:
	await _click(_key_button(&"interact"))
	await _click(_menu.get_node("%Done"), MOUSE_BUTTON_LEFT)
	assert_eq(Settings.key_name(&"interact"), "ліва кнопка миші")
	assert_eq(_key_button(&"shoot").text, "E", "they have swapped")
	assert_true(_menu.is_visible_in_tree(), "the click has pressed nothing else")
	assert_string_contains(_note(), "помінялися")
	assert_string_contains(_note(), "«Стріляти» – E")


func test_esc_leaves_the_key_and_the_menu_as_they_are() -> void:
	watch_signals(_menu)
	await _click(_key_button(&"map"))
	await _press(KEY_ESCAPE)
	assert_eq(Settings.key_name(&"map"), "M")
	assert_eq(_key_button(&"map").text, "M")
	assert_signal_not_emitted(_menu, "closed")
	assert_eq(_opener.seen.filter(func(what: String) -> bool: return what.contains("Escape")), [] as Array[String])
	await _press(KEY_ESCAPE)
	assert_signal_emitted(_menu, "closed")


func test_a_taken_key_is_refused_and_the_next_one_counts() -> void:
	await _click(_key_button(&"map"))
	await _press(KEY_F2)
	assert_eq(_read(_key_button(&"map")), "Натисніть клавішу…")
	assert_string_contains(_note(), "F1–F4")
	_send_mouse(MOUSE_BUTTON_WHEEL_UP, Vector2(500, 500), true)
	await _frames(1)
	assert_eq(_read(_key_button(&"map")), "Натисніть клавішу…", "a wheel is no key")
	await _press(KEY_N)
	assert_eq(_key_button(&"map").text, "N")


# The language


## Both names are the same in both languages, so whoever sees the wrong one finds the own one.
func test_the_language_is_chosen_on_the_page_of_the_subtitles() -> void:
	await _click(_tabs()[SUBTITLES])
	var row: Node = _menu.find_child("language", true, false)
	assert_eq(row.get_index(), 1, "the first row of the page, behind its name")
	var choices: Array[Node] = row.get_children()
	assert_eq(choices.map(_read), ["Українська", "English"])
	assert_eq(choices.map(func(button: Button) -> bool: return button.button_pressed), [true, false])
	assert_eq(_titles_of(SUBTITLES)[0], "Мова")
	await _click(choices[1] as Button)
	assert_eq([Settings.language, _saved("language"), TranslationServer.get_locale()], ["en", "en", "en"])
	assert_eq(choices.map(_read), ["Українська", "English"])
	assert_eq(choices.map(func(button: Button) -> bool: return button.button_pressed), [false, true])
	assert_eq(_titles_of(SUBTITLES)[0], "Language")
	assert_eq(_page_number(), SUBTITLES, "the page stays")
	assert_eq(_note(), "Answers in conversations are always shown, even without subtitles.")
	await _click(choices[0] as Button)
	assert_eq([Settings.language, _saved("language"), TranslationServer.get_locale()], ["uk", "uk", "uk"])
	assert_eq(_titles_of(SUBTITLES)[0], "Мова")
	assert_eq(_note(), "Відповіді в розмовах видно завжди, навіть без субтитрів.")


func test_the_keyboard_alone_can_choose_the_language() -> void:
	for tab: int in SUBTITLES:
		await _press(KEY_RIGHT)
	await _press(KEY_ENTER)
	await _press(KEY_DOWN)
	assert_eq(_read(_focus()), "Українська")
	await _press(KEY_RIGHT)
	await _press(KEY_ENTER)
	assert_eq(Settings.language, "en")
	assert_eq(_read(_focus()), "English", "the keyboard stays where it was")


## The open menu after the change says the same as one that is opened afterwards, on all of its pages.
func test_every_page_follows_the_language_at_once() -> void:
	var ukrainian: Array = _read_all(_menu)
	_speak("en")
	var english: Array = _read_all(_menu)
	assert_eq(_tabs().map(_read), Array(ENGLISH_TABS))
	for page: int in TABS.size():
		assert_eq(_titles_of(page), ENGLISH_ROWS[page], ENGLISH_TABS[page])
	var opened_later: SettingsMenu = MENU.instantiate()
	_opener.add_child(opened_later)
	await _frames(1)
	assert_eq(english, _read_all(opened_later))
	opened_later.free()
	var letters: RegEx = RegEx.create_from_string("[А-Яа-яІіЇїЄєҐґ]")
	var own_name: Node = _menu.find_child("language", true, false).get_child(0)
	for node: Node in _menu.find_children("*", "Control", true, false):
		# The two samples have a test of their own.
		if (node is Label or node is Button) and node != own_name and not node.name in [&"SubtitleText", &"CaptionText"]:
			assert_null(letters.search(_read(node as Control)), _describe(node as Control))
			assert_false(_read(node as Control).begins_with("SETTINGS_"), _describe(node as Control))
	_speak("uk")
	assert_eq(_read_all(_menu), ukrainian, "and back")
	assert_eq(_tabs().map(_read), Array(TABS))
	for page: int in TABS.size():
		assert_eq(_titles_of(page), ROWS[page], TABS[page])


## Also those that are put together from a text and the names of the keys.
func test_every_note_follows_the_language() -> void:
	var notes: Array[PackedStringArray] = [
		["Щоб змінити клавішу, оберіть її та натисніть іншу. Кнопки миші теж підходять.",
			"To change a key, choose it and press another one. Mouse buttons work too."],
		["Ці клавіші міняють налаштування просто під час гри. Кожній можна дати іншу.",
			"These keys adjust settings while you play. You can remap each of them."],
		["Коли відпустити повзунок, прозвучить приклад. Музика грає й без нього.",
			"Let go of a slider to hear a sample. The music plays all the time."],
		["Відповіді в розмовах видно завжди, навіть без субтитрів.",
			"Answers in conversations are always shown, even without subtitles."],
		["", ""],
	]
	for page: int in TABS.size():
		await _click(_tabs()[page])
		_assert_note(notes[page][0], notes[page][1])
	await _click(_tabs()[SOUND])
	Settings.sound_on = false
	await _click(_menu.find_child("sound_on", true, false).get_child(1))
	_assert_note("Звук вимкнено, тож нічого не чути. Увімкніть його або змініть загальну гучність.",
			"The sound is off, so nothing can be heard. Turn it on or change the master volume.")
	await _click(_tabs()[0])
	await _click(_key_button(&"interact"))
	_assert_note("Натисніть клавішу або кнопку миші. Esc – залишити, як було.",
			"Press a key or a mouse button. Esc – leave it as it was.")
	_speak("en")
	assert_eq(_read(_key_button(&"interact")), "Press a key…")
	assert_eq(_key_button(&"shoot").text, "left mouse button")
	_speak("uk")
	await _press(KEY_F1)
	_assert_note("Клавіші F1–F4 зайняті. Натисніть іншу. Esc – залишити, як було.",
			"The keys F1–F4 are taken. Press another one. Esc – leave it as it was.")
	await _click(_menu.get_node("%Done"))
	_assert_note("Клавіші помінялися місцями: «Говорити, брати, відчиняти» – ліва кнопка миші, «Стріляти» – E.",
			"The keys have changed places: “Talk, take, open” – left mouse button, “Shoot” – E.")
	await _click(_key_button(&"lamp"))
	await _press(KEY_SPACE)
	_assert_note("«Лампа» – Пробіл.", "“Lamp” – Space.")
	await _click(_menu.get_node("%Reset"))
	await _click(_menu.get_node("%Yes"))
	_assert_note("Усі налаштування й клавіші знову такі, як на початку.",
			"All settings and keys are back to their defaults.")


## The volume of the voices plays the recording of the same language, see Lines.
func test_the_samples_follow_the_language() -> void:
	Lines.find(SettingsMenu.SAMPLE_LINE).texts["en"] = "What's it to me? It's painted on the wall."
	Settings.captions_on = true
	Settings.save()
	var subtitle: Array[Node] = [_menu.get_node("%SubtitleName"), _menu.get_node("%SubtitleText")]
	assert_eq(subtitle.map(_read), ["Вартовий:", "А мені що до того? На стіні намальовано."])
	assert_eq(_read(_menu.get_node("%CaptionText") as Label), "[мацак поруч, ліворуч]")
	_speak("en")
	assert_eq(subtitle.map(_read), ["Guard:", "What's it to me? It's painted on the wall."])
	assert_eq(_read(_menu.get_node("%CaptionText") as Label), "[feeler nearby, left]")


func test_the_reset_leaves_the_language() -> void:
	await _click(_tabs()[SUBTITLES])
	await _click(_menu.find_child("language", true, false).get_child(1))
	await _click(_menu.find_child("text_scale", true, false).get_child(1))
	await _click(_menu.get_node("%Reset"))
	assert_eq(_read(_menu.get_node("%Question").get_child(0) as Label), "Reset all settings and keys?")
	await _click(_menu.get_node("%Yes"))
	assert_eq([Settings.text_scale, Settings.language, _saved("language")], [1.0, "en", "en"])
	assert_true((_menu.find_child("language", true, false).get_child(1) as Button).button_pressed)


## What the note says now, in both languages. The menu is Ukrainian before and afterwards.
func _assert_note(ukrainian: String, english: String) -> void:
	assert_eq(_note(), ukrainian)
	_speak("en")
	assert_eq(_note(), english)
	_speak("uk")
	assert_eq(_note(), ukrainian)


# Everything as it was


func test_the_reset_asks_once() -> void:
	Settings.subtitles_on = false
	Settings.set_key(&"map", _key(KEY_N))
	Settings.save()
	await _click(_menu.get_node("%Reset"))
	assert_eq(_focus(), _menu.get_node("%No"), "Enter alone resets nothing")
	await _press(KEY_ENTER)
	assert_false(Settings.subtitles_on)
	await _click(_menu.get_node("%Reset"))
	watch_signals(_menu)
	await _press(KEY_ESCAPE)
	assert_signal_not_emitted(_menu, "closed", "Esc is a no")
	assert_false(Settings.subtitles_on)
	await _click(_menu.get_node("%Reset"))
	await _click(_menu.get_node("%Yes"))
	assert_true(Settings.subtitles_on)
	assert_eq(_key_button(&"map").text, "M")
	assert_eq(str(_saved("subtitles_on")), "true", "in the file too")
	assert_eq(str(_saved_key(&"map")), "key %d" % KEY_M)
	assert_true((_menu.get_node("%Reset") as Control).is_visible_in_tree())


# The look


func test_everything_fits_the_screen_and_can_be_read(language: String = use_parameters(["uk", "en"])) -> void:
	_speak(language)
	var window: Window = get_window()
	var size: Vector2i = window.size
	for screen: Vector2i in SIZES:
		window.size = screen
		for page: int in TABS.size():
			_menu._open_page(page)
			Settings.text_scale = 1.5
			Settings.save()
			await _frames(2)
			var area: Rect2 = get_viewport().get_visible_rect()
			assert_gte(area.size.x, 1920.0)
			var frame: Rect2 = (_menu.get_node("Frame") as Control).get_global_rect()
			assert_true(area.encloses(frame), "%s on %s, page %s" % [frame, area, TABS[page]])
			var texts: Array[Control] = _texts()
			assert_gt(texts.size(), 8)
			for text: Control in texts:
				assert_true(area.grow(-8.0).encloses(text.get_global_rect()), "%s on %s" % [_describe(text), screen])
				assert_gte(text.get_theme_font_size(&"font_size"), SMALLEST_LETTERS, _describe(text))
			for index: int in texts.size():
				for other: int in range(index + 1, texts.size()):
					assert_false(texts[index].get_global_rect().grow(-1.0).intersects(texts[other].get_global_rect().grow(-1.0)),
							"%s and %s" % [_describe(texts[index]), _describe(texts[other])])
	window.size = size


## A name that is longer than the usual ones must not move the other column.
func test_long_names_of_keys_fit_their_buttons(language: String = use_parameters(["uk", "en"])) -> void:
	_speak(language)
	await _frames(1)
	var width: float = _key_button(&"map").size.x
	assert_eq(width, SettingsMenu.KEY_WIDTH)
	for button: MouseButton in Settings.MOUSE_NAMES:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = button
		Settings.set_key(&"map", event)
		await _frames(2)
		assert_eq(_key_button(&"map").size.x, width, _key_button(&"map").text)
	for key: Key in Settings.KEY_NAMES:
		Settings.set_key(&"map", _key(key))
		await _frames(1)
		assert_eq(_key_button(&"map").size.x, width, _key_button(&"map").text)
	await _click(_key_button(&"map"))
	await _frames(1)
	assert_eq(_key_button(&"map").size.x, width, _read(_key_button(&"map")))


## The note about two keys that have changed places is the longest text. It must not make the menu wider.
func test_the_longest_note_fits_below_the_page(language: String = use_parameters(["uk", "en"])) -> void:
	_speak(language)
	var note: Label = _menu.get_node("%Note")
	var frame: Rect2 = (_menu.get_node("Frame") as Control).get_global_rect()
	var actions: Array[StringName] = Settings.ACTIONS.duplicate()
	var font: Font = note.get_theme_font(&"font")
	var width_of: Callable = func(action: StringName) -> float:
		return font.get_string_size(note.tr(SettingsMenu.ACTION_NAMES[action]), HORIZONTAL_ALIGNMENT_LEFT, -1.0, note.get_theme_font_size(&"font_size")).x
	actions.sort_custom(func(one: StringName, other: StringName) -> bool: return width_of.call(one) > width_of.call(other))
	Settings.set_key(actions[0], _mouse(MOUSE_BUTTON_XBUTTON1))
	Settings.set_key(actions[1], _mouse(MOUSE_BUTTON_XBUTTON2))
	_menu._wait_for_key(actions[0])
	_send_mouse(MOUSE_BUTTON_XBUTTON2, Vector2(500, 500), true)
	_send_mouse(MOUSE_BUTTON_XBUTTON2, Vector2(500, 500), false)
	await _frames(2)
	for action: StringName in [actions[0], actions[1]]:
		assert_string_contains(_note(), note.tr(SettingsMenu.ACTION_NAMES[action]))
		assert_string_contains(_note(), Settings.key_name(action))
	assert_lte(note.get_minimum_size().x, frame.size.x, _note())
	assert_eq((_menu.get_node("Frame") as Control).get_global_rect(), frame)


func _tabs() -> Array[Node]:
	return _menu.get_node("%Tabs").get_children()


## The page that is seen, or -1.
func _page_number() -> int:
	var seen: Array[int] = []
	var pages: Array[Node] = _menu.get_node("%Pages").get_children()
	for index: int in pages.size():
		if (pages[index] as Control).visible:
			seen.append(index)
	assert_eq(seen.size(), 1)
	assert_eq((_tabs()[seen[0]] as Button).button_pressed, true, "its tab is yellow")
	return seen[0]


func _focus() -> Control:
	return get_viewport().gui_get_focus_owner()


func _note() -> String:
	return _read(_menu.get_node("%Note") as Label)


func _slider(setting: StringName) -> HSlider:
	return _menu.find_child(setting, true, false) as HSlider


## What stands beside a slider.
func _number(setting: StringName) -> String:
	return (_slider(setting).get_parent().get_child(1) as Label).text


func _key_button(action: StringName) -> Button:
	return _menu.find_child(action, true, false) as Button


func _key_buttons() -> Array[Node]:
	var buttons: Array[Node] = []
	for column: String in ["%KeysLeft", "%KeysRight", "%QuickKeysLeft", "%QuickKeysRight"]:
		buttons.append_array(_menu.get_node(column).find_children("*", "Button", true, false))
	return buttons


## Everything that can be chosen on the page that is seen.
func _controls() -> Array[Control]:
	var result: Array[Control] = []
	for node: Node in _menu.find_children("*", "Control", true, false):
		var control: Control = node
		if control.focus_mode == Control.FOCUS_ALL and control.is_visible_in_tree():
			result.append(control)
	return result


## All texts that are seen now.
func _texts() -> Array[Control]:
	var result: Array[Control] = []
	for node: Node in _menu.find_children("*", "Control", true, false):
		var control: Control = node
		if (control is Label or control is Button) and control.is_visible_in_tree() and not str(control.get("text")).is_empty():
			result.append(control)
	return result


func _describe(control: Control) -> String:
	return "%s \"%s\"" % [control.name, _read(control) if control is Label or control is Button else ""]


## What the player reads on a label or button. Most of them hold a key of texts/ and translate it.
func _read(control: Control) -> String:
	return control.atr(control.get("text") as String)


## Every text of the menu from top to bottom, also on the pages that are not seen now.
func _read_all(menu: SettingsMenu) -> Array:
	return menu.find_children("*", "Control", true, false).filter(
			func(node: Node) -> bool: return node is Label or node is Button).map(_read)


## What stands in front of the rows of a page, without the keys.
func _titles_of(page: int) -> Array:
	var titles: Array = []
	for row: Node in _menu.get_node("%Pages").get_child(page).get_children():
		if row is GridContainer:
			for label: Node in row.get_children().filter(func(node: Node) -> bool: return node is Label):
				titles.append(_read(label as Control))
	return titles


## Chooses a language as the menu does.
func _speak(language: String) -> void:
	Settings.language = language
	Settings.save()


func _saved(setting: String) -> Variant:
	return _read_file().get_value("values", setting, "nothing")


func _saved_key(action: StringName) -> Variant:
	return _read_file().get_value("keys", action, "nothing")


func _read_file() -> ConfigFile:
	var file: ConfigFile = ConfigFile.new()
	assert_eq(file.load(_file), OK)
	return file


func _click(control: Control, button: MouseButton = MOUSE_BUTTON_LEFT) -> void:
	var place: Vector2 = control.get_global_rect().get_center()
	_move_mouse(place)
	_send_mouse(button, place, true)
	_send_mouse(button, place, false)
	await _frames(1)


func _drag(from: Vector2, to: Vector2) -> void:
	_move_mouse(from)
	_send_mouse(MOUSE_BUTTON_LEFT, from, true)
	for step: int in range(1, 5):
		_move_mouse(from.lerp(to, step / 4.0), MOUSE_BUTTON_MASK_LEFT)
	_send_mouse(MOUSE_BUTTON_LEFT, to, false)
	await _frames(1)


## Places are those of the menu; the events come with those of the window.
func _move_mouse(place: Vector2, held: int = 0) -> void:
	var event: InputEventMouseMotion = InputEventMouseMotion.new()
	event.position = get_viewport().get_screen_transform() * place
	event.global_position = event.position
	event.button_mask = held
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _send_mouse(button: MouseButton, place: Vector2, pressed: bool) -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = button
	event.position = get_viewport().get_screen_transform() * place
	event.global_position = event.position
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _press(code: Key) -> void:
	for pressed: bool in [true, false]:
		var event: InputEventKey = _key(code)
		event.pressed = pressed
		Input.parse_input_event(event)
	Input.flush_buffered_events()
	await _frames(1)


func _key(code: Key) -> InputEventKey:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	return event


func _mouse(button: MouseButton) -> InputEventMouseButton:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = button
	return event


func _frames(count: int) -> void:
	for index: int in count:
		await get_tree().process_frame
