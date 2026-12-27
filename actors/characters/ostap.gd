class_name Ostap
extends Character
## The keeper of the sluice. In the last stage he goes on foot, because the player is near him.
##
## If the bell has rung he leaves by the gangway and the upper walkway and comes to the middle tier, as
## soon as he has begun to say so. He talks to her again when he is there.
##
## The sluice needs two people: she turns the wheel high above it, and he knocks out the bolt that holds
## the leaf. So when she has gone up toward the wheel he takes his lantern and goes down to it by a short
## way of his own, through the back door of the porch and the room of the first keepers, onto the iron
## walkway before the gate. There he works at the bolt until she stands at the wheel, and looks up at her
## then. Once the sluice is open the water cuts off his way. He calls his last words up to her as long as
## she is near enough to hear them. The water puts out the lantern at his belt, and from then on he is
## gone as soon as she does not look there, and at the latest when it closes over him.
##
## If she comes back and rings the bell after all, he is in his room at once: she stands on the platform
## then, and walls hide both places from her.
##
## He opens the doors on his ways if they are shut, with the Interactable that the player would use. He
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
## Story lets her say this when the sluice is open. His last words come after it.
const CALLS_AFTER: StringName = &"myroslava_silence_01"
## What he does at the bolt.
const WORKS: StringName = &"work_table"

@export_group("After the truth")
## From the place in his room to the one after the truth, and the room beside the part that ends
## at each of these points. The last number belongs to the part that ends at the place itself.
@export var way_out: Array[Marker3D] = []
@export var way_out_rooms_m: Array[float] = []
## The one of them at which he waits until the door behind it is open.
@export var before_door: Marker3D
@export_group("To the sluice")
## The same from the place in his room to the one before the gate, which is the place after the silence.
@export var way_to_sluice: Array[Marker3D] = []
@export var way_to_sluice_rooms_m: Array[float] = []
@export var before_back_door: Marker3D
## He sets out when she is in here: above the porch, on her way to the wheel. Global.
@export var up_there: AABB = AABB(Vector3(-27.4, 5.0, -102.4), Vector3(17.0, 5.0, 26.1))
## Where she stands when she turns the wheel. Global.
@export var at_wheel: AABB = AABB(Vector3(-26.4, 6.0, -93.0), Vector3(5.0, 4.0, 4.0))
## He calls when nobody has said anything for so long.
@export var calls_after_s: float = 1.0
@export_group("")
## The flame of his lantern is so high above his feet.
@export var flame_at_m: float = 0.86

var _sets_out_in_s: float = 0.0
var _has_set_out: bool = false
## He is on the way to the sluice, or there.
var _goes_to_sluice: bool = false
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
	var her: Target = Target.find_player(get_tree())
	if not _goes_to_sluice and QuestState.can_choose() and her != null and up_there.has_point(her.global_position):
		_set_out_for_sluice()
	super(delta)
	if _stays_behind():
		_call_up(her, delta)
		_stand_in_water()


## Whether the water has taken him.
func is_gone() -> bool:
	return _is_gone


## Whether he stands before the gate of the sluice.
func is_at_sluice() -> bool:
	return (_goes_to_sluice or _stays_behind()) and not is_on_the_way()


func get_clip() -> StringName:
	return WORKS if _works_at_bolt() else super()


## Until the leaf is up, and as long as nobody and nothing keeps him from it.
func _works_at_bolt() -> bool:
	var her: Target = Target.find_player(get_tree())
	return (is_at_sluice() and not _stays_behind() and is_zero_approx(_turn_speed) and _attention_s <= 0.0
			and not is_talking() and not _is_hushed(her) and not _looks_up_at(her))


func _on_choice_made(choice: StringName) -> void:
	if choice == QuestState.TRUTH and _goes_to_sluice:
		_come_home()
	_last_place = _place_after(choice)
	if _last_place == null:
		return
	if _way == null:
		_go_at_once()
	elif _last_place == after_truth:
		_sets_out_in_s = BALANCE.ostap_leaves_after_s
	elif not _goes_to_sluice:
		# The choice was made without her, for example with a debug key.
		_set_out_for_sluice()


func _on_line_began(line: StringName) -> void:
	if line == LEAVES_WITH and _sets_out_in_s > 0.0:
		_sets_out_in_s = 0.0
		_set_out()


## A failure before the choice: the stage begins anew, and he is where he is at its beginning.
func _on_checkpoint_restored(stage: int, place: Transform3D) -> void:
	if _goes_to_sluice and QuestState.get_choice().is_empty():
		_come_home()
	super(stage, place)


func _go_at_once() -> void:
	_sets_out_in_s = 0.0
	super()
	if _stays_behind():
		_stand_in_water()


## The way goes on from the place in his room, where he stands while the water is high.
func _set_out() -> void:
	_go_on_along(way_out, way_out_rooms_m, before_door, _last_place)


func _set_out_for_sluice() -> void:
	_goes_to_sluice = true
	_talk.break_off()
	_lantern.show()
	_go_on_along(way_to_sluice, way_to_sluice_rooms_m, before_back_door, after_silence)


func _go_on_along(points: Array[Marker3D], rooms_m: Array[float], shut_at: Marker3D, last: PlaceAfterChoice) -> void:
	_has_set_out = true
	_way.lets_others_go_first = true
	for index: int in points.size():
		_way.append(points[index].global_position, rooms_m[index])
		if points[index] == shut_at:
			_way.shut()
	_way.append(last.global_position, rooms_m[-1])
	_headings[1] = last.global_rotation.y


## He is in his room at once, as if he had never set out for the sluice.
func _come_home() -> void:
	_goes_to_sluice = false
	_has_set_out = false
	_lantern.hide()
	_way.lets_others_go_first = false
	# Only the two places in his room are left.
	_way.cut(way.size() + 1)
	_headings[1] = way[-1].global_rotation.y
	_go_at_once()


func _go_on(delta: float, her: Target) -> void:
	if _way.is_before_shut() and _is_door_open():
		_way.open()
	super(delta, her)
	if _has_set_out and _last_place != null and _way.is_at(true):
		_stay_at(_last_place)


## What he has to say after the truth is about the people around him. After the silence nobody gets to him.
func _is_free() -> bool:
	return super() and not _stays_behind() and (_way == null or _last_place == null or _last_place != after_truth)


func _is_wanted_up() -> bool:
	return _has_set_out or super()


func _hurries() -> bool:
	return _goes_to_sluice or (super() and not _has_set_out)


func _walks_m_s() -> float:
	return BALANCE.ostap_leaves_m_s if _has_set_out and not _goes_to_sluice else super()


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


## At the sluice he looks at the bolt, and up to her as soon as she stands at the wheel.
func _wanted_heading(her: Target) -> float:
	if is_at_sluice() and _looks_up_at(her):
		var to_her: Vector3 = her.global_position - global_position
		return atan2(-to_her.x, -to_her.z)
	return super(her)


## Once the sluice is open he looks after her as long as she can hear him.
func _looks_up_at(her: Target) -> bool:
	return her != null and (at_wheel.has_point(her.global_position) or (_stays_behind() and _reaches(her)))


# Left behind


func _stays_behind() -> bool:
	return _last_place != null and _last_place == after_silence


## His last words. Each of these talks is heard once, as long as his lantern burns.
func _call_up(her: Target, delta: float) -> void:
	_quiet_s = 0.0 if VoicePlayer.is_talking() or VoicePlayer.is_asking() or is_talking() else _quiet_s + delta
	if _quiet_s < calls_after_s or not QuestState.has_heard(CALLS_AFTER) or not _lantern.visible \
			or QuestState.is_ended() or is_on_the_way() or not _reaches(her):
		return
	var talk: Talks.Talk = choose_talk()
	if talk == null or _told.has(talk.id):
		return
	begin_talk(her.get_parent() as Node3D)
	_talk.make_call()


## Whether his voice comes up to her. The tunnel carries it, so he need not see her, but her ears have to
## be above the water.
func _reaches(her: Target) -> bool:
	return (her != null and her.eyes.y >= WaterSystem.get_height_at(her.eyes)
			and her.global_position.distance_to(global_position) < BALANCE.voice_heard_m)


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
