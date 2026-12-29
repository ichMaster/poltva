class_name SettingsMenu
extends Control
## Keys, mouse, sound, language, subtitles and display, and the keys that change some of that during the
## game.
## The main menu and the pause menu open it: they add or show it, with a free mouse pointer. Each
## change counts at once and is written to the file of Settings. Esc closes the menu, and nobody else
## gets that key press.
##
## The scene holds the frame and the samples. The rows are made here from the lists below. All texts
## are keys of texts/, which labels and buttons translate by themselves, also when the language changes.

## The player is done. Whoever has opened the menu hides or frees it.
signal closed

const ACTION_NAMES: Dictionary[StringName, String] = {
	&"move_forward": "ACTION_MOVE_FORWARD", &"move_back": "ACTION_MOVE_BACK", &"move_left": "ACTION_MOVE_LEFT",
	&"move_right": "ACTION_MOVE_RIGHT", &"run": "ACTION_RUN", &"crouch": "ACTION_CROUCH",
	&"interact": "ACTION_INTERACT", &"lamp": "ACTION_LAMP", &"crank": "ACTION_CRANK",
	&"shoot": "ACTION_SHOOT", &"strike": "ACTION_STRIKE", &"holster": "ACTION_HOLSTER",
	&"map": "ACTION_MAP", &"answer_1": "ACTION_ANSWER_1", &"answer_2": "ACTION_ANSWER_2",
	&"answer_3": "ACTION_ANSWER_3",
	&"volume_down": "ACTION_VOLUME_DOWN", &"volume_up": "ACTION_VOLUME_UP",
	&"music_down": "ACTION_MUSIC_DOWN", &"music_up": "ACTION_MUSIC_UP",
	&"voice_down": "ACTION_VOICE_DOWN", &"voice_up": "ACTION_VOICE_UP",
	&"brightness_down": "ACTION_BRIGHTNESS_DOWN", &"brightness_up": "ACTION_BRIGHTNESS_UP",
	&"mouse_slower": "ACTION_MOUSE_SLOWER", &"mouse_faster": "ACTION_MOUSE_FASTER",
	&"sound_switch": "ACTION_SOUND_SWITCH", &"fullscreen_switch": "ACTION_FULLSCREEN_SWITCH",
	&"subtitles_switch": "ACTION_SUBTITLES_SWITCH", &"captions_switch": "ACTION_CAPTIONS_SWITCH", &"key_list": "ACTION_KEY_LIST",
}
const YES_NO: Dictionary[Variant, String] = {true: "SETTINGS_YES", false: "SETTINGS_NO"}
const ON_OFF: Dictionary[Variant, String] = {true: "SETTINGS_ON", false: "SETTINGS_OFF"}
const PRESSES: Dictionary[Variant, String] = {
	Settings.Press.HOLD: "SETTINGS_HOLD", Settings.Press.TOGGLE: "SETTINGS_TOGGLE",
}
const TEXT_SIZES: Dictionary[Variant, String] = {1.0: "SETTINGS_TEXT_USUAL", 1.25: "SETTINGS_TEXT_LARGER", 1.5: "SETTINGS_TEXT_LARGEST"}
const WINDOWS: Dictionary[Variant, String] = {false: "SETTINGS_WINDOWED", true: "SETTINGS_FULLSCREEN"}

## What stands under each page as long as there is nothing else to say.
const NOTES: PackedStringArray = [
	"SETTINGS_NOTE_CONTROLS",
	"SETTINGS_NOTE_QUICK_KEYS",
	"SETTINGS_NOTE_SOUND",
	"SETTINGS_NOTE_SUBTITLES",
	"",
]
## The same for the page with the volumes as long as the sound is off.
const NOTE_SILENT: String = "SETTINGS_NOTE_SILENT"
const SOUND_PAGE: int = 2
## After a key has been given to an action: alone, and if another action has got the old one for it.
const NOTE_KEY_SET: String = "SETTINGS_KEY_SET"
const NOTE_KEYS_SWAPPED: String = "SETTINGS_KEYS_SWAPPED"
const PRESS_A_KEY: String = "SETTINGS_PRESS_A_KEY"
const NOTE_WAITING: String = "SETTINGS_NOTE_WAITING"
const NOTE_REFUSED: String = "SETTINGS_NOTE_REFUSED"
const NOTE_RESET: String = "SETTINGS_NOTE_RESET"

const LABEL_WIDTH: float = 400.0
const KEY_WIDTH: float = 310.0
const SLIDER_WIDTH: float = 420.0
const NUMBER_WIDTH: float = 90.0

## The line and the sound that can be heard after the volume has been changed.
const SAMPLE_LINE: StringName = &"guard_mark_02"
const SAMPLE_EFFECT: StringName = &"wrench_wall"
## The caption that shows what captions for sounds are, with a direction.
const SAMPLE_CAPTION: StringName = &"feeler_near"
const SAMPLE_SIDE: String = "SIDE_LEFT"
## The signs of the test picture as dark as the darkest, the usual and the lit shadows of the
## hall at brightness 1. The level grows brighter with about the square of the setting.
const SIGNS: Array[Color] = [Color(0.038, 0.038, 0.034), Color(0.08, 0.077, 0.068), Color(0.18, 0.165, 0.14)]

## The page that is seen.
var _page: int = 0
## Writes the value that Settings has into each row.
var _refreshers: Array[Callable] = []
## The action that gets the next key, or empty.
var _waiting: StringName = &""
## What the note says, and the actions whose names and keys stand in it.
var _said: String = ""
var _said_actions: Array[StringName] = []
var _is_dragging: bool = false
var _changed_volume: StringName = &""
var _sounds_on: bool = false

@onready var _tabs: Array[Node] = %Tabs.get_children()
@onready var _pages: Array[Node] = %Pages.get_children()
@onready var _note: Label = %Note
@onready var _footer: Control = %Footer
@onready var _reset: Button = %Reset
@onready var _question: Control = %Question
@onready var _no: Button = %No
@onready var _menu_sound: AudioStreamPlayer = $MenuSound
@onready var _voice_sample: AudioStreamPlayer = $VoiceSample
@onready var _effect_sample: AudioStreamPlayer = $EffectSample
@onready var _sample_wait: Timer = $SampleWait


func _ready() -> void:
	_fill_pages()
	for index: int in _tabs.size():
		(_tabs[index] as Button).pressed.connect(_open_page.bind(index))
	_reset.pressed.connect(_ask_for_reset)
	_no.pressed.connect(_close_question)
	(%Yes as Button).pressed.connect(_reset_all)
	(%Done as Button).pressed.connect(func() -> void: closed.emit())
	for node: Node in find_children("*", "Button", true, false):
		(node as Button).pressed.connect(_play_menu_sound.bind(&"menu_choose"))
	_sample_wait.timeout.connect(_play_sample)
	get_viewport().gui_focus_changed.connect(_on_focus_changed)
	visibility_changed.connect(_on_visibility_changed)
	Settings.changed.connect(_refresh)
	_on_visibility_changed()


## Before the controls and before the menu that has opened this one.
func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	if not _waiting.is_empty():
		_take_key(event)
	elif event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		if _question.visible:
			_close_question()
		else:
			closed.emit()


func _on_visibility_changed() -> void:
	_waiting = &""
	_sounds_on = false
	if is_visible_in_tree():
		_refresh()
		_open_page(0)
		(_tabs[0] as Button).grab_focus()
		_sounds_on = true


func _open_page(index: int) -> void:
	_page = index
	for other: int in _pages.size():
		(_pages[other] as Control).visible = other == index
		(_tabs[other] as Button).set_pressed_no_signal(other == index)
	_question.visible = false
	_footer.visible = true
	_say(_get_note())
	_link(index)


func _get_note() -> String:
	return NOTE_SILENT if _page == SOUND_PAGE and not Settings.sound_on else NOTES[_page]


## The actions are those that the text has room for, each with its name and its key.
func _say(note: String, actions: Array[StringName] = []) -> void:
	_said = note
	_said_actions = actions
	_write_note()


func _write_note() -> void:
	var names: Array[String] = []
	for action: StringName in _said_actions:
		names.append_array([tr(ACTION_NAMES[action]), Settings.key_name(action)])
	_note.text = _said if names.is_empty() else tr(_said) % names


## Tells the arrow keys the way: up and down from row to row, left and right within a row. By
## itself the engine goes by distance and passes by the second column of the keys. From the tabs the
## way down leads to the beginning of the first row, whichever tab it is.
func _link(page: int) -> void:
	var rows: Array[Array] = [_tabs]
	for container: Node in (_pages[page] as Node).find_children("*", "GridContainer", true, false):
		var row_of_grid: int = 0
		for row: Node in container.get_children():
			if not row is HBoxContainer:
				continue
			var controls: Array[Node] = row.get_children().filter(func(node: Node) -> bool: return not node is Label)
			# The two columns of keys are one block.
			if container in [%KeysRight, %QuickKeysRight]:
				rows[1 + row_of_grid].append_array(controls)
			else:
				rows.append(controls)
			row_of_grid += 1
	rows.append([_reset, %Done])
	for index: int in rows.size():
		var above: Array = rows[maxi(index - 1, 0)]
		var below: Array = rows[mini(index + 1, rows.size() - 1)]
		for place: int in rows[index].size():
			var control: Control = rows[index][place]
			var over: Node = _tabs[page] if index == 1 else above[mini(place, above.size() - 1)]
			control.focus_neighbor_top = control.get_path_to(over)
			control.focus_neighbor_bottom = control.get_path_to(below[mini(place, below.size() - 1) if index > 0 else 0])
			control.focus_neighbor_left = control.get_path_to(rows[index][maxi(place - 1, 0)])
			control.focus_neighbor_right = control.get_path_to(rows[index][mini(place + 1, rows[index].size() - 1)])


# The rows


func _fill_pages() -> void:
	for index: int in Settings.PLAY_ACTIONS.size():
		_add_key(%KeysLeft if index < ceili(Settings.PLAY_ACTIONS.size() * 0.5) else %KeysRight, Settings.PLAY_ACTIONS[index])
	_add_slider(%ControlRows, "SETTINGS_MOUSE_SENSITIVITY", &"mouse_sensitivity")
	_add_choice(%ControlRows, "SETTINGS_INVERT_Y", &"invert_y", YES_NO)
	_add_choice(%ControlRows, "SETTINGS_RUN_KEY", &"run_press", PRESSES)
	_add_choice(%ControlRows, "SETTINGS_CROUCH_KEY", &"crouch_press", PRESSES)

	for index: int in Settings.QUICK_ACTIONS.size():
		_add_key(%QuickKeysLeft if index % 2 == 0 else %QuickKeysRight, Settings.QUICK_ACTIONS[index])

	_add_choice(%SoundRows, "SETTINGS_SOUND", &"sound_on", ON_OFF)
	_add_slider(%SoundRows, "SETTINGS_VOLUME_MASTER", &"volume_master")
	_add_slider(%SoundRows, "SETTINGS_VOLUME_VOICE", &"volume_voice")
	_add_slider(%SoundRows, "SETTINGS_VOLUME_MUSIC", &"volume_music")
	_add_slider(%SoundRows, "SETTINGS_VOLUME_EFFECTS", &"volume_effects")

	var languages: Dictionary[Variant, String] = {}
	languages.assign(Settings.LANGUAGE_NAMES)
	_add_choice(%SubtitleRows, "SETTINGS_LANGUAGE", &"language", languages)
	_add_choice(%SubtitleRows, "SETTINGS_SUBTITLES", &"subtitles_on", ON_OFF)
	_add_choice(%SubtitleRows, "SETTINGS_CAPTIONS", &"captions_on", ON_OFF)
	_add_choice(%SubtitleRows, "SETTINGS_TEXT_SIZE", &"text_scale", TEXT_SIZES)
	_refreshers.append(_show_sample_subtitle)
	_refreshers.append(_show_sample_caption)

	_add_choice(%DisplayRows, "SETTINGS_WINDOW", &"fullscreen", WINDOWS)
	_add_choice(%DisplayRows, "SETTINGS_HEAD_BOB", &"head_bob", ON_OFF)
	_add_slider(%DisplayRows, "SETTINGS_BRIGHTNESS", &"brightness")
	_refreshers.append(_show_test_picture)


func _add_row(rows: Container, title: String) -> HBoxContainer:
	var label: Label = Label.new()
	label.text = title
	label.custom_minimum_size.x = LABEL_WIDTH
	rows.add_child(label)
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override(&"separation", 14)
	rows.add_child(row)
	return row


func _add_key(rows: Container, action: StringName) -> void:
	var button: Button = Button.new()
	button.name = action
	button.theme_type_variation = &"MenuChoice"
	button.custom_minimum_size.x = KEY_WIDTH
	button.pressed.connect(_wait_for_key.bind(action))
	_add_row(rows, ACTION_NAMES[action]).add_child(button)
	_refreshers.append(func() -> void:
		button.text = PRESS_A_KEY if _waiting == action else Settings.key_name(action))


## All values are seen at once, and the chosen one is yellow.
func _add_choice(rows: Container, title: String, setting: StringName, names: Dictionary[Variant, String]) -> void:
	var row: HBoxContainer = _add_row(rows, title)
	row.name = setting
	for value: Variant in names:
		var button: Button = Button.new()
		button.text = names[value]
		button.theme_type_variation = &"MenuChoice"
		button.toggle_mode = true
		button.pressed.connect(_set_value.bind(value, setting))
		row.add_child(button)
		_refreshers.append(func() -> void: button.set_pressed_no_signal(Settings.get(setting) == value))


func _add_slider(rows: Container, title: String, setting: StringName) -> void:
	var slider: HSlider = HSlider.new()
	slider.name = setting
	slider.min_value = Settings.RANGES[setting][0]
	slider.max_value = Settings.RANGES[setting][1]
	slider.step = Settings.RANGES[setting][2]
	slider.custom_minimum_size.x = SLIDER_WIDTH
	slider.size_flags_vertical = Control.SIZE_FILL
	# The wheel would change a value that the pointer only passes.
	slider.scrollable = false
	slider.value_changed.connect(_set_value.bind(setting))
	slider.drag_started.connect(func() -> void: _is_dragging = true)
	slider.drag_ended.connect(_on_let_go)
	var number: Label = Label.new()
	number.custom_minimum_size.x = NUMBER_WIDTH
	number.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var row: HBoxContainer = _add_row(rows, title)
	row.add_child(slider)
	row.add_child(number)
	_refreshers.append(func() -> void:
		slider.set_value_no_signal(Settings.get(setting))
		number.text = "%d %%" % roundi(Settings.get(setting) * 100.0))


func _set_value(value: Variant, setting: StringName) -> void:
	Settings.set(setting, value)
	if setting == &"volume_master":
		# Whoever moves it wants to hear something, as with the keys in the game.
		Settings.sound_on = true
	Settings.save()
	if _page == SOUND_PAGE:
		_say(_get_note())
	if setting.begins_with("volume_"):
		_changed_volume = setting
		# The keyboard has no moment of letting go. A held arrow starts the time anew.
		if not _is_dragging:
			_sample_wait.start()


## Also after a change from elsewhere, such as the reset.
func _refresh() -> void:
	_write_note()
	for refresher: Callable in _refreshers:
		refresher.call()


# Keys


func _wait_for_key(action: StringName) -> void:
	_waiting = action
	_say(NOTE_WAITING)
	_refresh()


func _take_key(event: InputEvent) -> void:
	if not (event is InputEventKey or event is InputEventMouseButton):
		return
	get_viewport().set_input_as_handled()
	if not event.is_pressed() or event.is_echo():
		return
	if event.is_action_pressed(&"pause"):
		_say(_get_note())
	elif Settings.can_be_key(event):
		var actions: Array[StringName] = _get_actions_to_change(_waiting, event)
		Settings.set_key(_waiting, event)
		Settings.save()
		_say(NOTE_KEY_SET if actions.size() == 1 else NOTE_KEYS_SWAPPED, actions)
		_play_menu_sound(&"menu_choose")
	else:
		# Also a wheel that has been touched by accident.
		if event is InputEventKey:
			_say(NOTE_REFUSED)
		return
	_waiting = &""
	_refresh()


## Before the change: the action that gets this key, and the one that gives it away, if there is one.
func _get_actions_to_change(action: StringName, event: InputEvent) -> Array[StringName]:
	var actions: Array[StringName] = [action]
	for other: StringName in Settings.ACTIONS:
		if other != action and Settings.key_name(other) == Settings.name_of(event):
			actions.append(other)
			break
	return actions


# Everything as it was


func _ask_for_reset() -> void:
	_footer.visible = false
	_question.visible = true
	_no.grab_focus()


func _close_question() -> void:
	_question.visible = false
	_footer.visible = true
	_reset.grab_focus()


func _reset_all() -> void:
	Settings.reset()
	Settings.save()
	_close_question()
	_say(NOTE_RESET)


# Samples


## The way subtitles look in the game, so the size can be judged.
func _show_sample_subtitle() -> void:
	var line: Lines.Line = Lines.find(SAMPLE_LINE)
	(%SubtitleName as Label).text = Lines.name_for(line.speaker) + ":"
	(%SubtitleText as Label).text = line.text
	for label: Label in [%SubtitleName, %SubtitleText]:
		label.add_theme_font_size_override(&"font_size", roundi(VoicePlayer.TALK_LETTER_SIZE * Settings.text_scale))
	# It keeps its place, so nothing below it moves.
	(%SubtitleSample as Control).modulate.a = 1.0 if Settings.subtitles_on else 0.0


## The same for the captions of sounds.
func _show_sample_caption() -> void:
	var text: Label = %CaptionText
	text.text = Captions.text_of(SAMPLE_CAPTION, SAMPLE_SIDE)
	text.add_theme_font_size_override(&"font_size", roundi(Captions.LETTER_SIZE * Settings.text_scale))
	(%CaptionSample as Control).modulate.a = 1.0 if Settings.captions_on else 0.0


func _show_test_picture() -> void:
	var signs: Array[Node] = %Signs.get_children()
	for index: int in signs.size():
		var shade: Color = SIGNS[index] * Settings.brightness * Settings.brightness
		(signs[index] as ColorRect).color = Color(shade, 1.0)


func _on_let_go(has_changed: bool) -> void:
	_is_dragging = false
	if has_changed:
		_play_sample()


func _play_sample() -> void:
	_voice_sample.stop()
	_effect_sample.stop()
	if _changed_volume == &"volume_voice":
		var recording: String = Lines.find(SAMPLE_LINE).audio
		if ResourceLoader.exists(recording):
			_voice_sample.stream = load(recording) as AudioStream
			_voice_sample.play()
	elif _changed_volume in [&"volume_master", &"volume_effects"]:
		Sounds.play(_effect_sample, SAMPLE_EFFECT)
	_changed_volume = &""


func _on_focus_changed(control: Control) -> void:
	if is_visible_in_tree() and is_ancestor_of(control):
		_play_menu_sound(&"menu_move")


func _play_menu_sound(sound: StringName) -> void:
	if _sounds_on:
		Sounds.play(_menu_sound, sound)
