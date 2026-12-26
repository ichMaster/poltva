extends GutTest
## Criteria 3.1, 3.2 and 3.3: the residents live through their cycle, react to a weapon and the
## bell, and are above the water in a surge. The ground is that of the real hall, and the clock
## of the game runs fast.
##
## The criteria are tested with the schedule and the ways of the level. The tests of single
## reactions use StraightWalker and SmallSchedule, because they put people at chosen places.

const DIRECTOR: PackedScene = preload("res://actors/crowd/crowd_director.tscn")
const HALL: PackedScene = preload("res://level/zones/zone_3_hall.tscn")
const LEVEL: PackedScene = preload("res://level/dry_ford.tscn")
const CHARACTERS: PackedScene = preload("res://actors/characters/characters.tscn")
const BALANCE: Balance = preload("res://data/balance.tres")
const DROUGHT: WaterSystem.State = WaterSystem.State.DROUGHT
const WORKING: WaterSystem.State = WaterSystem.State.WORKING
const SURGE: WaterSystem.State = WaterSystem.State.SURGE
const STEPS_PER_S: int = 60
const QUAY_Y: float = 0.3
const BED_Y: float = -1.45
const SOLID: int = 1 | 2
## The criterion for the weapon and the bell.
const REACTS_WITHIN_S: float = 2.0
## In an alarm people may wade to the ladders, but never deeper than this.
const DEEPEST_WADE_M: float = 1.0

var _clock: WalkClock
var _hall: Node3D
var _director: CrowdDirector
var _player: Target


func before_each() -> void:
	_clock = WalkClock.new()
	_clock.speed_up()
	WaterSystem.set_state_immediately(WORKING)
	_hall = add_child_autofree(HALL.instantiate())
	_player = null
	_wet_steps = 0
	# The solids can be asked for only after a step.
	await _run_for(0.1)


func after_each() -> void:
	_clock.restore()
	VoicePlayer.break_off_rumour()
	WaterSystem.set_state_immediately(WORKING)


# --- What stands in for the other packages ---------------------------------------------------


## Goes straight to its goal, through everything.
class StraightWalker extends ResidentWalker:
	const TURNS_AT: float = 3.0
	var straight_to: Vector3 = Vector3.INF
	var straight_pace: float = 0.0

	func place_at(place: Vector3, to_heading: float = 0.0) -> void:
		position = place
		heading = to_heading
		stop()

	func go_to(goal: Vector3, hurries: bool = false) -> bool:
		straight_to = goal
		straight_pace = BALANCE.resident_hurry_m_s if hurries else cruise_speed
		return true

	func stop() -> void:
		straight_to = Vector3.INF
		speed = 0.0
		motion = Motion.STANDING

	func has_arrived() -> bool:
		return not straight_to.is_finite()

	func face(direction: Vector3, delta: float) -> void:
		heading = rotate_toward(heading, atan2(-direction.x, -direction.z), TURNS_AT * delta)

	func advance(delta: float, _others: Array[ResidentWalker]) -> void:
		if has_arrived():
			var tier: Node3D = (Engine.get_main_loop() as SceneTree).get_first_node_in_group(&"lowest_tier_body")
			if absf(position.y - 2.75) < 0.5:
				position.y = 2.4 + tier.global_position.y
			return
		speed = straight_pace
		motion = Motion.WALKING
		var way: Vector3 = straight_to - position
		heading = atan2(-way.x, -way.z)
		position = position.move_toward(straight_to, speed * delta)
		if position.is_equal_approx(straight_to):
			stop()

	func get_way_left_m(_others: Array[ResidentWalker] = []) -> float:
		return 0.0 if has_arrived() else position.distance_to(straight_to)


## A home, a place to work, to eat and to trade for everybody. The first ten work on the quays,
## and in a drought five of them on the bed. In a surge all of them are on the upper tiers.
class SmallSchedule extends CrowdSchedule:
	const TURNS: Array[Resident.Activity] = [Resident.Activity.WORK, Resident.Activity.EAT,
			Resident.Activity.TRADE, Resident.Activity.SLEEP]
	const DECKS: Array[float] = [2.4, 5.6, 8.8]
	var pinned: Dictionary[int, Place] = {}

	## Keeps somebody at a place of the test, whatever the time.
	func pin(resident: int, position: Vector3, heading: float = 0.0, activity: Resident.Activity = Resident.Activity.WORK) -> void:
		pinned[resident] = small_place("pinned_%d" % resident, activity, position, heading, &"idle")

	func activity_at(resident: int, time_s: float) -> Resident.Activity:
		if pinned.has(resident):
			return pinned[resident].activity
		return TURNS[posmod(int(time_s / 120.0) + resident, 4)]

	func place_at(resident: int, time_s: float, water: WaterSystem.State) -> Place:
		if pinned.has(resident):
			return pinned[resident]
		var activity: Resident.Activity = activity_at(resident, time_s)
		var side: float = 1.0 if resident % 2 == 0 else -1.0
		var z: float = -16.0 + 2.2 * (resident / 2)
		match activity:
			Resident.Activity.SLEEP:
				var tier: int = 1 + resident % 3 if water != SURGE else 2 + resident % 2
				return small_place("home_%d_%d" % [resident, tier], activity, Vector3(3.4 * side, DECKS[tier - 1], z), 0.0, &"idle", tier)
			Resident.Activity.WORK when resident < 5 and water == DROUGHT:
				return small_place("bed_%d" % resident, activity, Vector3(0.4 * side, BED_Y, z), 0.0, &"work_low")
			Resident.Activity.WORK when resident < 10 and water != SURGE:
				return small_place("quay_%d" % resident, activity, Vector3(4.6 * side, QUAY_Y, z), 1.0, &"work_table")
		var upper: int = 2 if activity == Resident.Activity.EAT else 3
		return small_place("%s_%d" % [activity, resident], activity, Vector3((2.6 if upper == 2 else 2.2) * side, DECKS[upper - 1], z),
				0.5, &"eat" if upper == 2 else &"trade", upper)

	func home_of(resident: int) -> Place:
		return place_at(resident, 120.0 * posmod(3 - resident, 4), WaterSystem.State.WORKING)

	func seller_of(_what: StringName) -> int:
		return 4

	func voice_of(resident: int) -> StringName:
		return &"resident_2" if resident == 4 else &""

	static func small_place(id: String, activity: Resident.Activity, position: Vector3, heading: float, clip: StringName, tier: int = 0) -> Place:
		var place: Place = Place.new()
		place.id = id
		place.activity = activity
		place.position = position
		place.heading = heading
		place.clip = clip
		place.tier = tier
		return place

	static func small_shelters(_state: WaterSystem.State) -> Array[Vector3]:
		var result: Array[Vector3] = []
		for index: int in 40:
			result.append(Vector3(1.95 if index % 2 == 0 else -1.95, 5.6 if index < 20 else 8.8, -18.0 + 1.9 * (index % 20)))
		return result


# --- Helpers ---------------------------------------------------------------------------------


## The residents of the level.
func _add_crowd() -> void:
	_add_director(null)


## Residents who go straight, with a schedule of the test.
func _add_director(
	schedule: CrowdSchedule, random_seed: int = 1893,
	make_walker: Callable = func() -> ResidentWalker: return StraightWalker.new()
) -> void:
	_director = DIRECTOR.instantiate()
	_director.random_seed = random_seed
	if schedule != null:
		_director.schedule = schedule
		_director.make_walker = make_walker
		_director.find_shelters = SmallSchedule.small_shelters
	add_child_autofree(_director)


## The player as others see her: a Target with eyes.
func _add_player(feet: Vector3, holds_weapon: bool) -> void:
	_player = Target.new()
	_player.is_player = true
	add_child_autofree(_player)
	_put_player(feet, holds_weapon)


func _put_player(feet: Vector3, holds_weapon: bool) -> void:
	_player.global_position = feet
	_player.eyes = feet + Vector3.UP * 1.6
	_player.holds_weapon = holds_weapon


func _run_for(seconds: float, each_step: Callable = Callable()) -> void:
	for step: int in roundi(seconds * STEPS_PER_S):
		await get_tree().physics_frame
		if each_step.is_valid():
			each_step.call()


func _is_out(resident: Resident) -> bool:
	return not resident.is_hidden and resident.behind_curtain == 0.0


func _off_by(resident: Resident, direction: Vector3) -> float:
	return absf(angle_difference(resident.figure.rotation.y, atan2(-direction.x, -direction.z)))


func _level_distance(one: Vector3, other: Vector3) -> float:
	return Vector2(one.x - other.x, one.z - other.z).length()


func _hit(from: Vector3, to: Vector3) -> Dictionary:
	return _hall.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, SOLID))


## Solid ground right under the feet, and not under water.
func _stands_well(feet: Vector3) -> bool:
	return not _hit(feet + Vector3.UP * 0.4, feet + Vector3.DOWN * 0.15).is_empty() and feet.y >= WaterSystem.get_height()


# --- Criterion 3.1 ---------------------------------------------------------------------------


func test_everybody_works_eats_trades_and_sleeps_within_one_cycle() -> void:
	_add_crowd()
	var spent: Array[Dictionary] = []
	for resident: Resident in _director.get_residents():
		spent.append({})
	var wrong: Array[int] = [0, 0, 0]
	await _run_for(BALANCE.crowd_cycle_s, func() -> void:
			for resident: Resident in _director.get_residents():
				var feet: Vector3 = resident.figure.global_position
				wrong[0] += int(not resident.is_hidden and feet.y < WaterSystem.get_height())
				if resident.is_there:
					spent[resident.index][resident.activity] = spent[resident.index].get(resident.activity, 0.0) + 1.0 / STEPS_PER_S
					wrong[1] += int(resident.is_hidden and resident.activity != Resident.Activity.SLEEP)
					wrong[2] += int(not resident.is_hidden and resident.behind_curtain == 0.0
							and feet.distance_to(resident.place.position) > 0.35))
	assert_eq(spent.size(), 30)
	var shortest: Dictionary[Resident.Activity, float] = {}
	for index: int in spent.size():
		for activity: Resident.Activity in Resident.Activity.values():
			var seconds: float = spent[index].get(activity, 0.0)
			shortest[activity] = minf(shortest.get(activity, INF), seconds)
			assert_gt(seconds, 5.0, "resident %d, %s" % [index, Resident.Activity.keys()[activity]])
	gut.p("shortest time of anybody at work, meal, trade, sleep: %s s" % [shortest.values()])
	assert_eq(wrong[0], 0, "steps with somebody under water")
	assert_eq(wrong[1], 0, "steps with somebody hidden who does not sleep")
	assert_eq(wrong[2], 0, "steps with somebody away from the place where they are said to be")


# --- Criterion 3.2 ---------------------------------------------------------------------------


## She stands near each of the thirty in turn, at a time when that person is awake, and draws.
func test_whoever_sees_a_weapon_falls_silent_and_backs_away_within_two_seconds() -> void:
	_add_crowd()
	_add_player(Vector3(0.0, 40.0, 0.0), false)
	var backed: int = 0
	var cornered: int = 0
	for index: int in 30:
		var resident: Resident = _director.get_residents()[index]
		if not _show_awake(index):
			fail_test("resident %d is never awake at a place with a free view" % index)
			continue
		var from: Vector3 = resident.figure.global_position
		resident.is_speaking = true
		VoicePlayer.play_rumour(Lines.get_rumours()[0].id, resident.figure)
		await _run_for(0.1)
		_player.holds_weapon = true
		await _run_for(REACTS_WITHIN_S - Figure.BLEND_S)
		assert_eq(resident.figure.get_clip(), &"back_away", "resident %d raises the hands in time to be seen" % index)
		await _run_for(Figure.BLEND_S)
		assert_eq(resident.mood, Resident.Mood.HUSHED, "resident %d" % index)
		assert_false(VoicePlayer.is_busy(), "the rumour of resident %d is broken off" % index)
		assert_false(resident.can_speak(), "resident %d says nothing new" % index)
		assert_lt(_off_by(resident, _player.global_position - resident.figure.global_position), 0.6, "resident %d looks at her" % index)
		for other: Resident in _director.get_residents():
			if other.mood == Resident.Mood.HUSHED and not other.is_climbing():
				assert_true(_stands_well(other.figure.global_position), "resident %d stands on dry ground" % other.index)
		if _level_distance(resident.figure.global_position, _player.global_position) > _level_distance(from, _player.global_position) + 0.2:
			backed += 1
		else:
			cornered += 1
		_player.holds_weapon = false
	gut.p("%d stepped back, %d could not" % [backed, cornered])
	assert_gt(backed, 20, "most have room to step back")


## Puts everybody where they are when this person is awake and at a place, and the player at a
## point 2.5 m from there with a free view and ground under her. False if there is none.
func _show_awake(index: int) -> bool:
	var resident: Resident = _director.get_residents()[index]
	for part: int in 16:
		_director.set_time_s(BALANCE.crowd_cycle_s * part / 16.0)
		if not _is_out(resident):
			continue
		var feet: Vector3 = resident.figure.global_position
		for turn: int in 12:
			var point: Vector3 = feet + Vector3.FORWARD.rotated(Vector3.UP, TAU * turn / 12.0) * 2.5
			if _stands_well(point) and _hit(feet + Vector3.UP * 1.55, point + Vector3.UP * 1.6).is_empty():
				_put_player(point, false)
				return true
	return false


func test_everybody_awake_looks_at_the_water_two_seconds_after_the_bell() -> void:
	_add_crowd()
	var seen: Dictionary[int, bool] = {}
	var leaning: int = 0
	var leaning_in_time: int = 0
	var leaning_at_all: int = 0
	for part: int in 8:
		_director.set_time_s(BALANCE.crowd_cycle_s * part / 8.0)
		await _run_for(7.0)
		QuestState.ring_bell()
		await _run_for(REACTS_WITHIN_S - Figure.BLEND_S)
		for resident: Resident in _director.get_residents():
			if _is_out(resident) and not resident.is_climbing() and resident.clip == &"look":
				leaning_in_time += int(resident.figure.get_clip() == &"look")
				leaning_at_all += 1
		await _run_for(Figure.BLEND_S)
		for resident: Resident in _director.get_residents():
			if not _is_out(resident) or resident.is_climbing():
				continue
			var name: String = "resident %d at %.1v" % [resident.index, resident.figure.global_position]
			assert_eq(resident.mood, Resident.Mood.WATCHING, name)
			assert_almost_eq(resident.walker.speed, 0.0, 0.01, name + " stands")
			assert_lt(_off_by(resident, CrowdRoom.way_to_water(resident.figure.global_position)), 0.35, name + " looks at the water")
			seen[resident.index] = true
			leaning += int(resident.clip == &"look")
		await _run_for(BALANCE.bell_mask_s)
	assert_eq(seen.size(), 30, "everybody was awake at one of the times")
	assert_gt(leaning, 0, "some stand at a rail or an edge and lean over it")
	assert_eq(leaning_in_time, leaning_at_all, "whoever leans over does it in time to be seen")


# --- Criterion 3.3 ---------------------------------------------------------------------------


## Those on the right quay have the longest way at this moment: the near ladder closes before them.
func test_everybody_is_above_the_water_when_it_has_risen_from_the_working_level() -> void:
	await _check_surge(WORKING, BALANCE.crowd_cycle_s * 0.875)


## This time the player stands at the foot of a ladder, and must not keep the others in the water.
func test_everybody_is_above_the_water_when_it_has_risen_from_a_drought() -> void:
	var ladders: Dictionary = HallLayout.section("quay_ladders")
	var place: Array = ladders["places"][2]
	_add_player(Vector3(float(place[0]) * (float(ladders["foot_x"]) + 0.42), QUAY_Y, float(place[1])), false)
	await _check_surge(DROUGHT, _find_fullest_moment(DROUGHT))


## The moment of the cycle when most people are below.
func _find_fullest_moment(state: WaterSystem.State) -> float:
	var schedule: CrowdSchedule = CrowdSchedule.new()
	var most: int = 0
	var moment: float = 0.0
	for part: int in 48:
		var time_s: float = BALANCE.crowd_cycle_s * part / 48.0
		var below: int = 0
		for index: int in 30:
			below += int(schedule.place_at(index, time_s, state).tier == 0)
		if below > most:
			most = below
			moment = time_s
	return moment


func _check_surge(from: WaterSystem.State, moment: float) -> void:
	# Hnat climbs one of the ladders at the same time.
	add_child_autofree(CHARACTERS.instantiate())
	_add_crowd()
	WaterSystem.set_state_immediately(from)
	_director.set_time_s(moment)
	await _run_for(0.2)
	var most: int = _director.get_residents().filter(func(resident: Resident) -> bool:
			return resident.figure.global_position.y < 2.0).size()
	assert_gt(most, 5, "people are below")
	var wet: PackedFloat32Array = []
	wet.resize(30)
	# Longest time in the water, deepest water, most helpers at once. Lambdas share only what is in an array.
	var worst: PackedFloat32Array = [0.0, 0.0, 0.0]
	# How long each helper is seen with an arm stretched out to somebody near.
	var helped_s: Dictionary[int, float] = {}
	WaterSystem.request_state(SURGE)
	await _run_for(BALANCE.water_transition_s + 0.1, func() -> void:
			var helping: int = 0
			for resident: Resident in _director.get_residents():
				var depth: float = WaterSystem.get_height() - resident.figure.global_position.y
				wet[resident.index] = wet[resident.index] + 1.0 / STEPS_PER_S if depth > 0.0 and not resident.is_hidden else 0.0
				worst[0] = maxf(worst[0], wet[resident.index])
				worst[1] = maxf(worst[1], depth)
				helping += int(resident.mood == Resident.Mood.HELPING)
				if resident.figure.get_clip() == &"help" and resident.figure.global_position.distance_to(
						_director.get_residents()[resident.helps].figure.global_position) < 3.0:
					helped_s[resident.index] = helped_s.get(resident.index, 0.0) + 1.0 / STEPS_PER_S
			worst[2] = maxf(worst[2], helping))
	assert_false(WaterSystem.is_moving())
	assert_almost_eq(WaterSystem.get_height(), BALANCE.water_level_surge_m, 0.001)
	gut.p("%d people were below; longest in the water %.1f s, deepest %.2f m, %d helpers, seen for %s s" % [most, worst[0], worst[1], int(worst[2]), helped_s])
	for resident: Resident in _director.get_residents():
		assert_gt(resident.figure.global_position.y, WaterSystem.get_height(), "resident %d at %.1v" % [
				resident.index, resident.figure.global_position])
	assert_lte(worst[1], DEEPEST_WADE_M, "metres of water above anybody's feet")
	assert_between(int(worst[2]), 2, 3, "people who help others")
	assert_gt(helped_s.values().reduce(func(sum: float, one: float) -> float: return sum + one, 0.0), 2.0, "seconds in which help is seen")
	# The life of the surge, and then that of the working level again.
	await _run_for(40.0, _nobody_is_in_the_water)
	for resident: Resident in _director.get_residents():
		assert_eq(resident.mood, Resident.Mood.ROUTINE, "resident %d lives on" % resident.index)
	WaterSystem.request_state(WORKING)
	var too_early: Array[int] = [0]
	await _run_for(BALANCE.water_transition_s - 0.1, func() -> void:
			_nobody_is_in_the_water()
			for resident: Resident in _director.get_residents():
				too_early[0] += int(resident.figure.global_position.y < 2.0))
	assert_eq(too_early[0], 0, "steps with somebody on the quays before the water has fallen")
	await _run_for(40.0, _nobody_is_in_the_water)
	assert_eq(_wet_steps, 0, "steps with somebody in the water after the alarm")


## To look for a shelter takes several searches for a way, so not everybody does it in one step.
func test_only_two_people_set_out_in_one_step_and_those_below_first() -> void:
	var schedule: SmallSchedule = SmallSchedule.new()
	for index: int in 30:
		# The last six are on the quays.
		schedule.pin(index, Vector3(2.2 if index % 2 == 0 else -2.2, 8.8, -16.0 + index) if index < 24
				else Vector3(4.6 if index % 2 == 0 else -4.6, QUAY_Y, -16.0 + index))
	_add_director(schedule)
	await _run_for(0.1)
	WaterSystem.request_state(SURGE)
	var residents: Array[Resident] = _director.get_residents()
	for resident: Resident in residents:
		resident.wait_s = 0.0
	var most: Array[int] = [0]
	var starts: Array[int] = []
	await _run_for(1.0, func() -> void:
			var before: int = starts.size()
			for resident: Resident in residents:
				if resident.is_fleeing and resident.index not in starts:
					starts.append(resident.index)
			most[0] = maxi(most[0], starts.size() - before))
	assert_eq(starts.size(), 30, "everybody has set out")
	assert_eq(most[0], CrowdDirector.STARTS_PER_STEP, "people who set out in one step")
	var first: Array[int] = starts.slice(0, 6)
	first.sort()
	assert_eq(first, [24, 25, 26, 27, 28, 29] as Array[int], "those from the quays are the first")


## Eight people on the left of the lowest tier, nearer to the stair in the middle than to the one
## at the end. When some are before it, the way to the other one is quicker.
func test_people_on_the_lowest_tier_share_the_stairs() -> void:
	var schedule: SmallSchedule = SmallSchedule.new()
	for index: int in 8:
		schedule.pin(index, Vector3(-2.2 - 0.8 * (index % 2), 2.4, -5.0 - 0.8 * (index / 2)))
	_director = DIRECTOR.instantiate()
	_director.schedule = schedule
	add_child_autofree(_director)
	await _run_for(0.2)
	WaterSystem.request_state(SURGE)
	var stairs: Dictionary[int, int] = {}
	await _run_for(20.0, func() -> void:
			for index: int in 8:
				var walker: ResidentWalker = _director.get_residents()[index].walker
				if walker.motion == ResidentWalker.Motion.CLIMBING and not stairs.has(index):
					stairs[index] = roundi(walker.position.z / 10.0))
	assert_eq(stairs.size(), 8, "everybody went up")
	var in_the_middle: int = stairs.values().count(0)
	gut.p("%d of 8 took the stair in the middle, the others that at the end" % in_the_middle)
	# If nobody knew of the others, seven would take it.
	assert_between(in_the_middle, 2, 5, "people who took the nearest stair")


## The lamps under the middle tier hang low over the lowest one when it is lifted. They are
## measured on the real meshes, and so are the heads.
func test_no_head_touches_a_lamp_on_the_lifted_tier() -> void:
	_add_crowd()
	var deck_y: float = float(HallLayout.section("tiers")["deck_y"][0])
	var lifted_y: float = deck_y + BALANCE.lowest_tier_lift_m
	var grid: Node3D = add_child_autofree((load("res://level/light_grid.tscn") as PackedScene).instantiate())
	var axes: Array[Vector2] = []
	for place: Array in HallLayout.section("lamps")["under_tier_2"]:
		axes.append(Vector2(float(place[0]), float(place[2])))
	var lowest_y: float = INF
	var lamp_reach: float = 0.0
	for mesh: MeshInstance3D in grid.find_children("*", "MeshInstance3D", true, false):
		if not mesh.is_visible_in_tree():
			continue
		for corner: Vector3 in mesh.global_transform * mesh.mesh.get_faces():
			var from_axis: float = Vector2(corner.x, corner.z).distance_to(axes[0])
			if from_axis < 0.5 and corner.y > lifted_y and corner.y < lifted_y + 1.9:
				lowest_y = minf(lowest_y, corner.y)
				lamp_reach = maxf(lamp_reach, from_axis)
	assert_lt(lowest_y, INF, "the lamps hang low over the lifted tier")
	var tops: PackedFloat32Array = []
	var head_reach: float = 0.0
	for resident: Resident in _director.get_residents():
		var body: MeshInstance3D = resident.figure.get_child(0)
		tops.append(body.mesh.get_aabb().end.y * resident.figure.scale.y)
		for corner: Vector3 in body.mesh.get_faces():
			if corner.y * resident.figure.scale.y > lowest_y - lifted_y:
				head_reach = maxf(head_reach, Vector2(corner.x, corner.z).length() * resident.figure.scale.y)
	# The fewest metres between a lamp and somebody whose head is as high as it.
	var nearest: PackedFloat32Array = [INF]
	for part: int in 4:
		WaterSystem.set_state_immediately(WORKING)
		_director.set_time_s(BALANCE.crowd_cycle_s * part / 4.0)
		WaterSystem.request_state(SURGE)
		# By then the tier is up and everybody has left it.
		await _run_for(20.0, func() -> void:
				for resident: Resident in _director.get_residents():
					var feet: Vector3 = resident.figure.global_position
					if resident.is_hidden or feet.y < deck_y - 0.1 or feet.y > lifted_y + 0.1 or feet.y + tops[resident.index] < lowest_y:
						continue
					for axis: Vector2 in axes:
						nearest[0] = minf(nearest[0], axis.distance_to(Vector2(feet.x, feet.z))))
	gut.p("reach of lamp %.3f m and head %.3f m, nearest %.3f m" % [lamp_reach, head_reach, nearest[0]])
	assert_lt(nearest[0], INF, "somebody tall enough was on the lifted tier")
	assert_gt(nearest[0], lamp_reach + head_reach)


var _wet_steps: int = 0


func _nobody_is_in_the_water() -> void:
	for resident: Resident in _director.get_residents():
		_wet_steps += int(not resident.is_hidden and resident.figure.global_position.y < WaterSystem.get_height() - 0.001)


# --- The player in the way --------------------------------------------------------------------


## Others among whom a walker finds its way.
class WatchfulWalker extends StraightWalker:
	static var seen: Array[Vector3] = []

	func advance(delta: float, others: Array[ResidentWalker]) -> void:
		super(delta, others)
		seen.clear()
		for other: ResidentWalker in others:
			seen.append(other.position)


func test_people_know_where_the_player_stands_but_not_in_an_alarm() -> void:
	_add_director(SmallSchedule.new(), 1893, func() -> ResidentWalker: return WatchfulWalker.new())
	var place: Vector3 = Vector3(3.9, QUAY_Y, -1.0)
	_add_player(place, false)
	await _run_for(0.1)
	assert_true(_is_seen(place), "people walk around her")
	WaterSystem.request_state(SURGE)
	await _run_for(0.1)
	assert_false(_is_seen(place), "nobody waits for her while the water rises")


func _is_seen(place: Vector3) -> bool:
	return WatchfulWalker.seen.any(func(other: Vector3) -> bool: return other.distance_to(place) < 0.05)


func test_people_know_where_the_characters_and_their_things_stand() -> void:
	var characters: Node = add_child_autofree(CHARACTERS.instantiate())
	_add_director(SmallSchedule.new(), 1893, func() -> ResidentWalker: return WatchfulWalker.new())
	await _run_for(0.1)
	for name: String in ["Hnat", "Yurchyk", "Yurchyk/MapOffer", "Sych", "Sych/MapOffer", "Sych/SeatAbove"]:
		assert_true(_is_seen((characters.get_node(name) as Node3D).global_position), name)
	WaterSystem.request_state(SURGE)
	# Soon Hnat is on the long ladder. People see him at its foot, and wait there.
	var hnat: Character = characters.get_node("Hnat")
	for step: int in 100:
		if hnat.global_position.y > 1.5:
			break
		await _run_for(0.1)
	var place: Vector3 = hnat.global_position
	assert_between(place.y, 1.0, 5.0, "he climbs")
	assert_true(_is_seen(Vector3(place.x, QUAY_Y, place.z)), "the foot of his ladder is taken")


func test_nobody_flees_to_a_place_that_is_taken_by_a_character_or_a_thing() -> void:
	var characters: Node = add_child_autofree(CHARACTERS.instantiate())
	_add_crowd()
	await _run_for(0.1)
	WaterSystem.request_state(SURGE)
	await _run_for(BALANCE.water_transition_s - 0.1)
	for name: String in ["Yurchyk", "Yurchyk/MapOffer", "Sych", "Sych/SeatAbove"]:
		var place: Vector3 = (characters.get_node(name) as Node3D).global_position
		for resident: Resident in _director.get_residents():
			assert_gt(resident.figure.global_position.distance_to(place), 0.6, "resident %d and %s" % [resident.index, name])


func test_somebody_walks_around_the_player_and_arrives() -> void:
	var schedule: SmallSchedule = SmallSchedule.new()
	var ends: Array[Vector3] = [Vector3(4.2, QUAY_Y, -4.0), Vector3(4.2, QUAY_Y, 4.0)]
	for end: Vector3 in ends:
		assert_true(CrowdWays.is_goal(end, WORKING), "%.1v can be reached" % end)
	schedule.pin(0, ends[0])
	_add_director(schedule, 1893, func() -> ResidentWalker: return ResidentWalker.new())
	var resident: Resident = _director.get_residents()[0]
	var place: Vector3 = Vector3(4.2, QUAY_Y, 0.0)
	_add_player(place, false)
	schedule.pin(0, ends[1])
	# Another place has another name.
	schedule.pinned[0].id = &"other_end"
	var nearest: Array[float] = [INF]
	await _run_for(25.0, func() -> void:
			nearest[0] = minf(nearest[0], _level_distance(resident.figure.global_position, place)))
	assert_lt(_level_distance(resident.figure.global_position, ends[1]), 0.3, "arrived beyond her")
	assert_between(nearest[0], 0.45, 1.5, "metres between the two when they passed")


# --- The level uses the real parts -----------------------------------------------------------


func test_the_crowd_of_the_level_has_the_real_schedule_and_the_real_ways() -> void:
	var level: Node = autofree(LEVEL.instantiate())
	var crowds: Array[Node] = level.find_children("*", "CrowdDirector", true, false)
	assert_eq(crowds.size(), 1, "dry_ford.tscn holds the CrowdDirector")
	if crowds.is_empty():
		return
	_director = crowds[0]
	_director.owner = null
	_director.get_parent().remove_child(_director)
	add_child_autofree(_director)
	assert_eq((_director.schedule.get_script() as Script).resource_path, "res://actors/crowd/crowd_schedule.gd")
	for resident: Resident in _director.get_residents():
		assert_eq((resident.walker.get_script() as Script).resource_path, "res://actors/crowd/resident_walker.gd")
	assert_gte((_director.find_shelters.call(SURGE) as Array).size(), 30, "dry places from CrowdWays")


# --- The routine -----------------------------------------------------------------------------


func test_residents_leave_at_different_moments_and_at_a_pace_of_their_own() -> void:
	_add_director(SmallSchedule.new())
	_director.set_time_s(119.0)
	var left: Dictionary[int, float] = {}
	var fastest: PackedFloat32Array = []
	fastest.resize(30)
	await _run_for(6.0, func() -> void:
			for resident: Resident in _director.get_residents():
				if resident.step == Resident.Step.WALKING and not left.has(resident.index):
					left[resident.index] = _director.get_time_s()
				fastest[resident.index] = maxf(fastest[resident.index], resident.walker.speed))
	var moments: Dictionary[float, int] = {}
	for index: int in left:
		moments[left[index]] = moments.get(left[index], 0) + 1
	assert_gt(left.size(), 20, "people who are on their way")
	assert_lt(moments.values().max(), 4, "people who set out in the same step")
	var paces: Array = left.keys().map(func(index: int) -> float: return fastest[index])
	assert_gte(paces.min(), BALANCE.resident_slowest_m_s)
	assert_lte(paces.max(), BALANCE.resident_fastest_m_s)
	assert_gt(float(paces.max()) - float(paces.min()), 0.3, "different paces")


func test_the_same_seed_gives_the_same_day() -> void:
	var places: Array[PackedVector3Array] = []
	for random_seed: int in [1893, 1893, 1894]:
		_add_director(SmallSchedule.new(), random_seed)
		_director.set_physics_process(false)
		_director.set_time_s(118.0)
		for step: int in 600:
			_director.advance(1.0 / STEPS_PER_S)
		places.append(PackedVector3Array(_director.get_residents().map(func(resident: Resident) -> Vector3:
				return resident.figure.global_position)))
		_director.free()
	assert_eq(places[0], places[1])
	assert_ne(places[0], places[2])


func test_somebody_goes_behind_the_curtain_to_sleep_and_comes_out_again() -> void:
	_add_director(SmallSchedule.new())
	# The first one sleeps from 360 s to the end of the cycle.
	var sleeper: Resident = _director.get_residents()[0]
	_director.set_time_s(355.0)
	assert_true(sleeper.figure.visible)
	await _run_for(40.0)
	assert_eq(sleeper.activity, Resident.Activity.SLEEP)
	assert_true(sleeper.is_there)
	assert_true(sleeper.is_hidden)
	assert_false(sleeper.figure.visible)
	assert_false(sleeper.can_speak())
	QuestState.ring_bell()
	await _run_for(1.0)
	assert_eq(sleeper.mood, Resident.Mood.ROUTINE, "nobody wakes up from the bell")
	_director.set_time_s(478.0)
	assert_true(sleeper.is_hidden)
	await _run_for(8.0)
	assert_false(sleeper.is_hidden)
	assert_true(sleeper.figure.visible)
	assert_eq(sleeper.activity, Resident.Activity.WORK)


## The next place may be on the other side of the hall. Until then the door is that of the home.
func test_somebody_comes_out_of_the_home_forwards_whatever_comes_next() -> void:
	for side: float in [1.0, -1.0]:
		var schedule: SmallSchedule = SmallSchedule.new()
		var door: Vector3 = Vector3(3.5 * side, 5.6, 17.41 * side)
		schedule.pin(0, door, 0.0, Resident.Activity.SLEEP)
		_add_director(schedule)
		var resident: Resident = _director.get_residents()[0]
		await _run_for(0.2)
		assert_true(resident.is_hidden, "asleep")
		schedule.pin(0, Vector3(-2.6 * side, 5.6, 14.6), 0.0, Resident.Activity.EAT)
		schedule.pinned[0].id = &"across"
		var seen: Array[int] = [0, 0, 0]
		await _run_for(8.0, func() -> void:
				if resident.is_hidden or resident.behind_curtain == 0.0:
					return
				seen[0] += 1
				# Between the curtain and the door, and looking out of it.
				seen[1] += int((resident.figure.global_position.x - door.x) * side < -0.01)
				seen[2] += int(_off_by(resident, Vector3(-side, 0.0, 0.0)) > 0.1))
		assert_gt(seen[0], 10, "steps in which somebody comes out")
		assert_eq(seen[1], 0, "steps on the wrong side of the door")
		assert_eq(seen[2], 0, "steps backwards")
		_director.free()


func test_a_jump_in_time_puts_everybody_in_place_at_once() -> void:
	_add_director(SmallSchedule.new())
	_director.set_physics_process(false)
	for moment: float in [10.0, 130.0, 250.0, 370.0, 480.0 + 10.0]:
		_director.set_time_s(moment)
		for resident: Resident in _director.get_residents():
			var place: CrowdSchedule.Place = _director.schedule.place_at(resident.index, _director.get_time_s(), WORKING)
			assert_true(resident.is_there)
			assert_eq(resident.activity, place.activity)
			assert_eq(resident.is_hidden, place.activity == Resident.Activity.SLEEP)
			if not resident.is_hidden:
				assert_almost_eq(resident.figure.global_position, place.position, Vector3.ONE * 0.001)
	assert_almost_eq(_director.get_time_s(), 10.0, 0.001, "the time goes round")


func test_whoever_tells_a_rumour_stands_and_turns_to_the_player() -> void:
	_add_director(SmallSchedule.new())
	_director.set_time_s(119.5)
	await _run_for(6.0)
	var teller: Resident = null
	for resident: Resident in _director.get_residents():
		if resident.step == Resident.Step.WALKING and resident.walker.get_way_left_m() > 3.0:
			teller = resident
			break
	_add_player(teller.figure.global_position + Vector3(0.0, 0.0, 2.0), false)
	teller.is_speaking = true
	await _run_for(1.5)
	var here: Vector3 = teller.figure.global_position
	assert_lt(_off_by(teller, _player.global_position - here), 0.1)
	assert_eq(teller.clip, &"talk")
	await _run_for(2.0)
	assert_eq(teller.figure.global_position, here, "stands while speaking")
	teller.is_speaking = false
	await _run_for(1.0)
	assert_gt(teller.figure.global_position.distance_to(here), 0.2, "goes on afterwards")


# --- Something falls -------------------------------------------------------------------------


## As ThinBrickwork: a node of the group with this signal.
class FallingThing extends Node3D:
	signal fell(place: Vector3)

	func _init() -> void:
		add_to_group(CrowdDirector.FALLS)


func test_whoever_is_near_looks_up_when_something_falls_and_goes_on() -> void:
	var schedule: SmallSchedule = SmallSchedule.new()
	for index: int in range(3, 30):
		schedule.pin(index, Vector3(2.6, 8.8, -18.0 + index))
	schedule.pin(0, Vector3(-5.2, QUAY_Y, -20.8))
	schedule.pin(1, Vector3(-7.0, QUAY_Y, -20.0))
	schedule.pin(2, Vector3(-4.0, QUAY_Y, 2.0))
	var thing: FallingThing = add_child_autofree(FallingThing.new())
	_add_director(schedule)
	await _run_for(1.0)
	var place: Vector3 = Vector3(-7.4, 4.1, -22.4)
	var people: Array[Resident] = _director.get_residents()
	var before: Array[float] = []
	for resident: Resident in people:
		before.append(resident.figure.rotation.y)
	thing.fell.emit(place)
	await _run_for(BALANCE.crowd_notices_within_s + 1.0)
	for index: int in 2:
		assert_lt(_off_by(people[index], place - people[index].figure.global_position), 0.15, "%d looks there" % index)
		assert_eq(people[index].mood, Resident.Mood.ROUTINE, "and is not afraid")
	for index: int in range(2, 30):
		assert_almost_eq(people[index].figure.rotation.y, before[index], 0.05, "%d is too far away" % index)
	# Later the routine goes on: the next place of the schedule is another one.
	await _run_for(BALANCE.fall_watched_s)
	schedule.pin(0, Vector3(-4.0, QUAY_Y, -12.0))
	schedule.pinned[0].id = &"next"
	await _run_for(20.0)
	assert_lt(_level_distance(people[0].figure.global_position, Vector3(-4.0, QUAY_Y, -12.0)), 0.3, "goes on")


# --- The weapon ------------------------------------------------------------------------------


## One person at a place of the test, and she with a weapon at another. Everybody else is far.
func _face_weapon(feet: Vector3, her: Vector3, others: Array[Vector3] = []) -> Resident:
	var schedule: SmallSchedule = SmallSchedule.new()
	for index: int in range(1, 30):
		schedule.pin(index, Vector3(2.6, 8.8, -18.0 + index))
	schedule.pin(0, feet)
	for index: int in others.size():
		schedule.pin(index + 1, others[index])
	_add_director(schedule)
	_add_player(her, true)
	return _director.get_residents()[0]


func test_people_back_away_until_they_are_far_enough_and_come_back_later() -> void:
	var resident: Resident = _face_weapon(Vector3(3.9, QUAY_Y, -1.0), Vector3(3.9, QUAY_Y, 1.0))
	var place: Vector3 = resident.figure.global_position
	await _run_for(6.0)
	var distance: float = _level_distance(resident.figure.global_position, _player.global_position)
	assert_between(distance, BALANCE.hush_keeps_m, BALANCE.hush_keeps_m + 0.3)
	assert_lt(_off_by(resident, _player.global_position - resident.figure.global_position), 0.1, "still looks at her")
	assert_false(resident.is_there)
	_player.holds_weapon = false
	await _run_for(BALANCE.hush_lasts_s - 0.5)
	assert_eq(resident.mood, Resident.Mood.HUSHED, "the fright lasts")
	await _run_for(10.0)
	assert_eq(resident.mood, Resident.Mood.ROUTINE)
	assert_true(resident.is_there)
	assert_lt(resident.figure.global_position.distance_to(place), 0.2, "back at the place")


func test_people_go_on_when_she_has_left_with_the_weapon() -> void:
	var resident: Resident = _face_weapon(Vector3(3.9, QUAY_Y, -1.0), Vector3(3.9, QUAY_Y, 1.0))
	await _run_for(2.0)
	assert_eq(resident.mood, Resident.Mood.HUSHED)
	_put_player(Vector3(3.9, QUAY_Y, 12.0), true)
	await _run_for(BALANCE.hush_lasts_s + 1.0)
	assert_eq(resident.mood, Resident.Mood.ROUTINE)


## The step was meant for a place before somebody's door. It is not taken any more.
func test_a_step_back_that_was_broken_off_keeps_no_door_shut(ends_by: String = use_parameters(["the weapon is away", "the water rises"])) -> void:
	var schedule: SmallSchedule = SmallSchedule.new()
	var door: Vector3 = Vector3(3.5, 8.8, 6.6)
	schedule.pin(1, door, 0.0, Resident.Activity.SLEEP)
	schedule.pin(0, door + Vector3(-0.35, 0.0, 0.62))
	_add_director(schedule)
	var backs: Resident = _director.get_residents()[0]
	var sleeps: Resident = _director.get_residents()[1]
	_add_player(schedule.pinned[0].position + Vector3(-0.3, 0.0, 2.0), true)
	for step: int in 2 * STEPS_PER_S:
		if backs.step_back_to.is_finite() and backs.step_back_to.distance_to(door) < 0.6:
			break
		await _run_for(1.0 / STEPS_PER_S)
	assert_true(backs.step_back_to.is_finite() and backs.step_back_to.distance_to(door) < 0.6, "a step toward the door has begun")
	_put_player(Vector3(0.0, 40.0, 0.0), false)
	if ends_by == "the water rises":
		WaterSystem.request_state(SURGE)
		await _run_for(BALANCE.water_transition_s)
	# Whoever backed away goes to another place, so only the step that was planned could be in the way.
	schedule.pin(0, Vector3(2.2, 8.8, -9.0))
	schedule.pinned[0].id = &"far"
	schedule.pin(1, Vector3(2.2, 8.8, 9.0))
	schedule.pinned[1].id = &"awake"
	await _run_for(BALANCE.hush_lasts_s + 20.0)
	assert_false(sleeps.is_hidden, "came out of the home")
	assert_lt(_level_distance(sleeps.figure.global_position, Vector3(2.2, 8.8, 9.0)), 0.3, "is where the schedule says")


func test_nobody_sees_a_weapon_through_a_deck_or_from_afar() -> void:
	for her: Vector3 in [Vector3(3.0, 2.4, -1.0), Vector3(3.9, QUAY_Y, -1.5 - BALANCE.hush_radius_m)] as Array[Vector3]:
		var resident: Resident = _face_weapon(Vector3(3.9, QUAY_Y, -1.0), her)
		await _run_for(1.0)
		assert_eq(resident.mood, Resident.Mood.ROUTINE, "she is at %.1v" % her)
		_director.free()
		_player.free()


## With the back to the canal, to a rail, to a home and to a wall.
func test_nobody_steps_into_the_water_off_an_edge_or_through_a_wall() -> void:
	var places: Array[Array] = [
		["the edge of the quay", Vector3(3.5, QUAY_Y, -4.0), Vector3(6.0, QUAY_Y, -4.0)],
		["the rail of a tier", Vector3(2.0, 5.6, 4.0), Vector3(3.6, 5.6, 4.0)],
		["the homes", Vector3(3.4, 5.6, 4.0), Vector3(1.9, 5.6, 4.0)],
		["the wall of the hall", Vector3(8.4, QUAY_Y, 0.8), Vector3(6.4, QUAY_Y, 0.8)],
		["the end of a tier", Vector3(-2.7, 8.8, 20.4), Vector3(-2.7, 8.8, 18.6)],
	]
	for place: Array in places:
		var feet: Vector3 = place[1]
		assert_true(_stands_well(feet), "%s is a place to stand" % place[0])
		var resident: Resident = _face_weapon(feet, place[2])
		var lowest: Array[float] = [INF]
		var through: Array[int] = [0]
		var before: Array[Vector3] = [feet]
		await _run_for(8.0, func() -> void:
				var now: Vector3 = resident.figure.global_position
				lowest[0] = minf(lowest[0], now.y)
				through[0] += int(not _stands_well(now))
				through[0] += int(now != before[0] and not _hit(before[0] + Vector3.UP * 0.8, now + Vector3.UP * 0.8).is_empty())
				before[0] = now)
		assert_eq(resident.mood, Resident.Mood.HUSHED, place[0])
		assert_almost_eq(lowest[0], feet.y, 0.01, "%s: stays at the height" % place[0])
		assert_eq(through[0], 0, "%s: steps without ground or through something" % place[0])
		_director.free()
		_player.free()


func test_whoever_cannot_step_back_stands_with_raised_hands_and_nobody_is_pushed() -> void:
	# In the corner between the rails of a tier, with others around.
	var corner: Vector3 = Vector3(-1.95, 8.8, 20.6)
	var others: Array[Vector3] = [Vector3(-1.95, 8.8, 19.8), Vector3(-2.7, 8.8, 20.6), Vector3(-2.8, 8.8, 19.8)]
	var resident: Resident = _face_weapon(corner, Vector3(-3.6, 8.8, 17.6), others)
	var nearest: Array[float] = [INF]
	await _run_for(6.0, func() -> void:
			var people: Array[Resident] = _director.get_residents().slice(0, 4)
			for one: int in 4:
				for other: int in range(one + 1, 4):
					nearest[0] = minf(nearest[0], people[one].figure.global_position.distance_to(people[other].figure.global_position)))
	assert_eq(resident.mood, Resident.Mood.HUSHED)
	assert_eq(resident.figure.global_position, corner, "there is no way back")
	assert_gt(nearest[0], 0.45, "nobody steps into somebody")


# --- The bell --------------------------------------------------------------------------------


func test_people_at_a_rail_lean_over_it_and_others_only_turn() -> void:
	var schedule: SmallSchedule = SmallSchedule.new()
	var places: Dictionary[Vector3, StringName] = {
		Vector3(2.0, 5.6, 4.0): &"look", Vector3(-1.95, 2.4, -6.0): &"look", Vector3(3.4, QUAY_Y, 2.0): &"look",
		Vector3(0.0, 5.6, 10.7): &"look", Vector3(0.0, QUAY_Y, 20.9): &"look",
		Vector3(3.3, 5.6, -4.0): &"idle", Vector3(-6.0, QUAY_Y, 2.0): &"idle"}
	for index: int in places.size():
		schedule.pin(index, places.keys()[index], 2.0)
	_add_director(schedule)
	QuestState.ring_bell()
	await _run_for(REACTS_WITHIN_S)
	for index: int in places.size():
		var resident: Resident = _director.get_residents()[index]
		assert_eq(resident.clip, places.values()[index], "at %.1v" % places.keys()[index])
		# From there the canal lies ahead, a metre beyond the rail at most.
		if resident.clip == &"look":
			var ahead: Vector3 = resident.figure.global_position - resident.figure.global_basis.z.normalized() * 1.1
			assert_true(_hit(ahead + Vector3.UP * 0.3, Vector3(ahead.x, QUAY_Y - 0.2, ahead.z)).is_empty(),
					"water below the rail at %.1v" % places.keys()[index])
	await _run_for(BALANCE.bell_mask_s)
	assert_true(_director.get_residents().all(func(resident: Resident) -> bool: return resident.mood == Resident.Mood.ROUTINE))
	assert_lt(_off_by(_director.get_residents()[0], Vector3.FORWARD.rotated(Vector3.UP, 2.0)), 0.1, "back to work")


func test_a_rumour_goes_on_after_the_bell() -> void:
	_add_director(SmallSchedule.new())
	var teller: Resident = _director.get_residents()[0]
	teller.is_speaking = true
	QuestState.ring_bell()
	await _run_for(1.0)
	assert_eq(teller.mood, Resident.Mood.WATCHING)
	assert_true(teller.is_speaking, "nobody breaks it off")
	await _run_for(BALANCE.bell_mask_s + 1.0)
	assert_eq(teller.clip, &"talk")


# --- What goes before what -------------------------------------------------------------------


func test_water_goes_before_the_weapon_and_the_weapon_before_the_bell() -> void:
	var resident: Resident = _face_weapon(Vector3(3.9, QUAY_Y, -1.0), Vector3(3.9, QUAY_Y, 1.0))
	_player.holds_weapon = false
	QuestState.ring_bell()
	await _run_for(0.5)
	assert_eq(resident.mood, Resident.Mood.WATCHING)
	_player.holds_weapon = true
	await _run_for(0.5)
	assert_eq(resident.mood, Resident.Mood.HUSHED)
	QuestState.ring_bell()
	await _run_for(0.5)
	assert_eq(resident.mood, Resident.Mood.HUSHED, "the bell does not change that")
	WaterSystem.request_state(SURGE)
	await _run_for(0.5)
	assert_eq(resident.mood, Resident.Mood.FLEEING)
	QuestState.ring_bell()
	await _run_for(2.0)
	assert_eq(resident.mood, Resident.Mood.FLEEING)
	assert_gt(resident.figure.global_position.y, QUAY_Y + 0.1, "on the way up")


# --- The water -------------------------------------------------------------------------------


func test_the_bed_is_used_only_while_it_is_dry() -> void:
	_add_director(SmallSchedule.new())
	_director.set_time_s(5.0)
	var on_bed: Callable = func() -> int:
			return _director.get_residents().filter(func(resident: Resident) -> bool:
					return resident.figure.global_position.y < 0.0).size()
	WaterSystem.request_state(DROUGHT)
	await _run_for(BALANCE.water_transition_s - 0.2, func() -> void: _wet_steps += on_bed.call())
	assert_eq(_wet_steps, 0, "nobody goes down while the water falls")
	await _run_for(15.0)
	assert_gt(on_bed.call(), 0, "then they work on the bed")
	WaterSystem.request_state(WORKING)
	var deepest: Array[float] = [0.0]
	await _run_for(BALANCE.water_transition_s, func() -> void:
			for resident: Resident in _director.get_residents():
				deepest[0] = maxf(deepest[0], WaterSystem.get_height() - resident.figure.global_position.y))
	assert_eq(on_bed.call(), 0, "and leave when it comes back")
	assert_lt(deepest[0], 0.2, "metres of water at anybody's feet")


func test_after_a_failure_nobody_stands_in_the_water() -> void:
	_add_director(SmallSchedule.new())
	WaterSystem.set_state_immediately(SURGE)
	QuestState.set_checkpoint(5, Transform3D.IDENTITY)
	WaterSystem.set_state_immediately(DROUGHT)
	_director.set_time_s(5.0)
	assert_true(_director.get_residents().any(func(resident: Resident) -> bool: return resident.figure.global_position.y < 0.0))
	QuestState.report_failure(&"hits")
	for resident: Resident in _director.get_residents():
		assert_gt(resident.figure.global_position.y, WaterSystem.get_height(), "resident %d" % resident.index)
		assert_eq(resident.mood, Resident.Mood.ROUTINE)
	QuestState.start_level(Transform3D.IDENTITY)


## The tier takes the people on it along, also when the water is there at once.
func test_whoever_stands_on_the_lowest_tier_rises_with_it() -> void:
	var schedule: SmallSchedule = SmallSchedule.new()
	schedule.pin(0, Vector3(2.6, 2.4, 4.0))
	schedule.pinned[0].tier = 1
	_add_director(schedule)
	var resident: Resident = _director.get_residents()[0]
	WaterSystem.set_state_immediately(SURGE)
	await _run_for(0.2)
	assert_almost_eq(resident.figure.global_position.y, 2.4 + BALANCE.lowest_tier_lift_m, 0.001)
	WaterSystem.set_state_immediately(WORKING)
	await _run_for(0.2)
	assert_almost_eq(resident.figure.global_position.y, 2.4, 0.001)


# --- Who they are ----------------------------------------------------------------------------


func test_every_voice_belongs_to_at_least_four_residents() -> void:
	_add_crowd()
	var voices: Dictionary[StringName, int] = {}
	for resident: Resident in _director.get_residents():
		voices[resident.voice] = voices.get(resident.voice, 0) + 1
	assert_eq(voices.size(), 4)
	for voice: StringName in [&"resident_1", &"resident_2", &"resident_3", &"resident_4"]:
		assert_gte(voices.get(voice, 0), 4, voice)


func test_heights_and_looks_vary() -> void:
	_add_crowd()
	var looks: Dictionary[Mesh, bool] = {}
	for resident: Resident in _director.get_residents():
		var body: MeshInstance3D = resident.figure.get_child(0)
		assert_between(body.mesh.get_aabb().size.y * resident.figure.scale.y, 1.45, 1.95, resident.figure.name)
		looks[body.mesh] = true
	assert_gte(looks.size(), 3, "variants of build and clothing")


func test_the_rag_is_sold_while_its_seller_is_awake_and_at_a_place() -> void:
	_add_director(SmallSchedule.new())
	# The fifth resident works from 0 s, eats from 120 s and sleeps from 360 s.
	var seller: Resident = _director.get_residents()[4]
	assert_eq(seller.voice, &"resident_2", "the voice of the seller's lines")
	var found: Array[Node] = seller.figure.get_children().filter(func(child: Node) -> bool: return child is RagOffer)
	assert_eq(found.size(), 1, "the offer is at the seller's feet")
	var offer: RagOffer = found[0]
	_director.set_time_s(5.0)
	await _run_for(0.1)
	assert_true(offer.is_open, "at work")
	_add_player(seller.figure.global_position + Vector3(1.5, 0.0, 1.5), true)
	await _run_for(0.5)
	assert_false(offer.is_open, "hushed")
	_player.holds_weapon = false
	_director.set_time_s(130.0)
	await _run_for(0.1)
	assert_true(offer.is_open, "at a meal")
	_director.set_time_s(370.0)
	await _run_for(0.1)
	assert_false(offer.is_open, "asleep")


# --- What it costs ---------------------------------------------------------------------------


func test_detail_follows_the_active_camera() -> void:
	_add_director(SmallSchedule.new())
	var camera: Camera3D = add_child_autofree(Camera3D.new())
	camera.make_current()
	for z: float in [18.0, -18.0]:
		camera.global_position = Vector3(0.0, 6.0, z)
		await wait_process_frames(3)
		var near: int = 0
		for resident: Resident in _director.get_residents():
			var distance: float = resident.figure.global_position.distance_to(camera.global_position)
			if resident.is_hidden:
				continue
			if distance < 19.0:
				assert_eq(resident.figure.detail, Figure.Detail.NEAR, "%.1f m" % distance)
				near += 1
			elif distance > 21.0:
				assert_eq(resident.figure.detail, Figure.Detail.SILHOUETTE, "%.1f m" % distance)
		assert_between(near, 1, 29)


func test_only_people_within_4_5_m_cast_a_shadow() -> void:
	_add_director(SmallSchedule.new())
	var figure: Figure = _director.get_residents()[4].figure
	for step: Array in [[3.0, 1], [4.4, 1], [4.6, 0], [4.3, 0], [3.9, 1], [19.0, 0], [25.0, 0], [3.0, 1]]:
		var distance: float = step[0]
		figure.look_from(figure.global_position + Vector3(0.6, 0.0, 0.8) * distance)
		var shadows: int = 0
		for body: MeshInstance3D in figure.find_children("*", "MeshInstance3D", true, false):
			shadows += int(body.visible and body.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF)
		assert_eq(shadows, int(step[1]), "%.1f m" % distance)


func test_detail_does_not_flicker_at_the_border() -> void:
	_add_director(SmallSchedule.new())
	var figure: Figure = _director.get_residents()[4].figure
	figure.look_from(figure.global_position)
	var changes: int = 0
	var shown: Figure.Detail = figure.detail
	for step: int in 100:
		figure.look_from(figure.global_position + Vector3.BACK * (20.1 if step % 2 == 0 else 19.9))
		changes += int(figure.detail != shown)
		shown = figure.detail
	assert_eq(changes, 1)


func test_monitor_reports_time_and_goes_away_with_the_crowd() -> void:
	_add_director(SmallSchedule.new())
	assert_true(Performance.has_custom_monitor(CrowdDirector.MONITOR))
	await wait_process_frames(3)
	assert_gt(int(Performance.get_custom_monitor(CrowdDirector.MONITOR)), 0)
	remove_child(_director)
	assert_false(Performance.has_custom_monitor(CrowdDirector.MONITOR))
	add_child(_director)
	assert_true(Performance.has_custom_monitor(CrowdDirector.MONITOR), "back in the tree")
	assert_eq(_director.get_residents().size(), 30, "nobody is added twice")


class SlowRumours extends Rumours:
	func advance(_delta: float) -> void:
		OS.delay_usec(3000)


func test_the_monitor_counts_the_rumours() -> void:
	_add_director(SmallSchedule.new())
	_director.set_physics_process(false)
	_director.get_node("Rumours").set_physics_process(false)
	# Only while the crowd draws: this takes much less than one step of the slow rumours.
	var before: int = _director.get_used_usec()
	await wait_process_frames(1)
	assert_lt(_director.get_used_usec() - before, 3000, "without the rumours")
	var slow: SlowRumours = SlowRumours.new()
	_director.add_child(slow)
	before = _director.get_used_usec()
	slow._physics_process(1.0 / 60.0)
	assert_gte(_director.get_used_usec() - before, 3000, "with them")


func test_nothing_stays_in_memory_after_the_crowd() -> void:
	_add_crowd()
	await _run_for(5.0)
	var resident: WeakRef = weakref(_director.get_residents()[0])
	var walker: WeakRef = weakref(_director.get_residents()[0].walker)
	_director.free()
	assert_null(resident.get_ref())
	assert_null(walker.get_ref())


# --- Buying from the seller ------------------------------------------------------------------


# --- The player among them -------------------------------------------------------------------


## She passes people at some distance. Wherever everybody stands at a moment of the cycle, she can
## go from there to any other part of the same floor.
func test_people_at_their_places_cut_her_off_from_nothing() -> void:
	var schedule: CrowdSchedule = CrowdSchedule.new()
	var passes_m: float = (BALANCE.body_radius_m + autofree(Target.new()).radius_m) * Player.SQUEEZED_SHARE
	for state: WaterSystem.State in [DROUGHT, WORKING, SURGE]:
		for part: int in 12:
			var time_s: float = BALANCE.crowd_cycle_s * part / 12.0
			for level: CrowdWays.Floor in [CrowdWays.Floor.BED, CrowdWays.Floor.QUAY, CrowdWays.Floor.TIER_1, CrowdWays.Floor.TIER_2, CrowdWays.Floor.TIER_3]:
				if CrowdWays.shared().is_dry_in(level, state):
					assert_lt(_cut_off_m2(schedule, time_s, state, level, passes_m), 0.2, "m2 of floor %d in state %d at %d s" % [level, state, time_s])
	assert_gt(_cut_off_m2(schedule, 240.0, DROUGHT, CrowdWays.Floor.BED, 1.2), 10.0, "somebody much wider could not pass on the bed")


## The free ground of a floor that is not connected with most of it, with the people in place.
func _cut_off_m2(schedule: CrowdSchedule, time_s: float, state: WaterSystem.State, level: CrowdWays.Floor, passes_m: float) -> float:
	var ways: CrowdWays = CrowdWays.shared()
	var free: PackedByteArray = ways.levels[level].map.duplicate()
	var reach: int = ceili(passes_m * CrowdWays.CELLS_PER_M)
	for index: int in 30:
		var place: CrowdSchedule.Place = schedule.place_at(index, time_s, state)
		if place.activity == Resident.Activity.SLEEP or ways.floor_of(place.position) != level:
			continue
		var at: Vector2 = Vector2(place.position.x + CrowdWays.HALF_X_M, place.position.z + CrowdWays.HALF_Z_M) * CrowdWays.CELLS_PER_M
		for z: int in range(maxi(int(at.y) - reach, 0), mini(int(at.y) + reach + 1, CrowdWays.ROWS)):
			for x: int in range(maxi(int(at.x) - reach, 0), mini(int(at.x) + reach + 1, CrowdWays.COLUMNS)):
				if Vector2(x + 0.5, z + 0.5).distance_to(at) < passes_m * CrowdWays.CELLS_PER_M:
					free[z * CrowdWays.COLUMNS + x] = CrowdWays.TAKEN
	var all: int = free.size() - free.count(CrowdWays.TAKEN)
	var most: int = 0
	var seen: int = 0
	for start: int in free.size():
		if free[start] == CrowdWays.TAKEN:
			continue
		# Everything that is connected with this square, which is then done with.
		var part: PackedInt32Array = [start]
		free[start] = CrowdWays.TAKEN
		var next: int = 0
		while next < part.size():
			var square: int = part[next]
			next += 1
			for beside: int in [square - 1, square + 1, square - CrowdWays.COLUMNS, square + CrowdWays.COLUMNS]:
				if beside >= 0 and beside < free.size() and free[beside] != CrowdWays.TAKEN:
					free[beside] = CrowdWays.TAKEN
					part.append(beside)
		most = maxi(most, part.size())
		seen += part.size()
		if seen == all:
			break
	return (all - most) / (CrowdWays.CELLS_PER_M * CrowdWays.CELLS_PER_M)


## The bodies of the residents, with the real player and real keys.
class TestBodies extends PlayerTest:
	const DAILY: Vector3 = Vector3(2.2, 8.8, 3.0)

	var _director: CrowdDirector
	var _schedule: SmallSchedule

	func before_each() -> void:
		add_child_autofree(HALL.instantiate())
		await ticks(3)
		_schedule = SmallSchedule.new()
		_schedule.pin(0, DAILY)
		for index: int in range(1, 30):
			_schedule.pin(index, Vector3(-2.2, 5.6, -20.0 + 1.3 * index))
		_director = DIRECTOR.instantiate()
		_director.schedule = _schedule
		_director.make_walker = func() -> ResidentWalker: return StraightWalker.new()
		_director.find_shelters = SmallSchedule.small_shelters
		add_child_autofree(_director)
		await ticks(2)

	## Walks from 1.5 m before the first resident straight at that person. Returns how near she came,
	## and in y how far she got.
	func _walk_at(resident: Resident, aside_m: float) -> Vector2:
		var nearest: float = INF
		await start_at(resident.figure.global_position + Vector3(aside_m, 0.0, 1.5))
		var from: Vector3 = feet()
		press(KEY_W)
		for tick: int in 120:
			await ticks(1)
			var way: Vector3 = feet() - resident.figure.global_position
			nearest = minf(nearest, Vector2(way.x, way.z).length())
		release(KEY_W)
		var gone: float = from.z - feet().z
		player.free()
		return Vector2(nearest, gone)

	func test_she_walks_through_nobody_and_past_everybody() -> void:
		var resident: Resident = _director.get_residents()[0]
		assert_true(resident.body.is_active)
		var straight: Vector2 = await _walk_at(resident, 0.0)
		assert_gt(straight.x, 0.35, "metres between the two, straight on")
		var beside: Vector2 = await _walk_at(resident, 0.2)
		assert_gt(beside.x, 0.35, "metres between the two, a little beside")
		assert_gt(beside.y, 2.5, "and she gets past")

	func test_in_an_alarm_she_walks_through_them() -> void:
		var resident: Resident = _director.get_residents()[0]
		WaterSystem.request_state(WaterSystem.State.SURGE)
		await ticks(2)
		for each: Resident in _director.get_residents():
			assert_false(each.body.is_active, "resident %d" % each.index)
		# This one stays, so that she can walk there.
		resident.mood = Resident.Mood.FLEEING
		resident.wait_s = 60.0
		var straight: Vector2 = await _walk_at(resident, 0.0)
		assert_lt(straight.x, 0.1, "she comes through")
		assert_gt(straight.y, 2.5)

	## As with the named characters: a harpoon ends there, and nothing else comes of it.
	func test_a_harpoon_and_a_blow_hurt_nobody() -> void:
		var resident: Resident = _director.get_residents()[0]
		var space: PhysicsDirectSpaceState3D = resident.body.get_world_3d().direct_space_state
		var eyes: Vector3 = DAILY + Vector3(0.0, 1.6, 1.4)
		assert_eq(WeaponProbe.find_on_way(space, eyes, eyes + Vector3.FORWARD * 3.0), resident.body, "in the way of a harpoon")
		assert_eq(WeaponProbe.find_near(space, eyes, Vector3.FORWARD, BALANCE.wrench_reach_m, BALANCE.wrench_side_m), resident.body)
		assert_eq(resident.body.was_hit.get_connections(), [], "nobody listens")
		resident.body.hit(eyes)
		await ticks(30)
		assert_eq(resident.mood, Resident.Mood.ROUTINE)
		assert_true(resident.is_there and resident.body.is_active and resident.figure.visible)
		assert_eq(get_tree().get_nodes_in_group(&"enemies"), [], "and nobody is an enemy")


## The rag at the stall of the hall, with the real offer, the real player and real keys.
class TestPurchase extends PlayerTest:
	const EYES_M: float = 1.6
	## The heights of the seller at which the player looks: the hands, the chest, the face.
	const LOOKS_AT_M: Array[float] = [0.9, 1.2, 1.5]

	var _director: CrowdDirector
	var _hall: Node3D

	func before_each() -> void:
		_hall = add_child_autofree(HALL.instantiate())
		await ticks(3)
		_director = DIRECTOR.instantiate()
		add_child_autofree(_director)

	func test_the_rag_is_bought_over_the_counter() -> void:
		var seller: Resident = await _find_seller_at_work()
		if seller == null:
			fail_test("nobody sells the rag at work")
			return
		var customer: Vector3 = _place_before(seller)
		assert_true(customer.is_finite(), "room for a customer before the seller")
		if not customer.is_finite():
			return
		await start_at(customer)
		var purse: PlayerPurse = player.get_node("Purse")
		purse.pay(purse.get_matches())
		var label: Label = player.get_node("Screen/Reach")
		for number: int in LOOKS_AT_M.size():
			purse.add_matches(BALANCE.rag_price_matches)
			await _look_at(seller, LOOKS_AT_M[number])
			assert_true(label.visible and label.text.begins_with("E – "), "the offer is seen at %.1f m" % LOOKS_AT_M[number])
			await tap(KEY_E)
			assert_eq([purse.get_rags(), purse.get_matches()], [number + 1, 0], "bought at %.1f m" % LOOKS_AT_M[number])

	## The slopes to the canal bed are too narrow for two, and residents turn round for nobody.
	func test_she_gets_past_somebody_on_the_slope_to_the_canal_bed() -> void:
		WaterSystem.set_state_immediately(WaterSystem.State.DROUGHT)
		_director.set_time_s(178.0)
		var found: Array[ResidentWalker] = []
		var is_found: Callable = func() -> bool:
			for resident: Resident in _director.get_residents():
				var at: Vector3 = resident.walker.position
				if absf(at.y + 0.55) < 0.2 and at.distance_to(_on_slope(Vector2(at.x, at.z))) < 0.2:
					found.append(resident.walker)
					return true
			return false
		assert_true(await until(is_found, 120.0), "somebody goes to the canal bed")
		if found.is_empty():
			return
		# On a slope they look where they go.
		var toward: Vector2 = Vector2(sin(found[0].heading), cos(found[0].heading))
		var from: Vector3 = _on_slope(Vector2(found[0].position.x, found[0].position.z) - toward * 1.1)
		await start_at(from, atan2(-toward.x, -toward.y))
		press(KEY_W)
		await ticks(120)
		release(KEY_W)
		var gone: Vector3 = feet() - from
		assert_gt(Vector2(gone.x, gone.z).dot(toward), 2.0, "metres that she has gone, through the other one")

	## The place on one of the slopes that is nearest to this one.
	func _on_slope(place: Vector2) -> Vector3:
		var ways: CrowdWays = CrowdWays.shared()
		var nearest: Vector3 = Vector3.INF
		for link: CrowdWays.Link in ways.links:
			if link.kind != CrowdWays.Kind.RAMP:
				continue
			for step: int in 101:
				var point: Vector3 = ways.point_on(link, link.length * step / 100.0)
				if Vector2(point.x, point.z).distance_to(place) < Vector2(nearest.x, nearest.z).distance_to(place):
					nearest = point
		return nearest

	func test_the_seller_is_at_the_stall_when_the_level_begins() -> void:
		var seller: Resident = _director.get_residents()[_director.schedule.seller_of(CrowdDirector.RAG)]
		var away: Array[int] = [0]
		for part: int in 120:
			await ticks(60)
			away[0] += int(not _offer_of(seller).is_open or seller.figure.global_position.distance_to(Vector3(6.0, 0.3, 16.5)) > 2.0)
		assert_eq(away[0], 0, "seconds of the first two minutes in which nothing is sold at the stall")

	func test_the_rag_is_bought_from_the_seller_at_a_meal() -> void:
		var seller: Resident = _director.get_residents()[_director.schedule.seller_of(CrowdDirector.RAG)]
		_director.set_time_s(185.0)
		await ticks(3)
		assert_eq(seller.activity, Resident.Activity.EAT)
		await start_at(_place_before(seller))
		await _look_at(seller, 1.2)
		var purse: PlayerPurse = player.get_node("Purse")
		purse.add_matches(BALANCE.rag_price_matches)
		await tap(KEY_E)
		assert_eq(purse.get_rags(), 1)

	func test_the_seller_speaks_to_her_and_falls_silent_before_a_weapon() -> void:
		var seller: Resident = await _find_seller_at_work()
		var offer: RagOffer = _offer_of(seller)
		await start_at(_place_before(seller) + Vector3(0.0, 0.0, 0.5))
		await _look_at(seller, 1.2)
		var usual: StringName = seller.figure.get_clip()
		(player.get_node("Purse") as PlayerPurse).add_matches(BALANCE.rag_price_matches)
		await tap(KEY_E)
		assert_true(await until(offer.is_speaking, 2.0), "one of the lines of the seller sounds")
		await ticks(60)
		assert_true(offer.is_speaking(), "still speaks")
		var way: Vector3 = feet() - seller.figure.global_position
		assert_lt(absf(angle_difference(seller.figure.rotation.y, atan2(-way.x, -way.z))), 0.4, "looks at her")
		assert_eq(seller.figure.get_clip(), &"talk")
		assert_true(offer.is_open, "more can be bought meanwhile")
		assert_true(await until(func() -> bool: return not offer.is_speaking(), 20.0))
		await ticks(90)
		assert_eq(seller.figure.get_clip(), usual, "goes on with the work")
		await tap(KEY_E)
		assert_true(await until(offer.is_speaking, 2.0), "speaks again, for she has no matches")
		await click()
		assert_true(await until(func() -> bool: return seller.mood == Resident.Mood.HUSHED, 2.0), "sees the weapon")
		await ticks(2)
		assert_false(offer.is_speaking(), "says no more")
		assert_false(VoicePlayer.is_talking())
		await ticks(30)
		assert_ne(seller.figure.get_clip(), &"talk")

	func _offer_of(seller: Resident) -> RagOffer:
		return seller.figure.get_children().filter(func(child: Node) -> bool: return child is RagOffer)[0]

	func _look_at(seller: Resident, height_m: float) -> void:
		var way: Vector3 = seller.figure.global_position + Vector3.UP * (height_m - EYES_M) - feet()
		player.turn_to(atan2(-way.x, -way.z), atan2(way.y, Vector2(way.x, way.z).length()))
		await ticks(3)

	## Goes through the cycle to a moment at which the offer is open.
	func _find_seller_at_work() -> Resident:
		for time_s: int in range(0, int(BALANCE.crowd_cycle_s), 10):
			_director.set_time_s(time_s)
			await ticks(1)
			for resident: Resident in _director.get_residents():
				for child: Node in resident.figure.get_children():
					if child is RagOffer and (child as RagOffer).is_open:
						return resident
		return null

	## The nearest place in front of the seller where the player has room, or INF.
	func _place_before(seller: Resident) -> Vector3:
		var room: CrowdRoom = CrowdRoom.new(_hall.get_world_3d().direct_space_state)
		var from: Vector3 = seller.figure.global_position
		var ahead: Vector3 = Vector3.FORWARD.rotated(Vector3.UP, seller.figure.rotation.y)
		# A counter is between them, and the player reaches the box around the seller, not only the middle.
		for step: int in range(6, 24):
			var place: Vector3 = from + ahead * step * 0.1
			if room.has_room(from, place):
				return place
		return Vector3.INF
