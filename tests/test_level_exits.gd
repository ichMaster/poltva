extends GutTest
## Criterion 1.3: every zone has an exit in every water state, and 6 -> 7 -> 3 works in all
## three. The paths are asked for on the baked mesh of each state, over links only in the
## direction in which they can be used. test_navigation.gd tests that the baked files fit the
## level and that the meshes agree with its floors and its water.

const LEVEL: PackedScene = preload("res://level/dry_ford.tscn")
const BALANCE: Balance = preload("res://data/balance.tres")
const STATES: Array[WaterSystem.State] = [
	WaterSystem.State.DROUGHT, WaterSystem.State.WORKING, WaterSystem.State.SURGE,
]
const ZONES: int = 7
## The exits are for her, so also through the thin brickwork, which nobody else passes.
const HER_WAYS: int = LevelNavigation.EVERYTHING | LevelNavigation.HER
## How many bad places a message names.
const NAMED_PLACES: int = 5

var _level: Node3D
var _navigation: LevelNavigation
var _zones: Dictionary[int, Zone] = {}
var _floors: Dictionary[int, AABB] = {}


func before_all() -> void:
	_level = LEVEL.instantiate()
	add_child(_level)
	for node: Node in get_tree().get_nodes_in_group(Zone.GROUP):
		var zone: Zone = node as Zone
		_zones[zone.number] = zone
		_floors[zone.number] = zone.get_floor_bounds()
	_navigation = get_tree().get_first_node_in_group(LevelNavigation.GROUP)


func after_all() -> void:
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	_level.free()


func test_every_zone_has_an_exit_in_every_state() -> void:
	assert_eq(_zones.size(), ZONES)
	for state: WaterSystem.State in STATES:
		_put_water(state)
		for number: int in _zones:
			var entry: Vector3 = _where_one_is(_zones[number].get_entry(state))
			var open: Array[int] = []
			var exits: Dictionary[int, Vector3] = _exits_to_dry_floor(number)
			for exit: int in exits:
				if _navigation.can_reach(entry, exits[exit], HER_WAYS):
					open.append(exit)
			gut.p("%s: from the entry of zone %d one gets to %s" % [_name_of(state), number, open])
			assert_false(open.is_empty(), "%s: a way out of zone %d" % [_name_of(state), number])


## The files of two states can be mixed up without a trace in the paths of a quiet level. The
## lowest floor of each mesh lies as deep below the water of its state as one can wade.
func test_every_mesh_belongs_to_the_water_of_its_state() -> void:
	assert_eq(_navigation.data.size(), STATES.size())
	for index: int in _navigation.data.size():
		var data: NavigationData = _navigation.data[index]
		assert_eq(data.state, STATES[index])
		var lowest: float = INF
		for vertex: Vector3 in data.walk.get_vertices():
			lowest = minf(lowest, vertex.y)
		var deepest: float = WaterSystem.level_of(data.state) - BALANCE.swim_from_m
		gut.p("%s: the lowest floor to walk on is at %.2f" % [_name_of(data.state), lowest])
		assert_gt(lowest, deepest - 0.15, "%s: no floor in water to swim in" % _name_of(data.state))
		if data.state != WaterSystem.State.SURGE:
			assert_lt(lowest, deepest + 0.5, "%s: but the floor to wade on" % _name_of(data.state))


## Not only from the entry: a part of a mesh can lie apart from it, or be a place that one
## only gets into.
func test_every_part_of_the_meshes_has_a_way_out() -> void:
	for data: NavigationData in _navigation.data:
		_put_water(data.state)
		var exits: Dictionary[int, Dictionary] = {}
		for number: int in _zones:
			exits[number] = _exits_to_dry_floor(number)
		var bad: PackedStringArray = []
		var tried: Dictionary[int, int] = {}
		for place: Vector3 in _middles_of(data.walk) + _middles_of(data.swim):
			var number: int = _zone_at(place)
			tried[number] = tried.get(number, 0) + 1
			if not _reaches_one_of(place, exits[number]):
				bad.append("zone %d %.1v" % [number, place])
		gut.p("%s: places tried by zone %s" % [_name_of(data.state), tried])
		for number: int in _zones:
			# In a surge the whole passage of zone 5 is full of water, only its way out is left.
			assert_gt(tried.get(number, 0), 0, "%s: zone %d has a mesh" % [_name_of(data.state), number])
		assert_eq(bad.size(), 0, "%s: no way out from %s" % [
			_name_of(data.state), ", ".join(bad.slice(0, NAMED_PLACES)),
		])


func test_the_way_back_over_the_walkway_is_open_in_every_state() -> void:
	for state: WaterSystem.State in STATES:
		_put_water(state)
		var sluice: Vector3 = _where_one_is(_zones[6].get_entry(state))
		var walkway: Vector3 = _zones[6].get_exits()[7]
		var hall: Vector3 = _zones[7].get_exits()[3]
		assert_eq(_zone_at(walkway), 7, "the exit of zone 6 lies on the walkway")
		assert_eq(_zone_at(hall), 3, "the exit of zone 7 lies in the hall")
		assert_gt(hall.y, BALANCE.water_level_surge_m, "on a floor that is always dry")
		assert_true(_navigation.can_reach(sluice, walkway), "%s: 6 to 7" % _name_of(state))
		assert_true(_navigation.can_reach(sluice, hall), "%s: 6 to 3" % _name_of(state))
		# In a drought zone 5 leads to the hall as well, so this has to be the walkway itself.
		var path: PackedVector3Array = _navigation.find_path(
			walkway, hall, LevelNavigation.WALK | LevelNavigation.CLIMB
		)
		assert_false(path.is_empty(), "%s: 7 to 3" % _name_of(state))
		for point: Vector3 in path:
			assert_almost_eq(point.y, hall.y, 0.2, "%s: straight on at %.1v" % [_name_of(state), point])


## Who stands on the footbridge between the gate and the arch when a surge comes floats up
## there. The arch leaves less air above the water than any other place that is swum through.
func test_a_surge_leaves_a_way_from_the_footbridge_into_the_hall() -> void:
	_put_water(WaterSystem.State.SURGE)
	var hall: Vector3 = _zones[3].get_entry(WaterSystem.State.SURGE)
	assert_gt(hall.y, WaterSystem.get_height(), "dry")
	for x: float in [-2.0, 0.0, 2.0]:
		var behind_gate: Vector3 = _where_one_is(Vector3(x, 0.3, 27.8))
		assert_true(_navigation.can_reach(behind_gate, hall), "from x %.1f" % x)
		assert_false(_navigation.can_reach(behind_gate, _where_one_is(_zones[2].get_exits()[1])),
			"the gate is under water, so the footbridge is closed")


func _put_water(state: WaterSystem.State) -> void:
	WaterSystem.set_state_immediately(state)
	assert_eq(_navigation.get_active_state(), state)


## The exits of a zone that lead on to a floor above the water, as places where one is: on a
## dry floor right behind the connection, or in water from which one gets to a dry floor of
## another zone without coming back.
func _exits_to_dry_floor(number: int) -> Dictionary[int, Vector3]:
	var result: Dictionary[int, Vector3] = {}
	var exits: Dictionary[int, Vector3] = _zones[number].get_exits()
	for exit: int in exits:
		if exits[exit].y > WaterSystem.get_height() or _leads_on(_where_one_is(exits[exit]), number):
			result[exit] = _where_one_is(exits[exit])
	return result


func _leads_on(from: Vector3, left_zone: int) -> bool:
	for number: int in _zones:
		if number == left_zone:
			continue
		var places: Array[Vector3] = [_zones[number].get_entry(WaterSystem.get_state())]
		places.append_array(_zones[number].get_exits().values())
		for place: Vector3 in places:
			if place.y <= WaterSystem.get_height() or _zone_at(place) == left_zone:
				continue
			var path: PackedVector3Array = _navigation.find_path(from, place, HER_WAYS)
			var comes_back: bool = false
			for point: Vector3 in path.slice(1):
				comes_back = comes_back or _zone_at(point) == left_zone
			if not path.is_empty() and not comes_back:
				return true
	return false


func _reaches_one_of(place: Vector3, exits: Dictionary) -> bool:
	for exit: int in exits:
		if _navigation.can_reach(place, exits[exit], HER_WAYS):
			return true
	return false


## On the floor, or on the surface above a floor that is too deep to stand on.
func _where_one_is(place: Vector3) -> Vector3:
	var height: float = WaterSystem.get_height()
	return Vector3(place.x, height, place.z) if height - place.y > BALANCE.swim_from_m else place


func _middles_of(mesh: NavigationMesh) -> PackedVector3Array:
	var middles: PackedVector3Array = []
	var vertices: PackedVector3Array = mesh.get_vertices()
	for index: int in mesh.get_polygon_count():
		var polygon: PackedInt32Array = mesh.get_polygon(index)
		var middle: Vector3 = Vector3.ZERO
		for corner: int in polygon:
			middle += vertices[corner] / polygon.size()
		middles.append(middle)
	return middles


## The zone whose floor lies below a place: the highest one, where several lie one above the
## other. Beside all floors, in a connection, it is the nearest zone.
func _zone_at(place: Vector3) -> int:
	var below: int = 0
	var nearest: int = 0
	var distance: float = INF
	for number: int in _floors:
		var bounds: AABB = _floors[number]
		var inside: Vector3 = place.clamp(bounds.position, bounds.end)
		var is_above: bool = is_equal_approx(inside.x, place.x) and is_equal_approx(inside.z, place.z)
		if is_above and place.y > bounds.position.y - 0.05:
			if below == 0 or bounds.position.y > _floors[below].position.y:
				below = number
		if place.distance_to(inside) < distance:
			distance = place.distance_to(inside)
			nearest = number
	return below if below != 0 else nearest


func _name_of(state: WaterSystem.State) -> String:
	return String(WaterSystem.State.keys()[state]).to_lower()
