class_name SluiceRooms
extends Node3D
## Tells WaterSystem where the sluice hall is, which fills far above the rest of the level after the
## choice: its rooms, seen from here, and how high the mouth of the passage out of it is. The water of
## the whole level is one surface, which WaterSurface lifts above these rooms. The edge of a room that
## leads to another part of the level has to lie inside of a wall, at least half a metre from any place
## that can be seen, because the surface runs down to the other height there.

@export var rooms: Array[AABB] = []
@export var mouth_top_m: float = 1.6


func _enter_tree() -> void:
	var places: Array[AABB] = []
	for room: AABB in rooms:
		places.append(global_transform * room)
	WaterSystem.set_sluice(places, global_position.y + mouth_top_m)


func _exit_tree() -> void:
	WaterSystem.set_sluice([], -INF)
