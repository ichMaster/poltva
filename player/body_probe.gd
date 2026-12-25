class_name BodyProbe
extends RefCounted
## Answers what the body of the player would meet: walls on a way, the ground below her,
## rungs around her. All places are those of her feet, in global coordinates.
##
## The body is an upright capsule. For most questions it begins above her feet, by the height
## of a step, and rays find the ground below it. So steps and seams between blocks never stop
## it.


## A place on the ground.
class Ground:
	var place: Vector3
	var normal: Vector3
	var node: Node3D
	var rid: RID


## Ground and moving ground.
const GROUND_LAYERS: int = 1 | 1 << 1
const BALANCE: Balance = preload("res://data/balance.tres")
const RADIUS_M: float = BALANCE.body_radius_m
## The rays beside the one in the middle keep her on an edge or over a crack. They begin just
## inside the body.
const RING_M: float = RADIUS_M - 0.02
const RING_RAYS: int = 8
## One degree more, so that rounding does not make a slope of the full steepness too steep.
const STEEPEST_GROUND_DEGREES: float = BALANCE.steepest_slope_deg + 1.0
## The capsule of a question stands here, away from everything that moves by itself.
const PARKED_AT: Vector3 = Vector3(0.0, -1000.0, 0.0)

## What the last sweep gave: how far it came, what was left, and the surface that stopped it.
var travel: Vector3
var remainder: Vector3
var normal: Vector3

var _space: RID
var _body: RID
var _shape: RID
var _bottom: float = 0.0
var _top: float = 0.0
var _motion: PhysicsTestMotionParameters3D = PhysicsTestMotionParameters3D.new()
var _result: PhysicsTestMotionResult3D = PhysicsTestMotionResult3D.new()
var _ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
var _around: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
var _around_shape: CapsuleShape3D = CapsuleShape3D.new()


func _init(space: RID) -> void:
	_space = space
	_shape = PhysicsServer3D.capsule_shape_create()
	_body = PhysicsServer3D.body_create()
	PhysicsServer3D.body_set_mode(_body, PhysicsServer3D.BODY_MODE_KINEMATIC)
	PhysicsServer3D.body_set_state(_body, PhysicsServer3D.BODY_STATE_TRANSFORM, Transform3D(Basis.IDENTITY, PARKED_AT))
	PhysicsServer3D.body_set_collision_layer(_body, 0)
	PhysicsServer3D.body_set_collision_mask(_body, GROUND_LAYERS)
	PhysicsServer3D.body_add_shape(_body, _shape)
	PhysicsServer3D.body_set_space(_body, space)
	_ray.collision_mask = GROUND_LAYERS
	_around_shape.radius = RADIUS_M
	_around.shape = _around_shape
	_around.collision_mask = Rungs.PHYSICS_LAYER
	_around.collide_with_areas = true
	_around.collide_with_bodies = false


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		PhysicsServer3D.free_rid(_body)
		PhysicsServer3D.free_rid(_shape)


## Moves the part of the body between two heights above the feet. True if something stops it.
func sweep(feet: Vector3, motion: Vector3, bottom: float, top: float) -> bool:
	if bottom != _bottom or top != _top:
		_bottom = bottom
		_top = top
		PhysicsServer3D.shape_set_data(_shape, {"radius": RADIUS_M, "height": top - bottom})
		PhysicsServer3D.body_set_shape_transform(_body, 0, _middle_of(Vector3.ZERO, bottom, top))
	_motion.from = Transform3D(Basis.IDENTITY, feet)
	_motion.motion = motion
	var stopped: bool = PhysicsServer3D.body_test_motion(_body, _motion, _result)
	travel = _result.get_travel()
	remainder = _result.get_remainder()
	normal = _result.get_collision_normal() if stopped else Vector3.ZERO
	return stopped


## The ground that carries her: the one below the middle of the body, or else the highest one
## around it. Null if there is none between "up" above and "down" below her feet. With
## "around" false only the middle counts.
func find_ground(feet: Vector3, up: float, down: float, around: bool = true) -> Ground:
	var best: Ground = _ground_below(feet, up, down)
	if best != null or not around:
		return best
	for index: int in RING_RAYS:
		var aside: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, TAU * index / RING_RAYS) * RING_M
		var found: Ground = _ground_below(feet + aside, up, down)
		if found != null and (best == null or found.place.y > best.place.y):
			best = found
	if best != null:
		best.place = Vector3(feet.x, best.place.y, feet.z)
	return best


## Whether the middle of the body stands on something too steep to walk on.
func is_too_steep(feet: Vector3, up: float, down: float) -> bool:
	var hit: Dictionary = _cast(feet, up, down)
	return not hit.is_empty() and not _is_walkable(hit["normal"])


## Whether something hangs over the middle of the body between two heights above the feet.
func is_covered(feet: Vector3, bottom: float, top: float) -> bool:
	_ray.from = feet + Vector3.UP * bottom
	_ray.to = feet + Vector3.UP * top
	return not _state().intersect_ray(_ray).is_empty()


func find_rungs(feet: Vector3, height: float) -> Array[Rungs]:
	_around_shape.height = height
	_around.transform = _middle_of(feet, 0.0, height)
	var result: Array[Rungs] = []
	for hit: Dictionary in _state().intersect_shape(_around):
		var rungs: Rungs = hit["collider"] as Rungs
		if rungs != null:
			result.append(rungs)
	return result


## Where the physics server has a body now. The node of a moving body can be a tick ahead.
static func frame_of(body: RID) -> Transform3D:
	return PhysicsServer3D.body_get_state(body, PhysicsServer3D.BODY_STATE_TRANSFORM)


func _ground_below(feet: Vector3, up: float, down: float) -> Ground:
	var hit: Dictionary = _cast(feet, up, down)
	if hit.is_empty() or not _is_walkable(hit["normal"]):
		return null
	var ground: Ground = Ground.new()
	ground.place = hit["position"]
	ground.normal = hit["normal"]
	ground.node = hit["collider"] as Node3D
	ground.rid = hit["rid"]
	return ground


func _cast(feet: Vector3, up: float, down: float) -> Dictionary:
	_ray.from = feet + Vector3.UP * up
	_ray.to = feet + Vector3.DOWN * down
	return _state().intersect_ray(_ray)


func _is_walkable(surface: Vector3) -> bool:
	return surface.y >= cos(deg_to_rad(STEEPEST_GROUND_DEGREES))


func _state() -> PhysicsDirectSpaceState3D:
	return PhysicsServer3D.space_get_direct_state(_space)


func _middle_of(feet: Vector3, bottom: float, top: float) -> Transform3D:
	return Transform3D(Basis.IDENTITY, feet + Vector3.UP * (bottom + top) * 0.5)
