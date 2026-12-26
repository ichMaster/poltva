class_name SneakingTest
extends LevelWalkTest
## What the tests of criterion 2.10 share: the level with its enemies in a drought, the careful
## player of SneakingWalker, and her ways through zones 5 and 6. Every way begins where the one
## before it ends. The conditions of the waiting steps use only what she sees, and how long ago
## she saw it.

const HALL_SIDE: Vector3 = Vector3(0.0, BED_Y, -24.7)
## The last dry place before the ford, and on the crates in it.
const FORD_SHORE: Vector3 = Vector3(1.1, BED_Y, -42.9)
const FAR_BANK_RUNGS: Vector3 = Vector3(-3.0, BED_Y, -80.0)
## In the corner beside the mouth of the passage, at the foot of the rungs to the platform. Here
## and at the rungs of the far bank she keeps close to the wall, so that the guard who comes out
## of the passage and walks in the middle of the bed passes her at more than guard_sees_still_m.
const CORNER: Vector3 = Vector3(2.6, BED_Y, -76.95)
## Beside the rungs, not before them: there she would take hold of them.
const FAR_BANK_FOOT: Vector3 = Vector3(-2.65, BED_Y, -80.9)
## On the platform, where the cable of the bell hangs.
const BESIDE_CABLE: Vector3 = Vector3(4.5, PLATFORM_Y, -83.5)
const BESIDE_STOVE: Vector3 = Vector3(-8.2, QUAY_Y, -89.7)
## From here she sees over the edge of the far bank down to the dry way: out of the open side of
## the hideout, and from behind its far wall.
const LOOKOUT: Vector3 = Vector3(-6.0, QUAY_Y, -88.6)
const FAR_LOOKOUT: Vector3 = Vector3(-6.0, QUAY_Y, -92.2)
const HUGS_WALL_M: float = 0.1
## The longest wait for a good moment: three rounds of the slowest guard.
const PATIENCE_S: float = 100.0
## The guard of the passage turns round about 11 s after he has gone in. She needs 5 s at most.
const STAYS_IN_S: float = 7.0
## The guard of the dry way does not look back for 9 s or more once he walks on towards the gates.
const JUST_NOW_S: float = 1.5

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
## 2 m beyond its end, where the guard turns round before her.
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


## Waits until the guard has turned round near her, and follows him out of the passage. If he is some
## metres on his way already she waits for the next time, because he comes back from the bed soon.
func behind_the_guard_to_corner() -> Array[WalkStep]:
	return [
		wait_for("he turns round before me", func() -> bool:
			return sneaker.sees_him_turned_away(passage_guard) and sneaker.distance_to(passage_guard) < 5.0),
		sneak_to(Vector3(-0.6, BED_Y, -66.0)),
		sneak_to(Vector3(-0.1, BED_Y, -72.5)),
		sneak_to(Vector3(0.7, BED_Y, -76.0)),
		sneak_to(CORNER).near(HUGS_WALL_M)]


# Zone 6


## She may come to the corner while the guard is in the passage, and he may be on his way back then. So she
## lets him pass once, if he is not on the bed already.
func corner_to_zone_7() -> Array[WalkStep]:
	return [
		wait_for("he is on the bed", func() -> bool:
			return sneaker.sees(passage_guard) and passage_guard.global_position.z < -77.0),
		wait_for("nobody sees the rungs", is_free_to_climb),
		WalkStep.climb_up(rungs(SLUICE_RUNGS)),
		WalkStep.to(Vector3(4.1, PLATFORM_Y, -77.2)).within(PATIENCE_S),
		WalkStep.to(Vector3(4.1, MIDDLE_TIER_Y, -71.0)),
		WalkStep.to(Vector3(2.7, MIDDLE_TIER_Y, -67.5)),
		WalkStep.to(Vector3(2.7, MIDDLE_TIER_Y, -62.0))]


## Over the bed and up to the far bank while the guard of the passage is in it.
func corner_to_far_bank() -> Array[WalkStep]:
	return [
		wait_for("nobody sees the bed", has_gone_in),
		sneak_to(FAR_BANK_FOOT).near(HUGS_WALL_M),
		wait_for("nobody sees the rungs", is_free_to_climb),
		WalkStep.climb_up(rungs(FAR_BANK_RUNGS)),
		sneak_to(Vector3(-5.2, QUAY_Y, -80.2))]


## To the stove, and to the harpoon behind the wall. She passes the open side of the hideout
## while the guard of the dry way is at the gates or walks there.
func through_the_hideout() -> Array[WalkStep]:
	return [
		wait_for("he walks to the gates", has_walked_on),
		sneak_to(Vector3(-5.6, QUAY_Y, -84.0)),
		sneak_to(Vector3(-6.4, QUAY_Y, -87.0)),
		sneak_to(BESIDE_STOVE),
		WalkStep.use(level.get_node("Stoves/Hideout/Interactable") as Interactable),
		sneak_to(LOOKOUT),
		wait_for("he walks to the gates", has_walked_on),
		sneak_to(Vector3(-5.6, QUAY_Y, -90.6)),
		sneak_to(FAR_LOOKOUT),
		sneak_to(Vector3(-7.0, QUAY_Y, -92.3)),
		WalkStep.use(level.get_node("Pickups/FarBank/Interactable") as Interactable),
		sneak_to(FAR_LOOKOUT),
		wait_for("he walks to the gates", has_walked_on),
		sneak_to(Vector3(-5.6, QUAY_Y, -90.6)),
		sneak_to(LOOKOUT),
		wait_for("he walks to the gates", has_walked_on),
		sneak_to(Vector3(-5.6, QUAY_Y, -84.0)),
		sneak_to(Vector3(-6.5, QUAY_Y, -81.0))]


func far_bank_to_corner() -> Array[WalkStep]:
	return [
		sneak_to(Vector3(-3.7, QUAY_Y, -80.0)),
		wait_for("nobody sees the rungs", is_free_to_climb),
		WalkStep.climb_down(rungs(FAR_BANK_RUNGS)),
		sneak_to(FAR_BANK_FOOT).near(HUGS_WALL_M),
		wait_for("nobody sees the bed", has_gone_in),
		sneak_to(CORNER).near(HUGS_WALL_M)]


# What she waits for


## Nobody would see her on rungs, where she cannot crouch, and nobody comes nearer now.
func is_free_to_climb() -> bool:
	return has_gone_in() and not sneaker.would_be_noticed_climbing()


## The guard of the dry way has just turned his back to her.
func has_walked_on() -> bool:
	return sneaker.has_just_turned_away(channel_guard, JUST_NOW_S)


## The guard of the passage has left the bed a short while ago.
func has_gone_in() -> bool:
	var unseen_s: float = sneaker.seconds_unseen(passage_guard)
	return unseen_s > 1.0 and unseen_s < STAYS_IN_S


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
		wait_for("he leaves the wheels", func() -> bool:
			return sneaker.sees_him_turned_away(platform_guard) \
					and absf(platform_guard.global_position.z + 93.5) < 1.0),
		sneak_to(place),
		WalkStep.use(thing)]


func wheels_to_stairs() -> Array[WalkStep]:
	return [
		sneak_to(BESIDE_CABLE),
		sneak_to(Vector3(4.1, PLATFORM_Y, -77.2)),
		WalkStep.to(Vector3(4.1, MIDDLE_TIER_Y, -71.0))]
