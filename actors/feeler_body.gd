class_name FeelerBody
extends Node3D
## What is seen of a feeler: a long wet body whose back just breaks the surface, whiskers above
## the water, and rings on the water where it moves. Nothing here changes what it does.
##
## The whiskers tell what it is about to do. Idle: they lie around it in slow arcs. Searching:
## they stretch toward the noise. Before a blow: the head comes out of the water and they stand
## upright. Dead: it lies on its back and they float.
##
## The body is a row of points that follow the head, so it bends where the head has turned. All
## parts are drawn as three MultiMeshes, for the flesh, the whiskers and the rings.

## How the whiskers and the head are held. Angles in degrees.
class Pose:
	## How far the head comes out of the water, in metres.
	var lift: float
	## The angle of the first piece of a whisker above the level, and what each next piece adds.
	var pitch: float
	var curl: float
	## The angle between the middle and the outermost whisker.
	var fan: float
	## Length of one piece, in metres.
	var piece: float
	## How far the whiskers sway, and how fast, in turns per second.
	var sway: float
	var sway_hz: float

	func _init(values: Array[float]) -> void:
		lift = values[0]
		pitch = values[1]
		curl = values[2]
		fan = values[3]
		piece = values[4]
		sway = values[5]
		sway_hz = values[6]

	func approach(other: Pose, weight: float) -> void:
		lift = lerpf(lift, other.lift, weight)
		pitch = lerpf(pitch, other.pitch, weight)
		curl = lerpf(curl, other.curl, weight)
		fan = lerpf(fan, other.fan, weight)
		piece = lerpf(piece, other.piece, weight)
		sway = lerpf(sway, other.sway, weight)
		sway_hz = lerpf(sway_hz, other.sway_hz, weight)


const JOINTS: int = 9
## Distance between two points of the body, and its thickness at each of them.
const JOINT_M: float = 0.24
const RADII_M: Array[float] = [0.13, 0.19, 0.23, 0.24, 0.21, 0.17, 0.13, 0.09, 0.05]
## The head is this far ahead of the origin.
const HEAD_AHEAD_M: float = 0.42
const WHISKERS: int = 6
const PIECES: int = 7
const WHISKER_RADIUS_M: float = 0.017
const RINGS: int = 3
const RING_S: float = 1.8
const RING_RADIUS_M: float = 0.9
## Farther from the camera than this nothing moves.
const SEEN_FROM_M: float = 30.0

const BACK_COLOR: Color = Color(0.085, 0.075, 0.07)
const BELLY_COLOR: Color = Color(0.5, 0.42, 0.36)
const LIP_COLOR: Color = Color(0.42, 0.29, 0.25)
const MOUTH_COLOR: Color = Color(0.09, 0.015, 0.015)
const WHISKER_COLOR: Color = Color(0.66, 0.55, 0.45)

static var _idle: Pose = Pose.new([0.0, 62.0, -20.0, 125.0, 0.18, 11.0, 0.16])
static var _searching: Pose = Pose.new([0.08, 26.0, -3.0, 26.0, 0.21, 4.0, 0.9])
static var _attacking: Pose = Pose.new([0.12, 20.0, 4.0, 42.0, 0.19, 7.0, 1.6])
static var _winding_up: Pose = Pose.new([0.55, 82.0, 2.0, 60.0, 0.23, 3.0, 2.5])
static var _striking: Pose = Pose.new([0.4, 34.0, -9.0, 14.0, 0.23, 0.0, 1.0])
static var _spent: Pose = Pose.new([0.0, 14.0, -3.0, 35.0, 0.19, 3.0, 0.4])
static var _fleeing: Pose = Pose.new([0.0, 10.0, 0.0, 165.0, 0.16, 3.0, 1.2])
static var _dead: Pose = Pose.new([-0.02, 8.0, -3.0, 110.0, 0.18, 2.0, 0.08])

var _pose: Pose = Pose.new([0.0, 62.0, -20.0, 125.0, 0.18, 11.0, 0.16])
## The points of the body in plan, from the head to the tail. Global.
var _joints: PackedVector3Array = []
## Which way the whiskers point, global, around y.
var _whiskers_yaw: float = 0.0
var _sway_turns: float = 0.0
var _swim_turns: float = 0.0
## How far it bends from side to side, in metres.
var _bend_m: float = 0.0
## 0 is the back up, 1 the belly up.
var _rolled: float = 0.0
var _since_blow_s: float = INF
var _since_hit_s: float = INF
var _last_place: Vector3 = Vector3.INF
## Where the rings are on the water, and how old. The next one to be used again.
var _ring_places: PackedVector3Array = []
var _ring_ages_s: PackedFloat32Array = []
var _next_ring: int = 0
var _until_ring_s: float = 0.0
var _tips_height: float = 0.0

@onready var _feeler: Feeler = get_parent()
@onready var _flesh: MultiMesh = ($Flesh as MultiMeshInstance3D).multimesh
@onready var _whiskers: MultiMesh = ($Whiskers as MultiMeshInstance3D).multimesh
@onready var _rings: MultiMesh = ($Rings as MultiMeshInstance3D).multimesh


func _ready() -> void:
	_joints.resize(JOINTS)
	_ring_places.resize(RINGS)
	_ring_ages_s.resize(RINGS)
	_ring_ages_s.fill(INF)
	_flesh.instance_count = JOINTS * 2 + WHISKERS + 1
	_whiskers.instance_count = WHISKERS * PIECES
	_rings.instance_count = RINGS
	for index: int in JOINTS:
		_flesh.set_instance_color(index, BACK_COLOR)
		_flesh.set_instance_color(JOINTS + index, BELLY_COLOR)
	for index: int in WHISKERS:
		_flesh.set_instance_color(JOINTS * 2 + index, LIP_COLOR)
	_flesh.set_instance_color(JOINTS * 2 + WHISKERS, MOUTH_COLOR)
	for index: int in WHISKERS * PIECES:
		_whiskers.set_instance_color(index, WHISKER_COLOR)
	# Not all of them sway together.
	_sway_turns = absf(_feeler.global_position.x + _feeler.global_position.z)
	_feeler.strike_fell.connect(_on_strike_fell)
	(_feeler.get_node(^"Target") as Target).was_hit.connect(_on_was_hit)


func _process(delta: float) -> void:
	if delta <= 0.0 or not _is_near_view():
		return
	var started: int = Time.get_ticks_usec()
	# The points are global, so this node keeps to the place of the feeler but does not turn.
	global_basis = Basis.IDENTITY
	_since_blow_s += delta
	_since_hit_s += delta
	var speed: float = _follow_head(delta)
	_change_pose(delta, speed)
	_draw_body()
	_draw_whiskers()
	_draw_rings(delta, speed)
	Enemy.add_used_usec(started)


## How far the highest tip of a whisker is above the water.
func get_whiskers_height() -> float:
	return _tips_height


func _is_near_view() -> bool:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return true
	var way: Vector3 = global_position - camera.global_position
	var distance: float = way.length()
	# Three metres are the length of the body and of the whiskers.
	return distance < 3.0 or (distance < SEEN_FROM_M and way.dot(-camera.global_basis.z) > -3.0)


## Pulls the body after the head. Returns how fast it moves.
func _follow_head(delta: float) -> float:
	var place: Vector3 = _feeler.global_position * Vector3(1.0, 0.0, 1.0)
	var ahead: Vector3 = -_feeler.global_basis.z
	var moved_m: float = place.distance_to(_last_place)
	_joints[0] = place + ahead * HEAD_AHEAD_M
	if moved_m > 2.0:
		# It was put here, or it was not seen for a while.
		for index: int in range(1, JOINTS):
			_joints[index] = _joints[0] - ahead * JOINT_M * index
		moved_m = 0.0
	_last_place = place
	for index: int in range(1, JOINTS):
		var back: Vector3 = _joints[index] - _joints[index - 1]
		_joints[index] = _joints[index - 1] + back.normalized() * JOINT_M
	return moved_m / delta


func _change_pose(delta: float, speed: float) -> void:
	var goal: Pose = _idle
	var rate: float = 3.0
	var yaw: float = _feeler.global_rotation.y
	match _feeler.get_state():
		Enemy.State.SEARCH:
			goal = _searching
			var way: Vector3 = _feeler.get_last_known() - _feeler.global_position
			if Vector2(way.x, way.z).length() > 0.3:
				yaw = atan2(-way.x, -way.z)
		Enemy.State.ATTACK:
			goal = _attacking
			rate = 6.0
		Enemy.State.RETREAT:
			goal = _fleeing
			rate = 5.0
	if _feeler.get_strike() == Enemy.Strike.WINDUP:
		goal = _winding_up
		rate = 7.0
	elif _since_blow_s < 0.35:
		goal = _striking
		rate = 30.0
	elif _feeler.get_strike() == Enemy.Strike.RECOVER:
		goal = _spent
	var bend: float = 0.03 + 0.05 * minf(speed, 2.5)
	if _feeler.is_dead():
		goal = _dead
		rate = 2.0
		bend = 0.0
		_rolled = move_toward(_rolled, 1.0, delta / 1.6)
	if _since_hit_s < 0.9:
		# It writhes.
		bend = 0.16
		speed = 3.0
	_pose.approach(goal, 1.0 - exp(-rate * delta))
	_bend_m = lerpf(_bend_m, bend, 1.0 - exp(-6.0 * delta))
	_whiskers_yaw = lerp_angle(_whiskers_yaw, yaw, 1.0 - exp(-rate * delta))
	_sway_turns = fposmod(_sway_turns + _pose.sway_hz * delta, 1000.0)
	_swim_turns = fposmod(_swim_turns + (0.12 + 0.55 * speed) * delta, 1.0)


## Where a point of the body is, seen from this node.
func _place_joint(index: int) -> Vector3:
	var place: Vector3 = _joints[index] - _last_place
	if index > 0:
		var aside: Vector3 = (_joints[index] - _joints[index - 1]).cross(Vector3.UP).normalized()
		place += aside * sin((_swim_turns - index * 0.13) * TAU) * _bend_m * index / JOINTS
	# The neck rises with the head, and the tail hangs lower than the back.
	place.y = _pose.lift * maxf(1.0 - index * 0.36, 0.0) - 0.012 * index
	return place


func _draw_body() -> void:
	var belly_up: float = _rolled * 2.0 - 1.0
	var before: Vector3 = _place_joint(0)
	for index: int in JOINTS:
		var place: Vector3 = before
		var next: Vector3 = _place_joint(index + 1) if index + 1 < JOINTS else place * 2.0 - _place_joint(index - 1)
		var turn: Basis = _look(place - next)
		var radius: float = RADII_M[index]
		# Where the neck rises its points lie farther apart, and it stretches.
		var form: Vector3 = Vector3(radius, radius, place.distance_to(next) * 0.95)
		_flesh.set_instance_transform(index, Transform3D(turn.scaled_local(form), place))
		var below: Vector3 = place + turn.y * belly_up * radius * 0.28
		_flesh.set_instance_transform(
			JOINTS + index, Transform3D(turn.scaled_local(form * 0.86), below)
		)
		before = next


func _draw_whiskers() -> void:
	var head: Vector3 = _place_joint(0)
	var neck: Vector3 = head - _place_joint(1)
	# The face looks ahead even if the neck stands upright.
	var face: Basis = _look(neck.normalized() + Vector3(-sin(_whiskers_yaw), 0.0, -cos(_whiskers_yaw)))
	var mouth: Vector3 = head - face.z * JOINT_M * 0.8
	_flesh.set_instance_transform(
		JOINTS * 2 + WHISKERS,
		Transform3D(face.scaled_local(Vector3(0.075, 0.075, 0.06)), mouth)
	)
	var surface: float = WaterSystem.get_height() - global_position.y
	var is_at_surface: bool = _is_at_surface()
	var highest: float = -INF
	for index: int in WHISKERS:
		# From the outermost on the left to the outermost on the right.
		var side: float = (index - (WHISKERS - 1) * 0.5) / ((WHISKERS - 1) * 0.5)
		var around: float = side * 1.9
		var from: Vector3 = mouth + (face.x * sin(around) + face.y * cos(around)) * 0.09
		_flesh.set_instance_transform(
			JOINTS * 2 + index, Transform3D(face.scaled_local(Vector3(0.045, 0.045, 0.07)), from)
		)
		var sway: float = sin((_sway_turns + index * 0.37) * TAU) * _pose.sway
		var yaw: float = _whiskers_yaw - deg_to_rad(side * _pose.fan + sway)
		var pitch: float = _pose.pitch - absf(side) * 14.0 + cos((_sway_turns * 0.8 + index * 0.61) * TAU) * _pose.sway
		for piece: int in PIECES:
			var up: float = deg_to_rad(pitch + _pose.curl * piece)
			var to: Vector3 = from + Vector3(
				-sin(yaw) * cos(up), sin(up), -cos(yaw) * cos(up)
			) * _pose.piece
			# The end of a whisker lies on the water and does not dip into it.
			if is_at_surface:
				to.y = maxf(to.y, surface + 0.01)
			var thickness: float = WHISKER_RADIUS_M * (1.0 - 0.12 * piece)
			_whiskers.set_instance_transform(index * PIECES + piece, _stretch(from, to, thickness))
			from = to
		highest = maxf(highest, from.y)
	_tips_height = highest - surface


## Not while it dives, and not once it lies on the ground.
func _is_at_surface() -> bool:
	return global_position.y > WaterSystem.get_height() - Feeler.HANGS_M - 0.1


## Rings run from the head over the water, more often when it moves.
func _draw_rings(delta: float, speed: float) -> void:
	_until_ring_s -= delta * (0.35 + speed)
	if _until_ring_s <= 0.0 and _is_at_surface() and not _feeler.is_dead():
		_until_ring_s = 0.9
		_ring_places[_next_ring] = _joints[0]
		_ring_ages_s[_next_ring] = 0.0
		_next_ring = (_next_ring + 1) % RINGS
	for index: int in RINGS:
		_ring_ages_s[index] += delta
		var share: float = minf(_ring_ages_s[index] / RING_S, 1.0)
		var place: Vector3 = _ring_places[index] - _last_place
		place.y = WaterSystem.get_height() - global_position.y + 0.012
		var radius: float = 0.0 if share >= 1.0 else 0.15 + sqrt(share) * RING_RADIUS_M
		_rings.set_instance_transform(
			index, Transform3D(Basis.from_scale(Vector3(radius, 1.0, radius)), place)
		)
		_rings.set_instance_color(index, Color(1.0, 1.0, 1.0, sin(share * PI) * 0.2))


## Looks along the direction with -z, and keeps its y as upright as it can.
func _look(direction: Vector3) -> Basis:
	var ahead: Vector3 = direction.normalized()
	if ahead.is_zero_approx():
		return Basis.IDENTITY
	return Basis.looking_at(ahead, Vector3.FORWARD if absf(ahead.y) > 0.99 else Vector3.UP)


## A cylinder of the height 1 between two places.
func _stretch(from: Vector3, to: Vector3, thickness: float) -> Transform3D:
	var along: Vector3 = to - from
	var across: Vector3 = along.cross(Vector3.RIGHT if absf(along.x) < absf(along.z) else Vector3.BACK).normalized()
	return Transform3D(
		Basis(across * thickness, along, across.cross(along).normalized() * thickness),
		(from + to) * 0.5
	)


func _on_strike_fell(_has_struck: bool) -> void:
	_since_blow_s = 0.0


func _on_was_hit(_from: Vector3) -> void:
	_since_hit_s = 0.0
