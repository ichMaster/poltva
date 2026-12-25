class_name MenuEntries
extends VBoxContainer
## Buttons below each other that lead to the same with the mouse and with the keyboard: the one
## under the mouse takes the focus, so there is never a second one that looks chosen. The arrows
## go round at both ends.

const BUS: StringName = &"Own"
const MOVE_SOUND: StringName = &"menu_move"
const CHOOSE_SOUND: StringName = &"menu_choose"

## The focus is being set by the menu and not by the player.
var _is_silent: bool = false

@onready var _sound: AudioStreamPlayer = AudioStreamPlayer.new()


func _ready() -> void:
	_sound.bus = BUS
	add_child(_sound)
	for button: Button in _get_buttons():
		button.mouse_entered.connect(_on_mouse_entered.bind(button))
		button.focus_entered.connect(_on_focus_entered)
		button.pressed.connect(_on_pressed)


## Puts the focus on a button, or on the first one. Call it whenever the buttons have been shown.
func take_focus(button: Button = null) -> void:
	var shown: Array[Button] = _get_buttons().filter(func(each: Button) -> bool: return each.visible)
	for index: int in shown.size():
		var before: NodePath = shown[index].get_path_to(shown[index - 1])
		var after: NodePath = shown[index].get_path_to(shown[(index + 1) % shown.size()])
		shown[index].focus_neighbor_top = before
		shown[index].focus_previous = before
		shown[index].focus_neighbor_bottom = after
		shown[index].focus_next = after
	_is_silent = true
	(button if button != null and button.visible else shown[0]).grab_focus()
	_is_silent = false


func _get_buttons() -> Array[Button]:
	var result: Array[Button] = []
	result.assign(find_children("*", "Button", true, false))
	return result


func _on_mouse_entered(button: Button) -> void:
	if not button.has_focus():
		button.grab_focus()


func _on_focus_entered() -> void:
	if not _is_silent:
		Sounds.play(_sound, MOVE_SOUND)


func _on_pressed() -> void:
	Sounds.play(_sound, CHOOSE_SOUND)
