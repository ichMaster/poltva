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

## The nodes of each part, and the boxes from which they are not seen.
var _nodes: Array[Array] = []
var _boxes: Array[Array] = []


func _ready() -> void:
	for part: HiddenPart in parts:
		var nodes: Array[Node3D] = []
		for path: NodePath in part.nodes:
			var node: Node3D = get_node_or_null(path) as Node3D
			if node != null:
				nodes.append(node)
		_nodes.append(nodes)
		var boxes: Array[AABB] = []
		for room: StringName in part.unseen_from:
			boxes.append(rooms[room])
		_boxes.append(boxes)


func _process(_delta: float) -> void:
	var camera: Camera3D = get_viewport().get_camera_3d()
	if camera != null:
		look_from(camera.global_position)


## Draws what can be seen from a place, and nothing else.
func look_from(eye: Vector3) -> void:
	for index: int in parts.size():
		var is_seen: bool = not _boxes[index].any(func(box: AABB) -> bool: return box.has_point(eye))
		for node: Variant in _nodes[index]:
			# A node may have been freed since: the dam breaks, and a rope with it.
			if is_instance_valid(node):
				(node as Node3D).visible = is_seen
