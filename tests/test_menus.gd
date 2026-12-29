extends PlayerTest
## The scenes around the game, with real keys and clicks: main menu, loading, pause, credits.
## Where a scene follows another one it is really changed, as in the app: the scene that runs is
## then get_tree().current_scene, which a test run does not use otherwise.


## A main menu for which a test says what the file holds, and which counts instead of leaving.
class MenuWithSave:
	extends MainMenu

	static var save: SaveGame
	var continued: int = 0
	var begun: int = 0
	var quits: int = 0

	func _read_save() -> SaveGame:
		return save

	func _open_saved_game() -> bool:
		continued += 1
		return save != null

	func _open_new_game() -> void:
		begun += 1

	func _leave_app() -> void:
		quits += 1


## A loading screen that counts instead of ending the app, which would end the tests as well.
class CountingLoadingScreen:
	extends LoadingScreen

	var quits: int = 0

	func _leave_app() -> void:
		quits += 1


const MAIN_MENU: PackedScene = preload("res://menu/main_menu.tscn")
const PAUSE_MENU: PackedScene = preload("res://menu/pause_menu.tscn")
const LOADING: PackedScene = preload("res://menu/loading.tscn")
const CREDITS: PackedScene = preload("res://menu/credits.tscn")
const LINE: StringName = &"teofila_bell_01"
const DROUGHT: WaterSystem.State = WaterSystem.State.DROUGHT
const WORKING: WaterSystem.State = WaterSystem.State.WORKING
## The three broken files of criterion 4.6, and one whose bytes are no letters at all.
const BROKEN_FILES: Array[String] = ["cut off", "no JSON", "unknown version", "no letters"]
const SHAPES: Array[Vector2i] = [
	Vector2i(1280, 720), Vector2i(1920, 1080), Vector2i(1280, 800), Vector2i(1000, 1000), Vector2i(2560, 1080),
]
## What the questions of the menus say in each language: the title, the text, and the button that does it.
const QUESTIONS: Dictionary[String, Array] = {
	"uk": [
		["Почати нову гру?", "Етап 3 з 5: «Посуха», зіграно 12 хв. Цю збережену гру буде втрачено.", "Почати нову гру"],
		["Збережену гру не вдалося прочитати",
			"Файл пошкоджено, або його записала інша версія гри. Продовжити не вдасться, але можна почати рівень спочатку.",
			"Почати рівень спочатку"],
		["Повернутися до контрольної точки?", "Шлях, пройдений після неї, доведеться пройти ще раз.", "Повернутися"],
		["Вийти до головного меню?", "Гра продовжиться з останньої контрольної точки.", "Вийти"],
		["Вийти до головного меню?", "Цю гру не збережено, тож продовжити її не вдасться.", "Вийти"],
	],
	"en": [
		["Start a new game?", "Stage 3 of 5: “Drought”, played for 12 min. This saved game will be lost.", "Start a new game"],
		["The saved game could not be read",
			"The file is damaged or comes from another version of the game. You cannot continue it, but you can start the level from the beginning.",
			"Start the level from the beginning"],
		["Restart from the last checkpoint?", "You will have to replay everything since then.", "Restart"],
		["Quit to the main menu?", "The game will continue from the last checkpoint.", "Quit"],
		["Quit to the main menu?", "This game is not saved, so you cannot continue it.", "Quit"],
	],
}
## When a game is saved after its beginning: the stage, the choice, what the main menu calls the
## stage, and where she stands in the loaded game.
const SAVED_MOMENTS: Array[Array] = [
	[2, &"", "Етап 2 з 5: «Станція»", Vector3(0.0, 0.3, 27.65)],
	[3, &"", "Етап 3 з 5: «Посуха»", Vector3(0.0, 0.3, 21.4)],
	[4, &"", "Етап 4 з 5: «Закинуті тунелі»", Vector3(0.0, -1.45, -28.0)],
	[5, &"", "Етап 5 з 5: «Великий приплив»", Vector3(-4.0, 3.0, -94.85)],
	# After the choice she stands on the landing or at the beginning of the tunnel, because the sluice hall
	# is under water.
	[5, &"truth", "Етап 5 з 5: «Великий приплив»", Vector3(4.1, 5.6, -71.0)],
	[5, &"silence", "Етап 5 з 5: «Великий приплив»", Vector3(-23.9, 6.2, -86.5)],
]

var pause: PauseMenu
var _level_files: PackedScene
var _window_size: Vector2i
var _failures: Array[StringName] = []


## Without a window the engine keeps the meshes in a store without a lock (RID_Owner<DummyMesh>), so
## a level read on another thread now and then comes with a broken mesh. Its files stay in memory
## here, read by this thread. The real renderer has the lock, and test_loading reads as the app does.
func before_all() -> void:
	super()
	_level_files = load(App.GAME)


func after_all() -> void:
	_level_files = null
	super()


func before_each() -> void:
	_window_size = get_tree().root.size
	# The size of the window in which the pictures are made. Without a window it is tiny.
	get_tree().root.size = Vector2i(1920, 1080)
	QuestState.save_file = ScratchFiles.path_of("menus.json")
	QuestState.delete_save()


func after_each() -> void:
	super()
	get_tree().paused = false
	if get_tree().current_scene != null:
		get_tree().unload_current_scene()
		await ticks(2)
	# Nothing of this loading may be left when the next one begins: without a window the engine mixes
	# materials and meshes up if it lets go of some while another thread makes new ones.
	for curtain: Node in get_tree().root.find_children("*", "LoadingCurtain", true, false):
		curtain.free()
	if ResourceLoader.load_threaded_get_status(App.GAME) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		ResourceLoader.load_threaded_get(App.GAME)
	VoicePlayer.break_off()
	if not Settings.file.is_empty():
		DirAccess.remove_absolute(Settings.file)
		Settings.file = ""
	Settings.reset()
	speak("uk")
	QuestState.delete_save()
	QuestState.save_file = ""
	QuestState.prepare_new_game()
	QuestState.start_level(Transform3D.IDENTITY)
	get_tree().root.size = _window_size
	MousePointer.set_caught(false)


# Helpers


func scene() -> Node:
	return get_tree().current_scene


func speak(language: String) -> void:
	Settings.language = language
	Settings.save()


## What can be read on the labels and buttons that are seen, from the top to the bottom. The list of
## all keys in the pause menu has tests of its own.
func texts_of(menu: Node) -> PackedStringArray:
	var texts: PackedStringArray = PackedStringArray()
	for node: Node in menu.find_children("*", "", true, false):
		var control: Control = node as Control
		if (control is Label or control is Button) and control.is_visible_in_tree() and not _is_in_key_list(control):
			texts.append(read(control))
	return texts


func _is_in_key_list(control: Control) -> bool:
	var parent: Node = control.get_parent()
	while parent != null and not parent is KeyList:
		parent = parent.get_parent()
	return parent != null


## A label or button can hold the key of a text. The engine shows the text in the language of the moment.
func read(control: Control) -> String:
	return control.atr(control.get("text") as String)


func assert_all_in_language(texts: PackedStringArray, language: String, message: String) -> void:
	assert_gt(texts.size(), 1, message)
	var ukrainian: RegEx = RegEx.create_from_string("[А-Яа-яІіЇїЄєҐґ]")
	var a_key: RegEx = RegEx.create_from_string("^[A-Z]+(_[A-Z0-9]+)+$")
	for text: String in texts:
		assert_null(a_key.search(text), "%s: \"%s\" is no text" % [message, text])
		if language == "en":
			assert_null(ukrainian.search(text), "%s: \"%s\" is English" % [message, text])


## Waits until a scene of this class runs.
func until_scene(type: GDScript, seconds: float = 900.0) -> bool:
	var came: bool = await until(func() -> bool: return is_instance_of(scene(), type), seconds)
	assert_true(came, "%s runs" % type.get_global_name())
	await ticks(2)
	return came


func focused() -> String:
	var owner_of_focus: Control = get_viewport().gui_get_focus_owner()
	return String(owner_of_focus.name) if owner_of_focus != null else ""


## Menus read the key and not only its place, so these events have both, as real ones do.
func key(code: Key, pressed: bool) -> void:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func strike(code: Key) -> void:
	key(code, true)
	key(code, false)


func point_at(control: Control) -> Vector2:
	var place: Vector2 = control.get_viewport().get_final_transform() * control.get_global_rect().get_center()
	var event: InputEventMouseMotion = InputEventMouseMotion.new()
	event.position = place
	event.global_position = place
	Input.parse_input_event(event)
	Input.flush_buffered_events()
	return place


## Containers find a place for what has just been shown in the next frame.
func click_on(control: Control) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var place: Vector2 = point_at(control)
	for pressed: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		event.position = place
		event.global_position = place
		Input.parse_input_event(event)
	Input.flush_buffered_events()


func write_save(bytes: PackedByteArray) -> void:
	var file: FileAccess = FileAccess.open(QuestState.save_file, FileAccess.WRITE)
	file.store_buffer(bytes)
	file.close()


## The file of a game in stage 3, broken in one of the ways of BROKEN_FILES.
func broken_file(way: String) -> PackedByteArray:
	var whole: String = saved(3, 754.0).to_text()
	assert_not_null(SaveGame.from_text(whole), "before it is broken it can be read")
	match way:
		"cut off":
			return whole.left(floori(whole.length() / 2.0)).to_utf8_buffer()
		"no JSON":
			return "Полтва".to_utf8_buffer()
		"unknown version":
			return whole.replace('"version": %d' % SaveGame.VERSION, '"version": 99').to_utf8_buffer()
		_:
			return PackedByteArray([0xff, 0xfe, 0x00, 0xc3, 0x28, 0x80, 0x0a])


func saved(stage: int, played_s: float) -> SaveGame:
	var save: SaveGame = SaveGame.new()
	save.stage = stage
	save.played_s = played_s
	return save


## A main menu that takes "save" for what the file holds. Null: a file that cannot be read.
func menu_with(save: SaveGame) -> MenuWithSave:
	write_save("whatever".to_utf8_buffer())
	MenuWithSave.save = save
	var menu: Control = MAIN_MENU.instantiate()
	menu.set_script(MenuWithSave)
	add_child_autofree(menu)
	await ticks(2)
	return menu as MenuWithSave


## The player on a floor with the pause menu, but without the level. Without a window of its own
## the menu belongs to the one of the test run, which always has the focus. The player catches the
## mouse only in a real window, so that is done here.
func play(window: Window = null) -> void:
	add_block(Vector3.ZERO, Vector3(60.0, 0.5, 60.0))
	pause = PAUSE_MENU.instantiate()
	await start_at(Vector3.ZERO)
	if window != null:
		window.add_child(pause)
	else:
		add_child_autofree(pause)
	MousePointer.set_caught(true)
	await ticks(3)


## After the menu has been shut. The game goes on between two physics ticks, and in a test many of
## them can pass from one picture to the next, or none at all.
func until_play() -> void:
	for picture: int in 1000:
		if not get_tree().paused:
			return
		await get_tree().process_frame
	fail_test("the pause does not end")


func entry(menu: Node, unique_name: String) -> Button:
	return menu.get_node("%" + unique_name) as Button


## Lets pictures be drawn for so long, for what moves with the pictures and not with the physics.
## Returns the seconds that have really passed: a picture can take longer. The signal comes right
## before the nodes move, so they have moved by the time of a frame when the next one begins.
func pictures_for(seconds: float) -> float:
	var passed_s: float = 0.0
	while passed_s < seconds:
		passed_s += get_process_delta_time()
		await get_tree().process_frame
	return passed_s


# The main menu


func test_without_a_saved_game_a_new_one_comes_first() -> void:
	App.open_menu(get_tree())
	await until_scene(MainMenu)
	assert_false(entry(scene(), "Continue").visible)
	assert_false((scene().get_node("%SaveNote") as Label).visible)
	var way: Array[String] = []
	for step: int in 6:
		way.append(focused())
		strike(KEY_DOWN)
	assert_eq(way, ["NewGame", "Settings", "Credits", "Quit", "Language", "NewGame"] as Array[String], "round with the arrow")
	for step: int in 3:
		strike(KEY_UP)
	assert_eq(focused(), "Quit", "and back")


func test_a_saved_game_comes_first_and_says_how_far_it_is() -> void:
	var menu: MenuWithSave = await menu_with(saved(3, 754.0))
	assert_eq(focused(), "Continue")
	var note: Label = menu.get_node("%SaveNote")
	assert_true(note.visible)
	assert_eq(note.text, "Етап 3 з 5: «Посуха», зіграно 12 хв")
	assert_string_contains(MainMenu.describe(saved(1, 59.0)), "менше хвилини")
	assert_string_contains(MainMenu.describe(saved(5, 60.0)), "«Великий приплив», зіграно 1 хв")
	strike(KEY_ENTER)
	assert_eq(menu.continued, 1)
	assert_eq(menu.begun, 0)


func test_every_entry_works_with_the_mouse() -> void:
	var menu: MenuWithSave = await menu_with(saved(1, 0.0))
	for unique_name: String in ["Continue", "NewGame", "Settings", "Credits", "Quit", "Language"]:
		point_at(entry(menu, unique_name))
		assert_eq(focused(), unique_name, "the entry under the mouse is the chosen one")
	await click_on(entry(menu, "Continue"))
	await click_on(entry(menu, "NewGame"))
	await click_on(entry(menu, "Quit"))
	assert_eq([menu.continued, menu.begun, menu.quits], [1, 1, 1])
	await click_on(entry(menu, "Settings"))
	await ticks(2)
	assert_eq(menu.find_children("*", "SettingsMenu", true, false).size(), 1)


func test_a_new_game_asks_once_if_something_would_be_lost() -> void:
	var menu: MenuWithSave = await menu_with(saved(2, 200.0))
	entry(menu, "NewGame").grab_focus()
	strike(KEY_ENTER)
	assert_eq(menu.begun, 0, "it asks first")
	assert_false(menu.shows_entries())
	assert_eq(focused(), "No", "nothing is lost by pressing Enter twice")
	strike(KEY_ENTER)
	assert_true(menu.shows_entries())
	assert_eq(focused(), "NewGame", "back where she was")
	strike(KEY_ENTER)
	strike(KEY_ESCAPE)
	assert_true(menu.shows_entries(), "Esc leads back too")
	strike(KEY_ENTER)
	strike(KEY_UP)
	assert_eq(focused(), "Yes")
	strike(KEY_ENTER)
	assert_eq(menu.begun, 1)


func test_nothing_is_lost_in_the_first_stage() -> void:
	var menu: MenuWithSave = await menu_with(saved(1, 0.0))
	entry(menu, "NewGame").grab_focus()
	strike(KEY_ENTER)
	assert_eq(menu.begun, 1, "the saved game is the beginning of the level")


func test_a_broken_file_leads_to_the_offer_to_begin_anew(way: String = use_parameters(BROKEN_FILES)) -> void:
	var bytes: PackedByteArray = broken_file(way)
	write_save(bytes)
	App.open_menu(get_tree())
	await until_scene(MainMenu)
	assert_eq(focused(), "Continue")
	assert_string_contains(read(scene().get_node("%SaveNote") as Label), "не вдалося прочитати")
	strike(KEY_ENTER)
	var question: MenuQuestion = scene().get_node("%Question")
	assert_true(question.visible)
	assert_eq(read(question.get_node("Entries/Yes") as Button), "Почати рівень спочатку")
	strike(KEY_ESCAPE)
	assert_true((scene() as MainMenu).shows_entries())
	assert_eq(FileAccess.get_file_as_bytes(QuestState.save_file), bytes, "the file is still there")
	strike(KEY_ENTER)
	await click_on(question.get_node("Entries/Yes") as Button)
	await until_scene(LoadingScreen)
	assert_eq(FileAccess.get_file_as_bytes(QuestState.save_file), bytes, "until the new game begins")
	assert_true(await until(func() -> bool: return _runs(App.GAME), 900.0), "the game runs")
	assert_eq(QuestState.get_stage(), 1)
	assert_eq(WaterSystem.get_state(), WORKING)
	var save: SaveGame = SaveGame.read_from(QuestState.save_file)
	assert_not_null(save, "now the file holds the new game")
	if save != null:
		assert_eq(save.stage, 1)


func test_the_settings_open_and_close_in_the_main_menu() -> void:
	App.open_menu(get_tree())
	await until_scene(MainMenu)
	var menu: MainMenu = scene()
	await click_on(entry(menu, "Settings"))
	await ticks(2)
	var settings: SettingsMenu = menu.find_children("*", "SettingsMenu", true, false)[0]
	assert_true(settings.is_visible_in_tree())
	assert_true(settings.is_ancestor_of(get_viewport().gui_get_focus_owner()), "the keys work there")
	assert_false(menu.shows_entries())
	strike(KEY_ESCAPE)
	await ticks(2)
	assert_true(menu.shows_entries())
	assert_eq(focused(), "Settings")
	assert_false(is_instance_valid(settings))


## The size of the picture is at least 1920 x 1080 in the units of the menus, in every window.
func test_everything_fits_into_windows_of_every_shape(language: String = use_parameters(Settings.LANGUAGES)) -> void:
	speak(language)
	for shape: Vector2i in SHAPES:
		get_tree().root.size = shape
		var menu: MenuWithSave = await menu_with(saved(5, 1199.0))
		_assert_all_in_view(menu, shape)
		entry(menu, "NewGame").pressed.emit()
		await ticks(2)
		_assert_all_in_view(menu, shape)
		menu.free()
		pause = add_child_autofree(PAUSE_MENU.instantiate())
		pause.open()
		await ticks(2)
		_assert_all_in_view(pause, shape)
		entry(pause, "Restart").pressed.emit()
		await ticks(2)
		_assert_all_in_view(pause, shape)
		pause.free()
		get_tree().paused = false


## Myroslava stands at the right, whole from the hair to the boots. The title and the entries stay beside her.
func test_the_poster_stands_beside_the_entries_in_every_window(language: String = use_parameters(Settings.LANGUAGES)) -> void:
	speak(language)
	for shape: Vector2i in SHAPES:
		get_tree().root.size = shape
		var menu: MenuWithSave = await menu_with(saved(5, 1199.0))
		var view: Rect2 = get_viewport().get_visible_rect()
		var poster: Poster = menu.get_node("Poster") as Poster
		var seen: Rect2 = poster.get_global_rect()
		assert_true(view.grow(0.5).encloses(seen), "nothing of it is cut off in %s" % shape)
		assert_almost_eq(seen.end, view.end, Vector2.ONE, "in the lower right corner in %s" % shape)
		var picture: Vector2 = poster.texture.get_size()
		assert_almost_eq(seen.size.x / seen.size.y, picture.x / picture.y, 0.01, "not stretched in %s" % shape)
		# Her body and the harpoon gun begin at a quarter of the width.
		var her_left: float = seen.position.x + 0.25 * seen.size.x
		for stage: int in range(1, MainMenu.STAGE_NAMES.size() + 1):
			for played_s: float in [0.0, 5999.0]:
				(menu.get_node("%SaveNote") as Label).text = MainMenu.describe(saved(stage, played_s))
				await get_tree().process_frame
				for node: Node in menu.find_children("*", "Label", true, false) + menu.find_children("*", "Button", true, false):
					var control: Control = node as Control
					if control.is_visible_in_tree():
						assert_lt(control.get_global_rect().end.x, her_left, "%s in %s" % [control.name, shape])
		assert_eq(read(menu.get_node("Column/Title") as Label), "Полтва" if language == "uk" else "Poltva")
		menu.free()


func _assert_all_in_view(menu: Node, shape: Vector2i) -> void:
	var view: Rect2 = get_viewport().get_visible_rect()
	var seen: int = 0
	for kind: String in ["Label", "Button"]:
		for node: Node in menu.find_children("*", kind, true, false):
			var control: Control = node as Control
			if control.is_visible_in_tree():
				seen += 1
				assert_true(view.encloses(control.get_global_rect()), "%s in %s" % [control.name, shape])
				assert_true(control.size.x >= control.get_minimum_size().x, "%s has room in %s" % [control.name, shape])
	assert_gt(seen, 3, "there is something to see in %s" % shape)


# The language


## With the keyboard to English, and with the mouse back.
func test_one_press_in_the_main_menu_changes_the_language_at_once() -> void:
	var menu: MenuWithSave = await menu_with(saved(3, 754.0))
	var ukrainian: PackedStringArray = [
		"Полтва", "Сухий Брід", "Продовжити", "Етап 3 з 5: «Посуха», зіграно 12 хв", "Нова гра", "Налаштування",
		"Титри", "Вийти", "English",
	]
	assert_eq(texts_of(menu), ukrainian)
	strike(KEY_UP)
	assert_eq(focused(), "Language")
	strike(KEY_ENTER)
	assert_eq(Settings.language, "en")
	assert_eq(texts_of(menu), PackedStringArray([
		"Poltva", "Dry Ford", "Continue", "Stage 3 of 5: “Drought”, played for 12 min", "New game", "Settings",
		"Credits", "Quit", "Українська",
	]))
	assert_eq(focused(), "Language", "another press leads back")
	assert_true(menu.shows_entries())
	await click_on(entry(menu, "Language"))
	assert_eq(Settings.language, "uk")
	assert_eq(texts_of(menu), ukrainian)
	assert_eq([menu.continued, menu.begun, menu.quits], [0, 0, 0])


func test_the_state_of_the_saved_game_is_told_in_the_chosen_language() -> void:
	speak("en")
	var told: Array[String] = []
	for stage: int in range(1, 6):
		told.append(MainMenu.describe(saved(stage, 60.0 * stage)))
	assert_eq(told, [
		"Stage 1 of 5: “Entrance”, played for 1 min", "Stage 2 of 5: “Station”, played for 2 min",
		"Stage 3 of 5: “Drought”, played for 3 min", "Stage 4 of 5: “Abandoned tunnels”, played for 4 min",
		"Stage 5 of 5: “Great surge”, played for 5 min",
	] as Array[String])
	assert_eq(MainMenu.describe(saved(1, 59.0)), "Stage 1 of 5: “Entrance”, played for less than a minute")
	var menu: MenuWithSave = await menu_with(null)
	assert_eq(read(menu.get_node("%SaveNote") as Label), "The saved game could not be read")


func test_every_question_is_asked_in_the_chosen_language(language: String = use_parameters(Settings.LANGUAGES)) -> void:
	speak(language)
	var asked: Array[Array] = []
	for save: SaveGame in [saved(3, 754.0), null]:
		var menu: MenuWithSave = await menu_with(save)
		entry(menu, "NewGame" if save != null else "Continue").pressed.emit()
		asked.append(_question_in(menu, language))
		menu.free()
	await play()
	strike(KEY_ESCAPE)
	var texts: PackedStringArray = texts_of(pause)
	assert_all_in_language(texts, language, "the pause menu")
	assert_has(texts, "Tab – клавіші під час гри" if language == "uk" else "Tab – controls during the game")
	entry(pause, "Restart").pressed.emit()
	asked.append(_question_in(pause, language))
	strike(KEY_ESCAPE)
	entry(pause, "Leave").pressed.emit()
	asked.append(_question_in(pause, language))
	strike(KEY_ESCAPE)
	QuestState.delete_save()
	entry(pause, "Leave").pressed.emit()
	asked.append(_question_in(pause, language))
	assert_eq(asked, QUESTIONS[language])


## The title, the text and the button that does it.
func _question_in(menu: Node, language: String) -> Array:
	var texts: PackedStringArray = texts_of(menu.get_node("%Question"))
	assert_all_in_language(texts, language, "the question")
	assert_eq(texts[3], "Назад" if language == "uk" else "Back")
	return Array(texts.slice(0, 3))


## The settings can change the language too, and the hint is put together by the menu.
func test_the_pause_menu_follows_the_language_at_once() -> void:
	await play()
	strike(KEY_ESCAPE)
	assert_eq(texts_of(pause), PackedStringArray([
		"Пауза", "Продовжити", "Повернутися до контрольної точки", "Налаштування", "Вийти до головного меню",
		"Tab – клавіші під час гри",
	]))
	speak("en")
	assert_eq(texts_of(pause), PackedStringArray([
		"Paused", "Continue", "Restart from checkpoint", "Settings", "Quit to the main menu", "Tab – controls during the game",
	]))


## What a second start of the app does: it has the values of the project and reads the file.
## test_start does the same with two processes.
func test_the_choice_of_the_main_menu_survives_a_restart() -> void:
	Settings.file = ScratchFiles.path_of("menus.cfg")
	for language: String in ["en", "uk"]:
		var menu: MenuWithSave = await menu_with(saved(2, 200.0))
		entry(menu, "Language").pressed.emit()
		menu.free()
		Settings.language = "uk" if language == "en" else "en"
		Settings.apply()
		Settings.load_file()
		assert_eq(Settings.language, language)
		menu = await menu_with(saved(2, 200.0))
		assert_eq(read(entry(menu, "NewGame")), "New game" if language == "en" else "Нова гра")
		menu.free()


## The file is the same in both languages, and the game that was saved in one of them goes on in the other
## with everything that the file holds.
func test_a_saved_game_goes_on_in_the_other_language(from: String = use_parameters(Settings.LANGUAGES)) -> void:
	var to: String = "en" if from == "uk" else "uk"
	speak(from)
	write_save(JSON.stringify(_file_with_everything(3, &"")).to_utf8_buffer())
	App.open_menu(get_tree())
	await until_scene(MainMenu)
	strike(KEY_ENTER)
	assert_true(await until(func() -> bool: return _runs(App.GAME), 900.0), "the game runs")
	await ticks(5)
	strike(KEY_ESCAPE)
	assert_true(get_tree().paused, "no time passes between the two files")
	QuestState.save_game()
	var before: String = FileAccess.get_file_as_string(QuestState.save_file)
	assert_string_contains(before, "guard_mark_01", "it names lines and does not quote them")
	speak(to)
	QuestState.save_game()
	assert_eq(FileAccess.get_file_as_string(QuestState.save_file), before, "the file does not depend on the language")
	speak(from)
	App.open_menu(get_tree())
	await until_scene(MainMenu)
	entry(scene(), "Language").pressed.emit()
	assert_eq(Settings.language, to)
	assert_string_starts_with(read(scene().get_node("%SaveNote") as Label),
			"Stage 3 of 5: “Drought”" if to == "en" else "Етап 3 з 5: «Посуха»")
	entry(scene(), "Continue").pressed.emit()
	assert_true(await until(func() -> bool: return _runs(App.GAME), 900.0), "the game runs again")
	assert_eq(Settings.language, to)
	assert_eq(QuestState.get_stage(), 3)
	assert_eq(WaterSystem.get_state(), DROUGHT)
	QuestState.save_game()
	var after: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(QuestState.save_file))
	var expected: Dictionary = JSON.parse_string(before)
	assert_between(float(after["played_s"]), float(expected["played_s"]), float(expected["played_s"]) + 10.0)
	after["played_s"] = expected["played_s"]
	for list: String in ["things_taken", "lines_heard", "facts_known"]:
		(after[list] as Array).sort()
		(expected[list] as Array).sort()
	assert_eq_deep(after, expected)


func test_only_a_new_game_in_english_tells_of_the_accent() -> void:
	speak("en")
	App.open_new_game(get_tree())
	await until_scene(LoadingScreen)
	var accent: Label = scene().get_node("%Accent")
	assert_true(accent.is_visible_in_tree())
	assert_eq(read(accent),
			"Some people here speak English with a Ukrainian accent.\nThis is intentional: the story takes place in Lviv.")
	speak("uk")
	assert_false(accent.visible, "the Ukrainian version has no such text")
	App.open_menu(get_tree())
	await until_scene(MainMenu)
	speak("en")
	saved(3, 754.0).write_to(QuestState.save_file)
	assert_true(App.open_saved_game(get_tree()))
	await until_scene(LoadingScreen)
	assert_false((scene().get_node("%Accent") as Label).visible, "whoever goes on has heard the voices")
	App.open_menu(get_tree())
	await until_scene(MainMenu)
	App.open_new_game(get_tree())
	await until_scene(LoadingScreen)
	assert_true((scene().get_node("%Accent") as Label).visible)


## The word stands whole, and only its dots come and go. The text about the accent stands above it, and
## the water never comes as high as the word.
func test_the_texts_of_the_loading_screen_cover_nothing(language: String = use_parameters(Settings.LANGUAGES)) -> void:
	speak(language)
	App.is_new_game = true
	var screen: Control = LOADING.instantiate()
	screen.set_script(CountingLoadingScreen)
	add_child_autofree(screen)
	screen.set_process(false)
	var word: Label = screen.get_node("%Word")
	var accent: Label = screen.get_node("%Accent")
	# The second number is the share of the height where the surface stands when all is loaded.
	var water: Shader = ((screen.get_node("%Water") as ColorRect).material as ShaderMaterial).shader
	var highest: float = float(RegEx.create_from_string("surface_at = vec2\\([0-9.]+, ([0-9.]+)\\)").search(water.code).get_string(1))
	assert_between(highest, 0.6, 1.0)
	for shape: Vector2i in SHAPES:
		get_tree().root.size = shape
		await ticks(2)
		var view: Rect2 = get_viewport().get_visible_rect()
		assert_true(view.encloses(word.get_global_rect()), "the word in %s" % shape)
		assert_lt(word.get_global_rect().end.y, view.size.y * highest, "over the water in %s" % shape)
		assert_eq(accent.visible, language == "en")
		if accent.visible:
			assert_true(view.encloses(accent.get_global_rect()), "the text about the accent in %s" % shape)
			assert_lt(accent.get_global_rect().end.y, word.get_global_rect().position.y, "above the word in %s" % shape)
	pictures_often()
	for picture: int in 60:
		assert_string_starts_with(word.text.left(word.visible_characters), "Завантаження" if language == "uk" else "Loading")
		await get_tree().process_frame


func test_the_credits_speak_the_chosen_language_and_fit(language: String = use_parameters(Settings.LANGUAGES)) -> void:
	speak(language)
	var credits: Control = CREDITS.instantiate()
	add_child_autofree(credits)
	credits.set_process(false)
	var texts: PackedStringArray = texts_of(credits)
	assert_all_in_language(texts, language, "the credits")
	var accent: Label = credits.get_node("%Accent")
	assert_eq(accent.visible, language == "en", "only the English voices have an accent")
	if language == "en":
		assert_eq(texts[texts.find(read(credits.get_node("%Roll/Voices") as Label)) + 1],
				"The Ukrainian accent of some English voices is intentional.", "after what is said of the voices")
	assert_has(texts, "Дякуємо за гру" if language == "uk" else "Thank you for playing")
	for shape: Vector2i in SHAPES:
		get_tree().root.size = shape
		await ticks(2)
		var view: Rect2 = get_viewport().get_visible_rect()
		for node: Node in credits.get_node("%Roll").find_children("*", "Label", true, false):
			var seen: Rect2 = (node as Label).get_global_rect()
			assert_between(seen.end.x, 0.0, view.end.x, "%s in %s" % [node.name, shape])
		var hint: Label = credits.get_node("Bar/Row/Hint")
		assert_gte(hint.size.x, hint.get_minimum_size().x, "the keys have room in %s" % shape)
		assert_true(view.encloses((credits.get_node("%Bar") as Control).get_global_rect()), "the bar in %s" % shape)
	entry(credits, "ToLicences").pressed.emit()
	assert_all_in_language(texts_of(credits.get_node("%Page")), language, "the page of the licences")
	for shape: Vector2i in SHAPES:
		get_tree().root.size = shape
		await ticks(2)
		assert_true(get_viewport().get_visible_rect().encloses((credits.get_node("%Page") as Control).get_global_rect()),
				"the page in %s" % shape)
	speak("uk" if language == "en" else "en")
	assert_eq(accent.visible, language == "uk", "it follows at once")


func test_the_mouse_is_free_in_the_main_menu_and_in_the_credits() -> void:
	MousePointer.set_caught(true)
	App.open_menu(get_tree())
	await until_scene(MainMenu)
	assert_false(MousePointer.is_caught(), "in the main menu")
	MousePointer.set_caught(true)
	App.open_credits(get_tree())
	await until_scene(Credits)
	assert_false(MousePointer.is_caught(), "in the credits")


# From the menu to the game and back


## While the files are read nothing of the level exists. Then it stands behind the picture, which
## goes on moving, but nothing of it runs or sounds, and no time of the game passes.
func test_nothing_of_the_level_runs_while_it_loads() -> void:
	App.open_menu(get_tree())
	await until_scene(MainMenu)
	pictures_often()
	strike(KEY_ENTER)
	await until_scene(LoadingScreen)
	var word: Label = scene().get_node("%Word")
	var picture: Control = scene().get_node("%Curtain/Picture")
	var letters: Dictionary[int, bool] = {}
	var found: Dictionary[String, bool] = {}
	var pictures_behind: int = 0
	while scene() is LoadingScreen:
		letters[word.visible_characters] = true
		if not get_tree().get_nodes_in_group(Zone.GROUP).is_empty():
			pictures_behind += 1
			found["the tree goes on"] = found.get("the tree goes on", false) or not get_tree().paused
			found["it is seen"] = found.get("it is seen", false) or picture.modulate.a < 1.0 or not picture.is_visible_in_tree()
			found["time passes"] = found.get("time passes", false) or QuestState.get_played_s() > 0.0
			found["somebody speaks"] = found.get("somebody speaks", false) or VoicePlayer.is_busy()
			found["something sounds"] = found.get("something sounds", false) or _is_anything_heard()
		await get_tree().process_frame
	assert_gt(pictures_behind, 1, "the level is drawn behind the picture before it is seen")
	assert_eq(found.keys().filter(func(what: String) -> bool: return found[what]), [])
	assert_gt(letters.size(), 1, "the word moves")
	assert_true(await until(func() -> bool: return scene() != null, 60.0))
	assert_eq(scene().scene_file_path, App.GAME)
	assert_eq(get_tree().get_nodes_in_group(Zone.GROUP).size(), 7)
	assert_eq(QuestState.get_stage(), 1)
	assert_false(get_tree().paused)
	var is_over: Callable = func() -> bool:
		return get_tree().root.find_children("*", "LoadingCurtain", true, false).is_empty()
	assert_false(is_over.call(), "it fades")
	assert_true(await until(is_over, 10.0), "the picture gives way")
	assert_eq(get_tree().root.find_children("*", "FirstDraw", true, false).size(), 0, "nothing stays before her eyes")


## Whether a sound of the level can be heard. The music belongs to no scene and may go on.
func _is_anything_heard() -> bool:
	for zone: Node in get_tree().get_nodes_in_group(Zone.GROUP).slice(0, 1):
		var game: Node = zone.owner.get_parent() if zone.owner != null else zone.get_parent().get_parent()
		for kind: String in ["AudioStreamPlayer", "AudioStreamPlayer2D", "AudioStreamPlayer3D"]:
			for node: Node in game.find_children("*", kind, true, false):
				if node.get("playing") and not node.get("stream_paused") and node.can_process():
					return true
	return false


## A fast Mac loads the level sooner than anybody can read why some voices have an accent.
func test_the_text_about_the_accent_stands_long_enough() -> void:
	speak("en")
	App.open_new_game(get_tree())
	await until_scene(LoadingScreen)
	var curtain: LoadingCurtain = scene().get_node("%Curtain")
	assert_gte(curtain.reading_s, 5.0, "for 18 words")
	assert_false(curtain.is_read())
	while scene() is LoadingScreen and (scene() as LoadingScreen).get_step() < LoadingScreen.Step.DRAWING:
		await get_tree().process_frame
	# So long that the level is ready before it, however busy this machine is.
	curtain.reading_s = 1000000.0
	await pictures_for(LoadingScreen.LONGEST_DRAWING_S * 4.0)
	assert_true(scene() is LoadingScreen, "it waits for the reader")
	assert_true(get_tree().paused, "and the game with it")
	speak("uk")
	assert_true(curtain.is_read(), "there is nothing to read")
	assert_true(await until(func() -> bool: return _runs(App.GAME), 900.0), "the game is there")


## The window can lose the focus while the level already stands behind the picture.
func test_the_game_waits_if_the_window_has_lost_the_focus_while_it_loaded() -> void:
	App.open_new_game(get_tree())
	await until_scene(LoadingScreen)
	while scene() is LoadingScreen and get_tree().get_nodes_in_group(Zone.GROUP).is_empty():
		await get_tree().process_frame
	get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert_true(await until(func() -> bool: return _runs(App.GAME), 900.0), "the game is there")
	pause = scene().get_node("PauseMenu")
	assert_true(pause.is_open())
	assert_true(get_tree().paused, "and stands still")
	strike(KEY_ESCAPE)
	await until_play()
	assert_false(get_tree().paused)
	pause = null


## The level stands behind the picture of the loading screen then. Esc twice would open and close
## its pause menu, and it would go on unseen.
func test_keys_do_not_reach_the_level_before_it_is_seen() -> void:
	App.open_new_game(get_tree())
	await until_scene(LoadingScreen)
	while scene() is LoadingScreen and get_tree().get_nodes_in_group(Zone.GROUP).is_empty():
		await get_tree().process_frame
	assert_true(scene() is LoadingScreen)
	var hidden: PauseMenu = get_tree().root.find_children("*", "PauseMenu", true, false)[0]
	strike(KEY_ESCAPE)
	assert_false(hidden.is_open())
	assert_true(get_tree().paused)
	# As when the window has lost the focus.
	hidden.open()
	strike(KEY_ESCAPE)
	assert_true(hidden.is_open(), "nor does it close")
	assert_true(get_tree().paused)
	assert_true(await until(func() -> bool: return _runs(App.GAME), 900.0), "the game is there")
	strike(KEY_ESCAPE)
	await until_play()
	assert_false(hidden.is_open(), "now the key counts")


## Out of the loading screen before its end, in each of its steps.
func test_the_loading_can_be_left(step: int = use_parameters([0, 1, 2])) -> void:
	App.open_new_game(get_tree())
	await until_scene(LoadingScreen)
	while scene() is LoadingScreen and (scene() as LoadingScreen).get_step() < step:
		await get_tree().process_frame
	assert_true(scene() is LoadingScreen)
	App.open_menu(get_tree())
	await until_scene(MainMenu)
	await ticks(30)
	assert_false(get_tree().paused)
	assert_false(get_viewport().disable_3d)
	assert_eq(get_tree().get_nodes_in_group(Zone.GROUP).size(), 0, "the level is gone")
	assert_eq(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), 0.0)


## The engine writes an error for every file that it has to break off, so the app waits.
func test_closing_the_window_while_the_game_loads_ends_the_app_afterwards() -> void:
	var screen: Control = LOADING.instantiate()
	screen.set_script(CountingLoadingScreen)
	add_child_autofree(screen)
	var counting: CountingLoadingScreen = screen as CountingLoadingScreen
	assert_false(get_tree().auto_accept_quit, "the engine does not end it by itself")
	counting.notification(NOTIFICATION_WM_CLOSE_REQUEST)
	assert_eq(counting.quits, 0, "not at once")
	assert_true(await until(func() -> bool: return not counting.is_processing(), 900.0), "the loading ends")
	await ticks(2)
	assert_eq(counting.quits, 1)
	assert_null(scene(), "the game does not open any more")


func test_closing_the_window_ends_the_app_at_once_when_the_game_runs() -> void:
	App.open_new_game(get_tree())
	await until_scene(LoadingScreen)
	assert_false(get_tree().auto_accept_quit, "not while it loads")
	assert_true(await until(func() -> bool: return _runs(App.GAME), 900.0), "the game runs")
	assert_true(get_tree().auto_accept_quit)
	assert_true(MousePointer.is_caught(), "and holds the mouse")


## The whole way with a real file, written by the game itself.
func test_a_saved_game_goes_on_where_it_was() -> void:
	App.open_new_game(get_tree())
	assert_true(await until(func() -> bool: return _runs(App.GAME), 900.0), "the game runs")
	QuestState.end_intro()
	await ticks(90)
	player = scene().get_node("Player")
	var beginning: Vector3 = player.global_position
	(player.find_children("*", "PlayerWeapons", true, false)[0] as PlayerWeapons).set_harpoons(3)
	(player.find_children("*", "PlayerPurse", true, false)[0] as PlayerPurse).add_matches(7 - BALANCE.matches_at_start)
	QuestState.hear(LINE)
	# Story lets her say it when stage 3 begins, also in a loaded game.
	QuestState.hear(&"myroslava_drought_01")
	# Sych calls whoever comes near and has not heard him yet, and the checkpoint is near him.
	for call: StringName in Sych.CALLS:
		QuestState.hear(call)
	QuestState.begin_stage(3)
	var before: SaveGame = SaveGame.read_from(QuestState.save_file)
	assert_eq(before.harpoons, 3)
	assert_eq(before.stage, 3)
	player = null
	App.open_menu(get_tree())
	await until_scene(MainMenu)
	assert_eq((scene().get_node("%SaveNote") as Label).text, "Етап 3 з 5: «Посуха», зіграно менше хвилини")
	strike(KEY_ENTER)
	await until_scene(LoadingScreen)
	assert_true(await until(func() -> bool: return _runs(App.GAME), 900.0), "the game runs again")
	await ticks(3)
	player = scene().get_node("Player")
	assert_eq(QuestState.get_stage(), 3)
	assert_eq(WaterSystem.get_state(), DROUGHT)
	assert_between(QuestState.get_played_s(), before.played_s, before.played_s + 10.0)
	var place: Vector3 = (scene().find_child("Drought", true, false) as Checkpoint).get_place().origin
	assert_lt(player.global_position.distance_to(place), 1.0, "she stands at the checkpoint of the drought")
	assert_gt(player.global_position.distance_to(beginning), 5.0, "and not where the level begins")
	QuestState.save_game()
	var after: SaveGame = SaveGame.read_from(QuestState.save_file)
	after.played_s = before.played_s
	# The lamp has burned for a moment since then.
	assert_almost_eq(after.lamp_charge_s, before.lamp_charge_s, 10.0)
	after.lamp_charge_s = before.lamp_charge_s
	assert_eq(after.to_text(), before.to_text(), "nothing else has changed")
	player = null


## The file is written here by hand, and every field in it has another value than in a new game.
## Nobody can lose the wrench in this level, but the file can say so. When the level has taken all
## that out of the file, it writes the same into the next one.
func test_every_field_of_the_file_is_there_in_the_running_game(moment: Array = use_parameters(SAVED_MOMENTS)) -> void:
	var stage: int = moment[0]
	var choice: StringName = moment[1]
	var before: Dictionary = _file_with_everything(stage, choice)
	write_save(JSON.stringify(before).to_utf8_buffer())
	App.open_menu(get_tree())
	await until_scene(MainMenu)
	assert_eq((scene().get_node("%SaveNote") as Label).text, "%s, зіграно 12 хв" % moment[2])
	strike(KEY_ENTER)
	assert_true(await until(func() -> bool: return _runs(App.GAME), 900.0), "the game runs")
	player = scene().get_node("Player")
	var weapons: PlayerWeapons = player.get_node("Camera/Weapons")
	var lamp: PlayerLamp = player.get_node("Camera/Lamp")
	var purse: PlayerPurse = player.get_node("Purse")
	assert_eq(QuestState.get_stage(), stage)
	assert_eq(QuestState.get_choice(), choice)
	assert_almost_eq(feet(), moment[3] as Vector3, Vector3.ONE * 0.05, "at the checkpoint of the stage")
	assert_eq(weapons.get_harpoons(), 5)
	assert_false(weapons.has_wrench(), "no wrench")
	assert_true(weapons.is_damp(), "the gun is damp")
	assert_almost_eq(lamp.get_charge_s(), 123.5, 0.001)
	assert_eq(purse.get_matches(), 7)
	assert_eq(purse.get_rags(), 2)
	assert_true(purse.has_map(), "she has a map")
	assert_eq(purse.get_maps(), PlayerPurse.MAPS, "one from Sych and one from Yurchyk")
	assert_eq(purse.get_map_state(PlayerPurse.TRUE_MAP), WaterSystem.State.SURGE)
	assert_eq(purse.get_map_state(PlayerPurse.FREE_MAP), WaterSystem.State.DROUGHT)
	assert_true((scene().find_children("*", "OneWayDoor", true, false)[0] as OneWayDoor).is_open(), "the door is open")
	assert_eq(_things_gone(), ["Matches/Tunnel", "Pickups/QuayNet", "Pickups/Tunnel"] as Array[String])
	assert_eq(QuestState.get_facts(), _names(before["facts_known"]))
	assert_eq(Lines.get_ids().filter(QuestState.has_heard).size(), (before["lines_heard"] as Array).size())
	for line: String in before["lines_heard"]:
		assert_true(QuestState.has_heard(StringName(line)), line)
	assert_between(QuestState.get_played_s(), 754.25, 755.25)
	# Before the choice the dam cracks once more, and the time for the choice begins anew.
	var is_to_choose: bool = stage == 5 and choice.is_empty()
	var water: WaterSystem.State = DROUGHT if stage < 5 else WaterSystem.State.SURGE
	assert_eq([WaterSystem.get_state(), WaterSystem.is_moving()], [water, is_to_choose])
	assert_eq(QuestState.can_choose(), is_to_choose)
	QuestState.save_game()
	var after: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(QuestState.save_file))
	assert_between(float(after["played_s"]), 754.25, 755.25)
	after["played_s"] = before["played_s"]
	(after["things_taken"] as Array).sort()
	(before["things_taken"] as Array).sort()
	# Read back, so that both have only the kind of numbers that JSON has.
	assert_eq_deep(after, JSON.parse_string(JSON.stringify(before)))
	player = null


## The water of stage 2 is up to the file: it is the one in which she came to the checkpoint.
func _file_with_everything(stage: int, choice: StringName) -> Dictionary:
	var file: Dictionary = {
		"version": 1,
		"stage": stage,
		"step": 0,
		"water": "drought" if choice.is_empty() else "surge",
		"equipment": {
			"harpoons": 5, "wrench": false, "lamp_charge_s": 123.5, "gun_damp": true,
			"matches": 7, "rags": 2, "map": "surge", "free_map": "drought",
		},
		"lines_heard": ["myroslava_arrival_01", "guard_mark_01", "myroslava_drought_01"],
		"facts_known": ["bell_was_seen_ringing", "hnat_pays_for_the_answer", "tunnels_are_on_the_map"],
		"choice": null,
		"things_taken": ["Matches/Tunnel", "Pickups/Tunnel", "Pickups/QuayNet"],
		"door_is_open": true,
		"since_offer_s": 0.0,
		"floors_visited": ["quay", "tier_2"],
		"since_floors_s": 0.0,
		"played_s": 754.25,
	}
	if not choice.is_empty():
		file["choice"] = String(choice)
	if choice == &"truth":
		(file["facts_known"] as Array).append("bell_was_rung")
	elif choice == &"silence":
		(file["facts_known"] as Array).append("gates_were_closed")
	return file


## The harpoons and tubes of matches that cannot be seen any more.
func _things_gone() -> Array[String]:
	var gone: Array[String] = []
	for group: String in ["Pickups", "Matches"]:
		for thing: Node3D in scene().get_node("DryFord").get_node(group).get_children():
			if not thing.visible:
				gone.append("%s/%s" % [group, thing.name])
	gone.sort()
	return gone


func _names(texts: Array) -> Array[StringName]:
	var names: Array[StringName] = []
	for text: String in texts:
		names.append(StringName(text))
	return names


## Three times from the game to the menu and back, each time out of the middle of something.
func test_the_way_round_leaves_nothing_behind() -> void:
	var nodes: Array[int] = []
	var links: Array[int] = []
	for round_number: int in 3:
		App.open_new_game(get_tree())
		assert_true(await until(func() -> bool: return _runs(App.GAME), 900.0), "the game runs")
		QuestState.end_intro()
		await ticks(5)
		assert_eq(WaterSystem.get_state(), WORKING)
		assert_eq(QuestState.get_stage(), 1)
		assert_eq(QuestState.get_choice(), &"")
		player = scene().get_node("Player")
		match round_number:
			0:
				VoicePlayer.play(LINE, player)
				VoicePlayer.play(LINE, player)
			1:
				WaterSystem.request_state(DROUGHT)
				QuestState.ring_bell()
			2:
				QuestState.begin_stage(5)
		await ticks(20)
		pause = scene().get_node("PauseMenu")
		strike(KEY_ESCAPE)
		assert_true(pause.is_open())
		await click_on(entry(pause, "Leave"))
		await click_on(pause.get_node("%Question/Entries/Yes") as Button)
		await until_scene(MainMenu)
		pause = null
		player = null
		assert_false(get_tree().paused)
		assert_false(VoicePlayer.is_busy())
		assert_eq(WaterSystem.get_state(), WORKING)
		assert_false(WaterSystem.is_moving())
		assert_eq(focused(), "Continue", "the saved game can go on")
		await ticks(30)
		# The music keeps a piece that gave way, to go on with it later, and drops it in a new level.
		var pieces: int = MusicPlayer.get_child_count()
		assert_lt(pieces, 6, "players of the music after round %d" % round_number)
		nodes.append(int(Performance.get_monitor(Performance.OBJECT_NODE_COUNT)) - pieces)
		links.append(_count_links())
	assert_eq(nodes[2], nodes[0], "nodes in the menu after each round: %s" % str(nodes))
	assert_eq(links[2], links[0], "who listens to the autoloads after each round: %s" % str(links))
	assert_eq(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT), 0.0)


func _runs(path: String) -> bool:
	return scene() != null and scene().scene_file_path == path


func _count_links() -> int:
	var count: int = 0
	for autoload: Node in [WaterSystem, NoiseBus, QuestState, VoicePlayer, Settings]:
		for described: Dictionary in autoload.get_signal_list():
			count += autoload.get_signal_connection_list(described["name"]).size()
	return count


# Pause


func test_esc_stops_the_game_and_lets_it_go_on() -> void:
	await play()
	press(KEY_W)
	await ticks(30)
	strike(KEY_ESCAPE)
	assert_true(pause.is_open())
	assert_false(MousePointer.is_caught(), "the mouse is free for the menu")
	assert_eq(focused(), "Resume")
	var place: Vector3 = feet()
	var played_s: float = QuestState.get_played_s()
	await ticks(60)
	assert_eq(feet(), place, "she stands still although the key is held")
	assert_eq(QuestState.get_played_s(), played_s, "the time does not count")
	strike(KEY_ESCAPE)
	assert_false(pause.is_open())
	assert_true(MousePointer.is_caught(), "the mouse turns her head again")
	assert_eq(focused(), "", "no hidden entry can be pressed")
	await until_play()
	await ticks(30)
	assert_gt(place.distance_to(feet()), 0.5, "she walks on")
	assert_gt(QuestState.get_played_s(), played_s)


func test_a_line_waits_for_the_end_of_the_pause() -> void:
	await play()
	VoicePlayer.play(LINE, player)
	VoicePlayer.play(&"teofila_bell_02", player)
	await ticks(10)
	watch_signals(VoicePlayer)
	strike(KEY_ESCAPE)
	await ticks(60 * 60)
	assert_signal_not_emitted(VoicePlayer.line_ended, "a minute later the same line still stands")
	assert_true(VoicePlayer.is_talking())
	strike(KEY_ESCAPE)
	await until_play()
	assert_true(await until(func() -> bool: return not VoicePlayer.is_talking(), 60.0))
	assert_signal_emit_count(VoicePlayer.line_ended, 2)


func test_a_fall_waits_too() -> void:
	await play()
	player.place_at(Vector3(0.0, 8.0, 0.0))
	await ticks(20)
	assert_false(player.is_on_ground())
	var height: float = feet().y
	assert_between(height, 1.0, 7.9)
	strike(KEY_ESCAPE)
	await ticks(120)
	assert_eq(feet().y, height, "she hangs in the air")
	strike(KEY_ESCAPE)
	await until_play()
	assert_true(await until(player.is_on_ground, 5.0))
	assert_almost_eq(feet().y, 0.0, 0.01)


func test_the_time_for_the_choice_stands_still() -> void:
	await play()
	QuestState.begin_stage(5)
	await ticks(60)
	watch_signals(QuestState)
	var left_s: float = QuestState.get_choice_left_s()
	var height: float = WaterSystem.get_height()
	assert_between(left_s, 30.0, BALANCE.choice_time_s - 0.5)
	strike(KEY_ESCAPE)
	await ticks(ceili(BALANCE.choice_time_s / TICK_S) + 60)
	assert_eq(QuestState.get_choice_left_s(), left_s)
	assert_eq(WaterSystem.get_height(), height, "and so does the water")
	assert_signal_not_emitted(QuestState.choice_missed)
	strike(KEY_ESCAPE)
	await until_play()
	await ticks(60)
	assert_between(QuestState.get_choice_left_s(), left_s - 2.0, left_s - 0.95, "a second later")
	assert_gt(WaterSystem.get_height(), height)


## The key that closes the menu can also be the one that uses things: here Enter does both, and
## it is down and up again within one tick.
func test_what_closes_the_menu_does_nothing_in_the_game() -> void:
	await play()
	var weapons: PlayerWeapons = player.get_node("Camera/Weapons")
	var thing: Interactable = Interactable.new()
	thing.position = Vector3(0.0, 1.5, -1.2)
	thing.size = Vector3(0.8, 0.8, 0.2)
	add_child_autofree(thing)
	watch_signals(thing)
	watch_signals(weapons)
	var enter: InputEventKey = InputEventKey.new()
	enter.physical_keycode = KEY_ENTER
	InputMap.action_add_event(&"interact", enter)
	await ticks(5)
	for way: Callable in [
		func() -> void: strike(KEY_ENTER),
		func() -> void: await click_on(entry(pause, "Resume")),
		func() -> void: strike(KEY_ESCAPE),
	]:
		strike(KEY_ESCAPE)
		await ticks(3)
		assert_true(pause.is_open())
		await way.call()
		assert_false(pause.is_open())
		await until_play()
		await ticks(20)
	assert_signal_not_emitted(thing.used)
	assert_signal_not_emitted(weapons.sounded)
	strike(KEY_ENTER)
	await ticks(5)
	assert_signal_emit_count(thing.used, 1, "in the game the key does what it should")
	click()
	await ticks(5)
	assert_signal_emitted(weapons.sounded, "and the button too")
	InputMap.action_erase_event(&"interact", enter)


func test_the_game_stops_when_the_window_loses_the_focus() -> void:
	await play()
	for what: int in [NOTIFICATION_APPLICATION_FOCUS_OUT, NOTIFICATION_WM_WINDOW_FOCUS_OUT]:
		get_tree().root.propagate_notification(what)
		assert_true(pause.is_open())
		assert_true(get_tree().paused)
		get_tree().root.propagate_notification(what)
		strike(KEY_ESCAPE)
		await until_play()


## The app may have started behind another window. It gets the focus a moment after its window has
## opened, so the menu does not open at once. A window that is not shown never has the focus.
func test_the_game_stops_soon_after_the_start_if_the_window_has_no_focus() -> void:
	var window: Window = Window.new()
	window.visible = false
	add_child_autofree(window)
	await play(window)
	await ticks(20)
	assert_false(pause.is_open(), "the window may still get the focus")
	assert_false(get_tree().paused)
	await ticks(20)
	assert_true(pause.is_open())
	assert_true(get_tree().paused)
	assert_false(MousePointer.is_caught())


## Esc belongs to the final shots then, but they wait while the player is at another window.
func test_after_the_end_only_a_lost_focus_stops_the_game() -> void:
	await play()
	QuestState.begin_stage(5)
	assert_true(QuestState.choose(QuestState.TRUTH))
	QuestState.end_level()
	strike(KEY_ESCAPE)
	await ticks(3)
	assert_false(pause.is_open())
	assert_false(get_tree().paused)
	get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert_true(pause.is_open())
	assert_true(get_tree().paused)
	assert_false(entry(pause, "Restart").is_visible_in_tree(), "there is no way back any more")
	strike(KEY_DOWN)
	assert_eq(focused(), "Settings", "the next one that is seen")
	strike(KEY_ESCAPE)
	await until_play()
	assert_false(get_tree().paused)


## Esc held down cuts the ending short. The same key leaves the credits, but not while it is still
## held from before.
func test_the_end_of_the_level_leads_to_the_credits_and_to_a_menu_without_a_saved_game() -> void:
	App.open_new_game(get_tree())
	assert_true(await until(func() -> bool: return _runs(App.GAME), 900.0), "the game runs")
	QuestState.end_intro()
	await ticks(5)
	QuestState.begin_stage(5)
	assert_true(QuestState.choose(QuestState.TRUTH))
	assert_true(QuestState.has_save())
	QuestState.end_level()
	await ticks(5)
	key(KEY_ESCAPE, true)
	assert_true(await until_scene(Credits), "the ending leads there")
	for repeat: int in 10:
		var echo: InputEventKey = InputEventKey.new()
		echo.physical_keycode = KEY_ESCAPE
		echo.keycode = KEY_ESCAPE
		echo.pressed = true
		echo.echo = true
		Input.parse_input_event(echo)
		Input.flush_buffered_events()
		await ticks(2)
	key(KEY_ESCAPE, false)
	await ticks(5)
	assert_true(scene() is Credits, "they stay until Esc is pressed again")
	assert_eq(WaterSystem.get_state(), WORKING)
	strike(KEY_ESCAPE)
	await until_scene(MainMenu)
	assert_false(QuestState.has_save())
	assert_false(entry(scene(), "Continue").visible)
	assert_eq(focused(), "NewGame")


func test_the_way_back_to_the_checkpoint_asks_first() -> void:
	await play()
	watch_signals(QuestState)
	press(KEY_W)
	await ticks(60)
	release(KEY_W)
	await ticks(30)
	var place: Vector3 = feet()
	strike(KEY_ESCAPE)
	await click_on(entry(pause, "Restart"))
	assert_eq(focused(), "No")
	strike(KEY_ESCAPE)
	assert_true(pause.is_open(), "Esc answers the question and does not close the menu")
	assert_eq(focused(), "Restart")
	assert_signal_not_emitted(QuestState.checkpoint_restored)
	pictures_often()
	strike(KEY_ENTER)
	strike(KEY_UP)
	strike(KEY_ENTER)
	assert_false(pause.is_open())
	await until_play()
	await ticks(2)
	assert_signal_emit_count(QuestState.checkpoint_restored, 1)
	assert_gt(place.distance_to(feet()), 1.0)
	assert_almost_eq(feet(), Vector3.ZERO, Vector3.ONE * 0.05, "at the beginning of the level")
	var cover: ColorRect = pause.get_node("%Cover")
	assert_true(cover.visible, "the picture comes back slowly")
	assert_true(await until(func() -> bool: return not cover.visible, 3.0))
	strike(KEY_ESCAPE)
	assert_true(pause.is_open())
	strike(KEY_ESCAPE)
	assert_false(pause.is_open())
	await until_play()
	await ticks(2)
	assert_signal_emit_count(QuestState.checkpoint_restored, 1, "the next pause leads back to where she was")


func test_leaving_says_what_becomes_of_the_game() -> void:
	await play()
	var text: Label = pause.get_node("%Question/Text")
	strike(KEY_ESCAPE)
	await click_on(entry(pause, "Leave"))
	assert_string_contains(read(text), "з останньої контрольної точки")
	strike(KEY_ESCAPE)
	QuestState.delete_save()
	QuestState.save_file = ""
	strike(KEY_ENTER)
	assert_string_contains(read(text), "не збережено", "a game with --game cannot go on")


func test_the_settings_open_and_close_in_the_pause() -> void:
	await play()
	strike(KEY_ESCAPE)
	await click_on(entry(pause, "Settings"))
	await ticks(2)
	var settings: SettingsMenu = pause.find_children("*", "SettingsMenu", true, false)[0]
	assert_true(settings.can_process(), "although the tree is paused")
	strike(KEY_RIGHT)
	strike(KEY_RIGHT)
	strike(KEY_ENTER)
	strike(KEY_DOWN)
	strike(KEY_DOWN)
	strike(KEY_LEFT)
	assert_lt(Settings.volume_master, 1.0, "the third page is the sound, and the arrow turns it down")
	strike(KEY_ESCAPE)
	assert_true(pause.is_open(), "Esc closes the settings and not the pause")
	assert_true(get_tree().paused)
	assert_eq(focused(), "Settings")
	await ticks(2)
	assert_false(is_instance_valid(settings))
	strike(KEY_ESCAPE)
	assert_false(pause.is_open())


# Credits


func test_the_credits_run_by_themselves_and_lead_to_the_menu() -> void:
	App.open_menu(get_tree())
	await until_scene(MainMenu)
	await click_on(entry(scene(), "Credits"))
	await until_scene(Credits)
	var roll: Control = scene().get_node("%Roll")
	var slow: float = await _speed_of(roll)
	assert_gt(slow, 20.0, "pixels in a second")
	key(KEY_DOWN, true)
	var fast: float = await _speed_of(roll)
	key(KEY_DOWN, false)
	assert_gt(fast, slow * 4.0, "with the arrow")
	assert_eq((roll.get_node("%Author") as Label).text, "Vitalii Bondarenko")
	assert_string_contains(read(roll.get_node("MakerHeading") as Label), "Claude Code")
	assert_string_contains(read(roll.get_node("%Maker") as Label), "Opus 5.6")
	assert_string_contains((roll.get_node("%Licence") as Label).text, "Permission is hereby granted")
	await until_scene(MainMenu, 120.0)


func _speed_of(roll: Control) -> float:
	await get_tree().process_frame
	var start: float = roll.position.y
	var passed_s: float = await pictures_for(1.0)
	return (start - roll.position.y) / passed_s


func test_esc_leaves_the_credits() -> void:
	App.open_credits(get_tree())
	await until_scene(Credits)
	pictures_often()
	# This picture may still be making up for the time that the loading took, with many ticks at once.
	await get_tree().process_frame
	strike(KEY_ESCAPE)
	await until_scene(MainMenu, 1.0)


func test_the_licences_of_all_parts_can_be_read() -> void:
	App.open_credits(get_tree())
	await until_scene(Credits)
	# With the keys: the window of the test run lies over this corner.
	assert_eq(focused(), "ToMenu")
	strike(KEY_LEFT)
	assert_eq(focused(), "ToLicences")
	strike(KEY_ENTER)
	assert_eq(focused(), "PageText")
	var page: RichTextLabel = scene().get_node("%PageText")
	var missing: Array[String] = []
	for component: Dictionary in Engine.get_copyright_info():
		if not page.text.contains(str(component["name"])):
			missing.append(str(component["name"]))
	var licences: Dictionary = Engine.get_license_info()
	for title: String in licences:
		if not page.text.contains(str(licences[title])):
			missing.append(title)
	assert_eq(missing, [] as Array[String])
	var roll: Control = scene().get_node("%Roll")
	await get_tree().process_frame
	var place: float = roll.position.y
	await pictures_for(1.0)
	assert_eq(roll.position.y, place, "the credits wait")
	strike(KEY_ESCAPE)
	assert_true(scene() is Credits, "Esc closes the page first")
	assert_eq(focused(), "ToLicences")
	await pictures_for(1.0)
	assert_lt(roll.position.y, place)
