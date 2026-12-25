class_name Rumours
extends Node
## Lets the residents near the player tell what they have heard. It is a child of the
## CrowdDirector and asks it for the residents.
##
## Each rumour is told once before any is told again. A new one that waited for a water state or
## for something the player has learned comes first, because it answers to what has happened.
##
## How her choice has ended goes before everything else: until she has heard each of these lines
## once, nobody tells anything else. Another rumour first would put it off by a whole pause, and
## she has little time left in the hall.

const BALANCE: Balance = preload("res://data/balance.tres")
## If nobody could speak when the pause was over, the next look round comes after this time.
const LOOK_AGAIN_S: float = 0.25
## Physics layers of the ground and of moving ground. Nobody is seen through them.
const SOLID: int = 1 | 2
## Height of a face in the model of a figure.
const FACE_M: float = 1.55

## With the same number the same events lead to the same rumours after the same pauses.
@export var random_seed: int = 1893

var _random: RandomNumberGenerator = RandomNumberGenerator.new()
var _rumours: Array[Lines.Line] = Lines.get_rumours()
var _pause_s: float = 0.0
## The round in which a rumour was told last. One that was never told is not in here.
var _told_in: Dictionary[StringName, int] = {}
var _round: int = 1
var _last: StringName = &""
## What is being told, and by whom. Both are null while nobody tells anything.
var _line: Lines.Line
var _speaker: Resident
## The line is over. Whether it was told to its end is seen in the next step.
var _has_ended: bool = false

@onready var _director: CrowdDirector = get_parent() as CrowdDirector


func _ready() -> void:
	_random.seed = random_seed
	_begin_pause()
	VoicePlayer.line_began.connect(_on_line_began)
	VoicePlayer.line_ended.connect(_on_line_ended)
	QuestState.checkpoint_restored.connect(_on_checkpoint_restored)


## The VoicePlayer outlives the level, and would go on with the line.
func _exit_tree() -> void:
	_break_off()


func _physics_process(delta: float) -> void:
	var started: int = Time.get_ticks_usec()
	advance(delta)
	_director.count_usec(Time.get_ticks_usec() - started)


## Counts delta seconds of the pause between two rumours, and lets somebody speak when it is
## over. Called every physics step; tests call it directly.
func advance(delta: float) -> void:
	if _line != null:
		_follow_line()
	elif VoicePlayer.is_busy() or VoicePlayer.is_asking():
		# A rumour right after the last word of a conversation would sound like a part of it.
		_pause_s = maxf(_pause_s, BALANCE.rumour_shortest_pause_s)
	else:
		_pause_s -= delta
		if _pause_s <= 0.0:
			_pause_s = LOOK_AGAIN_S
			_look_round()


## The rumours of a voice that can be told now: the water and the facts fit.
func allowed_for(voice: StringName) -> Array[Lines.Line]:
	return _rumours.filter(func(line: Lines.Line) -> bool: return line.speaker == voice and _is_allowed(line))


## While the water moves, its state names where it is going. What people say about a state is
## true only when the water has come there.
func _is_allowed(line: Lines.Line) -> bool:
	return Lines.is_allowed(line) and (line.water == Lines.ANY or not WaterSystem.is_moving())


func _begin_pause() -> void:
	_pause_s = _random.randf_range(BALANCE.rumour_shortest_pause_s, BALANCE.rumour_longest_pause_s)


# Choosing


## Lets somebody near the player tell a rumour, if there is anybody who can.
func _look_round() -> void:
	var player: Target = Target.find_player(get_tree())
	if player == null or player.holds_weapon:
		return
	var near: Array[Resident] = _find_near(player)
	if near.is_empty():
		return
	var lines: Array[Lines.Line] = _find_next().filter(func(line: Lines.Line) -> bool:
			return near.any(func(resident: Resident) -> bool: return resident.voice == line.speaker))
	if lines.any(_has_conditions):
		lines = lines.filter(_has_conditions)
	for resident: Resident in near:
		var own: Array[Lines.Line] = lines.filter(func(line: Lines.Line) -> bool: return line.speaker == resident.voice)
		if not own.is_empty():
			_tell(own[_random.randi_range(0, own.size() - 1)], resident)
			return


## Those around the player who can speak: first those whom she sees, and of these the nearest.
func _find_near(player: Target) -> Array[Resident]:
	var ranks: Dictionary[Resident, float] = {}
	for resident: Resident in _director.get_residents():
		if not resident.can_speak():
			continue
		var distance: float = resident.get_position().distance_to(player.global_position)
		if distance <= BALANCE.rumour_radius_m:
			ranks[resident] = distance if _is_seen(resident) else distance + BALANCE.rumour_radius_m
	var near: Array[Resident] = ranks.keys()
	near.sort_custom(func(one: Resident, other: Resident) -> bool: return ranks[one] < ranks[other])
	return near


## Whether the face of this person is in the picture, with nothing solid in front of it.
func _is_seen(resident: Resident) -> bool:
	var camera: Camera3D = get_viewport().get_camera_3d()
	var face: Vector3 = resident.figure.to_global(Vector3.UP * FACE_M)
	if camera == null or not camera.is_position_in_frustum(face):
		return false
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(camera.global_position, face, SOLID)
	return camera.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


## The rumours that are due, of all voices: allowed now, and not told for the most rounds. As long
## as there is news, nothing else is due.
func _find_next() -> Array[Lines.Line]:
	var allowed: Array[Lines.Line] = _rumours.filter(func(line: Lines.Line) -> bool:
			return line.id != _last and _is_allowed(line))
	if not QuestState.get_choice().is_empty():
		var news: Array[Lines.Line] = allowed.filter(_is_news)
		if not news.is_empty():
			return news
	var least: int = _round
	for line: Lines.Line in allowed:
		least = mini(least, _told_in.get(line.id, 0))
	# When all of them have been told in this round, the next one begins.
	_round = maxi(_round, least + 1)
	return allowed.filter(func(line: Lines.Line) -> bool: return _told_in.get(line.id, 0) == least)


## How it has ended, and she has not heard it yet. The saved game remembers what she has heard.
func _is_news(line: Lines.Line) -> bool:
	return not QuestState.has_heard(line.id) and QuestState.CHOICE_FACTS[QuestState.get_choice()] in line.requires


func _has_conditions(line: Lines.Line) -> bool:
	return line.water != Lines.ANY or not line.requires.is_empty()


# Telling


## The VoicePlayer refuses while the bell rings. Then the next look round tries again.
func _tell(line: Lines.Line, resident: Resident) -> void:
	_line = line
	_speaker = resident
	_has_ended = false
	if not VoicePlayer.play_rumour(line.id, resident.figure):
		_line = null
		_speaker = null


## Whoever is hushed or flees says no more. During the bell the line only pauses.
func _follow_line() -> void:
	var is_silenced: bool = _speaker.mood not in [Resident.Mood.ROUTINE, Resident.Mood.WATCHING]
	if is_silenced:
		_break_off()
	elif _has_ended:
		# A conversation that begins breaks off a rumour, too.
		_end(not VoicePlayer.is_talking())


## Ends the line in the middle. It counts as not told.
func _break_off() -> void:
	if _line != null:
		if not _has_ended:
			VoicePlayer.break_off_rumour()
		_end(false)


func _end(was_told: bool) -> void:
	if was_told:
		_told_in[_line.id] = _round
		_last = _line.id
	_speaker.is_speaking = false
	_line = null
	_speaker = null
	_begin_pause()


func _on_line_began(id: StringName) -> void:
	if _line != null and id == _line.id:
		_speaker.is_speaking = true


func _on_line_ended(id: StringName) -> void:
	if _line != null and id == _line.id:
		_speaker.is_speaking = false
		_has_ended = true


## She is somewhere else now, and nobody speaks to her for a while.
func _on_checkpoint_restored(_stage: int, _place: Transform3D) -> void:
	_break_off()
	_begin_pause()
