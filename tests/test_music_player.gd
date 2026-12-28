extends GutTest
## Which music plays where, how one piece gives way to another, and that it steps back before
## everything that the player has to hear. The time passes in steps that the test makes, so it does
## not depend on a sound card. What the pieces sound like is measured by tools/make_music.sh --check.
##
## The recordings are not in the public repository, see audio/music/README.md. Without them silence
## stands in for every piece, and only the tests that ask for the recordings themselves are left out.

const MusicPlayerScript: GDScript = preload("res://autoload/music_player.gd")
const Start: GDScript = preload("res://level/start.gd")
const PIECES: MusicPieces = preload("res://audio/music/pieces.tres")
const LEVEL: PackedScene = preload("res://level/dry_ford.tscn")
const FEELER: PackedScene = preload("res://actors/feeler.tscn")
const DROUGHT: WaterSystem.State = WaterSystem.State.DROUGHT
const WORKING: WaterSystem.State = WaterSystem.State.WORKING
const SURGE: WaterSystem.State = WaterSystem.State.SURGE
const TRUTH: StringName = QuestState.TRUTH
const SILENCE: StringName = QuestState.SILENCE
const STEP_S: float = 1.0 / 30.0
## The owner wants music on the whole level: no silence may be longer.
const LONGEST_SILENCE_S: float = 20.0
const MOST_MEGABYTES: float = 25.0
## The song of the menu has two verses, a bridge and three choruses.
const LONGEST_PIECE_S: float = 240.0
## Longer than any piece needs to begin, by the clock.
const PATIENCE_S: float = 10.0

## Stage, choice, whether she is back in the hall, whether the final shot runs, the water, the zone,
## and the pieces of which one plays then.
const MOMENTS: Array[Array] = [
	[1, &"", false, false, WORKING, 1, ["tunnel"]],
	[1, &"", false, false, WORKING, 2, ["station_1", "station_2", "station_3"]],
	[2, &"", false, false, WORKING, 3, ["station_1", "station_2", "station_3"]],
	[2, &"", false, false, WORKING, 4, ["station_1", "station_2", "station_3"]],
	[3, &"", false, false, DROUGHT, 3, ["drought_1", "drought_2"]],
	[3, &"", false, false, DROUGHT, 1, ["tunnel"]],
	[3, &"", false, false, DROUGHT, 5, ["passage"]],
	[4, &"", false, false, DROUGHT, 6, ["sluice"]],
	[4, &"", false, false, WORKING, 7, ["sluice"]],
	# Only with a debug key.
	[4, &"", false, false, SURGE, 6, ["surge"]],
	[5, &"", false, false, SURGE, 6, ["surge"]],
	# The way back over the walkway.
	[5, TRUTH, false, false, SURGE, 7, ["surge"]],
	[5, TRUTH, true, false, SURGE, 3, ["silence"]],
	[5, SILENCE, true, false, SURGE, 3, ["silence"]],
	# The final shots.
	[5, TRUTH, true, true, SURGE, 3, ["silence"]],
	[5, SILENCE, false, true, WORKING, 7, ["silence"]],
]
## Zones and the pieces that belong to them in the drought.
const ZONES_IN_DROUGHT: Dictionary[String, String] = {
	"EntranceTunnel": "tunnel", "MainHall": "drought_1", "BellRoom": "drought_1", "WalledUpPassage": "passage",
	"SluiceHall": "sluice", "UpperWalkway": "sluice",
}


## The player of the game with a scene and a zone that the test chooses.
class Heard:
	extends "res://autoload/music_player.gd"

	var scene: String = App.GAME
	## Below 0: the zones of the level count.
	var zone: int = 3
	## Where it looks for the files. Empty: at the usual place.
	var folder: String = ""
	## A second of silence that goes on for ever for each piece, instead of a recording that is missing.
	## The end of a piece does not depend on it: how long a piece lasts is in pieces.tres.
	var stand_ins: Dictionary[StringName, AudioStream] = {}

	func _get_scene() -> String:
		return scene

	func _find_zone(place: Vector3) -> int:
		return zone if zone >= 0 else super(place)

	func _path_of(piece: StringName) -> String:
		return super(piece) if folder.is_empty() else folder + piece + ".ogg"

	func _ask_for(piece: StringName) -> void:
		if stand_ins.has(piece) and folder.is_empty():
			if not _streams.has(piece):
				_streams[piece] = stand_ins[piece]
		else:
			super(piece)


var _music: Heard
## The tests that ask for the recordings themselves, if these are missing.
var _left_out: PackedStringArray = PackedStringArray()
var _her: Node3D


func after_all() -> void:
	if not _left_out.is_empty():
		gut.p("The recordings are missing, see audio/music/README.md. Left out: %s" % ", ".join(_left_out))


func before_each() -> void:
	_her = Node3D.new()
	_her.add_to_group(MusicPlayerScript.PLAYER_GROUP)
	add_child_autofree(_her)
	_music = Heard.new()
	if not _has_recordings():
		for piece: StringName in PIECES.seconds:
			_music.stand_ins[piece] = _silence()
	add_child_autofree(_music)
	# Only the test lets its time pass.
	_music.set_process(false)
	QuestState._forget()
	WaterSystem.set_state_immediately(WORKING)


func after_each() -> void:
	get_tree().paused = false
	if get_tree().current_scene != null:
		get_tree().unload_current_scene()
		await wait_process_frames(2)
		VoicePlayer.break_off()
		MousePointer.set_caught(false)
	QuestState._forget()
	WaterSystem.set_state_immediately(WORKING)


# The files


func test_every_piece_is_there_and_as_long_as_noted() -> void:
	if _is_left_out():
		return
	var known: PackedStringArray = _known_pieces()
	for piece: String in known:
		assert_true(PIECES.seconds.has(piece), "%s is noted in pieces.tres" % piece)
		var stream: AudioStreamOggVorbis = load(_path_of(piece)) as AudioStreamOggVorbis
		if stream == null:
			fail_test("%s has a file, see audio/music/README.md" % piece)
			continue
		assert_almost_eq(stream.get_length(), PIECES.seconds[piece], 0.05, piece)
		assert_between(stream.get_length(), 60.0, LONGEST_PIECE_S, piece)
	var bytes: int = 0
	for file: String in DirAccess.get_files_at(MusicPlayerScript.FOLDER):
		if file.ends_with(".ogg"):
			assert_true(file.get_basename() in known, "%s is played somewhere" % file)
			bytes += FileAccess.get_file_as_bytes(MusicPlayerScript.FOLDER + file).size()
	assert_between(bytes / 1e6, 1.0, MOST_MEGABYTES, "megabytes of music")


## The table is written by tools/music/, and the names in the script are written by hand.
func test_the_table_and_the_script_know_the_same_pieces() -> void:
	var noted: PackedStringArray = PackedStringArray(PIECES.seconds.keys())
	noted.sort()
	assert_eq(noted, _known_pieces(), "noted in pieces.tres")
	var chosen: PackedStringArray = PackedStringArray()
	for constant: Variant in MusicPlayerScript.get_script_constant_map().values():
		if constant is Array and (constant as Array).get_typed_builtin() == TYPE_STRING_NAME:
			for piece: String in constant:
				# The song stands in the menu and in the credits.
				if not piece in chosen:
					chosen.append(piece)
	chosen.sort()
	assert_eq(chosen, _known_pieces(), "chosen by the script")
	for piece: StringName in PIECES.seconds:
		assert_between(PIECES.seconds[piece], 60.0, LONGEST_PIECE_S, piece)
	assert_eq(PIECES.goes_on_from.keys(), [&"surge"])
	assert_between(PIECES.goes_on_from[&"surge"], 1.0, PIECES.seconds[&"surge"] - 30.0)


## The rests are where a change is looked for, so they lie within the piece, and a piece with
## phrases has some.
func test_the_rests_lie_within_the_pieces() -> void:
	for piece: StringName in PIECES.rests:
		for rest_s: float in PIECES.rests[piece]:
			assert_between(rest_s, 4.0, PIECES.seconds[piece] - 2.0, piece)
	for piece: StringName in [&"menu", &"station_1", &"station_2", &"drought_1"]:
		assert_gt(PIECES.rests[piece].size(), 3, piece)


## The engine jumps from the last moment back to the joint. There is neither a hole nor a click:
## the sound around the jump is as loud as before and changes no faster.
func test_a_piece_without_an_end_goes_on_without_a_click() -> void:
	if _is_left_out():
		return
	assert_eq(PIECES.goes_on_from.keys(), [&"surge"])
	var rate: int = int(AudioServer.get_mix_rate())
	for piece: StringName in PIECES.goes_on_from:
		var stream: AudioStream = _music._prepare(piece, load(_path_of(piece)))
		var playback: AudioStreamPlayback = stream.instantiate_playback()
		playback.start(PIECES.seconds[piece] - 1.0)
		var sound: PackedVector2Array = playback.mix_audio(1.0, rate * 2)
		assert_eq(sound.size(), rate * 2)
		assert_true(playback.is_playing(), "it goes on")
		var usual: float = _steepest(sound, 0, roundi(rate * 0.9))
		assert_lt(_steepest(sound, roundi(rate * 0.95), roundi(rate * 1.05)), usual * 1.3, "no click")
		var before: float = _power(sound, 0, rate)
		for part: int in range(rate * 9 / 10, rate * 11 / 10, rate / 50):
			assert_gt(_power(sound, part, part + rate / 50), before * 0.03, "no hole")


# Which piece


func test_the_piece_follows_the_story_the_water_and_the_zone() -> void:
	for moment: Array in MOMENTS:
		var pieces: Array[StringName] = MusicPlayerScript.pieces_in_level(
				moment[0], moment[1], moment[2], moment[3], moment[4], moment[5])
		assert_eq(PackedStringArray(pieces), PackedStringArray(moment[6]), str(moment))


## With the real zones: the numbers belong to the places that are meant.
func test_the_zones_of_the_level_have_their_pieces() -> void:
	var level: Node3D = LEVEL.instantiate()
	add_child_autofree(level)
	await wait_physics_frames(2)
	WaterSystem.set_state_immediately(DROUGHT)
	_music.zone = -1
	_music._look_around()
	for zone: String in ZONES_IN_DROUGHT:
		_her.global_position = (level.get_node(zone) as Zone).get_entry(DROUGHT)
		_music._look_around()
		assert_has(_music._fitting, StringName(ZONES_IN_DROUGHT[zone]), zone)


func test_the_song_goes_on_from_the_menu_to_the_credits_and_back() -> void:
	_music.scene = App.MENU
	_let_pass(20.0)
	assert_eq(_music.get_piece(), &"song")
	var loudness: float = _loudness()
	for scene: String in [App.CREDITS, App.MENU, App.LOADING]:
		var at_s: float = _music._now.at_s
		_music.scene = scene
		_let_pass(5.0)
		assert_eq(_music.get_piece(), &"song", scene)
		assert_almost_eq(_music._now.at_s, at_s + 5.0, 0.2, "it does not begin again")
		assert_eq(_music._before.piece, &"", "nothing else sounds")
		assert_almost_eq(_loudness(), loudness, 0.1, "as loud as before")


## Whoever opens them while the piece without words sounds still hears the song in the credits.
func test_the_credits_have_the_song_also_after_the_piece_without_words() -> void:
	_music.scene = App.MENU
	_let_pass(2.0)
	_let_pass_until(func() -> bool: return _music.get_piece() == &"menu", PIECES.seconds[&"song"] + 30.0)
	_let_pass(5.0)
	_music.scene = App.CREDITS
	_let_pass(5.0)
	assert_eq(_music.get_piece(), &"song")


func test_the_credits_begin_with_the_song_and_go_on_without_words() -> void:
	_music.scene = App.CREDITS
	_let_pass(2.0)
	assert_eq(_music.get_piece(), &"song")
	_let_pass_until(func() -> bool: return _music.get_piece() == &"", PIECES.seconds[&"song"] + 5.0)
	var pause_s: float = _let_pass_until(func() -> bool: return _music.get_piece() == &"credits", 20.0)
	assert_between(pause_s, _music.shortest_pause_s - 0.1, _music.longest_pause_s + 0.1, "after a pause")


## Whoever leaves the menu open does not hear the song over and over.
func test_the_menu_begins_with_the_song_and_goes_on_without_words() -> void:
	_music.scene = App.MENU
	var order: Array[StringName] = []
	for step: int in ceili(450.0 / 0.1):
		_step(0.1)
		var piece: StringName = _music.get_piece()
		if not piece.is_empty() and (order.is_empty() or order[-1] != piece):
			order.append(piece)
	assert_eq(order, [&"song", &"menu", &"song"] as Array[StringName])


## The tools open the probe scene, and most tests no scene of the app at all.
func test_no_other_scene_has_music() -> void:
	var scenes: Array[String] = ["", "res://tests/other.tscn"]
	for argument: String in ["--probe", "--capture=/tmp/x", "--measure=/tmp/x.json"]:
		scenes.append(Start.scene_for(PackedStringArray([argument])))
	for scene: String in scenes:
		_music.scene = scene
		_let_pass(3.0)
		assert_eq(_music.get_piece(), &"", scene)
	_music.scene = Start.scene_for(PackedStringArray(["--game"]))
	_let_pass(3.0)
	assert_eq(_music.get_piece(), &"station_1", "--game")
	_music.scene = App.MENU
	_let_pass(3.0)
	_music.scene = Start.PROBE
	_let_pass(5.0)
	assert_false(_music._now.is_sounding() or _music._before.is_sounding(), "it falls silent")


## The introduction has a piece of its own, which begins at once. Whether it is over or skipped,
## the tunnel follows softly and soon.
func test_the_introduction_leads_into_the_tunnel(seconds: float = use_parameters([6.0, 45.0])) -> void:
	_music.scene = App.MENU
	_let_pass(30.0)
	_music.zone = 1
	_music.scene = App.GAME
	QuestState._is_in_intro = true
	QuestState.intro_began.emit()
	_let_pass(1.0)
	assert_eq(_music.get_piece(), &"intro")
	_let_pass(seconds)
	assert_eq(_music.get_piece(), &"intro", "it lasts as long as the introduction")
	assert_almost_eq(_loudness(), _music.intro_db, 0.1)
	QuestState.end_intro()
	var waited_s: float = _let_pass_until(func() -> bool: return _music.get_piece() == &"tunnel", 30.0)
	assert_lt(waited_s, _music.settles_s + 1.0)
	assert_eq(_music._before.piece, &"intro")
	assert_almost_eq(_music._before.grows, -1.0 / _music.fades_out_s, 0.001, "softly")


func test_a_long_introduction_goes_on_with_the_tunnel() -> void:
	_music.zone = 1
	QuestState._is_in_intro = true
	_let_pass(1.0)
	assert_eq(_music.get_piece(), &"intro")
	_let_pass(PIECES.seconds[&"intro"] + _music.longest_pause_s + 1.0)
	assert_eq(_music.get_piece(), &"tunnel")


# How pieces follow one another


func test_a_piece_gives_way_at_a_rest_and_they_overlap() -> void:
	_let_pass(10.0)
	assert_eq(_music.get_piece(), &"station_1")
	_music.zone = 5
	_let_pass(_music.settles_s * 0.8)
	assert_eq(_music.get_piece(), &"station_1", "it does not follow at once")
	var waited_s: float = _let_pass_until(func() -> bool: return _music.get_piece() == &"passage", 30.0)
	assert_lt(waited_s, _music.waits_for_rest_s + 1.0)
	assert_eq(_music._before.piece, &"station_1")
	var left_at: float = _music._before.at_s
	var at_rest: bool = false
	for rest_s: float in PIECES.rests[&"station_1"]:
		at_rest = at_rest or absf(rest_s - left_at) < 3.0 * STEP_S
	assert_true(at_rest or waited_s > _music.waits_for_rest_s - _music.settles_s - 0.5, "at a rest, or it has waited long enough")
	_let_pass(1.5)
	assert_true(_music._now.sound.playing and _music._before.sound.playing, "both sound")
	_let_pass(_music.fades_out_s)
	assert_false(_music._before.is_sounding())


func test_a_step_over_the_threshold_changes_nothing() -> void:
	_let_pass(10.0)
	for step: int in 5:
		_music.zone = 5
		_let_pass(1.0)
		_music.zone = 3
		_let_pass(1.0)
	assert_eq(_music.get_piece(), &"station_1")
	assert_almost_eq(_music._now.at_s, 20.0, 2.5, "it was not begun again")


func test_the_passage_leaves_room_for_the_feelers() -> void:
	_music.zone = 5
	_let_pass(5.0)
	assert_eq(_music.get_piece(), &"passage")
	assert_almost_eq(_loudness(), _music.passage_db, 0.1)
	assert_lt(_music.passage_db, _music.level_db)


## While one scene follows another there is none for a moment, and the music goes on.
func test_the_music_goes_on_between_two_scenes() -> void:
	_let_pass(10.0)
	_music.scene = ""
	_let_pass(2.0)
	assert_eq(_music.get_piece(), &"station_1")
	assert_false(_music._before.is_sounding())


## The thresholds between two zones belong to none of them.
func test_a_place_without_a_zone_belongs_to_the_last_one() -> void:
	_music.zone = 5
	_let_pass(3.0)
	_music.zone = 0
	_let_pass(15.0)
	assert_eq(_music.get_piece(), &"passage")


func test_whoever_comes_back_soon_hears_the_piece_go_on() -> void:
	_let_pass(40.0)
	_music.zone = 5
	_let_pass_until(func() -> bool: return _music.get_piece() == &"passage", 30.0)
	_let_pass(20.0)
	_music.zone = 3
	_let_pass_until(func() -> bool: return _music.get_piece() != &"passage", 30.0)
	assert_eq(_music.get_piece(), &"station_1")
	assert_gt(_music._now.at_s, 40.0)
	assert_true(_music._now.sound.playing and not _music._now.sound.stream_paused, "it sounds")
	assert_same(_music._now.sound.stream, load(_path_of(&"station_1")) if _has_recordings() else _music.stand_ins[&"station_1"])
	_let_pass(30.0)
	_music.zone = 5
	_let_pass(_music.remembers_s + 60.0)
	_music.zone = 3
	_let_pass_until(func() -> bool: return _music.get_piece().begins_with("station"), 30.0)
	assert_eq(_music.get_piece(), &"station_2", "after a long time it is another one")
	assert_lt(_music._now.at_s, 1.0, "from its beginning")


func test_pieces_take_turns_with_short_pauses() -> void:
	var order: Array[StringName] = []
	var silent_s: float = 0.0
	var longest_s: float = 0.0
	for step: int in ceili(700.0 / 0.1):
		_step(0.1)
		var piece: StringName = _music.get_piece()
		silent_s = silent_s + 0.1 if piece.is_empty() else 0.0
		longest_s = maxf(longest_s, silent_s)
		if not piece.is_empty() and (order.is_empty() or order[-1] != piece):
			order.append(piece)
	assert_eq(order.slice(0, 4), [&"station_1", &"station_2", &"station_3", &"station_1"] as Array[StringName])
	assert_between(longest_s, 2.0, LONGEST_SILENCE_S)


func test_the_surge_comes_at_once_and_has_no_end() -> void:
	_let_pass(10.0)
	QuestState._stage = 5
	WaterSystem.set_state_immediately(SURGE)
	_let_pass(1.0)
	assert_eq(_music.get_piece(), &"surge")
	for step: int in ceili(400.0 / 0.1):
		_step(0.1)
		if _music.get_piece() != &"surge":
			break
	assert_eq(_music.get_piece(), &"surge", "it goes on")
	assert_between(_music._now.at_s, PIECES.goes_on_from[&"surge"], PIECES.seconds[&"surge"])


func test_after_the_choice_the_hall_has_another_piece_until_the_end(choice: StringName = use_parameters([TRUTH, SILENCE])) -> void:
	QuestState._stage = 5
	QuestState._choice = choice
	WaterSystem.set_state_immediately(SURGE)
	_music.zone = 7
	_let_pass(5.0)
	assert_eq(_music.get_piece(), &"surge", "on the walkway")
	_music.zone = 3
	_let_pass(15.0)
	assert_eq(_music.get_piece(), &"silence", "in the hall")
	_music.zone = 7
	_let_pass(15.0)
	assert_eq(_music.get_piece(), &"silence", "also when she goes out once more")
	# The final shot begins during a pause between two pieces.
	_music._now.at_s = PIECES.seconds[&"silence"]
	_step(STEP_S)
	assert_eq(_music.get_piece(), &"")
	QuestState._is_ended = true
	_let_pass(1.0)
	assert_eq(_music.get_piece(), &"silence", "at once")


## The final shots take about 50 seconds. A piece that would end before begins anew with them, and
## one that lasts long enough goes on.
func test_the_music_lasts_until_the_credits(left_s: float = use_parameters([15.0, 100.0])) -> void:
	QuestState._stage = 5
	QuestState._choice = TRUTH
	_let_pass(5.0)
	assert_eq(_music.get_piece(), &"silence")
	_music._now.at_s = PIECES.seconds[&"silence"] - left_s
	QuestState._is_ended = true
	QuestState.level_ended.emit(TRUTH)
	_let_pass(1.0)
	var is_new: bool = left_s < _music.ending_lasts_s
	assert_eq(_music._now.at_s < 2.0, is_new)
	assert_eq(_music._before.piece, &"silence" if is_new else &"")
	for step: int in roundi(55.0 / STEP_S):
		_step(STEP_S)
		if _music.get_piece() != &"silence":
			break
	assert_eq(_music.get_piece(), &"silence", "without a pause")
	assert_eq(_music._now.at_s < 60.0, is_new, "it has begun only once")
	_music.scene = App.CREDITS
	_let_pass(1.0)
	assert_eq(_music.get_piece(), &"song")
	assert_lt(_music._now.at_s, 1.1, "from its beginning")
	assert_eq(_music._before.piece, &"silence", "they overlap")


## Then whoever has only some of the files still has the others.
func test_a_piece_without_a_file_is_left_out() -> void:
	# As if it had looked for the file already in this scene.
	_music._scene = App.GAME
	_music._streams[&"station_1"] = null
	_let_pass(3.0)
	assert_eq(_music.get_piece(), &"station_2")
	_music._streams[&"passage"] = null
	_music.zone = 5
	_let_pass(20.0)
	assert_eq(_music.get_piece(), &"", "silence instead of the wrong piece")
	_music.zone = 3
	_let_pass(20.0)
	assert_eq(_music.get_piece(), &"station_2")


## As in a copy of the repository: silence everywhere and no error, which GUT would count as a failure.
func test_without_any_file_the_game_is_silent() -> void:
	_music.folder = "res://audio/music/not_there/"
	for scene: String in [App.MENU, App.GAME, App.CREDITS, App.MENU]:
		_music.scene = scene
		for zone: int in [1, 3, 5] if scene == App.GAME else [0]:
			_music.zone = zone
			_let_pass(LONGEST_SILENCE_S)
			assert_eq(_music.get_piece(), &"", "%s, zone %d" % [scene, zone])
			assert_true(_music._streams.has(_music._fitting[0]), "it has looked for %s" % _music._fitting[0])
	assert_eq(_music._asked_for, [] as Array[StringName], "nothing is being read")
	for sound: Node in _music.get_children():
		assert_false((sound as AudioStreamPlayer).playing)


# In the app, where nobody but the engine lets the time pass


func test_a_piece_begins_by_itself_and_goes_on(scene: String = use_parameters([App.MENU, App.GAME])) -> void:
	_music.scene = scene
	_music.set_process(true)
	await _assert_it_sounds(_music, &"song" if scene == App.MENU else &"station_1")
	get_tree().paused = true
	var at_s: float = _music._now.at_s
	assert_true(await _until(func() -> bool: return _music._now.at_s > at_s + 0.1), "also in a pause")


## The music player of the app itself, with its own bus, in the scenes that it knows.
func test_the_app_has_music_in_the_main_menu_and_in_the_level() -> void:
	if _is_left_out():
		return
	_her.free()
	App.open_menu(get_tree())
	await _assert_it_sounds(MusicPlayer, &"song")
	QuestState.prepare_new_game()
	get_tree().change_scene_to_file(App.GAME)
	await _assert_it_sounds(MusicPlayer, &"tunnel")
	# Silent again, as the next test expects it.
	get_tree().unload_current_scene()
	MusicPlayer._scene = ""
	MusicPlayer._fitting = MusicPlayer.NOTHING
	MusicPlayer._forget_scene(true)
	for strand: RefCounted in [MusicPlayer._now, MusicPlayer._before]:
		MusicPlayer._end(strand)


## The slider for the music turns down this bus and no other.
func test_every_piece_is_on_the_bus_of_the_music() -> void:
	assert_gt(AudioServer.get_bus_index(&"Music"), 0)
	_let_pass(10.0)
	_assert_all_on_the_bus()
	_music.zone = 5
	_let_pass_until(func() -> bool: return _music.get_piece() == &"passage", 30.0)
	assert_eq(_music._before.piece, &"station_1", "two of them sound")
	_assert_all_on_the_bus()
	_let_pass(10.0)
	_music.zone = 3
	_let_pass_until(func() -> bool: return _music.get_piece() == &"station_1", 30.0)
	_assert_all_on_the_bus()


# What the player has to hear comes first


func test_it_steps_back_for_voices_the_bell_and_the_pause() -> void:
	_let_pass(5.0)
	var usual: float = _loudness()
	assert_almost_eq(usual, _music.level_db, 0.1)
	VoicePlayer.line_began.emit(&"test_line")
	_let_pass(1.0)
	assert_almost_eq(_loudness(), usual + _music.under_voice_db, 0.1, "somebody speaks")
	QuestState.bell_rang.emit(6.0)
	_let_pass(1.0)
	assert_almost_eq(_loudness(), usual + _music.under_bell_db, 0.1, "the bell counts more")
	VoicePlayer.line_ended.emit(&"test_line")
	_let_pass(6.0)
	assert_almost_eq(_loudness(), usual + _music.under_bell_db, 0.1, "until it has faded")
	_let_pass(5.0)
	assert_almost_eq(_loudness(), usual, 0.1, "it comes back")
	get_tree().paused = true
	_let_pass(1.0)
	assert_almost_eq(_loudness(), usual + _music.under_pause_db, 0.1, "the pause menu")
	assert_true(_music._now.sound.can_process(), "it goes on there")
	assert_eq(_music.get_piece(), &"station_1")


## A single word breaks no hole into the music, and between two lines it does not come back.
func test_it_stays_back_between_two_lines() -> void:
	_let_pass(5.0)
	VoicePlayer.line_began.emit(&"test_line")
	_let_pass(1.0)
	VoicePlayer.line_ended.emit(&"test_line")
	_let_pass(0.5)
	assert_almost_eq(_loudness(), _music.level_db + _music.under_voice_db, 0.1)


func test_it_steps_back_while_an_enemy_near_her_hunts() -> void:
	var feeler: Feeler = FEELER.instantiate()
	feeler.position = Vector3(5.0, 0.0, 0.0)
	add_child_autofree(feeler)
	feeler.set_physics_process(false)
	_let_pass(5.0)
	assert_almost_eq(_loudness(), _music.level_db, 0.1, "it has not noticed her")
	feeler.state_changed.emit(Enemy.State.SEARCH)
	_let_pass(1.0)
	assert_almost_eq(_loudness(), _music.level_db + _music.under_danger_db, 0.1, "it looks for her")
	_her.global_position = Vector3(0.0, 0.0, -_music.danger_within_m)
	_let_pass(5.0)
	assert_almost_eq(_loudness(), _music.level_db, 0.1, "it is far away")
	_her.global_position = Vector3.ZERO
	_let_pass(1.0)
	feeler.state_changed.emit(Enemy.State.IDLE)
	_let_pass(5.0)
	assert_almost_eq(_loudness(), _music.level_db, 0.1, "it has given up")
	feeler.state_changed.emit(Enemy.State.ATTACK)
	_let_pass(1.0)
	assert_almost_eq(_loudness(), _music.level_db + _music.under_danger_db, 0.1, "it attacks")
	feeler.die()
	_let_pass(5.0)
	assert_almost_eq(_loudness(), _music.level_db, 0.1, "it is dead")


## Nor does it rise above what is usual while two pieces overlap.
func test_the_music_keeps_its_power_during_a_change() -> void:
	for share: float in [0.0, 0.2, 0.5, 0.8, 1.0]:
		var one: float = db_to_linear(MusicPlayerScript._share_db(share))
		var other: float = db_to_linear(MusicPlayerScript._share_db(1.0 - share))
		assert_almost_eq(one * one + other * other, 1.0, 0.001)


## Lets real time pass, also in a pause, in which the waiting of GUT stands still.
func _until(condition: Callable) -> bool:
	var last_ms: int = Time.get_ticks_msec() + roundi(PATIENCE_S * 1000.0)
	while not condition.call() and Time.get_ticks_msec() < last_ms:
		await get_tree().process_frame
	return condition.call()


func _assert_it_sounds(player: Node, piece: StringName) -> void:
	assert_true(await _until(func() -> bool: return player.get_piece() == piece), "%s begins" % piece)
	var sound: AudioStreamPlayer = player._now.sound
	assert_true(sound.playing and not sound.stream_paused and sound.can_process(), "%s sounds" % piece)
	assert_eq(sound.bus, &"Music")
	assert_true(await _until(func() -> bool: return sound.volume_db > -30.0), "%s can be heard" % piece)


## Sounds whose bus does not exist say that they are on "Master".
func _assert_all_on_the_bus() -> void:
	assert_gt(_music.get_child_count(), 1)
	for sound: Node in _music.get_children():
		assert_eq((sound as AudioStreamPlayer).bus, &"Music")


## Without a single one of them. If only some are missing, that is a mistake, and nothing is left out.
static func _has_recordings() -> bool:
	return Array(DirAccess.get_files_at(MusicPlayerScript.FOLDER)).any(
			func(file: String) -> bool: return file.ends_with(".ogg"))


## True in a test that asks for the recordings themselves and has to do without them. GUT would mark a
## test without an assertion as risky, and tools/test.sh counts that as not passed.
func _is_left_out() -> bool:
	if _has_recordings():
		return false
	_left_out.append(gut.get_current_test_object().name)
	pass_test("left out: the recordings are missing")
	return true


static func _silence() -> AudioStreamWAV:
	var silence: AudioStreamWAV = AudioStreamWAV.new()
	var samples: PackedByteArray = PackedByteArray()
	samples.resize(silence.mix_rate)
	silence.data = samples
	silence.loop_mode = AudioStreamWAV.LOOP_FORWARD
	silence.loop_end = silence.mix_rate
	return silence


## All that are played somewhere, in the order of the alphabet.
func _known_pieces() -> PackedStringArray:
	var known: PackedStringArray = ["song", "menu", "intro", "credits"]
	for moment: Array in MOMENTS:
		for piece: String in moment[6]:
			if not piece in known:
				known.append(piece)
	known.sort()
	return known


func _loudness() -> float:
	return _music._now.sound.volume_db


func _let_pass(seconds: float) -> void:
	for step: int in roundi(seconds / STEP_S):
		_step(STEP_S)


## Returns how long it took.
func _let_pass_until(condition: Callable, most_s: float) -> float:
	var passed_s: float = 0.0
	while not condition.call() and passed_s < most_s:
		_step(STEP_S)
		passed_s += STEP_S
	assert_lt(passed_s, most_s, "it happens at all")
	return passed_s


## The files are read in another thread, which takes real time.
func _step(seconds: float) -> void:
	_music.advance(seconds)
	for piece: StringName in _music._asked_for:
		while ResourceLoader.load_threaded_get_status(_path_of(piece)) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			OS.delay_msec(1)


func _path_of(piece: StringName) -> String:
	return MusicPlayerScript.FOLDER + piece + ".ogg"


## The greatest change from one sample to the next.
static func _steepest(sound: PackedVector2Array, from: int, to: int) -> float:
	var steepest: float = 0.0
	for index: int in range(from + 1, to):
		steepest = maxf(steepest, (sound[index] - sound[index - 1]).length())
	return steepest


static func _power(sound: PackedVector2Array, from: int, to: int) -> float:
	var sum: float = 0.0
	for index: int in range(from, to):
		sum += sound[index].length_squared()
	return sum / (to - from)
