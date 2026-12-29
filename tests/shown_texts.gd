class_name ShownTexts
extends RefCounted
## Reads what can be read on the screen now, from all nodes below a node, and measures it: which text is cut off,
## which one stands outside of the window, and which one covers another text, a plate, a button or a slider.
##
## It works without a window as well: the engine places labels and letters there too.


## One text on the screen.
class Shown:
	var node: Node
	## Where the node is in the tree.
	var place: String
	## What is read, in the language of the moment.
	var text: String
	## Where the letters of each row are on the screen. Empty for a text with pages of its own.
	var rows: Array[Rect2] = []
	## Beyond this nothing of it is drawn.
	var frame: Rect2
	var layer: int = 0
	var number: int = 0
	## Something that fills the screen lies over it.
	var is_covered: bool = false


## Something that a text may stand on, but not beside its edge or across it.
class Plate:
	var node: Control
	var place: String
	var rect: Rect2
	var layer: int = 0
	var number: int = 0
	var is_covered: bool = false


## Kinds of controls with texts that _text_of() does not read. The game has none of them. Whoever adds one adds it
## there too, or its texts would be left out of the tests.
const UNREAD_KINDS: Array[String] = [
	"OptionButton", "ItemList", "Tree", "TabBar", "TabContainer", "TextEdit", "MenuBar", "SpinBox", "ColorPicker", "FoldableContainer",
]
## Something less solid than this lets the text behind it be read.
const SOLID: float = 0.8
## A text with less than this of its strength is not seen.
const SEEN: float = 0.02
## The highest and the lowest places that letters reach, above and below the line on which they stand, for letters of
## the size 1. The box of a letter in the engine is higher, and boxes of two rows can touch without any letter doing so.
const LETTERS_UP: float = 0.76
const LETTERS_DOWN: float = 0.22
## So much two things may share. Less is the softness of the edges.
const TOUCH: float = 1.5
## Longer texts have a page of their own and are only read.
const MOST_LETTERS: int = 3000
const FAR: float = 100000.0

var texts: Array[Shown] = []
## Nodes of the kinds above.
var unread: PackedStringArray = []

var _plates: Array[Plate] = []
## What fills the screen: its layer and its number.
var _covers: Array[Vector2i] = []
var _screen: Rect2
var _count: int = 0


## "without" is left out with everything below it.
static func read(root: Node, without: Array[Node] = []) -> ShownTexts:
	var shown: ShownTexts = ShownTexts.new()
	shown._screen = root.get_viewport().get_visible_rect()
	shown._look_at(root, 1.0, shown._screen.grow(FAR), 0, without)
	for text: Shown in shown.texts:
		text.is_covered = shown._is_behind_cover(text.layer, text.number)
	for plate: Plate in shown._plates:
		plate.is_covered = shown._is_behind_cover(plate.layer, plate.number)
	return shown


## All texts, also those behind something else.
func get_all() -> PackedStringArray:
	var all: PackedStringArray = []
	for shown: Shown in texts:
		all.append(shown.text)
	return all


# What is wrong with it, in words


func find_faults() -> PackedStringArray:
	var faults: PackedStringArray = []
	var seen: Array[Shown] = texts.filter(func(shown: Shown) -> bool: return not shown.is_covered)
	for index: int in seen.size():
		var shown: Shown = seen[index]
		var cut: String = _find_cut(shown)
		if cut != "":
			faults.append("%s is cut off: %s" % [_name(shown), cut])
		if not _rolls(shown) and not shown.rows.all(func(row: Rect2) -> bool: return _screen.grow(TOUCH).encloses(row)):
			faults.append("%s reaches out of the window: %s" % [_name(shown), _around(shown.rows)])
		for other: Shown in seen.slice(index + 1):
			if _rolls(shown) == _rolls(other) and _meet(shown.rows, other.rows):
				faults.append("%s and %s lie over each other: %s, %s" % [
					_name(shown), _name(other), _around(shown.rows), _around(other.rows)])
		for plate: Plate in _plates:
			if not plate.is_covered and not _rolls(shown):
				var fault: String = _find_fault_with(shown, plate)
				if fault != "":
					faults.append(fault)
	return faults


static func _find_cut(shown: Shown) -> String:
	var label: Label = shown.node as Label
	if label != null:
		if label.autowrap_mode == TextServer.AUTOWRAP_OFF:
			var wide: float = 0.0
			for row: Rect2 in shown.rows:
				wide = maxf(wide, row.size.x)
			var room: float = label.get_global_rect().size.x
			if (label.clip_text or label.text_overrun_behavior != TextServer.OVERRUN_NO_TRIMMING) and _width_of(label) > room + TOUCH:
				return "it needs %d and has %d" % [ceili(_width_of(label)), floori(room)]
		if label.get_visible_line_count() < label.get_line_count():
			return "%d of %d rows are seen" % [label.get_visible_line_count(), label.get_line_count()]
	var button: Button = shown.node as Button
	if button != null:
		var room: float = button.size.x - button.get_theme_stylebox(&"normal").get_minimum_size().x
		if _width_of(button) > room + TOUCH:
			return "it needs %d and has %d" % [ceili(_width_of(button)), floori(room)]
	for row: Rect2 in shown.rows:
		if not shown.frame.grow(TOUCH).encloses(row):
			return "%s is not within its frame %s" % [Rect2i(row), Rect2i(shown.frame)]
	return ""


## A text stands wholly on a plate or wholly beside it.
static func _find_fault_with(shown: Shown, plate: Plate) -> String:
	if shown.node == plate.node or not shown.node is Control:
		return ""
	if plate.node.is_ancestor_of(shown.node):
		if not shown.rows.all(func(row: Rect2) -> bool: return plate.rect.grow(TOUCH).encloses(row)):
			return "%s reaches out of its plate %s: %s, %s" % [_name(shown), plate.place, _around(shown.rows), plate.rect]
		return ""
	if _meet(shown.rows, [plate.rect] as Array[Rect2]):
		return "%s and %s lie over each other: %s, %s" % [_name(shown), plate.place, _around(shown.rows), plate.rect]
	return ""


static func _meet(rows: Array[Rect2], others: Array[Rect2]) -> bool:
	for row: Rect2 in rows:
		for other: Rect2 in others:
			var both: Rect2 = row.intersection(other)
			if both.size.x > TOUCH and both.size.y > TOUCH:
				return true
	return false


static func _around(rows: Array[Rect2]) -> Rect2i:
	var all: Rect2 = rows[0]
	for row: Rect2 in rows:
		all = all.merge(row)
	return Rect2i(all)


static func _name(shown: Shown) -> String:
	return "\"%s\" (%s)" % [shown.text.left(60).replace("\n", " / "), shown.place]


## The credits run through the window from below, so they are often outside, and they pass behind the lower bar.
static func _rolls(shown: Shown) -> bool:
	return shown.place.contains("/Roll/")


# Reading


func _is_behind_cover(layer: int, number: int) -> bool:
	return _covers.any(func(cover: Vector2i) -> bool:
		return layer < cover.x or (layer == cover.x and number < cover.y))


func _look_at(node: Node, strength: float, frame: Rect2, layer: int, without: Array[Node]) -> void:
	if node in without or node is SubViewport:
		return
	if node is CanvasLayer:
		if not (node as CanvasLayer).visible:
			return
		strength = 1.0
		layer = (node as CanvasLayer).layer
	elif node is Window and node != node.get_tree().root:
		if not (node as Window).visible:
			return
	elif node is CanvasItem:
		var item: CanvasItem = node
		if not item.visible:
			return
		strength *= item.modulate.a
		if strength < SEEN:
			return
	_count += 1
	if node is PlayerMap:
		_read_map(node as PlayerMap, layer)
	if node is Control:
		var control: Control = node
		_read_control(control, strength, frame, layer)
		if control is ScrollContainer:
			# The rest of the text comes into the frame when it is scrolled.
			frame = frame.intersection(_on_screen(control).grow_individual(0.0, FAR, 0.0, FAR))
		elif control.clip_contents:
			frame = frame.intersection(_on_screen(control))
	for child: Node in node.get_children(true):
		_look_at(child, strength, frame, layer, without)


func _read_control(control: Control, strength: float, frame: Rect2, layer: int) -> void:
	for kind: String in UNREAD_KINDS:
		if control.is_class(kind):
			unread.append(str(control.get_path()))
	var rect: Rect2 = _on_screen(control)
	if _is_solid(control, strength * control.self_modulate.a):
		if rect.grow(TOUCH).encloses(_screen):
			_covers.append(Vector2i(layer, _count))
		elif not control is ColorRect and not control is TextureRect:
			_add_plate(control, rect, layer)
	for text: String in [_text_of(control), control.atr(control.tooltip_text)]:
		if text.strip_edges() != "":
			var shown: Shown = _add(control, text, frame, layer)
			if text != control.tooltip_text and text.length() <= MOST_LETTERS:
				shown.rows = _rows_of(control, text)


static func _text_of(control: Control) -> String:
	if control is RichTextLabel:
		return (control as RichTextLabel).get_parsed_text()
	if control is LineEdit:
		var edit: LineEdit = control
		return edit.text if edit.text != "" else edit.atr(edit.placeholder_text)
	var text: Variant = control.get(&"text")
	return control.atr(text as String) if text is String else ""


## The names on a map are lines on a paper and no labels. They are read where the sheet has drawn them.
func _read_map(map: PlayerMap, layer: int) -> void:
	var picture: TextureRect = map.get_node("Screen/Picture")
	if not picture.is_visible_in_tree():
		return
	var sheet: MapSheet = map.get_node("Paper/Sheet")
	var enlarged: Vector2 = picture.size / Vector2(MapSheet.WIDTH, MapSheet.HEIGHT)
	for entry: Array in sheet.get_names():
		var shown: Shown = _add(sheet, entry[0] as String, _screen.grow(FAR), layer)
		var box: Rect2 = entry[1]
		shown.rows = [Rect2(picture.get_global_rect().position + box.position * enlarged, box.size * enlarged)]


func _add(node: Node, text: String, frame: Rect2, layer: int) -> Shown:
	var shown: Shown = Shown.new()
	shown.node = node
	shown.place = str(node.get_path()).trim_prefix("/root/")
	shown.text = text
	shown.frame = frame
	shown.layer = layer
	shown.number = _count
	texts.append(shown)
	return shown


func _add_plate(control: Control, rect: Rect2, layer: int) -> void:
	var plate: Plate = Plate.new()
	plate.node = control
	plate.place = str(control.get_path()).trim_prefix("/root/")
	plate.rect = rect
	plate.layer = layer
	plate.number = _count
	_plates.append(plate)


## Whether it hides what is behind it, or can be taken hold of. What a shader draws can be clear.
static func _is_solid(control: Control, strength: float) -> bool:
	if control is ColorRect:
		return control.material == null and (control as ColorRect).color.a * strength >= SOLID
	if control is TextureRect:
		return control.material == null and strength >= SOLID and (control as TextureRect).texture is CompressedTexture2D
	if control is Slider or control is ProgressBar:
		return true
	var style: StyleBox = null
	if control is PanelContainer or control is Panel:
		style = control.get_theme_stylebox(&"panel")
	elif control is Button:
		style = control.get_theme_stylebox(&"normal")
	elif control is Label:
		style = control.get_theme_stylebox(&"normal")
	return style is StyleBoxFlat and (style as StyleBoxFlat).draw_center and (style as StyleBoxFlat).bg_color.a * strength > SEEN


static func _on_screen(control: Control) -> Rect2:
	return control.get_global_transform_with_canvas() * Rect2(Vector2.ZERO, control.size)


## Where the letters are. The control itself is often larger.
static func _rows_of(control: Control, text: String) -> Array[Rect2]:
	var rows: Array[Rect2] = []
	var to_screen: Transform2D = control.get_global_transform_with_canvas()
	if control is Label:
		var label: Label = control
		var up: float = label.get_theme_font(&"font").get_ascent(_size_of(label))
		for index: int in text.length():
			var box: Rect2 = label.get_character_bounds(index)
			if not box.has_area() or text[index] == " ":
				continue
			var letter: Rect2 = Rect2(box.position.x, box.position.y + up - LETTERS_UP * _size_of(label),
					box.size.x, (LETTERS_UP + LETTERS_DOWN) * _size_of(label))
			if rows.is_empty() or absf(rows[-1].position.y - letter.position.y) > TOUCH:
				rows.append(letter)
			else:
				rows[-1] = rows[-1].merge(letter)
	elif control is Button:
		var button: Button = control
		var wide: float = _width_of(button)
		var share: float = {HORIZONTAL_ALIGNMENT_LEFT: 0.0, HORIZONTAL_ALIGNMENT_RIGHT: 1.0}.get(button.alignment, 0.5)
		var style: StyleBox = button.get_theme_stylebox(&"normal")
		var room: float = button.size.x - style.get_minimum_size().x
		var high: float = (LETTERS_UP + LETTERS_DOWN) * _size_of(button)
		rows.append(Rect2(style.get_margin(SIDE_LEFT) + (room - wide) * share, (button.size.y - high) * 0.5, wide, high))
	else:
		rows.append(Rect2(Vector2.ZERO, control.size))
	for index: int in rows.size():
		rows[index] = to_screen * rows[index]
	return rows


static func _size_of(control: Control) -> int:
	return control.get_theme_font_size(&"font_size")


static func _width_of(control: Control) -> float:
	var widest: float = 0.0
	for row: String in _text_of(control).split("\n"):
		widest = maxf(widest, control.get_theme_font(&"font").get_string_size(
				row, HORIZONTAL_ALIGNMENT_LEFT, -1, _size_of(control)).x)
	return widest
