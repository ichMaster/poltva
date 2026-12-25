extends SneakingTest
## Criterion 2.10 of phase 2 for the platform of zone 6, where the wheels, the bell cable and a
## harpoon are. She comes from the place to which a failure in stage 5 brings her back, and
## leaves by the stairs of zone 7.

const RETURN_PLACE: Vector3 = Vector3(4.1, PLATFORM_Y, -77.8)


## In the surge all three guards are on the platform.
func test_she_gets_to_a_wheel_and_back_in_a_surge(after_s: float = use_parameters([0.0, 9.0, 18.0, 27.0, 36.0])) -> void:
	WaterSystem.set_state_immediately(SURGE)
	var route: Array[WalkStep] = stairs_to_wheels(Vector3(4.7, PLATFORM_Y, -91.4), wheel("ControlWorking"))
	route.append_array(wheels_to_stairs())
	await sneak(RETURN_PLACE, after_s, route)
	assert_eq(WaterSystem.get_state(), WORKING, "the wheel has turned")


func test_she_gets_the_harpoon_of_the_platform(after_s: float = use_parameters([0.0, 9.0, 18.0, 27.0, 36.0])) -> void:
	var weapons: PlayerWeapons = player.get_node("Camera/Weapons")
	var harpoons: int = weapons.get_harpoons()
	var route: Array[WalkStep] = stairs_to_wheels(
		Vector3(4.3, PLATFORM_Y, -93.6), level.get_node("Pickups/Platform/Interactable") as Interactable)
	route.append_array(wheels_to_stairs())
	await sneak(RETURN_PLACE, after_s, route)
	assert_gt(weapons.get_harpoons(), harpoons, "she has the harpoon")


## The water rises, and the two guards of the bed come up to her.
func test_she_lets_the_surge_in_and_gets_away(after_s: float = use_parameters([0.0, 14.0, 28.0, 42.0, 56.0, 70.0])) -> void:
	var route: Array[WalkStep] = stairs_to_wheels(Vector3(4.7, PLATFORM_Y, -92.9), wheel("ControlSurge"))
	route.append_array(wheels_to_stairs_past_the_others())
	await sneak(RETURN_PLACE, after_s, route)
	assert_eq(WaterSystem.get_state(), SURGE, "the wheel has turned")


func wheel(control: String) -> Interactable:
	return level.get_node("SluiceHall/Props/Controls/%s/Interactable" % control)
