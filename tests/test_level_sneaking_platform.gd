extends SneakingTest
## Criterion 2.10 of phase 2 for the platform of zone 6, where the handle of the bell, the red wheel and a
## harpoon are. She comes from the place to which a failure in stage 5 brings her back, and
## leaves by the stairs of zone 7.

const RETURN_PLACE: Vector3 = Vector3(4.1, PLATFORM_Y, -77.8)


## In the surge all three guards are on the platform.
func test_she_gets_to_the_handle_of_the_bell_and_back_in_a_surge(after_s: float = use_parameters([0.0, 9.0, 18.0, 27.0, 36.0])) -> void:
	WaterSystem.set_state_immediately(SURGE)
	var handle: Node3D = level.find_children("*", "BellPull", true, false)[0]
	var before: Vector3 = Vector3(handle.global_position.x + 0.9, PLATFORM_Y, handle.global_position.z - 0.9)
	var route: Array[WalkStep] = stairs_to_wheels(before, handle.get_node("Interactable") as Interactable)
	route.append_array(wheels_to_stairs())
	await sneak(RETURN_PLACE, after_s, route)


func test_she_gets_the_harpoon_of_the_platform(after_s: float = use_parameters([0.0, 9.0, 18.0, 27.0, 36.0])) -> void:
	var weapons: PlayerWeapons = player.get_node("Camera/Weapons")
	var harpoons: int = weapons.get_harpoons()
	var route: Array[WalkStep] = stairs_to_wheels(
		Vector3(4.3, PLATFORM_Y, -93.6), level.get_node("Pickups/Platform/Interactable") as Interactable)
	route.append_array(wheels_to_stairs())
	await sneak(RETURN_PLACE, after_s, route)
	assert_gt(weapons.get_harpoons(), harpoons, "she has the harpoon")
