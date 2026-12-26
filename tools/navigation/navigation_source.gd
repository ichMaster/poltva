class_name NavigationSource
extends RefCounted
## What the navigation of one water state is baked from: the solid parts of the level and the
## links as they are at this moment.

## Bodies of this group take no part, for example the boat.
const LEFT_OUT_GROUP: StringName = &"not_in_navigation"
const GROUND_LAYERS: int = 1 | 2
## The zones that feelers live in.
const FEELER_ZONES: Array[int] = [5, 6]
const _PARSED_GROUP: StringName = &"navigation_source_now"

var level: Node3D
var state: WaterSystem.State
## Three corners per triangle, global.
var faces: PackedVector3Array = []
## For queries in the physics space, which know nothing of the group.
var left_out: Array[RID] = []
var links: Array[RouteLink] = []
## Places where somebody can be: the markers of the zones.
var places: PackedVector3Array = []
## The outlines of the zones that feelers live in. Behind them a feeler does not swim.
var feeler_zones: Array[AABB] = []


## Reads the level in the state that the water is in now.
static func read(from_level: Node3D) -> NavigationSource:
	var source: NavigationSource = NavigationSource.new()
	source.level = from_level
	source.state = WaterSystem.get_state()
	source._read_bodies()
	for node: Node in from_level.get_tree().get_nodes_in_group(RouteLink.GROUP):
		if from_level.is_ancestor_of(node):
			source.links.append(node as RouteLink)
	for node: Node in from_level.get_tree().get_nodes_in_group(Zone.GROUP):
		if from_level.is_ancestor_of(node):
			for marker: Node in node.get_node("Markers").get_children():
				source.places.append((marker as Marker3D).global_position)
			if (node as Zone).number in FEELER_ZONES:
				source.feeler_zones.append((node as Zone).get_floor_bounds())
	return source


func get_bounds() -> AABB:
	if faces.is_empty():
		return AABB()
	var bounds: AABB = AABB(faces[0], Vector3.ZERO)
	for corner: Vector3 in faces:
		bounds = bounds.expand(corner)
	return bounds


## Changes with every change of the level that matters for its navigation, and with the
## settings of the baker. Lengths count to the millimetre.
func get_hash(settings: String) -> String:
	var lines: PackedStringArray = []
	for link: RouteLink in links:
		lines.append("%d %s %s %s %s" % [
			link.kind, _millimetres([link.get_from(), link.get_to()]), link.one_way,
			link.is_open_in(state), door_path(link),
		] + (" her" if link.only_player else ""))
	for place: Vector3 in places:
		lines.append("place %s" % _millimetres([place]))
	for zone: AABB in feeler_zones:
		lines.append("feelers %s" % _millimetres([zone.position, zone.end]))
	# The order of the nodes does not matter.
	lines.sort()
	var context: HashingContext = HashingContext.new()
	context.start(HashingContext.HASH_SHA256)
	context.update((settings + "\n" + "\n".join(lines)).to_utf8_buffer())
	if not faces.is_empty():
		context.update(_millimetres(faces).to_byte_array())
	return context.finish().hex_encode()


## Where the game finds a door again that opens later, or nothing for any other link.
func door_path(link: RouteLink) -> String:
	return String(level.get_path_to(link)) if link.kind == RouteLink.Kind.DOOR else ""


func _read_bodies() -> void:
	var bodies: Array[StaticBody3D] = []
	_find_bodies(level, bodies)
	for body: StaticBody3D in bodies:
		body.add_to_group(_PARSED_GROUP)
	var settings: NavigationMesh = NavigationMesh.new()
	settings.geometry_parsed_geometry_type = NavigationMesh.PARSED_GEOMETRY_STATIC_COLLIDERS
	settings.geometry_source_geometry_mode = NavigationMesh.SOURCE_GEOMETRY_GROUPS_EXPLICIT
	settings.geometry_source_group_name = _PARSED_GROUP
	settings.geometry_collision_mask = GROUND_LAYERS
	var parsed: NavigationMeshSourceGeometryData3D = NavigationMeshSourceGeometryData3D.new()
	NavigationServer3D.parse_source_geometry_data(settings, parsed, level)
	for body: StaticBody3D in bodies:
		body.remove_from_group(_PARSED_GROUP)
	var numbers: PackedFloat32Array = parsed.get_vertices()
	var indices: PackedInt32Array = parsed.get_indices()
	# The engine keeps triangles the other way round than it takes them.
	indices.reverse()
	for index: int in indices:
		faces.append(level.global_transform * Vector3(
			numbers[index * 3], numbers[index * 3 + 1], numbers[index * 3 + 2]
		))


func _find_bodies(node: Node, into: Array[StaticBody3D]) -> void:
	var body: StaticBody3D = node as StaticBody3D
	if body != null and body.collision_layer & GROUND_LAYERS != 0:
		if body.is_in_group(LEFT_OUT_GROUP):
			left_out.append(body.get_rid())
		else:
			into.append(body)
	for child: Node in node.get_children(true):
		_find_bodies(child, into)


static func _millimetres(points: PackedVector3Array) -> PackedInt32Array:
	var result: PackedInt32Array = []
	for point: Vector3 in points:
		result.append_array([
			roundi(point.x * 1000.0), roundi(point.y * 1000.0), roundi(point.z * 1000.0),
		])
	return result
