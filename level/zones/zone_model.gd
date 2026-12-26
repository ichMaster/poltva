class_name ZoneModel
extends Node3D
## What is seen of a zone: the models of tools/blender/ below this node, with the materials of
## MaterialLibrary. The blocks of the zone stay as its solid ground and are HIDDEN.

## Patterns for the names of meshes that cast no shadow, because nobody could see it: floors with nothing
## below them, vaults above all lamps, thin cables. A lamp draws everything in its range again for its shadow
## as long as something moves there.
@export var without_shadow: PackedStringArray = []


func _enter_tree() -> void:
	# Before the _ready() of whoever looks for a mesh with its materials.
	MaterialLibrary.apply(self)
	for pattern: String in without_shadow:
		for node: Node in find_children(pattern, "MeshInstance3D", true, false):
			(node as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
