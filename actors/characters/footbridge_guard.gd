class_name FootbridgeGuard
extends Character
## The guard before the gate of the footbridge. He speaks first and asks for the colour of
## today's water mark. After the right answer he gives her the mission: what troubles the station,
## what she has to find out and whom to ask first. Then he opens the gate with
## &"water_mark_answered". Whoever leaves in the middle hears it when she comes back, without the
## question. After a wrong answer he does not ask again until she has been at the marks on the
## tunnel wall.
## Whoever comes with a weapon in the hands is told once to put it away, and is asked then.
##
## In a surge the footbridge is flooded, and he waits high up in the tunnel. There he asks
## nothing and speaks only of the water, also while it falls.

const ANSWERED: StringName = &"water_mark_answered"
## She has named the right colour, and the mission follows.
const NAMED: StringName = &"mark_was_named"
const SENDS_BACK: StringName = &"guard_wrong"
const TO_A_WEAPON: StringName = &"guard_weapon_01"
const MARKS_GROUP: StringName = &"water_marks"
## The markers of zone 2 for his two places. Without them he keeps those of characters.tscn.
const PLACE: String = "GuardPlace"
const PLACE_IN_SURGE: String = "GuardPlaceSurge"

var _greets: bool = true
## He has not spoken of the weapon since she came or drew it.
var _warns: bool = true
## She has given a wrong answer and has not looked at the marks since.
var _has_to_look: bool = false


func _ready() -> void:
	super()
	_talk.answer_given.connect(_on_answer_given)


func _live(delta: float) -> void:
	super(delta)
	var her: Target = Target.find_player(get_tree())
	if her == null or QuestState.knows(ANSWERED):
		return
	if _has_to_look and _has_looked(her):
		_has_to_look = false
	var distance: float = her.global_position.distance_to(global_position)
	if distance > BALANCE.talk_ends_at_m or is_on_the_way():
		_greets = true
		_warns = true
		return
	if her.holds_weapon:
		# He asks as soon as it is gone, also if it has ended his question.
		_greets = true
	else:
		_warns = true
	var has_to_speak: bool = _warns if her.holds_weapon else _greets
	if not has_to_speak or distance > BALANCE.guard_greets_at_m or not _is_free() or not _wants_to_ask():
		return
	if her.holds_weapon:
		_warns = false
		_talk.say(TO_A_WEAPON, her.get_parent() as Node3D, true)
	else:
		_greets = false
		begin_talk(her.get_parent() as Node3D)


## Up in the tunnel the footbridge is still flooded, whatever the water does.
func choose_talk() -> Talks.Talk:
	if _is_up:
		return _whose_turn(Talks.get_all().filter(func(talk: Talks.Talk) -> bool:
				return talk.who == who and talk.water == Lines.name_of(WaterSystem.State.SURGE)))
	var talk: Talks.Talk = super()
	return Talks.find(SENDS_BACK) if _has_to_look and not talk.answers.is_empty() else talk


## His question, or the mission after the right answer. He begins neither up in the tunnel.
func _wants_to_ask() -> bool:
	return not _is_up and not _has_to_look and (QuestState.knows(NAMED) or not choose_talk().answers.is_empty())


func _has_looked(her: Target) -> bool:
	return get_tree().get_nodes_in_group(MARKS_GROUP).any(func(mark: Node) -> bool:
		return her.eyes.distance_to((mark as Node3D).global_position) < BALANCE.water_marks_seen_at_m)


func _on_answer_given(answer: Talks.Answer) -> void:
	_has_to_look = not NAMED in Talks.find(answer.then).get_facts()


func _set_places() -> void:
	for zone: Node in get_tree().get_nodes_in_group(Zone.GROUP):
		var place: Node3D = zone.find_child(PLACE, true, false) as Node3D
		if place != null:
			global_transform = place.global_transform
		var in_surge: Node3D = zone.find_child(PLACE_IN_SURGE, true, false) as Node3D
		if in_surge != null and not way.is_empty():
			way[-1].global_transform = in_surge.global_transform
	super()
