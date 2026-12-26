class_name Summons
extends Node
## Lets a resident tell the player that Hnat looks for her, if she has been in the station for some
## minutes and has not talked to him: without his offer there is no drought, and the story would not
## go on. It is a child of the CrowdDirector and asks it for the residents.
##
## The line comes from the nearest resident who has its voice, is said like a whisper but aloud, and
## comes again after a while. A conversation, an answer that is awaited and a drawn weapon go first.

const BALANCE: Balance = preload("res://data/balance.tres")
const STAGE: int = 2
## What she knows once she has heard his offer.
const OFFER: StringName = &"hnat_pays_for_the_answer"
const LINE: StringName = &"resident_1_calls_01"
const LOUDER_DB: float = 5.0
## If nobody could speak when it was time, the next look round comes after this time.
const LOOK_AGAIN_S: float = 0.25
## Nobody has talked for so long. It is longer than the breath between two parts of a conversation.
const QUIET_S: float = 1.8

var _until_call_s: float = BALANCE.summons_first_s
var _quiet_s: float = 0.0
## Who calls to her now, or null.
var _speaker: Resident

@onready var _director: CrowdDirector = get_parent() as CrowdDirector


func _ready() -> void:
	VoicePlayer.line_ended.connect(_on_line_ended)
	QuestState.checkpoint_restored.connect(_on_checkpoint_restored)


## The VoicePlayer outlives the level, and would go on with the line.
func _exit_tree() -> void:
	_break_off()


func _physics_process(delta: float) -> void:
	var started: int = Time.get_ticks_usec()
	advance(delta)
	_director.count_usec(Time.get_ticks_usec() - started)


## Counts delta seconds, and lets somebody call to her when it is time. Called every physics step;
## tests call it directly.
func advance(delta: float) -> void:
	if _speaker != null and not _speaker.mood in [Resident.Mood.ROUTINE, Resident.Mood.WATCHING]:
		_break_off()
	if QuestState.get_stage() != STAGE or QuestState.knows(OFFER):
		_until_call_s = BALANCE.summons_first_s
		_quiet_s = 0.0
		return
	var her: Target = Target.find_player(get_tree())
	if her == null:
		return
	_until_call_s -= delta
	var is_quiet: bool = not (VoicePlayer.is_talking() or VoicePlayer.is_asking() or her.holds_weapon)
	_quiet_s = _quiet_s + delta if is_quiet else 0.0
	if _until_call_s <= 0.0 and _quiet_s >= QUIET_S:
		_until_call_s = LOOK_AGAIN_S
		_look_round(her)


## The VoicePlayer refuses while the bell rings or a rumour is not over. Then the next look round
## tries again.
func _look_round(her: Target) -> void:
	var line: Lines.Line = Lines.find(LINE)
	if line == null:
		push_error("Summons: there is no line \"%s\"" % LINE)
		_until_call_s = BALANCE.summons_again_s
		return
	var nearest: Resident = null
	var least: float = BALANCE.rumour_heard_m
	for resident: Resident in _director.get_residents():
		if resident.voice == line.speaker and resident.can_speak():
			var way_m: float = resident.get_position().distance_to(her.global_position)
			if way_m < least:
				least = way_m
				nearest = resident
	if nearest != null and VoicePlayer.play_whisper(LINE, nearest.figure, LOUDER_DB) > 0.0:
		_speaker = nearest
		_speaker.is_speaking = true
		_until_call_s = BALANCE.summons_again_s


func _break_off() -> void:
	if _speaker != null:
		VoicePlayer.break_off_rumour()


func _on_line_ended(id: StringName) -> void:
	if id == LINE and _speaker != null:
		_speaker.is_speaking = false
		_speaker = null


func _on_checkpoint_restored(_stage: int, _place: Transform3D) -> void:
	_break_off()
