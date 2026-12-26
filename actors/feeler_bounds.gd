class_name FeelerBounds
extends Marker3D
## A part of the level that feelers respect, a box around this marker along the axes of the world.
## Every feeler reads all of them once, when the level begins.

enum Kind {
	## No feeler goes, swims or leaps in there.
	KEEPS_OUT,
	## No feeler hears or strikes whoever is in there: where she comes back after a failure, and
	## where she makes the choice.
	SPARES_HER,
	## Whoever is in there wakes the FeelerInDrain that has this box as its "wakes_in". Other feelers
	## do not mind it.
	WAKES,
}

const GROUP: StringName = &"feeler_bounds"

@export var kind: Kind = Kind.KEEPS_OUT
@export var size: Vector3 = Vector3.ONE


func _enter_tree() -> void:
	add_to_group(GROUP)


func get_box() -> AABB:
	return AABB(global_position - size * 0.5, size)


## The boxes of one kind in the level.
static func find(tree: SceneTree, of_kind: Kind) -> Array[AABB]:
	var boxes: Array[AABB] = []
	for node: Node in tree.get_nodes_in_group(GROUP):
		var bounds: FeelerBounds = node as FeelerBounds
		if bounds.kind == of_kind:
			boxes.append(bounds.get_box())
	return boxes


static func holds(boxes: Array[AABB], place: Vector3) -> bool:
	for box: AABB in boxes:
		if box.has_point(place):
			return true
	return false
