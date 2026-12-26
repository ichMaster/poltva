class_name Whispers
extends Node
## Lets the residents whisper when the water runs away before their eyes for the first time, in stage
## 3. It is a child of the CrowdDirector, which leads them to the rails, and asks it for the people.
##
## The lines are said in the order of data/lines.json, each once in a game, by people around the player
## and from different sides. The first ones come with pauses, those in the middle fall into each other,
## and the last ones have pauses again. A conversation, a line of the story, the bell and a drawn weapon
## go first: then the whispers wait and go on afterwards.
##
## A voice that nobody near her has comes nearer along the rail. The bell is silent while they whisper:
## nobody could understand the last lines.
##
## If she is somewhere else when the water begins to fall, everything waits until she is in the hall or
## can be seen from there. Then only what is still true is said. When nothing is left QuestState learns
## TOLD, which is saved, and the moment does not come again.

const BALANCE: Balance = preload("res://data/balance.tres")
const STAGE: int = 3
const HALL: int = 3
## What QuestState knows when it is over.
const TOLD: StringName = &"station_saw_water_leave"
## These are said of water that runs and of lamps that go out. Once the water stands they hold for
## BALANCE.whisper_holds_s, because nobody can tell at once that it has stopped.
const WHILE_IT_FALLS: Array[StringName] = [
	&"resident_1_whisper_01", &"resident_3_whisper_01", &"resident_3_whisper_02", &"resident_3_whisper_03",
	&"resident_4_whisper_03", &"resident_2_whisper_03",
]
## This one is called out, by somebody who is not right beside her.
const CALLED_OUT: StringName = &"resident_1_whisper_03"
const CALLS_LOUDER_DB: float = 5.0
const CALLS_FROM_M: float = 8.0
## A pause is longer or shorter by up to this.
const PAUSE_VARIES_S: float = 0.35
## When she comes into the hall later, and after a conversation, the bell or a weapon, the next whisper
## comes no sooner than this. It is longer than the breath between two parts of a conversation.
const GOES_ON_AFTER_S: float = 1.8
## So often it looks whether somebody can speak and where she is.
const LOOK_AGAIN_S: float = 0.25
## If nobody within BALANCE.whisper_radius_m has the voice of the next line, then after so long somebody
## says it who can only just be heard, and after the second time another line goes before it.
const LOOKS_FARTHER_AFTER_S: float = 0.5
const WAITS_FOR_VOICE_S: float = 1.25
## If nobody near her can say what is left for so long, it is over.
const GIVES_UP_AFTER_S: float = 14.0
## If nobody with a certain voice stands this near to her, the nearest one comes along the rail.
const COMES_WITHIN_M: float = 7.5
## Who speaks next: somebody is taken for so many metres farther away if they are still on the way to
## the rail, if they come from the side of the one before, or if they have whispered already.
const ON_THE_WAY_M: float = 6.0
const SAME_SIDE_M: float = 6.0
const SAME_PERSON_M: float = 5.0

## With the same number the same events lead to the same whispers after the same pauses.
@export var random_seed: int = 1893

var _random: RandomNumberGenerator = RandomNumberGenerator.new()
var _whispers: Array[Lines.Line] = Lines.get_whispers()
var _until_next_s: float = BALANCE.whisper_first_s
## How long the next line has been waiting for somebody to say it.
var _waited_s: float = 0.0
## Since the water has come to a stand before the eyes of the people. INF if they have not seen it run.
var _stands_s: float = INF
var _is_going_on: bool = false
var _until_look_s: float = 0.0
var _she_is_there: bool = false
var _bell_left_s: float = 0.0
## Who whispers now, by the line, and everybody who has.
var _speakers: Dictionary[StringName, Resident] = {}
var _have_spoken: Array[Resident] = []
## Those who were sent along the rail to her. Nobody is sent twice.
var _sent: Array[Resident] = []
## The direction from her to the one who spoke last.
var _last_side: Vector3 = Vector3.ZERO

@onready var _director: CrowdDirector = get_parent() as CrowdDirector


func _ready() -> void:
	_random.seed = random_seed
	VoicePlayer.line_ended.connect(_on_line_ended)
	QuestState.bell_rang.connect(_on_bell_rang)
	QuestState.checkpoint_restored.connect(_on_checkpoint_restored)


## The VoicePlayer outlives the level, and would go on with the line.
func _exit_tree() -> void:
	_break_off()


func _physics_process(delta: float) -> void:
	var started: int = Time.get_ticks_usec()
	advance(delta)
	_director.count_usec(Time.get_ticks_usec() - started)


## Whether the people have still to speak about the water. Until then they stay at the rails.
func is_due() -> bool:
	return (QuestState.get_stage() == STAGE and WaterSystem.get_state() == WaterSystem.State.DROUGHT
			and not QuestState.knows(TOLD))


## Whether they whisper now, also in the pauses between two lines.
func is_going_on() -> bool:
	return _is_going_on


## Counts delta seconds, and lets somebody whisper when it is time. Called every physics step; tests
## call it directly.
func advance(delta: float) -> void:
	_bell_left_s = maxf(_bell_left_s - delta, 0.0)
	if not is_due():
		_get_ready()
		return
	if WaterSystem.is_moving():
		_stands_s = 0.0
	else:
		_stands_s += delta
	var her: Target = Target.find_player(get_tree())
	if her == null:
		return
	_until_look_s -= delta
	if _until_look_s <= 0.0:
		_until_look_s = LOOK_AGAIN_S
		_she_is_there = _is_there(her)
		if _she_is_there:
			_let_voices_come(her)
	if _is_going_on and _she_is_there:
		QuestState.hold_bell()
	if not _she_is_there:
		_until_next_s = maxf(_until_next_s - delta, GOES_ON_AFTER_S)
	elif _bell_left_s > 0.0 or VoicePlayer.is_talking() or VoicePlayer.is_asking() or her.holds_weapon:
		# The length of a whisper that was broken off does not count any more.
		_until_next_s = GOES_ON_AFTER_S if _speakers.is_empty() else maxf(_until_next_s, GOES_ON_AFTER_S)
	else:
		_until_next_s -= delta
		if _until_next_s <= 0.0:
			_until_next_s = LOOK_AGAIN_S
			_go_on(her)


## The next time begins from the beginning: the water has come back, or she is in another stage.
func _get_ready() -> void:
	_is_going_on = false
	_until_next_s = BALANCE.whisper_first_s
	_waited_s = 0.0
	_stands_s = INF
	_until_look_s = 0.0
	_she_is_there = false
	_sent.clear()


## In the hall, or where somebody who has seen the water run away sees her, for example in the door of
## the bell room.
func _is_there(her: Target) -> bool:
	if Zone.number_at(get_tree(), her.global_position) == HALL:
		return true
	return _director.get_residents().any(func(resident: Resident) -> bool:
			return (resident.has_seen_water()
					and resident.get_position().distance_to(her.global_position) < BALANCE.whisper_radius_m
					and _director.sees(resident, her.eyes)))


## What has not been said and is still true.
func _get_left() -> Array[Lines.Line]:
	return _whispers.filter(func(line: Lines.Line) -> bool:
			return not QuestState.has_heard(line.id) and _is_still_true(line))


## Sends one person for each voice that is still needed and that nobody near her has. One at a time:
## the next one a moment later.
func _let_voices_come(her: Target) -> void:
	var asked: Array[StringName] = []
	for line: Lines.Line in _get_left():
		if line.speaker in asked:
			continue
		asked.append(line.speaker)
		var nearest: Resident = null
		var least: float = INF
		for resident: Resident in _director.get_residents():
			if resident.voice != line.speaker or not resident.has_seen_water() or resident.is_climbing():
				continue
			var is_walking: bool = resident.look == Resident.Look.WALKING
			var way_m: float = (resident.rail if is_walking else resident.get_position()).distance_to(her.global_position)
			if way_m < least:
				least = way_m
				nearest = resident
		if nearest != null and least > COMES_WITHIN_M and nearest.can_whisper() and not nearest in _sent:
			_sent.append(nearest)
			_director.send_along_rail(nearest, her.global_position)
			return


## Says the next line, or ends the moment if none is left.
func _go_on(her: Target) -> void:
	var left: Array[Lines.Line] = _get_left()
	if left.is_empty():
		if _speakers.is_empty():
			_end()
		return
	_waited_s += LOOK_AGAIN_S
	if _waited_s < WAITS_FOR_VOICE_S:
		left.resize(1)
	for line: Lines.Line in left:
		var speaker: Resident = _find_speaker(line, her)
		if speaker != null:
			_say(line, speaker, her)
			return
	if _waited_s > GIVES_UP_AFTER_S:
		_end()


func _is_still_true(line: Lines.Line) -> bool:
	return not line.id in WHILE_IT_FALLS or _stands_s < BALANCE.whisper_holds_s


## Somebody near her with the voice of the line, or null. The nearest one goes first, but not from the
## side from which the last whisper came, nor the same person again.
func _find_speaker(line: Lines.Line, her: Target) -> Resident:
	var best: Resident = null
	var least: float = INF
	var within_m: float = BALANCE.whisper_radius_m if _waited_s < LOOKS_FARTHER_AFTER_S else BALANCE.rumour_heard_m
	for resident: Resident in _director.get_residents():
		if resident.voice != line.speaker or not resident.can_whisper():
			continue
		var way: Vector3 = resident.get_position() - her.global_position
		var cost: float = way.length()
		if cost > within_m:
			continue
		if line.id == CALLED_OUT:
			cost = absf(cost - CALLS_FROM_M)
		cost += SAME_SIDE_M * maxf(_last_side.dot(way.normalized()), 0.0)
		cost += SAME_PERSON_M if resident in _have_spoken else 0.0
		cost += ON_THE_WAY_M if resident.look == Resident.Look.WALKING else 0.0
		if cost < least:
			least = cost
			best = resident
	return best


## The VoicePlayer refuses while two others still whisper or a rumour is not over. Then the next look
## round tries again.
func _say(line: Lines.Line, speaker: Resident, her: Target) -> void:
	var length_s: float = VoicePlayer.play_whisper(
			line.id, speaker.figure, CALLS_LOUDER_DB if line.id == CALLED_OUT else 0.0)
	if length_s == 0.0:
		return
	_is_going_on = true
	_waited_s = 0.0
	speaker.is_speaking = true
	_speakers[line.id] = speaker
	_have_spoken.append(speaker)
	_last_side = (speaker.get_position() - her.global_position).normalized()
	_until_next_s = maxf(length_s + _pause_after(line), LOOK_AGAIN_S)


## The time from the end of a line to the beginning of the next one. Below 0 in the middle, where they
## fall into each other.
func _pause_after(line: Lines.Line) -> float:
	var share: float = _whispers.find(line) / maxf(_whispers.size() - 2.0, 1.0)
	var pause_s: float = lerpf(BALANCE.whisper_pause_s, -BALANCE.whisper_overlap_s, maxf(sin(PI * share), 0.0))
	return pause_s + _random.randf_range(-PAUSE_VARIES_S, PAUSE_VARIES_S)


## Saved at once: the game was saved last when the water began to fall.
func _end() -> void:
	_is_going_on = false
	QuestState.learn(TOLD)
	QuestState.save_game()


func _break_off() -> void:
	if not _speakers.is_empty():
		VoicePlayer.break_off_rumour()


func _on_line_ended(id: StringName) -> void:
	if _speakers.has(id):
		_speakers[id].is_speaking = false
		_speakers.erase(id)


func _on_bell_rang(duration: float) -> void:
	_bell_left_s = maxf(_bell_left_s, duration)


## What was said is not said again. The water stands now, so the rest is what is still true.
func _on_checkpoint_restored(_stage: int, _place: Transform3D) -> void:
	_break_off()
	_get_ready()
