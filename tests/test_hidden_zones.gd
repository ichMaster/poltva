extends GutTest
## Zones that are not drawn from another one, Zone.hidden_from. From the sluice hall and its rooms
## the station is seen only through its openings: the door of the upper walkway and the thin brickwork at
## the hall end of the passage. Here lines are drawn from everywhere in the sluice hall to these openings, as
## if every door stood open. Wherever one of them gets through, the hall has to be drawn.
##
## The hole through which she crawls into the passage is left out. It is free only in a drought, when the lamps
## behind it barely glow, and from the entrance of the sluice hall, 55 m away, it is ten pixels wide.

const LEVEL: PackedScene = preload("res://level/dry_ford.tscn")
const SLUICE: int = 6
const SEED: int = 7
const EYES: int = 150
const OVER_FLOOR_M: Vector2 = Vector2(0.5, 4.2)
## Right behind each opening, on the side of the station.
const OPENINGS: Dictionary[String, AABB] = {
	"the door of the walkway": AABB(Vector3(2.15, 5.7, -21.9), Vector3(1.1, 2.0, 0.1)),
	"the thin brickwork": AABB(Vector3(-7.8, 3.3, -21.9), Vector3(0.8, 1.6, 0.1)),
}
const TARGETS: int = 24
## The landing and the stairs belong to no room of HiddenParts.
const STAIRS: AABB = AABB(Vector3(1.7, 5.7, -76.9), Vector3(3.2, 2.1, 12.4))
## What can be open: whoever looks through it sees what is behind.
const CAN_OPEN: Array[String] = ["OneWayDoor", "KeeperDoor", "ThinBrickwork"]

var _level: Node3D
var _solid: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.new()
var _random: RandomNumberGenerator = RandomNumberGenerator.new()


func before_all() -> void:
	WaterSystem.set_physics_process(false)
	WaterSystem.set_state_immediately(WaterSystem.State.DROUGHT)
	_level = LEVEL.instantiate()
	add_child(_level)
	await wait_physics_frames(3)
	var open: Array[RID] = []
	for type: String in CAN_OPEN:
		for thing: Node in _level.find_children("*", type, true, false):
			for body: Node in thing.find_children("*", "CollisionObject3D", true, false):
				open.append((body as CollisionObject3D).get_rid())
	for body: Node in _level.find_children("*", "CharacterBody3D", true, false):
		open.append((body as CollisionObject3D).get_rid())
	_solid.exclude = open


func after_all() -> void:
	_level.free()
	WaterSystem.set_state_immediately(WaterSystem.State.WORKING)
	WaterSystem.set_physics_process(true)


func test_the_station_is_drawn_wherever_one_sees_into_it() -> void:
	_random.seed = SEED
	var station: Array[Zone] = []
	for node: Node in get_tree().get_nodes_in_group(Zone.GROUP):
		if SLUICE in (node as Zone).hidden_from:
			station.append(node as Zone)
	assert_eq(station.map(func(zone: Zone) -> int: return zone.number), [1, 2, 3, 4])
	var rooms: Dictionary[StringName, AABB] = (_level.get_node("HiddenParts") as HiddenParts).rooms.duplicate()
	rooms[&"stairs"] = STAIRS
	var seen_from: Dictionary[String, int] = {}
	for room: StringName in rooms:
		for eye: Vector3 in _find_eyes(rooms[room]):
			if Zone.number_at(get_tree(), eye) not in [0, SLUICE]:
				continue
			for opening: String in OPENINGS:
				if not _sees(eye, OPENINGS[opening]):
					continue
				var where: String = "%s from %s" % [opening, room]
				seen_from[where] = seen_from.get(where, 0) + 1
				for zone: Zone in station:
					if zone.is_hidden_from(SLUICE, eye):
						fail_test("zone %d is not drawn, but %s is seen at %.1v" % [zone.number, where, eye])
						return
	gut.p(seen_from)
	assert_has(seen_from, "the door of the walkway from stairs", "the lines find an opening at all")


## Whoever stands at the far end of the platform looks up past the stairs and through the door of the walkway.
func test_from_the_far_end_of_the_platform_the_station_is_drawn() -> void:
	_random.seed = SEED
	var seen: int = 0
	for x: float in range(16, 72, 2):
		for z: float in range(-101, -76):
			for height: float in [4.3, 4.45, 4.6, 4.75]:
				var eye: Vector3 = Vector3(x / 10.0, height, z)
				if not _sees(eye, OPENINGS["the door of the walkway"]):
					continue
				seen += 1
				for node: Node in get_tree().get_nodes_in_group(Zone.GROUP):
					var zone: Zone = node as Zone
					if zone.number < 5:
						assert_false(zone.is_hidden_from(SLUICE, eye), "zone %d at %.2v" % [zone.number, eye])
	gut.p("seen from %d places" % seen)
	assert_gt(seen, 5)


func test_from_the_rooms_the_station_is_not_drawn() -> void:
	for node: Node in get_tree().get_nodes_in_group(Zone.GROUP):
		var zone: Zone = node as Zone
		if zone.number < 5:
			assert_true(zone.is_hidden_from(SLUICE, Vector3(5.0, 4.6, -90.0)), "zone %d from the platform" % zone.number)
			assert_false(zone.is_hidden_from(7, Vector3(2.7, 7.2, -40.0)), "zone %d from the walkway" % zone.number)


## From the long tunnel the station is seen only at its very end, down the shaft and along the corridor through
## the broken brickwork.
func test_from_the_long_tunnel_the_station_is_drawn_only_where_it_is_seen() -> void:
	_random.seed = SEED
	var station: Array[Zone] = []
	for node: Node in get_tree().get_nodes_in_group(Zone.GROUP):
		if WayBack.NUMBER in (node as Zone).hidden_from:
			station.append(node as Zone)
	assert_eq(station.map(func(zone: Zone) -> int: return zone.number), [1, 2, 3, 4, 7])
	var way_back: WayBack = WayBack.of(get_tree())
	var end: AABB = AABB(Vector3(-11.0, 5.4, -29.0), Vector3(3.0, 2.3, 2.0))
	var from: Dictionary[bool, int] = {true: 0, false: 0}
	for room: AABB in way_back.rooms + ([end] as Array[AABB]):
		for eye: Vector3 in _find_eyes(room):
			if way_back.get_number(eye) != WayBack.NUMBER:
				continue
			var sees_hall: bool = _sees(eye, OPENINGS["the thin brickwork"])
			from[sees_hall] += 1
			assert_false(_sees(eye, OPENINGS["the door of the walkway"]), "at %.1v" % eye)
			for zone: Zone in station:
				if sees_hall and zone.number != 7 and zone.is_hidden_from(WayBack.NUMBER, eye):
					fail_test("zone %d is not drawn, but seen at %.1v" % [zone.number, eye])
					return
	gut.p("%d places, from %d the hall is seen" % [from[true] + from[false], from[true]])
	assert_gt(from[false], 200)
	for zone: Zone in station:
		assert_true(zone.is_hidden_from(WayBack.NUMBER, Vector3(-23.9, 7.8, -55.0)), "zone %d from the middle" % zone.number)
		assert_true(zone.is_hidden_from(WayBack.NUMBER, Vector3(-15.0, 7.0, -28.0)), "zone %d from the turn" % zone.number)


func _sees(eye: Vector3, opening: AABB) -> bool:
	for index: int in TARGETS:
		_solid.from = eye
		_solid.to = opening.position + opening.size * Vector3(_random.randf(), _random.randf(), _random.randf())
		if _level.get_world_3d().direct_space_state.intersect_ray(_solid).is_empty():
			return true
	return false


## Places in a room where her eyes can be: she stands, hangs on rungs or swims.
func _find_eyes(room: AABB) -> Array[Vector3]:
	var space: PhysicsDirectSpaceState3D = _level.get_world_3d().direct_space_state
	var point: PhysicsPointQueryParameters3D = PhysicsPointQueryParameters3D.new()
	var found: Array[Vector3] = []
	for attempt: int in EYES * 20:
		if found.size() >= EYES:
			break
		var eye: Vector3 = room.position + room.size * Vector3(_random.randf(), _random.randf(), _random.randf())
		point.position = eye
		if not space.intersect_point(point, 1).is_empty():
			continue
		_solid.from = eye
		_solid.to = eye + Vector3.DOWN * OVER_FLOOR_M.y
		var hit: Dictionary = space.intersect_ray(_solid)
		if not hit.is_empty() and eye.y - (hit["position"] as Vector3).y > OVER_FLOOR_M.x:
			found.append(eye)
	return found
