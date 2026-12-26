class_name ZoneModel
extends Node3D
## What is seen of a zone: the models of tools/blender/ below this node, with the materials of
## MaterialLibrary. The blocks of the zone stay as its solid ground and are HIDDEN.


func _enter_tree() -> void:
	# Before the _ready() of whoever looks for a mesh with its materials.
	MaterialLibrary.apply(self)
