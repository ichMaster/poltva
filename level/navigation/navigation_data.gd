class_name NavigationData
extends Resource
## The baked navigation of the level in one water state. tools/bake_navigation.sh writes it;
## LevelNavigation reads it.

@export var state: WaterSystem.State = WaterSystem.State.WORKING
## The hash of the colliders and links that this was baked from.
@export var source_hash: String = ""
## Dry floors and floors to wade through.
@export var walk: NavigationMesh
## The surface of deep water.
@export var swim: NavigationMesh
## Water that is deep enough for feelers, in zones 5 and 6.
@export var deep: NavigationMesh

## One entry per link in each of these. Its ends lie on "walk" and "swim", never on "deep".
@export var link_from: PackedVector3Array = []
@export var link_to: PackedVector3Array = []
## Navigation layers of LevelNavigation.
@export var link_layers: PackedInt32Array = []
## 1 where the link leads only from "from" to "to".
@export var link_one_way: PackedByteArray = []
## The path of the RouteLink from the root of the level for a door that opens during the
## game, otherwise empty.
@export var link_doors: PackedStringArray = []


func add_link(from: Vector3, to: Vector3, layers: int, one_way: bool, door: String = "") -> void:
	link_from.append(from)
	link_to.append(to)
	link_layers.append(layers)
	link_one_way.append(1 if one_way else 0)
	link_doors.append(door)
