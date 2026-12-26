@tool
class_name OldSluicePart
extends MeshInstance3D
## Shows one part of models/old_sluice.glb with its materials: the leaf, a shaft, the wheel. The parts
## share one file, and the scene puts each on the node that holds or moves it.

## The preparation of the level finds the model here and makes its meshes ready.
const MODEL: PackedScene = preload("res://models/old_sluice.glb")

static var _meshes: Dictionary[StringName, Mesh] = {}

## The name of the object in the model.
@export var part: StringName:
	set(value):
		part = value
		_show_part()
## For parts that move: the pattern of the materials keeps to the part and not to its place in the level.
@export var moves: bool = false


## The mesh is found by its name, so a scene does not store it.
func _validate_property(property: Dictionary) -> void:
	if property["name"] == "mesh":
		property["usage"] = int(property["usage"]) & ~PROPERTY_USAGE_STORAGE


func _enter_tree() -> void:
	_show_part()


static func mesh_of(name_in_model: StringName) -> Mesh:
	_read_model()
	return _meshes.get(name_in_model)


static func names() -> Array[StringName]:
	_read_model()
	return _meshes.keys()


static func _read_model() -> void:
	if not _meshes.is_empty():
		return
	var model: Node = MODEL.instantiate()
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		_meshes[node.name] = (node as MeshInstance3D).mesh
	model.free()


func _show_part() -> void:
	if not is_inside_tree() or part.is_empty():
		return
	mesh = mesh_of(part)
	if mesh == null:
		push_error("%s has no object %s" % [MODEL.resource_path, part])
		return
	if Engine.is_editor_hint():
		return
	MaterialLibrary.apply(self)
	if moves:
		MaterialLibrary.let_move(self)
