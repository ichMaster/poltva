extends GutTest
## The wooden hut of Ostap beside the dam: it is seen together with the dam from the gallery, stands until the
## dam tears open after the choice, and is taken away then with everything in it. In a loaded game and after a
## failure it is as the choice has left it. How she gets out of the water there is in
## test_level_sluice_flood_rising.gd, and that she cannot step onto its roof in test_level_keeper_hut.gd.

const ZONE: PackedScene = preload("res://level/zones/zone_6_sluice.tscn")
const REMAINS: PackedScene = preload("res://level/keeper_hut_remains.tscn")
const BALANCE: Balance = preload("res://data/balance.tres")
const TICK_S: float = 1.0 / 60.0
const GROUND: int = 1
const EYES_M: float = 1.65
const GALLERY_Y: float = 5.3
## Where the stair comes up, on the landing before it, and the middle of the gallery.
const FROM_GALLERY: Array[Vector3] = [Vector3(-10.1, GALLERY_Y, -92.8), Vector3(-9.4, GALLERY_Y, -92.6), Vector3(-9.15, GALLERY_Y, -91.4)]
## In the middle of the gallery.
const ON_GALLERY: Vector3 = Vector3(-9.3, GALLERY_Y, -91.2)
## There she stands after a failure in the last stage, and looks at the dam.
const CHECKPOINT: Vector3 = Vector3(-4.0, 3.0, -94.85)
## The room, the walls and the roof, above the posts that stay under the end of the gangway.
const HUT: AABB = AABB(Vector3(-9.95, 2.75, -96.25), Vector3(2.6, 2.4, 3.3))
const CRIB: AABB = AABB(Vector3(-9.9, 0.7, -96.7), Vector3(2.35, 2.05, 3.9))
## The boards of the crib are nailed behind its posts, so far behind the solid face. The front has its posts and the
## frame of the door before the boards.
const WOOD_BEHIND_M: float = 0.2
const WOOD_BEHIND_FRONT_M: float = 0.3
## The hut comes apart within about so many seconds.
const BREAKS_S: float = 2.0
## The wheel of the old sluice, where she stands when she has opened it.
const AT_WHEEL: Vector3 = Vector3(-23.9, 7.85, -91.2)

var _zone: Zone
var _hut: KeeperHut
var _dam: Dam


func before_each() -> void:
	WaterSystem.set_physics_process(false)
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	await _load_zone()


func after_each() -> void:
	QuestState.start_level(Transform3D.IDENTITY)
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	WaterSystem.set_physics_process(true)


# What one sees from the gallery


## The jambs of the doorway hide the hut from who stands in it farther inside, but not the landing before it.
func test_the_roof_and_the_hole_in_the_dam_are_seen_from_the_gallery() -> void:
	for feet: Vector3 in FROM_GALLERY:
		var eye: Vector3 = feet + Vector3.UP * EYES_M
		var roof: int = 0
		var places: int = 0
		for x: float in [-9.6, -9.1, -8.6, -8.1, -7.7]:
			for z: float in [-95.9, -95.2, -94.5, -93.9]:
				places += 1
				roof += int(_is_seen(eye, Vector3(x, 5.3, z), _hut.get_node("Solids/Roof")))
		assert_gt(roof, places / 2, "the roof from %.1v" % eye)
		var hole: int = _count_hole(eye)
		assert_gt(hole, 12, "the hole, %d of 15 places, from %.1v" % [hole, eye])


## After Ostap has told about the dam the leaf of his door stands above the roof. From the middle of the gallery it
## hides almost nothing of the hole, and a step from the stair it leaves a part of it.
func test_the_raised_door_leaves_the_view_of_the_dam_free() -> void:
	(_zone.get_node("Props/KeeperDoor") as KeeperDoor).open()
	await wait_seconds(BALANCE.door_open_s + 0.4)
	assert_true((_zone.get_node("Props/KeeperDoor") as KeeperDoor).is_open())
	var seen: PackedInt32Array = PackedInt32Array()
	for feet: Vector3 in FROM_GALLERY:
		seen.append(_count_hole(feet + Vector3.UP * EYES_M))
	gut.p("places of the hole that are seen, of 15: %s" % seen)
	assert_gt(seen[2], 12, "from the middle of the gallery")
	assert_gt(seen[1], 4, "a step from the stair")
	assert_gt(_count_hole(ON_GALLERY + Vector3.UP * EYES_M), 12, "from farther along the gallery")


## Ostap sends her out onto the gangway to look at the dam, and there it breaks.
func test_the_hole_in_the_dam_is_seen_from_the_gangway() -> void:
	for x: float in [CHECKPOINT.x, LastWays.ON_GANGWAY.x, -1.0, 1.0, 3.0]:
		assert_gt(_count_hole(Vector3(x, 3.0 + EYES_M, LastWays.ON_GANGWAY.z)), 12, "from x %.1f" % x)


## The walls are blocks that nobody sees, so without boards before them there would be a wall of air. The crib is
## half open.
func test_the_boards_are_where_the_solid_walls_are() -> void:
	var faces: PackedVector3Array = PackedVector3Array()
	for view: MeshInstance3D in _hut.find_children("*", "MeshInstance3D", true, false):
		if view.is_visible_in_tree() and view.name != "Glow":
			faces.append_array(view.global_transform * view.mesh.get_faces())
	var seen: TriangleMesh = TriangleMesh.new()
	seen.create_from_faces(faces)
	_check_side(seen, Vector3(-8.65, 0.0, -98.0), Vector3.BACK, Vector3.RIGHT * 1.2, WOOD_BEHIND_M)
	_check_side(seen, Vector3(-8.65, 0.0, -91.5), Vector3.FORWARD, Vector3.RIGHT * 1.2, WOOD_BEHIND_M)
	_check_side(seen, Vector3(-6.0, 0.0, -94.55), Vector3.LEFT, Vector3.BACK * 1.6, WOOD_BEHIND_FRONT_M)


# Before the choice


## After the truth it stands for some seconds after the dam has torn further open: Ostap gets out meanwhile.
func test_it_is_whole_and_lit_until_the_water_takes_it() -> void:
	watch_signals(_hut)
	QuestState.begin_stage(QuestState.LAST_STAGE)
	_run(6.0)
	_assert_whole("after the crack")
	QuestState.choose(QuestState.TRUTH)
	_run(BALANCE.hut_goes_after_truth_s - 0.5)
	assert_true(_dam.is_torn_open())
	_assert_whole("before the water takes it")
	assert_signal_not_emitted(_hut, "washed_away")
	_run(1.0)
	assert_signal_emit_count(_hut, "washed_away", 1)


## The time that it still had is over then, and it does not break a second time.
func test_a_failure_while_it_still_stands_after_the_truth() -> void:
	QuestState.begin_stage(QuestState.LAST_STAGE)
	QuestState.choose(QuestState.TRUTH)
	_run(BALANCE.dam_tears_after_truth_s + 2.0)
	_assert_whole("after the tear")
	QuestState.report_failure(&"drowned")
	await wait_physics_frames(2)
	_assert_gone("after a failure")
	watch_signals(_hut)
	_run(BALANCE.hut_goes_after_truth_s)
	assert_signal_not_emitted(_hut, "washed_away")


func test_a_stage_that_begins_anew_before_the_choice_has_it_whole() -> void:
	QuestState.begin_stage(QuestState.LAST_STAGE)
	_run(4.0)
	QuestState.report_failure(&"drowned")
	await wait_physics_frames(2)
	_assert_whole("after a failure")


# The water takes it


func test_the_water_takes_it_when_the_dam_tears(choice: StringName = use_parameters([QuestState.SILENCE, QuestState.TRUTH])) -> void:
	watch_signals(_hut)
	_choose_and_let_it_go(choice)
	assert_true(_hut.is_broken())
	assert_signal_emit_count(_hut, "washed_away", 1)
	assert_signal_emitted_with_parameters(_hut, "gone_changed", [true])
	assert_true((_hut.get_node("Sound") as AudioStreamPlayer3D).playing, "it is heard")
	await wait_physics_frames(2)
	_assert_nothing_solid()
	# It leans and comes apart, and does not vanish.
	assert_gt(_visible_pieces().size(), 10, "all pieces are there at first")
	var before: Dictionary[Node3D, Vector3] = {}
	for piece: Node3D in _visible_pieces():
		before[piece] = piece.global_position
	_run(BREAKS_S)
	for piece: Node3D in before:
		assert_gt(piece.global_position.distance_to(before[piece]), 0.4, "%s has moved" % piece.name)
	assert_false(_is_lit(), "the lantern is out")
	assert_true((_hut.get_node("Stumps") as Node3D).visible, "the stumps are bare")
	_run(4.0)
	var floating: int = 0
	for board: MeshInstance3D in _boards():
		if board.visible:
			floating += 1
			assert_almost_eq(board.global_position.y, WaterSystem.get_height_at(board.global_position), 0.15, "%s floats" % board.name)
	assert_eq(floating, _boards().size(), "boards that float for a while")
	_run(4.0)
	assert_eq(_visible_pieces(), [] as Array[Node3D], "everything else has sunk")
	_run(_hut.boards_float_s.y + 6.0)
	for board: MeshInstance3D in _boards():
		assert_false(board.visible, "%s has sunk" % board.name)
	assert_false(_hut.is_physics_processing(), "it costs nothing any more")
	assert_signal_emit_count(_hut, "washed_away", 1)


## No board drifts through a wall, the door or the gangway while it is seen.
func test_the_boards_stay_in_the_open_water() -> void:
	_choose_and_let_it_go(QuestState.TRUTH)
	var free: AABB = AABB(Vector3(-10.0, 0.0, -101.5), Vector3(13.0, 7.0, 6.4))
	for second: int in 28:
		_run(1.0)
		for board: MeshInstance3D in _boards():
			if board.visible:
				var middle: Vector3 = board.global_position
				assert_true(free.has_point(middle), "%s at %.1v after %d s" % [board.name, middle, second + 1])


## After the truth she stands at the handle of the bell or is on the stairs, and hears it. After the silence she
## is behind the walls of the settling chamber and does not learn that the hut goes: there is nothing to hear on the
## whole balcony and in the tunnel, also not a text for whoever cannot hear.
func test_how_far_one_hears_it_break(choice: StringName = use_parameters([QuestState.SILENCE, QuestState.TRUTH])) -> void:
	const AT_HANDLE: Vector3 = Vector3(5.1, 4.65, -84.0)
	QuestState.begin_stage(QuestState.LAST_STAGE)
	QuestState.choose(choice)
	assert_not_null(Sounds.of(KeeperHut.BREAK_SOUND))
	assert_not_null(Sounds.of(Gangway.BREAK_SOUND))
	var gangway: Gangway = _zone.find_child("Gangway", true, false) as Gangway
	_hut.break_away()
	gangway.break_away()
	for sound: AudioStreamPlayer3D in [_hut.get_node("Sound"), gangway.get_node("Sound")] as Array[AudioStreamPlayer3D]:
		var title: String = sound.get_parent().name
		if choice == QuestState.TRUTH:
			assert_true(sound.playing, title)
			assert_gt(Captions.loudness_of(sound, sound.global_position.distance_to(AT_HANDLE)), -6.0, title)
			continue
		var chamber: AABB = AABB(Vector3(-27.0, -3.0, -104.0), Vector3(6.0, 14.0, 28.0))
		assert_true(chamber.has_point(AT_WHEEL))
		var nearest: Vector3 = sound.global_position.clamp(chamber.position, chamber.end)
		for ears: Vector3 in [AT_WHEEL, nearest, LastWays.JUNCTION, LastWays.TURN] as Array[Vector3]:
			assert_eq(Captions.loudness_of(sound, sound.global_position.distance_to(ears)), -INF, "%s at %.1v" % [title, ears])


# Afterwards


func test_after_a_failure_it_stays_gone(choice: StringName = use_parameters([QuestState.SILENCE, QuestState.TRUTH])) -> void:
	QuestState.begin_stage(QuestState.LAST_STAGE)
	QuestState.choose(choice)
	QuestState.report_failure(&"drowned")
	await wait_physics_frames(2)
	_assert_gone("after a failure after %s" % choice)
	# In the middle of the break as well.
	assert_false(_hut.is_physics_processing())


func test_a_failure_in_the_middle_of_the_break_ends_it() -> void:
	_choose_and_let_it_go(QuestState.SILENCE)
	_run(0.8)
	QuestState.report_failure(&"drowned")
	await wait_physics_frames(2)
	_assert_gone("after a failure while it broke")


func test_in_a_loaded_game_it_is_gone_from_the_start(choice: StringName = use_parameters([QuestState.SILENCE, QuestState.TRUTH])) -> void:
	QuestState.begin_stage(QuestState.LAST_STAGE)
	QuestState.choose(choice)
	_zone.free()
	await _load_zone()
	_assert_gone("loaded after %s" % choice)
	watch_signals(_hut)
	_hut.break_away()
	assert_signal_not_emitted(_hut, "washed_away", "it does not break a second time")
	assert_false((_hut.get_node("Sound") as AudioStreamPlayer3D).playing)


## They are for the last shot of the ending as well.
func test_the_remains_are_different_boards() -> void:
	var remains: KeeperHutRemains = add_child_autofree(REMAINS.instantiate())
	var boards: Array[MeshInstance3D] = remains.get_boards()
	assert_between(boards.size(), 5, 8)
	var sizes: Dictionary[Vector3, bool] = {}
	for board: MeshInstance3D in boards:
		var bounds: AABB = board.get_aabb()
		sizes[bounds.size.snappedf(0.01)] = true
		assert_lt(bounds.size.y, 0.25, "%s lies flat" % board.name)
		assert_true(bounds.grow(0.01).has_point(Vector3.ZERO), "%s has its origin in its middle, on the water" % board.name)
		assert_lt(board.position.length(), 4.0, "%s lies near the others" % board.name)
	assert_eq(sizes.size(), boards.size(), "each has a shape of its own")


# Helpers


## Looks at the crib and at the wall above it from a place in front, as far to both sides as "aside".
func _check_side(seen: TriangleMesh, before: Vector3, direction: Vector3, aside: Vector3, behind_m: float) -> void:
	# From and to which height, and the least share of the places where there is wood at the solid face.
	for storey: Vector3 in [Vector3(0.7, 2.7, 0.55), Vector3(3.1, 4.8, 0.85)] as Array[Vector3]:
		var covered: int = 0
		var walls: int = 0
		for across: int in 24:
			for up: int in 16:
				var from: Vector3 = before + aside * ((across + 0.5) / 12.0 - 1.0)
				from.y = lerpf(storey.x, storey.y, (up + 0.5) / 16.0)
				var solid: Dictionary = _hit(from, from + direction * 3.2)
				if solid.is_empty() or not _hut.is_ancestor_of(solid["collider"] as Node):
					continue
				walls += 1
				var hit: Dictionary = seen.intersect_ray(from, direction)
				covered += int(not hit.is_empty() and (hit["position"] as Vector3).distance_to(solid["position"] as Vector3) < behind_m)
		gut.p("toward %s, from %.1f m up: wood at %d of %d places" % [direction, storey.x, covered, walls])
		assert_gt(walls, 150, "walls toward %s" % direction)
		assert_gt(float(covered) / walls, storey.z, "wood at the wall toward %s, from %.1f m up" % [direction, storey.x])


func _load_zone() -> void:
	_zone = add_child_autofree(ZONE.instantiate())
	_hut = _zone.get_node("Props/KeeperHut")
	_dam = _zone.get_node("Props/Dam")
	await wait_physics_frames(2)


func _choose_and_let_it_go(choice: StringName) -> void:
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	QuestState.begin_stage(QuestState.LAST_STAGE)
	_run(4.0)
	watch_signals(_dam)
	QuestState.choose(choice)
	var longest_s: float = BALANCE.hut_goes_after_truth_s + 1.0
	while not _hut.is_broken() and longest_s > 0.0:
		_run(TICK_S)
		longest_s -= TICK_S
	assert_signal_emitted(_dam, "tore_open")


## Lets time pass for the dam, the hut and the water, step by step.
func _run(seconds: float) -> void:
	for step: int in roundi(seconds / TICK_S):
		WaterSystem.advance(TICK_S)
		for node: Node3D in [_dam, _hut] as Array[Node3D]:
			if node.is_physics_processing():
				node._physics_process(TICK_S)
			if node.is_processing():
				node._process(TICK_S)


func _assert_whole(moment: String) -> void:
	assert_false(_hut.is_broken(), moment)
	assert_true(_is_solid(Vector3(-8.65, 2.9, -94.55)), "%s: the floor" % moment)
	assert_true(_is_solid(Vector3(-8.65, 5.1, -94.55)), "%s: the roof" % moment)
	assert_true(_is_solid(Vector3(-8.65, 4.0, -96.15)), "%s: the wall" % moment)
	assert_true(_is_solid(Vector3(-8.65, 1.5, -94.55)), "%s: the crib" % moment)
	assert_true(_is_lit(), "%s: the lantern" % moment)
	assert_false((_hut.get_node("Stumps") as Node3D).visible, "%s: no stumps" % moment)
	for title: String in ["RoofFar", "RoofNear", "WallFar", "WallNear", "WallFront", "Inside", "CribFar", "CribFront", "CribNear"]:
		assert_true((_hut.get_node(title) as Node3D).is_visible_in_tree(), "%s: %s" % [moment, title])
	assert_true((_zone.get_node("Props/KeeperDoor") as Node3D).is_visible_in_tree(), "%s: the door" % moment)


func _assert_gone(moment: String) -> void:
	assert_true(_hut.is_broken(), moment)
	_assert_nothing_solid()
	assert_eq(_visible_pieces(), [] as Array[Node3D], "%s: nothing of it is seen" % moment)
	assert_false(_is_lit(), "%s: no light" % moment)
	assert_true((_hut.get_node("Stumps") as Node3D).visible, "%s: the stumps" % moment)
	assert_gt(_count_hole(ON_GALLERY + Vector3.UP * EYES_M), 12, "%s: the hole is seen from the gallery" % moment)
	for title: String in ["Stays", "Stumps"]:
		var part: MeshInstance3D = _hut.get_node(title)
		assert_lt((part.global_transform * part.get_aabb()).end.y, GALLERY_Y, "%s: %s lie below the gallery" % [moment, title])
	assert_false((_hut.get_node("Sound") as AudioStreamPlayer3D).playing, "%s: without a sound" % moment)


## Neither walls and furniture, nor the door and what one uses at it.
func _assert_nothing_solid() -> void:
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.collide_with_areas = true
	query.collision_mask = 0xFFFFFFFF
	for space: AABB in [HUT, CRIB] as Array[AABB]:
		var box: BoxShape3D = BoxShape3D.new()
		box.size = space.size
		query.shape = box
		query.transform.origin = space.get_center()
		for hit: Dictionary in _zone.get_world_3d().direct_space_state.intersect_shape(query, 32):
			var node: Node = hit["collider"]
			var is_of_hut: bool = false
			for path: String in ["Props/KeeperHut", "Props/Hideout", "Props/KeeperDoor"]:
				is_of_hut = is_of_hut or _zone.get_node(path).is_ancestor_of(node)
			assert_false(is_of_hut or node is Block, "%s is solid where the hut stood" % _zone.get_path_to(node))


func _visible_pieces() -> Array[Node3D]:
	var found: Array[Node3D] = []
	for title: String in ["RoofFar", "RoofNear", "WallFar", "WallNear", "WallFront", "Inside", "CribFar", "CribFront", "CribNear"]:
		found.append(_hut.get_node(title) as Node3D)
	found.append(_zone.get_node("Props/KeeperDoor") as Node3D)
	found.append(_zone.get_node("Props/Lanterns/OfKeeper") as Node3D)
	return found.filter(func(piece: Node3D) -> bool: return piece.visible)


func _boards() -> Array[MeshInstance3D]:
	return (_hut.get_node("Remains") as KeeperHutRemains).get_boards()


## The light of the lantern itself is the matter of LightGrid, which is not here.
func _is_lit() -> bool:
	var lamp: ZoneLamp = _zone.get_node("Lights/LampKeeper")
	assert_eq((_hut.get_node("Glow") as Node3D).visible, not lamp.is_broken(), "the panes and the light")
	assert_eq((_hut.get_node("OverRoof") as Node3D).visible, not lamp.is_broken(), "the roof and the light")
	return not lamp.is_broken()


## Of 15 places in the hole that the crack of stage 5 opens.
func _count_hole(eye: Vector3) -> int:
	var seen: int = 0
	for across: float in [-0.8, -0.4, 0.0, 0.4, 0.8]:
		for up: float in [-0.35, 0.0, 0.35]:
			var place: Vector3 = _dam.hole + Vector3(across * _dam.hole_half_width_m, up * _dam.hole_height_m, 0.0)
			var hit: Dictionary = _hit(eye, place)
			seen += int(hit.is_empty() or _dam.is_ancestor_of(hit["collider"] as Node)
				or (hit["position"] as Vector3).distance_to(place) < 0.3)
	return seen


func _is_seen(eye: Vector3, place: Vector3, body: Node) -> bool:
	var hit: Dictionary = _hit(eye, place + (place - eye).normalized() * 0.5)
	return not hit.is_empty() and hit["collider"] == body


func _hit(from: Vector3, to: Vector3) -> Dictionary:
	return _zone.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, GROUND))


func _is_solid(place: Vector3) -> bool:
	var query: PhysicsPointQueryParameters3D = PhysicsPointQueryParameters3D.new()
	query.position = place
	query.collision_mask = GROUND
	return not _zone.get_world_3d().direct_space_state.intersect_point(query, 1).is_empty()
