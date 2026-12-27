class_name LevelWalkTest
extends GutTest
## What the tests of the whole level share: the level as the game loads it, the real player in
## it with the ScriptedWalker at her keys, and the ways through the level in the coordinates of
## phases/phase-1/plan.md. Every way begins where the one before it ends.

const LEVEL: PackedScene = preload("res://level/dry_ford.tscn")
const PLAYER: PackedScene = preload("res://player/player.tscn")
const BALANCE: Balance = preload("res://data/balance.tres")
const DROUGHT: WaterSystem.State = WaterSystem.State.DROUGHT
const WORKING: WaterSystem.State = WaterSystem.State.WORKING
const SURGE: WaterSystem.State = WaterSystem.State.SURGE

const START: Vector3 = Vector3(0.0, 3.1, 95.0)
const QUAY_Y: float = 0.3
const BED_Y: float = -1.45
## The ground of the ford, the sunken middle of zone 5.
const FORD_Y: float = -2.0
## On the crates that are an island in the ford.
const ON_ISLAND: Vector3 = Vector3(-1.05, -0.97, -49.5)
const LOWEST_TIER_Y: float = 2.4
const MIDDLE_TIER_Y: float = 5.6
const TOP_TIER_Y: float = 8.8
const PLATFORM_Y: float = 3.0
## Where the feet of a swimmer are in a surge.
const AFLOAT_Y: float = 1.3
const END_BRIDGE: Vector3 = Vector3(0.0, QUAY_Y, 21.4)
## The canal stair on the side +x.
const STAIR_TOP: Vector3 = Vector3(3.6, QUAY_Y, 3.75)
const STAIR_FOOT: Vector3 = Vector3(2.58, BED_Y, 0.4)

## The feet of the rungs.
const LONG_LADDER: Vector3 = Vector3(-3.4, QUAY_Y, 21.12)
const FAR_LONG_LADDER: Vector3 = Vector3(-3.4, QUAY_Y, -21.12)
const PASSAGE_RUNGS: Vector3 = Vector3(-1.5, BED_Y, -28.0)
const SLUICE_RUNGS: Vector3 = Vector3(3.0, BED_Y, -80.6)
## From the gangway beside the dam down to the left bank, where the old waterworks begin.
const GANGWAY_LADDER: Vector3 = Vector3(-6.2, QUAY_Y, -94.4)
## From the bed of the settling chamber into the room of the first keepers.
const SETTLING_RUNGS: Vector3 = Vector3(-23.9, -2.0, -97.2)
## The corridor behind the rungs at the hall end of the passage: where it turns to the hall, the place
## before the brickwork that closes it, and the quay below that.
const CORRIDOR_BEND: Vector3 = Vector3(-7.4, 3.1, -27.6)
const CORRIDOR_END: Vector3 = Vector3(-7.4, 3.1, -23.6)
## The middle of the brickwork on the side of the corridor, a little below her eyes.
const ON_BRICKWORK: Vector3 = Vector3(-7.4, 4.5, -22.74)
const BELOW_CORRIDOR: Vector3 = Vector3(-7.4, QUAY_Y, -21.0)

var level: Node3D
var player: Player
var walker: ScriptedWalker


func before_each() -> void:
	level = add_child_autofree(LEVEL.instantiate())
	if not has_enemies():
		for enemy: Node in get_tree().get_nodes_in_group(Enemy.GROUP):
			enemy.free()
	player = add_child_autofree(PLAYER.instantiate())
	if has_passed_the_guard():
		QuestState.learn(&"water_mark_answered")
	walker = add_child_autofree(ScriptedWalker.new(player))


## Tests about the ways through the level run without enemies, whose blows would end a walk.
func has_enemies() -> bool:
	return false


## The gate of the footbridge opens to whoever has answered the guard's question.
func has_passed_the_guard() -> bool:
	return true


func after_each() -> void:
	WaterSystem.set_state_immediately(WORKING)


## Puts the water and the player there at once and walks the route.
func walk(state: WaterSystem.State, from: Vector3, route: Array[WalkStep]) -> WalkResult:
	WaterSystem.set_state_immediately(state)
	player.place_at(from)
	return await walker.walk(route)


## The rungs whose foot is at a place, whatever they are called.
func rungs(foot: Vector3) -> Rungs:
	for node: Node in get_tree().get_nodes_in_group(Rungs.GROUP):
		var found: Rungs = node as Rungs
		if found.global_position.distance_to(foot) < 0.5:
			return found
	fail_test("no rungs at %.2v" % foot)
	return null


func ferry() -> Ferry:
	return level.find_child("Ferry", true, false) as Ferry


func tunnel_to_end_bridge() -> Array[WalkStep]:
	return [
		WalkStep.to(Vector3(0.0, QUAY_Y, 36.0)),
		WalkStep.to(Vector3(0.0, QUAY_Y, 23.0)),
		WalkStep.to(END_BRIDGE)]


func end_bridge_to_bell_room() -> Array[WalkStep]:
	return [
		WalkStep.climb_up(rungs(LONG_LADDER)),
		WalkStep.to(Vector3(-2.7, MIDDLE_TIER_Y, 19.5)),
		WalkStep.to(Vector3(-2.7, MIDDLE_TIER_Y, 11.0)),
		WalkStep.to(Vector3(2.7, MIDDLE_TIER_Y, 11.0)),
		WalkStep.to(Vector3(2.7, MIDDLE_TIER_Y, 20.4)),
		WalkStep.to(Vector3(2.7, MIDDLE_TIER_Y, 25.5))]


func bell_room_to_end_bridge() -> Array[WalkStep]:
	return [
		WalkStep.to(Vector3(2.7, MIDDLE_TIER_Y, 20.4)),
		WalkStep.to(Vector3(2.7, MIDDLE_TIER_Y, 11.0)),
		WalkStep.to(Vector3(-2.7, MIDDLE_TIER_Y, 11.0)),
		WalkStep.to(Vector3(-2.7, MIDDLE_TIER_Y, 19.5)),
		WalkStep.climb_down(rungs(LONG_LADDER)),
		WalkStep.to(END_BRIDGE)]


func end_bridge_to_canal_stair() -> Array[WalkStep]:
	return [WalkStep.to(Vector3(3.6, QUAY_Y, 21.4)), WalkStep.to(STAIR_TOP)]


## From the quay down the stair and along the bed, between the boat and the jetties.
func canal_stair_to_wheel() -> Array[WalkStep]:
	return [
		WalkStep.to(Vector3(2.58, 0.125, 3.75)),
		WalkStep.to(STAIR_FOOT),
		WalkStep.to(Vector3(0.65, BED_Y, -3.0)),
		WalkStep.to(Vector3(0.0, BED_Y, -16.5))]


func wheel_to_brickwork() -> Array[WalkStep]:
	return [
		WalkStep.to(Vector3(-1.9, BED_Y, -18.3)),
		WalkStep.to(Vector3(-1.9, BED_Y, -23.2)),
		WalkStep.to(Vector3(0.0, BED_Y, -24.7))]


func through_the_gap() -> Array[WalkStep]:
	return [
		WalkStep.crouch_to(Vector3(0.0, BED_Y, -25.8)),
		WalkStep.crouch_to(Vector3(0.0, BED_Y, -27.6))]


## The places along zone 5 in the order from the hall to the sluice: beside the pools and what
## stands in the passage, and through the ford between the pools.
const PASSAGE: Array[Vector3] = [
	Vector3(0.1, BED_Y, -29.0), Vector3(0.1, BED_Y, -33.0), Vector3(1.05, BED_Y, -35.5),
	Vector3(1.05, BED_Y, -42.9), Vector3(0.8, FORD_Y, -48.2), Vector3(0.8, FORD_Y, -50.4),
	Vector3(-1.05, BED_Y, -56.1),
	Vector3(-1.05, BED_Y, -63.5), Vector3(0.1, BED_Y, -66.0), Vector3(0.1, BED_Y, -75.5),
	Vector3(0.8, BED_Y, -77.6)]


## From a place in zone 5 to the rungs at the hall end and up, on foot or swimming.
func passage_to_hall_end(from_z: float) -> Array[WalkStep]:
	var result: Array[WalkStep] = []
	for index: int in range(PASSAGE.size() - 1, -1, -1):
		if PASSAGE[index].z > from_z + 0.5:
			result.append(WalkStep.to(PASSAGE[index]).at_any_height())
	result.append(WalkStep.climb_up(rungs(PASSAGE_RUNGS)))
	return result


## The same to the rungs in the sluice hall.
func passage_to_sluice(from_z: float) -> Array[WalkStep]:
	var result: Array[WalkStep] = []
	for place: Vector3 in PASSAGE:
		if place.z < from_z - 0.5:
			result.append(WalkStep.to(place).at_any_height())
	result.append(WalkStep.climb_up(rungs(SLUICE_RUNGS)))
	return result


## The floors of the tunnels beside the sluice hall that no water reaches: the valves and the room of
## Ostap at the height of the platform, and above them the tank and the gallery.
const GALLERY_Y: float = 5.3
const OSTAP: Vector3 = Vector3(-8.6, PLATFORM_Y, -93.6)
const BEFORE_OSTAP: Vector3 = Vector3(-8.7, PLATFORM_Y, -94.75)


## From the end of zone 5 to the left bank: up on the right, along the platform past the bell, the wheel and
## the dam, over the gangway and down its ladder.
func sluice_to_bank() -> Array[WalkStep]:
	return [
		WalkStep.climb_up(rungs(SLUICE_RUNGS)), WalkStep.to(Vector3(4.8, PLATFORM_Y, -83.6)),
		WalkStep.to(Vector3(5.2, PLATFORM_Y, -91.5)), WalkStep.to(Vector3(3.8, PLATFORM_Y, -94.8)),
		WalkStep.climb_down(rungs(GANGWAY_LADDER))]


## From the foot of the ladder through the wall across the hall into the service tunnel.
func bank_to_tunnel() -> Array[WalkStep]:
	return [
		WalkStep.to(Vector3(-6.0, QUAY_Y, -90.4)), WalkStep.to(Vector3(-6.0, QUAY_Y, -88.2)),
		WalkStep.to(Vector3(-8.6, QUAY_Y, -79.0)), WalkStep.to(Vector3(-10.4, QUAY_Y, -77.9))]


## From the end of zone 5 to the drain that leads into the settling chamber.
func sluice_to_settling() -> Array[WalkStep]:
	return sluice_to_bank() + bank_to_tunnel() + ([
		WalkStep.to(Vector3(-15.0, QUAY_Y, -77.9)), WalkStep.to(Vector3(-15.4, QUAY_Y, -82.7)),
		WalkStep.to(Vector3(-18.9, QUAY_Y, -82.6)), WalkStep.to(Vector3(-19.0, QUAY_Y, -80.4)),
		WalkStep.crouch_to(Vector3(-22.0, QUAY_Y, -80.4))] as Array[WalkStep])


## Through the water of a drought from one island to the next, up the rungs to the iron walkway before the
## sluice, and along it to the doorway of the keepers.
func through_settling() -> Array[WalkStep]:
	return to_settling_rungs() + ([WalkStep.climb_up(rungs(SETTLING_RUNGS))] as Array[WalkStep]) + settling_walkway()


## The part of that way which is in the water. It goes behind the second island and to the foot of the rungs.
func to_settling_rungs() -> Array[WalkStep]:
	return [
		WalkStep.to(Vector3(-24.0, QUAY_Y, -81.2)), WalkStep.to(Vector3(-24.2, -2.0, -85.2)),
		WalkStep.to(Vector3(-25.6, -1.0, -89.4)), WalkStep.to(Vector3(-24.2, -2.0, -92.0)),
		WalkStep.to(Vector3(-23.6, -1.5, -95.0)), WalkStep.to(Vector3(-22.2, -1.0, -95.0)),
		WalkStep.to(Vector3(-22.7, -2.0, -97.1))]


## From the head of the rungs, where she sees the whole leaf, along the walkway to the room of the keepers.
func settling_walkway() -> Array[WalkStep]:
	return [
		WalkStep.to(Vector3(-21.95, PLATFORM_Y, -97.75)), WalkStep.to(Vector3(-21.95, PLATFORM_Y, -99.8)),
		WalkStep.to(Vector3(-20.2, PLATFORM_Y, -99.8))]


func settling_to_ostap() -> Array[WalkStep]:
	return [
		WalkStep.to(Vector3(-18.0, PLATFORM_Y, -98.8)), WalkStep.to(Vector3(-16.7, PLATFORM_Y, -96.0)),
		WalkStep.to(Vector3(-16.7, PLATFORM_Y, -87.6)), WalkStep.to(Vector3(-17.8, PLATFORM_Y, -88.4)),
		WalkStep.to(Vector3(-19.0, PLATFORM_Y, -88.4)), WalkStep.to(Vector3(-19.0, GALLERY_Y, -83.0)),
		WalkStep.to(Vector3(-17.8, GALLERY_Y, -79.0)), WalkStep.to(Vector3(-13.0, GALLERY_Y, -79.0)),
		WalkStep.to(Vector3(-11.1, GALLERY_Y, -83.0)), WalkStep.to(Vector3(-11.1, GALLERY_Y, -86.6)),
		WalkStep.to(Vector3(-9.5, GALLERY_Y, -86.8)), WalkStep.to(Vector3(-9.5, GALLERY_Y, -92.6)),
		WalkStep.to(Vector3(-13.3, GALLERY_Y, -92.8)), WalkStep.to(Vector3(-13.3, PLATFORM_Y, -97.2)),
		WalkStep.to(Vector3(-11.0, PLATFORM_Y, -96.9)), WalkStep.to(Vector3(-11.0, PLATFORM_Y, -94.85)),
		WalkStep.to(BEFORE_OSTAP)]


func thin_brickwork() -> ThinBrickwork:
	return level.find_child("ThinBrickwork", true, false) as ThinBrickwork


## A map unfolds by itself when she buys it, and with it in her hands she can use nothing.
func put_the_map_away() -> WalkStep:
	return WalkStep.wait_until(func() -> bool:
		(player.get_node("Map") as PlayerMap).fold()
		return true, 1.0).named("put the map away")



## From the top of the rungs at the hall end of the passage along the corridor, through the brickwork,
## which she knocks out with her wrench if it still stands, and down onto the quay of the hall.
func corridor_to_hall() -> Array[WalkStep]:
	var result: Array[WalkStep] = [WalkStep.to(CORRIDOR_BEND), WalkStep.to(CORRIDOR_END)]
	if not thin_brickwork().is_open():
		result.append(WalkStep.strike(ON_BRICKWORK, thin_brickwork().is_open).named("break the brickwork"))
	result.append(WalkStep.to(BELOW_CORRIDOR).at_any_height())
	return result


## The ramp, the upper walkway and the door that opens with E from this side only.
func platform_to_hall() -> Array[WalkStep]:
	var door: OneWayDoor = level.find_child("DoorToHall", true, false) as OneWayDoor
	return [
		WalkStep.to(Vector3(4.1, PLATFORM_Y, -77.6)),
		WalkStep.to(Vector3(4.1, MIDDLE_TIER_Y, -71.0)),
		WalkStep.to(Vector3(2.7, MIDDLE_TIER_Y, -67.5)),
		WalkStep.to(Vector3(2.7, MIDDLE_TIER_Y, -24.0)),
		WalkStep.use(door.get_node("Leaf/OpenFromInside") as Interactable),
		WalkStep.wait_until(door.is_open, 5.0).named("wait until the door is open"),
		WalkStep.to(Vector3(2.7, MIDDLE_TIER_Y, -20.0))]
