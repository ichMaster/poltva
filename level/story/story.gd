class_name Story
extends Node
## Lets the story happen in the level: decides when stages 3 and 5 begin, when the bell rings by
## itself, when the drought comes back, and when the final shot begins. It watches where the
## player is and what she knows, and asks QuestState and WaterSystem for the rest. Nothing
## happens without a player, for example in the probe scene.
##
## It also plays the lines that belong to events and not to a conversation. It hands them to
## VoicePlayer one by one, and only while nobody else speaks. So what still waits can be dropped
## when something else happens, and a conversation is never interrupted.
##
## What has happened already is known to QuestState: the facts and the lines heard. This node
## keeps only times and what belongs to the moment, so after a failure and in a loaded game it
## goes on from there.

## Where she was last while the choice is open: on the gangway, or anywhere else but in Ostap's hut. HUT
## only if she was in it when the dam cracked, and has not left it since.
enum Place { UNKNOWN, HUT, GANGWAY, ELSEWHERE }

const BALANCE: Balance = preload("res://data/balance.tres")

## The numbers of the zones.
const ENTRANCE: Array[int] = [1, 2]
const HALL: int = 3
const BELL_ROOM: int = 4
const SLUICE: int = 6

const BELL_WAS_SEEN: StringName = &"bell_was_seen_ringing"
## She has heard what Hnat offers for the answer. The drought follows when she has looked round the
## settlement as well, and as long as she has not talked to him there is none: see Summons.
const OFFER: StringName = &"hnat_pays_for_the_answer"
## The people of the station have whispered that the water leaves: see Whispers.
const STATION_SAW_IT: StringName = &"station_saw_water_leave"
const DAM_WILL_BREAK: StringName = &"dam_will_break"
const TOLD_HOW_IT_ENDED: StringName = &"told_how_it_ended"
const OSTAP_TOLD: StringName = &"ostap_told_the_end"

const HEROINE: StringName = &"myroslava"
const OSTAP: StringName = &"ostap"
const ARRIVAL_LINES: Array[StringName] = [&"myroslava_arrival_01"]
const ALONE_LINES: Array[StringName] = [&"myroslava_alone_01", &"teofila_alone_01"]
const DROUGHT_LINES: Array[StringName] = [&"myroslava_drought_01"]
const BRICKS_LINES: Array[StringName] = [&"myroslava_bricks_01"]
const WAIT_LINES: Array[StringName] = [&"ostap_wait_01"]
const CRACK_LINES: Array[StringName] = [&"ostap_crack_01", &"myroslava_crack_01"]
## He calls it after her when she comes past him on the way to the old sluice.
const RUN_LINE: StringName = &"ostap_run_01"
const FIRST_HURRY: StringName = &"myroslava_hurry_01"
const SECOND_HURRY: StringName = &"myroslava_hurry_02"
const TRUTH_LINES: Array[StringName] = [&"ostap_truth_01", &"myroslava_truth_01"]
## The leaf of the old sluice is up. She does not know what has become of Ostap.
const SILENCE_LINES: Array[StringName] = [&"myroslava_silence_01"]
const OSTAP_CAME_LINES: Array[StringName] = [&"ostap_came_01"]
## She sends herself up the stairs with it, which makes no sense when she has left the gates.
const ONLY_AT_GATES: StringName = &"myroslava_truth_01"

## She stands before the brickwork when her feet are no farther than this from the marker
## Brickwork. The marker is as high as the upper edge of the opening, which the water uncovers.
@export var bricks_seen_at_m: float = 1.9
## From here one sees the hole in the dam: from the gangway, except its end at Ostap's door, where a wall
## stands before it, and from the gallery above his hut. For the feet, global.
@export var sees_dam_from: Array[AABB] = []
## The whole gangway, from the threshold of his door to the platform, and his hut, which begins at the
## same threshold. For the feet, global.
@export var gangway: AABB = AABB()
@export var hut: AABB = AABB()
## She looks toward the dam when the marker Dam is no farther than this from the middle of the picture.
@export_range(0.0, 90.0) var looks_within_deg: float = 30.0
## In stage 4 the dam hums under the load of the water: it is the sound of its flood at half the speed. Until
## Ostap tells her to listen to it, it is so much quieter, and then it grows louder by so many decibels a second.
@export var hums_quieter_db: float = 9.0
@export var hum_grows_db_s: float = 3.0
## The first noise of the breaking dam is over after this time, and people can be understood.
@export var crack_is_loud_s: float = 0.5
## So long after the last whisper of the residents she says a word about the water herself: that it
## runs away. If it has stood still for longer than the second time by then, she says nothing.
@export var after_whispers_s: float = 1.5
@export var speaks_of_drought_s: float = 20.0
## What is said after a ring of the bell begins so long after its end.
@export var after_ring_s: float = 0.3


## A line that waits for its turn.
class Cue:
	var line: StringName
	## It does not begin before this time is over.
	var wait_s: float = 0.0
	## Nor before the bell is silent, because nobody could understand it.
	var after_ring: bool = false


## The stage that this node goes on with, or 0 before the first tick.
var _stage: int = 0
## The beginning of the stage still has to be spoken of.
var _is_beginning: bool = false
## The zone in which she was last. The thresholds between two zones belong to none of them.
var _zone: int = 0
## She stands on such a threshold now.
var _is_between: bool = false
## Whether a character is in a conversation with her, also while no line sounds.
var _is_in_conversation: bool = false
## How long nobody has talked since she came into this zone. Zero while somebody does.
var _quiet_s: float = 0.0

## They follow one another as soon as nobody else speaks.
var _to_say: Array[Cue] = []
## Until the last ring is over, and a little longer. Zero while the bell is silent.
var _until_silent_s: float = 0.0
## The line of this node that VoicePlayer has now, or empty.
var _sounds: StringName = &""

var _until_ring_s: float = BALANCE.arrival_bell_first_s
## How long ago she has heard Hnat's offer. The saved game keeps it, and a failure does not set it back.
var _since_offer_s: float = 0.0
## On which floors of the settlement she has been. It is kept in the same way.
var _floors: FloorsVisited = FloorsVisited.new()
## How long the water has stood since it fell before her eyes in the drought. INF if it did not.
var _stands_s: float = INF
## She has talked to Ostap and has not gone away from him since.
var _is_with_ostap: bool = false
## In stage 4: how long she has known that the dam will break, whether she has been on the gangway since, how
## long ago she came there or to the gallery, and how long she has looked toward the dam without looking away.
var _since_told_s: float = 0.0
var _was_out_there: bool = false
var _out_there_s: float = 0.0
var _looks_s: float = 0.0
## In stage 5: how often she has reminded herself since the dam cracked, from where she comes to Ostap's hut,
## and whether he has called after her.
var _hurries: int = 0
var _comes_from: Place = Place.UNKNOWN
var _has_sent_her: bool = false

## After the choice: she has come into the hall, and how long ago.
var _is_back: bool = false
var _back_s: float = 0.0
## How long she has been back and has known how it has ended, while nobody talked and the water
## stood still.
var _settled_s: float = 0.0

@onready var _brickwork: Marker3D = $Brickwork
@onready var _dam: Marker3D = $Dam
@onready var _hum: AudioStreamPlayer3D = $Dam/Hum


func _ready() -> void:
	QuestState.bell_rang.connect(_on_bell_rang)
	QuestState.checkpoint_restored.connect(_on_checkpoint_restored)
	QuestState.choice_made.connect(_on_choice_made)
	QuestState.saving.connect(_on_saving)
	QuestState.loaded.connect(_on_loaded)
	VoicePlayer.line_ended.connect(_on_line_ended)


func _exit_tree() -> void:
	_fall_silent()


## Whoever leaves the game between Hnat's offer and the drought goes through the pause or closes the
## window. The game that goes on later has the same time left.
func _notification(what: int) -> void:
	if (what == NOTIFICATION_PAUSED or what == NOTIFICATION_WM_CLOSE_REQUEST) and _is_offer_open():
		QuestState.save_game()


func _physics_process(delta: float) -> void:
	# She is not found either while the picture is dark after a failure.
	var her: Target = Target.find_player(get_tree())
	if her == null or QuestState.is_ended():
		return
	_watch(her, delta)
	match _stage:
		1:
			_go_on_with_entrance(delta)
		2:
			_go_on_with_station(delta)
		3:
			_go_on_with_drought(her, delta)
		4:
			_go_on_with_sluice(her, delta)
		_:
			_go_on_with_surge(her, delta)
	_go_on_speaking(her, delta)


## Finds out what everything else here depends on.
func _watch(her: Target, delta: float) -> void:
	if QuestState.get_stage() != _stage:
		_stage = QuestState.get_stage()
		_begin_anew()
	_is_in_conversation = false
	for character: Node in get_tree().get_nodes_in_group(Character.GROUP):
		if (character as Character).is_talking():
			_is_in_conversation = true
	_quiet_s = 0.0 if _somebody_talks() else _quiet_s + delta
	var zone: int = Zone.number_at(get_tree(), her.global_position)
	_is_between = zone == 0
	if zone != 0 and zone != _zone:
		_zone = zone
		_quiet_s = 0.0
	if _stage < 3:
		_floors.watch(her, zone, delta)


## A stage begins, or she comes back to its beginning.
func _begin_anew() -> void:
	_is_beginning = true
	_until_ring_s = BALANCE.arrival_bell_first_s
	_stands_s = INF
	_is_with_ostap = false
	_since_told_s = 0.0
	_was_out_there = false
	_out_there_s = 0.0
	_looks_s = 0.0
	_hurries = 0
	_comes_from = Place.UNKNOWN
	_has_sent_her = false
	_hum.playing = _stage == 4
	_hum.volume_db = 0.0 if QuestState.knows(DAM_WILL_BREAK) else -hums_quieter_db
	_is_back = false
	_back_s = 0.0
	_settled_s = 0.0


func _somebody_talks() -> bool:
	return (_is_in_conversation or VoicePlayer.is_talking() or VoicePlayer.is_asking()
			or not _to_say.is_empty())


# Stage 1: entrance


## A bell in the distance that she can follow.
func _go_on_with_entrance(delta: float) -> void:
	if not _zone in ENTRANCE:
		return
	_until_ring_s -= delta
	if _is_in_conversation:
		# The guard gives her the task, and she must understand every word of it.
		_until_ring_s = maxf(_until_ring_s, BALANCE.arrival_bell_first_s)
	if _until_ring_s <= 0.0:
		_until_ring_s += BALANCE.arrival_bell_every_s
		QuestState.ring_bell()
		_say_after_ring(ARRIVAL_LINES)


# Stage 2: station


func _go_on_with_station(delta: float) -> void:
	if _zone == BELL_ROOM and _quiet_s >= BALANCE.bell_alone_after_s and not QuestState.knows(BELL_WAS_SEEN):
		QuestState.ring_bell()
		QuestState.learn(BELL_WAS_SEEN)
		_say_after_ring(ALONE_LINES)
	if not _is_offer_open():
		_since_offer_s = 0.0
		return
	if _since_offer_s == 0.0:
		# Otherwise a saved game would send her to Hnat once more.
		QuestState.save_game()
	_since_offer_s += delta
	if _is_time_for_drought() and not _somebody_talks():
		QuestState.begin_stage(3)


## A while after she has both heard the offer and been on every floor. Nothing tells her that the
## story waits for the floors, so it does not wait for ever.
func _is_time_for_drought() -> bool:
	if _since_offer_s >= BALANCE.drought_latest_s:
		return true
	return (_since_offer_s >= BALANCE.drought_earliest_s
			and minf(_since_offer_s, _floors.get_since_last_s()) >= BALANCE.drought_after_floors_s)


## She has heard the offer, and the drought has not begun yet.
func _is_offer_open() -> bool:
	return QuestState.get_stage() == 2 and QuestState.knows(OFFER)


# Stages 3 and 4: drought and sluice


func _go_on_with_drought(her: Target, delta: float) -> void:
	_stands_s = 0.0 if WaterSystem.is_moving() else _stands_s + delta
	# The people of the station see it first. She says her word when they have said theirs, and none
	# once she has found the brickwork.
	if (QuestState.knows(STATION_SAW_IT) and _stands_s < speaks_of_drought_s
			and not QuestState.has_heard(DROUGHT_LINES[0]) and not QuestState.has_heard(BRICKS_LINES[0])
			and not _somebody_talks() and not VoicePlayer.is_busy()):
		_say(DROUGHT_LINES, after_whispers_s)
	if _zone == SLUICE and WaterSystem.get_state() == WaterSystem.State.DROUGHT:
		# She was so fast that the checkpoint behind the brickwork did not count yet, because
		# the water was still falling.
		QuestState.begin_stage(4)
	elif _sees_opening(her) and not _somebody_talks():
		_say(BRICKS_LINES)


func _sees_opening(her: Target) -> bool:
	return (WaterSystem.get_height() < _brickwork.global_position.y
			and her.global_position.distance_to(_brickwork.global_position) < bricks_seen_at_m)


func _go_on_with_sluice(her: Target, delta: float) -> void:
	var ostap: Character = _find_character(OSTAP)
	if ostap != null and (ostap.is_talking() or _is_beside(ostap, her)):
		# It is he who rings, so the bell is silent while she sees what he does.
		QuestState.hold_bell()
	if QuestState.knows(DAM_WILL_BREAK):
		_hum.volume_db = move_toward(_hum.volume_db, 0.0, hum_grows_db_s * delta)
		_wait_for_crack(her, delta)
		return
	if ostap == null:
		return
	if ostap.is_talking():
		_is_with_ostap = true
	elif _is_with_ostap and not _somebody_talks() and not _is_beside(ostap, her):
		_is_with_ostap = false
		_say(WAIT_LINES)


## Ostap has sent her out onto the gangway to look at the dam, and it cracks before her eyes: as soon as she
## has looked toward it, or a little later wherever she looks. That time runs on when she goes farther, over
## the gangway and away. On the gallery above his hut the same happens. If she goes to neither place it cracks
## all the same, after a long while.
func _wait_for_crack(her: Target, delta: float) -> void:
	var feet: Vector3 = her.global_position
	var sees_dam: bool = sees_dam_from.any(func(place: AABB) -> bool: return place.has_point(feet))
	_since_told_s += delta
	_was_out_there = _was_out_there or gangway.has_point(feet)
	if _somebody_talks() or not (_was_out_there or sees_dam):
		_out_there_s = 0.0
		_looks_s = 0.0
	else:
		_out_there_s += delta
		_looks_s = _looks_s + delta if sees_dam and _looks_at_dam(her) else 0.0
	var is_time: bool = (_looks_s >= BALANCE.dam_cracks_seen_s or _out_there_s >= BALANCE.dam_cracks_out_there_s
			or (_since_told_s >= BALANCE.dam_cracks_latest_s and _quiet_s >= BALANCE.dam_cracks_after_s))
	# Not while she is anywhere else: the surge would drown her in the passage.
	if is_time and _zone == SLUICE and not _is_between:
		QuestState.begin_stage(5)


func _looks_at_dam(her: Target) -> bool:
	var camera: Camera3D = get_viewport().get_camera_3d()
	return (camera != null and (-camera.global_basis.z).angle_to(_dam.global_position - her.eyes)
			<= deg_to_rad(looks_within_deg))


func _is_beside(character: Character, her: Target) -> bool:
	return character.global_position.distance_to(her.global_position) <= BALANCE.talk_ends_at_m


# Stage 5: great surge


func _go_on_with_surge(her: Target, delta: float) -> void:
	if _is_beginning:
		match QuestState.get_choice():
			QuestState.TRUTH:
				_say(TRUTH_LINES)
			QuestState.SILENCE:
				_say(SILENCE_LINES)
			_ when QuestState.has_heard(CRACK_LINES[0]):
				# She has not chosen in time, and he says once more what it is about.
				_say_again(CRACK_LINES[0], crack_is_loud_s)
			_:
				_say(CRACK_LINES, crack_is_loud_s)
	if QuestState.get_choice() == QuestState.TRUTH:
		_go_on_to_the_end(her, delta)
	elif QuestState.can_choose():
		_send_her_on(her)
		if not QuestState.is_choosing() and not _somebody_talks():
			_remind_her(BALANCE.choice_time_s - QuestState.get_choice_left_s())


## She comes past Ostap on the way to the old sluice: from the gangway into his hut, or out of the hut to the
## porch if the dam cracked while she was in it. He calls after her once, as soon as his shout about the dam
## is over, and before anything that she has to say.
func _send_her_on(her: Target) -> void:
	var feet: Vector3 = her.global_position
	var now: Place = Place.GANGWAY if gangway.has_point(feet) else Place.HUT if hut.has_point(feet) else Place.ELSEWHERE
	var goes_past: bool = ((now == Place.HUT and _comes_from == Place.GANGWAY)
			or (now == Place.ELSEWHERE and _comes_from == Place.HUT))
	if now != Place.HUT or _comes_from == Place.UNKNOWN:
		_comes_from = now
	if goes_past and not _has_sent_her:
		_has_sent_her = true
		var shouts_first: bool = not _to_say.is_empty() and _to_say[0].line == CRACK_LINES[0]
		_let_wait(RUN_LINE, 0.0, 1 if shouts_first else 0)


## She repeats to herself what he has told her about the ways. If the first reminder is late, only the
## second one comes.
func _remind_her(since_crack_s: float) -> void:
	if since_crack_s >= BALANCE.hurry_second_s and _hurries < 2:
		_hurries = 2
		_say_again(SECOND_HURRY)
	elif since_crack_s >= BALANCE.hurry_first_s and _hurries < 1:
		_hurries = 1
		_say_again(FIRST_HURRY)


## After the truth. After the last word she has a moment to look at the hall, and the water has to have done
## its work there before the picture goes dark. Ostap needs a minute for the way to the hall. Until she has
## talked to him the end waits for him, and then a while for her. After the silence the end is not decided
## here: see Rescue.
func _go_on_to_the_end(her: Target, delta: float) -> void:
	_is_back = _is_back or _zone == HALL
	if not _is_back:
		return
	_back_s += delta
	var is_settled: bool = (QuestState.knows(TOLD_HOW_IT_ENDED) and not _somebody_talks()
			and not WaterSystem.is_moving())
	var enough_s: float = BALANCE.ending_after_talk_s
	var ostap: Character = _find_character(OSTAP)
	if ostap != null and not QuestState.knows(OSTAP_TOLD):
		enough_s = BALANCE.ending_waits_for_ostap_s
		if not _has_come(ostap):
			is_settled = false
		elif not _somebody_talks() and not VoicePlayer.is_busy() and _can_be_heard(ostap, her):
			_say(OSTAP_CAME_LINES)
	_settled_s = _settled_s + delta if is_settled else 0.0
	var is_time: bool = _settled_s >= enough_s or _back_s >= BALANCE.ending_latest_s
	# Nor in the middle of a rumour.
	if is_time and not _somebody_talks() and not VoicePlayer.is_busy():
		QuestState.end_level()


func _has_come(ostap: Character) -> bool:
	return not ostap.is_on_the_way() and Zone.number_at(get_tree(), ostap.global_position) == HALL


# Lines


## The lines of an event. They follow one another as soon as nobody else speaks, but not before
## "after_s". What still waited from before is dropped. Each line is said once in a game.
func _say(lines: Array[StringName], after_s: float = 0.0) -> void:
	_to_say.clear()
	for line: StringName in lines:
		if not QuestState.has_heard(line):
			_let_wait(line, after_s)


## None of them begins during a ring, neither this one nor a later one.
func _say_after_ring(lines: Array[StringName]) -> void:
	_say(lines)
	for cue: Cue in _to_say:
		cue.after_ring = true


func _say_again(line: StringName, after_s: float = 0.0) -> void:
	_to_say.clear()
	_let_wait(line, after_s)


## Behind all others that wait, or at this place among them. A line that is not in the data is an error. The
## story goes on without it.
func _let_wait(line: StringName, after_s: float, at: int = -1) -> void:
	if Lines.find(line) == null:
		push_error("Story: there is no line \"%s\"" % line)
		return
	var cue: Cue = Cue.new()
	cue.line = line
	cue.wait_s = after_s
	_to_say.insert(_to_say.size() if at < 0 else at, cue)


func _go_on_speaking(her: Target, delta: float) -> void:
	_is_beginning = false
	_until_silent_s = maxf(_until_silent_s - delta, 0.0)
	for cue: Cue in _to_say:
		cue.wait_s -= delta
	if _is_in_conversation:
		# She talks about something else now.
		_to_say.clear()
	if _to_say.is_empty() or VoicePlayer.is_talking() or VoicePlayer.is_asking():
		return
	var cue: Cue = _to_say[0]
	if cue.wait_s > 0.0 or (cue.after_ring and _until_silent_s > 0.0):
		return
	_to_say.pop_front()
	var line: StringName = cue.line
	if line == ONLY_AT_GATES and _zone != SLUICE:
		return
	var speaker: Node3D = her.get_parent() as Node3D
	if Lines.find(line).speaker != HEROINE:
		speaker = _find_character(Lines.find(line).speaker)
		if not _can_be_heard(speaker, her):
			return
	_sounds = line
	VoicePlayer.play(line, speaker)


func _find_character(who: StringName) -> Character:
	for node: Node in get_tree().get_nodes_in_group(Character.GROUP):
		if (node as Character).who == who:
			return node as Character
	return null


func _can_be_heard(speaker: Node3D, her: Target) -> bool:
	return speaker != null and speaker.global_position.distance_to(her.global_position) < BALANCE.voice_heard_m


func _fall_silent() -> void:
	_to_say.clear()
	if not _sounds.is_empty():
		_sounds = &""
		VoicePlayer.break_off()


func _on_line_ended(line: StringName) -> void:
	if line == _sounds:
		_sounds = &""


# What QuestState tells


func _on_saving(save: SaveGame) -> void:
	save.since_offer_s = _since_offer_s
	_floors.write_to(save)


func _on_loaded(save: SaveGame) -> void:
	_since_offer_s = save.since_offer_s
	_floors.read_from(save)


func _on_checkpoint_restored(_restored_stage: int, _place: Transform3D) -> void:
	_fall_silent()
	_begin_anew()
	_zone = 0
	_quiet_s = 0.0


func _on_bell_rang(duration: float) -> void:
	_until_silent_s = duration + after_ring_s


## What was still to say about the crack is over. After the truth the bell rings in the next tick, and both
## speak as soon as they can be understood: he after the first ring, and she after the second one, because
## the pause is too short for both. After the silence she speaks when the water has torn the dam open and the
## first noise of that is over.
func _on_choice_made(choice: StringName) -> void:
	_fall_silent()
	if choice == QuestState.TRUTH:
		_say_after_ring(TRUTH_LINES)
	else:
		_say(SILENCE_LINES, BALANCE.dam_tears_after_silence_s + crack_is_loud_s)
