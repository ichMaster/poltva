class_name SneakingTest
extends LevelWalkTest
## What the tests of criterion 2.10 share: the level with its enemies in a drought, the careful
## player of SneakingWalker, and her ways through zones 5 and 6. Every way begins where the one
## before it ends. The conditions of the waiting steps use only what she sees, and how long ago
## she saw it.

const HALL_SIDE: Vector3 = Vector3(0.0, BED_Y, -24.7)
## The last dry place before the ford, and on the crates in it.
const FORD_SHORE: Vector3 = Vector3(1.1, BED_Y, -42.9)
## In the corner beside the mouth of the passage, near the foot of the rungs to the platform.
const CORNER: Vector3 = Vector3(2.6, BED_Y, -76.95)
## Beside these rungs, not before them: there she would take hold of them.
const BESIDE_RUNGS: Vector3 = Vector3(2.6, BED_Y, -79.8)
const HUGS_WALL_M: float = 0.1
## Before the low tunnel to the machine chamber. She looks through it to the corner at which the guard
## of the chamber stops, and he does not see her from there.
const BEFORE_TUNNEL: Vector3 = Vector3(-9.2, QUAY_Y, -77.9)
## In the drain behind the dead pump, which leads out of the chamber.
const BEFORE_DRAIN: Vector3 = Vector3(-19.0, QUAY_Y, -80.4)
const BEHIND_DRAIN: Vector3 = Vector3(-22.0, QUAY_Y, -80.4)
## The last dry place before the water of the settling chamber, and the two islands in it.
const SETTLING_SHORE: Vector3 = Vector3(-24.2, -1.12, -83.5)
const ON_RIM: Vector3 = Vector3(-25.6, -1.0, -89.4)
const ON_PUMP: Vector3 = Vector3(-22.2, -1.0, -95.0)
## The room of the valves above the store. The guard of the machine chamber looks up into it through the
## opening between the two.
const VALVE_ROOM: AABB = AABB(Vector3(-19.7, 2.9, -88.7), Vector3(5.2, 2.6, 5.8))
## On the platform, where the cable of the bell hangs.
const BESIDE_CABLE: Vector3 = Vector3(4.5, PLATFORM_Y, -83.5)
## Between the red wheel and the crates.
const BEFORE_GATES: Vector3 = Vector3(5.4, PLATFORM_Y, -91.0)
## Before the end of the gangway at the platform, and on it, over the far bank.
const BEFORE_GANGWAY: Vector3 = Vector3(3.8, PLATFORM_Y, -94.8)
const ON_GANGWAY: Vector3 = Vector3(-5.4, PLATFORM_Y, -94.85)
## So long after she has lost sight of him the guard of the dry way goes along the gates to the other side of the
## channel, with his back to her, and is not yet back.
const BEHIND_GATES_S: Vector2 = Vector2(2.8, 6.0)
## So long she looks at the dam.
const ON_GALLERY_S: float = 5.0
## The longest wait for a good moment: two rounds of the slowest guard.
const PATIENCE_S: float = 100.0
## Whoever has just turned away does not look back for 9 s or more.
const JUST_NOW_S: float = 1.5
## So near to a place of his route a guard is at it.
const AT_PLACE_M: float = 1.0

var sneaker: SneakingWalker
var passage_guard: MasonGuard
var channel_guard: MasonGuard
var platform_guard: MasonGuard


func before_each() -> void:
	super()
	WaterSystem.set_state_immediately(DROUGHT)
	passage_guard = level.get_node("Enemies/GuardPassage")
	channel_guard = level.get_node("Enemies/GuardChannel")
	platform_guard = level.get_node("Enemies/GuardPlatform")
	sneaker = add_child_autofree(SneakingWalker.new(player))


func has_enemies() -> bool:
	return true


## Lets the patrols go on for a while before she comes, then walks the route. Nobody may begin
## an attack, she has all her health and her harpoon at the end.
func sneak(from: Vector3, after_s: float, route: Array[WalkStep]) -> WalkResult:
	player.place_at(from)
	var steps: Array[WalkStep] = [WalkStep.wait(after_s)]
	steps.append_array(route)
	var result: WalkResult = await sneaker.walk(steps)
	gut.p("after %.0f s: %s, stopped for %.1f s, alarms %s" % [
		after_s, result.describe(), sneaker.stopped_s, sneaker.alarms])
	assert_true(result.is_ok(), result.describe())
	assert_eq(sneaker.attacks, PackedStringArray(), "nobody attacks")
	assert_eq((player.get_node("Condition") as PlayerCondition).get_hits(), 0)
	assert_true((player.get_node("Camera/Weapons") as PlayerWeapons).is_loaded(), "no shot")
	return result


# Zone 5


## Through the gap, crouched past the first pool, and in one ring of the bell through the water to
## the island in the ford.
func gap_to_island() -> Array[WalkStep]:
	var route: Array[WalkStep] = through_the_gap()
	route.append_array([
		WalkStep.to(Vector3(0.1, BED_Y, -32.0)).within(PATIENCE_S),
		sneak_to(Vector3(1.15, BED_Y, -35.5)),
		sneak_to(FORD_SHORE)])
	route.append_array(shore_to_island())
	return route


func shore_to_island() -> Array[WalkStep]:
	return [
		wait_for("the bell", has_just_rung),
		WalkStep.to(Vector3(0.6, FORD_Y, -48.4)).within(PATIENCE_S),
		WalkStep.to(Vector3(0.4, FORD_Y, -49.5)).within(PATIENCE_S),
		WalkStep.to(ON_ISLAND)]


## The next ring of the bell brings her to the other side. Then she sneaks past the second pool to
## 2 m beyond its end.
func island_to_second_ledge() -> Array[WalkStep]:
	return [
		wait_for("the bell", has_just_rung),
		WalkStep.to(Vector3(0.4, FORD_Y, -49.5)),
		WalkStep.to(Vector3(-0.5, FORD_Y, -50.8)).within(PATIENCE_S),
		WalkStep.to(Vector3(-1.1, BED_Y, -56.2)).within(PATIENCE_S),
		sneak_to(Vector3(-1.15, BED_Y, -65.2))]


## The bell drowns out her steps for nearly all of the time that it does so at most.
func has_just_rung() -> bool:
	return sneaker.bell_rings_for(BALANCE.bell_mask_s - 0.5)


## No guard comes into the passage any more, and nobody hears her when the second pool is behind her.
func second_ledge_to_corner() -> Array[WalkStep]:
	return [
		sneak_to(Vector3(-0.6, BED_Y, -66.0)),
		sneak_to(Vector3(-0.1, BED_Y, -72.5)),
		sneak_to(Vector3(0.7, BED_Y, -76.0)),
		sneak_to(CORNER).near(HUGS_WALL_M)]


# Zone 6


## The only way out of the channel.
func corner_to_platform() -> Array[WalkStep]:
	return [
		sneak_to(BESIDE_RUNGS).near(HUGS_WALL_M),
		wait_for("nobody sees or hears her on the rungs", is_free_to_climb),
		WalkStep.climb_up(rungs(SLUICE_RUNGS))]


## The shortest way out: up the rungs, to the stairs and to the landing.
func corner_to_zone_7() -> Array[WalkStep]:
	return corner_to_platform() + ([
		WalkStep.to(Vector3(4.1, PLATFORM_Y, -77.2)).within(PATIENCE_S),
		WalkStep.to(Vector3(4.1, MIDDLE_TIER_Y, -71.0)),
		WalkStep.to(Vector3(2.7, MIDDLE_TIER_Y, -67.5)),
		WalkStep.to(Vector3(2.7, MIDDLE_TIER_Y, -62.0))] as Array[WalkStep])


## Up to the platform, behind the back of its guard to the gangway, over it and down to the left bank. There
## she keeps away from the edge: the guard of the dry way walks on the bed.
func corner_to_tunnel() -> Array[WalkStep]:
	return corner_to_platform() + platform_to_bank() + bank_to_tunnel_unseen()


## Past the wheels while the guard of the platform goes to its far end, and over the gangway.
func platform_to_bank() -> Array[WalkStep]:
	return [
		sneak_to(BESIDE_CABLE),
		wait_for("he leaves the wheels", has_left_the_wheels),
		sneak_to(BEFORE_GATES),
		sneak_to(BEFORE_GANGWAY),
		sneak_to(ON_GANGWAY),
		wait_for("the guard of the dry way is at the gates", has_gone_to_the_gates),
		WalkStep.climb_down(rungs(GANGWAY_LADDER)).within(PATIENCE_S)]


func bank_to_tunnel_unseen() -> Array[WalkStep]:
	return [
		sneak_to(Vector3(-7.0, QUAY_Y, -90.6)),
		sneak_to(Vector3(-6.4, QUAY_Y, -89.4)),
		sneak_to(Vector3(-6.6, QUAY_Y, -88.0)),
		sneak_to(Vector3(-9.2, QUAY_Y, -86.0)),
		sneak_to(BEFORE_TUNNEL)]


## The harpoons in the store behind the machine chamber. The guard looks in through its opening when he
## stops there. She stays behind his back until he goes on, and takes them while he is at the far end of
## the chamber.
func tunnel_to_store() -> Array[WalkStep]:
	return [
		wait_for("he turns his back", has_left_the_tunnel),
		sneak_to(Vector3(-15.2, QUAY_Y, -78.5)),
		sneak_to(Vector3(-15.2, QUAY_Y, -80.0)),
		wait_for("he goes on from the store", has_left_the_store),
		sneak_to(Vector3(-15.6, QUAY_Y, -82.8)),
		sneak_to(Vector3(-15.65, QUAY_Y, -84.6)),
		sneak_to(Vector3(-16.9, QUAY_Y, -86.7)),
		WalkStep.use(level.get_node("Pickups/FarBank/Interactable") as Interactable)]


## On behind his back. When she comes to the drain he looks at the wall beside it or has gone on.
func store_to_drain() -> Array[WalkStep]:
	return [
		sneak_to(Vector3(-15.65, QUAY_Y, -84.6)),
		sneak_to(Vector3(-15.6, QUAY_Y, -82.8)),
		sneak_to(Vector3(-18.9, QUAY_Y, -82.6)),
		sneak_to(BEFORE_DRAIN),
		sneak_to(BEHIND_DRAIN)]


## Behind the back of the guard into the machine chamber. The dead pump stands between them until
## she is in the drain.
func tunnel_to_drain() -> Array[WalkStep]:
	return [
		wait_for("he turns his back", has_left_the_tunnel),
		sneak_to(Vector3(-15.2, QUAY_Y, -78.5)),
		sneak_to(Vector3(-18.9, QUAY_Y, -78.65)),
		sneak_to(BEFORE_DRAIN),
		sneak_to(BEHIND_DRAIN)]


## Three rings of the bell bring her through the water in which the feelers are: from the shore to
## the rim, on to the pump, and to the rungs. Then she goes along the walkway.
func drain_to_keepers() -> Array[WalkStep]:
	return ([
		sneak_to(Vector3(-24.0, QUAY_Y, -81.2)),
		sneak_to(SETTLING_SHORE),
		wait_for("the bell", has_just_rung),
		WalkStep.to(Vector3(-24.2, -2.0, -85.2)).within(PATIENCE_S),
		WalkStep.to(ON_RIM).within(PATIENCE_S),
		wait_for("the bell", has_just_rung),
		WalkStep.to(Vector3(-24.2, -2.0, -92.0)).within(PATIENCE_S),
		WalkStep.to(Vector3(-23.6, -1.5, -95.0)).within(PATIENCE_S),
		WalkStep.to(ON_PUMP).within(PATIENCE_S),
		wait_for("the bell", has_just_rung),
		WalkStep.to(Vector3(-22.7, -2.0, -97.1)).within(PATIENCE_S),
		WalkStep.climb_up(rungs(SETTLING_RUNGS))] as Array[WalkStep]) + patiently(settling_walkway())


## The whole search for Ostap from the corner on.
func corner_to_ostap() -> Array[WalkStep]:
	return corner_to_tunnel() + tunnel_to_drain() + drain_to_keepers() + keepers_to_ostap()


## Through the rooms behind the settling chamber, crouched where the guard could see her from below.
func keepers_to_ostap() -> Array[WalkStep]:
	var route: Array[WalkStep] = patiently(settling_to_ostap())
	for step: WalkStep in route:
		if VALVE_ROOM.has_point(step.target):
			step.gait = WalkStep.Gait.CROUCH
	return route


## Up to the gallery from which one sees the dam. She stands there upright, and it does not crack: Ostap has
## not told her yet.
func ostap_to_gallery() -> Array[WalkStep]:
	return patiently(LastWays.to_gallery() + ([WalkStep.wait(ON_GALLERY_S)] as Array[WalkStep]))


# What she waits for


## Nobody would see or hear her on rungs, where she cannot crouch. She knows where the guard of the dry way is, and
## he comes no nearer than the gates and the basin.
func is_free_to_climb() -> bool:
	return sneaker.sees(channel_guard) and not sneaker.would_be_noticed_climbing()


## She has seen the guard of the dry way below the arch in the wall across the hall, and then he has gone on to the
## gates, behind which he does not see the ladder.
func has_gone_to_the_gates() -> bool:
	var unseen_s: float = sneaker.seconds_unseen(channel_guard)
	return unseen_s > BEHIND_GATES_S.x and unseen_s < BEHIND_GATES_S.y


## The guard of the machine chamber has stood at the end of the tunnel and goes on along his round.
func has_left_the_tunnel() -> bool:
	return is_at(passage_guard, 0) and sneaker.has_just_turned_away(passage_guard, JUST_NOW_S)


## He has looked into the store and walks away from it.
func has_left_the_store() -> bool:
	return sneaker.sees_him_turned_away(passage_guard) and -passage_guard.global_basis.z.x < -0.5


## The guard of the platform goes to its far end.
func has_left_the_wheels() -> bool:
	return sneaker.sees_him_turned_away(platform_guard) and absf(platform_guard.global_position.z + 93.5) < 1.0


## Whether a guard is at the place of his route with this index.
func is_at(guard: MasonGuard, index: int) -> bool:
	return guard.global_position.distance_to(guard.route[index].global_position) < AT_PLACE_M


## The same steps with the time to stop on the way until nobody notices her.
func patiently(route: Array[WalkStep]) -> Array[WalkStep]:
	for step: WalkStep in route:
		step.within(PATIENCE_S)
	return route


func sneak_to(place: Vector3) -> WalkStep:
	return WalkStep.crouch_to(place).within(PATIENCE_S)


func wait_for(text: String, condition: Callable) -> WalkStep:
	return WalkStep.wait_until(condition, PATIENCE_S).named("wait: " + text)


# The platform


## From the stairs along the rail to something beside the wheels, while the guard of the
## platform goes to its far end.
func stairs_to_wheels(place: Vector3, thing: Interactable) -> Array[WalkStep]:
	return [
		sneak_to(BESIDE_CABLE),
		wait_for("he leaves the wheels", has_left_the_wheels),
		sneak_to(place),
		WalkStep.use(thing)]


func wheels_to_stairs() -> Array[WalkStep]:
	return [
		sneak_to(BESIDE_CABLE),
		sneak_to(Vector3(4.1, PLATFORM_Y, -77.2)),
		WalkStep.to(Vector3(4.1, MIDDLE_TIER_Y, -71.0))]
