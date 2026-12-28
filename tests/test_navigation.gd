extends GutTest
## Criterion 1.7: every water state has its own navigation mesh, and the active one follows
## the water. The rules of the baker are tested on a small level, tests/navigation_level.tscn,
## that is baked here. The mesh for feelers is tested in the real level with its baked files.

const LEVEL: PackedScene = preload("res://tests/navigation_level.tscn")
const REAL_LEVEL: PackedScene = preload("res://level/dry_ford.tscn")
const REAL_NAVIGATION: PackedScene = preload("res://level/level_navigation.tscn")
const BALANCE: Balance = preload("res://data/balance.tres")

const DROUGHT: WaterSystem.State = WaterSystem.State.DROUGHT
const WORKING: WaterSystem.State = WaterSystem.State.WORKING
const SURGE: WaterSystem.State = WaterSystem.State.SURGE
const STATES: Array[WaterSystem.State] = [DROUGHT, WORKING, SURGE]

const WALK: int = LevelNavigation.WALK
const ON_LAND: int = LevelNavigation.WALK | LevelNavigation.CLIMB
const SWIM: int = LevelNavigation.SWIM
const EVERYTHING: int = LevelNavigation.EVERYTHING
const DEEP: int = LevelNavigation.DEEP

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
## From the canal to the wall, before the doorway of the room.
const ACROSS_QUAY: AABB = AABB(Vector3(1.5, 0.0, -9.4), Vector3(7.0, 1.2, 1.4))
## Round the foot of the rungs to the gallery.
const AT_RUNGS: AABB = AABB(Vector3(5.3, 0.0, -7.5), Vector3(1.2, 1.0, 1.0))

# The real level, in the coordinates of phases/phase-1/plan.md.
const BRICKWORK_Z: float = -26.75
const PASSAGE_END_Z: float = -76.5
const PASSAGE_HALF_WIDTH: float = 1.5
const PASSAGE_CEILING: float = 1.6
## The front of the leaves of the gates.
const GATES_Z: float = -92.93
const SLUICE_END_Z: float = -101.5
const SLUICE_HALF_WIDTH: float = 10.0
## The wall between the far bank and the water behind the gates.
const BEHIND_GATES_X: float = -3.4
## The wall across the hall, in plan where it stands over the channel, and its underside.
const CROSS_WALL: Rect2 = Rect2(-3.0, -89.5, 6.0, 0.6)
const CROSS_WALL_CEILING: float = 1.9
## The settling chamber behind the tunnels, in plan. No water that a feeler fits through leads there.
const SETTLING: Rect2 = Rect2(-26.4, -101.0, 5.0, 23.4)
## The tunnels that only a surge floods: the service tunnel, the machine chamber, the way from there into
## the store, and the store. They belong to the water of the hall.
const TUNNELS: Array[Rect2] = [Rect2(-14.6, -78.5, 4.6, 1.2), Rect2(-19.6, -83.6, 5.0, 6.6),
	Rect2(-16.2, -84.2, 1.1, 0.6), Rect2(-19.6, -88.6, 5.0, 4.4)]
## In plan: each of the pools of a drought, and the dry way or the island beside it.
const POOLS: Array[Vector3] = [Vector3(-0.45, 0.0, -39.5), Vector3(0.45, 0.0, -59.5), Vector3(0.45, 0.0, -84.8),
	Vector3(-22.4, 0.0, -90.0)]
const LEDGES: Array[Vector3] = [Vector3(1.05, 0.0, -39.5), Vector3(-1.05, 0.0, -59.5), Vector3(-2.55, 0.0, -84.8),
	Vector3(-25.6, 0.0, -89.4)]
## At the far end of the settling chamber, in the machine chamber and in the store.
const SETTLING_END: Vector3 = Vector3(-24.0, 0.0, -100.0)
const MACHINE: Vector3 = Vector3(-15.4, 0.0, -80.0)
const STORE: Vector3 = Vector3(-17.0, 0.0, -86.5)
const FORD: Vector3 = Vector3(0.8, 0.0, -49.5)
const ISLAND_IN_FORD: Vector3 = Vector3(-1.05, 0.0, -49.5)
const HALL_END: Vector3 = Vector3(0.0, 0.0, -28.0)
const BEFORE_GATES: Vector3 = Vector3(0.0, 0.0, -91.5)
const FAR_BANK: Vector3 = Vector3(-6.0, 0.0, -83.0)
## Where a feeler does not get: the hall behind the brickwork, the water behind the gates, and
## the way out of the passage above a surge.
const HALL: Vector3 = Vector3(0.0, 0.0, -25.0)
const BEHIND_GATES: Vector3 = Vector3(0.0, 0.0, -97.0)
## On both ends of the gangway behind the gates, which enemies do not use, and in its middle.
const AT_GANGWAY: Vector3 = Vector3(4.5, 3.0, -94.85)
const ON_GANGWAY: Vector3 = Vector3(0.0, 3.0, -94.85)
const IN_OSTAPS_ROOM: Vector3 = Vector3(-8.5, 3.0, -94.0)
const WAY_OUT: Vector3 = Vector3(-3.0, 3.1, -28.0)
## How dense the points are that are looked at, and how far from a wall a body of a feeler may
## end, whose radius is 0.3 m: the engine straightens the edges by up to one cell.
const GRID_M: float = 0.25
## So far beside a ceiling that lies in the water the mesh is lower than the surface: it rises by half a
## metre in one, and the engine lets the slope run out in long triangles.
const BESIDE_CEILING_M: float = 2.7
const FEELER_BODY_M: float = 0.24

var _scratch_file: String = ScratchFiles.path_of("navigation.res")
var _level: Node3D
var _baker: NavigationBaker
var _data: Array[NavigationData] = []
var _navigation: LevelNavigation
## The real level in a world of its own, from the first test that needs it. There is only one,
## because parts of the hall find each other through node groups.
var _real_world: SubViewport
var _real_level: Node3D
var _real_navigation: LevelNavigation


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
	if _real_world != null:
		_real_world.free()
	DirAccess.remove_absolute(_scratch_file)
	assert_false(FileAccess.file_exists(_scratch_file), "nothing is left behind")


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


# What falls during the game


## The space reaches from wall to wall across the quay, before the doorway of the room.
func test_a_filled_space_closes_the_floor_in_every_state() -> void:
	var before_doorway: Vector3 = Vector3(5.0, 0.3, -9.7)
	_navigation.set_blocked(ACROSS_QUAY, true)
	for state: WaterSystem.State in STATES:
		WaterSystem.set_state_immediately(state)
		for layers: int in [WALK, ON_LAND]:
			assert_false(_navigation.can_reach(QUAY, before_doorway, layers), "state %d: past it" % state)
			assert_false(_navigation.can_reach(before_doorway, QUAY, layers), "state %d: back" % state)
		assert_false(_navigation.can_reach(QUAY, ACROSS_QUAY.get_center(), EVERYTHING), "state %d: into it" % state)
		assert_eq(_navigation.can_reach(before_doorway, ROOM, WALK), state != SURGE, "state %d: behind it as before" % state)
	WaterSystem.set_state_immediately(WORKING)
	assert_true(_navigation.can_reach(QUAY, WADING, WALK), "before it as before")


func test_a_way_leads_round_a_filled_space_that_leaves_room() -> void:
	var pile: AABB = AABB(Vector3(4.0, 0.0, -8.0), Vector3(2.0, 1.0, 2.0))
	var behind: Vector3 = Vector3(5.0, 0.3, -9.2)
	var straight: float = _length_of(_navigation.find_path(QUAY, behind, WALK))
	_navigation.set_blocked(pile, true)
	for state: WaterSystem.State in [DROUGHT, WORKING]:
		WaterSystem.set_state_immediately(state)
		for ends: Array in [[QUAY, behind], [behind, QUAY], [Vector3(2.8, 0.3, -7.0), Vector3(7.2, 0.3, -7.0)]]:
			var path: PackedVector3Array = _navigation.find_path(ends[0], ends[1], WALK)
			assert_gt(path.size(), 2, "state %d: from %.1v to %.1v" % [state, ends[0], ends[1]])
			for index: int in range(1, path.size()):
				assert_null(pile.grow(-0.02).intersects_segment(path[index - 1], path[index]), "state %d: beside it" % state)
	assert_between(_length_of(_navigation.find_path(QUAY, behind, WALK)), straight + 0.1, straight + 3.0, "by the shorter side")


## The first change comes before the server has taken over anything of the level, as in a loaded game.
func test_a_filled_space_closes_the_water() -> void:
	# Over the banks as well, which a surge covers.
	var across: AABB = AABB(Vector3(-8.5, -2.0, 1.0), Vector3(17.0, 5.0, 1.0))
	for state: WaterSystem.State in [WORKING, SURGE]:
		_navigation.set_blocked(across, true)
		WaterSystem.set_state_immediately(state)
		assert_false(_can_swim(CANAL, POOL), "state %d" % state)
		_navigation.set_blocked(across, false)
		assert_true(_can_swim(CANAL, POOL), "state %d, opened again" % state)


func test_no_link_begins_or_ends_in_a_filled_space() -> void:
	assert_true(_leads_straight(GALLERY_BEFORE_DOOR, GALLERY_BEHIND_DOOR, ON_LAND))
	assert_true(_navigation.can_reach(QUAY, GALLERY_BEFORE_DOOR, ON_LAND), "by the rungs")
	var before_door: AABB = AABB(Vector3(5.9, 2.5, -6.1), Vector3(2.2, 1.0, 1.0))
	_navigation.set_blocked(before_door, true)
	for state: WaterSystem.State in STATES:
		WaterSystem.set_state_immediately(state)
		assert_false(_leads_straight(GALLERY_BEFORE_DOOR, GALLERY_BEHIND_DOOR, ON_LAND), "state %d: the door" % state)
	_navigation.set_blocked(before_door, false)
	_navigation.set_blocked(AT_RUNGS, true)
	for state: WaterSystem.State in STATES:
		WaterSystem.set_state_immediately(state)
		assert_false(_navigation.can_reach(QUAY, GALLERY_BEFORE_DOOR, ON_LAND), "state %d: the foot of the rungs" % state)
		assert_true(_leads_straight(GALLERY_BEFORE_DOOR, GALLERY_BEHIND_DOOR, ON_LAND), "state %d: the door again" % state)


## Not one point of any way is another one than before.
func test_what_is_opened_again_is_as_it_was() -> void:
	var before: Array[PackedVector3Array] = _ways_everywhere()
	_navigation.set_blocked(ACROSS_QUAY, false)
	assert_eq(_ways_everywhere(), before, "opened without having been filled")
	_navigation.set_blocked(ACROSS_QUAY, true)
	var filled: Array[PackedVector3Array] = _ways_everywhere()
	assert_ne(filled, before)
	_navigation.set_blocked(ACROSS_QUAY, true)
	assert_eq(_ways_everywhere(), filled, "filled twice")
	_navigation.set_blocked(ACROSS_QUAY, false)
	assert_eq(_ways_everywhere(), before, "opened once")
	_navigation.set_blocked(ACROSS_QUAY, false)
	assert_eq(_ways_everywhere(), before, "opened twice")


## Two spaces do not know of each other.
func test_one_of_two_filled_spaces_is_opened() -> void:
	_navigation.set_blocked(AT_RUNGS, true)
	var only_rungs: Array[PackedVector3Array] = _ways_everywhere()
	assert_false(_navigation.can_reach(QUAY, GALLERY_BEFORE_DOOR, ON_LAND), "before the server knows the links")
	_navigation.set_blocked(ACROSS_QUAY, true)
	_navigation.set_blocked(ACROSS_QUAY, false)
	assert_eq(_ways_everywhere(), only_rungs)


## Characters ask NavigationServer3D themselves.
func test_the_server_knows_of_a_filled_space_after_a_few_frames() -> void:
	await wait_physics_frames(5)
	var before_doorway: Vector3 = Vector3(5.0, 0.3, -9.7)
	assert_true(_is_straight(_ask_server(QUAY, before_doorway), before_doorway))
	_navigation.set_blocked(ACROSS_QUAY, true)
	await wait_physics_frames(5)
	assert_false(_is_straight(_ask_server(QUAY, before_doorway), before_doorway))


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
	assert_eq(NavigationServer3D.map_get_regions(map).size(), 3, "only the active state: dry floors, wet floors, water")
	_level.remove_child(_navigation)
	await wait_physics_frames(2)
	assert_eq(NavigationServer3D.map_get_regions(map).size(), 0)
	assert_eq(NavigationServer3D.map_get_links(map).size(), 0)


func test_two_bakes_give_the_same_file() -> void:
	var files: Array[PackedByteArray] = []
	for state: WaterSystem.State in STATES:
		ResourceSaver.save(_data[state], _scratch_file, ResourceSaver.FLAG_COMPRESS)
		var first: PackedByteArray = FileAccess.get_file_as_bytes(_scratch_file)
		assert_gt(first.size(), 500)
		ResourceSaver.save(await _baker.bake(state), _scratch_file, ResourceSaver.FLAG_COMPRESS)
		assert_eq(FileAccess.get_file_as_bytes(_scratch_file), first, "state %d" % state)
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


func test_a_level_without_the_zones_of_feelers_has_no_water_for_them() -> void:
	for data: NavigationData in _data:
		assert_eq(data.deep.get_polygon_count(), 0)


## A basin in a surge, which the real level has no such places for: open water, then a ceiling
## at 1.6, and at its end a wall with a hole to crawl through into a hidden room.
func test_the_rules_for_feelers_under_a_ceiling() -> void:
	var world: SubViewport = add_child_autofree(SubViewport.new())
	world.own_world_3d = true
	var basin: Node3D = Node3D.new()
	world.add_child(basin)
	var zone: Zone = Zone.new()
	zone.number = 5
	for part: String in ["Floor", "Walls", "Markers"]:
		var node: Node3D = Node3D.new()
		node.name = part
		zone.add_child(node)
	var entry: Marker3D = Marker3D.new()
	entry.position = Vector3(0.0, -1.45, -3.0)
	zone.get_node("Markers").add_child(entry)
	_add_block(zone.get_node("Floor"), Vector3(0.0, -1.95, -8.0), Vector3(6.0, 1.0, 16.0))
	_add_block(zone.get_node("Walls"), Vector3(0.0, 2.6, -11.0), Vector3(6.0, 2.0, 10.0))
	_add_block(zone.get_node("Walls"), Vector3(0.0, 0.7, -12.0), Vector3(6.0, 2.1, 0.5))
	# Both posts end 0.7 m below the surface. Beside the second one the way already leads down.
	_add_block(zone.get_node("Walls"), Vector3(0.0, 0.175, -1.5), Vector3(0.2, 3.25, 0.2))
	_add_block(zone.get_node("Walls"), Vector3(0.0, 0.175, -5.2), Vector3(0.2, 3.25, 0.2))
	basin.add_child(zone)
	var baker: NavigationBaker = NavigationBaker.new(basin)
	var mesh: NavigationMesh = (await baker.bake(SURGE)).deep
	assert_eq(_count_pieces(mesh), 1, "without the hidden room")
	var heights: Dictionary[Vector2i, float] = {}
	for place: Vector3 in _grid_on(mesh):
		heights[_grid_cell(place)] = place.y
	assert_almost_eq(heights.get(_grid_cell(Vector3(0.0, 0.0, -1.5)), INF), 2.5, 0.001, "over the first post")
	assert_false(heights.has(_grid_cell(Vector3(0.0, 0.0, -5.25))), "not over the second one")
	assert_true(heights.has(_grid_cell(Vector3(1.5, 0.0, -5.25))), "but beside it")
	assert_almost_eq(heights.get(_grid_cell(Vector3(0.0, 0.0, -9.0)), INF), 1.5, 0.05, "below the ceiling")
	for place: Vector2i in heights:
		assert_gt(place.y * GRID_M, -11.75, "not into the hole at %s" % place)


## Every corner, the middle of every polygon and a grid of points between them.
func test_feelers_have_room_and_deep_water_everywhere() -> void:
	for state: WaterSystem.State in STATES:
		await _open_real_level(state)
		var water_y: float = WaterSystem.get_height()
		var mesh: NavigationMesh = _real_navigation.data[state].deep
		var places: PackedVector3Array = _grid_on(mesh)
		assert_gt(places.size(), 200, "state %d" % state)
		places.append_array(mesh.vertices)
		places.append_array(_places_on(mesh))
		var wrong: PackedStringArray = []
		for place: Vector3 in places:
			if not _is_in_feeler_zones(place):
				wrong.append("outside at %s" % place)
			if place.y - _real_floor_below(place) < BALANCE.feeler_depth_m:
				wrong.append("too shallow at %s" % place)
			# Behind the gates it never goes, see Bounds/BehindGates in actors/enemies.tscn.
			if place.z > GATES_Z and not _has_room(place, FEELER_BODY_M):
				wrong.append("no room at %s" % place)
			if place.y > minf(water_y, _ceiling_over(place)) + 0.001:
				wrong.append("above the water or in the ceiling at %s" % place)
			# From one body before the end of the passage the mesh rises to the surface, and on both sides
			# of the wall over the channel, under which it lies as high as that lets it.
			var is_near_passage: bool = water_y > PASSAGE_CEILING and place.z > PASSAGE_END_Z - 3.0 and place.x > -4.5
			var is_near_wall: bool = water_y > CROSS_WALL_CEILING \
					and CROSS_WALL.grow(BESIDE_CEILING_M).has_point(Vector2(place.x, place.z)) \
					and place.y > CROSS_WALL_CEILING - 0.25
			if not is_near_passage and not is_near_wall and not is_equal_approx(place.y, water_y):
				wrong.append("not on the surface at %s" % place)
		assert_eq(wrong.size(), 0, "state %d: %s" % [state, ", ".join(wrong.slice(0, 5))])


## The other way round: wherever a body fits into deep water, there is the mesh.
func test_feelers_get_everywhere_where_the_water_is_deep() -> void:
	for state: WaterSystem.State in STATES:
		await _open_real_level(state)
		var water_y: float = WaterSystem.get_height()
		var on_mesh: Dictionary[Vector2i, bool] = {}
		for place: Vector3 in _grid_on(_real_navigation.data[state].deep):
			on_mesh[_grid_cell(place)] = true
		var missing: PackedStringArray = []
		var expected: int = 0
		for column: int in range(floori(SETTLING.position.x / GRID_M), ceili(SLUICE_HALF_WIDTH / GRID_M)):
			for row: int in range(floori(SLUICE_END_Z / GRID_M), ceili(BRICKWORK_Z / GRID_M)):
				var place: Vector3 = Vector3(column * GRID_M, water_y, row * GRID_M)
				if not _is_in_feeler_zones(place):
					continue
				place.y = minf(water_y, _ceiling_over(place) - 0.05)
				# A little more than the feeler needs, so that nothing depends on rounding.
				if (
					_real_floor_below(place) == -INF
					or not _has_room(place + Vector3.DOWN * 0.05, 0.42)
					or not _has_room(place, 0.42)
				):
					continue
				expected += 1
				if not on_mesh.has(_grid_cell(place)):
					missing.append(str(place))
		assert_gt(expected, 100, "state %d" % state)
		assert_eq(missing.size(), 0, "state %d: %s" % [state, ", ".join(missing.slice(0, 5))])


## The pools of the passage are joined by the ford between them. No way leads to the sluice hall, and none
## from there into the settling chamber.
func test_a_drought_leaves_feelers_the_water_of_the_passage_and_the_pools_of_the_sluice_hall() -> void:
	await _open_real_level(DROUGHT)
	assert_eq(_count_pieces(_real_navigation.data[DROUGHT].deep), 3)
	assert_true(_can_feeler_reach(POOLS[3], SETTLING_END), "round both islands")
	for from: Vector3 in POOLS + [FORD]:
		for to: Vector3 in POOLS + [FORD]:
			var is_joined: bool = _water_of(from) == _water_of(to)
			assert_eq(_can_feeler_reach(from, to), is_joined, "from %s to %s" % [from, to])
	for place: Vector3 in LEDGES + [HALL_END, ISLAND_IN_FORD, Vector3(0.0, 0.0, -78.0), BEFORE_GATES]:
		assert_gt(_real_floor_below(_on_water(place) + Vector3.UP), WaterSystem.get_height(), "floor at %s" % place)
		assert_false(_can_feeler_reach(place, place), "dry at %s" % place)


## The settling chamber stays a water of its own: its drain is dry at the working level, and too low and
## too narrow for a feeler in a surge.
func test_feelers_swim_through_both_zones_when_the_water_is_higher() -> void:
	for state: WaterSystem.State in [WORKING, SURGE]:
		await _open_real_level(state)
		# In a surge the platform is so near above the water behind the gates that a way leads in.
		assert_eq(_count_pieces(_real_navigation.data[state].deep), 3 if state == SURGE else 2, "state %d" % state)
		var places: Array[Vector3] = [HALL_END, BEFORE_GATES, SETTLING_END]
		places.append_array(POOLS)
		if state == SURGE:
			places.append_array([FAR_BANK, MACHINE, STORE])
		for from: Vector3 in places:
			for to: Vector3 in places:
				var is_joined: bool = SETTLING.has_point(Vector2(from.x, from.z)) == SETTLING.has_point(Vector2(to.x, to.z))
				assert_eq(_can_feeler_reach(from, to), is_joined, "state %d, from %s to %s" % [state, from, to])
		for place: Vector3 in [HALL, BEHIND_GATES, WAY_OUT]:
			assert_false(_can_feeler_reach(HALL_END, place), "state %d, to %s" % [state, place])
			assert_false(_can_feeler_reach(place, HALL_END), "state %d, from %s" % [state, place])
	await _open_real_level(WORKING)
	for place: Vector3 in [FAR_BANK, MACHINE, STORE]:
		assert_false(_can_feeler_reach(place, place), "dry at %s" % place)


## In a surge one could get into the water behind the gates, so the baked rungs there lead out of
## it. In the other states nothing leads in, and the rungs are closed.
func test_a_surge_leads_out_of_the_water_behind_the_gates() -> void:
	for state: WaterSystem.State in STATES:
		await _open_real_level(state)
		var is_out: bool = _real_navigation.can_reach(_on_water(BEHIND_GATES), AT_GANGWAY)
		assert_eq(is_out, state == SURGE, "state %d" % state)


func test_enemies_do_not_walk_over_the_gangway() -> void:
	for state: WaterSystem.State in STATES:
		await _open_real_level(state)
		var map: RID = _real_navigation.get_world_3d().navigation_map
		var nearest: Vector3 = NavigationServer3D.map_get_closest_point(map, ON_GANGWAY)
		assert_gt(nearest.distance_to(ON_GANGWAY), 0.45, "state %d: no mesh on it" % state)
		for point: Vector3 in _real_navigation.find_path(AT_GANGWAY, IN_OSTAPS_ROOM, ON_LAND):
			assert_false(point.y > 2.7 and absf(point.x) < 2.0, "state %d: the way at %.1v" % [state, point])
	assert_false(_real_navigation.can_reach(AT_GANGWAY, ON_GANGWAY, ON_LAND))


## Out of the channel in the sluice hall one climbs up only on the right. From the left bank everybody gets down
## to the bed, and nobody back: who runs from the dam comes out of the machine chamber over the edge.
func test_the_left_bank_of_the_sluice_hall_leads_only_down_to_the_bed() -> void:
	await _open_real_level(DROUGHT)
	var bank: Vector3 = Vector3(FAR_BANK.x, 0.3, FAR_BANK.z)
	var bed: Vector3 = Vector3(0.0, -1.45, -78.0)
	var platform: Vector3 = Vector3(5.0, 3.0, -86.0)
	assert_true(_real_navigation.can_reach(bank, bed, ON_LAND), "down over the edge")
	assert_true(_real_navigation.can_reach(Vector3(MACHINE.x, 0.3, MACHINE.z), platform, ON_LAND), "and up on the right")
	assert_false(_real_navigation.can_reach(bank, bed, WALK), "nobody who hunts jumps after her")
	for layers: int in [ON_LAND, EVERYTHING]:
		assert_false(_real_navigation.can_reach(bed, bank, layers), "not up on the left")
		assert_false(_real_navigation.can_reach(platform, bank, layers), "nor over the gangway")


## At the end of the passage the way comes up from below the ceiling to the surface.
func test_a_feeler_fits_along_its_whole_way_in_a_surge() -> void:
	await _open_real_level(SURGE)
	for ways: Array in [[HALL_END, FAR_BANK], [FAR_BANK, HALL_END], [HALL_END, BEFORE_GATES], [BEFORE_GATES, POOLS[2]],
			[BEFORE_GATES, STORE], [STORE, HALL_END], [POOLS[3], SETTLING_END]]:
		var path: PackedVector3Array = _real_navigation.find_path(_at_feeler_height(ways[0]), _at_feeler_height(ways[1]), DEEP)
		assert_gt(path.size(), 1)
		var steepest: float = 0.0
		var wrong: PackedStringArray = []
		for index: int in range(1, path.size()):
			var way: Vector3 = path[index] - path[index - 1]
			steepest = maxf(steepest, absf(way.y) / maxf(Vector2(way.x, way.z).length(), 0.01))
			for step: int in ceili(way.length() / 0.1):
				var place: Vector3 = path[index - 1] + way * step / ceili(way.length() / 0.1)
				if not _has_room(place, FEELER_BODY_M):
					wrong.append(str(place))
		assert_eq(wrong.size(), 0, "no room at %s" % ", ".join(wrong.slice(0, 5)))
		assert_lt(steepest, 1.0, "at most 45 degrees")


## Asks as an enemy does. A noise is heard on dry ground too, and the feeler comes as near as its
## water lets it: that of the passage with the ford between the pools, or one of the pools of the sluice
## hall and of the settling chamber.
func test_a_way_toward_a_noise_ends_at_the_nearest_place_in_its_water() -> void:
	await _open_real_level(DROUGHT)
	var map: RID = _real_navigation.get_world_3d().navigation_map
	for index: int in POOLS.size():
		var pool: PackedVector3Array = _water_joined_to(POOLS[index])
		var noises: PackedVector3Array = [
			LEDGES[index], LEDGES[index] + Vector3(0.0, 0.0, 1.5), POOLS[index] + Vector3(0.3, 0.0, 6.0),
			POOLS[index] + Vector3(-0.3, 0.0, -6.0), POOLS[(index + 1) % 4], POOLS[(index + 2) % 4], POOLS[(index + 3) % 4],
		]
		for noise: Vector3 in noises:
			noise.y = -1.45
			var from: Vector3 = _on_water(POOLS[index]) + Vector3(0.0, 0.0, -1.0)
			var path: PackedVector3Array = NavigationServer3D.map_get_path(map, from, noise, true, DEEP)
			assert_gt(path.size(), 0, "from %s to %s" % [from, noise])
			if path.is_empty():
				continue
			assert_lt(path[0].distance_to(from), 0.05, "begins where the feeler is")
			var nearest: float = INF
			for place: Vector3 in pool:
				nearest = minf(nearest, place.distance_to(noise))
			assert_almost_eq(path[-1].distance_to(noise), nearest, 0.03, "from %s to %s" % [from, noise])
			var is_in_pool: bool = false
			for place: Vector3 in pool:
				is_in_pool = is_in_pool or place.distance_to(path[-1]) < GRID_M
			assert_true(is_in_pool, "%s is in the same water" % path[-1])


func test_the_water_of_feelers_is_joined_to_nothing() -> void:
	assert_eq(EVERYTHING & DEEP, 0)
	await _open_real_level(SURGE)
	var from: Vector3 = _at_feeler_height(POOLS[0])
	assert_false(_real_navigation.can_reach(from, _at_feeler_height(POOLS[1])), "nobody else gets under the ceiling")
	for state: NavigationData in _real_navigation.data:
		for link: int in state.link_layers:
			assert_eq(link & DEEP, 0)
	await _open_real_level(WORKING)
	assert_true(_real_navigation.can_reach(_on_water(POOLS[0]), _on_water(POOLS[1])), "a swimmer goes on the surface")
	assert_eq(NavigationServer3D.map_get_regions(_real_navigation.get_world_3d().navigation_map).size(), 4)


func test_the_water_of_feelers_changes_with_the_other_meshes() -> void:
	await _open_real_level(SURGE)
	WaterSystem.set_physics_process(false)
	WaterSystem.request_state(DROUGHT)
	WaterSystem.advance(BALANCE.water_transition_s - 0.1)
	var high: Array[Vector3] = [_at_height(POOLS[0], 1.5), _at_height(LEDGES[0], 1.5)]
	assert_true(_real_navigation.can_reach(high[0], high[1], DEEP), "falling: the mesh of the surge until the end")
	WaterSystem.advance(0.2)
	assert_false(_real_navigation.can_reach(high[0], high[1], DEEP), "the water stands: not beside the pools")
	assert_true(_can_feeler_reach(POOLS[0], POOLS[0]))
	assert_false(_can_feeler_reach(POOLS[0], LEDGES[0]))
	WaterSystem.request_state(WORKING)
	assert_true(_real_navigation.can_reach(_at_height(POOLS[0], 0.0), _at_height(LEDGES[0], 0.0), DEEP), "rising: at once")


func test_a_changed_zone_of_feelers_is_noticed() -> void:
	await _open_real_level(WORKING)
	var baker: NavigationBaker = NavigationBaker.new(_real_level)
	var zone: Zone = _real_level.get_node("WalledUpPassage")
	assert_true(await baker.is_up_to_date(_real_navigation.data[WORKING]))
	zone.number = 4
	assert_false(await baker.is_up_to_date(_real_navigation.data[WORKING]), "no feelers in zone 5")
	zone.number = 5
	assert_true(await baker.is_up_to_date(_real_navigation.data[WORKING]), "all as it was")


## The hash does not know of changes in the baker itself. This takes the state that needs all
## of its rules.
func test_the_baker_still_makes_what_is_in_the_file() -> void:
	await _open_real_level(SURGE)
	var file: NavigationData = _real_navigation.data[SURGE]
	var baked: NavigationData = await NavigationBaker.new(_real_level).bake(SURGE)
	for meshes: Array in [[baked.walk, file.walk], [baked.swim, file.swim], [baked.deep, file.deep]]:
		var one: NavigationMesh = meshes[0]
		var other: NavigationMesh = meshes[1]
		assert_eq(one.vertices, other.vertices)
		assert_eq(one.get_polygon_count(), other.get_polygon_count())
		for index: int in mini(one.get_polygon_count(), other.get_polygon_count()):
			if one.get_polygon(index) != other.get_polygon(index):
				fail_test("polygon %d has changed" % index)
				break
	for field: String in ["link_from", "link_to", "link_layers", "link_one_way", "link_doors"]:
		assert_eq(baked.get(field), file.get(field), field)


func test_the_baked_files_are_as_new_as_the_level() -> void:
	var real: LevelNavigation = autofree(REAL_NAVIGATION.instantiate())
	assert_eq(real.data.size(), 3)
	await _open_real_level(WORKING)
	var baker: NavigationBaker = NavigationBaker.new(_real_level)
	# Leaves of gates and other moving parts are somewhere on their way. It must not matter.
	WaterSystem.request_state(SURGE)
	await wait_physics_frames(30)
	for state: WaterSystem.State in [WORKING, SURGE, DROUGHT]:
		assert_eq(real.data[state].state, state)
		assert_true(await baker.is_up_to_date(real.data[state]), "%s: run tools/bake_navigation.sh" % (
			real.data[state].resource_path
		))


func _add_block(parent: Node, place: Vector3, size: Vector3) -> void:
	var block: Block = Block.new()
	block.size = size
	block.position = place
	parent.add_child(block)


## Puts the water of the real level to a state and lets its moving parts follow.
func _open_real_level(state: WaterSystem.State) -> void:
	WaterSystem.set_state_immediately(state)
	if _real_world == null:
		_real_world = SubViewport.new()
		_real_world.own_world_3d = true
		add_child(_real_world)
		_real_level = REAL_LEVEL.instantiate()
		_real_world.add_child(_real_level)
		_real_navigation = _real_level.get_node("LevelNavigation")
	await wait_physics_frames(NavigationBaker.SETTLE_FRAMES)


## The passage behind the brickwork, the sluice hall with the tunnels that a surge floods, and the settling
## chamber. The water behind its gates belongs to them only in a surge, and no feeler gets there: it is a
## piece of its own.
func _is_in_feeler_zones(place: Vector3) -> bool:
	var plan: Vector2 = Vector2(place.x, place.z)
	if SETTLING.has_point(plan):
		return true
	if WaterSystem.get_state() == SURGE and TUNNELS.any(func(tunnel: Rect2) -> bool: return tunnel.has_point(plan)):
		return true
	if place.z > PASSAGE_END_Z:
		return place.z < BRICKWORK_Z and absf(place.x) < PASSAGE_HALF_WIDTH
	if place.z < SLUICE_END_Z or absf(place.x) > SLUICE_HALF_WIDTH:
		return false
	return place.z > GATES_Z or place.x < BEHIND_GATES_X or WaterSystem.get_state() == SURGE


func _at_height(place: Vector3, y: float) -> Vector3:
	return Vector3(place.x, y, place.z)


## The place on the mesh for feelers: on the surface, or below the ceiling of the passage.
func _at_feeler_height(place: Vector3) -> Vector3:
	return _at_height(place, minf(WaterSystem.get_height(), _ceiling_over(place) - 0.1))


## The ceilings that a surge reaches over the water of the feelers: that of the passage, and the wall across
## the hall over the channel.
func _ceiling_over(place: Vector3) -> float:
	if place.z > PASSAGE_END_Z:
		return PASSAGE_CEILING
	return CROSS_WALL_CEILING if CROSS_WALL.has_point(Vector2(place.x, place.z)) else INF


## Which water of a drought a place belongs to: that of the passage, the pool of the hall, or that of the
## settling chamber.
func _water_of(place: Vector3) -> int:
	if place.z > PASSAGE_END_Z:
		return 0
	return 2 if SETTLING.has_point(Vector2(place.x, place.z)) else 1


func _can_feeler_reach(from: Vector3, to: Vector3) -> bool:
	return _real_navigation.can_reach(_at_feeler_height(from), _at_feeler_height(to), DEEP)


func _count_pieces(mesh: NavigationMesh) -> int:
	var pieces: NavigationPieces = NavigationPieces.new(mesh)
	var count: int = pieces.count()
	pieces.release()
	return count


## Points of the mesh in the water of a drought that is joined to a place: a grid, and all of its edges.
func _water_joined_to(place: Vector3) -> PackedVector3Array:
	var mesh: NavigationMesh = _real_navigation.data[DROUGHT].deep
	var points: PackedVector3Array = _grid_on(mesh)
	for index: int in mesh.get_polygon_count():
		var polygon: PackedInt32Array = mesh.get_polygon(index)
		for corner: int in polygon.size():
			for step: int in 100:
				points.append(mesh.vertices[polygon[corner]].lerp(
					mesh.vertices[polygon[(corner + 1) % polygon.size()]], step / 100.0
				))
	var pool: PackedVector3Array = []
	for point: Vector3 in points:
		if _water_of(point) == _water_of(place):
			pool.append(point)
	return pool


func _grid_cell(place: Vector3) -> Vector2i:
	return Vector2i(roundi(place.x / GRID_M), roundi(place.z / GRID_M))


## The points of a grid in plan that lie on the mesh.
func _grid_on(mesh: NavigationMesh) -> PackedVector3Array:
	var places: PackedVector3Array = []
	var vertices: PackedVector3Array = mesh.vertices
	for index: int in mesh.get_polygon_count():
		var polygon: PackedInt32Array = mesh.get_polygon(index)
		var box: AABB = AABB(vertices[polygon[0]], Vector3.ZERO)
		for corner: int in polygon:
			box = box.expand(vertices[corner])
		for column: int in range(floori(box.position.x / GRID_M), ceili(box.end.x / GRID_M) + 1):
			for row: int in range(floori(box.position.z / GRID_M), ceili(box.end.z / GRID_M) + 1):
				var above: Vector3 = Vector3(column * GRID_M, box.end.y + 1.0, row * GRID_M)
				for corner: int in range(2, polygon.size()):
					var hit: Variant = Geometry3D.ray_intersects_triangle(
						above, Vector3.DOWN, vertices[polygon[0]], vertices[polygon[corner - 1]], vertices[polygon[corner]]
					)
					if hit != null:
						places.append(hit)
						break
	return places


func _real_floor_below(place: Vector3) -> float:
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
		place, place + Vector3.DOWN * 20.0, NavigationSource.GROUND_LAYERS
	)
	var hit: Dictionary = _real_level.get_world_3d().direct_space_state.intersect_ray(ray)
	return (hit["position"] as Vector3).y if not hit.is_empty() else -INF


## If a body of this radius has the depth that a feeler needs below a place of its mesh.
func _has_room(place: Vector3, radius: float) -> bool:
	var body: CylinderShape3D = CylinderShape3D.new()
	body.radius = radius
	body.height = BALANCE.feeler_depth_m
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = body
	query.transform = Transform3D(Basis.IDENTITY, place + Vector3.DOWN * body.height * 0.5)
	query.collision_mask = NavigationSource.GROUND_LAYERS
	return _real_level.get_world_3d().direct_space_state.intersect_shape(query, 1).is_empty()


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
	return not path.is_empty() and path[-1].distance_to(to) < 0.5 and _length_of(path) < path[0].distance_to(to) * 1.5


func _length_of(path: PackedVector3Array) -> float:
	var length: float = 0.0
	for index: int in range(1, path.size()):
		length += path[index - 1].distance_to(path[index])
	return length


## The ways between many places of the small level in every state, on foot and swimming.
func _ways_everywhere() -> Array[PackedVector3Array]:
	var ways: Array[PackedVector3Array] = []
	for state: WaterSystem.State in STATES:
		WaterSystem.set_state_immediately(state)
		var places: Array[Vector3] = [QUAY, BANK, WADING, GALLERY_BEFORE_DOOR, GALLERY_BEHIND_DOOR, ROOM, ROOM_BEHIND_GAP,
			_on_water(CANAL), _on_water(POOL)]
		for from: Vector3 in places:
			for to: Vector3 in places:
				if from != to:
					ways.append(_navigation.find_path(from, to))
	return ways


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
