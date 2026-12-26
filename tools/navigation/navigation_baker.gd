class_name NavigationBaker
extends RefCounted
## Bakes the navigation of a level that is in the scene tree, one water state after another.
## Two runs over the same level give the same data. The level has to be as it was loaded:
## a door that somebody has opened in it counts as a change.

const BALANCE: Balance = preload("res://data/balance.tres")

## The cells of the navigation map in project.godot.
const CELL_M: float = 0.1
## Heights are baked finer than the map stores them, so that a step of the full height counts.
const BAKED_CELL_HEIGHT_M: float = 0.05
## Air above the water that a swimmer needs. The player gets through with 0.22 m, bending
## down a little, and is stopped at 0.17 m.
const SWIM_AIR_M: float = 0.25
## Physics frames that moving parts of the level get after the water was put to a level.
const SETTLE_FRAMES: int = 5

## Between floor and water: how far apart both ends of a link may be, how far above the water
## a floor may be from which one gets in, and how close together two links may be.
const SHORE_REACH_M: float = 1.0
const SHORE_DROP_M: float = 1.0
const SHORE_SPACING_M: float = 2.0
## The width that has to be free along such a link.
const SHORE_WIDTH_M: float = 0.4

## The body of a feeler, and the space that is kept free above its mesh. Where the mesh is not
## level, the engine lays it up to half of this higher or lower than wanted.
const FEELER_RADIUS_M: float = 0.3
const FEELER_AIR_M: float = 0.1
## How far below the surface a ceiling may force a feeler. It goes under one only where a person
## could stand below, so not into a hole that one crawls through.
const FEELER_DIVE_M: float = 1.0
## How steeply its mesh comes up again beside the ceiling: metres up per metre along x or z.
const FEELER_RISE: float = 0.5

## How far the ends of a RouteLink and the markers of the zones may lie from the mesh.
const END_REACH_M: float = 0.6
const END_REACH_UP_M: float = 0.4
## A part of the mesh that nobody can reach is named in the report from this size on.
const REPORTED_AREA_M2: float = 2.0

## What happened in the last bake, for the person who runs it.
var report: PackedStringArray = []

var _level: Node3D
var _source: NavigationSource
var _water_y: float


func _init(level: Node3D) -> void:
	_level = level


## Reads the level in a water state. The water stays there.
func read(state: WaterSystem.State) -> NavigationSource:
	WaterSystem.set_state_immediately(state)
	for frame: int in SETTLE_FRAMES:
		await _level.get_tree().physics_frame
	return NavigationSource.read(_level)


## If the data was baked from the level as it is now. The water stays in the state of the data.
func is_up_to_date(data: NavigationData) -> bool:
	return data.source_hash == (await read(data.state)).get_hash(get_settings())


func bake(state: WaterSystem.State) -> NavigationData:
	var started: int = Time.get_ticks_msec()
	report.clear()
	_source = await read(state)
	_water_y = WaterSystem.get_height()
	var data: NavigationData = NavigationData.new()
	data.state = state
	data.source_hash = _source.get_hash(get_settings())

	var bounds: AABB = _get_grid_bounds()
	var floors: NavigationMesh = _bake_floors(bounds)
	var area: SwimArea = SwimArea.new(
		_source, bounds, _water_y, CELL_M, BALANCE.body_radius_m, BALANCE.swim_from_m, SWIM_AIR_M
	)
	var surface: NavigationMesh = _bake_surface(bounds, area)
	var walk: NavigationPieces = NavigationPieces.new(floors)
	var swim: NavigationPieces = NavigationPieces.new(surface)
	var links: Array[Link] = _link_routes(walk, swim)
	links.append_array(_link_shores(area.get_edge(), walk, swim))
	_leave_out_unreachable(data, links, walk, swim)
	walk.release()
	swim.release()
	data.deep = _leave_out_unmet(_bake_deep(bounds), data, bounds.position.y)

	report.insert(0, "%s: %d polygons to walk, %d to swim, %d for feelers, %d links, %.1f s" % [
		String(WaterSystem.State.keys()[state]).to_lower(), data.walk.get_polygon_count(),
		data.swim.get_polygon_count(), data.deep.get_polygon_count(), data.link_from.size(),
		(Time.get_ticks_msec() - started) / 1000.0,
	])
	return data


## Everything besides the level that the result depends on.
static func get_settings() -> String:
	return str([
		"version 2", CELL_M, BAKED_CELL_HEIGHT_M, BALANCE.body_radius_m, BALANCE.steepest_slope_deg, SWIM_AIR_M,
		SHORE_REACH_M, SHORE_DROP_M, SHORE_SPACING_M, SHORE_WIDTH_M, END_REACH_M, END_REACH_UP_M,
		BALANCE.stand_height_m, BALANCE.step_height_m, BALANCE.climb_out_m, BALANCE.swim_from_m,
		BALANCE.water_level_drought_m, BALANCE.water_level_working_m, BALANCE.water_level_surge_m,
		FEELER_RADIUS_M, FEELER_AIR_M, FEELER_DIVE_M, FEELER_RISE, BALANCE.feeler_depth_m,
	])


class Link:
	var from: Vector3
	var to: Vector3
	var from_swim: bool
	var to_swim: bool
	var layers: int
	var one_way: bool
	var door: String


## The space of the level on a grid of cells. The grid is shifted by half a cell, so that no
## corner of a polygon lies on a border between two cells of the navigation map.
func _get_grid_bounds() -> AABB:
	var bounds: AABB = _source.get_bounds().grow(CELL_M * 4.0)
	var shift: Vector3 = Vector3(0.5, 0.0, 0.5) * CELL_M
	var from: Vector3 = (bounds.position / CELL_M).floor() * CELL_M + shift
	var to: Vector3 = (bounds.end / CELL_M).ceil() * CELL_M + shift
	return AABB(from, to - from)


func _new_mesh(bounds: AABB) -> NavigationMesh:
	var mesh: NavigationMesh = NavigationMesh.new()
	mesh.cell_size = CELL_M
	mesh.cell_height = BAKED_CELL_HEIGHT_M
	mesh.agent_height = BALANCE.stand_height_m
	mesh.agent_max_climb = BALANCE.step_height_m
	mesh.agent_max_slope = BALANCE.steepest_slope_deg
	mesh.filter_walkable_low_height_spans = true
	mesh.edge_max_error = 1.0
	mesh.filter_baking_aabb = bounds
	return mesh


func _bake_faces(mesh: NavigationMesh, faces: PackedVector3Array) -> void:
	if not faces.is_empty():
		var geometry: NavigationMeshSourceGeometryData3D = NavigationMeshSourceGeometryData3D.new()
		geometry.add_faces(faces, Transform3D.IDENTITY)
		NavigationServer3D.bake_from_source_geometry_data(mesh, geometry)
	mesh.cell_height = CELL_M


## Floors that are deeper under the water than one can wade lie below the baked space.
func _bake_floors(bounds: AABB) -> NavigationMesh:
	var bottom: float = _water_y - BALANCE.swim_from_m
	var space: AABB = bounds
	if bottom > bounds.position.y:
		space.position.y = bottom
		space.end.y = maxf(bounds.end.y, bottom) + BALANCE.stand_height_m
	var mesh: NavigationMesh = _new_mesh(space)
	mesh.agent_radius = BALANCE.body_radius_m
	_bake_faces(mesh, _source.faces)
	# The engine puts the mesh one cell above the cell that holds the floor.
	var vertices: PackedVector3Array = mesh.get_vertices()
	for index: int in vertices.size():
		vertices[index].y -= BAKED_CELL_HEIGHT_M
	mesh.set_vertices(vertices)
	return mesh


func _bake_surface(bounds: AABB, area: SwimArea) -> NavigationMesh:
	var mesh: NavigationMesh = _new_mesh(AABB(
		Vector3(bounds.position.x, _water_y - 1.0, bounds.position.z),
		Vector3(bounds.size.x, 4.0, bounds.size.z)
	))
	# The cells of the area already keep the radius of the swimmer free.
	mesh.agent_radius = 0.0
	_bake_faces(mesh, area.get_faces())
	var vertices: PackedVector3Array = mesh.get_vertices()
	for index: int in vertices.size():
		vertices[index].y = _water_y
	mesh.set_vertices(vertices)
	return mesh


func _bake_deep(bounds: AABB) -> NavigationMesh:
	var mesh: NavigationMesh = _new_mesh(AABB(
		Vector3(bounds.position.x, _water_y - FEELER_DIVE_M - 1.0, bounds.position.z),
		Vector3(bounds.size.x, FEELER_DIVE_M + 4.0, bounds.size.z)
	))
	# The cells of the area already keep the radius of the feeler free.
	mesh.agent_radius = 0.0
	if _source.feeler_zones.is_empty():
		return mesh
	var area: DeepArea = DeepArea.new(_source, bounds, _water_y, CELL_M)
	_bake_faces(mesh, area.get_faces())
	var vertices: PackedVector3Array = mesh.get_vertices()
	for index: int in vertices.size():
		vertices[index].y = area.get_height_near(vertices[index])
	mesh.set_vertices(vertices)
	return mesh


## The mesh for feelers without the pieces where nobody ever meets one, because no way of the
## other meshes leads there: the water behind the gates.
func _leave_out_unmet(deep: NavigationMesh, data: NavigationData, bottom_y: float) -> NavigationMesh:
	var pieces: NavigationPieces = NavigationPieces.new(deep)
	var walk: NavigationPieces = NavigationPieces.new(data.walk)
	var swim: NavigationPieces = NavigationPieces.new(data.swim)
	var met: Array[bool] = []
	for index: int in pieces.count():
		met.append(false)
		for place: Vector3 in pieces.get_middles(index):
			if _find_end(_floor_below(place, bottom_y), walk, swim) != NavigationPieces.NOWHERE:
				met[index] = true
				break
		if not met[index] and pieces.get_area(index) >= REPORTED_AREA_M2:
			report.append("  no way leads to %.0f m² of water for feelers near %s" % [
				pieces.get_area(index), pieces.get_place(index).snappedf(0.1),
			])
	var settings: NavigationMesh = _new_mesh(AABB())
	settings.cell_height = CELL_M
	settings.agent_radius = FEELER_RADIUS_M
	var result: NavigationMesh = pieces.join(met, settings)
	for used: NavigationPieces in [pieces, walk, swim]:
		used.release()
	return result


func _floor_below(place: Vector3, bottom_y: float) -> Vector3:
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		place, Vector3(place.x, bottom_y, place.z), NavigationSource.GROUND_LAYERS, _source.left_out
	)
	var hit: Dictionary = _level.get_world_3d().direct_space_state.intersect_ray(ray)
	return hit["position"] if not hit.is_empty() else place


## The links for rungs, holes, doors and drops.
func _link_routes(walk: NavigationPieces, swim: NavigationPieces) -> Array[Link]:
	var links: Array[Link] = []
	var closed: PackedStringArray = []
	var under_water: PackedStringArray = []
	for route: RouteLink in _source.links:
		if not route.is_open_in(_source.state):
			closed.append(_name_of(route))
			continue
		var link: Link = Link.new()
		link.from_swim = _is_deep(route.get_from())
		link.to_swim = _is_deep(route.get_to())
		if link.from_swim and link.to_swim:
			# Nobody dives: there is no way through under water, and above it one swims.
			under_water.append(_name_of(route))
			continue
		link.from = _find_end(route.get_from(), walk, swim)
		link.to = _find_end(route.get_to(), walk, swim)
		if _is_same_shore(route, link):
			under_water.append(_name_of(route))
			continue
		if link.from == NavigationPieces.NOWHERE or link.to == NavigationPieces.NOWHERE:
			report.append("  left out: %s has no floor or free water at its %s, near %s" % [
				_name_of(route), "start" if link.from == NavigationPieces.NOWHERE else "end",
				route.get_from() if link.from == NavigationPieces.NOWHERE else route.get_to(),
			])
			continue
		link.layers = LevelNavigation.HER if route.only_player else LevelNavigation.CLIMB
		link.one_way = route.one_way
		link.door = _source.door_path(route)
		links.append(link)
	if not closed.is_empty():
		report.append("  closed by closed_in: %s" % ", ".join(closed))
	if not under_water.is_empty():
		report.append("  under water at both ends: %s" % ", ".join(under_water))
	return links


func _is_deep(place: Vector3) -> bool:
	return place.y < _water_y - BALANCE.swim_from_m - SwimArea.HAIR_M


## Rungs whose top is under water too, only less deep: the links along the shore lead there.
func _is_same_shore(route: RouteLink, link: Link) -> bool:
	if route.kind != RouteLink.Kind.CLIMB and route.kind != RouteLink.Kind.DROP:
		return false
	return (link.from_swim and route.get_to().y <= _water_y) or (
		link.to_swim and route.get_from().y <= _water_y
	)


func _find_end(place: Vector3, walk: NavigationPieces, swim: NavigationPieces) -> Vector3:
	if _is_deep(place):
		return swim.find(Vector3(place.x, _water_y, place.z), END_REACH_M, END_REACH_UP_M)
	return walk.find(place, END_REACH_M, END_REACH_UP_M)


## The links between floors and deep water, side by side along the edges.
func _link_shores(
	edge: PackedVector3Array, walk: NavigationPieces, swim: NavigationPieces
) -> Array[Link]:
	var candidates: Array[Link] = []
	for cell: Vector3 in edge:
		var in_water: Vector3 = swim.find(cell, CELL_M * 2.0, CELL_M)
		if in_water == NavigationPieces.NOWHERE:
			continue
		# The nearest floor above the water, at it, and as deep as one can wade.
		var found: Array[Vector3] = []
		for up: float in [SHORE_DROP_M, BALANCE.climb_out_m * 0.5, -BALANCE.swim_from_m]:
			var on_floor: Vector3 = walk.find(
				in_water + Vector3.UP * up, SHORE_REACH_M, SHORE_DROP_M + BALANCE.swim_from_m
			)
			if on_floor != NavigationPieces.NOWHERE and not on_floor in found:
				found.append(on_floor)
				var link: Link = Link.new()
				link.from = on_floor
				link.to = in_water
				link.to_swim = true
				link.layers = LevelNavigation.SWIM
				candidates.append(link)
	# The shortest first: they lead straight over the edge.
	candidates.sort_custom(func(one: Link, other: Link) -> bool:
		var by: Vector3 = Vector3(_length_of(one), one.to.z, one.to.x)
		var than: Vector3 = Vector3(_length_of(other), other.to.z, other.to.x)
		return by < than if by != than else one.from < other.from
	)
	var links: Array[Link] = []
	var pieces: Array[Vector2i] = []
	for link: Link in candidates:
		var piece: Vector2i = Vector2i(walk.piece_at(link.from), swim.piece_at(link.to))
		var has_one_near: bool = false
		for index: int in links.size():
			if pieces[index] == piece and links[index].to.distance_to(link.to) < SHORE_SPACING_M:
				has_one_near = true
				break
		if not has_one_near and _is_open_shore(link):
			links.append(link)
			pieces.append(piece)
	return links


## In steps of half a cell, so that rounding does not decide the order.
static func _length_of(link: Link) -> float:
	return snappedf(Vector2(link.from.x - link.to.x, link.from.z - link.to.z).length(), CELL_M * 0.5)


## If one can get from the floor into the water here. Says in "one_way" if one cannot get out.
func _is_open_shore(link: Link) -> bool:
	var level_way: Vector3 = (link.to - link.from).slide(Vector3.UP)
	if level_way.length() < CELL_M:
		# The floor lies above the water, as a deck does.
		return false
	var space: PhysicsDirectSpaceState3D = _level.get_world_3d().direct_space_state
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		link.from + Vector3.UP * 0.2, link.from + Vector3.DOWN * 0.3,
		NavigationSource.GROUND_LAYERS, _source.left_out
	)
	var hit: Dictionary = space.intersect_ray(ray)
	if hit.is_empty():
		return false
	var floor_y: float = (hit["position"] as Vector3).y
	if floor_y > _water_y + SHORE_DROP_M:
		return false
	var highest_edge: float = _water_y + BALANCE.climb_out_m
	link.one_way = floor_y > highest_edge
	var from_y: float = floor_y + BALANCE.step_height_m
	if not link.one_way:
		from_y = minf(from_y, highest_edge)
	from_y += SwimArea.HAIR_M
	var to_y: float = maxf(floor_y + BALANCE.stand_height_m, _water_y + SWIM_AIR_M) - 0.1
	# Free from the floor to above the water, and from there down to the water.
	var middle: Vector3 = (link.from + link.to) * 0.5
	middle.y = (from_y + to_y) * 0.5
	var size: Vector3 = Vector3(SHORE_WIDTH_M, to_y - from_y, level_way.length())
	if not _is_empty(space, size, Transform3D(Basis.looking_at(level_way), middle)):
		return false
	var down: Vector3 = Vector3(SHORE_WIDTH_M, to_y - _water_y, SHORE_WIDTH_M)
	return _is_empty(
		space, down, Transform3D(Basis.IDENTITY, link.to + Vector3.UP * (down.y * 0.5 + SwimArea.HAIR_M))
	)


func _is_empty(space: PhysicsDirectSpaceState3D, size: Vector3, at: Transform3D) -> bool:
	var box: BoxShape3D = BoxShape3D.new()
	box.size = size
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = box
	query.transform = at
	query.collision_mask = NavigationSource.GROUND_LAYERS
	query.exclude = _source.left_out
	return space.intersect_shape(query, 1).is_empty()


## Writes the meshes and links into the data, without the pieces that no way joins to a place
## of a zone: the tops of walls and ceilings, and hollow spaces inside of them.
func _leave_out_unreachable(
	data: NavigationData, links: Array[Link], walk: NavigationPieces, swim: NavigationPieces
) -> void:
	# The pieces to walk on come first, then those to swim in.
	var reached: Array[bool] = []
	reached.resize(walk.count() + swim.count())
	reached.fill(_source.places.is_empty())
	var ends: Array[Vector2i] = []
	for link: Link in links:
		ends.append(Vector2i(
			swim.piece_at(link.from) + walk.count() if link.from_swim else walk.piece_at(link.from),
			swim.piece_at(link.to) + walk.count() if link.to_swim else walk.piece_at(link.to)
		))
	for place: Vector3 in _source.places:
		var found: Vector3 = _find_end(place, walk, swim)
		if found != NavigationPieces.NOWHERE:
			reached[swim.piece_at(found) + walk.count() if _is_deep(place) else walk.piece_at(found)] = true
	var grows: bool = true
	while grows:
		grows = false
		for end: Vector2i in ends:
			if reached[end.x] != reached[end.y]:
				reached[end.x] = true
				reached[end.y] = true
				grows = true
	var settings: NavigationMesh = _new_mesh(AABB())
	settings.cell_height = CELL_M
	settings.agent_radius = BALANCE.body_radius_m
	data.walk = walk.join(reached.slice(0, walk.count()), settings)
	data.swim = swim.join(reached.slice(walk.count()), settings)
	for index: int in links.size():
		var link: Link = links[index]
		if reached[ends[index].x]:
			data.add_link(link.from, link.to, link.layers, link.one_way, link.door)
	for index: int in reached.size():
		var pieces: NavigationPieces = walk if index < walk.count() else swim
		var own_index: int = index if index < walk.count() else index - walk.count()
		if not reached[index] and pieces.get_area(own_index) >= REPORTED_AREA_M2:
			report.append("  no way leads to %.0f m² %s near %s" % [
				pieces.get_area(own_index), "of floor" if pieces == walk else "of water",
				pieces.get_place(own_index).snappedf(0.1),
			])


## The path in the level. The link of rungs has no name of its own.
func _name_of(route: RouteLink) -> String:
	var node: Node = route.get_parent() if route.get_parent() is Rungs else route
	return String(_level.get_path_to(node))
