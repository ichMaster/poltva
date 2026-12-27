class_name Zone
extends Node3D
## One of the seven zones. All zones are drawn in the coordinates of the level and stand at
## its origin. The children of every zone:
##   Floor        blocks whose outline in plan is the size of the zone in Design.md
##   Walls        walls and ceilings
##   Props        what stands in the zone
##   Lights       the lamps, see ZoneLamp. LightGrid lets those near the camera cast shadows
##   Connections  what joins the zone to others: thresholds, stairs, rungs, doors, links
##   Markers      Entry, where the route enters the zone. EntryDrought, EntryWorking or
##                EntrySurge replace it in that water state. ExitTo<number>, a place on a
##                floor of the neighbouring zone right behind a connection.

const GROUP: StringName = &"zones"
## The zones in which people live. No weapon fires there.
const STATION: Array[int] = [2, 3, 4]

@export_range(1, 7) var number: int = 1
## The zones from which walls hide this one from eyes below a height. ZoneAir does not draw it
## while the camera is there. WayBack.NUMBER stands for the way back.
@export var hidden_from: Array[int] = []
@export var hidden_below_y: float = 0.0
## Places from which this zone is drawn all the same, because it is seen through an opening from there.
@export var seen_from: Array[AABB] = []

var _floor_bounds: AABB = AABB()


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


## Whether walls hide everything in this zone from eyes at a place in another one.
func is_hidden_from(zone: int, eye: Vector3) -> bool:
	if not zone in hidden_from or eye.y >= hidden_below_y:
		return false
	for box: AABB in seen_from:
		if box.has_point(eye):
			return false
	return true


## The number of the zone whose floor lies below a place, or 0. Where floors of several zones
## lie one above the other, it is the highest one that is not above the place.
static func number_at(tree: SceneTree, place: Vector3) -> int:
	var found: Zone = null
	for node: Node in tree.get_nodes_in_group(GROUP):
		var zone: Zone = node as Zone
		if zone._floor_bounds.size == Vector3.ZERO:
			zone._floor_bounds = zone.get_floor_bounds()
		var bounds: AABB = zone._floor_bounds
		if (
			place.x < bounds.position.x or place.x > bounds.end.x
			or place.z < bounds.position.z or place.z > bounds.end.z
			or place.y < bounds.position.y - 0.05
		):
			continue
		if found == null or bounds.position.y > found._floor_bounds.position.y:
			found = zone
	return found.number if found != null else 0
