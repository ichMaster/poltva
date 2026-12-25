extends SneakingTest
## Criterion 2.10 of phase 2, the long way: over the bed of zone 6 to the hideout on the far
## bank, to its stove and to the harpoon behind its wall, and back to the stairs of zone 7.


func test_a_careful_player_visits_the_hideout_unnoticed(after_s: float = use_parameters([0.0, 18.0, 45.0, 72.0, 90.0])) -> void:
	var weapons: PlayerWeapons = player.get_node("Camera/Weapons")
	var harpoons: int = weapons.get_harpoons()
	var route: Array[WalkStep] = gap_to_middle()
	route.append_array(middle_to_second_ledge())
	route.append_array(behind_the_guard_to_corner())
	route.append_array(corner_to_far_bank())
	route.append_array(through_the_hideout())
	route.append_array(far_bank_to_corner())
	route.append_array(corner_to_zone_7())
	var result: WalkResult = await sneak(HALL_SIDE, after_s, route)
	assert_eq(result.zones[-1], 7)
	assert_eq(sneaker.alarms, PackedStringArray(), "nobody even becomes suspicious")
	assert_gt(weapons.get_harpoons(), harpoons, "she has the harpoon")
