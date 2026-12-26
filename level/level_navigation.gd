class_name LevelNavigation
extends Node3D
## The navigation meshes of the level, one per water state, and the switch between them.
## When the water rises, the mesh of the new state is active from the start of the
## transition; when it falls, from its end.
##
## The data in level/navigation/ is baked by tools/bake_navigation.sh, again after every
## change of the level. All of it is loaded from the start, but only the part of the active
## state is on the navigation map of the world, so NavigationAgent3D works with it as well.

const BALANCE: Balance = preload("res://data/balance.tres")

## Navigation layers: dry floors and floors to wade through; the surface of deep water and
## the places to get into it and out of it; links over rungs, holes, doors and drops.
## Who does not swim asks for WALK, or for WALK | CLIMB.
const WALK: int = 1
const SWIM: int = 2
const CLIMB: int = 4
const EVERYTHING: int = WALK | SWIM | CLIMB
## Only for feelers: the water of zones 5 and 6 where it is deep enough for them. This mesh is
## joined to nothing else, and in a drought the ford joins the two pools of zone 5. It lies
## on the surface, or below a ceiling that the water reaches.
const DEEP: int = 8
## Links that only the player takes, such as the drop behind the thin brickwork. EVERYTHING leaves them
## out, so that nobody else is ever led there. Whoever asks for her ways adds this.
const HER: int = 16
const GROUP: StringName = &"level_navigation"

## A way reaches its target if it ends no farther from it than this.
const TARGET_REACH_M: float = 0.5
## A way may begin this far from the place that was asked for, across and up or down. The feet
## of a swimmer are far below the surface, and a climber hangs between two floors.
const START_REACH_M: float = 1.0
const START_REACH_UP_M: float = 2.0
## The mesh for feelers lies this far below the surface. At the same height as the mesh for swimmers a
## link that leads into the water could join either of them, and rounding would decide which one.
const DEEP_LOWER_M: float = 0.02

## One per water state.
@export var data: Array[NavigationData] = []

var _map: RID
var _parts: Dictionary[WaterSystem.State, Part] = {}
var _doors: Array[Door] = []
var _active: WaterSystem.State = WaterSystem.State.WORKING
## The map has changed since the last update that is known to have included everything.
var _map_changed: bool = false


## The regions and links of one water state.
class Part:
	var regions: Array[RID] = []
	var links: Array[RID] = []


## A door that opens during the game, and its links in the states in which it can be reached.
class Door:
	var route: RouteLink
	var links: Array[RID] = []
	## As the links are now.
	var one_way: bool


func _enter_tree() -> void:
	add_to_group(GROUP)
	_map = get_world_3d().navigation_map
	# Otherwise a change arrives several frames later, and map_force_update() does not wait
	# for it.
	NavigationServer3D.map_set_use_async_iterations(_map, false)
	_active = _state_to_use()
	for item: NavigationData in data:
		_parts[item.state] = _create_part(item)
	_put_on_map(_active, _map)


func _ready() -> void:
	WaterSystem.water_state_changed.connect(_on_water_state_changed)
	WaterSystem.water_level_changed.connect(_on_water_level_changed)
	_look_at_doors()


func _exit_tree() -> void:
	for part: Part in _parts.values():
		for rid: RID in part.links + part.regions:
			NavigationServer3D.free_rid(rid)
	_parts.clear()
	_doors.clear()


## The state whose mesh is active.
func get_active_state() -> WaterSystem.State:
	return _active


## The way from one place to another over the given layers, or an empty array if it does not
## reach the target. For somebody who swims, and for a feeler, the target is a place on the
## surface, not on the bed below.
func find_path(from: Vector3, to: Vector3, layers: int = EVERYTHING) -> PackedVector3Array:
	_look_at_doors()
	if layers == DEEP:
		# The mesh lies on the water of the whole level, and the flooded sluice hall stands higher.
		from.y -= WaterSystem.get_height_at(from) - WaterSystem.get_height()
		to.y -= WaterSystem.get_height_at(to) - WaterSystem.get_height()
	if _map_changed:
		# The server takes over changes in the next physics frame. This does it now.
		NavigationServer3D.map_force_update(_map)
		_map_changed = false
	var path: PackedVector3Array = NavigationServer3D.map_get_path(_map, from, to, true, layers)
	if path.is_empty() or path[-1].distance_to(to) > TARGET_REACH_M:
		return PackedVector3Array()
	var start: Vector3 = path[0] - from
	if Vector2(start.x, start.z).length() > START_REACH_M or absf(start.y) > START_REACH_UP_M:
		return PackedVector3Array()
	return path


func can_reach(from: Vector3, to: Vector3, layers: int = EVERYTHING) -> bool:
	return not find_path(from, to, layers).is_empty()


func _create_part(item: NavigationData) -> Part:
	var part: Part = Part.new()
	part.regions.append_array(_create_floors(item.walk, WaterSystem.level_of(item.state)))
	part.regions.append(_create_region(item.swim, SWIM))
	if item.deep != null and item.deep.get_polygon_count() > 0:
		part.regions.append(_create_region(item.deep, DEEP))
	for index: int in item.link_from.size():
		var link: RID = NavigationServer3D.link_create()
		NavigationServer3D.link_set_start_position(link, item.link_from[index])
		NavigationServer3D.link_set_end_position(link, item.link_to[index])
		NavigationServer3D.link_set_navigation_layers(link, item.link_layers[index])
		NavigationServer3D.link_set_bidirectional(link, item.link_one_way[index] == 0)
		part.links.append(link)
		if item.link_doors[index] != "":
			_add_door(item.link_doors[index], link, item.link_one_way[index] == 1)
	return part


## The floors that one wades through are a region of their own. A metre there counts as much as the way that
## one could run meanwhile, so nobody goes through a pool if a dry way round it is quicker.
func _create_floors(mesh: NavigationMesh, water_y: float) -> Array[RID]:
	var dry: NavigationMesh = mesh.duplicate()
	var wet: NavigationMesh = mesh.duplicate()
	dry.clear_polygons()
	wet.clear_polygons()
	var corners: PackedVector3Array = mesh.get_vertices()
	for index: int in mesh.get_polygon_count():
		var polygon: PackedInt32Array = mesh.get_polygon(index)
		var height: float = 0.0
		for corner: int in polygon:
			height += corners[corner].y / polygon.size()
		(wet if water_y - height > BALANCE.wade_from_m else dry).add_polygon(polygon)
	var regions: Array[RID] = [_create_region(dry, WALK)]
	if wet.get_polygon_count() > 0:
		regions.append(_create_region(wet, WALK))
		NavigationServer3D.region_set_travel_cost(regions[-1], BALANCE.run_speed_m_s / BALANCE.wade_speed_m_s)
	return regions


func _create_region(mesh: NavigationMesh, layers: int) -> RID:
	var region: RID = NavigationServer3D.region_create()
	NavigationServer3D.region_set_use_async_iterations(region, false)
	# Floor and water are joined only by links, and the water of feelers not at all.
	NavigationServer3D.region_set_use_edge_connections(region, false)
	NavigationServer3D.region_set_navigation_layers(region, layers)
	NavigationServer3D.region_set_navigation_mesh(region, mesh)
	if layers == DEEP:
		NavigationServer3D.region_set_transform(region, Transform3D(Basis.IDENTITY, Vector3.DOWN * DEEP_LOWER_M))
	return region


func _activate(state: WaterSystem.State) -> void:
	if state == _active:
		return
	_put_on_map(_active, RID())
	_active = state
	_put_on_map(_active, _map)


## Takes the state off its map if the map is empty. A region that is only disabled would
## still count when the map joins the edges of its polygons.
func _put_on_map(state: WaterSystem.State, map: RID) -> void:
	if not _parts.has(state):
		return
	for region: RID in _parts[state].regions:
		NavigationServer3D.region_set_map(region, map)
	for link: RID in _parts[state].links:
		NavigationServer3D.link_set_map(link, map)
	_map_changed = true


func _on_water_state_changed(state: WaterSystem.State) -> void:
	# While the water falls, the way it leaves free is still under water.
	if not (WaterSystem.is_moving() and WaterSystem.get_height() > WaterSystem.level_of(state)):
		_activate(state)


func _on_water_level_changed(_height: float) -> void:
	if not WaterSystem.is_moving():
		_activate(WaterSystem.get_state())


## For a level that is loaded while the water moves: the lowest state that has all of the
## water that is there.
func _state_to_use() -> WaterSystem.State:
	var result: WaterSystem.State = WaterSystem.get_state()
	for state: WaterSystem.State in [WaterSystem.State.SURGE, WaterSystem.State.WORKING]:
		var below: WaterSystem.State = (state - 1) as WaterSystem.State
		if WaterSystem.get_height() > WaterSystem.level_of(below) and result < state:
			return state
	return result


func _add_door(path: String, link: RID, one_way: bool) -> void:
	var route: RouteLink = get_parent().get_node_or_null(path) as RouteLink
	if route == null:
		push_error("The navigation is older than the level: there is no door at %s" % path)
		return
	for door: Door in _doors:
		if door.route == route:
			door.links.append(link)
			return
	var added: Door = Door.new()
	added.route = route
	added.one_way = one_way
	added.links.append(link)
	_doors.append(added)
	# The door itself, or a part of it, tells when it opens.
	var node: Node = route
	while node != null and node != get_parent():
		if node.has_signal(&"opened"):
			node.connect(&"opened", _look_at_doors, CONNECT_DEFERRED)
		node = node.get_parent()


## Lets a door be used from both sides once it is no longer "one_way".
func _look_at_doors() -> void:
	for door: Door in _doors:
		if door.route.one_way != door.one_way:
			door.one_way = door.route.one_way
			for link: RID in door.links:
				NavigationServer3D.link_set_bidirectional(link, not door.one_way)
			_map_changed = true
