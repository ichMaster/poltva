extends Node
## The music of the menu, the level and the credits, on the bus "Music".
##
## Which piece fits depends on the scene, and in the level on the stage of the story, the choice,
## the water and the zone of the player: see pieces_in_level(). A piece ends by itself, and after
## a pause the next one that fits begins. If the place changes meanwhile, the piece gives way to
## another one at the next rest between two phrases. All pieces are in related keys, so they can
## overlap for a few seconds.
##
## The music steps back while somebody speaks, while the bell rings, while an enemy near the
## player is after her, and in the pause menu. What the player has to hear comes first.
##
## Only the four scenes of the app have music. In every other one, such as the probe scene of the
## tools or a test, this script does nothing.
##
## The pieces and what is known about them are made by tools/music/. A piece whose file is missing
## is left out.

const PIECES: MusicPieces = preload("res://audio/music/pieces.tres")
const FOLDER: String = "res://audio/music/"
const BUS: StringName = &"Music"
const PLAYER_GROUP: StringName = &"player"

## The song first. Whoever stays longer hears the piece without words after it, and then the song again.
const MENU: Array[StringName] = [&"song", &"menu"]
## The song goes on when the credits are opened from the menu, and back. After the end of the level
## it begins with them.
const CREDITS: Array[StringName] = [&"song", &"credits"]
const INTRO: Array[StringName] = [&"intro"]
const TUNNEL: Array[StringName] = [&"tunnel"]
const STATION: Array[StringName] = [&"station_1", &"station_2", &"station_3"]
const DROUGHT: Array[StringName] = [&"drought_1", &"drought_2"]
const PASSAGE: Array[StringName] = [&"passage"]
const SLUICE: Array[StringName] = [&"sluice"]
const SURGE: Array[StringName] = [&"surge"]
const AFTER_TRUTH: Array[StringName] = [&"truth"]
const AFTER_SILENCE: Array[StringName] = [&"silence"]
const NOTHING: Array[StringName] = []

## The numbers of the zones.
const ENTRANCE_ZONE: int = 1
const HALL_ZONE: int = 3
const PASSAGE_ZONE: int = 5
## The sluice hall and the walkway that leads away from it.
const SLUICE_ZONES: Array[int] = [6, 7]

## A step of the mixer takes about 12 ms.
const MIXER_STEP_MS: int = 40
## How often it looks where the player is.
const LOOK_EVERY_S: float = 0.35

@export_group("Loudness")
## Of the pieces next to their files, which all have the same loudness of -23 LUFS. Voices have
## -18 dB in their loud parts.
@export var level_db: float = -10.0
## In the passage she has to hear the feelers before they hear her.
@export var passage_db: float = -13.0
@export var menu_db: float = -5.0
## As loud as in the menu, because the song goes on from one to the other.
@export var credits_db: float = -5.0
## Under her voice during the introduction, and during the final shots, in which there is hardly
## any other sound.
@export var intro_db: float = -8.0
@export var ending_db: float = -6.0
## How far the music steps back. If there are several reasons, only the strongest counts.
@export var under_voice_db: float = -8.0
@export var under_bell_db: float = -12.0
@export var under_danger_db: float = -9.0
@export var under_pause_db: float = -7.0
## How fast it steps back and returns, decibels per second.
@export var falls_db_per_s: float = 24.0
@export var rises_db_per_s: float = 4.0
## It stays back for so long after a word, because the next one often follows, and after the bell
## has faded.
@export var after_voice_s: float = 1.0
@export var after_bell_s: float = 1.5
## An enemy that is after the player counts when it is as near as this.
@export var danger_within_m: float = 20.0

@export_group("Changes")
## A piece gives way within the first time, and the next one comes in within the second one.
@export var fades_out_s: float = 6.0
@export var fades_in_s: float = 4.0
## The same for the surge and for another scene.
@export var gives_way_at_once_s: float = 2.5
## The player has to stay at another place for so long before the music follows.
@export var settles_s: float = 1.5
## It waits no longer than this for a rest between two phrases.
@export var waits_for_rest_s: float = 9.0
## The silence between two pieces. The pieces themselves end and begin softly.
@export var shortest_pause_s: float = 4.0
@export var longest_pause_s: float = 12.0
## The final shots and what she says there take so long. If less is left of the piece when they
## begin, it begins anew while the picture goes dark.
@export var ending_lasts_s: float = 70.0
## A piece that had to give way goes on where it was, if the player returns within this time and
## so much of it is left.
@export var remembers_s: float = 120.0
@export var worth_going_on_s: float = 20.0


## One of the two pieces that can sound at the same time.
class Strand:
	var sound: AudioStreamPlayer
	var piece: StringName = &""
	## Counted here and not taken from the sound, so that everything goes the same way without a
	## sound card.
	var at_s: float = 0.0
	## From 0 to 1, and how it changes in a second.
	var share: float = 0.0
	var grows: float = 0.0

	func is_sounding() -> bool:
		return not piece.is_empty()


var _now: Strand = Strand.new()
var _before: Strand = Strand.new()
## The pieces of which one should sound.
var _fitting: Array[StringName] = NOTHING
## How long the piece that sounds has not been one of them.
var _misfit_s: float = 0.0
## The change must not wait, nor for a rest.
var _is_urgent: bool = false
var _needs_no_rest: bool = false
## The piece that sounds gives way to itself, from its beginning.
var _begins_anew: bool = false
## The piece that begins next. Its file is being read, or lies in _streams already.
var _next: StringName = &""
var _pause_left_s: float = 0.0

## The scene in which the music was last chosen.
var _scene: String = ""
## They stay until the scene changes, because letting them go takes a moment too.
var _streams: Dictionary[StringName, AudioStream] = {}
var _asked_for: Array[StringName] = []
var _clock_s: float = 0.0
## When each piece last began.
var _began_s: Dictionary[StringName, float] = {}
## Pieces that had to give way and can go on. Their sounds are only stopped for the moment, because
## finding a place in the middle of a file takes some milliseconds.
var _resting: Dictionary[StringName, AudioStreamPlayer] = {}
var _left_at_s: Dictionary[StringName, float] = {}
var _left_s: Dictionary[StringName, float] = {}

var _until_look_s: float = 0.0
## The zone in which the player was last. The thresholds between two zones belong to none.
var _zone: int = 0
## She has come back to the hall after the choice.
var _is_back: bool = false

var _usual_db: float = 0.0
var _db: float = 0.0
var _speaking: Array[StringName] = []
var _voice_left_s: float = 0.0
var _bell_left_s: float = 0.0
## Enemies whose signal is connected, and whether each is after the player.
var _hunts: Dictionary[Enemy, bool] = {}
var _is_in_danger: bool = false


func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	for strand: Strand in [_now, _before]:
		strand.sound = _new_sound()
	QuestState.bell_rang.connect(_on_bell_rang)
	QuestState.checkpoint_restored.connect(_on_checkpoint_restored)
	QuestState.intro_ended.connect(_on_intro_ended)
	QuestState.level_ended.connect(_on_level_ended)
	VoicePlayer.line_began.connect(_on_line_began)
	VoicePlayer.line_ended.connect(_on_line_ended)


## The engine writes an error for a file that it has to stop reading when the app ends.
func _exit_tree() -> void:
	for piece: StringName in _asked_for:
		ResourceLoader.load_threaded_get(_path_of(piece))
	_asked_for.clear()
	# What still sounds when the app ends is reported as a leak. The mixer lets go of it in its
	# next step.
	if _now.is_sounding() or _before.is_sounding():
		for strand: Strand in [_now, _before]:
			_end(strand)
		OS.delay_msec(MIXER_STEP_MS)


func _process(delta: float) -> void:
	advance(delta)


## Lets the music go on by some time. Tests call this instead of waiting.
func advance(delta: float) -> void:
	_clock_s += delta
	_until_look_s -= delta
	if _until_look_s <= 0.0:
		_until_look_s = LOOK_EVERY_S
		_look_around()
	if _fitting.is_empty() and not _now.is_sounding() and not _before.is_sounding():
		return
	_choose_next(delta)
	_go_on(_now, delta)
	_go_on(_before, delta)
	_set_loudness(delta)


## The piece that sounds, or empty during a pause and without music.
func get_piece() -> StringName:
	return _now.piece


## The pieces for a moment in the level. "zone" is where the player is or was last, "is_back" says
## that she has been in the hall since the choice.
static func pieces_in_level(
	stage: int, choice: StringName, is_back: bool, is_ended: bool, water: WaterSystem.State, zone: int,
) -> Array[StringName]:
	if not choice.is_empty() and (is_back or is_ended):
		return AFTER_TRUTH if choice == QuestState.TRUTH else AFTER_SILENCE
	if stage == QuestState.LAST_STAGE or water == WaterSystem.State.SURGE:
		return SURGE
	if zone == ENTRANCE_ZONE:
		return TUNNEL
	if zone == PASSAGE_ZONE:
		return PASSAGE
	if zone in SLUICE_ZONES:
		return SLUICE
	return DROUGHT if water == WaterSystem.State.DROUGHT else STATION


# Where the game is


func _look_around() -> void:
	var scene: String = _get_scene()
	if scene == App.LOADING or scene.is_empty():
		# What sounds goes on until the next scene is there.
		return
	if scene != _scene:
		_forget_scene(App.GAME in [_scene, scene])
		_scene = scene
		if scene == App.CREDITS and _now.piece != CREDITS[0]:
			# They have the song first, also when the menu has gone on to the piece without words.
			_began_s.erase(CREDITS[0])
		if scene == App.GAME:
			# The introduction may begin a moment after the level has come.
			return
	match scene:
		App.MENU:
			_let_fit(MENU, true)
			_usual_db = menu_db
		App.CREDITS:
			_let_fit(CREDITS, true)
			_usual_db = credits_db
		App.GAME:
			_look_around_in_level()
		_:
			_let_fit(NOTHING, true)


func _look_around_in_level() -> void:
	var player: Node3D = get_tree().get_first_node_in_group(PLAYER_GROUP) as Node3D
	if player == null:
		return
	var zone: int = _find_zone(player.global_position)
	if zone != 0:
		_zone = zone
	if _zone == HALL_ZONE and not QuestState.get_choice().is_empty():
		_is_back = true
	var fitting: Array[StringName] = pieces_in_level(
			QuestState.get_stage(), QuestState.get_choice(), _is_back, QuestState.is_ended(),
			WaterSystem.get_state(), _zone)
	_usual_db = passage_db if fitting == PASSAGE else level_db
	if QuestState.is_ended():
		_usual_db = ending_db
	elif QuestState.is_in_intro():
		_usual_db = intro_db
		# If she speaks longer than the piece lasts, that of the tunnel follows.
		if _now.piece == INTRO[0] or not _began_s.has(INTRO[0]):
			fitting = INTRO
	_let_fit(fitting, fitting in [SURGE, INTRO] or QuestState.is_ended() or _now.piece in MENU)
	_look_for_danger(player.global_position)


# Tests put another scene and another zone here.


## The scene of the app that runs now, or empty between two scenes and in most tests.
func _get_scene() -> String:
	var scene: Node = get_tree().current_scene
	return scene.scene_file_path if scene != null else ""


func _find_zone(place: Vector3) -> int:
	return Zone.number_at(get_tree(), place)


func _look_for_danger(place: Vector3) -> void:
	_is_in_danger = false
	if QuestState.is_ended():
		# An enemy that hunts just then keeps its state.
		return
	for node: Node in get_tree().get_nodes_in_group(Enemy.GROUP):
		var enemy: Enemy = node as Enemy
		if enemy == null:
			continue
		if not _hunts.has(enemy):
			_hunts[enemy] = false
			enemy.state_changed.connect(_on_enemy_state_changed.bind(enemy))
		# A dead one stays in the state in which it was killed.
		if _hunts[enemy] and not enemy.is_dead() and enemy.global_position.distance_to(place) <= danger_within_m:
			_is_in_danger = true


## Another scene: nothing of the one before counts any more. What sounds still gives way. Only
## the piece of the menu goes on where it was after a look at the credits.
func _forget_scene(is_level: bool) -> void:
	_zone = 0
	_is_back = false
	_is_in_danger = false
	_needs_no_rest = false
	_begins_anew = false
	_hunts.clear()
	if is_level:
		_began_s.clear()
		for piece: StringName in _resting:
			_resting[piece].queue_free()
		_resting.clear()
	for piece: StringName in _streams.keys():
		if piece != _now.piece and piece != _before.piece and not _resting.has(piece):
			_streams.erase(piece)


# Which piece


func _let_fit(pieces: Array[StringName], is_urgent: bool) -> void:
	if is_urgent and (pieces != _fitting or not _is_urgent):
		_pause_left_s = 0.0
	_fitting = pieces
	_is_urgent = is_urgent


func _choose_next(delta: float) -> void:
	_pause_left_s = maxf(_pause_left_s - delta, 0.0)
	if _now.is_sounding() and _now.piece in _fitting and not _begins_anew:
		_misfit_s = 0.0
		_next = &""
		return
	_misfit_s += delta
	if _fitting.is_empty():
		_next = &""
		_give_way(gives_way_at_once_s)
		return
	if not _next in _fitting:
		_next = _find_next()
		_ask_for(_next)
	if _is_read(_next) and _is_time(delta):
		_begin_next()


## The one that was not heard for the longest time. If she has been away only for a moment, it is
## the one that sounded here before.
func _find_next() -> StringName:
	var best: StringName = _fitting[0]
	for piece: StringName in _fitting:
		if _can_go_on(piece):
			return piece
		if _began_s.get(piece, -INF) < _began_s.get(best, -INF):
			best = piece
	return best


func _can_go_on(piece: StringName) -> bool:
	return _resting.has(piece) and _clock_s - _left_s[piece] <= remembers_s


func _is_time(delta: float) -> bool:
	if _before.is_sounding():
		return false
	if not _now.is_sounding():
		return _pause_left_s <= 0.0
	if _is_urgent:
		return true
	return _misfit_s >= settles_s and (_needs_no_rest or _misfit_s >= waits_for_rest_s or _is_at_rest(_now, delta))


func _is_at_rest(strand: Strand, delta: float) -> bool:
	for rest_s: float in PIECES.rests.get(strand.piece, PackedFloat32Array()):
		if rest_s <= strand.at_s and rest_s > strand.at_s - delta:
			return true
	return false


func _begin_next() -> void:
	var piece: StringName = _next
	_next = &""
	var stream: AudioStream = _streams[piece]
	_began_s[piece] = _clock_s
	if stream == null:
		_give_way(gives_way_at_once_s)
		return
	var overlaps: bool = _now.is_sounding()
	if overlaps:
		_give_way(gives_way_at_once_s if _is_urgent else fades_out_s)
	if not _before.is_sounding():
		_db = _usual_db + _step_back_db()
	var goes_on: bool = _can_go_on(piece)
	# From its beginning a piece comes in by itself.
	var is_soft: bool = not goes_on and not overlaps
	_now.piece = piece
	_now.at_s = _left_at_s[piece] if goes_on else 0.0
	_now.share = 1.0 if is_soft else 0.0
	_now.grows = 0.0 if is_soft else 1.0 / (gives_way_at_once_s if _is_urgent else fades_in_s)
	if goes_on:
		_now.sound.queue_free()
		_now.sound = _resting[piece]
		_resting.erase(piece)
	else:
		_now.sound.stream = stream
	_now.sound.volume_db = _db + _share_db(_now.share)
	if goes_on:
		_now.sound.stream_paused = false
	else:
		_now.sound.play()
	_misfit_s = 0.0
	_needs_no_rest = false
	_begins_anew = false


## The piece that sounds fades out, and its place is free for the next one.
func _give_way(within_s: float) -> void:
	if not _now.is_sounding() or _before.is_sounding():
		return
	var strand: Strand = _now
	_now = _before
	_before = strand
	_before.grows = -1.0 / within_s


# Reading the files


func _path_of(piece: StringName) -> String:
	return FOLDER + piece + ".ogg"


func _length_of(piece: StringName) -> float:
	return PIECES.seconds.get(piece, 0.0)


## Reads the file beside the game, so that no picture is late.
func _ask_for(piece: StringName) -> void:
	if _streams.has(piece) or piece in _asked_for:
		return
	var path: String = _path_of(piece)
	if not PIECES.seconds.has(piece) or not ResourceLoader.exists(path) or ResourceLoader.load_threaded_request(path) != OK:
		_streams[piece] = null
		return
	_asked_for.append(piece)


func _is_read(piece: StringName) -> bool:
	if piece in _asked_for:
		if ResourceLoader.load_threaded_get_status(_path_of(piece)) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
			return false
		_asked_for.erase(piece)
		_streams[piece] = _prepare(piece, ResourceLoader.load_threaded_get(_path_of(piece)) as AudioStreamOggVorbis)
	return _streams.has(piece)


func _prepare(piece: StringName, stream: AudioStreamOggVorbis) -> AudioStream:
	if stream != null and PIECES.goes_on_from.has(piece):
		stream.loop = true
		stream.loop_offset = PIECES.goes_on_from[piece]
	return stream


# How it sounds


func _go_on(strand: Strand, delta: float) -> void:
	if not strand.is_sounding():
		return
	strand.at_s += delta
	strand.share = clampf(strand.share + strand.grows * delta, 0.0, 1.0)
	var length: float = _length_of(strand.piece)
	if strand.at_s >= length and PIECES.goes_on_from.has(strand.piece):
		strand.at_s -= length - PIECES.goes_on_from[strand.piece]
	if strand.at_s >= length:
		_end(strand)
		if strand == _now:
			_pause_left_s = randf_range(shortest_pause_s, longest_pause_s)
	elif strand.grows < 0.0 and strand.share <= 0.0:
		if PIECES.goes_on_from.has(strand.piece) or length - strand.at_s >= worth_going_on_s:
			_let_rest(strand)
		_end(strand)


func _new_sound() -> AudioStreamPlayer:
	var sound: AudioStreamPlayer = AudioStreamPlayer.new()
	sound.bus = BUS
	add_child(sound)
	return sound


func _let_rest(strand: Strand) -> void:
	if _resting.has(strand.piece):
		_resting[strand.piece].queue_free()
	strand.sound.stream_paused = true
	_resting[strand.piece] = strand.sound
	_left_at_s[strand.piece] = strand.at_s
	_left_s[strand.piece] = _clock_s
	strand.sound = _new_sound()


func _end(strand: Strand) -> void:
	strand.sound.stop()
	strand.sound.stream = null
	strand.piece = &""
	strand.share = 0.0
	strand.grows = 0.0


func _set_loudness(delta: float) -> void:
	_voice_left_s = after_voice_s if not _speaking.is_empty() else maxf(_voice_left_s - delta, 0.0)
	if not get_tree().paused:
		_bell_left_s = maxf(_bell_left_s - delta, 0.0)
	var wanted: float = _usual_db + _step_back_db()
	_db = move_toward(_db, wanted, (falls_db_per_s if wanted < _db else rises_db_per_s) * delta)
	for strand: Strand in [_now, _before]:
		if strand.is_sounding():
			strand.sound.volume_db = _db + _share_db(strand.share)


func _step_back_db() -> float:
	var lowest: float = 0.0
	if _voice_left_s > 0.0:
		lowest = minf(lowest, under_voice_db)
	if _bell_left_s > 0.0:
		lowest = minf(lowest, under_bell_db)
	if _is_in_danger:
		lowest = minf(lowest, under_danger_db)
	if get_tree().paused:
		lowest = minf(lowest, under_pause_db)
	return lowest


## Two pieces that change places keep the same power together.
static func _share_db(share: float) -> float:
	return linear_to_db(maxf(sin(share * PI * 0.5), 0.0001))


func _on_line_began(id: StringName) -> void:
	_speaking.append(id)


func _on_line_ended(id: StringName) -> void:
	_speaking.erase(id)


func _on_bell_rang(duration: float) -> void:
	_bell_left_s = duration + after_bell_s


func _on_enemy_state_changed(state: Enemy.State, enemy: Enemy) -> void:
	_hunts[enemy] = state == Enemy.State.SEARCH or state == Enemy.State.ATTACK


## She may have skipped the rest of it.
func _on_intro_ended() -> void:
	_needs_no_rest = true


func _on_level_ended(_choice: StringName) -> void:
	_begins_anew = (_now.is_sounding() and _now.piece in _fitting
			and _length_of(_now.piece) - _now.at_s < ending_lasts_s)


## The choice may still lie ahead of her, and the place is another one.
func _on_checkpoint_restored(_stage: int, _place: Transform3D) -> void:
	_zone = 0
	_is_back = false
