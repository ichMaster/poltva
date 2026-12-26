@tool
class_name RouteLink
extends Node3D
## A way between two places that a navigation mesh cannot show: rungs, a hole to crawl
## through, a door, a drop. The baker of the navigation turns every node of the group
## "route_links" into a link. The way starts at this node and leads to "target".

enum Kind { CLIMB, CRAWL, DOOR, DROP }

const GROUP: StringName = &"route_links"

@export var kind: Kind = Kind.CLIMB
## The other end, in the coordinates of this node. Both ends lie on a floor.
@export var target: Vector3 = Vector3.FORWARD
## The way leads only from this node to the target.
@export var one_way: bool = false
## Only the player takes this way: no guard, feeler or resident looks for one that leads through here.
@export var only_player: bool = false
## Water states in which nobody can pass here.
@export_flags("Drought:1", "Working:2", "Surge:4") var closed_in: int = 0


func _enter_tree() -> void:
	add_to_group(GROUP)


func get_from() -> Vector3:
	return global_position


func get_to() -> Vector3:
	return to_global(target)


func is_open_in(state: WaterSystem.State) -> bool:
	return closed_in & (1 << state) == 0
