class_name Zone
extends Node3D
## One of the seven zones. All zones are drawn in the coordinates of the level and stand at
## its origin. The children of every zone:
##   Floor        blocks whose outline in plan is the size of the zone in Design.md
##   Walls        walls and ceilings
##   Props        what stands in the zone
##   Lights       lights without shadows
##   Connections  what joins the zone to others: thresholds, stairs, rungs, doors, links
##   Markers      Entry, where the route enters the zone. EntryDrought, EntryWorking or
##                EntrySurge replace it in that water state. ExitTo<number>, a place on a
##                floor of the neighbouring zone right behind a connection.

const GROUP: StringName = &"zones"

@export_range(1, 7) var number: int = 1


func _enter_tree() -> void:
	add_to_group(GROUP)


func get_entry(state: WaterSystem.State) -> Vector3:
	var special: String = "Entry" + String(WaterSystem.State.keys()[state]).capitalize()
	var marker: Marker3D = get_node_or_null("Markers/" + special) as Marker3D
	if marker == null:
		marker = get_node("Markers/Entry") as Marker3D
	return marker.global_position


## The places behind the connections, by the number of the zone they lie in. Zone 0 is the
## world outside the level.
func get_exits() -> Dictionary[int, Vector3]:
	var result: Dictionary[int, Vector3] = {}
	for marker: Node in get_node("Markers").get_children():
		if marker.name.begins_with("ExitTo"):
			result[int(marker.name.trim_prefix("ExitTo"))] = (marker as Marker3D).global_position
	return result


## The space that the blocks of the floor take, in global coordinates.
func get_floor_bounds() -> AABB:
	var result: AABB = AABB()
	for node: Node in get_node("Floor").find_children("*", "StaticBody3D", true, false):
		var block: Block = node as Block
		if block != null:
			result = block.bounds() if result.size == Vector3.ZERO else result.merge(block.bounds())
	return result
