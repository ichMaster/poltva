extends SneakingTest
## Criterion 2.10 of phase 2 for the platform of zone 6, where the handle of the bell, the red wheel and a
## harpoon are. She comes from the place to which a failure in stage 5 brings her back, and
## leaves by the stairs of zone 7. The rungs beside the basin, over which she comes here first, belong to it.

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


## Nobody waits for her at the only way up: whoever comes out of the passage upright, with the lamp on, and goes
## straight to it, is out of the channel before the feelers of the basin beside it or the guard of the dry way
## have hurt her.
func test_whoever_walks_straight_to_the_rungs_gets_up_unhurt(
	after_s: float = use_parameters([0.0, 9.0, 18.0, 27.0, 36.0, 45.0, 54.0, 63.0])
) -> void:
	sneaker.never_stops = true
	# The patrols go on for a while before she comes. She is far away.
	player.place_at(START)
	await sneaker.walk([WalkStep.wait(after_s)] as Array[WalkStep])
	var lamp: PlayerLamp = player.get_node("Camera/Lamp")
	lamp.set_charge_s(BALANCE.lamp_charge_s)
	lamp.set_switched_on(true)
	player.place_at(Vector3(0.0, BED_Y, -67.0))
	var result: WalkResult = await sneaker.walk([
		WalkStep.to(Vector3(0.1, BED_Y, -76.0)), WalkStep.climb_up(rungs(SLUICE_RUNGS))] as Array[WalkStep])
	var hits: int = (player.get_node("Condition") as PlayerCondition).get_hits()
	gut.p("after %.0f s: %s, %d hits, attacks %s, alarms %s" % [after_s, result.describe(), hits, sneaker.attacks, sneaker.alarms])
	assert_true(result.is_ok(), result.describe())
	assert_eq(hits, 0)
