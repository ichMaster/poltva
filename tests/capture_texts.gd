extends Node
## Takes a picture of every screen of the game with its texts, in each language and each size of the subtitles, and
## says in words which text is cut off, covers something else or leaves the window. tools/capture_texts.sh runs it.
##
## tests/game_screens.gd opens the screens. This scene runs instead of level/start.tscn, the only one that names the
## files of the player, so nothing reads or writes them. It stands in tests/ because that folder is not in the app.

const USAGE: String = "CaptureTexts: --folder=<folder> is missing"
## Many screens differ only in one short text. They are left out without --all, and test_english.gd measures them.
const ALIKE: String = "^(prompt |captions \\d)"
const QUALITY: float = 0.9
## The last quarter of the edges of moving things settles within so many pictures.
const PICTURES_BEFORE: int = 2

var _folder: String = ""
var _languages: PackedStringArray = PackedStringArray(Settings.LANGUAGES)
var _sizes: Array[float] = Settings.TEXT_SCALES.duplicate()
var _takes_all: bool = false
## Only the screens whose names contain one of these words.
var _words: PackedStringArray = []
var _faults: PackedStringArray = []
var _count: int = 0
var _writing: Array[int] = []
var _screens: GameScreens


func _ready() -> void:
	for argument: String in OS.get_cmdline_user_args():
		var value: String = argument.get_slice("=", 1)
		if argument.begins_with("--folder="):
			_folder = value
		elif argument.begins_with("--languages="):
			_languages = value.split(",")
		elif argument.begins_with("--sizes="):
			_sizes.assign(Array(value.split(",")).map(func(number: String) -> float: return number.to_float()))
		elif argument.begins_with("--screens="):
			_words = value.split(",")
		elif argument == "--all":
			_takes_all = true
	if _folder == "":
		push_error(USAGE)
		get_tree().quit(1)
		return
	_run.call_deferred()


## The menus of all languages come first, because the level takes time to load.
func _run() -> void:
	var began_ms: int = Time.get_ticks_msec()
	# The menus become the current scene, and this one has to stay.
	get_tree().current_scene = null
	_screens = GameScreens.new()
	get_tree().root.add_child(_screens)
	await _take_all_of(GameScreens.MENU_SCREENS + _screens.get_settings_screens())
	await _screens.enter_game()
	await _take_all_of(_screens.get_game_screens())
	await _screens.finish()
	for task: int in _writing:
		WorkerThreadPool.wait_for_task_completion(task)
	for fault: String in _faults:
		print("FAULT %s" % fault)
	print("%d pictures in %d s, %d faults" % [_count, roundi((Time.get_ticks_msec() - began_ms) / 1000.0), _faults.size()])
	get_tree().quit(1 if not _faults.is_empty() or _count == 0 else 0)


func _take_all_of(names: PackedStringArray) -> void:
	var alike: RegEx = RegEx.create_from_string(ALIKE)
	for language: String in _languages:
		Settings.language = language
		for text_scale: float in _sizes:
			var number: int = 0
			var folder: String = "%s/%s_%d" % [_folder, language, roundi(text_scale * 100.0)]
			DirAccess.make_dir_recursive_absolute(folder)
			for screen: String in names:
				number += 1
				if (alike.search(screen) != null and not _takes_all) or not _is_wanted(screen):
					continue
				await _screens.open_in_size(screen, text_scale)
				var shown: ShownTexts = _screens.read()
				if shown.texts.is_empty():
					# The signs of the station have no texts in Ukrainian.
					continue
				for fault: String in shown.find_faults():
					_faults.append("%s, size %s, %s: %s" % [language, text_scale, screen, fault])
				for picture: int in PICTURES_BEFORE:
					await RenderingServer.frame_post_draw
				var order: String = "a" if names[0] == GameScreens.MENU_SCREENS[0] else "b"
				_save("%s/%s%03d_%s.jpg" % [folder, order, number, screen.replace(",", "").replace(" ", "_")])


func _is_wanted(screen: String) -> bool:
	return _words.is_empty() or Array(_words).any(func(word: String) -> bool: return screen.contains(word))


func _save(path: String) -> void:
	var picture: Image = get_viewport().get_texture().get_image()
	_count += 1
	_writing.append(WorkerThreadPool.add_task(func() -> void:
		if picture.save_jpg(path, QUALITY) != OK:
			push_error("CaptureTexts: cannot write %s" % path)))
