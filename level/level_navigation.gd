class_name LevelNavigation
extends Node3D
## The navigation meshes of the level, one per water state, and the switch between them.
## When the water rises, the mesh of the new state is active from the start of the
## transition; when it falls, from its end.
##
## The data in level/navigation/ is baked by tools/bake_navigation.sh, again after every
## change of the level. All of it is loaded from the start, but only the part of the active
## state is on the navigation map of the world, so NavigationAgent3D works with it as well.
##
## Something that falls during the game and closes a way for good is not in that data. Its signal is joined to
## set_blocked(), with the space that it fills. The same call opens the way again for a new try.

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
## A corner of a polygon that lies nearer than this to the side of a blocked space lies on it.
const CUT_M: float = 0.01

## One per water state.
@export var data: Array[NavigationData] = []

var _map: RID
var _parts: Dictionary[WaterSystem.State, Part] = {}
var _doors: Array[Door] = []
var _active: WaterSystem.State = WaterSystem.State.WORKING
## The spaces that something has filled during the game.
var _blocked: Array[AABB] = []
## The map has changed since the last update that is known to have included everything.
var _map_changed: bool = false


## The regions and links of one water state.
class Part:
	var regions: Array[RID] = []
	## The mesh of each region as it was baked.
	var meshes: Array[NavigationMesh] = []
	## In the order of the data that they come from.
	var links: Array[RID] = []
	var data: NavigationData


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


## Closes a space for everybody, in every state of the water: the floors and the water in it are cut out of
## the meshes, and no link begins or ends there any more. Opened again, everything is as it was baked.
func set_blocked(space: AABB, is_blocked: bool) -> void:
	if is_blocked == (space in _blocked):
		return
	if is_blocked:
		_blocked.append(space)
	else:
		_blocked.erase(space)
	for part: Part in _parts.values():
		for index: int in part.regions.size():
			var mesh: NavigationMesh = part.meshes[index]
			for filled: AABB in _blocked:
				mesh = _without(mesh, filled)
			NavigationServer3D.region_set_navigation_mesh(part.regions[index], mesh)
		for index: int in part.links.size():
			var from: Vector3 = part.data.link_from[index]
			var to: Vector3 = part.data.link_to[index]
			var is_open: bool = not _blocked.any(func(filled: AABB) -> bool:
				return filled.has_point(from) or filled.has_point(to))
			NavigationServer3D.link_set_enabled(part.links[index], is_open)
	_map_changed = true


func _create_part(item: NavigationData) -> Part:
	var part: Part = Part.new()
	part.data = item
	_create_floors(part, item.walk, WaterSystem.level_of(item.state))
	_create_region(part, item.swim, SWIM)
	if item.deep != null and item.deep.get_polygon_count() > 0:
		_create_region(part, item.deep, DEEP)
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
func _create_floors(part: Part, mesh: NavigationMesh, water_y: float) -> void:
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
	_create_region(part, dry, WALK)
	if wet.get_polygon_count() > 0:
		var region: RID = _create_region(part, wet, WALK)
		NavigationServer3D.region_set_travel_cost(region, BALANCE.run_speed_m_s / BALANCE.wade_speed_m_s)


func _create_region(part: Part, mesh: NavigationMesh, layers: int) -> RID:
	var region: RID = NavigationServer3D.region_create()
	NavigationServer3D.region_set_use_async_iterations(region, false)
	# Floor and water are joined only by links, and the water of feelers not at all.
	NavigationServer3D.region_set_use_edge_connections(region, false)
	NavigationServer3D.region_set_navigation_layers(region, layers)
	NavigationServer3D.region_set_navigation_mesh(region, mesh)
	if layers == DEEP:
		NavigationServer3D.region_set_transform(region, Transform3D(Basis.IDENTITY, Vector3.DOWN * DEEP_LOWER_M))
	part.regions.append(region)
	part.meshes.append(mesh)
	return region


## The mesh with a hole where the space is, or the mesh itself if it does not come near it. Only the polygons
## that reach into the space are divided, along its four sides. The server joins two polygons only by an edge
## that both have, so a neighbour gets the new corners in its own edge.
static func _without(mesh: NavigationMesh, space: AABB) -> NavigationMesh:
	var corners: PackedVector3Array = mesh.get_vertices()
	var pieces: Array[PackedInt32Array] = []
	var others: Array[PackedInt32Array] = []
	var boxes: Array[AABB] = []
	var reach: AABB = space
	for index: int in mesh.get_polygon_count():
		var polygon: PackedInt32Array = mesh.get_polygon(index)
		var box: AABB = _box_around(polygon, corners)
		if space.intersects(box):
			pieces.append(polygon)
			reach = reach.merge(box)
		else:
			others.append(polygon)
			boxes.append(box)
	if pieces.is_empty():
		return mesh
	reach = reach.grow(CUT_M)
	for side: Plane in [Plane(Vector3.RIGHT, space.position.x), Plane(Vector3.RIGHT, space.end.x),
			Plane(Vector3.BACK, space.position.z), Plane(Vector3.BACK, space.end.z)] as Array[Plane]:
		# The new corner on each edge that the side crosses.
		var crossings: Dictionary[Vector2i, int] = {}
		var halves: Array[PackedInt32Array] = []
		for piece: PackedInt32Array in pieces:
			var with_crossings: PackedInt32Array = _cross(piece, side, corners, crossings)
			for sign_of_half: float in [-1.0, 1.0]:
				var half: PackedInt32Array = []
				for corner: int in with_crossings:
					if sign_of_half * side.distance_to(corners[corner]) > -CUT_M:
						half.append(corner)
				if half.size() > 2 and _is_beyond(half, side, sign_of_half, corners):
					halves.append(half)
		pieces = halves
		for index: int in others.size():
			if reach.intersects(boxes[index]):
				others[index] = _with_corners(others[index], crossings)
	var result: NavigationMesh = mesh.duplicate()
	result.clear_polygons()
	result.set_vertices(corners)
	for polygon: PackedInt32Array in others:
		result.add_polygon(polygon)
	for piece: PackedInt32Array in pieces:
		if not space.has_point(_box_around(piece, corners).get_center()):
			result.add_polygon(piece)
	return result


static func _box_around(polygon: PackedInt32Array, corners: PackedVector3Array) -> AABB:
	var box: AABB = AABB(corners[polygon[0]], Vector3.ZERO)
	for corner: int in polygon:
		box = box.expand(corners[corner])
	return box


## The polygon with a corner more on each of its edges that the side crosses.
static func _cross(polygon: PackedInt32Array, side: Plane, corners: PackedVector3Array,
		crossings: Dictionary[Vector2i, int]) -> PackedInt32Array:
	for index: int in polygon.size():
		var edge: Vector2i = _edge_of(polygon, index)
		var from: float = side.distance_to(corners[edge.x])
		var to: float = side.distance_to(corners[edge.y])
		if not crossings.has(edge) and minf(from, to) < -CUT_M and maxf(from, to) > CUT_M:
			crossings[edge] = corners.size()
			corners.append(corners[edge.x].lerp(corners[edge.y], from / (from - to)))
	return _with_corners(polygon, crossings)


static func _with_corners(polygon: PackedInt32Array, crossings: Dictionary[Vector2i, int]) -> PackedInt32Array:
	var result: PackedInt32Array = []
	for index: int in polygon.size():
		result.append(polygon[index])
		var edge: Vector2i = _edge_of(polygon, index)
		if crossings.has(edge):
			result.append(crossings[edge])
	return result


## The edge behind a corner of a polygon. It is the same for both polygons that it lies between.
static func _edge_of(polygon: PackedInt32Array, index: int) -> Vector2i:
	var next: int = polygon[(index + 1) % polygon.size()]
	return Vector2i(mini(polygon[index], next), maxi(polygon[index], next))


## Whether any corner lies beyond the side and not only on it.
static func _is_beyond(polygon: PackedInt32Array, side: Plane, sign_of_half: float, corners: PackedVector3Array) -> bool:
	for corner: int in polygon:
		if sign_of_half * side.distance_to(corners[corner]) > CUT_M:
			return true
	return false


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
