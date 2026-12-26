extends SneakingTest
## Criterion 2.10 of phase 2: in the drought a careful player gets from the brickwork through
## zones 5 and 6 to the stairs of zone 7 without an attack and without a shot, whenever she
## comes. test_level_sneaking_hideout.gd and test_level_sneaking_platform.gd have her other ways.
## Whoever does not take care is noticed and attacked.


func test_a_careful_player_gets_to_zone_7_unnoticed(after_s: float = use_parameters([0.0, 18.0, 37.0, 54.0, 71.0, 90.0])) -> void:
	var route: Array[WalkStep] = gap_to_middle()
	route.append_array(middle_to_second_ledge())
	route.append_array(behind_the_guard_to_corner())
	route.append_array(corner_to_zone_7())
	var result: WalkResult = await sneak(HALL_SIDE, after_s, route)
	assert_eq(result.zones, [5, 6, 7] as Array[int])
	assert_eq(sneaker.alarms, PackedStringArray(), "nobody even becomes suspicious")


## The harpoons of zone 5 lie in four places beside her way. The last ones she takes behind the
## guard's back.
func test_she_takes_the_harpoons_of_the_passage_unnoticed() -> void:
	var weapons: PlayerWeapons = player.get_node("Camera/Weapons")
	var harpoons: int = weapons.get_harpoons()
	for place: String in ["PassageDoorway", "PassageCrates", "PassageBetween", "PassagePipes"]:
		harpoons += (level.get_node("Pickups/%s" % place) as HarpoonPickup).amount
	var to_middle: Array[WalkStep] = gap_to_middle()
	var before_pool: int = through_the_gap().size() + 1
	var route: Array[WalkStep] = to_middle.slice(0, before_pool)
	route.append_array([
		WalkStep.to(Vector3(0.1, BED_Y, -33.0)).within(PATIENCE_S),
		WalkStep.use(level.get_node("Pickups/PassageDoorway/Interactable") as Interactable)])
	route.append_array(to_middle.slice(before_pool))
	route.append_array([
		WalkStep.to(Vector3(0.0, BED_Y, -47.8)).within(PATIENCE_S),
		WalkStep.use(level.get_node("Pickups/PassageCrates/Interactable") as Interactable),
		WalkStep.to(Vector3(-0.1, BED_Y, -50.4)).within(PATIENCE_S),
		WalkStep.use(level.get_node("Pickups/PassageBetween/Interactable") as Interactable)])
	route.append_array(middle_to_second_ledge())
	var behind: Array[WalkStep] = behind_the_guard_to_corner()
	route.append_array(behind.slice(0, 2))
	route.append_array([
		sneak_to(Vector3(0.1, BED_Y, -70.6)),
		WalkStep.use(level.get_node("Pickups/PassagePipes/Interactable") as Interactable)])
	route.append_array(behind.slice(2))
	route.append_array(corner_to_zone_7())
	await sneak(HALL_SIDE, 0.0, route)
	assert_eq(sneaker.alarms, PackedStringArray(), "nobody even becomes suspicious")
	assert_eq(weapons.get_harpoons(), harpoons)


## While the bell rings nobody hears her, so she walks upright beside both pools. This saves
## the time that the way crouched costs.
func test_the_bell_lets_her_walk_past_a_pool() -> void:
	var route: Array[WalkStep] = through_the_gap()
	route.append_array([
		WalkStep.to(Vector3(0.1, BED_Y, -32.5)).within(PATIENCE_S),
		wait_for("the bell", func() -> bool: return sneaker.bell_rings_for(BALANCE.bell_mask_s - 0.5)),
		WalkStep.to(Vector3(1.15, BED_Y, -35.5)),
		WalkStep.to(Vector3(1.15, BED_Y, -43.6))])
	await sneak(HALL_SIDE, 0.0, route)
	assert_eq(sneaker.alarms, PackedStringArray(), "nobody even becomes suspicious")
	assert_eq(sneaker.stopped_s, 0.0, "she does not have to stop")


## The same way at a normal pace with the lamp on.
func test_a_careless_player_is_attacked(after_s: float = use_parameters([0.0, 37.0, 71.0])) -> void:
	await be_careless(after_s, true, [
		WalkStep.to(Vector3(0.1, BED_Y, -32.5)), WalkStep.to(Vector3(1.15, BED_Y, -35.5)),
		WalkStep.to(Vector3(1.15, BED_Y, -43.6)), WalkStep.to(Vector3(-0.2, BED_Y, -50.0)),
		WalkStep.to(Vector3(-1.15, BED_Y, -55.5)), WalkStep.to(Vector3(-1.15, BED_Y, -63.4)),
		WalkStep.to(Vector3(0.0, BED_Y, -67.0)), WalkStep.to(Vector3(0.0, BED_Y, -76.0)),
		WalkStep.to(CORNER)])


## Without the lamp the feelers hear her steps.
func test_whoever_walks_upright_in_the_dark_is_attacked_too() -> void:
	await be_careless(0.0, false, [
		WalkStep.to(Vector3(0.1, BED_Y, -32.5)), WalkStep.to(Vector3(1.15, BED_Y, -35.5)),
		WalkStep.to(Vector3(1.15, BED_Y, -43.6)), WalkStep.to(Vector3(-0.2, BED_Y, -50.0)),
		WalkStep.to(Vector3(-1.15, BED_Y, -55.5)), WalkStep.to(Vector3(-1.15, BED_Y, -63.4))])


## Walks on whatever happens. A walk may end early, because hits bring her back.
func be_careless(after_s: float, has_lamp_on: bool, route: Array[WalkStep]) -> void:
	sneaker.never_stops = true
	(player.get_node("Camera/Lamp") as PlayerLamp).set_charge_s(BALANCE.lamp_charge_s)
	(player.get_node("Camera/Lamp") as PlayerLamp).set_switched_on(has_lamp_on)
	player.place_at(HALL_SIDE)
	var steps: Array[WalkStep] = [WalkStep.wait(after_s)]
	steps.append_array(through_the_gap())
	steps.append_array(route)
	var result: WalkResult = await sneaker.walk(steps)
	var hits: int = (player.get_node("Condition") as PlayerCondition).get_hits()
	gut.p("after %.0f s: %s, %d hits, attacks %s" % [after_s, result.describe(), hits, sneaker.attacks])
	assert_gt(sneaker.attacks.size(), 0, "somebody attacks")
