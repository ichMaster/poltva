class_name HiddenPart
extends Resource
## Some nodes of the level that are drawn or not drawn together, and the rooms from which walls hide
## them, see HiddenParts.

## Seen from the node HiddenParts.
@export var nodes: Array[NodePath] = []
## Names of its rooms.
@export var unseen_from: Array[StringName] = []
