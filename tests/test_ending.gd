extends GutTest
## Criterion 4.3 of phase 4, the end of the level: the final shots after either choice, what
## Myroslava tells meanwhile, the new water line on the wall with the marks of the children, and
## the way to the credits.
##
## The order and the times are tested with the scene alone, what can be seen with the whole level.
## The simulation runs faster than the clock, in steps of the usual length.

const ENDING: PackedScene = preload("res://level/ending/ending.tscn")
const CROWD: PackedScene = preload("res://actors/crowd/crowd_director.tscn")
const LEVEL: PackedScene = preload("res://level/dry_ford.tscn")
const PLAYER: PackedScene = preload("res://player/player.tscn")
const BALANCE: Balance = preload("res://data/balance.tres")
const WORKING: WaterSystem.State = WaterSystem.State.WORKING
const SURGE: WaterSystem.State = WaterSystem.State.SURGE
const TRUTH: StringName = QuestState.TRUTH
const SILENCE: StringName = QuestState.SILENCE
const CHOICES: Array[StringName] = [TRUTH, SILENCE]
const STEP_S: float = WalkClock.STEP_S
## Longer than the scene may take.
const PATIENCE_S: float = 120.0
## How long it all takes after each choice, and how much of that without her words: the dark, the pauses, and the
## time in which the line is drawn. After the silence there are two shots more. After the truth one short line is
## not enough for the shot of the hall, so more of that is without words.
const ALL_S: Dictionary[StringName, Vector2] = {TRUTH: Vector2(35.0, 50.0), SILENCE: Vector2(65.0, 85.0)}
const WITHOUT_WORDS_S: Dictionary[StringName, Vector2] = {TRUTH: Vector2(13.0, 26.0), SILENCE: Vector2(15.0, 23.0)}
## A camera that moves so far in one step has not moved: this is another shot.
const CUT_M: float = 0.5
## The share of a shot for which the camera can stand still. It sets off and arrives softly.
const STANDS_STILL: float = 0.15
## Windows of these shapes: 16:9, the screen of a MacBook, an old monitor, a wide one.
const SHAPES: Array[Vector2i] = [Vector2i(1920, 1080), Vector2i(1280, 800), Vector2i(1024, 768), Vector2i(2560, 1080)]
## The letters of the longest names, from tools/blender/props/marks.py: 0.40 m for five of them.
const SMALLEST_LETTER_M: float = 0.1
## From the middle of a person to the arms.
const HALF_WIDTH_M: float = 0.28
## The face of the wall that the hut of Ostap was built onto.
const WALL_OF_HUT_X: float = -10.0
const CHALK: StringName = &"chalk_line"
## What Myroslava says in each shot, from the hall to the wall. Each ending has words of its own.
const WORDS: Dictionary[StringName, Array] = {
	TRUTH: [
		[&"myroslava_epilogue_truth_01"],
		[&"myroslava_epilogue_truth_02"],
		[&"myroslava_end_truth_01", &"myroslava_end_truth_02"]],
	SILENCE: [
		[&"myroslava_epilogue_silence_01", &"myroslava_epilogue_silence_02"],
		[&"myroslava_epilogue_silence_05", &"myroslava_epilogue_silence_03"],
		[&"myroslava_epilogue_silence_06", &"myroslava_epilogue_silence_07"],
		[&"myroslava_epilogue_silence_08", &"myroslava_epilogue_silence_04"],
		[&"myroslava_end_silence_01", &"myroslava_end_silence_02"]],
}
## The parts of the scene in which the picture is seen, for the same shots.
const SHOTS: Dictionary[StringName, Array] = {
	TRUTH: [Ending.Part.HALL, Ending.Part.BETWEEN, Ending.Part.WALL],
	SILENCE: [Ending.Part.HALL, Ending.Part.BETWEEN, Ending.Part.BETWEEN, Ending.Part.BETWEEN, Ending.Part.WALL],
}
## Of whom she speaks in a line. They are in the picture then.
const SPOKEN_OF: Dictionary[StringName, String] = {
	&"myroslava_epilogue_silence_06": "Hnat", &"myroslava_epilogue_silence_08": "Hnat",
	&"myroslava_epilogue_silence_04": "Hnat",
}
## The shot after the truth that shows the outlet of the canal: the opening in the side wall of the chamber of the
## footbridge, as tools/blender/zone_2.py makes it. It ends above in half a circle.
const OUTLET_SHOT: int = 1
const OUTLET_WALL_X: float = -3.0
const OUTLET_Z: float = 33.7
const OUTLET_HALF_M: float = 1.1
const OUTLET_TOP_Y: float = 2.15
## The water that rises or falls by itself goes less far in one step.
const JUMP_M: float = 0.01
## The shots after the silence that show the hat of Ostap, Hnat from afar and Hnat from near.
const HAT_SHOT: int = 1
const FAR_SHOT: int = 2
const NEAR_SHOT: int = 3
## The date of this night in the unsteady hand of the brush, as _picture_of() sees it. Another width
## or another random seed of the brush changes single squares: then this has to be painted anew.
const DATE_PICTURE: Array[String] = [
	"..###......#..............",
	"..####...####......#...##.",
	".#...#..##..##.....##.##..",
	".....##.##..##......####..",
	".....#...#.###......###...",
	"....##....####.......##...",
	"...##.......##.......##...",
	"...##.......##......####..",
	"..##.......##.......#..#..",
	".##........#.......##..##.",
	"##..##....##.....#.#...##.",
	"######....................",
]
const TEXT: String = "Рядок про воду, яка стоїть отут, на стіні."

var ending: Ending
var level: Node3D

var _clock: WalkClock = WalkClock.new()
var _voices: LongerVoices
var _opened: int = 0
var _usual_lines: Dictionary[StringName, Lines.Line] = {}
var _held: Array[Key] = []
var _save_file: String = ScratchFiles.path_of("ending.json")
## The meshes of the level that a ray can meet, and their global bounds.
var _solids: Array[MeshInstance3D] = []
var _bounds: Array[AABB] = []
var _shapes: Dictionary[Mesh, TriangleMesh] = {}


## What was seen and heard in one shot.
class Shot:
	var part: Ending.Part
	var lasted_s: float = 0.0
	var brightest: float = 0.0
	## The lines, in the order in which they began.
	var told: Array[StringName] = []
	## The longest time for which the camera did not move.
	var stood_still_s: float = 0.0
	## What must not be, for example that it closes while she speaks.
	var problems: PackedStringArray = []


func before_all() -> void:
	Lines.find(&"")
	_usual_lines = Lines._lines.duplicate()


func before_each() -> void:
	_opened = 0
	Sounds._streams[CHALK] = null
	WaterSystem.set_state_immediately(SURGE)
	_clock.speed_up()


func after_each() -> void:
	_clock.restore()
	for key: Key in _held.duplicate():
		_send(key, false)
	if _voices != null:
		_voices.end()
		_voices = null
	Settings.language = "uk"
	Settings.reset()
	VoicePlayer.break_off()
	VoicePlayer.break_off_rumour()
	Sounds._streams.erase(CHALK)
	Lines._lines = _usual_lines.duplicate()
	QuestState.save_file = ""
	if FileAccess.file_exists(_save_file):
		DirAccess.remove_absolute(_save_file)
	WaterSystem.set_physics_process(true)
	WaterSystem.set_state_immediately(WORKING)
	QuestState.start_level(Transform3D.IDENTITY)
	level = null
	_solids.clear()
	_bounds.clear()


# The order


func test_the_shots_with_the_dark_around_them_lead_to_the_credits(choice: StringName = use_parameters(CHOICES)) -> void:
	var before: Camera3D = add_child_autofree(Camera3D.new())
	before.make_current()
	_add_ending()
	await _wait(2.0)
	assert_false(ending.is_going_on(), "not before the signal")
	QuestState.begin_stage(QuestState.LAST_STAGE)
	assert_true(QuestState.choose(choice))
	assert_eq(_darkness(), 0.0)
	QuestState.end_level()
	assert_true((ending.get_node("Screen") as CanvasLayer).visible)
	assert_gt(_darkness(), 0.0, "at once, because the player puts out her lamp at once")
	var parts: Array[Ending.Part] = []
	var began_at_s: Dictionary[Ending.Part, float] = {}
	var brightest: Dictionary[Ending.Part, float] = {}
	var seconds: float = 0.0
	var eye: Vector3 = before.global_position
	var cuts: int = 0
	var water_m: float = WaterSystem.get_height()
	var jumps: int = 0
	while _opened == 0 and seconds < PATIENCE_S:
		await get_tree().physics_frame
		seconds += STEP_S
		var part: Ending.Part = ending.get_part()
		if parts.is_empty() or parts[-1] != part:
			parts.append(part)
			began_at_s[part] = seconds
		var eye_now: Vector3 = get_viewport().get_camera_3d().global_position
		if eye_now.distance_to(eye) > CUT_M:
			cuts += 1
			assert_eq(_darkness(), 1.0, "a cut can only be made in the dark")
		eye = eye_now
		if absf(WaterSystem.get_height() - water_m) > JUMP_M:
			jumps += 1
			assert_eq(_darkness(), 1.0, "nobody sees the water jump")
		water_m = WaterSystem.get_height()
		brightest[part] = maxf(brightest.get(part, 0.0), 1.0 - _darkness())
		if part == Ending.Part.GOING_DARK:
			assert_eq(WaterSystem.get_state(), SURGE, "she still sees the surge")
			assert_same(get_viewport().get_camera_3d(), before)
		elif part != Ending.Part.OVER:
			assert_eq(WaterSystem.get_state(), SURGE if part == Ending.Part.HALL else WORKING, Ending.Part.keys()[part])
			if part == Ending.Part.HALL:
				assert_eq(water_m, BALANCE.sluice_flood_full_m if choice == TRUTH else WaterSystem.level_of(SURGE))
				assert_false(WaterSystem.is_moving())
			elif choice == SILENCE:
				assert_eq(water_m, WaterSystem.level_of(WORKING))
				assert_false(WaterSystem.is_moving())
			else:
				assert_between(water_m, WaterSystem.level_of(WORKING), Ending.FALLS_FROM_M[ending._shot - 1], "it falls")
			assert_same(get_viewport().get_camera_3d(), _camera())
	assert_eq(parts, [
		Ending.Part.GOING_DARK, Ending.Part.HALL, Ending.Part.BETWEEN, Ending.Part.WALL,
		Ending.Part.LEAVING, Ending.Part.OVER] as Array[Ending.Part])
	assert_eq(cuts, SHOTS[choice].size())
	assert_eq(jumps, 3 if choice == TRUTH else 1, "the water is put to its height")
	assert_almost_eq(began_at_s[Ending.Part.HALL], 1.5, 0.1, "the time in which it goes dark")
	for part: Ending.Part in [Ending.Part.HALL, Ending.Part.BETWEEN, Ending.Part.WALL]:
		assert_eq(brightest[part], 1.0, "without any dark in between")
	assert_eq(_darkness(), 1.0, "the credits begin in the dark")
	assert_between(seconds - _length_of_words(choice), WITHOUT_WORDS_S[choice].x, WITHOUT_WORDS_S[choice].y)
	assert_between(seconds, ALL_S[choice].x, ALL_S[choice].y)
	await _wait(3.0)
	assert_eq(_opened, 1, "once")


## With the keys for checking she can come to the end before the surge has risen, or after it has fallen.
func test_after_the_silence_the_hall_is_flooded_whatever_the_water_did_before(rises: bool = use_parameters([true, false])) -> void:
	WaterSystem.set_state_immediately(WORKING)
	if rises:
		WaterSystem.request_state(SURGE)
	_add_ending()
	QuestState.level_ended.emit(SILENCE)
	assert_true(await _until(func() -> bool: return ending.get_part() == Ending.Part.HALL))
	assert_eq(_darkness(), 1.0)
	assert_eq(WaterSystem.get_height(), WaterSystem.level_of(SURGE))
	assert_false(WaterSystem.is_moving())


## After the truth too, and then it stands far higher: under the boards of the middle tier.
func test_after_the_truth_the_hall_is_full_whatever_the_water_did_before(state: WaterSystem.State = use_parameters([SURGE, WORKING])) -> void:
	WaterSystem.set_state_immediately(WORKING)
	QuestState.begin_stage(QuestState.LAST_STAGE)
	QuestState.choose(TRUTH)
	await _wait(1.0)
	WaterSystem.request_state(state)
	assert_true(WaterSystem.is_moving())
	assert_lt(WaterSystem.get_height(), 1.0)
	_add_ending()
	QuestState.end_level()
	assert_true(await _until(func() -> bool: return ending.get_part() == Ending.Part.HALL))
	assert_eq(_darkness(), 1.0)
	assert_eq(WaterSystem.get_state(), SURGE)
	assert_eq(WaterSystem.get_height(), BALANCE.sluice_flood_full_m)
	assert_false(WaterSystem.is_moving())


## Without the weak light at the camera the nearest things in the hall and the marks on the wall
## could hardly be read. Before the end the camera waits in the hall, so its light must be off.
func test_the_camera_brings_its_light_to_every_shot(choice: StringName = use_parameters(CHOICES)) -> void:
	_add_ending()
	var light: SpotLight3D = ending.find_children("*", "SpotLight3D", true, false)[0]
	await _wait(0.1)
	assert_false(light.is_visible_in_tree(), "not before the end")
	QuestState.level_ended.emit(choice)
	var lit_ticks: Dictionary[Ending.Part, int] = {}
	var dark_ticks: Dictionary[Ending.Part, int] = {}
	for step: int in ceili(PATIENCE_S / STEP_S):
		await get_tree().physics_frame
		var part: Ending.Part = ending.get_part()
		if part == Ending.Part.OVER:
			break
		var is_lit: bool = light.is_visible_in_tree() and light.light_energy > 0.1 \
				and light.global_position.distance_to(_camera().global_position) < 0.5 \
				and light.global_basis.z.angle_to(_camera().global_basis.z) < 0.1
		var ticks: Dictionary[Ending.Part, int] = lit_ticks if is_lit else dark_ticks
		ticks[part] = ticks.get(part, 0) + 1
	assert_eq(lit_ticks.get(Ending.Part.GOING_DARK, 0), 0, "she still sees her own surroundings")
	for part: Ending.Part in [Ending.Part.HALL, Ending.Part.BETWEEN, Ending.Part.WALL, Ending.Part.LEAVING]:
		assert_gt(lit_ticks.get(part, 0), 0, "lit in %s" % Ending.Part.keys()[part])
		assert_eq(dark_ticks.get(part, 0), 0, "all the time in %s" % Ending.Part.keys()[part])


func test_it_leads_to_the_credits_of_the_app() -> void:
	ending = add_child_autofree(ENDING.instantiate())
	assert_eq(ending.open_credits, App.open_credits)


## Every line once, in its order and in the shot that shows what it is about, with its subtitle.
## The picture begins to close after her last word.
func test_she_tells_in_each_shot_what_it_shows(choice: StringName = use_parameters(CHOICES)) -> void:
	_add_ending()
	var shots: Array[Shot] = await _watch_shots(choice)
	assert_eq(shots.size(), SHOTS[choice].size())
	for index: int in shots.size():
		assert_eq(shots[index].part, SHOTS[choice][index], "shot %d" % index)
		assert_eq(shots[index].told, Array(WORDS[choice][index], TYPE_STRING_NAME, &"", null), "shot %d" % index)
		assert_eq(shots[index].brightest, 1.0, "shot %d is seen" % index)
		assert_eq(shots[index].problems, PackedStringArray(), "shot %d" % index)
		if shots[index].part != Ending.Part.WALL:
			assert_lt(shots[index].stood_still_s, shots[index].lasted_s * STANDS_STILL, "the camera in shot %d" % index)
	assert_gte(shots[0].lasted_s, 10.4, "the hall is seen as long as before")


## At the wall she speaks when the line is there.
func test_before_the_wall_she_waits_for_the_line(choice: StringName = use_parameters(CHOICES)) -> void:
	_add_ending()
	QuestState.level_ended.emit(choice)
	assert_true(await _until(func() -> bool: return ending.get_part() == Ending.Part.WALL))
	assert_false(VoicePlayer.is_talking())
	assert_true(await _until(VoicePlayer.is_talking))
	assert_eq(ending.get_part(), Ending.Part.WALL)
	assert_eq(_darkness(), 0.0)
	assert_eq(_share_of(_line_mark()), 1.0, "the line is there")
	assert_gt(VoicePlayer.layer, (ending.get_node("Screen") as CanvasLayer).layer, "the subtitles are over the dark")


## Other recordings can be longer. Here each shot has a line that takes 13 seconds.
func test_every_shot_waits_as_long_as_she_speaks(choice: StringName = use_parameters(CHOICES)) -> void:
	for lines: Array in WORDS[choice]:
		_add_line(lines[-1] as StringName, TEXT.repeat(4))
	_add_ending()
	var shots: Array[Shot] = await _watch_shots(choice)
	assert_eq(shots.size(), WORDS[choice].size())
	for index: int in shots.size():
		assert_eq(shots[index].told, Array(WORDS[choice][index], TYPE_STRING_NAME, &"", null), "shot %d" % index)
		assert_gt(shots[index].lasted_s, 13.0, "shot %d" % index)
		assert_eq(shots[index].problems, PackedStringArray(), "shot %d" % index)
		if shots[index].part != Ending.Part.WALL:
			assert_lt(shots[index].stood_still_s, shots[index].lasted_s * STANDS_STILL, "the camera in shot %d" % index)
	assert_true(await _until(func() -> bool: return _opened == 1))


func test_without_the_lines_every_shot_is_seen_all_the_same(choice: StringName = use_parameters(CHOICES)) -> void:
	for lines: Array in WORDS[choice]:
		for id: StringName in lines:
			Lines._lines.erase(id)
	_add_ending()
	var shots: Array[Shot] = await _watch_shots(choice)
	assert_eq(shots.size(), SHOTS[choice].size())
	for index: int in shots.size():
		assert_eq(shots[index].part, SHOTS[choice][index], "shot %d" % index)
		assert_eq(shots[index].brightest, 1.0, "shot %d" % index)
		assert_between(shots[index].lasted_s, 5.0, 17.0, "shot %d" % index)
	assert_between(shots[0].lasted_s, 10.4, 11.0, "the hall is seen as long as before")
	assert_true(await _until(func() -> bool: return _opened == 1))
	for lines: Array in WORDS[choice]:
		for id: StringName in lines:
			assert_push_error("\"%s\"" % id)


func test_nobody_else_speaks() -> void:
	_add_line(&"test_talk", TEXT)
	_add_line(&"test_rumour", TEXT)
	var somebody: Node3D = add_child_autofree(Node3D.new())
	_add_ending()
	VoicePlayer.play(&"test_talk", somebody)
	await _wait(0.2)
	QuestState.level_ended.emit(TRUTH)
	await _wait(0.1)
	assert_false(VoicePlayer.is_talking(), "the conversation is over")
	assert_true(await _until(func() -> bool: return ending.get_part() == Ending.Part.HALL))
	VoicePlayer.play_rumour(&"test_rumour", somebody)
	await _wait(0.1)
	assert_false(VoicePlayer.is_busy(), "no rumour either")


func test_above_the_texts_of_the_player_and_below_the_subtitles() -> void:
	_add_ending()
	var screen: CanvasLayer = ending.get_node("Screen")
	var layers: Array[Node] = (autofree(PLAYER.instantiate()) as Node).find_children("*", "CanvasLayer", true, false)
	assert_gt(layers.size(), 1)
	for texts: CanvasLayer in layers:
		# In the same layer the engine draws them in the order of their places among their siblings.
		assert_true(screen.layer > texts.layer or (screen.layer == texts.layer and screen.get_index() > texts.get_index()),
				"%s" % texts.get_path_to(texts.owner))
	assert_lt(screen.layer, VoicePlayer.layer)
	assert_false(screen.visible, "until the end")


# The saved game


func test_the_saved_game_is_deleted_only_at_the_end() -> void:
	QuestState.save_file = _save_file
	FileAccess.open(_save_file, FileAccess.WRITE).store_string("{}")
	assert_true(QuestState.has_save())
	_add_ending()
	QuestState.level_ended.emit(TRUTH)
	assert_true(await _until(func() -> bool: return ending.get_part() == Ending.Part.LEAVING))
	assert_true(QuestState.has_save(), "whoever quits now can see the end again")
	assert_true(await _until(func() -> bool: return _opened == 1))
	assert_false(QuestState.has_save())


# Going on to the credits


func test_a_held_key_goes_on_to_the_credits(in_shot: Array = use_parameters([
		[KEY_E, Ending.Part.HALL], [KEY_ESCAPE, Ending.Part.BETWEEN], [KEY_E, Ending.Part.WALL]])) -> void:
	var key: Key = in_shot[0]
	var part: Ending.Part = in_shot[1]
	QuestState.save_file = _save_file
	FileAccess.open(_save_file, FileAccess.WRITE).store_string("{}")
	_add_ending()
	QuestState.level_ended.emit(SILENCE)
	assert_true(await _until(func() -> bool: return ending.get_part() == part and VoicePlayer.is_talking()))
	_send(key, true)
	await _wait(0.5)
	_send(key, false)
	await _wait(1.0)
	assert_eq(ending.get_part(), part, "a short press does nothing")
	assert_true(_hint().is_visible_in_tree(), "but it tells how")
	assert_string_contains(_hint().text, Settings.key_name(&"interact"))
	await _wait(3.0)
	assert_false(_hint().visible)
	_send(key, true)
	var seconds: float = await _count_until(func() -> bool: return _opened == 1)
	assert_between(seconds, 1.0, 1.7)
	assert_eq(_darkness(), 1.0)
	assert_false(VoicePlayer.is_busy(), "nobody speaks on into the credits")
	assert_false(QuestState.has_save())


## The key that the player has chosen in the settings counts, and the usual one does nothing then.
func test_with_another_key_for_the_action_that_key_goes_on_and_e_does_not() -> void:
	var chosen: InputEventKey = InputEventKey.new()
	chosen.physical_keycode = KEY_K
	Settings.set_key(&"interact", chosen)
	_add_ending()
	QuestState.level_ended.emit(SILENCE)
	await _wait(0.1)
	_send(KEY_E, true)
	await _wait(2.0)
	assert_eq(ending.get_part(), Ending.Part.HALL, "E is held in vain")
	assert_eq(_hint().text, "Утримуйте K, щоб пропустити")
	assert_true(_hint().is_visible_in_tree())
	Settings.language = "en"
	Settings.save()
	assert_eq(_hint().text, "Hold K to skip")
	_send(KEY_E, false)
	await _wait(0.1)
	_send(KEY_K, true)
	assert_between(await _count_until(func() -> bool: return _opened == 1), 1.0, 1.7)


func test_it_can_be_skipped_from_the_first_moment_on() -> void:
	_add_ending()
	QuestState.level_ended.emit(TRUTH)
	await _wait(0.1)
	_send(KEY_ESCAPE, true)
	assert_between(await _count_until(func() -> bool: return _opened == 1), 1.0, 1.7)


## She has just used something, and her finger is still on the key.
func test_a_key_that_was_held_before_does_not_skip() -> void:
	_add_ending()
	_send(KEY_E, true)
	QuestState.level_ended.emit(TRUTH)
	await _wait(4.0)
	assert_eq(ending.get_part(), Ending.Part.HALL)
	_send(KEY_E, false)
	await _wait(0.1)
	_send(KEY_E, true)
	assert_true(await _until(func() -> bool: return _opened == 1, 2.0))


# Nothing is left


func test_nothing_is_left_of_it() -> void:
	var buses: Array = _describe_buses()
	_add_ending()
	QuestState.level_ended.emit(TRUTH)
	assert_true(await _until(func() -> bool: return _opened == 1))
	ending.free()
	assert_null(get_viewport().get_camera_3d())
	assert_false(get_tree().paused)
	assert_eq(_describe_buses(), buses)
	assert_false(VoicePlayer.is_busy())


func test_a_level_that_is_left_in_the_middle_is_silent() -> void:
	_add_ending()
	QuestState.level_ended.emit(TRUTH)
	assert_true(await _until(VoicePlayer.is_talking))
	ending.free()
	assert_false(VoicePlayer.is_talking())
	assert_eq(_opened, 0)


func test_a_level_outside_the_tree_does_not_end() -> void:
	_add_ending()
	remove_child(ending)
	QuestState.level_ended.emit(TRUTH)
	assert_false(ending.is_going_on())
	add_child(ending)


# The new line


## The stroke in the sound runs from 0.05 to 1.88 s, and evenly from 0.2 to 1.6 s.
func test_the_line_grows_from_left_to_right_with_its_sound() -> void:
	Sounds._streams[CHALK] = _make_sound(2.0)
	_add_ending()
	var sound: AudioStreamPlayer3D = ending.find_child("Sound", true, false)
	QuestState.level_ended.emit(TRUTH)
	assert_true(await _until(func() -> bool: return sound.playing))
	assert_same(sound.stream, Sounds.of(CHALK))
	assert_eq(sound.bus, &"World")
	assert_eq(_darkness(), 0.0)
	# The right end of the line after each tick, from the first one with the sound on.
	var ends: PackedFloat32Array = []
	for tick: int in roundi(2.0 / STEP_S):
		var is_there: bool = _share_of(_line_mark()) > 0.0
		ends.append(_box_of(_line_mark()).end.z if is_there else NAN)
		if is_there:
			assert_almost_eq(sound.global_position.z, ends[-1], 0.15, "the sound comes from the hand")
		if tick < roundi(1.8 / STEP_S):
			assert_lt(_share_of(_line_mark()), 1.0)
			assert_eq(_share_of(_date_mark()), 0.0, "the date comes afterwards")
		await get_tree().physics_frame
	assert_true(is_nan(ends[roundi(0.04 / STEP_S)]), "the hand has not set off")
	assert_false(is_nan(ends[roundi(0.2 / STEP_S)]))
	assert_eq(_share_of(_line_mark()), 1.0)
	var steps: PackedFloat32Array = []
	for tick: int in range(roundi(0.2 / STEP_S), roundi(1.4 / STEP_S) + 1, 12):
		steps.append(ends[tick + 12] - ends[tick])
	for step: float in steps:
		assert_almost_eq(step, steps[0], 0.09, "metres in 0.2 s")
		assert_gt(step, 0.0, "to the right")
	assert_lt(ends[-1] - ends[roundi(1.7 / STEP_S)], steps[0] * 0.6, "it slows down")
	assert_true(await _until(func() -> bool: return _share_of(_date_mark()) == 1.0))


## By the meshes: the old marks as the models have them, the new line as it was drawn.
func test_after_the_truth_the_line_is_above_all_others_and_after_the_silence_on_the_highest(choice: StringName = use_parameters(CHOICES)) -> void:
	await _add_level(choice)
	await _go_to_the_words()
	var line: AABB = _box_of(_line_mark())
	var highest: AABB = _box_of(level.find_child("MarksWallHighest", true, false) as MeshInstance3D)
	var others: AABB = _box_of(level.find_child("MarksWall", true, false) as MeshInstance3D)
	var children: AABB = _box_of(level.find_child("MarksWallChildren", true, false) as MeshInstance3D)
	assert_almost_eq(line.position.z, highest.position.z, 0.05, "as long as the old one")
	assert_almost_eq(line.end.z, highest.end.z, 0.05)
	if choice == TRUTH:
		assert_almost_eq(line.get_center().y, BALANCE.sluice_flood_full_m, 0.015, "where the water has stood")
		assert_gt(line.position.y, others.end.y + 2.0, "far above all marks with their letters")
	else:
		assert_lt(line.end.x, others.position.x, "over the old paint")
		assert_almost_eq(line.get_center().y, highest.get_center().y, 0.015)
		assert_gt(line.position.y, children.end.y, "above every child")
	var date: AABB = _box_of(_date_mark())
	assert_between(date.position.y - line.end.y, 0.0, 0.1, "the date stands on its line")
	assert_true(date.position.z > line.position.z and date.end.z < line.end.z)
	if choice == SILENCE:
		assert_lt(date.end.x, others.position.x)
	assert_false(_overlap_on_wall(date, _glyphs_of(highest, others)), "it covers no old letters")


## 29 October, with the month in Roman numerals like the dates of the old marks: "29.X".
func test_the_date_on_the_wall_is_29_x(choice: StringName = use_parameters(CHOICES)) -> void:
	_add_ending()
	var mark: NewWaterLine = ending.get_node("NewWaterLine")
	mark.prepare(choice)
	mark.draw_date_up_to(1.0)
	var picture: Array[String] = _picture_of(_date_mark(), DATE_PICTURE.size())
	assert_eq(picture, DATE_PICTURE, "it reads:\n%s\n" % "\n".join(picture))


## How much higher the water has come after the truth is seen at once: when the hand has drawn the line and its date,
## the highest old line with its letters is in the same picture, over the subtitles and far below, in windows of
## every shape, and stays there until the end.
func test_after_the_truth_the_old_line_and_the_new_one_are_in_one_picture() -> void:
	await _add_level(TRUTH)
	var old: AABB = _box_of(level.find_child("MarksWallHighest", true, false) as MeshInstance3D)
	var others: AABB = _box_of(level.find_child("MarksWall", true, false) as MeshInstance3D)
	var letters: Array[Rect2] = _glyphs_of(old, others)
	await _go_to_the_words()
	var date: AABB = _box_of(_date_mark())
	var line: AABB = _box_of(_line_mark())
	var points: PackedVector3Array = [
		Vector3(old.position.x, old.get_center().y, old.position.z + 0.05), Vector3(old.position.x, old.get_center().y, old.end.z - 0.05),
		date.position, Vector3(date.position.x, date.end.y, date.end.z)]
	for letter: Rect2 in letters:
		points.append(Vector3(others.position.x, letter.end.y, letter.end.x))
	var looks: int = 0
	while ending.get_part() == Ending.Part.WALL:
		var named: String = "%.1f s" % ending._time_s
		looks += 1
		assert_eq(_seen(points).size(), points.size(), "%s: nothing hides them" % named)
		assert_lt(_row_of(old.position), 0.67, "%s: the subtitles are below it" % named)
		assert_gt(_row_of(old.get_center()) - _row_of(line.get_center()), 0.4, "%s: nearly half the picture lies between them" % named)
		assert_gt((_row_of(date.position) - _row_of(date.end)) * 1080.0, 40.0, "%s: rows for the date" % named)
		assert_lt(WaterSystem.get_height(), old.position.y - 0.5, "%s: the water is far below the old line" % named)
		for shape: Vector2i in SHAPES:
			ending._look_as_wide_as(Ending.WALL_VIEW_DEG, shape)
			for point: Vector3 in points:
				assert_true(_is_in_picture(point, shape), "%s: %.2v in a window of %s" % [named, point, shape])
		ending._look_as_wide_as(Ending.WALL_VIEW_DEG, SHAPES[0])
		await _wait(0.5)
	assert_gt(looks, 10)


## Before that the camera is at the old marks. Their highest letters stand over the water from the first moment, and the
## line below them comes out of it at once.
func test_after_the_truth_the_last_shot_begins_at_the_old_line() -> void:
	await _add_level(TRUTH)
	var old: AABB = _box_of(level.find_child("MarksWallHighest", true, false) as MeshInstance3D)
	QuestState.end_level()
	assert_true(await _until(func() -> bool: return ending.get_part() == Ending.Part.WALL and _darkness() < 1.0))
	var others: AABB = _box_of(level.find_child("MarksWall", true, false) as MeshInstance3D)
	assert_between(WaterSystem.get_height(), old.position.y, others.end.y - 0.15, "the letters are half out of it")
	assert_true(await _until(func() -> bool: return WaterSystem.get_height() < old.position.y - 0.05))
	assert_lt(ending._time_s, 3.0, "the line is out of it")
	_find_solids()
	var points: PackedVector3Array = [
		Vector3(old.position.x, old.end.y, old.position.z), Vector3(old.position.x, old.end.y, old.end.z)]
	assert_eq(_seen(points).size(), points.size())
	for shape: Vector2i in SHAPES:
		ending._look_as_wide_as(Ending.WALL_VIEW_DEG, shape)
		for point: Vector3 in points:
			assert_true(_is_in_picture(point, shape), "%.2v in a window of %s" % [point, shape])
		var water: Vector3 = Vector3(old.position.x, WaterSystem.get_height(), old.get_center().z)
		assert_true(_is_in_picture(water, shape), "the water in a window of %s" % shape)
		assert_false(_is_in_picture(Vector3(old.position.x, BALANCE.sluice_flood_full_m, old.get_center().z), shape),
				"not yet where the new line will be")
	assert_eq(_share_of(_line_mark()), 0.0)


## Her last words are about the day on which the water will be down, so it still stands on the quay when she begins.
func test_after_the_truth_the_quay_is_under_water_when_she_speaks_of_going(are_longer: bool = use_parameters([false, true])) -> void:
	_let_her_speak(are_longer)
	await _add_level(TRUTH)
	var said_at_m: Array[float] = []
	var note: Callable = func(id: StringName) -> void:
		if id == WORDS[TRUTH][-1][-1]:
			said_at_m.append(WaterSystem.get_height())
	VoicePlayer.line_began.connect(note)
	QuestState.end_level()
	assert_true(await _until(func() -> bool: return ending.get_part() == Ending.Part.LEAVING))
	VoicePlayer.line_began.disconnect(note)
	assert_eq(said_at_m.size(), 1)
	assert_gt(said_at_m[0], float(HallLayout.section("hall")["quay_y"]) + 0.2)


## Each point of the line is painted on the masonry and seen from the camera, with nothing
## between them, in windows of every shape.
func test_the_whole_line_is_on_the_wall_and_in_the_picture(choice: StringName = use_parameters(CHOICES)) -> void:
	await _add_level(choice)
	await _go_to_the_words()
	assert_eq(_darkness(), 0.0)
	var line: AABB = _box_of(_line_mark())
	var date: AABB = _box_of(_date_mark())
	var points: PackedVector3Array = []
	for index: int in 21:
		points.append(Vector3(line.position.x, line.get_center().y, lerpf(line.position.z, line.end.z, index / 20.0)))
	for corner: Vector2 in [Vector2(0, 0), Vector2(0, 1), Vector2(1, 0), Vector2(1, 1)]:
		points.append(Vector3(date.position.x, lerpf(date.position.y, date.end.y, corner.x), lerpf(date.position.z, date.end.z, corner.y)))
	# The marks lie in one plane, which follows the wall.
	var paint: Node3D = ending.get_node("NewWaterLine")
	for index: int in points.size():
		points[index] = Plane(paint.global_basis.z, paint.global_position).intersects_ray(points[index] + Vector3.LEFT, Vector3.RIGHT)
	for point: Vector3 in points:
		assert_almost_eq(_way_to_solid(point, Vector3.RIGHT, 0.5), 0.02, 0.02, "the wall behind %.2v" % point)
	assert_eq(_seen(points).size(), points.size(), "nothing hides it")
	for shape: Vector2i in SHAPES:
		ending._look_as_wide_as(Ending.WALL_VIEW_DEG, shape)
		for point: Vector3 in points:
			assert_true(_is_in_picture(point, shape), "%.2v in a window of %s" % [point, shape])


## When the hand begins, the place where it begins is in the picture, and the names of the children
## can be read: a letter is at least 20 rows high in a picture with 1080 rows.
func test_the_beginning_of_the_line_and_the_children_are_seen_while_it_is_drawn() -> void:
	await _add_level(SILENCE)
	QuestState.end_level()
	assert_true(await _until(func() -> bool: return _share_of(_line_mark()) > 0.0))
	for shape: Vector2i in SHAPES:
		ending._look_as_wide_as(Ending.WALL_VIEW_DEG, shape)
		assert_true(_is_in_picture(_box_of(_line_mark()).position, shape), "in a window of %s" % shape)
	ending._look_as_wide_as(Ending.WALL_VIEW_DEG, SHAPES[0])
	var children: AABB = _box_of(level.find_child("MarksWallChildren", true, false) as MeshInstance3D)
	var corners: PackedVector3Array = [
		children.position, children.end, Vector3(children.position.x, children.end.y, children.position.z),
		Vector3(children.position.x, children.position.y, children.end.z)]
	assert_eq(_seen(corners).size(), corners.size())
	var middle: Vector3 = children.get_center()
	var away_m: float = -(_camera().global_transform.affine_inverse() * middle).z
	var picture_m: float = 2.0 * away_m * tan(deg_to_rad(Ending.WALL_VIEW_DEG) * 0.5) / Ending.USUAL_SHAPE
	assert_gt(SMALLEST_LETTER_M / picture_m * 1080.0, 20.0)


## Whoever passes on the quay after the silence is lower than the camera and the line.
func test_nobody_who_passes_hides_the_line() -> void:
	var crowd: CrowdDirector = autofree(CROWD.instantiate())
	var head_y: float = float(HallLayout.section("hall")["quay_y"]) + crowd.tallest_m
	for eye: Vector3 in [Ending.WALL_WAYS[SILENCE][0], Ending.WALL_WAYS[SILENCE][2]]:
		assert_gt(eye.y, head_y + 0.1)
		assert_gt(NewWaterLine.get_height(SILENCE), eye.y)


## After the truth everybody lives on the two upper tiers. The camera and the line stay below their floor.
func test_after_the_truth_everybody_is_above_the_camera_at_the_wall() -> void:
	await _add_level(TRUTH)
	var middle_y: float = HallLayout.section("tiers")["deck_y"][1]
	QuestState.end_level()
	assert_true(await _until(func() -> bool: return ending.get_part() == Ending.Part.WALL and _darkness() < 1.0))
	while ending.get_part() == Ending.Part.WALL:
		assert_lt(_camera().global_position.y, middle_y - 1.0)
		for resident: Resident in (level.get_node("CrowdDirector") as CrowdDirector).get_residents():
			assert_gt(resident.walker.position.y, middle_y - 0.1, "nobody has come down")
		await _wait(1.0)


# The hall


## The water stands under the feet of the people: they are on the middle tier, the boat floats beside its boards, and
## the lowest tier, the quays and the wheel are under water.
func test_after_the_truth_the_people_the_boat_and_the_lamps_are_seen_over_the_flood() -> void:
	await _add_level(TRUTH)
	var flood_m: float = BALANCE.sluice_flood_full_m
	for floor_name: String in ["quay", "tier_1"]:
		for place: Vector3 in _places_of(floor_name):
			assert_lt(place.y, flood_m, "%s is under water" % floor_name)
	var boat: Node3D = level.find_child("Boat", true, false)
	var things: Dictionary[String, PackedVector3Array] = {
		"middle tier": _places_of("tier_2"),
		"boat": [boat.global_position + Vector3.UP * 0.35],
		"lamps": PackedVector3Array(HallLayout.lamp_positions()),
	}
	var seen: Dictionary[String, Dictionary] = {"middle tier": {}, "boat": {}, "lamps": {}}
	var residents: Array[Resident] = (level.get_node("CrowdDirector") as CrowdDirector).get_residents()
	var middle_y: float = HallLayout.section("tiers")["deck_y"][1]
	var met: Dictionary[Resident, bool] = {}
	await _watch_hall(func() -> void:
			assert_almost_eq(boat.global_position.y, flood_m, 0.1, "the boat floats")
			for thing: String in things:
				for point: Vector3 in _seen(things[thing]):
					seen[thing][point] = true
			for resident: Resident in residents:
				var feet: Vector3 = resident.walker.position
				assert_gt(feet.y, middle_y - 0.1, "nobody is in the water")
				if not resident.is_hidden and not _seen([feet + Vector3.UP * 1.2]).is_empty():
					met[resident] = true)
	assert_gte(seen["middle tier"].size(), 8)
	assert_eq(seen["boat"].size(), 1)
	assert_gte(seen["lamps"].size(), 4)
	assert_gte(met.size(), 3, "residents")


## How high it is can be seen at once: at the end of the shot the camera is just above the water, and hardly anything
## is left between it and the beams of the middle tier.
func test_after_the_truth_the_water_is_seen_right_under_the_boards_of_the_middle_tier() -> void:
	await _add_level(TRUTH)
	QuestState.end_level()
	assert_true(await _until(func() -> bool: return ending.get_part() == Ending.Part.HALL))
	var flood_m: float = BALANCE.sluice_flood_full_m
	while ending._time_s < ending._way_s - 2.0:
		assert_eq(WaterSystem.get_height(), flood_m, "in the whole shot")
		assert_eq((level.get_node("WaterSurface") as Node3D).global_position.y, flood_m)
		await get_tree().physics_frame
	assert_eq(ending.get_part(), Ending.Part.HALL)
	assert_eq(_darkness(), 0.0)
	_find_solids()
	var deck_y: float = HallLayout.section("tiers")["deck_y"][1]
	var inner_x: float = HallLayout.section("tiers")["inner_x"]
	assert_between(deck_y - flood_m, 0.2, 0.45, "metres between the water and the boards")
	assert_between(_camera().global_position.y - flood_m, 0.4, 0.9, "the camera is close above the water")
	# On the right side. On the left one the boat lies before the edge.
	var seen: int = 0
	for step: int in 16:
		var water: Vector3 = Vector3(inner_x - 0.05, flood_m, -0.5 * step - 0.5)
		var edge: Vector3 = Vector3(water.x, deck_y, water.z)
		if _seen([edge, water]).size() < 2:
			continue
		seen += 1
		for shape: Vector2i in SHAPES:
			ending._look_as_wide_as(Ending.HALL_VIEW_DEG, shape)
			assert_true(_is_in_picture(edge, shape) and _is_in_picture(water, shape), "%.2v in a window of %s" % [edge, shape])
		ending._look_as_wide_as(Ending.HALL_VIEW_DEG, SHAPES[0])
	assert_gte(seen, 12, "six metres of the edge of the tier, and the water below them")


## The hall is as she has seen it from the water: the people are up on the tiers, nobody is on the lowest one any
## more, though it is there as before, and the boat floats beside it. The quays with the market and the whole
## water wheel are under water.
func test_after_the_silence_the_flooded_hall_is_seen_as_she_left_it() -> void:
	await _add_level(SILENCE)
	await _let_hnat_take_her()
	var surge_m: float = WaterSystem.level_of(SURGE)
	for place: Vector3 in _places_of("quay"):
		assert_lt(place.y, surge_m, "the market is under water")
	var wheel: Dictionary = HallLayout.section("water_wheel")
	assert_lt(float(wheel["position"][1]) + float(wheel["radius"]), surge_m, "and the wheel")
	var lowest: PackedVector3Array = []
	for place: Vector3 in _places_of("tier_1"):
		lowest.append(place + Vector3.UP * BALANCE.lowest_tier_lift_m)
	var things: Dictionary[String, PackedVector3Array] = {
		"lowest tier": lowest,
		"middle tier": _places_of("tier_2"),
		"boat": [(level.find_child("Boat", true, false) as Node3D).global_position + Vector3.UP * 0.35],
		"lamps": PackedVector3Array(HallLayout.lamp_positions()),
	}
	var seen: Dictionary[String, Dictionary] = {"lowest tier": {}, "middle tier": {}, "boat": {}, "lamps": {}}
	var residents: Array[Resident] = (level.get_node("CrowdDirector") as CrowdDirector).get_residents()
	var middle_y: float = HallLayout.section("tiers")["deck_y"][1]
	var met: Dictionary[Resident, bool] = {}
	await _watch_hall(func() -> void:
			for thing: String in things:
				for point: Vector3 in _seen(things[thing]):
					seen[thing][point] = true
			for resident: Resident in residents:
				var feet: Vector3 = resident.walker.position
				assert_gt(feet.y, middle_y - 0.1, "nobody has come down")
				if not resident.is_hidden and not _seen([feet + Vector3.UP * 1.2]).is_empty():
					met[resident] = true)
	assert_gte(seen["lowest tier"].size(), 6)
	assert_gte(seen["middle tier"].size(), 8)
	assert_eq(seen["boat"].size(), 1)
	assert_gte(seen["lamps"].size(), 4)
	assert_gte(met.size(), 3, "residents")


## How high the water stands can be seen at once: at the end the camera is just above it and looks in under the
## boards of the lowest tier, and only a narrow gap is left between them and the water.
func test_after_the_silence_the_water_is_seen_close_under_the_boards_of_the_lowest_tier() -> void:
	await _add_level(SILENCE)
	await _let_hnat_take_her()
	QuestState.end_level()
	assert_true(await _until(func() -> bool: return ending.get_part() == Ending.Part.HALL))
	var surge_m: float = WaterSystem.level_of(SURGE)
	while ending._time_s < ending._way_s - 2.0:
		assert_eq(WaterSystem.get_height(), surge_m, "in the whole shot")
		await get_tree().physics_frame
	assert_eq(ending.get_part(), Ending.Part.HALL)
	assert_eq(_darkness(), 0.0)
	_find_solids()
	# The lowest parts along the edge of the tier over the canal, and the water below them.
	var seen: Dictionary[float, int] = {-1.0: 0, 1.0: 0}
	var inner_x: float = HallLayout.section("tiers")["inner_x"]
	for side: float in seen:
		for step: int in 16:
			var water: Vector3 = Vector3(side * inner_x, surge_m, -0.5 * step - 0.5)
			var edge: Vector3 = water + Vector3.UP
			for aside: int in 9:
				var place: Vector3 = Vector3(side * (inner_x + 0.05 * aside), surge_m, water.z)
				var free_m: float = _way_to_solid(place, Vector3.UP, 1.0)
				if surge_m + free_m < edge.y:
					edge = place + Vector3.UP * free_m
			assert_between(edge.y - surge_m, 0.2, 0.45, "metres between the water and the tier at %.2v" % water)
			if _seen([edge, water]).size() < 2:
				continue
			seen[side] += 1
			for shape: Vector2i in SHAPES:
				ending._look_as_wide_as(Ending.HALL_VIEW_DEG, shape)
				assert_true(_is_in_picture(edge, shape) and _is_in_picture(water, shape), "%.2v in a window of %s" % [edge, shape])
			ending._look_as_wide_as(Ending.HALL_VIEW_DEG, SHAPES[0])
	gut.p("places where the edge of the tier and the water below it are seen: %s" % seen)
	assert_gte(maxi(seen[-1.0], seen[1.0]), 6, "three metres of one side")


## Nearly all lamps have failed, so the water shows the light at the camera. Before, it showed the cone from the
## lantern of Hnat, which is out as soon as he has her, and in the next shot it shows the light on the hat.
func test_after_the_silence_the_light_of_the_camera_falls_on_the_flood() -> void:
	await _add_level(SILENCE)
	(level.get_node("LightGrid") as LightGrid).skip_to_failed()
	var hnat: Hnat = level.get_node("Characters/Hnat")
	var light: SpotLight3D = _camera().get_node("Light")
	assert_same(_light_on_water(), hnat.get_beam())
	await _let_hnat_take_her()
	assert_null(_light_on_water())
	var lit: float = _light_of_lamps()
	QuestState.end_level()
	assert_true(await _until(func() -> bool: return ending.get_part() == Ending.Part.HALL and _darkness() < 0.1))
	assert_same(_light_on_water(), light)
	assert_gt(light.light_energy, 5.0)
	while ending.get_part() == Ending.Part.HALL:
		assert_lt(_light_of_lamps(), lit * 1.5, "the lamps that have failed stay dark")
		await _wait(0.5)
	assert_same(_light_on_water(), ending.get_node("LeftBehind/Glow"))
	assert_true(await _until(func() -> bool: return ending._shot == FAR_SHOT and _darkness() < 0.1))
	assert_null(_light_on_water(), "only the lamps, as on any other day")
	assert_gt(_light_of_lamps(), lit * 3.0, "which burn again")


## The water is what every shot after the truth is about, so it shows the light of the camera in all of them.
func test_after_the_truth_the_light_of_the_camera_falls_on_the_water_in_every_shot() -> void:
	await _add_level(TRUTH)
	QuestState.end_level()
	assert_true(await _until(func() -> bool: return ending.get_part() == Ending.Part.HALL))
	while ending.is_going_on():
		assert_same(_light_on_water(), _camera().get_node("Light"))
		await _wait(1.0)


## The water falls in the dark between two shots, and before the next picture opens everything is where it is at the
## working level: she sees nobody and nothing on the way there.
func test_after_the_silence_everything_has_settled_before_the_next_picture() -> void:
	await _add_level(SILENCE)
	await _let_hnat_take_her()
	var hnat: Hnat = level.get_node("Characters/Hnat")
	var tier: LowestTier = level.find_children("*", "LowestTier", true, false)[0]
	var boat: Node3D = level.find_child("Boat", true, false)
	var residents: Array[Resident] = (level.get_node("CrowdDirector") as CrowdDirector).get_residents()
	QuestState.end_level()
	assert_true(await _until(func() -> bool: return ending.get_part() == Ending.Part.HALL and _darkness() < 0.5))
	assert_true(hnat.is_shining(), "he still stands at the water with his lantern")
	assert_almost_eq(tier.get_lift(), BALANCE.lowest_tier_lift_m, 0.001)
	assert_almost_eq(boat.global_position.y, WaterSystem.level_of(SURGE), 0.1)
	assert_true(await _until(func() -> bool: return ending._shot == HAT_SHOT))
	assert_eq(_darkness(), 1.0)
	assert_true(await _until(func() -> bool: return _darkness() < 1.0))
	assert_eq(WaterSystem.get_height(), WaterSystem.level_of(WORKING))
	assert_eq(WaterSystem.get_sluice_height(), BALANCE.sluice_flood_full_m, "but the sluice hall stays full")
	assert_eq((level.get_node("WaterSurface") as Node3D).global_position.y, WaterSystem.level_of(WORKING))
	assert_almost_eq(boat.global_position.y, WaterSystem.level_of(WORKING), 0.1)
	assert_eq(tier.get_lift(), 0.0)
	var lids: Array[Node] = level.find_children("*", "StairLid", true, false)
	assert_gt(lids.size(), 0)
	for lid: StairLid in lids as Array[Node]:
		assert_false(lid.is_shut(), "%s" % lid.get_path())
	assert_false(hnat.is_shining())
	assert_false(hnat.is_on_the_way())
	assert_almost_eq(hnat.global_position.y, float(HallLayout.section("hall")["quay_y"]), 0.01, "he is on the quay")
	var place: Vector3 = hnat.global_position
	var below: int = 0
	for resident: Resident in residents:
		assert_gt(resident.walker.position.y, WaterSystem.get_height(), "nobody is in the water")
		below += int(resident.walker.position.y < float(HallLayout.section("tiers")["deck_y"][1]) - 0.1)
	assert_gt(below, 5, "people are on the quays and on the lowest tier again")
	for winch: AudioStreamPlayer3D in (level.get_node("LevelSounds") as LevelSounds)._winches:
		assert_false(winch.playing, "no winch is heard")
	assert_true(await _until(func() -> bool: return ending._shot == FAR_SHOT and _darkness() < 1.0))
	assert_eq(hnat.global_position, place)


## After the truth it goes on falling from shot to shot while she looks at it, and ends at the working level.
func test_after_the_truth_the_water_falls_after_the_shot_of_the_hall() -> void:
	await _add_level(TRUTH)
	QuestState.end_level()
	for shot: int in [1, 2] as Array[int]:
		assert_true(await _until(func() -> bool: return ending._shot == shot))
		assert_eq(_darkness(), 1.0)
		var before_m: float = WaterSystem.get_height()
		assert_almost_eq(before_m, Ending.FALLS_FROM_M[shot - 1], JUMP_M)
		await get_tree().physics_frame
		while ending._shot == shot and not ending.get_part() in [Ending.Part.LEAVING, Ending.Part.OVER]:
			var now_m: float = WaterSystem.get_height()
			assert_true(now_m < before_m or now_m == WaterSystem.level_of(WORKING), "it falls at %.1f s" % ending._time_s)
			assert_almost_eq((level.get_node("WaterSurface") as Node3D).global_position.y, now_m, 0.0001)
			before_m = now_m
			await get_tree().physics_frame


# The outlet


## Where the water has gone: it runs through the arch in the side wall into the drain. The opening is seen in the whole
## shot, in windows of every shape, and its crown until the camera is near. At first it is nearly under water, and
## then it opens more and more.
func test_after_the_truth_the_water_is_seen_running_into_the_outlet(are_longer: bool = use_parameters([false, true])) -> void:
	_let_her_speak(are_longer)
	await _add_level(TRUTH)
	await _go_to_the_outlet()
	var open_m: PackedFloat32Array = []
	while _is_outlet_shown():
		var named: String = "%.1f s" % ending._time_s
		var water_m: float = WaterSystem.get_height()
		open_m.append(OUTLET_TOP_Y - water_m)
		assert_gt(water_m, 0.3, "%s: the footbridge is still under water" % named)
		# Just before the face of the wall.
		var points: PackedVector3Array = [
			Vector3(OUTLET_WALL_X + 0.1, water_m, OUTLET_Z), Vector3(OUTLET_WALL_X + 0.1, water_m + 0.2, OUTLET_Z)]
		if ending._time_s < ending._way_s * 0.7:
			points.append(Vector3(OUTLET_WALL_X + 0.1, OUTLET_TOP_Y - 0.1, OUTLET_Z))
		assert_eq(_seen(points).size(), points.size(), "%s: nothing hides it" % named)
		for shape: Vector2i in SHAPES:
			ending._look_as_wide_as(Ending.BETWEEN_VIEW_DEG, shape)
			for point: Vector3 in points:
				assert_true(_is_in_picture(point, shape), "%s: %.2v in a window of %s" % [named, point, shape])
		ending._look_as_wide_as(Ending.BETWEEN_VIEW_DEG, SHAPES[0])
		await _wait(0.4)
	assert_gt(open_m.size(), 15)
	assert_between(open_m[0], 0.0 if are_longer else 0.25, 0.6, "metres of the arch over the water at first")
	assert_gt(open_m[-1], 1.0, "and in the end")


## The camera ends close before the bars and looks through them into the drain, which nothing lights.
func test_after_the_truth_the_shot_of_the_outlet_ends_before_the_dark_drain() -> void:
	await _add_level(TRUTH)
	await _go_to_the_outlet()
	assert_true(await _until(func() -> bool: return ending._time_s >= ending._way_s - 1.0))
	var eye: Vector3 = _camera().global_position
	assert_between(eye.x - OUTLET_WALL_X, 0.6, 1.6, "metres before the wall")
	assert_almost_eq(eye.z, OUTLET_Z, OUTLET_HALF_M * 0.5)
	var ahead: Vector3 = -_camera().global_basis.z
	var at_wall: Vector3 = eye + ahead * ((OUTLET_WALL_X - eye.x) / ahead.x)
	assert_almost_eq(at_wall.z, OUTLET_Z, OUTLET_HALF_M * 0.5, "it looks into the opening")
	assert_between(at_wall.y, WaterSystem.get_height(), OUTLET_TOP_Y)
	for lamp: Node in level.find_children("*", "Light3D", true, false):
		var light: Light3D = lamp as Light3D
		if light.is_visible_in_tree() and light != _camera().get_node("Light"):
			assert_gt(light.global_position.distance_to(Vector3(OUTLET_WALL_X - 1.5, 1.0, OUTLET_Z + 0.5)), 2.0, "%s is not in the drain" % light.get_path())


## Not even the guard of the footbridge, who waits in the entrance tunnel during a surge.
func test_after_the_truth_nobody_is_at_the_outlet() -> void:
	await _add_level(TRUTH)
	await _go_to_the_outlet()
	var people: Array[Node3D] = []
	for person: Node in get_tree().get_nodes_in_group(Character.GROUP):
		people.append(person as Node3D)
	for resident: Resident in (level.get_node("CrowdDirector") as CrowdDirector).get_residents():
		people.append(resident.figure)
	assert_gt(people.size(), 30)
	while _is_outlet_shown():
		for person: Node3D in people:
			if person.is_visible_in_tree():
				var chest: Vector3 = person.global_position + Vector3.UP * 1.3
				assert_true(_seen([chest]).is_empty(), "%s at %.1f s" % [person.name, ending._time_s])
		await _wait(0.5)


# The camera


## The camera moves slowly, without jolts, and never comes near anything. It stays clearly above the water, which
## stands high in the hall, and in the sluice hall after the silence, and falls in the other shots after the truth: no
## part of the picture dips into the waves, whatever shape the window has.
func test_the_camera_goes_softly_through_free_space(choice: StringName = use_parameters(CHOICES)) -> void:
	await _add_level(choice)
	ending._choice = choice
	var ways: Array[Array] = [Ending.HALL_WAYS[choice]]
	ways.append_array(Ending.BETWEEN_WAYS[choice])
	ways.append(Ending.WALL_WAYS[choice])
	WaterSystem.set_physics_process(false)
	for index: int in ways.size():
		var named: String = "shot %d after %s" % [index, choice]
		ending._shot = index
		if choice == TRUTH and index > 0:
			WaterSystem.let_fall_from(Ending.FALLS_FROM_M[index - 1])
		else:
			WaterSystem.set_state_immediately(SURGE if index == 0 else WORKING)
		_find_solids()
		var way_s: float = Ending.WALL_MOVES_S if index == ways.size() - 1 else ending._get_length(0.0)
		ending._take(ways[index], way_s, 90.0, 0.0)
		var before: Transform3D = _camera().global_transform
		var length_m: float = 0.0
		var speed: float = 0.0
		var fastest: float = 0.0
		var hardest: float = 0.0
		var fastest_turn: float = 0.0
		var nearest_m: float = INF
		var lowest_m: float = INF
		for tick: int in range(1, ceili(way_s / STEP_S) + 30):
			ending._place_camera(tick * STEP_S)
			WaterSystem.advance(STEP_S)
			var now: Transform3D = _camera().global_transform
			var way_m: float = before.origin.distance_to(now.origin)
			length_m += way_m
			fastest = maxf(fastest, way_m / STEP_S)
			hardest = maxf(hardest, absf(way_m / STEP_S - speed) / STEP_S)
			fastest_turn = maxf(fastest_turn, before.basis.get_rotation_quaternion().angle_to(now.basis.get_rotation_quaternion()) / STEP_S)
			speed = way_m / STEP_S
			before = now
			if tick % 15 == 1:
				nearest_m = minf(nearest_m, _way_to_anything(now.origin, 0.6))
				lowest_m = minf(lowest_m, _height_over_water())
		assert_between(length_m, 1.0, 6.0, named)
		assert_lt(fastest, 1.2, "%s: metres per second" % named)
		assert_lt(hardest, 0.5, "%s: change of the speed" % named)
		assert_lt(rad_to_deg(fastest_turn), 20.0, "%s: degrees per second" % named)
		assert_almost_eq(speed, 0.0, 0.001, "%s: it stands in the end" % named)
		assert_gt(nearest_m, 0.2, "%s: metres to the nearest thing" % named)
		assert_gt(lowest_m, 0.15, "%s: metres from the water to the lowest part of the camera" % named)


# Hnat, Ostap and his hat


## Of whom she speaks can be known by figure and clothes: near enough, and with nothing before
## head and chest, at three moments of his life and of that of the residents. He does by turns what his
## "rest" says, and turns round for it. After the truth she speaks of nobody.
func test_hnat_is_seen_while_she_speaks_of_him(when: Array = use_parameters([[0, 30.0], [1, 200.0], [2, 400.0]])) -> void:
	await _add_level(SILENCE)
	(level.get_node("CrowdDirector") as CrowdDirector).set_time_s(when[1] as float)
	for character: Node in get_tree().get_nodes_in_group(Character.GROUP):
		(character as Character)._rest = when[0]
	var line: Array[StringName] = [&""]
	var note: Callable = func(id: StringName) -> void: line[0] = id
	VoicePlayer.line_began.connect(note)
	QuestState.end_level()
	assert_true(await _until(func() -> bool: return ending.get_part() == Ending.Part.HALL))
	_find_solids()
	var looks: Dictionary[StringName, int] = {}
	var largest: Dictionary[StringName, float] = {}
	var hidden_looks: Dictionary[StringName, int] = {}
	var covered_looks: Dictionary[StringName, int] = {}
	while ending.get_part() != Ending.Part.WALL:
		await _wait(0.3)
		if not SPOKEN_OF.has(line[0]) or not VoicePlayer.is_talking() or _darkness() > 0.5:
			continue
		var person: Character = level.get_node("Characters/" + SPOKEN_OF[line[0]])
		var named: String = "%s in \"%s\"" % [person.name, line[0]]
		looks[line[0]] = looks.get(line[0], 0) + 1
		var height: float = _height_in_picture(person)
		largest[line[0]] = maxf(largest.get(line[0], 0.0), height)
		assert_gt(height, 0.15, named)
		var body: PackedVector3Array = _body_of(person)
		var seen: PackedVector3Array = _seen(body)
		for upper: Vector3 in body.slice(-2):
			assert_has(seen, upper, "%s: head and chest at %.1f s" % [named, ending._time_s])
		if seen.size() < body.size() - 1:
			covered_looks[line[0]] = covered_looks.get(line[0], 0) + 1
		if _is_behind_somebody(person):
			hidden_looks[line[0]] = hidden_looks.get(line[0], 0) + 1
	VoicePlayer.line_began.disconnect(note)
	for id: StringName in SPOKEN_OF:
		assert_gt(looks.get(id, 0), 8, id)
		assert_gt(largest.get(id, 0.0), 0.25, "%s, as a share of the height of the picture" % SPOKEN_OF[id])
		assert_lte(covered_looks.get(id, 0), 1, "something passes the legs of %s once" % SPOKEN_OF[id])
		assert_lt(float(hidden_looks.get(id, 0)), looks.get(id, 0) * 0.3, "people pass before %s" % SPOKEN_OF[id])


## After the silence there are two pictures of him: first small, with the quay around him, and then so near that one
## sees his face and the lantern at his belt, whatever he does by turns and in windows of every shape.
func test_after_the_silence_hnat_is_seen_from_afar_and_then_his_face(rest: int = use_parameters([0, 1, 2])) -> void:
	await _add_level(SILENCE)
	var hnat: Hnat = level.get_node("Characters/Hnat")
	QuestState.end_level()
	assert_true(await _until(func() -> bool: return ending._shot == HAT_SHOT))
	var heights: Dictionary[int, Vector2] = {FAR_SHOT: Vector2(INF, 0.0), NEAR_SHOT: Vector2(INF, 0.0)}
	var least_turned: float = INF
	var energy: Dictionary[int, float] = {}
	while ending.get_part() == Ending.Part.BETWEEN:
		hnat._rest = rest
		await _wait(0.3)
		if ending._shot == HAT_SHOT or ending.get_part() != Ending.Part.BETWEEN or _darkness() > 0.2:
			continue
		var height: float = _height_in_picture(hnat)
		heights[ending._shot] = Vector2(minf(heights[ending._shot].x, height), maxf(heights[ending._shot].y, height))
		energy[ending._shot] = _camera().get_node("Light").light_energy
		if ending._shot == FAR_SHOT:
			continue
		var face: Vector3 = hnat.global_position + Vector3.UP * FigureModel.HEIGHTS_M[hnat.build] * 0.92
		var lantern: Vector3 = (hnat.get_node("Figure/Lantern") as Node3D).global_position
		for shape: Vector2i in SHAPES:
			ending._look_as_wide_as(Ending.BETWEEN_VIEWS_DEG[SILENCE][NEAR_SHOT - 1], shape)
			assert_true(_is_in_picture(face, shape), "his face at %.1f s in a window of %s" % [ending._time_s, shape])
			assert_true(_is_in_picture(lantern, shape), "the lantern at %.1f s in a window of %s" % [ending._time_s, shape])
		ending._look_as_wide_as(Ending.BETWEEN_VIEWS_DEG[SILENCE][NEAR_SHOT - 1], SHAPES[0])
		var ahead: Vector3 = Vector3(-sin(hnat._heading), 0.0, -cos(hnat._heading))
		var turned: float = rad_to_deg(ahead.angle_to((_camera().global_position - face).slide(Vector3.UP)))
		assert_lt(turned, 110.0, "one never sees his back")
		least_turned = minf(least_turned, turned)
	assert_between(heights[FAR_SHOT].x, 0.2, 0.3, "small, as a share of the height of the picture")
	assert_lt(heights[FAR_SHOT].y, 0.5)
	assert_gt(heights[NEAR_SHOT].x, 1.0, "larger than the picture")
	assert_lt(least_turned, 75.0, "his face is turned to the camera, in degrees")
	assert_gt(energy[FAR_SHOT], energy[NEAR_SHOT], "the light has farther to go to his black coat")


## After the silence there is no Ostap any more, and no hut. The camera looks at the place where it stood: the
## water stands high there, and his hat floats on it.
func test_after_the_silence_his_hat_floats_where_his_hut_stood() -> void:
	await _add_level(SILENCE)
	var left: LeftBehind = ending.get_node("LeftBehind")
	var hat: Node3D = left.get_node("Floating/Hat")
	var hut: KeeperHut = level.get_node("SluiceHall/Props/KeeperHut")
	assert_false(left.is_visible_in_tree(), "not before its shot")
	await _go_to_the_hat()
	assert_true(left.is_visible_in_tree())
	assert_true(hut.is_broken())
	assert_true((level.get_node("SluiceHall/Model/Building") as Node3D).is_visible_in_tree(), "the hall is drawn")
	for person: Node in get_tree().get_nodes_in_group(Character.GROUP):
		assert_gt((person as Node3D).global_position.distance_to(_camera().global_position), 20.0, person.name)
	for resident: Resident in (level.get_node("CrowdDirector") as CrowdDirector).get_residents():
		assert_gt(resident.figure.global_position.distance_to(_camera().global_position), 20.0, "nobody is there")
	var looks: int = 0
	var smallest: float = INF
	while _is_hat_shown():
		looks += 1
		var named: String = "%.1f s" % ending._time_s
		var water_y: float = WaterSystem.get_height_at(hat.global_position)
		assert_eq(water_y, BALANCE.sluice_flood_full_m)
		assert_between(_camera().global_position.y - water_y, 0.6, 2.5, "%s: it looks down on the water" % named)
		assert_between(hat.global_position.y - water_y, 0.05, 0.15, "%s: the hat floats" % named)
		assert_lt((hat.global_position - hut.global_position).slide(Vector3.UP).length(), 2.0, "%s: metres from the hut" % named)
		var ends: PackedVector3Array = _ends_of_the_hat(hat)
		assert_eq(_seen(ends).size(), ends.size(), "%s: nothing covers it" % named)
		for shape: Vector2i in SHAPES:
			for point: Vector3 in ends:
				assert_true(_is_in_picture(point, shape), "%s: in a window of %s" % [named, shape])
		smallest = minf(smallest, ends[0].distance_to(ends[1]) / _width_of_picture_at(hat.global_position))
		await _wait(0.2)
	assert_gte(looks, 15)
	assert_gt(smallest, 0.05, "the share of the width of the picture that the hat takes")
	assert_true(await _until(func() -> bool: return ending._shot == FAR_SHOT))
	assert_false(left.is_visible_in_tree(), "only in this shot")


## Whoever has not seen the hut fall understands it all the same: the ends of its rafters stand out of the
## water on the wall, and its boards float before them.
func test_the_rafters_and_the_boards_of_the_hut_are_seen() -> void:
	await _add_level(SILENCE)
	var left: LeftBehind = ending.get_node("LeftBehind")
	var rafters: MeshInstance3D = left.get_node(LeftBehind.RAFTERS)
	var hut: KeeperHut = level.get_node("SluiceHall/Props/KeeperHut")
	await _go_to_the_hat()
	var box: AABB = _box_of(rafters)
	assert_almost_eq(box.position.x, WALL_OF_HUT_X, 0.1, "they are fixed to the wall")
	assert_gt(box.end.y - BALANCE.sluice_flood_full_m, 0.4, "metres above the water")
	assert_lt(absf(box.get_center().z - hut.global_position.z), 1.0, "where the hut stood")
	# The camera comes so near that the outer ones leave the picture.
	var least: int = 5
	while _is_hat_shown():
		var named: String = "%.1f s" % ending._time_s
		for z: float in [box.position.z, box.get_center().z, box.end.z] as Array[float]:
			assert_true(_is_in_picture(Vector3(box.position.x, box.end.y, z), SHAPES[0]), "%s: the rafters at %.1f" % [named, z])
		var boards: PackedVector3Array = []
		for thing: Node3D in left.get_node("Floating").get_children() as Array[Node]:
			if thing.name == &"Hat":
				continue
			var above_m: float = thing.global_position.y - BALANCE.sluice_flood_full_m
			assert_between(above_m, 0.04, 0.12, "%s: %s floats" % [named, thing.name])
			boards.append(thing.global_position)
		assert_eq(boards.size(), KeeperHutRemains.COUNT)
		assert_gte(_seen(boards).size(), least, "%s: boards in the picture" % named)
		least = 3
		await _wait(0.5)


## What floats does not go through the walls, the landing, the rafters or another thing, also in a shot that
## lasts longer because she speaks longer.
func test_what_floats_keeps_apart() -> void:
	await _add_level(SILENCE)
	var left: LeftBehind = ending.get_node("LeftBehind")
	await _go_to_the_hat()
	var rafters: MeshInstance3D = left.get_node(LeftBehind.RAFTERS)
	_solids.append(rafters)
	_bounds.append(_box_of(rafters))
	left.set_process(false)
	var things: Array[Node] = left.get_node("Floating").get_children()
	for passed_s: float in [0.0, 4.0, 9.0, 14.0, 19.0] as Array[float]:
		left._passed_s = passed_s
		left._float()
		var outlines: Array[PackedVector2Array] = []
		for thing: Node3D in things as Array[Node]:
			var outline: PackedVector2Array = _outline_of(thing)
			var named: String = "%s after %.0f s" % [thing.name, passed_s]
			for index: int in outline.size() - 1:
				var from: Vector3 = Vector3(outline[index].x, thing.global_position.y, outline[index].y)
				var to: Vector3 = Vector3(outline[index + 1].x, thing.global_position.y, outline[index + 1].y)
				if from.distance_to(to) > 0.001:
					assert_eq(_way_to_solid(from, from.direction_to(to), from.distance_to(to)), INF, "%s goes through something" % named)
			for other: int in outlines.size():
				assert_eq(Geometry2D.intersect_polygons(outline, outlines[other]).size(), 0, "%s goes through %s" % [named, things[other].name])
			outlines.append(outline)


## Whoever knows him knows the hat again: it has the colour of his clothes, as on his head, only darker and greyer,
## because it is wet. It is dull like felt, and the light falls on the water around it. That comes from the
## lantern at the dam, the only one there that still burns.
func test_the_hat_on_the_water_is_the_one_from_his_head() -> void:
	await _add_level(SILENCE)
	var hat: Node3D = ending.get_node("LeftBehind/Floating/Hat")
	var glow: SpotLight3D = ending.get_node("LeftBehind/Glow")
	assert_false(glow.is_visible_in_tree(), "only in its shot")
	var view: MeshInstance3D = hat.find_children("*", "MeshInstance3D", true, false)[0]
	var felt: ShaderMaterial = view.get_active_material(0)
	assert_gte(felt.get_shader_parameter(&"roughness_low") as float, 0.7, "without a highlight")
	assert_lte(felt.get_shader_parameter(&"specular") as float, 0.35)
	var cloth: Color = (felt.get_shader_parameter(&"color") as Color).srgb_to_linear()
	var colors: PackedColorArray = view.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]
	var sum: Color = Color.BLACK
	for color: Color in colors:
		sum += color * cloth
	var wet: Color = sum / colors.size()
	var clothes: Color = FigureModel.CLOTHES["Ostap"].srgb_to_linear()
	assert_almost_eq(wet.h, clothes.h, 0.03, "the colour of his clothes")
	assert_lt(wet.s, clothes.s, "but greyer")
	assert_between(wet.get_luminance() / clothes.get_luminance(), 0.1, 0.4, "and darker")
	await _go_to_the_hat()
	assert_true(glow.is_visible_in_tree())
	var lantern: Node3D = level.get_node("SluiceHall/Props/Lanterns/OfDam")
	assert_true((lantern.get_node("LanternPanes") as Node3D).is_visible_in_tree(), "the lantern at the dam burns")
	assert_gt(lantern.global_position.y, BALANCE.sluice_flood_full_m, "above the water")
	assert_lt((glow.global_position - lantern.global_position).slide(Vector3.UP).length(), 1.5, "the light comes from there")
	while _is_hat_shown():
		var way: Vector3 = glow.global_position.direction_to(hat.global_position)
		assert_lt(rad_to_deg(way.angle_to(-glow.global_basis.z)), glow.spot_angle * 0.4, "it shines on the hat")
		await _wait(0.4)


## The feelers live in the water of the sluice hall. They stay until the picture is dark.
func test_no_enemy_is_in_the_shots(choice: StringName = use_parameters(CHOICES)) -> void:
	await _add_level(choice, true)
	var enemies: Array[Node] = get_tree().get_nodes_in_group(Enemy.GROUP)
	var seen: Array[Node] = enemies.filter(func(enemy: Node) -> bool: return (enemy as Node3D).is_visible_in_tree())
	assert_gt(seen.size(), 3)
	QuestState.end_level()
	while _darkness() < 0.95:
		for enemy: Node in seen:
			assert_true((enemy as Node3D).is_visible_in_tree(), "%s does not vanish before the eyes" % enemy.name)
		await get_tree().physics_frame
	assert_true(await _until(func() -> bool: return ending.get_part() == Ending.Part.HALL))
	while ending.get_part() != Ending.Part.WALL:
		for enemy: Node in enemies:
			assert_false((enemy as Node3D).is_visible_in_tree(), "%s in shot %d" % [enemy.name, ending._shot])
		await _wait(0.5)


func test_after_the_truth_nothing_of_him_floats_anywhere() -> void:
	await _add_level(TRUTH)
	QuestState.end_level()
	while ending.get_part() != Ending.Part.WALL:
		assert_false((ending.get_node("LeftBehind") as Node3D).is_visible_in_tree())
		await _wait(1.0)


# Helpers


func _add_ending() -> void:
	ending = add_child_autofree(ENDING.instantiate())
	ending.open_credits = func(_tree: SceneTree) -> void: _opened += 1


## The level as a saved game after the choice goes on in it, usually without enemies, and without a
## player: everything that the choice has changed is as it is then.
func _add_level(choice: StringName, has_enemies: bool = false) -> void:
	level = add_child_autofree(LEVEL.instantiate())
	if not has_enemies:
		for enemy: Node in get_tree().get_nodes_in_group(Enemy.GROUP):
			enemy.free()
	ending = level.get_node("Ending")
	ending.open_credits = func(_tree: SceneTree) -> void: _opened += 1
	var save: SaveGame = SaveGame.new()
	save.stage = QuestState.LAST_STAGE
	save.water = SURGE
	save.choice = choice
	save.facts_known = [QuestState.CHOICE_FACTS[choice]]
	QuestState._to_load = save
	QuestState.start_level(Transform3D.IDENTITY)
	assert_eq(QuestState.get_choice(), choice)
	await _wait(0.2)


## He has pulled her out of the water, as before every end after the silence, and the cone from his lantern is out.
func _let_hnat_take_her() -> void:
	var rescue: Rescue = level.get_node("Rescue")
	rescue.saw_her.emit()
	rescue.took_her.emit(Rescue.How.IN_THE_DARK, Transform3D.IDENTITY)
	await _wait((level.get_node("Characters/Hnat") as Hnat).settles_s + 0.5)


## The one spot light that the water shows, or null.
func _light_on_water() -> SpotLight3D:
	return level.get_node("WaterSurface")._find_spot()


## The light of all lamps of the hall together.
func _light_of_lamps() -> float:
	var sum: float = 0.0
	for lamp: Node in get_tree().get_nodes_in_group(LightGrid.WHEEL_GROUP):
		sum += (lamp as OmniLight3D).light_energy * (lamp as OmniLight3D).light_color.srgb_to_linear().r
	return sum


## Lets the end go by up to the moment at which the last shot closes, and notes each shot.
func _watch_shots(choice: StringName) -> Array[Shot]:
	var shots: Array[Shot] = []
	var note: Callable = func(id: StringName) -> void:
		shots[-1].told.append(id)
		_look_at_subtitle(id)
	QuestState.level_ended.emit(choice)
	await get_tree().physics_frame
	# As a character does who was still talking.
	VoicePlayer.break_off()
	VoicePlayer.line_began.connect(note)
	assert_true(await _until(func() -> bool: return ending.get_part() != Ending.Part.GOING_DARK))
	var eye: Vector3 = Vector3.INF
	var darkness: float = 1.0
	var still_s: float = 0.0
	while ending.get_part() in SHOTS[choice] and (shots.is_empty() or shots[-1].lasted_s < PATIENCE_S):
		var moved_m: float = _camera().global_position.distance_to(eye)
		if moved_m > CUT_M:
			shots.append(Shot.new())
			shots[-1].part = ending.get_part()
			still_s = 0.0
			if VoicePlayer.is_talking():
				shots[-1].problems.append("it begins in the middle of her words")
			if darkness < 0.9 or _darkness() < 1.0:
				shots[-1].problems.append("the cut before it is not in the dark")
		var shot: Shot = shots[-1]
		if VoicePlayer.is_talking() and _darkness() > darkness and shot.problems.is_empty():
			shot.problems.append("it closes while she speaks, after %.1f s" % shot.lasted_s)
		shot.lasted_s += STEP_S
		shot.brightest = maxf(shot.brightest, 1.0 - _darkness())
		# The camera moves only once in some steps.
		still_s = 0.0 if moved_m > 0.001 else still_s + STEP_S
		shot.stood_still_s = maxf(shot.stood_still_s, still_s)
		eye = _camera().global_position
		darkness = _darkness()
		await get_tree().physics_frame
	assert_eq(ending.get_part(), Ending.Part.LEAVING)
	assert_false(VoicePlayer.is_talking(), "nothing is cut off")
	VoicePlayer.line_began.disconnect(note)
	return shots


## The first part of the text can be read while the line is heard, with the name of the speaker.
func _look_at_subtitle(id: StringName) -> void:
	var subtitle: Control = VoicePlayer.find_child("Subtitle", true, false)
	assert_true(subtitle.is_visible_in_tree(), id)
	assert_string_contains((subtitle.find_child("Name", true, false) as Label).text, Lines.name_for(&"myroslava"))
	var second: Label = subtitle.find_child("Second", true, false)
	var text: String = (subtitle.find_child("Text", true, false) as Label).text
	if second.visible:
		text += " " + second.text
	assert_true(Lines.find(id).text.begins_with(text), "\"%s\" for %s" % [text, id])


## What the recordings take.
func _length_of_words(choice: StringName) -> float:
	var words_s: float = 0.0
	for lines: Array in WORDS[choice]:
		for id: StringName in lines:
			words_s += (load(Lines.find(id).audio) as AudioStream).get_length()
	return words_s


## To the moment at the wall at which everything has been drawn.
func _go_to_the_words() -> void:
	QuestState.end_level()
	assert_true(await _until(func() -> bool: return _share_of(_date_mark()) == 1.0 and VoicePlayer.is_talking()))
	_find_solids()


## To the moment at which the shot with the hat has opened.
func _go_to_the_hat() -> void:
	QuestState.end_level()
	assert_true(await _until(_is_hat_shown))
	_find_solids()


func _is_hat_shown() -> bool:
	return ending._shot == HAT_SHOT and _darkness() < 0.2


## To the moment at which the shot of the outlet has opened.
func _go_to_the_outlet() -> void:
	QuestState.end_level()
	assert_true(await _until(_is_outlet_shown))
	_find_solids()


## With the Ukrainian recordings, or in English with longer ones.
func _let_her_speak(are_longer: bool) -> void:
	if are_longer:
		_voices = LongerVoices.new()
		for lines: Array in WORDS[TRUTH]:
			_voices.begin(Array(lines, TYPE_STRING_NAME, &"", null))


func _is_outlet_shown() -> bool:
	return ending._choice == TRUTH and ending._shot == OUTLET_SHOT and _darkness() < 0.2


## Calls "look" about three times in a second while the hall can be seen well.
func _watch_hall(look: Callable) -> void:
	QuestState.end_level()
	assert_true(await _until(func() -> bool: return ending.get_part() == Ending.Part.HALL and _darkness() < 0.1))
	_find_solids()
	while ending.get_part() == Ending.Part.HALL and _darkness() < 0.1:
		look.call()
		await _wait(0.35)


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


## Only the place of the key counts, as with a Ukrainian layout.
func _send(key: Key, pressed: bool) -> void:
	if pressed:
		_held.append(key)
	else:
		_held.erase(key)
	var event: InputEventKey = InputEventKey.new()
	event.physical_keycode = key
	event.pressed = pressed
	Input.parse_input_event(event)
	Input.flush_buffered_events()


func _add_line(id: StringName, text: String) -> void:
	var line: Lines.Line = Lines.Line.new()
	line.id = id
	line.speaker = &"myroslava"
	line.text = text
	Lines._lines[id] = line


func _make_sound(seconds: float) -> AudioStreamWAV:
	var sound: AudioStreamWAV = AudioStreamWAV.new()
	sound.mix_rate = 8000
	sound.data = PackedByteArray()
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(roundi(seconds * 8000))
	sound.data = bytes
	return sound


func _describe_buses() -> Array:
	var buses: Array = []
	for bus: int in AudioServer.bus_count:
		var effects: Array[bool] = []
		for effect: int in AudioServer.get_bus_effect_count(bus):
			effects.append(AudioServer.is_bus_effect_enabled(bus, effect))
		buses.append([AudioServer.get_bus_name(bus), AudioServer.get_bus_volume_db(bus), AudioServer.is_bus_mute(bus), effects])
	return buses


func _camera() -> Camera3D:
	return ending.get_node("Camera")


func _darkness() -> float:
	return (ending.get_node("Screen/Dark") as ColorRect).color.a


func _hint() -> Label:
	return ending.get_node("Screen/Hint")


func _line_mark() -> DrawnMark:
	return ending.get_node("NewWaterLine/Line")


func _date_mark() -> DrawnMark:
	return ending.get_node("NewWaterLine/Date")


## How much of a mark is in its mesh, from 0 to 1.
func _share_of(mark: DrawnMark) -> float:
	if mark.mesh == null or mark.mesh.get_surface_count() == 0:
		return 0.0
	return float(mark.mesh.get_faces().size()) / mark._points.size()


## A mark as somebody who faces the wall reads it, in squares of which so many rows make its height:
## "#" where there is paint in the middle of the square.
func _picture_of(mark: DrawnMark, rows: int) -> Array[String]:
	var box: AABB = mark.get_aabb()
	var square_m: float = box.size.y / rows
	var corners: PackedVector2Array = []
	for corner: Vector3 in mark.mesh.get_faces():
		var at: Vector3 = corner - box.position
		corners.append(Vector2(at.x, box.size.y - at.y) / square_m)
	var picture: Array[String] = []
	for row: int in rows:
		var squares: String = ""
		for column: int in ceili(box.size.x / square_m):
			var middle: Vector2 = Vector2(column + 0.5, row + 0.5)
			var is_painted: bool = false
			for index: int in range(0, corners.size(), 3):
				is_painted = is_painted or Geometry2D.point_is_inside_triangle(
						middle, corners[index], corners[index + 1], corners[index + 2])
			squares += "#" if is_painted else "."
		picture.append(squares)
	return picture


func _box_of(view: MeshInstance3D) -> AABB:
	return view.global_transform * view.get_aabb()


## The letters above the highest old mark: "НАЙВИЩА ВОДА" on the left and the date on the right,
## by the vertices of the mesh that holds all old marks.
func _glyphs_of(highest: AABB, others: AABB) -> Array[Rect2]:
	var middle: float = highest.get_center().z
	var left: Rect2 = Rect2()
	var right: Rect2 = Rect2()
	var view: MeshInstance3D = level.find_child("MarksWall", true, false)
	for corner: Vector3 in view.mesh.get_faces():
		var point: Vector3 = view.global_transform * corner
		if point.y < highest.end.y:
			continue
		var at: Vector2 = Vector2(point.z, point.y)
		if point.z < middle + 0.2:
			left = left.expand(at) if left.has_area() else Rect2(at, Vector2.ONE * 0.001)
		else:
			right = right.expand(at) if right.has_area() else Rect2(at, Vector2.ONE * 0.001)
	assert_true(left.has_area() and right.has_area() and right.end.x < others.end.z + 0.01)
	return [left, right]


func _overlap_on_wall(box: AABB, letters: Array[Rect2]) -> bool:
	var own: Rect2 = Rect2(box.position.z, box.position.y, box.size.z, box.size.y)
	return letters.any(func(letter: Rect2) -> bool: return letter.intersects(own))


## Where people stand on a floor, by data/crowd.json, at the height of a chest.
func _places_of(floor_name: String) -> PackedVector3Array:
	var floors: Dictionary[String, float] = {
		"quay": HallLayout.section("hall")["quay_y"], "tier_1": HallLayout.section("tiers")["deck_y"][0],
		"tier_2": HallLayout.section("tiers")["deck_y"][1]}
	var places: Dictionary = (JSON.parse_string(FileAccess.get_file_as_string("res://data/crowd.json")) as Dictionary)["places"]
	var points: PackedVector3Array = []
	for place: Dictionary in places.values():
		if place["on"] == floor_name and place["do"] != "sleep":
			points.append(Vector3(float(place["at"][0]), floors[floor_name] + 1.2, float(place["at"][1])))
	return points


# What can be seen


## The things that stand still: everything in the level but people, effects and the new marks.
func _find_solids() -> void:
	_solids.clear()
	_bounds.clear()
	for root: String in ["GuardFootbridge", "MainHall", "LightGrid", "SluiceHall"]:
		for view: MeshInstance3D in level.get_node(root).find_children("*", "MeshInstance3D", true, false):
			if view.is_visible_in_tree() and view.mesh != null:
				_solids.append(view)
				_bounds.append(_box_of(view))


## The metres from a point to the first mesh in this direction, or INF.
func _way_to_solid(from: Vector3, direction: Vector3, most_m: float) -> float:
	var to: Vector3 = from + direction * most_m
	var nearest: float = INF
	for index: int in _solids.size():
		if not _bounds[index].grow(0.01).intersects_segment(from, to):
			continue
		var view: MeshInstance3D = _solids[index]
		if not _shapes.has(view.mesh):
			_shapes[view.mesh] = view.mesh.generate_triangle_mesh()
		var into: Transform3D = view.global_transform.affine_inverse()
		var hit: Dictionary = _shapes[view.mesh].intersect_segment(into * from, into * to)
		if not hit.is_empty():
			nearest = minf(nearest, from.distance_to(view.global_transform * (hit["position"] as Vector3)))
	return nearest


## The same in all directions: 26 of them.
func _way_to_anything(from: Vector3, most_m: float) -> float:
	var nearest: float = most_m
	for x: int in [-1, 0, 1]:
		for y: int in [-1, 0, 1]:
			for z: int in [-1, 0, 1]:
				if Vector3i(x, y, z) != Vector3i.ZERO:
					nearest = minf(nearest, _way_to_solid(from, Vector3(x, y, z).normalized(), most_m))
	return nearest


## How high the camera is above the still water where it is: the lowest corner of what it begins to see just before
## it, in a window of the most unfavourable shape.
func _height_over_water() -> float:
	var lowest: float = INF
	var view_deg: float = Ending.HALL_VIEW_DEG if ending._shot == 0 else Ending.BETWEEN_VIEW_DEG
	for shape: Vector2i in SHAPES:
		ending._look_as_wide_as(view_deg, shape)
		var is_as_wide: bool = _camera().keep_aspect == Camera3D.KEEP_WIDTH
		var half: float = _camera().near * tan(deg_to_rad(_camera().fov) * 0.5)
		var side: Vector2 = Vector2(half, half * shape.y / shape.x) if is_as_wide else Vector2(half * shape.x / shape.y, half)
		for corner: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1), Vector2(1, 1)]:
			var place: Vector3 = _camera().global_transform * Vector3(corner.x * side.x, corner.y * side.y, -_camera().near)
			lowest = minf(lowest, place.y - WaterSystem.get_height_at(place))
	return lowest


## The points that are in the picture of the camera with nothing before them. What lies on a point
## itself does not hide it.
func _seen(points: PackedVector3Array) -> PackedVector3Array:
	var eye: Vector3 = _camera().global_position
	var seen: PackedVector3Array = []
	for point: Vector3 in points:
		var way: Vector3 = point - eye
		if _is_in_picture(point, SHAPES[0]) and _way_to_solid(eye, way.normalized(), way.length() - 0.1) == INF:
			seen.append(point)
	return seen


## The ends of the brim of a hat, from side to side of the picture, and the top of its crown.
func _ends_of_the_hat(hat: Node3D) -> PackedVector3Array:
	var view: MeshInstance3D = hat.find_children("*", "MeshInstance3D", true, false)[0]
	var aside: Vector3 = _camera().global_basis.x
	var left: Vector3 = hat.global_position
	var right: Vector3 = hat.global_position
	var top: Vector3 = hat.global_position
	for corner: Vector3 in view.mesh.get_faces():
		var point: Vector3 = view.global_transform * corner
		left = point if point.dot(aside) < left.dot(aside) else left
		right = point if point.dot(aside) > right.dot(aside) else right
		top = point if point.y > top.y else top
	return [left, right, top]


## What a floating thing covers of the water, seen from above. The last point is the first one again.
func _outline_of(thing: Node3D) -> PackedVector2Array:
	var points: PackedVector2Array = []
	for view: MeshInstance3D in thing.find_children("*", "MeshInstance3D", true, false):
		for corner: Vector3 in view.mesh.get_faces():
			var point: Vector3 = view.global_transform * corner
			points.append(Vector2(point.x, point.z))
	return Geometry2D.convex_hull(points)


## How many metres the picture is wide at the distance of a place, in a window of the usual shape.
func _width_of_picture_at(place: Vector3) -> float:
	var away_m: float = -(_camera().global_transform.affine_inverse() * place).z
	return 2.0 * away_m * tan(deg_to_rad(Ending.BETWEEN_VIEW_DEG) * 0.5)


## Places of a body from the shins to the face.
func _body_of(person: Character) -> PackedVector3Array:
	var points: PackedVector3Array = []
	for share: float in [0.3, 0.5, 0.7, 0.92] as Array[float]:
		points.append(person.global_position + Vector3.UP * FigureModel.HEIGHTS_M[person.build] * share)
	return points


## The height of a person, as a share of the height of the picture.
func _height_in_picture(person: Character) -> float:
	var middle: Vector3 = person.global_position + Vector3.UP * FigureModel.HEIGHTS_M[person.build] * 0.5
	var away_m: float = -(_camera().global_transform.affine_inverse() * middle).z
	return FigureModel.HEIGHTS_M[person.build] / (2.0 * away_m * tan(deg_to_rad(_camera().fov) * 0.5) / Ending.USUAL_SHAPE)


## Whether a resident or another character stands between the camera and the upper body.
func _is_behind_somebody(person: Character) -> bool:
	var chest: Vector3 = person.global_position + Vector3.UP * FigureModel.HEIGHTS_M[person.build] * 0.75
	var others: PackedVector3Array = []
	for resident: Resident in (level.get_node("CrowdDirector") as CrowdDirector).get_residents():
		if not resident.is_hidden:
			others.append(resident.figure.global_position)
	for other: Node in get_tree().get_nodes_in_group(Character.GROUP):
		if other != person:
			others.append((other as Character).global_position)
	for feet: Vector3 in others:
		var nearest: PackedVector3Array = Geometry3D.get_closest_points_between_segments(
				_camera().global_position, chest, feet + Vector3.UP * 0.3, feet + Vector3.UP * 1.5)
		if nearest[0].distance_to(nearest[1]) < HALF_WIDTH_M:
			return true
	return false


## How far down in the picture of a window of the usual shape a point is: 0 at the upper edge, 1 at the lower one.
func _row_of(point: Vector3) -> float:
	var local: Vector3 = _camera().global_transform.affine_inverse() * point
	var half: float = tan(deg_to_rad(_camera().fov) * 0.5) / Ending.USUAL_SHAPE
	return 0.5 + 0.5 * (local.y / local.z) / half


## Whether the camera of the ending would show this point in a window of this shape, at least 2 %
## away from its edges.
func _is_in_picture(point: Vector3, shape: Vector2i) -> bool:
	var camera: Camera3D = _camera()
	var tall: Projection = Projection.create_perspective(
			camera.fov, float(shape.x) / shape.y, camera.near, camera.far, camera.keep_aspect == Camera3D.KEEP_WIDTH)
	var at: Vector4 = tall * Vector4(0.0, 0.0, 0.0, 1.0)
	var local: Vector3 = camera.global_transform.affine_inverse() * point
	at = tall * Vector4(local.x, local.y, local.z, 1.0)
	return at.w > 0.0 and absf(at.x / at.w) < 0.96 and absf(at.y / at.w) < 0.96
