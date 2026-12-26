class_name SluiceParts
extends RefCounted
## Takes parts out of the models of tools/blender/sluice_works.py, so that a script can put each of
## them where it belongs, move it, and hide it.


## The meshes of the model with these names, with their materials and in their places from the model.
## The caller puts each into the tree or frees it. With moves the pattern of the materials goes
## along with the part.
static func take(model: PackedScene, names: Array[String], moves: bool) -> Dictionary[String, MeshInstance3D]:
	var parts: Dictionary[String, MeshInstance3D] = {}
	var root: Node = model.instantiate()
	for title: String in names:
		var part: MeshInstance3D = root.get_node(title)
		part.owner = null
		root.remove_child(part)
		# Not on the whole model: with the parts that are freed here, materials would be freed that they
		# still show, and the engine reports that as an error.
		MaterialLibrary.apply(part)
		if moves:
			MaterialLibrary.let_move(part)
		parts[title] = part
	root.free()
	return parts
