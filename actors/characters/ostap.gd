class_name Ostap
extends Character
## The keeper of the sluice, who lives in the hut by the dam.
##
## When he has told her that the dam will break he gets up and draws the bolt of the door to the gangway: the
## door opens by itself meanwhile, see KeeperDoor. Then he stands beside the way between his two doors and
## turns to her wherever she goes, until she has chosen.
##
## If the bell has rung he gets out as soon as he has begun to say so, and nobody in Dry Ford sees him again. He
## goes on foot and with his lantern, because the player can see him: over the porch behind his hut, up to the
## gallery above it and through the opening there toward the long tunnel. Behind that opening he vanishes in a
## moment in which she does not see him, and before it if the water has come up to his knees, which happens only when
## she has run to the upper walkway. If she follows him he goes on, and at the end of the tunnel to and fro.
## He does not talk to her any more.
##
## If she opens the old sluice he stays in the hut, and he is gone with it: the level joins
## KeeperHut.washed_away to him. In a loaded game, or after a failure after either choice, there is no hut and
## no Ostap any more.

## Ground and moving ground.
const SOLID: int = 1 | 2
## Story lets him say this between two rings of the bell, and he sets out with it.
const LEAVES_WITH: StringName = &"ostap_truth_01"
## She learns it with his last word, and he gets up.
const SENDS_HER_OUT: StringName = &"dam_will_break"
## He takes his hand from the bolt so long after the door has begun to open.
const LETS_GO_AFTER_S: float = 1.0
## Whether she sees him is asked for these points of his body: so high, and in the middle and so far to both sides.
const SEEN_AT_M: Array[float] = [0.1, 0.5, 0.95, 1.4, 1.8]
const HALF_WIDTH_M: float = 0.35
## So far outside of the picture he still counts as seen.
const PICTURE_ENDS_M: float = 0.3
## He vanishes when she has seen nothing of him for so long. By then the light of his lantern has left the corner
## behind which he has gone.
const UNSEEN_S: float = 2.0
## In water as deep as this he does not go on where nobody sees him.
const KNEES_M: float = 0.5
## He has come past a place of the way out when he has been so near to it.
const PASSES_WITHIN_M: float = 0.8
## At the end of the way he turns back if she has stood in it for so long.
const TURNS_BACK_AFTER_S: float = 3.0

## The one of "way" at which he stops to draw the bolt.
@export var at_bolt: Marker3D
@export_group("After the truth")
## From the place in his room to the end of the long tunnel, and the room beside the part that ends at each of
## these points.
@export var way_out: Array[Marker3D] = []
@export var way_out_rooms_m: Array[float] = []
## Three of them: from the first one on he is out of the hut, from the second one on he needs the lantern, and from
## the third one on he is out of the sluice hall. In the hut and beside it others burn, and with his there would be
## too many for the walls.
@export var out_of_hut: Marker3D
@export var in_the_dark: Marker3D
@export var out_of_hall: Marker3D
@export_group("")

## How long ago he has got up from his seat.
var _up_s: float = 0.0
## A line of Story sounds with his voice, and no conversation.
var _is_shouting: bool = false
var _sets_out_in_s: float = 0.0
var _has_set_out: bool = false
## How many places of the way out he has come past.
var _passed: int = 0
var _stands_s: float = 0.0
var _unseen_s: float = 0.0
var _is_gone: bool = false


func _ready() -> void:
	super()
	# He lights it on his way out.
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
	if _has_set_out:
		_go_out_of_sight(delta)


## Whether he is gone for good: the water has taken him with the hut, or he has got away unseen.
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
	return _way != null and _way.is_before_shut()


func _is_speaking() -> bool:
	return super() or _is_shouting


func _faces(her: Target) -> bool:
	return super(her) or (QuestState.knows(SENDS_HER_OUT) and QuestState.get_choice().is_empty())


func _on_choice_made(choice: StringName) -> void:
	if choice == QuestState.TRUTH and not way_out.is_empty():
		_sets_out_in_s = BALANCE.ostap_leaves_after_s


## The hut breaks. After the truth he has left it by then, unless she has stood in his way.
func _on_hut_washed_away() -> void:
	if not _is_past(out_of_hut):
		_vanish()


func _on_line_began(line: StringName) -> void:
	if Lines.find(line).speaker == who:
		_is_shouting = not _talk.is_going_on()
	if line == LEAVES_WITH and _sets_out_in_s > 0.0:
		_sets_out_in_s = 0.0
		_set_out()


## In a loaded game, or after a failure, he has gone already after the choice, and before it he stands where he
## waits for her.
func _on_checkpoint_restored(stage: int, place: Transform3D) -> void:
	super(stage, place)
	if QuestState.get_choice().is_empty():
		_go_at_once()
	else:
		_vanish()


func _set_places() -> void:
	super()
	if at_bolt in way:
		_way.shut(way.find(at_bolt) + 1)
		# There is no room beside him in the hut. If she stands in his way he waits until she has gone.
		_way.lets_others_go_first = true
		_way.patience_s = INF


## The flood after the truth comes to rest while he is still on his way, or when he is gone already. Nothing puts him
## anywhere then: he goes on foot until she does not see him.
func _go_at_once() -> void:
	if _is_gone or _has_set_out or _sets_out_in_s > 0.0:
		return
	super()
	if _way != null and _is_up:
		_way.open()


## The way goes on from the place in his room, where he stands while the water is high.
func _set_out() -> void:
	_has_set_out = true
	_is_up = true
	_way.open()
	_way.lets_others_go_first = true
	_way.patience_s = CharacterWay.PATIENCE_S
	for index: int in way_out.size():
		_way.append(way_out[index].global_position, way_out_rooms_m[index])


func _go_on(delta: float, her: Target) -> void:
	if _has_set_out:
		_turn_at_the_end(delta)
	elif _is_up:
		_up_s += delta
		if _up_s >= BALANCE.keeper_door_waits_s + LETS_GO_AFTER_S:
			_way.open()
	super(delta, her)


## She has followed him to the end of the tunnel: there he goes to and fro on the last part of the way.
func _turn_at_the_end(delta: float) -> void:
	_stands_s = _stands_s + delta if is_zero_approx(_way.speed) else 0.0
	if _is_up and (_way.is_at(true) or _stands_s >= TURNS_BACK_AFTER_S):
		_is_up = false
	elif not _is_up and _is_near(way_out[-2]):
		_is_up = true


## Out of the sluice hall he is gone as soon as she does not see him.
func _go_out_of_sight(delta: float) -> void:
	if _passed < way_out.size() and _is_near(way_out[_passed]):
		_passed += 1
		_lantern.visible = _is_past(in_the_dark)
	if not _is_past(out_of_hall):
		if WaterSystem.get_height_at(global_position) > global_position.y + KNEES_M and not _is_seen():
			_vanish()
		return
	_unseen_s = 0.0 if _is_seen() else _unseen_s + delta
	if _unseen_s >= UNSEEN_S:
		_vanish()


func _is_near(place: Marker3D) -> bool:
	return global_position.distance_to(place.global_position) < PASSES_WITHIN_M


func _is_past(place: Marker3D) -> bool:
	return _passed > way_out.find(place)


## Whether something of him is in the picture, and nothing solid hides it.
func _is_seen() -> bool:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return false
	var eyes: Vector3 = camera.global_position
	var beside: Vector3 = (global_position - eyes).cross(Vector3.UP).normalized() * HALF_WIDTH_M
	var points: PackedVector3Array = []
	for height_m: float in SEEN_AT_M:
		for side: float in [-1.0, 0.0, 1.0] as Array[float]:
			points.append(global_position + Vector3.UP * height_m + beside * side)
	for plane: Plane in camera.get_frustum():
		if Array(points).all(func(point: Vector3) -> bool: return plane.distance_to(point) > PICTURE_ENDS_M):
			return false
	for point: Vector3 in points:
		var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(eyes, point, SOLID)
		if get_world_3d().direct_space_state.intersect_ray(ray).is_empty():
			return true
	return false


func _is_free() -> bool:
	return super() and not _is_gone and QuestState.get_choice().is_empty()


func _is_wanted_up() -> bool:
	return _is_up if _has_set_out else QuestState.knows(SENDS_HER_OUT) or super()


## The hut is dry in every state of the water, and later he is too old for it.
func _hurries() -> bool:
	return false


func _walks_m_s() -> float:
	return BALANCE.ostap_leaves_m_s if _has_set_out else super()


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
