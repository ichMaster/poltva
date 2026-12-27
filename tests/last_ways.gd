class_name LastWays
extends RefCounted
## The way of the silence in the last stage, for the tests: from the room of Ostap back through the porch,
## the gallery, the outlet and the room of the tank, up to the wheel of the sluice, and from there through
## the long tunnel into the corridor behind the thin brickwork.

const TUNNEL_Y: float = 6.2
## Where the opening beside the tank comes out into the tunnel.
const JUNCTION: Vector3 = Vector3(-23.9, TUNNEL_Y, -79.0)
## Before the wheel, with the gate below her.
const AT_WHEEL: Vector3 = Vector3(-23.9, TUNNEL_Y, -91.4)
const TURN: Vector3 = Vector3(-23.9, TUNNEL_Y, -28.0)
const MOUTH: Vector3 = Vector3(-9.0, 5.4, -28.0)
## Where she lands behind the drop.
const BELOW_MOUTH: Vector3 = Vector3(-7.2, 3.1, -28.0)
## From the place where she talks to Ostap. The last two are JUNCTION and AT_WHEEL.
const TO_WHEEL: Array[Vector3] = [
	Vector3(-11.0, 3.0, -94.85), Vector3(-11.0, 3.0, -96.9), Vector3(-13.3, 3.0, -97.2), Vector3(-13.3, 5.3, -92.8),
	Vector3(-9.5, 5.3, -92.6), Vector3(-9.5, 5.3, -86.8), Vector3(-11.1, 5.3, -86.6), Vector3(-11.1, 5.3, -83.0),
	Vector3(-13.0, 5.3, -79.0), Vector3(-17.8, 5.3, -79.0), JUNCTION, AT_WHEEL]


static func to_wheel(gait: WalkStep.Gait = WalkStep.Gait.WALK) -> Array[WalkStep]:
	return _along(TO_WHEEL, gait)


## The same way back to the room of Ostap, from the wheel.
static func back_to_ostap(gait: WalkStep.Gait = WalkStep.Gait.WALK) -> Array[WalkStep]:
	var places: Array[Vector3] = TO_WHEEL.slice(0, -1)
	places.reverse()
	places.append(Vector3(-8.7, 3.0, -94.85))
	return _along(places, gait)


## The drop at the end leads only one way.
static func to_corridor(gait: WalkStep.Gait = WalkStep.Gait.WALK) -> Array[WalkStep]:
	var route: Array[WalkStep] = _along([JUNCTION, TURN, MOUTH], gait)
	route.append(WalkStep.to(BELOW_MOUTH, gait).at_any_height())
	return route


static func _along(places: Array[Vector3], gait: WalkStep.Gait) -> Array[WalkStep]:
	var route: Array[WalkStep] = []
	for place: Vector3 in places:
		route.append(WalkStep.to(place, gait))
	return route
