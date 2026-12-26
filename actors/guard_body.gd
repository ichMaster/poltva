class_name GuardBody
extends Node3D
## How a guard looks: one of three men in the dress of the Masons, a hammer in the right hand and
## a lantern in the left one. The pose tells what he is about to do, so that it can be read from
## afar: the lantern hangs low, is lifted to search, and the hammer goes up before a blow. The
## disc on his cap shines only to where he looks. MasonGuard says what to show in every physics
## tick.
##
## The model and its clips come from tools/blender/mason_guard.py. A posture is mixed here from
## the clip of somebody who stands and that of somebody who moves. The legs go as fast as he does,
## so no foot slides. The lantern swings by itself.

## A foot has come down.
signal stepped

enum Pose { CALM, SEARCHING, ATTACKING, WINDUP, STRUCK, WOUNDED, HURRYING, CLIMBING, SWIMMING, DEAD }

const BALANCE: Balance = preload("res://data/balance.tres")
## The three men: their meshes in the model, and their height as a share of 1.80 m.
const MEN: Array[StringName] = [&"Bearded", &"Stout", &"Gaunt"]
const HEIGHTS: Array[float] = [1.0, 0.975, 1.035]
## What he does on the spot and while he moves.
const STANDS: Dictionary[Pose, StringName] = {
	Pose.CALM: &"calm_stand", Pose.SEARCHING: &"search_stand", Pose.ATTACKING: &"attack_stand",
	Pose.WINDUP: &"windup", Pose.STRUCK: &"struck", Pose.WOUNDED: &"wounded_stand",
	Pose.HURRYING: &"search_stand", Pose.CLIMBING: &"climb", Pose.SWIMMING: &"tread", Pose.DEAD: &"fall",
}
const MOVES: Dictionary[Pose, StringName] = {
	Pose.CALM: &"calm_walk", Pose.SEARCHING: &"search_walk", Pose.ATTACKING: &"attack_run",
	Pose.WOUNDED: &"wounded_run", Pose.HURRYING: &"hurry_run", Pose.CLIMBING: &"climb", Pose.SWIMMING: &"swim",
}
const ON_FEET: Array[Pose] = [
	Pose.CALM, Pose.SEARCHING, Pose.ATTACKING, Pose.WINDUP, Pose.STRUCK, Pose.WOUNDED, Pose.HURRYING,
]
## The way that one round of a clip leads, as in tools/blender/masons/clips.py, and the time that
## it takes at an easy pace. Whoever is much slower takes shorter steps instead of slower ones.
const STRIDES_M: Dictionary[StringName, float] = {
	&"calm_walk": 1.36, &"search_walk": 1.46, &"attack_run": 2.26, &"hurry_run": 2.26, &"wounded_run": 1.98,
	&"wade": 1.10, &"climb": 0.60, &"swim": 1.40,
}
const EASY_ROUND_S: Dictionary[StringName, float] = {
	&"calm_walk": 1.13, &"search_walk": 0.81, &"attack_run": 0.66, &"hurry_run": 0.66, &"wounded_run": 0.58,
	&"wade": 0.90, &"climb": 0.40, &"swim": 1.10,
}
const SHORT_STEPS: float = 0.6
## One movement passes into the next in this time, a quick one in the shorter time.
const FADE_S: float = 0.26
const QUICK_FADE_S: float = 0.18
## He sets off and stops in this time.
const SET_OFF_S: float = 0.18
## Turning on the spot he takes small steps: so far leads one round of the clip. He never makes
## more rounds than this in a second.
const TURN_ROUND_DEG: float = 100.0
const TURN_ROUNDS_HZ: float = 2.2
const TURNS_FROM_DEG_S: float = 25.0
## The water at which he begins to wade, and at which he does nothing else.
const WADES_FROM_M: float = 0.35
const WADES_M: float = 0.75
## How much of a look to the side each part turns. The trunk takes both arms along.
const LOOK_SHARES: Dictionary[StringName, float] = {&"spine": 0.17, &"chest": 0.28, &"neck": 0.22, &"head": 0.33}
## A hit throws him about for this time: how far his trunk bends and turns, in degrees.
const STAGGER_S: float = 0.6
const STAGGER_DEG: Vector2 = Vector2(26.0, 34.0)
## The lantern: from the ring to its weight and to the flame, how fast its swinging ends, and what
## it bears at most, in metres per second squared.
const LANTERN_WEIGHT_M: float = 0.20
const FLAME_M: float = 0.186
const LANTERN_CALMS: float = 1.6
const LANTERN_BEARS: float = 30.0
const WIDEST_SWING: float = 0.75
const JUMP_M: float = 1.0
const GRAVITY: float = 9.8
## A hammer on the ground: how far its middle is above it.
const HAMMER_LIES_M: float = 0.034
const GROUND_BELOW_M: float = 4.0
## Head and feet of somebody who lies on the ground are this far from the middle, and the ground
## under him is no steeper than this.
const LIES_M: float = 0.75
const STEEPEST_DEG: float = 32.0
## Further than this from the camera, where he is some thirty pixels high or behind walls, his
## posture is worked out only once in so many ticks. He walks on and is heard as always.
const FAR_M: float = 40.0
const FAR_TICKS: int = 6
const SINKS_M_S: float = 0.8

var pose: Pose = Pose.CALM

var _clips: Dictionary[StringName, Clip] = {}
var _bones: Dictionary[StringName, int] = {}
var _legs: PackedInt32Array = []
var _rests: Array[Transform3D] = []
## The posture that is being mixed, and the one from which it fades.
var _turns: Array[Quaternion] = []
var _places: PackedVector3Array = []
var _turns_before: Array[Quaternion] = []
var _places_before: PackedVector3Array = []
var _fade: float = 0.0
var _fade_s: float = FADE_S
var _has_posture: bool = false

var _height: float = 1.0
## Rounds of the steps, seconds in the present pose and of standing, and the share of moving.
var _phase: float = 0.0
var _pose_s: float = 0.0
var _stood_s: float = 0.0
var _moving: float = 0.0
var _turning: float = 0.0
var _turn_phase: float = 0.0
var _yaw: float = 0.0
var _y: float = 0.0
var _stagger: float = 0.0

## Of the ring of the lantern, in the world. The swing is how far the weight is off to the side,
## as a share of the length.
var _ring: Vector3 = Vector3.INF
var _ring_velocity: Vector3 = Vector3.ZERO
var _swing: Vector3 = Vector3.ZERO
var _swing_velocity: Vector3 = Vector3.ZERO

var _has_fallen: bool = false
## The ticks and the time since the skeleton was moved last.
var _still_ticks: int = FAR_TICKS
var _still_s: float = 0.0
var _lies_tilted: float = 0.0
var _lies_lower_m: float = 0.0

var _has_hammer: bool = true
var _hammer_ground_y: float = -INF
var _hammer_fall_m_s: float = 0.0

@onready var _model: Node3D = $Model
@onready var _skeleton: Skeleton3D = $Model/Skeleton/Skeleton3D
@onready var _lost_hammer: MeshInstance3D = $Model/Hammer
@onready var _lantern: Node3D = $Trunk/LanternArm/Lantern


## One movement of the model with the numbers of its tracks for every bone, or -1.
class Clip:
	var animation: Animation
	var turns: PackedInt32Array = []
	var places: PackedInt32Array = []


func _ready() -> void:
	# Guards who stand side by side in a scene are different men.
	_dress(get_parent().get_index() % MEN.size())
	_read_model()
	_yaw = global_rotation.y
	_y = global_position.y
	_stood_s = fposmod(global_position.x * 1.7 + global_position.z * 0.9, 6.0)


func _dress(man: int) -> void:
	for index: int in MEN.size():
		var mesh: MeshInstance3D = _skeleton.get_node(NodePath(MEN[index]))
		if index == man:
			mesh.visible = true
			mesh.set_instance_shader_parameter(&"seed", float(index) * 0.37)
		else:
			mesh.free()
	_height = HEIGHTS[man]
	_model.scale = Vector3.ONE * _height


func _read_model() -> void:
	for bone: int in _skeleton.get_bone_count():
		var bone_name: StringName = _skeleton.get_bone_name(bone)
		_bones[bone_name] = bone
		_rests.append(_skeleton.get_bone_rest(bone))
		_turns.append(Quaternion.IDENTITY)
		_places.append(Vector3.ZERO)
		if bone_name == &"pelvis" or bone_name.get_slice("_", 0) in ["thigh", "shin", "foot", "toes", "skirt", "hem"]:
			_legs.append(bone)
	var player: AnimationPlayer = $Model/AnimationPlayer
	for clip_name: StringName in player.get_animation_list():
		var clip: Clip = Clip.new()
		clip.animation = player.get_animation(clip_name)
		for bone: int in _skeleton.get_bone_count():
			var path: NodePath = NodePath("Skeleton/Skeleton3D:" + _skeleton.get_bone_name(bone))
			clip.turns.append(clip.animation.find_track(path, Animation.TYPE_ROTATION_3D))
			clip.places.append(clip.animation.find_track(path, Animation.TYPE_POSITION_3D))
		_clips[clip_name] = clip
	player.free()


## "look" is where he looks, turned from straight ahead, in radians. "moved_m" is the way since
## the last tick, up the rungs as well.
func show_as(new_pose: Pose, look: float, moved_m: float, delta: float) -> void:
	var guard: Enemy = get_parent() as Enemy
	if guard != null and guard.is_dead():
		new_pose = Pose.DEAD
	if new_pose != pose or not _has_posture:
		_begin(new_pose)
	_pose_s += delta
	_stood_s += delta
	_go(moved_m, delta)
	_still_ticks += 1
	_still_s += delta
	if _still_ticks < FAR_TICKS and _is_far():
		return
	_move_skeleton(look, _still_s)
	_still_ticks = 0
	_still_s = 0.0


func _is_far() -> bool:
	var camera: Camera3D = get_viewport().get_camera_3d()
	return camera != null and camera.global_position.distance_squared_to(global_position) > FAR_M * FAR_M


func _move_skeleton(look: float, delta: float) -> void:
	_mix_posture(delta)
	_fade_in(delta)
	_look_aside(look if pose != Pose.DEAD else 0.0)
	_suffer(delta)
	for bone: int in _turns.size():
		_skeleton.set_bone_pose_rotation(bone, _turns[bone])
	for bone_name: StringName in [&"pelvis", &"hammer"] as Array[StringName]:
		_skeleton.set_bone_pose_position(_bones[bone_name], _places[_bones[bone_name]])
	if ON_FEET.has(pose) and (_fade > 0.0 or _moving > 0.0 and _moving < 1.0):
		_keep_feet_on_ground()
	_swing_lantern(delta)
	if _lost_hammer.visible:
		_let_hammer_fall(delta)


## He has been hit: he doubles up, lets it fall and will not strike again.
func drop_hammer() -> void:
	if not _has_hammer:
		return
	_has_hammer = false
	_stagger = 1.0
	var bone: int = _bones[&"hammer"]
	var in_hand: Transform3D = _skeleton.global_transform * _skeleton.get_bone_global_pose(bone)
	_skeleton.set_bone_pose_scale(bone, Vector3.ONE * 0.001)
	_lost_hammer.top_level = true
	_lost_hammer.global_transform = in_hand * _skeleton.get_bone_global_rest(bone).affine_inverse()
	_lost_hammer.visible = true
	_hammer_ground_y = _find_ground(in_hand.origin)


## Where the fist holds the hammer, global.
func get_hammer_grip() -> Vector3:
	return _skeleton.global_transform * _skeleton.get_bone_global_pose(_bones[&"hammer"]).origin


# The posture


func _begin(new_pose: Pose) -> void:
	var quick: bool = new_pose == Pose.WINDUP or new_pose == Pose.DEAD
	# A blow goes on where the hammer has landed.
	if _has_posture and not (pose == Pose.WINDUP and new_pose == Pose.STRUCK):
		_turns_before = _turns.duplicate()
		_places_before = _places.duplicate()
		_fade = 1.0
		_fade_s = QUICK_FADE_S if quick else FADE_S
	if new_pose == Pose.DEAD:
		drop_hammer()
		_stagger = 0.0
	_has_posture = true
	pose = new_pose
	_pose_s = 0.0


## Moves the legs on. In deep water he wades, whatever else he is doing.
func _go(moved_m: float, delta: float) -> void:
	var yaw: float = global_rotation.y
	var turned: float = angle_difference(_yaw, yaw)
	_yaw = yaw
	var rise: float = global_position.y - _y
	_y = global_position.y
	var wanted: float = 0.0
	if MOVES.has(pose):
		var clip: StringName = MOVES[pose]
		var wading: float = _get_wading()
		var stride: float = lerpf(STRIDES_M[clip], STRIDES_M[&"wade"], wading) * _height
		var easy_m_s: float = stride / lerpf(EASY_ROUND_S[clip], EASY_ROUND_S[&"wade"], wading) * SHORT_STEPS
		var speed: float = moved_m / delta
		wanted = minf(speed / easy_m_s, 1.0)
		if pose == Pose.CLIMBING:
			_phase += moved_m / stride * (-1.0 if rise < 0.0 else 1.0)
		elif speed > 0.05:
			var before: int = floori(_phase * 2.0)
			_phase += maxf(speed, easy_m_s) * delta / stride
			if pose != Pose.SWIMMING and floori(_phase * 2.0) != before:
				stepped.emit()
	_moving = move_toward(_moving, wanted, delta / SET_OFF_S)
	var turn_deg_s: float = absf(rad_to_deg(turned)) / delta
	var turns_here: bool = MOVES.has(pose) and pose != Pose.CLIMBING and pose != Pose.SWIMMING and turn_deg_s > TURNS_FROM_DEG_S
	_turning = move_toward(_turning, 1.0 if turns_here else 0.0, delta / SET_OFF_S)
	if turns_here:
		_turn_phase += clampf(rad_to_deg(turned) / TURN_ROUND_DEG, -TURN_ROUNDS_HZ * delta, TURN_ROUNDS_HZ * delta)


func _get_wading() -> float:
	if pose == Pose.CLIMBING or pose == Pose.SWIMMING:
		return 0.0
	return smoothstep(WADES_FROM_M, WADES_M, WaterSystem.get_height_at(global_position) - global_position.y)


func _mix_posture(delta: float) -> void:
	match pose:
		Pose.WINDUP:
			_take(&"windup", minf(_pose_s / BALANCE.enemy_windup_s, 1.0))
		Pose.STRUCK:
			_take(&"struck", minf(_pose_s / MasonGuard.STRUCK_S, 1.0))
		Pose.DEAD:
			var clip: Animation = _clips[&"fall"].animation
			_take(&"fall", minf(_pose_s / clip.length, 1.0))
			_lie_down(smoothstep(0.35, 1.0, _pose_s / clip.length), delta)
		Pose.CLIMBING:
			_take(&"climb", fposmod(_phase, 1.0))
		_:
			if _moving < 1.0:
				var stands: StringName = STANDS[pose]
				_take(stands, fposmod(_stood_s / _clips[stands].animation.length, 1.0))
				if _turning > 0.0:
					_add(&"turn", fposmod(_turn_phase, 1.0), _turning, _legs)
				if _moving > 0.0:
					_add(MOVES[pose], fposmod(_phase, 1.0), _moving)
			else:
				_take(MOVES[pose], fposmod(_phase, 1.0))
			var wading: float = _get_wading()
			if wading > 0.0:
				_add(&"wade", fposmod(_phase, 1.0), wading * maxf(_moving, 0.35))


## Puts the whole body into one moment of a clip, at a share of its length.
func _take(clip_name: StringName, share: float) -> void:
	var clip: Clip = _clips[clip_name]
	var time: float = share * clip.animation.length
	for bone: int in _turns.size():
		var track: int = clip.turns[bone]
		_turns[bone] = clip.animation.rotation_track_interpolate(track, time) if track >= 0 else _rests[bone].basis.get_rotation_quaternion()
		track = clip.places[bone]
		_places[bone] = clip.animation.position_track_interpolate(track, time) if track >= 0 else _rests[bone].origin


## Mixes such a moment into the posture, for all bones or only for some.
func _add(clip_name: StringName, share: float, weight: float, only: PackedInt32Array = []) -> void:
	var clip: Clip = _clips[clip_name]
	var time: float = share * clip.animation.length
	for index: int in _turns.size() if only.is_empty() else only.size():
		var bone: int = index if only.is_empty() else only[index]
		var track: int = clip.turns[bone]
		if track >= 0:
			_turns[bone] = _turns[bone].slerp(clip.animation.rotation_track_interpolate(track, time), weight)
		track = clip.places[bone]
		if track >= 0:
			_places[bone] = _places[bone].lerp(clip.animation.position_track_interpolate(track, time), weight)


func _fade_in(delta: float) -> void:
	if _fade <= 0.0:
		return
	_fade = maxf(_fade - delta / _fade_s, 0.0)
	var share: float = smoothstep(0.0, 1.0, _fade)
	for bone: int in _turns.size():
		_turns[bone] = _turns[bone].slerp(_turns_before[bone], share)
		_places[bone] = _places[bone].lerp(_places_before[bone], share)


## The bones of the trunk point upward, so their own y is the axis of a turn to the side.
func _look_aside(look: float) -> void:
	if is_zero_approx(look):
		return
	for bone_name: StringName in LOOK_SHARES:
		var bone: int = _bones[bone_name]
		_turns[bone] = Quaternion(Vector3.UP, look * LOOK_SHARES[bone_name]) * _turns[bone]


## Doubles up around the wounded arm for a moment.
func _suffer(delta: float) -> void:
	if _stagger <= 0.0:
		return
	_stagger = maxf(_stagger - delta / STAGGER_S, 0.0)
	var jolt: float = sin((1.0 - _stagger) * PI) * _stagger * 2.0
	var bend: Quaternion = Quaternion(Vector3.RIGHT, deg_to_rad(-STAGGER_DEG.x * jolt * 0.5))
	var turn: Quaternion = Quaternion(Vector3.UP, deg_to_rad(STAGGER_DEG.y * jolt * 0.5))
	for bone_name: StringName in [&"spine", &"chest"] as Array[StringName]:
		var bone: int = _bones[bone_name]
		_turns[bone] = turn * bend * _turns[bone]


## Lays him along the ground under him, which may be a slope or the bank of the canal. In deep
## water he sinks to it.
func _lie_down(share: float, delta: float) -> void:
	if share <= 0.0:
		return
	if not _has_fallen:
		_has_fallen = true
		var ahead: Vector3 = -global_basis.z * LIES_M
		var head_y: float = _find_ground(global_position + ahead + Vector3.UP * 0.8)
		var feet_y: float = _find_ground(global_position - ahead + Vector3.UP * 0.8)
		if head_y > -INF and feet_y > -INF:
			var steepest: float = deg_to_rad(STEEPEST_DEG)
			_lies_tilted = clampf(atan2(head_y - feet_y, LIES_M * 2.0), -steepest, steepest)
			_lies_lower_m = (head_y + feet_y) * 0.5 - global_position.y
	_model.rotation.x = _lies_tilted * share
	_model.position.y = move_toward(_model.position.y, _lies_lower_m, SINKS_M_S * delta)


## The height of the ground under a place, or -INF.
func _find_ground(from: Vector3) -> float:
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * GROUND_BELOW_M, Enemy.SOLID)
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(ray)
	return -INF if hit.is_empty() else (hit["position"] as Vector3).y


## Between two clips a foot could sink into the ground. Then the whole body comes up.
func _keep_feet_on_ground() -> void:
	var sinks: float = 0.0
	for bone_name: StringName in [&"foot_r", &"foot_l", &"toes_r", &"toes_l"] as Array[StringName]:
		var bone: int = _bones[bone_name]
		sinks = maxf(sinks, _skeleton.get_bone_global_rest(bone).origin.y - _skeleton.get_bone_global_pose(bone).origin.y)
	if sinks > 0.0:
		var pelvis: int = _bones[&"pelvis"]
		_skeleton.set_bone_pose_position(pelvis, _places[pelvis] + Vector3.UP * sinks)


# What he carries


## The ring goes with the hand, and the weight below it is slow to follow.
func _swing_lantern(delta: float) -> void:
	var bone: int = _bones[&"lantern"]
	var hand: Transform3D = _skeleton.get_bone_global_pose(_skeleton.get_bone_parent(bone))
	var to_world: Transform3D = _skeleton.global_transform
	var ring: Vector3 = to_world * (hand * _places[bone])
	# At a checkpoint he is put somewhere else at once.
	var velocity: Vector3 = (ring - _ring) / delta if ring.distance_to(_ring) < JUMP_M else Vector3.ZERO
	var push: Vector3 = ((velocity - _ring_velocity) / delta * Vector3(1.0, 0.0, 1.0)).limit_length(LANTERN_BEARS)
	_ring = ring
	_ring_velocity = velocity
	_swing_velocity += (-_swing * GRAVITY - push) / LANTERN_WEIGHT_M * delta
	_swing_velocity *= maxf(1.0 - LANTERN_CALMS * delta, 0.0)
	_swing = (_swing + _swing_velocity * delta).limit_length(WIDEST_SWING)
	var down: Vector3 = (global_basis.orthonormalized().inverse() * _swing + Vector3.DOWN).normalized()
	var hangs: Basis = Basis(Quaternion(Vector3.DOWN, down)) * _skeleton.get_bone_global_rest(bone).basis
	_skeleton.set_bone_pose_position(bone, _places[bone])
	_skeleton.set_bone_pose_rotation(bone, (hand.basis.inverse() * hangs).get_rotation_quaternion())
	_lantern.position = _model.transform * (hand * _places[bone] + down * FLAME_M)


## Falls straight down and comes to lie on its side.
func _let_hammer_fall(delta: float) -> void:
	var place: Vector3 = _lost_hammer.to_global(_skeleton.get_bone_global_rest(_bones[&"hammer"]).origin)
	var lies_y: float = _hammer_ground_y + HAMMER_LIES_M
	if _hammer_ground_y == -INF or place.y <= lies_y:
		return
	_hammer_fall_m_s += GRAVITY * delta
	var left_m: float = place.y - lies_y
	var step_m: float = minf(_hammer_fall_m_s * delta, left_m)
	# The handle along the ground, and the head on its side.
	var along: Vector3 = _lost_hammer.global_basis.z * Vector3(1.0, 0.0, 1.0)
	along = along.normalized() if along.length() > 0.01 else global_basis.z
	var flat: Basis = Basis(Vector3.UP, along.cross(Vector3.UP), along)
	var turned: Basis = _lost_hammer.global_basis.orthonormalized().slerp(flat.orthonormalized(), step_m / left_m)
	var rest: Vector3 = _skeleton.get_bone_global_rest(_bones[&"hammer"]).origin
	_lost_hammer.global_transform = Transform3D(turned, place + Vector3.DOWN * step_m - turned * rest)
