class_name KeyList
extends GridContainer
## All keys of the game and what they do, in two groups: how to play, and what changes a setting at
## once. QuickSettings shows it beside the game, and the pause menu beside its entries.
##
## The keys have the names of this moment, also after the player has given an action another one.

## Some keys have other names now, or all words are in another language, so the list can have another
## size.
signal names_changed

## What the keys do, as keys of texts/, and their actions. Two keys that change one value stand
## together, first the one for less.
const GROUPS: Dictionary[String, Array] = {
	"LIST_GAME": [
		["LIST_WALK", &"move_forward", &"move_left", &"move_back", &"move_right"],
		["LIST_RUN", &"run"],
		["LIST_CROUCH", &"crouch"],
		["LIST_INTERACT", &"interact"],
		["LIST_LAMP", &"lamp"],
		["LIST_CRANK", &"crank"],
		["LIST_SHOOT", &"shoot"],
		["LIST_STRIKE", &"strike"],
		["LIST_HOLSTER", &"holster"],
		["LIST_MAP", &"map"],
		["LIST_ANSWERS", &"answer_1", &"answer_2", &"answer_3"],
		["LIST_PAUSE", &"pause"],
	],
	"LIST_SETTINGS": [
		["LIST_VOLUME", &"volume_down", &"volume_up"],
		["LIST_MUSIC", &"music_down", &"music_up"],
		["LIST_VOICES", &"voice_down", &"voice_up"],
		["LIST_BRIGHTNESS", &"brightness_down", &"brightness_up"],
		["LIST_MOUSE", &"mouse_slower", &"mouse_faster"],
		["LIST_SOUND", &"sound_switch"],
		["LIST_SUBTITLES", &"subtitles_switch"],
		["LIST_CAPTIONS", &"captions_switch"],
		["LIST_WINDOW", &"fullscreen_switch"],
		["LIST_THIS", &"key_list"],
	],
}
## So many letters of names stand in one line. The name of a mouse button has a line of its own.
const LINE_LETTERS: int = 16
## The title of a group is larger than the rest. The second one has some room above it.
const TITLE_SHARE: float = 1.1
const TITLE_HEIGHT: float = 1.9
## Between two keys, for letters of the size 20.
const KEYS_APART: float = 6.0

@export var letter_size: int = 20:
	set(value):
		letter_size = value
		if is_node_ready():
			_set_sizes()

var _titles: Array[Label] = []
## The keys of each row, and their actions.
var _keys: Dictionary[VBoxContainer, Array] = {}
## The names as they are written.
var _written: Dictionary[VBoxContainer, PackedStringArray] = {}
## The language in which the list is written.
var _language: String = ""


func _ready() -> void:
	columns = 2
	for title: String in GROUPS:
		_add_title(title)
		for row: Array in GROUPS[title]:
			_add_row(row[0] as String, row.slice(1))
	Settings.changed.connect(_write_names)
	_write_names()


func _add_title(title: String) -> void:
	var label: Label = _add_label(self, title, &"MenuHeading")
	label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	_titles.append(label)
	_add(self, Control.new())


func _add_row(what: String, actions: Array) -> void:
	var lines: VBoxContainer = VBoxContainer.new()
	lines.add_theme_constant_override(&"separation", get_theme_constant(&"v_separation"))
	_add(self, lines)
	_keys[lines] = actions
	_add_label(self, what)


func _add_label(parent: Node, text: String, kind: StringName = &"") -> Label:
	var label: Label = Label.new()
	label.text = text
	label.theme_type_variation = kind
	_add(parent, label)
	return label


## Nothing here takes the mouse from the game.
func _add(parent: Node, control: Control) -> void:
	control.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(control)


## Only the rows that have changed: the value of a held key changes ten times a second.
func _write_names() -> void:
	# The words beside the keys translate themselves.
	var has_changed: bool = _language != Settings.language
	_language = Settings.language
	for lines: VBoxContainer in _keys:
		var names: PackedStringArray = []
		for action: StringName in _keys[lines]:
			names.append(Settings.key_name(action))
		if _written.get(lines, PackedStringArray()) != names:
			_written[lines] = names
			_write_row(lines, names)
			has_changed = true
	if has_changed:
		_set_sizes()
		names_changed.emit()


func _write_row(lines: VBoxContainer, names: PackedStringArray) -> void:
	for line: Node in lines.get_children():
		lines.remove_child(line)
		line.queue_free()
	var line: HBoxContainer = null
	var letters: int = 0
	for key: String in names:
		letters += key.length()
		if line == null or letters > LINE_LETTERS:
			line = HBoxContainer.new()
			_add(lines, line)
			letters = key.length()
		_add_label(line, key, &"KeyCap")


func _set_sizes() -> void:
	for label: Label in find_children("*", "Label", true, false):
		label.add_theme_font_size_override(&"font_size", letter_size)
	for title: Label in _titles:
		title.add_theme_font_size_override(&"font_size", roundi(letter_size * TITLE_SHARE))
		title.custom_minimum_size.y = roundf(letter_size * TITLE_HEIGHT) if title != _titles[0] else 0.0
	for lines: VBoxContainer in _keys:
		for line: HBoxContainer in lines.get_children():
			line.add_theme_constant_override(&"separation", roundi(KEYS_APART * letter_size / 20.0))
