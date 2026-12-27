extends SneakingTest
## Criterion 2.10 of phase 2, the long way: through the tunnels beside the sluice hall and the water
## of the settling chamber to the hut of Ostap, to his stove, and up to the gallery from which she looks at
## the dam. On the way she takes the harpoons from the store behind the machine chamber.
##
## She goes through water only while the bell rings, so whoever begins some seconds later is at the ford
## with the same ring. The latest beginnings meet the guards at other places of their rounds.


func test_a_careful_player_finds_ostap_unnoticed(after_s: float = use_parameters([0.0, 18.0, 45.0, 72.0, 90.0, 135.0, 180.0])) -> void:
	var weapons: PlayerWeapons = player.get_node("Camera/Weapons")
	var harpoons: int = weapons.get_harpoons()
	var route: Array[WalkStep] = gap_to_island()
	route.append_array(island_to_second_ledge())
	route.append_array(second_ledge_to_corner())
	route.append_array(corner_to_tunnel())
	route.append_array(tunnel_to_store())
	route.append_array(store_to_drain())
	route.append_array(drain_to_keepers())
	route.append_array(keepers_to_ostap())
	route.append(WalkStep.use(level.get_node("Stoves/Hideout/Interactable") as Interactable))
	route.append_array(ostap_to_gallery())
	var result: WalkResult = await sneak(HALL_SIDE, after_s, route)
	assert_eq(result.zones[-1], 6)
	assert_almost_eq(player.global_position, LastWays.FAR_GALLERY, Vector3.ONE * 0.3)
	assert_eq(sneaker.alarms, PackedStringArray(), "nobody even becomes suspicious")
	assert_gt(weapons.get_harpoons(), harpoons, "she has the harpoons")
