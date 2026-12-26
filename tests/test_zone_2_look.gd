extends GutTest
## The final look of the guard footbridge. What is drawn has to lie where the solid blocks are,
## leave the ways and the gate free, close the chamber without holes and meet the tunnel of the hall.

const LEVEL: PackedScene = preload("res://level/dry_ford.tscn")
const BALANCE: Balance = preload("res://data/balance.tres")
const MATERIALS: String = "res://materials/"
const STONE: ShaderMaterial = preload("res://materials/zone_2_stone.tres")

const DECK_Y: float = 0.3
const BED_Y: float = -1.45
const HALF_WIDTH: float = 3.0
const CEILING_Y: float = 4.0
const TUNNEL_END_Z: float = 36.5
const DECK_END_Z: float = 22.3
const GATE_FRONT_Z: float = 29.15
const GATE_BACK_Z: float = 28.85
## Where the footbridge ends and the tunnel stub of the hall begins, and the round of the stub.
const STUB_Z: float = 26.5
const STUB_RADIUS: float = 2.6

const BODY_RADIUS: float = 0.3
## So much may a decoration stand out of the solid blocks where somebody can touch it.
const STANDS_OUT_M: float = 0.05
const HEADROOM_M: float = 2.2
const MAX_TRIANGLES: int = 150_000
## The renderer lights a mesh with no more omni lights than these.
const MAX_LAMPS: int = 8
## These meshes throw no shadow, which saves time in every lamp of the zone.
const SHADOWLESS: PackedStringArray = ["Shell", "Ceiling", "Bed"]
## The outlet of the canal in the wall at x < 0: the middle of its arch, half its width, the height
## where the round begins, and how far its bars stand behind the face of the wall.
const OUTLET_Z: float = 33.7
const OUTLET_HALF: float = 1.1
const OUTLET_SPRING_Y: float = 1.05
const BARS_M: float = 0.2
## The meshes that close the chamber. The beams of the ceiling hide the gaps between its arches.
const SHELL: PackedStringArray = ["Shell", "Ceiling", "Bed", "Masonry", "Iron"]

var _level: Node3D
var _zone: Node3D
var _model: Node3D
var _space: PhysicsDirectSpaceState3D
## What is drawn of the zone without the gate and the lantern, what of it closes the chamber, and
## the tunnel stub of the hall.
var _drawn: Surface
var _shell: Surface
var _masonry: Surface
var _stub: Surface


## Triangles that a ray can meet.
class Surface:
	var faces: PackedVector3Array = PackedVector3Array()
	## The numbers of the triangles in the material darkness.
	var black: Dictionary[int, bool] = {}
	var mesh: TriangleMesh = TriangleMesh.new()

	func _init(root: Node, only: PackedStringArray = [], without_slot: String = "") -> void:
		for view: MeshInstance3D in root.find_children("*", "MeshInstance3D", true, false):
			if not only.is_empty() and not HallParts.whole_name(view.name) in only:
				continue
			for surface: int in view.mesh.get_surface_count():
				if view.mesh.surface_get_material(surface).resource_name == without_slot:
					continue
				var arrays: Array = view.mesh.surface_get_arrays(surface)
				var points: PackedVector3Array = view.global_transform * (arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array)
				for index: int in arrays[Mesh.ARRAY_INDEX] as PackedInt32Array:
					if view.mesh.surface_get_material(surface).resource_name == "darkness":
						black[faces.size() / 3] = true
					faces.append(points[index])
		mesh.create_from_faces(faces)

	## The place where a ray meets the surface, or INF.
	func hit(from: Vector3, direction: Vector3) -> Vector3:
		return mesh.intersect_ray(from, direction).get("position", Vector3.INF)

	## Whether the ray meets a triangle from behind, where it is not drawn.
	func is_behind(from: Vector3, direction: Vector3) -> bool:
		var first: int = int(mesh.intersect_ray(from, direction)["face_index"]) * 3
		return not Plane(faces[first], faces[first + 1], faces[first + 2]).is_point_over(from)


func before_all() -> void:
	_level = LEVEL.instantiate()
	add_child(_level)
	_zone = _level.get_node("GuardFootbridge")
	_model = _zone.get_node("Model")
	_drawn = Surface.new(_model)
	# Cushions of moss have no back.
	_shell = Surface.new(_model, SHELL, "moss")
	_masonry = Surface.new(_model, ["Masonry"])
	_stub = Surface.new(_level.get_node("MainHall"), ["TunnelPlusZ"])
	await wait_physics_frames(3)
	_space = _zone.get_world_3d().direct_space_state


func after_all() -> void:
	_level.free()
	QuestState.start_level(Transform3D.IDENTITY)


func test_the_blocks_are_solid_and_only_heard() -> void:
	var blocks: Array[Node] = _zone.find_children("*", "Block", true, false)
	assert_gt(blocks.size(), 30)
	for block: Block in blocks:
		if block.name != &"LanternHood":
			assert_eq(block.kind, Block.Kind.HIDDEN, "%s is not seen" % block.name)
			assert_ne(block.heard_as, Block.Kind.HIDDEN, "%s says what it sounds like" % block.name)
	for path: String in ["Floor/Deck", "Floor/GuardPlatform", "Connections/DeckToHall"]:
		assert_true(_zone.get_node(path).is_in_group(&"surface_wood"), path)
	assert_true(_zone.get_node("Floor/Bed").is_in_group(&"surface_soft"), "silt")


func test_every_surface_has_a_material_of_the_library() -> void:
	var triangles: int = 0
	for view: MeshInstance3D in _views():
		for surface: int in view.mesh.get_surface_count():
			var slot: String = view.mesh.surface_get_material(surface).resource_name
			var material: Material = view.get_active_material(surface)
			assert_eq(material.resource_path, MATERIALS + slot + ".tres", "%s, slot %s" % [view.name, slot])
			# Brickwork of an arch follows its UV. The other materials would take UVs for a mistake.
			var arrays: Array = view.mesh.surface_get_arrays(surface)
			assert_eq(arrays[Mesh.ARRAY_TEX_UV] != null, slot == "brick_arch", "UV of %s, slot %s" % [view.name, slot])
			triangles += (arrays[Mesh.ARRAY_INDEX] as PackedInt32Array).size() / 3
	assert_between(triangles, 20_000, MAX_TRIANGLES, "triangles")


func test_the_stone_sets_only_what_its_shader_has() -> void:
	var known: PackedStringArray = PackedStringArray()
	for uniform: Dictionary in STONE.shader.get_shader_uniform_list():
		known.append("shader_parameter/" + str(uniform["name"]))
	var set_count: int = 0
	for line: String in FileAccess.get_file_as_string(STONE.resource_path).split("\n"):
		if line.begins_with("shader_parameter/"):
			set_count += 1
			assert_has(known, line.get_slice(" ", 0))
	assert_gt(set_count, 5)


func test_every_mesh_gets_all_lamps_that_reach_it() -> void:
	var lamps: Array[Node] = _level.find_children("*", "OmniLight3D", true, false)
	assert_gt(lamps.size(), 10)
	for view: MeshInstance3D in _views():
		var box: AABB = view.global_transform * view.get_aabb()
		var reached: PackedStringArray = PackedStringArray()
		for lamp: OmniLight3D in lamps:
			if AABB(lamp.global_position, Vector3.ZERO).grow(lamp.omni_range).intersects(box):
				reached.append(lamp.name)
		assert_lte(reached.size(), MAX_LAMPS, "%s: %s" % [view.name, reached])


## The setting is in the import file of the model, by the name of the mesh. A mesh with a new name,
## or with a second part, would lose it.
func test_the_shell_throws_no_shadow() -> void:
	var found: Dictionary[String, bool] = {}
	for view: MeshInstance3D in _views():
		var whole: String = HallParts.whole_name(view.name)
		var is_shell: bool = whole in SHADOWLESS
		found[whole] = true
		assert_eq(view.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, is_shell, "shadow of %s" % view.name)
	assert_true(found.has_all(SHADOWLESS), "%s" % [found.keys()])


## Every place where a body can stand on the deck and the platform. The boards are at its feet, and
## nothing that is drawn reaches into it.
func test_whoever_stands_on_the_deck_stands_on_boards_and_in_nothing() -> void:
	var places: int = 0
	var bare: int = 0
	var wrong: PackedStringArray = PackedStringArray()
	for along: int in int((TUNNEL_END_Z - DECK_END_Z) / 0.15):
		for across: int in range(-8, 20):
			var feet: Vector3 = Vector3(across * 0.15, DECK_Y, DECK_END_Z + 0.07 + along * 0.15)
			if not _can_stand(feet):
				continue
			places += 1
			var ground: float = _drawn.hit(feet + Vector3.UP * 0.25, Vector3.DOWN).y
			# Between two boards one sees the canal.
			if ground < DECK_Y - 0.03 or not is_finite(ground):
				bare += 1
			elif ground > DECK_Y + 0.02:
				wrong.append("something lies at %s" % feet)
			if _is_touched(feet):
				wrong.append("something stands at %s" % feet)
	assert_gt(places, 900, "places to stand")
	assert_lt(bare, places / 10, "places without a board")
	assert_eq(wrong.size(), 0, "\n".join(wrong.slice(0, 5)))


func test_the_way_is_free_through_the_tunnel_mouth_the_gate_and_the_arch() -> void:
	var blocked: PackedStringArray = PackedStringArray()
	for row: int in 32:
		var y: float = DECK_Y + 0.05 + row * 0.06
		for column: int in range(-11, 12):
			var x: float = column * 0.06
			var from: Vector3 = Vector3(x, y, TUNNEL_END_Z + 0.3)
			var at: Vector3 = _drawn.hit(from, Vector3.FORWARD)
			if at.is_finite() and at.z > DECK_END_Z:
				blocked.append(str(at))
	assert_eq(blocked.size(), 0, ", ".join(blocked.slice(0, 5)))


func test_the_ceiling_leaves_headroom() -> void:
	for along: int in 44:
		var z: float = STUB_Z + 0.4 + along * 0.22
		if z > GATE_BACK_Z and z < GATE_FRONT_Z:
			continue
		for x: float in [-2.6, -1.0, 0.0, 1.0, 2.6]:
			var top: float = _drawn.hit(Vector3(x, 3.2, z), Vector3.UP).y
			assert_between(top, DECK_Y + BALANCE.stand_height_m + 1.0, CEILING_Y + 0.001, "ceiling over %s, %s" % [x, z])


## Whoever swims along a wall touches the brickwork where the block is. Only the bricked-up arch and
## the fallen bricks lie deeper, and the outlet, which is open between its bars.
func test_the_side_walls_lie_on_their_blocks() -> void:
	var wrong: PackedStringArray = PackedStringArray()
	for side: float in [-1.0, 1.0]:
		for along: int in 98:
			var z: float = STUB_Z + 0.45 + along * 0.0975
			if absf(z - (GATE_FRONT_Z + GATE_BACK_Z) * 0.5) < 0.25 or side > 0.0 and z > GATE_BACK_Z and z < 31.3:
				continue
			for row: int in 42:
				var y: float = -1.2 + row * 0.12
				var at: Vector3 = _drawn.hit(Vector3(side * 1.6, y, z), Vector3(side, 0.0, 0.0))
				var stands_out: float = HALF_WIDTH - absf(at.x)
				var is_outlet: bool = _is_in_the_outlet(side, y, z)
				if stands_out > (STANDS_OUT_M if y < HEADROOM_M else 0.2) or stands_out < -0.2 and not is_outlet:
					wrong.append("%.3f m at %s" % [stands_out, Vector3(side * HALF_WIDTH, y, z)])
	assert_eq(wrong.size(), 0, "\n".join(wrong.slice(0, 5)))


func test_the_silt_lies_on_the_bed() -> void:
	var stones: int = 0
	for along: int in 60:
		for side: float in [-1.0, 1.0]:
			for x: float in [1.45, 1.9, 2.4, 2.8]:
				var from: Vector3 = Vector3(side * x, -0.4, STUB_Z + 0.4 + along * 0.16)
				if from.z > GATE_BACK_Z - 0.05 and from.z < GATE_FRONT_Z + 0.05:
					continue
				var ground: float = _drawn.hit(from, Vector3.DOWN).y
				# In a drought the stream runs in a bed of its own to the outlet.
				var deepest: float = 0.3 if side < 0.0 else 0.13
				assert_between(ground, BED_Y - deepest, BED_Y + 0.2, "bed at %s" % from)
				stones += int(ground > BED_Y + 0.12)
	assert_lt(stones, 12, "places covered by rubble")


func test_the_matches_in_the_canal_are_not_buried() -> void:
	var matches: Node3D = _level.get_node("Matches/Footbridge")
	for turn: int in 16:
		for reach: float in [0.0, 0.1, 0.25, 0.45]:
			var place: Vector3 = matches.global_position + Vector3(reach, 0.0, 0.0).rotated(Vector3.UP, turn * TAU / 16.0)
			var ground: float = _drawn.hit(place + Vector3.UP, Vector3.DOWN).y
			assert_between(ground, BED_Y - 0.1, BED_Y + 0.06, "ground at %s" % place)
			assert_lt(ground, matches.global_position.y + 0.06, "below the matches at %s" % place)


## The bricks of the arch end where the round tunnel of the hall begins.
func test_the_arch_continues_the_tunnel_of_the_hall() -> void:
	for step: int in 61:
		var way: Vector3 = Vector3(cos(step * PI / 60.0), sin(step * PI / 60.0), 0.0)
		var middle: Vector3 = Vector3(0.0, DECK_Y, 0.0)
		# The hand rails end lower than the round of the arch.
		if way.y < 0.05:
			middle.x = 1.8 * signf(way.x)
		var arch: Vector3 = _drawn.hit(middle + Vector3(0.0, 0.0, STUB_Z + 0.1) + way * 1.6 * float(way.y >= 0.05), way)
		var tunnel: Vector3 = _stub.hit(middle + Vector3(0.0, 0.0, STUB_Z - 0.1) + way * 1.6 * float(way.y >= 0.05), way)
		var arch_radius: float = Vector2(arch.x, arch.y - DECK_Y).length()
		var tunnel_radius: float = Vector2(tunnel.x, tunnel.y - DECK_Y).length()
		assert_almost_eq(tunnel_radius, STUB_RADIUS, 0.03, "tunnel at step %d" % step)
		assert_almost_eq(arch_radius, tunnel_radius, 0.06, "arch at step %d" % step)


## Looks all around from the deck, the platform, the canal and the water of a surge. The ways out
## are the mouth of the entrance tunnel and the tunnel of the hall.
func test_the_chamber_has_no_holes() -> void:
	var eyes: Array[Vector3] = [
		Vector3(0.1, 1.95, 34.0), Vector3(2.2, 1.95, 30.4), Vector3(-0.5, 1.95, 27.6), Vector3(-2.2, -0.5, 32.3),
		Vector3(2.2, -0.6, 27.6), Vector3(-1.9, 2.7, 35.6), Vector3(2.0, 2.7, 29.9), Vector3(0.3, 1.9, 25.0),
	]
	var holes: PackedStringArray = PackedStringArray()
	for eye: Vector3 in eyes:
		for index: int in 4000:
			# Directions evenly spread over a sphere.
			var y: float = 1.0 - (index + 0.5) / 2000.0
			var turn: float = index * PI * (3.0 - sqrt(5.0))
			var way: Vector3 = Vector3(cos(turn) * sqrt(1.0 - y * y), y, sin(turn) * sqrt(1.0 - y * y))
			var at: Vector3 = _shell.hit(eye, way)
			if _leaves(eye, way, at):
				continue
			if not at.is_finite():
				holes.append("from %s to %s" % [eye, way])
			elif _shell.is_behind(eye, way):
				holes.append("from %s, seen from behind at %s" % [eye, at])
	assert_eq(holes.size(), 0, "\n".join(holes.slice(0, 6)))


## The canal leaves the station here: a barred arch from the bed to above the working water. What the
## bars leave free leads on, as far as the bend of the drain.
func test_the_outlet_is_open_between_its_bars() -> void:
	var bars: int = 0
	var open: int = 0
	var was_iron: bool = false
	var ends: PackedVector3Array = PackedVector3Array()
	for step: int in 211:
		var z: float = OUTLET_Z - 1.05 + step * 0.01
		# Above the rubbish and below the flat iron that joins the bars.
		var at: Vector3 = _drawn.hit(Vector3(-1.6, 0.93, z), Vector3.LEFT)
		var is_iron: bool = HALF_WIDTH + at.x > -BARS_M - 0.15
		bars += int(is_iron and not was_iron)
		was_iron = is_iron
		if not is_iron:
			open += 1
			ends.append(at)
	assert_between(bars, 8, 12, "bars")
	assert_gt(open, 105, "of 211 places, the water sees so many between the bars")
	for at: Vector3 in ends:
		assert_lt(at.x, -HALF_WIDTH - 0.6, "behind the bars at %s" % at)
	var deepest: float = 0.0
	for at: Vector3 in ends:
		deepest = maxf(deepest, -HALF_WIDTH - at.x)
	assert_gt(deepest, 2.5, "metres into the drain")


## From the bed to the crown, and the wet floor of the drain lies lower than the water of a drought.
func test_the_outlet_begins_below_the_water_of_a_drought() -> void:
	var shell: Surface = Surface.new(_model, ["Shell", "Bed"])
	for z: float in [OUTLET_Z - 0.35, OUTLET_Z, OUTLET_Z + 0.2]:
		for y: float in [-1.45, -0.9, 0.0, 1.0, 1.7]:
			assert_lt(shell.hit(Vector3(-2.5, y, z), Vector3.LEFT).x, -HALF_WIDTH - 1.0, "open at %.2f, %.2f" % [y, z])
		assert_almost_eq(shell.hit(Vector3(-2.9, 2.5, z), Vector3.LEFT).x, -HALF_WIDTH, STANDS_OUT_M, "wall above the crown")
	for into: float in [0.1, 0.4, 0.8]:
		var floor_y: float = shell.hit(Vector3(-HALF_WIDTH - into, -1.0, OUTLET_Z), Vector3.DOWN).y
		assert_lt(floor_y, BALANCE.water_level_drought_m - 0.1, "%.1f m into the drain" % into)


## Nobody sees where the drain ends: the way there is around the bend.
func test_the_end_of_the_outlet_is_not_seen() -> void:
	var dark: Surface = Surface.new(_model, ["Shell"])
	var seen: int = 0
	for eye: Vector3 in [Vector3(-1.1, 1.95, 30.4), Vector3(-1.1, 1.95, 31.6), Vector3(0.3, 1.95, 34.4), Vector3(-1.1, 1.95, 36.2), Vector3(-2.2, 0.35, 31.5)]:
		for across: int in 21:
			for up: int in 21:
				var through: Vector3 = Vector3(-HALF_WIDTH - BARS_M, -0.1 + up * 0.1, OUTLET_Z - 1.0 + across * 0.1)
				var way: Vector3 = (through - eye).normalized()
				if dark.mesh.intersect_ray(eye, way).is_empty():
					fail_test("a hole in the drain, from %s through %s" % [eye, through])
					return
				var first: int = int(dark.mesh.intersect_ray(eye, way)["face_index"])
				seen += int(first in dark.black)
	# For comparison: from inside the bend.
	assert_true(int(dark.mesh.intersect_ray(Vector3(-6.6, 0.2, 36.4), Vector3(0.24, 0.0, 0.97))["face_index"]) in dark.black)
	assert_eq(seen, 0, "looks that end at it")


## The other side drain stays bricked up, and only its pipe is open.
func test_the_other_arch_is_bricked_up() -> void:
	for step: int in 200:
		var place: Vector3 = Vector3(1.6, 0.35 + (step / 20) * 0.16, OUTLET_Z - 1.0 + (step % 20) * 0.105)
		if Vector2(place.z - OUTLET_Z, maxf(place.y - OUTLET_SPRING_Y, 0.0)).length() < OUTLET_HALF:
			assert_between(_drawn.hit(place, Vector3.RIGHT).x, HALF_WIDTH - 0.2, HALF_WIDTH + 0.2, "behind %s" % place)


## What is behind the bars is only looked at. The wall is as solid as before, and no body gets nearer
## to the bars than its own radius.
func test_nobody_gets_into_the_outlet() -> void:
	var wall: Block = _zone.get_node("Walls/WallLeft")
	assert_eq(wall.size, Vector3(0.3, 6.05, 10.3))
	assert_almost_eq(wall.global_position, Vector3(-3.15, 1.275, 31.65), Vector3.ONE * 0.0001)
	for y: float in [-1.4, -0.5, 0.0, 0.8, 1.6, 2.1]:
		for across: int in 11:
			var from: Vector3 = Vector3(-1.6, y, OUTLET_Z - 1.0 + across * 0.2)
			var found: Dictionary = _space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.LEFT * 4.0, 1))
			assert_eq(found.get("collider"), wall, "solid at %s" % from)
			assert_almost_eq((found.get("position", Vector3.INF) as Vector3).x, -HALF_WIDTH, 0.001)


## The stream of a drought has a bed that never lies dry on the way from the deck to the outlet.
func test_the_stream_of_a_drought_reaches_the_outlet() -> void:
	var bed: Surface = Surface.new(_model, ["Bed"])
	for step: int in 25:
		var z: float = 30.0 + step * 0.15
		var lowest: float = INF
		for across: int in 27:
			lowest = minf(lowest, bed.hit(Vector3(-2.95 + across * 0.1, -0.6, z), Vector3.DOWN).y)
		assert_lt(lowest, BALANCE.water_level_drought_m - 0.08, "the bed at z = %.2f" % z)
	for step: int in 12:
		var x: float = -2.4 - step * 0.1
		assert_lt(bed.hit(Vector3(x, -0.6, OUTLET_Z), Vector3.DOWN).y, BALANCE.water_level_drought_m - 0.05, "the bed at x = %.2f" % x)


## Under the mouth of the entrance tunnel the canal ends in a wall, without any opening.
func test_the_canal_ends_in_a_wall_below_the_entrance_tunnel() -> void:
	for row: int in 13:
		for column: int in 29:
			var from: Vector3 = Vector3(-2.8 + column * 0.2, -1.35 + row * 0.12, 35.0)
			var at: Vector3 = _drawn.hit(from, Vector3.BACK)
			# The beams of the deck lie on it.
			var nearest: float = 0.25 if absf(from.x) < 1.5 and from.y > -0.1 else STANDS_OUT_M
			assert_between(at.z, TUNNEL_END_Z - nearest, TUNNEL_END_Z + 0.03, "wall behind %s" % from)


func test_the_open_leaf_is_hidden_by_the_wall_and_its_wheels_have_rolled() -> void:
	var gate: FootbridgeGate = _zone.get_node("Props/Gate")
	QuestState.learn(FootbridgeGate.FACT)
	for _tick: int in 600:
		await wait_physics_frames(1)
		if gate.is_open():
			break
	assert_true(gate.is_open())
	var leaf: Node3D = gate.get_node("Leaf")
	for wheel: MeshInstance3D in [leaf.get_node("WheelLeft"), leaf.get_node("WheelRight")]:
		assert_almost_eq(-wheel.rotation.z * gate.wheel_radius_m, leaf.position.x, 0.001, "way of %s" % wheel.name)
	var bars: MeshInstance3D = leaf.get_node("Bars")
	var box: AABB = bars.global_transform * bars.get_aabb()
	for step: int in 400:
		var place: Vector3 = box.position + box.size * Vector3((step % 20) / 19.0, (step / 20) / 19.0, 0.5)
		assert_between(_masonry.hit(Vector3(place.x, place.y, 30.0), Vector3.FORWARD).z, box.end.z, 29.3, "in front of %s" % place)
		assert_between(_masonry.hit(Vector3(place.x, place.y, 28.0), Vector3.BACK).z, 28.7, box.position.z, "behind %s" % place)


func _views() -> Array[Node]:
	return _model.find_children("*", "MeshInstance3D", true, false)


func _is_in_the_outlet(side: float, y: float, z: float) -> bool:
	return side < 0.0 and Vector2(z - OUTLET_Z, maxf(y - OUTLET_SPRING_Y, 0.0)).length() < OUTLET_HALF + 0.05


func _can_stand(feet: Vector3) -> bool:
	var body: CapsuleShape3D = CapsuleShape3D.new()
	body.radius = BODY_RADIUS
	body.height = BALANCE.stand_height_m - 0.04
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = body
	query.transform.origin = feet + Vector3.UP * (BALANCE.stand_height_m * 0.5 + 0.02)
	query.collision_mask = 1
	var below: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(feet + Vector3.UP * 0.2, feet + Vector3.DOWN * 0.1, 1)
	return not _space.intersect_ray(below).is_empty() and _space.intersect_shape(query, 1).is_empty()


## Whether something is drawn deeper in a standing body than a decoration may stand out.
func _is_touched(feet: Vector3) -> bool:
	for step: int in 9:
		var middle: Vector3 = feet + Vector3.UP * (0.08 + step * 0.19)
		for turn: int in 12:
			var way: Vector3 = Vector3.RIGHT.rotated(Vector3.UP, turn * TAU / 12.0)
			if middle.distance_to(_drawn.hit(middle, way)) < BODY_RADIUS - STANDS_OUT_M:
				return true
	return false


## Whether a ray gets out of the chamber by one of its two ways, before it meets something at `at`.
func _leaves(eye: Vector3, way: Vector3, at: Vector3) -> bool:
	if way.z > 0.0:
		var mouth: Vector3 = eye + way * ((TUNNEL_END_Z - eye.z) / way.z)
		if absf(mouth.x) < 2.0 and mouth.y > DECK_Y - 0.01 and mouth.y < 3.3 and eye.distance_to(mouth) < eye.distance_to(at) + 0.05:
			return true
	if eye.z < STUB_Z:
		return way.z < 0.0 or eye.distance_to(_stub.hit(eye, way)) < eye.distance_to(at)
	if way.z >= 0.0:
		return false
	var stub: Vector3 = eye + way * ((STUB_Z - eye.z) / way.z)
	return Vector2(stub.x, maxf(stub.y - DECK_Y, 0.0)).length() < STUB_RADIUS + 0.03 and eye.distance_to(stub) < eye.distance_to(at) + 0.05
