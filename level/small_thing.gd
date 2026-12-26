@tool
class_name SmallThing
extends MeshInstance3D
## Shows one object of models/small_things.glb with its materials: a tube of matches, a harpoon,
## the board of maps, a rung. Or one of models/sych_things.glb: what Sych has in his corner. Many
## objects share one file, and every place that shows one names it.

const MODEL_PATHS: Array[String] = ["res://models/small_things.glb", "res://models/sych_things.glb"]

static var _meshes: Dictionary[StringName, Mesh] = {}

## The name of the object in the model.
@export var thing: StringName:
	set(value):
		thing = value
		_show_thing()
## For things that are turned or move: the pattern of the materials keeps to the thing and not to
## its place in the level.
@export var own_pattern: bool = false


## The mesh is found by its name, so a scene does not store it.
func _validate_property(property: Dictionary) -> void:
	if property["name"] == "mesh":
		property["usage"] = int(property["usage"]) & ~PROPERTY_USAGE_STORAGE


func _enter_tree() -> void:
	_show_thing()


static func mesh_of(name_in_model: StringName) -> Mesh:
	_read_models()
	return _meshes.get(name_in_model)


static func all_meshes() -> Array[Mesh]:
	_read_models()
	return _meshes.values()


static func _read_models() -> void:
	if not _meshes.is_empty():
		return
	for path: String in MODEL_PATHS:
		var model: Node = (load(path) as PackedScene).instantiate()
		for node: Node in model.find_children("*", "MeshInstance3D", true, false):
			_meshes[node.name] = (node as MeshInstance3D).mesh
		model.free()


## The materials of the project for a mesh made of objects of the model. The editor shows the
## plain colours of the model.
static func dress(instance: MeshInstance3D, with_own_pattern: bool) -> void:
	if Engine.is_editor_hint():
		return
	MaterialLibrary.apply(instance)
	if with_own_pattern:
		MaterialLibrary.let_move(instance)


func _show_thing() -> void:
	if not is_inside_tree() or thing.is_empty():
		return
	mesh = mesh_of(thing)
	if mesh == null:
		push_error("No model of %s has an object %s" % [MODEL_PATHS, thing])
		return
	dress(self, own_pattern)
