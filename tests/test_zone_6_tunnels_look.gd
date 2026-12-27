extends GutTest
## What is seen of the old waterworks beside the sluice hall and of the tower at their end: the models of
## tools/blender/zone_6_tunnels.py and zone_6_tower.py over the solid blocks of the scene. They must cover them
## without holes, lie on them, leave the way free, and show the cable of the bell from the hall to the last
## keeper. The hall itself is checked in test_zone_6_look.gd, the sluice in test_old_sluice_look.gd, and the
## tunnel behind the tower in test_way_back.gd.

const ZONE: PackedScene = preload("res://level/zones/zone_6_sluice.tscn")
## Its ramp from the tank room is a block of the long tunnel.
const WAY_BACK: PackedScene = preload("res://level/way_back.tscn")
const NEIGHBOURS: Array[PackedScene] = [
	preload("res://level/zones/zone_5_passage.tscn"), preload("res://level/zones/zone_7_walkway.tscn"),
	preload("res://level/stoves.tscn"),
]
## Cloth is a single sheet that one may see from behind. It closes no wall.
const SHEETS: Array[String] = ["laundry"]
const GROUND: int = 1
const MAX_TRIANGLES: Dictionary[String, int] = {"Tunnels": 65_000, "Tower": 7_000}
const MAX_MATERIALS: int = 16
const MAX_LAMPS: int = 8
const LONGEST_MESH_M: float = 9.2
## So far may decoration stand out where people walk, with the unevenness of old masonry.
const DECORATION_M: float = 0.065
## Higher above the ground than this nobody walks into anything.
const OVERHEAD_M: float = 2.2
## The edges of the steps stand so far above the smooth ramp on which people walk.
const STEP_M: float = 0.12
## A player who crouches needs so much room.
const CROUCHED_M: float = 0.95
## The wall between these rooms and the hall begins here. Its reveals belong to the hall.
const HALL_X: float = -10.5
## The openings to the hall, in the plane of HALL_X: z and y of one corner, and the size.
const TO_THE_HALL: Array[Rect2] = [
	Rect2(-78.5, 0.3, 1.2, 2.6), Rect2(-87.2, 5.3, 1.2, 2.1), Rect2(-93.4, 5.3, 1.2, 2.1), Rect2(-95.3, 3.0, 0.9, 1.9),
]
## The openings to what is in other models: the sluice, and the long tunnel behind the balcony and behind the ramp
## from the tank room.
const TO_OTHER_MODELS: Array[AABB] = [
	AABB(Vector3(-25.93, -2.01, -101.02), Vector3(4.06, 4.35, 0.04)), AABB(Vector3(-25.0, 6.19, -88.72), Vector3(2.2, 2.31, 0.04)),
	AABB(Vector3(-20.92, 5.3, -79.6), Vector3(0.04, 2.95, 1.2)),
]
## The drain through which one crawls. Its arch fills the upper corners of the solid opening, higher
## than anybody's head is there.
const DRAIN: AABB = AABB(Vector3(-21.45, 1.05, -81.0), Vector3(1.9, 0.5, 1.2))
## The window between the valve gallery and the machine chamber. The corners of its arch are lower than a
## head, but one does not walk through it.
const WINDOW: AABB = AABB(Vector3(-17.45, 4.4, -84.25), Vector3(1.5, 0.35, 0.7))
## The arches of the way from the tank room to the long tunnel, and those of the balcony. They are lower
## than OVERHEAD_M only so close to a wall that nobody has the head there.
const ARCHES: Array[AABB] = [
	AABB(Vector3(-20.05, 7.3, -79.65), Vector3(0.5, 0.25, 1.3)), AABB(Vector3(-20.95, 7.7, -79.65), Vector3(0.95, 0.6, 1.3)),
	AABB(Vector3(-25.05, 8.0, -89.1), Vector3(2.3, 0.6, 0.45)), AABB(Vector3(-26.4, 8.3, -93.05), Vector3(5.0, 0.2, 0.6)),
]
const HEAD_M: float = 1.8
## The posts of the railing of the balcony stand between its two solid bars.
const RAILING: AABB = AABB(Vector3(-26.4, 6.2, -93.0), Vector3(5.0, 1.1, 0.2))
## The mouths of the drains of the feelers: the only places where one sees deeper than the solid wall,
## beside the niche of the lamp.
const MOUTHS: Array[String] = ["DrainWestNear", "DrainWestFar", "DrainEast"]
const MOUTH_M: float = 0.45
const NICHE: AABB = AABB(Vector3(-20.7, 4.3, -101.3), Vector3(0.8, 1.0, 0.5))
## x and z of one corner of each room and its size there, the height from which it is looked at, and its floor.
const ROOMS: Dictionary[String, Array] = {
	"service passage": [Rect2(-14.6, -78.5, 4.1, 1.2), 2.0, 0.3],
	"machine chamber": [Rect2(-19.6, -83.6, 5.0, 6.6), 2.5, 0.3],
	"store": [Rect2(-19.6, -88.6, 5.0, 4.4), 2.4, 0.3],
	"drain": [Rect2(-21.4, -80.9, 1.8, 1.0), 1.0, 0.3],
	"landing of the settling chamber": [Rect2(-26.4, -81.4, 5.0, 3.8), 2.4, 0.3],
	"settling chamber": [Rect2(-26.4, -101.0, 5.0, 19.6), 2.4, -2.0],
	"first keepers": [Rect2(-20.9, -101.0, 5.7, 5.6), 4.9, 3.0],
	"pipe gallery": [Rect2(-17.4, -95.4, 1.4, 6.8), 4.9, 3.0],
	"lamp room": [Rect2(-15.5, -91.7, 4.5, 2.7), 4.9, 3.0],
	"valve gallery": [Rect2(-19.6, -88.6, 5.0, 4.4), 5.0, 3.0],
	"tank room": [Rect2(-19.6, -83.6, 9.1, 6.6), 7.05, 5.3],
	"outlet": [Rect2(-11.7, -87.2, 1.2, 3.6), 7.0, 5.3],
	"landing": [Rect2(-13.9, -93.4, 3.4, 1.2), 7.0, 5.3],
	"porch": [Rect2(-13.9, -97.7, 3.4, 4.3), 4.85, 3.0],
	"balcony": [Rect2(-26.4, -92.8, 5.0, 3.8), 7.8, 6.2],
}

## Every three points are one triangle, in the space of the level. The sheets are left out.
static var _faces: PackedVector3Array = PackedVector3Array()
## The material of each triangle.
static var _slots: PackedStringArray = PackedStringArray()
static var _seen: TriangleMesh

var _zone: Zone


func before_each() -> void:
	_zone = add_child_autofree(ZONE.instantiate())
	add_child_autofree(WAY_BACK.instantiate())
	await wait_physics_frames(2)
	if _seen != null:
		return
	for instance: MeshInstance3D in _meshes():
		for surface: int in instance.mesh.get_surface_count():
			var slot: String = instance.mesh.surface_get_material(surface).resource_name
			if slot in SHEETS:
				continue
			var arrays: Array = instance.mesh.surface_get_arrays(surface)
			var points: PackedVector3Array = instance.global_transform * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
			var indices: PackedInt32Array = arrays[Mesh.ARRAY_INDEX]
			for index: int in indices:
				_faces.append(points[index])
			for triangle: int in indices.size() / 3:
				_slots.append(slot)
	_seen = TriangleMesh.new()
	_seen.create_from_faces(_faces)


func after_all() -> void:
	_faces.clear()
	_slots.clear()
	_seen = null


func test_the_blocks_are_solid_and_heard_but_not_seen() -> void:
	var checked: int = 0
	for node: Node in _zone.find_children("*", "StaticBody3D", true, false):
		var block: Block = node as Block
		if block == null or block.global_position.x + block.size.x / 2.0 > HALL_X + 0.05:
			continue
		checked += 1
		assert_eq(block.kind, Block.Kind.HIDDEN, "%s is not seen" % block.name)
		assert_ne(block.heard_as, Block.Kind.HIDDEN, "%s says what it is made of" % block.name)
	assert_gt(checked, 80, "blocks of the rooms")


## The grating of the iron walkway is where one stands: across the chamber, and along the wall to the doorway.
func test_the_walkway_lies_on_its_blocks() -> void:
	var bars: MeshInstance3D = _zone.get_node("Model/Tower/Tower_Walkway")
	var bounds: AABB = bars.global_transform * bars.get_aabb()
	assert_almost_eq(bounds.size.x, (_zone.get_node("Props/Walkway") as Block).size.x, 0.06, "from wall to wall")
	# With the number of its bars at least, four corners each.
	for part: Array in [["Props/Walkway", 50], ["Props/WalkwayBranch", 20]]:
		var block: Block = _zone.get_node(part[0] as String)
		var top: float = block.global_position.y + block.size.y / 2.0
		var on_top: int = 0
		var reaches: Rect2 = Rect2(block.global_position.x, block.global_position.z, 0.0, 0.0)
		for point: Vector3 in bars.mesh.get_faces():
			var at: Vector3 = bars.global_transform * point
			var beside: Vector3 = (at - block.global_position).abs()
			if beside.x > block.size.x / 2.0 - 0.04 or beside.z > block.size.z / 2.0 - 0.04 or absf(at.y - top) > 0.3:
				continue
			on_top += int(absf(at.y - top) < 0.02)
			reaches = reaches.expand(Vector2(at.x, at.z))
		# Between the flanges of the posts along its edges.
		var steps_on: int = 0
		var between: Vector3 = block.size / 2.0 - Vector3.ONE * 0.12
		for x: float in _steps(-between.x, between.x, 0.03):
			for z: float in _steps(-between.z, between.z, 0.03):
				var hit: Dictionary = _seen.intersect_ray(Vector3(block.global_position.x + x, top + 0.5, block.global_position.z + z), Vector3.DOWN)
				if hit.is_empty() or (hit["position"] as Vector3).y < top - 0.05:
					continue
				steps_on += 1
				assert_almost_eq((hit["position"] as Vector3).y, top, 0.021, "the upper side of %s" % block.name)
		assert_gt(steps_on, 30, "places on the bars of %s" % block.name)
		assert_gt(on_top, (part[1] as int) * 4, "bars of %s" % block.name)
		assert_almost_eq(reaches.size, Vector2(block.size.x, block.size.z), Vector2.ONE * 0.2, "all over %s" % block.name)


## One climbs up to it by a ladder that stands free in the water before its edge. Its rungs are where the climber's
## hands and feet go, and something solid is behind them.
func test_the_ladder_to_the_walkway_stands_at_its_rungs() -> void:
	var climbs: Rungs = _zone.get_node("Connections/RungsSettling")
	assert_false(climbs.shown, "its rungs are in the model")
	var solid: AABB = (_zone.get_node("Props/WalkwayLadder") as Block).bounds()
	assert_almost_eq(solid.get_center().x, climbs.global_position.x, 0.01)
	assert_almost_eq(solid.position.y, climbs.global_position.y, 0.01, "from the floor of the chamber")
	# From the climber's side, one centimetre after the other up to the edge.
	var last_y: float = solid.position.y
	var farthest_apart: float = 0.0
	for y: float in _steps(solid.position.y + 0.05, solid.end.y, 0.01):
		var hit: Dictionary = _seen.intersect_ray(Vector3(climbs.global_position.x + 0.1, y, climbs.global_position.z + 0.6), Vector3.FORWARD)
		if not hit.is_empty() and absf((hit["position"] as Vector3).z - climbs.global_position.z - Rungs.RUNG_Z_M) < 0.03:
			farthest_apart = maxf(farthest_apart, y - last_y)
			last_y = y
	assert_lt(farthest_apart, Rungs.STEP_M + 0.05, "from one rung to the next")
	assert_gt(last_y, solid.end.y - Rungs.STEP_M, "the last one is near the edge")


func test_every_surface_has_a_material_of_the_library() -> void:
	var slots: Dictionary[String, bool] = {}
	var triangles: Dictionary[String, int] = {}
	for instance: MeshInstance3D in _meshes():
		var model: String = instance.get_parent().name
		assert_lt(instance.get_aabb().get_longest_axis_size(), LONGEST_MESH_M, "length of %s" % instance.name)
		for surface: int in instance.mesh.get_surface_count():
			var slot: String = instance.mesh.surface_get_material(surface).resource_name
			var given: Material = instance.get_surface_override_material(surface)
			assert_not_null(given, "%s of %s" % [slot, instance.name])
			if given != null:
				assert_eq(given.resource_path, "res://materials/%s.tres" % slot, instance.name)
			slots[slot] = true
			var indices: PackedInt32Array = instance.mesh.surface_get_arrays(surface)[Mesh.ARRAY_INDEX]
			triangles[model] = triangles.get(model, 0) + indices.size() / 3
	for model: String in MAX_TRIANGLES:
		assert_between(triangles[model], 5_000, MAX_TRIANGLES[model], "triangles of the model " + model)
	assert_true(slots.size() <= MAX_MATERIALS, "%d different materials: %s" % [slots.size(), slots.keys()])


## The renderer lights a mesh with eight lamps at most and leaves out the others without a word.
func test_no_part_is_reached_by_more_lamps_than_are_drawn() -> void:
	var lamps: Array[Node] = _zone.find_children("*", "OmniLight3D", true, false)
	for scene: PackedScene in NEIGHBOURS:
		lamps.append_array((add_child_autofree(scene.instantiate()) as Node).find_children("*", "OmniLight3D", true, false))
	assert_gt(lamps.size(), 6, "lamps of the zone and its neighbours")
	for instance: MeshInstance3D in _meshes():
		var bounds: AABB = instance.global_transform * instance.get_aabb()
		var count: int = 0
		for node: Node in lamps:
			var lamp: OmniLight3D = node as OmniLight3D
			var at: Vector3 = lamp.global_position
			if at.distance_to(at.clamp(bounds.position, bounds.end)) < lamp.omni_range:
				count += 1
		assert_true(count <= MAX_LAMPS, "%s is reached by %d lamps" % [instance.name, count])


## Only the ends of the cable reach into the wall of the hall, and nothing goes through it.
func test_the_model_stays_out_of_the_hall() -> void:
	var wrong: Array[String] = []
	for index: int in _faces.size():
		var at: Vector3 = _faces[index]
		if at.x > HALL_X + 0.5 or at.x > HALL_X + 0.03 and _slots[index / 3] not in ["paint", "rust"]:
			wrong.append("%s at %s" % [_slots[index / 3], at])
	assert_eq(wrong.size(), 0, "\n".join(wrong.slice(0, 8)))


## A ray that leaves through a gap, or meets a surface from behind, would show as a hole.
func test_no_holes_seen_from_inside() -> void:
	var eyes: Array[Vector3] = [
		Vector3(-12.4, 1.88, -77.9), Vector3(-15.3, 1.88, -78.2), Vector3(-18.9, 1.88, -83.0), Vector3(-15.1, 1.6, -82.9), Vector3(-18.9, 3.9, -77.6),
		Vector3(-15.8, 1.88, -85.0), Vector3(-17.3, 1.3, -87.6), Vector3(-20.5, 0.9, -80.4), Vector3(-22.4, 1.88, -79.8), Vector3(-25.8, 4.6, -78.6),
		Vector3(-25.9, 1.3, -78.8), Vector3(-24.0, -0.4, -86.5), Vector3(-22.2, 0.6, -90.5), Vector3(-25.5, -0.4, -98.0), Vector3(-22.0, 2.6, -99.4),
		Vector3(-19.5, 4.6, -99.0), Vector3(-15.8, 4.6, -96.2), Vector3(-16.7, 4.6, -92.0), Vector3(-12.0, 4.6, -89.7), Vector3(-15.0, 4.3, -91.0),
		Vector3(-16.4, 4.6, -87.6), Vector3(-19.0, 6.4, -85.2), Vector3(-18.9, 6.88, -78.2), Vector3(-18.6, 6.88, -83.1), Vector3(-12.4, 6.88, -82.6),
		Vector3(-11.1, 6.88, -85.4), Vector3(-12.6, 6.88, -92.8), Vector3(-13.3, 5.6, -95.2), Vector3(-13.3, 4.6, -97.2), Vector3(-11.1, 4.6, -94.0), Vector3(-10.9, 4.0, -97.2),
		# The tower, the balcony, the iron walkway, the opening of the tank room and that of the back door, and again
		# the walkway and the water before the leaf.
		Vector3(-24.6, 2.8, -96.0), Vector3(-23.9, 7.78, -91.2), Vector3(-25.9, 7.78, -89.5), Vector3(-21.8, 7.78, -92.5), Vector3(-21.95, 4.58, -99.8),
		Vector3(-26.0, 4.58, -97.75), Vector3(-19.8, 6.95, -79.2), Vector3(-20.4, 7.35, -78.9), Vector3(-14.5, 4.4, -97.25),
		Vector3(-23.9, 4.58, -97.65), Vector3(-25.0, 1.3, -99.6),
	]
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 61
	var holes: Array[String] = []
	for eye: Vector3 in eyes:
		for ray: int in 3000:
			_look(eye, Vector3(random.randfn(), random.randfn(), random.randfn()).normalized(), holes)
	assert_eq(holes.size(), 0, "\n".join(holes.slice(0, 12)))


## Where one can walk the seen floor lies on the solid one, so that nobody floats or sinks in.
func test_floors_lie_on_the_solid_ones() -> void:
	var wrong: Array[String] = []
	for room: String in ROOMS:
		var area: Rect2 = (ROOMS[room][0] as Rect2).grow(-0.1)
		var eye_y: float = ROOMS[room][1]
		var floor_y: float = ROOMS[room][2]
		var checked: int = 0
		for x: float in _steps(area.position.x, area.end.x, 0.13):
			for z: float in _steps(area.position.y, area.end.y, 0.13):
				var from: Vector3 = Vector3(x, eye_y, z)
				var solid: Dictionary = _solid_hit(from, from + Vector3.DOWN * 6.0)
				# Furniture, walls and stairs stand on the floors.
				if solid.is_empty() or absf((solid["position"] as Vector3).y - floor_y) > 0.01 or not _solids_around(from).is_empty():
					continue
				checked += 1
				var seen: Dictionary = _seen.intersect_ray(from, Vector3.DOWN)
				var away: float = INF if seen.is_empty() else (seen["position"] as Vector3).y - floor_y
				if (away < -0.035 or away > DECORATION_M) and not _is_at_furniture(from + Vector3.DOWN * (from.y - floor_y - away)):
					wrong.append("%s %s: %.3f" % [room, from, away])
		assert_gt(checked, 50, "places on the floor: " + room)
	assert_eq(wrong.size(), 0, "\n".join(wrong.slice(0, 12)))


func test_steps_lie_on_the_ramps() -> void:
	var wrong: Array[String] = []
	# x of the middle, half the width, z from and to, and the height from which one looks down.
	for ramp: Array in [[-19.0, 0.5, -88.1, -84.5, 6.5], [-13.3, 0.5, -96.7, -93.5, 6.5], [-23.9, 2.3, -85.2, -81.5, 2.4]]:
		for z: float in _steps(ramp[2], ramp[3], 0.04):
			for side: float in [-1.0, -0.4, 0.2, 0.9]:
				var from: Vector3 = Vector3(ramp[0] + side * ramp[1], ramp[4], z)
				var solid: Dictionary = _solid_hit(from, from + Vector3.DOWN * 8.0)
				var seen: Dictionary = _seen.intersect_ray(from, Vector3.DOWN)
				var away: float = INF if seen.is_empty() else (seen["position"] as Vector3).y - (solid["position"] as Vector3).y
				if absf(away) > STEP_M:
					wrong.append("%s: %.3f" % [from, away])
	# The one from the tank room to the tunnel rises along x.
	for x: float in _steps(-20.85, -19.65, 0.04):
		for z: float in [-79.5, -79.2, -78.8, -78.5]:
			var from: Vector3 = Vector3(x, 7.2, z)
			var solid: Dictionary = _solid_hit(from, from + Vector3.DOWN * 3.0)
			var seen: Dictionary = _seen.intersect_ray(from, Vector3.DOWN)
			var away: float = INF if seen.is_empty() else (seen["position"] as Vector3).y - (solid["position"] as Vector3).y
			if absf(away) > STEP_M:
				wrong.append("%s: %.3f" % [from, away])
	assert_eq(wrong.size(), 0, "\n".join(wrong.slice(0, 8)))


## The islands in the settling chamber save one from the feelers: what is seen of their slopes is where
## one stands.
func test_the_islands_can_be_walked_up() -> void:
	var wrong: Array[String] = []
	var checked: int = 0
	for node: Node in _zone.get_node("Props/Islands").get_children():
		var block: Block = node as Block
		for x: float in _steps(-block.size.x / 2.0 + 0.07, block.size.x / 2.0 - 0.07, 0.11):
			for z: float in _steps(-block.size.z / 2.0 + 0.07, block.size.z / 2.0 - 0.07, 0.11):
				var from: Vector3 = block.global_transform * Vector3(x, 0.0, z)
				from.y = 0.5
				var solid: Dictionary = _solid_hit(from, from + Vector3.DOWN * 4.0)
				if solid.is_empty() or (solid["collider"] as Node).get_parent().name != "Islands":
					continue
				checked += 1
				var seen: Dictionary = _seen.intersect_ray(from, Vector3.DOWN)
				var away: float = INF if seen.is_empty() else (seen["position"] as Vector3).y - (solid["position"] as Vector3).y
				if away < -0.07 or away > 0.1:
					wrong.append("%s %s: %.3f" % [block.name, from, away])
	assert_gt(checked, 500, "places on the islands")
	assert_eq(wrong.size(), 0, "\n".join(wrong.slice(0, 8)))


## The walls stand where the solid ones do. Only the mouths of the drains and the niche are deeper.
func test_walls_stand_where_the_solid_ones_do() -> void:
	var wrong: Array[String] = []
	for room: String in ROOMS:
		var area: Rect2 = ROOMS[room][0]
		var floor_y: float = ROOMS[room][2]
		# So far from a wall one stands, or in the middle of a narrow room.
		var off_x: float = minf(0.45, area.size.x / 2.0)
		var off_z: float = minf(0.45, area.size.y / 2.0)
		for y: float in _steps(floor_y + 0.31, minf(floor_y + 1.8, ROOMS[room][1]), 0.25):
			for z: float in _steps(area.position.y + 0.11, area.end.y - 0.1, 0.19):
				_check_wall(Vector3(area.position.x + off_x, y, z), Vector3.LEFT, wrong)
				_check_wall(Vector3(area.end.x - off_x, y, z), Vector3.RIGHT, wrong)
			for x: float in _steps(area.position.x + 0.1, area.end.x - 0.1, 0.19):
				_check_wall(Vector3(x, y, area.position.y + off_z), Vector3.FORWARD, wrong)
				_check_wall(Vector3(x, y, area.end.y - off_z), Vector3.BACK, wrong)
	assert_eq(wrong.size(), 0, "\n".join(wrong.slice(0, 12)))


## Decoration stands out by a few centimetres at most, or hangs over people's heads, or lies on
## furniture. Everything is measured at the points of the model.
func test_nothing_stands_in_the_way() -> void:
	var done: Dictionary[Vector3i, bool] = {}
	var wrong: Array[String] = []
	var free: int = 0
	for index: int in _faces.size():
		var at: Vector3 = _faces[index]
		var cell: Vector3i = Vector3i((at / 0.04).round())
		if done.has(cell):
			continue
		done[cell] = true
		if DRAIN.has_point(at) or WINDOW.has_point(at) or not _solids_around(at).is_empty():
			continue
		free += 1
		var ground: Dictionary = _solid_hit(at, at + Vector3.DOWN * 12.0)
		# Outside of the solid blocks there is no ground, and nobody.
		if ground.is_empty():
			continue
		var above: float = at.y - (ground["position"] as Vector3).y
		var below: Node = ground["collider"]
		if above > OVERHEAD_M or _is_furniture(below) or _is_at_furniture(at) or _solids_around(at + Vector3.DOWN * STEP_M).any(_is_ramp):
			continue
		if above > HEAD_M and ARCHES.any(func(arch: AABB) -> bool: return arch.has_point(at)):
			continue
		# Nobody fits between a wall and the ceiling close above it.
		var top: Vector3 = (ground["position"] as Vector3) + Vector3.UP * 0.01
		if not _solid_hit(top, top + Vector3.UP * CROUCHED_M).is_empty():
			continue
		wrong.append("%s at %s, %.2f over %s" % [_slots[index / 3], at, above, below.name])
	assert_gt(free, 1000, "points away from the blocks")
	assert_eq(wrong.size(), 0, "\n".join(wrong.slice(0, 16)))


## The mouths through which the feelers come are open and black.
func test_the_mouths_of_the_drains_are_holes_in_the_wall() -> void:
	for mouth: String in MOUTHS:
		var marker: Node3D = _zone.get_node("Props/" + mouth)
		var into_the_wall: Vector3 = marker.global_basis.z
		for off: Vector3 in [Vector3.ZERO, Vector3(0.0, 0.25, 0.0), Vector3(0.0, 0.0, 0.25), Vector3(0.0, 0.0, -0.25)]:
			var hit: Dictionary = _seen.intersect_ray(marker.global_position + off - into_the_wall * 0.02, into_the_wall)
			assert_false(hit.is_empty(), mouth)
			if not hit.is_empty() and _slots[hit["face_index"]] == "darkness":
				assert_between((hit["position"] as Vector3).distance_to(marker.global_position + off), 0.3, MOUTH_M + 0.03, "depth of " + mouth)
		var straight: Dictionary = _seen.intersect_ray(marker.global_position - into_the_wall * 0.02, into_the_wall)
		assert_eq(_slots[straight["face_index"]], "darkness", mouth)


## The cable is the only guide. It is in every room on the way, within reach of a hand, and close to the wall.
func test_the_cable_of_the_bell_goes_through_every_room() -> void:
	# A place in front of the wall, the direction toward it, and the lowest and the highest way over the ground.
	var spots: Array[Array] = [
		[Vector3(-12.6, 0.3, -77.8), Vector3.BACK], [Vector3(-16.4, 0.3, -77.5), Vector3.BACK], [Vector3(-19.1, 0.3, -78.6), Vector3.LEFT],
		[Vector3(-20.5, 0.3, -80.4), Vector3.BACK, 0.6, 1.0], [Vector3(-22.0, 0.3, -80.6), Vector3.RIGHT, 2.0, 2.8],
		[Vector3(-22.0, -2.0, -84.5), Vector3.RIGHT, 4.6, 5.1], [Vector3(-22.0, -2.0, -91.0), Vector3.RIGHT, 4.6, 5.1], [Vector3(-22.0, -2.0, -98.5), Vector3.RIGHT, 5.1, 5.45],
		[Vector3(-20.4, 3.0, -98.2), Vector3.LEFT], [Vector3(-19.0, 3.0, -95.9), Vector3.BACK], [Vector3(-16.9, 3.0, -92.3), Vector3.LEFT], [Vector3(-18.0, 3.0, -88.1), Vector3.FORWARD],
		[Vector3(-19.1, 4.1, -86.3), Vector3.LEFT], [Vector3(-19.1, 5.3, -80.6), Vector3.LEFT], [Vector3(-16.0, 5.3, -77.5), Vector3.BACK], [Vector3(-11.0, 5.3, -79.2), Vector3.RIGHT],
		[Vector3(-11.0, 5.3, -84.9), Vector3.RIGHT], [Vector3(-12.4, 5.3, -92.7), Vector3.BACK], [Vector3(-13.4, 4.1, -95.1), Vector3.LEFT],
		[Vector3(-11.7, 3.0, -97.2), Vector3.FORWARD], [Vector3(-11.0, 3.0, -96.4), Vector3.RIGHT],
	]
	for spot: Array in spots:
		var place: Vector3 = spot[0]
		var direction: Vector3 = spot[1]
		var found: float = 0.0
		for up: float in _steps(spot[2] if spot.size() > 2 else 1.5, spot[3] if spot.size() > 2 else 2.2, 0.004):
			var from: Vector3 = place + Vector3.UP * up
			var seen: Dictionary = _seen.intersect_ray(from, direction)
			var solid: Dictionary = _solid_hit(from, from + direction * 2.0)
			if seen.is_empty() or solid.is_empty() or _slots[seen["face_index"]] != "paint":
				continue
			var out: float = (seen["position"] as Vector3).distance_to(solid["position"] as Vector3)
			if out > 0.035 and out <= DECORATION_M:
				found = up
				break
		assert_gt(found, 0.0, "cable on the wall at %s" % place)


# --- Measuring ---

func _meshes() -> Array[MeshInstance3D]:
	var result: Array[MeshInstance3D] = []
	for model: String in MAX_TRIANGLES:
		for node: Node in _zone.get_node("Model/" + model).find_children("*", "MeshInstance3D", true, false):
			result.append(node as MeshInstance3D)
	return result


func _is_ramp(node: Node) -> bool:
	var block: Block = node as Block
	return block != null and block.form == Block.Form.RAMP


## Things lie on the furniture of these rooms, and nobody walks over it.
func _is_furniture(node: Node) -> bool:
	return str(_zone.get_path_to(node)).begins_with("Props/")


## Lamps and boots are higher than their solid block and may hang over its edge a little.
func _is_at_furniture(at: Vector3) -> bool:
	return _solids_around(at + Vector3.DOWN * STEP_M).any(_is_furniture)


## The solid bodies that decoration at this place may belong to.
func _solids_around(at: Vector3) -> Array[Node]:
	var ball: SphereShape3D = SphereShape3D.new()
	ball.radius = DECORATION_M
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


func _steps(from: float, to: float, step: float) -> Array[float]:
	var result: Array[float] = []
	for index: int in floori((to - from) / step) + 1:
		result.append(from + index * step)
	return result


## Adds a line if the seen wall is more than 5 cm away from the solid one.
func _check_wall(from: Vector3, direction: Vector3, wrong: Array[String]) -> void:
	var solid: Dictionary = _solid_hit(from, from + direction * 9.0)
	if not _solids_around(from).is_empty() or solid.is_empty() or absf((solid["normal"] as Vector3).dot(direction)) < 0.99 or (solid["position"] as Vector3).x > HALL_X + 0.02:
		return
	# The leaf in the opening of the sluice, and the irons of its wheel.
	if str(_zone.get_path_to(solid["collider"] as Node)).begins_with("Props/OldSluice/"):
		return
	var seen: Dictionary = _seen.intersect_ray(from, direction)
	if not seen.is_empty():
		# There the arches fill the corners of an opening, or a post stands.
		if DRAIN.grow(0.05).has_point(seen["position"]) or WINDOW.grow(0.05).has_point(seen["position"]) or RAILING.has_point(seen["position"]):
			return
		var before: Vector3 = (seen["position"] as Vector3) - direction * 0.02
		var below: Dictionary = _solid_hit(before, before + Vector3.DOWN * 9.0)
		# Corbels over people's heads.
		if below.is_empty() or before.y - (below["position"] as Vector3).y > OVERHEAD_M:
			return
		if _is_furniture(solid["collider"] as Node) or _is_furniture(below["collider"] as Node) or _is_ramp(below["collider"] as Node):
			return
	elif _leaves(from, from + direction * 9.0):
		return
	var at: Vector3 = solid["position"]
	var way: float = from.distance_to(at)
	var away: float = INF if seen.is_empty() else from.distance_to(seen["position"] as Vector3) - way
	var deeper: float = 0.0
	if NICHE.has_point(at) or MOUTHS.any(func(mouth: String) -> bool: return at.distance_to((_zone.get_node("Props/" + mouth) as Node3D).global_position) < 0.65):
		deeper = MOUTH_M
	if away < -DECORATION_M - 0.02 or away > 0.035 + deeper:
		wrong.append("%s %s: %.3f" % [from, direction, away])


## Whether a line goes through an opening behind which another model is.
func _leaves(from: Vector3, to: Vector3) -> bool:
	return TO_OTHER_MODELS.any(func(opening: AABB) -> bool: return opening.intersects_segment(from, to) != null)


## Adds a line if a ray meets nothing, or a surface from behind, before it leaves toward another model.
func _look(eye: Vector3, direction: Vector3, holes: Array[String]) -> void:
	var hit: Dictionary = _seen.intersect_ray(eye, direction)
	var reach: float = INF if hit.is_empty() else eye.distance_to(hit["position"] as Vector3)
	if direction.x > 0.0:
		var leaves: Vector3 = eye + direction * (HALL_X - eye.x) / direction.x
		if leaves.distance_to(eye) < reach + 0.03 and TO_THE_HALL.any(func(opening: Rect2) -> bool: return opening.grow(0.01).has_point(Vector2(leaves.z, leaves.y))):
			return
	if _leaves(eye, eye + direction * minf(reach + 0.03, 60.0)):
		return
	if not hit.is_empty():
		var first: int = int(hit["face_index"]) * 3
		if Plane(_faces[first], _faces[first + 1], _faces[first + 2]).is_point_over(eye):
			return
	holes.append("%s towards %s: %s" % [eye, direction, "nothing" if hit.is_empty() else "%s from behind at %s" % [_slots[hit["face_index"]], hit["position"]]])
