class_name Rescue
extends Node3D
## The end of the story in the hall, after either choice: Hnat speaks to her, she says nothing, and this node ends
## the level (QuestState.end_level()). Ending tells the rest.
##
## After the truth she comes back by the upper walkway. While she is on it the water rushes up, and when she opens the
## door it stands close under the middle tier. He meets her right behind the door, and she stops before him: the
## people are saved because the bell rang, nobody knows where Ostap is, and very much water has gone on to Stari
## Mlyny. Whoever is in the hall and does not come to the door stands before him after a short dark. So does whoever
## has gone by the long tunnel instead, behind Ostap: the flood fills the corridor at its end, where a swimmer cannot
## break the thin brickwork.
##
## After the silence she has dropped through the thin brickwork into the water of the hall and does not know how
## to get out. Hnat calls her from the side of the water marks and shines his lantern at her. When she has swum to
## him she sees the mark, he pulls her out, says that not everybody got away because no bell rang, and that the
## water has gone on through the tunnel to Stari Mlyny, where nobody knows who will be saved, and asks what has
## happened. Whoever does not find the way to him stands beside him after a while all the same, after a short dark:
## rescue_latest_s after she has come into the hall, or earlier if she has climbed the long ladder to the middle
## tier. He calls her there too, but in a surge no stairs lead from there to him, only that ladder. If she comes no
## nearer to him for rescue_from_above_s, the picture goes dark. As long as she has not been down at the water she
## can still speak with the others up there.
##
## His talk can be skipped with E like any other, and then the level ends the sooner. His calls cannot.
##
## From the moment she stands before the door, or is down at the water, nothing can happen to her any more: nobody
## sees, hunts or hits her, she has all the air she needs, and nobody else speaks.
##
## What he does is in actors/characters/hnat.gd, and what happens to her in player/player_rescue.gd. Both
## listen to the signals of this node. Only its own places and times are here.

## She is in the hall, or stands in the opening of the end wall above it.
signal saw_her
## Nothing can happen to her from now on.
signal spared_her
## He takes her: she will stand at "to" and look along its -z.
signal took_her(how: How, to: Transform3D)

enum How {
	## Out of the water, by the hand.
	BY_THE_HAND,
	## She has come over the deck, and stops before him.
	ON_FOOT,
	## While the picture is dark.
	IN_THE_DARK,
}
## CALLING is only after the silence, and MEETING only after the truth.
enum Part { WAITING, CALLING, MEETING, TAKING, FADING, TALKING, SILENT, OVER }

const BALANCE: Balance = preload("res://data/balance.tres")
## The player finds this node by it.
const GROUP: StringName = &"rescue"
const HALL: int = 3
const WALKWAY: int = 7
const HNAT: StringName = &"hnat"

const CALL_LINES: Array[StringName] = [&"hnat_calls_01", &"hnat_calls_02"]
const ASTRAY_LINE: StringName = &"hnat_calls_03"
const TAKES_LINE: StringName = &"hnat_rescue_01"
const TALK_LINES: Dictionary[StringName, Array] = {
	QuestState.TRUTH: [&"hnat_meets_01", &"hnat_meets_02", &"hnat_meets_03", &"hnat_meets_04", &"hnat_meets_05"],
	QuestState.SILENCE: [&"hnat_rescue_02", &"hnat_rescue_04", &"hnat_rescue_03"],
}

## The movement of his clip "pull_out": how long it takes, when his hand has hers, and when she stands. It is
## as long as in tools/blender/figures/clips.py.
const PULL_S: float = 3.6
const HAS_HAND_S: float = 1.1
const STANDS_S: float = 2.8
## Over the deck she comes to a stand before him in this time.
const STOPS_S: float = 0.8
## The dark moment: until the picture is dark, how long it stays so, and until it is there again.
const DARKENS_S: float = 0.6
const DARK_S: float = 0.5
const OPENS_S: float = 0.9
## Up on the tiers her way to him is measured so often, and she comes nearer if it is shorter by so much.
const MEASURES_EVERY_S: float = 0.5
const NEARER_M: float = 0.3
## He goes on speaking so long after she has come to a stand.
const BREATH_S: float = 0.4
## A swimmer hangs in the water less deep than she wades into it, by not more than this.
const AFLOAT_M: float = 0.15

## After the silence: the opening in the end wall, from where she sees the light for the first time. It begins behind the thin
## brickwork: while that stands she cannot be in here. Global.
@export var opening: AABB = AABB()
## After the truth: the corridor before the thin brickwork, at the end of the long tunnel. Global.
@export var corridor: AABB = AABB()
## Whoever stands higher than this is on the middle tier or above it.
@export var up_from_y: float = 5.0

var _part: Part = Part.WAITING
var _time_s: float = 0.0
## How long she has been in the hall, and how long she has been up on the tiers without coming nearer.
var _here_s: float = 0.0
var _up_s: float = 0.0
## The shortest way to him that she has had left up there, and when it is measured the next time.
var _way_left_m: float = INF
var _measures_in_s: float = 0.0
var _is_spared: bool = false
var _how: How = How.BY_THE_HAND
## He has called so often, and is silent for so long.
var _calls: int = 0
var _silent_s: float = INF
## The bell rings for so long yet.
var _until_silent_s: float = 0.0
## The nearest that she has been to him since he called her back the last time.
var _nearest_m: float = INF
var _is_put_there: bool = false

## Where she is taken out of the water, on its surface, and where she stands then.
@onready var _in_water: Marker3D = $InWater
@onready var _beside_him: Marker3D = $BesideHim
## Where she stands before him after the truth.
@onready var _behind_door: Marker3D = $BehindDoor
@onready var _screen: CanvasLayer = $Screen
@onready var _dark: ColorRect = $Screen/Dark


func _enter_tree() -> void:
	add_to_group(GROUP)


func _ready() -> void:
	_screen.hide()
	QuestState.checkpoint_restored.connect(_on_checkpoint_restored)
	QuestState.bell_rang.connect(func(duration: float) -> void: _until_silent_s = duration)


func _physics_process(delta: float) -> void:
	if QuestState.get_choice().is_empty() or QuestState.is_ended():
		return
	_time_s += delta
	_until_silent_s = maxf(_until_silent_s - delta, 0.0)
	match _part:
		Part.WAITING:
			_wait_for_her()
		Part.CALLING:
			_go_on_calling(delta)
		Part.MEETING:
			_let_her_come(delta)
		Part.TAKING:
			_let_her_stand(STANDS_S if _how == How.BY_THE_HAND else STOPS_S)
		Part.FADING:
			_go_through_the_dark()
		Part.TALKING:
			if not VoicePlayer.is_talking():
				_begin(Part.SILENT)
		Part.SILENT:
			# He has said everything, and she says nothing.
			if _time_s >= BALANCE.rescue_silence_s:
				_begin(Part.OVER)
				QuestState.end_level()


func get_part() -> Part:
	return _part


## Where she is taken out of the water, on its surface.
func get_place_in_water() -> Vector3:
	return _in_water.global_position


func _begin(part: Part) -> void:
	_part = part
	_time_s = 0.0


## She wants to go back herself, from the pause menu. Nothing else leads back from here.
func _on_checkpoint_restored(_stage: int, _place: Transform3D) -> void:
	if _part != Part.WAITING:
		VoicePlayer.break_off()
	_begin(Part.WAITING)
	_here_s = 0.0
	_up_s = 0.0
	_way_left_m = INF
	_is_spared = false
	_calls = 0
	_silent_s = INF
	_nearest_m = INF
	_screen.hide()


# Until he has her


func _wait_for_her() -> void:
	# She is not found while the picture is dark after a failure.
	var her: Target = Target.find_player(get_tree())
	if her == null:
		return
	var zone: int = Zone.number_at(get_tree(), her.global_position)
	if _is_after_truth():
		var is_shut_in: bool = _is_afloat_in_corridor(her)
		if zone == HALL or is_shut_in:
			_begin(Part.MEETING)
			_here_s = BALANCE.rescue_from_above_s if is_shut_in else 0.0
			saw_her.emit()
			QuestState.end_ringing()
			_spare_her()
		elif zone == WALKWAY:
			WaterSystem.let_flood_rush()
	elif zone == HALL or opening.has_point(her.global_position):
		_begin(Part.CALLING)
		saw_her.emit()


## On her feet she can still break the brickwork.
func _is_afloat_in_corridor(her: Target) -> bool:
	return corridor.has_point(her.global_position) and her.depth_m > BALANCE.swim_from_m - AFLOAT_M


func _is_after_truth() -> bool:
	return QuestState.get_choice() == QuestState.TRUTH


## Where she will stand before him.
func _get_place() -> Transform3D:
	return (_behind_door if _is_after_truth() else _beside_him).global_transform


## Behind the door she is so near to him that he has her with her first steps. Everywhere else the water has to stand
## first where he says that it does.
func _let_her_come(delta: float) -> void:
	_here_s += delta
	WaterSystem.let_flood_rush()
	if _is_near(get_tree().get_first_node_in_group(Target.PLAYER_GROUP) as Target):
		_take(How.ON_FOOT)
	elif _here_s >= BALANCE.rescue_from_above_s and not WaterSystem.is_moving():
		_fade()


func _go_on_calling(delta: float) -> void:
	var her: Target = get_tree().get_first_node_in_group(Target.PLAYER_GROUP) as Target
	_here_s += delta
	var is_up: bool = her.global_position.y > up_from_y
	if is_up:
		_up_s = 0.0 if _comes_nearer(her, delta) else _up_s + delta
	else:
		_spare_her()
	_call_her(her, delta, is_up)
	if _is_in_reach(her):
		_take(How.BY_THE_HAND if her.depth_m > 0.0 else How.ON_FOOT)
	elif _here_s >= BALANCE.rescue_latest_s or (_up_s >= BALANCE.rescue_from_above_s and not _is_in_talk(is_up)):
		_fade()


func _fade() -> void:
	_spare_her()
	_begin(Part.FADING)
	_is_put_there = false
	_screen.show()


func _spare_her() -> void:
	if not _is_spared:
		_is_spared = true
		VoicePlayer.break_off_rumour()
		spared_her.emit()


## Up there she may be in a conversation, which nobody cuts off.
func _is_in_talk(is_up: bool) -> bool:
	return is_up and (VoicePlayer.is_talking() or VoicePlayer.is_asking())


func _is_in_reach(her: Target) -> bool:
	if her.depth_m > 0.0:
		return _level_way(her.global_position, get_place_in_water()) <= BALANCE.rescue_reach_m
	return _is_near(her)


## On her feet, on the same floor.
func _is_near(her: Target) -> bool:
	var place: Vector3 = _get_place().origin
	return (her.is_on_ground and absf(her.global_position.y - place.y) < BALANCE.step_height_m
			and _level_way(her.global_position, place) <= BALANCE.rescue_reach_m)


func _level_way(from: Vector3, to: Vector3) -> float:
	return Vector2(to.x - from.x, to.z - from.z).length()


## On foot, down the ladder and through the water. The way is found anew only now and then.
func _comes_nearer(her: Target, delta: float) -> bool:
	_measures_in_s -= delta
	if _measures_in_s > 0.0:
		return false
	_measures_in_s = MEASURES_EVERY_S
	var navigation: LevelNavigation = get_tree().get_first_node_in_group(LevelNavigation.GROUP) as LevelNavigation
	if navigation == null:
		return false
	var way: PackedVector3Array = navigation.find_path(her.global_position, get_place_in_water())
	if way.is_empty():
		return false
	var left_m: float = 0.0
	for index: int in range(1, way.size()):
		left_m += way[index - 1].distance_to(way[index])
	if left_m > _way_left_m - NEARER_M:
		return false
	_way_left_m = left_m
	return true


## Two calls by turns, and another one as soon as a swimmer goes away from the light.
func _call_her(her: Target, delta: float, is_up: bool) -> void:
	if VoicePlayer.is_busy() or VoicePlayer.is_asking():
		_silent_s = 0.0
		return
	_silent_s += delta
	var way_m: float = _level_way(her.global_position, get_place_in_water())
	_nearest_m = way_m if is_up else minf(_nearest_m, way_m)
	var is_astray: bool = not is_up and way_m > _nearest_m + BALANCE.rescue_astray_m
	if _silent_s < (BREATH_S if is_astray else BALANCE.rescue_call_pause_s) and _calls > 0:
		return
	if is_astray:
		_nearest_m = way_m
		_say(ASTRAY_LINE, BALANCE.rescue_call_louder_db)
	else:
		_say(CALL_LINES[_calls % CALL_LINES.size()], BALANCE.rescue_call_louder_db)
		_calls += 1


func _say(line: StringName, louder_db: float = 0.0, can_be_skipped: bool = false) -> void:
	VoicePlayer.play(line, _find_hnat(), louder_db, can_be_skipped)


func _find_hnat() -> Character:
	for node: Node in get_tree().get_nodes_in_group(Character.GROUP):
		if (node as Character).who == HNAT:
			return node
	return null


# He has her


func _take(how: How) -> void:
	_how = how
	_spare_her()
	_begin(Part.TAKING)
	VoicePlayer.break_off()
	if how == How.BY_THE_HAND:
		_say(TAKES_LINE)
	took_her.emit(how, _get_place())


## Nobody could understand him while the bell rings.
func _let_her_stand(after_s: float) -> void:
	if _time_s >= after_s + BREATH_S and not VoicePlayer.is_talking() and _until_silent_s <= 0.0:
		_talk()


func _talk() -> void:
	_begin(Part.TALKING)
	for line: StringName in TALK_LINES[QuestState.get_choice()]:
		_say(line, 0.0, true)


## Whatever she did, she stands before him when the picture comes back.
func _go_through_the_dark() -> void:
	var opens_s: float = DARKENS_S + DARK_S
	_dark.color.a = clampf(minf(_time_s / DARKENS_S, 1.0 - (_time_s - opens_s) / OPENS_S), 0.0, 1.0)
	if _time_s >= DARKENS_S and not _is_put_there:
		_is_put_there = true
		_how = How.IN_THE_DARK
		VoicePlayer.break_off()
		took_her.emit(_how, _get_place())
	if _time_s >= opens_s + OPENS_S:
		_screen.hide()
		_talk()
