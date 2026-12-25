extends GutTest
## Criterion 1.7: every water state has its own navigation mesh, and the active one follows
## the water. The rules of the baker are tested on a small level, tests/navigation_level.tscn,
## that is baked here.

const LEVEL: PackedScene = preload("res://tests/navigation_level.tscn")
const REAL_LEVEL: PackedScene = preload("res://level/dry_ford.tscn")
const REAL_NAVIGATION: PackedScene = preload("res://level/level_navigation.tscn")
const BALANCE: Balance = preload("res://data/balance.tres")
const SCRATCH_FILE: String = "user://test_navigation.res"

const DROUGHT: WaterSystem.State = WaterSystem.State.DROUGHT
const WORKING: WaterSystem.State = WaterSystem.State.WORKING
const SURGE: WaterSystem.State = WaterSystem.State.SURGE
const STATES: Array[WaterSystem.State] = [DROUGHT, WORKING, SURGE]

const WALK: int = LevelNavigation.WALK
const ON_LAND: int = LevelNavigation.WALK | LevelNavigation.CLIMB
const SWIM: int = LevelNavigation.SWIM
const EVERYTHING: int = LevelNavigation.EVERYTHING

# Places in the small level, on the floor.
const QUAY: Vector3 = Vector3(5.0, 0.3, -4.0)
const BED: Vector3 = Vector3(0.0, -1.45, -8.0)
const BANK: Vector3 = Vector3(-5.0, 0.7, 0.0)
const ISLAND: Vector3 = Vector3(0.0, 0.3, -5.2)
## On the ramp, 0.5 m and 1.35 m below the working level.
const WADING: Vector3 = Vector3(5.0, -0.5, 1.83)
const TOO_DEEP: Vector3 = Vector3(5.0, -1.35, 3.77)
const PILLAR: Vector3 = Vector3(3.75, 2.8, -7.75)
const GALLERY_BEFORE_DOOR: Vector3 = Vector3(7.0, 3.0, -7.0)
const GALLERY_BEHIND_DOOR: Vector3 = Vector3(7.0, 3.0, -2.0)
const ROOM: Vector3 = Vector3(5.0, 0.3, -12.0)
const ROOM_BEHIND_GAP: Vector3 = Vector3(5.0, 0.3, -15.0)
const LOW_LIFT: Vector3 = Vector3(-6.5, 2.4, -7.5)
const HIGH_LIFT: Vector3 = Vector3(-6.5, 3.1, -7.5)
const ROOF: Vector3 = Vector3(5.0, 2.6, -14.0)
## In plan: open water of the canal, where the boat lies, and the pool.
const CANAL: Vector3 = Vector3(0.0, 0.0, -8.0)
const BOAT: Vector3 = Vector3(0.0, 0.0, -1.5)
const POOL: Vector3 = Vector3(0.0, 0.0, 7.0)

var _level: Node3D
var _baker: NavigationBaker
var _data: Array[NavigationData] = []
var _navigation: LevelNavigation


func before_all() -> void:
	_level = LEVEL.instantiate()
	add_child(_level)
	_baker = NavigationBaker.new(_level)
	for state: WaterSystem.State in STATES:
		_data.append(await _baker.bake(state))
	WaterSystem.set_state_immediately(WORKING)


func before_each() -> void:
	_navigation = _add_navigation()


func after_each() -> void:
	_navigation.free()
	WaterSystem.set_physics_process(true)
	WaterSystem.set_state_immediately(WORKING)


func after_all() -> void:
	_level.free()
	DirAccess.remove_absolute(SCRATCH_FILE)


func test_floors_that_are_dry_or_shallow() -> void:
	WaterSystem.set_state_immediately(DROUGHT)
	for place: Vector3 in [BED, WADING, TOO_DEEP]:
		assert_true(_navigation.can_reach(QUAY, place, WALK), "drought: down the ramp to %s" % place)
	WaterSystem.set_state_immediately(WORKING)
	assert_true(_navigation.can_reach(QUAY, WADING, WALK), "working: wades to 0.5 m")
	assert_false(_navigation.can_reach(QUAY, TOO_DEEP, WALK), "working: not to 1.35 m")
	assert_false(_navigation.can_reach(QUAY, BED, EVERYTHING), "working: nobody dives to the bed")
	WaterSystem.set_state_immediately(SURGE)
	assert_false(_navigation.can_reach(GALLERY_BEFORE_DOOR, QUAY, EVERYTHING), "surge: the quay is deep under water")


func test_wading_ends_at_the_depth_where_swimming_starts() -> void:
	var deepest: float = 0.0
	var z: float = 0.0
	while z < 4.0:
		var place: Vector3 = Vector3(5.0, 0.3 - 1.75 * z / 4.0, z)
		if _navigation.can_reach(QUAY, place, WALK):
			var end: Vector3 = _navigation.find_path(QUAY, place, WALK)[-1]
			if Vector2(end.x - place.x, end.z - place.z).length() < 0.05:
				deepest = -place.y
		z += 0.05
	assert_between(deepest, BALANCE.swim_from_m - 0.25, BALANCE.swim_from_m)


func test_deep_water_is_swum_on_the_surface() -> void:
	for state: WaterSystem.State in STATES:
		WaterSystem.set_state_immediately(state)
		assert_eq(_can_swim(CANAL, POOL), state != DROUGHT, "canal in state %d" % state)
		assert_eq(_can_swim(CANAL, BOAT), state != DROUGHT, "the boat does not matter, state %d" % state)
		assert_true(_can_swim(POOL, POOL + Vector3.RIGHT), "the pool is always deep, state %d" % state)
	for state: NavigationData in _data:
		for vertex: Vector3 in state.swim.vertices:
			assert_almost_eq(vertex.y, WaterSystem.level_of(state.state), 0.001)


func test_no_way_on_land_crosses_deep_water() -> void:
	assert_false(_navigation.can_reach(QUAY, BANK, ON_LAND), "the canal lies between")
	assert_true(_navigation.can_reach(QUAY, BANK, EVERYTHING), "a swimmer gets across")
	assert_false(_navigation.can_reach(QUAY, ISLAND, ON_LAND))
	assert_true(_navigation.can_reach(QUAY, ISLAND, EVERYTHING))
	WaterSystem.set_state_immediately(DROUGHT)
	assert_true(_navigation.can_reach(QUAY, BANK, ON_LAND), "in a drought over the bed and the rungs")
	assert_false(_navigation.can_reach(QUAY, BANK, WALK), "but not without the rungs")


func test_every_point_of_the_meshes_is_what_its_layer_says() -> void:
	for data: NavigationData in _data:
		WaterSystem.set_state_immediately(data.state)
		await wait_physics_frames(3)
		var water_y: float = WaterSystem.get_height()
		for place: Vector3 in _places_on(data.walk):
			var floor_y: float = _floor_below(place + Vector3.UP * 0.3)
			# A polygon spans a low step as a slope.
			assert_between(place.y - floor_y, -0.1, BALANCE.step_height_m, "floor at %s" % place)
			assert_lte(water_y - floor_y, BALANCE.swim_from_m + 0.01, "shallow at %s" % place)
			assert_true(_is_free(place, floor_y + 0.4, floor_y + 1.65), "free at %s" % place)
		for place: Vector3 in _places_on(data.swim):
			assert_gte(water_y - _floor_below(place), BALANCE.swim_from_m, "deep at %s" % place)
			assert_true(_is_free(place, water_y - 1.1, water_y + NavigationBaker.SWIM_AIR_M - 0.05), "free at %s" % place)


func test_a_low_edge_leads_out_of_the_water_and_a_high_one_only_in() -> void:
	assert_true(_navigation.can_reach(CANAL, QUAY, WALK | SWIM), "0.3 m above the water")
	assert_true(_navigation.can_reach(QUAY, CANAL, WALK | SWIM))
	assert_false(_navigation.can_reach(CANAL, BANK, WALK | SWIM), "0.7 m above the water")
	assert_true(_navigation.can_reach(BANK, CANAL, WALK | SWIM))
	WaterSystem.set_state_immediately(SURGE)
	assert_true(_navigation.can_reach(_on_water(CANAL), PILLAR, WALK | SWIM), "surge: 0.3 m above")
	assert_false(_navigation.can_reach(_on_water(CANAL), GALLERY_BEHIND_DOOR, WALK | SWIM), "0.5 m above")
	assert_true(_navigation.can_reach(GALLERY_BEHIND_DOOR, _on_water(CANAL), WALK | SWIM))


func test_the_ramp_leads_into_the_water() -> void:
	var from_wading: bool = false
	var data: NavigationData = _data[WORKING]
	for index: int in data.link_from.size():
		if data.link_from[index].y < -0.8:
			from_wading = true
			assert_eq(data.link_one_way[index], 0, "in and out")
	assert_true(from_wading)


func test_shore_links_keep_a_distance_and_stay_off_the_rail() -> void:
	for data: NavigationData in _data:
		var ends: PackedVector3Array = []
		for index: int in data.link_from.size():
			if data.link_layers[index] != SWIM:
				continue
			var from: Vector3 = data.link_from[index]
			var to: Vector3 = data.link_to[index]
			var crosses_rail: bool = from.x > 2.0 and to.x < 2.0 and from.z < -7.0 and from.y < 1.0
			assert_false(crosses_rail, "%s to %s" % [from, to])
			assert_lt(Vector2(from.x - to.x, from.z - to.z).length(), 1.01)
			ends.append(to)
		assert_lt(ends.size(), 40, "a sensible number of links")
	assert_true(_navigation.can_reach(CANAL, QUAY + Vector3(-2.7, 0.0, -4.5)), "around the end of the rail")


func test_rungs_from_the_bed_are_used_from_the_surface() -> void:
	WaterSystem.set_state_immediately(DROUGHT)
	assert_true(_navigation.can_reach(BED, BANK, ON_LAND), "drought: from the bed")
	WaterSystem.set_state_immediately(WORKING)
	var path: PackedVector3Array = _navigation.find_path(CANAL, BANK)
	assert_false(path.is_empty(), "working: from the surface")
	for point: Vector3 in path:
		assert_gt(point.y, -0.01, "never below the surface")
	WaterSystem.set_state_immediately(SURGE)
	assert_eq(_links_near(_data[SURGE], Vector3(-2.0, 2.5, 2.0)), 0, "surge: both ends are under water")
	assert_true(_navigation.can_reach(_on_water(CANAL), GALLERY_BEFORE_DOOR), "surge: up the rungs of the quay")


func test_rungs_that_are_closed_in_a_surge() -> void:
	assert_true(_navigation.can_reach(BANK, LOW_LIFT, ON_LAND))
	WaterSystem.set_state_immediately(SURGE)
	assert_false(_navigation.can_reach(_on_water(CANAL), HIGH_LIFT))
	assert_true(_navigation.can_reach(HIGH_LIFT, _on_water(CANAL)), "the raised deck is known, one can jump off")


func test_a_room_without_air_is_closed() -> void:
	for state: WaterSystem.State in [DROUGHT, WORKING]:
		WaterSystem.set_state_immediately(state)
		assert_true(_navigation.can_reach(QUAY, ROOM, WALK), "through the opening")
		assert_true(_navigation.can_reach(QUAY, ROOM_BEHIND_GAP, ON_LAND), "through the gap")
		assert_false(_navigation.can_reach(QUAY, ROOM_BEHIND_GAP, WALK), "the gap is a link")
	WaterSystem.set_state_immediately(SURGE)
	for place: Vector3 in [ROOM, ROOM_BEHIND_GAP]:
		assert_false(_navigation.can_reach(GALLERY_BEFORE_DOOR, _on_water(place)))


func test_a_drop_leads_only_down() -> void:
	assert_true(_leads_straight(GALLERY_BEHIND_DOOR, QUAY, ON_LAND))
	assert_false(_leads_straight(QUAY, GALLERY_BEHIND_DOOR, ON_LAND))
	assert_true(_navigation.can_reach(QUAY, GALLERY_BEHIND_DOOR, ON_LAND), "the long way: rungs and door")
	WaterSystem.set_state_immediately(SURGE)
	assert_true(_leads_straight(GALLERY_BEHIND_DOOR, _on_water(QUAY), EVERYTHING), "surge: into the water")
	assert_false(_leads_straight(_on_water(QUAY), GALLERY_BEHIND_DOOR, EVERYTHING))


func test_places_that_nobody_can_reach_are_left_out() -> void:
	for state: WaterSystem.State in STATES:
		WaterSystem.set_state_immediately(state)
		assert_false(_navigation.can_reach(ROOF, ROOF + Vector3.RIGHT), "state %d" % state)


func test_a_path_needs_its_start_and_its_target() -> void:
	assert_true(_navigation.can_reach(QUAY, QUAY + Vector3(0.0, 0.0, -1.0)))
	assert_false(_navigation.can_reach(QUAY, QUAY + Vector3.UP * 1.0), "a target in the air")
	assert_false(_navigation.can_reach(Vector3(20.0, 0.3, -4.0), QUAY), "a start outside the level")
	assert_true(_navigation.can_reach(CANAL + Vector3.DOWN * 1.5, QUAY), "the feet of a swimmer")
	var path: PackedVector3Array = _navigation.find_path(QUAY, WADING, WALK)
	assert_lt(path[0].distance_to(QUAY), 0.1)
	assert_lt(path[-1].distance_to(WADING), 0.1)


func test_an_opened_door_is_passed_from_both_sides() -> void:
	var route: RouteLink = _level.get_node("Links/Door")
	for state: WaterSystem.State in STATES:
		WaterSystem.set_state_immediately(state)
		assert_true(_leads_straight(GALLERY_BEFORE_DOOR, GALLERY_BEHIND_DOOR, ON_LAND))
		assert_false(_leads_straight(GALLERY_BEHIND_DOOR, GALLERY_BEFORE_DOOR, ON_LAND))
	route.one_way = false
	for state: WaterSystem.State in STATES:
		WaterSystem.set_state_immediately(state)
		assert_true(_leads_straight(GALLERY_BEHIND_DOOR, GALLERY_BEFORE_DOOR, ON_LAND), "state %d" % state)
	route.one_way = true
	WaterSystem.set_state_immediately(WORKING)
	assert_false(_leads_straight(GALLERY_BEHIND_DOOR, GALLERY_BEFORE_DOOR, ON_LAND), "as before")


## Characters ask NavigationServer3D themselves, so the door also has to tell of itself.
func test_the_signal_of_the_door_changes_the_map() -> void:
	var route: RouteLink = _level.get_node("Links/Door")
	route.add_user_signal("opened")
	_navigation.free()
	_navigation = _add_navigation()
	await wait_physics_frames(5)
	assert_false(_is_straight(_ask_server(GALLERY_BEHIND_DOOR, GALLERY_BEFORE_DOOR), GALLERY_BEFORE_DOOR))
	route.emit_signal(&"opened")
	route.one_way = false
	await wait_physics_frames(5)
	assert_true(_is_straight(_ask_server(GALLERY_BEHIND_DOOR, GALLERY_BEFORE_DOOR), GALLERY_BEFORE_DOOR))
	route.one_way = true


func test_each_state_has_a_mesh_of_its_own() -> void:
	for one: WaterSystem.State in STATES:
		assert_eq(_data[one].state, one)
		assert_gt(_data[one].walk.get_polygon_count(), 0)
		assert_gt(_data[one].swim.get_polygon_count(), 0)
		for other: WaterSystem.State in STATES:
			if one < other:
				assert_ne(_data[one].walk.vertices, _data[other].walk.vertices)
				assert_ne(_data[one].swim.vertices, _data[other].swim.vertices)


func test_the_mesh_changes_at_the_start_when_the_water_rises() -> void:
	WaterSystem.set_physics_process(false)
	for step: Array in [[DROUGHT, WORKING], [WORKING, SURGE], [DROUGHT, SURGE]]:
		WaterSystem.set_state_immediately(step[0])
		_assert_active(step[0], "before")
		WaterSystem.request_state(step[1])
		_assert_active(step[1], "at once, from %d to %d" % step)
		WaterSystem.advance(20.0)
		_assert_active(step[1], "on the way")
		_let_water_arrive()
		_assert_active(step[1], "at the end")


func test_the_mesh_changes_at_the_end_when_the_water_falls() -> void:
	WaterSystem.set_physics_process(false)
	for step: Array in [[SURGE, WORKING], [WORKING, DROUGHT], [SURGE, DROUGHT]]:
		WaterSystem.set_state_immediately(step[0])
		WaterSystem.request_state(step[1])
		_assert_active(step[0], "at the start, from %d to %d" % step)
		WaterSystem.advance(BALANCE.water_transition_s - 0.1)
		_assert_active(step[0], "just before the end")
		WaterSystem.advance(0.2)
		_assert_active(step[1], "the water stands")


func test_the_mesh_follows_water_that_turns_around() -> void:
	WaterSystem.set_physics_process(false)
	WaterSystem.request_state(SURGE)
	WaterSystem.advance(10.0)
	WaterSystem.request_state(WORKING)
	_assert_active(SURGE, "rising, then falling: the old mesh until the end")
	WaterSystem.advance(10.0)
	WaterSystem.request_state(SURGE)
	_assert_active(SURGE, "rising again")
	WaterSystem.advance(10.0)
	WaterSystem.request_state(DROUGHT)
	WaterSystem.advance(10.0)
	WaterSystem.request_state(WORKING)
	_assert_active(SURGE, "still above the working level, so still falling")
	_let_water_arrive()
	_assert_active(WORKING, "arrived")
	WaterSystem.request_state(DROUGHT)
	WaterSystem.advance(10.0)
	_assert_active(WORKING, "falling")
	WaterSystem.request_state(WORKING)
	_assert_active(WORKING, "falling, then rising")
	WaterSystem.request_state(DROUGHT)
	WaterSystem.advance(10.0)
	WaterSystem.request_state(SURGE)
	_assert_active(SURGE, "falling, then rising higher")
	WaterSystem.request_state(DROUGHT)
	WaterSystem.advance(38.0)
	WaterSystem.request_state(WORKING)
	_assert_active(WORKING, "from below the working level it rises")


func test_water_that_is_put_somewhere_changes_the_mesh_at_once() -> void:
	for state: WaterSystem.State in [SURGE, DROUGHT, SURGE, WORKING, DROUGHT, WORKING]:
		WaterSystem.set_state_immediately(state)
		_assert_active(state, "put to %d" % state)


func test_a_level_that_is_loaded_while_the_water_moves() -> void:
	WaterSystem.set_physics_process(false)
	WaterSystem.set_state_immediately(SURGE)
	WaterSystem.request_state(DROUGHT)
	for step: Array in [[10.0, SURGE], [25.0, WORKING], [5.0, DROUGHT]]:
		WaterSystem.advance(step[0])
		_navigation.free()
		_navigation = _add_navigation()
		_assert_active(step[1], "at %.2f m" % WaterSystem.get_height())


func test_the_server_uses_the_new_mesh_after_a_few_frames() -> void:
	await wait_physics_frames(5)
	assert_gt(_ask_server(QUAY, BED)[-1].distance_to(BED), 1.0)
	WaterSystem.set_state_immediately(DROUGHT)
	await wait_physics_frames(5)
	assert_lt(_ask_server(QUAY, BED)[-1].distance_to(BED), 0.1)


func test_nothing_happens_while_nothing_changes() -> void:
	await wait_physics_frames(5)
	var map: RID = _navigation.get_world_3d().navigation_map
	var before: int = NavigationServer3D.map_get_iteration_id(map)
	_navigation.find_path(QUAY, BANK)
	await wait_physics_frames(20)
	_navigation.find_path(QUAY, BANK)
	assert_eq(NavigationServer3D.map_get_iteration_id(map), before)
	assert_false(_navigation.is_processing() or _navigation.is_physics_processing())


func test_it_leaves_nothing_behind() -> void:
	var map: RID = _navigation.get_world_3d().navigation_map
	await wait_physics_frames(2)
	assert_eq(NavigationServer3D.map_get_regions(map).size(), 2, "only the active state")
	_level.remove_child(_navigation)
	await wait_physics_frames(2)
	assert_eq(NavigationServer3D.map_get_regions(map).size(), 0)
	assert_eq(NavigationServer3D.map_get_links(map).size(), 0)


func test_two_bakes_give_the_same_file() -> void:
	var files: Array[PackedByteArray] = []
	for state: WaterSystem.State in STATES:
		ResourceSaver.save(_data[state], SCRATCH_FILE, ResourceSaver.FLAG_COMPRESS)
		var first: PackedByteArray = FileAccess.get_file_as_bytes(SCRATCH_FILE)
		assert_gt(first.size(), 500)
		ResourceSaver.save(await _baker.bake(state), SCRATCH_FILE, ResourceSaver.FLAG_COMPRESS)
		assert_eq(FileAccess.get_file_as_bytes(SCRATCH_FILE), first, "state %d" % state)
		files.append(first)
	assert_ne(files[0], files[1])


func test_a_changed_level_is_noticed() -> void:
	for data: NavigationData in _data:
		assert_true(await _baker.is_up_to_date(data), "nothing has changed")
	var island: Block = _level.get_node("Ground/Island")
	island.position.x += 0.01
	assert_false(await _baker.is_up_to_date(_data[WORKING]), "a block has moved")
	island.position.x -= 0.01
	var boat: Block = _level.get_node("Moving/Boat")
	boat.position.x += 1.0
	assert_true(await _baker.is_up_to_date(_data[WORKING]), "the boat does not count")
	boat.position.x -= 1.0
	var gap: RouteLink = _level.get_node("Links/Gap")
	gap.closed_in = 0
	assert_true(await _baker.is_up_to_date(_data[WORKING]), "a link is as before in this state")
	assert_false(await _baker.is_up_to_date(_data[SURGE]), "and open in this one")
	gap.closed_in = 1 << SURGE
	assert_true(await _baker.is_up_to_date(_data[SURGE]), "all as it was")


func test_the_baked_files_are_as_new_as_the_level() -> void:
	var real: LevelNavigation = autofree(REAL_NAVIGATION.instantiate())
	assert_eq(real.data.size(), 3)
	var level: Node3D = add_child_autofree(REAL_LEVEL.instantiate())
	var baker: NavigationBaker = NavigationBaker.new(level)
	# Leaves of gates and other moving parts are somewhere on their way. It must not matter.
	WaterSystem.request_state(SURGE)
	await wait_physics_frames(30)
	for state: WaterSystem.State in [WORKING, SURGE, DROUGHT]:
		assert_eq(real.data[state].state, state)
		assert_true(await baker.is_up_to_date(real.data[state]), "%s: run tools/bake_navigation.sh" % (
			real.data[state].resource_path
		))


func _add_navigation() -> LevelNavigation:
	var navigation: LevelNavigation = LevelNavigation.new()
	navigation.data = _data
	_level.add_child(navigation)
	return navigation


## The active mesh, by its name and by what it lets somebody do right now.
func _assert_active(state: WaterSystem.State, text: String) -> void:
	assert_eq(_navigation.get_active_state(), state, text)
	assert_eq(_navigation.can_reach(QUAY, BED, WALK), state == DROUGHT, "%s: over the bed" % text)
	assert_eq(_navigation.can_reach(QUAY, ROOM, WALK), state != SURGE, "%s: into the low room" % text)


func _let_water_arrive() -> void:
	WaterSystem.advance(BALANCE.water_transition_s + 1.0)


func _on_water(place: Vector3) -> Vector3:
	return Vector3(place.x, WaterSystem.get_height(), place.z)


func _can_swim(from: Vector3, to: Vector3) -> bool:
	return _navigation.can_reach(_on_water(from), _on_water(to), SWIM)


## Asks the server as a character does, without LevelNavigation.
func _ask_server(from: Vector3, to: Vector3) -> PackedVector3Array:
	var map: RID = _navigation.get_world_3d().navigation_map
	return NavigationServer3D.map_get_path(map, from, to, true, ON_LAND)


## If there is a way that is not much longer than the distance. Door, drop and rungs form a
## loop in the small level, so one gets everywhere the long way round.
func _leads_straight(from: Vector3, to: Vector3, layers: int) -> bool:
	return _is_straight(_navigation.find_path(from, to, layers), to)


func _is_straight(path: PackedVector3Array, to: Vector3) -> bool:
	var length: float = 0.0
	for index: int in range(1, path.size()):
		length += path[index - 1].distance_to(path[index])
	return not path.is_empty() and path[-1].distance_to(to) < 0.5 and length < path[0].distance_to(to) * 1.5


## The middle of every polygon, and points between it and the corners.
func _places_on(mesh: NavigationMesh) -> PackedVector3Array:
	var places: PackedVector3Array = []
	var vertices: PackedVector3Array = mesh.get_vertices()
	for index: int in mesh.get_polygon_count():
		var polygon: PackedInt32Array = mesh.get_polygon(index)
		var middle: Vector3 = Vector3.ZERO
		for corner: int in polygon:
			middle += vertices[corner] / polygon.size()
		places.append(middle)
		for corner: int in polygon:
			places.append(middle.lerp(vertices[corner], 0.9))
	return places


func _floor_below(place: Vector3) -> float:
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		place, place + Vector3.DOWN * 20.0, 1 | 2, [(_level.get_node("Moving/Boat") as Block).get_rid()]
	)
	var hit: Dictionary = _level.get_world_3d().direct_space_state.intersect_ray(ray)
	return (hit["position"] as Vector3).y if not hit.is_empty() else -INF


## If a body of 0.25 m radius fits between these heights.
func _is_free(place: Vector3, from_y: float, to_y: float) -> bool:
	var body: CylinderShape3D = CylinderShape3D.new()
	body.radius = 0.25
	body.height = to_y - from_y
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = body
	query.transform = Transform3D(Basis.IDENTITY, Vector3(place.x, (from_y + to_y) * 0.5, place.z))
	query.collision_mask = 1 | 2
	query.exclude = [(_level.get_node("Moving/Boat") as Block).get_rid()]
	return _level.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


func _links_near(data: NavigationData, place: Vector3) -> int:
	var count: int = 0
	for index: int in data.link_from.size():
		if data.link_layers[index] == LevelNavigation.CLIMB and data.link_from[index].distance_to(place) < 1.0:
			count += 1
	return count
