class_name HallParts
extends RefCounted
## The Blender scripts divide a mesh that many lamps reach into parts: Tier1, Tier1_part2 and
## so on. For the tests all parts of a mesh are one thing again.


## The name of the mesh that a part belongs to.
static func whole_name(part_name: String) -> String:
	return part_name.get_slice("_part", 0)


## Triangle corners of every whole mesh below a node, in global coordinates.
static func faces(root: Node) -> Dictionary[String, PackedVector3Array]:
	var result: Dictionary[String, PackedVector3Array] = {}
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var part: MeshInstance3D = node
		var key: String = whole_name(part.name)
		if not result.has(key):
			result[key] = PackedVector3Array()
		result[key].append_array(part.global_transform * part.mesh.get_faces())
	return result


## Global bounds of every whole mesh below a node.
static func bounds(root: Node) -> Dictionary[String, AABB]:
	var result: Dictionary[String, AABB] = {}
	for node: Node in root.find_children("*", "MeshInstance3D", true, false):
		var part: MeshInstance3D = node
		var key: String = whole_name(part.name)
		var box: AABB = part.global_transform * part.get_aabb()
		result[key] = result[key].merge(box) if result.has(key) else box
	return result
