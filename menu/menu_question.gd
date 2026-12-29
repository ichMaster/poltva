class_name MenuQuestion
extends VBoxContainer
## Asks once before something is lost. The focus begins at the answer that changes nothing, and
## Esc gives that answer too.

signal answered(is_yes: bool)

@onready var _title: Label = $Title
@onready var _text: Label = $Text
@onready var _entries: MenuEntries = $Entries
@onready var _yes: Button = $Entries/Yes
@onready var _no: Button = $Entries/No


func _ready() -> void:
	_yes.pressed.connect(_answer.bind(true))
	_no.pressed.connect(_answer.bind(false))
	hide()


func _unhandled_input(event: InputEvent) -> void:
	if is_visible_in_tree() and event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		_answer(false)


## "yes" is what the player reads on the button that does it. Each of the three can be a key of texts/.
func ask(title: String, text: String, yes: String) -> void:
	_title.text = title
	_text.text = text
	_yes.text = yes
	show()
	_entries.take_focus(_no)


func _answer(is_yes: bool) -> void:
	hide()
	answered.emit(is_yes)
