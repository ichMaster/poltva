extends CharactersLevelTest
## Ostap's room is narrow, and in the last choice she has seconds. While he stands and speaks he takes no
## place on the line between his two doors.

const DOOR_LINE_Z: float = -94.85
## Beside the bunk and in the door of the room.
const FROM: Array[Vector3] = [Vector3(-9.4, 3.0, -95.0), Vector3(-9.2, 3.0, DOOR_LINE_Z)]
const OUTSIDE: Vector3 = Vector3(-7.45, 3.0, DOOR_LINE_Z)
## An unhindered walk takes no longer than its length at her speed, and the start.
const SLOWER: float = 1.25


func before_each() -> void:
	super()
	(level.find_child("KeeperDoor", true, false) as KeeperDoor).open()


func after_each() -> void:
	QuestState.start_level(Transform3D.IDENTITY)
	super()


func test_he_stands_free_of_his_furniture_and_off_the_line() -> void:
	WaterSystem.set_state_immediately(SURGE)
	await wait_physics_frames(3)
	var ostap: Character = _find("Ostap")
	var place: Vector3 = ostap.way[-1].global_position
	assert_almost_eq(ostap.global_position, place, Vector3.ONE * 0.02)
	(ostap.get_node("Target") as Target).process_mode = Node.PROCESS_MODE_DISABLED
	var near: PackedStringArray = _touched(place, BODY_M)
	assert_eq(near.size(), near.count("Target"), "nothing but himself: %s" % [near])
	assert_gt(absf(place.z - DOOR_LINE_Z), FREE_M, "off the line between the doors")


func test_she_walks_past_him_out_of_the_room_without_a_stop() -> void:
	var door: KeeperDoor = level.find_child("KeeperDoor", true, false) as KeeperDoor
	for from: Vector3 in FROM:
		var result: WalkResult = await walk(SURGE, from, [
			WalkStep.wait_until(door.is_open, 5.0).named("wait until the door is open")] as Array[WalkStep])
		assert_true(result.is_ok(), result.describe())
		result = await walk(SURGE, from, [WalkStep.to(OUTSIDE)] as Array[WalkStep])
		gut.p("%.1v: %.2f s" % [from, result.seconds])
		assert_true(result.is_ok(), result.describe())
		assert_lt(result.seconds, SLOWER * from.distance_to(OUTSIDE) / Player.BALANCE.walk_speed_m_s, "from %.1v" % from)
