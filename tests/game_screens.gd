class_name GameScreens
extends Node
## Opens everything in the game that shows a text: the menus with their questions and settings, loading, the credits,
## the introduction, the texts of the player while she plays, the maps, the pause and the end. These are the real
## scenes, and their own code writes the texts. tests/test_english.gd goes through them in both languages, and
## tools/capture_texts.sh takes pictures of them.
##
## Whoever uses it adds it to the tree and awaits begin(). The screens of MENU_SCREENS and get_settings_screens()
## need no level. enter_game() loads the level, and then those of get_game_screens() can be opened. finish() leaves
## the game as it was found. Nothing here reads or writes a file of the player.
##
## Time stands still on a screen that is open. Otherwise a text would be gone before somebody has looked at it.

const BALANCE: Balance = preload("res://data/balance.tres")
const PAUSE: String = "res://menu/pause_menu.tscn"
const INTRO: String = "res://level/intro/intro.tscn"
const ENDING: String = "res://level/ending/ending.tscn"
const STEP_S: float = 1.0 / 60.0
## A saved game with a time that stands in the menu, and one of the first minute.
const PLAYED_S: float = 754.0
const PLAYED_SHORTLY_S: float = 40.0
## Where the pictures of the player are taken: on the quay of the hall, looking along the water.
const IN_HALL: Vector3 = Vector3(0.0, 0.3, 21.4)
const LOOKS_AT: Vector3 = Vector3(0.0, 3.0, -10.0)
const EYES_M: float = 1.6
const TALKS_AT_M: float = 1.4
const FACT_OSTAP: StringName = &"ostap_is_known"
## The credits are longer than the window. They stop in so many places.
const CREDIT_PARTS: int = 6
## The lower part of the credits is empty, and so high is the part of the window that no edge darkens.
const CREDITS_EMPTY: float = 420.0
const CREDITS_SEEN: float = 700.0
## The caption of the introduction stands in full strength then, and with the hint about skipping.
const PLACE_SEEN_S: float = 2.0
## Everything that comes slowly is there after this time.
const SETTLED_S: float = 30.0
## Far away from everything, where only the thing for the prompts is.
const PROMPT_PLACE: Vector3 = Vector3(0.0, 2000.0, 0.0)
## Written by PlayerReach behind another prompt.
const PARTS_OF_PROMPTS: PackedStringArray = ["PROMPT_TOO_FEW_MATCHES", "PROMPT_NO_MATCHES"]
const ENOUGH: int = 99

const MENU_SCREENS: PackedStringArray = [
	"main menu without a saved game", "main menu with a game in stage 1", "main menu with a game in stage 2",
	"main menu with a game in stage 3", "main menu with a game in stage 4", "main menu with a game in stage 5",
	"main menu with a broken saved game", "question about a new game", "question about a broken saved game",
	"credits 1", "credits 2", "credits 3", "credits 4", "credits 5", "credits 6", "licences",
	"loading a new game", "loading a saved game",
]
const KEY_SCREENS: PackedStringArray = [
	"settings waiting for a key", "settings with a key refused", "settings with a key set", "settings with keys swapped",
	"settings with other mouse buttons",
	"settings with the sound off", "settings with the question about the reset", "settings after the reset",
]
## Those that no action has at the beginning.
const OTHER_BUTTONS: Dictionary[String, MouseButton] = {
	"lamp": MOUSE_BUTTON_MIDDLE, "interact": MOUSE_BUTTON_XBUTTON1, "crouch": MOUSE_BUTTON_XBUTTON2,
}
const PAUSE_SCREENS: PackedStringArray = [
	"pause", "pause with the question about the checkpoint", "pause with the question about leaving a saved game",
	"pause with the question about leaving an unsaved game", "settings in the pause",
]
const INTRO_SCREENS: PackedStringArray = ["introduction, the place", "introduction, how to skip it"]
const ENDINGS: Dictionary[String, StringName] = {
	"end after the truth": QuestState.TRUTH, "end after the silence": QuestState.SILENCE,
}

var _screens: Dictionary[String, Callable] = {}
## The level as it is in the game, without the pause menu.
var _game: Node3D
var _player: Player
var _reach: PlayerReach
var _purse: PlayerPurse
var _map: PlayerMap
var _captions: Captions
var _quick: QuickSettings
var _signs: SignReader
## What the prompts are shown for. It stands for each thing of the level in turn.
var _thing: Interactable
## What the open screen has added: the pause menu, the introduction or the end.
var _added: Array[Node] = []
## The engine keeps the files of the level as long as somebody holds them.
var _level_files: PackedScene
var _save_file_before: String = ""
var _debug_keys_before: bool = DebugKeys.are_on


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().node_added.connect(_hold_still)
	_save_file_before = QuestState.save_file
	QuestState.save_file = ScratchFiles.path_of("screens.json")
	# As level/start.gd does it for a player. Their help would stand over the texts.
	DebugKeys.are_on = false
	_list_menus()


## Leaves the menus or the level, and puts everything back.
func finish() -> void:
	await close()
	if _game != null:
		_game.queue_free()
		_game = null
		get_tree().current_scene = null
		await _pass_frames(2)
	if ResourceLoader.load_threaded_get_status(App.GAME) != ResourceLoader.THREAD_LOAD_INVALID_RESOURCE:
		ResourceLoader.load_threaded_get(App.GAME)
	_level_files = null
	QuestState.delete_save()
	QuestState.save_file = _save_file_before
	DebugKeys.are_on = _debug_keys_before
	QuestState.prepare_new_game()
	QuestState.start_level(Transform3D.IDENTITY)
	get_tree().node_added.disconnect(_hold_still)
	MousePointer.set_caught(false)


## One for each page, also for pages that come later.
func get_settings_screens() -> PackedStringArray:
	var names: PackedStringArray = []
	var menu: Node = (load(MenuScreen.SETTINGS) as PackedScene).instantiate()
	for tab: Node in menu.get_node("%Tabs").get_children():
		names.append("settings, page %s" % tab.name)
	menu.free()
	return names + KEY_SCREENS


## All that enter_game() has made possible.
func get_game_screens() -> PackedStringArray:
	return PackedStringArray(_screens.keys().filter(func(screen: String) -> bool:
		return not screen in MENU_SCREENS and not screen in get_settings_screens()))


func open(screen: String) -> void:
	await open_in_size(screen, Settings.TEXT_SCALES[0])


## With subtitles, captions and hints of this size.
func open_in_size(screen: String, text_scale: float) -> void:
	await close()
	Settings.text_scale = text_scale
	Settings.save()
	await _screens[screen].call()
	if _game == null:
		# The pictures behind the menus come slowly.
		for tween: Tween in get_tree().get_processed_tweens():
			tween.custom_step(SETTLED_S)
	await _pass_frames(3)


## Whatever is open. The level stays, as it was at the beginning.
func close() -> void:
	get_tree().paused = false
	for node: Node in _added:
		if is_instance_valid(node):
			node.free()
	_added.clear()
	VoicePlayer.break_off()
	VoicePlayer.break_off_rumour()
	VoicePlayer.offer_skip(false)
	VoicePlayer.set_physics_process(true)
	if _game == null:
		if get_tree().current_scene != null and get_tree().current_scene != self:
			get_tree().unload_current_scene()
			await _pass_frames(2)
	else:
		_clear_hud()
	QuestState.delete_save()
	Settings.reset()
	Settings.save()


## What can be read now. A map is read where it was drawn last.
func read() -> ShownTexts:
	var without: Array[Node] = [self]
	for node: Node in get_tree().root.get_children():
		# The window of the test run has texts of its own.
		if node.is_ancestor_of(self):
			without.append(node)
	return ShownTexts.read(get_tree().root, without)


## Some texts are written anew only when the game goes on, a moment later.
func go_on_a_little() -> void:
	if _game != null and _captions.visible:
		_captions._write(_captions.get_viewport().get_camera_3d().global_basis.x)
	await _pass_frames(3)


func _pass_frames(count: int) -> void:
	for frame: int in count:
		await get_tree().process_frame


## The credits would run, and the loading would go on to the game.
func _hold_still(node: Node) -> void:
	if node is Credits or node is LoadingScreen:
		node.ready.connect(node.set_process.bind(false), CONNECT_ONE_SHOT)


# Menus


func _list_menus() -> void:
	_screens["main menu without a saved game"] = _open_menu
	for stage: int in range(1, QuestState.LAST_STAGE + 1):
		_screens["main menu with a game in stage %d" % stage] = _open_menu_with_game.bind(stage)
	_screens["main menu with a broken saved game"] = _open_menu_with_broken_game
	_screens["question about a new game"] = func() -> void:
		await _open_menu_with_game(3)
		_press("%NewGame")
	_screens["question about a broken saved game"] = func() -> void:
		await _open_menu_with_broken_game()
		_press("%Continue")
	for part: int in CREDIT_PARTS:
		_screens["credits %d" % (part + 1)] = _open_credits.bind(part)
	_screens["licences"] = func() -> void:
		await _open_credits(0)
		_press("%ToLicences")
		# Another thread places these letters.
		while not (_node("%PageText") as RichTextLabel).is_finished():
			await _pass_frames(1)
	_screens["loading a new game"] = func() -> void:
		App.open_new_game(get_tree())
		await _pass_frames(2)
	_screens["loading a saved game"] = func() -> void:
		_save_game(3, PLAYED_S)
		App.open_saved_game(get_tree())
		await _pass_frames(2)
	for screen: String in get_settings_screens():
		_screens[screen] = _open_settings_menu.bind(screen)


func _open_menu() -> void:
	App.open_menu(get_tree())
	await _pass_frames(2)


func _open_menu_with_game(stage: int) -> void:
	_save_game(stage, PLAYED_S if stage > 1 else PLAYED_SHORTLY_S)
	await _open_menu()


func _open_menu_with_broken_game() -> void:
	var file: FileAccess = FileAccess.open(QuestState.save_file, FileAccess.WRITE)
	file.store_string("no saved game")
	file.close()
	await _open_menu()


func _save_game(stage: int, played_s: float) -> void:
	var save: SaveGame = SaveGame.new()
	save.stage = stage
	save.played_s = played_s
	save.write_to(QuestState.save_file)


func _open_credits(part: int) -> void:
	App.open_credits(get_tree())
	await _pass_frames(3)
	var roll: Control = _node("%Roll")
	var way: float = roll.size.y - CREDITS_EMPTY - CREDITS_SEEN
	var above: float = (get_tree().current_scene as Control).size.y - CREDITS_SEEN
	roll.position.y = above * 0.5 - way * part / (CREDIT_PARTS - 1)


func _open_settings_menu(screen: String) -> void:
	await _open_menu()
	_press("%Settings")
	await _pass_frames(1)
	_go_to_settings(screen, (get_tree().current_scene as MenuScreen)._settings)


func _go_to_settings(screen: String, settings: SettingsMenu) -> void:
	var tabs: Node = settings.get_node("%Tabs")
	match screen:
		"settings waiting for a key":
			_press("lamp", settings)
		"settings with a key refused":
			_press("lamp", settings)
			settings._input(_key(KEY_F1))
		"settings with a key set":
			_press("lamp", settings)
			settings._input(_key(KEY_F9 if Settings.key_name(&"lamp") != "F9" else KEY_F10))
		"settings with keys swapped":
			_press("interact", settings)
			settings._input(_key((InputMap.action_get_events(&"crouch")[0] as InputEventKey).physical_keycode))
		"settings with other mouse buttons":
			for action: String in OTHER_BUTTONS:
				_press(action, settings)
				var event: InputEventMouseButton = InputEventMouseButton.new()
				event.button_index = OTHER_BUTTONS[action]
				event.pressed = true
				settings._input(event)
		"settings with the sound off":
			Settings.sound_on = false
			Settings.save()
			_press("Sound", tabs)
		"settings with the question about the reset":
			_press("%Reset", settings)
		"settings after the reset":
			_press("%Reset", settings)
			_press("%Yes", settings)
		_:
			_press(screen.trim_prefix("settings, page "), tabs)


func _key(code: Key) -> InputEventKey:
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = code
	event.keycode = code
	event.pressed = true
	return event


func _node(path: String) -> Node:
	return get_tree().current_scene.get_node(path)


func _press(button: String, root: Node = get_tree().current_scene) -> void:
	var found: Button = (root.get_node(button) if button.begins_with("%") else root.find_child(button, true, false)) as Button
	found.pressed.emit()


# The game


## The whole level, which then stands still. The introduction is a screen of its own.
func enter_game() -> void:
	await close()
	_level_files = load(App.GAME)
	QuestState.prepare_new_game()
	_game = _level_files.instantiate()
	# It would open as soon as the window loses the focus, and a second end would run beside the one of _open_ending().
	for extra: Node in _game.find_children("*", "PauseMenu", true, false) + [_game.find_child("Ending", true, false)]:
		extra.get_parent().remove_child(extra)
		extra.free()
	get_tree().root.add_child(_game)
	get_tree().current_scene = _game
	MousePointer.set_caught(false)
	_player = _game.get_node("Player")
	_reach = _player.get_node("Screen/Reach")
	_purse = _player.get_node("Purse")
	_map = _player.get_node("Map")
	_captions = _game.get_node("Captions")
	_quick = _game.get_node("QuickSettings")
	_signs = _game.get_node("Signs")
	_place_player(IN_HALL, LOOKS_AT)
	await _pass_frames(3)
	var things: Array[Interactable] = []
	things.assign(_game.find_children("*", "Interactable", true, false))
	for part: Node in _game.get_children():
		part.process_mode = Node.PROCESS_MODE_DISABLED
	# Somebody may have called her meanwhile.
	VoicePlayer.break_off()
	VoicePlayer.break_off_rumour()
	_place_player(IN_HALL, LOOKS_AT)
	_thing = Interactable.new()
	_thing.position = PROMPT_PLACE
	add_child(_thing)
	await get_tree().physics_frame
	await get_tree().physics_frame
	_list_prompts(things)
	_list_notes()
	_list_captions()
	_list_quick_settings()
	_list_maps()
	_list_speech()
	_list_signs()
	_screens["longest prompt"] = _show_longest_prompt
	_screens["everything at once"] = _show_everything
	for screen: String in PAUSE_SCREENS:
		_screens[screen] = _open_pause.bind(screen)
	for screen: String in INTRO_SCREENS:
		_screens[screen] = _open_intro.bind(screen)
	for screen: String in ENDINGS:
		_screens[screen] = _open_ending.bind(ENDINGS[screen])


func _place_player(place: Vector3, looks_at: Vector3) -> void:
	_player.global_position = place
	_player.reset_physics_interpolation()
	_player._camera.look_at_from_position(place + Vector3.UP * EYES_M, looks_at)
	_player._camera.reset_physics_interpolation()


func _clear_hud() -> void:
	_reach.look_away()
	(_player.get_node("Camera/Lamp/Hints/Hint") as Label).hide()
	(_player.get_node("Camera/Weapons/Screen/Count") as Label).hide()
	(_purse.get_node("Screen/Note") as Label).hide()
	_map.fold()
	_map._shown = 0.0
	(_map.get_node("Screen/Picture") as Control).hide()
	_purse._maps.clear()
	_purse._matches = BALANCE.matches_at_start
	_purse._rags = 0
	_player.get_node("Camera/Weapons").set(&"_gun_is_out", false)
	(_player.get_node("Camera/Weapons") as PlayerWeapons).set_damp(false)
	_player.weapon_drawn.emit(false)
	_captions._clear()
	_quick._held = &""
	for part: String in ["%Display", "%ListPlate", "%Hint"]:
		(_quick.get_node(part) as Control).hide()
	_quick.show()
	if _signs.get_sign() != null:
		_signs._show(null)
		_signs._fade.custom_step(_signs.fade_s)
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	QuestState.prepare_new_game()
	QuestState.start_level(Transform3D.IDENTITY)
	_place_player(IN_HALL, LOOKS_AT)


# Prompts


## Every thing of the level, as often as it can say something else, and the prompts that a thing gets later.
func _list_prompts(things: Array[Interactable]) -> void:
	var waiting: PackedStringArray = []
	for key: String in TextFiles.by_key("uk"):
		if key.begins_with("PROMPT_") and not key in PARTS_OF_PROMPTS:
			waiting.append(key)
	for thing: Interactable in things:
		if thing.prompt == "" or _screens.has(_prompt_name(thing)):
			continue
		var values: Dictionary[StringName, Variant] = {}
		for value: StringName in [&"prompt", &"only_tells", &"prompt_without_need", &"is_stuck", &"gives", &"amount", &"price"]:
			values[value] = thing.get(value)
		_screens[_prompt_name(thing)] = _show_prompt.bind(values, ENOUGH, [] as Array[StringName])
		if thing.price > 0:
			_screens[_prompt_name(thing) + ", too few matches"] = _show_prompt.bind(values, 1, [] as Array[StringName])
			_screens[_prompt_name(thing) + ", no matches"] = _show_prompt.bind(values, 0, [] as Array[StringName])
		if thing.prompt_without_need != "":
			_screens[_prompt_name(thing) + ", no need"] = _show_prompt.bind(values, ENOUGH, [thing.gives] as Array[StringName])
		for key: String in [thing.prompt, thing.prompt_without_need]:
			if key in waiting:
				waiting.remove_at(waiting.find(key))
	for key: String in waiting:
		_screens["prompt %s" % key] = _show_prompt.bind({&"prompt": key} as Dictionary[StringName, Variant], ENOUGH, [] as Array[StringName])


static func _prompt_name(thing: Interactable) -> String:
	return "prompt %s" % thing.prompt + (" for %d" % thing.price if thing.price > 0 else "")


func _show_prompt(values: Dictionary[StringName, Variant], matches: int, needless: Array[StringName]) -> void:
	var usual: Interactable = Interactable.new()
	for value: StringName in [&"prompt", &"only_tells", &"prompt_without_need", &"is_stuck", &"gives", &"amount", &"price"]:
		_thing.set(value, values.get(value, usual.get(value)))
	usual.free()
	_reach.look(PROMPT_PLACE, Vector3.FORWARD, 1.0, needless, matches)


# Notes and hints of the player


func _list_notes() -> void:
	_screens["note about matches"] = _take.bind(&"matches", 0)
	_screens["note about a rag"] = _take.bind(&"rag", 4)
	_screens["note about a rag for a wet gun"] = func() -> void:
		_hold_wet_gun()
		_take(&"rag", 4)
	_screens["note about a wet gun"] = func() -> void:
		_purse.add_rags(1)
		_hold_wet_gun()
		_player.weapon_drawn.emit(true)
	_screens["note about the first map"] = func() -> void:
		_take(PlayerPurse.TRUE_MAP, 4)
		_map.fold()
		_let_map_move()
	_screens["hint about the lamp"] = _show_lamp_hint.bind(&"lamp")
	_screens["hint about the crank"] = _show_lamp_hint.bind(&"crank")
	_screens["number of harpoons"] = _show_harpoons
	_screens["hint about the list of keys"] = _show_list_hint


func _take(gives: StringName, price: int) -> void:
	_thing.gives = gives
	_thing.amount = 1
	_thing.price = price
	_player.used.emit(_thing)


func _hold_wet_gun() -> void:
	var weapons: PlayerWeapons = _player.get_node("Camera/Weapons")
	weapons._gun_is_out = true
	weapons.set_damp(true)


func _show_lamp_hint(action: StringName) -> void:
	(_player.get_node("Camera/Lamp/Hints") as CanvasLayer).show()
	(_player.get_node("Camera/Lamp") as PlayerLamp)._show_hint(action)


func _show_harpoons() -> void:
	var count: Label = _player.get_node("Camera/Weapons/Screen/Count")
	count.text = "12"
	count.show()


func _show_list_hint() -> void:
	_quick._is_hint_over = false
	_quick._playing_s = _quick.hint_after_s
	_quick._physics_process(STEP_S)


# Captions


## Three at a time, with each direction by turns.
func _list_captions() -> void:
	var kinds: Array[StringName] = Captions.KINDS.keys()
	for first: int in range(0, kinds.size(), 3):
		var three: Array[StringName] = kinds.slice(first, first + 3)
		_screens["captions %d" % (floori(first / 3.0) + 1)] = _show_captions.bind(three, first)
	_screens["longest captions"] = func() -> void:
		kinds.sort_custom(func(one: StringName, other: StringName) -> bool:
			return width_of(Captions.text_of(one)) > width_of(Captions.text_of(other)))
		_show_captions(kinds.slice(0, 3), 2)


func _show_captions(kinds: Array[StringName], turn: int) -> void:
	Settings.captions_on = true
	Settings.save()
	var camera: Camera3D = _player.get_viewport().get_camera_3d()
	_captions._ears = camera.global_position
	var right: Vector3 = camera.global_basis.x
	var ahead: Vector3 = Vector3.UP.cross(right)
	var places: Array[Vector3] = [Captions.NOWHERE]
	for way: Vector3 in [ahead, right, -ahead, -right]:
		places.append(_captions._ears + way * 10.0)
	for index: int in kinds.size():
		_captions._hear(kinds[index], places[(turn + index) % places.size()])
	_captions._write(right)


# Quick settings


func _list_quick_settings() -> void:
	for dial: QuickSettings.Dial in _quick._dials:
		_screens["quick setting %s" % dial.setting] = _turn_dial.bind(dial)
	_screens["quick setting volume_music without sound"] = func() -> void:
		Settings.sound_on = false
		_turn_dial(_quick._dials[1])
	for switch: QuickSettings.Switch in _quick._switches:
		for is_on: bool in [true, false]:
			_screens["quick setting %s %s" % [switch.setting, "on" if is_on else "off"]] = _tell_switch.bind(switch, is_on)
	_screens["list of keys"] = func() -> void: _quick._use(QuickSettings.LIST_ACTION)


func _turn_dial(dial: QuickSettings.Dial) -> void:
	_quick._use(dial.less)
	_quick._held = &""


## The window itself stays as it is.
func _tell_switch(switch: QuickSettings.Switch, is_on: bool) -> void:
	Settings.set(switch.setting, is_on)
	_quick._tell(null, switch)


# Maps


func _list_maps() -> void:
	for kind: StringName in PlayerPurse.MAPS:
		for state: WaterSystem.State in [WaterSystem.State.DROUGHT, WaterSystem.State.WORKING, WaterSystem.State.SURGE]:
			_screens["%s in %s" % [kind, Lines.name_of(state)]] = _show_map.bind(kind, state)
	_screens["first map with its note"] = func() -> void:
		_take(PlayerPurse.TRUE_MAP, 4)
		_let_map_move()
	_screens["first of two maps with its note"] = func() -> void:
		_purse.set_map(WaterSystem.State.WORKING, PlayerPurse.FREE_MAP)
		_take(PlayerPurse.TRUE_MAP, 4)
		_let_map_move()


func _show_map(kind: StringName, state: WaterSystem.State) -> void:
	_purse.set_map(state, kind)
	_map.unfold(kind)
	_let_map_move()


func _let_map_move() -> void:
	for step: int in 3:
		_map._process(1.0)


# Speech


## The longest line of each speaker in each kind of speech, all other names, and the answers.
func _list_speech() -> void:
	var by_kind: Dictionary[String, Array] = {}
	for entry: Dictionary in JSON.parse_string(FileAccess.get_file_as_string(Lines.FILE)):
		var kind: String = "%s of %s" % [entry["kind"], entry["speaker"]]
		if not by_kind.has(kind):
			by_kind[kind] = []
		by_kind[kind].append(StringName(entry["id"] as String))
	for kind: String in by_kind:
		_screens["longest %s" % kind] = _say_longest.bind(by_kind[kind])
	_screens["longest talk of ostap whom she knows"] = func() -> void:
		QuestState.learn(FACT_OSTAP)
		_say_longest(by_kind["talk of ostap"])
	for talk: Talks.Talk in Talks.get_all():
		if not talk.answers.is_empty():
			_screens["answers after %s" % talk.id] = _show_answers.bind(talk)


## The part with the widest row in the letters of the moment.
func _say_longest(ids: Array) -> void:
	var chosen: StringName = ids[0]
	var widest: float = 0.0
	var share: float = 0.0
	for id: StringName in ids:
		var before: int = Lines.name_for(Lines.find(id).speaker).length() + 2
		var letters: int = 0
		for part: String in VoicePlayer.parts_of(Lines.find(id).text, before, Settings.text_scale):
			for row: String in VoicePlayer.rows_of(part, before, Settings.text_scale):
				if width_of(row) > widest:
					widest = width_of(row)
					chosen = id
					share = float(letters) / maxi(Lines.find(id).text.length(), 1)
			letters += part.length() + 1
	say(chosen, share)


## The line stands as if this share of it had been said. With the hint about skipping, if it can be skipped.
func say(id: StringName, share: float = 0.0) -> void:
	var line: Lines.Line = Lines.find(id)
	if line.is_whisper:
		VoicePlayer.play_whisper(id, _player)
	elif line.is_rumour:
		VoicePlayer.play_rumour(id, _player)
	else:
		VoicePlayer.play(id, _player, 0.0, true)
		VoicePlayer.offer_skip(true)
		VoicePlayer._physics_process(0.0)
	VoicePlayer.set_physics_process(false)
	for turn: VoicePlayer.Turn in VoicePlayer._sounding():
		turn.left_s = turn.length_s * (1.0 - share) - (0.001 if share > 0.0 else 0.0)
	VoicePlayer._update_subtitle()
	VoicePlayer._hint_left_s = VoicePlayer.HINT_S * 0.5
	VoicePlayer._update_hint()


## In a real conversation with whoever asks, because that writes the answers anew in another language.
func _show_answers(talk: Talks.Talk) -> void:
	for node: Node in get_tree().get_nodes_in_group(Character.GROUP):
		var character: Character = node as Character
		if character == null or character.who != talk.who:
			continue
		var front: Vector3 = character.global_position - character.global_basis.z * TALKS_AT_M
		_place_player(front, character.global_position + Vector3.UP * EYES_M)
		VoicePlayer.set_physics_process(false)
		var conversation: CharacterTalk = character.get_node("Talk")
		conversation.begin(talk, _player)
		for step: int in 200:
			if VoicePlayer.is_asking():
				return
			if VoicePlayer._story != null:
				VoicePlayer._story.left_s = 0.0
			VoicePlayer._physics_process(0.0)
			conversation._physics_process(0.0)
	push_error("GameScreens: nobody has asked in %s" % talk.id)


# Signs


## Only in English there are texts for them. The way there and the light are the business of test_signs.gd.
func _list_signs() -> void:
	for sign_text: Node in _signs.get_node("Signs").get_children():
		_screens["sign %s" % sign_text.name] = func() -> void:
			if Settings.language != Settings.FIRST_LANGUAGE:
				_signs._show(sign_text as SignText)
				_signs._fade.custom_step(_signs.fade_s)


# All of them at the same time


## The longest of each, as far as they can be there together: a prompt, a note, both hints, three captions, a line
## with the hint about skipping, answers, a changed setting and the number of harpoons.
func _show_everything() -> void:
	_screens["longest captions"].call()
	_show_lamp_hint(&"crank")
	_show_harpoons()
	_show_list_hint()
	_turn_dial(_quick._dials[-1])
	_hold_wet_gun()
	_take(&"rag", 4)
	var asked: Array[Talks.Talk] = Talks.get_all().filter(func(talk: Talks.Talk) -> bool: return not talk.answers.is_empty())
	var options: PackedStringArray = []
	for answer: Talks.Answer in asked[0].answers:
		options.append(answer.text)
	_say_longest(Lines.get_ids().filter(func(id: StringName) -> bool:
		return not Lines.find(id).is_rumour and not Lines.find(id).is_whisper))
	VoicePlayer.ask(options)
	_show_longest_prompt()


func _show_longest_prompt() -> void:
	var longest: String = ""
	var widest: float = 0.0
	for screen: String in _screens:
		if screen.begins_with("prompt "):
			_screens[screen].call()
			if width_of(_reach.text) > widest:
				widest = width_of(_reach.text)
				longest = screen
	_screens[longest].call()


## In the letters of the engine, which all texts of the game have.
static func width_of(text: String) -> float:
	return ThemeDB.fallback_font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 32).x


# Pause, introduction and end


func _open_pause(screen: String) -> void:
	if screen == "pause with the question about leaving a saved game":
		_save_game(3, PLAYED_S)
	var pause: PauseMenu = _add(PAUSE) as PauseMenu
	pause.set_physics_process(false)
	pause.open()
	await _pass_frames(1)
	match screen:
		"pause with the question about the checkpoint":
			_press("%Restart", pause)
		"settings in the pause":
			_press("%Settings", pause)
		"pause":
			pass
		_:
			_press("%Leave", pause)


func _open_intro(screen: String) -> void:
	QuestState.prepare_new_game(true)
	QuestState.start_level(Transform3D.IDENTITY)
	var intro: Intro = _add(INTRO) as Intro
	intro.process_mode = Node.PROCESS_MODE_DISABLED
	for step: int in ceili(PLACE_SEEN_S / STEP_S):
		intro._physics_process(STEP_S)
	if screen == "introduction, how to skip it":
		intro._input(_key(KEY_Q))
		intro._physics_process(STEP_S)


## Only the final shot hears that the level is over. Otherwise it would be over for all screens after this one.
func _open_ending(choice: StringName) -> void:
	var ending: Ending = _add(ENDING) as Ending
	ending._on_level_ended(choice)
	ending.process_mode = Node.PROCESS_MODE_DISABLED
	ending._input(_key(KEY_Q))
	ending._physics_process(STEP_S)


func _add(path: String) -> Node:
	var node: Node = (load(path) as PackedScene).instantiate()
	get_tree().root.add_child(node)
	_added.append(node)
	return node
