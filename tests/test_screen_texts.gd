extends GutTest
## No text on the screen of the game covers another one or leaves the screen: subtitles, answers,
## the hint about skipping, captions for sounds, the prompt at a thing, the hints with keys, the number of harpoons, the
## notes about matches, the display for a changed setting and the line about the list of keys. All of
## them are there at once, with their longest words, in every size of the texts, in windows of
## different shapes, and with every name that a key or mouse button can have. The list of keys is
## open only as long as the player reads it: see test_quick_settings.gd.

const PLAYER: PackedScene = preload("res://player/player.tscn")
const CAPTIONS: PackedScene = preload("res://level/captions.tscn")
const QUICK: PackedScene = preload("res://menu/quick_settings.tscn")
const WINDOWS: Array[Vector2i] = [Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(2560, 1600)]
## So far from the edge of the screen every letter stays.
const EDGE: float = 8.0
const LANGUAGES: Array[String] = ["uk", "en"]
const COLOURS: Dictionary[String, Array] = {
	"uk": ["Біла", "Помаранчева", "Синя"], "en": ["White", "Orange", "Blue"]}
## The labels of the player, and what they say with a key. The offer of the rag is the longest prompt.
const REACH: String = "Screen/Reach"
const LAMP_HINT: String = "Camera/Lamp/Hints/Hint"
const COUNT: String = "Camera/Weapons/Screen/Count"
const NOTE: String = "Purse/Screen/Note"
const OFFER: Dictionary[String, String] = {
	"uk": "%s – Промаслена ганчірка – 4 сірники", "en": "%s – Oiled rag – 4 matches"}
## The note about what she has, above the hint with a key.
const HAS: Dictionary[String, Array] = {
	"uk": ["Сірники: 12", "Ганчірки: 3"], "en": ["Matches: 12", "Rags: 3"]}

var _player: Player
var _captions: Captions
var _quick: QuickSettings
var _usual_size: Vector2i


func before_each() -> void:
	_usual_size = get_window().size
	Settings.captions_on = true
	_player = add_child_autofree(PLAYER.instantiate())
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_player.process_mode = Node.PROCESS_MODE_DISABLED
	_captions = add_child_autofree(CAPTIONS.instantiate())
	(_captions.get_node("Check") as Timer).stop()
	_quick = add_child_autofree(QUICK.instantiate())
	_quick.process_mode = Node.PROCESS_MODE_DISABLED


func after_each() -> void:
	VoicePlayer.break_off()
	VoicePlayer.offer_skip(false)
	Settings.language = "uk"
	Settings.reset()
	get_window().size = _usual_size


func test_every_name_of_a_key_fits_in_every_window_and_size(language: String = use_parameters(LANGUAGES)) -> void:
	Settings.language = language
	Settings.save()
	var events: Array[InputEvent] = _all_events()
	for screen: Vector2i in WINDOWS:
		get_window().size = screen
		for text_scale: float in Settings.TEXT_SCALES:
			Settings.text_scale = text_scale
			Settings.save()
			VoicePlayer.break_off()
			VoicePlayer.play(_widest_line(text_scale), _player, 0.0, true)
			VoicePlayer.offer_skip(true)
			VoicePlayer.ask(PackedStringArray(COLOURS[language]))
			_show_captions()
			_show_longest_setting()
			await wait_process_frames(3)
			for event: InputEvent in events:
				_write_key(Settings.name_of(event))
				await get_tree().process_frame
				_check_all("%s in %s at %s, %s" % [Settings.name_of(event), screen, text_scale, language])
			VoicePlayer.break_off()


## The keys of the settings really come into the hints in this form. The first test writes them there
## by itself, because an action keeps its key and three actions cannot have the same one.
func test_the_hints_say_what_the_first_test_writes(language: String = use_parameters(LANGUAGES)) -> void:
	Settings.language = language
	Settings.save()
	var named: String = "середня кнопка миші" if language == "uk" else "middle mouse button"
	var button: InputEventMouseButton = InputEventMouseButton.new()
	button.button_index = MOUSE_BUTTON_MIDDLE
	var purse: PlayerPurse = _player.get_node("Purse")
	var lamp: PlayerLamp = _player.get_node("Camera/Lamp")
	Settings.set_key(&"interact", button)
	purse._show_note({PlayerPurse.NOTE_MATCHES: 12, PlayerPurse.NOTE_RAGS: 3}, &"interact")
	assert_eq(_label(NOTE).text, _note_with(named, "%s – протерти рушницю" if language == "uk" else "%s – wipe the gun dry"))
	Settings.set_key(&"crank", button)
	lamp._show_hint(&"crank")
	assert_eq(_label(LAMP_HINT).text,
			"середня кнопка миші – крутити ручку (тримати)" if language == "uk" else "middle mouse button – turn the crank (hold)")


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


## The map takes nine tenths of the height, so the display lies over one corner of it for its two seconds.
## The final shots have a text in the same corner of the screen, which stays free.
func test_the_display_lies_over_a_corner_of_the_map_and_leaves_the_text_about_skipping_free() -> void:
	var map: PlayerMap = _player.get_node("Map")
	assert_gt(_quick.layer, (map.get_node("Screen") as CanvasLayer).layer, "over it")
	var picture: TextureRect = map.get_node("Screen/Picture")
	picture.visible = true
	map._shown = 1.0
	var intro: Node = autofree((load("res://level/intro/intro.tscn") as PackedScene).instantiate())
	var skip: Label = intro.get_node("Screen/Hint")
	for screen: Vector2i in WINDOWS:
		get_window().size = screen
		for text_scale: float in Settings.TEXT_SCALES:
			Settings.text_scale = text_scale
			Settings.save()
			_show_longest_setting()
			await wait_process_frames(3)
			map._show()
			var display: Rect2 = (_quick.get_node("%Display") as Control).get_global_rect()
			var paper: Rect2 = picture.get_global_rect()
			assert_lt(paper.intersection(display).get_area(), 0.08 * paper.get_area(), "%s at %s" % [screen, text_scale])
			assert_gt(display.position.y, skip.offset_bottom)


## With two maps, and with a new one, the note about the key stands there as long as she looks at it.
func test_the_note_over_a_map_covers_none_of_its_words(language: String = use_parameters(Settings.LANGUAGES)) -> void:
	Settings.language = language
	Settings.apply()
	var purse: PlayerPurse = _player.get_node("Purse")
	var map: PlayerMap = _player.get_node("Map")
	var sheet: MapSheet = map.get_node("Paper/Sheet")
	var picture: TextureRect = map.get_node("Screen/Picture")
	var note: Label = _label(NOTE)
	for kind: StringName in PlayerPurse.MAPS:
		purse.set_map(WaterSystem.State.WORKING, kind)
	picture.visible = true
	map._is_unfolded = true
	map._shown = 1.0
	for screen: Vector2i in WINDOWS:
		get_window().size = screen
		for kind: StringName in PlayerPurse.MAPS:
			map._kind = kind
			map._draw(kind)
			for is_paid: bool in [false, true]:
				var paid: Dictionary[String, int] = {}
				if is_paid:
					paid[PlayerPurse.NOTE_MATCHES] = 12
				purse._show_note(paid, &"map")
				await wait_process_frames(2)
				map._show()
				var written: Rect2 = _letters_of(note)
				assert_eq(note.get_line_count(), paid.size() + 1)
				assert_true(get_viewport().get_visible_rect().encloses(written))
				var enlarged: float = picture.size.x / MapSheet.WIDTH
				for entry: Array in sheet.get_names():
					var box: Rect2 = entry[1]
					box = Rect2(picture.get_global_rect().position + box.position * enlarged, box.size * enlarged)
					assert_false(written.intersects(box), "%s %s over %s %s in %s" % [note.text, written, entry[0], box, screen])
	map._is_unfolded = false
	purse._show_note({}, &"map")
	await wait_process_frames(2)
	assert_almost_eq(note.get_global_rect().end.y, get_viewport().get_visible_rect().size.y - 120.0, 0.5, "back at its usual place")
	Settings.language = Settings.FIRST_LANGUAGE
	Settings.apply()


## In the right lower corner of the note, without the empty strip over the letters of the first row.
func _letters_of(note: Label) -> Rect2:
	var font: Font = note.get_theme_font(&"font")
	var font_size: int = note.get_theme_font_size(&"font_size")
	var size: Vector2 = Vector2(0.0, note.get_line_count() * note.get_line_height() - font.get_descent(font_size))
	for row: String in note.text.split("\n"):
		size.x = maxf(size.x, font.get_string_size(row, HORIZONTAL_ALIGNMENT_LEFT, -1.0, font_size).x)
	return Rect2(note.get_global_rect().end - size, size)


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
		REACH: OFFER[Settings.language] % key,
		LAMP_HINT: tr((_player.get_node("Camera/Lamp") as PlayerLamp).crank_hint) % key,
		COUNT: "12",
		NOTE: _note_with(key, tr(purse.rag_hint)),
	}
	for path: String in texts:
		_label(path).text = texts[path]
		_label(path).visible = true
	for cap: Label in _quick._caps:
		cap.text = key
	_quick._fit_keys()
	(_quick.get_node("%Hint") as Label).text = tr(QuickSettings.HINT) % key
	_quick._fit_hint()
	(_quick.get_node("%Hint") as Label).show()
	(VoicePlayer.get_node("Parts/SkipHint") as Label).text = tr(VoicePlayer.HINT) % key
	var rows: Array[Node] = VoicePlayer.get_node("Parts/Answers/Rows").get_children()
	for index: int in rows.size():
		(rows[index] as Label).text = "%s – %s" % [key, COLOURS[Settings.language][index]]


func _note_with(key: String, hint: String) -> String:
	return "\n".join(PackedStringArray(HAS[Settings.language])) + "\n" + tr(hint) % key


## The three longest ones, with a direction.
func _show_captions() -> void:
	var texts: Array[String] = []
	for kind: StringName in Captions.KINDS:
		texts.append(Captions.text_of(kind, "SIDE_RIGHT"))
	texts.sort_custom(func(one: String, other: String) -> bool: return one.length() > other.length())
	var rows: Array[Node] = _captions.get_node("Rows").get_children()
	for index: int in rows.size():
		(rows[index].get_child(0) as Label).text = texts[index]
		(rows[index] as Control).visible = true


## The one with two rows of text above the bar and the longest words for its keys.
func _show_longest_setting() -> void:
	_quick._tell(_quick._dials[-1], null)
	assert_eq(_quick._shown_dial.setting, &"mouse_sensitivity")


func _check_all(what: String) -> void:
	var screen: Rect2 = get_viewport().get_visible_rect()
	assert_gte(screen.size.x, 1920.0)
	var places: Dictionary[String, Rect2] = {
		"subtitle": (VoicePlayer.get_node("Parts/Subtitle") as Control).get_global_rect(),
		"answers": (VoicePlayer.get_node("Parts/Answers") as Control).get_global_rect(),
		"hint about skipping": _written_rect(VoicePlayer.get_node("Parts/SkipHint") as Label),
		"captions": (_captions.get_node("Rows") as Control).get_global_rect(),
		"display": (_quick.get_node("%Display") as Control).get_global_rect(),
		"line about the list": _written_rect(_quick.get_node("%Hint") as Label),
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
	assert_lt(places["display"].end.y, screen.size.y / 3.0, what)


func _label(path: String) -> Label:
	return _player.get_node(path)


## Where the letters are. The label itself may be larger.
func _written_rect(label: Label) -> Rect2:
	var rect: Rect2 = label.get_global_rect()
	if label.autowrap_mode == TextServer.AUTOWRAP_OFF:
		var width: float = label.get_minimum_size().x
		var share: float = {HORIZONTAL_ALIGNMENT_CENTER: 0.5, HORIZONTAL_ALIGNMENT_LEFT: 0.0}.get(label.horizontal_alignment, 1.0)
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
