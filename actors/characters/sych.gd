class_name Sych
extends MapSeller
## The man who sits in the dark corner beside the mouth of the tunnel, where she comes into the
## hall, and sells maps from a crate. He speaks first: he calls her when she comes near, and once
## more some seconds later if she has not come to him. Then he lets her go. He calls nobody who
## has talked to him or bought a map from him, and nobody with a weapon in the hands. He never
## calls while somebody else speaks or while the bell rings.
##
## In a surge his corner is flooded. He takes his maps along and sits in the dark at the end of
## the middle tier, where he sells nothing. The water stands high after the choice too, so she finds
## him there at the end of the story.

const CALLS: Array[StringName] = [&"sych_call_01", &"sych_call_02"]
## She has heard of his maps, from himself or because she has bought one.
const SELLS: StringName = &"sych_sells_maps"
## Where his mouth is while he sits, from the feet.
const MOUTH: Vector3 = Vector3(0.0, 1.05, 0.22)
## What the others do on their feet, he does on his seat.
const SITTING: Dictionary[StringName, StringName] = {&"idle": &"huddle", &"talk": &"huddle_talk"}

## She has been near enough for the first call.
var _has_seen_her: bool = false
## Time since the first call was over, counted while she can be called.
var _silent_s: float = 0.0

@onready var _maps: Node3D = $MapOffer/Maps


func _ready() -> void:
	# The crate stays where it is when he goes. In a game that begins with a surge he goes at once.
	_offer.top_level = true
	super()
	($Mouth as Node3D).position = MOUTH


func _live(delta: float) -> void:
	super(delta)
	var is_here: bool = _is_at_his_crate()
	_offer.enabled = is_here
	_maps.visible = is_here
	_call_her(delta)


func get_clip() -> StringName:
	var clip: StringName = super()
	return SITTING.get(clip, clip)


func _is_at_his_crate() -> bool:
	return not _is_up and not is_on_the_way()


## He keeps his seat, and only his head follows her.
func _wanted_heading(her: Target) -> float:
	return super(her) if is_on_the_way() else _headings[1 if _is_up else 0]


func _call_her(delta: float) -> void:
	if QuestState.knows(SELLS) or QuestState.has_heard(CALLS[1]) or not _is_at_his_crate():
		return
	var her: Target = Target.find_player(get_tree())
	if her == null:
		return
	var distance: float = her.global_position.distance_to(global_position)
	_has_seen_her = _has_seen_her or distance < BALANCE.sych_calls_at_m
	if not _has_seen_her or not _can_call(her):
		return
	var is_first: bool = not QuestState.has_heard(CALLS[0])
	if not is_first:
		_silent_s += delta
	# Whoever stands before him already need not be called again.
	if distance < BALANCE.sych_calls_again_at_m \
			and (is_first or (distance > WATCHES_M and _silent_s > BALANCE.sych_calls_again_after_s)):
		_talk.call_out(CALLS[0 if is_first else 1], her.get_parent() as Node3D)


## Nobody else speaks, not even between two lines of a conversation, and it is quiet.
func _can_call(her: Target) -> bool:
	return not her.holds_weapon and _bell_left_s <= 0.0 and _is_free() and not VoicePlayer.is_busy() \
			and not get_tree().get_nodes_in_group(GROUP).any(
					func(other: Node) -> bool: return (other as Character).is_talking())


func _on_sold(user: Node3D) -> void:
	super(user)
	QuestState.learn(SELLS)
