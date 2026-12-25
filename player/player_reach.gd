class_name PlayerReach
extends Label
## Finds the thing that the player looks at and can use, and shows its prompt with the key.

const BLOCKED_BY: int = BodyProbe.GROUND_LAYERS
## A thing can lie in the face of a block, so the block must be nearer by more than this.
const FACE_M: float = 0.02

var _target: Interactable


## The thing within reach, or null.
func get_target() -> Interactable:
	return _target if is_instance_valid(_target) else null


func look(eyes: Vector3, direction: Vector3, reach_m: float) -> void:
	_target = _find(eyes, direction, reach_m)
	visible = _target != null and _target.prompt != ""
	if visible:
		text = _target.prompt if _target.only_tells else "E – " + _target.prompt


func look_away() -> void:
	_target = null
	visible = false


func _find(eyes: Vector3, direction: Vector3, reach_m: float) -> Interactable:
	var space: PhysicsDirectSpaceState3D = get_viewport().find_world_3d().direct_space_state
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		eyes, eyes + direction * reach_m, BLOCKED_BY
	)
	var wall: Dictionary = space.intersect_ray(ray)
	if not wall.is_empty():
		ray.to = (wall["position"] as Vector3) + direction * FACE_M
	ray.collision_mask = Interactable.PHYSICS_LAYER
	ray.collide_with_areas = true
	ray.collide_with_bodies = false
	# The eyes can be inside the space of a large thing.
	ray.hit_from_inside = true
	var passed: Array[RID] = []
	while true:
		var hit: Dictionary = space.intersect_ray(ray)
		if hit.is_empty():
			return null
		var thing: Interactable = hit["collider"] as Interactable
		if thing != null and thing.enabled:
			return thing
		passed.append(hit["rid"])
		ray.exclude = passed
	return null
