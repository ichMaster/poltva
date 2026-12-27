extends LevelWalkTest
## Criterion 2.6 of phase 2, the harpoons of the level: they lie in 12 places, in some of them two or
## three together, and the player finds each place on foot, sees it and takes all of it with E, once.
## And criterion 4.5 for what the level keeps: in a loaded game the harpoons and matches that she has
## taken are gone, and the door is open.

const COUNT: int = 12
## How many harpoons lie in all places together.
const HARPOONS: int = 18
## The places in the zones where she meets enemies, and which she passes in the stages 3 to 5.
const LEAST_IN_DANGER: int = 9
const PROMPTS: Dictionary[int, String] = {
	1: "E – Узяти гарпун", 2: "E – Узяти 2 гарпуни", 3: "E – Узяти 3 гарпуни",
}
const SOLID: int = 1 | 2
const HALF_LENGTH_M: float = 0.3
## Where the first feeler can be: the pool of zone 5 at the side of the hall.
const FIRST_DANGER_Z: float = -36.0
## Beyond it are the zones 5, 6 and 7.
const HALL_END_Z: float = -26.5
## From and to along z, and the zone.
const POOLS: Array[Vector2] = [Vector2(-43.0, -36.0), Vector2(-63.0, -56.0), Vector2(-87.6, -82.0)]

var _file: String = ScratchFiles.path_of("pickups.json")
## What the player got, place by place.
var _got: Array[StringName] = []
## The prompt on the screen at the moment of each use.
var _prompts: PackedStringArray = []
## And what should have stood there.
var _wanted: PackedStringArray = []


func before_each() -> void:
	super()
	_got.clear()
	_prompts.clear()
	_wanted.clear()
	player.used.connect(func(thing: Interactable) -> void: _got.append(thing.gives))
	for pickup: HarpoonPickup in _pickups():
		_thing_of(pickup).used.connect(func(_user: Node3D) -> void:
			_prompts.append(_prompt())
			_wanted.append(PROMPTS[pickup.amount]))


func after_each() -> void:
	super()
	SaveGame.delete(_file)
	QuestState.save_file = ""
	QuestState.prepare_new_game()
	QuestState.start_level(Transform3D.IDENTITY)


func _pickups() -> Array[HarpoonPickup]:
	var result: Array[HarpoonPickup] = []
	result.assign(level.find_children("*", "HarpoonPickup", true, false))
	return result


## How many still lie there to be seen and taken.
func _left() -> int:
	return _pickups().filter(func(pickup: HarpoonPickup) -> bool:
		return pickup.is_visible_in_tree() and _thing_of(pickup).enabled).size()


func _thing_of(pickup: HarpoonPickup) -> Interactable:
	return pickup.get_node("Interactable") as Interactable


func _prompt() -> String:
	var label: Label = player.get_node("Screen/Reach")
	return label.text if label.visible else ""


func _take(pickup_name: String) -> WalkStep:
	return WalkStep.use(level.get_node("Pickups/%s/Interactable" % pickup_name) as Interactable)


## Walks a part of the way from where she stands, and expects this many harpoons in all.
func _walk_on(route: Array[WalkStep], expected: int) -> void:
	var result: WalkResult = await walker.walk(route)
	gut.p(result.describe())
	assert_true(result.is_ok(), result.describe())
	assert_eq(_got.size(), expected, "harpoons after this part of the way")


func test_the_level_holds_harpoons_in_twelve_places() -> void:
	var pickups: Array[HarpoonPickup] = _pickups()
	assert_eq(pickups.size(), COUNT)
	var things: Array[Node] = get_tree().get_nodes_in_group(Interactable.GROUP).filter(
		func(thing: Node) -> bool: return (thing as Interactable).gives == &"harpoon")
	assert_eq(things.size(), COUNT, "nothing else gives harpoons")
	var before_danger: int = 0
	var in_danger: int = 0
	var harpoons: int = 0
	var bundles: Dictionary[int, int] = {}
	for pickup: HarpoonPickup in pickups:
		var place: Vector3 = pickup.global_position
		before_danger += pickup.amount if place.z > FIRST_DANGER_Z else 0
		in_danger += int(place.z < HALL_END_Z)
		harpoons += pickup.amount
		bundles[pickup.amount] = bundles.get(pickup.amount, 0) + 1
		assert_eq(_thing_of(pickup).amount, pickup.amount, "%s gives as many" % pickup.name)
		assert_eq(_harpoons_seen(pickup).size(), pickup.amount, "%s shows as many" % pickup.name)
		for pool: Vector2 in POOLS:
			assert_false(place.z > pool.x - 0.5 and place.z < pool.y + 0.5 and place.y < 0.0, "%s is not in a pool" % pickup.name)
		for other: HarpoonPickup in pickups:
			assert_true(other == pickup or other.global_position.distance_to(place) > 3.0, "%s lies alone" % pickup.name)
		assert_eq(pickup.find_children("*", "Light3D", true, false).size(), 0, "%s has no light" % pickup.name)
		assert_eq(pickup.find_children("*", "PhysicsBody3D", true, false).size(), 0, "%s is in nobody's way" % pickup.name)
	assert_gte(before_danger, BALANCE.feeler_hits_to_die, "enough for the first feeler")
	assert_eq(harpoons, HARPOONS)
	assert_gte(in_danger, LEAST_IN_DANGER, "places in the zones 5, 6 and 7")
	assert_gte(bundles.get(2, 0), 2, "places with two")
	assert_gte(bundles.get(3, 0), 1, "places with three")
	# So no harpoon that she has shot has to vanish while she can still fetch it.
	assert_lt(BALANCE.harpoon_start_count + harpoons, PlayerWeapons.MOST_HARPOONS_OUT)


## Both ends of a harpoon touch something, and nothing solid goes through it or lies over it.
func test_each_harpoon_lies_on_solid_ground_and_free() -> void:
	await wait_physics_frames(2)
	var space: PhysicsDirectSpaceState3D = level.get_world_3d().direct_space_state
	for pickup: HarpoonPickup in _pickups():
		for harpoon: Node3D in _harpoons_seen(pickup):
			var which: String = "%s, %s" % [pickup.name, harpoon.name]
			var frame: Transform3D = harpoon.global_transform
			for end: float in [-HALF_LENGTH_M, HALF_LENGTH_M]:
				var near: SphereShape3D = SphereShape3D.new()
				near.radius = 0.05
				assert_true(_touches(space, near, frame * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, end))),
					"%s: the end at %.1f rests on something" % [which, end])
			var rod: BoxShape3D = BoxShape3D.new()
			rod.size = Vector3(0.01, 0.01, 2.0 * HALF_LENGTH_M)
			assert_false(_touches(space, rod, frame), "%s: nothing goes through it" % which)
			# The side that it shows: up when it lies, away from the wall when it leans.
			var above: BoxShape3D = BoxShape3D.new()
			above.size = Vector3(0.1, 0.4, 0.4)
			assert_false(_touches(space, above, frame * Transform3D(Basis.IDENTITY, Vector3(0.0, 0.25, 0.1))),
				"%s: nothing covers it" % which)


func _harpoons_seen(pickup: HarpoonPickup) -> Array[Node]:
	return pickup.get_node("Harpoons").get_children().filter(func(harpoon: Node3D) -> bool: return harpoon.is_visible_in_tree())


func _touches(space: PhysicsDirectSpaceState3D, shape: Shape3D, at: Transform3D) -> bool:
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.transform = at
	query.collision_mask = SOLID
	return not space.intersect_shape(query, 1).is_empty()


## One way through the whole level, from the grate to the hall again, with all of them on it.
func test_all_places_are_found_on_one_way_through_the_level() -> void:
	WaterSystem.set_state_immediately(DROUGHT)
	player.place_at(START)
	await _walk_on([WalkStep.to(Vector3(-0.8, QUAY_Y, 38.4)), _take("Tunnel")], 1)
	var to_net: Array[WalkStep] = [WalkStep.to(Vector3(0.0, QUAY_Y, 36.0))]
	to_net.append_array([
		WalkStep.to(Vector3(0.0, QUAY_Y, 23.0)), WalkStep.to(END_BRIDGE),
		WalkStep.to(Vector3(-5.5, QUAY_Y, 21.6)), WalkStep.to(Vector3(-8.15, QUAY_Y, 19.0)),
		WalkStep.to(Vector3(-8.15, QUAY_Y, -18.6)), WalkStep.to(Vector3(-7.4, QUAY_Y, -19.0)),
		_take("QuayNet")] as Array[WalkStep])
	await _walk_on(to_net, 2)
	await _walk_on([
		WalkStep.to(Vector3(-4.0, QUAY_Y, -18.6)), WalkStep.climb_down(rungs(Vector3(-3.0, BED_Y, -17.7))),
		WalkStep.to(Vector3(0.6, BED_Y, -16.6)), _take("CanalBed")], 3)
	var to_crates: Array[WalkStep] = wheel_to_brickwork()
	to_crates.append_array(through_the_gap())
	to_crates.append_array([WalkStep.to(Vector3(0.1, BED_Y, -33.2)), _take("PassageDoorway")] as Array[WalkStep])
	to_crates.append_array(_passage_between(-33.2, -45.0))
	to_crates.append_array([
		WalkStep.to(Vector3(0.6, FORD_Y, -48.4)), WalkStep.to(Vector3(0.4, FORD_Y, -49.5)),
		WalkStep.to(ON_ISLAND), _take("PassageCrates")] as Array[WalkStep])
	await _walk_on(to_crates, 5)
	var to_pipes: Array[WalkStep] = [
		WalkStep.to(Vector3(0.4, FORD_Y, -49.5)), WalkStep.to(Vector3(-0.5, FORD_Y, -50.8)),
		WalkStep.to(Vector3(-1.1, BED_Y, -56.2)), WalkStep.to(Vector3(-1.05, BED_Y, -63.8)), _take("PassageBetween"),
		WalkStep.to(Vector3(0.1, BED_Y, -66.0))]
	to_pipes.append_array([WalkStep.to(Vector3(0.1, BED_Y, -71.2)), _take("PassagePipes")] as Array[WalkStep])
	await _walk_on(to_pipes, 7)
	# Over the platform and the gangway to the bank, through the machine chamber into the store behind it, and
	# back. From the edge of the bank she goes down into the channel, whose only way up is on the other side.
	await _walk_on(([
		WalkStep.to(Vector3(0.1, BED_Y, -75.5))] as Array[WalkStep]) + sluice_to_bank() + bank_to_tunnel() + ([
		WalkStep.to(Vector3(-15.2, QUAY_Y, -77.9)),
		WalkStep.to(Vector3(-15.6, QUAY_Y, -82.8)), WalkStep.to(Vector3(-15.65, QUAY_Y, -84.6)),
		WalkStep.to(Vector3(-16.9, QUAY_Y, -86.7)), _take("FarBank")] as Array[WalkStep]), 8)
	await _walk_on([
		WalkStep.to(Vector3(-15.65, QUAY_Y, -84.6)), WalkStep.to(Vector3(-15.6, QUAY_Y, -82.8)),
		WalkStep.to(Vector3(-15.2, QUAY_Y, -77.9)), WalkStep.to(Vector3(-6.5, QUAY_Y, -77.9)),
		WalkStep.to(Vector3(-1.5, BED_Y, -78.0)),
		WalkStep.climb_up(rungs(SLUICE_RUNGS)), WalkStep.to(Vector3(5.2, PLATFORM_Y, -80.0)),
		WalkStep.to(Vector3(5.2, PLATFORM_Y, -82.6)), _take("PlatformStairs"),
		WalkStep.to(Vector3(5.2, PLATFORM_Y, -94.6)), WalkStep.to(Vector3(4.3, PLATFORM_Y, -94.6)), _take("Platform")], 10)
	await _walk_on([
		WalkStep.to(Vector3(5.2, PLATFORM_Y, -94.6)), WalkStep.to(Vector3(5.2, PLATFORM_Y, -80.0)),
		WalkStep.to(Vector3(4.1, PLATFORM_Y, -77.6)), WalkStep.to(Vector3(4.1, MIDDLE_TIER_Y, -71.0)),
		WalkStep.to(Vector3(2.7, MIDDLE_TIER_Y, -67.5)), WalkStep.to(Vector3(2.7, MIDDLE_TIER_Y, -51.8)),
		_take("Walkway"), WalkStep.to(Vector3(2.7, MIDDLE_TIER_Y, -36.6)), _take("WalkwayEnd")], 12)
	assert_eq(_got.count(&"harpoon"), COUNT, "%s" % [_got])
	assert_eq(_prompts.size(), COUNT)
	assert_eq(_prompts, _wanted, "each time the number stood on the screen")
	assert_eq(_left(), 0, "none is left")
	var weapons: PlayerWeapons = player.get_node("Camera/Weapons")
	assert_eq(weapons.get_harpoons(), HARPOONS + BALANCE.harpoon_start_count, "they are hers, although the gun was away")


## The places in zone 5 between two values of z.
func _passage_between(from_z: float, to_z: float) -> Array[WalkStep]:
	var result: Array[WalkStep] = []
	for place: Vector3 in PASSAGE:
		if place.z < from_z and place.z > to_z:
			result.append(WalkStep.to(place))
	return result


func test_a_harpoon_is_gone_after_the_first_use() -> void:
	var pickup: HarpoonPickup = level.get_node("Pickups/Tunnel")
	var thing: Interactable = _thing_of(pickup)
	var uses: Array[Node3D] = []
	thing.used.connect(func(user: Node3D) -> void:
		uses.append(user)
		# Another use in the same tick.
		thing.use(user))
	var result: WalkResult = await walk(WORKING, Vector3(-0.8, 0.4, 38.4), [WalkStep.use(thing)])
	assert_true(result.is_ok(), result.describe())
	assert_eq(uses, [player] as Array[Node3D], "used once")
	assert_eq(_got, [&"harpoon"] as Array[StringName])
	await wait_physics_frames(2)
	assert_true(pickup.is_taken())
	assert_false(pickup.is_visible_in_tree())
	assert_null(player.get_target(), "she still looks there and finds nothing")
	assert_eq(_prompt(), "")
	Input.action_press(&"interact")
	await wait_physics_frames(3)
	Input.action_release(&"interact")
	assert_eq(_got.size(), 1)
	# After a failure or a surge it stays gone too.
	WaterSystem.set_state_immediately(SURGE)
	WaterSystem.set_state_immediately(WORKING)
	QuestState.checkpoint_restored.emit(1, player.global_transform)
	await wait_physics_frames(2)
	assert_eq(_left(), COUNT - 1)


# In a loaded game


## The names stand in the file of the player, so they may not depend on where the level hangs in
## the tree, and no two things may share one.
func test_every_thing_to_take_has_a_name_of_its_own() -> void:
	var names: Array[StringName] = []
	for thing: Node3D in _things_to_take():
		names.append(SaveGame.name_of(thing))
	gut.p("names: %s" % [names])
	assert_eq(names.size(), COUNT + level.get_node("Matches").get_child_count())
	for index: int in names.size():
		assert_eq(names.find(names[index]), index, "%s is there once" % names[index])
	assert_has(names, &"Pickups/Tunnel")
	assert_has(names, &"Matches/TopTier")
	# One step deeper, below another scene, as in level/game.tscn.
	var game: Node3D = autofree(Node3D.new())
	var in_game: Node3D = LEVEL.instantiate()
	game.add_child(in_game)
	assert_eq(SaveGame.name_of(in_game.get_node("Pickups/Tunnel")), &"Pickups/Tunnel")


## She takes some of the things, one of them on foot, and opens the door. Then the app is closed
## and the game goes on. In the new level everything is right before the first physics tick.
func test_a_loaded_game_finds_the_level_as_she_left_it() -> void:
	QuestState.save_file = _file
	var on_foot: WalkResult = await walk(WORKING, Vector3(-0.8, 0.4, 38.4), [_take("Tunnel")])
	assert_true(on_foot.is_ok(), on_foot.describe())
	var taken: Array[StringName] = [&"Pickups/Tunnel", &"Pickups/Walkway", &"Matches/TopTier", &"Matches/BellRoom"]
	for path: StringName in taken.slice(1):
		(level.get_node("%s/Interactable" % path) as Interactable).use(player)
	assert_eq(_names_of_taken(), taken)
	QuestState.begin_stage(3)
	assert_false(SaveGame.read_from(_file).door_is_open, "nobody has touched the door so far")
	_door().open()
	assert_false(_door().is_open(), "it is still sliding")
	QuestState.begin_stage(4)
	# After the checkpoint, so it is not in the file.
	(level.get_node("Pickups/Platform/Interactable") as Interactable).use(player)
	assert_eq(SaveGame.read_from(_file).things_taken, taken)

	_load_the_level_again()
	assert_eq(QuestState.get_stage(), 4)
	assert_eq(_names_of_taken(), taken)
	assert_eq(_left(), COUNT - 2)
	for thing: Node3D in _things_to_take():
		var is_gone: bool = SaveGame.name_of(thing) in taken
		assert_eq(thing.is_visible_in_tree(), not is_gone, "%s is seen" % SaveGame.name_of(thing))
	assert_true(_door().is_open())
	assert_almost_eq((_door().get_node("Leaf") as Node3D).position.x, _door().slide_m, 0.001, "the leaf is out of the way")

	# And the next checkpoint writes the same again.
	QuestState.save_game()
	assert_eq(SaveGame.read_from(_file).things_taken, taken)
	assert_true(SaveGame.read_from(_file).door_is_open)

	var through: WalkResult = await walk(WORKING, Vector3(2.7, MIDDLE_TIER_Y, -20.0), [
		WalkStep.to(Vector3(2.7, MIDDLE_TIER_Y, -26.0)), WalkStep.to(Vector3(2.7, MIDDLE_TIER_Y, -20.0))])
	assert_true(through.is_ok(), "the open door lets her through both ways: %s" % through.describe())
	player.place_at(Vector3(-0.8, 0.4, 38.4))
	player.turn_to(PI * 0.5)
	await wait_physics_frames(3)
	assert_null(player.get_target(), "nothing lies in the tunnel any more")


## A door that nobody has opened stays shut in a loaded game, and opens as always.
func test_a_shut_door_stays_shut_in_a_loaded_game() -> void:
	QuestState.save_file = _file
	QuestState.begin_stage(2)
	_load_the_level_again()
	assert_false(_door().is_open())
	assert_eq((_door().get_node("Leaf") as Node3D).position.x, 0.0)
	assert_eq(_names_of_taken(), [] as Array[StringName])
	(_door().get_node("Leaf/OpenFromInside") as Interactable).use(player)
	assert_true(await wait_until(_door().is_open, 5.0))


## A new game after this one finds everything there.
func test_a_new_game_finds_everything_there() -> void:
	QuestState.save_file = _file
	for thing: Node3D in _things_to_take():
		(thing.get_node("Interactable") as Interactable).use(player)
	_door().open()
	QuestState.begin_stage(2)
	assert_eq(SaveGame.read_from(_file).things_taken.size(), _things_to_take().size())
	_load_the_level_again(true)
	assert_eq(_names_of_taken(), [] as Array[StringName])
	assert_eq(_left(), COUNT)
	assert_false(_door().is_open())


func _things_to_take() -> Array[Node3D]:
	var things: Array[Node3D] = []
	for type: String in ["HarpoonPickup", "Matches"]:
		things.append_array(level.find_children("*", type, true, false) as Array[Node])
	return things.filter(func(thing: Node3D) -> bool: return thing.has_method(&"is_taken"))


func _names_of_taken() -> Array[StringName]:
	var names: Array[StringName] = []
	for thing: Node3D in _things_to_take():
		if thing.call(&"is_taken"):
			names.append(SaveGame.name_of(thing))
	return names


func _door() -> OneWayDoor:
	return level.find_child("DoorToHall", true, false) as OneWayDoor


## What the app does when the player leaves the game and goes on, or begins a new one.
func _load_the_level_again(as_new: bool = false) -> void:
	walker.free()
	player.free()
	level.free()
	if as_new:
		QuestState.prepare_new_game()
	else:
		assert_true(QuestState.prepare_saved_game())
	level = add_child_autofree(LEVEL.instantiate())
	for enemy: Node in get_tree().get_nodes_in_group(Enemy.GROUP):
		enemy.free()
	player = add_child_autofree(PLAYER.instantiate())
	walker = add_child_autofree(ScriptedWalker.new(player))
