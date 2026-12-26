extends LevelWalkTest
## The thin brickwork at the end of the corridor behind zone 5. From the hall nothing tells that there
## is a way: no body, no ray and no light gets through, and there is no prompt. From the corridor she
## breaks it with the wrench, and then it stays open, also after a failure and in a loaded game.

const PROMPT: String = "E – Вибити цеглу"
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

var brickwork: ThinBrickwork
var break_it: Interactable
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
	break_it = brickwork.get_node("BreakIt")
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


## She breaks it. The number of physics ticks from the key to the open way.
func _break() -> int:
	var began: int = Engine.get_physics_frames()
	break_it.use(player)
	while not brickwork.is_open() and Engine.get_physics_frames() - began < 600:
		await get_tree().physics_frame
	return Engine.get_physics_frames() - began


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
	assert_false(break_it.enabled, when + ": no prompt any more")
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
		var inside: int = 0
		for number: int in eyes.size():
			var from: Vector3 = eyes[number]
			inside += int(brickwork.behind.has_point(brickwork.to_local(from)))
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
		assert_eq(inside, 0, title + ": no place in the hall counts as behind the brickwork")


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
							var aim: Vector3 = break_it.to_global(Vector3(across, up, 0.0))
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


## The lamp has no shadow, so what it shines on is what counts.
func test_the_lamp_of_the_corridor_lights_nothing_that_is_seen_from_the_hall() -> void:
	var lamp: ZoneLamp = brickwork.lamp
	assert_not_null(lamp)
	WaterSystem.set_state_immediately(DROUGHT)
	for place: Vector3 in [Vector3(-7.4, QUAY_Y, -20.5), Vector3(-2.7, MIDDLE_TIER_Y, -19.5), Vector3(-1.9, BED_Y, -20.3)] as Array[Vector3]:
		player.place_at(place)
		await wait_process_frames(3)
		assert_eq(lamp.light_cull_mask, 0, "she stands at %.1v" % place)
	for place: Vector3 in [CORRIDOR_END, CORRIDOR_BEND, Vector3(-3.0, 3.1, -28.0)] as Array[Vector3]:
		player.place_at(place)
		await wait_process_frames(3)
		assert_eq(lamp.light_cull_mask & 1, 1, "it lights the corridor for her at %.1v" % place)
	# Once it is broken the corridor is lit for whoever looks up from the hall, and only the corridor.
	await _go_to_brickwork()
	await _break()
	player.place_at(Vector3(-7.4, QUAY_Y, -19.5))
	await wait_process_frames(3)
	assert_eq(lamp.light_cull_mask, ThinBrickwork.CORRIDOR_LAYER)
	var lit: PackedStringArray = []
	for node: Node in level.find_children("*", "VisualInstance3D", true, false):
		var seen: VisualInstance3D = node
		if not seen is Light3D and seen.layers & ThinBrickwork.CORRIDOR_LAYER != 0:
			lit.append(seen.name)
			assert_true(brickwork.is_ancestor_of(seen) or (seen.global_transform * seen.get_aabb()).end.z < WALL_Z + 0.05, "%s lies behind the wall" % seen.get_path())
	assert_gt(lit.size(), 3, "%s" % lit)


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


func test_she_breaks_it_with_three_blows_and_drops_onto_the_quay() -> void:
	var weapons: PlayerWeapons = player.get_node("Camera/Weapons")
	var heard: Array[StringName] = []
	weapons.sounded.connect(func(sound: StringName) -> void: heard.append(sound))
	await _go_to_brickwork()
	assert_eq(player.get_target(), break_it, "she looks at it as she comes along the corridor")
	assert_true((player.get_node("%Reach") as Label).visible)
	assert_eq((player.get_node("%Reach") as Label).text, PROMPT)
	var began: Array[int] = []
	break_it.used.connect(func(_user: Node3D) -> void: began.append(Engine.get_physics_frames()))
	var parts_gone: Array[int] = [0]
	var breaks: WalkResult = await walker.walk([WalkStep.use(break_it), WalkStep.wait_until(func() -> bool:
		var gone: int = ThinBrickwork.PARTS.filter(func(part: StringName) -> bool:
			return not (brickwork.find_child(part, true, false) as Node3D).visible).size()
		if gone != parts_gone[-1]:
			parts_gone.append(gone)
		return brickwork.is_open(), 5.0)] as Array[WalkStep])
	var needed_s: float = (Engine.get_physics_frames() - began[0]) / 60.0
	assert_true(breaks.is_ok(), breaks.describe())
	assert_eq(began.size(), 1, "one key is enough")
	gut.p("broken after %.2f s" % needed_s)
	assert_between(needed_s, 1.2, 1.6)
	assert_eq(parts_gone, [0, 1, 2, 3] as Array[int], "a piece falls with every blow")
	assert_eq(heard.count(&"wrench_swing"), BALANCE.brickwork_blows)
	await wait_physics_frames(2)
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
	for place: Vector3 in [Vector3(-7.7, 3.1, -23.05), Vector3(-7.1, 3.1, -23.05), Vector3(-7.4, 3.1, -24.3)] as Array[Vector3]:
		player.place_at(place, PI)
		await wait_physics_frames(5)
		assert_eq(player.get_target(), break_it, "from %.2v" % place)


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


## She fails between two blows. What has begun to fall is not put back.
func test_it_breaks_on_when_she_is_brought_back() -> void:
	QuestState.set_checkpoint(4, Transform3D(Basis.IDENTITY, END_BRIDGE))
	await _go_to_brickwork()
	break_it.use(player)
	await wait_physics_frames(20)
	QuestState.report_failure(&"drowned")
	assert_true(await wait_until(brickwork.is_open, 5.0))
	_assert_open("she is at the checkpoint")


## Her hands stop, although the brickwork goes on.
func test_nobody_hears_her_strike_where_she_is_brought_back() -> void:
	var sounds: Array[StringName] = []
	(player.get_node("Camera/Weapons") as PlayerWeapons).sounded.connect(func(sound: StringName) -> void: sounds.append(sound))
	await _go_to_brickwork()
	break_it.use(player)
	player.used.emit(break_it)
	await wait_physics_frames(12)
	assert_has(sounds, &"wrench_swing")
	sounds.clear()
	QuestState.checkpoint_restored.emit(4, Transform3D(Basis.IDENTITY, END_BRIDGE))
	await wait_physics_frames(ceili(BALANCE.brickwork_blow_s * (BALANCE.brickwork_blows + 1) * Engine.physics_ticks_per_second))
	assert_eq(sounds, [] as Array[StringName])


## Weapons do not fire in the station, and not into it either.
func test_she_does_not_shoot_through_it_into_the_hall() -> void:
	var weapons: PlayerWeapons = player.get_node("Camera/Weapons")
	await _go_to_brickwork()
	await _break()
	weapons.set_harpoons(3)
	await _shoot_at(Vector3(-7.0, 1.3, -10.0))
	await _shoot_at(Vector3(-7.0, 1.3, -10.0))
	assert_true(weapons.is_gun_out())
	assert_eq(weapons.get_harpoons(), 3, "into the hall")
	await _shoot_at(player.get_eyes() + Vector3(0.0, 0.0, -4.0))
	assert_eq(weapons.get_harpoons(), 2, "back into the corridor")


## The first one only takes the gun out.
func _shoot_at(place: Vector3) -> void:
	var way: Vector3 = place - player.get_eyes()
	player.turn_to(atan2(-way.x, -way.z), atan2(way.y, Vector2(way.x, way.z).length()))
	for pressed: bool in [true, false]:
		var event: InputEventMouseButton = InputEventMouseButton.new()
		event.button_index = MOUSE_BUTTON_LEFT
		event.pressed = pressed
		Input.parse_input_event(event)
	Input.flush_buffered_events()
	await wait_physics_frames(60)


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


## The checkpoint comes while bricks are falling.
func test_a_game_saved_during_the_break_is_open() -> void:
	QuestState.save_file = _file
	await _go_to_brickwork()
	break_it.use(player)
	await wait_physics_frames(30)
	assert_false(brickwork.is_open())
	QuestState.begin_stage(4)
	_load_the_level_again()
	_assert_open("in a loaded game")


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
