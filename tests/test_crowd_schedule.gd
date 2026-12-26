extends GutTest
## The plan of the day in data/crowd.json, held against the solid hall and the baked ways: every
## place can be stood on and reached in every state of the water for which it is given, nobody
## stands in anything or anybody, the walkways stay passable, and few enough people are below
## to get out when the water comes. The reader of the file names what is wrong in it.

const ZONE: PackedScene = preload("res://level/zones/zone_3_hall.tscn")
## The navigation follows the doors of this zone, so it must be there.
const WALKWAY: PackedScene = preload("res://level/zones/zone_7_walkway.tscn")
const NAVIGATION: PackedScene = preload("res://level/level_navigation.tscn")
const BALANCE: Balance = preload("res://data/balance.tres")

const DROUGHT: WaterSystem.State = WaterSystem.State.DROUGHT
const WORKING: WaterSystem.State = WaterSystem.State.WORKING
const SURGE: WaterSystem.State = WaterSystem.State.SURGE
const STATES: Array[WaterSystem.State] = [DROUGHT, WORKING, SURGE]
const WORK: Resident.Activity = Resident.Activity.WORK
const EAT: Resident.Activity = Resident.Activity.EAT
const TRADE: Resident.Activity = Resident.Activity.TRADE
const SLEEP: Resident.Activity = Resident.Activity.SLEEP

## Ground and moving ground.
const SOLID: int = 3
const GROUND_TOLERANCE_M: float = 0.05
## A person who works leans closer to things than one who walks. Whoever sits has the knees
## over the furniture, so only the feet need room.
const BODY_M: float = 0.18
const FEET_M: float = 0.05
const SEATS: Array[StringName] = [&"sit", &"eat"]
const SEAT_HIGH_M: float = 0.42
const SEAT_TOLERANCE_M: float = 0.08
## The moments of the cycle that are looked at.
const EVERY_S: float = 5.0

## Residents climb stairs and ladders at about this pace. A piece of a way that rises more than
## a slope does is a stair or ladder.
const CLIMB_M_S: float = 0.5
const CLIMB_RISES_M: float = 1.0
## The shortest time that somebody is at a place, after the slowest walk to it.
const SHORTEST_STAY_S: float = 10.0

## In an alarm everybody below must get up before the water is too deep to wade. More people
## than this do not come up the ladders in time.
const MOST_BELOW: int = 14
const MOST_AT_A_LADDER: int = 5
const FARTHEST_LADDER_M: float = 20.0
## Whoever leaves for the tiers is still below for so long.
const WAY_UP_S: float = 20.0

## At least 0.9 m of the way must be free.
const WIDE_BODY_M: float = 0.45
const PERSON_M: float = 0.25
## Two people are never nearer to each other than this: 0.7 m, with places rounded to centimetres.
const LEAST_APART_M: float = 0.69
## Whoever sells has a customer so near and so far from straight ahead at most.
const CUSTOMER_M: float = 2.2
const CUSTOMER_ANGLE: float = deg_to_rad(60.0)
const GRID_M: float = 0.15
## A person who works at the floor kneels, and the heel is this far behind.
const HEEL_BEHIND_M: float = 0.3

## The named characters: Hnat, Yurchyk and Sych are in the hall, and Hnat and Sych walk up to the
## middle tier.
const CHARACTERS: PackedScene = preload("res://actors/characters/characters.tscn")
const CHARACTER_ROOM_M: float = 1.5

var _broken_file: String = ScratchFiles.path_of("crowd_schedule.json")
var _level: Node3D
var _zone: Zone
var _navigation: LevelNavigation
var _space: PhysicsDirectSpaceState3D
var _schedule: CrowdSchedule


func before_all() -> void:
	_level = Node3D.new()
	add_child(_level)
	_zone = ZONE.instantiate()
	_navigation = NAVIGATION.instantiate()
	for part: Node in [_zone, WALKWAY.instantiate(), _navigation] as Array[Node]:
		_level.add_child(part)
	await wait_physics_frames(2)
	_space = _zone.get_world_3d().direct_space_state
	_schedule = CrowdSchedule.new()


func after_each() -> void:
	WaterSystem.set_state_immediately(WORKING)


func after_all() -> void:
	_level.free()
	DirAccess.remove_absolute(_broken_file)
	assert_false(FileAccess.file_exists(_broken_file), "nothing is left behind")


# --- Helpers ------------------------------------------------------------------------------


func _moments() -> Array[float]:
	var result: Array[float] = []
	for index: int in int(BALANCE.crowd_cycle_s / EVERY_S):
		# Not at the full second, where one entry ends and the next begins.
		result.append(index * EVERY_S + 0.5)
	return result


func _title(resident: int, time_s: float, water: WaterSystem.State) -> String:
	return "resident %d at %.0f s, %s: %s" % [resident, time_s, WaterSystem.State.keys()[water],
			_schedule.place_at(resident, time_s, water).id]


func _places_at(time_s: float, water: WaterSystem.State) -> Array[CrowdSchedule.Place]:
	var result: Array[CrowdSchedule.Place] = []
	for resident: int in CrowdSchedule.RESIDENTS:
		result.append(_schedule.place_at(resident, time_s, water))
	return result


func _count(time_s: float, activity: Resident.Activity) -> int:
	var result: int = 0
	for resident: int in CrowdSchedule.RESIDENTS:
		result += int(_schedule.activity_at(resident, time_s) == activity)
	return result


func _most(activity: Resident.Activity) -> int:
	return _moments().map(func(time_s: float) -> int: return _count(time_s, activity)).max()


func _least(activity: Resident.Activity) -> int:
	return _moments().map(func(time_s: float) -> int: return _count(time_s, activity)).min()


## Where somebody at a place looks, as a direction.
func _forward(place: CrowdSchedule.Place) -> Vector3:
	return Vector3.FORWARD.rotated(Vector3.UP, place.heading)


## Whether something at this distance and direction from a place is where a customer stands.
func _is_before(place: CrowdSchedule.Place, to: Vector3) -> bool:
	return to.length() < CUSTOMER_M and _forward(place).angle_to(to) < CUSTOMER_ANGLE


## Where the named characters stand at first, and every point of their ways.
func _places_of_characters() -> Dictionary[String, Vector3]:
	var result: Dictionary[String, Vector3] = {}
	var root: Node = CHARACTERS.instantiate()
	for character: Node3D in root.find_children("*", "Character", true, false) as Array[Node]:
		result[character.name] = character.position
	for point: Node3D in root.find_children("*", "Marker3D", true, false) as Array[Node]:
		result["%s/%s" % [point.get_parent().name, point.name]] = point.position
	root.free()
	return result


## The visits of a resident to places in a state of the water: the place, the beginning and how
## long it lasts. The first one is the one that begins first in the cycle.
func _visits(resident: int, water: WaterSystem.State) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	var before: CrowdSchedule.Place = _schedule.place_at(resident, -0.5, water)
	for second: int in int(BALANCE.crowd_cycle_s):
		var place: CrowdSchedule.Place = _schedule.place_at(resident, second + 0.5, water)
		if place != before:
			result.append({"place": place, "from_s": float(second)})
		before = place
	for index: int in result.size():
		var next_s: float = result[(index + 1) % result.size()]["from_s"]
		result[index]["lasts_s"] = fposmod(next_s - float(result[index]["from_s"]), BALANCE.crowd_cycle_s)
	return result


func _fits(feet: Vector3, radius: float) -> bool:
	var shape: CapsuleShape3D = CapsuleShape3D.new()
	shape.radius = radius
	shape.height = BALANCE.stand_height_m - GROUND_TOLERANCE_M
	var body: PhysicsShapeQueryParameters3D = PhysicsShapeQueryParameters3D.new()
	body.shape = shape
	body.collision_mask = SOLID
	body.transform.origin = feet + Vector3.UP * (GROUND_TOLERANCE_M + shape.height * 0.5)
	return _space.intersect_shape(body, 1).is_empty()


## The height of the first solid below a point, or INF.
func _solid_below(from: Vector3, depth: float) -> float:
	var hit: Dictionary = _space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + Vector3.DOWN * depth, SOLID))
	return INF if hit.is_empty() else (hit["position"] as Vector3).y


# --- The places ---------------------------------------------------------------------------


func test_the_file_is_right() -> void:
	assert_eq(_schedule.get_problems(), PackedStringArray())
	assert_gt(_schedule.get_places().size(), 100)


func test_places_stand_on_solid_ground_and_in_nothing() -> void:
	var looked_at: int = 0
	for water: WaterSystem.State in STATES:
		WaterSystem.set_state_immediately(water)
		await wait_physics_frames(3)
		for place: CrowdSchedule.Place in _schedule.get_places():
			if not place.is_open(water):
				continue
			var title: String = "%s, %s" % [place.id, WaterSystem.State.keys()[water]]
			assert_almost_eq(_solid_below(place.position + Vector3.UP, 2.0), place.position.y, GROUND_TOLERANCE_M, title)
			assert_true(_fits(place.position, FEET_M if place.clip in SEATS else BODY_M), title + " is in something solid")
			looked_at += 1
	assert_gt(looked_at, 300)


func test_nobody_is_under_water_or_on_the_shut_tier() -> void:
	for water: WaterSystem.State in STATES:
		for resident: int in CrowdSchedule.RESIDENTS:
			for visit: Dictionary in _visits(resident, water):
				var place: CrowdSchedule.Place = visit["place"]
				var title: String = _title(resident, float(visit["from_s"]) + 0.5, water)
				assert_gt(place.position.y, WaterSystem.level_of(water), title)
				# The lids of the lowest tier let nobody down to it.
				if water == SURGE:
					assert_gt(place.tier, 1, title)


func test_in_a_drought_some_work_on_the_bed() -> void:
	var most: int = 0
	var bed_y: float = HallLayout.section("hall")["canal_bed_y"]
	for time_s: float in _moments():
		var on_bed: int = 0
		for place: CrowdSchedule.Place in _places_at(time_s, DROUGHT):
			if is_equal_approx(place.position.y, bed_y):
				assert_eq(place.activity, WORK)
				on_bed += 1
		most = maxi(most, on_bed)
	assert_gt(most, 3)


## Those who eat sit on something that is seen, not in the air.
func test_who_eats_sits_on_a_seat() -> void:
	var faces: PackedVector3Array = []
	var parts: Dictionary[String, PackedVector3Array] = HallParts.faces(_zone.get_node("Hall"))
	for title: String in parts:
		faces.append_array(parts[title])
	var mesh: TriangleMesh = TriangleMesh.new()
	mesh.create_from_faces(faces)
	for place: CrowdSchedule.Place in _schedule.get_places():
		assert_eq(place.clip in SEATS, place.activity == EAT, place.id)
		if place.activity != EAT:
			continue
		var seat: Vector3 = place.position - _forward(place) * Figure.SEAT_BEHIND_M
		var hit: Dictionary = mesh.intersect_segment(seat + Vector3.UP, seat + Vector3.DOWN * 0.1)
		assert_false(hit.is_empty(), place.id)
		if not hit.is_empty():
			assert_almost_eq((hit["position"] as Vector3).y - place.position.y, SEAT_HIGH_M, SEAT_TOLERANCE_M, place.id)


func test_the_figures_have_every_clip() -> void:
	var model: FigureModel = FigureModel.shared()
	for place: CrowdSchedule.Place in _schedule.get_places():
		assert_true(model.clips.has(place.clip), "%s: %s" % [place.id, place.clip])


# --- The people ---------------------------------------------------------------------------


func test_everybody_does_all_four_in_every_cycle() -> void:
	for resident: int in CrowdSchedule.RESIDENTS:
		for water: WaterSystem.State in STATES:
			var done: Dictionary[Resident.Activity, bool] = {}
			for visit: Dictionary in _visits(resident, water):
				done[(visit["place"] as CrowdSchedule.Place).activity] = true
			assert_eq(done.size(), 4, "resident %d, %s" % [resident, WaterSystem.State.keys()[water]])


func test_place_and_activity_agree() -> void:
	for time_s: float in _moments():
		for resident: int in CrowdSchedule.RESIDENTS:
			for water: WaterSystem.State in STATES:
				assert_eq(_schedule.place_at(resident, time_s, water).activity, _schedule.activity_at(resident, time_s),
						_title(resident, time_s, water))


func test_homes_are_on_all_three_tiers() -> void:
	var on_tier: Dictionary[int, int] = {}
	for resident: int in CrowdSchedule.RESIDENTS:
		var home: CrowdSchedule.Place = _schedule.home_of(resident)
		assert_eq(home.activity, SLEEP)
		on_tier[home.tier] = on_tier.get(home.tier, 0) + 1
	for tier: int in [1, 2, 3]:
		assert_gt(on_tier.get(tier, 0), 4, "tier %d" % tier)


func test_about_half_work_and_at_most_a_third_sleep() -> void:
	var working: int = 0
	for time_s: float in _moments():
		working += _count(time_s, WORK)
	assert_almost_eq(working / float(_moments().size()), CrowdSchedule.RESIDENTS * 0.5, 2.5)
	assert_gt(_least(WORK), 9)
	assert_lt(_most(SLEEP), 11)
	assert_gt(_least(SLEEP), 1)


## At the peak of the market and of the meal there are at least three times as many people as at
## the quiet moments.
func test_market_and_meal_have_their_time() -> void:
	for activity: Resident.Activity in [TRADE, EAT] as Array[Resident.Activity]:
		assert_gt(_most(activity), 8)
		assert_lt(_least(activity), 4)
		assert_gt(_least(activity), 0)


func test_two_people_are_never_nearer_than_an_arm() -> void:
	for water: WaterSystem.State in STATES:
		for time_s: float in _moments():
			var places: Array[CrowdSchedule.Place] = _places_at(time_s, water)
			for one: int in places.size():
				for other: int in one:
					var apart: float = places[one].position.distance_to(places[other].position)
					if apart < LEAST_APART_M:
						fail_test("%s and %s are %.2f m apart" % [_title(one, time_s, water), _title(other, time_s, water), apart])
	pass_test("nobody is too near")


func test_characters_have_room() -> void:
	var where: Dictionary[String, Vector3] = _places_of_characters()
	assert_gt(where.size(), 15)
	for place: CrowdSchedule.Place in _schedule.get_places():
		for title: String in where:
			assert_gt(place.position.distance_to(where[title]), CHARACTER_ROOM_M, "%s: %s" % [title, place.id])


## Whoever trades has somebody in front for at least a part of the time.
func test_who_trades_faces_somebody() -> void:
	for water: WaterSystem.State in STATES:
		for resident: int in CrowdSchedule.RESIDENTS:
			for visit: Dictionary in _visits(resident, water):
				var place: CrowdSchedule.Place = visit["place"]
				if place.activity != TRADE:
					continue
				var is_met: bool = false
				for after_s: int in range(0, int(float(visit["lasts_s"])), 5):
					for other: int in CrowdSchedule.RESIDENTS:
						var to: Vector3 = _schedule.place_at(other, float(visit["from_s"]) + after_s + 0.5, water).position - place.position
						is_met = is_met or other != resident and _is_before(place, to)
				assert_true(is_met, _title(resident, float(visit["from_s"]) + 0.5, water))


## The sellers of the stalls work, so the test above does not look at them. In a surge the one
## who sells the rag stands on a tier and waits for the player alone.
func test_who_sells_at_a_stall_faces_a_place_of_customers() -> void:
	var sellers: int = 0
	for place: CrowdSchedule.Place in _schedule.get_places():
		if place.activity != WORK or place.clip != &"trade" or place.tier != 0:
			continue
		sellers += 1
		assert_true(_schedule.get_places().any(func(other: CrowdSchedule.Place) -> bool:
			return other.activity == TRADE and _is_before(place, other.position - place.position)), place.id)
	assert_gt(sellers, 4)


func test_the_seller_of_the_rag_is_at_the_stall() -> void:
	var seller: int = _schedule.seller_of(&"rag")
	assert_between(seller, 0, CrowdSchedule.RESIDENTS - 1)
	assert_eq(_schedule.voice_of(seller), &"resident_2")
	assert_eq(_schedule.seller_of(&"nothing of the kind"), -1)
	var stall: Vector3 = (_zone.find_child("Stall1", true, false) as Node3D).global_position
	for time_s: float in _moments():
		if _schedule.activity_at(seller, time_s) == SLEEP:
			continue
		for water: WaterSystem.State in [DROUGHT, WORKING] as Array[WaterSystem.State]:
			var place: CrowdSchedule.Place = _schedule.place_at(seller, time_s, water)
			assert_eq(place.tier, 0)
			assert_lt(Vector2(place.position.x - stall.x, place.position.z - stall.z).length(), 1.8, _title(seller, time_s, water))
		assert_eq(_schedule.place_at(seller, time_s, SURGE).tier, 2, _title(seller, time_s, SURGE))


# --- The ways -----------------------------------------------------------------------------


## The slowest resident gets to each place in every state, and stays for a while.
func test_everybody_arrives_in_time() -> void:
	for water: WaterSystem.State in STATES:
		WaterSystem.set_state_immediately(water)
		await wait_physics_frames(3)
		for resident: int in CrowdSchedule.RESIDENTS:
			var from: Vector3 = _schedule.place_at(resident, -0.5, water).position
			for visit: Dictionary in _visits(resident, water):
				var to: Vector3 = (visit["place"] as CrowdSchedule.Place).position
				var title: String = _title(resident, float(visit["from_s"]) + 0.5, water)
				var way: PackedVector3Array = _navigation.find_path(from, to, LevelNavigation.WALK | LevelNavigation.CLIMB)
				assert_false(way.is_empty(), title + " cannot be reached")
				var takes_s: float = 0.0
				for index: int in range(1, way.size()):
					var piece: Vector3 = way[index] - way[index - 1]
					takes_s += piece.length() / (CLIMB_M_S if absf(piece.y) > CLIMB_RISES_M else BALANCE.resident_slowest_m_s)
				assert_gt(float(visit["lasts_s"]) - takes_s, SHORTEST_STAY_S, title)
				from = to


## The quay is under water a few seconds after the alarm. So only so many people are below as
## the ladders can carry up, and they are spread over the ladders.
func test_few_enough_are_below_to_get_out() -> void:
	var ladders: Array[Vector2] = []
	var from_quay: Dictionary = HallLayout.section("quay_ladders")
	for ladder: Array in from_quay["places"]:
		ladders.append(Vector2(float(ladder[0]) * float(from_quay["foot_x"]), ladder[1]))
	for ladder: Array in HallLayout.section("long_ladders")["places"]:
		ladders.append(Vector2(ladder[0], ladder[1]))
	assert_eq(ladders.size(), 5)
	for water: WaterSystem.State in [DROUGHT, WORKING] as Array[WaterSystem.State]:
		for time_s: float in _moments():
			var below: int = 0
			var at_ladder: Array[int] = [0, 0, 0, 0, 0]
			for resident: int in CrowdSchedule.RESIDENTS:
				var place: CrowdSchedule.Place = _schedule.place_at(resident, time_s, water)
				below += int(place.tier == 0 or _schedule.place_at(resident, time_s - WAY_UP_S, water).tier == 0)
				if place.tier != 0:
					continue
				var way_m: Array[float] = []
				for ladder: Vector2 in ladders:
					var to: Vector2 = (ladder - Vector2(place.position.x, place.position.z)).abs()
					way_m.append(to.x + to.y if signf(ladder.x) == signf(place.position.x) else INF)
				assert_lt(way_m.min() as float, FARTHEST_LADDER_M, _title(resident, time_s, water))
				at_ladder[way_m.find(way_m.min())] += 1
			var title: String = "at %.0f s, %s" % [time_s, WaterSystem.State.keys()[water]]
			assert_lte(below, MOST_BELOW, title)
			assert_lte(at_ladder.max() as int, MOST_AT_A_LADDER, title)


# --- Room to walk -------------------------------------------------------------------------


## The free ground of one side of a floor as a grid, for somebody 0.9 m wide.
class Lane:
	var y: float
	var from: Vector2
	var size: Vector2i
	var is_free: PackedByteArray = []

	func index_of(cell: Vector2i) -> int:
		return cell.y * size.x + cell.x

	func point(cell: Vector2i) -> Vector2:
		return from + Vector2(cell) * GRID_M


func _survey(y: float, x: Vector2, half_z: float) -> Lane:
	var lane: Lane = Lane.new()
	lane.y = y
	lane.from = Vector2(minf(x.x, x.y), -half_z)
	lane.size = Vector2i(int(absf(x.y - x.x) / GRID_M) + 1, int(half_z * 2.0 / GRID_M) + 1)
	for row: int in lane.size.y:
		for column: int in lane.size.x:
			var at: Vector2 = lane.point(Vector2i(column, row))
			var feet: Vector3 = Vector3(at.x, y, at.y)
			var has_ground: bool = is_finite(_solid_below(feet + Vector3.UP * 0.2, 0.4))
			lane.is_free.append(int(has_ground and _fits(feet, WIDE_BODY_M)))
	return lane


## Whether one can walk from one end of the lane to the other past the people.
func _is_passable(lane: Lane, people: Array[CrowdSchedule.Place]) -> bool:
	var taken: PackedByteArray = lane.is_free.duplicate()
	var reach: float = WIDE_BODY_M + PERSON_M
	for place: CrowdSchedule.Place in people:
		if not is_equal_approx(place.position.y, lane.y) or place.activity == SLEEP:
			continue
		var bodies: Array[Vector3] = [place.position]
		if place.clip in SEATS:
			bodies.append(place.position - _forward(place) * Figure.SEAT_BEHIND_M)
		elif place.clip == &"work_low":
			bodies.append(place.position - _forward(place) * HEEL_BEHIND_M)
		for body: Vector3 in bodies:
			var at: Vector2 = Vector2(body.x, body.z)
			var low: Vector2i = Vector2i(((at - lane.from - Vector2.ONE * reach) / GRID_M).floor()).max(Vector2i.ZERO)
			var high: Vector2i = Vector2i(((at - lane.from + Vector2.ONE * reach) / GRID_M).ceil()).min(lane.size - Vector2i.ONE)
			for row: int in range(low.y, high.y + 1):
				for column: int in range(low.x, high.x + 1):
					if lane.point(Vector2i(column, row)).distance_to(at) < reach:
						taken[row * lane.size.x + column] = 0
	var open: Array[int] = []
	for column: int in lane.size.x:
		if taken[column] == 1:
			open.append(column)
	while not open.is_empty():
		var here: int = open.pop_back()
		var row: int = here / lane.size.x
		if row == lane.size.y - 1:
			return true
		var column: int = here % lane.size.x
		for next: int in [here + lane.size.x, here - lane.size.x if row > 0 else -1,
				here + 1 if column < lane.size.x - 1 else -1, here - 1 if column > 0 else -1] as Array[int]:
			if next >= 0 and taken[next] == 1:
				taken[next] = 0
				open.append(next)
	return false


## On each side of the hall somebody 0.9 m wide walks past everybody from one end to the other,
## on the quays and on the three tiers.
func test_the_walkways_stay_passable() -> void:
	var hall: Dictionary = HallLayout.section("hall")
	var decks: Array = HallLayout.section("tiers")["deck_y"]
	var lanes: Array[Lane] = []
	for side: float in [-1.0, 1.0]:
		lanes.append(_survey(hall["quay_y"], Vector2(side * 2.0, side * 8.9), 19.0))
		for deck: float in decks:
			lanes.append(_survey(deck, Vector2(side * 1.6, side * 6.1), 19.0))
	for lane: Lane in lanes:
		assert_true(_is_passable(lane, []), "the empty floor at %.1f" % lane.y)
	for water: WaterSystem.State in STATES:
		for index: int in range(0, _moments().size(), 2):
			var time_s: float = _moments()[index]
			var people: Array[CrowdSchedule.Place] = _places_at(time_s, water)
			for lane: Lane in lanes:
				if not _is_passable(lane, people):
					fail_test("the floor at %.1f, x %.1f, at %.0f s, %s" % [lane.y, lane.from.x, time_s, WaterSystem.State.keys()[water]])
	pass_test("all walkways are passable")


# --- Time ---------------------------------------------------------------------------------


func test_the_plan_repeats_with_every_cycle() -> void:
	for resident: int in CrowdSchedule.RESIDENTS:
		for time_s: float in [3.0, 200.0, 477.0]:
			for cycles: int in [-1, 1, 5]:
				assert_eq(_schedule.place_at(resident, time_s + cycles * BALANCE.crowd_cycle_s, WORKING).id,
						_schedule.place_at(resident, time_s, WORKING).id)


## The times are written for "cycle_s". A plan for a cycle of another length is stretched.
func test_the_times_are_stretched_to_the_cycle() -> void:
	var data: Dictionary = _data()
	data["cycle_s"] = float(data["cycle_s"]) * 0.5
	for resident: Dictionary in data["residents"]:
		for entry: Dictionary in resident["day"]:
			entry["from_s"] = float(entry["from_s"]) * 0.5
	var short: CrowdSchedule = _read(data)
	assert_eq(short.get_problems(), PackedStringArray())
	for time_s: float in _moments():
		for resident: int in CrowdSchedule.RESIDENTS:
			assert_eq(short.place_at(resident, time_s, WORKING).id, _schedule.place_at(resident, time_s, WORKING).id)


# --- Wrong files --------------------------------------------------------------------------


func _data() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(CrowdSchedule.FILE))


func _read_text(text: String) -> CrowdSchedule:
	var file: FileAccess = FileAccess.open(_broken_file, FileAccess.WRITE)
	file.store_string(text)
	file.close()
	return CrowdSchedule.new(_broken_file)


func _read(data: Dictionary) -> CrowdSchedule:
	return _read_text(JSON.stringify(data))


## The file is read with an error that names this entry and says this, and whoever has no day
## in it sleeps at home.
func _assert_names(schedule: CrowdSchedule, entry: String, says: String) -> void:
	var problems: PackedStringArray = schedule.get_problems()
	var is_named: bool = false
	for problem: String in problems:
		is_named = is_named or problem.begins_with(entry) and problem.contains(says)
		assert_push_error(problem)
	assert_true(is_named, "%s ... %s is not in %s" % [entry, says, problems])
	for resident: int in CrowdSchedule.RESIDENTS:
		assert_not_null(schedule.place_at(resident, 100.0, SURGE))


func test_a_wrong_place_is_named() -> void:
	var wrong: Dictionary[String, Variant] = {
		"do": "sing", "clip": "dance", "on": "roof", "at": [1.0], "looks_at": "the wall", "water": ["ebb"],
	}
	for field: String in wrong:
		var data: Dictionary = _data()
		data["places"]["soap_cauldron"][field] = wrong[field]
		_assert_names(_read(data), "place \"soap_cauldron\"", "\"%s\"" % field)


func test_a_place_in_the_water_is_named() -> void:
	var data: Dictionary = _data()
	data["places"]["soap_cauldron"]["water"] = ["surge"]
	_assert_names(_read(data), "place \"soap_cauldron\"", "cannot be used in the state surge")
	data = _data()
	data["residents"][3]["day"][0] = {"from_s": 1, "at": "match_stall_seller"}
	_assert_names(_read(data), "resident 3 (Changes matches), from_s 1", "cannot be used in the state surge")


func test_an_unknown_place_is_named() -> void:
	var data: Dictionary = _data()
	data["residents"][4]["day"][1]["at"] = "pot_stal_stool"
	_assert_names(_read(data), "resident 4 (Sells pots), from_s 200", "pot_stal_stool")
	data = _data()
	data["residents"][4]["home"] = "soap_cauldron"
	_assert_names(_read(data), "resident 4 (Sells pots)", "is not a place to sleep")


func test_wrong_times_are_named() -> void:
	var data: Dictionary = _data()
	data["residents"][1]["day"][2]["from_s"] = 5
	_assert_names(_read(data), "resident 1 (Sells fish), from_s 5", "do not rise")
	data = _data()
	data["residents"][1]["day"][-1]["from_s"] = 480
	_assert_names(_read(data), "resident 1 (Sells fish), from_s 480", "do not rise")
	data = _data()
	data["cycle_s"] = 0
	_assert_names(_read(data), "the file", "cycle_s")


func test_a_day_without_a_meal_is_named() -> void:
	var data: Dictionary = _data()
	(data["residents"][1]["day"] as Array).remove_at(0)
	_assert_names(_read(data), "resident 1 (Sells fish)", "nothing to eat")


func test_two_people_at_one_place_are_named() -> void:
	var data: Dictionary = _data()
	data["residents"][29]["day"] = data["residents"][28]["day"].duplicate(true)
	_assert_names(_read(data), "resident 28", "stand in each other")


func test_a_missing_resident_and_a_missing_file_are_named() -> void:
	var data: Dictionary = _data()
	(data["residents"] as Array).pop_back()
	var short: CrowdSchedule = _read(data)
	_assert_names(short, "residents", "29 entries instead of 30")
	assert_eq(short.activity_at(29, 100.0), SLEEP)
	_assert_names(_read_text("{\n\t\"places\": {,}\n}"), "line 2", "Expected")
	_assert_names(CrowdSchedule.new("user://there_is_none.json"), "the file", "does not exist")
