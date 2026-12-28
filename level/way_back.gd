class_name WayBack
extends Node3D
## The old tunnel by which one walks from the sluice hall back to the main hall. It is a way between two
## zones and not one of the seven: story, enemies and residents know nothing of it. Its blocks, its lamps
## and its model stand below this node as those of a zone do.
##
## It has an echo, sounds and air of its own, so ZoneEcho, Ambience and ZoneAir ask here for the number of a
## place instead of Zone.number_at(). In the tunnel it is NUMBER, one more than the last zone. The corridor
## behind the bricked-up exit of zone 5 has no floor of the zone, so its number comes from here as well.

const GROUP: StringName = &"way_back"
const NUMBER: int = 8
const CORRIDOR_ZONE: int = 5
## What stands on the two iron plates of the waterworks, with an arrow to the wheel of the old sluice: "to the valve
## of the sluice" in Polish, as on the sluice itself. The last word is the lower line, beside the arrow.
## tools/blender/tunnels/valve_plate.py casts the letters, so after a change build the model again:
## tools/build_models.sh way_back.
const PLATE_TEXT: String = "DO ZAWORU ŚLUZY"

## The rooms of the tunnel, in the coordinates of the level.
@export var rooms: Array[AABB] = []
## The corridor below its mouth, up to the bricks that close it.
@export var corridor: AABB = AABB()

@export_group("Drawing")
## The meshes with small things begin with this. They are not drawn when the middle of the mesh is further
## away than that: her lamp does not reach them there.
@export var things_prefix: String = "Things_"
@export_range(10.0, 60.0, 1.0, "suffix:m") var things_seen_m: float = 27.0


func _enter_tree() -> void:
	add_to_group(GROUP)


func _ready() -> void:
	for node: Node in find_children(things_prefix + "*", "MeshInstance3D", true, false):
		(node as MeshInstance3D).visibility_range_end = things_seen_m


## NUMBER in the tunnel, the number of zone 5 in the corridor, 0 elsewhere.
func get_number(place: Vector3) -> int:
	for room: AABB in rooms:
		if room.has_point(place):
			return NUMBER
	return CORRIDOR_ZONE if corridor.has_point(place) else 0


static func of(tree: SceneTree) -> WayBack:
	return tree.get_first_node_in_group(GROUP) as WayBack


## As Zone.number_at(), but with the tunnel and the corridor.
static func number_at(tree: SceneTree, place: Vector3) -> int:
	var way_back: WayBack = of(tree)
	var number: int = way_back.get_number(place) if way_back != null else 0
	return number if number != 0 else Zone.number_at(tree, place)
