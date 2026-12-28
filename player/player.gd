class_name Player
extends CharacterBody3D
## The heroine, seen from her own eyes. She walks, runs, crouches, wades, swims on the
## surface, climbs rungs and uses things. The origin is between her feet.
##
## She moves in physics ticks only, so equal input gives an equal way. The body is moved by
## this script and not by move_and_slide(), so is_on_floor() says nothing: ask is_on_ground().
##
## The lamp, the weapons, the noise of her steps, what happens to her, how she is taken out of the
## water at the end, what she has bought or found and her map are in the scenes below her: Lamp,
## Weapons, Steps, Condition, Rescued, Purse, Map.
## They belong to this module and may use what is public here. Others see her only as the
## Target.

## She holds a weapon in her hands, or has put it away.
signal weapon_drawn(is_drawn: bool)
## She can go no further: &"hits", &"drowned" or &"too_late". QuestState sends her back to the
## checkpoint.
signal player_failed(cause: StringName)
## She has used a thing. What it gives is in thing.gives.
signal used(thing: Interactable)

enum Motion { WALK, SWIM, CLIMB }


## A short move over an edge, without collisions: out of the water or off the rungs. Its ends
## are in the coordinates of the thing she gets onto, because that can move.
class EdgeStep:
	var onto: Node3D
	var from: Vector3
	var to: Vector3
	var duration_s: float
	var passed_s: float = 0.0


const GROUP: StringName = &"player"
const BALANCE: Balance = preload("res://data/balance.tres")
const MOVE_ACTIONS: Array[StringName] = [&"move_forward", &"move_back", &"move_left", &"move_right"]
const EYES_BELOW_TOP_M: float = 0.12
## The body begins this far above her feet; what is lower is a step.
const STEP_SPACE_M: float = BALANCE.step_height_m + 0.01
## Squeezed between an enemy and a wall both take this share of their room.
const SQUEEZED_SHARE: float = 0.67
## Between the depths at which she begins to swim and to stand again.
const SWIM_MARGIN_M: float = 0.05
## Distances ahead at which a swimmer looks for ground behind an edge.
const EDGE_NEAREST_M: float = 0.35
const EDGE_FARTHEST_M: float = 0.75
const EDGE_STEP_M: float = 0.1
## How directly she must move toward an edge or rungs: the cosine of the angle.
const TOWARD: float = 0.5
## How far beside the way over the rungs she can take hold: walking against them, and falling
## past them. The width of the rungs is added to the sides.
const HOLD_SIDE_M: float = 0.15
const HOLD_AHEAD_M: float = 0.2
const HOLD_FALLING_M: float = 0.45
## The middle of the dam, at the end of the sluice hall.
const DAM: Vector3 = Vector3(0.0, 1.0, -100.7)
## When it cracks, the view shakes half as strongly at this distance as right beside it.
const SHAKES_HALF_AT_M: float = 30.0
## Whoever keeps E down skips the next line of a conversation after the first time, and then one after the other
## in the second. The first is longer than a slow press, which skips one line.
const SKIPS_ON_FROM_S: float = 0.4
const SKIPS_EVERY_S: float = 0.25
## Once nothing has sounded for so long that can be skipped, the key has to be pressed anew. The pauses between two
## talks of one conversation are shorter.
const SKIPS_END_AFTER_S: float = 0.5

## How far the mouse turns her view with the usual sensitivity of the settings.
@export var mouse_degrees_per_pixel: float = 0.08

var _motion: Motion = Motion.WALK
var _feet: Vector3
## Height of the body above the feet.
var _top: float = BALANCE.stand_height_m
var _level_velocity: Vector3 = Vector3.ZERO
var _fall_speed: float = 0.0
var _on_ground: bool = false
var _ground: BodyProbe.Ground
var _ground_frame: Transform3D

var _water_height: float = 0.0
## She or the water was put somewhere without a transition.
var _floats_at_once: bool = false

var _rungs: Rungs
var _climbed_m: float = 0.0
## She came onto the rungs from above, with a key still held.
var _down_until_release: bool = false
## Rungs that she has just left. She takes hold of them again after a pause.
var _left_rungs: Rungs
var _edge_step: EdgeStep

var _crouch_stays: bool = false
var _crouch_held_s: float = 0.0
## The key has been pressed once to run, and she has not stopped yet.
var _run_stays: bool = false
var _run_was_down: bool = false
var _interact_was_down: bool = false
## This press of E skips lines, and the next one after so long.
var _skips: bool = false
var _skips_in_s: float = 0.0
## How long nothing has sounded that can be skipped.
var _unskippable_s: float = 0.0
var _needless: Array[StringName] = []
## Her keys do nothing, for example while the picture is dark after a failure.
var _is_held: bool = false
## Somebody takes her along, and this is where her feet go. Meanwhile she does nothing by herself.
var _is_led: bool = false
var _led_to: Vector3
## Both of her hands are busy with it.
var _is_pulled: bool = false
## Her view stays around this yaw and pitch, no further aside and up or down than the room.
var _view_middle: Vector2 = Vector2.ZERO
var _view_room: Vector2 = Vector2.INF
## The final shot has begun. She is not needed any more.
var _has_ended: bool = false

var _gravity: float = ProjectSettings.get_setting("physics/3d/default_gravity")
var _probe: BodyProbe

@onready var _camera: PlayerView = %Camera
@onready var _shape: CollisionShape3D = $Body
@onready var _reach: PlayerReach = %Reach
@onready var _target: Target = $Target
@onready var _purse: PlayerPurse = $Purse
@onready var _map: PlayerMap = $Map


func _ready() -> void:
	add_to_group(GROUP)
	_probe = BodyProbe.new(get_world_3d().space)
	(_shape.shape as CapsuleShape3D).radius = BALANCE.body_radius_m
	WaterSystem.water_level_changed.connect(_on_water_level_changed)
	_water_height = WaterSystem.get_height_at(global_position)
	_feet = global_position
	_camera.jump_to(_feet, _eye_height())
	# From here until the level is over only the pause menu frees it.
	MousePointer.set_caught(true)
	player_failed.connect(QuestState.report_failure)
	QuestState.checkpoint_restored.connect(_on_checkpoint_restored)
	QuestState.stage_changed.connect(_on_stage_changed)
	QuestState.level_ended.connect(_on_level_ended)
	QuestState.intro_began.connect(_on_intro_began)
	QuestState.intro_ended.connect(_on_intro_ended)
	QuestState.start_level(global_transform)
	_show_to_others()


func _exit_tree() -> void:
	MousePointer.set_caught(false)
	VoicePlayer.offer_skip(false)


## What was pressed or released during a pause was meant for the menu. Only what is still held
## goes on, but not as a new press.
func _notification(what: int) -> void:
	if what == NOTIFICATION_UNPAUSED and is_node_ready():
		_note_held_keys()


func _physics_process(delta: float) -> void:
	_feet = global_position
	_water_height = WaterSystem.get_height_at(_feet)
	var before: Vector3 = _feet
	var presses_e: bool = _read_keys(delta)
	var interacts: bool = presses_e and takes_keys()
	var climbed: bool = _motion == Motion.CLIMB
	if _is_led:
		_be_led()
	elif _edge_step != null:
		_go_on_over_edge(delta)
	elif climbed:
		_climb(delta, interacts)
	elif _motion == Motion.SWIM:
		_swim(delta)
	else:
		_walk(delta)
	global_position = _feet
	velocity = (_feet - before) / delta
	_floats_at_once = false
	var body: CapsuleShape3D = _shape.shape
	# The shape keeps its height with less precision.
	if not is_equal_approx(body.height, _top):
		body.height = _top
		_shape.position.y = _top * 0.5
	var walked_m: float = _level_velocity.length() * delta if is_on_ground() else 0.0
	_camera.follow(_feet, _eye_height(), walked_m, delta)
	_show_to_others()
	# Neither a ladder nor an unfolded map leaves her a free hand.
	var can_use: bool = (takes_keys() and _motion != Motion.CLIMB and _edge_step == null
			and not _is_led and not _map.is_unfolded())
	if can_use:
		_reach.look(get_eyes(), -_camera.global_basis.z, BALANCE.reach_m, _needless, _purse.get_matches())
	else:
		_reach.look_away()
	# On a ladder E lets go of it.
	var is_key_free: bool = not climbed and _motion != Motion.CLIMB and not _reach.names_key()
	VoicePlayer.offer_skip(is_key_free)
	if _skip_talk(presses_e, is_key_free, delta):
		return
	if interacts and can_use and not climbed:
		var thing: Interactable = _reach.get_target()
		if thing != null and not thing.only_tells:
			_use(thing)
		else:
			_purse.wipe_gun()


func _unhandled_input(event: InputEvent) -> void:
	var motion: InputEventMouseMotion = event as InputEventMouseMotion
	if motion == null or _has_ended:
		return
	var turn: Vector2 = motion.screen_relative * deg_to_rad(mouse_degrees_per_pixel * Settings.mouse_sensitivity)
	if Settings.invert_y:
		turn.y = -turn.y
	var yaw: float = rotation.y - turn.x
	var pitch: float = _camera.rotation.x - turn.y
	if _view_room.is_finite():
		yaw = _view_middle.x + clampf(angle_difference(_view_middle.x, yaw), -_view_room.x, _view_room.x)
		pitch = clampf(pitch, _view_middle.y - _view_room.y, _view_middle.y + _view_room.y)
	turn_to(yaw, pitch)


## Turns the view: yaw as rotation around y, zero looks along -z; pitch is positive upwards.
func turn_to(yaw: float, pitch: float = 0.0) -> void:
	rotation.y = yaw
	_camera.set_pitch(pitch)


## From now on she can look around only so far from a view, in radians: aside, and up or down. A room of
## zero leaves the view to turn_to() alone, and Vector2.INF sets it free again.
func keep_view_near(yaw: float, pitch: float, room: Vector2) -> void:
	_view_middle = Vector2(yaw, pitch)
	_view_room = room


## Somebody takes her along. Until let_go() her feet are where this says, whatever is in the way, and she
## stands. With "by_the_hand" both of her hands are busy.
func lead_to(feet: Vector3, by_the_hand: bool = false) -> void:
	_is_led = true
	_led_to = feet
	_is_pulled = by_the_hand


## She goes on by herself from where she is.
func let_go() -> void:
	_is_led = false
	_is_pulled = false
	_view_room = Vector2.INF


func get_motion() -> Motion:
	return _motion


## Whether she is pulling herself over an edge, or is pulled over one, with both hands.
func is_stepping_over_edge() -> bool:
	return _edge_step != null or _is_pulled


func is_crouching() -> bool:
	return _motion == Motion.WALK and _top < BALANCE.stand_height_m


func is_on_ground() -> bool:
	return _motion == Motion.WALK and _on_ground


## Where the eyes are, global.
func get_eyes() -> Vector3:
	return _camera.get_eyes()


## Whether the eyes are below the surface.
func is_under_water() -> bool:
	return get_eyes().y < _water_height


## The water above her feet. Zero where she is dry.
func get_depth() -> float:
	return maxf(_water_height - global_position.y, 0.0)


## What E would use now, or null.
func get_target() -> Interactable:
	return _reach.get_target()


## Whether she needs what a thing gives now. If not, the thing may show another text.
func set_need(gift: StringName, is_needed: bool) -> void:
	if is_needed:
		_needless.erase(gift)
	elif not gift in _needless:
		_needless.append(gift)


## What she stands on, or null.
func get_ground() -> Node3D:
	return _ground.node if is_on_ground() and _ground != null and is_instance_valid(_ground.node) else null


## The part of her that others see and hit.
func get_target_body() -> Target:
	return _target


## While she is held her keys do nothing.
func set_held(is_held: bool) -> void:
	_is_held = is_held


## Whether her keys and mouse buttons do anything now.
func takes_keys() -> bool:
	return not _is_held and not _has_ended and not QuestState.is_in_intro()


func reads_map() -> bool:
	return _map.is_unfolded()


## Puts her somewhere at once, standing, for tools, tests and checkpoints.
func place_at(feet: Vector3, yaw: float = 0.0) -> void:
	global_position = feet
	velocity = Vector3.ZERO
	_feet = feet
	_motion = Motion.WALK
	_top = BALANCE.stand_height_m
	_level_velocity = Vector3.ZERO
	_fall_speed = 0.0
	_on_ground = true
	_ground = null
	_rungs = null
	_left_rungs = null
	_edge_step = null
	_crouch_stays = false
	_run_stays = false
	_floats_at_once = true
	turn_to(yaw)
	_camera.jump_to(_feet, _eye_height())
	reset_physics_interpolation()


## A press of E ends the line of a conversation that sounds, and as long as the key stays down the lines after it
## too, up to a question or the end. No press that has begun with something else skips anything. This is not a thing
## that she does with her hands: it also works while she is held. True if E skips now and does nothing else.
func _skip_talk(presses: bool, is_key_free: bool, delta: float) -> bool:
	_skips_in_s -= delta
	_unskippable_s = 0.0 if VoicePlayer.is_skippable() else _unskippable_s + delta
	if presses:
		_skips = is_key_free and VoicePlayer.is_skippable()
		_skips_in_s = 0.0 if VoicePlayer.can_skip() else SKIPS_ON_FROM_S
	elif not _interact_was_down or _unskippable_s > SKIPS_END_AFTER_S:
		_skips = false
	if _skips and is_key_free and _skips_in_s <= 0.0 and VoicePlayer.can_skip():
		VoicePlayer.skip()
		_skips_in_s = SKIPS_ON_FROM_S if presses else SKIPS_EVERY_S
	return _skips


## She pays before she gets something. What she cannot pay, or has no need for, she does not buy.
func _use(thing: Interactable) -> void:
	# A map can also cost nothing. She has no need for another one all the same.
	if (thing.price > 0 or thing.gives in PlayerPurse.MAPS) and not thing.only_tells:
		if thing.is_needless(_needless):
			return
		if thing.price > 0 and not _purse.pay(thing.price):
			thing.refuse(self)
			return
	thing.use(self)
	if not thing.only_tells:
		used.emit(thing)


func _on_checkpoint_restored(_stage: int, place: Transform3D) -> void:
	if is_inside_tree():
		place_at(place.origin, place.basis.get_euler().y)


## The dam cracks. It does so again when she comes back after a failure before the choice.
func _on_stage_changed(stage: int) -> void:
	if is_inside_tree() and stage == QuestState.LAST_STAGE and QuestState.get_choice().is_empty():
		_camera.shake(1.0 / (1.0 + global_position.distance_to(DAM) / SHAKES_HALF_AT_M))


## The introduction has its own camera. She stands where the level begins, and nobody sees, hears or
## hurts her until it is over. Nothing can have happened to her yet, so there is nothing to put away.
func _on_intro_began() -> void:
	_target.is_active = false


## The key that has cut it short may still be held, and is no new press for her.
func _on_intro_ended() -> void:
	_target.is_active = not _has_ended
	_note_held_keys()


## The final shot has its own camera. She stays where she is, but nobody sees, hears or hurts her
## any more, and nothing of hers lies over the picture. Her parts have put away what they hold
## before this: they listen to the same signal and are connected first.
func _on_level_ended(_choice: StringName) -> void:
	_has_ended = true
	_target.is_active = false
	_map.fold()
	_reach.look_away()
	for layer: Node in find_children("*", "CanvasLayer", true, false):
		(layer as CanvasLayer).hide()
	for sound: Node in find_children("*", "AudioStreamPlayer", true, false):
		(sound as AudioStreamPlayer).stop()
	for sound: Node in find_children("*", "AudioStreamPlayer3D", true, false):
		(sound as AudioStreamPlayer3D).stop()
	for part: Node in [$Camera/Lamp, $Camera/Weapons, $Steps, $Condition, _purse, _map]:
		part.process_mode = Node.PROCESS_MODE_DISABLED


func _show_to_others() -> void:
	_target.height_m = _top
	_target.velocity = velocity
	_target.is_crouching = is_crouching()
	_target.is_on_ground = is_on_ground()
	_target.depth_m = get_depth()
	_target.eyes = get_eyes()


## The water goes on for some ticks after the level has left the tree, before it is freed.
func _on_water_level_changed(_height: float) -> void:
	if not is_inside_tree():
		return
	_water_height = WaterSystem.get_height_at(global_position)
	_floats_at_once = _floats_at_once or not WaterSystem.is_moving()


# Keys


## What is down now goes on, but not as a new press.
func _note_held_keys() -> void:
	_interact_was_down = _is_key_down(&"interact")
	_skips = false
	_run_was_down = _is_down(&"run")
	# Longer than any short press.
	_crouch_held_s = INF if _is_down(&"crouch") else 0.0


## True in the tick in which E goes down, also while she is held.
func _read_keys(delta: float) -> bool:
	if _is_down(&"crouch"):
		_crouch_held_s += delta
	elif _crouch_held_s > 0.0:
		_crouch_stays = _motion == Motion.WALK and not _crouch_stays and _crouch_held_s <= BALANCE.crouch_tap_s
		_crouch_held_s = 0.0
	if Settings.crouch_press == Settings.Press.HOLD:
		_crouch_stays = false
	var run_is_down: bool = _is_down(&"run")
	if Settings.run_press == Settings.Press.HOLD or (not run_is_down and not _can_go_on_running()):
		_run_stays = false
	elif run_is_down and not _run_was_down:
		_run_stays = not _run_stays
	_run_was_down = run_is_down
	var interact_is_down: bool = _is_key_down(&"interact")
	var presses_e: bool = interact_is_down and not _interact_was_down
	_interact_was_down = interact_is_down
	return presses_e


## One press of the key lasts until she stands still, crouches, swims or climbs.
func _can_go_on_running() -> bool:
	var stands: bool = _wish().is_zero_approx() and _level_velocity.is_zero_approx()
	return _motion == Motion.WALK and not is_crouching() and not stands


func _wants_to_run() -> bool:
	return _run_stays if Settings.run_press == Settings.Press.TOGGLE else _is_down(&"run")


## The key, if it does anything now.
func _is_down(action: StringName) -> bool:
	return takes_keys() and _is_key_down(action)


## Also true for a key that went down and up since the last tick.
func _is_key_down(action: StringName) -> bool:
	return Input.is_action_pressed(action) or Input.is_action_just_pressed(action)


## The direction that the keys ask for, global and level, no longer than 1.
func _wish() -> Vector3:
	if not takes_keys():
		return Vector3.ZERO
	var keys: Vector2 = Input.get_vector(&"move_left", &"move_right", &"move_forward", &"move_back")
	return global_basis * Vector3(keys.x, 0.0, keys.y)


# Walking


func _walk(delta: float) -> void:
	_ride_ground()
	if _depth() > BALANCE.swim_from_m and _grow_to(_swim_top()):
		_begin_to_swim()
		_swim(delta)
		return
	_choose_height()
	var wish: Vector3 = _wish()
	if _take_hold(wish):
		return
	if _on_ground:
		_walk_on_ground(wish, delta)
	else:
		_fall(wish, delta)


## Goes along with ground that has moved since the last tick.
func _ride_ground() -> void:
	if _ground == null or not is_instance_valid(_ground.node) or not _ground.node.is_inside_tree():
		return
	var frame: Transform3D = BodyProbe.frame_of(_ground.rid)
	if frame != _ground_frame:
		_feet = frame * (_ground_frame.affine_inverse() * _feet)
		_ground_frame = frame


func _walk_on_ground(wish: Vector3, delta: float) -> void:
	_level_velocity = _level_velocity.move_toward(wish * _walking_speed(), BALANCE.walk_acceleration_m_s2 * delta)
	var start: Vector3 = _feet
	_slide(_level_velocity * delta, true)
	var ground: BodyProbe.Ground = _probe.find_ground(_feet, STEP_SPACE_M, STEP_SPACE_M)
	if not _can_step_onto(ground):
		# Too low above, or too steep.
		_feet = start
		_level_velocity = Vector3.ZERO
		ground = _probe.find_ground(_feet, STEP_SPACE_M, STEP_SPACE_M)
	if ground == null:
		_leave_ground()
		return
	var rise: float = ground.place.y - _feet.y
	var way: Vector3 = _feet - start
	var slope: float = -(ground.normal.x * way.x + ground.normal.z * way.z) / ground.normal.y
	_camera.soften(Vector3.UP * (rise - slope))
	_stand_on(ground)


func _can_step_onto(ground: BodyProbe.Ground) -> bool:
	if ground == null:
		return not _probe.is_too_steep(_feet, STEP_SPACE_M, 0.0)
	var rise: float = ground.place.y - _feet.y
	if rise <= 0.0:
		return true
	return not _probe.sweep(_feet, Vector3.UP * rise, STEP_SPACE_M, _top)


func _fall(wish: Vector3, delta: float) -> void:
	_fall_speed += _gravity * delta
	if _depth() > 0.0:
		_fall_speed *= exp(-BALANCE.water_drag * delta)
	# No faster than the rays below can follow.
	_fall_speed = minf(_fall_speed, BALANCE.step_height_m / delta)
	_level_velocity = _level_velocity.move_toward(wish * _walking_speed(), BALANCE.fall_acceleration_m_s2 * delta)
	var start: Vector3 = _feet
	var drop: float = _fall_speed * delta
	_slide(_level_velocity * delta + Vector3.DOWN * drop, false)
	var ground: BodyProbe.Ground = _probe.find_ground(_feet, STEP_SPACE_M, 0.0)
	if ground != null and _can_step_onto(ground):
		_camera.soften(Vector3.UP * maxf(ground.place.y - start.y, 0.0))
		_stand_on(ground)
	elif start.y - _feet.y < drop * 0.1:
		# The sides of the body rest on something, for example in a crack as wide as she is.
		_leave_ground()
		_on_ground = true
		if not wish.is_zero_approx():
			_climb_over_edge(wish.normalized(), _feet.y + 2.0 * STEP_SPACE_M, _feet.y)


func _stand_on(ground: BodyProbe.Ground) -> void:
	_feet.y = ground.place.y
	_ground = ground
	_ground_frame = BodyProbe.frame_of(ground.rid)
	_on_ground = true
	_fall_speed = 0.0


func _leave_ground() -> void:
	_on_ground = false
	_ground = null
	_fall_speed = 0.0


func _walking_speed() -> float:
	var speed: float = BALANCE.walk_speed_m_s
	if is_crouching():
		speed = BALANCE.crouch_speed_m_s
	elif _wants_to_run():
		speed = BALANCE.run_speed_m_s
	var share: float = clampf(inverse_lerp(BALANCE.wade_from_m, BALANCE.swim_from_m, _depth()), 0.0, 1.0)
	return lerpf(speed, minf(speed, BALANCE.wade_speed_m_s), share)


## She crouches while the key asks for it, when something comes down on her head, as the lowest
## tier does, and where there is no room to stand up. In water she crouches by herself or by the
## key only as long as her eyes stay above it.
func _choose_height() -> void:
	var must_crouch: bool = _crouch_stays or _crouch_held_s > 0.0 \
			or _probe.is_covered(_feet, BALANCE.crouch_height_m, BALANCE.stand_height_m)
	if must_crouch and _depth() < BALANCE.crouch_height_m - EYES_BELOW_TOP_M:
		_top = BALANCE.crouch_height_m
	elif not _grow_to(BALANCE.stand_height_m):
		_top = BALANCE.crouch_height_m


## Makes the body higher if there is room for it, or lower.
func _grow_to(top: float) -> bool:
	if top > _top and _probe.sweep(_feet, Vector3.UP * (top - _top), STEP_SPACE_M, _top):
		return false
	_top = top
	return true


func _eye_height() -> float:
	return _top - EYES_BELOW_TOP_M


# Water


func _depth() -> float:
	return _water_height - _feet.y


## A swimmer hangs in the water so deep that she could just stand.
func _swim_top() -> float:
	return BALANCE.swim_from_m + BALANCE.swim_eyes_m + EYES_BELOW_TOP_M


func _begin_to_swim() -> void:
	_motion = Motion.SWIM
	_leave_ground()
	_crouch_stays = false


func _swim(delta: float) -> void:
	var wish: Vector3 = _wish()
	if _take_hold(wish):
		return
	var swim_level: float = _water_height - BALANCE.swim_from_m
	var is_pressed_under: bool = _feet.y + _eye_height() < _water_height
	_level_velocity = _level_velocity.move_toward(wish * BALANCE.swim_speed_m_s, BALANCE.swim_acceleration_m_s2 * delta)
	# On the surface nothing may push her down, but along a ceiling she follows its shape.
	var wall: Vector3 = _slide(_level_velocity * delta, not is_pressed_under)
	var pushes: bool = wall != Vector3.ZERO and wish.dot(-wall) > TOWARD
	if pushes and _climb_over_edge(-wall, _water_height + BALANCE.climb_out_m, swim_level + SWIM_MARGIN_M):
		return
	_fall_speed = 0.0
	var rise: float = swim_level - _feet.y
	if not _floats_at_once:
		var most: float = BALANCE.float_speed_m_s * delta
		rise = clampf(rise, -most, most)
		if pushes and is_pressed_under and _is_free_below(wish):
			rise = -most
	var is_held: bool = _probe.sweep(_feet, Vector3.UP * rise, STEP_SPACE_M, _top)
	_feet += _probe.travel
	var ground: BodyProbe.Ground = _probe.find_ground(_feet, STEP_SPACE_M, SWIM_MARGIN_M, false)
	if ground != null and _water_height - ground.place.y < BALANCE.swim_from_m - SWIM_MARGIN_M:
		_motion = Motion.WALK
		_camera.soften(Vector3.UP * (ground.place.y - _feet.y))
		_top = BALANCE.crouch_height_m
		_stand_on(ground)
		_choose_height()
	elif is_held and rise < 0.0 and _depth() < BALANCE.swim_from_m - SWIM_MARGIN_M:
		# The water has gone down and left her on the edge of something.
		_motion = Motion.WALK


## Whether a swimmer under a ceiling could pass below what stops her.
func _is_free_below(wish: Vector3) -> bool:
	for step: int in 4:
		_probe.sweep(_feet, Vector3.DOWN * BALANCE.step_height_m * (step + 1) * 0.5, STEP_SPACE_M, _top)
		if not _probe.sweep(_feet + _probe.travel, wish * EDGE_NEAREST_M, STEP_SPACE_M, _top):
			return true
	return false


## Begins to climb over the edge ahead if there is ground behind it between the two heights.
func _climb_over_edge(ahead: Vector3, highest: float, lowest: float) -> bool:
	var crouched: float = BALANCE.crouch_height_m
	_probe.sweep(_feet, Vector3.UP * (highest + 0.01 - _feet.y), STEP_SPACE_M, crouched)
	var lifted: Vector3 = _feet + _probe.travel
	var best: BodyProbe.Ground = null
	var distance: float = EDGE_NEAREST_M
	while distance <= EDGE_FARTHEST_M:
		var place: Vector3 = lifted + ahead * distance
		# From the feet up, so that nothing higher than the edge passes below her.
		if _probe.sweep(lifted, ahead * distance, 0.0, crouched):
			break
		var ground: BodyProbe.Ground = _probe.find_ground(place, 0.0, lifted.y - lowest, false)
		if ground != null and not _probe.sweep(
			place, Vector3.UP * (ground.place.y - lifted.y), STEP_SPACE_M, crouched
		):
			# An edge can be a thin side with a floor behind it, as on the boat. The floor is
			# where the ground goes on at one height.
			if best != null and absf(best.place.y - ground.place.y) < 0.02:
				break
			best = ground
		distance += EDGE_STEP_M
	if best == null:
		return false
	_step_over_edge(best.node, best.place, BALANCE.climb_out_s)
	return true


# Being led


## Without collisions, and without a step or a fall of her own.
func _be_led() -> void:
	_feet = _led_to
	_motion = Motion.WALK
	_top = BALANCE.stand_height_m
	_level_velocity = Vector3.ZERO
	_edge_step = null
	_rungs = null
	_crouch_stays = false
	_run_stays = false
	_leave_ground()
	_on_ground = true


# Edges


func _step_over_edge(onto: Node3D, place: Vector3, duration_s: float) -> void:
	_edge_step = EdgeStep.new()
	_edge_step.onto = onto
	_edge_step.from = onto.to_local(_feet)
	_edge_step.to = onto.to_local(place)
	_edge_step.duration_s = duration_s
	_level_velocity = Vector3.ZERO


## First up, then ahead.
func _go_on_over_edge(delta: float) -> void:
	_edge_step.passed_s += delta
	var share: float = minf(_edge_step.passed_s / _edge_step.duration_s, 1.0)
	if is_instance_valid(_edge_step.onto):
		var from: Vector3 = _edge_step.onto.to_global(_edge_step.from)
		var to: Vector3 = _edge_step.onto.to_global(_edge_step.to)
		_feet = from.lerp(to, smoothstep(0.2, 1.0, share))
		_feet.y = lerpf(from.y, to.y, smoothstep(0.0, 0.7, share))
	else:
		share = 1.0
	if share >= 1.0:
		_edge_step = null
		_rungs = null
		_motion = Motion.WALK
		_leave_ground()
		_on_ground = true
		_top = BALANCE.crouch_height_m
		_choose_height()


# Rungs


## Takes hold of rungs that she moves against, or that she falls past.
func _take_hold(wish: Vector3) -> bool:
	var falls: bool = _motion == Motion.WALK and not _on_ground
	if wish.is_zero_approx() and not falls and _left_rungs == null:
		return false
	var near: Array[Rungs] = _probe.find_rungs(_feet, _top)
	if _left_rungs != null and (not _left_rungs in near or (wish.is_zero_approx() and not falls)):
		_left_rungs = null
	for rungs: Rungs in near:
		if rungs == _left_rungs:
			continue
		var from_top: bool = falls and _falls_along(rungs)
		if from_top or _moves_against(rungs, wish):
			_begin_to_climb(rungs, from_top)
			return true
	return false


func _moves_against(rungs: Rungs, wish: Vector3) -> bool:
	if not rungs.is_open():
		return false
	var ahead: Vector3 = rungs.get_forward()
	if wish.dot(ahead) < TOWARD or (-global_basis.z).dot(ahead) < TOWARD:
		return false
	var lowest: float = -BALANCE.swim_from_m if _motion == Motion.SWIM else -STEP_SPACE_M
	var off: Vector3 = _offset_from(rungs)
	if absf(off.x) > rungs.width * 0.5 + HOLD_SIDE_M or absf(off.z) > HOLD_AHEAD_M:
		return false
	if off.y <= lowest or off.y >= rungs.height - Rungs.STEP_M:
		return false
	# A floor can lie between her and rungs that begin above her, as the raised lowest tier does.
	var way: Vector3 = rungs.climber_at(clampf(off.y, 0.0, rungs.height)) - _feet
	return not _probe.sweep(_feet, way, STEP_SPACE_M, BALANCE.crouch_height_m)


func _falls_along(rungs: Rungs) -> bool:
	var off: Vector3 = _offset_from(rungs)
	return (
		rungs.is_open()
		and absf(off.x) <= rungs.width * 0.5 + HOLD_SIDE_M and absf(off.z) <= HOLD_FALLING_M
		and off.y > Rungs.STEP_M and off.y <= rungs.height
	)


## How far her feet are from the way of a climber: aside, and ahead of or behind it; y is
## the height above the foot.
func _offset_from(rungs: Rungs) -> Vector3:
	var place: Vector3 = rungs.to_local(_feet)
	var way: Vector3 = rungs.to_local(rungs.climber_at(clampf(place.y, 0.0, rungs.height)))
	return Vector3(place.x - way.x, place.y, place.z - way.z)


func _begin_to_climb(rungs: Rungs, from_top: bool) -> void:
	_motion = Motion.CLIMB
	_rungs = rungs
	_climbed_m = clampf(rungs.to_local(_feet).y, 0.0, rungs.height)
	_down_until_release = from_top
	_level_velocity = Vector3.ZERO
	_leave_ground()
	_crouch_stays = false
	_top = BALANCE.stand_height_m
	var place: Vector3 = rungs.climber_at(_climbed_m)
	_camera.soften(place - _feet)
	_feet = place


func _climb(delta: float, lets_go: bool) -> void:
	if lets_go or not is_instance_valid(_rungs):
		_leave_rungs()
		return
	var way: float = Input.get_axis(&"move_back", &"move_forward") if takes_keys() else 0.0
	if _down_until_release:
		_down_until_release = MOVE_ACTIONS.any(_is_down)
		way = -1.0 if _down_until_release else 0.0
	_climbed_m = clampf(_climbed_m + way * BALANCE.climb_speed_m_s * delta, 0.0, _rungs.height)
	_feet = _rungs.climber_at(_climbed_m)
	if way > 0.0:
		if _climbed_m >= _rungs.height and _rungs.is_open():
			_step_over_edge(_rungs, _rungs.get_landing(), BALANCE.step_off_rungs_s)
		return
	if _depth() > BALANCE.swim_from_m:
		_leave_rungs()
		# No pause for a swimmer: she takes hold again only by swimming against them.
		_left_rungs = null
		_top = _swim_top()
		_begin_to_swim()
		return
	var ground: BodyProbe.Ground = _probe.find_ground(_feet, STEP_SPACE_M, SWIM_MARGIN_M, false)
	if ground != null:
		_leave_rungs()
		_camera.soften(Vector3.UP * (ground.place.y - _feet.y))
		_stand_on(ground)
	elif _climbed_m <= 0.0:
		_leave_rungs()


## She falls unless something else is found for her.
func _leave_rungs() -> void:
	_motion = Motion.WALK
	_left_rungs = _rungs
	_rungs = null
	_leave_ground()
	_top = BALANCE.crouch_height_m
	_choose_height()


# Moving


## Moves her as far as it goes and along what is in the way. With "level" set every wall
## counts as upright, so that she is pushed neither up nor down. Returns the direction away
## from the first wall, level, or zero.
func _slide(motion: Vector3, level: bool) -> Vector3:
	var first_wall: Vector3 = Vector3.ZERO
	var start: Vector3 = _feet
	var rest: Vector3 = _keep_off_enemies(motion)
	for attempt: int in 4:
		var stopped: bool = _probe.sweep(_feet, rest, STEP_SPACE_M, _top)
		_feet += _probe.travel
		if not stopped:
			break
		var away: Vector3 = _probe.normal
		var upright: Vector3 = Vector3(away.x, 0.0, away.z)
		if first_wall == Vector3.ZERO and upright.length() > 0.1:
			first_wall = upright.normalized()
		if level and upright.length() > 0.1:
			away = upright.normalized()
		rest = _along(_probe.remainder, away)
		var whole: Vector3 = _along(_level_velocity + Vector3.DOWN * _fall_speed, away)
		_level_velocity = Vector3(whole.x, 0.0, whole.z)
		_fall_speed = maxf(-whole.y, 0.0)
		if rest.dot(motion) <= 0.0:
			break
	if _presses_into_enemy(start):
		_feet = Vector3(start.x, _feet.y, start.z)
		_level_velocity = Vector3.ZERO
	return first_wall


## She goes round an enemy and not through it. Whoever comes nearer by itself does not push her,
## and she can always go away from it.
func _keep_off_enemies(motion: Vector3) -> Vector3:
	var rest: Vector3 = motion
	for enemy: Target in _find_enemies_beside():
		var off: Vector3 = _level_way(enemy.global_position, _feet)
		if off.length() > 0.01 and off.length() < BALANCE.body_radius_m + enemy.radius_m:
			rest = _along(rest, off.normalized())
	return rest


## Whether she has come so near to an enemy that she would be in its body. Between an enemy and
## a wall she can squeeze past at this distance, so that nobody shuts her in.
func _presses_into_enemy(start: Vector3) -> bool:
	for enemy: Target in _find_enemies_beside():
		var distance: float = _level_way(enemy.global_position, _feet).length()
		var nearest: float = (BALANCE.body_radius_m + enemy.radius_m) * SQUEEZED_SHARE
		if distance < nearest and distance < _level_way(enemy.global_position, start).length():
			return true
	return false


## The living enemies at her height.
func _find_enemies_beside() -> Array[Target]:
	var found: Array[Target] = []
	for node: Node in get_tree().get_nodes_in_group(Target.ENEMY_GROUP):
		var enemy: Target = node as Target
		var bottom: float = enemy.global_position.y
		if enemy.is_active and bottom <= _feet.y + _top and bottom + enemy.height_m >= _feet.y:
			found.append(enemy)
	return found


func _level_way(from: Vector3, to: Vector3) -> Vector3:
	return Vector3(to.x - from.x, 0.0, to.z - from.z)


func _along(motion: Vector3, away: Vector3) -> Vector3:
	return motion.slide(away) if motion.dot(away) < 0.0 else motion
