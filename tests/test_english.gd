extends GutTest
## Criterion 6.2 of phase 6: with English chosen no Ukrainian text and no key of texts/ stands on the screen, and the
## language can change while any screen is open. GameScreens opens the real scenes one after the other, and every
## text of every control that is seen is read, whoever has written it.
##
## A part of criterion 6.4 stands here too: in both languages and in all sizes of the subtitles no text is cut off,
## covers another one or leaves the window. What the pictures look like is seen with tools/capture_texts.sh.

const UKRAINIAN: String = "uk"
const ENGLISH: String = "en"
## The only Ukrainian word of the English version: what the language calls itself.
const OWN_NAME: String = "Українська"
## A key of texts/ that nobody has translated.
const KEY: String = "\\b[A-Z][A-Z0-9]*(_[A-Z0-9]+)+\\b"
## Texts of others that are shown as they are, and may hold such words.
const LICENCE: PackedStringArray = ["Credits/Roll/Licence", "Credits/Page/Rows/PageText"]
## A line that sounds goes on in the language in which it has begun, and so does its subtitle.
const SUBTITLE: String = "VoicePlayer/Parts/Subtitle/"
const SPEAKER: String = "/Name"
## What they show is chosen by its length, so it can be something else in another language.
const CHOSEN_BY_LENGTH: Array[String] = ["longest ", "everything at once"]
## The signs of the station are explained only in English, and only as long as she looks at one.
const SIGN: String = "sign "
## Their texts are put together once, because nobody can change the language there: the button for it is gone as long as
## the question stands.
const LANGUAGE_IS_FIXED: PackedStringArray = ["question about a new game"]
const LANGUAGE_BUTTON: String = "%Language"
## They hold the same in both languages.
const WITHOUT_WORDS: PackedStringArray = ["number of harpoons", "end after the truth", "end after the silence"]
## Texts that no screen of GameScreens shows, and why.
const NOT_ON_SCREENS: Dictionary[String, String] = {"%d match": "nothing in the game costs a single match"}
## Texts that stand on the screen only within another one, by the beginnings of their keys, and what is around them there.
## All others are looked for as a whole. The first beginning that fits counts.
const WITHIN: Dictionary[String, String] = {
	"NAME_": "^{text}:$", "CAPTION_": "^\\[{text}(, [a-z]+)?\\]$", "SIDE_": "^\\[.+, {text}\\]$",
	"PROMPT_TOO_FEW_MATCHES": "\\w {text}$", "PROMPT_NO_MATCHES": "\\w {text}$", "PROMPT_": "^(E – )?{text}( – .+)?$",
	"NOTE_": "(^|\\n){text}(\\n|$)", "STAGE_": "“{text}”", "MENU_UNDER_A_MINUTE": ", played for {text}$",
	"KEY_NAME_": "(^|\\s){text}(\\s|$)",
}
const WHOLE: String = "^{text}$"
## The engine cannot count the dots of the loading screen in the one sign that texts/ has for them.
const DOTS: String = "…"
const THREE_DOTS: String = "..."
## Other ways to show a text than a control. ShownTexts does not know them.
const OTHER_WAYS: String = "draw_(?:multiline_)?string|draw_char|Label3D|TextMesh|OS\\.alert|dialog_show|window_set_title|FileDialog|AcceptDialog|PopupMenu"
## Faults that are meant to be so, by a part of their words, and why.
const MEANT: Dictionary[String, String] = {}

var screens: GameScreens
## What the first two tests have read in English, and how many of them have come to their end.
var _seen: Dictionary[String, bool] = {}
var _seen_parts: int = 0
var _level_files: PackedScene
var _window_size: Vector2i


## Without a window the engine keeps meshes in a store without a lock, so no other thread may read the level.
func before_all() -> void:
	_level_files = load(App.GAME)
	_window_size = get_tree().root.size
	get_tree().root.size = Vector2i(1920, 1080)


func after_all() -> void:
	get_tree().root.size = _window_size
	_level_files = null


func before_each() -> void:
	screens = GameScreens.new()
	add_child(screens)


func after_each() -> void:
	await screens.finish()
	screens.free()
	_speak(UKRAINIAN)
	Settings.reset()
	Settings.save()


func test_the_menus_are_in_the_chosen_language() -> void:
	await _go_through(GameScreens.MENU_SCREENS + screens.get_settings_screens())


func test_the_game_is_in_the_chosen_language() -> void:
	await screens.enter_game()
	await _go_through(screens.get_game_screens())


## Every text of texts/ has been seen on one of these screens. A new one that no screen shows needs a screen.
func test_no_text_is_missing_on_the_screens() -> void:
	if _seen_parts < 2:
		pending("only after the two tests before it")
		return
	var seen: PackedStringArray = _seen.keys().map(func(text: String) -> String: return text.replace(DOTS, THREE_DOTS))
	var missing: PackedStringArray = []
	for entry: TextFiles.Entry in TextFiles.read(ENGLISH):
		if entry.key == "":
			continue
		for form: String in entry.forms:
			var around: String = WHOLE
			for beginning: String in WITHIN:
				if entry.key.begins_with(beginning):
					around = WITHIN[beginning]
					break
			var pattern: String = around.replace("{text}", TextFiles.pattern_of(form.replace(DOTS, THREE_DOTS)))
			var whole: RegEx = RegEx.create_from_string("(?s)" + pattern)
			if not form in NOT_ON_SCREENS and not Array(seen).any(func(text: String) -> bool: return whole.search(text) != null):
				missing.append("%s: \"%s\"" % [entry.key, form])
	_assert_none(missing)


## Every part of every line, with the name before it. The names come from the file with the texts, and not from the
## function that writes them.
func test_all_subtitles_are_in_the_chosen_language(language: String = use_parameters([UKRAINIAN, ENGLISH])) -> void:
	await screens.enter_game()
	_speak(language)
	var names: Dictionary[String, TextFiles.Entry] = TextFiles.by_key(language)
	var faults: PackedStringArray = []
	for id: StringName in Lines.get_ids():
		var line: Lines.Line = Lines.find(id)
		var said: PackedStringArray = []
		var before: int = Lines.name_for(line.speaker).length() + 2
		for part: String in VoicePlayer.parts_of(line.text, before, Settings.text_scale):
			VoicePlayer.break_off()
			VoicePlayer.break_off_rumour()
			screens.say(id, float(" ".join(said).length() + mini(said.size(), 1)) / maxi(line.text.length(), 1))
			var rows: PackedStringArray = []
			for shown: ShownTexts.Shown in ShownTexts.read(VoicePlayer).texts:
				if shown.place.begins_with(SUBTITLE):
					rows.append(shown.text)
			var key: String = Lines.STRANGER if Lines.KNOWN_BY.has(line.speaker) else Lines.NAMES[line.speaker]
			if rows.is_empty() or rows[0] != names[key].forms[0] + ":" or " ".join(rows.slice(1)) != part:
				faults.append("%s: \"%s\" and not \"%s: %s\"" % [id, " ".join(rows), names[key].forms[0], part])
			said.append(" ".join(rows.slice(1)))
		if " ".join(said) != line.texts[language]:
			faults.append("%s: \"%s\" and not \"%s\"" % [id, " ".join(said), line.texts[language]])
		if language == ENGLISH:
			faults.append_array(_find_wrong(id, said))
	assert_gt(Lines.get_ids().size(), 300)
	_assert_none(faults)


## While a line sounds the language changes. The line goes on, and the next one is in the new language.
func test_the_next_line_is_in_the_new_language() -> void:
	await screens.enter_game()
	var id: StringName = &"teofila_bell_01"
	for languages: Array in [[UKRAINIAN, ENGLISH], [ENGLISH, UKRAINIAN]]:
		_speak(languages[0] as String)
		screens.say(id)
		assert_eq(TextFiles.has_cyrillic(_subtitle()), languages[0] == UKRAINIAN, _subtitle())
		_speak(languages[1] as String)
		await wait_process_frames(2)
		assert_eq(TextFiles.has_cyrillic(_subtitle()), languages[0] == UKRAINIAN, "to its end: " + _subtitle())
		VoicePlayer.break_off()
		screens.say(id)
		assert_eq(TextFiles.has_cyrillic(_subtitle()), languages[1] == UKRAINIAN, _subtitle())
		VoicePlayer.break_off()


func test_only_controls_show_texts() -> void:
	var found: PackedStringArray = []
	for path: String in TextFiles.in_app(PackedStringArray(["gd", "tscn"])):
		if RegEx.create_from_string(OTHER_WAYS).search(FileAccess.get_file_as_string(path)) != null:
			found.append(path)
	_assert_none(found)


# How much room the texts have


func test_every_text_of_the_menus_has_room(language: String = use_parameters([UKRAINIAN, ENGLISH])) -> void:
	_speak(language)
	await _measure(GameScreens.MENU_SCREENS + screens.get_settings_screens())


func test_every_text_of_the_game_has_room(language: String = use_parameters([UKRAINIAN, ENGLISH])) -> void:
	await screens.enter_game()
	_speak(language)
	await _measure(screens.get_game_screens())


## The measure itself: each of these faults has to be found, and nothing else.
func test_the_measure_finds_what_is_wrong() -> void:
	var page: Control = add_child_autofree(Control.new())
	page.set_anchors_preset(Control.PRESET_FULL_RECT)
	var good: Label = _label(page, "good", Vector2(100.0, 100.0))
	await wait_process_frames(2)
	assert_eq(_faults_of(page), PackedStringArray())
	var other: Label = _label(page, "other", good.position + Vector2(10.0, 5.0))
	await _assert_fault(page, "lie over each other", other)
	var outside: Label = _label(page, "outside of it", Vector2(1890.0, 500.0))
	await _assert_fault(page, "reaches out of the window", outside)
	var cut: Label = _label(page, "a text that is too long", Vector2(300.0, 300.0))
	cut.clip_text = true
	cut.size = Vector2(60.0, 40.0)
	await _assert_fault(page, "is cut off", cut)
	var low: Label = _label(page, "a text in many rows", Vector2(300.0, 300.0))
	low.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	low.clip_text = true
	low.size = Vector2(60.0, 30.0)
	await _assert_fault(page, "rows are seen", low)
	var frame: Control = Control.new()
	frame.clip_contents = true
	frame.position = Vector2(500.0, 500.0)
	frame.size = Vector2(50.0, 50.0)
	page.add_child(frame)
	_label(frame, "wider than its frame", Vector2.ZERO)
	await _assert_fault(page, "is not within its frame", frame)
	var button: Button = Button.new()
	button.text = "Button"
	button.position = Vector2(700.0, 700.0)
	button.custom_minimum_size = Vector2(300.0, 100.0)
	page.add_child(button)
	var beside: Label = _label(page, "beside", Vector2(690.0, 690.0))
	await _assert_fault(page, "lie over each other", beside)


# Helpers


func _speak(language: String) -> void:
	Settings.language = language
	Settings.save()


## Opens each screen in both languages, and changes the language twice while it is open.
func _go_through(names: PackedStringArray) -> void:
	assert_gt(names.size(), 20)
	var faults: PackedStringArray = []
	for screen: String in names:
		var fresh: Dictionary[String, PackedStringArray] = {}
		for languages: Array in [[UKRAINIAN, ENGLISH], [ENGLISH, UKRAINIAN]]:
			_speak(languages[0] as String)
			await screens.open(screen)
			var first: ShownTexts = screens.read()
			if first.texts.is_empty() and not (screen.begins_with(SIGN) and languages[0] == UKRAINIAN):
				faults.append("%s: nothing is seen" % screen)
			for path: String in first.unread:
				faults.append("%s: %s is of a kind that ShownTexts cannot read" % [screen, path])
			fresh[languages[0]] = _texts_of(first)
			if languages[0] == ENGLISH:
				for text: String in first.get_all():
					_seen[text] = true
			faults.append_array(_find_faults_in(screen, first, languages[0] as String, false))
			if screen in LANGUAGE_IS_FIXED:
				var button: Button = get_tree().current_scene.get_node(LANGUAGE_BUTTON)
				if button.is_visible_in_tree():
					faults.append("%s: the language can be changed here" % screen)
				continue
			for language: String in [languages[1], languages[0]]:
				_speak(language)
				await screens.go_on_a_little()
				var changed: ShownTexts = screens.read()
				faults.append_array(_find_faults_in(screen + ", changed to " + language, changed, language, true))
				fresh["%s from %s" % [language, languages[0]]] = _texts_of(changed)
		faults.append_array(_find_differences(screen, fresh))
	_seen_parts += 1
	_assert_none(faults)


func _find_faults_in(screen: String, shown: ShownTexts, language: String, has_changed: bool) -> PackedStringArray:
	var texts: PackedStringArray = []
	var faults: PackedStringArray = []
	for each: ShownTexts.Shown in shown.texts:
		if has_changed and _goes_on(each):
			continue
		if not each.place in LICENCE:
			texts.append(each.text)
		elif language == ENGLISH and TextFiles.has_cyrillic(each.text):
			faults.append("%s: a licence holds a Cyrillic letter" % screen)
	if language == ENGLISH:
		faults.append_array(_find_wrong(screen, texts))
	else:
		faults.append_array(_find_keys(screen, texts))
	return faults


static func _find_wrong(where: String, texts: PackedStringArray) -> PackedStringArray:
	var faults: PackedStringArray = _find_keys(where, texts)
	for text: String in texts:
		if TextFiles.has_cyrillic(text) and text != OWN_NAME:
			faults.append("%s: \"%s\" is Ukrainian" % [where, text])
	return faults


static func _find_keys(where: String, texts: PackedStringArray) -> PackedStringArray:
	var faults: PackedStringArray = []
	for text: String in texts:
		if RegEx.create_from_string(KEY).search(text) != null:
			faults.append("%s: \"%s\" is a key" % [where, text])
	return faults


## Whether a change of the language leaves exactly what the screen shows when it is opened in that language.
func _find_differences(screen: String, by_way: Dictionary[String, PackedStringArray]) -> PackedStringArray:
	var faults: PackedStringArray = []
	if CHOSEN_BY_LENGTH.any(func(beginning: String) -> bool: return screen.begins_with(beginning)) or screen.begins_with(SIGN):
		return faults
	for way: String in by_way:
		var usual: PackedStringArray = by_way[way.get_slice(" ", 0)]
		if by_way[way] != usual:
			faults.append("%s, %s: %s and not %s" % [screen, way, _without(by_way[way], usual), _without(usual, by_way[way])])
	if by_way[UKRAINIAN] == by_way[ENGLISH] and not screen in WITHOUT_WORDS:
		faults.append("%s: the same in both languages: %s" % [screen, by_way[ENGLISH]])
	return faults


static func _without(all: PackedStringArray, others: PackedStringArray) -> PackedStringArray:
	return PackedStringArray(Array(all).filter(func(text: String) -> bool: return not text in others))


static func _texts_of(shown: ShownTexts) -> PackedStringArray:
	var texts: PackedStringArray = []
	for each: ShownTexts.Shown in shown.texts:
		if not _goes_on(each):
			texts.append(each.text)
	return texts


static func _goes_on(shown: ShownTexts.Shown) -> bool:
	return shown.place.begins_with(SUBTITLE) and not shown.place.ends_with(SPEAKER)


## The first row of the subtitle without the name.
func _subtitle() -> String:
	return (VoicePlayer.get_node("Parts/Subtitle/Rows/First/Text") as Label).text


func _measure(names: PackedStringArray) -> void:
	var faults: PackedStringArray = []
	for text_scale: float in Settings.TEXT_SCALES:
		for screen: String in names:
			await screens.open_in_size(screen, text_scale)
			for fault: String in screens.read().find_faults():
				if not MEANT.keys().any(func(part: String) -> bool: return fault.contains(part)):
					faults.append("%s, letters of size %s: %s" % [screen, text_scale, fault])
	_assert_none(faults)


func _assert_none(faults: PackedStringArray) -> void:
	assert_eq(faults.size(), 0, "\n" + "\n".join(faults))


func _label(parent: Node, text: String, place: Vector2) -> Label:
	var label: Label = Label.new()
	label.text = text
	label.position = place
	parent.add_child(label)
	return label


func _faults_of(page: Control) -> PackedStringArray:
	return ShownTexts.read(page).find_faults()


func _assert_fault(page: Control, words: String, cause: Control) -> void:
	await wait_process_frames(2)
	var faults: PackedStringArray = _faults_of(page)
	assert_eq(faults.size(), 1, str(faults))
	assert_string_contains("".join(faults), words)
	cause.free()
	await wait_process_frames(2)
	assert_eq(_faults_of(page), PackedStringArray())
