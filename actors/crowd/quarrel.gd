class_name Quarrel
extends Node
## The quarrel at the fish cages, once in a game: Myroslava stands beside one of them for a moment,
## and the woman who tends the fish scolds her. A child of the CrowdDirector, like Rumours, because
## a resident has to stop and turn round for it.
##
## It is a conversation without E. The resident stands still and looks at her, and those around turn
## their heads to whoever speaks. Nothing holds the player: she can walk away in the middle, and then
## the rest is not said. Nor is it if she draws a weapon, if the bell rings or if the water begins to
## move. It is not begun again.

const BALANCE: Balance = preload("res://data/balance.tres")
const LINES: Array[StringName] = [
	&"resident_1_quarrel_01", &"myroslava_quarrel_01", &"resident_1_quarrel_02",
	&"myroslava_quarrel_02", &"resident_1_quarrel_03",
]
## The voice of whoever begins it.
const VOICE: StringName = &"resident_1"
const HEROINE: StringName = &"myroslava"
## The stage before the drought.
const STAGE: int = 2
## The places on the quays where the cages are tended begin with this in data/crowd.json. They are used
## only while there is water in the canal.
const AT_CAGES: String = "cage_"
## Whoever is so near to such a place tends the fish there.
const AT_PLACE_M: float = 0.5
## She keeps still below this speed, metres per second.
const STILL_M_S: float = 0.1

## Those who are no farther from the quarrel than this turn their heads.
@export var heard_within_m: float = 5.0
## So long after the end they still look, and the heads have the time to turn back.
@export var looks_after_s: float = 1.5

var _cages: PackedVector3Array = []
var _stands_s: float = 0.0
## Who quarrels with her now. Null while nobody does.
var _resident: Resident
var _onlookers: Array[Resident] = []
var _looks_left_s: float = 0.0
## The lines that are not over yet, the one that sounds first.
var _left: Array[StringName] = []
var _sounds: StringName = &""

@onready var _director: CrowdDirector = get_parent() as CrowdDirector


func _ready() -> void:
	VoicePlayer.line_began.connect(_on_line_began)
	VoicePlayer.line_ended.connect(_on_line_ended)
	QuestState.bell_rang.connect(func(_duration: float) -> void: break_off())
	QuestState.checkpoint_restored.connect(func(_stage: int, _place: Transform3D) -> void: break_off())


## The VoicePlayer outlives the level, and would go on with the lines.
func _exit_tree() -> void:
	break_off()


func _physics_process(delta: float) -> void:
	var started: int = Time.get_ticks_usec()
	_go_on(delta)
	_director.count_usec(Time.get_ticks_usec() - started)


func is_going_on() -> bool:
	return _resident != null


## Falls silent at once.
func break_off() -> void:
	if _resident == null:
		return
	_end()
	VoicePlayer.break_off()


func _go_on(delta: float) -> void:
	var her: Target = Target.find_player(get_tree())
	if _resident != null:
		if _left.is_empty():
			_end()
		elif not _can_go_on(her):
			break_off()
	else:
		# Whoever has just listened to somebody stands there anew.
		_stands_s = _stands_s + delta if her != null and _is_time() and _stands_at_fish(her) else 0.0
		if _stands_s >= BALANCE.quarrel_after_s:
			_begin(her)
	_turn_heads(her, delta)


## At the working level, before the drought, and once.
func _is_time() -> bool:
	return (QuestState.get_stage() == STAGE and _is_calm() and not QuestState.has_heard(LINES[0])
			and not VoicePlayer.is_busy() and not VoicePlayer.is_asking())


func _is_calm() -> bool:
	return WaterSystem.get_state() == WaterSystem.State.WORKING and not WaterSystem.is_moving()


func _stands_at_fish(her: Target) -> bool:
	return (her.velocity.length() < STILL_M_S and not her.holds_weapon and not _is_with_character(her)
			and _get_cages().any(func(cage: Vector3) -> bool:
				return cage.distance_to(her.global_position) <= BALANCE.quarrel_at_fish_m))


## She has come to talk to somebody with a name. During a quarrel E would do nothing there.
func _is_with_character(her: Target) -> bool:
	return get_tree().get_nodes_in_group(Character.GROUP).any(func(character: Node) -> bool:
			return (character as Character).global_position.distance_to(her.global_position) <= BALANCE.reach_m)


func _begin(her: Target) -> void:
	_resident = _find_who_scolds(her)
	if _resident == null:
		return
	_onlookers = _director.get_residents().filter(func(resident: Resident) -> bool:
			return (resident != _resident and not resident.is_hidden
					and resident.get_position().distance_to(_resident.get_position()) < heard_within_m))
	_resident.is_listening = true
	_left = LINES.duplicate()
	for line: StringName in LINES:
		VoicePlayer.play(line, her.get_parent() as Node3D if _is_hers(line) else _resident.figure as Node3D)


## The nearest of those who tend the fish and have the voice for it.
func _find_who_scolds(her: Target) -> Resident:
	var found: Resident = null
	for resident: Resident in _director.get_residents():
		if resident.voice != VOICE or not resident.can_speak() or not _tends_fish(resident):
			continue
		var distance: float = resident.get_position().distance_to(her.global_position)
		if distance < BALANCE.quarrel_ends_at_m and (
				found == null or distance < found.get_position().distance_to(her.global_position)):
			found = resident
	return found


func _tends_fish(resident: Resident) -> bool:
	return _get_cages().any(func(cage: Vector3) -> bool:
			return cage.distance_to(resident.get_position()) < AT_PLACE_M)


## The director reads the schedule after its children are ready.
func _get_cages() -> Array:
	if _cages.is_empty():
		for place: CrowdSchedule.Place in _director.schedule.get_places():
			if String(place.id).begins_with(AT_CAGES) and place.open_in == 1 << WaterSystem.State.WORKING:
				_cages.append(place.position)
	return Array(_cages)


func _can_go_on(her: Target) -> bool:
	return (her != null and not her.holds_weapon and _is_calm() and VoicePlayer.is_talking()
			and _resident.mood == Resident.Mood.ROUTINE
			and her.global_position.distance_to(_resident.get_position()) <= BALANCE.quarrel_ends_at_m)


func _end() -> void:
	_resident.is_speaking = false
	_resident.is_listening = false
	_onlookers.append(_resident)
	_resident = null
	_left.clear()
	_sounds = &""
	_looks_left_s = looks_after_s


## The head of the one who scolds follows her eyes, and the mouth moves with the voice. The others
## look at whoever speaks. Only near figures have a head that turns.
func _turn_heads(her: Target, delta: float) -> void:
	if _resident == null:
		_looks_left_s = maxf(_looks_left_s - delta, 0.0)
		for resident: Resident in _onlookers:
			_turn_head(resident, Vector3.ZERO, false, delta)
			resident.figure.speak(false, delta)
		if _looks_left_s == 0.0:
			_onlookers.clear()
		return
	if her == null:
		return
	_turn_head(_resident, her.eyes, true, delta)
	_resident.figure.speak(_resident.is_speaking, delta)
	var speaker: Vector3 = _resident.get_position() + Vector3.UP * Rumours.FACE_M if _resident.is_speaking else her.eyes
	for resident: Resident in _onlookers:
		_turn_head(resident, speaker, resident.mood == Resident.Mood.ROUTINE, delta)


func _turn_head(resident: Resident, to: Vector3, is_wanted: bool, delta: float) -> void:
	if resident.figure.is_close:
		resident.figure.watch(to, delta, is_wanted)


func _is_hers(line: StringName) -> bool:
	return Lines.find(line).speaker == HEROINE


func _on_line_began(id: StringName) -> void:
	if _resident != null and not _left.is_empty() and _left[0] == id:
		_sounds = id
		_resident.is_speaking = not _is_hers(id)
		_resident.is_listening = _is_hers(id)


func _on_line_ended(id: StringName) -> void:
	if _resident != null and id == _sounds:
		_left.pop_front()
		_sounds = &""
