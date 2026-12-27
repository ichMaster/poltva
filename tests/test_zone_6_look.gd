extends GutTest
## What is seen of the sluice hall: the model of tools/blender/zone_6.py over the solid blocks of
## the scene. It must cover them without holes, lie on them, and leave the way free. The machinery
## of the hall has models and tests of its own, and so have the tunnels in the bank. Both are only
## taken into account here where they close what one sees of the hall.

const ZONE: PackedScene = preload("res://level/zones/zone_6_sluice.tscn")
const NEIGHBOURS: Array[PackedScene] = [
	preload("res://level/zones/zone_5_passage.tscn"), preload("res://level/zones/zone_7_walkway.tscn"),
	preload("res://level/stoves.tscn"),
]
## Nodes of the scene that belong to the machinery.
const MACHINERY: Array[String] = [
	"Gates", "Controls", "Rail", "Dam", "BellPull", "Gangway", "OldSluice", "OverflowFar", "Spillway",
	"KeeperDoor", "Works",
]
## Models that stand in openings of the hall, so that one sees no hole there.
const BEHIND_OPENINGS: Array[String] = ["Model/Tunnels"]
## The hut of Ostap is built onto the hall, and the water can take it away. Its pieces are a model of their own.
const HUT: String = "Props/KeeperHut"
## The ramps on which one walks up steps.
const RAMPS: Array[String] = ["StairRamp"]
## Cloth and paper are single sheets that one may see from behind. They close no wall.
const SHEETS: Array[String] = ["sailcloth", "laundry", "coat", "paper", "sluice_works_sacking", "raincoat"]
## Openings nobody walks through, and the roof of the hut: what lies on them lies in nobody's way.
const SILLS: Array[String] = ["CrossWall7", "PlatformWall6", "Roof"]
const GROUND: int = 1
const MAX_TRIANGLES: int = 150_000
const MAX_LAMPS: int = 8
## So far may decoration stand out where people walk, with the unevenness of old masonry.
const DECORATION_M: float = 0.065
## Higher above the ground than this nobody walks into anything.
const OVERHEAD_M: float = 2.2
## Between the edge of the platform and the head of the ladder out of the channel.
const PLATFORM_RAIL_Y: float = 3.6
## The edges of the steps stand so far above the smooth ramp on which people walk.
const STEP_M: float = 0.12
## Below its ceiling of solid blocks at 8 m nothing may hang lower than this over the whole hall.
const LOWEST_CEILING_Y: float = 7.59
const HIGHEST_CEILING_Y: float = 8.06
## The blind arches are the only places where one sees deeper than the solid wall. Those of the near wall and
## of the end wall have been filled with bricks up to so much.
const NICHE_M: float = 0.66
const FILLED_M: float = 0.22
const END_Z: float = -101.5
## The far arch of the overflow is open behind its solid wall. It lies in the wall of the bank, from and to
## along z.
const OVERFLOW_Z: Vector2 = Vector2(-101.5, -98.0)
## So near to the edge of an opening the seen wall and the solid one may differ.
const EDGE_M: float = 0.3
const NEAR_Z: float = -76.5
## West of this are the tunnels in the bank, which are looked at in test_zone_6_tunnels_look.
const BANK_X: float = -10.55
const LANDING_END_Z: float = -64.5

## Every three points are one triangle, in the space of the level. The sheets are left out.
static var _faces: PackedVector3Array = PackedVector3Array()
static var _seen: TriangleMesh

var _zone: Zone


func before_each() -> void:
	_zone = add_child_autofree(ZONE.instantiate())
	await wait_physics_frames(2)
	if _seen != null:
		return
	var closing: Array[MeshInstance3D] = _meshes() + _meshes(HUT)
	for path: String in BEHIND_OPENINGS:
		closing.append_array(_meshes(path))
	for instance: MeshInstance3D in closing:
		for surface: int in instance.mesh.get_surface_count():
			var own: Material = instance.mesh.surface_get_material(surface)
			if own != null and own.resource_name in SHEETS:
				continue
			var arrays: Array = instance.mesh.surface_get_arrays(surface)
			var points: PackedVector3Array = instance.global_transform * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			for index: int in arrays[Mesh.ARRAY_INDEX] as PackedInt32Array:
				_faces.append(points[index])
	_seen = TriangleMesh.new()
	_seen.create_from_faces(_faces)


func after_all() -> void:
	_faces.clear()
	_seen = null


func test_the_blocks_are_solid_and_heard_but_not_seen() -> void:
	var checked: int = 0
	for node: Node in _zone.find_children("*", "StaticBody3D", true, false):
		var block: Block = node as Block
		if block == null or _is_machinery(block):
			continue
		checked += 1
		assert_eq(block.kind, Block.Kind.HIDDEN, "%s is not seen" % block.name)
		assert_ne(block.heard_as, Block.Kind.HIDDEN, "%s says what it is made of" % block.name)
	assert_gt(checked, 40, "blocks of the building")
	for path: String in ["Bunk", "Table"]:
		assert_true(_zone.get_node("Props/Hideout/" + path).is_in_group(&"surface_wood"), "steps on wood: " + path)


func test_every_surface_has_a_material_of_the_library() -> void:
	var slots: Dictionary[String, bool] = {}
	var triangles: int = 0
	for instance: MeshInstance3D in _meshes() + _meshes(HUT):
		for surface: int in instance.mesh.get_surface_count():
			var slot: String = instance.mesh.surface_get_material(surface).resource_name
			var given: Material = instance.get_surface_override_material(surface)
			assert_not_null(given, "%s of %s" % [slot, instance.name])
			if given != null and _zone.get_node(HUT).is_ancestor_of(instance) and given.resource_path.is_empty():
				# What the water carries away has copies, which know that they move.
				var of_library: ShaderMaterial = load("res://materials/%s.tres" % slot) as ShaderMaterial
				assert_eq((given as ShaderMaterial).shader, of_library.shader, "%s of %s" % [slot, instance.name])
			elif given != null:
				assert_eq(given.resource_path, "res://materials/%s.tres" % slot, instance.name)
			slots[slot] = true
			var indices: PackedInt32Array = instance.mesh.surface_get_arrays(surface)[Mesh.ARRAY_INDEX]
			triangles += indices.size() / 3
	assert_between(triangles, 10_000, MAX_TRIANGLES, "triangles")
	assert_lt(slots.size(), 30, "different materials: %s" % [slots.keys()])


## The renderer lights a mesh with eight lamps at most and leaves out the others without a word.
func test_no_part_is_reached_by_more_lamps_than_are_drawn() -> void:
	var lamps: Array[Node] = _zone.find_children("*", "OmniLight3D", true, false)
	for scene: PackedScene in NEIGHBOURS:
		lamps.append_array((add_child_autofree(scene.instantiate()) as Node).find_children("*", "OmniLight3D", true, false))
	assert_gt(lamps.size(), 6, "lamps of the zone and its neighbours")
	for instance: MeshInstance3D in _meshes() + _meshes(HUT):
		var bounds: AABB = instance.global_transform * instance.get_aabb()
		var count: int = 0
		for node: Node in lamps:
			var lamp: OmniLight3D = node as OmniLight3D
			var at: Vector3 = lamp.global_position
			if at.distance_to(at.clamp(bounds.position, bounds.end)) < lamp.omni_range:
				count += 1
		assert_true(count <= MAX_LAMPS, "%s is reached by %d lamps" % [instance.name, count])


## A ray that leaves through a gap, or meets a surface from behind, would show as a hole.
func test_no_holes_seen_from_inside() -> void:
	var eyes: Array[Vector3] = [
		Vector3(0.0, 0.2, -80.0), Vector3(-6.0, 1.9, -87.5), Vector3(-6.5, 1.9, -98.0), Vector3(-8.6, 4.5, -94.7),
		Vector3(6.0, 4.6, -90.0), Vector3(5.0, 4.6, -99.0), Vector3(0.0, 1.5, -97.5), Vector3(-2.5, 0.1, -92.0),
		Vector3(-6.0, 1.9, -91.5), Vector3(5.5, 4.6, -79.0), Vector3(8.4, 4.6, -84.0), Vector3(8.4, 4.6, -98.0),
		Vector3(-9.2, 6.9, -87.0), Vector3(-9.5, 6.9, -92.0), Vector3(-1.0, 4.6, -94.85), Vector3(-6.0, 6.5, -83.0),
		Vector3(4.1, 6.2, -75.0), Vector3(2.6, 7.2, -68.0), Vector3(4.2, 7.2, -71.5),
	]
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 6
	var holes: Array[String] = []
	for eye: Vector3 in eyes:
		for ray: int in 2500:
			_look(eye, Vector3(random.randfn(), random.randfn(), random.randfn()).normalized(), holes)
	# Straight at the blind arches and at the ceiling, close together: their pieces meet there.
	for z: float in _steps(-101.29, -76.7, 0.09):
		for y: float in _steps(3.1, 7.5, 0.11):
			for look: Vector4 in [Vector4(-6.9, y, z, -1.0), Vector4(8.4, y, z, 1.0), Vector4(8.4, y, z, -1.0), Vector4(5.0, y, z, 1.0)]:
				if _solids_around(Vector3(look.x, look.y, look.z)).is_empty():
					_look(Vector3(look.x, look.y, look.z), Vector3.RIGHT * look.w, holes)
		for x: float in _steps(-9.25, 9.25, 0.31):
			if _solids_around(Vector3(x, 7.4, z)).is_empty():
				_look(Vector3(x, 7.4, z), Vector3.UP, holes)
	gut.p("\n".join(holes))
	assert_eq(holes.size(), 0, "\n".join(holes.slice(0, 8)))


## Where one can walk the seen floor lies on the solid one, so that nobody floats or sinks in.
func test_floors_lie_on_the_solid_ones() -> void:
	var wrong: Array[String] = []
	var checked: int = 0
	for spot: Vector4 in [
		Vector4(-9.8, -3.1, 2.2, 0.3), Vector4(3.1, 9.8, 5.0, 3.0), Vector4(-2.9, 2.9, 1.0, -1.45), Vector4(1.9, 4.7, 7.4, 5.6),
		Vector4(-9.8, -8.4, 7.0, 5.3), Vector4(-9.8, -7.7, 4.7, 3.0),
	]:
		var is_landing: bool = spot.w > 5.0
		for x: float in _steps(spot.x, spot.y, 0.17):
			for z: float in _steps(-72.0 if is_landing else -101.23, -64.7 if is_landing else -76.7, 0.17):
				var from: Vector3 = Vector3(x, spot.z, z)
				var solid: Dictionary = _solid_hit(from, from + Vector3.DOWN * 6.0)
				# Furniture, walls and the machinery stand on the floors, and the foot of a wall stands out a little.
				if solid.is_empty() or absf((solid["position"] as Vector3).y - spot.w) > 0.01 \
						or not _solids_around(Vector3(x, spot.w + 0.3, z)).is_empty():
					continue
				checked += 1
				var seen: Dictionary = _seen.intersect_ray(from, Vector3.DOWN)
				var away: float = INF if seen.is_empty() else (seen["position"] as Vector3).y - spot.w
				if (away < -0.035 or away > DECORATION_M) and not _is_at_furniture(from + Vector3.DOWN * (from.y - spot.w - away)):
					wrong.append("%s: %.3f" % [from, away])
	assert_gt(checked, 10_000, "places on the floors")
	assert_eq(wrong.size(), 0, "\n".join(wrong.slice(0, 8)))


func test_steps_lie_on_the_ramp() -> void:
	for z: float in _steps(-76.8, -72.3, 0.05):
		for x: float in [3.4, 4.1, 4.8]:
			var from: Vector3 = Vector3(x, 5.5 if z < -75.9 else 7.4, z)
			var solid: Dictionary = _solid_hit(from, from + Vector3.DOWN * 5.0)
			var seen: Dictionary = _seen.intersect_ray(from, Vector3.DOWN)
			assert_almost_eq((seen["position"] as Vector3).y, (solid["position"] as Vector3).y, STEP_M, "step at %s" % from)


## The ladder out of the channel hangs where her hands and feet are: a rung at every 0.3 m, and both rails as
## far apart as the rungs are wide. At its head the rails rise over the edge as the solid ones do.
func test_the_ladder_out_of_the_channel_hangs_on_its_rungs() -> void:
	var ladder: Rungs = _zone.get_node("Connections/RungsPlatformNear")
	assert_false(ladder.shown, "the model shows it")
	var seen_rungs: int = 0
	for index: int in int(ladder.height / Rungs.STEP_M):
		var hand: Vector3 = Vector3(0.0, 0.5 * Rungs.STEP_M + index * Rungs.STEP_M, 0.0)
		for beside: float in [-0.2, 0.0, 0.2]:
			var from: Vector3 = ladder.to_global(hand + Vector3(beside, -0.004, 1.0))
			var seen: Dictionary = _seen.intersect_ray(from, ladder.get_forward())
			var away: float = INF if seen.is_empty() else ladder.to_local(seen["position"] as Vector3).z
			seen_rungs += int(absf(away - Rungs.RUNG_Z_M) < 0.03)
	assert_eq(seen_rungs, 3 * int(ladder.height / Rungs.STEP_M), "rungs, each at three places")
	for side: float in [-1.0, 1.0]:
		var rail: Block = _zone.get_node("Props/WayUp/RailNear" if side > 0.0 else "Props/WayUp/RailFar")
		var from: Vector3 = Vector3(1.0, PLATFORM_RAIL_Y, rail.global_position.z)
		var seen: Dictionary = _seen.intersect_ray(from, Vector3.RIGHT)
		assert_almost_eq((seen["position"] as Vector3).x, rail.global_position.x - rail.size.x * 0.5, 0.03, "%s is seen" % rail.name)


## Seen from the floor the walls stand where the solid ones do. Only the blind arches are deeper.
func test_walls_stand_where_the_solid_ones_do() -> void:
	var wrong: Array[String] = []
	var checked: int = 0
	for z: float in _steps(-101.0, -77.0, 0.23):
		var is_bank_seen: bool = z < OVERFLOW_Z.x or z > OVERFLOW_Z.y
		for y: float in _steps(0.6, 2.4, 0.3):
			if is_bank_seen:
				checked += _check_wall(Vector3(-4.0, y, z), Vector3.LEFT, 0.0, wrong)
		for y: float in _steps(3.3, 5.0, 0.3):
			checked += _check_wall(Vector3(8.4, y, z), Vector3.RIGHT, NICHE_M if y > 3.9 else 0.0, wrong)
			checked += _check_wall(Vector3(8.4, y, z), Vector3.LEFT, 0.0, wrong)
			checked += _check_wall(Vector3(5.0, y, z), Vector3.RIGHT, 0.0, wrong)
			if is_bank_seen:
				checked += _check_wall(Vector3(-6.0, y, z), Vector3.LEFT, 0.0, wrong)
		for y: float in _steps(-1.3, 0.0, 0.3):
			checked += _check_wall(Vector3(-1.5, y, z), Vector3.LEFT, 0.5, wrong)
			checked += _check_wall(Vector3(1.5, y, z), Vector3.RIGHT, 0.5, wrong)
	for x: float in _steps(-9.8, 9.8, 0.23):
		# Both faces of the wall on arches, the near wall, the far wall and the wall across the platform.
		for from_z: float in [-91.0, -87.0, -81.0, -99.0]:
			for y: float in _steps(0.6, 6.9, 0.3):
				checked += _check_wall(Vector3(x, y, from_z), Vector3.BACK, 0.0, wrong)
				checked += _check_wall(Vector3(x, y, from_z), Vector3.FORWARD, 0.0, wrong)
	assert_gt(checked, 5000, "places on the walls")
	assert_eq(wrong.size(), 0, "\n".join(wrong.slice(0, 8)))


## Decoration stands out by a few centimetres at most, or hangs over people's heads, or lies on
## furniture. Everything is measured at the points of the model.
func test_nothing_stands_in_the_way() -> void:
	var done: Dictionary[Vector3i, bool] = {}
	var wrong: Array[String] = []
	var free: int = 0
	for instance: MeshInstance3D in _meshes() + _meshes(HUT):
		for surface: int in instance.mesh.get_surface_count():
			var points: PackedVector3Array = instance.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX]
			for point: Vector3 in points:
				var at: Vector3 = instance.global_transform * point
				var cell: Vector3i = Vector3i((at / 0.04).round())
				if done.has(cell):
					continue
				done[cell] = true
				if at.z > LANDING_END_Z or at.x < BANK_X or at.y > LOWEST_CEILING_Y or not _solids_around(at).is_empty():
					continue
				free += 1
				var ground: Dictionary = _solid_hit(at, at + Vector3.DOWN * 12.0)
				# Outside of the solid blocks there is no ground, and nobody.
				if ground.is_empty() or at.y - (ground["position"] as Vector3).y > OVERHEAD_M:
					continue
				var below: Node = ground["collider"]
				var is_step: bool = below.name in RAMPS and at.y - (ground["position"] as Vector3).y < STEP_M
				if is_step or below.name in SILLS or _is_furniture(below) or _is_at_furniture(at) or _hangs_over_furniture(at) \
						or _is_ladder(at):
					continue
				wrong.append("%s %s at %s" % [instance.name, instance.mesh.surface_get_material(surface).resource_name, at])
	assert_gt(free, 1000, "points away from the blocks")
	assert_eq(wrong.size(), 0, "\n".join(wrong.slice(0, 12)))


func test_the_ceiling_stays_above_everything() -> void:
	var wrong: Array[String] = []
	for x: float in _steps(-9.95, 9.95, 0.17):
		for z: float in _steps(-101.3, -76.6, 0.13):
			var from: Vector3 = Vector3(x, 7.55, z)
			# Walls and piers go up to the ceiling.
			if not _solids_around(from).is_empty():
				continue
			var hit: Dictionary = _seen.intersect_ray(from, Vector3.UP)
			if hit.is_empty():
				wrong.append("%s: nothing" % from)
				continue
			var y: float = (hit["position"] as Vector3).y
			if y < LOWEST_CEILING_Y or y > HIGHEST_CEILING_Y:
				wrong.append("%s: %.2f" % [from, y])
	assert_eq(wrong.size(), 0, "\n".join(wrong.slice(0, 8)))


## A surge reaches 2.5 m. What would not outlast it, his books and the map, lies higher.
func test_the_papers_of_the_keeper_stay_dry() -> void:
	var flood: float = WaterSystem.level_of(WaterSystem.State.SURGE)
	var dry: int = 0
	for instance: MeshInstance3D in _meshes() + _meshes(HUT):
		for surface: int in instance.mesh.get_surface_count():
			if instance.mesh.surface_get_material(surface).resource_name != "paper":
				continue
			for point: Vector3 in instance.mesh.surface_get_arrays(surface)[Mesh.ARRAY_VERTEX] as PackedVector3Array:
				if (instance.global_transform * point).y > flood + 0.3:
					dry += 1
	assert_gt(dry, 100, "books and the map above the flood")


# --- Measuring ---

## The model without the machinery. Of the hut only what is there before it breaks.
func _meshes(below: String = "Model/Building") -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	if _zone.get_node(below) is MeshInstance3D:
		result.append(_zone.get_node(below) as MeshInstance3D)
	for node: Node in _zone.get_node(below).find_children("*", "MeshInstance3D", true, false):
		if (node as MeshInstance3D).is_visible_in_tree():
			result.append(node as MeshInstance3D)
	return result


func _is_machinery(node: Node) -> bool:
	var path: String = str(_zone.get_path_to(node))
	return MACHINERY.any(func(word: String) -> bool: return path.begins_with("Props/" + word))


## Things lie on the furniture, and nobody walks over it or over the gates.
func _is_furniture(node: Node) -> bool:
	var path: String = str(_zone.get_path_to(node))
	return path.begins_with("Props/") and not path.begins_with(HUT) and node.name != "PoolKerb"


## The ladder of iron before the wall of the platform. She climbs there and does not walk through it. It is
## no deeper than the rungs in other walls.
func _is_ladder(at: Vector3) -> bool:
	var ladder: Rungs = _zone.get_node("Connections/RungsPlatformNear")
	var place: Vector3 = ladder.to_local(at)
	return absf(place.x) < ladder.width * 0.5 + 0.13 and place.y > -0.1 and place.y < ladder.height + 0.1 \
			and place.z > 0.0 and place.z < Rungs.RUNG_Z_M + 0.03


## Bedding and pots are higher than their solid block and may hang over its edge a little.
func _is_at_furniture(at: Vector3) -> bool:
	return _solids_around(at + Vector3.DOWN * STEP_M).any(_is_furniture)


## The bunk stands a hand's breadth away from the wall on which the keeper has hung his things.
func _hangs_over_furniture(at: Vector3) -> bool:
	for turn: int in 8:
		var from: Vector3 = at + Vector3.RIGHT.rotated(Vector3.UP, turn * PI / 4.0) * 0.12
		var ground: Dictionary = _solid_hit(from, from + Vector3.DOWN * 2.0)
		if not ground.is_empty() and _is_furniture(ground["collider"] as Node):
			return true
	return false


## The solid bodies that decoration at this place may belong to.
func _solids_around(at: Vector3, reach: float = DECORATION_M) -> Array[Node]:
	var ball: SphereShape3D = SphereShape3D.new()
	ball.radius = reach
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = ball
	query.collision_mask = GROUND
	query.transform.origin = at
	var result: Array[Node] = []
	for hit: Dictionary in _zone.get_world_3d().direct_space_state.intersect_shape(query, 4):
		result.append(hit["collider"] as Node)
	return result


func _solid_hit(from: Vector3, to: Vector3) -> Dictionary:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, GROUND)
	return _zone.get_world_3d().direct_space_state.intersect_ray(query)


func _is_solid(place: Vector3) -> bool:
	var query: PhysicsPointQueryParameters3D = PhysicsPointQueryParameters3D.new()
	query.position = place
	query.collision_mask = GROUND
	return not _zone.get_world_3d().direct_space_state.intersect_point(query, 1).is_empty()


func _steps(from: float, to: float, step: float) -> Array[float]:
	var result: Array[float] = []
	for index: int in floori((to - from) / step) + 1:
		result.append(from + index * step)
	return result


## Adds a line if the seen wall is more than 5 cm away from the solid one, or up to `deeper`. Returns 1 if
## there was a wall to look at. An opening is square in the solid wall and an arch in the seen one, so beside
## the edges of the openings nothing is compared.
func _check_wall(from: Vector3, direction: Vector3, deeper: float, wrong: Array[String]) -> int:
	if _is_solid(from):
		return 0
	var solid: Dictionary = _solid_hit(from, from + direction * 14.0)
	if solid.is_empty() or absf((solid["normal"] as Vector3).dot(direction)) < 0.99:
		return 0
	if _is_ladder((solid["position"] as Vector3) - direction * 0.05):
		return 0
	# The walls of boards and the posts of the hut are looked at in test_keeper_hut.gd.
	if _is_furniture(solid["collider"] as Node) or _zone.get_node(HUT).is_ancestor_of(solid["collider"] as Node):
		return 0
	var at: Vector3 = solid["position"]
	if at.x > 9.9 and at.y > 3.9:
		deeper = NICHE_M
	elif at.z > NEAR_Z - 0.1 or at.z < END_Z + 0.1:
		deeper = FILLED_M
	var side: Vector3 = direction.cross(Vector3.UP)
	for step: Vector3 in [side, -side, Vector3.UP, Vector3.DOWN, side + Vector3.UP, Vector3.UP - side] as Array[Vector3]:
		if not _is_solid(at + direction * 0.05 + step * EDGE_M):
			return 0
	var seen: Dictionary = _seen.intersect_ray(from, direction)
	if not seen.is_empty():
		# The ray may also pass an opening in front of that wall, near to its edge.
		if from.distance_to(seen["position"] as Vector3) < from.distance_to(at) - EDGE_M and not _solids_around(seen["position"] as Vector3, EDGE_M).is_empty():
			return 0
		# Pipes, chains and lanterns hang in front of the walls, above everybody's head.
		var hangs: Dictionary = _solid_hit(seen["position"] as Vector3, (seen["position"] as Vector3) + Vector3.DOWN * OVERHEAD_M)
		if hangs.is_empty() and _solids_around(seen["position"] as Vector3).is_empty():
			return 0
		var before: Vector3 = (seen["position"] as Vector3) - direction * 0.02
		var below: Dictionary = _solid_hit(before, before + Vector3.DOWN * 9.0)
		if not below.is_empty() and _is_furniture(below["collider"] as Node):
			return 0
	var away: float = INF if seen.is_empty() else from.distance_to(seen["position"] as Vector3) - from.distance_to(at)
	if away < -DECORATION_M - 0.02 or away > 0.035 + deeper:
		wrong.append("%s %s: %.3f" % [from, direction, away])
	return 1


## Adds a line if a ray meets nothing, or a surface from behind, before it leaves toward zone 5
## or zone 7.
func _look(eye: Vector3, direction: Vector3, holes: Array[String]) -> void:
	var hit: Dictionary = _seen.intersect_ray(eye, direction)
	if not hit.is_empty() and not _is_back(eye, direction):
		return
	var reach: float = INF if hit.is_empty() else eye.distance_to(hit["position"] as Vector3)
	if direction.z > 0.0:
		var passage: Vector3 = eye + direction * (NEAR_Z + 0.1 - eye.z) / direction.z
		if eye.z < NEAR_Z and passage.distance_to(eye) < reach and absf(passage.x) < 1.6 and passage.y < 1.7:
			return
		var landing: Vector3 = eye + direction * (LANDING_END_Z - 0.05 - eye.z) / direction.z
		if landing.distance_to(eye) < reach and landing.x > 1.6 and landing.x < 3.8 and landing.y > 5.5:
			return
	# A line that only touches an edge is no gap: nobody sees one of a millimetre.
	if not hit.is_empty() and not _is_back(eye + Vector3(0.0013, 0.0017, 0.0011), direction):
		return
	# Inside of a pipe or a stone one sees only backs, and no eye is there.
	if not hit.is_empty() and (_is_back(eye, -direction) or _is_back(eye, Vector3.UP) and _is_back(eye, Vector3.DOWN)):
		return
	holes.append("%s towards %s: %s" % [eye, direction, "nothing" if hit.is_empty() else "back at %s" % hit["position"]])


func _is_back(eye: Vector3, direction: Vector3) -> bool:
	var hit: Dictionary = _seen.intersect_ray(eye, direction)
	if hit.is_empty():
		return false
	var first: int = int(hit["face_index"]) * 3
	return not Plane(_faces[first], _faces[first + 1], _faces[first + 2]).is_point_over(eye)
