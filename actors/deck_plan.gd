class_name DeckPlan
extends RefCounted
## Where people may walk on one tier, seen from above: a gallery on each side of the hall
## and the bridges between them. Points are Vector2(x, z) of the centre of a person.

## Half the room a person takes across the deck.
const BODY_MARGIN_M: float = 0.3
const BRIDGE_MARGIN_M: float = 0.3
## The walkway ends this much before the end of the deck.
const END_MARGIN_M: float = 1.0
## People keep to the right, this far from the middle of a gallery or a bridge.
const GALLERY_LANE_M: float = 0.42
const BRIDGE_LANE_M: float = 0.36

var inner_x: float
var outer_x: float
var middle_x: float
var end_z: float
var bridge_z: PackedFloat64Array = []
var bridge_half_width: float


func _init() -> void:
	var tiers: Dictionary = HallLayout.section("tiers")
	inner_x = float(tiers["walkway_x"][0]) + BODY_MARGIN_M
	outer_x = float(tiers["walkway_x"][1]) - BODY_MARGIN_M
	middle_x = (inner_x + outer_x) * 0.5
	end_z = float(tiers["end_z"]) - END_MARGIN_M - BODY_MARGIN_M
	for z: float in tiers["bridge_z"]:
		bridge_z.append(z)
	bridge_half_width = float(tiers["bridge_width"]) * 0.5 - BRIDGE_MARGIN_M


func contains(point: Vector2) -> bool:
	var across: float = absf(point.x)
	if across >= inner_x:
		return across <= outer_x and absf(point.y) <= end_z
	for z: float in bridge_z:
		if absf(point.y - z) <= bridge_half_width:
			return true
	return false


## The nearest allowed step: people slide along a rail instead of walking through it.
func limit(from: Vector2, to: Vector2) -> Vector2:
	if contains(to):
		return to
	var along: Vector2 = Vector2(from.x, to.y)
	if contains(along):
		return along
	var across: Vector2 = Vector2(to.x, from.y)
	return across if contains(across) else from


## The lane of a gallery for someone who walks toward +z (direction 1) or -z (direction -1).
func gallery_lane(side: float, direction: float) -> float:
	return side * middle_x - direction * GALLERY_LANE_M


## The lane of a bridge for someone who walks toward +x (direction 1) or -x (direction -1).
func bridge_lane(z: float, direction: float) -> float:
	return z + direction * BRIDGE_LANE_M
