class_name Ostap
extends Character
## The keeper of the sluice. After the choice he goes on foot, because the player is in the same
## hall. If the bell has rung he leaves by the gangway and the upper walkway and comes to the
## middle tier, as soon as he has begun to say so. He talks to her again when he is there.
##
## If she has opened the old sluice the gangway falls, and he stays. He lights his lantern, comes out onto
## the part of it that is left over the bank and stands there quietly, looking across to her. Nobody can get to him to talk any
## more, but he calls his last words over the water while both see each other. The water that fills the
## hall puts out the lantern at his belt. From then on he is gone as soon as she does not look there, and
## at the latest when the water closes over him.
##
## On the way out he opens the door to the hall if it is shut, with the Interactable that the
## player would use. He waits for nobody, and lets everybody past.

## Ground and moving ground.
const SOLID: int = 1 | 2
## What stands in the way is felt at this height, over the width of the body.
const FEELS_AT_M: float = 1.2
const HALF_WIDTH_M: float = 0.35
## The Interactable that opens a door is within this distance of where the door stands.
const DOOR_WITHIN_M: float = 0.6
## Story lets him say this between two rings of the bell, and he sets out with it.
const LEAVES_WITH: StringName = &"ostap_truth_01"
## Story lets her say this when the gangway has fallen. His last words come after it.
const CALLS_AFTER: StringName = &"myroslava_silence_01"

@export_group("After the choice")
## From the place in his room to the one after the truth, and the room beside the part that ends
## at each of these points. The last number belongs to the part that ends at the place itself.
@export var way_out: Array[Marker3D] = []
@export var way_out_rooms_m: Array[float] = []
## The one of them at which he waits until the door behind it is open.
@export var before_door: Marker3D
## So long after the choice he comes out of his room. The gangway is breaking then.
@export var comes_to_edge_after_s: float = 3.0
## He calls when nobody has said anything for so long.
@export var calls_after_s: float = 1.0
@export_group("")
## Up to this distance he follows her with his eyes from there.
@export var sees_her_across_m: float = 30.0
## The flame of his lantern is so high above his feet.
@export var flame_at_m: float = 0.86

var _sets_out_in_s: float = 0.0
var _has_set_out: bool = false
var _is_gone: bool = false
## Nobody has said anything for so long.
var _quiet_s: float = 0.0


func _ready() -> void:
	super()
	_lantern.hide()
	VoicePlayer.line_began.connect(_on_line_began)


func _live(delta: float) -> void:
	if _sets_out_in_s > 0.0:
		_sets_out_in_s -= delta
		if _sets_out_in_s <= 0.0:
			_set_out()
	super(delta)
	if _stays_behind():
		_call_across(Target.find_player(get_tree()), delta)
		_stand_in_water()


## Whether the water has taken him.
func is_gone() -> bool:
	return _is_gone


func _on_choice_made(choice: StringName) -> void:
	_last_place = _place_after(choice)
	if _last_place == null:
		return
	if _way == null:
		_go_at_once()
	else:
		_sets_out_in_s = BALANCE.ostap_leaves_after_s if _last_place == after_truth else comes_to_edge_after_s


func _on_line_began(line: StringName) -> void:
	if line == LEAVES_WITH and _sets_out_in_s > 0.0:
		_sets_out_in_s = 0.0
		_set_out()


func _go_at_once() -> void:
	_sets_out_in_s = 0.0
	super()
	if _stays_behind():
		_stand_in_water()


## The way goes on from the place in his room, where he stands while the water is high.
func _set_out() -> void:
	_has_set_out = true
	_way.lets_others_go_first = true
	if _last_place == after_truth:
		for index: int in way_out.size():
			_way.append(way_out[index].global_position, way_out_rooms_m[index])
			if way_out[index] == before_door:
				_way.shut()
	else:
		# Through the door of his room, onto the part of the gangway that is left over the bank.
		_lantern.show()
		if not way_out.is_empty():
			_way.append(way_out[0].global_position, way_out_rooms_m[0])
	_way.append(_last_place.global_position, way_out_rooms_m[-1])
	_headings[1] = _last_place.global_rotation.y


func _go_on(delta: float, her: Target) -> void:
	if _way.is_before_shut() and _is_door_open():
		_way.open()
	super(delta, her)
	if _has_set_out and _way.is_at(true):
		_stay_at(_last_place)


## What he has to say after the truth is about the people around him. After the silence he has said his
## last words from the gangway.
func _is_free() -> bool:
	return super() and not _stays_behind() and (_way == null or _last_place == null or _last_place != after_truth)


func _is_wanted_up() -> bool:
	return _has_set_out or super()


func _hurries() -> bool:
	return super() and not _has_set_out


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


## From behind the water he looks across to her.
func _wanted_heading(her: Target) -> float:
	if _last_place != null and _last_place == after_silence and not is_on_the_way() \
			and her != null and her.global_position.distance_to(global_position) < sees_her_across_m:
		var to_her: Vector3 = her.global_position - global_position
		return atan2(-to_her.x, -to_her.z)
	return super(her)


# Left behind


func _stays_behind() -> bool:
	return _last_place != null and _last_place == after_silence


## His last words. Each of these talks is heard once, as long as his lantern burns.
func _call_across(her: Target, delta: float) -> void:
	_quiet_s = 0.0 if VoicePlayer.is_talking() or VoicePlayer.is_asking() or is_talking() else _quiet_s + delta
	if _quiet_s < calls_after_s or not QuestState.has_heard(CALLS_AFTER) or not _lantern.visible \
			or QuestState.is_ended() or not _sees(her):
		return
	var talk: Talks.Talk = choose_talk()
	if talk == null or _told.has(talk.id):
		return
	begin_talk(her.get_parent() as Node3D)
	_talk.make_call()


## Whether nothing is between his face and her eyes, and these are above the water.
func _sees(her: Target) -> bool:
	if her == null or her.eyes.y < WaterSystem.get_height_at(her.eyes):
		return false
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
			($Mouth as Node3D).global_position, her.eyes, SOLID)
	return get_world_3d().direct_space_state.intersect_ray(ray).is_empty()


func _stand_in_water() -> void:
	var deep_m: float = WaterSystem.get_height_at(global_position) - global_position.y
	if deep_m >= flame_at_m:
		_lantern.hide()
	var is_in_the_dark: bool = deep_m >= flame_at_m and not _is_in_view() and not is_talking()
	if is_in_the_dark or deep_m >= ($Target as Target).height_m:
		_vanish()


func _is_in_view() -> bool:
	var camera: Camera3D = get_viewport().get_camera_3d()
	return camera != null and camera.is_position_in_frustum(($Mouth as Node3D).global_position)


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
