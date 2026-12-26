class_name CrowdRoom
extends RefCounted
## What the residents need to know of the space around them when they leave the ways of their
## routine: whether they see somebody, whether there is room for a step, and where the water is.
## The answers come from the solid ground of the hall, so they hold for everything that stands
## there. Asked while people react, and for the ground under a bystander who has moved.

## Physics layers of the ground and of the lowest tier, which moves.
const SOLID: int = 1 | 2
const EYES_M: float = 1.55
## The body for a step back, a little slimmer than a person who walks: they stand at rails too.
const BODY_RADIUS_M: float = 0.27
const BODY_M: float = 1.7
## Smaller steps in the ground are no matter.
const UNEVEN_M: float = 0.12
## The ground must go on this far beyond the middle of the body.
const BRINK_M: float = 0.3
## Somebody this near to a rail or to the edge of a quay leans over it.
const LEANS_FROM_M: float = 0.75

var _space: PhysicsDirectSpaceState3D
var _ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
var _body: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()


func _init(space: PhysicsDirectSpaceState3D) -> void:
	_space = space
	_ray.collision_mask = SOLID
	var capsule: CapsuleShape3D = CapsuleShape3D.new()
	capsule.radius = BODY_RADIUS_M
	capsule.height = BODY_M - UNEVEN_M
	_body.shape = capsule
	_body.collision_mask = SOLID


## Whether somebody whose feet are here has a free view of a point.
func sees(feet: Vector3, point: Vector3) -> bool:
	return _hit(feet + Vector3.UP * EYES_M, point).is_empty()


## Whether somebody can make one step to a place at about the same height: there is ground that
## goes on behind it, nothing solid in the way, and no water.
func has_room(from: Vector3, to: Vector3) -> bool:
	if to.y < WaterSystem.get_height():
		return false
	var onward: Vector3 = (to - from).normalized() * BRINK_M
	if not _has_ground(to) or not _has_ground(to + onward):
		return false
	_body.transform.origin = to + Vector3.UP * (UNEVEN_M + _body.shape.get(&"height") * 0.5)
	return _space.intersect_shape(_body, 1).is_empty()


## The solid ground under a point, or INF if there is none for many metres.
func ground_below(point: Vector3) -> Vector3:
	return _hit(point + Vector3.UP * 0.5, point + Vector3.DOWN * 12.0).get("position", Vector3.INF)


func _has_ground(point: Vector3) -> bool:
	return not _hit(point + Vector3.UP * 0.5, point + Vector3.DOWN * UNEVEN_M).is_empty()


func _hit(from: Vector3, to: Vector3) -> Dictionary:
	_ray.from = from
	_ray.to = to
	return _space.intersect_ray(_ray)


## The direction from a place in the hall to the water of the canal, level and of length 1.
static func way_to_water(feet: Vector3) -> Vector3:
	if is_on_bridge(feet):
		var middle: float = _middle_of_bridge(feet)
		# The end bridge has the hall on one side only.
		return Vector3.FORWARD if is_equal_approx(middle, _end_bridge_z()) or feet.z < middle else Vector3.BACK
	if feet.y < 0.0 and absf(feet.x) < LEANS_FROM_M:
		# In the middle of the bed: toward the end that the water comes from.
		return Vector3.FORWARD
	return Vector3(-signf(feet.x), 0.0, 0.0)


## Whether there is a rail or an edge over the water right before somebody who looks at it.
static func is_at_edge(feet: Vector3) -> bool:
	if feet.y < 0.0:
		return false
	if is_on_bridge(feet):
		var half: float = float(HallLayout.section("end_bridge")["width"]) * 0.5
		return not is_equal_approx(_middle_of_bridge(feet), _end_bridge_z()) or feet.z - _end_bridge_z() < LEANS_FROM_M - half
	return absf(feet.x) - _edge_x(feet) < LEANS_FROM_M


## How far it is from the feet to the edge over the water, across the hall. Zero on a bridge and in the bed.
static func way_to_edge_m(feet: Vector3) -> float:
	return maxf(absf(feet.x) - _edge_x(feet), 0.0) if feet.y >= 0.0 else 0.0


## How far it is through the air from the quay or the bed to the nearest ladder that leads up.
static func way_to_ladder_m(feet: Vector3) -> float:
	var nearest: float = INF
	var quay: Dictionary = HallLayout.section("quay_ladders")
	for place: Array in quay["places"]:
		nearest = minf(nearest, Vector2(float(place[0]) * float(quay["foot_x"]) - feet.x, float(place[1]) - feet.z).length())
	for place: Array in HallLayout.section("long_ladders")["places"]:
		nearest = minf(nearest, Vector2(float(place[0]) - feet.x, float(place[1]) - feet.z).length())
	return nearest


## On one of the bridges over the canal, between the two sides of the hall.
static func is_on_bridge(feet: Vector3) -> bool:
	return feet.y >= 0.0 and absf(feet.x) < _edge_x(feet) and absf(feet.z - _middle_of_bridge(feet)) < 1.0


static func _is_on_tier(feet: Vector3) -> bool:
	return feet.y > float(HallLayout.section("tiers")["deck_y"][0]) - 0.5


## How far from the middle of the canal the ground begins here.
static func _edge_x(feet: Vector3) -> float:
	return HallLayout.section("tiers")["inner_x"] if _is_on_tier(feet) else HallLayout.section("hall")["canal_half_width"]


static func _middle_of_bridge(feet: Vector3) -> float:
	if not _is_on_tier(feet):
		return _end_bridge_z()
	return HallLayout.section("tiers")["bridge_z"][0 if feet.z < 0.0 else 1]


static func _end_bridge_z() -> float:
	return HallLayout.section("end_bridge")["z"]
