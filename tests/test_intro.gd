extends GutTest
## The introduction of a new game: which games open with it, the order of its words and pictures, that
## nothing happens to the player meanwhile, and how it is cut short.
##
## The order and the times are tested with the scene alone, the rest with the whole game. The
## simulation runs faster than the clock, in steps of the usual length.

const INTRO: PackedScene = preload("res://level/intro/intro.tscn")
const GAME: PackedScene = preload("res://level/game.tscn")
const PROBE: PackedScene = preload("res://level/probe.tscn")
const PLAYER: PackedScene = preload("res://player/player.tscn")
const CURTAIN: PackedScene = preload("res://menu/loading.tscn")
const PAUSE_MENU: PackedScene = preload("res://menu/pause_menu.tscn")
const BALANCE: Balance = preload("res://data/balance.tres")
const WORDS: Array[StringName] = [
	&"myroslava_intro_01", &"myroslava_intro_02", &"myroslava_intro_03", &"myroslava_intro_04",
	&"myroslava_intro_05", &"myroslava_intro_06", &"myroslava_intro_07", &"myroslava_intro_08",
	&"myroslava_intro_09", &"myroslava_intro_11", &"myroslava_intro_12",
]
const ARRIVAL: StringName = &"myroslava_arrival_01"
const STEP_S: float = WalkClock.STEP_S
## Longer than the scene may take.
const PATIENCE_S: float = 140.0
## What the keys of UX.md do to the player, and the debug keys. E and Esc cut the scene short.
const KEYS: Array[Key] = [
	KEY_W, KEY_A, KEY_S, KEY_D, KEY_SHIFT, KEY_C, KEY_E, KEY_F, KEY_R, KEY_Q, KEY_M, KEY_1, KEY_2,
	KEY_SPACE, KEY_B, KEY_F1, KEY_F3, KEY_H, KEY_ESCAPE,
]
const TEXT: String = "Рядок про воду, яка стоїть отут, на стіні. "

var intro: Intro
var game: Node3D
var player: Player

var _clock: WalkClock = WalkClock.new()
## The camera of the scene before the introduction, when there is no player.
var _before: Camera3D
var _told: Array[StringName] = []
var _rings: int = 0
var _noises: Array[StringName] = []
var _usual_lines: Dictionary[StringName, Lines.Line] = {}
var _held: Array[Key] = []
var _save_file: String = ScratchFiles.path_of("intro.json")
## The meshes of the level that the camera can come near to, and their global bounds.
var _solids: Array[MeshInstance3D] = []
var _bounds: Array[AABB] = []
var _shapes: Dictionary[Mesh, TriangleMesh] = {}


func before_all() -> void:
	Lines.find(&"")
	_usual_lines = Lines._lines.duplicate()


func before_each() -> void:
	_told.clear()
	_rings = 0
	_noises.clear()
	VoicePlayer.line_began.connect(_on_line_began)
	QuestState.bell_rang.connect(_on_bell_rang)
	NoiseBus.noise_emitted.connect(_on_noise)
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	_clock.speed_up()


func after_each() -> void:
	_clock.restore()
	DebugKeys.are_on = true
	get_tree().paused = false
	if get_tree().current_scene != null:
		get_tree().unload_current_scene()
		await get_tree().physics_frame
		await get_tree().physics_frame
	for key: Key in _held.duplicate():
		_send(key, false)
	VoicePlayer.line_began.disconnect(_on_line_began)
	QuestState.bell_rang.disconnect(_on_bell_rang)
	NoiseBus.noise_emitted.disconnect(_on_noise)
	Settings.language = "uk"
	Settings.reset()
	VoicePlayer.break_off()
	VoicePlayer.break_off_rumour()
	Lines._lines = _usual_lines.duplicate()
	QuestState.save_file = _save_file
	QuestState.delete_save()
	QuestState.save_file = ""
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	QuestState.prepare_new_game()
	QuestState.start_level(Transform3D.IDENTITY)
	MousePointer.set_caught(false)
	intro = null
	game = null
	player = null
	_solids.clear()
	_bounds.clear()


func _on_line_began(id: StringName) -> void:
	_told.append(id)


func _on_bell_rang(_duration: float) -> void:
	_rings += 1


func _on_noise(_position: Vector3, _radius: float, source: StringName) -> void:
	_noises.append(source)


# Which games open with it


func test_a_new_game_opens_with_it_in_the_dark() -> void:
	_add_intro()
	assert_true(intro.is_going_on())
	assert_true(QuestState.is_in_intro())
	assert_true((intro.get_node("Screen") as CanvasLayer).visible)
	assert_eq(_darkness(), 1.0, "from the first picture on")
	assert_same(get_viewport().get_camera_3d(), _camera())


func test_a_saved_game_goes_on_without_it() -> void:
	QuestState.save_file = _save_file
	_add_intro()
	assert_true(QuestState.has_save(), "the game is saved from the beginning")
	await _wait(3.0)
	intro.free()
	assert_true(QuestState.prepare_saved_game())
	QuestState.start_level(Transform3D.IDENTITY)
	intro = add_child_autofree(INTRO.instantiate())
	await _assert_it_does_nothing()


func test_a_test_or_a_tool_opens_the_level_without_it() -> void:
	_before = add_child_autofree(Camera3D.new())
	_before.make_current()
	QuestState.prepare_new_game()
	QuestState.start_level(Transform3D.IDENTITY)
	intro = add_child_autofree(INTRO.instantiate())
	await _assert_it_does_nothing()


## The player begins the level before it, and the pause menu hears of the keys after it.
func test_the_game_holds_it_and_the_probe_does_not() -> void:
	var whole: Node = autofree(GAME.instantiate())
	var found: Array[Node] = whole.find_children("*", "Intro", true, false)
	assert_eq(found.size(), 1)
	assert_gt(found[0].get_index(), whole.get_node("Player").get_index())
	assert_lt(found[0].get_index(), whole.get_node("PauseMenu").get_index())
	var probe: Node = autofree(PROBE.instantiate())
	assert_eq(probe.find_children("*", "Intro", true, false).size(), 0)


# The order


func test_the_words_the_shots_and_the_dark_between_them() -> void:
	_add_intro()
	var shots: Array[Intro.Shot] = intro.get_shots()
	assert_between(shots.size(), 6, 9)
	var said: Array[StringName] = []
	for shot: Intro.Shot in shots:
		assert_between(shot.lines.size(), 1, 2, "lines of a shot")
		said.append_array(shot.lines)
	assert_eq(said, WORDS)
	var brightest: Array[float] = []
	brightest.resize(shots.size())
	brightest.fill(0.0)
	var number: int = 0
	var darkness: float = 1.0
	var unread: int = 0
	var seconds: float = 0.0
	while QuestState.is_in_intro() and seconds < PATIENCE_S:
		assert_true(get_viewport().get_camera_3d() == _camera(), "never through her eyes")
		if intro.get_number() != number:
			assert_eq(intro.get_number(), number + 1)
			assert_gt(darkness, 0.9, "the cut to shot %d comes in the dark" % (number + 2))
			assert_eq(_darkness(), 1.0)
			assert_eq(_told.size(), _count_lines(shots, number + 1), "all lines of shot %d" % (number + 1))
			assert_false(VoicePlayer.is_talking(), "nothing is cut off")
			number += 1
		darkness = _darkness()
		brightest[number] = maxf(brightest[number], 1.0 - darkness)
		if VoicePlayer.is_talking() and not _reads_subtitle(Lines.name_for(&"myroslava")):
			unread += 1
		await get_tree().physics_frame
		seconds += STEP_S
	assert_eq(_told, WORDS, "each once and in this order")
	assert_lt(unread, WORDS.size() * 3, "ticks in which she speaks without a subtitle")
	for index: int in shots.size():
		assert_eq(brightest[index], 1.0, "shot %d is seen without any dark over it" % (index + 1))
	assert_between(seconds, 65.0, 95.0)
	gut.p("the introduction takes %.1f s" % seconds)
	assert_gt(darkness, 0.9, "the last one ends in the dark too")
	assert_eq(_darkness(), 1.0)
	assert_same(get_viewport().get_camera_3d(), _before, "now the picture of the player")
	assert_true(await _until(func() -> bool: return intro.get_part() == Intro.Part.OVER, 3.0))
	assert_eq(_darkness(), 0.0)
	assert_false((intro.get_node("Screen") as CanvasLayer).visible)
	_assert_nothing_shines()
	assert_false(intro.is_processing() or intro.is_physics_processing() or intro.is_processing_input(), "it costs nothing")
	assert_eq(_told, WORDS)


## In the lower part of the dark picture, before anything else, in the letters of the other texts.
func test_the_place_and_the_year_are_read_first() -> void:
	_add_intro()
	var caption: Label = intro.get_node("Screen/Caption")
	assert_eq(caption.atr(caption.text), "Львів, 2091")
	assert_eq(caption.modulate.a, 0.0)
	assert_true(await _until(func() -> bool: return caption.modulate.a == 1.0, 3.0))
	assert_eq(_darkness(), 1.0)
	assert_true(caption.is_visible_in_tree())
	var screen: Rect2 = caption.get_viewport_rect()
	assert_between(caption.get_global_rect().get_center().y / screen.size.y, 0.5, 0.95)
	assert_almost_eq(caption.get_global_rect().get_center().x, screen.get_center().x, 2.0)
	var other: Label = (autofree(PLAYER.instantiate()) as Node).get_node("Camera/Lamp/Hints/Hint")
	assert_eq(caption.get_theme_font(&"font"), other.get_theme_font(&"font"))
	var seconds: float = await _count_until(func() -> bool: return caption.modulate.a < 1.0)
	assert_between(seconds, 1.5, 5.0, "long enough to read it")
	assert_true(await _until(VoicePlayer.is_talking, 5.0))
	assert_eq(caption.modulate.a, 0.0, "she speaks after it")


func test_a_shot_waits_as_long_as_she_speaks() -> void:
	var shot: Intro.Shot = _add_intro()
	_add_line(WORDS[2], TEXT.repeat(8))
	assert_true(await _until(func() -> bool: return WORDS[2] in _told))
	var number: int = intro.get_number()
	assert_gt(number, 0)
	assert_ne(intro.get_shots()[number], shot)
	var is_silent: Callable = func() -> bool: return not VoicePlayer.is_talking()
	assert_gt(await _count_until(is_silent), 20.0)
	assert_eq(intro.get_number(), number)
	assert_lt(_darkness(), 0.1, "the picture stays")
	assert_true(await _until(func() -> bool: return WORDS[3] in _told, 3.0))
	await _count_until(is_silent)
	assert_eq(intro.get_number(), number, "for the second line too")
	assert_lt(_darkness(), 0.1)
	assert_true(await _until(func() -> bool: return intro.get_number() == number + 1, 3.0))


## She thinks aloud: between two lines of a shot there is time for a thought, and the picture stays.
func test_she_pauses_between_two_lines_of_a_shot() -> void:
	_add_intro()
	assert_eq(intro.get_shots()[0].lines.size(), 2)
	assert_true(await _until(VoicePlayer.is_talking))
	await _count_until(func() -> bool: return not VoicePlayer.is_talking())
	assert_eq(_told, WORDS.slice(0, 1))
	var seconds: float = await _count_until(func() -> bool: return WORDS[1] in _told)
	assert_between(seconds, 0.5, 1.2)
	assert_eq(_told, WORDS.slice(0, 2))
	assert_eq(intro.get_number(), 0)
	assert_eq(_darkness(), 0.0)


## Neither her words nor the pictures give away what lives in the river, or show the bell: the player is
## to find both.
func test_the_threat_and_the_bell_are_neither_told_nor_seen() -> void:
	for id: StringName in WORDS:
		for word: String in ["завел", "дзвін", "дзвон"]:
			assert_false(word in Lines.find(id).text.to_lower(), "%s says \"%s\"" % [id, word])
		var english: String = Lines.find(id).texts["en"]
		for word: String in ["bell", "ring", "feeler", "whisker", "creature", "monster", "beast", "something in the water", "in the river"]:
			assert_null(RegEx.create_from_string("(?i)\\b%ss?\\b" % word).search(english), "%s says \"%s\"" % [id, word])
	await _add_game()
	var bell: Node3D = game.find_child("Bell", true, false)
	assert_not_null(bell)
	var feelers: Array[Node] = game.find_children("*", "Feeler", true, false)
	assert_eq(feelers.size(), 11)
	var ticks: int = 0
	while QuestState.is_in_intro() and ticks < PATIENCE_S / STEP_S:
		var named: String = "shot %d" % (intro.get_number() + 1)
		_expect(bell.global_position.distance_to(_camera().global_position) > 12.0, "%s stands at the bell" % named)
		for feeler: Feeler in feelers:
			if feeler.global_position.distance_to(_camera().global_position) > 25.0:
				continue
			# Its head and its whiskers reach so far from its middle.
			for away: Vector3 in [Vector3.ZERO, Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
				_expect(not _camera().is_position_in_frustum(feeler.global_position + away * 1.8), "%s shows a feeler" % named)
		ticks += 1
		await get_tree().physics_frame
	assert_gt(ticks, roundi(60.0 / STEP_S))


func test_a_missing_line_does_not_stop_it() -> void:
	Lines._lines.erase(WORDS[2])
	Lines._lines.erase(WORDS[6])
	_add_intro()
	assert_true(await _until(func() -> bool: return not QuestState.is_in_intro()))
	var expected: Array[StringName] = WORDS.duplicate()
	expected.erase(WORDS[2])
	expected.erase(WORDS[6])
	assert_eq(_told, expected)
	assert_push_error("\"%s\"" % WORDS[2])
	assert_push_error("\"%s\"" % WORDS[6])


func test_without_any_words_the_pictures_are_seen_all_the_same() -> void:
	for id: StringName in WORDS:
		Lines._lines.erase(id)
	_add_intro()
	assert_between(await _count_until(func() -> bool: return not QuestState.is_in_intro()), 30.0, 60.0)
	for id: StringName in WORDS:
		assert_push_error("\"%s\"" % id)


## Its dark lies over the texts of the player and under the subtitles.
func test_above_the_texts_of_the_player_and_below_the_subtitles() -> void:
	_add_intro()
	var screen: CanvasLayer = intro.get_node("Screen")
	var layers: Array[Node] = (autofree(PLAYER.instantiate()) as Node).find_children("*", "CanvasLayer", true, false)
	assert_gt(layers.size(), 1)
	for texts: CanvasLayer in layers:
		# In the same layer the engine draws them in the order of their places in the tree, and
		# this scene comes after the player.
		assert_gte(screen.layer, texts.layer, "%s" % texts.get_path_to(texts.owner))
	assert_lt(screen.layer, VoicePlayer.layer)
	var curtain: CanvasLayer = (autofree(CURTAIN.instantiate()) as Node).get_node("%Curtain")
	assert_lt(VoicePlayer.layer, curtain.layer, "and all of it below the loading screen")


## A light goes with the camera. The other one is at the grating of the street, with the rain, and only
## while it is seen.
func test_it_brings_one_light_and_no_shadow() -> void:
	_add_intro()
	var lights: Array[Node] = intro.find_children("*", "Light3D", true, false)
	assert_eq(lights, [_light()] as Array[Node])
	assert_false(_light().shadow_enabled)
	var rain: GPUParticles3D = intro.get_node("Rain")
	assert_true(rain.visible)
	assert_true(rain.emitting)
	assert_true(await _until(func() -> bool: return intro.get_number() == 1))
	assert_true(_light().is_visible_in_tree())
	assert_false(rain.visible)
	assert_false(rain.emitting)


## Whoever has chosen English reads the place, the subtitle and the way to skip it all in English. When the language
## changes meanwhile, which is possible in the pause menu, the texts of the scene follow at once.
func test_its_texts_are_in_the_chosen_language() -> void:
	Settings.language = "en"
	Settings.save()
	_add_intro()
	var caption: Label = intro.get_node("Screen/Caption")
	assert_eq(caption.atr(caption.text), "Lviv, 2091")
	assert_true(await _until(VoicePlayer.is_talking))
	await _wait(1.0)
	assert_true(_reads_subtitle("Myroslava"))
	_send(KEY_E, true)
	await _wait(0.5)
	_send(KEY_E, false)
	await _wait(0.5)
	assert_true(_hint().is_visible_in_tree())
	assert_eq(_hint().text, "Hold E to skip")
	Settings.language = "uk"
	Settings.save()
	assert_eq(_hint().text, "Утримуйте E, щоб пропустити")
	assert_eq(caption.atr(caption.text), "Львів, 2091")
	assert_true(_reads_subtitle("Мирослава"))


# Cutting it short


func test_a_held_key_goes_on_to_the_game(key: Key = use_parameters([KEY_E, KEY_ESCAPE])) -> void:
	_add_intro()
	assert_true(await _until(VoicePlayer.is_talking))
	await _wait(1.0)
	_send(key, true)
	await _wait(0.5)
	_send(key, false)
	await _wait(1.0)
	assert_true(intro.is_going_on(), "a short press does nothing")
	assert_true(_hint().is_visible_in_tree(), "but it tells how")
	assert_eq(_hint().text, "Утримуйте E, щоб пропустити")
	await _wait(3.0)
	assert_false(_hint().visible)
	assert_true(VoicePlayer.is_talking())
	_send(key, true)
	await _assert_it_is_cut_short()


func test_it_can_be_cut_short_from_the_first_moment_on() -> void:
	_add_intro()
	await _wait(0.05)
	_send(KEY_ESCAPE, true)
	await _assert_it_is_cut_short()
	assert_eq(_told, [] as Array[StringName])


## The key that the player has chosen in the settings counts, and the usual one does nothing then.
func test_with_another_key_for_the_action_that_key_goes_on_and_e_does_not() -> void:
	var chosen: InputEventKey = InputEventKey.new()
	chosen.physical_keycode = KEY_K
	Settings.set_key(&"interact", chosen)
	_add_intro()
	await _wait(0.1)
	_send(KEY_E, true)
	await _wait(2.0)
	assert_true(intro.is_going_on(), "E is held in vain")
	assert_eq(_hint().text, "Утримуйте K, щоб пропустити")
	assert_true(_hint().is_visible_in_tree())
	_send(KEY_E, false)
	await _wait(0.1)
	_send(KEY_K, true)
	await _assert_it_is_cut_short()


## The key with which "new game" was chosen in the menu is still down.
func test_a_key_that_was_held_before_does_not_cut_it_short() -> void:
	_send(KEY_E, true)
	_add_intro()
	await _wait(4.0)
	assert_true(intro.is_going_on())
	_send(KEY_E, false)
	await _wait(0.1)
	_send(KEY_E, true)
	await _assert_it_is_cut_short()


## Clicks catch the mouse and do nothing else. No key is told in the first picture, before any press.
func test_a_click_shows_the_hint_and_does_nothing_else() -> void:
	_add_intro()
	await _wait(1.0)
	assert_false(_hint().visible)
	for pressed: bool in [true, false]:
		_click(pressed)
	await _wait(1.0)
	assert_true(_hint().is_visible_in_tree())
	assert_true(intro.is_going_on())


# The pause


## The menu would otherwise open with the key that cuts the introduction short.
func test_esc_does_not_open_the_pause_menu_and_a_window_without_the_focus_does() -> void:
	_add_intro()
	var pause: PauseMenu = add_child_autofree(PAUSE_MENU.instantiate())
	assert_true(await _until(func() -> bool: return WORDS[0] in _told))
	await _wait(1.0)
	_strike(KEY_ESCAPE)
	await _wait(0.2)
	assert_false(pause.is_open())
	assert_false(get_tree().paused)
	var darkness: float = _darkness()
	get_tree().root.propagate_notification(NOTIFICATION_APPLICATION_FOCUS_OUT)
	assert_true(pause.is_open())
	assert_true(get_tree().paused)
	await _wait(20.0)
	assert_eq(_told, [WORDS[0]] as Array[StringName], "she waits too")
	assert_eq(_darkness(), darkness)
	assert_true(QuestState.is_in_intro())
	# Esc shuts the menu. It is still down when the introduction goes on.
	_send(KEY_ESCAPE, true)
	assert_true(await _until_paused(false))
	await _wait(3.0)
	assert_false(pause.is_open())
	assert_true(intro.is_going_on(), "that was meant for the menu")
	_send(KEY_ESCAPE, false)
	assert_true(await _until(func() -> bool: return not QuestState.is_in_intro()))
	assert_eq(_told, WORDS, "nothing is left out or said twice")


## The pause menu offers this. The game begins there.
func test_going_back_to_the_checkpoint_ends_it() -> void:
	_add_intro()
	assert_true(await _until(VoicePlayer.is_talking))
	QuestState.report_failure(&"restart")
	assert_false(QuestState.is_in_intro())
	assert_false(VoicePlayer.is_talking())
	assert_same(get_viewport().get_camera_3d(), _before)
	assert_true(await _until(func() -> bool: return intro.get_part() == Intro.Part.OVER, 3.0))
	assert_eq(_darkness(), 0.0)


# Leaving it


func test_a_level_that_is_left_in_the_middle_is_silent() -> void:
	_add_intro()
	assert_true(await _until(VoicePlayer.is_talking))
	await _wait(1.0)
	assert_true(VoicePlayer.is_talking())
	intro.free()
	assert_false(VoicePlayer.is_talking())
	assert_false(QuestState.is_in_intro())
	await _wait(1.0)
	assert_false(VoicePlayer.is_talking())
	assert_eq(_told, [WORDS[0]] as Array[StringName])


func test_the_next_new_game_opens_with_it_again() -> void:
	_add_intro()
	await _wait(8.0)
	intro.free()
	_told.clear()
	_add_intro()
	assert_true(intro.is_going_on())
	assert_eq(_darkness(), 1.0)
	assert_true(await _until(func() -> bool: return _told.size() == 3))
	assert_eq(_told, WORDS.slice(0, 3))


# The player


## Every key, the mouse and an enemy, over the whole time. Then everything begins as in a game
## without the introduction.
func test_nothing_happens_to_her_until_it_is_over() -> void:
	await _add_game()
	var lamp: PlayerLamp = player.get_node("Camera/Lamp")
	var condition: PlayerCondition = player.get_node("Condition")
	var pause: PauseMenu = game.get_node("PauseMenu")
	var hint: Label = lamp.get_node("Hints/Hint")
	# Away from the daylight of the grating, or the hint for the lamp would not come at all.
	player.place_at(Vector3(0.0, 2.5, 80.0))
	await _wait(1.0)
	var place: Vector3 = player.global_position
	var eyes: Vector3 = player.get_eyes()
	assert_lt(lamp.get_light_at(eyes), lamp.dark_below, "it is dark around her")
	var charge: float = lamp.get_charge_s()
	var matches: int = (player.get_node("Purse") as PlayerPurse).get_matches()
	var water: WaterSystem.State = WaterSystem.get_state()
	var next_key: int = 0
	var step: int = 0
	watch_signals(player)
	while QuestState.is_in_intro() and step < PATIENCE_S / STEP_S:
		if step % 30 == 0:
			_send(KEYS[next_key % KEYS.size()], true)
			_click(true)
			_move_mouse(Vector2(40.0, 25.0))
		elif step % 30 == 20:
			_send(KEYS[next_key % KEYS.size()], false)
			_click(false)
			next_key += 1
		if step % 60 == 10:
			player.get_target_body().hit(player.global_position + Vector3.FORWARD)
		if Target.find_player(get_tree()) != null or player.takes_keys() or hint.visible \
				or player.get_target() != null or pause.is_open() or get_tree().paused:
			fail_test("something can happen to her after %.1f s" % (step * STEP_S))
			break
		step += 1
		await get_tree().physics_frame
	assert_gt(next_key, KEYS.size() * 2, "every key twice")
	assert_eq(_told, WORDS, "nobody else speaks")
	assert_eq(_rings, 0, "the bell waits")
	assert_false(&"player_step" in _noises, "%s" % str(_noises))
	assert_almost_eq(player.global_position, place, Vector3.ONE * 0.001)
	assert_almost_eq(player.get_eyes(), eyes, Vector3.ONE * 0.001)
	assert_eq(player.rotation.y, 0.0, "the mouse has not turned her")
	assert_almost_eq(-(player.get_node("Camera") as Camera3D).global_basis.z, Vector3.FORWARD, Vector3.ONE * 0.001)
	assert_eq(condition.get_hits(), 0)
	assert_eq(lamp.get_charge_s(), charge)
	assert_false(lamp.is_switched_on())
	assert_false((player.get_node("Camera/Weapons") as PlayerWeapons).is_drawn())
	assert_eq((player.get_node("Purse") as PlayerPurse).get_matches(), matches)
	assert_signal_not_emitted(player, "used")
	assert_signal_not_emitted(player, "player_failed")
	assert_eq(WaterSystem.get_state(), water, "the debug keys wait as well")
	assert_eq(QuestState.get_stage(), 1)
	assert_almost_eq(QuestState.get_played_s(), 0.0, STEP_S * 2.0, "the clock of the game begins now")

	for key: Key in _held.duplicate():
		_send(key, false)
	assert_same(get_viewport().get_camera_3d(), player.get_node("Camera"))
	assert_not_null(Target.find_player(get_tree()))
	assert_true(player.takes_keys())
	var hint_after_s: float = INF
	var ring_after_s: float = INF
	for tick: int in roundi((BALANCE.arrival_bell_first_s + BALANCE.bell_mask_s + 3.0) / STEP_S):
		if hint.is_visible_in_tree():
			hint_after_s = minf(hint_after_s, tick * STEP_S)
		if _rings > 0:
			ring_after_s = minf(ring_after_s, tick * STEP_S)
		await get_tree().physics_frame
	assert_almost_eq(ring_after_s, BALANCE.arrival_bell_first_s, 0.1, "the bell comes after its usual time")
	assert_almost_eq(hint_after_s, lamp.dark_before_hint_s, 1.0, "and so does the hint")
	assert_eq(_told, WORDS + ([ARRIVAL] as Array[StringName]))
	_send(KEY_W, true)
	await _wait(1.0)
	assert_gt(player.global_position.distance_to(place), 1.0, "she walks")


## The key that cuts it short is still down, and there is something in reach of her hands.
func test_after_it_was_cut_short_she_stands_there_and_uses_nothing() -> void:
	await _add_game()
	var place: Vector3 = player.global_position
	var thing: Interactable = Interactable.new()
	game.add_child(thing)
	thing.global_position = player.get_eyes() + Vector3.FORWARD * 0.8
	watch_signals(player)
	await _wait(6.0)
	_send(KEY_E, true)
	await _wait(1.6)
	assert_false(QuestState.is_in_intro())
	assert_eq(_darkness(), 0.0)
	assert_same(get_viewport().get_camera_3d(), player.get_node("Camera"))
	assert_false(VoicePlayer.is_busy())
	assert_almost_eq(player.global_position, place, Vector3.ONE * 0.001)
	await _wait(1.0)
	assert_same(player.get_target(), thing, "it is in reach")
	assert_signal_not_emitted(player, "used")
	_send(KEY_E, false)
	await _wait(0.2)
	_send(KEY_E, true)
	await _wait(0.2)
	assert_signal_emit_count(player, "used", 1, "a new press uses it")


## With --debug-keys: the number of a zone, and F4 for the gates in stage 5.
func test_a_debug_key_leads_away_from_it(number: int = use_parameters([3, 0])) -> void:
	await _add_game()
	await _wait(6.0)
	assert_true(VoicePlayer.is_talking())
	var key: Key = (KEY_0 + number) as Key if number > 0 else KEY_F4
	DebugKeys.are_on = false
	_strike(key, true)
	await _wait(0.1)
	assert_true(intro.is_going_on(), "an app without the debug keys goes on")
	DebugKeys.are_on = true
	_strike(key, true)
	assert_false(QuestState.is_in_intro())
	assert_false(VoicePlayer.is_talking())
	assert_same(get_viewport().get_camera_3d(), player.get_node("Camera"))
	await _wait(2.0)
	assert_eq(intro.get_part(), Intro.Part.OVER)
	assert_eq(_darkness(), 0.0)
	assert_eq(QuestState.get_stage(), 2 if number > 0 else QuestState.LAST_STAGE)
	assert_eq(Zone.number_at(get_tree(), player.global_position), number if number > 0 else 6)
	assert_true(player.takes_keys())
	assert_not_null(Target.find_player(get_tree()))


func test_the_menu_after_it_was_left_is_silent() -> void:
	await _add_game()
	assert_true(await _until(VoicePlayer.is_talking))
	game.free()
	assert_false(VoicePlayer.is_busy())
	assert_false(QuestState.is_in_intro())


## The whole way as in the app. Behind the loading screen the level is there already but stands still,
## and she says nothing before the last of that picture is gone.
func test_from_the_main_menu_to_the_first_step() -> void:
	_clock.restore()
	QuestState.save_file = _save_file
	App.open_menu(get_tree())
	assert_true(await _until_scene(func(scene: Node) -> bool: return scene is MainMenu))
	assert_eq(get_viewport().gui_get_focus_owner().name, &"NewGame")
	_strike(KEY_ENTER)
	assert_true(await _until_scene(func(scene: Node) -> bool: return scene is LoadingScreen))
	var pictures_behind: int = 0
	while get_tree().current_scene is LoadingScreen:
		await get_tree().process_frame
		var began: Array[Node] = get_tree().root.find_children("*", "Intro", true, false)
		if began.is_empty() or not get_tree().current_scene is LoadingScreen:
			continue
		pictures_behind += 1
		intro = began[0]
		_expect(get_tree().paused and intro._time_s == 0.0, "it waits")
		_expect(intro.is_going_on() and _darkness() == 1.0, "in the dark")
		_expect(not VoicePlayer.is_talking(), "in silence")
		_expect(get_viewport().get_camera_3d() == _camera(), "never through her eyes")
	assert_gt(pictures_behind, 1)
	assert_true(await _until_scene(func(scene: Node) -> bool: return scene != null and scene.scene_file_path == App.GAME))
	player = get_tree().current_scene.get_node("Player")
	assert_true(QuestState.is_in_intro())
	assert_eq(_told, [] as Array[StringName])
	assert_true(QuestState.has_save())
	var curtains: Array[Node] = [null]
	while not curtains.is_empty() and _told.is_empty():
		await get_tree().process_frame
		curtains = get_tree().root.find_children("*", "LoadingCurtain", true, false)
	assert_eq(_told, [] as Array[StringName], "the loading screen is gone before the first word")
	assert_lt((intro.get_node("Screen/Caption") as Label).modulate.a, 1.0, "and before the first text can be read")
	_clock.speed_up()
	assert_true(await _until(func() -> bool: return not QuestState.is_in_intro()))
	assert_eq(_told, WORDS)
	var place: Vector3 = player.global_position
	assert_almost_eq(place, Vector3(0.0, 3.1, 95.0), Vector3.ONE * 0.05)
	_send(KEY_W, true)
	assert_true(await _until(func() -> bool: return player.global_position.distance_to(place) > 1.0, 3.0))
	assert_has(_noises, &"player_step")
	assert_same(get_viewport().get_camera_3d(), player.get_node("Camera"))


# The camera


## It moves slowly, without jolts, never comes near anything, and nobody walks into it.
func test_the_camera_goes_softly_through_free_space() -> void:
	await _add_game()
	_find_solids()
	var residents: Array[Resident] = (game.find_child("CrowdDirector", true, false) as CrowdDirector).get_residents()
	assert_gt(residents.size(), 10)
	var number: int = -1
	var before: Transform3D
	var speed: float = 0.0
	var tick: int = 0
	while QuestState.is_in_intro() and tick < PATIENCE_S / STEP_S:
		var named: String = "shot %d" % (intro.get_number() + 1)
		intro._place_camera(intro._time_s)
		var now: Transform3D = _camera().global_transform
		if intro.get_number() == number:
			var way_m: float = before.origin.distance_to(now.origin)
			_expect(way_m / STEP_S < 0.8, "%s: %.2f m/s" % [named, way_m / STEP_S])
			_expect(absf(way_m / STEP_S - speed) / STEP_S < 0.6, "%s: the speed changes at once" % named)
			var turn: float = rad_to_deg(before.basis.get_rotation_quaternion().angle_to(now.basis.get_rotation_quaternion())) / STEP_S
			_expect(turn < 12.0, "%s: %.1f degrees per second" % [named, turn])
			speed = way_m / STEP_S
		else:
			number = intro.get_number()
			speed = 0.0
		before = now
		if tick % 20 == 0:
			var nearest_m: float = _way_to_anything(now.origin, 0.6)
			_expect(nearest_m > 0.2, "%s: %.2f m to the nearest thing" % [named, nearest_m])
			_expect(now.origin.y > WaterSystem.get_height() + 0.2, "%s: above the water" % named)
			for resident: Resident in residents:
				if resident.is_there:
					var away: Vector3 = now.origin - resident.body.global_position
					_expect(Vector2(away.x, away.z).length() > 0.6 or away.y < -0.2 or away.y > 2.0,
							"%s: resident %d stands in the picture" % [named, resident.index])
		tick += 1
		await get_tree().physics_frame
	assert_eq(number, intro.get_shots().size() - 1)


# Helpers


## The first shot of a new game that opens with the introduction, without a level and a player.
func _add_intro() -> Intro.Shot:
	_before = add_child_autofree(Camera3D.new())
	_before.make_current()
	QuestState.prepare_new_game(true)
	QuestState.start_level(Transform3D.IDENTITY)
	intro = add_child_autofree(INTRO.instantiate())
	return intro.get_shots()[0]


func _add_game() -> void:
	QuestState.prepare_new_game(true)
	game = add_child_autofree(GAME.instantiate())
	player = game.get_node("Player")
	intro = game.get_node("Intro")
	assert_true(intro.is_going_on())
	assert_same(get_viewport().get_camera_3d(), _camera(), "before the first picture")
	assert_eq(_darkness(), 1.0)
	await get_tree().physics_frame


func _assert_it_does_nothing() -> void:
	for tick: int in 3:
		assert_false(intro.is_going_on())
		assert_eq(intro.get_part(), Intro.Part.WAITING)
		assert_false(QuestState.is_in_intro())
		assert_false((intro.get_node("Screen") as CanvasLayer).visible)
		_assert_nothing_shines()
		assert_false(intro.is_processing() or intro.is_physics_processing() or intro.is_processing_input())
		assert_same(get_viewport().get_camera_3d(), _before)
		assert_false(VoicePlayer.is_talking())
		await get_tree().physics_frame


func _assert_nothing_shines() -> void:
	assert_false(_light().is_visible_in_tree())
	assert_false((intro.get_node("Rain") as GPUParticles3D).visible)
	assert_false((intro.get_node("Rain") as GPUParticles3D).emitting)


## The key is down since now. After its second the picture of the player is there within half a second.
func _assert_it_is_cut_short() -> void:
	var held_s: float = await _count_until(func() -> bool: return not VoicePlayer.is_talking() and intro.get_part() != Intro.Part.SHOT)
	assert_between(held_s, 0.95, 1.1)
	assert_same(get_viewport().get_camera_3d(), _camera())
	var seconds: float = await _count_until(func() -> bool: return intro.get_part() == Intro.Part.OVER)
	assert_lt(seconds, 0.5)
	assert_eq(_darkness(), 0.0)
	assert_false(_hint().is_visible_in_tree())
	_assert_nothing_shines()
	assert_false(QuestState.is_in_intro())
	assert_same(get_viewport().get_camera_3d(), _before)
	var told: int = _told.size()
	await _wait(2.0)
	assert_eq(_told.size(), told, "no line goes on")
	assert_false(VoicePlayer.is_busy())


## Like assert_true, for what is asked in every tick: only a failure is written down.
func _expect(is_right: bool, what: String) -> void:
	if not is_right:
		fail_test(what)


func _count_lines(shots: Array[Intro.Shot], first: int) -> int:
	var count: int = 0
	for shot: Intro.Shot in shots.slice(0, first):
		count += shot.lines.size()
	return count


func _reads_subtitle(speaker: String) -> bool:
	var subtitle: Control = VoicePlayer.find_child("Subtitle", true, false)
	return subtitle.is_visible_in_tree() and (subtitle.find_child("Name", true, false) as Label).text.contains(speaker)


func _wait(seconds: float) -> void:
	for step: int in ceili(seconds / STEP_S):
		await get_tree().physics_frame


func _until(condition: Callable, seconds: float = PATIENCE_S) -> bool:
	for step: int in ceili(seconds / STEP_S):
		if condition.call():
			return true
		await get_tree().physics_frame
	return condition.call()


## The seconds until the condition holds, or INF.
func _count_until(condition: Callable) -> float:
	for step: int in ceili(PATIENCE_S / STEP_S):
		if condition.call():
			return step * STEP_S
		await get_tree().physics_frame
	return INF


## The pause ends between two physics ticks, some pictures after the menu has been shut.
func _until_paused(is_paused: bool) -> bool:
	for picture: int in 1000:
		if get_tree().paused == is_paused:
			return true
		await get_tree().process_frame
	return false


## Loading takes real time, however fast the simulation runs.
func _until_scene(is_it: Callable) -> bool:
	var ends_msec: int = Time.get_ticks_msec() + 300000
	while Time.get_ticks_msec() < ends_msec:
		if is_it.call(get_tree().current_scene):
			await get_tree().process_frame
			return true
		await get_tree().process_frame
	return false


## Both the place of the key and what it means, because the menu reads the second one.
func _send(key: Key, pressed: bool, with_shift: bool = false) -> void:
	if pressed:
		_held.append(key)
	else:
		_held.erase(key)
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = key
	event.keycode = key
	event.pressed = pressed
	event.shift_pressed = with_shift
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _strike(key: Key, with_shift: bool = false) -> void:
	_send(key, true, with_shift)
	_send(key, false, with_shift)


func _click(pressed: bool) -> void:
	var event: InputEventMouseButton = InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _move_mouse(pixels: Vector2) -> void:
	var event: InputEventMouseMotion = InputEventMouseMotion.new()
	event.relative = pixels
	event.screen_relative = pixels
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _add_line(id: StringName, text: String) -> void:
	var line: Lines.Line = Lines.Line.new()
	line.id = id
	line.speaker = &"myroslava"
	line.text = text
	Lines._lines[id] = line


func _camera() -> Camera3D:
	return intro.get_node("Camera")


func _light() -> SpotLight3D:
	return intro.get_node("Camera/Light")


func _darkness() -> float:
	return (intro.get_node("Screen/Dark") as ColorRect).color.a


func _hint() -> Label:
	return intro.get_node("Screen/Hint")


## Everything that stands still: the whole level without people, enemies, water and what belongs to
## the player and to this scene.
func _find_solids() -> void:
	var level: Node = game.get_node("DryFord")
	for view: MeshInstance3D in level.find_children("*", "MeshInstance3D", true, false):
		var path: String = str(level.get_path_to(view))
		if not view.is_visible_in_tree() or view.mesh == null or view.mesh is QuadMesh:
			continue
		if ["CrowdDirector", "Characters", "Enemies", "Water"].any(func(part: String) -> bool: return path.contains(part)):
			continue
		_solids.append(view)
		_bounds.append(view.global_transform * view.get_aabb())
	assert_gt(_solids.size(), 50)


## The metres from a point to the first mesh in any of 26 directions, or most_m.
func _way_to_anything(from: Vector3, most_m: float) -> float:
	var nearest: float = most_m
	for index: int in _solids.size():
		if not _bounds[index].grow(most_m).has_point(from):
			continue
		var view: MeshInstance3D = _solids[index]
		if not _shapes.has(view.mesh):
			_shapes[view.mesh] = view.mesh.generate_triangle_mesh()
		if _shapes[view.mesh] == null:
			continue
		var into: Transform3D = view.global_transform.affine_inverse()
		for x: int in [-1, 0, 1]:
			for y: int in [-1, 0, 1]:
				for z: int in [-1, 0, 1]:
					if Vector3i(x, y, z) == Vector3i.ZERO:
						continue
					var to: Vector3 = from + Vector3(x, y, z).normalized() * most_m
					var hit: Dictionary = _shapes[view.mesh].intersect_segment(into * from, into * to)
					if not hit.is_empty():
						nearest = minf(nearest, from.distance_to(view.global_transform * (hit["position"] as Vector3)))
	return nearest
