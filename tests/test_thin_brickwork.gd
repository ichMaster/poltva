extends LevelWalkTest
## The thin brickwork at the end of the corridor behind zone 5. From the hall nothing tells that there
## is a way: no body and no ray gets through. In the corridor it is dark, and no prompt says what to do.
## She breaks it with her own blows of the wrench, and then it stays open, also after a failure and in a
## loaded game.

const SOLID: int = 1 | 2
## The face of the wall, and how deep something that closes the opening may lie in it.
const WALL_Z: float = -22.5
const DEEPEST_M: float = 0.2
## The opening with a strip around it, along x and y.
const OPENING: Rect2 = Rect2(-8.05, 3.05, 1.3, 2.15)
## The grid of the places in the hall, and how many rays go from each of them.
const PLACES_M: Vector2 = Vector2(0.75, 0.9)
const RAYS: int = 60
const FINE_M: float = 0.03
## The farthest place of zone 5 from both of its ends, as in test_level_escape.gd.
const MIDDLE: Vector3 = Vector3(0.0, BED_Y, -52.8)
## How far a brick may lie from the wall and to both sides, and how high.
const HEAP: Vector3 = Vector3(1.4, 0.3, 2.05)
## Eyes before the brickwork and where they look: at the same height.
const EYES_Y: float = 4.7
## So far from the brickwork nothing gives light.
const DARK_M: float = 12.0

var brickwork: ThinBrickwork
var _file: String = ScratchFiles.path_of("thin_brickwork.json")
var _falls: Array[Vector3] = []


func before_each() -> void:
	super()
	_find_brickwork()


func after_each() -> void:
	super()
	SaveGame.delete(_file)
	QuestState.save_file = ""
	QuestState.prepare_new_game()
	QuestState.start_level(Transform3D.IDENTITY)


func _find_brickwork() -> void:
	brickwork = thin_brickwork()
	_falls.clear()
	brickwork.fell.connect(func(place: Vector3) -> void: _falls.append(place))


# --- Helpers ------------------------------------------------------------------------------


## Where her eyes can be in the hall: upright on everything that is solid and dry, and at the
## surface of the water.
func _eyes_in_hall() -> PackedVector3Array:
	var result: PackedVector3Array = []
	var space: PhysicsDirectSpaceState3D = level.get_world_3d().direct_space_state
	var water: float = WaterSystem.get_height()
	var z: float = WALL_Z + 0.35
	while z < -WALL_Z:
		var x: float = -8.4
		while x < 8.5:
			var from_y: float = 14.0
			while from_y > -1.5:
				var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
					Vector3(x, from_y, z), Vector3(x, -3.0, z), SOLID)
				var hit: Dictionary = space.intersect_ray(ray)
				if hit.is_empty():
					break
				var feet: float = (hit["position"] as Vector3).y
				if (hit["normal"] as Vector3).y > 0.7:
					result.append(Vector3(x, maxf(feet + BALANCE.stand_height_m - 0.1, water + BALANCE.swim_eyes_m), z))
				from_y = feet - 0.5
			x += PLACES_M.x
		z += PLACES_M.y
	return result


## The faces that are drawn around the opening.
func _drawn_faces() -> TriangleMesh:
	var around: AABB = AABB(Vector3(OPENING.position.x, OPENING.position.y, WALL_Z - 0.6), Vector3(OPENING.size.x, OPENING.size.y, 1.2)).grow(0.4)
	var faces: PackedVector3Array = []
	for node: Node in level.find_children("*", "MeshInstance3D", true, false):
		var part: MeshInstance3D = node
		if part.mesh != null and part.is_visible_in_tree() and (part.global_transform * part.get_aabb()).intersects(around):
			faces.append_array(part.global_transform * part.mesh.get_faces())
	var result: TriangleMesh = TriangleMesh.new()
	assert_true(result.create_from_faces(faces))
	return result


## True if something drawn closes the way from a place in the hall to a point behind the opening. A
## face is seen only from its front.
func _is_covered(eyes: Vector3, point: Vector3, faces: TriangleMesh) -> bool:
	var direction: Vector3 = eyes.direction_to(point)
	var from: Vector3 = eyes
	if eyes.z > WALL_Z + 1.0:
		from = eyes.lerp(point, inverse_lerp(eyes.z, point.z, WALL_Z + 1.0))
	for step: int in 12:
		var hit: Dictionary = faces.intersect_segment(from, point)
		if hit.is_empty():
			return false
		if (hit["normal"] as Vector3).dot(direction) < 0.0:
			return true
		from = (hit["position"] as Vector3) + direction * 0.001
	return false


## A point on the inner side of what closes the opening.
func _behind(share: Vector2) -> Vector3:
	var place: Vector2 = OPENING.position + OPENING.size * share
	return Vector3(place.x, place.y, WALL_Z - DEEPEST_M)


func _go_to_brickwork(yaw_off: float = 0.0) -> void:
	player.place_at(CORRIDOR_END, PI + yaw_off)
	await wait_physics_frames(5)


## She breaks it with as many blows as it needs.
func _break() -> void:
	await _strike_until(brickwork.is_open)


## The next part falls.
func _strike_once() -> void:
	var share: float = brickwork.get_open_share()
	await _strike_until(func() -> bool: return brickwork.get_open_share() > share)


func _strike_until(is_done: Callable) -> void:
	var result: WalkResult = await walker.walk([WalkStep.strike(ON_BRICKWORK, is_done)] as Array[WalkStep])
	assert_true(result.is_ok(), result.describe())


## A single click, whatever comes of it. The names of what is heard while a blow lasts.
func _click(place: Vector3) -> Array[StringName]:
	var heard: Array[StringName] = []
	var note: Callable = func(sound: StringName) -> void: heard.append(sound)
	var weapons: PlayerWeapons = player.get_node("Camera/Weapons")
	weapons.sounded.connect(note)
	await _push(MOUSE_BUTTON_RIGHT, place)
	weapons.sounded.disconnect(note)
	return heard


func _push(button: MouseButton, place: Vector3) -> void:
	var way: Vector3 = place - player.get_eyes()
	player.turn_to(atan2(-way.x, -way.z), atan2(way.y, Vector2(way.x, way.z).length()))
	for pressed: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = button
		event.pressed = pressed
		Input.parse_input_event(event)
	Input.flush_buffered_events()
	await wait_physics_frames(60)


func _is_shown(part: StringName) -> bool:
	return (brickwork.find_child(part, true, false) as Node3D).visible


func _load_the_level_again(as_new: bool = false) -> void:
	walker.free()
	player.free()
	level.free()
	if as_new:
		QuestState.prepare_new_game()
	else:
		assert_true(QuestState.prepare_saved_game())
	before_each()


func _assert_closed(when: String) -> void:
	assert_false(brickwork.is_open(), when)
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		CORRIDOR_END + Vector3.UP * 1.5, CORRIDOR_END + Vector3(0.0, 1.5, 3.0), SOLID)
	assert_false(level.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(), when)
	for part: StringName in ThinBrickwork.PARTS:
		assert_true((brickwork.find_child(part, true, false) as Node3D).visible, "%s: %s stands" % [when, part])


func _assert_open(when: String) -> void:
	assert_true(brickwork.is_open(), when)
	assert_eq(brickwork.get_open_share(), 1.0, when)
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		CORRIDOR_END + Vector3.UP * 1.5, CORRIDOR_END + Vector3(0.0, 1.5, 3.0), SOLID)
	assert_true(level.get_world_3d().direct_space_state.intersect_ray(ray).is_empty(), when)
	for part: StringName in ThinBrickwork.PARTS:
		assert_false((brickwork.find_child(part, true, false) as Node3D).visible, "%s: %s is gone" % [when, part])


# --- From the hall ------------------------------------------------------------------------


func test_from_the_hall_nobody_sees_through_it() -> void:
	var random: RandomNumberGenerator = RandomNumberGenerator.new()
	random.seed = 7
	var faces: TriangleMesh = _drawn_faces()
	var space: PhysicsDirectSpaceState3D = level.get_world_3d().direct_space_state
	for state: WaterSystem.State in [DROUGHT, WORKING, SURGE] as Array[WaterSystem.State]:
		WaterSystem.set_state_immediately(state)
		await wait_physics_frames(3)
		var title: String = WaterSystem.State.keys()[state]
		var eyes: PackedVector3Array = _eyes_in_hall()
		var seen: PackedStringArray = []
		var through: PackedStringArray = []
		for number: int in eyes.size():
			var from: Vector3 = eyes[number]
			for ray_number: int in RAYS:
				var point: Vector3 = _behind(Vector2(random.randf(), random.randf()))
				if not _is_covered(from, point, faces):
					seen.append("%.2v from %.1v" % [point, from])
			var middle: Vector3 = _behind(Vector2(random.randf_range(0.05, 0.95), random.randf_range(0.05, 0.95)))
			var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, middle + Vector3(0, 0, -0.3), SOLID)
			if space.intersect_ray(ray).is_empty():
				through.append("%.1v" % from)
		gut.p("%s: %d places" % [title, eyes.size()])
		assert_gt(eyes.size(), 500, title)
		assert_eq(seen.size(), 0, "%s: seen %s" % [title, seen.slice(0, 5)])
		assert_eq(through.size(), 0, "%s: a ray goes through from %s" % [title, through.slice(0, 5)])


## A crack is narrow, so here the rays are close together. From below on the quay and the bed, from
## beside it along the wall, from the lowest tier, from far away, and with the eyes in a surge.
func test_there_is_no_crack_at_its_edge() -> void:
	var faces: TriangleMesh = _drawn_faces()
	for eyes: Vector3 in [
		Vector3(-7.4, 1.9, -21.9), Vector3(-8.3, 1.9, -22.1), Vector3(-6.0, 1.9, -22.1), Vector3(-4.2, 1.9, -20.3),
		Vector3(-1.9, 0.2, -22.0), Vector3(-7.4, 2.7, -22.0), Vector3(-5.2, 4.0, -18.0), Vector3(-2.7, 7.2, -20.0),
		Vector3(-2.7, 10.4, -20.0), Vector3(3.0, 4.0, -18.0), Vector3(-7.4, 1.9, 10.0), Vector3(0.0, 1.9, 21.4),
	] as Array[Vector3]:
		var cracks: PackedStringArray = []
		var y: float = 0.0
		while y <= 1.0:
			var x: float = 0.0
			while x <= 1.0:
				var point: Vector3 = _behind(Vector2(x, y))
				if not _is_covered(eyes, point, faces):
					cracks.append("%.2v" % point)
				x += FINE_M / OPENING.size.x
			y += FINE_M / OPENING.size.y
		assert_eq(cracks.size(), 0, "from %.1v: %s" % [eyes, cracks.slice(0, 5)])


## Her own reach and her own prompt, from everywhere near the wall and in every direction to it.
func test_from_the_hall_there_is_no_prompt() -> void:
	var reach: PlayerReach = player.get_node("%Reach")
	player.set_physics_process(false)
	for state: WaterSystem.State in [DROUGHT, WORKING, SURGE] as Array[WaterSystem.State]:
		WaterSystem.set_state_immediately(state)
		await wait_physics_frames(3)
		var tried: int = 0
		var found: int = 0
		for x: float in [-8.3, -7.9, -7.4, -6.9, -6.5]:
			for z: float in [-22.15, -21.7, -21.0]:
				for eyes_y: float in [1.9, WaterSystem.get_height() + BALANCE.swim_eyes_m, 4.0, 4.7]:
					var eyes: Vector3 = Vector3(x, eyes_y, z)
					for across: float in [-0.5, -0.25, 0.0, 0.25, 0.5]:
						for up: float in [-0.95, -0.5, 0.0, 0.5, 0.95]:
							var aim: Vector3 = brickwork.to_global(Vector3(across, 1.0 + up, -0.24))
							reach.look(eyes, eyes.direction_to(aim), BALANCE.reach_m)
							tried += 1
							found += int(reach.get_target() != null or reach.visible)
		assert_gt(tried, 1000)
		assert_eq(found, 0, "%s: nothing to use" % WaterSystem.State.keys()[state])


func test_no_body_gets_through_from_the_hall() -> void:
	var body: CharacterBody3D = CharacterBody3D.new()
	var shape: CollisionShape3D = CollisionShape3D.new()
	var capsule: CapsuleShape3D = CapsuleShape3D.new()
	capsule.radius = 0.15
	capsule.height = 0.4
	shape.shape = capsule
	body.add_child(shape)
	body.collision_mask = SOLID
	body.motion_mode = CharacterBody3D.MOTION_MODE_FLOATING
	level.add_child(body)
	await wait_physics_frames(2)
	for x: float in [-8.0, -7.7, -7.4, -7.1, -6.8]:
		for y: float in [3.2, 3.6, 4.1, 4.6, 5.0]:
			body.position = Vector3(x, y, WALL_Z + 1.0)
			var hit: KinematicCollision3D = body.move_and_collide(Vector3(0.0, 0.0, -3.0))
			assert_not_null(hit, "at x %.1f, y %.1f" % [x, y])
			assert_gt(body.position.z, WALL_Z - 0.1, "at x %.1f, y %.1f" % [x, y])


## In the station she keeps the wrench down, and from the water she has no hand free.
func test_from_the_hall_she_cannot_strike_it() -> void:
	player.place_at(Vector3(-7.4, QUAY_Y, -21.9))
	await wait_physics_frames(40)
	assert_does_not_have(await _click(Vector3(-7.4, 3.4, WALL_Z)), &"wrench_swing", "on the quay")
	WaterSystem.set_state_immediately(SURGE)
	player.place_at(Vector3(-7.4, AFLOAT_Y, -21.9))
	await wait_physics_frames(40)
	assert_does_not_have(await _click(Vector3(-7.4, 3.4, WALL_Z)), &"wrench_swing", "in the water")
	_assert_closed("nothing has touched it")


## The lamps of the zones behind the end walls do not shine on the walls of the hall, and so they take
## none of the 8 places that a mesh has for its lamps. The lamp behind the brickwork had such a place,
## and without it a lantern that somebody carries lit one part of the wall and not the next.
func test_lamps_of_other_zones_take_no_place_on_the_walls_of_the_hall() -> void:
	var shell: Array[Node] = level.find_children("HallShell*", "MeshInstance3D", true, false)
	assert_gt(shell.size(), 10)
	var lights: Array[Node] = level.find_children("*", "OmniLight3D", true, false)
	for part: MeshInstance3D in shell:
		for light: OmniLight3D in lights:
			var shines: bool = light.light_cull_mask & part.layers != 0
			assert_eq(shines, not light is ZoneLamp, "%s on %s" % [light.get_path(), part.name])


# --- From the corridor --------------------------------------------------------------------


## She comes out of the dark, and only her own lamp shows her the wall. The lamps of the hall are on the other
## side of it. One lamp of zone 5 is nearer than DARK_M in a straight line: it hangs down in the shaft of the
## rungs, and nothing of its light comes up here.
func test_no_lamp_burns_near_it() -> void:
	var lit_places: Array[Vector3] = [CORRIDOR_BEND + Vector3.UP * 0.05, CORRIDOR_BEND + Vector3.UP * 2.0]
	for y: float in [3.2, 4.1, 5.0]:
		for x: float in [-7.9, -7.4, -6.9]:
			for z: float in [-22.8, -24.0, -25.5, -26.8]:
				lit_places.append(Vector3(x, y, z))
	var tried: int = 0
	var near: Array[String] = []
	for lamp: Light3D in level.find_children("*", "Light3D", true, false):
		if lamp is DirectionalLight3D or lamp.global_position.z > WALL_Z or player.is_ancestor_of(lamp):
			continue
		tried += 1
		if lamp.global_position.distance_to(ON_BRICKWORK) >= DARK_M:
			continue
		near.append(str(level.get_path_to(lamp)))
		assert_lt(lamp.global_position.y, CORRIDOR_END.y - 1.0, "%s hangs below the corridor" % lamp.name)
		var reach_m: float = (lamp as OmniLight3D).omni_range
		for place: Vector3 in lit_places:
			var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(lamp.global_position, place, SOLID)
			var is_dark: bool = lamp.global_position.distance_to(place) > reach_m or not level.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()
			assert_true(is_dark, "%s does not light %.1v" % [lamp.name, place])
	assert_gt(tried, 10)
	assert_eq(near, ["WalledUpPassage/Lights/InShaft"] as Array[String])


## No text anywhere in the corridor tells what to do, and E does nothing.
func test_nothing_tells_her_that_it_can_be_broken() -> void:
	var label: Label = player.get_node("%Reach")
	for z: float in [-27.6, -26.0, -24.6, -23.6, -23.05]:
		for x: float in [-7.7, -7.4, -7.1]:
			player.place_at(Vector3(x, CORRIDOR_END.y, z), PI)
			for up: float in [-0.9, -0.3, 0.0]:
				player.turn_to(PI, up)
				await wait_physics_frames(3)
				assert_null(player.get_target(), "at x %.1f, z %.1f" % [x, z])
				assert_false(label.visible, "at x %.1f, z %.1f" % [x, z])
	await _go_to_brickwork()
	for pressed: bool in [true, false, true, false]:
		var event: InputEventAction = InputEventAction.new()
		event.action = &"interact"
		event.pressed = pressed
		Input.parse_input_event(event)
		Input.flush_buffered_events()
		await wait_physics_frames(60)
	assert_eq(brickwork.get_open_share(), 0.0, "E does nothing")
	_assert_closed("after E")


## What stands around it is as hard as every wall.
func test_a_blow_beside_it_does_nothing() -> void:
	await _go_to_brickwork()
	for place: Vector3 in [Vector3(-8.0, 4.6, -23.4), Vector3(-6.8, 4.6, -23.4), Vector3(-7.4, 5.35, -22.75), Vector3(-7.4, 3.1, -23.2)] as Array[Vector3]:
		assert_eq(await _click(place), [&"wrench_swing", &"wrench_wall"] as Array[StringName], "the usual sounds at %.1v" % place)
		assert_eq(brickwork.get_open_share(), 0.0, "at %.1v" % place)
	assert_eq(_falls.size(), 0)
	_assert_closed("struck beside it")


## The first blow shows that it works: bricks and the sailcloth fall, and the hall is seen through the hole.
func test_one_blow_opens_a_part() -> void:
	await _go_to_brickwork()
	var cloth: Node3D = brickwork.find_child("Cloth", true, false)
	assert_true(cloth.visible)
	await _strike_once()
	assert_eq(ThinBrickwork.PARTS.map(_is_shown), [false, true, true])
	assert_false(brickwork.is_open(), "she cannot go through")
	assert_eq(_falls.size(), 1)
	assert_true(await wait_until(func() -> bool: return not brickwork.is_physics_processing(), 5.0), "everything lies still")
	assert_false(cloth.visible)
	assert_true((brickwork.find_child("ClothFallen", true, false) as Node3D).visible)
	# From her eyes far into the hall, past everything that is drawn.
	var faces: TriangleMesh = _drawn_faces()
	var seen: int = 0
	for across: float in [-0.25, 0.0, 0.25]:
		for up: float in [-0.2, 0.0, 0.2]:
			seen += int(faces.intersect_segment(player.get_eyes(), Vector3(-7.4 + across, EYES_Y + up, WALL_Z + 0.5)).is_empty())
	assert_gt(seen, 5, "of 9 places in the hole")
	var body: WalkResult = await walker.walk([WalkStep.to(BELOW_CORRIDOR).at_any_height()] as Array[WalkStep])
	assert_false(body.is_ok(), "what is left of it holds her back")
	assert_lt(player.global_position.z, WALL_Z)


func test_she_breaks_it_with_three_blows_and_drops_onto_the_quay() -> void:
	var weapons: PlayerWeapons = player.get_node("Camera/Weapons")
	var heard: Array[StringName] = []
	weapons.sounded.connect(func(sound: StringName) -> void: heard.append(sound))
	await _go_to_brickwork()
	var parts_gone: Array[int] = [0]
	var breaks: WalkResult = await walker.walk([WalkStep.strike(ON_BRICKWORK, func() -> bool:
		var gone: int = ThinBrickwork.PARTS.filter(func(part: StringName) -> bool: return not _is_shown(part)).size()
		if gone != parts_gone[-1]:
			parts_gone.append(gone)
		return brickwork.is_open())] as Array[WalkStep])
	assert_true(breaks.is_ok(), breaks.describe())
	gut.p("broken after %.2f s" % breaks.seconds)
	assert_lt(breaks.seconds, 3.0)
	assert_eq(parts_gone, [0, 1, 2, 3] as Array[int], "a piece falls with every blow")
	assert_eq(heard.count(&"wrench_swing"), BALANCE.brickwork_blows)
	assert_eq(heard.count(&"wrench_wall"), BALANCE.brickwork_blows)
	assert_eq(_falls.size(), 1, "it is told once")
	assert_almost_eq(_falls[0], Vector3(-7.4, 4.1, WALL_Z), Vector3.ONE * 0.1)
	_assert_open("broken")
	var failures: Array[StringName] = []
	player.player_failed.connect(func(cause: StringName) -> void: failures.append(cause))
	var steps: Array[WalkStep] = corridor_to_hall()
	steps.append(WalkStep.wait(1.5))
	var down: WalkResult = await walker.walk(steps)
	assert_true(down.is_ok(), down.describe())
	assert_almost_eq(player.global_position.y, QUAY_Y, 0.05)
	assert_eq(failures, [] as Array[StringName], "the drop hurts nobody")
	assert_eq(heard.count(&"wrench_swing"), BALANCE.brickwork_blows, "no blow afterwards")


func test_it_can_be_broken_from_the_whole_width_and_from_two_steps_away() -> void:
	var shares: Array[float] = [0.0]
	for place: Vector3 in [Vector3(-7.7, 3.1, -23.05), Vector3(-7.1, 3.1, -23.05), Vector3(-7.4, 3.1, -24.3)] as Array[Vector3]:
		player.place_at(place, PI)
		await wait_physics_frames(5)
		await _click(player.get_eyes() + Vector3(0.0, 0.0, 1.0))
		assert_gt(brickwork.get_open_share(), shares[-1], "from %.2v" % place)
		shares.append(brickwork.get_open_share())
	assert_true(brickwork.is_open())


## In a surge the corridor stays above the water, and nobody follows her there. However long she looks at the
## wall, nothing happens to her.
func test_nothing_forces_her_to_be_quick_before_it() -> void:
	assert_gt(CORRIDOR_END.y, BALANCE.water_level_surge_m)
	var failures: Array[StringName] = []
	player.player_failed.connect(func(cause: StringName) -> void: failures.append(cause))
	var waits: WalkResult = await walk(SURGE, CORRIDOR_END, [WalkStep.wait(120.0)])
	assert_true(waits.is_ok(), waits.describe())
	assert_eq(waits.under_water_s, 0.0)
	assert_eq(waits.motions, [Player.Motion.WALK] as Array[Player.Motion])
	assert_eq(failures, [] as Array[StringName])
	_assert_closed("she has only looked at it")


## The way from the place of zone 5 from which both ends are farthest, with the water rising from the
## first step on. She walks, although she could run.
func test_from_the_farthest_place_she_is_out_before_the_water_stands() -> void:
	WaterSystem.set_state_immediately(DROUGHT)
	player.place_at(MIDDLE)
	WaterSystem.request_state(SURGE)
	var up: WalkResult = await walker.walk(passage_to_hall_end(MIDDLE.z))
	assert_true(up.is_ok(), up.describe())
	var steps: Array[WalkStep] = corridor_to_hall()
	var quay: WalkStep = steps.pop_back()
	var broken: WalkResult = await walker.walk(steps)
	assert_true(broken.is_ok(), broken.describe())
	var down: WalkResult = await walker.walk([quay] as Array[WalkStep])
	assert_true(down.is_ok(), down.describe())
	gut.p("up the rungs after %.1f s, the brickwork is open after %.1f s, down in the hall after %.1f s" % [
		up.seconds, up.seconds + broken.seconds, up.seconds + broken.seconds + down.seconds])
	assert_lt(up.seconds, BALANCE.water_transition_s, "she is above the water before it stands")
	assert_lt(up.seconds + broken.seconds, BALANCE.water_transition_s, "and the way is open before that")
	assert_eq(up.under_water_s + broken.under_water_s, 0.0, "her eyes stay above the water")
	assert_lt(down.under_water_s, BALANCE.air_s)


# --- What falls ---------------------------------------------------------------------------


func test_the_bricks_come_to_rest_at_the_foot_of_the_wall(state: int = use_parameters([DROUGHT, WORKING, SURGE])) -> void:
	WaterSystem.set_state_immediately(state as WaterSystem.State)
	await _go_to_brickwork()
	await _break()
	assert_true(await wait_until(func() -> bool: return not brickwork.is_physics_processing(), 10.0), "everything lies still")
	var count: int = 0
	for part: Array in brickwork._bricks:
		assert_gt(part.size(), 5, "every blow brings some down")
		for brick: ThinBrickwork.Falling in part:
			count += 1
			var place: Vector3 = brickwork.to_global(Vector3(brick.to.x, brick.y, brick.to.z))
			assert_between(place.x, -7.4 - HEAP.x, -7.4 + HEAP.x)
			assert_between(place.z, WALL_Z + 0.1, WALL_Z + HEAP.z)
			assert_between(place.y, QUAY_Y, QUAY_Y + HEAP.y, "on the quay")
	assert_eq(count, (brickwork.get_node("Bricks") as MultiMeshInstance3D).multimesh.instance_count)
	# Nothing of the heap is solid: the quay below is as it was.
	for x: float in [-8.4, -7.9, -7.4, -6.9, -6.4]:
		for z: float in [-22.2, -21.7, -21.0]:
			var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(Vector3(x, 2.0, z), Vector3(x, -1.0, z), SOLID)
			var hit: Dictionary = level.get_world_3d().direct_space_state.intersect_ray(ray)
			assert_almost_eq((hit["position"] as Vector3).y, QUAY_Y, 0.05, "the quay at x %.1f, z %.1f" % [x, z])


# --- Afterwards ---------------------------------------------------------------------------


func test_it_stays_open_after_a_failure() -> void:
	QuestState.set_checkpoint(4, Transform3D(Basis.IDENTITY, END_BRIDGE))
	await _go_to_brickwork()
	await _break()
	player.player_failed.emit(&"drowned")
	QuestState.report_failure(&"drowned")
	await wait_physics_frames(5)
	assert_lt(player.global_position.distance_to(END_BRIDGE), 0.5, "she is back at the checkpoint")
	_assert_open("after a failure")


## She fails between two blows. What has fallen is not put back, and she goes on where she had begun.
func test_a_broken_part_stays_out_after_a_failure() -> void:
	QuestState.set_checkpoint(4, Transform3D(Basis.IDENTITY, END_BRIDGE))
	await _go_to_brickwork()
	await _strike_once()
	QuestState.report_failure(&"drowned")
	await wait_physics_frames(60)
	assert_eq(ThinBrickwork.PARTS.map(_is_shown), [false, true, true])
	assert_false(brickwork.is_open(), "it does not break on by itself")
	await _go_to_brickwork()
	await _break()
	_assert_open("she has come back")


## A blow that has begun does not land any more when she is brought back.
func test_nobody_hears_her_strike_where_she_is_brought_back() -> void:
	await _go_to_brickwork()
	var sounds: Array[StringName] = []
	(player.get_node("Camera/Weapons") as PlayerWeapons).sounded.connect(func(sound: StringName) -> void: sounds.append(sound))
	var swings: WalkResult = await walker.walk([WalkStep.strike(ON_BRICKWORK, func() -> bool: return &"wrench_swing" in sounds)] as Array[WalkStep])
	assert_true(swings.is_ok(), swings.describe())
	sounds.clear()
	QuestState.checkpoint_restored.emit(4, Transform3D(Basis.IDENTITY, END_BRIDGE))
	await wait_physics_frames(ceili(BALANCE.wrench_swing_s * 2.0 * Engine.physics_ticks_per_second))
	assert_eq(sounds, [] as Array[StringName])
	assert_eq(brickwork.get_open_share(), 0.0)


## Weapons do not fire in the station, and not into it either: not through the open way, and not through the
## first hole.
func test_she_does_not_shoot_through_it_into_the_hall() -> void:
	var weapons: PlayerWeapons = player.get_node("Camera/Weapons")
	weapons.set_harpoons(3)
	await _go_to_brickwork()
	await _strike_once()
	for what: String in ["through the hole", "through the open way"]:
		await _push(MOUSE_BUTTON_LEFT, Vector3(-7.4, 4.6, -10.0))
		await _push(MOUSE_BUTTON_LEFT, Vector3(-7.0, 1.3, -10.0) if brickwork.is_open() else Vector3(-7.4, 4.6, -10.0))
		assert_true(weapons.is_gun_out())
		assert_eq(weapons.get_harpoons(), 3, what)
		if not brickwork.is_open():
			await _break()
	await _push(MOUSE_BUTTON_LEFT, player.get_eyes() + Vector3(0.0, 0.0, -4.0))
	assert_eq(weapons.get_harpoons(), 2, "back into the corridor")


## It would hang in the air when the bricks are gone.
func test_a_harpoon_in_it_falls_down_with_the_first_bricks() -> void:
	var weapons: PlayerWeapons = player.get_node("Camera/Weapons")
	weapons.set_harpoons(3)
	await _go_to_brickwork()
	await _push(MOUSE_BUTTON_LEFT, ON_BRICKWORK)
	await _push(MOUSE_BUTTON_LEFT, ON_BRICKWORK)
	assert_eq(weapons.get_harpoons(), 2)
	var harpoon: Harpoon = weapons.find_children("*", "Harpoon", false, false).filter(func(each: Harpoon) -> bool: return each.is_out())[0]
	assert_true(harpoon.is_stuck())
	assert_almost_eq(harpoon.global_position.y, ON_BRICKWORK.y, 0.3)
	await _strike_once()
	await wait_physics_frames(90)
	assert_almost_eq(harpoon.global_position.y, CORRIDOR_END.y, 0.1, "it lies on the floor of the corridor")


func test_it_stays_open_in_a_loaded_game() -> void:
	QuestState.save_file = _file
	QuestState.begin_stage(3)
	assert_does_not_have(SaveGame.read_from(_file).things_taken, SaveGame.name_of(brickwork))
	_load_the_level_again()
	_assert_closed("nobody has touched it")
	await _go_to_brickwork()
	await _break()
	QuestState.begin_stage(4)
	assert_has(SaveGame.read_from(_file).things_taken, SaveGame.name_of(brickwork))

	_load_the_level_again()
	await wait_physics_frames(2)
	_assert_open("in a loaded game")
	assert_eq(_falls.size(), 0, "nothing falls again")
	assert_false(brickwork.is_physics_processing(), "the bricks lie there")
	for part: Array in brickwork._bricks:
		for brick: ThinBrickwork.Falling in part:
			assert_eq(brick.y, brick.to.y)
	player.place_at(CORRIDOR_END)
	var down: WalkResult = await walker.walk(corridor_to_hall())
	assert_true(down.is_ok(), down.describe())
	# And the next checkpoint writes the same again, once.
	QuestState.save_game()
	assert_eq(SaveGame.read_from(_file).things_taken.count(SaveGame.name_of(brickwork)), 1)

	_load_the_level_again(true)
	_assert_closed("in a new game")


## Only the open way is saved. She always has the wrench, so a whole wall shuts nobody in.
func test_a_wall_with_a_hole_is_whole_again_in_a_loaded_game() -> void:
	QuestState.save_file = _file
	await _go_to_brickwork()
	await _strike_once()
	QuestState.begin_stage(4)
	assert_does_not_have(SaveGame.read_from(_file).things_taken, SaveGame.name_of(brickwork))
	_load_the_level_again()
	_assert_closed("in a loaded game")
	assert_true((brickwork.find_child("Cloth", true, false) as Node3D).visible)
	await _go_to_brickwork()
	await _break()
	_assert_open("and she breaks it again")


# --- In a surge ---------------------------------------------------------------------------


## The end of the way back after the choice: she jumps into deep water in the dark. The upright ladder to the
## middle tier is four metres away, and nothing between the bricks, the cloth and the wall holds her.
func test_in_a_surge_she_swims_from_the_hole_to_the_ladder() -> void:
	WaterSystem.set_state_immediately(SURGE)
	(level.find_children("*", "LightGrid", true, false)[0] as LightGrid).skip_to_failed()
	var failures: Array[StringName] = []
	player.player_failed.connect(func(cause: StringName) -> void: failures.append(cause))
	await _go_to_brickwork()
	await _break()
	for beside: float in [0.0, -0.35, 0.35]:
		player.place_at(CORRIDOR_END + Vector3(beside, 0.0, 0.0), PI)
		var out: WalkResult = await walker.walk([WalkStep.to(Vector3(CORRIDOR_END.x + beside, CORRIDOR_END.y, -23.0))] as Array[WalkStep])
		assert_true(out.is_ok(), out.describe())
		var swims: WalkResult = await walker.walk([
			WalkStep.to(BELOW_CORRIDOR + Vector3(beside, 0.0, 0.0)).at_any_height(),
			WalkStep.climb_up(rungs(FAR_LONG_LADDER))] as Array[WalkStep])
		assert_true(swims.is_ok(), swims.describe())
		gut.p("%.1f s from the edge to the middle tier, %.1f s of it to the place below the hole" % [swims.seconds, swims.step_seconds[0]])
		assert_eq(swims.motions, [Player.Motion.WALK, Player.Motion.SWIM, Player.Motion.CLIMB, Player.Motion.WALK] as Array[Player.Motion])
		assert_almost_eq(player.global_position.y, MIDDLE_TIER_Y, 0.1)
		assert_lt(swims.seconds, 12.0)
		assert_eq(swims.under_water_s, 0.0, "her eyes stay above the water")
	assert_eq(failures, [] as Array[StringName])
	assert_eq((player.get_node("Condition") as PlayerCondition).get_hits(), 0, "nothing hurts her")


## Nothing but light tells her where the ladder is.
func test_a_lamp_glows_on_beside_the_ladder_after_the_lamps_have_failed() -> void:
	WaterSystem.set_state_immediately(SURGE)
	var grid: LightGrid = level.find_children("*", "LightGrid", true, false)[0]
	grid.skip_to_failed()
	await wait_process_frames(3)
	var top: Vector3 = rungs(FAR_LONG_LADDER).get_landing()
	var near: Array[StationLamp] = []
	for lamp: StationLamp in grid.find_children("*", "StationLamp", true, false):
		if lamp.light.global_position.distance_to(top) < 2.0 and lamp.light.visible and lamp.light.light_energy > 0.0:
			near.append(lamp)
	assert_eq(near.size(), 1)
	assert_gt(near[0].light.global_position.y, BALANCE.water_level_surge_m + 1.0)


# --- The others ---------------------------------------------------------------------------


## Guards, feelers and residents look for their ways with EVERYTHING. The way through the brickwork is
## hers alone, before and after she has broken it.
func test_nobody_else_is_led_through_it() -> void:
	var navigation: LevelNavigation = get_tree().get_first_node_in_group(LevelNavigation.GROUP)
	var drop: RouteLink = level.find_child("DropToHall", true, false)
	assert_true(drop.only_player)
	for is_broken: bool in [false, true]:
		if is_broken:
			await _go_to_brickwork()
			await _break()
		for state: WaterSystem.State in [DROUGHT, WORKING, SURGE] as Array[WaterSystem.State]:
			WaterSystem.set_state_immediately(state)
			await wait_physics_frames(3)
			var title: String = "%s, %s" % [WaterSystem.State.keys()[state], "broken" if is_broken else "closed"]
			var hers: int = LevelNavigation.EVERYTHING | LevelNavigation.HER
			var above: Vector3 = drop.get_from()
			# In a surge one swims over the quay.
			var below: Vector3 = Vector3(drop.get_to().x, maxf(drop.get_to().y, WaterSystem.get_height()), drop.get_to().z)
			assert_false(_goes_through(navigation.find_path(above, below)), title)
			assert_false(_goes_through(navigation.find_path(below, above)), title + ", back")
			assert_true(_goes_through(navigation.find_path(above, below, hers)), title + ": but she is")
			assert_false(_goes_through(navigation.find_path(below, above, hers)), title + ": and only down")


## True if a way leads through the end wall at the opening.
func _goes_through(path: PackedVector3Array) -> bool:
	for index: int in range(1, path.size()):
		var from: Vector3 = path[index - 1]
		var to: Vector3 = path[index]
		if (from.z < WALL_Z) != (to.z < WALL_Z) and absf(from.lerp(to, inverse_lerp(from.z, to.z, WALL_Z)).x + 7.4) < 1.0:
			return true
	return false


## Whoever hunts her sees and shoots only through what is open.
func test_it_hides_her_until_it_is_broken() -> void:
	await _go_to_brickwork()
	var eyes: Vector3 = Vector3(-7.4, 1.9, -17.0)
	var space: PhysicsDirectSpaceState3D = level.get_world_3d().direct_space_state
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(eyes, player.get_eyes() + Vector3.UP * 0.1, SOLID)
	assert_false(space.intersect_ray(ray).is_empty())
	await _break()
	player.place_at(Vector3(-7.4, 3.1, -23.0), PI)
	await wait_physics_frames(2)
	ray.to = player.get_eyes()
	assert_true(space.intersect_ray(ray).is_empty(), "through the hole she can be seen from the quay")
