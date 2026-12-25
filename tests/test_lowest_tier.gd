extends HallStage
## The lowest tier: when it rises and comes down, that it stays above the water, what moves with
## it and when the lids are shut. Its body is a plain deck, the lids only note what they are told.

const TIER: PackedScene = preload("res://level/lowest_tier.tscn")
const ZONE: PackedScene = preload("res://level/zones/zone_3_hall.tscn")
const SHEAVE_Y: float = 5.0

var _tier: LowestTier
var _parts: Array[Node3D] = []
var _rope: MeshInstance3D
var _body: AnimatableBody3D
var _lid: Lid
var _deck_y: float


func before_each() -> void:
	super()
	_deck_y = HallLayout.section("tiers")["deck_y"][0]
	_parts.clear()
	# One node in each of the two models.
	for model: String in ["Tiers", "Props"]:
		var holder: Node3D = Node3D.new()
		holder.name = model
		hall.add_child(holder)
		var part: Node3D = Node3D.new()
		part.name = "LowestTier"
		holder.add_child(part)
		add_model(part, "Boards", Vector3.ZERO, AABB(Vector3(1.5, _deck_y - 0.26, -5.0), Vector3(5.0, 0.26, 10.0)))
		_parts.append(part)
	_rope = add_model(hall, "WinchRope_R0", Vector3(4.8, SHEAVE_Y, 20.0),
			AABB(Vector3(-0.02, _deck_y + 0.16 - SHEAVE_Y, -0.02), Vector3(0.04, SHEAVE_Y - _deck_y - 0.16, 0.04)))
	_body = AnimatableBody3D.new()
	_body.collision_layer = 2
	_body.sync_to_physics = false
	_body.add_to_group(LowestTier.BODY_GROUP)
	var box: BoxShape3D = BoxShape3D.new()
	box.size = Vector3(5.0, 0.15, 10.0)
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.shape = box
	shape.position = Vector3(4.0, _deck_y - 0.075, 0.0)
	_body.add_child(shape)
	hall.add_child(_body)
	_lid = Lid.new()
	_lid.add_to_group(LowestTier.LIDS_GROUP)
	hall.add_child(_lid)
	_add_tier()


func _add_tier() -> void:
	_tier = TIER.instantiate()
	hall.add_child(_tier)
	_tier.begin(hall)


func _beams_y() -> float:
	return _deck_y - _tier.beams_below_deck_m + _body.position.y


func _assert_lift(lift: float, text: String) -> void:
	assert_almost_eq(_body.position.y, lift, 0.001, "body, " + text)
	for part: Node3D in _parts:
		assert_almost_eq(part.position.y, lift, 0.001, "meshes, " + text)
	var rope: AABB = _rope.global_transform * _rope.get_aabb()
	assert_almost_eq(rope.position.y, _deck_y + 0.16 + lift, 0.001, "the rope ends at its eye in the deck, " + text)
	assert_almost_eq(rope.end.y, SHEAVE_Y, 0.001, "and hangs from the sheave, " + text)


## Runs until the water stands. Checks in every step that the tier stays above the water and
## moves smoothly. Gives the height of the water when the tier began to come down, or NAN.
func _follow_the_water() -> float:
	var water_at_descent: float = NAN
	var nearest: float = INF
	var fastest: float = 0.0
	var before: float = _body.position.y
	while WaterSystem.is_moving():
		await get_tree().physics_frame
		nearest = minf(nearest, _beams_y() - WaterSystem.get_height())
		fastest = maxf(fastest, absf(_body.position.y - before) * STEPS_PER_S)
		if _body.position.y < before - 0.000001 and is_nan(water_at_descent):
			water_at_descent = WaterSystem.get_height()
		before = _body.position.y
	assert_gt(nearest, 0.25, "the water never comes near the beams")
	assert_lt(fastest, 1.6 * BALANCE.lowest_tier_lift_m / BALANCE.lowest_tier_lift_s, "no jump, m/s")
	return water_at_descent


func test_it_rests_until_a_surge_starts() -> void:
	_assert_lift(0.0, "working")
	for state: WaterSystem.State in [WaterSystem.State.DROUGHT, WaterSystem.State.WORKING]:
		WaterSystem.request_state(state)
		await _follow_the_water()
		_assert_lift(0.0, "state %d" % state)
	assert_eq(_lid.calls, [] as Array[bool], "the lids stay open")


## The residents ask how long they still have until the tier is too high.
func test_the_time_for_a_lift_is_the_time_it_takes() -> void:
	WaterSystem.request_state(WaterSystem.State.SURGE)
	var from_s: float = 0.0
	for share: float in [0.1, 0.3, 0.5, 0.8]:
		await run_for(BALANCE.lowest_tier_lift_s * share - from_s)
		from_s = BALANCE.lowest_tier_lift_s * share
		assert_almost_eq(LowestTier.time_for_lift(_tier.get_lift()), from_s, 0.05, "after %.1f of the time" % share)
	assert_almost_eq(LowestTier.time_for_lift(0.0), 0.0, 0.001)
	assert_almost_eq(LowestTier.time_for_lift(BALANCE.lowest_tier_lift_m), BALANCE.lowest_tier_lift_s, 0.001)


func test_it_rises_within_its_time_and_stays_up() -> void:
	for from: WaterSystem.State in [WaterSystem.State.WORKING, WaterSystem.State.DROUGHT]:
		WaterSystem.set_state_immediately(from)
		WaterSystem.request_state(WaterSystem.State.SURGE)
		await run_for(0.5)
		assert_between(_body.position.y, 0.0001, 0.01, "starts slowly")
		await run_for(BALANCE.lowest_tier_lift_s * 0.5 - 0.5)
		# The tier is seen just before a tick moves it, so it may be a tick behind: 1.2 mm at most.
		assert_almost_eq(_body.position.y, BALANCE.lowest_tier_lift_m * 0.5, 0.002, "after half of the time")
		await run_for(BALANCE.lowest_tier_lift_s * 0.5 - 0.5)
		assert_between(BALANCE.lowest_tier_lift_m - _body.position.y, 0.0001, 0.01, "stops slowly")
		await run_for(0.6)
		_assert_lift(BALANCE.lowest_tier_lift_m, "after its time")
		await _follow_the_water()
		_assert_lift(BALANCE.lowest_tier_lift_m, "in the surge")


func test_it_comes_down_once_the_water_is_low_enough_and_before_it_stands() -> void:
	var resting_beams_y: float = _deck_y - _tier.beams_below_deck_m
	for to: WaterSystem.State in [WaterSystem.State.WORKING, WaterSystem.State.DROUGHT]:
		WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
		WaterSystem.request_state(to)
		while WaterSystem.get_height() > resting_beams_y - 0.29:
			await get_tree().physics_frame
		_assert_lift(BALANCE.lowest_tier_lift_m, "still up")
		var height: float = await _follow_the_water()
		gut.p("comes down at a water level of %.2f m" % height)
		assert_between(height, resting_beams_y - 0.32, resting_beams_y - 0.299, "the water when it starts")
		_assert_lift(0.0, "down when the water stands")
		assert_false(_lid.shut, "lids open again")


func test_it_turns_around_with_the_water() -> void:
	WaterSystem.request_state(WaterSystem.State.SURGE)
	await run_for(6.0)
	var lift: float = _body.position.y
	assert_between(lift, 0.1, 0.6, "on the way up")
	WaterSystem.request_state(WaterSystem.State.WORKING)
	await run_for(3.0)
	assert_lt(_body.position.y, lift, "comes down again")
	assert_gt(_body.position.y, 0.0)
	assert_true(_lid.shut, "the lids wait for it")
	WaterSystem.request_state(WaterSystem.State.SURGE)
	await _follow_the_water()
	_assert_lift(BALANCE.lowest_tier_lift_m, "up after all")
	WaterSystem.request_state(WaterSystem.State.DROUGHT)
	while _body.position.y > BALANCE.lowest_tier_lift_m * 0.5:
		await get_tree().physics_frame
	WaterSystem.request_state(WaterSystem.State.SURGE)
	await _follow_the_water()
	_assert_lift(BALANCE.lowest_tier_lift_m, "up again from half way down")
	assert_eq(_lid.calls, [true] as Array[bool], "shut all the time")


## The water turns above the height at which the tier may come down.
func test_it_stays_up_when_the_water_turns_while_it_is_high() -> void:
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	WaterSystem.request_state(WaterSystem.State.WORKING)
	await run_for(5.0)
	WaterSystem.request_state(WaterSystem.State.SURGE)
	assert_true(is_nan(await _follow_the_water()), "never comes down")
	_assert_lift(BALANCE.lowest_tier_lift_m, "still up")
	assert_eq(_lid.calls, [true] as Array[bool])


func test_it_is_in_place_at_once_when_the_water_is() -> void:
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	_assert_lift(BALANCE.lowest_tier_lift_m, "surge")
	assert_true(_lid.shut)
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	_assert_lift(0.0, "working")
	assert_false(_lid.shut)
	WaterSystem.request_state(WaterSystem.State.SURGE)
	await run_for(4.0)
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	_assert_lift(BALANCE.lowest_tier_lift_m, "the end of a transition that has begun")
	WaterSystem.set_state_immediately(WaterSystem.State.DROUGHT)
	_assert_lift(0.0, "drought")
	assert_false(_lid.shut)
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	_tier.free()
	_assert_starts_in_a_surge()


func test_a_hall_that_is_loaded_while_the_water_moves() -> void:
	WaterSystem.set_state_immediately(WaterSystem.State.SURGE)
	WaterSystem.request_state(WaterSystem.State.WORKING)
	await run_for(3.0)
	_tier.free()
	_body.position.y = 0.0
	_lid.set_shut(false)
	_add_tier()
	_assert_lift(BALANCE.lowest_tier_lift_m, "the falling water is still at the beams")
	assert_true(_lid.shut)
	await _follow_the_water()
	await run_for(BALANCE.lowest_tier_lift_s)
	_assert_lift(0.0, "it comes down as in a hall that was there before")
	assert_false(_lid.shut)


func _assert_starts_in_a_surge() -> void:
	_body.position.y = 0.0
	_lid.set_shut(false)
	_add_tier()
	_assert_lift(BALANCE.lowest_tier_lift_m, "a hall that is loaded in a surge")
	assert_true(_lid.shut)


func test_lids_shut_when_the_surge_starts_and_open_when_the_tier_is_down() -> void:
	WaterSystem.request_state(WaterSystem.State.SURGE)
	assert_true(_lid.shut, "from the first moment")
	await _follow_the_water()
	WaterSystem.request_state(WaterSystem.State.WORKING)
	var opened_at: float = NAN
	while WaterSystem.is_moving():
		await get_tree().physics_frame
		if not _lid.shut and is_nan(opened_at):
			opened_at = _body.position.y
	assert_eq(opened_at, 0.0, "the lift at which the lids open")
	assert_eq(_lid.calls, [true, false] as Array[bool], "told only once each time")


func test_whoever_stands_on_it_rises_and_comes_down_with_it() -> void:
	var walker: Walker = add_walker(Vector3(3.0, _deck_y + 0.02, 1.0))
	await run_for(0.5)
	var place: Vector3 = walker.global_position
	assert_almost_eq(place.y, _deck_y, 0.02)
	for state: WaterSystem.State in [WaterSystem.State.SURGE, WaterSystem.State.WORKING]:
		WaterSystem.request_state(state)
		var in_the_air: int = 0
		var furthest: float = 0.0
		while WaterSystem.is_moving():
			await get_tree().physics_frame
			in_the_air += 0 if walker.is_on_floor() else 1
			furthest = maxf(furthest, absf(walker.global_position.y - place.y - _body.position.y))
		assert_eq(in_the_air, 0, "steps without the deck underfoot")
		assert_lt(furthest, 0.01, "distance from the deck")
		assert_almost_eq(walker.global_position, place + Vector3.UP * _body.position.y, Vector3.ONE * 0.01)


func test_the_real_deck_carries_somebody_up_and_down() -> void:
	hall.free()
	hall = add_child_autofree(ZONE.instantiate())
	_body = get_tree().get_first_node_in_group(LowestTier.BODY_GROUP)
	var walker: Walker = add_walker(Vector3(2.7, _deck_y + 0.02, 5.0))
	await run_for(0.5)
	for state: WaterSystem.State in [WaterSystem.State.SURGE, WaterSystem.State.WORKING]:
		WaterSystem.request_state(state)
		while WaterSystem.is_moving():
			await get_tree().physics_frame
		var lift: float = BALANCE.lowest_tier_lift_m if state == WaterSystem.State.SURGE else 0.0
		assert_almost_eq(_body.position.y, lift, 0.001)
		assert_almost_eq(walker.global_position, Vector3(2.7, _deck_y + lift, 5.0), Vector3.ONE * 0.02, "state %d" % state)


## The baker of the navigation puts the water somewhere at once and reads the solid level a few
## physics frames later.
func test_the_whole_level_is_solid_in_the_right_places_at_once() -> void:
	hall.free()
	hall = add_child_autofree((load("res://level/dry_ford.tscn") as PackedScene).instantiate())
	await run_for(0.1)
	var middle_y: float = HallLayout.section("tiers")["deck_y"][1]
	for state: WaterSystem.State in [WaterSystem.State.SURGE, WaterSystem.State.DROUGHT, WaterSystem.State.SURGE, WaterSystem.State.WORKING]:
		WaterSystem.set_state_immediately(state)
		for frame: int in 2:
			await get_tree().physics_frame
		var is_surge: bool = state == WaterSystem.State.SURGE
		var lift: float = BALANCE.lowest_tier_lift_m if is_surge else 0.0
		assert_almost_eq(_solid_y(Vector3(2.7, _deck_y + 1.5, 5.0)), _deck_y + lift, 0.001, "deck, state %d" % state)
		var lids: int = 0
		for stair: Dictionary in HallLayout.data()["stairs"]:
			if int(stair["from_tier"]) == 1:
				var z: float = (float(stair["foot_z"]) + float(stair["head_z"])) * 0.5
				var found: float = _solid_y(Vector3(float(stair["x"]), middle_y + 0.5, z))
				lids += int(absf(found - middle_y) < 0.001)
		assert_eq(lids, 3 if is_surge else 0, "stairs closed from above, state %d" % state)


func _solid_y(from: Vector3) -> float:
	var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * 4.0, 3)
	var hit: Dictionary = hall.get_world_3d().direct_space_state.intersect_ray(ray)
	return NAN if hit.is_empty() else (hit["position"] as Vector3).y


## A mesh that gets a new transform makes the lamps around it draw their shadow maps again.
func test_nothing_is_touched_while_it_stands_still() -> void:
	var watch: Watch = Watch.new()
	_parts[0].add_child(watch)
	for state: WaterSystem.State in [WaterSystem.State.SURGE, WaterSystem.State.WORKING]:
		WaterSystem.request_state(state)
		await run_for(1.0)
		var last_lift: float = INF
		var idle_steps: int = 0
		while WaterSystem.is_moving():
			watch.moves = 0
			last_lift = _body.position.y
			await get_tree().physics_frame
			if _body.position.y == last_lift:
				idle_steps += 1
				# The last step of the movement can be too small to be seen.
				if watch.moves > 0 and idle_steps > 3:
					fail_test("touched at a lift of %.3f m" % last_lift)
					break
		assert_gt(idle_steps, 10 * STEPS_PER_S, "steps in which it stood still")
		assert_false(_tier.is_physics_processing(), "no work")
	watch.moves = 0
	await run_for(5.0)
	assert_eq(watch.moves, 0)


func test_the_pattern_moves_with_the_boards() -> void:
	for mesh: MeshInstance3D in [_parts[0].get_child(0), _parts[1].get_child(0), _rope]:
		var material: ShaderMaterial = mesh.get_surface_override_material(0)
		assert_eq(material.get_shader_parameter(&"moves"), true, mesh.name)


## Stands in for a lid over a stair.
class Lid extends Node3D:
	var shut: bool = false
	var calls: Array[bool] = []

	func set_shut(value: bool) -> void:
		shut = value
		calls.append(value)


## Counts how often the node above it gets a transform.
class Watch extends Node3D:
	var moves: int = 0

	func _ready() -> void:
		set_notify_transform(true)

	func _notification(what: int) -> void:
		if what == NOTIFICATION_TRANSFORM_CHANGED:
			moves += 1
