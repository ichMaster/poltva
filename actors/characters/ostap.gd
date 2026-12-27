class_name Ostap
extends Character
## The keeper of the sluice, who lives in the hut by the dam.
##
## When he has told her that the dam will break he gets up and draws the bolt of the door to the gangway: the
## door opens by itself meanwhile, see KeeperDoor. Then he stands beside the way between his two doors and
## turns to her wherever she goes, until she has chosen.
##
## In the last stage he goes on foot, because the player is near him.
##
## If the bell has rung he leaves by the gangway and the upper walkway and comes to the middle tier, as soon
## as he has begun to say so. He talks to her again when he is there.
##
## If she opens the old sluice he stays in the hut, and he is gone with it: the level joins
## KeeperHut.washed_away to him. In a loaded game, or after a failure after that choice, there is no hut and
## no Ostap any more.
##
## He opens the doors on his way if they are shut, with the Interactable that the player would use. He
## waits for nobody, and lets everybody past.

## Ground and moving ground.
const SOLID: int = 1 | 2
## What stands in the way is felt at this height, over the width of the body.
const FEELS_AT_M: float = 1.2
const HALF_WIDTH_M: float = 0.35
## The Interactable that opens a door is within this distance of where the door stands.
const DOOR_WITHIN_M: float = 0.6
## Story lets him say this between two rings of the bell, and he sets out with it.
const LEAVES_WITH: StringName = &"ostap_truth_01"
## She learns it with his last word, and he gets up.
const SENDS_HER_OUT: StringName = &"dam_will_break"
## He takes his hand from the bolt so long after the door has begun to open.
const LETS_GO_AFTER_S: float = 1.0

## The one of "way" at which he stops to draw the bolt.
@export var at_bolt: Marker3D
@export_group("After the truth")
## From the place in his room to the one after the truth, and the room beside the part that ends
## at each of these points. The last number belongs to the part that ends at the place itself.
@export var way_out: Array[Marker3D] = []
@export var way_out_rooms_m: Array[float] = []
## The one of them at which he waits until the door behind it is open.
@export var before_door: Marker3D
@export_group("")

## How long ago he has got up from his seat.
var _up_s: float = 0.0
## A line of Story sounds with his voice, and no conversation.
var _is_shouting: bool = false
var _sets_out_in_s: float = 0.0
var _has_set_out: bool = false
var _is_gone: bool = false


func _ready() -> void:
	super()
	# Nothing in this level lights it: on the gangway it would take the place of a lamp in the mist.
	_lantern.hide()
	VoicePlayer.line_began.connect(_on_line_began)
	VoicePlayer.line_ended.connect(func(line: StringName) -> void:
		if Lines.find(line).speaker == who:
			_is_shouting = false)


func _live(delta: float) -> void:
	if _sets_out_in_s > 0.0:
		_sets_out_in_s -= delta
		if _sets_out_in_s <= 0.0:
			_set_out()
	super(delta)


## Whether the water has taken him, with the hut.
func is_gone() -> bool:
	return _is_gone


func get_clip() -> StringName:
	return &"reach_out" if _draws_bolt() else super()


## A stop on the way, and not a step of it.
func _show(delta: float) -> void:
	if _draws_bolt():
		_figure.act(get_clip(), delta)
	else:
		super(delta)


func _wanted_heading(her: Target) -> float:
	return at_bolt.global_rotation.y if _draws_bolt() else super(her)


func _draws_bolt() -> bool:
	return _way != null and not _has_set_out and _way.is_before_shut()


func _is_speaking() -> bool:
	return super() or _is_shouting


func _faces(her: Target) -> bool:
	return super(her) or (QuestState.knows(SENDS_HER_OUT) and QuestState.get_choice().is_empty())


func _on_choice_made(choice: StringName) -> void:
	_last_place = _place_after(choice)
	if _last_place == null:
		return
	if _way == null:
		_go_at_once()
	else:
		_sets_out_in_s = BALANCE.ostap_leaves_after_s


## The hut breaks. After the truth he has left it by then.
func _on_hut_washed_away() -> void:
	if QuestState.get_choice() == QuestState.SILENCE:
		_vanish()


func _on_line_began(line: StringName) -> void:
	if Lines.find(line).speaker == who:
		_is_shouting = not _talk.is_going_on()
	if line == LEAVES_WITH and _sets_out_in_s > 0.0:
		_sets_out_in_s = 0.0
		_set_out()


## In a loaded game, or after a failure, the hut has gone already after the silence, and before the choice he
## stands where he waits for her.
func _on_checkpoint_restored(stage: int, place: Transform3D) -> void:
	super(stage, place)
	if QuestState.get_choice() == QuestState.SILENCE:
		_vanish()
	elif _last_place == null:
		_go_at_once()


func _set_places() -> void:
	super()
	if at_bolt in way:
		_way.shut(way.find(at_bolt) + 1)
		# There is no room beside him in the hut. If she stands in his way he waits until she has gone.
		_way.lets_others_go_first = true
		_way.patience_s = INF


func _go_at_once() -> void:
	_sets_out_in_s = 0.0
	super()
	if _way != null and _is_up:
		_way.open()


## The way goes on from the place in his room, where he stands while the water is high.
func _set_out() -> void:
	_has_set_out = true
	_way.lets_others_go_first = true
	_way.patience_s = CharacterWay.PATIENCE_S
	for index: int in way_out.size():
		_way.append(way_out[index].global_position, way_out_rooms_m[index])
		if way_out[index] == before_door:
			_way.shut()
	_way.append(_last_place.global_position, way_out_rooms_m[-1])
	_headings[1] = _last_place.global_rotation.y


func _go_on(delta: float, her: Target) -> void:
	if _has_set_out:
		if _way.is_before_shut() and _is_door_open():
			_way.open()
	elif _is_up:
		_up_s += delta
		if _up_s >= BALANCE.keeper_door_waits_s + LETS_GO_AFTER_S:
			_way.open()
	super(delta, her)
	if _has_set_out and _last_place != null and _way.is_at(true):
		_stay_at(_last_place)


## What he has to say after the truth is about the people around him.
func _is_free() -> bool:
	return super() and not _is_gone and (_way == null or _last_place == null)


func _is_wanted_up() -> bool:
	return _has_set_out or QuestState.knows(SENDS_HER_OUT) or super()


## The hut is dry in every state of the water, and later he is too old for it.
func _hurries() -> bool:
	return false


func _walks_m_s() -> float:
	return BALANCE.ostap_leaves_m_s if _has_set_out else super()


## Feels for the door before him, and opens it if nobody has done that yet.
func _is_door_open() -> bool:
	var from: Vector3 = global_position + Vector3.UP * FEELS_AT_M
	var to: Vector3 = _way.get_point_beyond_shut() + Vector3.UP * FEELS_AT_M
	var beside: Vector3 = Vector3(to.z - from.z, 0.0, from.x - to.x).normalized() * HALF_WIDTH_M
	for side: Vector3 in [Vector3.ZERO, beside, -beside] as Array[Vector3]:
		var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from + side, to + side, SOLID)
		var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty():
			_use_what_opens(hit["position"])
			return false
	return true


func _use_what_opens(door: Vector3) -> void:
	for node: Node in get_tree().get_nodes_in_group(Interactable.GROUP):
		var thing: Interactable = node as Interactable
		if thing.enabled and not thing.only_tells and thing.global_position.distance_to(door) < DOOR_WITHIN_M:
			thing.use(self)
			return


## For good: in this level nothing leads back from the choice.
func _vanish() -> void:
	_is_gone = true
	_talk.break_off()
	_interactable.enabled = false
	($Target as Target).is_active = false
	remove_from_group(GROUP)
	hide()
	set_physics_process(false)
	set_process(false)
