extends LevelWalkTest
## The vault that comes down before the upper walkway when she has opened the old sluice, in the whole level: it
## falls in the pause between the leaf and the dam, nobody gets past it on either side, the navigation knows of it,
## and from the landing before it she comes back to the long tunnel. After the bell the way stays open. The hall
## and its rooms in the flood: test_level_sluice_flood.gd.

const GUARD: PackedScene = preload("res://actors/mason_guard.tscn")
const LANDING: Vector3 = SluiceWays.LANDING
## On the walkway behind the opening, and at its door.
const BEHIND: Vector3 = Vector3(2.7, 5.6, -61.0)
const AT_DOOR: Vector3 = Vector3(2.7, 5.6, -25.5)
const FLOOR_Y: float = 5.6
## The landing from wall to wall, and the opening to the walkway.
const LANDING_X: Vector2 = Vector2(1.7, 4.9)
const OPENING_X: Vector2 = Vector2(1.7, 3.7)
## From the last sound of the leaf on, and before the first one of the dam.
const LEAF_IS_SILENT_S: float = 0.35
## The moments of the sound walkway_collapse: the first mass meets the floor, and the last one does.
const FIRST_MASS_S: float = 0.42
const LAST_MASS_S: float = 1.37
const HER_WAYS: int = LevelNavigation.EVERYTHING | LevelNavigation.HER
const TRUTH: StringName = QuestState.TRUTH
const SILENCE: StringName = QuestState.SILENCE

var collapse: WalkwayCollapse
var navigation: LevelNavigation
var ways: SluiceWays


## The people of the station never come here, and without them the tests take less time.
func before_each() -> void:
	super()
	level.get_node("CrowdDirector").free()
	collapse = level.find_child("WalkwayCollapse", true, false)
	navigation = level.get_node("LevelNavigation")
	ways = SluiceWays.new(self)


func after_each() -> void:
	WaterSystem.set_physics_process(true)
	QuestState.start_level(Transform3D.IDENTITY)
	super()


# Open


func test_the_way_is_open_until_the_choice_and_after_the_bell(choice: StringName = use_parameters([&"", TRUTH])) -> void:
	QuestState.begin_stage(5)
	WaterSystem.set_state_immediately(SURGE)
	# In the hall, where the level puts her, Hnat would meet her at once.
	player.place_at(LANDING)
	if choice == TRUTH:
		QuestState.choose(TRUTH)
		await walker.walk([WalkStep.wait(6.0)])
	_assert_open()
	for route: Array in [[LANDING, BEHIND, AT_DOOR], [AT_DOOR, BEHIND, LANDING]]:
		player.place_at(route[0])
		var steps: Array[WalkStep] = [WalkStep.run_to(route[1]), WalkStep.run_to(route[2])]
		var result: WalkResult = await walker.walk(steps)
		assert_true(result.is_ok(), result.describe())


## Not one point of the ways of others is another one than before.
func test_the_bell_changes_no_way_of_others() -> void:
	var before: Array[PackedVector3Array] = _ways_of_others()
	assert_true(before.all(func(way: PackedVector3Array) -> bool: return not way.is_empty()))
	QuestState.begin_stage(5)
	QuestState.choose(TRUTH)
	await walker.walk([WalkStep.wait(3.0)])
	assert_eq(_ways_of_others(), before)


# The fall


## She stands at the wheel, far away in the other bank.
func test_it_falls_after_the_leaf_and_before_the_dam() -> void:
	QuestState.begin_stage(5)
	var dam: Dam = level.find_child("Dam", true, false)
	var sound: AudioStreamPlayer3D = collapse.get_node("Sound")
	player.place_at(LastWays.AT_WHEEL)
	await walker.walk([WalkStep.wait(1.0)])
	_assert_open()
	QuestState.choose(SILENCE)
	var fell_at_s: float = INF
	var torn_at_s: float = INF
	for tick: int in 300:
		await get_tree().physics_frame
		if is_inf(fell_at_s) and collapse.is_down():
			fell_at_s = tick / 60.0
			assert_true(sound.playing)
			assert_eq(sound.stream, Sounds.of(&"walkway_collapse"))
			assert_true((collapse.get_node("Dust") as CPUParticles3D).emitting)
		if is_inf(torn_at_s) and dam.is_torn_open():
			torn_at_s = tick / 60.0
	gut.p("it falls after %.2f s, the dam tears after %.2f s" % [fell_at_s, torn_at_s])
	assert_gt(fell_at_s + FIRST_MASS_S, LEAF_IS_SILENT_S, "the leaf is silent")
	assert_lt(fell_at_s + LAST_MASS_S, torn_at_s, "the masses are down before the dam tears")
	assert_gt(Captions.loudness_of(sound, sound.global_position.distance_to(player.get_eyes())), -9.0, "she hears it well")
	_assert_down()


func test_after_a_failure_it_lies_there_at_once(waits_s: float = use_parameters([0.1, 0.7, 5.0])) -> void:
	QuestState.begin_stage(5)
	QuestState.choose(SILENCE)
	await walker.walk([WalkStep.wait(waits_s)])
	QuestState.report_failure(&"drowned")
	_assert_down()
	assert_false((collapse.get_node("Sound") as AudioStreamPlayer3D).playing, "no sound")
	assert_false((collapse.get_node("Dust") as CPUParticles3D).emitting, "no dust")
	await walker.walk([WalkStep.wait(1.0)])
	_assert_down()
	assert_false((collapse.get_node("Sound") as AudioStreamPlayer3D).playing, "nor later")


func test_after_a_failure_before_the_choice_it_is_open() -> void:
	QuestState.begin_stage(5)
	QuestState.report_failure(&"drowned")
	await walker.walk([WalkStep.wait(1.0)])
	_assert_open()


## QuestState reads the file. Here the game that it would find there goes on.
func test_in_a_loaded_game_it_is_as_the_choice_left_it(choice: StringName = use_parameters([SILENCE, TRUTH, &""])) -> void:
	var save: SaveGame = SaveGame.new()
	save.stage = 5
	save.water = SURGE
	save.choice = choice
	QuestState._to_load = save
	QuestState.start_level(player.global_transform)
	assert_false((collapse.get_node("Sound") as AudioStreamPlayer3D).playing)
	if choice == SILENCE:
		_assert_down()
	else:
		_assert_open()


## A level that is entered after the choice, whose navigation the server does not know yet.
func test_a_level_that_begins_after_the_choice_has_it() -> void:
	QuestState.begin_stage(5)
	QuestState.choose(SILENCE)
	level.free()
	level = add_child_autofree(LEVEL.instantiate())
	collapse = level.find_child("WalkwayCollapse", true, false)
	navigation = level.get_node("LevelNavigation")
	_assert_down()


## Only with debug keys can she be there when it falls. The vault holds until she has gone, to either side.
func test_nobody_is_buried(place: Vector3 = use_parameters([Vector3(2.7, 5.6, -65.5), Vector3(4.4, 5.6, -69.2), Vector3(2.4, 5.6, -64.3)])) -> void:
	QuestState.begin_stage(5)
	WaterSystem.set_state_immediately(SURGE)
	player.place_at(place)
	await walker.walk([WalkStep.wait(0.5)])
	QuestState.choose(SILENCE)
	await walker.walk([WalkStep.wait(2.0)])
	_assert_open()
	assert_lt(player.global_position.distance_to(place), 0.1, "she has not been moved")
	var out: Vector3 = BEHIND if place.z > -66.0 else LANDING
	var result: WalkResult = await walker.walk([WalkStep.to(out), WalkStep.wait(1.0)])
	assert_true(result.is_ok(), result.describe())
	_assert_down()
	assert_false(collapse.get_space().has_point(player.global_position))
	# She is free to go on.
	result = await walker.walk([WalkStep.to(out + (Vector3.BACK if out == BEHIND else Vector3.FORWARD) * 1.0)])
	assert_true(result.is_ok(), result.describe())


## The guards run away over the walkway when the dam cracks. She has hardly time to open the sluice before they
## are gone, but debug keys have.
func test_no_guard_is_buried() -> void:
	QuestState.begin_stage(5)
	var guard: MasonGuard = GUARD.instantiate()
	guard.process_mode = Node.PROCESS_MODE_DISABLED
	level.add_child(guard)
	guard.global_position = Vector3(2.7, FLOOR_Y, -66.0)
	player.place_at(LastWays.AT_WHEEL)
	QuestState.choose(SILENCE)
	await walker.walk([WalkStep.wait(2.0)])
	_assert_open()
	guard.global_position = BEHIND
	await walker.walk([WalkStep.wait(1.0)])
	_assert_down()


# Closed


## At the walls, in the middle and before the opening, walking and crouching, from both sides.
func test_nobody_gets_past_it(gait: WalkStep.Gait = use_parameters([WalkStep.Gait.WALK, WalkStep.Gait.RUN, WalkStep.Gait.CROUCH])) -> void:
	_put_it_down()
	var space: AABB = collapse.get_space()
	for x: float in [LANDING_X.x + 0.32, 2.7, 3.3, 3.9, LANDING_X.y - 0.32]:
		player.place_at(Vector3(x, FLOOR_Y, -70.6))
		var result: WalkResult = await walker.walk([WalkStep.to(Vector3(clampf(x, 2.1, 3.3), FLOOR_Y, -61.0), gait)])
		assert_false(result.is_ok(), "from x %.2f" % x)
		assert_lt(player.global_position.z, space.position.z + 0.3, "from x %.2f she does not get up on it" % x)
		assert_lt(player.global_position.y, FLOOR_Y + 0.5, "from x %.2f" % x)
	for x: float in [OPENING_X.x + 0.32, 2.7, OPENING_X.y - 0.45]:
		player.place_at(Vector3(x, FLOOR_Y, -61.5))
		var result: WalkResult = await walker.walk([WalkStep.to(LANDING, gait)])
		assert_false(result.is_ok(), "from the walkway, x %.2f" % x)
		assert_gt(player.global_position.z, space.end.z - 0.3, "from the walkway, x %.2f" % x)


## The full flood stands 35 centimetres below the landing. She swims to the stairs and does not get farther.
func test_nobody_swims_past_it() -> void:
	await _choose_and_fill(BALANCE.sluice_flood_full_m)
	player.place_at(Vector3(4.1, BALANCE.sluice_flood_full_m - BALANCE.swim_from_m - 0.05, -80.0))
	var result: WalkResult = await walker.walk([WalkStep.to(LANDING).at_any_height(), WalkStep.to(BEHIND)])
	assert_eq(result.failed_step, 1, "up to the landing, and no farther: %s" % result.describe())
	assert_lt(player.global_position.z, collapse.get_space().position.z + 0.3)


## Something solid is everywhere between the walls, the floor and the vault.
func test_it_leaves_no_gap() -> void:
	_put_it_down()
	await wait_physics_frames(2)
	var probe: SphereShape3D = SphereShape3D.new()
	probe.radius = 0.05
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = probe
	query.collision_mask = 1
	var free: PackedVector3Array = []
	for z: float in [-67.4, -66.8, -66.2]:
		for tenths_x: int in range(roundi(LANDING_X.x * 10), roundi(LANDING_X.y * 10) + 1):
			for step: int in 26:
				query.transform.origin = Vector3(tenths_x * 0.1, FLOOR_Y + 0.05 + 0.1 * step, z)
				if level.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty():
					free.append(query.transform.origin)
	assert_eq(free, PackedVector3Array())


## For everybody, on foot and swimming, at every state of the water.
func test_the_navigation_is_closed() -> void:
	QuestState.begin_stage(5)
	for state: WaterSystem.State in [DROUGHT, WORKING, SURGE]:
		WaterSystem.set_state_immediately(state)
		assert_true(navigation.can_reach(LANDING, BEHIND, LevelNavigation.WALK), "before, state %d" % state)
	_put_it_down()
	var inside: AABB = collapse.get_space().grow(-0.05)
	for state: WaterSystem.State in [DROUGHT, WORKING, SURGE]:
		WaterSystem.set_state_immediately(state)
		assert_false(navigation.can_reach(LANDING, BEHIND, LevelNavigation.WALK), "state %d" % state)
		assert_false(navigation.can_reach(BEHIND, LANDING, LevelNavigation.WALK), "state %d, back" % state)
		# On rungs and through the water there can be a long way round.
		for layers: int in [LevelNavigation.EVERYTHING, HER_WAYS]:
			for ends: Array in [[LANDING, BEHIND], [BEHIND, LANDING]]:
				var way: PackedVector3Array = navigation.find_path(ends[0], ends[1], layers)
				for index: int in range(1, way.size()):
					assert_null(inside.intersects_segment(way[index - 1], way[index]), "state %d, layers %d" % [state, layers])
		assert_true(navigation.can_reach(BEHIND, AT_DOOR, LevelNavigation.WALK), "the walkway itself, state %d" % state)
		assert_true(navigation.can_reach(LANDING, Vector3(4.1, 3.0, -78.5), LevelNavigation.WALK), "the stairs, state %d" % state)


# The way back


## Whoever is on the landing gets to the long tunnel at every height at which the flood has a way for her, and
## through it out.
func test_from_the_landing_she_gets_to_the_tunnel(
		height_m: float = use_parameters([2.6, 2.9, 3.2, 3.8, 4.4, SluiceWays.PORCH_TO_M, SluiceWays.ONTO_GALLERY_M, 5.25])) -> void:
	await _choose_and_fill(height_m)
	await _go_out_by_the_tunnel("at %.2f m" % height_m, ways.landing_to_junction(height_m, height_m <= SluiceWays.PORCH_TO_M))


## The water goes on rising, and at the worst moment she comes to the gallery when the porch has no air any more.
## Then she floats before it for some seconds, until the water carries her up to its edge.
func test_the_rising_water_carries_her_onto_the_gallery(from_m: float = use_parameters([3.0, 3.3, 3.5, 3.7, 4.3, 4.9])) -> void:
	await _choose_and_fill(from_m)
	WaterSystem.set_physics_process(true)
	# It has risen by about so much when she comes to the rungs of the platform.
	await _go_out_by_the_tunnel("from %.2f m on" % from_m, ways.landing_to_junction(from_m + 0.5, false))


# What is seen


## What is seen of it fills the way as well: nowhere does one look past it from the landing or the walkway.
func test_nobody_sees_through_it() -> void:
	_put_it_down()
	var heap: MeshInstance3D = collapse.get_node("Model/WalkwayCollapse/Heap")
	var seen: TriangleMesh = heap.mesh.generate_triangle_mesh()
	for tenths_x: int in range(18, 49):
		for tenths_y: int in range(57, 78):
			var eye: Vector3 = Vector3(tenths_x * 0.1, tenths_y * 0.1, -70.5)
			var hit: Dictionary = seen.intersect_ray(eye, Vector3.BACK)
			assert_false(hit.is_empty(), "from the landing at %.1v" % eye)
			if not hit.is_empty():
				assert_lt((hit["position"] as Vector3).z, -66.0, "from the landing at %.1v" % eye)
			if eye.x < OPENING_X.y:
				eye.z = -61.0
				assert_false(seen.intersect_ray(eye, Vector3.FORWARD).is_empty(), "from the walkway at %.1v" % eye)


## She is not stopped by something that is not seen, and what stands out of the slopes does not reach her head.
func test_the_solid_slopes_follow_the_stones() -> void:
	_put_it_down()
	await wait_physics_frames(2)
	var heap: MeshInstance3D = collapse.get_node("Model/WalkwayCollapse/Heap")
	var seen: TriangleMesh = heap.mesh.generate_triangle_mesh()
	var space: PhysicsDirectSpaceState3D = level.get_world_3d().direct_space_state
	for ends: Array in [[-71.0, Vector3.BACK, LANDING_X], [-61.0, Vector3.FORWARD, OPENING_X]]:
		for tenths_x: int in range(roundi(ends[2].x * 10) + 3, roundi(ends[2].y * 10) - 2, 2):
			for y: float in [5.9, 6.3, 6.7, 7.1, 7.5]:
				var eye: Vector3 = Vector3(tenths_x * 0.1, y, ends[0])
				var solid: Dictionary = space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye + ends[1] * 9.0, 1))
				var stones: Dictionary = seen.intersect_ray(eye, ends[1])
				var behind_m: float = ((stones["position"] as Vector3).z - (solid["position"] as Vector3).z) * ends[1].z
				assert_between(behind_m, -0.85, 0.62, "at %.1v" % eye)


## The broken vault takes the place of the whole one and is the same but for the hole.
func test_the_vault_has_a_hole_only_afterwards() -> void:
	var whole: MeshInstance3D = level.find_child("LandingVault", true, false)
	var broken: MeshInstance3D = collapse.get_node("Model/WalkwayCollapse/Vault")
	assert_eq(collapse.whole_vault, whole)
	assert_eq(level.find_children("LandingVault*", "MeshInstance3D", true, false).size(), 1, "it is in one piece")
	assert_almost_eq(broken.get_aabb().position, whole.get_aabb().position, Vector3.ONE * 0.02)
	assert_almost_eq(broken.get_aabb().size, whole.get_aabb().size, Vector3.ONE * 0.02)
	assert_eq(broken.get_active_material(0), whole.get_active_material(0))
	var hole: Vector3 = Vector3(3.2, 6.5, -68.2)
	assert_false(whole.mesh.generate_triangle_mesh().intersect_ray(hole, Vector3.UP).is_empty())
	assert_true(broken.mesh.generate_triangle_mesh().intersect_ray(hole, Vector3.UP).is_empty())
	var cavity: MeshInstance3D = collapse.get_node("Model/WalkwayCollapse/Cavity")
	assert_false(cavity.mesh.generate_triangle_mesh().intersect_ray(hole, Vector3.UP).is_empty(), "nobody looks out of the level")


func test_budget_and_materials() -> void:
	var triangles: int = 0
	for node: Node in collapse.find_children("*", "MeshInstance3D", true, false):
		var instance: MeshInstance3D = node
		if instance.get_parent() is Block:
			continue
		triangles += instance.mesh.get_faces().size() / 3
		for surface: int in instance.mesh.get_surface_count():
			assert_true(instance.get_active_material(surface).resource_path.begins_with(MaterialLibrary.FOLDER), instance.name)
	assert_between(triangles, 5_000, 23_000)


# Helpers


func _assert_down() -> void:
	assert_true(collapse.is_down())
	# HiddenParts hides all of it while she is where nobody sees it.
	assert_true((collapse.get_node("Model") as Node3D).visible)
	assert_eq((collapse.get_node("Model/WalkwayCollapse/Heap") as Node3D).position.y, 0.0, "it lies on the floor")
	assert_false(collapse.whole_vault.visible)
	assert_true((collapse.get_node("Solids/Core") as Block).can_process(), "solid")
	assert_false(navigation.can_reach(LANDING, BEHIND, LevelNavigation.WALK))


func _assert_open() -> void:
	assert_false(collapse.is_down())
	assert_false((collapse.get_node("Model") as Node3D).visible)
	assert_true(collapse.whole_vault.visible)
	assert_false((collapse.get_node("Solids/Core") as Block).can_process(), "not solid")
	assert_true(navigation.can_reach(LANDING, BEHIND, LevelNavigation.WALK))


## As it is after a failure after the silence.
func _put_it_down() -> void:
	QuestState.begin_stage(5)
	QuestState.choose(SILENCE)
	QuestState.report_failure(&"drowned")
	assert_true(collapse.is_down())


## The choice in a surge, and the flood of the hall up to a height, at which it stays.
func _choose_and_fill(height_m: float) -> void:
	level.get_node("Story").free()
	QuestState.begin_stage(5)
	# In the hall, where the level puts her, Hnat would find her at once and end the story.
	player.place_at(LANDING)
	WaterSystem.set_state_immediately(SURGE)
	WaterSystem.set_physics_process(false)
	QuestState.choose(SILENCE)
	await walker.walk([WalkStep.wait(BALANCE.dam_tears_after_silence_s + 5.0)])
	while WaterSystem.get_sluice_height() < height_m - 0.001:
		WaterSystem.advance(1.0 / 60.0)


func _go_out_by_the_tunnel(title: String, to_junction: Array[WalkStep]) -> void:
	_assert_down()
	var failures: Array[StringName] = []
	player.player_failed.connect(func(cause: StringName) -> void: failures.append(cause))
	player.place_at(LANDING)
	var result: WalkResult = await walker.walk(to_junction + LastWays.to_corridor(WalkStep.Gait.RUN))
	gut.p("%s: %s" % [title, result.describe()])
	assert_true(result.is_ok(), "%s: %s" % [title, result.describe()])
	assert_eq(result.under_water_s, 0.0, title + ": her eyes are above the water all the time")
	assert_eq(failures, [] as Array[StringName], title + ": nobody drowned")


## The ways between places on both sides of it, for whoever walks and for whoever climbs as well.
func _ways_of_others() -> Array[PackedVector3Array]:
	var found: Array[PackedVector3Array] = []
	for state: WaterSystem.State in [DROUGHT, WORKING, SURGE]:
		WaterSystem.set_state_immediately(state)
		for ends: Array in [[LANDING, BEHIND], [BEHIND, LANDING], [LANDING, AT_DOOR], [Vector3(5.6, 3.0, -82.0), AT_DOOR], [AT_DOOR, Vector3(5.6, 3.0, -82.0)]]:
			for layers: int in [LevelNavigation.WALK, LevelNavigation.EVERYTHING]:
				found.append(navigation.find_path(ends[0], ends[1], layers))
	return found
