class_name Credits
extends Control
## Runs after the final shot, or from the main menu, and leads to the main menu.
##
## The licence of the engine has to be shown with the game. It stands at the end of the credits.
## The licences of the parts that the engine is made of are many times longer, so they have a
## page of their own, which stops the credits as long as it is open.

## Pixels of the picture in a second.
@export var speed: float = 75.0
## With the arrow down. The arrow up goes back at the same speed.
@export var fast_speed: float = 700.0
## One step of the mouse wheel, pixels.
@export var wheel_step: float = 90.0
## Where the picture comes out of the dark, as shares of the width. The text is wider than the
## entries of the main menu, so the dark reaches further here.
@export var dark_until: Vector2 = Vector2(0.4, 0.85)

@onready var _picture: CanvasItem = $Backdrop/Picture
@onready var _roll: Control = %Roll
@onready var _accent: Label = %Accent
@onready var _licence: Label = %Licence
@onready var _bar: Control = %Bar
@onready var _to_licences: Button = %ToLicences
@onready var _to_menu: Button = %ToMenu
@onready var _page: Control = %Page
@onready var _page_text: RichTextLabel = %PageText
@onready var _close: Button = %Close


func _ready() -> void:
	MousePointer.set_caught(false)
	(_picture.material as ShaderMaterial).set_shader_parameter(&"dark_until", dark_until)
	_licence.text = Engine.get_license_text().strip_edges()
	Settings.changed.connect(_show_accent)
	_show_accent()
	_roll.position.y = size.y
	_to_licences.pressed.connect(_open_licences)
	_to_menu.pressed.connect(_leave)
	_close.pressed.connect(_close_licences)
	_page.hide()
	_to_menu.grab_focus()


func _process(delta: float) -> void:
	if _page.visible:
		return
	var way: float = speed
	if Input.is_action_pressed(&"ui_down"):
		way = fast_speed
	elif Input.is_action_pressed(&"ui_up"):
		way = -fast_speed
	_move(way * delta)
	if _roll.position.y + _roll.size.y < 0.0:
		_leave()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed(&"pause"):
		get_viewport().set_input_as_handled()
		if _page.visible:
			_close_licences()
		else:
			_leave()
		return
	var button: InputEventMouseButton = event as InputEventMouseButton
	if button != null and button.pressed and not _page.visible:
		if button.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_move(wheel_step)
		elif button.button_index == MOUSE_BUTTON_WHEEL_UP:
			_move(-wheel_step)


## Every part of the engine that comes from others, with its authors and its licence, and then
## the text of each licence.
static func describe_licences() -> String:
	var rows: PackedStringArray = PackedStringArray()
	for component: Dictionary in Engine.get_copyright_info():
		rows.append(str(component["name"]))
		for part: Dictionary in component["parts"]:
			for owner_of_part: String in part["copyright"]:
				rows.append("    © %s" % owner_of_part)
			rows.append("    %s" % part["license"])
		rows.append("")
	var licences: Dictionary = Engine.get_license_info()
	for title: String in licences:
		rows.append_array(["", title, "", str(licences[title]), ""])
	return "\n".join(rows)


## Only the English voices have an accent.
func _show_accent() -> void:
	_accent.visible = Settings.language == "en"


## Not beyond the beginning: the first line then stands at the lower edge.
func _move(way: float) -> void:
	_roll.position.y = minf(_roll.position.y - way, size.y)


func _open_licences() -> void:
	if _page_text.text.is_empty():
		_page_text.text = describe_licences()
	_bar.hide()
	_page.show()
	_page_text.grab_focus()


func _close_licences() -> void:
	_page.hide()
	_bar.show()
	_to_licences.grab_focus()


func _leave() -> void:
	set_process(false)
	App.open_menu(get_tree())
