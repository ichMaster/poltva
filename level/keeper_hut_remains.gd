class_name KeeperHutRemains
extends Node3D
## Seven different boards of the hut of Ostap, Board1 to Board7, as they float on the water. The origin
## belongs on the surface. They lie in a loose group of about 5 by 3 metres; whoever uses them may move, turn
## and hide each one. KeeperHut lets them drift after the hut has broken.

const PARTS: PackedScene = preload("res://models/keeper_hut_remains.glb")
const COUNT: int = 7

var _boards: Array[MeshInstance3D] = []


func _enter_tree() -> void:
	# Before the _ready() of whoever asks for them.
	if not _boards.is_empty():
		return
	var names: Array[String] = []
	for number: int in range(1, COUNT + 1):
		names.append("Board%d" % number)
	var parts: Dictionary[String, MeshInstance3D] = SluiceParts.take(PARTS, names, true)
	for title: String in names:
		add_child(parts[title])
		_boards.append(parts[title])


func get_boards() -> Array[MeshInstance3D]:
	return _boards
