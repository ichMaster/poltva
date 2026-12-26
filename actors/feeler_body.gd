class_name FeelerBody
extends Node3D
## What is seen of a feeler: a pale body whose back just breaks the surface, eight whiskers, and
## rings on the water where they touch it. Nothing here changes what it does. Its wet trail and
## the drops are in feeler_traces.gd.
##
## The whiskers tell how far it strikes and what it is about to do. No tip is ever farther from
## the middle of the body, in plan, than feeler_reach_m. Calm: they lie on the water around it,
## all at that distance, and feel about. Alert: they rise and point to the noise. Before a blow:
## the head rears up and they stand upright. The leap: they lash down and lie at full reach at the
## moment in which the blow falls. If it clings to her, they close around her. Hurt: they curl up, and two of them hang limp from then on.
## Dead: they go slack and trail above the body as it sinks.
##
## On the bed the body lies on the ground, every point of its spine at the height of the ground
## below it, and moves in waves. The whiskers feel for the way ahead.
##
## The model of tools/blender/feeler.py has no bones. This script works out the points of the
## spine and four places of each whisker, and shaders/feeler.gdshader bends the model along them.

## How the head and the whiskers are held. Lengths in metres, angles in degrees.
class Pose:
	## The head: how far it comes up, how far it is drawn back, how steeply the snout points up,
	## 1 is half way to upright, and how far the mouth is open, 0 to 1.
	var head: Vector4
	## The heights of the two bends and of the tip of a whisker over the water, and how far the
	## tip is from the middle of the body, as a share of the reach.
	var form: Vector4
	## The angle between the middle and the outermost whisker, how far they sway to each side and
	## how often in a second, and how far they are bent sideways.
	var way: Vector4
	## How fast it is taken, per second.
	var rate: float

	func _init(new_head: Vector4, new_form: Vector4, new_way: Vector4, new_rate: float) -> void:
		head = new_head
		form = new_form
		way = new_way
		rate = new_rate


const BALANCE: Balance = preload("res://data/balance.tres")
const SKIN: ShaderMaterial = preload("res://materials/feeler_skin.tres")
const RING: ShaderMaterial = preload("res://materials/feeler_ring.tres")

## The points of the spine and the distance between two of them. The first is the snout, and the
## second, where the neck begins, is this far ahead of the origin. The same numbers as in the shader.
const SPINE: int = 8
const SPINE_STEP_M: float = 0.28
const HEAD_AHEAD_M: float = 0.32
## How high each of them is while it swims. The back is the highest part, and the tail hangs.
const SPINE_HEIGHTS_M: Array[float] = [0.15, 0.15, 0.1, 0.075, 0.075, 0.065, 0.05, 0.03]
## The same on the ground, over the height at which the middle of the body lies.
const SPINE_LIES_M: Array[float] = [0.0, 0.02, 0.05, 0.065, 0.05, 0.01, -0.03, -0.07]
## How much of a leap each point takes part in. The tail stays behind on the ground.
const LEAPS: Array[float] = [1.0, 1.0, 1.0, 0.85, 0.6, 0.35, 0.15, 0.0]
## How fast a point follows the ground below it, per second.
const LIES_DOWN_RATE: float = 14.0
## The crawl at full speed: how far the body bends from side to side at the tail, how far the head
## swings, how high the back arches, and the share of a wave between two points of the spine.
const CRAWL_BEND_M: float = 0.2
const CRAWL_SWING_M: float = 0.05
const CRAWL_ARCH_M: float = 0.07
const CRAWL_WAVE: float = 0.2
## So long after it has got back into the water, its tail may still lie on the edge.
const TAIL_FOLLOWS_S: float = 2.0
## The share of the head's movements that the neck and the back take part in.
const NECK_SHARE: float = 0.42
const BACK_SHARE: float = 0.08
const WHISKERS: int = 8
## From the outermost on the left to the outermost on the right.
const SIDES: Array[float] = [-1.0, -0.71, -0.43, -0.14, 0.14, 0.43, 0.71, 1.0]
## Their roots, about: aside and ahead of the neck. The exact ones are in the model.
const ROOTS_ASIDE_M: Array[float] = [-0.22, -0.175, -0.12, -0.05, 0.05, 0.12, 0.175, 0.22]
const ROOTS_AHEAD_M: Array[float] = [0.1, 0.18, 0.23, 0.26, 0.26, 0.23, 0.18, 0.1]
## How much of its way and of its turns they go with the body. The rest makes them trail a little,
## but the ring of their tips must stay around it when it swims.
const CARRIED: float = 0.85
## They do not follow all alike.
const QUICKNESS: Array[float] = [0.8, 1.0, 0.7, 0.9, 0.75, 1.0, 0.85, 0.7]
## The two that hang limp once it has been wounded.
const LIMP: Array[int] = [1, 4]
## They stay down for so long before they are drawn back.
const LIES_S: float = 0.35
const HURTS_S: float = 0.9
## How much blood stays under the skin after the first wound.
const BRUISED: float = 0.4
const DIES_S: float = 1.6
## Whiskers keep this far from walls, and lie this high on what is below them.
const FROM_WALL_M: float = 0.03
const LIES_HIGH_M: float = 0.012
## They feel for walls and ground from this high above the water, and the snout this far ahead.
const FEELS_FROM_M: float = 0.45
const FEELS_AHEAD_M: float = 0.62
## What is lower than this is the edge of a pool and no wall: a whisker goes over it.
const EDGE_M: float = 0.08
## The head does so in these directions, because it is broad. In degrees.
const HEAD_FEELS: Array[float] = [-21.0, 0.0, 21.0]
## The middle of the head keeps this far from what is before it and below it.
const HEAD_CLEARANCE_M: float = 0.1
const RINGS: int = 12
## How far a ring goes, from a whisker that is laid down, from the head and from a blow, in metres.
const TOUCH_RING_M: float = 0.3
const HEAD_RING_M: float = 0.95
const BLOW_RING_M: float = 0.55
## Farther from the camera than this nothing moves, and than the other one nothing is drawn.
const SEEN_FROM_M: float = 30.0
const DRAWN_FROM_M: float = 45.0

static var _calm: Pose = Pose.new(
	Vector4(0.0, 0.0, 0.0, 0.0), Vector4(0.13, 0.05, 0.0, 0.99), Vector4(125.0, 9.0, 0.17, 0.1), 2.5)
static var _alert: Pose = Pose.new(
	Vector4(0.13, 0.0, 0.3, 0.0), Vector4(0.24, 0.5, 0.82, 0.93), Vector4(30.0, 2.5, 0.8, 0.0), 5.0)
static var _hunting: Pose = Pose.new(
	Vector4(0.1, 0.0, 0.1, 0.1), Vector4(0.3, 0.34, 0.12, 1.0), Vector4(50.0, 6.0, 1.5, 0.03), 6.0)
static var _winding_up: Pose = Pose.new(
	Vector4(0.4, 0.13, 0.8, 1.0), Vector4(0.95, 1.35, 1.6, 0.2), Vector4(80.0, 2.0, 5.0, 0.0), 8.0)
static var _striking: Pose = Pose.new(
	Vector4(0.34, 0.04, 0.15, 1.0), Vector4(0.52, 0.34, 0.0, 1.0), Vector4(17.0, 0.0, 1.0, 0.0), 30.0)
static var _clinging: Pose = Pose.new(
	Vector4(0.3, -0.05, 0.2, 0.8), Vector4(0.55, 0.62, 0.42, 0.8), Vector4(24.0, 7.0, 2.4, 0.08), 9.0)
static var _crawling: Pose = Pose.new(
	Vector4(0.13, 0.0, 0.12, 0.3), Vector4(0.22, 0.24, 0.05, 1.0), Vector4(62.0, 11.0, 1.7, 0.05), 7.0)
## It shoots out of its drain or out of the water, and the whiskers trail behind the head.
static var _shooting_out: Pose = Pose.new(
	Vector4(0.08, -0.06, 0.1, 0.8), Vector4(0.2, 0.25, 0.14, 0.8), Vector4(140.0, 3.0, 2.0, 0.05), 12.0)
## It rears up before her and feels about in the air.
static var _looming: Pose = Pose.new(
	Vector4(0.46, 0.1, 0.35, 0.8), Vector4(0.75, 1.0, 0.72, 0.8), Vector4(95.0, 9.0, 1.1, 0.05), 2.6)
static var _spent: Pose = Pose.new(
	Vector4(0.03, 0.0, 0.0, 0.2), Vector4(0.12, 0.05, 0.0, 0.93), Vector4(32.0, 3.0, 0.4, 0.09), 2.5)
static var _fleeing: Pose = Pose.new(
	Vector4(-0.05, 0.0, 0.0, 0.0), Vector4(0.05, 0.02, 0.0, 0.95), Vector4(160.0, 3.0, 1.2, 0.06), 5.0)
static var _writhing: Pose = Pose.new(
	Vector4(0.1, 0.0, 0.35, 0.7), Vector4(0.5, 0.62, 0.3, 0.5), Vector4(105.0, 16.0, 2.6, 0.12), 9.0)
static var _dead: Pose = Pose.new(
	Vector4(-0.05, 0.0, -0.1, 0.35), Vector4(0.02, 0.0, 0.0, 0.86), Vector4(118.0, 3.0, 0.06, 0.16), 1.6)
## Under water nothing holds them down: alive they drift around it, and above it while it sinks.
static var _drifting: Pose = Pose.new(
	Vector4(0.0, 0.0, 0.0, 0.0), Vector4(0.12, 0.16, 0.05, 0.85), Vector4(125.0, 9.0, 0.17, 0.1), 2.5)
static var _sinking: Pose = Pose.new(
	Vector4(-0.03, 0.0, -0.1, 0.4), Vector4(0.24, 0.5, 0.72, 0.5), Vector4(118.0, 6.0, 0.1, 0.1), 1.2)

## The pose that it takes at this moment, and how far the head has come.
var _goal: Pose = _calm
var _head: Vector4 = _calm.head
## The points of the body in plan as it follows the head, and where the spine is. Global.
var _trail: PackedVector3Array = []
var _spine: PackedVector3Array = []
## Out of the water: the height at which each point of the spine is, and at which it would lie or
## float here.
var _heights: PackedFloat32Array = []
var _rests: PackedFloat32Array = []
var _next_rest: int = 0
var _since_ashore_s: float = INF
## Two bends and the tip of each whisker. Global.
var _whiskers: PackedVector3Array = []
## What the whiskers feel: the wall that stops each of them, if there is one, and how much higher
## than the water the ground is on which it ends. Behind them is what the head feels.
var _walls: Array[Plane] = []
var _meets_wall: PackedByteArray = []
var _ground_m: PackedFloat32Array = []
var _next_feel: int = 0
## How far the head gives way to a wall or to the edge of the pool.
var _gives_way: Vector3 = Vector3.ZERO
var _ray: PhysicsRayQueryParameters3D
## Whether the tip of each whisker was lifted from the water.
var _is_lifted: PackedByteArray = []
## Which way the whiskers point, around y.
var _whiskers_yaw: float = 0.0
var _sway_turns: float = 0.0
var _swim_turns: float = 0.0
## How far it bends from side to side, in metres.
var _bend_m: float = 0.0
var _breath_turns: float = 0.0
## 0 is the back up, 1 the belly up.
var _rolled: float = 0.0
## 1 once the dead body lies on the ground.
var _flatness: float = 0.0
var _is_wounded: bool = false
var _since_leap_s: float = INF
var _since_blow_s: float = INF
var _since_hit_s: float = INF
## Where the body was in the last frame, in plan, its height and where it looked, around y.
var _last_place: Vector3 = Vector3.INF
var _last_y: float = 0.0
var _last_yaw: float = 0.0
## How the body has moved the whiskers in this frame.
var _carry: Transform3D = Transform3D.IDENTITY
## Not after a time out of view, or when it was put somewhere: then all is in its place at once.
var _was_seen: bool = false
## What the whiskers lie on: the water, or the ground under the dead body.
var _floor_y: float = 0.0
var _tips_height: float = 0.0
var _time_s: float = 0.0
## Where the rings are, x and z, when they began, and how far they go.
var _rings: PackedVector4Array = []
var _next_ring: int = 0
var _until_ring_s: float = 0.0
var _skin: ShaderMaterial = SKIN.duplicate() as ShaderMaterial
var _ring: ShaderMaterial = RING.duplicate() as ShaderMaterial

@onready var _feeler: Feeler = get_parent()


func _ready() -> void:
	_trail.resize(SPINE)
	_spine.resize(SPINE)
	_heights.resize(SPINE)
	_rests.resize(SPINE)
	_whiskers.resize(WHISKERS * 3)
	_walls.resize(WHISKERS + HEAD_FEELS.size())
	_meets_wall.resize(WHISKERS + HEAD_FEELS.size())
	_ground_m.resize(WHISKERS + HEAD_FEELS.size())
	_is_lifted.resize(WHISKERS)
	_rings.resize(RINGS)
	_ray = PhysicsRayQueryParameters3D.create(Vector3.ZERO, Vector3.ZERO, Enemy.SOLID)
	# Not all of them move together.
	_sway_turns = absf(_feeler.global_position.x + _feeler.global_position.z)
	_breath_turns = _sway_turns * 0.3
	($Model/Animal as MeshInstance3D).material_override = _skin
	($Model/Rings as MeshInstance3D).material_override = _ring
	for part: MeshInstance3D in [$Model/Animal, $Model/Rings] as Array[MeshInstance3D]:
		# The shader puts the vertices into the world, so the engine cannot know where they are.
		part.custom_aabb = AABB(Vector3(-2.5, -1.2, -2.5), Vector3(5.0, 3.4, 5.0))
		part.visibility_range_end = DRAWN_FROM_M
	_feeler.leapt.connect(_on_leapt)
	_feeler.strike_fell.connect(_on_strike_fell)
	(_feeler.get_node(^"Target") as Target).was_hit.connect(_on_was_hit)


func _process(delta: float) -> void:
	if delta <= 0.0:
		return
	# They go on while nobody looks, or it would writhe from an old hit when it is seen again.
	_since_leap_s += delta
	_since_blow_s += delta
	_since_hit_s += delta
	_since_ashore_s = 0.0 if _feeler.is_ashore() else _since_ashore_s + delta
	if _feeler.is_hidden():
		_last_place = Vector3.INF
	if _feeler.is_hidden() or not _is_near_view():
		_was_seen = false
		return
	var started: int = Time.get_ticks_usec()
	_time_s += delta
	var speed: float = _follow_head(delta)
	var weight: float = _choose_pose(delta, speed)
	_place_spine(delta, speed)
	_feel_ahead()
	_place_whiskers(weight)
	_was_seen = true
	_make_rings(delta, speed)
	_draw()
	Enemy.add_used_usec(started)


## How far the highest tip of a whisker is above the water.
func get_whiskers_height() -> float:
	return _tips_height


## Where the tips of the whiskers are, global, from the outermost on the left to the outermost on
## the right.
func get_tips() -> PackedVector3Array:
	var tips: PackedVector3Array = []
	for index: int in WHISKERS:
		tips.append(_whiskers[index * 3 + 2])
	return tips


func _is_near_view() -> bool:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera == null:
		return true
	var way: Vector3 = global_position - camera.global_position
	var distance: float = way.length()
	# Three metres are the length of the body and of the whiskers.
	return distance < 3.0 or (distance < SEEN_FROM_M and way.dot(-camera.global_basis.z) > -3.0)


# The body


## Pulls the body after the head. Returns how fast it moves.
func _follow_head(delta: float) -> float:
	var place: Vector3 = _feeler.global_position * Vector3(1.0, 0.0, 1.0)
	var ahead: Vector3 = -_feeler.global_basis.z
	var moved_m: float = place.distance_to(_last_place)
	_trail[1] = place + ahead * HEAD_AHEAD_M
	if moved_m > 2.0:
		# It was put here, or it was not seen for a while.
		for index: int in range(2, SPINE):
			_trail[index] = _trail[1] - ahead * SPINE_STEP_M * (index - 1)
		moved_m = 0.0
		_was_seen = false
	_carry_whiskers(place)
	_last_place = place
	_last_y = global_position.y
	_last_yaw = _feeler.global_rotation.y
	for index: int in range(2, SPINE):
		var before: Vector3 = _trail[index - 1]
		_trail[index] = before + (_trail[index] - before).normalized() * SPINE_STEP_M
	return moved_m / delta


func _carry_whiskers(place: Vector3) -> void:
	_carry = Transform3D.IDENTITY
	if not _was_seen or _feeler.is_dead():
		# The slack ones of the dead stay behind.
		return
	var turned: float = 0.0
	if _goal != _alert:
		# Those that point to a noise do so however the body turns.
		turned = angle_difference(_last_yaw, _feeler.global_rotation.y) * CARRIED
		_whiskers_yaw += turned
	var way: Vector3 = place - _last_place + Vector3.UP * (global_position.y - _last_y)
	_carry.basis = Basis(Vector3.UP, turned)
	_carry.origin = _last_place - _carry.basis * _last_place + way * CARRIED


func _place_spine(delta: float, speed: float) -> void:
	var ahead: Vector3 = -_feeler.global_basis.z
	# Flat on the ground, its axis lies lower.
	var axis_y: float = global_position.y - Feeler.HANGS_M * 0.35 * _flatness
	for index: int in range(1, SPINE):
		_spine[index] = _trail[index]
		_spine[index].y = axis_y + SPINE_HEIGHTS_M[index] * (1.0 - _flatness)
	if _is_out_of_water():
		_lay_down(delta, speed)
	else:
		for index: int in range(1, SPINE):
			_heights[index] = _spine[index].y
			_rests[index] = _spine[index].y
	# The neck rises with the head.
	_spine[1] += Vector3(-ahead.x * _head.y, _head.x, -ahead.z * _head.y)
	_spine[2].y += _head.x * NECK_SHARE
	_spine[3].y += _head.x * BACK_SHARE
	_spine[0] = _spine[1] + (ahead + Vector3.UP * _head.z).normalized() * SPINE_STEP_M
	var away: Vector3 = Vector3.ZERO
	for feel: int in range(WHISKERS, WHISKERS + HEAD_FEELS.size()):
		if _meets_wall[feel] != 0:
			away = _keep_from(_walls[feel], _spine[0] + away, HEAD_CLEARANCE_M) - _spine[0]
		elif _ground_m[feel] > 0.0:
			var lowest: float = _floor_y + _ground_m[feel] + HEAD_CLEARANCE_M
			away.y = maxf(lowest - minf(_spine[0].y, _spine[1].y), away.y)
	_gives_way = _gives_way.lerp(away, 1.0 - exp(-8.0 * delta))
	_spine[0] += _gives_way
	_spine[1] += _gives_way
	_spine[2] += _gives_way * NECK_SHARE


## Whether a part of it may be on the ground.
func _is_out_of_water() -> bool:
	return not _feeler.is_dead() and (_feeler.is_ashore() or _since_ashore_s < TAIL_FOLLOWS_S or _since_leap_s < TAIL_FOLLOWS_S)


## Puts every point of the spine on what is below it, one new look in every frame, and lets the
## back arch while it crawls.
func _lay_down(delta: float, speed: float) -> void:
	_next_rest = _next_rest % (SPINE - 1) + 1
	for index: int in range(1, SPINE):
		if index == _next_rest or not _was_seen:
			_rests[index] = _find_rest(index)
	var lift: float = _feeler.get_lift()
	var haste: float = minf(speed / BALANCE.feeler_crawl_m_s, 1.0)
	var aside: Vector3 = _feeler.global_basis.x * sin(_swim_turns * TAU) * CRAWL_SWING_M * haste
	for index: int in range(1, SPINE):
		var arch: float = maxf(sin((_swim_turns - index * CRAWL_WAVE) * TAU), 0.0) * CRAWL_ARCH_M * haste
		var height: float = _rests[index] + (arch if index > 1 and lift <= 0.0 else 0.0)
		var weight: float = 1.0 - exp(-LIES_DOWN_RATE * delta) if _was_seen else 1.0
		_heights[index] = lerpf(_heights[index], height, weight)
		_spine[index].y = _heights[index] + lift * LEAPS[index]
	_spine[1] += aside
	_spine[2] += aside * NECK_SHARE


func _find_rest(index: int) -> float:
	var place: Vector3 = Vector3(_trail[index].x, _heights[index] if _was_seen else global_position.y, _trail[index].z)
	var height: float = _feeler.get_height_at(place)
	var is_afloat: bool = height <= WaterSystem.get_height_at(global_position) - Feeler.HANGS_M + 0.001
	return height + (SPINE_HEIGHTS_M[index] if is_afloat else SPINE_LIES_M[index])


# The whiskers


## Turns the head toward the pose of this moment. Returns how much of the way to their places the
## whiskers go in this frame.
func _choose_pose(delta: float, speed: float) -> float:
	var yaw: float = _feeler.global_rotation.y
	var bend: float = 0.02 + 0.045 * minf(speed, 2.5)
	var breaths_hz: float = 0.24
	var lash: float = -1.0
	var swims_hz: float = 0.12 + 0.55 * speed
	_floor_y = WaterSystem.get_height_at(global_position)
	_goal = _calm
	if _feeler.is_dead():
		_goal = _dead
		bend = 0.0
		breaths_hz = 0.0
		_rolled = move_toward(_rolled, 1.0, delta / DIES_S)
		if not _feeler.is_physics_processing() or _floor_y < global_position.y - 0.05:
			_floor_y = global_position.y - Feeler.HANGS_M
			_flatness = move_toward(_flatness, 1.0, delta / DIES_S)
		elif not _is_at_surface():
			_floor_y = global_position.y
			_goal = _sinking
	elif not _is_at_surface():
		_floor_y = global_position.y
		_goal = _drifting
	else:
		match _feeler.get_state():
			Enemy.State.SEARCH:
				_goal = _alert
				breaths_hz = 0.5
				var way: Vector3 = _feeler.get_last_known() - _feeler.global_position
				if Vector2(way.x, way.z).length() > 0.3:
					yaw = atan2(-way.x, -way.z)
			Enemy.State.ATTACK:
				_goal = _hunting
				breaths_hz = 1.0
			Enemy.State.RETREAT:
				_goal = _fleeing
				breaths_hz = 0.9
		if _feeler.is_ashore():
			_floor_y = maxf(global_position.y - _feeler.get_lift() - Feeler.LIES_M, _floor_y)
			bend = maxf(bend, CRAWL_BEND_M * minf(speed / BALANCE.feeler_crawl_m_s, 1.0))
			breaths_hz = 1.2
			if _goal != _fleeing:
				_goal = _crawling
				yaw = _feeler.global_rotation.y
		if _feeler.is_bursting():
			_goal = _shooting_out
			bend = 0.03
		elif _feeler.is_rearing_up():
			_goal = _looming
		if _feeler.get_strike() == Enemy.Strike.WINDUP:
			_goal = _winding_up
		elif _feeler.get_strike() == Enemy.Strike.LEAP:
			# So that they arrive when the blow falls.
			_goal = _striking
			lash = clampf(delta / maxf(BALANCE.feeler_leap_s - _since_leap_s + delta, 0.001), 0.0, 1.0)
		elif _feeler.get_strike() == Enemy.Strike.HOLD:
			_goal = _clinging
		elif _since_blow_s < LIES_S:
			_goal = _striking
		elif _feeler.get_strike() == Enemy.Strike.RECOVER:
			_goal = _spent
	if _since_hit_s < HURTS_S:
		bend = 0.13
		swims_hz = 2.0
		if not _feeler.is_dead():
			_goal = _writhing
	var weight: float = lash if lash >= 0.0 else 1.0 - exp(-_goal.rate * delta)
	if not _was_seen:
		weight = 1.0
	_head = _head.lerp(_goal.head, weight)
	_bend_m = lerpf(_bend_m, bend, 1.0 - exp(-6.0 * delta))
	_whiskers_yaw = lerp_angle(_whiskers_yaw, yaw, weight)
	_sway_turns = fposmod(_sway_turns + _goal.way.z * delta, 1000.0)
	_swim_turns = fposmod(_swim_turns + swims_hz * delta, 1.0)
	_breath_turns = fposmod(_breath_turns + breaths_hz * delta, 1.0)
	return weight


## Every tip has its place at some distance from the middle of the body, and the whisker goes there
## over two bends. All three places are taken softly, so the whiskers lag behind a turn.
func _place_whiskers(weight: float) -> void:
	var middle: Vector3 = _last_place + Vector3.UP * (_floor_y + LIES_HIGH_M)
	var ahead: Vector3 = -_feeler.global_basis.z
	var aside: Vector3 = _feeler.global_basis.x
	var neck: Vector3 = _spine[1]
	var reach_m: float = BALANCE.feeler_reach_m
	var form: Vector4 = _goal.form
	var fan: float = deg_to_rad(_goal.way.x)
	var sway: float = deg_to_rad(_goal.way.y)
	var slack: float = _goal.way.w
	var is_calm: bool = _goal == _calm
	# Those that float in the water end below its surface.
	var highest_y: float = WaterSystem.get_height_at(global_position) - 0.03 if _is_afloat() else INF
	# In a blow all of them arrive together.
	var is_exact: bool = weight >= 1.0 or _goal == _striking
	var highest: float = -INF
	for index: int in WHISKERS:
		var turns: float = (_sway_turns + index * 0.37) * TAU
		var side: float = SIDES[index]
		var yaw: float = _whiskers_yaw - side * fan - sin(turns) * sway
		var way: Vector3 = Vector3(-sin(yaw), 0.0, -cos(yaw))
		var tip: Vector3 = middle + way * (reach_m * form.w)
		var root: Vector3 = neck + aside * ROOTS_ASIDE_M[index] + ahead * ROOTS_AHEAD_M[index]
		root.y = middle.y
		var bow: Vector3 = Vector3(-way.z, 0.0, way.x) * (slack if index % 2 == 0 else -slack)
		var first: Vector3 = root.lerp(tip, 0.34) + bow
		var second: Vector3 = root.lerp(tip, 0.7) - bow * 0.7
		var limp: float = 0.12 if _is_wounded and index in LIMP else 1.0
		first.y += form.x * limp
		second.y += form.y * limp
		tip.y += form.z * limp
		if _ground_m[index] > 0.0:
			# Over the edge of the pool, and with a little room for its winding.
			tip.y += _ground_m[index]
			first.y = maxf(first.y, middle.y + _ground_m[index] + 0.03)
			second.y = maxf(second.y, middle.y + _ground_m[index] + 0.02)
		if is_calm:
			# It feels about: lifts the tip and lays it down in another place.
			var lift: float = cos(turns)
			tip.y += maxf(lift, 0.0) * 0.1
			second.y += maxf(lift, 0.0) * 0.07
			if lift > 0.0:
				_is_lifted[index] = 1
			elif _is_lifted[index] != 0:
				_is_lifted[index] = 0
				_add_ring_at_tip(index, TOUCH_RING_M)
		if tip.y > highest_y:
			tip.y = highest_y
			second.y = minf(second.y, highest_y)
			first.y = minf(first.y, highest_y)
		if _meets_wall[index] != 0:
			var wall: Plane = _walls[index]
			first = _keep_from(wall, first, FROM_WALL_M)
			second = _keep_from(wall, second, FROM_WALL_M)
			tip = _keep_from(wall, tip, FROM_WALL_M)
		var at: int = index * 3
		var own: float = weight if is_exact else weight * QUICKNESS[index]
		_whiskers[at] = (_carry * _whiskers[at]).lerp(first, own)
		_whiskers[at + 1] = (_carry * _whiskers[at + 1]).lerp(second, own)
		tip = (_carry * _whiskers[at + 2]).lerp(tip, own)
		# The tips that lag behind must not lie about its reach either.
		var out: Vector2 = Vector2(tip.x - middle.x, tip.z - middle.z)
		if out.length_squared() > reach_m * reach_m:
			out = out.limit_length(reach_m)
			tip.x = middle.x + out.x
			tip.z = middle.z + out.y
		_whiskers[at + 2] = tip
		highest = maxf(highest, tip.y)
	_tips_height = highest - _floor_y


## Looks for walls and ground where one of the whiskers goes or before the head, in another place
## in every frame. A whisker lies along a wall and over the edge of its pool.
func _feel_ahead() -> void:
	_next_feel = (_next_feel + 1) % _walls.size()
	# Under water it feels only for walls, because higher up there may be the ceiling.
	var above_m: float = LIES_HIGH_M if _is_afloat() else FEELS_FROM_M
	var from: Vector3 = Vector3(_spine[1].x, _floor_y + above_m, _spine[1].z)
	var to: Vector3 = Vector3(_last_place.x, _floor_y + LIES_HIGH_M, _last_place.z)
	_ground_m[_next_feel] = 0.0
	if _next_feel >= WHISKERS:
		var aside: float = deg_to_rad(HEAD_FEELS[_next_feel - WHISKERS])
		from = Vector3(_last_place.x, from.y, _last_place.z)
		to -= _feeler.global_basis.z.rotated(Vector3.UP, aside) * FEELS_AHEAD_M + Vector3.UP * HEAD_CLEARANCE_M
	else:
		# While it winds up, it matters where the blow will fall.
		var pose: Pose = _striking if _goal == _winding_up else _goal
		var yaw: float = _whiskers_yaw - SIDES[_next_feel] * deg_to_rad(pose.way.x)
		to += Vector3(-sin(yaw), 0.0, -cos(yaw)) * (BALANCE.feeler_reach_m * pose.form.w)
	_ray.from = from
	_ray.to = to
	_meets_wall[_next_feel] = 0
	var hit: Dictionary = get_world_3d().direct_space_state.intersect_ray(_ray)
	if hit.is_empty():
		return
	if (hit["normal"] as Vector3).y < 0.5 and (hit["position"] as Vector3).y < _floor_y + EDGE_M:
		# The foot of a wall or an edge: what is there a little higher?
		_ray.from.y = _floor_y + EDGE_M
		_ray.to.y = _floor_y + EDGE_M
		hit = get_world_3d().direct_space_state.intersect_ray(_ray)
		if hit.is_empty():
			_ground_m[_next_feel] = EDGE_M
			return
	var normal: Vector3 = hit["normal"]
	var place: Vector3 = hit["position"]
	if normal.y < 0.5:
		_meets_wall[_next_feel] = 1
		_walls[_next_feel] = Plane(normal, place)
	else:
		_ground_m[_next_feel] = maxf(place.y - _floor_y, 0.0)


func _keep_from(wall: Plane, place: Vector3, distance_m: float) -> Vector3:
	return place + wall.normal * maxf(distance_m - wall.distance_to(place), 0.0)


## Whether nothing lies under the whiskers and the water carries them.
func _is_afloat() -> bool:
	return _goal == _drifting or _goal == _sinking


## Not while it dives, and not once it lies on the ground.
func _is_at_surface() -> bool:
	return global_position.y > WaterSystem.get_height_at(global_position) - Feeler.HANGS_M - 0.1


# Rings on the water


## Rings run from the head over the water, more often when it moves.
func _make_rings(delta: float, speed: float) -> void:
	_until_ring_s -= delta * (0.3 + speed)
	var is_told: bool = (_is_at_surface() and not _feeler.is_ashore()) or _feeler.is_lurking()
	if _until_ring_s <= 0.0 and is_told and not _feeler.is_dead():
		_until_ring_s = 0.9
		_add_ring(_spine[1], HEAD_RING_M)


func _add_ring_at_tip(index: int, goes_m: float) -> void:
	# On the edge of the pool and at a wall there is no water under it.
	if _ground_m[index] < 0.01 and _meets_wall[index] == 0 and _is_at_surface() and not _feeler.is_ashore():
		_add_ring(_whiskers[index * 3 + 2], goes_m)


func _add_ring(place: Vector3, goes_m: float) -> void:
	_rings[_next_ring] = Vector4(place.x, place.z, _time_s, goes_m)
	_next_ring = (_next_ring + 1) % RINGS
	_ring.set_shader_parameter(&"rings", _rings)


# To the shaders, and from the feeler


func _draw() -> void:
	var hurt: float = maxf(1.0 - _since_hit_s / HURTS_S, 0.0)
	if _is_wounded:
		hurt = lerpf(BRUISED, 1.0, hurt)
	_skin.set_shader_parameter(&"spine", _spine)
	_skin.set_shader_parameter(&"whiskers", _whiskers)
	_skin.set_shader_parameter(&"condition", Vector4(_head.w, _rolled, hurt, _flatness))
	_skin.set_shader_parameter(&"motion", Vector4(_swim_turns, _bend_m, _breath_turns, _time_s))
	_skin.set_shader_parameter(&"whiskers_lie_at", -1000.0 if _is_afloat() else _floor_y)
	_ring.set_shader_parameter(&"now", _time_s)
	_ring.set_shader_parameter(&"water_height", WaterSystem.get_height_at(global_position))


func _on_leapt() -> void:
	_since_leap_s = 0.0


func _on_strike_fell(_has_struck: bool) -> void:
	_since_blow_s = 0.0
	for index: int in WHISKERS:
		_add_ring_at_tip(index, BLOW_RING_M)


func _on_was_hit(_from: Vector3) -> void:
	_since_hit_s = 0.0
	_is_wounded = true
