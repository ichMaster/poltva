extends GutTest
## What the sluice hall has to do for the player with its light and its walls. The way in from the passage
## is so dark that she needs her lamp, and the lamps of the station leave it dark in every state of the
## water. In the last choice she sees from Ostap's room where the wheel of the old sluice and the handle of
## the bell are, and at each place that she has to find then burns a steady lantern.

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
## The middle of what she has to find: the old wheel, and the plate over the handle of the bell.
const OLD_WHEEL: Vector3 = Vector3(4.62, 4.35, -86.4)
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
func test_both_places_of_the_choice_are_seen_from_ostaps_door() -> void:
	(_zones[6].get_node("Props/KeeperDoor/Leaf") as Block).free()
	await wait_physics_frames(1)
	for from: Vector3 in BESIDE_OSTAP:
		var eyes: Vector3 = from + Vector3.UP * EYES_M
		for place: Vector3 in [OLD_WHEEL, BELL_PLATE] as Array[Vector3]:
			assert_lt(eyes.distance_to(place), IN_SIGHT_M)
			assert_true(_is_free(eyes, place), "%.1v is seen from %.1v" % [place, eyes])


## The state of the water changes nothing about them. The red wheel does nothing any more, so it has none.
func test_a_steady_lantern_burns_at_each_place_of_the_last_stage() -> void:
	for place: Vector3 in [OLD_WHEEL, BELL_PLATE, FIRST_STEP + Vector3.UP * EYES_M] as Array[Vector3]:
		var near: Array[ZoneLamp] = _lamps().filter(func(lamp: ZoneLamp) -> bool:
			return lamp.source == ZoneLamp.Source.OIL and lamp.get_flame().distance_to(place) < SHOWS_WITHIN_M \
					and _is_free(lamp.global_position, place))
		assert_eq(near.size(), 1, "one lantern shows %.1v" % place)
	for lamp: ZoneLamp in _lamps():
		assert_gt(lamp.get_flame().distance_to(RED_WHEEL), SHOWS_WITHIN_M, "%s stands away from the red wheel" % lamp.name)


## The sluice cannot be seen from the passage. What trickles there is heard from its end on, a little.
func test_the_old_sluice_is_heard_before_it_is_seen() -> void:
	var trickle: AudioStreamPlayer3D = _zones[6].get_node("Props/OldSluice/Trickle")
	var ear: Vector3 = Vector3(0.1, BED_Y + EYES_M, -75.0)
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
