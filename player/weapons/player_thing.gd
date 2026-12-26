class_name PlayerThing
extends MeshInstance3D
## One part of the things that she holds, from models/player_things.glb: the gun, its pump, a harpoon.
## Each of them moves as a whole and is drawn at once. A harpoon that lies in the level or sticks in a wall
## has a material of its own: the light of her lamp reaches it as it reaches the wall.

const MODEL: PackedScene = preload("res://models/player_things.glb")
const MATERIAL: Material = preload("res://materials/hands_thing.tres")

## The name of its object in tools/blender/player_things.py.
@export var part: StringName

static var _meshes: Dictionary[StringName, Mesh] = {}


func _init() -> void:
	cast_shadow = SHADOW_CASTING_SETTING_OFF


func _enter_tree() -> void:
	if _meshes.is_empty():
		_read_meshes()
	mesh = _meshes[part]
	if material_override == null:
		material_override = MATERIAL


static func _read_meshes() -> void:
	var model: Node = MODEL.instantiate()
	for node: Node in model.find_children("*", "MeshInstance3D", true, false):
		_meshes[node.name] = (node as MeshInstance3D).mesh
	model.free()
