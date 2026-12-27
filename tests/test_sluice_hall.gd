extends GutTest
## What the sluice hall has to do for the player with its light and its walls. The way in from the passage
## is so dark that she needs her lamp, and the lamps of the station leave it dark in every state of the
## water. In the last choice she sees from Ostap's room where the handle of the bell is, and from the wheel
## of the sluice, on the balcony of the tower behind the old waterworks, she sees the sluice with its name.
## At each place that she has to find then burns a steady lantern.

const SCENES: Array[PackedScene] = [
	preload("res://level/zones/zone_5_passage.tscn"), preload("res://level/zones/zone_6_sluice.tscn"),
	preload("res://level/zones/zone_7_walkway.tscn"),
]
const GROUND: int = 1
const BED_Y: float = -1.45
const PLATFORM_Y: float = 3.0
const EYES_M: float = 1.65
## The dark way runs along the canal from here to the end of the low vault, a little less wide than its walls.
const DARK_FROM_Z: float = -66.0
const DARK_TO_Z: float = -79.5
const DARK_HALF_M: float = 1.4
## Around her feet and up to her eyes nothing of the station shines.
const DARK_UP_TO_M: float = 1.7
## Where she stands when Ostap speaks to her, at the bunk, in the door and before the window.
const BESIDE_OSTAP: Array[Vector3] = [
	Vector3(-7.75, PLATFORM_Y, -94.85), Vector3(-7.2, PLATFORM_Y, -94.85), Vector3(-6.7, PLATFORM_Y, -94.6),
]
## Where she stands to turn the wheel of the sluice, and the middle of the wheel.
const AT_WHEEL: Vector3 = Vector3(-23.9, 6.2, -91.2)
const WHEEL: Vector3 = Vector3(-23.9, 7.55, -92.08)
## What she sees from there: the plate with the name of the sluice on its leaf, as the middle and the half of
## the size, and the bolt that Ostap knocks out.
const NAME_PLATE: Vector3 = Vector3(-23.9, 1.25, -100.8)
const HALF_PLATE: Vector2 = Vector2(1.5, 0.85)
const BOLT: Vector3 = Vector3(-23.22, 3.85, -100.66)
## The board with the way to Dry Ford, beside the opening from the tank room to the tunnel. She sees it as soon
## as she has come around the vessel from the hall, and when she has walked a few steps from the valves.
const BOARD: Vector3 = Vector3(-19.55, 6.72, -77.65)
const FROM_HALL: Vector3 = Vector3(-13.6, 5.3, -79.0)
const FROM_VALVES: Vector3 = Vector3(-17.6, 5.3, -80.6)
## No sign tells of the wheel. She sees it and its lantern from the tunnel, where she has come up the steps.
const WAY_BACK: PackedScene = preload("res://level/way_back.tscn")
const AT_JUNCTION: Array[Vector3] = [
	Vector3(-24.0, 6.2, -79.0), Vector3(-23.4, 6.2, -79.4), Vector3(-22.9, 6.2, -79.0),
]
## The plate over the handle of the bell.
const BELL_PLATE: Vector3 = Vector3(4.2, 5.1, -84.0)
const FIRST_STEP: Vector3 = Vector3(4.1, PLATFORM_Y, -76.6)
const RED_WHEEL: Vector3 = Vector3(3.6, 4.1, -91.5)
## So near to its place a lantern shows it.
const SHOWS_WITHIN_M: float = 2.0
## Its light reaches from the eyes to the place in so many metres at most, or the place is far away.
const IN_SIGHT_M: float = 18.0
## Fainter than this it is lost among the other sounds of the station.
const HEARD_FROM_DB: float = -24.0

var _zones: Dictionary[int, Zone] = {}


func before_each() -> void:
	_zones.clear()
	for scene: PackedScene in SCENES:
		var zone: Zone = add_child_autofree(scene.instantiate()) as Zone
		_zones[zone.number] = zone
	await wait_physics_frames(2)


## The range of a lamp is where its light ends, in every state of the water. A wall may be in between, so
## the lamps that reach the way through a wall are looked at one by one.
func test_no_lamp_of_the_station_shines_on_the_dark_way() -> void:
	var lamps: Array[ZoneLamp] = _lamps()
	assert_gt(lamps.size(), 8, "lamps of the three zones")
	var lit: PackedStringArray = []
	var places: int = 0
	for z: float in _steps(DARK_TO_Z, DARK_FROM_Z, 0.5):
		for x: float in _steps(-DARK_HALF_M, DARK_HALF_M, 0.7):
			for up: float in [0.1, 0.9, DARK_UP_TO_M]:
				var place: Vector3 = Vector3(x, BED_Y + up, z)
				if _is_solid(place):
					continue
				places += 1
				for lamp: ZoneLamp in lamps:
					if lamp.global_position.distance_to(place) < lamp.omni_range and _is_free(lamp.global_position, place):
						lit.append("%s shines on %.1v" % [lamp.name, place])
	assert_gt(places, 300, "places on the way")
	assert_eq(lit.size(), 0, "\n".join(lit.slice(0, 6)))


## Her own lamp is the only one, so a foot must find the edge of the pool too.
func test_a_kerb_lies_before_the_pool() -> void:
	for x: float in _steps(-1.9, 2.8, 0.3):
		var highest: float = -INF
		var last_ground: float = BED_Y
		for z: float in _steps(-82.6, -81.0, 0.05):
			var ground: float = _ground_y(Vector3(x, 0.0, z))
			if z > -82.0:
				highest = maxf(highest, ground)
				last_ground = ground
			elif z < -82.05:
				assert_lt(ground, BED_Y + 0.01, "behind the kerb it goes down at %.1f" % x)
		assert_between(highest - BED_Y, 0.08, 0.3, "the kerb at x %.1f" % x)
		assert_almost_eq(last_ground, BED_Y, 0.02)


## The door stands open in the last stage.
func test_the_handle_of_the_bell_is_seen_from_ostaps_door() -> void:
	(_zones[6].get_node("Props/KeeperDoor/Leaf") as Block).free()
	await wait_physics_frames(1)
	for from: Vector3 in BESIDE_OSTAP:
		var eyes: Vector3 = from + Vector3.UP * EYES_M
		assert_lt(eyes.distance_to(BELL_PLATE), IN_SIGHT_M)
		assert_true(_is_free(eyes, BELL_PLATE), "it is seen from %.1v" % eyes)


## No wall and no floor is between her eyes and any corner of the plate, or the bolt.
func test_the_sluice_and_its_name_are_seen_from_the_wheel() -> void:
	assert_almost_eq(_ground_y(AT_WHEEL + Vector3.UP), AT_WHEEL.y, 0.01, "she stands there")
	assert_almost_eq((_zones[6].get_node("Props/OldSluice/Wheel/Turning") as Node3D).global_position, WHEEL, Vector3.ONE * 0.05)
	var eyes: Vector3 = AT_WHEEL + Vector3.UP * EYES_M
	var places: Array[Vector3] = [BOLT]
	for corner: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, -1), Vector2(1, 1)] as Array[Vector2]:
		places.append(NAME_PLATE + Vector3(corner.x * HALF_PLATE.x, corner.y * HALF_PLATE.y, 0.0))
	for place: Vector3 in places:
		assert_lt(eyes.distance_to(place), IN_SIGHT_M)
		assert_eq(_wall_between(eyes, place), "", "%.1v is seen" % place)


## It is faint, but her own lamp does not reach so far.
func test_a_lantern_shines_on_the_name_of_the_sluice() -> void:
	var near: Array[ZoneLamp] = _lamps().filter(func(lamp: ZoneLamp) -> bool:
		return lamp.source == ZoneLamp.Source.OIL and lamp.global_position.distance_to(NAME_PLATE) < lamp.omni_range * 0.75 \
				and _wall_between(lamp.global_position, NAME_PLATE) == "")
	assert_eq(near.size(), 1, "one lantern shines on it")


func test_the_board_with_the_way_is_seen_in_the_tank_room() -> void:
	for from: Vector3 in [FROM_HALL, FROM_VALVES] as Array[Vector3]:
		var eyes: Vector3 = from + Vector3.UP * EYES_M
		assert_true(_is_free(eyes, BOARD), "from %.1v" % eyes)
		assert_lt(eyes.distance_to(BOARD), 11.0)


func test_the_wheel_and_its_lantern_are_seen_from_the_steps_of_the_tank_room() -> void:
	add_child_autofree(WAY_BACK.instantiate())
	await wait_physics_frames(1)
	var lamp: ZoneLamp = _zones[6].get_node("Lights/LampWheel")
	assert_eq([lamp.source, lamp.is_visible_in_tree()], [ZoneLamp.Source.OIL, true])
	for from: Vector3 in AT_JUNCTION:
		assert_almost_eq(_ground_y(from + Vector3.UP), from.y, 0.05, "she stands at %.1v" % from)
		var eyes: Vector3 = from + Vector3.UP * EYES_M
		for place: Vector3 in [WHEEL, lamp.get_flame()] as Array[Vector3]:
			assert_eq(_wall_between(eyes, place), "", "%.1v from %.1v" % [place, eyes])
			assert_lt(eyes.distance_to(place), IN_SIGHT_M)


## The state of the water changes nothing about them. The red wheel does nothing any more, so it has none.
func test_a_steady_lantern_burns_at_each_place_of_the_last_stage() -> void:
	for place: Vector3 in [WHEEL, BELL_PLATE, FIRST_STEP + Vector3.UP * EYES_M] as Array[Vector3]:
		var near: Array[ZoneLamp] = _lamps().filter(func(lamp: ZoneLamp) -> bool:
			return lamp.source == ZoneLamp.Source.OIL and lamp.get_flame().distance_to(place) < SHOWS_WITHIN_M \
					and _is_free(lamp.global_position, place))
		assert_eq(near.size(), 1, "one lantern shows %.1v" % place)
	for lamp: ZoneLamp in _lamps():
		assert_gt(lamp.get_flame().distance_to(RED_WHEEL), SHOWS_WITHIN_M, "%s stands away from the red wheel" % lamp.name)


## The sluice cannot be seen from the drain. What trickles there is heard from its end on, a little.
func test_the_old_sluice_is_heard_before_it_is_seen() -> void:
	var trickle: AudioStreamPlayer3D = _zones[6].get_node("Props/OldSluice/Trickle")
	var ear: Vector3 = Vector3(-20.6, 1.1, -80.4)
	var away_m: float = trickle.global_position.distance_to(ear)
	assert_lt(away_m, trickle.max_distance)
	assert_gt(trickle.volume_db + linear_to_db(trickle.unit_size / away_m), HEARD_FROM_DB)
	assert_false(_is_free(ear, trickle.global_position))


# --- Measuring ---

func _lamps() -> Array[ZoneLamp]:
	var result: Array[ZoneLamp] = []
	for zone: Zone in _zones.values():
		for node: Node in zone.find_children("*", "OmniLight3D", true, false):
			if node is ZoneLamp:
				result.append(node as ZoneLamp)
	return result


## Lamps and their hangers have no solid body, but the wheel has: what is within a hand's breadth of the
## place belongs to it.
func _is_free(from: Vector3, to: Vector3) -> bool:
	var hit: Dictionary = _hit(from, to)
	return hit.is_empty() or (hit["position"] as Vector3).distance_to(to) < 0.6


## The wall or the floor that a line goes through, or nothing. The irons of the sluice and the railings do not
## hide what is behind them.
func _wall_between(from: Vector3, to: Vector3) -> String:
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(from, to, GROUND)
	for number: int in 20:
		var hit: Dictionary = _zones[6].get_world_3d().direct_space_state.intersect_ray(query)
		if hit.is_empty():
			return ""
		var path: String = str(_zones[6].get_path_to(hit["collider"] as Node))
		if not path.begins_with("Props/OldSluice/") and "Rail" not in path:
			return path
		query.exclude = query.exclude + ([hit["rid"]] as Array[RID])
	return "too much"


func _ground_y(from: Vector3) -> float:
	var hit: Dictionary = _hit(from, from + Vector3.DOWN * 5.0)
	return -INF if hit.is_empty() else (hit["position"] as Vector3).y


func _hit(from: Vector3, to: Vector3) -> Dictionary:
	return _zones[6].get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, GROUND))


func _is_solid(place: Vector3) -> bool:
	var query: PhysicsPointQueryParameters3D = PhysicsPointQueryParameters3D.new()
	query.position = place
	query.collision_mask = GROUND
	return not _zones[6].get_world_3d().direct_space_state.intersect_point(query, 1).is_empty()


func _steps(from: float, to: float, step: float) -> Array[float]:
	var result: Array[float] = []
	for index: int in floori((to - from) / step) + 1:
		result.append(from + index * step)
	return result
