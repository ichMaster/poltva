extends SneakingTest
## The settling chamber of the sluice hall: nobody finds Ostap without going through its water, in
## which three feelers live. test_level_sneaking_hideout.gd has the way of the careful player, who
## waits for the bell. Here is what happens to whoever does not, and how she saves herself.

## Lines across the chamber: before the rim, between the two islands, and before the rungs.
const ACROSS_Z: Array[float] = [-86.2, -92.0, -98.4]
const WALLS_X: Vector2 = Vector2(-26.4, -21.4)
## So long she stands on the rim with the feelers around her.
const STANDS_S: float = 20.0


func before_each() -> void:
	super()
	# She begins behind the checkpoint, and the bell rings from stage 3 on.
	QuestState.begin_stage(4)


func after_each() -> void:
	QuestState.start_level(Transform3D.IDENTITY)
	super()


func test_no_dry_way_leads_through() -> void:
	await get_tree().physics_frame
	await get_tree().physics_frame
	for z: float in ACROSS_Z:
		var x: float = WALLS_X.x + 0.1
		while x < WALLS_X.y:
			var ray: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(
				Vector3(x, 0.5, z), Vector3(x, -5.0, z), SneakingWalker.SOLID_LAYERS)
			var hit: Dictionary = level.get_world_3d().direct_space_state.intersect_ray(ray)
			assert_false(hit.is_empty(), "there is ground at x %.1f, z %.1f" % [x, z])
			if not hit.is_empty():
				var depth_m: float = WaterSystem.get_height() - (hit["position"] as Vector3).y
				assert_between(depth_m, BALANCE.wade_from_m, BALANCE.swim_from_m, "she wades at x %.1f, z %.1f" % [x, z])
			x += 0.3


## She walks into the water in the silence. The first feeler comes for her, but on the rim nobody
## reaches her. She waits there for the bell and gets away without another attack.
func test_whoever_is_attacked_saves_herself_on_the_rim() -> void:
	sneaker.never_stops = true
	watch_signals(QuestState)
	player.place_at(SETTLING_SHORE)
	var condition: PlayerCondition = player.get_node("Condition")
	var there: WalkResult = await sneaker.walk([
		WalkStep.to(Vector3(-24.2, -2.0, -85.2)), WalkStep.to(ON_RIM)] as Array[WalkStep])
	var hits: int = condition.get_hits()
	assert_true(there.is_ok(), there.describe())
	await sneaker.walk([WalkStep.wait(STANDS_S)] as Array[WalkStep])
	gut.p("on the rim after %.1f s with %d hits, attacks %s" % [there.seconds, hits, sneaker.attacks])
	assert_gt(attacks_here(), 0, "a feeler of the chamber attacks")
	assert_lt(hits, BALANCE.player_max_hits)
	assert_eq(condition.get_hits(), hits, "nobody reaches her on the rim")
	var attacks: int = sneaker.attacks.size()
	sneaker.never_stops = false
	var ways: Array[WalkStep] = drain_to_keepers()
	var on: WalkResult = await sneaker.walk(ways.slice(5))
	gut.p(on.describe())
	assert_true(on.is_ok(), on.describe())
	assert_eq(sneaker.attacks.size(), attacks, "nobody attacks her while the bell rings")
	assert_eq(condition.get_hits(), hits)
	assert_signal_not_emitted(QuestState, "checkpoint_restored")


## Whoever just runs through and stops nowhere is attacked, but is on the rungs before the third hit.
func test_whoever_runs_through_is_attacked_and_survives(after_s: float = use_parameters([7.0, 15.0, 25.0])) -> void:
	sneaker.never_stops = true
	watch_signals(QuestState)
	player.place_at(SETTLING_SHORE)
	var route: Array[WalkStep] = [WalkStep.wait(after_s)]
	for step: WalkStep in through_settling().slice(1, -1):
		route.append(WalkStep.run_to(step.target))
	route.append(WalkStep.climb_up(rungs(SETTLING_RUNGS)))
	var result: WalkResult = await sneaker.walk(route)
	var hits: int = (player.get_node("Condition") as PlayerCondition).get_hits()
	gut.p("%.1f s, %d hits, attacks %s" % [result.seconds - after_s, hits, sneaker.attacks])
	assert_true(result.is_ok(), result.describe())
	assert_gt(attacks_here(), 0, "a feeler of the chamber attacks")
	assert_lt(hits, BALANCE.player_max_hits)
	assert_signal_not_emitted(QuestState, "checkpoint_restored")


func attacks_here() -> int:
	return Array(sneaker.attacks).filter(func(what: String) -> bool: return what.begins_with("FeelerSettling")).size()
