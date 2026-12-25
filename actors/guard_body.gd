class_name GuardBody
extends Node3D
## How a guard looks: a body of simple shapes, a hammer in the right hand and a lantern in the
## left one. The pose tells what he is about to do, so that it can be read from afar: the
## lantern hangs low, is lifted to search, and the hammer goes up before a blow. The disc on
## his cap shines only to where he looks. MasonGuard says what to show in every physics tick.

## A foot has come down.
signal stepped

enum Pose { CALM, SEARCHING, ATTACKING, WINDUP, STRUCK, WOUNDED, HURRYING, CLIMBING, SWIMMING }

## Degrees: how far the arm with the lantern and the arm with the hammer are raised forward
## from hanging down, and how far the body leans forward.
const ANGLES: Dictionary[Pose, Vector3] = {
	Pose.CALM: Vector3(12.0, 5.0, 0.0),
	Pose.SEARCHING: Vector3(105.0, 35.0, 6.0),
	Pose.ATTACKING: Vector3(45.0, 115.0, 14.0),
	Pose.WINDUP: Vector3(20.0, 172.0, -14.0),
	Pose.STRUCK: Vector3(15.0, 38.0, 32.0),
	Pose.WOUNDED: Vector3(30.0, 52.0, 24.0),
	Pose.HURRYING: Vector3(70.0, 20.0, 16.0),
	Pose.CLIMBING: Vector3(150.0, 150.0, 4.0),
	Pose.SWIMMING: Vector3(120.0, 95.0, 20.0),
}
## Degrees per second. A blow falls faster than any other movement.
const MOVE_RATE: float = 420.0
const STRIKE_RATE: float = 1500.0
## The hand of the right arm goes across the chest to the wounded left arm.
const HOLDS_ARM_DEG: float = 58.0
## The part of a look to the side that the whole trunk turns, with both arms. The head does
## the rest.
const TRUNK_SHARE: float = 0.45
## The way between two footfalls, and how far the legs swing at a walk and at a run.
const STEP_M: float = 0.72
const WALK_SWING_DEG: float = 24.0
const RUN_SWING_DEG: float = 42.0
const RUN_SPEED: float = 3.0
## The arms go up and down this much on the rungs and in the water.
const REACH_DEG: float = 30.0

var pose: Pose = Pose.CALM

## Counts half circles: each of them is a step.
var _phase: float = 0.0
var _swing: float = 0.0
var _angles: Vector3 = ANGLES[Pose.CALM]
var _across: float = 0.0

@onready var _trunk: Node3D = $Trunk
@onready var _head: Node3D = $Trunk/Head
@onready var _lantern_arm: Node3D = $Trunk/LanternArm
@onready var _lantern: Node3D = $Trunk/LanternArm/Lantern
@onready var _hammer_arm: Node3D = $Trunk/HammerArm
@onready var _hammer: Node3D = $Trunk/HammerArm/Hammer
@onready var _left_leg: Node3D = $LeftLeg
@onready var _right_leg: Node3D = $RightLeg
@onready var _skirt: Node3D = $Skirt


## "look" is where he looks, turned from straight ahead, in radians. "moved_m" is the way since
## the last tick, up the rungs as well.
func show_as(new_pose: Pose, look: float, moved_m: float, delta: float) -> void:
	pose = new_pose
	var walks: bool = pose != Pose.CLIMBING and pose != Pose.SWIMMING
	var before: int = floori(_phase)
	_phase += moved_m / STEP_M
	if walks and floori(_phase) != before:
		stepped.emit()
	var speed: float = moved_m / delta
	var widest: float = 0.0
	if speed > 0.1:
		widest = lerpf(WALK_SWING_DEG, RUN_SWING_DEG, clampf(speed / RUN_SPEED, 0.0, 1.0))
	_swing = move_toward(_swing, widest, MOVE_RATE * delta)
	var beat: float = cos(_phase * PI)
	_left_leg.rotation_degrees.x = beat * _swing
	_right_leg.rotation_degrees.x = -beat * _swing
	# The leg in front pushes the apron.
	_skirt.rotation_degrees.x = absf(beat) * _swing

	var rate: float = STRIKE_RATE if pose == Pose.STRUCK else MOVE_RATE
	var wanted: Vector3 = ANGLES[pose]
	if not walks:
		wanted += Vector3(beat, -beat, 0.0) * REACH_DEG
	for axis: int in 3:
		_angles[axis] = move_toward(_angles[axis], wanted[axis], rate * delta)
	_across = move_toward(_across, HOLDS_ARM_DEG if pose == Pose.WOUNDED else 0.0, MOVE_RATE * delta)
	_trunk.rotation = Vector3(deg_to_rad(-_angles.z), look * TRUNK_SHARE, 0.0)
	_head.rotation.y = look * (1.0 - TRUNK_SHARE)
	_lantern_arm.rotation_degrees.x = _angles.x
	# It always hangs down.
	_lantern.rotation_degrees.x = _angles.z - _angles.x
	var free_swing: float = -beat * _swing * 0.6 if pose == Pose.CALM or pose == Pose.HURRYING else 0.0
	_hammer_arm.rotation = Vector3(deg_to_rad(_angles.y + free_swing), deg_to_rad(_across), 0.0)


## A wounded guard lets it fall and will not strike again.
func drop_hammer() -> void:
	_hammer.visible = false
