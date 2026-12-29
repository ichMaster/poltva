class_name QuickSettings
extends CanvasLayer
## Keys that change a setting while the game goes on: the volumes, the brightness, the mouse, the
## subtitles, the window. After each press a small display in the upper right corner tells what has
## changed and which keys do that. Tab shows and hides the list of all keys at the left side, and at
## the beginning of a new game a line in the lower left corner tells that there is one.
##
## The values belong to Settings, and the file is written when a key is let go. During a pause this
## scene stands still and is not seen, so the menus never share a key with it. In the introduction
## and in the final shots only the display is there.
##
## The time is counted in physics steps, as in the other hints.
##
## All texts here are keys of texts/. They are written anew with every change of the settings, so also
## when the language changes.


## A number that two keys change.
class Dial:
	var setting: StringName
	var title: String
	## So much with every press. A step of the slider in the menu may be smaller.
	var step: float
	var less: StringName
	var less_text: String
	var more: StringName
	var more_text: String

	func _init(of: StringName, named: String, by: float, down: StringName, down_text: String, up: StringName, up_text: String) -> void:
		setting = of
		title = named
		step = by
		less = down
		less_text = down_text
		more = up
		more_text = up_text


## Something that is on or off.
class Switch:
	var setting: StringName
	var title: String
	var action: StringName
	## What the display says about it, and what the key does then.
	var on_text: String
	var off_text: String
	var turn_on_text: String
	var turn_off_text: String

	func _init(of: StringName, named: String, by: StringName, states: PackedStringArray, turns: PackedStringArray) -> void:
		setting = of
		title = named
		action = by
		on_text = states[0]
		off_text = states[1]
		turn_on_text = turns[0]
		turn_off_text = turns[1]


## Over the dark of the introduction and of the end and over the texts of the player, which are
## before this scene in the tree. Below the subtitles and the captions.
const SCREEN_LAYER: int = 2
const LIST_ACTION: StringName = &"key_list"
const SOUND: StringName = &"sound_on"
const HINT: String = "HINT_KEYS"
const ON_OFF: PackedStringArray = ["QUICK_ON", "QUICK_OFF"]
const TURN_ON_OFF: PackedStringArray = ["QUICK_TURN_ON", "QUICK_TURN_OFF"]
const TURN_SOUND_ON: String = "QUICK_TURN_SOUND_ON"

## The sizes of the letters for Settings.text_scale 1.
const DISPLAY_LETTER_SIZE: int = 24
const HINT_LETTER_SIZE: int = 26
const LIST_LETTER_SIZE: int = 20
## The keys on the display, the list and the line about it have smaller letters where names such as
## that of a mouse button leave no room, but no smaller ones than this.
const LEAST_LETTER_SIZE: int = 14
## The display is always so wide, and so much wider for letters twice as large. It ends before the
## captions in the middle of the upper edge begin.
const DISPLAY_WIDTH: float = 400.0
const DISPLAY_GROWS: float = 100.0
## Farther to the right the hint of the lamp can begin.
const HINT_WIDTH: float = 560.0
## The list ends so far above the lower edge at least.
const LIST_ABOVE_EDGE: float = 24.0
## It begins here. The text of the debug keys stands in the same corner, if the app has it.
const LIST_TOP: float = 24.0
const LIST_TOP_BELOW_DEBUG_KEYS: float = 216.0

@export_group("Held key")
## A held key goes on after this time, and then takes so long for each step.
@export var repeats_after_s: float = 0.4
@export var repeats_every_s: float = 0.1

@export_group("Shown")
## How long the display stands after the last change.
@export var shown_s: float = 2.0
## The line about the list comes so long after she can walk, and goes when the list has been opened
## or after this time.
@export var hint_after_s: float = 2.0
@export var hint_shown_s: float = 60.0

var _dials: Array[Dial] = [
	Dial.new(&"volume_master", "QUICK_VOLUME", 0.1, &"volume_down", "QUICK_QUIETER", &"volume_up", "QUICK_LOUDER"),
	Dial.new(&"volume_music", "QUICK_MUSIC", 0.1, &"music_down", "QUICK_QUIETER", &"music_up", "QUICK_LOUDER"),
	Dial.new(&"volume_voice", "QUICK_VOICES", 0.1, &"voice_down", "QUICK_QUIETER", &"voice_up", "QUICK_LOUDER"),
	Dial.new(&"brightness", "QUICK_BRIGHTNESS", 0.1, &"brightness_down", "QUICK_DARKER", &"brightness_up", "QUICK_BRIGHTER"),
	Dial.new(&"mouse_sensitivity", "QUICK_MOUSE", 0.1, &"mouse_slower", "QUICK_SLOWER", &"mouse_faster", "QUICK_FASTER"),
]
var _switches: Array[Switch] = [
	Switch.new(SOUND, "QUICK_SOUND", &"sound_switch", ON_OFF, TURN_ON_OFF),
	Switch.new(&"subtitles_on", "QUICK_SUBTITLES", &"subtitles_switch", ON_OFF, TURN_ON_OFF),
	Switch.new(&"captions_on", "QUICK_CAPTIONS", &"captions_switch", ON_OFF, TURN_ON_OFF),
	Switch.new(&"fullscreen", "QUICK_GAME", &"fullscreen_switch", ["QUICK_IS_FULLSCREEN", "QUICK_IS_WINDOWED"], ["QUICK_TO_FULLSCREEN", "QUICK_TO_WINDOW"]),
]

## The action whose key is down, its dial, and up or down.
var _held: StringName = &""
var _held_dial: Dial
var _direction: float = 0.0
var _until_repeat_s: float = 0.0
## What the display tells: a dial or a switch.
var _shown_dial: Dial
var _shown_switch: Switch
var _shown_left_s: float = 0.0
## The line about the list has been there, or is not needed.
var _is_hint_over: bool = false
var _playing_s: float = 0.0
## The size of the texts that the list has been fitted to.
var _list_scale: float = 0.0

@onready var _display: Control = %Display
@onready var _title: Label = %Title
@onready var _value: Label = %Value
@onready var _bar: ProgressBar = %Bar
@onready var _caps: Array[Label] = [%FirstCap, %SecondCap]
@onready var _words: Array[Label] = [%FirstWord, %SecondWord]
@onready var _list_plate: Control = %ListPlate
@onready var _list: KeyList = %KeyList
@onready var _hint: Label = %Hint


## The player is ready before this scene, so a saved game goes on already. Whoever has played before
## knows the list.
func _ready() -> void:
	layer = SCREEN_LAYER
	_is_hint_over = QuestState.get_played_s() > 0.0
	Settings.changed.connect(_on_settings_changed)
	_list.names_changed.connect(_fit_list)
	get_viewport().size_changed.connect(_fit_list)
	QuestState.level_ended.connect(_on_level_ended)
	_display.hide()
	_list_plate.hide()
	_hint.hide()
	_on_settings_changed()


## A key can still be down when the level is left.
func _exit_tree() -> void:
	_let_go()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PAUSED:
		_let_go()
		hide()
	elif what == NOTIFICATION_UNPAUSED:
		show()


## This scene stands behind the introduction in the tree, so it hears of a key before it. What has
## been used here is no key for anybody else: it does not call up the text about skipping either.
func _input(event: InputEvent) -> void:
	if not (event is InputEventKey or event is InputEventMouseButton):
		return
	for action: StringName in Settings.QUICK_ACTIONS:
		if event.is_action_pressed(action) and _use(action):
			get_viewport().set_input_as_handled()
			return


func _physics_process(delta: float) -> void:
	if not _held.is_empty():
		_go_on_turning(delta)
	elif _display.visible:
		_shown_left_s -= delta
		_display.visible = _shown_left_s > 0.0
	if not _is_hint_over and not QuestState.is_in_intro():
		_playing_s += delta
		_is_hint_over = _playing_s >= hint_after_s + hint_shown_s
		_hint.visible = _playing_s >= hint_after_s and not _is_hint_over


func is_list_open() -> bool:
	return _list_plate.visible


## Carries out what a key asks for. False if it does nothing now.
func _use(action: StringName) -> bool:
	if action == LIST_ACTION:
		return _switch_list()
	for dial: Dial in _dials:
		if action == dial.less or action == dial.more:
			_held = action
			_held_dial = dial
			_direction = 1.0 if action == dial.more else -1.0
			_until_repeat_s = repeats_after_s
			_turn()
			return true
	for switch: Switch in _switches:
		if action == switch.action:
			_flip(switch)
			return true
	return false


# Changing a value


## The file is not written yet.
func _turn() -> void:
	var limits: Array = Settings.RANGES[_held_dial.setting]
	var value: float = float(Settings.get(_held_dial.setting)) + _direction * _held_dial.step
	Settings.set(_held_dial.setting, clampf(snappedf(value, limits[2]), limits[0], limits[1]))
	if _held_dial.setting == &"volume_master":
		Settings.sound_on = true
	_tell(_held_dial, null)
	Settings.apply()


func _go_on_turning(delta: float) -> void:
	if not Input.is_action_pressed(_held):
		_let_go()
		return
	_until_repeat_s -= delta
	if _until_repeat_s <= 0.0:
		_until_repeat_s += repeats_every_s
		_turn()


func _let_go() -> void:
	if not _held.is_empty():
		_held = &""
		Settings.save()


func _flip(switch: Switch) -> void:
	if switch.setting == &"fullscreen":
		Settings.switch_fullscreen()
	else:
		Settings.set(switch.setting, not Settings.get(switch.setting))
		Settings.save()
	if switch.setting == SOUND and Settings.sound_on:
		# So she sees how loud it is again.
		_tell(_dials[0], null)
	else:
		_tell(null, switch)


# The display


func _tell(dial: Dial, switch: Switch) -> void:
	_shown_dial = dial
	_shown_switch = switch
	_shown_left_s = shown_s
	_write_display()
	_display.show()


func _write_display() -> void:
	_bar.visible = _shown_dial != null
	if _shown_dial != null:
		_write_dial(_shown_dial)
	elif _shown_switch != null:
		var is_on: bool = Settings.get(_shown_switch.setting)
		_title.text = tr(_shown_switch.title)
		_value.text = tr(_shown_switch.on_text if is_on else _shown_switch.off_text)
		_write_keys([_shown_switch.action], [_shown_switch.turn_off_text if is_on else _shown_switch.turn_on_text])


func _write_dial(dial: Dial) -> void:
	var value: float = Settings.get(dial.setting)
	_title.text = tr(dial.title)
	_value.text = "%d %%" % roundi(value * 100.0)
	_bar.min_value = Settings.RANGES[dial.setting][0]
	_bar.max_value = Settings.RANGES[dial.setting][1]
	_bar.value = value
	if dial.setting.begins_with("volume_") and not Settings.sound_on:
		# She would turn it up and hear nothing.
		_write_keys([_switches[0].action], [TURN_SOUND_ON])
	else:
		_write_keys([dial.less, dial.more], [dial.less_text, dial.more_text])


func _write_keys(actions: Array[StringName], texts: PackedStringArray) -> void:
	for index: int in _caps.size():
		(_caps[index].get_parent() as Control).visible = index < actions.size()
		if index < actions.size():
			_caps[index].text = Settings.key_name(actions[index])
			_words[index].text = tr(texts[index])
	_fit_keys()


## The names of the keys must not make the display wider.
func _fit_keys() -> void:
	var room: float = _display.custom_minimum_size.x - _display.get_theme_stylebox(&"panel").get_minimum_size().x
	var letter_size: int = roundi(DISPLAY_LETTER_SIZE * Settings.text_scale)
	while _get_key_width(letter_size) > room and letter_size > LEAST_LETTER_SIZE:
		letter_size -= 1
	for label: Label in _caps + _words:
		_set_letters(label, letter_size)


## Of the wider one of the two keys, with the word beside it.
func _get_key_width(letter_size: int) -> float:
	var width: float = 0.0
	for index: int in _caps.size():
		var both: Container = _caps[index].get_parent()
		if both.visible:
			width = maxf(width, _get_width(_caps[index], letter_size) + both.get_theme_constant(&"separation")
					+ _get_width(_words[index], letter_size))
	return width


## So wide the label would be with letters of this size. Trying the sizes out on the label itself would
## leave it as wide as with the largest of them.
func _get_width(label: Label, letter_size: int) -> float:
	var letters: Vector2 = label.get_theme_font(&"font").get_string_size(label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, letter_size)
	return ceilf(letters.x) + label.get_theme_stylebox(&"normal").get_minimum_size().x


func _set_letters(label: Label, letter_size: int) -> void:
	if label.get_theme_font_size(&"font_size") != letter_size:
		label.add_theme_font_size_override(&"font_size", letter_size)


# The list of keys


## Not over the pictures of the introduction and of the end.
func _switch_list() -> bool:
	if QuestState.is_in_intro() or QuestState.is_ended():
		return false
	_list_plate.visible = not _list_plate.visible
	_is_hint_over = true
	_hint.hide()
	_fit_list()
	return true


## The letters are as large as the settings ask for, as long as the whole list has room.
func _fit_list() -> void:
	if not _list_plate.visible:
		return
	_list_scale = Settings.text_scale
	_list_plate.position.y = LIST_TOP_BELOW_DEBUG_KEYS if DebugKeys.are_on else LIST_TOP
	var room: float = get_viewport().get_visible_rect().size.y - _list_plate.position.y - LIST_ABOVE_EDGE
	_list.letter_size = roundi(LIST_LETTER_SIZE * Settings.text_scale)
	while _list_plate.get_combined_minimum_size().y > room and _list.letter_size > LEAST_LETTER_SIZE:
		_list.letter_size -= 1
	_list_plate.reset_size()


## One row in any case.
func _fit_hint() -> void:
	var letter_size: int = roundi(HINT_LETTER_SIZE * Settings.text_scale)
	while _get_width(_hint, letter_size) > HINT_WIDTH and letter_size > LEAST_LETTER_SIZE:
		letter_size -= 1
	_set_letters(_hint, letter_size)


func _on_level_ended(_choice: StringName) -> void:
	_is_hint_over = true
	_hint.hide()
	_list_plate.hide()


# Settings


func _on_settings_changed() -> void:
	_hint.text = tr(HINT) % Settings.key_name(LIST_ACTION)
	_fit_hint()
	_display.custom_minimum_size.x = DISPLAY_WIDTH + DISPLAY_GROWS * (Settings.text_scale - 1.0)
	for label: Label in [_title, _value]:
		_set_letters(label, roundi(DISPLAY_LETTER_SIZE * Settings.text_scale))
	_write_display()
	if _list_scale != Settings.text_scale:
		_fit_list()
