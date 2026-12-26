extends GutTest
## The sluice hall: its size, its ways in every water state, the gates that nobody passes, the
## gangway and the dam that cracks. Everything is measured on the scene itself. The red wheel and its
## gates are in test_gate_wheel.gd, the old sluice in test_old_sluice.gd, and what the choice changes
## is in test_choice.gd.

const ZONE: PackedScene = preload("res://level/zones/zone_6_sluice.tscn")
const BALANCE: Balance = preload("res://data/balance.tres")
const GROUND: int = 1
const BODY_RADIUS_M: float = 0.3
## The channel between the platform and the far bank.
const CHANNEL_HALF_M: float = 3.0
const BED_Y: float = -1.45
const EYES_M: float = 1.58
const TICK_S: float = 1.0 / 60.0
const PLATFORM_Y: float = 3.0
## The gangway, from the loft to the platform.
const GANGWAY_Z: float = -94.85
const GANGWAY_HALF_M: float = 0.45
const GANGWAY_FROM_X: float = -7.3
const GANGWAY_TO_X: float = 3.0
## Longer than anything at the dam moves.
const CRACK_S: float = 2.7
const TRUTH: StringName = QuestState.TRUTH

var _zone: Zone


func before_each() -> void:
	WaterSystem.set_physics_process(false)
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	_zone = add_child_autofree(ZONE.instantiate())
	await wait_physics_frames(2)


func after_each() -> void:
	QuestState.start_level(Transform3D.IDENTITY)
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	WaterSystem.set_physics_process(true)


func test_the_outline_of_the_floor_is_25_by_20() -> void:
	assert_eq(_zone.number, 6)
	var bounds: AABB = _zone.get_floor_bounds()
	assert_between(bounds.size.z, 25.0 * 0.95, 25.0 * 1.05, "along the channel")
	assert_between(bounds.size.x, 20.0 * 0.95, 20.0 * 1.05, "across the channel")
	assert_almost_eq(bounds.get_center().x, 0.0, 0.1)
	assert_almost_eq(bounds.end.z, -76.5, 0.1, "begins where zone 5 ends")


func test_floor_and_ceiling_have_no_gaps() -> void:
	var bounds: AABB = _zone.get_floor_bounds()
	var open: PackedStringArray = PackedStringArray()
	for x: float in _steps(bounds.position.x + 0.05, bounds.end.x - 0.05, 0.25):
		for z: float in _steps(bounds.position.z + 0.05, bounds.end.z - 0.05, 0.25):
			var middle: Vector3 = Vector3(x, 7.9, z)
			if _hit(middle, middle + Vector3.DOWN * 10.6).is_empty():
				open.append("floor %s" % middle)
			if _hit(middle, middle + Vector3.UP * 0.3).is_empty():
				open.append("ceiling %s" % middle)
	assert_eq(open.size(), 0, ", ".join(open.slice(0, 5)))


func test_walls_have_only_the_openings_to_zones_5_and_7() -> void:
	var bounds: AABB = _zone.get_floor_bounds()
	var wrong: PackedStringArray = PackedStringArray()
	for y: float in _steps(-2.5, 7.95, 0.25):
		for z: float in _steps(bounds.position.z + 0.05, bounds.end.z - 0.05, 0.25):
			for side: Vector3 in [Vector3.LEFT, Vector3.RIGHT]:
				var from: Vector3 = Vector3(9.9 * side.x, y, z)
				if _hit(from, from + side * 0.3).is_empty():
					wrong.append("side %s" % from)
		for x: float in _steps(bounds.position.x + 0.05, bounds.end.x - 0.05, 0.25):
			var far: Vector3 = Vector3(x, y, bounds.position.z + 0.1)
			if _hit(far, far + Vector3.FORWARD * 0.3).is_empty():
				wrong.append("end %s" % far)
			# In front of the wall, and the ramp of the stairs, which begins inside the hall.
			var near: Vector3 = Vector3(x, y, bounds.end.z - 0.1)
			var in_passage: bool = absf(x) < 1.5 and y > BED_Y and y < 1.6
			var in_doorway: bool = x > 3.35 and x < 4.85 and y > 3.6 and y < 5.2
			var above_ramp_foot: bool = x > 3.3 and x < 4.9 and y > 3.0 and y < 5.6
			var is_open: bool = _hit(near, near + Vector3.BACK * 0.5).is_empty()
			if is_open and not in_passage and not above_ramp_foot:
				wrong.append("near %s" % near)
			if not is_open and (in_passage or in_doorway):
				wrong.append("closed %s" % near)
	assert_eq(wrong.size(), 0, ", ".join(wrong.slice(0, 5)))


func test_the_stairs_are_closed_in_and_open_only_toward_zone_7() -> void:
	var wrong: PackedStringArray = PackedStringArray()
	for z: float in _steps(-75.9, -64.8, 0.2):
		for x: float in _steps(1.75, 4.85, 0.2):
			if z < -72.2 and x < 3.3:
				continue
			var ground: Dictionary = _hit(Vector3(x, 7.9, z), Vector3(x, 2.5, z))
			if ground.is_empty() or _hit(Vector3(x, 7.9, z), Vector3(x, 8.2, z)).is_empty():
				wrong.append("floor or ceiling %.2f %.2f" % [x, z])
				continue
			for up: float in [0.05, 1.0, 2.3]:
				var place: Vector3 = ground["position"] + Vector3.UP * up
				if _hit(place, place + Vector3.LEFT * 4.0).is_empty() or _hit(place, place + Vector3.RIGHT * 4.0).is_empty():
					wrong.append("wall %s" % place)
				var is_open: bool = _hit(Vector3(x, place.y, -64.8), Vector3(x, place.y, -64.4)).is_empty()
				if place.y > 5.6 and is_open != (x < 3.7):
					wrong.append("end %s" % place)
	assert_eq(wrong.size(), 0, ", ".join(wrong.slice(0, 5)))


func test_rungs_lead_from_floor_to_floor() -> void:
	var all: Array[Node] = _zone.find_children("*", "Area3D", true, false).filter(
		func(node: Node) -> bool: return node is Rungs)
	var expected: Array[Vector3] = [Vector3(3.0, BED_Y, -77.6), Vector3(3.0, BED_Y, -88.0), Vector3(-3.0, BED_Y, -80.0),
		Vector3(-7.3, 0.3, -93.7), Vector3(3.0, -2.6, GANGWAY_Z)]
	# The planks of the gangway cover the last ones. How they open is in test_choice.gd.
	var below_gangway: Rungs = _zone.get_node("Connections/RungsBehindGates")
	assert_false(below_gangway.is_open())
	for body: Node in _zone.get_node("Props/Gangway").find_children("Channel*", "StaticBody3D", false, false):
		(body as StaticBody3D).collision_layer = 0
	await wait_physics_frames(2)
	for rungs: Rungs in all:
		expected = expected.filter(func(place: Vector3) -> bool:
			return place.distance_to(rungs.global_position) > 0.01)
		var foot: Vector3 = rungs.climber_at(0.0)
		var landing: Vector3 = rungs.get_landing()
		assert_almost_eq(_ground_y(foot), foot.y, 0.05, "%s stands on a floor" % rungs.name)
		assert_almost_eq(_ground_y(landing), landing.y, 0.05, "%s ends on a floor" % rungs.name)
		# Up along the wall, then over the edge.
		for up: float in _steps(0.0, rungs.height, 0.1):
			assert_true(_is_free(rungs.climber_at(up)), "%s, %.1f m up" % [rungs.name, up])
		for share: float in _steps(0.0, 1.0, 0.1):
			assert_true(_is_free(rungs.climber_at(rungs.height).lerp(landing, share)), "%s, over the edge" % rungs.name)
		var into_wall: Vector3 = rungs.global_position + Vector3(0.0, rungs.height - 0.2, 0.0)
		assert_false(_hit(into_wall - rungs.get_forward() * 0.1, into_wall + rungs.get_forward() * 0.1).is_empty(),
			"%s hangs on a wall" % rungs.name)
		for state: WaterSystem.State in WaterSystem.State.values():
			assert_true(rungs == below_gangway or rungs.is_open_in(state))
	assert_eq(all.size(), 5)
	assert_eq(expected.size(), 0, "missing: %s" % [expected])


func test_platform_and_stairs_are_dry_in_every_state() -> void:
	var lowest: float = INF
	for z: float in _steps(-101.0, -77.0, 0.5):
		for x: float in _steps(3.2, 9.8, 0.4):
			lowest = minf(lowest, _ground_y(Vector3(x, 7.5, z)))
	for z: float in _steps(-76.9, -64.6, 0.2):
		# Below the lintel of the doorway, and below the ceiling of the stairs.
		lowest = minf(lowest, _ground_y(Vector3(3.5, 5.4 if z < -75.9 else 7.8, z)))
	for state: WaterSystem.State in WaterSystem.State.values():
		assert_gt(lowest, WaterSystem.level_of(state) + 0.45, WaterSystem.State.keys()[state])


## Three lanes, so that the whole width is walked, and a body 0.2 m taller than the player.
func test_the_stairs_can_be_walked_both_ways() -> void:
	for x: float in [3.65, 4.1, 4.55]:
		var walker: CharacterBody3D = _make_walker(BALANCE.stand_height_m + 0.2)
		walker.global_position = Vector3(x, 3.05, -79.0)
		var steepest: float = await _walk(walker, [Vector3(x, 5.6, -71.5), _zone.get_exits()[7]])
		assert_lt(walker.global_position.distance_to(_zone.get_exits()[7]), 0.3, "up along x %.2f" % x)
		assert_lt(rad_to_deg(steepest), 40.0, "slope")
		await _walk(walker, [Vector3(x, 5.6, -71.5), Vector3(x, 3.0, -79.0)])
		assert_lt(walker.global_position.distance_to(Vector3(x, 3.0, -79.0)), 0.3, "down along x %.2f" % x)


## A ball of the radius of the body is part of every standing and crouching body, so where it
## does not pass, none of them does. The highest feet are a step above the platform.
func test_nobody_passes_the_gates() -> void:
	for state: WaterSystem.State in WaterSystem.State.values():
		WaterSystem.set_state_immediately(state)
		await wait_physics_frames(2)
		assert_eq(_ways_through_gates(), 0, WaterSystem.State.keys()[state])


func test_nobody_gets_behind_the_gates_from_the_sides() -> void:
	var ball: SphereShape3D = SphereShape3D.new()
	ball.radius = BODY_RADIUS_M
	var ways: PackedStringArray = PackedStringArray()
	var platform_y: float = _ground_y(Vector3(5.0, 7.5, -97.0))
	# A swimmer can climb out this high above the surge.
	var bank_top: float = BALANCE.water_level_surge_m + BALANCE.climb_out_m
	var body_heights: Array[float] = _steps(platform_y + 0.32, platform_y + BALANCE.step_height_m + 0.3, 0.05)
	for z: float in _steps(-101.1, -92.7, 0.1):
		for y: float in body_heights:
			var onto_gangway: bool = absf(z - GANGWAY_Z) < GANGWAY_HALF_M
			if not onto_gangway and _passes(ball, Vector3(3.5, y, z), Vector3(2.0, y, z)):
				ways.append("platform %.2f %.2f" % [y, z])
		for y: float in _steps(0.62, bank_top + 0.3, 0.1):
			if _passes(ball, Vector3(-3.8, y, z), Vector3(-2.0, y, z)):
				ways.append("far bank %.2f %.2f" % [y, z])
	# Before a surge there is no way out of the water below the gangway.
	for x: float in _steps(-CHANNEL_HALF_M - 0.3, CHANNEL_HALF_M, 0.1):
		for y: float in body_heights:
			for side: float in [-1.0, 1.0]:
				if _passes(ball, Vector3(x, y, GANGWAY_Z), Vector3(x, y, GANGWAY_Z + side * 1.5)):
					ways.append("gangway %.2f %.2f" % [x, y])
	assert_eq(ways.size(), 0, ", ".join(ways.slice(0, 5)))


## Ostap waits for the end of a surge on the loft. All else of the hideout is flooded.
func test_a_surge_covers_the_hideout_but_not_the_loft() -> void:
	for x: float in _steps(-9.8, -3.2, 0.4):
		for z: float in _steps(-92.0, -77.0, 0.5):
			var ground: float = _ground_y(Vector3(x, 0.8, z))
			if ground == -INF:
				continue
			assert_gt(ground, BALANCE.water_level_working_m + 0.2)
			assert_lt(ground, BALANCE.water_level_surge_m - BALANCE.swim_from_m)
	for block: Block in _zone.get_node("Props/Hideout").get_children():
		if block.name == "Loft":
			assert_gt(block.bounds().end.y, BALANCE.water_level_surge_m + 0.4, "no feeler reaches the loft")
			assert_gt(block.bounds().position.y, BALANCE.water_level_surge_m + 0.2, "she can breathe below it")
		elif block.name != "StovePipe" and not block.name.begins_with("Loft"):
			assert_lt(block.bounds().end.y, BALANCE.water_level_surge_m - BALANCE.swim_from_m + 0.01,
				"%s: she swims over it" % block.name)
	# From the middle of the hideout to the channel nothing is in the way.
	assert_true(_hit(Vector3(-8.0, 0.6, -88.0), Vector3(0.0, 0.6, -88.0)).is_empty(), "open toward the channel")


func test_wheels_handle_and_stairs_are_opposite_the_hideout() -> void:
	for wheel: Node3D in _wheels():
		assert_gt(wheel.global_position.x, CHANNEL_HALF_M)
		assert_almost_eq(_ground_y(wheel.global_position + wheel.global_basis.z * 0.9 + Vector3.UP * 0.5), PLATFORM_Y, 0.01)
	for part: String in ["Cable", "Handle"]:
		assert_gt((_zone.get_node("Props/BellPull/" + part) as Block).bounds().position.x, CHANNEL_HALF_M)
	var handle: AABB = (_zone.get_node("Props/BellPull/Handle") as Block).bounds()
	assert_between(handle.get_center().y - PLATFORM_Y, 1.0, 1.8, "the handle hangs within reach")
	assert_gt((_zone.get_node("Connections/StairRamp") as Block).bounds().position.x, CHANNEL_HALF_M)
	for block: Block in _zone.get_node("Props/Hideout").get_children():
		assert_lt(block.bounds().end.x, -CHANNEL_HALF_M)


# The gangway


func test_the_gangway_is_level_and_joins_loft_and_platform() -> void:
	for x: float in _steps(GANGWAY_FROM_X - 0.5, GANGWAY_TO_X + 0.5, 0.05):
		for side: float in [-0.4, 0.0, 0.4]:
			# The loft ends a little before the far side of the gangway.
			var place: Vector3 = Vector3(x, PLATFORM_Y + 0.4, maxf(GANGWAY_Z + side, -95.2))
			assert_almost_eq(_ground_y(place), PLATFORM_Y, 0.01, "at %.2v" % place)
		assert_true(_is_free(Vector3(x, PLATFORM_Y, GANGWAY_Z)), "room to stand at x %.2f" % x)


## A body that is 0.3 m taller than the player, so that there are 2 m of air everywhere.
func test_the_gangway_can_be_walked_both_ways() -> void:
	var loft: Vector3 = Vector3(-8.2, PLATFORM_Y, -94.3)
	var platform: Vector3 = Vector3(5.2, PLATFORM_Y, GANGWAY_Z)
	for z: float in [GANGWAY_Z - 0.1, GANGWAY_Z, GANGWAY_Z + 0.1]:
		var walker: CharacterBody3D = _make_walker(BALANCE.stand_height_m + 0.3)
		walker.global_position = loft + Vector3.UP * 0.05
		await _walk(walker, [Vector3(-7.0, PLATFORM_Y, z), Vector3(3.3, PLATFORM_Y, z), platform])
		assert_lt(walker.global_position.distance_to(platform), 0.3, "to the platform along z %.2f" % z)
		await _walk(walker, [Vector3(3.3, PLATFORM_Y, z), Vector3(-7.0, PLATFORM_Y, z), loft])
		assert_lt(walker.global_position.distance_to(loft), 0.3, "to the loft along z %.2f" % z)


## Ostap comes over it when he leaves, and she over the rungs of the loft.
func test_the_gangway_leaves_the_rungs_of_the_loft_free() -> void:
	var rungs: Rungs = _zone.get_node("Connections/RungsLoft")
	var body: AABB = AABB(rungs.climber_at(0.0), Vector3.ZERO).expand(rungs.climber_at(rungs.height)).grow(BODY_RADIUS_M)
	for part: CollisionShape3D in _zone.get_node("Props/Gangway").find_children("*", "CollisionShape3D", true, false):
		var size: Vector3 = (part.shape as BoxShape3D).size
		assert_false(body.intersects(part.global_transform * AABB(-size * 0.5, size)), String(part.get_path()))


func test_the_gangway_takes_no_part_in_the_navigation() -> void:
	var bodies: Array[Node] = _zone.get_node("Props/Gangway").find_children("*", "StaticBody3D", true, false)
	assert_gt(bodies.size(), 2)
	for body: Node in bodies:
		assert_true(body.is_in_group(NavigationSource.LEFT_OUT_GROUP), String(body.name))


# The dam


func test_the_dam_cracks_with_stage_5_and_nothing_falls_near_the_ways() -> void:
	var dam: Dam = _dam()
	var before: Dictionary[String, AABB] = _stones()
	assert_eq(before.size(), 9, "seven stones and two fragments inside them")
	var whole: AABB = before.values()[0]
	for box: AABB in before.values():
		whole = whole.merge(box)
	assert_true(whole.grow(0.1).has_point(Player.DAM), "her view shakes from there: %s in %s" % [Player.DAM, whole])
	assert_false(dam.is_broken())
	assert_false(_sees_jet())
	QuestState.begin_stage(4)
	assert_false(dam.is_broken(), "not before stage 5")
	QuestState.begin_stage(5)
	assert_true(dam.is_broken())
	assert_eq(_stones(), before, "and does not jump")
	var wrong: PackedStringArray = []
	for tick: int in roundi(2.6 / TICK_S) + 1:
		dam._physics_process(TICK_S)
		var now: Dictionary[String, AABB] = _stones()
		for stone: String in now:
			var box: AABB = now[stone]
			if box.position.x < -3.05 or box.end.x > 3.05 or box.end.z > GANGWAY_Z - 1.0:
				wrong.append("%s at %s" % [stone, box])
	assert_eq(wrong.size(), 0, "in the channel and away from the gangway: %s" % ", ".join(wrong.slice(0, 3)))
	var fallen: int = 0
	for stone: String in _stones():
		fallen += int(_stones()[stone].end.y < WaterSystem.level_of(WaterSystem.State.SURGE) - 2.0 and before[stone].end.y > 4.0)
	assert_eq(fallen, 2, "both stones at the top lie on the bed")
	assert_true(_sees_jet())
	assert_false(dam.is_physics_processing(), "then nothing moves any more")


## The upper part of the jet is above the surge, and the white water is where it meets the surface.
func test_the_jet_stays_and_meets_the_water_wherever_it_stands() -> void:
	QuestState.begin_stage(5)
	var dam: Dam = _dam()
	_run_dam(CRACK_S)
	var jet: MeshInstance3D = dam.get_node("Jet")
	var box: AABB = jet.global_transform * jet.get_aabb()
	assert_gt(box.end.y, BALANCE.water_level_surge_m + 1.0, "its top is above the surge")
	assert_lt(box.position.y, BALANCE.water_level_drought_m, "and it reaches down into the drought")
	assert_true(box.position.x > -CHANNEL_HALF_M and box.end.x < CHANNEL_HALF_M)
	assert_lt(box.end.z, GANGWAY_Z - GANGWAY_HALF_M, "it does not hit the gangway")
	for height: float in [BALANCE.water_level_drought_m, BALANCE.water_level_working_m, BALANCE.water_level_surge_m]:
		while WaterSystem.get_height() < height:
			WaterSystem.advance(TICK_S)
		var foam: Vector3 = (dam.get_node("Foam") as Node3D).global_position
		assert_almost_eq(foam.y, WaterSystem.get_height(), 0.001)
		assert_true(_jet_is_near(jet, foam), "the jet comes down at %.2v" % foam)


func test_after_a_failure_the_dam_cracks_once_more() -> void:
	var before: Dictionary[String, AABB] = _stones()
	QuestState.begin_stage(5)
	_run_dam(CRACK_S)
	assert_ne(_stones(), before)
	var whole: Array[bool] = []
	var look: Callable = func(_stage: int, _place: Transform3D) -> void:
		whole.append(_stones() == before and not _sees_jet() and not _dam().is_broken())
	QuestState.checkpoint_restored.connect(look)
	QuestState.report_failure(&"too_late")
	QuestState.checkpoint_restored.disconnect(look)
	assert_eq(whole, [true] as Array[bool], "whole for a moment")
	assert_true(_dam().is_broken())
	assert_eq(_stones(), before, "and it cracks from the beginning")
	_run_dam(CRACK_S)
	assert_ne(_stones(), before)
	assert_true(_sees_jet())


## Also in a loaded game, whose level begins with the choice made: the hole is torn as wide as it gets,
## the water is heard, and the stones that broke long ago are not.
func test_the_dam_is_broken_at_once_after_the_choice() -> void:
	QuestState.begin_stage(5)
	_run_dam(CRACK_S)
	assert_true(QuestState.choose(TRUTH))
	_run_dam(BALANCE.dam_tears_after_truth_s + Dam.TEAR_S + 0.1)
	var broken: Dictionary[String, AABB] = _stones()
	assert_false(_dam().is_physics_processing(), "it has come to rest")
	QuestState.report_failure(&"drowned")
	assert_eq(_stones(), broken, "it stays")
	_assert_only_the_flood_sounds()
	_zone.free()
	_zone = add_child_autofree(ZONE.instantiate())
	assert_eq(_stones(), broken, "in a scene that starts then")
	assert_true(_sees_jet())
	_assert_only_the_flood_sounds()
	assert_false(_dam().is_physics_processing(), "without a movement")


## The files come from the package of the sounds, and each sound has a player of its own.
func test_the_sounds_of_the_dam() -> void:
	var crack: AudioStreamPlayer3D = _dam().get_node("CrackSound")
	var flood: AudioStreamPlayer3D = _dam().get_node("FloodSound")
	assert_eq(crack.bus, &"World")
	assert_eq(flood.bus, &"World")
	QuestState.begin_stage(5)
	_run_dam(CRACK_S)
	assert_eq(crack.stream, Sounds.of(&"dam_crack"))
	assert_eq(flood.stream, Sounds.of(&"dam_flood"))
	if flood.stream != null:
		assert_true(flood.playing, "it goes on")
	QuestState.choose(TRUTH)
	QuestState.end_level()
	assert_false(flood.playing, "until the level ends")


func _assert_only_the_flood_sounds() -> void:
	var flood: AudioStreamPlayer3D = _dam().get_node("FloodSound")
	assert_not_null(Sounds.of(&"dam_flood"))
	assert_same(flood.stream, Sounds.of(&"dam_flood"))
	assert_true(flood.playing, "the water is heard")
	assert_false((_dam().get_node("CrackSound") as AudioStreamPlayer3D).playing, "but no crack")


func _dam() -> Dam:
	return _zone.get_node("Props/Dam")


func _stones() -> Dictionary[String, AABB]:
	var result: Dictionary[String, AABB] = {}
	for block: Node in _dam().find_children("Stone*", "StaticBody3D", false, false):
		result[String(block.name)] = (block as Block).bounds()
	for fragment: Node in _dam().find_children("Fragment*", "MeshInstance3D", false, false):
		var view: MeshInstance3D = fragment as MeshInstance3D
		result[String(view.name)] = view.global_transform * view.get_aabb()
	return result


func _sees_jet() -> bool:
	return (_dam().get_node("Jet") as Node3D).is_visible_in_tree()


func _run_dam(seconds: float) -> void:
	for tick: int in roundi(seconds / TICK_S):
		_dam()._physics_process(TICK_S)


func _jet_is_near(jet: MeshInstance3D, place: Vector3) -> bool:
	var nearest: float = INF
	for corner: Vector3 in jet.mesh.get_faces():
		var on_jet: Vector3 = jet.global_transform * corner
		nearest = minf(nearest, Vector2(on_jet.y - place.y, on_jet.z - place.z).length())
	return nearest < 0.75


func test_a_swimmer_can_climb_out_onto_the_far_bank_everywhere() -> void:
	for z: float in _steps(-92.1, -76.9, 0.2):
		var landing: Vector3 = Vector3(-CHANNEL_HALF_M - Rungs.LANDING_M, 0.0, z)
		landing.y = _ground_y(landing + Vector3.UP * 0.8)
		assert_between(landing.y - BALANCE.water_level_working_m, 0.0, BALANCE.climb_out_m, "edge at z %.1f" % z)
		assert_true(_is_free(landing), "room at z %.1f" % z)


func test_the_pool_leaves_a_dry_way_and_can_be_left_at_both_ends() -> void:
	var deepest: float = INF
	for z: float in _steps(-90.0, -78.0, 0.1):
		deepest = minf(deepest, _ground_y(Vector3(1.0, 0.0, z)))
		for x: float in [-2.95, -2.5, -2.15]:
			assert_almost_eq(_ground_y(Vector3(x, 0.0, z)), BED_Y, 0.01, "dry way at z %.1f" % z)
	assert_almost_eq(deepest, -2.6, 0.01)
	assert_gt(BED_Y, BALANCE.water_level_drought_m, "the bed is dry in a drought")
	assert_lt(deepest, BALANCE.water_level_drought_m - 1.0, "the pool is not")
	var walker: CharacterBody3D = _make_walker(BALANCE.stand_height_m)
	walker.global_position = _zone.get_entry(WaterSystem.State.DROUGHT) + Vector3.UP * 0.05
	await _walk(walker, [Vector3(-2.55, BED_Y, -81.5), Vector3(-2.55, BED_Y, -88.5), Vector3(0.0, BED_Y, -90.0)])
	assert_lt(walker.global_position.distance_to(Vector3(0.0, BED_Y, -90.0)), 0.3, "past the pool")
	for end: Vector3 in [Vector3(1.0, BED_Y, -80.0), Vector3(1.0, BED_Y, -90.0)]:
		walker.global_position = Vector3(1.0, deepest + 0.05, -84.8)
		var steepest: float = await _walk(walker, [end])
		assert_lt(walker.global_position.distance_to(end), 0.3, "out of the pool to %s" % end)
		assert_between(rad_to_deg(steepest), 10.0, 35.0)


func test_markers_stand_on_floors() -> void:
	for state: WaterSystem.State in WaterSystem.State.values():
		var entry: Vector3 = _zone.get_entry(state)
		assert_almost_eq(_ground_y(entry), entry.y, 0.01, "entry %s" % WaterSystem.State.keys()[state])
		assert_true(_is_free(entry))
	assert_gt(_zone.get_entry(WaterSystem.State.SURGE).y, BALANCE.water_level_surge_m)
	var exits: Dictionary[int, Vector3] = _zone.get_exits()
	assert_eq(exits.size(), 2)
	assert_almost_eq(_ground_y(exits[7]), exits[7].y, 0.01)
	assert_gt(exits[5].z, _zone.get_floor_bounds().end.z, "in zone 5")


## The renderer lights a block with 8 lights at most, and two are kept for the lamp of the
## player and a neighbouring zone.
func test_no_block_has_more_lights_than_the_renderer_shows() -> void:
	var lights: Array[Node] = _zone.get_node("Lights").get_children()
	for light: OmniLight3D in lights:
		assert_false(light.shadow_enabled)
		assert_lte(light.omni_range, 9.0)
		assert_lte(light.light_energy, 1.21)
	for body: Node in _zone.find_children("*", "StaticBody3D", true, false):
		var box: AABB = _bounds_of(body as StaticBody3D)
		var near: int = 0
		for light: OmniLight3D in lights:
			var place: Vector3 = light.global_position
			near += int(place.distance_to(place.clamp(box.position, box.end)) < light.omni_range)
		assert_lte(near, 6, String(body.name))


## A part of the gangway is no Block, but a mesh with several shapes.
func _bounds_of(body: StaticBody3D) -> AABB:
	if body is Block:
		return (body as Block).bounds()
	var mesh: MeshInstance3D = body.find_children("*", "MeshInstance3D", true, false)[0]
	return mesh.global_transform * mesh.get_aabb()


func _steps(from: float, to: float, step: float) -> Array[float]:
	var result: Array[float] = []
	for index: int in floori((to - from) / step + 0.001) + 1:
		result.append(from + index * step)
	if result[-1] < to - 0.001:
		result.append(to)
	return result


func _space() -> PhysicsDirectSpaceState3D:
	return _zone.get_world_3d().direct_space_state


## The first thing on the way. A place inside something solid counts as a hit.
func _hit(from: Vector3, to: Vector3, mask: int = GROUND) -> Dictionary:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, mask)
	query.hit_from_inside = true
	query.collide_with_areas = mask != GROUND
	return _space().intersect_ray(query)


## The height of the floor below a place, or -INF where the place itself lies in something.
func _ground_y(place: Vector3) -> float:
	var from: Vector3 = place + Vector3.UP * 0.1
	var found: Dictionary = _hit(from, from + Vector3.DOWN * 12.0)
	return -INF if found.is_empty() or found["normal"] == Vector3.ZERO else (found["position"] as Vector3).y


## Whether the player can stand there.
func _is_free(feet: Vector3) -> bool:
	var body: CapsuleShape3D = CapsuleShape3D.new()
	body.radius = BODY_RADIUS_M
	body.height = BALANCE.stand_height_m
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = body
	query.collision_mask = GROUND
	query.transform.origin = feet + Vector3.UP * (body.height * 0.5 + 0.02)
	return _space().intersect_shape(query, 1).is_empty()


func _passes(shape: Shape3D, from: Vector3, to: Vector3) -> bool:
	var query: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	query.shape = shape
	query.collision_mask = GROUND
	query.transform.origin = from
	query.motion = to - from
	return _space().cast_motion(query)[1] >= 1.0


func _ways_through_gates() -> int:
	var ball: SphereShape3D = SphereShape3D.new()
	ball.radius = BODY_RADIUS_M
	var ways: int = 0
	var highest: float = 3.0 + BALANCE.step_height_m + BODY_RADIUS_M
	assert_true(_passes(ball, Vector3(0.0, 0.0, -88.5), Vector3(0.0, 0.0, -92.0)), "nothing stops it before")
	for y: float in _steps(BED_Y + BODY_RADIUS_M + 0.01, highest, 0.05):
		for x: float in _steps(-CHANNEL_HALF_M + 0.31, CHANNEL_HALF_M - 0.31, 0.05):
			ways += int(_passes(ball, Vector3(x, y, -91.8), Vector3(x, y, -95.0)))
	return ways


func _make_walker(height: float) -> CharacterBody3D:
	var walker: CharacterBody3D = CharacterBody3D.new()
	var body: CapsuleShape3D = CapsuleShape3D.new()
	body.radius = BODY_RADIUS_M
	body.height = height
	var shape: CollisionShape3D = CollisionShape3D.new()
	shape.shape = body
	shape.position.y = height * 0.5
	walker.add_child(shape)
	walker.collision_layer = 0
	walker.collision_mask = GROUND
	walker.floor_max_angle = deg_to_rad(40.0)
	add_child_autofree(walker)
	return walker


## Walks from place to place, all steps within one physics frame. Returns the steepest floor.
func _walk(walker: CharacterBody3D, places: Array[Vector3]) -> float:
	await get_tree().physics_frame
	var steepest: float = 0.0
	for place: Vector3 in places:
		for step: int in 900:
			var way: Vector3 = (place - walker.global_position).slide(Vector3.UP)
			if way.length() < 0.05:
				break
			var speed: float = minf(BALANCE.walk_speed_m_s, way.length() / TICK_S)
			var falling: float = 0.0 if walker.is_on_floor() else walker.velocity.y - 9.8 * TICK_S
			walker.velocity = way.normalized() * speed + Vector3.UP * falling
			walker.move_and_slide()
			if walker.is_on_floor():
				steepest = maxf(steepest, walker.get_floor_angle())
	return steepest


## What she turns on the platform: the red wheel and the one of the old sluice.
func _wheels() -> Array[Node3D]:
	return [
		_zone.find_children("*", "GateControl", true, false)[0] as Node3D,
		_zone.find_children("*", "OldSluice", true, false)[0].get_node("Wheel") as Node3D]
