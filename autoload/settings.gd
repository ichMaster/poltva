extends Node
## What the player has set in the settings menu: language, keys, mouse, sound, subtitles, display. Whoever
## needs a value reads it here and listens to "changed". Nothing here belongs to the game that is
## being played, so it is kept in a file of its own.
##
## The app calls load_file() when it starts. Tests and tools do without the file and get the
## values of the project.

## Any value has changed, also a key.
signal changed

enum Press { HOLD, TOGGLE }

const SETTINGS_FILE: String = "user://settings.cfg"
## The actions of the game in the input map, in the order of the menu.
const PLAY_ACTIONS: Array[StringName] = [
	&"move_forward", &"move_back", &"move_left", &"move_right", &"run", &"crouch", &"interact",
	&"lamp", &"crank", &"shoot", &"strike", &"holster", &"map", &"answer_1", &"answer_2", &"answer_3",
]
## Those that change a setting while the game is played, see QuickSettings. In the menu two of them
## stand beside each other.
const QUICK_ACTIONS: Array[StringName] = [
	&"volume_down", &"volume_up", &"music_down", &"music_up", &"voice_down", &"voice_up",
	&"brightness_down", &"brightness_up", &"mouse_slower", &"mouse_faster",
	&"sound_switch", &"fullscreen_switch", &"subtitles_switch", &"captions_switch", &"key_list",
]
## All that the player can give other keys.
const ACTIONS: Array[StringName] = PLAY_ACTIONS + QUICK_ACTIONS
## A file from before the QUICK_ACTIONS can have given one of their keys to the game. Then the action
## gets the first of these that is free. No debug key is among them. There are more of them than
## PLAY_ACTIONS, so one is always free.
const SPARE_KEYS: Array[Key] = [
	KEY_K, KEY_L, KEY_J, KEY_G, KEY_P, KEY_O, KEY_I, KEY_V, KEY_X, KEY_Z, KEY_SLASH, KEY_BACKSLASH,
	KEY_F5, KEY_F6, KEY_F7, KEY_F8, KEY_F9, KEY_F10, KEY_F11, KEY_F12,
]
## The languages of the texts and of the voices. Each has its file in texts/ and its fields in data/lines.json.
const LANGUAGES: Array[String] = ["uk", "en"]
## The language in which the game was made, and the only one before version 1.1.0.
const FIRST_LANGUAGE: String = "uk"
## What each language is called in itself. These names are the same whichever language is chosen, so
## that everybody finds the own one.
const LANGUAGE_NAMES: Dictionary[String, String] = {"uk": "Українська", "en": "English"}
## The sizes of the subtitles to choose from.
const TEXT_SCALES: Array[float] = [1.0, 1.25, 1.5]
## The smallest and the largest value of each number, and the step between two of them.
const RANGES: Dictionary[StringName, Array] = {
	&"mouse_sensitivity": [0.2, 3.0, 0.1],
	&"volume_master": [0.0, 1.0, 0.05],
	&"volume_voice": [0.0, 1.0, 0.05],
	&"volume_effects": [0.0, 1.0, 0.05],
	&"volume_music": [0.0, 1.0, 0.05],
	&"brightness": [0.7, 1.5, 0.05],
}

## Everything the file holds besides the keys. Each is a variable below.
const VALUES: Array[StringName] = [
	&"mouse_sensitivity", &"invert_y", &"run_press", &"crouch_press", &"volume_master",
	&"volume_voice", &"volume_effects", &"volume_music", &"subtitles_on", &"captions_on",
	&"text_scale", &"fullscreen", &"brightness", &"head_bob", &"language",
]
const VALUES_SECTION: String = "values"
## Here an action has "key" and the code of the place on the keyboard, so that it works with a
## Ukrainian layout too, or "mouse" and the number of the button.
const KEYS_SECTION: String = "keys"
const KEY_WORD: String = "key"
const MOUSE_WORD: String = "mouse"
## The only lines that are read. ConfigFile would make any object that a file describes, scripts
## included, and complain about every mistake in the log. Longer numbers do too.
const HARMLESS_LINE: String = "^(\\[[a-z]+\\]|[a-z0-9_]+=(true|false|-?\\d{1,9}(\\.\\d{1,20})?(e-\\d{1,2})?|\"[a-z0-9 ]*\"))$"

## Which volume each bus follows. The other buses lie below these.
const BUSES: Dictionary[StringName, StringName] = {
	&"Master": &"volume_master", &"World": &"volume_effects", &"Own": &"volume_effects",
	&"Voice": &"volume_voice", &"Music": &"volume_music",
}

## The keys of a keyboard: the first and the last code of each group.
const KEY_GROUPS: Array[Array] = [
	[KEY_SPACE, KEY_QUOTELEFT], [KEY_YEN, KEY_YEN], [KEY_SECTION, KEY_SECTION],
	[KEY_TAB, KEY_F35], [KEY_KP_MULTIPLY, KEY_KP_9],
]
## Esc is the pause menu, and the others are for whoever checks the level.
const TAKEN_KEYS: Array[Key] = [KEY_ESCAPE, KEY_F1, KEY_F2, KEY_F3, KEY_F4]
## The wheel is missing: it cannot be held. The names are keys of texts/.
const MOUSE_NAMES: Dictionary[MouseButton, String] = {
	MOUSE_BUTTON_LEFT: "KEY_MOUSE_LEFT", MOUSE_BUTTON_RIGHT: "KEY_MOUSE_RIGHT",
	MOUSE_BUTTON_MIDDLE: "KEY_MOUSE_MIDDLE", MOUSE_BUTTON_XBUTTON1: "KEY_MOUSE_SIDE_1",
	MOUSE_BUTTON_XBUTTON2: "KEY_MOUSE_SIDE_2",
}
## Keys whose name in the engine is not what a player reads. A sign that is easily overlooked in
## "… – Взяти" has its name, as a key of texts/.
const KEY_NAMES: Dictionary[Key, String] = {
	KEY_SPACE: "KEY_NAME_SPACE", KEY_UP: "↑", KEY_DOWN: "↓", KEY_LEFT: "←", KEY_RIGHT: "→",
	KEY_ESCAPE: "Esc", KEY_CAPSLOCK: "Caps Lock", KEY_PAGEUP: "Page Up", KEY_PAGEDOWN: "Page Down",
	KEY_COMMA: "KEY_NAME_COMMA", KEY_PERIOD: "KEY_NAME_PERIOD", KEY_SEMICOLON: "KEY_NAME_SEMICOLON",
	KEY_APOSTROPHE: "KEY_NAME_APOSTROPHE", KEY_MINUS: "KEY_NAME_MINUS", KEY_EQUAL: "=", KEY_SLASH: "/",
	KEY_BACKSLASH: "\\", KEY_BRACKETLEFT: "[", KEY_BRACKETRIGHT: "]", KEY_QUOTELEFT: "`",
	KEY_SECTION: "§", KEY_YEN: "¥", KEY_KP_ENTER: "Num Enter", KEY_KP_ADD: "Num +",
	KEY_KP_SUBTRACT: "Num −", KEY_KP_MULTIPLY: "Num *", KEY_KP_DIVIDE: "Num /", KEY_KP_PERIOD: "Num .",
}

## Where the settings are kept. Empty: nowhere.
var file: String = ""

## Turns the view more or less than usual, 1 is usual.
var mouse_sensitivity: float = 1.0
## The mouse pushed forward looks down.
var invert_y: bool = false
var run_press: Press = Press.HOLD
## TOGGLE: a short press keeps her crouched until the next one, and a longer one crouches only as
## long as the key is held. HOLD: only as long as it is held.
var crouch_press: Press = Press.TOGGLE
## From 0 to 1.
var volume_master: float = 1.0
var volume_voice: float = 1.0
var volume_effects: float = 1.0
var volume_music: float = 1.0
## Off silences everything, also in the menus, and leaves the volumes as they are. It is not in the
## file, so that nobody starts the game in silence without knowing why.
var sound_on: bool = true
var subtitles_on: bool = true
## Texts for important sounds: the bell, rising water, a feeler nearby.
var captions_on: bool = false
## One of TEXT_SCALES.
var text_scale: float = 1.0
## A window of 1920 x 1080 is larger than what the usual screen of a PC has room for.
var fullscreen: bool = OS.has_feature("windows")
## 1 is as the pictures are made.
var brightness: float = 1.0
var head_bob: bool = true
## One of LANGUAGES. Tests and tools have the first one. The app takes the one of the system when it starts
## for the first time, see load_file().
var language: String = FIRST_LANGUAGE

## What the project has: the values above, the keys, and the loudness of the buses.
var _usual_values: Dictionary[StringName, Variant] = {}
var _usual_keys: Dictionary[StringName, Array] = {}
var _usual_volumes_db: Dictionary[StringName, float] = {}
## The names of the keys as they are now. Hints ask for them all the time.
var _key_names: Dictionary[StringName, String] = {}
## The language of this run only and the one that the file keeps meanwhile, see speak_for_now(). Empty: there is none.
var _language_for_now: String = ""
var _kept_language: String = ""
## What this script has made of the window last. The player can change it past the settings.
var _is_fullscreen: bool = false
## The window of the game. Without a screen it does not tell its mode, so tests put another here.
@onready var _window: Window = get_window()


func _ready() -> void:
	for value: StringName in VALUES:
		_usual_values[value] = get(value)
	for action: StringName in ACTIONS:
		_usual_keys[action] = InputMap.action_get_events(action)
	for bus: StringName in BUSES:
		_usual_volumes_db[bus] = AudioServer.get_bus_volume_db(AudioServer.get_bus_index(bus))
	TranslationServer.set_locale(language)


## Reads the file and applies everything. A missing or broken file leaves the usual values. Without a
## file this is the first start: the language is that of the system, and the file is written. A file that
## names no language comes from version 1.0.0, which spoke only the first one. That version wrote the file only
## when a setting was changed, so without a file somebody who has a saved game comes from there too.
func load_file(has_saved_game: bool = false) -> void:
	_put_usual_back()
	_language_for_now = ""
	var is_first_start: bool = not file.is_empty() and not FileAccess.file_exists(file)
	if is_first_start and not has_saved_game:
		language = language_for(OS.get_locale_language())
	var content: ConfigFile = _read_file()
	for value: StringName in VALUES:
		if content.has_section_key(VALUES_SECTION, value):
			var read: Variant = content.get_value(VALUES_SECTION, value)
			if _is_possible(value, read):
				set(value, read)
	# One after the other, so no two actions have the same key, whatever the file says.
	for action: StringName in ACTIONS:
		if content.has_section_key(KEYS_SECTION, action):
			var event: InputEvent = _event_from(str(content.get_value(KEYS_SECTION, action)))
			if can_be_key(event):
				_give_key(action, event)
	for action: StringName in QUICK_ACTIONS:
		if not content.has_section_key(KEYS_SECTION, action):
			_keep_off_old_keys(action)
	_apply()
	if is_first_start:
		_write_file()
	changed.emit()


## Applies what has been set and writes the file. The menu calls it after each change.
func save() -> void:
	if language != _language_for_now:
		_language_for_now = ""
	_apply()
	if not file.is_empty():
		_write_file()
	changed.emit()


## Applies what has been set without writing the file: for a value that changes as long as a key is
## held. save() has to follow when it is let go.
func apply() -> void:
	_apply()
	changed.emit()


## Speaks this language until the app is closed. The file keeps the one from before until the player chooses
## another.
func speak_for_now(spoken: String) -> void:
	_kept_language = language
	_language_for_now = spoken
	language = spoken
	apply()


## From the window to the whole screen, or back. What counts is how the window is now: the player can
## have changed it past the settings.
func switch_fullscreen() -> void:
	_is_fullscreen = _window.mode in [Window.MODE_FULLSCREEN, Window.MODE_EXCLUSIVE_FULLSCREEN]
	fullscreen = not _is_fullscreen
	save()


## All values and keys as the project has them, but the language stays. save() writes that to the file.
func reset() -> void:
	var spoken: String = language
	_put_usual_back()
	language = spoken
	_apply()
	changed.emit()


## The language for a system that has this one: its own if the game knows it, and otherwise English.
static func language_for(system_language: String) -> String:
	return system_language if system_language in LANGUAGES else "en"


## The key or button of an action as the player reads it: "E", "Shift", "ліва кнопка миші".
func key_name(action: StringName) -> String:
	if not _key_names.has(action):
		var events: Array[InputEvent] = InputMap.action_get_events(action)
		_key_names[action] = name_of(events[0]) if not events.is_empty() else ""
	return _key_names[action]


## Gives an action another key or mouse button. An action that had it before gets the key that
## this one had. Nothing happens if no action can have it, see can_be_key(). An action has one
## key: if the project gives it several, the new one stands for all of them.
func set_key(action: StringName, event: InputEvent) -> void:
	if action in ACTIONS and can_be_key(event):
		_give_key(action, event)
		changed.emit()


## Whether an action can have this key or mouse button.
static func can_be_key(event: InputEvent) -> bool:
	if event is InputEventMouseButton:
		return MOUSE_NAMES.has((event as InputEventMouseButton).button_index)
	if not event is InputEventKey:
		return false
	var code: Key = _code_of(event as InputEventKey)
	return not code in TAKEN_KEYS and KEY_GROUPS.any(
			func(group: Array) -> bool: return code >= group[0] and code <= group[1])


## The name of a key or mouse button for the player, in the language of this moment. Letters are Latin, as on
## the key itself.
static func name_of(event: InputEvent) -> String:
	if event is InputEventMouseButton:
		return TranslationServer.translate(MOUSE_NAMES.get((event as InputEventMouseButton).button_index, ""))
	if not event is InputEventKey:
		return ""
	var code: Key = _code_of(event as InputEventKey)
	if code >= KEY_KP_0 and code <= KEY_KP_9:
		return "Num %d" % (code - KEY_KP_0)
	return TranslationServer.translate(KEY_NAMES[code]) if KEY_NAMES.has(code) else OS.get_keycode_string(code)


## The place of the key on the keyboard. What is typed there depends on the layout.
static func _code_of(event: InputEventKey) -> Key:
	return event.physical_keycode if event.physical_keycode != KEY_NONE else event.keycode


func _give_key(action: StringName, event: InputEvent) -> void:
	# Without the keys that were held together with it, and for any keyboard.
	var plain: InputEvent
	if event is InputEventMouseButton:
		plain = InputEventMouseButton.new()
		(plain as InputEventMouseButton).button_index = (event as InputEventMouseButton).button_index
	else:
		plain = InputEventKey.new()
		(plain as InputEventKey).physical_keycode = _code_of(event as InputEventKey)
	plain.device = -1
	for other: StringName in ACTIONS:
		if other != action and InputMap.action_has_event(other, plain):
			_set_events(other, InputMap.action_get_events(action))
	_set_events(action, [plain])


## The file does not know this action and has given its key to the game. _give_key() has left it the
## key that the player has taken from the game: she may still press that by habit, and a mouse button
## in any case. So it gets one that has done nothing so far.
func _keep_off_old_keys(action: StringName) -> void:
	if InputMap.action_has_event(action, _usual_keys[action][0]):
		return
	for code: Key in SPARE_KEYS:
		var key: InputEventKey = InputEventKey.new()
		key.physical_keycode = code
		key.device = -1
		if not ACTIONS.any(func(other: StringName) -> bool: return InputMap.action_has_event(other, key)):
			_set_events(action, [key])
			return


func _set_events(action: StringName, events: Array) -> void:
	# This ends the action too, if its key is down at this moment.
	InputMap.action_erase_events(action)
	for event: InputEvent in events:
		InputMap.action_add_event(action, event)
	_key_names.erase(action)


func _put_usual_back() -> void:
	for value: StringName in VALUES:
		set(value, _usual_values[value])
	sound_on = true
	for action: StringName in ACTIONS:
		_set_events(action, _usual_keys[action])


func _apply() -> void:
	if TranslationServer.get_locale() != language:
		_key_names.clear()
		TranslationServer.set_locale(language)
	for bus: StringName in BUSES:
		var volume: float = get(BUSES[bus])
		var index: int = AudioServer.get_bus_index(bus)
		AudioServer.set_bus_mute(index, volume <= 0.0 or (bus == &"Master" and not sound_on))
		# Squared, because half the pressure still sounds nearly as loud as before.
		AudioServer.set_bus_volume_db(index, _usual_volumes_db[bus] + linear_to_db(maxf(volume * volume, 0.0001)))
	if fullscreen != _is_fullscreen:
		_is_fullscreen = fullscreen
		_window.mode = Window.MODE_FULLSCREEN if fullscreen else Window.MODE_WINDOWED


# The file


func _write_file() -> void:
	var content: ConfigFile = ConfigFile.new()
	for value: StringName in VALUES:
		content.set_value(VALUES_SECTION, value, get(value))
	if language == _language_for_now:
		content.set_value(VALUES_SECTION, &"language", _kept_language)
	for action: StringName in ACTIONS:
		var event: InputEvent = InputMap.action_get_events(action)[0]
		if event is InputEventMouseButton:
			content.set_value(KEYS_SECTION, action, "%s %d" % [MOUSE_WORD, (event as InputEventMouseButton).button_index])
		else:
			content.set_value(KEYS_SECTION, action, "%s %d" % [KEY_WORD, _code_of(event as InputEventKey)])
	if content.save(file) != OK:
		push_warning("Settings: cannot save to %s" % file)


## What can be used of the file. Empty if there is none.
func _read_file() -> ConfigFile:
	var content: ConfigFile = ConfigFile.new()
	if file.is_empty() or not FileAccess.file_exists(file):
		return content
	var bytes: PackedByteArray = FileAccess.get_file_as_bytes(file)
	# The engine reports letters that are none. This script writes nothing but ASCII.
	for index: int in bytes.size():
		if bytes[index] > 126 or (bytes[index] < 32 and bytes[index] != 10):
			bytes[index] = 32
	var harmless: RegEx = RegEx.create_from_string(HARMLESS_LINE)
	var lines: PackedStringArray = PackedStringArray()
	var written: PackedStringArray = bytes.get_string_from_ascii().split("\n")
	# Every whole line has an end. Without one it was cut off, perhaps in the middle of a number.
	for line: String in written.slice(0, -1):
		if harmless.search(line.strip_edges()) != null:
			lines.append(line.strip_edges())
	content.parse("\n".join(lines))
	return content


## Whether the value read from the file is one that the menu could have set.
func _is_possible(value: StringName, read: Variant) -> bool:
	if value == &"language":
		return read is String and read in LANGUAGES
	if _usual_values[value] is bool:
		return read is bool
	if not (read is float or read is int):
		return false
	if value == &"text_scale":
		return TEXT_SCALES.has(float(read))
	if RANGES.has(value):
		return read >= RANGES[value][0] and read <= RANGES[value][1]
	return read is int and read in Press.values()


## The key or button that a text of the file names, or null.
static func _event_from(text: String) -> InputEvent:
	var words: PackedStringArray = text.split(" ")
	if words.size() != 2 or not words[1].is_valid_int() or words[1].length() > 9:
		return null
	if words[0] == KEY_WORD:
		var key: InputEventKey = InputEventKey.new()
		key.physical_keycode = int(words[1]) as Key
		return key
	if words[0] == MOUSE_WORD:
		var button: InputEventMouseButton = InputEventMouseButton.new()
		button.button_index = int(words[1]) as MouseButton
		return button
	return null
