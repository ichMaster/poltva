extends SneakingTest
## Criterion 2.10 of phase 2 for the platform of zone 6, where the wheel of the old sluice, the bell
## cable and a harpoon are. She comes from the place to which a failure in stage 5 brings her back, and
## leaves by the stairs of zone 7.

const RETURN_PLACE: Vector3 = Vector3(4.1, PLATFORM_Y, -77.8)


## In the surge all three guards are on the platform.
func test_she_gets_to_the_old_wheel_and_back_in_a_surge(after_s: float = use_parameters([0.0, 9.0, 18.0, 27.0, 36.0])) -> void:
	WaterSystem.set_state_immediately(SURGE)
	var route: Array[WalkStep] = stairs_to_wheels(
		before_old_wheel(), old_wheel().get_node("Interactable") as Interactable)
	route.append_array(wheels_to_stairs())
	await sneak(RETURN_PLACE, after_s, route)


func test_she_gets_the_harpoon_of_the_platform(after_s: float = use_parameters([0.0, 9.0, 18.0, 27.0, 36.0])) -> void:
	var weapons: PlayerWeapons = player.get_node("Camera/Weapons")
	var harpoons: int = weapons.get_harpoons()
	var route: Array[WalkStep] = stairs_to_wheels(
		Vector3(4.3, PLATFORM_Y, -93.6), level.get_node("Pickups/Platform/Interactable") as Interactable)
	# The old wheel stands on the straight way.
	route.insert(2, sneak_to(before_old_wheel()))
	route.append(sneak_to(before_old_wheel()))
	route.append_array(wheels_to_stairs())
	await sneak(RETURN_PLACE, after_s, route)
	assert_gt(weapons.get_harpoons(), harpoons, "she has the harpoon")


func old_wheel() -> Node3D:
	return level.find_children("*", "OldSluice", true, false)[0].get_node("Wheel")


## Where she stands to turn it.
func before_old_wheel() -> Vector3:
	return old_wheel().to_global(Vector3(0.0, 0.0, 0.9))
