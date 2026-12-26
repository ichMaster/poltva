extends GutTest
## The residents of the level over longer times: a whole cycle in a drought and in a surge with
## the named characters among them, two surges one after the other, and what can be seen of them
## meanwhile. The schedule, the ways and the hall are the real ones. test_crowd_director.gd looks
## at the working level and at single reactions.

const DIRECTOR: PackedScene = preload("res://actors/crowd/crowd_director.tscn")
const HALL: PackedScene = preload("res://level/zones/zone_3_hall.tscn")
const CHARACTERS: PackedScene = preload("res://actors/characters/characters.tscn")
const BALANCE: Balance = preload("res://data/balance.tres")
const DROUGHT: WaterSystem.State = WaterSystem.State.DROUGHT
const WORKING: WaterSystem.State = WaterSystem.State.WORKING
const SURGE: WaterSystem.State = WaterSystem.State.SURGE
const RESIDENTS: int = 30
const TICK_S: float = 1.0 / 60.0
const SOLID: int = 1 | 2
## Everybody does each of the four activities for at least so long in a cycle.
const SHORTEST_S: float = 5.0
## Whoever is said to be at a place is not farther from it.
const AT_PLACE_M: float = 0.35
## Higher than the quays and lower than the lowest tier.
const BELOW_Y: float = 2.0
## So many people are below at the busy moments, or more.
const MANY: int = 6

var _clock: WalkClock = WalkClock.new()
var _hall: Node3D
var _director: CrowdDirector


func before_each() -> void:
	_clock.speed_up()
	WaterSystem.set_state_immediately(WORKING)
	_hall = add_child_autofree(HALL.instantiate())
	# The solids can be asked for only after a step.
	await _run_for(0.1)


func after_each() -> void:
	_clock.restore()
	VoicePlayer.break_off_rumour()
	WaterSystem.set_state_immediately(WORKING)


# --- Helpers ---------------------------------------------------------------------------------


func _add_crowd() -> void:
	_director = DIRECTOR.instantiate()
	add_child_autofree(_director)


## The player as others see her: a Target with eyes.
func _add_player(feet: Vector3) -> Target:
	var player: Target = Target.new()
	player.is_player = true
	add_child_autofree(player)
	_put(player, feet)
	return player


func _put(player: Target, feet: Vector3) -> void:
	player.global_position = feet
	player.eyes = feet + Vector3.UP * 1.6


func _run_for(seconds: float, each_step: Callable = Callable()) -> void:
	for step: int in roundi(seconds / TICK_S):
		await get_tree().physics_frame
		if each_step.is_valid():
			each_step.call()


## Runs until the condition holds. False if that takes longer than the given time.
func _run_until(condition: Callable, seconds: float) -> bool:
	for step: int in roundi(seconds / TICK_S):
		if condition.call():
			return true
		await get_tree().physics_frame
	return condition.call()


func _count_below() -> int:
	return _director.get_residents().filter(func(resident: Resident) -> bool:
			return not resident.is_hidden and resident.figure.global_position.y < BELOW_Y).size()


## The moment of the cycle when most people are below.
func _find_fullest_moment() -> float:
	var schedule: CrowdSchedule = CrowdSchedule.new()
	var most: int = 0
	var moment: float = 0.0
	for part: int in 48:
		var time_s: float = BALANCE.crowd_cycle_s * part / 48.0
		var below: int = 0
		for index: int in RESIDENTS:
			below += int(schedule.place_at(index, time_s, WORKING).tier == 0)
		if below > most:
			most = below
			moment = time_s
	return moment


## Ground under the feet, dry, and a free view to somebody's eyes.
func _sees_from(feet: Vector3, other: Vector3) -> bool:
	return feet.y > WaterSystem.get_height() \
			and not _hit(feet + Vector3.UP * 0.4, feet + Vector3.DOWN * 0.15).is_empty() \
			and _hit(feet + Vector3.UP * 1.6, other + Vector3.UP * 1.55).is_empty()


func _hit(from: Vector3, to: Vector3) -> Dictionary:
	return _hall.get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, SOLID))


# --- A whole cycle ---------------------------------------------------------------------------


## Criterion 3.1 in the two states that test_crowd_director.gd leaves out. At their places the
## residents have to find room beside Hnat, Yurchyk and Sych. The rag is sold only where its seller
## lives through the day, and not on the way there.
func test_everybody_does_all_four_in_a_cycle_of(state: WaterSystem.State = use_parameters([DROUGHT, SURGE])) -> void:
	WaterSystem.set_state_immediately(state)
	add_child_autofree(CHARACTERS.instantiate())
	_add_crowd()
	var residents: Array[Resident] = _director.get_residents()
	var seller: Resident = residents[CrowdSchedule.new().seller_of(&"rag")]
	var offers: Array[Node] = seller.figure.find_children("*", "RagOffer", true, false)
	assert_eq(offers.size(), 1)
	var offer: RagOffer = offers[0]
	var spent: Array[Dictionary] = []
	for resident: Resident in residents:
		spent.append({})
	var steps: Dictionary[String, int] = {"wet": 0, "not at the place": 0, "sells": 0, "is on the way": 0, "sells elsewhere": 0}
	await _run_for(BALANCE.crowd_cycle_s, func() -> void:
			for resident: Resident in residents:
				var feet: Vector3 = resident.figure.global_position
				steps["wet"] += int(not resident.is_hidden and feet.y < WaterSystem.get_height())
				if resident.is_there and resident.mood == Resident.Mood.ROUTINE:
					spent[resident.index][resident.activity] = spent[resident.index].get(resident.activity, 0.0) + TICK_S
					steps["not at the place"] += int(resident.behind_curtain == 0.0 and feet.distance_to(resident.place.position) > AT_PLACE_M)
			var is_on_the_way: bool = seller.figure.global_position.distance_to(seller.place.position) > AT_PLACE_M and not seller.is_hidden
			steps["sells"] += int(offer.is_open)
			steps["is on the way"] += int(is_on_the_way)
			steps["sells elsewhere"] += int(offer.is_open and (is_on_the_way or seller.is_hidden)))
	assert_eq(spent.size(), RESIDENTS)
	var shortest: Dictionary[Resident.Activity, float] = {}
	for index: int in spent.size():
		for activity: Resident.Activity in Resident.Activity.values():
			var seconds: float = spent[index].get(activity, 0.0)
			shortest[activity] = minf(shortest.get(activity, INF), seconds)
			assert_gt(seconds, SHORTEST_S, "resident %d, %s" % [index, Resident.Activity.keys()[activity]])
	gut.p("shortest time of anybody at work, meal, trade, sleep: %s s; steps: %s" % [shortest.values(), steps])
	assert_eq(steps["wet"], 0, "steps with somebody under water")
	assert_eq(steps["not at the place"], 0, "steps with somebody away from the place where they are said to be")
	assert_gt(steps["sells"], 0)
	assert_gt(steps["is on the way"], 0)
	assert_eq(steps["sells elsewhere"], 0, "steps in which the rag is sold on the way or in the home")


# --- Surges ----------------------------------------------------------------------------------


## After a surge the life of the working level comes back, and the next surge is an alarm like
## the first: everybody gets out, and somebody helps.
func test_a_second_surge_is_like_the_first() -> void:
	_add_crowd()
	var fullest_s: float = _find_fullest_moment()
	for title: String in ["first surge", "second surge"]:
		_director.set_time_s(fullest_s)
		await _run_for(0.2)
		assert_gte(_count_below(), MANY, "%s: people are below" % title)
		WaterSystem.request_state(SURGE)
		var most: Array[int] = [0]
		await _run_for(BALANCE.water_transition_s + 0.1, func() -> void:
				most[0] = maxi(most[0], _director.get_residents().filter(func(resident: Resident) -> bool:
						return resident.mood == Resident.Mood.HELPING).size()))
		assert_false(WaterSystem.is_moving())
		assert_between(most[0], 1, BALANCE.alarm_helpers, "%s: people who help" % title)
		for resident: Resident in _director.get_residents():
			assert_gt(resident.figure.global_position.y, WaterSystem.get_height(), "%s: resident %d" % [title, resident.index])
		await _run_for(10.0)
		WaterSystem.request_state(WORKING)
		await _run_for(BALANCE.water_transition_s)
		assert_true(await _run_until(func() -> bool: return _count_below() >= MANY, BALANCE.crowd_cycle_s * 0.5),
				"%s: people live on the quays again" % title)


## The debug keys and the measuring tools put the water there at once, without a failure, and
## everybody is at once where that state wants them.
func test_people_are_where_a_jump_of_the_water_wants_them() -> void:
	_add_crowd()
	_director.set_time_s(_find_fullest_moment())
	assert_gte(_count_below(), MANY)
	WaterSystem.set_state_immediately(SURGE)
	for resident: Resident in _director.get_residents():
		assert_gt(resident.figure.global_position.y, WaterSystem.get_height(), "resident %d" % resident.index)
	WaterSystem.set_state_immediately(WORKING)
	assert_gte(_count_below(), MANY)


## The water stays as it was if the checkpoint has the same state, so the crowd hears nothing from
## it. Whoever stood there with raised hands is back at their place all the same.
func test_after_a_failure_without_another_water_people_live_on() -> void:
	QuestState.start_level(Transform3D.IDENTITY)
	_add_crowd()
	var player: Target = _add_player(Vector3(0.0, 40.0, 0.0))
	assert_true(_stand_beside_somebody(player))
	player.holds_weapon = true
	await _run_for(2.0)
	var residents: Array[Resident] = _director.get_residents()
	assert_true(residents.any(func(resident: Resident) -> bool: return resident.mood == Resident.Mood.HUSHED))
	player.holds_weapon = false
	QuestState.report_failure(&"hits")
	for resident: Resident in residents:
		assert_eq(resident.mood, Resident.Mood.ROUTINE, "resident %d" % resident.index)
		if not resident.is_hidden:
			assert_lt(resident.figure.global_position.distance_to(resident.place.position), AT_PLACE_M, "resident %d" % resident.index)
	QuestState.start_level(Transform3D.IDENTITY)


func test_no_two_people_flee_to_the_same_place() -> void:
	_add_crowd()
	_director.set_time_s(_find_fullest_moment())
	await _run_for(0.2)
	WaterSystem.request_state(SURGE)
	# Lambdas share only what is in an array.
	var shared: Array[int] = [0]
	await _run_for(BALANCE.water_transition_s - 0.2, func() -> void:
			var taken: Dictionary[int, bool] = {}
			for resident: Resident in _director.get_residents():
				if resident.mood >= Resident.Mood.FLEEING and resident.shelter >= 0:
					shared[0] += int(taken.has(resident.shelter))
					taken[resident.shelter] = true)
	assert_eq(shared[0], 0, "steps with two people on the way to one place")
	var residents: Array[Resident] = _director.get_residents()
	for one: int in RESIDENTS:
		for other: int in one:
			if not residents[one].is_hidden and not residents[other].is_hidden:
				assert_gt(residents[one].figure.global_position.distance_to(residents[other].figure.global_position), 0.35,
						"residents %d and %d" % [one, other])


## Whoever is on a stair or ladder is seen to climb, in an alarm most of all.
func test_whoever_climbs_is_seen_climbing() -> void:
	_add_crowd()
	_director.set_time_s(_find_fullest_moment())
	await _run_for(0.2)
	WaterSystem.request_state(SURGE)
	var climbs_for: PackedInt32Array = []
	climbs_for.resize(RESIDENTS)
	var steps: Array[int] = [0, 0]
	await _run_for(BALANCE.water_transition_s, func() -> void:
			for resident: Resident in _director.get_residents():
				climbs_for[resident.index] = climbs_for[resident.index] + 1 if resident.is_climbing() else 0
				# A silhouette changes its pose once in three steps.
				if climbs_for[resident.index] > 3:
					steps[0] += 1
					steps[1] += int(resident.figure.get_clip() != &"climb"))
	assert_gt(steps[0], 100, "steps with somebody on a ladder")
	assert_eq(steps[1], 0, "steps in which that looks like something else")


# --- What is seen and heard on other days ----------------------------------------------------


## Nobody sees the weapon through the curtain, though she stands right before it.
func test_nobody_comes_out_of_the_home_because_of_a_weapon() -> void:
	_add_crowd()
	var player: Target = _add_player(Vector3(0.0, 40.0, 0.0))
	for resident: Resident in _director.get_residents():
		for part: int in 16:
			_director.set_time_s(BALANCE.crowd_cycle_s * part / 16.0)
			if resident.is_hidden:
				break
		assert_true(resident.is_hidden, "resident %d sleeps at some time" % resident.index)
		var door: Vector3 = resident.place.position
		_put(player, door + Vector3(-signf(door.x), 0.0, 0.0))
		player.holds_weapon = true
		await _run_for(0.5)
		assert_true(resident.is_hidden, "resident %d sleeps on" % resident.index)
		assert_eq(resident.mood, Resident.Mood.ROUTINE, "resident %d notices nothing" % resident.index)
		player.holds_weapon = false


## With the scene of the level, where nothing is put in the place of the crowd or of the rumours.
func test_somebody_near_the_player_tells_a_rumour() -> void:
	_add_crowd()
	var player: Target = _add_player(Vector3(0.0, 40.0, 0.0))
	assert_true(_stand_beside_somebody(player))
	assert_true(await _run_until(VoicePlayer.is_busy, BALANCE.rumour_longest_pause_s + 2.0), "somebody speaks")
	var speaking: Array[Resident] = _director.get_residents().filter(func(resident: Resident) -> bool: return resident.is_speaking)
	assert_eq(speaking.size(), 1)
	assert_lt(speaking[0].figure.global_position.distance_to(player.global_position), BALANCE.rumour_radius_m + 0.5)


## Puts her 2.5 m from somebody who is awake, with a free view. False if there is no such place.
func _stand_beside_somebody(player: Target) -> bool:
	for resident: Resident in _director.get_residents():
		if not resident.can_speak():
			continue
		var feet: Vector3 = resident.figure.global_position
		for turn: int in 12:
			var point: Vector3 = feet + Vector3.FORWARD.rotated(Vector3.UP, TAU * turn / 12.0) * 2.5
			if _sees_from(point, feet):
				_put(player, point)
				return true
	return false


## The pose of a silhouette changes less often, but it walks as fast. Two crowds with the same
## seed live the same day; one is seen from near and the other from afar.
func test_silhouettes_take_as_many_steps_as_bodies_that_are_near() -> void:
	var steps: PackedFloat32Array = []
	for detail: Figure.Detail in [Figure.Detail.NEAR, Figure.Detail.SILHOUETTE]:
		_add_crowd()
		for resident: Resident in _director.get_residents():
			resident.figure.set_detail(detail)
		steps.append(await _count_walk_cycles(90.0))
		_director.free()
	gut.p("%.1f cycles of the walk near and %.1f as silhouettes" % [steps[0], steps[1]])
	assert_gt(steps[0], 30.0)
	assert_almost_eq(steps[1] / steps[0], 1.0, 0.05)


## How many cycles of the walk all of them show together, by the frames that their shaders get.
func _count_walk_cycles(seconds: float) -> float:
	var walk: FigureModel.Clip = FigureModel.shared().clips[&"walk"]
	var before: PackedFloat32Array = []
	before.resize(RESIDENTS)
	before.fill(-1.0)
	var cycles: Array[float] = [0.0]
	await _run_for(seconds, func() -> void:
			for resident: Resident in _director.get_residents():
				var body: MeshInstance3D = resident.figure.get_child(resident.figure.detail)
				var pose: Vector4 = body.get_instance_shader_parameter(Figure.POSE)
				# While somebody walks, the second row is one of the walk.
				var frame: float = pose.y - walk.first_row
				if frame < 0.0 or frame > walk.frames or resident.is_hidden:
					before[resident.index] = -1.0
					continue
				if before[resident.index] >= 0.0:
					cycles[0] += fposmod(frame - before[resident.index], walk.frames) / walk.frames
				before[resident.index] = frame)
	return cycles[0]
