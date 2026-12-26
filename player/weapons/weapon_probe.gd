class_name WeaponProbe
extends RefCounted
## Answers whom or what a harpoon or the wrench would strike. A wall always protects whoever is behind
## it, and nothing finds the player herself or a target that is not active.

const WALL_LAYERS: int = BodyProbe.GROUND_LAYERS
## The most targets that a blow looks at.
const MOST_NEAR: int = 8


## The first ground or wall on the way: what intersect_ray() returns, or empty.
static func find_wall(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> Dictionary:
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, WALL_LAYERS))


## The first enemy on the way, which has to end at the wall.
static func find_on_way(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> Target:
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, Target.PHYSICS_LAYER)
	ray.collide_with_areas = true
	ray.collide_with_bodies = false
	# Somebody can stand so near that the way begins inside.
	ray.hit_from_inside = true
	var passed: Array[RID] = []
	while true:
		var hit: Dictionary = space.intersect_ray(ray)
		if hit.is_empty():
			return null
		var target: Target = hit["collider"] as Target
		if _counts(target):
			return target
		passed.append(hit["rid"])
		ray.exclude = passed
	return null


## The things that break and that a harpoon meets on the way, the nearest first: what
## intersect_ray() returns for each. The last one is the first that does not let it through.
static func find_shootables(space: PhysicsDirectSpaceState3D, from: Vector3, to: Vector3) -> Array[Dictionary]:
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, Shootable.PHYSICS_LAYER)
	ray.collide_with_areas = true
	ray.collide_with_bodies = false
	ray.hit_from_inside = true
	var found: Array[Dictionary] = []
	var passed: Array[RID] = []
	while true:
		var hit: Dictionary = space.intersect_ray(ray)
		if hit.is_empty():
			break
		var thing: Shootable = hit["collider"] as Shootable
		if thing != null and thing.enabled:
			found.append(hit)
			if not thing.lets_through:
				break
		passed.append(hit["rid"])
		ray.exclude = passed
	return found


## The nearest enemy that something as thick as "side_m" on every side meets on its way from
## the eyes, with no wall between it and the eyes.
static func find_near(
	space: PhysicsDirectSpaceState3D, eyes: Vector3, direction: Vector3, reach_m: float, side_m: float
) -> Target:
	var way: CapsuleShape3D = CapsuleShape3D.new()
	way.radius = side_m
	way.height = reach_m
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = way
	query.transform = Transform3D(
		Basis(Quaternion(Vector3.UP, direction)), eyes + direction * reach_m * 0.5
	)
	query.collision_mask = Target.PHYSICS_LAYER
	query.collide_with_areas = true
	query.collide_with_bodies = false
	var nearest: Target = null
	var nearest_m: float = INF
	for hit: Dictionary in space.intersect_shape(query, MOST_NEAR):
		var target: Target = hit["collider"] as Target
		if not _counts(target):
			continue
		var place: Vector3 = _nearest_place(target, eyes, eyes + direction * reach_m)
		var distance: float = eyes.distance_to(place)
		if distance < nearest_m and find_wall(space, eyes, place).is_empty():
			nearest = target
			nearest_m = distance
	return nearest


static func _counts(target: Target) -> bool:
	return target != null and not target.is_player and target.is_active


## Where the target would be struck: the place on its surface that is nearest to the way, on
## the side of the eyes.
static func _nearest_place(target: Target, eyes: Vector3, end: Vector3) -> Vector3:
	var up: Vector3 = target.global_basis.y.normalized()
	var half: float = maxf(target.height_m * 0.5 - target.radius_m, 0.001)
	var middle: Vector3 = target.global_position + up * target.height_m * 0.5
	var pair: PackedVector3Array = Geometry3D.get_closest_points_between_segments(
		eyes, end, middle - up * half, middle + up * half
	)
	return pair[1] + (eyes - pair[1]).limit_length(target.radius_m)
