class_name PlayerHand
extends Node3D
## One of her hands. tools/blender/player/grips.py closes it around each thing: a grip is the place
## of the wrist in the space of the thing and the turn of every joint. This node goes from one
## grip to another and decides nothing. The arm always comes from the same side, wherever the thing turns.

const SKIN: Material = preload("res://materials/hands_skin.tres")
## The first bone holds the place of the whole hand.
const WRIST: int = 0
const FOREARM: StringName = &"forearm"
const ELBOW: StringName = &"elbow"
## From the wrist to the end of the sleeve, and how much it can be drawn out.
const SLEEVE_M: float = 0.33
const MOST_DRAWN_M: float = 0.34

@export var model: PackedScene
## Out of the picture, where the sleeve ends: seen from her eyes and in the real size, as in the space of the
## node that holds the thing.
@export var arm_from: Vector3 = Vector3(0.36, -0.62, 0.10)
## A wrist does not bend farther.
@export_range(0.0, 90.0, 1.0, "radians_as_degrees") var most_bend: float = deg_to_rad(62.0)

var _skeleton: Skeleton3D
var _forearm: int = -1
var _elbow: int = -1
## The places of all bones in each grip, in the order of the skeleton.
var _grips: Dictionary[StringName, Array] = {}


func _ready() -> void:
	var hand: Node = model.instantiate()
	add_child(hand)
	_skeleton = hand.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	_forearm = _skeleton.find_bone(FOREARM)
	_elbow = _skeleton.find_bone(ELBOW)
	for mesh: Node in hand.find_children("*", "MeshInstance3D", true, false):
		(mesh as MeshInstance3D).material_override = SKIN
		(mesh as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var clips: AnimationPlayer = hand.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	for grip: StringName in clips.get_animation_list():
		_grips[grip] = _read(clips.get_animation(grip))
	# Nothing moves by itself.
	clips.free()


func has_grip(grip: StringName) -> bool:
	return _grips.has(grip)


## Closes the hand around a thing that lies at this place.
func hold(grip: StringName, at: Transform3D = Transform3D.IDENTITY) -> void:
	change(grip, at, grip, at, 0.0)


## A part of the way, 0 to 1, from one thing to another.
func change(from: StringName, from_at: Transform3D, to: StringName, to_at: Transform3D, share: float) -> void:
	var first: Array = _grips[from]
	var second: Array = _grips[to]
	for bone: int in _skeleton.get_bone_count():
		var start: Transform3D = first[bone]
		var end: Transform3D = second[bone]
		if bone == WRIST:
			start = from_at * start
			end = to_at * end
		_skeleton.set_bone_pose(bone, start if share <= 0.0 else start.interpolate_with(end, share))
	_point_arm()


## Turns the forearm to where the arm comes from, by the shortest way from a straight wrist, and draws the
## sleeve out if it is far.
func _point_arm() -> void:
	var here: Transform3D = get_parent_node_3d().transform * transform
	var straight: Transform3D = _skeleton.get_bone_pose(WRIST) * _skeleton.get_bone_rest(_forearm)
	var way: Vector3 = here.affine_inverse() * arm_from - straight.origin
	var drawn_m: float = clampf(way.length() - SLEEVE_M, 0.0, MOST_DRAWN_M)
	_skeleton.set_bone_pose_position(_elbow, _skeleton.get_bone_rest(_elbow).origin + Vector3.UP * drawn_m)
	var along: Vector3 = straight.basis.y.normalized()
	var axis: Vector3 = along.cross(way)
	if axis.is_zero_approx():
		return
	var turned: Basis = Basis(axis.normalized(), minf(along.angle_to(way), most_bend)) * straight.basis
	var local: Basis = _skeleton.get_bone_pose(WRIST).basis.inverse() * turned
	_skeleton.set_bone_pose_rotation(_forearm, local.get_rotation_quaternion())


func _read(clip: Animation) -> Array[Transform3D]:
	var places: Array[Transform3D] = []
	for bone: int in _skeleton.get_bone_count():
		places.append(_skeleton.get_bone_rest(bone))
	for track: int in clip.get_track_count():
		var bone: int = _skeleton.find_bone(clip.track_get_path(track).get_concatenated_subnames())
		if bone < 0:
			continue
		match clip.track_get_type(track):
			Animation.TYPE_POSITION_3D:
				places[bone].origin = clip.position_track_interpolate(track, 0.0)
			Animation.TYPE_ROTATION_3D:
				places[bone].basis = Basis(clip.rotation_track_interpolate(track, 0.0))
	return places
