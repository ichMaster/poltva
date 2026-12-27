class_name TeaserThing
extends MeshInstance3D
## One of the things that people carry, from teaser/models/people_things.glb, which tools/blender/teaser/people/things.py
## makes: Lantern, Bundle1, Bundle2 or Bundle3.

const MODEL: String = "res://teaser/models/people_things.glb"
## The lantern has the matter of the lamp of the game, and the cloth of a bundle that of the people.
const MATERIALS: Dictionary[String, String] = {"hands_thing": "res://teaser/people/thing.tres"}
const CLOTH: String = "res://teaser/people/figure_%s.tres"

@export var part: StringName:
	set(value):
		part = value
		if is_inside_tree():
			_show()

static var _meshes: Dictionary[StringName, Mesh] = {}


func _enter_tree() -> void:
	_show()


func _show() -> void:
	if _meshes.is_empty():
		var model: Node = (load(MODEL) as PackedScene).instantiate()
		for node: Node in model.find_children("*", "MeshInstance3D", true, false):
			_meshes[node.name] = (node as MeshInstance3D).mesh
		model.free()
	mesh = _meshes[part]
	for surface: int in mesh.get_surface_count():
		var matter: String = mesh.surface_get_material(surface).resource_name
		set_surface_override_material(surface, load(MATERIALS.get(matter, CLOTH % matter) as String) as Material)
