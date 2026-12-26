class_name HiddenParts
extends Node3D
## Walls do not keep the renderer from drawing what lies behind them. The sluice hall, the tunnels in
## its bank and the passages that lead to it are full of walls, so this node knows from which rooms some
## parts of the level cannot be seen, and does not draw these parts while the camera is there.
##
## From any place outside the rooms everything is drawn. The rooms are boxes in the coordinates of the
## level. A whole zone that cannot be seen from another one is the matter of Zone.hidden_from.

@export var rooms: Dictionary[StringName, AABB] = {}
@export var parts: Array[HiddenPart] = []

## The nodes of each part, and the rooms from which they are not seen, one bit for each room.
var _nodes: Array[Array] = []
var _unseen_from: Array[int] = []
var _boxes: Array[AABB] = []
## The rooms in which the camera is, one bit for each. The same rooms mean the same picture, so nothing is
## done until they change, and nothing else may change the visibility of these nodes.
var _in_rooms: int = -1


func _ready() -> void:
	_boxes.assign(rooms.values())
	var names: Array[StringName] = rooms.keys()
	for part: HiddenPart in parts:
		var nodes: Array[Node3D] = []
		for path: NodePath in part.nodes:
			var node: Node3D = get_node_or_null(path) as Node3D
			if node != null:
				nodes.append(node)
		_nodes.append(nodes)
		var unseen_from: int = 0
		for room: StringName in part.unseen_from:
			unseen_from |= 1 << names.find(room)
		_unseen_from.append(unseen_from)


func _process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera != null:
		look_from(camera.global_position)


## Draws what can be seen from a place, and nothing else.
func look_from(eye: Vector3) -> void:
	var in_rooms: int = 0
	for room: int in _boxes.size():
		if _boxes[room].has_point(eye):
			in_rooms |= 1 << room
	if in_rooms == _in_rooms:
		return
	_in_rooms = in_rooms
	for index: int in parts.size():
		var is_seen: bool = _unseen_from[index] & in_rooms == 0
		for node: Variant in _nodes[index]:
			# A node may have been freed since: the dam breaks, and a rope with it.
			if is_instance_valid(node):
				(node as Node3D).visible = is_seen
