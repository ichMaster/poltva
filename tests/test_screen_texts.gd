extends GutTest
## No text on the screen of the game covers another one or leaves the screen: subtitles, answers,
## captions for sounds, the prompt at a thing, the hints with keys, the number of harpoons and the
## notes about matches. All of them are there at once, with their longest words, in every size of the
## texts, in windows of different shapes, and with every name that a key or mouse button can have.

const PLAYER: PackedScene = preload("res://player/player.tscn")
const CAPTIONS: PackedScene = preload("res://level/captions.tscn")
const WINDOWS: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1600)]
## So far from the edge of the screen every letter stays.
const EDGE: float = 8.0
const COLOURS: PackedStringArray = ["Біла", "Помаранчева", "Синя"]
## The labels of the player, and what they say with a key. The offer of the rag is the longest prompt.
const REACH: String = "Screen/Reach"
const LAMP_HINT: String = "Camera/Lamp/Hints/Hint"
const COUNT: String = "Camera/Weapons/Screen/Count"
const NOTE: String = "Purse/Screen/Note"
const OFFER: String = "%s – Промаслена ганчірка – 4 сірники"

var _player: Player
var _captions: Captions
var _usual_size: Vector2i


func before_each() -> void:
	_usual_size = get_window().size
	Settings.captions_on = true
	_player = add_child_autofree(PLAYER.instantiate())
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_player.process_mode = Node.PROCESS_MODE_DISABLED
	_captions = add_child_autofree(CAPTIONS.instantiate())
	(_captions.get_node("Check") as Timer).stop()


func after_each() -> void:
	VoicePlayer.break_off()
	Settings.reset()
	get_window().size = _usual_size


func test_every_name_of_a_key_fits_in_every_window_and_size() -> void:
	var events: Array[InputEvent] = _all_events()
	for screen: Vector2i in WINDOWS:
		get_window().size = screen
		for text_scale: float in Settings.TEXT_SCALES:
			Settings.text_scale = text_scale
			Settings.save()
			VoicePlayer.break_off()
			VoicePlayer.play(_widest_line(text_scale), _player)
			VoicePlayer.ask(COLOURS)
			_show_captions()
			await wait_process_frames(3)
			for event: InputEvent in events:
				_write_key(Settings.name_of(event))
				await get_tree().process_frame
				_check_all("%s in %s at %s" % [Settings.name_of(event), screen, text_scale])
			VoicePlayer.break_off()


## The keys of the settings really come into the hints in this form. The first test writes them there
## by itself, because an action keeps its key and three actions cannot have the same one.
func test_the_hints_say_what_the_first_test_writes() -> void:
	var button: InputEventMouseButton = InputEventMouseButton.new()
	button.button_index = MOUSE_BUTTON_MIDDLE
	var purse: PlayerPurse = _player.get_node("Purse")
	var lamp: PlayerLamp = _player.get_node("Camera/Lamp")
	Settings.set_key(&"interact", button)
	purse._show_note(["Сірники: 12", "Ганчірки: 3"], &"interact")
	assert_eq(_label(NOTE).text, _note_with("середня кнопка миші", purse.rag_hint))
	Settings.set_key(&"crank", button)
	lamp._show_hint(&"crank")
	assert_eq(_label(LAMP_HINT).text, lamp.crank_hint % "середня кнопка миші")


## The whole name is written and nothing of it is cut off, although the note keeps its width.
func test_a_long_name_goes_on_in_another_row() -> void:
	var note: Label = _label(NOTE)
	note.visible = true
	note.text = "E – протерти рушницю"
	await wait_process_frames(2)
	assert_eq(note.get_line_count(), 1)
	var field: Rect2 = note.get_global_rect()
	note.text = "середня кнопка миші – протерти рушницю"
	await wait_process_frames(2)
	assert_eq(note.get_line_count(), 2)
	assert_eq(note.get_visible_line_count(), 2)
	assert_eq(note.get_global_rect().size.x, field.size.x)
	assert_eq(note.get_global_rect().end, field.end, "it grows upward")


## Every key and button with a name of its own in Settings, the numbers beside them, and those
## with the longest names of the engine.
func _all_events() -> Array[InputEvent]:
	var events: Array[InputEvent] = []
	for button: MouseButton in Settings.MOUSE_NAMES:
		var click: InputEventMouseButton = InputEventMouseButton.new()
		click.button_index = button
		events.append(click)
	for code: Key in Settings.KEY_NAMES:
		events.append(_key(code))
	assert_eq(events.size(), Settings.MOUSE_NAMES.size() + Settings.KEY_NAMES.size())
	var others: Array[InputEvent] = []
	for group: Array in Settings.KEY_GROUPS:
		for code: int in range(group[0] as int, (group[1] as int) + 1):
			if not Settings.KEY_NAMES.has(code as Key) and Settings.can_be_key(_key(code as Key)):
				others.append(_key(code as Key))
	others.sort_custom(func(one: InputEvent, other: InputEvent) -> bool:
		return Settings.name_of(one).length() > Settings.name_of(other).length())
	events.append_array(others.slice(0, 3))
	return events


func _key(code: Key) -> InputEventKey:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = code
	return event


func _write_key(key: String) -> void:
	var purse: PlayerPurse = _player.get_node("Purse")
	var texts: Dictionary[String, String] = {
		REACH: OFFER % key,
		LAMP_HINT: (_player.get_node("Camera/Lamp") as PlayerLamp).crank_hint % key,
		COUNT: "12",
		NOTE: _note_with(key, purse.rag_hint),
	}
	for path: String in texts:
		_label(path).text = texts[path]
		_label(path).visible = true
	var rows: Array[Node] = VoicePlayer.get_node("Parts/Answers/Rows").get_children()
	for index: int in rows.size():
		(rows[index] as Label).text = "%s – %s" % [key, COLOURS[index]]


func _note_with(key: String, hint: String) -> String:
	return "Сірники: 12\nГанчірки: 3\n" + hint % key


## The three longest ones, with a direction.
func _show_captions() -> void:
	var texts: Array[String] = []
	for kind: StringName in Captions.KINDS:
		texts.append(Captions.text_of(kind, "праворуч"))
	texts.sort_custom(func(one: String, other: String) -> bool: return one.length() > other.length())
	var rows: Array[Node] = _captions.get_node("Rows").get_children()
	for index: int in rows.size():
		(rows[index].get_child(0) as Label).text = texts[index]
		(rows[index] as Control).visible = true


func _check_all(what: String) -> void:
	var screen: Rect2 = get_viewport().get_visible_rect()
	assert_gte(screen.size.x, 1920.0)
	var places: Dictionary[String, Rect2] = {
		"subtitle": (VoicePlayer.get_node("Parts/Subtitle") as Control).get_global_rect(),
		"answers": (VoicePlayer.get_node("Parts/Answers") as Control).get_global_rect(),
		"captions": (_captions.get_node("Rows") as Control).get_global_rect(),
	}
	for path: String in [REACH, LAMP_HINT, COUNT, NOTE]:
		places[path] = _written_rect(_label(path))
	var names: Array[String] = places.keys()
	for index: int in names.size():
		var place: Rect2 = places[names[index]]
		assert_true(place.has_area(), "%s is there" % names[index])
		assert_true(screen.grow(-EDGE).encloses(place), "%s: %s %s on %s" % [what, names[index], place, screen])
		for other: String in names.slice(index + 1):
			assert_false(place.intersects(places[other]),
					"%s: %s %s and %s %s" % [what, names[index], place, other, places[other]])
	# Below this edge she holds the map.
	assert_lt(places["captions"].end.y, screen.size.y / 3.0, what)


func _label(path: String) -> Label:
	return _player.get_node(path)


## Where the letters are. The label itself may be larger.
func _written_rect(label: Label) -> Rect2:
	var rect: Rect2 = label.get_global_rect()
	if label.autowrap_mode == TextServer.AUTOWRAP_OFF:
		var width: float = label.get_minimum_size().x
		var share: float = 0.5 if label.horizontal_alignment == HORIZONTAL_ALIGNMENT_CENTER else 1.0
		rect.position.x += (rect.size.x - width) * share
		rect.size.x = width
	return rect


## The line whose first part, which is shown first, has the longest row.
func _widest_line(text_scale: float) -> StringName:
	var widest: StringName = &""
	var width: float = 0.0
	var font: Font = (VoicePlayer.get_node("Parts/Subtitle/Rows/Second") as Label).get_theme_font(&"font")
	for id: StringName in Lines.get_ids():
		var before: int = Lines.name_for(Lines.find(id).speaker).length() + 2
		var rows: PackedStringArray = VoicePlayer.rows_of(
				VoicePlayer.parts_of(Lines.find(id).text, before, text_scale)[0], before, text_scale)
		if rows.size() == 2 and font.get_string_size(rows[1]).x > width:
			width = font.get_string_size(rows[1]).x
			widest = id
	return widest
