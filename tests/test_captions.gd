extends GutTest
## The captions for sounds: each tells what can be heard at that moment at that distance, and no
## more; the most important three at a time; nothing at all while they are switched off. The enemies,
## the player and the level are those of the game, with the sounds that they play themselves. Time
## passes at its normal pace, because the sounds do, and most tests let the captions listen when
## they want it. Whether the texts keep out of the way of others is in test_screen_texts.gd.

const CAPTIONS: PackedScene = preload("res://level/captions.tscn")
const GAME: PackedScene = preload("res://level/game.tscn")
const PLAYER: PackedScene = preload("res://player/player.tscn")
const FEELER: PackedScene = preload("res://actors/feeler.tscn")
const GUARD: PackedScene = preload("res://actors/mason_guard.tscn")
const LEVEL_SOUNDS: PackedScene = preload("res://level/level_sounds.tscn")
const BALANCE: Balance = preload("res://data/balance.tres")
const EYES: Vector3 = Vector3(0.0, 1.6, 0.0)
## Ahead is -z.
const AROUND: Dictionary[String, Vector3] = {
	"попереду": Vector3.FORWARD, "праворуч": Vector3.RIGHT, "позаду": Vector3.BACK, "ліворуч": Vector3.LEFT,
}
## The keys of texts/ behind these words, and the English words.
const SIDES: Dictionary[String, Array] = {
	"попереду": ["SIDE_AHEAD", "ahead"], "праворуч": ["SIDE_RIGHT", "right"],
	"позаду": ["SIDE_BEHIND", "behind"], "ліворуч": ["SIDE_LEFT", "left"],
}
## The sounds of enemies that say nothing which another one does not say better: the hammer has
## already fallen when it is heard.
const WITHOUT_CAPTION: Array[StringName] = [&"guard_strike"]
## The width of a text in the middle of the screen beside the display of the settings, whatever stands on the other side.
const ROOM: float = 2.0 * (960.0 - 56.0 - 450.0 - 16.0)
## In seconds: longer than all sounds of the last stage together.
const PATIENCE_S: float = 20.0

var _camera: Camera3D
var _captions: Captions


func before_each() -> void:
	Settings.captions_on = true
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	# The end of a bell that still rings.
	NoiseBus._physics_process(60.0)
	_camera = Camera3D.new()
	_camera.position = EYES
	add_child_autofree(_camera)
	_camera.make_current()


func after_each() -> void:
	Settings.language = Settings.FIRST_LANGUAGE
	Settings.reset()
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	NoiseBus._physics_process(60.0)
	QuestState._forget()


## After everything that makes sounds, as in the game.
func _begin() -> void:
	_captions = CAPTIONS.instantiate()
	add_child_autofree(_captions)
	_timer().stop()


func _timer() -> Timer:
	return _captions.get_node("Check")


## What the player reads after so much time in which nothing new happens.
func _read_after(seconds: float = 0.0) -> Array:
	for index: int in maxi(roundi(seconds / _timer().wait_time), 1):
		_captions.check()
	return Array(_captions.get_texts())


## It stays where it is and does nothing by itself.
func _add_enemy(scene: PackedScene, place: Vector3) -> Enemy:
	var enemy: Enemy = scene.instantiate()
	enemy.position = place
	add_child_autofree(enemy)
	enemy.set_physics_process(false)
	enemy.global_position = place
	return enemy


func _shows(beginning: String) -> bool:
	return Array(_captions.get_texts()).any(func(text: String) -> bool: return text.begins_with(beginning))


func _step(guard: MasonGuard) -> void:
	(guard.get_node("Body") as GuardBody).stepped.emit()


func _silence(enemy: Enemy) -> void:
	for sound: AudioStreamPlayer3D in enemy.find_children("*", "AudioStreamPlayer3D"):
		sound.stop()


# On and off


func test_nothing_runs_while_they_are_off() -> void:
	Settings.captions_on = false
	_add_enemy(FEELER, Vector3(0.0, 0.0, -3.0))
	_captions = CAPTIONS.instantiate()
	add_child_autofree(_captions)
	assert_true(_timer().is_stopped())
	assert_false(_captions.visible)
	assert_false(NoiseBus.noise_emitted.is_connected(_captions._on_noise_emitted))
	assert_false(_captions.is_processing() or _captions.is_physics_processing())
	assert_eq(_captions._sounds.size(), 0, "it has not even looked for sounds")
	Settings.captions_on = true
	Settings.save()
	assert_false(_timer().is_stopped(), "at once, also in the middle of the game")
	assert_eq(_read_after(), ["[мацак поруч, попереду]"])
	Settings.captions_on = false
	Settings.save()
	assert_true(_timer().is_stopped())
	assert_eq(_read_after(), [], "gone at once")
	assert_false(NoiseBus.noise_emitted.is_connected(_captions._on_noise_emitted))


func test_the_game_itself_calls_it_and_a_pause_stops_it() -> void:
	_add_enemy(FEELER, Vector3(0.0, 0.0, -3.0))
	_captions = CAPTIONS.instantiate()
	add_child_autofree(_captions)
	await wait_for_signal(_timer().timeout, 5.0)
	assert_eq(Array(_captions.get_texts()), ["[мацак поруч, попереду]"])
	assert_between(_timer().wait_time, 0.1, 0.3, "a few times per second")
	assert_false(_timer().one_shot)
	get_tree().paused = true
	assert_false(_timer().can_process())
	get_tree().paused = false


## The settings of the player for the loudness are for somebody who hears.
func test_they_do_not_depend_on_the_volume() -> void:
	_add_enemy(FEELER, Vector3(0.0, 0.0, -3.0))
	Settings.volume_master = 0.0
	Settings.volume_effects = 0.0
	Settings.save()
	_begin()
	assert_eq(_read_after(), ["[мацак поруч, попереду]"])


# Enemies


func test_a_feeler_is_told_with_its_side_and_only_when_it_is_near() -> void:
	var feeler: Enemy = _add_enemy(FEELER, Vector3(0.0, 0.0, -30.0))
	_begin()
	assert_eq(_read_after(), [])
	for side: String in AROUND:
		feeler.global_position = AROUND[side] * 5.0
		assert_eq(_read_after(), ["[мацак поруч, %s]" % side])
		assert_eq(Array(_captions.get_texts()), [Captions.text_of(&"feeler_near", SIDES[side][0])])
	# Its clicks are still played there, but nobody would hear them.
	feeler.global_position = Vector3(0.0, 0.0, -10.0)
	assert_true((feeler.get_node("IdleSound") as AudioStreamPlayer3D).playing)
	assert_eq(_read_after(2.0), [])


func test_a_dead_feeler_is_silent() -> void:
	var feeler: Enemy = _add_enemy(FEELER, Vector3(0.0, 0.0, -4.0))
	_begin()
	assert_eq(_read_after(), ["[мацак поруч, попереду]"])
	feeler.die()
	assert_has(_read_after(), "[мацак конає, попереду]")
	_silence(feeler)
	assert_eq(_read_after(3.0), [])


func test_the_direction_follows_her_view_and_does_not_waver() -> void:
	_add_enemy(FEELER, Vector3(0.0, 0.0, -5.0))
	_begin()
	_camera.rotation.y = PI * 0.5
	assert_eq(_read_after(), ["[мацак поруч, праворуч]"], "she looks to the left")
	_camera.rotation = Vector3(-1.5, PI * 0.5, 0.02)
	assert_eq(_read_after(), ["[мацак поруч, праворуч]"], "and down")
	_camera.rotation = Vector3(0.0, PI, 0.0)
	assert_eq(_read_after(), ["[мацак поруч, позаду]"])
	_camera.rotation.y = deg_to_rad(40.0)
	assert_eq(_read_after(), ["[мацак поруч, попереду]"])
	_camera.rotation.y = deg_to_rad(50.0)
	assert_eq(_read_after(), ["[мацак поруч, попереду]"], "a little beyond the edge")
	_camera.rotation.y = deg_to_rad(60.0)
	assert_eq(_read_after(), ["[мацак поруч, праворуч]"])
	_camera.rotation.y = deg_to_rad(40.0)
	assert_eq(_read_after(), ["[мацак поруч, праворуч]"], "and the same way back")


func test_there_is_no_direction_right_below_her() -> void:
	var feeler: Enemy = _add_enemy(FEELER, Vector3(0.3, -1.0, 0.3))
	_begin()
	assert_eq(_read_after(), ["[мацак поруч]"])
	feeler.global_position = Vector3(1.5, -3.4, 0.0)
	assert_eq(_read_after(), ["[мацак поруч]"], "steeply below")


## Whoever stands still in the dark cannot be heard, so the captions must not betray him.
func test_a_guard_is_told_by_his_steps_only() -> void:
	var guard: MasonGuard = _add_enemy(GUARD, Vector3(0.0, 0.0, 5.0))
	_begin()
	assert_eq(_read_after(1.0), [])
	_step(guard)
	assert_eq(_read_after(), ["[кроки охоронця, позаду]"])
	_silence(guard)
	assert_eq(_read_after(0.7), ["[кроки охоронця, позаду]"], "from one step to the next")
	assert_eq(_read_after(2.0), [])
	guard.global_position.z = 11.0
	_step(guard)
	assert_eq(_read_after(), [], "too far away")


func test_whoever_has_noticed_her_is_told_and_the_text_goes() -> void:
	var guard: Enemy = _add_enemy(GUARD, Vector3(-6.0, 0.0, 0.0))
	var feeler: Enemy = _add_enemy(FEELER, Vector3(0.0, 0.0, 9.0))
	_begin()
	guard.notice(Vector3.ZERO)
	assert_eq(_read_after(), ["[охоронець насторожився, ліворуч]"])
	feeler.notice(Vector3.ZERO)
	assert_eq(_read_after(), ["[охоронець насторожився, ліворуч]", "[мацак щось почув, позаду]"])
	feeler.strike_began.emit()
	assert_has(_read_after(), "[мацак нападає, позаду]")
	(feeler as Feeler).leapt.emit()
	assert_has(_read_after(), "[мацак нападає, позаду]")
	_silence(guard)
	_silence(feeler)
	assert_eq(_read_after(1.0).size(), 3, "long enough to be read")
	assert_eq(_read_after(2.0), [])


func test_a_feeler_that_comes_out_and_crawls_is_told() -> void:
	var feeler: Enemy = _add_enemy(FEELER, Vector3(5.0, 0.0, 0.0))
	_begin()
	(feeler as Feeler).came_out.emit()
	assert_has(_read_after(), "[мацак вискочив, праворуч]")
	(feeler.get_node("CrawlSound") as AudioStreamPlayer3D).play()
	assert_has(_read_after(), "[мацак повзе, праворуч]")


## Two of them walk in turn. The text would jump from one side to the other with every step.
func test_the_steps_of_two_guards_keep_one_side() -> void:
	var left: MasonGuard = _add_enemy(GUARD, Vector3(-4.0, 0.0, 0.0))
	var right: MasonGuard = _add_enemy(GUARD, Vector3(4.5, 0.0, 0.0))
	_begin()
	for step: int in 6:
		_step(left)
		assert_eq(_read_after(), ["[кроки охоронця, ліворуч]"])
		_silence(left)
		_step(right)
		assert_eq(_read_after(0.3), ["[кроки охоронця, ліворуч]"])
		_silence(right)
	for step: int in 6:
		_step(right)
		_read_after()
		_silence(right)
		_read_after(0.3)
	assert_eq(_read_after(), ["[кроки охоронця, праворуч]"], "the other one has stopped")
	left.global_position.x = -1.5
	_step(left)
	assert_eq(_read_after(), ["[кроки охоронця, ліворуч]"], "much nearer")


## If somebody gives an enemy another sound, it has to be decided whether it needs a text.
func test_every_sound_of_the_enemies_is_known() -> void:
	var enemies: Dictionary = Captions.SOUNDS[&"enemies"]
	var names: PackedStringArray = []
	for file: String in DirAccess.get_files_at(Sounds.FOLDER):
		if file.ends_with(".wav.import") and (file.begins_with("feeler_") or file.begins_with("guard_")):
			names.append(RegEx.create_from_string("(_\\d+)?\\.wav\\.import$").sub(file, ""))
	assert_gt(names.size(), 7)
	for name: String in names:
		assert_true(enemies.has(StringName(name)) or StringName(name) in WITHOUT_CAPTION, name)
	for group: StringName in Captions.SOUNDS:
		for sound: StringName in Captions.SOUNDS[group]:
			assert_not_null(Sounds.of(sound), "%s is a sound of the game" % sound)
			assert_has(Captions.KINDS, Captions.SOUNDS[group][sound])
	for source: StringName in Captions.OWN:
		assert_has(Captions.KINDS, Captions.OWN[source])


# Water, bell, lamps


func test_the_water_is_told_as_long_as_it_moves() -> void:
	_begin()
	assert_eq(_read_after(), [])
	WaterSystem.request_state(WaterSystem.State.SURGE)
	assert_eq(_read_after(), ["[вода прибуває]"])
	assert_eq(_read_after(20.0), ["[вода прибуває]"])
	assert_eq(_captions._count, 1, "one text and not one after the other")
	WaterSystem.advance(1.0)
	WaterSystem.request_state(WaterSystem.State.DROUGHT)
	assert_eq(_read_after(), ["[вода спадає]"], "it does not rise and fall at once")


func test_the_water_falls_and_comes_to_rest() -> void:
	_begin()
	WaterSystem.request_state(WaterSystem.State.DROUGHT)
	assert_eq(_read_after(), ["[вода спадає]"])
	WaterSystem.advance(BALANCE.water_transition_s)
	assert_eq(_read_after(2.0), [])
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	assert_eq(_read_after(), [], "put there without a sound, as in a loaded game")


## The player times her steps to it, so the text goes with the last moment in which none is heard.
func test_the_bell_is_told_as_long_as_it_drowns_everything() -> void:
	_add_enemy(FEELER, Vector3(0.0, 0.0, -4.0))
	_begin()
	assert_eq(_read_after(), ["[мацак поруч, попереду]"])
	QuestState.ring_bell()
	assert_has(_read_after(), "[дзвін]")
	assert_eq(_read_after(BALANCE.bell_mask_s - 1.0), ["[дзвін]"], "the clicks are drowned")
	NoiseBus._physics_process(BALANCE.bell_mask_s)
	assert_eq(_read_after(), ["[мацак поруч, попереду]"], "at once")


## The lamps sound through LevelSounds. When it plays what is in test_level_sounds.gd.
func test_lamps_that_fail_near_her() -> void:
	var level_sounds: LevelSounds = LEVEL_SOUNDS.instantiate()
	add_child_autofree(level_sounds)
	var lamps: Array[Node] = level_sounds.get_node("Lamps").get_children()
	_begin()
	_play_there(lamps[0], &"lamp_out", 15.0)
	assert_eq(_read_after(), [], "far away")
	_play_there(lamps[1], &"lamp_crackle", 9.0)
	assert_eq(_read_after(), ["[лампи потріскують і гаснуть, праворуч]"])
	(lamps[1] as AudioStreamPlayer3D).stop()
	assert_eq(_read_after(3.0), [])


func shortest_text_s() -> float:
	return _captions.shortest_s + _captions.stays_s


func _play_there(player: AudioStreamPlayer3D, sound: StringName, right_m: float) -> void:
	player.global_position = EYES + Vector3.RIGHT * right_m
	Sounds.play_at(player, sound)


# Herself


func test_her_own_noise_is_told_once_if_it_carries_far() -> void:
	_begin()
	NoiseBus.emit_noise(EYES, BALANCE.step_noise_radius_m, &"player_step")
	assert_eq(_read_after(), [], "a step")
	for second: int in 8:
		NoiseBus.emit_noise(EYES, BALANCE.run_noise_radius_m, &"player_run")
		var texts: Array = _read_after(1.0)
		assert_eq(texts, ["[ваші кроки чути далеко]"] if second < 2 else [], "second %d" % second)
	assert_eq(_read_after(7.0), [])
	NoiseBus.emit_noise(EYES, BALANCE.run_noise_radius_m, &"player_run")
	assert_eq(_read_after(), [], "she has hardly rested")
	_read_after(11.0)
	NoiseBus.emit_noise(EYES, BALANCE.run_noise_radius_m, &"player_run")
	assert_eq(_read_after(), ["[ваші кроки чути далеко]"])


func test_each_loud_noise_of_hers_has_its_text() -> void:
	var texts: Dictionary[StringName, String] = {
		&"player_water": "[ваш плескіт чути далеко]", &"player_shot": "[ваш постріл чути далеко]",
		&"player_crank": "[ручку лампи чути далеко]",
	}
	var radii: Dictionary[StringName, float] = {
		&"player_water": BALANCE.wade_noise_radius_m, &"player_shot": BALANCE.shot_noise_radius_m,
		&"player_crank": BALANCE.crank_noise_radius_m,
	}
	for source: StringName in texts:
		_begin()
		QuestState.ring_bell()
		NoiseBus.emit_noise(EYES, radii[source], source)
		assert_eq(_read_after(), ["[дзвін]"], "nobody hears it under the bell")
		NoiseBus._physics_process(BALANCE.bell_mask_s)
		NoiseBus.emit_noise(EYES, radii[source], source)
		assert_eq(_read_after(), [texts[source]])


func test_her_breath_and_a_misfire() -> void:
	var player: Player = PLAYER.instantiate()
	add_child_autofree(player)
	player.process_mode = Node.PROCESS_MODE_DISABLED
	_camera.make_current()
	_begin()
	var breath: AudioStreamPlayer = player.get_node("Condition/StrainedBreath")
	breath.process_mode = Node.PROCESS_MODE_ALWAYS
	breath.volume_linear = 0.05
	breath.play()
	assert_eq(_read_after(), [], "hardly to be heard yet")
	breath.volume_linear = 0.5
	assert_eq(_read_after(), ["[Мирослава задихається]"])
	breath.stop()
	assert_eq(_read_after(2.0), [])
	var gun: AudioStreamPlayer = player.get_node("Camera/Weapons/ShotSound")
	gun.process_mode = Node.PROCESS_MODE_ALWAYS
	Sounds.play(gun, &"gun_misfire")
	assert_eq(_read_after(), ["[осічка]"])


# On the screen


func test_the_three_most_important_ones() -> void:
	var guard: Enemy = _add_enemy(GUARD, Vector3(0.0, 0.0, 5.0))
	var feeler: Enemy = _add_enemy(FEELER, Vector3(0.0, 0.0, -5.0))
	_begin()
	NoiseBus.emit_noise(EYES, BALANCE.run_noise_radius_m, &"player_run")
	assert_eq(_read_after(), ["[ваші кроки чути далеко]", "[мацак поруч, попереду]"], "in the order in which they come")
	WaterSystem.request_state(WaterSystem.State.SURGE)
	assert_eq(_read_after().size(), 3)
	guard.notice(EYES)
	assert_eq(_read_after(), ["[мацак поруч, попереду]", "[вода прибуває]", "[охоронець насторожився, позаду]"])
	feeler.strike_began.emit()
	assert_eq(_read_after(), ["[вода прибуває]", "[охоронець насторожився, позаду]", "[мацак нападає, попереду]"])


func test_a_text_that_stands_for_long_gets_paler() -> void:
	_add_enemy(FEELER, Vector3(0.0, 0.0, -5.0))
	_begin()
	_read_after()
	var row: Control = _captions.get_node("Rows/First")
	assert_eq(row.modulate.a, 1.0)
	_read_after(6.0)
	assert_between(row.modulate.a, 0.5, 0.9, "but it can still be read")


func test_the_size_of_the_texts_follows_the_settings() -> void:
	_begin()
	var label: Label = _captions.get_node("Rows/Second/Text")
	for text_scale: float in Settings.TEXT_SCALES:
		Settings.text_scale = text_scale
		Settings.save()
		assert_eq(label.get_theme_font_size(&"font_size"), roundi(Captions.LETTER_SIZE * text_scale))


func test_nothing_is_left_after_a_failure_and_in_the_final_shot() -> void:
	_add_enemy(FEELER, Vector3(0.0, 0.0, -5.0))
	_begin()
	assert_eq(_read_after().size(), 1)
	QuestState.checkpoint_restored.emit(1, Transform3D.IDENTITY)
	assert_eq(Array(_captions.get_texts()), [])
	assert_eq(_read_after().size(), 1)
	QuestState.level_ended.emit(QuestState.TRUTH)
	assert_eq(Array(_captions.get_texts()), [])
	Settings.save()
	assert_true(_timer().is_stopped(), "a change of the settings does not bring them back")


## The introduction can begin before the captions are there or after them.
func test_the_introduction_has_none_and_they_begin_after_it() -> void:
	_add_enemy(FEELER, Vector3(0.0, 0.0, -5.0))
	for begins_first: bool in [true, false]:
		QuestState.prepare_new_game(true)
		if begins_first:
			assert_true(QuestState.begin_intro())
		_captions = CAPTIONS.instantiate()
		add_child(_captions)
		if not begins_first:
			assert_eq(_read_after().size(), 1)
			assert_true(QuestState.begin_intro())
		assert_true(_timer().is_stopped(), "begins first: %s" % begins_first)
		assert_eq(Array(_captions.get_texts()), [])
		assert_false(NoiseBus.noise_emitted.is_connected(_captions._on_noise_emitted))
		Settings.save()
		assert_true(_timer().is_stopped(), "the settings can be opened meanwhile")
		QuestState.end_intro()
		assert_false(_timer().is_stopped())
		assert_eq(_read_after().size(), 1)
		_captions.free()


func test_the_introduction_does_not_turn_on_what_is_off() -> void:
	Settings.captions_on = false
	QuestState.prepare_new_game(true)
	QuestState.begin_intro()
	_captions = CAPTIONS.instantiate()
	add_child_autofree(_captions)
	QuestState.end_intro()
	assert_true(_timer().is_stopped())
	assert_false(_captions.visible)


## Ukrainian letters only, and short enough for one row of the largest letters.
func test_the_texts_themselves() -> void:
	var allowed: RegEx = RegEx.create_from_string("^\\[[а-щьюяіїєґА-ЩЮЯІЇЄҐ’ ,]+\\]$")
	var seen: PackedStringArray = []
	for kind: StringName in Captions.KINDS:
		for side: String in Captions.SIDES:
			var text: String = Captions.text_of(kind, side)
			assert_not_null(allowed.search(text), text)
			assert_lt(text.length(), 42, text)
			assert_false(text in seen, "%s is there once" % text)
			seen.append(text)
	assert_eq(Captions.text_of(&"bell"), "[дзвін]")


## English letters only, all of them different, and no longer than the rows have room for beside the display
## of the settings in the corner.
func test_the_texts_themselves_in_english() -> void:
	_begin()
	_speak("en")
	var label: Label = _captions.get_node("Rows/First/Text")
	var largest: int = roundi(Captions.LETTER_SIZE * float(Settings.TEXT_SCALES.max()))
	var allowed: RegEx = RegEx.create_from_string("^\\[[A-Za-z’' ,]+\\]$")
	var seen: PackedStringArray = []
	for kind: StringName in Captions.KINDS:
		for side: String in Captions.SIDES:
			var text: String = Captions.text_of(kind, side)
			assert_not_null(allowed.search(text), text)
			assert_false("SIDE" in text or "CAPTION" in text, text)
			assert_lt(label.get_theme_font(&"font").get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1.0, largest).x, ROOM, text)
			assert_false(text in seen, "%s is there once" % text)
			seen.append(text)
	assert_eq(Captions.text_of(&"bell"), "[bell]")
	assert_eq(Captions.text_of(&"feeler_near", "SIDE_LEFT"), "[feeler nearby, left]", "the sample of the settings")


# In both languages


func _speak(language: String) -> void:
	Settings.language = language
	Settings.save()


## The feeler clicks all the time, so its text stands there when the player changes the language.
func test_a_text_that_stands_there_changes_with_the_language() -> void:
	var feeler: Enemy = _add_enemy(FEELER, Vector3(0.0, 0.0, -5.0))
	_begin()
	assert_eq(_read_after(), ["[мацак поруч, попереду]"])
	_speak("en")
	assert_eq(_read_after(), ["[feeler nearby, ahead]"])
	assert_eq(_captions._count, 1, "it is the same one")
	for side: String in AROUND:
		feeler.global_position = AROUND[side] * 5.0
		assert_eq(_read_after(), ["[feeler nearby, %s]" % SIDES[side][1]])
	QuestState.ring_bell()
	WaterSystem.request_state(WaterSystem.State.SURGE)
	assert_eq(_read_after(BALANCE.bell_mask_s - 1.0), ["[bell]", "[water is rising]"])
	_speak("uk")
	assert_eq(_read_after(), ["[дзвін]", "[вода прибуває]"])


# In the game


## The last stage on the platform: the dam, the old sluice, and the gangway.
func test_what_breaks_and_opens_in_the_sluice_hall() -> void:
	var game: Node3D = add_child_autofree(GAME.instantiate())
	var player: Player = game.get_node("Player")
	_captions = game.get_node("Captions")
	_timer().stop()
	WaterSystem.set_state_immediately(WaterSystem.State.DROUGHT)
	for enemy: Node in get_tree().get_nodes_in_group(Enemy.GROUP):
		_silence(enemy as Enemy)
		(enemy as Enemy).set_physics_process(false)
	player.get_target_body().is_active = false
	player.place_at(Vector3(2.0, 3.0, -80.0))
	await wait_physics_frames(3)
	QuestState.begin_stage(QuestState.LAST_STAGE)
	await wait_physics_frames(2)
	var texts: Array = _read_after()
	assert_has(texts, "[гребля тріщить, попереду]")
	assert_has(texts, "[вода прибуває]")
	var sluice: OldSluice = game.find_children("*", "OldSluice", true, false)[0]
	Sounds.play_at(sluice.get_node("Wheel/Sound") as AudioStreamPlayer3D, OldSluice.TURN_SOUND)
	_captions.check()
	assert_true(_shows("[старий шлюз підіймається"), str(_captions.get_texts()))
	QuestState.choose(QuestState.SILENCE)
	# From here on they listen by themselves: three texts of more importance have to go first.
	_timer().start()
	assert_true(await wait_until(_shows.bind("[місток ламається"), PATIENCE_S), str(_captions.get_texts()))
	player.place_at(Vector3(8.0, 5.6, 0.0))
	await wait_physics_frames(2)
	Sounds.play_at(game.find_child("Break", true, false).get_node("Sound") as AudioStreamPlayer3D, TierBreak.SOUND)
	assert_true(await wait_until(_shows.bind("[нижній ярус ламається"), PATIENCE_S), str(_captions.get_texts()))


## On arrival she follows the bell. The captions tell the way as well as the sound does.
func test_the_bell_comes_from_its_room() -> void:
	var game: Node3D = add_child_autofree(GAME.instantiate())
	var player: Player = game.get_node("Player")
	_captions = game.get_node("Captions")
	_timer().stop()
	await wait_physics_frames(2)
	QuestState.ring_bell()
	assert_eq(_read_after(), ["[дзвін, попереду]"], "at the entrance")
	player.turn_to(PI)
	assert_eq(_read_after(), ["[дзвін, позаду]"])
	var room: AABB = _captions._bell_room
	var bell: AudioStreamPlayer3D = game.get_node("DryFord/Bell/Sound")
	assert_true(room.grow(4.0).has_point(bell.global_position), "it hangs in that room")
	player.place_at(room.get_center() + Vector3(1.5, 0.3, 1.0))
	await wait_physics_frames(2)
	assert_eq(_read_after(), ["[дзвін]"], "beside it")
